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

(* EACH CONTEST PARSES AND VALIDATES ITS OWN RECEIVED EXCHANGE -- milestone
  M5b, 2026-10-02 (docs/CONTEST_OWNERSHIP_DESIGN.md 3.1, 7.10).

  The engine hands a contest a TReceivedExchangeSession -- the engine's
  parser for each format (M11 S9d; it was the session's exchange shape and
  one parser taking it) and the engine services -- as DATA. The tests hand
  it STUBS (uTestExchangeParserStub), so what is pinned is the contest's own
  decision: which parser it asks for, by name, what it does before and
  after, and what a refusal says. The engine's parsers are the contest
  matrix's to pin (its parse section, frozen before anything moved);
  uTestExchangeParse pins every contest's choice at every roster station.

    * THE BASE parses in the contest's own format and adds nothing.
    * EVERY RULE THAT MOVED -- RAC, the PCC, Arktika Spring, LABRE, IARU,
      UK/EI, SAC, the Russian DX initial exchange -- applies under the shape
      it was written for. Each tested that shape and deferred under another
      until M11 S2 deleted the test (plan F11): the session's shape is the
      class's own and never another, so the "another shape" cases went with
      it. uTestContestKindPin holds each contest's shape at every station.
    * NY4I's RULINGS (design 7.10): Sweepstakes names a missing precedence; a
      state party's out-of-state station works only the host state.
    * THE LIFTED WORD CUTTING (uExchangeTokens) is pinned on the quirks it
      carries from LOGSTUFF, because a "tidier" copy would hand a contest a
      different word.
    * NC's county file is the sponsor's hundred counties, and no party's
      county file pulls in anything but counties. *)
unit uTestContestParse;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TContestParseTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_BaseParsesTheContestsFormat;
      procedure Test_RACVE0SendsASerial;
      procedure Test_PCCLettersAreAQTH;
      procedure Test_ArktikaDigitsAreASerial;
      procedure Test_LABREPYSendsAState;
      procedure Test_UA4WQTHIsTheDomesticQTH;
      procedure Test_IARUSocietyGetsItsZone;
      procedure Test_UKEIStationMustSendTwoWords;
      procedure Test_SACLogsARussianStationUncredited;
      procedure Test_SweepstakesNamesAMissingPrecedence;
      procedure Test_SweepstakesRefusesAnAmbiguousSerial;
      procedure Test_OutOfStateWorksOnlyTheHostState;
      procedure Test_EveryStatePartyRefusesAnOutOfStateContact;
      procedure Test_RussianDXInitialExchangeIsTheOblast;
      procedure Test_SplitExchangeInThree;
      procedure Test_SweepstakesWordReading;
      procedure Test_IsSingleNonNumericToken;
      procedure Test_FieldDayImportDXIsNotASection;
      procedure Test_NCCountyFileIsTheSponsorsList;
      procedure Test_EveryPartyCountyFileHoldsOnlyCounties;
   end;

implementation

uses
   Classes, SysUtils, VC, uContestBase, uContestRegistry,
   uExchangeTokens, uCallSignRoutines,
   uDomFileKeys, uAppStrings, uTR4WStrings,
   (* ShippedDomDir -- the test binary's view of target\dom. *)
   uTestContestObjects,
   uTestExchangeParserStub,
   (* StatePartiesToWalk, WalkIncludes, NewContestLike, ContestWho -- the
      party walks are registry walks (issue #135). *)
   uTestRegisteredContests;

const
   (* A FIXED GUARD, NOT A LIST TO KEEP: two parties registered by their id
      (Q108 S3), which a walk of the ContestType enum cannot see. A party walk
      asserts it reached both, so it cannot go quietly back to the enum or
      empty. Every other party, by-id or legacy, is covered by the registry
      walk itself. *)
   GUARD_BY_ID_PARTIES: array[0..1] of string = ('ND-QSO-PARTY', 'QC-QSO-PARTY');

(* The guard parties aParties does NOT hold, blank-separated; '' when the
   walk reached both. *)
function MissingByIdParties(const aParties: TContestIdentityList): string;
var
   i: integer;
begin
   Result := '';
   for i := Low(GUARD_BY_ID_PARTIES) to High(GUARD_BY_ID_PARTIES) do
      begin
      if not WalkIncludes(aParties, GUARD_BY_ID_PARTIES[i]) then
         begin
         Result := Result + ' ' + GUARD_BY_ID_PARTIES[i];
         end;
      end;
end;

(* ---------------------------------------------------------------------------
   THE STUBBED ENGINE -- what each service was asked, and what it answers
   --------------------------------------------------------------------------- *)

var
   GShapeCalls: integer;
   GShapeAsked: string;
   GShapeText: string;
   GShapeResult: boolean;
   GShapeSetsQTH: string;
   GShapeSetsDomestic: string;
   GZoneAsked: string;
   GDomesticKeys: string;

(* The stubbed parsers' behaviour: aHelper is the parser asked for. *)
function StubParseShape(const aHelper: string; const aText: string;
                        var aExch: ContestExchange): boolean;
begin
   inc(GShapeCalls);
   GShapeAsked := aHelper;
   GShapeText := aText;
   if GShapeSetsQTH <> '' then
      begin
      aExch.QTHString := ShortString(GShapeSetsQTH);
      end;
   if GShapeSetsDomestic <> '' then
      begin
      aExch.DomesticQTH := ShortString(GShapeSetsDomestic);
      end;
   Result := GShapeResult;
end;

function StubZoneOfCall(const aCall: string): Byte;
begin
   GZoneAsked := aCall;
   Result := 8;
end;

(* The table knows exactly the comma-separated keys in GDomesticKeys. *)
function StubIsDomesticQTH(const aQTH: string): boolean;
begin
   Result := Pos(',' + UpperCase(aQTH) + ',', ',' + GDomesticKeys + ',') > 0;
end;

procedure ResetStub;
begin
   GShapeCalls := 0;
   GShapeAsked := '';
   GShapeText := '';
   GShapeResult := True;
   GShapeSetsQTH := '';
   GShapeSetsDomestic := '';
   GZoneAsked := '';
   GDomesticKeys := '';
end;

function Session(aLive: boolean): TReceivedExchangeSession;
begin
   Result.Parsers := StubExchangeParsers(@StubParseShape);
   Result.ExchangeFormatOf := nil;
   Result.ZoneOfCall := @StubZoneOfCall;
   Result.IsDomesticQTH := @StubIsDomesticQTH;
   Result.CallWindowHasCall := aLive;
   Result.MarkRefusedWord := nil;
   Result.RefuseDomesticQTH := nil;
   Result.ResolveDomesticQTH := nil;
   Result.CountryOfPrefix := nil;
end;

function NewExch(const aCall, aCountry: string): ContestExchange;
begin
   Result.Clear;
   Result.Callsign := ShortString(aCall);
   Result.QTH.CountryID := ShortString(aCountry);
   Result.Zone := DUMMYZONE;
end;

(* A contest's registered class, made fresh, with the station given. The
   caller frees it. *)
function Make(aContest: ContestType; aInHostState: boolean): TContestBase;
var
   station: TStationContext;
begin
   Result := ContestClassFor(aContest).Create(ContestHandleOf(aContest));
   FillChar(station, SizeOf(station), 0);
   station.InHostState := aInHostState;
   Result.SetStation(station);
end;

(* One parse through aContest's class: the result, with the parser asked and
   the message given for the caller to check. *)
function Parse(aContest: ContestType; aLive: boolean;
               const aText: string; var aExch: ContestExchange;
               out aMessage: string): boolean;
var
   contestObject: TContestBase;
begin
   contestObject := Make(aContest, False);
   try
      Result := contestObject.ParseReceivedExchange(aText, Session(aLive),
                                                    aExch, aMessage);
   finally
      contestObject.Free;
   end;
end;

(* ---------------------------------------------------------------------------
   THE BASE
   --------------------------------------------------------------------------- *)

procedure TContestParseTests.Test_BaseParsesTheContestsFormat;
var
   exch: ContestExchange;
   msg: string;
   ok: boolean;
begin
   BeginTest('Test_BaseParsesTheContestsFormat');
   ResetStub;
   GShapeResult := False;
   exch := NewExch('W1AW', 'K');
   (* WRTC's class (M7b batch 2) states no parse rule: it inherits the
      base's, which is what this pins. *)
   ok := ContestIdentity(WRTC).ParseReceivedExchange('599 ARRL',
            Session(True), exch, msg);
   CheckFalse(ok, 'the base returns the shape''s answer');
   CheckEquals(1, GShapeCalls, 'the base parses once');
   CheckEquals('ParseRSTZoneOrSociety', GShapeAsked, 'the contest''s own format');
   CheckEquals('599 ARRL', GShapeText, 'the text as typed');
   CheckEquals('', msg, 'the base names no reason of its own');
   CheckEquals(Ord(DUMMYZONE), Ord(exch.Zone), 'the base fills no zone -- that is IARU''s rule');
end;

(* ---------------------------------------------------------------------------
   THE RULES THAT MOVED
   --------------------------------------------------------------------------- *)

procedure TContestParseTests.Test_RACVE0SendsASerial;
var
   exch: ContestExchange;
   msg: string;
   c: ContestType;
begin
   BeginTest('Test_RACVE0SendsASerial');
   for c in [CANADA_DAY, CANADA_WINTER] do
      begin
      ResetStub;
      exch := NewExch('VE0ABC', 'VE');
      Parse(c, True, '599 123', exch, msg);
      CheckEquals('ParseRSTQSONumber', GShapeAsked,
                  string(ContestTypeSA[c]) + ': a VE0 station''s serial');

      ResetStub;
      exch := NewExch('VE3ABC', 'VE');
      Parse(c, True, '59 ON', exch, msg);
      CheckEquals('ParseRSTAndQSONumberOrDomesticQTH', GShapeAsked,
                  string(ContestTypeSA[c]) + ': anybody else, the contest''s own format');
      end;
end;

procedure TContestParseTests.Test_PCCLettersAreAQTH;
var
   exch: ContestExchange;
   msg: string;
begin
   (* THE NAME IS HISTORY: since log schema 17 (2026-12-16) the PCC has no
      QTH. Every accepted exchange is RST and serial, the member's mark (M or
      /M, glued or a word of its own) taken off into RcvdIsClubMember first;
      a letter word is refused before any parse. *)
   BeginTest('Test_PCCLettersAreAQTH');
   ResetStub;
   exch := NewExch('PA3ABC', 'PA');
   Parse(PCC, True, '123', exch, msg);
   CheckEquals('ParseRSTQSONumber', GShapeAsked, 'digits: a serial');
   CheckEquals('123', GShapeText, 'the text as typed');
   CheckFalse(exch.RcvdIsClubMember, '123: no mark, no member');

   ResetStub;
   exch := NewExch('PA3ABC', 'PA');
   CheckTrue(Parse(PCC, True, '599 001', exch, msg), '599 001: RST and serial is taken');
   CheckEquals('ParseRSTQSONumber', GShapeAsked, '599 001: RST and serial, not a QTH');
   CheckEquals('599 001', GShapeText, '599 001: as typed');

   ResetStub;
   exch := NewExch('PA3ABC', 'PA');
   CheckTrue(Parse(PCC, True, '599 001M', exch, msg), '599 001M is taken');
   CheckEquals('ParseRSTQSONumber', GShapeAsked, '599 001M: RST and serial');
   CheckEquals('599 001', GShapeText, '599 001M: the mark off');
   CheckTrue(exch.RcvdIsClubMember, '599 001M: a member');
   CheckEquals('', string(exch.QTHString), '599 001M: no QTH');

   ResetStub;
   exch := NewExch('PA3ABC', 'PA');
   CheckTrue(Parse(PCC, True, '599 001/M', exch, msg), '599 001/M is taken');
   CheckEquals('599 001', GShapeText, '599 001/M: the mark off');
   CheckTrue(exch.RcvdIsClubMember, '599 001/M: a member');

   ResetStub;
   exch := NewExch('PA3ABC', 'PA');
   CheckTrue(Parse(PCC, True, '599 001 M', exch, msg), '599 001 M is taken');
   CheckEquals('599 001', GShapeText, '599 001 M: the mark word dropped');
   CheckTrue(exch.RcvdIsClubMember, '599 001 M: a member');

   ResetStub;
   exch := NewExch('PA3ABC', 'PA');
   CheckTrue(Parse(PCC, True, '001 /M', exch, msg), '001 /M is taken');
   CheckEquals('001', GShapeText, '001 /M: the mark word dropped');
   CheckTrue(exch.RcvdIsClubMember, '001 /M: a member');

   ResetStub;
   exch := NewExch('PA3ABC', 'PA');
   CheckFalse(Parse(PCC, True, 'M', exch, msg), 'a mark with no serial is refused');
   CheckEquals(0, GShapeCalls, 'M alone: no parse');
   CheckEquals(SExchangeImproperPCCSerial, msg, 'M alone: the PCC''s refusal');

   ResetStub;
   exch := NewExch('PA3ABC', 'PA');
   CheckFalse(Parse(PCC, True, '599 GR', exch, msg), 'letters are refused');
   CheckEquals(0, GShapeCalls, '599 GR: refused before any parse');


   CheckFalse(ContestIdentity(PCC).MayBeACallsign('N/X'), 'PCC: N/X is not a call');
   CheckTrue(ContestIdentity(PCC).MayBeACallsign('PA3ABC'), 'PCC: a call is a call');
   CheckTrue(ContestIdentity(PCC).MayBeACallsign('N/XY'), 'PCC: only three characters');
   CheckTrue(ContestIdentity(WRTC).MayBeACallsign('N/X'), 'the base objects to no word');
end;

procedure TContestParseTests.Test_ArktikaDigitsAreASerial;
var
   exch: ContestExchange;
   msg: string;
begin
   BeginTest('Test_ArktikaDigitsAreASerial');
   ResetStub;
   exch := NewExch('UA9ABC', 'UA9');
   Parse(ARKTIKA_SPRING, True, '599 123', exch, msg);
   CheckEquals('ParseRSTQSONumber', GShapeAsked, 'digits and blanks: a serial');

   (* SINCE 2026-12-16 (NY4I) every word is a serial or a member's AC
      number, so the QTH branch is reached by an AC number; a grid such as
      KO85 is refused before any parse. *)
   ResetStub;
   Parse(ARKTIKA_SPRING, True, '599 AC123', exch, msg);
   CheckEquals('ParseRSTDomesticQTH', GShapeAsked, 'an AC number: the QTH branch');

   ResetStub;
   CheckFalse(Parse(ARKTIKA_SPRING, True, '599 KO85', exch, msg), '599 KO85 is refused');
   CheckEquals(0, GShapeCalls, '599 KO85: refused before any parse');
end;

procedure TContestParseTests.Test_LABREPYSendsAState;
var
   exch: ContestExchange;
   msg: string;
begin
   BeginTest('Test_LABREPYSendsAState');
   (* SINCE 2026-12-16 (NY4I) every word is the RS(T), a brazil.dom code or
      a continent, asked of the session's table before any parse -- so the
      stub's table must know the states sent here (both in brazil.dom), and a
      station outside Brazil sends its CONTINENT (2026 rules, section V), not
      its prefix: '599 DL' is refused. *)
   ResetStub;
   GDomesticKeys := 'SP,FN';
   exch := NewExch('PY2ABC', 'PY');
   Parse(LABRE, True, '599 SP', exch, msg);
   CheckEquals('ParseRSTDomesticQTH', GShapeAsked, 'a PY station: a domestic QTH');

   ResetStub;
   GDomesticKeys := 'SP,FN';
   exch := NewExch('DL1ABC', 'DL');
   Parse(LABRE, True, '599 EU', exch, msg);
   CheckEquals('ParseRSTDomesticOrDXQTH', GShapeAsked, 'anybody else: the contest''s format');

   ResetStub;
   GDomesticKeys := 'SP,FN';
   exch := NewExch('DL1ABC', 'DL');
   CheckFalse(Parse(LABRE, True, '599 DL', exch, msg), 'a prefix is no state or continent');
   CheckEquals(0, GShapeCalls, '599 DL: refused before any parse');

   (* FERNANDO DE NORONHA IS A TABLE 1 CODE (FN) AND ITS OWN DXCC ENTITY,
      PY0F: a station there sends a state too (2026-10-19). It went to the
      contest's format, so FN was never a state multiplier. *)
   ResetStub;
   GDomesticKeys := 'SP,FN';
   exch := NewExch('PY0FF', 'PY0F');
   Parse(LABRE, True, '599 FN', exch, msg);
   CheckEquals('ParseRSTDomesticQTH', GShapeAsked, 'a PY0F station: a domestic QTH');

   (* TRINDADE (PY0T) HAS NO TABLE 1 CODE and the rules say nothing of it:
      the contest's format, as before -- open for NY4I. *)
   ResetStub;
   exch := NewExch('PY0TA', 'PY0T');
   Parse(LABRE, True, '599 SA', exch, msg);
   CheckEquals('ParseRSTDomesticOrDXQTH', GShapeAsked, 'a PY0T station: the contest''s format');
end;

(* THE UA4W CHAMPIONSHIP'S QTH IS ITS DOMESTIC QTH -- LOGSTUFF's rule inside
   ProcessRSTAndGridSquareOrRDAExchange until 2026-10-14, the class's now
   (design Q28): under the shape it was written for, a parse that found a QTH
   copies it; a failed parse leaves the domestic QTH as the shape's parser
   left it. *)
procedure TContestParseTests.Test_UA4WQTHIsTheDomesticQTH;
var
   exch: ContestExchange;
   msg: string;
   ok: boolean;
begin
   BeginTest('Test_UA4WQTHIsTheDomesticQTH');
   ResetStub;
   GShapeSetsQTH := 'UD45';
   exch := NewExch('UA4WAA', 'UA');
   ok := Parse(UA4WCHAMPIONSHIP, True, '599 UD45', exch, msg);
   CheckTrue(ok, 'the shape''s answer');
   CheckEquals('ParseRSTAndGridSquareOrRDA', GShapeAsked, 'the contest''s format is parsed');
   CheckEquals('UD45', string(exch.DomesticQTH), 'the QTH is the domestic QTH');
   CheckEquals('', msg, 'no refusal');

   ResetStub;
   GShapeSetsQTH := 'UD45';
   GShapeResult := False;
   exch := NewExch('UA4WAA', 'UA');
   ok := Parse(UA4WCHAMPIONSHIP, True, '599 UD45', exch, msg);
   CheckFalse(ok, 'a failed parse stays failed');
   CheckEquals('', string(exch.DomesticQTH), 'a failed parse: no domestic QTH');
end;

procedure TContestParseTests.Test_IARUSocietyGetsItsZone;
var
   exch: ContestExchange;
   msg: string;
begin
   BeginTest('Test_IARUSocietyGetsItsZone');
   ResetStub;
   exch := NewExch('W1AW', 'K');
   Parse(IARU, True, 'ARRL', exch, msg);
   CheckEquals(8, exch.Zone, 'a society''s one word: the zone from the call');
   CheckEquals('W1AW', GZoneAsked, 'asked of the worked call');

   ResetStub;
   GShapeResult := False;
   exch := NewExch('W1AW', 'K');
   Parse(IARU, True, 'XYZ', exch, msg);
   CheckEquals(8, exch.Zone, 'whatever the parse answered, as it was');

   ResetStub;
   exch := NewExch('W1AW', 'K');
   Parse(IARU, True, '599 ARRL', exch, msg);
   CheckEquals(Ord(DUMMYZONE), Ord(exch.Zone), 'two words: no zone');

   ResetStub;
   exch := NewExch('W1AW', 'K');
   Parse(IARU, True, '8', exch, msg);
   CheckEquals(Ord(DUMMYZONE), Ord(exch.Zone), 'a zone: the zone path, untouched');

   ResetStub;
   exch := NewExch('W1AW', 'K');
   exch.Zone := 7;
   Parse(IARU, True, 'ARRL', exch, msg);
   CheckEquals(7, exch.Zone, 'a zone already set stands');

   ResetStub;
   exch := NewExch('W1AW', 'K');
   ContestIdentity(WRTC).ParseReceivedExchange('ARRL', Session(True),
                                               exch, msg);
   CheckEquals(Ord(DUMMYZONE), Ord(exch.Zone), 'WRTC runs the shape and not the rule');
end;

procedure TContestParseTests.Test_UKEIStationMustSendTwoWords;
var
   exch: ContestExchange;
   msg: string;
   ok: boolean;
begin
   BeginTest('Test_UKEIStationMustSendTwoWords');
   ResetStub;
   exch := NewExch('G3ABC', 'G');
   ok := Parse(UKEI, True, '123', exch, msg);
   CheckFalse(ok, 'a UK station sending one word is refused');
   CheckEquals(string(TC_INVALID), msg, 'with the message it always had');
   CheckEquals(0, GShapeCalls, 'before the shape is parsed');

   ResetStub;
   ok := Parse(UKEI, True, '599 123 LN', exch, msg);
   CheckTrue(ok, 'two words or more: the shape decides');
   CheckEquals(1, GShapeCalls, 'parsed');

   ResetStub;
   exch := NewExch('DL1ABC', 'DL');
   ok := Parse(UKEI, True, '123', exch, msg);
   CheckTrue(ok, 'a station outside the UK and Ireland: the shape decides');
end;

procedure TContestParseTests.Test_SACLogsARussianStationUncredited;
const
   RUSSIAN_COUNTRIES: array[0..3] of string = ('UA', 'UA9', 'UA2', 'EU');
var
   exch: ContestExchange;
   msg: string;
   c: ContestType;
   i: integer;
   country: string;
begin
   BeginTest('Test_SACLogsARussianStationUncredited');
   for c in [SACCW, SACSSB] do
      begin
      for i := Low(RUSSIAN_COUNTRIES) to High(RUSSIAN_COUNTRIES) do
         begin
         country := RUSSIAN_COUNTRIES[i];
         ResetStub;
         exch := NewExch('UA3ABC', country);
         CheckTrue(Parse(c, True, '599 123', exch, msg),
                   string(ContestTypeSA[c]) + ' ' + country + ': parsed, so it can be logged');
         CheckFalse(ContestIdentity(c).CreditsWorkedStation(exch),
                    string(ContestTypeSA[c]) + ' ' + country + ': not credited, so an X-QSO');
         end;

      exch := NewExch('SM5ABC', 'SM');
      CheckTrue(ContestIdentity(c).CreditsWorkedStation(exch),
                string(ContestTypeSA[c]) + ': a Scandinavian station is credited');
      end;
end;

(* NY4I, 2026-10-02 (design 7.10, Q19): "A sweepstakes entry should not have
   been logged without a precedence." *)
procedure TContestParseTests.Test_SweepstakesNamesAMissingPrecedence;
var
   exch: ContestExchange;
   msg: string;
   ok: boolean;
   c: ContestType;
begin
   BeginTest('Test_SweepstakesNamesAMissingPrecedence');
   for c in [ARRLSSCW, ARRLSSSSB] do
      begin
      ResetStub;
      GShapeResult := False;
      exch := NewExch('W1AW', 'K');
      ok := Parse(c, True, '123 99 CT', exch, msg);
      CheckFalse(ok, string(ContestTypeSA[c]) + ': refused');
      CheckEquals(SExchangeNoPrecedence, msg, string(ContestTypeSA[c]) + ': and says why');

      ResetStub;
      GShapeResult := False;
      ok := Parse(c, True, '123 A CT', exch, msg);
      CheckFalse(ok, string(ContestTypeSA[c]) + ': refused for its missing check');
      CheckEquals(SExchangeNoCheck, msg, string(ContestTypeSA[c]) + ': a precedence was there -- the check was not');

      (* ISSUE #174, NY4I's bench of 2026-11-04: these were refused with no
         message at all. *)
      ResetStub;
      GShapeResult := False;
      ok := Parse(c, True, 'A99 32', exch, msg);
      CheckFalse(ok, string(ContestTypeSA[c]) + ' A99 32: refused');
      CheckEquals('Missing section', msg, string(ContestTypeSA[c]) + ' A99 32: says the section is missing');

      ResetStub;
      GShapeResult := False;
      ok := Parse(c, True, 'A99CT', exch, msg);
      CheckFalse(ok, string(ContestTypeSA[c]) + ' A99CT: refused');
      CheckEquals('Missing check (two digits)', msg, string(ContestTypeSA[c]) + ' A99CT: says the check is missing');

      (* A MAL-SENT CHECK STILL WINS over "missing check". *)
      ResetStub;
      GShapeResult := False;
      ok := Parse(c, True, 'A99CT 5', exch, msg);
      CheckFalse(ok, string(ContestTypeSA[c]) + ' A99CT 5: refused');
      CheckEquals('Check must be two digits (5)', msg, string(ContestTypeSA[c]) + ' A99CT 5: the bad check');

      (* NO PRECEDENCE STILL WINS over everything after it. *)
      ResetStub;
      GShapeResult := False;
      ok := Parse(c, True, '99 32', exch, msg);
      CheckFalse(ok, string(ContestTypeSA[c]) + ' 99 32: refused');
      CheckEquals(SExchangeNoPrecedence, msg, string(ContestTypeSA[c]) + ' 99 32: no precedence first');

      (* NO SERIAL (issue 509). *)
      ResetStub;
      GShapeResult := False;
      ok := Parse(c, True, 'A 92 CT', exch, msg);
      CheckFalse(ok, string(ContestTypeSA[c]) + ' A 92 CT: refused');
      CheckEquals('Missing serial number', msg, string(ContestTypeSA[c]) + ' A 92 CT: says the serial is missing');

      (* A SECTION THAT IS PRESENT BUT UNKNOWN is not "missing": the class
         asks the engine's refusal to say it, and this session has none
         (uTestRefusedExchangeMessage has the engine's). *)
      ResetStub;
      GShapeResult := False;
      ok := Parse(c, True, 'A99 32 XYZ', exch, msg);
      CheckFalse(ok, string(ContestTypeSA[c]) + ' A99 32 XYZ: refused');
      CheckEquals('', msg, string(ContestTypeSA[c]) + ' A99 32 XYZ: not a missing section');

      ResetStub;
      GShapeResult := True;
      ok := Parse(c, True, '123 A 99 CT', exch, msg);
      CheckTrue(ok, string(ContestTypeSA[c]) + ': a whole exchange is accepted');
      CheckEquals('', msg, string(ContestTypeSA[c]) + ': with nothing to say');
      end;
end;

(* A SERIAL THAT CANNOT BE TOLD FROM THE CHECK IS REFUSED, AND SAYS HOW TO
   RESOLVE IT -- NY4I, 2026-11-04 (issue #174 follow-up): "If the exchange is
   ambiguous, it is ok to tell the user and ask them to put serial number and
   precedence together."

   THE STUB ACCEPTS every one of these (GShapeResult True), so a refusal here
   is the CLASS's rule, made over a parse the engine would have taken. The
   message names both numbers in the order they were typed, each joined to
   the precedence. *)
procedure TContestParseTests.Test_SweepstakesRefusesAnAmbiguousSerial;
var
   exch: ContestExchange;
   msg: string;
   ok: boolean;
   c: ContestType;

   procedure CheckRefused(const aText: string; const aMessage: string);
   begin
      ResetStub;
      GShapeResult := True;
      exch := NewExch('W1AW', 'K');
      ok := Parse(c, True, aText, exch, msg);
      CheckFalse(ok, string(ContestTypeSA[c]) + ' ' + aText + ': refused');
      CheckEquals(aMessage, msg, string(ContestTypeSA[c]) + ' ' + aText + ': and says how to resolve it');
   end;

   procedure CheckAccepted(const aText: string);
   begin
      ResetStub;
      GShapeResult := True;
      exch := NewExch('W1AW', 'K');
      ok := Parse(c, True, aText, exch, msg);
      CheckTrue(ok, string(ContestTypeSA[c]) + ' ' + aText + ': not ambiguous -- accepted');
      CheckEquals('', msg, string(ContestTypeSA[c]) + ' ' + aText + ': with nothing to say');
   end;

begin
   BeginTest('Test_SweepstakesRefusesAnAmbiguousSerial');
   for c in [ARRLSSCW, ARRLSSSSB] do
      begin
      (* THE TYPICAL ORDER, with blanks -- ambiguous by NY4I's ruling. *)
      CheckRefused('43 M W1AW 31 CT', 'Ambiguous exchange - enter 43M or 31M to resolve');
      CheckRefused('31 W1AW CT M 43', 'Ambiguous exchange - enter 31M or 43M to resolve');
      CheckRefused('M 43 W1AW 31 CT', 'Ambiguous exchange - enter 43M or 31M to resolve');
      (* Two letters: the one the scan keeps, the later typed. *)
      CheckRefused('M 43 A 31 CT', 'Ambiguous exchange - enter 43A or 31A to resolve');
      (* A check joined to its section counts as one of the two numbers
         only when a bare two-digit number is typed AFTER it (NY4I: "a 99ct
         32 would be ambiguous"; and, at the bench, '42 M W1AW 31CT' is
         serial 42, check 31 -- the base order). *)
      CheckRefused('A 99CT 32', 'Ambiguous exchange - enter 99A or 32A to resolve');
      CheckAccepted('32 A 99CT');
      CheckAccepted('A 32 99CT');
      CheckAccepted('43 M W1AW 31CT');
      CheckAccepted('42 M W1AW 31CT');

      (* WHAT RESOLVES IT. *)
      CheckAccepted('43M W1AW 31 CT');
      CheckAccepted('U123 W1AW 31 CT');
      CheckAccepted('31 W1AW CT M 430');
      CheckAccepted('31 W1AW CT M 232');
      CheckAccepted('12 W1AW CT M 4');
      CheckAccepted('A99CT 32');
      CheckAccepted('A99CT 123');
      CheckAccepted('43 A99 CT');
      CheckAccepted('123 A 99 CT');
      end;
end;

(* NY4I, 2026-10-02 (design 7.10): an out-of-state station works only the
   host state; an in-state station works everyone. *)
procedure TContestParseTests.Test_OutOfStateWorksOnlyTheHostState;
var
   contestObject: TContestBase;
   exch: ContestExchange;
   msg: string;
   ok: boolean;
begin
   BeginTest('Test_OutOfStateWorksOnlyTheHostState');

   contestObject := Make(FLORIDAQSOPARTY, False);
   try
      ResetStub;
      GDomesticKeys := 'ALAC,BAKE';
      GShapeSetsQTH := 'DL';
      exch := NewExch('DL1ABC', 'DL');
      ok := contestObject.ParseReceivedExchange('599 DL', Session(True),
                                                exch, msg);
      CheckFalse(ok, 'out of state, a DX station: refused');
      CheckEquals(Format(SExchangeOutOfStateWorksHostOnly, ['FL']), msg, 'with the reason');

      ResetStub;
      GDomesticKeys := 'ALAC,BAKE';
      GShapeSetsQTH := 'ALAC';
      exch := NewExch('W4ABC', 'K');
      ok := contestObject.ParseReceivedExchange('599 ALAC', Session(True),
                                                exch, msg);
      CheckTrue(ok, 'out of state, a host county: accepted');
      CheckEquals('', msg, 'nothing to say');

      ResetStub;
      GDomesticKeys := 'ALAC,BAKE';
      GShapeSetsQTH := 'ALAC';
      GShapeSetsDomestic := '';
      exch := NewExch('DL1ABC', 'DL');
      exch.DomesticQTH := 'BAKE';
      GShapeSetsQTH := 'DL';
      ok := contestObject.ParseReceivedExchange('599 DL', Session(True),
                                                exch, msg);
      CheckFalse(ok, 'a domestic QTH left from an earlier attempt does not make DX a host county');

      ResetStub;
      GShapeResult := False;
      exch := NewExch('W4ABC', 'K');
      ok := contestObject.ParseReceivedExchange('599 ZZZ', Session(True),
                                                exch, msg);
      CheckFalse(ok, 'a county the shape refused stays refused');
      CheckEquals('', msg, 'with the shape''s own message, not this one');
   finally
      contestObject.Free;
   end;

   contestObject := Make(FLORIDAQSOPARTY, True);
   try
      ResetStub;
      GDomesticKeys := 'ALAC,BAKE';
      GShapeSetsQTH := 'DL';
      exch := NewExch('DL1ABC', 'DL');
      ok := contestObject.ParseReceivedExchange('599 DL', Session(True),
                                                exch, msg);
      CheckTrue(ok, 'in state, a DX station: accepted -- in-state stations work everyone');
   finally
      contestObject.Free;
   end;
end;

(* THE DEFAULT IS THE BASE'S, SO EVERY SINGLE-STATE PARTY HAS IT -- and no
   class overrides it today. A party whose sponsor rules otherwise joins an
   exception list here, in the commit that states the rule.

   EVERY REGISTERED PARTY, by-id ones included (issue #135): the walk is the
   registry's, and a fixed guard asserts it reached two by-id parties. *)
procedure TContestParseTests.Test_EveryStatePartyRefusesAnOutOfStateContact;
var
   parties: TContestIdentityList;
   k: integer;
   station: TStationContext;
   contestObject: TContestBase;
   exch: ContestExchange;
   msg: string;
   ok: boolean;
begin
   BeginTest('Test_EveryStatePartyRefusesAnOutOfStateContact');
   parties := StatePartiesToWalk;
   CheckEquals('', MissingByIdParties(parties),
               'the party walk reached the by-id guard parties (ND, QC)');
   CheckTrue(WalkIncludes(parties, ContestId(ContestHandleOf(FLORIDAQSOPARTY))),
             'and the legacy parties -- Florida among them');
   station := NoStation;
   station.InHostState := False;
   for k := 0 to High(parties) do
      begin
      contestObject := NewContestLike(parties[k], station);
      try
         ResetStub;
         GDomesticKeys := 'HOSTCOUNTY';
         GShapeSetsQTH := 'DX';
         exch := NewExch('DL1ABC', 'DL');
         ok := contestObject.ParseReceivedExchange('599 DX',
                  Session(True), exch, msg);
         CheckFalse(ok, ContestWho(contestObject) + ': out of state, a DX station is refused');
         CheckTrue(msg <> '', ContestWho(contestObject) + ': and the refusal says why');
      finally
         contestObject.Free;
      end;
      end;
end;

procedure TContestParseTests.Test_RussianDXInitialExchangeIsTheOblast;
var
   answer: string;
   c: ContestType;
begin
   BeginTest('Test_RussianDXInitialExchangeIsTheOblast');
   (* Q50, ruled 2026-10-15: one rule, uCallSignRoutines.RussianStationOblast
      -- RussianID of the CTY.DAT country, then GetRussiaOblastID of the call,
      the call as typed. RDA answers too: LOGEDIT's fallback, the rule that
      ran in D7 and here, named it beside the other two. *)
   CheckTrue(GetRussiaOblastID('R1FJL') <> '', 'the control: R1FJL has an oblast to find');
   (* RU3AXMEMORIAL left this set with issue 57 (2026-11-22): its 2025
      exchange is a grid, so no oblast is prefilled. *)
   for c in [RUSSIANDX, RDA] do
      begin
      CheckTrue(ContestIdentity(c).InitialExchangeFromCall('UA3ABC', 'UA', answer),
                string(ContestTypeSA[c]) + ': a Russian station has an answer');
      CheckEquals(GetRussiaOblastID('UA3ABC'), answer,
                  string(ContestTypeSA[c]) + ': its oblast');
      CheckTrue(ContestIdentity(c).InitialExchangeFromCall('UA9ABC', 'UA9', answer),
                string(ContestTypeSA[c]) + ': Asiatic Russia too');
      CheckEquals(GetRussiaOblastID('UA9ABC'), answer,
                  string(ContestTypeSA[c]) + ': with its oblast');
      (* WHAT MOVED: a Russian entity outside UA. The 'UA' test of the M5b
         transcription refused it; the country's RussianID does not. *)
      CheckTrue(ContestIdentity(c).InitialExchangeFromCall('R1FJL', 'R1FJ', answer),
                string(ContestTypeSA[c]) + ': Franz Josef Land is Russian (Q50)');
      if c = RUSSIANDX then
         begin
         (* Q97 (2026-10-22): RDXC rule 7.3 (2027) makes FJL its own oblast,
            FJ -- not the call's "1F" read as St Petersburg. Pinned in full
            by uTestContestRussianRules2026Oct. *)
         CheckEquals('FJ', answer, 'RDXC: Franz Josef Land is FJ (Q97)');
         end
      else
         begin
         CheckEquals(GetRussiaOblastID('R1FJL'), answer,
                     string(ContestTypeSA[c]) + ': and gets the call''s oblast');
         end;
      CheckTrue(ContestIdentity(c).InitialExchangeFromCall('UA3ABC/P', 'UA', answer),
                string(ContestTypeSA[c]) + ': a portable Russian station is Russian');
      CheckEquals('', answer,
                  string(ContestTypeSA[c]) + ': but a call with a slash has no oblast');
      CheckFalse(ContestIdentity(c).InitialExchangeFromCall('DL1ABC', 'DL', answer),
                 string(ContestTypeSA[c]) + ': anybody else, none');
      CheckEquals('', answer, string(ContestTypeSA[c]) + ': and nothing written');
      CheckFalse(ContestIdentity(c).InitialExchangeFromCall('VE3ABC', 'VE', answer),
                 string(ContestTypeSA[c]) + ': and a Canadian, none');
      CheckFalse(ContestIdentity(c).InitialExchangeFromCall('UA3ABC', '', answer),
                 string(ContestTypeSA[c]) + ': a call CTY.DAT does not know, none');
      end;
   CheckFalse(ContestIdentity(WRTC).InitialExchangeFromCall('UA3ABC', 'UA', answer),
              'the base has no answer');
   CheckFalse(ContestIdentity(RFCHAMPIONSHIPCW).InitialExchangeFromCall('UA3ABC', 'UA', answer),
              'the RF Championship has no initial exchange from a call -- LOGEDIT never named it');
end;

(* ---------------------------------------------------------------------------
   THE LIFTED WORD CUTTING
   --------------------------------------------------------------------------- *)

procedure TContestParseTests.Test_SplitExchangeInThree;
var
   a, b, c: Str10;
begin
   BeginTest('Test_SplitExchangeInThree');
   SplitExchangeInThree('', a, b, c);
   CheckEquals('||', string(a) + '|' + string(b) + '|' + string(c), 'nothing');
   SplitExchangeInThree('599', a, b, c);
   CheckEquals('599||', string(a) + '|' + string(b) + '|' + string(c), 'one word');
   SplitExchangeInThree('599 123', a, b, c);
   CheckEquals('599|123|', string(a) + '|' + string(b) + '|' + string(c), 'two');
   SplitExchangeInThree('599 123 LN XX', a, b, c);
   CheckEquals('599|123|LN XX', string(a) + '|' + string(b) + '|' + string(c),
               'the third holds the rest');
   SplitExchangeInThree('599  123', a, b, c);
   CheckEquals('599|123|', string(a) + '|' + string(b) + '|' + string(c), 'blanks between collapse');
   (* LOGSTUFF's quirks, kept: a leading blank makes an empty first word, and
      a first word longer than ten characters is cut at ten and the rest of
      the cut-off word is lost. *)
   SplitExchangeInThree(' 599', a, b, c);
   CheckEquals('|599|', string(a) + '|' + string(b) + '|' + string(c), 'a leading blank');
   SplitExchangeInThree('12345678901 X', a, b, c);
   CheckEquals('1234567890|X|', string(a) + '|' + string(b) + '|' + string(c),
               'a first word over ten characters');
end;

procedure TContestParseTests.Test_SweepstakesWordReading;
var
   f: TSweepstakesFields;

   procedure CheckKind(const aWord: string; aKind: TSweepstakesWordKind);
   var
      scratch: TSweepstakesFields;
   begin
      scratch := Default(TSweepstakesFields);
      CheckTrue(ProcessSweepstakesEntry(Str80(aWord), scratch) = aKind,
                aWord + ': read as ' + IntToStr(Ord(aKind)));
   end;

   procedure CheckAmbiguous(const aText: string; const aFirst, aSecond: string;
                            aPrec: AnsiChar);
   var
      first, second: string;
      prec: AnsiChar;
   begin
      CheckTrue(SweepstakesSerialIsAmbiguous(aText, first, second, prec), aText + ': ambiguous');
      CheckEquals(aFirst + '|' + aSecond + '|' + string(aPrec),
                  first + '|' + second + '|' + string(prec), aText + ': the numbers as typed');
   end;

   procedure CheckNotAmbiguous(const aText: string; const aWhy: string);
   var
      first, second: string;
      prec: AnsiChar;
   begin
      CheckFalse(SweepstakesSerialIsAmbiguous(aText, first, second, prec), aText + ': ' + aWhy);
      CheckEquals('||', first + '|' + second + '|', aText + ': nothing returned');
      CheckTrue(prec = Chr(0), aText + ': no precedence returned');
   end;

begin
   BeginTest('Test_SweepstakesWordReading');
   ScanSweepstakesExchange('123 A 99 CT', f);
   CheckEquals('123|A|99|CT', string(f.Number) + '|' + string(f.Prec) + '|' +
               string(f.Check) + '|' + string(f.Section), 'four words');
   ScanSweepstakesExchange('123A 99CT', f);
   CheckEquals('123|A|99|CT', string(f.Number) + '|' + string(f.Prec) + '|' +
               string(f.Check) + '|' + string(f.Section), 'packed');
   (* A PRECEDENCE, DIGITS AND A SECTION IN ONE WORD (NY4I, 2026-11-04,
      after the bench): the digits are the serial, unless another word can
      only be the serial -- then they are the check. Restored to what it read
      before the ruling's first round ("123 cannot be a check"). *)
   (* FLIPPED AGAIN 2026-11-04 -- NY4I: "the rule was a number next to a
      prec. was the serial, so a99ct would always be serial number 99, so
      the lone 5 would have to be a mal-sent check", and "check will always
      be two digits". The bare number that is not two digits is a bad
      check, never the serial. *)
   ScanSweepstakesExchange('A99CT 123', f);
   CheckEquals('99|A||CT|123', string(f.Number) + '|' + string(f.Prec) + '|' +
               string(f.Check) + '|' + string(f.Section) + '|' + string(f.BadCheck),
               'A99CT 123: serial 99, 123 a mal-sent check');
   ScanSweepstakesExchange('123 A99CT', f);
   CheckEquals('99|A||CT|123', string(f.Number) + '|' + string(f.Prec) + '|' +
               string(f.Check) + '|' + string(f.Section) + '|' + string(f.BadCheck),
               '123 A99CT: the same, typed the other way');
   ScanSweepstakesExchange('A99CT 5', f);
   CheckEquals('99|A||CT|5', string(f.Number) + '|' + string(f.Prec) + '|' +
               string(f.Check) + '|' + string(f.Section) + '|' + string(f.BadCheck),
               'A99CT 5: "the lone 5 would have to be a mal-sent check"');
   ScanSweepstakesExchange('123A9CT', f);
   CheckEquals('123|A||CT|9', string(f.Number) + '|' + string(f.Prec) + '|' +
               string(f.Check) + '|' + string(f.Section) + '|' + string(f.BadCheck),
               '123A9CT: one digit is no check (D7 read check 9C)');
   ScanSweepstakesExchange('43M 123 CT', f);
   CheckEquals('43|M||CT|123', string(f.Number) + '|' + string(f.Prec) + '|' +
               string(f.Check) + '|' + string(f.Section) + '|' + string(f.BadCheck),
               '43M 123 CT: 43 touches the precedence, so 123 is a mal-sent check');
   (* "a99ct 32 would be precedence of a, serial number 99, section of ct
      and check of 32" -- either side. *)
   ScanSweepstakesExchange('A99CT 32', f);
   CheckEquals('99|A|32|CT', string(f.Number) + '|' + string(f.Prec) + '|' +
               string(f.Check) + '|' + string(f.Section), 'A99CT 32: serial 99, check 32');
   ScanSweepstakesExchange('32 A99CT', f);
   CheckEquals('99|A|32|CT', string(f.Number) + '|' + string(f.Prec) + '|' +
               string(f.Check) + '|' + string(f.Section), '32 A99CT: serial 99, check 32');
   ScanSweepstakesExchange('32 U12WCF', f);
   CheckEquals('12|U|32|WCF', string(f.Number) + '|' + string(f.Prec) + '|' +
               string(f.Check) + '|' + string(f.Section), 'U12WCF: a longer section');
   ScanSweepstakesExchange('123 99 CT', f);
   CheckTrue(f.Prec = Chr(0), 'no precedence');
   ScanSweepstakesExchange('123 AB', f);
   CheckTrue(f.Prec = Chr(0), 'AB is a section (Alberta), not a precedence');
   CheckEquals('AB', string(f.Section), 'read as the section');

   (* THE PRECEDENCE BEFORE THE SERIAL, IN ONE WORD (issue #174, TR4W#460:
      "80 WCF U123"). A letter followed by one to four digits and nothing
      else is the precedence and the serial -- two digits included since
      NY4I's ruling of 2026-11-04, below. *)
   ScanSweepstakesExchange('80 WCF U123', f);
   CheckEquals('123|U|80|WCF', string(f.Number) + '|' + string(f.Prec) + '|' +
               string(f.Check) + '|' + string(f.Section), 'U123: precedence, then the serial');
   ScanSweepstakesExchange('U123 80 WCF', f);
   CheckEquals('123|U|80|WCF', string(f.Number) + '|' + string(f.Prec) + '|' +
               string(f.Check) + '|' + string(f.Section), 'U123 typed first');
   ScanSweepstakesExchange('80 WCF A5', f);
   CheckEquals('5|A|80|WCF', string(f.Number) + '|' + string(f.Prec) + '|' +
               string(f.Check) + '|' + string(f.Section), 'A5: a one-digit serial');
   ScanSweepstakesExchange('80 WCF Q1234', f);
   CheckEquals('1234|Q|80|WCF', string(f.Number) + '|' + string(f.Prec) + '|' +
               string(f.Check) + '|' + string(f.Section), 'Q1234: a four-digit serial');
   (* THE ORDER THE OPERATOR HAS ALWAYS TYPED, kept. *)
   ScanSweepstakesExchange('80 WCF 123U', f);
   CheckEquals('123|U|80|WCF', string(f.Number) + '|' + string(f.Prec) + '|' +
               string(f.Check) + '|' + string(f.Section), '123U: the serial, then the precedence');
   (* TWO DIGITS AFTER THE LETTER ARE THE SERIAL TOO -- FLIPPED 2026-11-04
      (NY4I: "The only thing we accept without a space is the
      <serial><precedence>."). They were the precedence and the CHECK. *)
   ScanSweepstakesExchange('80 WCF U12', f);
   CheckEquals('12|U|80|WCF', string(f.Number) + '|' + string(f.Prec) + '|' +
               string(f.Check) + '|' + string(f.Section), 'U12: precedence, then a two-digit serial');
   ScanSweepstakesExchange('80 CT A99', f);
   CheckEquals('99|A|80|CT', string(f.Number) + '|' + string(f.Prec) + '|' +
               string(f.Check) + '|' + string(f.Section), 'A99: precedence, then the serial');
   ScanSweepstakesExchange('M43 80 CT', f);
   CheckEquals('43|M|80|CT', string(f.Number) + '|' + string(f.Prec) + '|' +
               string(f.Check) + '|' + string(f.Section), 'M43 typed first');
   (* A99 with NOTHING after is the serial whatever else is typed: beside
      123 it is the later-typed serial, and nothing supplies a check. *)
   ScanSweepstakesExchange('123 A99 CT', f);
   CheckEquals('99|A||CT', string(f.Number) + '|' + string(f.Prec) + '|' +
               string(f.Check) + '|' + string(f.Section), 'A99 beside 123: the later serial, no check');
   (* A99CT ALONE: serial 99 and no check, so it is refused for the check.
      It was '|A|99|CT' (no serial) before NY4I's rulings, and a section
      with no precedence in their first round. *)
   ScanSweepstakesExchange('A99CT', f);
   CheckEquals('99|A||CT', string(f.Number) + '|' + string(f.Prec) + '|' +
               string(f.Check) + '|' + string(f.Section), 'A99CT alone: the serial, no check');
   (* A CHECK JOINED TO ITS SECTION: the word reading is unchanged. (The
      entry itself is ambiguous now -- see the ambiguity pins below.) *)
   ScanSweepstakesExchange('42 M W1AW 31CT', f);
   CheckEquals('42|M|31|CT', string(f.Number) + '|' + string(f.Prec) + '|' +
               string(f.Check) + '|' + string(f.Section), '31CT: the check and the section');
   ScanSweepstakesExchange('32 A 99CT', f);
   CheckEquals('32|A|99|CT', string(f.Number) + '|' + string(f.Prec) + '|' +
               string(f.Check) + '|' + string(f.Section), '32 A 99CT: serial 32, check 99');
   ScanSweepstakesExchange('A 32 99CT', f);
   CheckEquals('32|A|99|CT', string(f.Number) + '|' + string(f.Prec) + '|' +
               string(f.Check) + '|' + string(f.Section), 'A 32 99CT: serial 32, check 99');
   ScanSweepstakesExchange('43 M 43MI', f);
   CheckEquals('43|M|43|MI', string(f.Number) + '|' + string(f.Prec) + '|' +
               string(f.Check) + '|' + string(f.Section), '43 M 43MI: serial 43, check 43, Michigan');

   (* WHAT READING EACH WORD TOOK (2026-11-04) -- the ambiguity test counts
      these, so every edge of the grammar is pinned here. *)
   CheckKind('43', swBareTwoDigits);
   CheckKind('4', swBareOtherDigits);
   CheckKind('430', swBareOtherDigits);
   CheckKind('1234', swBareOtherDigits);
   CheckKind('12345', swIgnored);
   CheckKind('M', swPrecedenceAlone);
   CheckKind('43M', swSerialThenPrecedence);
   CheckKind('U123', swPrecedenceThenSerial);
   CheckKind('A5', swPrecedenceThenSerial);
   CheckKind('U12', swPrecedenceThenSerial);
   CheckKind('A99', swPrecedenceThenSerial);
   CheckKind('M43', swPrecedenceThenSerial);
   CheckKind('A99CT', swPrecedenceSerialSection);
   CheckKind('U12WCF', swPrecedenceSerialSection);
   CheckKind('123A99CT', swSerialPrecedenceCheckSection);
   CheckKind('31CT', swCheckThenSection);
   CheckKind('99CT', swCheckThenSection);
   CheckKind('43MI', swCheckThenSection);
   CheckKind('4CT', swSection);
   CheckKind('AB', swSection);
   CheckKind('SB', swSection);
   CheckKind('W1AW', swSection);
   CheckKind('m', swSection);

   (* THE AMBIGUITY TEST ITSELF. *)
   CheckAmbiguous('43 M W1AW 31 CT', '43', '31', 'M');
   CheckAmbiguous('31 W1AW CT M 43', '31', '43', 'M');
   CheckAmbiguous('43 M 31 AB', '43', '31', 'M');
   CheckAmbiguous('43 M 31 123456 CT', '43', '31', 'M');
   CheckNotAmbiguous('43M W1AW 31 CT', 'serial joined to the precedence');
   CheckNotAmbiguous('U123 W1AW 31 CT', 'precedence joined to the serial');
   CheckNotAmbiguous('31 W1AW CT M 430', 'a three-digit serial');
   CheckNotAmbiguous('31 W1AW CT M 232', 'a three-digit serial');
   CheckNotAmbiguous('12 W1AW CT M 4', 'a one-digit serial');
   (* A CHECK JOINED TO ITS SECTION COUNTS AS A TWO-DIGIT NUMBER beside a
      standalone precedence ONLY WITH A BARE TWO-DIGIT NUMBER TYPED AFTER IT
      (NY4I: "a 99ct 32 would be ambiguous"). Typed before it, the base
      order reads it: serial, precedence, call, check, section. FLIPPED BACK
      at NY4I's bench: the four below the first were ambiguous for one
      commit. *)
   CheckAmbiguous('A 99CT 32', '99', '32', 'A');
   CheckNotAmbiguous('A 32 99CT', 'the number before the check and section');
   CheckNotAmbiguous('32 A 99CT', 'the number before the check and section');
   CheckNotAmbiguous('43 M W1AW 31CT', 'the base order');
   CheckNotAmbiguous('42 M W1AW 31CT', 'the base order');
   CheckNotAmbiguous('43 M 43MI', 'the base order; MI is Michigan');
   CheckAmbiguous('43 M 31CT 22', '43', '22', 'M');
   (* TWO BARE WORDS STILL DECIDE IT when a third number is joined to a
      section: the two bare ones are named, as before. *)
   CheckAmbiguous('43 M 22 31CT', '43', '22', 'M');
   CheckNotAmbiguous('A99CT 32', 'serial 99 joined to its precedence');
   CheckNotAmbiguous('32 A99CT', 'serial 99 joined to its precedence');
   CheckNotAmbiguous('A99CT 123', 'a three-digit serial');
   CheckNotAmbiguous('43 A99 31 CT', 'the precedence joined to a serial');
   CheckNotAmbiguous('U12 W1AW 80 CT', 'a two-digit serial joined to its precedence');
   CheckNotAmbiguous('43 SB 31 CT', 'SB is a section, not a precedence');
   CheckNotAmbiguous('43 31 CT', 'no precedence -- that refusal is another');
   CheckNotAmbiguous('43 M 31 CT 22', 'three two-digit words');
   CheckNotAmbiguous('43 m 31 CT', 'a lower-case letter is no precedence');
end;

procedure TContestParseTests.Test_IsSingleNonNumericToken;
begin
   BeginTest('Test_IsSingleNonNumericToken');
   CheckTrue(IsSingleNonNumericToken('ARRL'), 'one word');
   CheckTrue(IsSingleNonNumericToken('  DAL  '), 'outer blanks trimmed');
   CheckFalse(IsSingleNonNumericToken('DAL/BAY'), 'a county line is two words');
   CheckFalse(IsSingleNonNumericToken('599 DAL'), 'two words');
   CheckFalse(IsSingleNonNumericToken('8'), 'a number');
end;

(* ---------------------------------------------------------------------------
   FIELD DAY'S DX, AND NC'S COUNTIES
   --------------------------------------------------------------------------- *)

(* NY4I (design Q1, Q25): DX is never an ARRL section -- on the way in either. *)
procedure TContestParseTests.Test_FieldDayImportDXIsNotASection;
var
   temps: TADIFRecordTemps;
   session: TADIFImportSession;
   exch: ContestExchange;
   fd: ContestType;
begin
   BeginTest('Test_FieldDayImportDXIsNotASection');
   FillChar(session, SizeOf(session), 0);
   for fd in [ARRLFIELDDAY, WINTERFIELDDAY] do
      begin
      FillChar(temps, SizeOf(temps), 0);
      exch := NewExch('DL1ABC', 'DL');
      exch.QTHString := 'DX';
      ContestIdentity(fd).ApplyADIFImport(temps, session, exch);
      CheckEquals('DX', string(exch.QTHString), string(ContestTypeSA[fd]) + ': QTH DX stays the QTH');
      CheckEquals('', string(exch.DomesticQTH), string(ContestTypeSA[fd]) + ': and is no section');

      FillChar(temps, SizeOf(temps), 0);
      temps.ARRL_Sect := 'DX';
      exch := NewExch('DL1ABC', 'DL');
      ContestIdentity(fd).ApplyADIFImport(temps, session, exch);
      CheckEquals('DX', string(exch.QTHString), string(ContestTypeSA[fd]) + ': another logger''s ARRL_SECT DX');
      CheckEquals('', string(exch.DomesticQTH), string(ContestTypeSA[fd]) + ': is no section either');

      FillChar(temps, SizeOf(temps), 0);
      temps.ARRL_Sect := 'WCF';
      exch := NewExch('W4ABC', 'K');
      ContestIdentity(fd).ApplyADIFImport(temps, session, exch);
      CheckEquals('WCF', string(exch.DomesticQTH), string(ContestTypeSA[fd]) + ': a section is a section');
      end;
end;

(* EVERY KEY A DOM FILE DECLARES, upper case, in file order -- the reading
   FoundMyStateInDomFile and the matrix apply. *)
function DomFileKeys(const aPath: string): TStringList;
var
   lines: TStringList;
   i: integer;
   key: string;
begin
   Result := TStringList.Create;
   lines := TStringList.Create;
   try
      lines.LoadFromFile(AnsiString(aPath));
      for i := 0 to lines.Count - 1 do
         begin
         key := DomFileLineKey(string(lines[i]));
         if key <> '' then
            begin
            Result.Add(AnsiString(key));
            end;
         end;
   finally
      lines.Free;
   end;
end;

(* THE SPONSOR'S HUNDRED COUNTIES (design Q14, 7.10), from
   https://ncqsoparty.org/wp-content/uploads/2022/11/NCQP_Abbreviations_221121.pdf
   -- the abbreviations NCQP publishes, read 2026-10-02. *)
procedure TContestParseTests.Test_NCCountyFileIsTheSponsorsList;
const
   SPONSOR = 'ALA ALE ALL ANS ASH AVE BEA BER BLA BRU BUN BUR CAB CAL CAM CAR CAS ' +
             'CAT CHA CHE CHO CLA CLE COL CRA CUM CUR DAR DVD DAV DUP DUR EDG FOR ' +
             'FRA GAS GAT GRM GRA GRE GUI HAL HAR HAY HEN HER HOK HYD IRE JAC JOH ' +
             'JON LEE LEN LIN MAC MAD MAR MCD MEC MIT MON MOO NAS NEW NOR ONS ORA ' +
             'PAM PAS PEN PEQ PER PIT POL RAN RIC ROB ROC ROW RUT SAM SCO STA STO ' +
             'SUR SWA TRA TYR UNI VAN WAK WAR WAS WAT WAY WLK WIL YAD YAN';
var
   keys: TStringList;
   expected: TStringList;
   i: integer;
begin
   BeginTest('Test_NCCountyFileIsTheSponsorsList');
   expected := TStringList.Create;
   keys := DomFileKeys(ShippedDomDir + ContestIdentity(NCQSOPARTY).DomesticFileName + '.dom');
   try
      expected.Delimiter := ' ';
      expected.DelimitedText := AnsiString(SPONSOR);
      CheckEquals(100, expected.Count, 'the sponsor lists a hundred');
      CheckEquals(100, keys.Count, 'nc_cty.dom declares a hundred keys');
      expected.Sort;
      keys.Sort;
      for i := 0 to expected.Count - 1 do
         begin
         if i < keys.Count then
            begin
            CheckEquals(string(expected[i]), string(keys[i]), 'county ' + IntToStr(i + 1));
            end;
         end;
   finally
      keys.Free;
      expected.Free;
   end;
end;

(* A PARTY'S COUNTY FILE IS COUNTIES. It is what an out-of-state station
   loads, so whatever else it declared -- NC's pulled in the fifty states with
   an INCLUDE and listed DC and the provinces -- an out-of-state station could
   work, and a station from there counted as "in state". No county file
   includes another; the in-state file is where the rest belongs.

   WHAT IS CHECKED is that no line begins INCLUDE -- the shape NC's took. A
   county file listing a non-county key outright is not caught here.

   EVERY REGISTERED PARTY, by-id ones included (issue #135): until then this
   walked the frozen ContestType enum, so no by-id party's county file was
   ever read. A fixed guard asserts the walk reached two by-id parties. *)
procedure TContestParseTests.Test_EveryPartyCountyFileHoldsOnlyCounties;
var
   parties: TContestIdentityList;
   k: integer;
   party: TContestBase;
   lines: TStringList;
   i: integer;
   path: string;
begin
   BeginTest('Test_EveryPartyCountyFileHoldsOnlyCounties');
   parties := StatePartiesToWalk;
   CheckEquals('', MissingByIdParties(parties),
               'the party walk reached the by-id guard parties (ND, QC)');
   CheckTrue(WalkIncludes(parties, ContestId(ContestHandleOf(NCQSOPARTY))),
             'and the legacy parties -- North Carolina among them');
   for k := 0 to High(parties) do
      begin
      party := parties[k];
      path := ShippedDomDir + party.DomesticFileName + '.dom';
      CheckTrue(FileExists(path), ContestWho(party) + ': its county file ships');
      if not FileExists(path) then
         begin
         Continue;
         end;
      lines := TStringList.Create;
      try
         lines.LoadFromFile(AnsiString(path));
         for i := 0 to lines.Count - 1 do
            begin
            CheckFalse(Pos('INCLUDE', UpperCase(Trim(string(lines[i])))) = 1,
                       ContestWho(party) + ': ' + party.DomesticFileName +
                       '.dom line ' + IntToStr(i + 1) + ' includes another file');
            end;
      finally
         lines.Free;
      end;
      end;
end;

procedure TContestParseTests.RunAllTests;
begin
   Test_BaseParsesTheContestsFormat;
   Test_RACVE0SendsASerial;
   Test_PCCLettersAreAQTH;
   Test_ArktikaDigitsAreASerial;
   Test_LABREPYSendsAState;
   Test_UA4WQTHIsTheDomesticQTH;
   Test_IARUSocietyGetsItsZone;
   Test_UKEIStationMustSendTwoWords;
   Test_SACLogsARussianStationUncredited;
   Test_SweepstakesNamesAMissingPrecedence;
   Test_SweepstakesRefusesAnAmbiguousSerial;
   Test_OutOfStateWorksOnlyTheHostState;
   Test_EveryStatePartyRefusesAnOutOfStateContact;
   Test_RussianDXInitialExchangeIsTheOblast;
   Test_SplitExchangeInThree;
   Test_SweepstakesWordReading;
   Test_IsSingleNonNumericToken;
   Test_FieldDayImportDXIsNotASection;
   Test_NCCountyFileIsTheSponsorsList;
   Test_EveryPartyCountyFileHoldsOnlyCounties;
end;

end.
