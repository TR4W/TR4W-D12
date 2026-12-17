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

(* AN INVALID EXCHANGE VALUE IS REFUSED -- issue #467, 2026-12-15.

  WRT accepted `IA TED` (state TED) for months: it stated no domestic country
  and no domestic file, so nothing was ever checked, and its test entered
  only VALID exchanges. D7 had the same gap. NY4I: "entering an exchange
  should have revealed this issue." This suite enters an INVALID one.

  FOR EVERY REGISTERED CONTEST WHOSE EXCHANGE CARRIES A DOMESTIC LOCATION VALUE (SECTION, STATE, COUNTY, GRID, PARK)
  (ExchangeCarriesDomesticQTH), through the REAL engine (MainUnit.
  ParametersOkay, the contest's domestic countries from its own
  DescribeSession and its own domestic file loaded, as FoundContest does):

    1. a call the engine calls DOMESTIC for the contest (ZoneCont.
       DomesticCountryCall over the countries the contest states);
    2. a band and mode the contest uses;
    3. THE SHAPE, FROM THE CONTEST'S OWN DECLARED FIELDS
       (ContestReceivedExchangeFields): one token per declared field (the
       table at DeclaredFieldTokens), the value under test last, and the
       ORDERS of those tokens tried in turn (at most MOST_ORDERS). The first
       order the engine ACCEPTS with a VALID value (an alias of the
       contest's own top .dom file that the loaded table knows; FL/CT/ON for
       a contest with no file) AND where that value landed in the record is
       the shape -- the engine's, built from what the contest says it
       receives;
    4. the same order with an INVALID value, one the loaded table does not
       hold -- and the outcome is ACCEPTED or REFUSED.

  WHY THE DECLARED FIELDS (2026-12-15): the first version tried generic
  templates ('TOM %Q', '%R %Q', ...) and kept the first the engine accepted.
  For ARRL 160 that was 'TOM XQZ' -- a name and a word -- although the
  sponsor's exchange is RST + ARRL/RAC section, so the row proved little. A
  contest that declares NO field still falls back to those templates, and
  its printed line says so, so no contest silently loses coverage. A
  declared field with no token here is UNBUILT ("declared field <name> has
  no test token"), never guessed.

  No shape found is UNBUILT (reported, never guessed either way).

  INCLUDES AND STATION KINDS (2026-12-15, second pass). The valid values
  follow the .dom file's INCLUDE FILE lines (arrl10.dom and s49p13.dom are
  nothing else; the first pass offered them no value). Where the declared
  set is not accepted from the measured station, every order with ONE
  declared field left out is tried next, and the line names the field left
  out: a contest declares the union of what it receives, and ARRL 10 reads
  RST + state from a W/VE/XE call but RST + serial from a DX one. The
  verdict is the first domestic call's (the stated country it came from is
  printed); each further stated domestic country's call is entered with
  the same valid and invalid exchange, and a DX call with every declared
  field but the value -- both REPORTED in the line, never asserted.

  PER-CONTEST SAMPLES (2026-12-16, CONTEST_SAMPLES). Seven contests came out
  UNBUILT on 2026-12-15 because the generic set-up offered them nothing they
  could accept: the value is a district, an island or a grid with no file to
  draw aliases from (RSGB IOTA, TOEC), the file is named in
  DescribeSession rather than DomesticFileName (NEQP), the location value is
  received only by a DX entrant (ARRL DX), or the domestic countries come
  from FoundContest's QSO-party head (Virginia). The RDAC was the seventh
  until 2026-12-16, when rda.dom became its domestic file (NY4I): the generic
  set-up draws its values from that file now, so it has no sample. Each
  sample states the
  entrant country, the domestic countries, the file, the call and the valid
  values its rule gives, with the rule; the line prints it. It changes the
  session only, never the contest, and no pin moves without a run.

  THE PIN, PINNED_CONTESTS, is keyed by CLASS NAME (exactly what the class
  declares; a by-id contest has no ContestType member to key on), one entry
  per selected contest, each with a verdict and a one-line reason:

    R  -- must REFUSE (a built shape, the invalid value refused);
    A  -- ACCEPTS BY DESIGN (the exchange may carry something that is no
          location value);
    G  -- a GAP: accepts, and NY4I has to rule (#467). Kept so the suite is
          green; a fix that makes it refuse FAILS here until the entry moves;
    S  -- SKIPPED: not determined by reading. Driven anyway, the outcome
          written to the console (`[#467]` lines) and NOT asserted, so one
          run classifies it.

  It FAILS for a selected contest with no entry (a new contest must be
  classified), for an entry naming no registered class (the list cannot go
  stale), for an R that accepts or is unbuilt, and for an A or G that now
  refuses or is unbuilt. The classification and its reasoning are
  docs/CONTEST_QTH_REFUSAL_AUDIT.md. *)
unit uTestInvalidQTHRefused;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TInvalidQTHRefusedTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_EveryQTHContestRefusesAnInvalidQTH;
   end;

implementation

uses
   Classes,
   SysUtils,
   VC,
   uExchangeFields,
   uSettingsModel,
   uMults,
   uAppPaths,
   (* ResolveDomInclude, MAX_DOM_INCLUDE_DEPTH -- the engine's include rule. *)
   uDomInclude,
   uContestBase,
   uContestFactory,
   uContestRegistry,
   uTestContestObjects,
   uTestRegisteredContests,
   uTestShippedDom,
   ZoneCont,
   LogDupe,
   LogDom,
   LogWind,
   LogStuff,
   PostUnit,
   MainUnit,
   (* SetUpSession, RestoreSession, LoadCountryFile -- the engine entry
      harness. LAST, so its names win. *)
   uTestEngineEntry;

type
   TQTHOutcome = (qoUnbuilt, qoRefused, qoAccepted);

const
   (* ClassName|verdict|reason -- see the header. Derived BY READING the
      code on 2026-12-15, never by a run; the first run of this suite is what
      confirms it, and an S moves to R, A or G on that run's evidence. *)
   PINNED_CONTESTS: array[0..113] of string = (
      (* R: an existing real-engine test already shows the refusal. *)
      'TContestWRT|R|checks naqp.dom since 2026-12-15 (uTestContestWRT: TED XX refused)',
      'TContestNAQPCW|R|same parser as WRT, counts the state from its domestic file',
      'TContestNAQPSSB|R|same parser as WRT, counts the state from its domestic file',
      'TContestNAQPRTTY|R|same parser as WRT, counts the state from its domestic file',
      'TContestARRLSSCW|R|an unknown section is refused (uTestExchangeWordOrder)',
      'TContestARRLSSSSB|R|an unknown section is refused (uTestExchangeWordOrder)',
      'TContestARRLFieldDay|R|Invalid ARRL Section (uTestFieldDaySectionRefusal)',
      'TContestWinterFieldDay|R|Invalid ARRL Section (uTestFieldDaySectionRefusal)',
      (* CWOPS MOVED FROM A TO R (NY4I's rulings, 2026-12-16): still no
         domestic file, but its own ParseReceivedExchange now refuses a word
         that is no state, province, DX prefix or member number
         (uTestContestCWOps). Unverified by a run when moved. *)
      'TContestCWOps|R|name + member number, or name + state, province or DX prefix; any other word refused (uTestContestCWOps)',
      (* S: not determined by reading. *)
      'TContestALRSUA1DZCup|S|not determined by reading',
      'TContestARIDX|S|not determined by reading',
      'TContestARRL10|S|not determined by reading',
      'TContestARRL160|S|not determined by reading',
      'TContestARRLDXCW|S|not determined by reading (station decides the exchange)',
      'TContestARRLDXPhone|S|not determined by reading (station decides the exchange)',
      'TContestARRLRTTYRoundup|S|not determined by reading',
      'TContestAlabamaQP|S|not determined by reading',
      'TContestArizonaQP|S|not determined by reading',
      'TContestArkansasQP|S|not determined by reading',
      'TContestArktikaSpring|S|not determined by reading',
      'TContestAtlanticCanadaQP|S|not determined by reading',
      'TContestBritishColumbiaQP|S|not determined by reading',
      'TContestCIS|S|not determined by reading',
      'TContestCQ160CW|S|not determined by reading',
      'TContestCQ160SSB|S|not determined by reading',
      'TContestCQIR|S|not determined by reading',
      'TContestCQWWRTTY|S|not determined by reading',
      'TContestCaliforniaQP|S|not determined by reading',
      'TContestCanadaDay|S|not determined by reading',
      'TContestCanadaWinter|S|not determined by reading',
      'TContestCanadianPrairiesQP|S|not determined by reading',
      'TContestColoradoQP|S|not determined by reading',
      'TContestCroatian|S|not determined by reading',
      'TContestDARC10M|S|not determined by reading',
      'TContestDARCXmas|S|not determined by reading',
      'TContestDelawareQP|S|not determined by reading',
      'TContestEUDX|S|not determined by reading',
      'TContestFloridaQP|S|not determined by reading',
      'TContestGagarinCup|S|not determined by reading',
      'TContestGeorgiaQP|S|not determined by reading',
      'TContestHADX|S|not determined by reading',
      'TContestHawaiiQP|S|not determined by reading',
      'TContestHelvetia|S|not determined by reading',
      'TContestIN7QPNE|S|not determined by reading',
      'TContestIRTS|S|not determined by reading',
      'TContestIdahoQP|S|not determined by reading',
      'TContestIllinoisQP|S|not determined by reading',
      'TContestIndianaQP|S|not determined by reading',
      'TContestInternetSprint|S|not determined by reading',
      'TContestIowaQP|S|not determined by reading',
      'TContestKCJ|S|not determined by reading',
      'TContestKansasQP|S|not determined by reading',
      'TContestKentuckyQP|S|not determined by reading',
      'TContestKingOfSpainCW|S|not determined by reading',
      'TContestKingOfSpainSSB|S|not determined by reading',
      'TContestLABRE|S|not determined by reading',
      'TContestLZDX|S|not determined by reading',
      'TContestLocustQP|S|not determined by reading',
      'TContestLouisianaQP|S|not determined by reading',
      'TContestMichiganQP|S|not determined by reading',
      'TContestMinnesotaQP|S|not determined by reading',
      'TContestMississippiQP|S|not determined by reading',
      'TContestMissouriQP|S|not determined by reading',
      'TContestNASprintCW|S|not determined by reading',
      'TContestNASprintRTTY|S|not determined by reading',
      'TContestNCCCSprint|S|not determined by reading',
      'TContestNRAUBalticCW|S|not determined by reading',
      'TContestNRAUBalticSSB|S|not determined by reading',
      'TContestNebraskaQP|S|not determined by reading',
      'TContestNewEnglandQP|S|not determined by reading',
      'TContestNewHampshireQP|S|not determined by reading',
      'TContestNewJerseyQP|S|not determined by reading',
      'TContestNewMexicoQP|S|not determined by reading',
      'TContestNewYorkQP|S|not determined by reading',
      'TContestNorthCarolinaQP|S|not determined by reading',
      'TContestNorthDakotaQP|S|not determined by reading',
      'TContestOKDX|S|not determined by reading',
      'TContestOKOMSSB|S|not determined by reading',
      'TContestOhioQP|S|not determined by reading',
      'TContestOklahomaQP|S|not determined by reading',
      'TContestOntarioQP|S|not determined by reading',
      'TContestPACC|S|not determined by reading',
      (* TContestPCC LEFT this list on 2026-12-16 (log schema 17): its
         exchange carries no location value any more -- the member's mark is
         ContestExchange.RcvdIsClubMember. *)
      'TContestPennsylvaniaQP|S|not determined by reading',
      'TContestQuebecQP|S|not determined by reading',
      'TContestRDA|S|not determined by reading',
      'TContestRSGB18|S|not determined by reading',
      'TContestRSGBIOTA|S|not determined by reading',
      'TContestRusWWDigi|S|not determined by reading',
      'TContestRussianDX|S|not determined by reading',
      'TContestSPDX|S|not determined by reading',
      'TContestSST|S|not determined by reading',
      'TContestSevenQP|S|not determined by reading',
      'TContestSouthCarolinaQP|S|not determined by reading',
      'TContestSouthDakotaQP|S|not determined by reading',
      'TContestSprintSSB|S|not determined by reading',
      'TContestTOEC|S|not determined by reading',
      'TContestTennesseeQP|S|not determined by reading',
      'TContestTexasQP|S|not determined by reading',
      'TContestUBACW|S|not determined by reading',
      'TContestUBASSB|S|not determined by reading',
      'TContestUKEI|S|not determined by reading',
      'TContestUNDX|S|not determined by reading',
      'TContestURCDXRTTY|S|not determined by reading',
      'TContestUkraineChampionship|S|not determined by reading',
      'TContestUkrainianDX|S|not determined by reading',
      'TContestUralCup|S|not determined by reading',
      'TContestVermontQP|S|not determined by reading',
      'TContestVirginiaQP|S|not determined by reading',
      'TContestWAG|S|not determined by reading',
      'TContestWashingtonSalmonRun|S|not determined by reading',
      'TContestWestVirginiaQP|S|not determined by reading',
      'TContestWisconsinQP|S|not determined by reading',
      'TContestYODX|S|not determined by reading',
      'TContestYUDX|S|not determined by reading'
      );

   (* THE FALLBACK SHAPES, for a contest that declares NO received field, in
      order. %R is the mode's report (599, or 59 on Phone) and %Q the value.
      The serial in the Sweepstakes shape is three digits on purpose: two
      bare two-digit numbers beside a lone precedence are refused as an
      ambiguous serial. *)
   EXCHANGE_TEMPLATES: array[0..10] of string = (
      'TOM %Q',
      '%R %Q',
      '%R 12 %Q',
      '12 %Q',
      '12 TOM %Q',
      '123 A 72 %Q',
      '2A %Q',
      (* Winter Field Day's class (uTestFieldDaySectionRefusal). *)
      '2O %Q',
      '%R 5 %Q',
      '%R TOM %Q',
      (* LAST: a lone word may be read as a name, not a location value. *)
      '%Q'
      );

   (* The invalid values, the first one the loaded table does not hold. *)
   INVALID_QTHS: array[0..2] of string = ('XQZ', 'QZXQ', 'ZQXZ');

   (* The valid values a contest with no domestic file is offered. *)
   FALLBACK_QTHS: array[0..2] of string = ('FL', 'CT', 'ON');

   (* How many aliases of the top .dom file are offered as the valid value. *)
   MOST_CONTROL_QTHS = 25;

   (* A DECLARED SHAPE'S BUDGET: at most MOST_ORDERS token orders, each tried
      with the first MOST_CONTROLS_PER_ORDER valid values -- so one contest
      costs at most 600 ParametersOkay calls per class token (a contest
      declaring ClassEI tries each of CLASS_TOKENS). Five tokens (four fields and
      the value) is 120 orders, every one tried. The fallback templates keep
      the full MOST_CONTROL_QTHS. *)
   MOST_ORDERS = 120;
   MOST_CONTROLS_PER_ORDER = 5;

   (* THE CLASS TOKENS, for a contest that declares ClassEI: ARRL Field Day's
      2A, then Winter Field Day's 2O (uTestFieldDaySectionRefusal). Each adds
      its own set of orders. *)
   CLASS_TOKENS: array[0..1] of string = ('2A', '2O');

   (* THE PER-CONTEST SAMPLES (#467, 2026-12-16) -- for the six contests (the RDAC was the seventh: see the header) the
      generic set-up could not measure (UNBUILT in the 2026-12-15 run: every
      value offered was refused, so nothing was learned). Each entry is

        ClassName|MY COUNTRY|domestic countries|dom file|call|valid values|why

      and an empty field keeps the generic answer: the session's K, the
      countries the contest's DescribeSession states, its DomesticFileName,
      the first domestic call, the file's aliases (FALLBACK_QTHS without one).
      The invalid value is still the first of INVALID_QTHS. A sample changes
      only the SESSION the contest is measured in, never the contest; the
      verdicts in PINNED_CONTESTS stay as they are until a run moves them.
      The 'why' is the rule the sample is built from, and is printed. *)
   SAMPLE_MY_COUNTRY = 1;
   SAMPLE_COUNTRIES = 2;
   SAMPLE_DOM_FILE = 3;
   SAMPLE_CALL = 4;
   SAMPLE_VALUES = 5;
   SAMPLE_WHY = 6;
   CONTEST_SAMPLES: array[0..5] of string = (
      (* ARRL DX: a W/VE entrant receives RST + POWER, which is no location
         value (TContestARRLDXBase.ExchangeCarriesDomesticQTH is False there).
         The location value is what a DX entrant receives, and that entrant
         loads S48P14DC (DescribeSession, UsesDomesticFile). *)
      'TContestARRLDXCW|DL||s48p14dc.dom|K1ABC|CT,ON|' +
         'ARRL DX rules 4.2.1: W/VE stations send a signal report and their state or province; ' +
         'measured at a DX entrant (MY COUNTRY DL), whose session loads S48P14DC',
      'TContestARRLDXPhone|DL||s48p14dc.dom|K1ABC|CT,ON|' +
         'ARRL DX rules 4.2.1: W/VE stations send a signal report and their state or province; ' +
         'measured at a DX entrant (MY COUNTRY DL), whose session loads S48P14DC',
      (* NEQP names its file in DescribeSession, not DomesticFileName. *)
      'TContestNewEnglandQP|||neqso.dom|K1ABC||' +
         'an entrant outside New England (no MY STATE) loads NEQSO (DescribeSession) and receives ' +
         'RST + a New England county, state first (CTCAP)',
      (* No list: ReadIOTAReference checks the shape only. *)
      'TContestRSGBIOTA||||G4ABC|EU005,EU115|' +
         'an island station sends RST + serial + its IOTA reference, continent and number ' +
         '(ReadIOTAReference: EU005 or EU-005); no island list is loaded',
      (* No list: GridFieldKey checks the shape only. *)
      'TContestTOEC||||K1ABC|FN42,JO65|' +
         'RST + a four-character grid square, the multiplier its two-letter field ' +
         '(GridFieldKey); no grid list',
      (* FoundContest's QSO-party head adds K, VE, KH6 and KL (Add_KVEKH6KL);
         this party's DescribeSession states none, so without them K1ABC is DX
         and the parser stores its country, never the county. *)
      'TContestVirginiaQP||K,VE,KH6,KL||K1ABC||' +
         '2026 VAQP rules: QSO number + Virginia County or Independent City from VA stations; ' +
         'out of state, a va_cty county; countries as the QSO-party head adds them'
      );

(* ---------------------------------------------------------------------------
   THE PIN
   --------------------------------------------------------------------------- *)

function PinField(const aEntry: string; aIndex: integer): string;
var
   rest: string;
   bar: integer;
   i: integer;
begin
   rest := aEntry;
   for i := 0 to aIndex - 1 do
      begin
      bar := Pos('|', rest);
      if bar = 0 then
         begin
         rest := '';
         end
      else
         begin
         rest := Copy(rest, bar + 1, Length(rest));
         end;
      end;
   bar := Pos('|', rest);
   if bar = 0 then
      begin
      Result := rest;
      end
   else
      begin
      Result := Copy(rest, 1, bar - 1);
      end;
end;

(* The index of aClassName's entry, or -1. *)
function PinIndexOf(const aClassName: string): integer;
var
   i: integer;
begin
   Result := -1;
   for i := Low(PINNED_CONTESTS) to High(PINNED_CONTESTS) do
      begin
      if PinField(PINNED_CONTESTS[i], 0) = aClassName then
         begin
         Result := i;
         end;
      end;
end;

(* The index of aClassName's CONTEST_SAMPLES entry, or -1. *)
function SampleIndexOf(const aClassName: string): integer;
var
   i: integer;
begin
   Result := -1;
   for i := Low(CONTEST_SAMPLES) to High(CONTEST_SAMPLES) do
      begin
      if PinField(CONTEST_SAMPLES[i], 0) = aClassName then
         begin
         Result := i;
         end;
      end;
end;

(* One field of aClassName's sample, '' when it has none (or no entry). *)
function SampleField(aSample: integer; aIndex: integer): string;
begin
   Result := '';
   if aSample >= 0 then
      begin
      Result := PinField(CONTEST_SAMPLES[aSample], aIndex);
      end;
end;

(* A comma-separated sample field as a list, the caller's to free. *)
function CommaList(const aText: string): TStringList;
begin
   Result := TStringList.Create;
   Result.StrictDelimiter := True;
   Result.Delimiter := ',';
   Result.DelimitedText := AnsiString(aText);
end;

(* ---------------------------------------------------------------------------
   THE SESSION A CONTEST SETS UP
   --------------------------------------------------------------------------- *)

type
   TCountryIds = array of string;

function StatedDomesticCountries(aContest: TContestBase): TCountryIds;
var
   session: TSessionDefaults;
   i: integer;
begin
   Result := nil;
   session := TSessionDefaults.Create;
   try
      aContest.DescribeSession(NoStation, session);
      SetLength(Result, session.DomesticCountryCount);
      for i := 0 to session.DomesticCountryCount - 1 do
         begin
         Result[i] := session.DomesticCountry(i);
         end;
   finally
      session.Free;
   end;
end;

(* A call in the country aId names: the id with a digit and a suffix (K ->
   K1ABC, VE -> VE1ABC), or with a suffix alone when it already ends in a
   digit (KH6 -> KH6ABC). The caller asks the engine whether it is
   domestic. *)
function CallInCountry(const aId: string): string;
begin
   if (aId <> '') and CharInSet(aId[Length(aId)], ['0'..'9']) then
      begin
      Result := aId + 'ABC';
      end
   else
      begin
      Result := aId + '1ABC';
      end;
end;

(* ONE CALL PER STATED COUNTRY the engine calls domestic, in the stated
   order, each as 'call=country' (Names/ValueFromIndex); empty when none is.
   The first is the call the verdict is measured with; the rest are the
   other domestic station kinds, reported alongside (#467). *)
function DomesticCalls(const aCountries: TCountryIds): TStringList;
var
   i: integer;
   call: string;
begin
   Result := TStringList.Create;
   for i := 0 to High(aCountries) do
      begin
      call := CallInCountry(aCountries[i]);
      if (Result.IndexOfName(call) < 0) and DomesticCountryCall(CallString(call)) then
         begin
         Result.Add(call + '=' + aCountries[i]);
         end;
      end;
end;

(* A band and mode the contest uses: the first mode of CW, Phone, Digital
   and the first band of 20, 40, 80, 15, 10, 160 m. False when none. *)
function PickBandAndMode(aContest: TContestBase; out aBand: BandType;
                         out aMode: ModeType): boolean;
const
   BANDS: array[0..5] of BandType = (Band20, Band40, Band80, Band15, Band10, Band160);
   MODES: array[0..2] of ModeType = (CW, Phone, Digital);
   EXT_MODES: array[0..2] of ExtendedModeType = (eCW, eSSB, eRTTY);
var
   b: integer;
   m: integer;
begin
   Result := False;
   aBand := Band20;
   aMode := CW;
   for m := 0 to High(MODES) do
      begin
      for b := 0 to High(BANDS) do
         begin
         if (not Result)                               and
            aContest.UsesMode(MODES[m], EXT_MODES[m])  and
            aContest.UsesBand(BANDS[b])                then
            begin
            aBand := BANDS[b];
            aMode := MODES[m];
            Result := True;
            end;
         end;
      end;
end;

function FrequencyOf(aBand: BandType; aMode: ModeType): integer;
begin
   case aBand of
      Band160:
         begin
         Result := 1830000;
         end;
      Band80:
         begin
         Result := 3530000;
         end;
      Band40:
         begin
         Result := 7030000;
         end;
      Band15:
         begin
         Result := 21030000;
         end;
      Band10:
         begin
         Result := 28030000;
         end;
   else
      begin
      Result := 14030000;
      end;
   end;
   if aMode = Phone then
      begin
      Result := Result + 220000;
      end
   else if aMode = Digital then
      begin
      Result := Result + 50000;
      end;
end;

(* THE ALIASES OF ONE .dom FILE, aPath, into aResult -- its INCLUDE FILE
   lines followed IN PLACE, in file order, as the loader reads them (#467,
   2026-12-15: arrl10.dom and s49p13.dom are nothing BUT includes, and the
   first version skipped include lines, so it offered no value at all). The
   include line is recognised by uTestShippedDom.DomIncludeName (EnumDOMFILE's
   reading, the one SetUpSession's load uses) and resolved by the engine's own
   uDomInclude.ResolveDomInclude (beside the including file, then the shipped
   dom folder; any case). Nesting stops at the engine's MAX_DOM_INCLUDE_DEPTH,
   a file already read (aVisited, by upper-cased path) is not read again, and
   an include that resolves to nothing is skipped -- SetUpSession's load has
   already raised for a missing shipped file. *)
procedure AddControlQTHsOfFile(const aPath: string; aDepth: integer;
                               aVisited: TStringList; aResult: TStringList);
var
   lines: TStringList;
   aliases: TStringList;
   equals: integer;
   i: integer;
   k: integer;
   alias: string;
   included: string;
   includedPath: string;
   tried: string;
begin
   if (aDepth > MAX_DOM_INCLUDE_DEPTH)                 or
      (not FileExists(aPath))                          or
      (aVisited.IndexOf(UpperCase(aPath)) >= 0)        then
      begin
      Exit;
      end;
   aVisited.Add(UpperCase(aPath));
   lines := TStringList.Create;
   aliases := TStringList.Create;
   try
      lines.LoadFromFile(AnsiString(aPath));
      i := 0;
      while (i < lines.Count) and (aResult.Count < MOST_CONTROL_QTHS) do
         begin
         included := DomIncludeName(lines[i]);
         equals := Pos('=', lines[i]);
         if included <> '' then
            begin
            includedPath := ResolveDomInclude(aPath, included, tried);
            if includedPath <> '' then
               begin
               AddControlQTHsOfFile(includedPath, aDepth + 1, aVisited, aResult);
               end;
            end
         else if equals > 0 then
            begin
            aliases.CommaText := '';
            aliases.StrictDelimiter := True;
            aliases.Delimiter := ',';
            aliases.DelimitedText := Copy(lines[i], equals + 1, Length(lines[i]));
            for k := 0 to aliases.Count - 1 do
               begin
               alias := UpperCase(Trim(aliases[k]));
               if (alias <> '')                       and
                  (Pos(' ', alias) = 0)               and
                  (aResult.IndexOf(alias) < 0)        and
                  (aResult.Count < MOST_CONTROL_QTHS) and
                  DomQTHTable.HasPrefix(alias)        then
                  begin
                  aResult.Add(alias);
                  end;
               end;
            end;
         Inc(i);
         end;
   finally
      aliases.Free;
      lines.Free;
   end;
end;

(* The valid values offered: aliases of the contest's .dom file, its INCLUDE
   FILEs followed (AddControlQTHsOfFile; the text after '=' of each entry
   line, comma-separated, no blank inside) that the loaded table knows, in
   file order, at most MOST_CONTROL_QTHS; the fallback list when the contest
   names no file. *)
function ControlQTHs(const aDomFile: string): TStringList;
var
   visited: TStringList;
   i: integer;
begin
   Result := TStringList.Create;
   if aDomFile = '' then
      begin
      for i := Low(FALLBACK_QTHS) to High(FALLBACK_QTHS) do
         begin
         Result.Add(FALLBACK_QTHS[i]);
         end;
      Exit;
      end;
   visited := TStringList.Create;
   try
      AddControlQTHsOfFile(ExistingDataFile(ShippedDomDir + aDomFile), 0, visited, Result);
   finally
      visited.Free;
   end;
end;

function FillTemplate(const aTemplate: string; aMode: ModeType; const aQTH: string): string;
var
   report: string;
begin
   if aMode = Phone then
      begin
      report := '59';
      end
   else
      begin
      report := '599';
      end;
   Result := StringReplace(aTemplate, '%R', report, [rfReplaceAll]);
   Result := StringReplace(Result, '%Q', aQTH, [rfReplaceAll]);
end;

(* THE DECLARED FIELDS AS TEXT, '+'-joined in the record's order ('RST+QTH');
   'none' when nothing is declared. *)
function DeclaredFieldsText(const aFields: ExchangeInformationRecord): string;
begin
   Result := StringReplace(ExchangeFieldsText(aFields), ' ', '+', [rfReplaceAll]);
   if Result = '' then
      begin
      Result := 'none';
      end;
end;

(* ONE TOKEN PER DECLARED FIELD, in a typical on-air order, the value under
   test (%Q) last; %R is the mode's report (FillTemplate). Adds to aTokens and
   answers '' -- or the name of the first declared field with no token, and
   then the caller reports the contest UNBUILT rather than guess.

     RST 599 (59 on Phone)   QSONumber 123   Name TOM      Chapter 42
     ClassEI aClassToken     Precedence A    Check 72      Power 100
     Age 25                  Zone 05         TenTenNum 12345

   The class is the caller's: CLASS_TOKENS, one set of orders per class,
   because each Field Day takes its own letters (ARRL A-F, Winter I/O/H/M --
   their ValidateClass).

   The serial is three digits on purpose: a lone two-digit pair beside a
   precedence is refused as an ambiguous serial. The chapter is a number of
   two or three digits, or AL (LOGSTUFF.
   ProcessQSONumberNameChapterAndQTHExchange). FOCNumber, Kids, RandomChars
   and ZoneOrSociety have no token: none is in a domestic-value exchange
   today, by reading. The value is appended whether or not QTH is declared:
   the contest was selected because its exchange carries a domestic value. *)
function DeclaredFieldTokens(const aFields: ExchangeInformationRecord;
                             const aClassToken: string; aTokens: TStrings): string;
begin
   Result := '';
   if aFields.FOCNumber then
      begin
      Result := 'FOCNumber';
      Exit;
      end;
   if aFields.Kids then
      begin
      Result := 'Kids';
      Exit;
      end;
   if aFields.RandomChars then
      begin
      Result := 'RandomChars';
      Exit;
      end;
   if aFields.ZoneOrSociety then
      begin
      Result := 'ZoneOrSociety';
      Exit;
      end;
   if aFields.RST then
      begin
      aTokens.Add('%R');
      end;
   if aFields.QSONumber then
      begin
      aTokens.Add('123');
      end;
   if aFields.Name then
      begin
      aTokens.Add('TOM');
      end;
   if aFields.Chapter then
      begin
      aTokens.Add('42');
      end;
   if aFields.ClassEI then
      begin
      aTokens.Add(aClassToken);
      end;
   if aFields.Precedence then
      begin
      aTokens.Add('A');
      end;
   if aFields.Check then
      begin
      aTokens.Add('72');
      end;
   if aFields.Power then
      begin
      aTokens.Add('100');
      end;
   if aFields.Age then
      begin
      aTokens.Add('25');
      end;
   if aFields.Zone then
      begin
      aTokens.Add('05');
      end;
   if aFields.TenTenNum then
      begin
      aTokens.Add('12345');
      end;
   aTokens.Add('%Q');
end;

(* The next order in lexicographic sequence; False after the last. *)
function NextPermutation(var aOrder: array of integer): boolean;
var
   i: integer;
   j: integer;
   swap: integer;
begin
   Result := False;
   i := High(aOrder) - 1;
   while (i >= 0) and (aOrder[i] >= aOrder[i + 1]) do
      begin
      Dec(i);
      end;
   if i < 0 then
      begin
      Exit;
      end;
   j := High(aOrder);
   while aOrder[j] <= aOrder[i] do
      begin
      Dec(j);
      end;
   swap := aOrder[i];
   aOrder[i] := aOrder[j];
   aOrder[j] := swap;
   (* Reverse the tail after i. *)
   i := i + 1;
   j := High(aOrder);
   while i < j do
      begin
      swap := aOrder[i];
      aOrder[i] := aOrder[j];
      aOrder[j] := swap;
      Inc(i);
      Dec(j);
      end;
   Result := True;
end;

(* THE ORDERS OF aTokens as templates, the tokens' own order first, at most
   aMost. *)
function TokenOrders(aTokens: TStrings; aMost: integer): TStringList;
var
   order: array of integer;
   i: integer;
   line: string;
begin
   Result := TStringList.Create;
   SetLength(order, aTokens.Count);
   for i := 0 to High(order) do
      begin
      order[i] := i;
      end;
   repeat
      line := '';
      for i := 0 to High(order) do
         begin
         if line <> '' then
            begin
            line := line + ' ';
            end;
         line := line + aTokens[order[i]];
         end;
      Result.Add(line);
   until (Result.Count >= aMost) or not NextPermutation(order);
end;

(* THE ORDERS OF aTokens WITH ONE DECLARED FIELD LEFT OUT, the value (%Q,
   always last) kept -- tried only when no order of the full set is accepted.
   A contest declares the UNION of what it receives, and the engine may want
   fewer for a given station: ARRL 10 declares RST + serial + QTH, and its
   parser (ParseRSTDomesticQTHOrQSONumber) reads RST + state from a domestic
   call and RST + serial from a DX one. aNotes gets, per order, the token that
   was left out. Empty with fewer than three tokens. *)
function OrdersWithoutOneToken(aTokens: TStrings; aNotes: TStringList): TStringList;
var
   reduced: TStringList;
   orders: TStringList;
   j: integer;
   o: integer;
begin
   Result := TStringList.Create;
   if aTokens.Count < 3 then
      begin
      Exit;
      end;
   for j := 0 to aTokens.Count - 2 do
      begin
      reduced := TStringList.Create;
      try
         reduced.Assign(aTokens);
         reduced.Delete(j);
         orders := TokenOrders(reduced, MOST_ORDERS);
         try
            for o := 0 to orders.Count - 1 do
               begin
               Result.Add(orders[o]);
               aNotes.Add(aTokens[j]);
               end;
         finally
            orders.Free;
         end;
      finally
         reduced.Free;
      end;
      end;
end;

(* A call the engine calls DX for the session: the first of a few countries'
   calls DomesticCountryCall answers False for; '' when every one is
   domestic. *)
function DXCall: string;
const
   DX_CALLS: array[0..3] of string = ('DL1ABC', 'JA1ABC', 'ZS1ABC', 'G4ABC');
var
   i: integer;
begin
   Result := '';
   for i := Low(DX_CALLS) to High(DX_CALLS) do
      begin
      if (Result = '') and not DomesticCountryCall(CallString(DX_CALLS[i])) then
         begin
         Result := DX_CALLS[i];
         end;
      end;
end;

(* ONE EXCHANGE, AS AN OPERATOR ENTERS IT, on aBand in aMode --
   ParametersOkay alone; no QSO is logged. *)
function EnterOn(const aCall: string; const aExch: string; aBand: BandType;
                 aMode: ModeType; var aRX: ContestExchange): boolean;
begin
   aRX := Default(ContestExchange);
   ActiveMode := aMode;
   CallWindowString := CallString(aCall);
   ExchangeErrorMessage := '';
   Result := ParametersOkay(CallString(aCall), Str40(aExch), aBand, aMode,
                            FrequencyOf(aBand, aMode), aRX);
end;

(* Did the valid value land in the record? *)
function QTHLanded(const aRX: ContestExchange; const aQTH: string): boolean;
begin
   Result := (UpperCase(Trim(string(aRX.QTHString))) = aQTH) or
             (Trim(string(aRX.DomesticQTH)) <> '');
end;

(* THE FIRST ORDER OF aCandidates the engine accepts from aCall with a valid
   value that lands in the record, trying each order with the first
   aMostControls values. aIndex is the order's index, -1 when none. *)
function FindShape(const aCall: string; aCandidates: TStrings; aControls: TStrings;
                   aMostControls: integer; aBand: BandType; aMode: ModeType;
                   out aIndex: integer; out aControl: string): boolean;
var
   t: integer;
   q: integer;
   rx: ContestExchange;
begin
   aIndex := -1;
   aControl := '';
   for t := 0 to aCandidates.Count - 1 do
      begin
      q := 0;
      while (aIndex < 0)                and
            (q < aControls.Count)       and
            (q < aMostControls)         do
         begin
         if EnterOn(aCall, FillTemplate(aCandidates[t], aMode, aControls[q]), aBand, aMode, rx) and
            QTHLanded(rx, aControls[q])                                                        then
            begin
            aIndex := t;
            aControl := aControls[q];
            end;
         Inc(q);
         end;
      end;
   Result := aIndex >= 0;
end;

(* ONE ENTRY, said briefly: 'accepted (QTH 'x')' or 'refused: <message>'. *)
function EntryText(const aCall: string; const aExch: string; aBand: BandType;
                   aMode: ModeType): string;
var
   rx: ContestExchange;
begin
   if EnterOn(aCall, aExch, aBand, aMode, rx) then
      begin
      Result := 'accepted (QTH ''' + string(rx.QTHString) + ''', serial ' +
                IntToStr(rx.NumberReceived) + ')';
      end
   else
      begin
      Result := 'refused: ' + string(ExchangeErrorMessage);
      end;
end;

(* THE OTHER STATION KINDS the contest distinguishes, reported and NEVER
   asserted (#467): each further domestic call (one per stated country the
   engine calls domestic) entered with the measured valid and invalid
   exchange, and -- where the contest states domestic countries at all -- a
   DX call entered with every declared field but the value (ARRL 10: a DX
   station sends RST + serial, no value from a list, so there is nothing to
   refuse). *)
function OtherKindsText(aDomesticCalls: TStringList; const aMeasuredCall: string;
                        aCountriesStated: integer; const aDXTemplate: string;
                        const aValidExch: string; const aInvalidExch: string;
                        aBand: BandType; aMode: ModeType): string;
var
   i: integer;
   call: string;
   dx: string;
begin
   Result := '';
   for i := 0 to aDomesticCalls.Count - 1 do
      begin
      call := aDomesticCalls.Names[i];
      if call <> aMeasuredCall then
         begin
         Result := Result + '; also domestic ' + call + ' (' + aDomesticCalls.ValueFromIndex[i] +
                   '): valid ' + EntryText(call, aValidExch, aBand, aMode) +
                   ', invalid ' + EntryText(call, aInvalidExch, aBand, aMode);
         end;
      end;
   if aCountriesStated > 0 then
      begin
      dx := DXCall;
      if dx = '' then
         begin
         Result := Result + '; DX: no DX call found';
         end
      else if aDXTemplate = '' then
         begin
         Result := Result + '; DX ' + dx + ': not driven (no declared field but the value)';
         end
      else
         begin
         Result := Result + '; DX ' + dx + ' ''' + FillTemplate(aDXTemplate, aMode, '') + ''' ' +
                   EntryText(dx, FillTemplate(aDXTemplate, aMode, ''), aBand, aMode) +
                   ' -- no location value from a list, so no refusal is tested for DX';
         end;
      end;
end;

(* THE MEASUREMENT for one contest -- see the header. aDetail says what was
   entered and what the engine said. *)
function MeasureInvalidQTH(aContest: TContestBase; out aDetail: string): TQTHOutcome;
var
   countries: TCountryIds;
   domFile: string;
   call: string;
   band: BandType;
   mode: ModeType;
   controls: TStringList;
   candidates: TStringList;
   classOrders: TStringList;
   tokens: TStringList;
   fields: ExchangeInformationRecord;
   fieldsText: string;
   unmapped: string;
   mostControls: integer;
   invalid: string;
   template: string;
   control: string;
   validExch: string;
   invalidExch: string;
   t: integer;
   i: integer;
   rx: ContestExchange;
   reduced: TStringList;
   reducedNotes: TStringList;
   domesticCallList: TStringList;
   dxTemplate: string;
   leftOut: string;
   sessionFields: string;
   (* THE CONTEST'S CONTEST_SAMPLES entry, -1 for none. *)
   sample: integer;
   sampleCountries: TStringList;
   c: integer;
begin
   Result := qoUnbuilt;
   aDetail := '';
   candidates := nil;
   reduced := nil;
   reducedNotes := TStringList.Create;
   domesticCallList := nil;
   dxTemplate := '';
   leftOut := '';
   if not PickBandAndMode(aContest, band, mode) then
      begin
      aDetail := 'no band and mode of 160-10 m CW/Phone/Digital is used';
      reducedNotes.Free;
      Exit;
      end;

   (* THE SHAPE FROM THE CONTEST'S DECLARED FIELDS -- see the header. Asked
      of the same object ExchangeCarriesDomesticQTH selected it on. *)
   fields := ContestReceivedExchangeFields(aContest);
   fieldsText := DeclaredFieldsText(fields);
   tokens := TStringList.Create;
   try
      unmapped := DeclaredFieldTokens(fields, CLASS_TOKENS[0], tokens);
      if unmapped <> '' then
         begin
         aDetail := 'fields ' + fieldsText + '; declared field ' + unmapped + ' has no test token';
         reducedNotes.Free;
         Exit;
         end;
      if fieldsText = 'none' then
         begin
         (* NOTHING DECLARED: the generic templates, so no contest silently
            loses coverage; the line says so. *)
         candidates := TStringList.Create;
         for t := Low(EXCHANGE_TEMPLATES) to High(EXCHANGE_TEMPLATES) do
            begin
            candidates.Add(EXCHANGE_TEMPLATES[t]);
            end;
         mostControls := MOST_CONTROL_QTHS;
         fieldsText := 'none declared, generic templates';
         end
      else
         begin
         candidates := TokenOrders(tokens, MOST_ORDERS);
         mostControls := MOST_CONTROLS_PER_ORDER;
         (* THE FALLBACK FOR A STATION THAT WANTS FEWER FIELDS, and the DX
            station's exchange: every declared token but the value, in the
            declared order (ARRL 10: '%R 123'). *)
         reduced := OrdersWithoutOneToken(tokens, reducedNotes);
         for t := 0 to tokens.Count - 2 do
            begin
            if dxTemplate <> '' then
               begin
               dxTemplate := dxTemplate + ' ';
               end;
            dxTemplate := dxTemplate + tokens[t];
            end;
         if fields.ClassEI then
            begin
            (* EACH FURTHER CLASS TOKEN adds its own orders. *)
            for t := Low(CLASS_TOKENS) + 1 to High(CLASS_TOKENS) do
               begin
               tokens.Clear;
               DeclaredFieldTokens(fields, CLASS_TOKENS[t], tokens);
               classOrders := TokenOrders(tokens, MOST_ORDERS);
               try
                  candidates.AddStrings(classOrders);
               finally
                  classOrders.Free;
               end;
               end;
            end;
         end;
   finally
      tokens.Free;
   end;

   countries := StatedDomesticCountries(aContest);
   domFile := aContest.DomesticFileName;
   if domFile <> '' then
      begin
      domFile := domFile + '.dom';
      end;
   (* A PER-CONTEST SAMPLE replaces the domestic countries and the file it
      names; every other contest keeps the generic set-up. *)
   sample := SampleIndexOf(aContest.ClassName);
   if SampleField(sample, SAMPLE_COUNTRIES) <> '' then
      begin
      sampleCountries := CommaList(SampleField(sample, SAMPLE_COUNTRIES));
      try
         SetLength(countries, sampleCountries.Count);
         for c := 0 to sampleCountries.Count - 1 do
            begin
            countries[c] := sampleCountries[c];
            end;
      finally
         sampleCountries.Free;
      end;
      end;
   if SampleField(sample, SAMPLE_DOM_FILE) <> '' then
      begin
      domFile := SampleField(sample, SAMPLE_DOM_FILE);
      end;
   try
      SetUpSession(HandleOf(aContest), countries, domFile);
   except
      on e: Exception do
         begin
         aDetail := 'fields ' + fieldsText + '; the session could not be set up: ' + e.Message;
         candidates.Free;
         reduced.Free;
         reducedNotes.Free;
         RestoreSession;
         Exit;
         end;
   end;
   controls := nil;
   try
   try
      (* A SAMPLE'S ENTRANT COUNTRY replaces SetUpSession's K; RestoreSession
         puts the saved country back. The active contest is rebuilt so its
         Station is this entrant. *)
      if SampleField(sample, SAMPLE_MY_COUNTRY) <> '' then
         begin
         Settings.My.DeriveCountry(SampleField(sample, SAMPLE_MY_COUNTRY));
         ReleaseActiveContest;
         end;
      (* THE FIELDS THE CONTEST RECEIVES AT THE SESSION'S STATION (a US one,
         SetUpSession, unless a sample states another) -- where the station
         decides the exchange (ARRL DX) this is what the engine parses, not
         the identity's answer. *)
      sessionFields := DeclaredFieldsText(ContestReceivedExchangeFields(ActiveContest(Contest)));
      aDetail := 'fields ' + fieldsText + '; ';
      if sample >= 0 then
         begin
         aDetail := aDetail + 'per-contest sample: ' + SampleField(sample, SAMPLE_WHY) + '; ';
         end;
      if (sessionFields <> DeclaredFieldsText(fields)) then
         begin
         if SampleField(sample, SAMPLE_MY_COUNTRY) <> '' then
            begin
            aDetail := aDetail + 'at the session''s station (MY COUNTRY ' +
                       SampleField(sample, SAMPLE_MY_COUNTRY) + ') the contest receives ' +
                       sessionFields + '; ';
            end
         else
            begin
            aDetail := aDetail + 'at the session''s US station the contest receives ' + sessionFields + '; ';
            end;
         end;
      domesticCallList := DomesticCalls(countries);
      if domesticCallList.Count > 0 then
         begin
         call := domesticCallList.Names[0];
         aDetail := aDetail + 'station ' + call + ' (domestic, stated country ' +
                    domesticCallList.ValueFromIndex[0] + ') ';
         end
      else
         begin
         (* NO DOMESTIC CALL: every call is DX -- exactly WRT's gap. Drive a
            US call anyway and say so. *)
         call := 'K1ABC';
         aDetail := aDetail + 'station ' + call + ' [no domestic call: ' +
                    IntToStr(Length(countries)) + ' countries stated] ';
         end;
      (* A SAMPLE'S CALL is the worked station its rule names. *)
      if (SampleField(sample, SAMPLE_CALL) <> '')     and
         (SampleField(sample, SAMPLE_CALL) <> call)   then
         begin
         call := SampleField(sample, SAMPLE_CALL);
         aDetail := aDetail + '[sample call ' + call + '] ';
         end;

      invalid := '';
      for i := Low(INVALID_QTHS) to High(INVALID_QTHS) do
         begin
         if (invalid = '') and not DomQTHTable.HasPrefix(INVALID_QTHS[i]) then
            begin
            invalid := INVALID_QTHS[i];
            end;
         end;
      if invalid = '' then
         begin
         aDetail := aDetail + 'every invalid value tried is in the table';
         Exit;
         end;

      (* A SAMPLE'S VALID VALUES, where it states them; else the file's. *)
      if SampleField(sample, SAMPLE_VALUES) <> '' then
         begin
         controls := CommaList(SampleField(sample, SAMPLE_VALUES));
         end
      else
         begin
         controls := ControlQTHs(domFile);
         end;
      template := '';
      control := '';
      if FindShape(call, candidates, controls, mostControls, band, mode, t, control) then
         begin
         template := candidates[t];
         end
      else if (reduced <> nil)                                                     and
              FindShape(call, reduced, controls, mostControls, band, mode, t, control) then
         begin
         (* THE STATION WANTS FEWER FIELDS THAN THE CONTEST DECLARES. *)
         template := reduced[t];
         leftOut := reducedNotes[t];
         end;
      if template = '' then
         begin
         aDetail := aDetail + 'no order accepted a valid value (call ' + call + ', ' +
                    IntToStr(candidates.Count) + ' orders';
         if reduced <> nil then
            begin
            aDetail := aDetail + ' + ' + IntToStr(reduced.Count) + ' with one field left out';
            end;
         aDetail := aDetail + ', ' + IntToStr(controls.Count) + ' valid values offered, at most ' +
                    IntToStr(mostControls) + ' each, file ''' + domFile + ''')';
         if (domFile = '')                                and
            (SampleField(sample, SAMPLE_VALUES) = '')     then
            begin
            (* NOT A GUESS ABOUT WHY: the values offered are named, and they
               are the only sample this suite has for the %Q token. *)
            aDetail := aDetail + ' -- the contest names no domestic file, so the only values ' +
                       'offered for the value token were the fallback FL, CT, ON; this suite ' +
                       'has no sample of any other kind of value';
            end;
         Exit;
         end;

      validExch := FillTemplate(template, mode, control);
      invalidExch := FillTemplate(template, mode, invalid);
      if leftOut <> '' then
         begin
         aDetail := aDetail + '[declared field token ''' + FillTemplate(leftOut, mode, '') +
                    ''' left out: no full order was accepted from this station] ';
         end;
      aDetail := aDetail + call + ' valid ''' + validExch + ''' accepted; invalid ''' + invalidExch + ''' ';
      if EnterOn(call, invalidExch, band, mode, rx) then
         begin
         (* ACCEPTED COUNTS ONLY WHEN THE INVALID WORD IS THE VALUE: taken as
            something else (a name), the entry says nothing about the value. *)
         if UpperCase(Trim(string(rx.QTHString))) = invalid then
            begin
            Result := qoAccepted;
            end;
         aDetail := aDetail + 'accepted, value ''' + string(rx.QTHString) +
                    ''' (checks=' + BoolToStr(ContestChecksQTHAgainstDomesticFile(aContest), True) + ')';
         end
      else
         begin
         Result := qoRefused;
         aDetail := aDetail + 'refused: ' + string(ExchangeErrorMessage);
         end;
      (* THE VERDICT ABOVE IS THE FIRST DOMESTIC KIND'S -- the one a pin is
         about. The other kinds are described, never asserted. *)
      aDetail := aDetail + OtherKindsText(domesticCallList, call, Length(countries), dxTemplate,
                                          validExch, invalidExch, band, mode);
   except
      (* ONE RAISE MUST NOT ABORT THE WHOLE RUN: it is UNBUILT, and named. *)
      on e: Exception do
         begin
         Result := qoUnbuilt;
         aDetail := aDetail + 'raised ' + e.ClassName + ': ' + e.Message;
         end;
   end;
   finally
      controls.Free;
      candidates.Free;
      reduced.Free;
      reducedNotes.Free;
      domesticCallList.Free;
      mo.ClearAllMults;
      RestoreSession;
   end;
end;

function OutcomeText(aOutcome: TQTHOutcome): string;
begin
   case aOutcome of
      qoRefused:
         begin
         Result := 'REFUSED';
         end;
      qoAccepted:
         begin
         Result := 'ACCEPTED';
         end;
   else
      begin
      Result := 'UNBUILT';
      end;
   end;
end;

(* ---------------------------------------------------------------------------
   THE TEST
   --------------------------------------------------------------------------- *)

procedure TInvalidQTHRefusedTests.Test_EveryQTHContestRefusesAnInvalidQTH;
var
   contests: TContestIdentityList;
   seen: array of boolean;
   k: integer;
   obj: TContestBase;
   pin: integer;
   verdict: string;
   outcome: TQTHOutcome;
   detail: string;
   who: string;
   selected: integer;
begin
   BeginTest('Test_EveryQTHContestRefusesAnInvalidQTH');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   SetLength(seen, Length(PINNED_CONTESTS));
   for k := 0 to High(seen) do
      begin
      seen[k] := False;
      end;

   selected := 0;
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      obj := contests[k];
      (* REGISTERED IS ENOUGH TO KEEP AN ENTRY: where the station decides the
         exchange (ARRL DX, ARRL 160, the in/out-of-state parties) the
         identity's station may not select it, and that is not staleness. *)
      pin := PinIndexOf(obj.ClassName);
      if pin >= 0 then
         begin
         seen[pin] := True;
         end;
      if (pin >= 0) and not ContestExchangeCarriesDomesticQTH(obj) then
         begin
         WriteLn('[#467] ', ContestWho(obj), ' is pinned but its identity carries no location value -- not driven');
         end;
      if ContestExchangeCarriesDomesticQTH(obj) then
         begin
         Inc(selected);
         who := ContestWho(obj);
         if pin < 0 then
            begin
            CheckTrue(False, who + ' carries a location value and is not classified in PINNED_CONTESTS (#467)');
            end
         else
            begin
            verdict := PinField(PINNED_CONTESTS[pin], 1);
            outcome := MeasureInvalidQTH(obj, detail);
            WriteLn('[#467] ', who, ' pinned ', verdict, ': ', OutcomeText(outcome), ' -- ', detail);
            if verdict = 'R' then
               begin
               CheckTrue(outcome = qoRefused,
                         who + ' must refuse an invalid value: ' + OutcomeText(outcome) + ' -- ' + detail);
               end
            else if (verdict = 'A') or (verdict = 'G') then
               begin
               (* ONLY A REFUSAL MOVES AN ALLOW-LISTED ENTRY; UNBUILT is
                  printed above, not failed. *)
               CheckTrue(outcome <> qoRefused,
                         who + ' is pinned ' + verdict + ' (accepts) but is now ' + OutcomeText(outcome) +
                         ' -- move its entry -- ' + detail);
               end
            else
               begin
               CheckEquals('S', verdict, who + ': an entry''s verdict is R, A, G or S');
               end;
            end;
         end;
      end;

   (* THE WALK REACHED THE CONTESTS IT EXISTS FOR. *)
   CheckTrue(selected > 0, 'some registered contest carries a domestic location value');
   (* NO ENTRY IS STALE. *)
   for k := 0 to High(seen) do
      begin
      CheckTrue(seen[k], 'PINNED_CONTESTS names ' + PinField(PINNED_CONTESTS[k], 0) +
                         ', which is no registered contest -- remove it');
      end;
end;

procedure TInvalidQTHRefusedTests.RunAllTests;
begin
   Test_EveryQTHContestRefusesAnInvalidQTH;
end;

end.
