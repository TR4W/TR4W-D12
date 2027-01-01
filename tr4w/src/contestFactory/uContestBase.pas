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

(* THE CONTEST FACTORY -- ONE CLASS PER CONTEST, AS THE RADIO FACTORY IS ONE
  CLASS PER RADIO.

  NY4I: "a contest factory to go along with the radio factory we already have",
  and from CLAUDE.md: "we want to do this once. Refactoring is not as important
  a factor as getting the object model correct."

  WHY THE UNIT IS A CONTEST AND NOT A STRATEGY ENUM. TR4W decomposed a
  contest into strategy enums -- QSOPointMethodType (deleted at M10 S4),
  ExchangeType, DXMultType (deleted at M11 S4), PrefixMultType (deleted at
  M11 S3), ZoneMultType (deleted at M11 S5) --
  each dispatched by
  its own `case`, and it would have been less work to turn each enum into a
  class. That is the wrong object model for this program:

    A CONTEST IS THE THING THAT EXISTS. An operator selects ARRL-DX-CW, not a
    point method. ContestsArray is already a row per contest; the enums are how
    that row is currently SPELLED, not what it is.

    THE ENUMS DO NOT COMPOSE CLEANLY. The legacy CalculateQSOPoints branched
    on the point method and then, inside several arms, on Contest anyway --
    because scoring depends on things the enum does not carry. Splitting by
    enum keeps that second branch; splitting by contest removes it.

    A NEW CONTEST WOULD STILL TOUCH SHARED FILES. Adding a radio touches its own
    unit, tr4w.lpr and the test .lpr -- verified when TCI was added. That is the
    property worth copying, and only one-class-per-contest gives it.

  INHERITANCE CARRIES THE FAMILIES. ARRL DX, ARRL Sweepstakes and Field Day
  share far more with each other than with CQ WW, and QSO parties share almost
  everything. Those are base classes, and a contest overrides what it actually
  differs in.

  THE RULE THE RADIO FACTORY LEARNED THE HARD WAY APPLIES HERE UNCHANGED:
  A BASE CLASS MUST NEVER ASK WHICH CONTEST IT IS. The subclass declares the
  trait; the base guards on the trait. Three defects in one afternoon had the
  shape `if RadioModel in [FT857, FT897]`, and `if Contest = ...` inside a base
  would be the same mistake with different nouns.

  STRANGLER, NOT REWRITE -- the pattern CLAUDE.md names for both existing
  factories: "thin adapters over the existing globals first, prove the seam on
  hardware, then delete the legacy path". A contest that has no class here falls
  through to the legacy `case` untouched, so the two can coexist for as long as
  it takes, and the golden corpus proves each move byte for byte. *)
unit uContestBase;

{$I tr4w.inc}

interface

uses
   (* tCategoryPower, the entrant's CATEGORY-POWER -- see TStationContext.
      FIRST, so that VC's names win anywhere the two units overlap. The type is
      the settings model's own enum rather than a copy here: a second
      HIGH/LOW/QRP list would be a second definition, free to drift. *)
   uSettingsModel,
   VC,
   (* TQsoMyFacts -- a logged QSO's own station (log schema 3), which
      ScoreQSO scores by and TLoggedQSOView hands a whole-log rule. A leaf;
      it declares nothing VC or the settings model does. *)
   uQsoMyFacts,
   (* TCallHistoryFields -- CallHistoryFields' answer. A leaf. *)
   uCallHistory,
   (* TExchangeShape -- DescribeReceivedExchangeShape's answer (issue 460). A
      pure leaf in src/domain. *)
   uExchangeShape,
   (* TEDIHeaderFacts -- EDIHeader's facts (issue 166). A leaf. *)
   uEDIFile;

const
   (* THE SHAPE OF ONE QSO: LINE IN A CABRILLO FILE, for every contest that has
      not said otherwise.

      The five arguments, in order: the frequency/mode/date/time prefix already
      assembled by PostUnit, our sent exchange, the worked callsign, the
      received exchange, and the multi-op transmitter flag.

      IT IS DECLARED HERE, ONCE, AND ONLY THE BASE RETURNS IT. Since M4 PostUnit
      asks every contest -- uContestRegistry.ContestIdentity answers a
      classless one with a plain TContestBase -- so no second copy of the
      layout exists anywhere to drift. *)
   CabrilloQSOLineFormatDefault = '%s%s%-15s%-10s %-5s' + #13#10;
   (* The width every contest has padded its own call to. *)
   CabrilloCallWidthDefault = 7;

   (* THE DOMESTIC-COUNTRY GROUPS SEVERAL CONTESTS NAME -- M7a, 2026-10-02.

      DATA, STATED ONCE, AND READ BY TWO SIDES: a class's DescribeSession
      passes one to TSessionDefaults.AddDomesticCountries, and FCONTEST's
      Add_KVE / Add_KVEKH6KL / AddARRLSectionDomesticCountries /
      AddRussianDomesticCountrys -- which the classless arms and the QSO-party
      head still call -- loop over the same constant. Before M7a each group
      was written once, in FCONTEST; a copy here would have been a second
      list free to drift from the first. The order is the order they are
      added, which is the order the domestic-country list holds them. *)
   DomesticCountriesKVE: array[0..1] of string = ('K', 'VE');
   DomesticCountriesKVEKH6KL: array[0..3] of string = ('K', 'VE', 'KH6', 'KL');

   (* K, VE, KH6 and KL, then every other US possession that has an ARRL
      section -- the Field Days' and Sweepstakes' domestic countries. *)
   DomesticCountriesARRLSections: array[0..19] of string = (
      'K', 'VE', 'KH6', 'KL',
      'KC6', 'KG4', 'KH0', 'KH1', 'KH2', 'KH3', 'KH4', 'KH5', 'KH7', 'KH8',
      'KH9', 'KP1', 'KP2', 'KP3', 'KP4', 'KP5');

   (* European and Asiatic Russia and the two Russian islands with their
      own country entry. *)
   DomesticCountriesRussia: array[0..4] of string = ('UA', 'UA2', 'UA9', 'R1FJ', 'R1MV');

type
   (* ONE OF THE FOUR `QSO POINTS ...` OVERRIDES -- QSO POINTS DOMESTIC CW and
      its three siblings: a fixed point value the OPERATOR states, which
      replaces the contest's own rule for the QSOs it matches.

      STATED IS A FIELD, NOT A SENTINEL VALUE. The setting itself says "not
      stated" with -1 (uSettingsModel.TQsoPoints), and copying that here would
      make the record's ZERO value mean "every QSO scores 0" -- so a test, or
      anything else, that FillChars a TStationContext would silently score
      every QSO zero. With a Stated flag the zero value is "no override",
      which is what every contest did with no such line in its .cfg. *)
   TQSOPointOverride = record
      Stated: boolean;
      Points: integer;
   end;

   (* THE FOUR, matched on mode (CW or phone) and on whether the QSO carries a
      domestic QTH. FM and digital match none of them -- that is the engine's
      rule as it has always been written, and it is reproduced, not
      corrected. *)
   TQSOPointOverrides = record
      DomesticCW: TQSOPointOverride;
      DXCW: TQSOPointOverride;
      DomesticPhone: TQSOPointOverride;
      DXPhone: TQSOPointOverride;
   end;

   (* IS THIS CALLSIGN IN ONE OF THE SESSION'S DOMESTIC COUNTRIES? -- a CTY.DAT
      lookup of the call against the domestic-country list set-up built
      (ZoneCont.DomesticCountryCall). A SERVICE the station context carries,
      M7b (2026-10-02), the same shape M5b's parse session hands its engine
      services in: the contest reads no global, and a test hands it a stub.
      ARRL 160's scoring is the first rule that asks. *)
   TDomesticCountryCallTest = function(const aCall: string): boolean;

   (* MY CQ ZONE, RESOLVED -- design 7.12 -- as a SERVICE, 2026-10-14.

      THE STATED ZONE IF THERE IS ONE, ELSE THE CQ ZONE CTY.DAT GIVES MY
      CALL. "Stated" is the contest's override (New Contest, its .cfg, its
      log) or the station's own MY ZONE when the operator typed one. 0 when
      neither can answer.

      WHY IT IS NOT TStationContext.MyZone. That field is MY ZONE resolved,
      and when nobody stated a zone FCONTEST derives it from MY CALL in the
      CONTEST'S zone mode -- so in an ITU-zone contest it is the ITU zone
      (measured in the contest matrix: K0AAA, VE3AAA and DL1AAA carry MY ZONE
      7, 4 and 28 in the UA4W Championship, where their CQ zones are 4, 4 and
      14). IARU relies on exactly that. A rule that needs the CQ zone in an
      ITU-mode contest cannot read MyZone.

      A SERVICE, NOT A VALUE, because the station context is rebuilt on every
      ActiveContest request and the CTY lookup is needed by one rule of one
      contest, on one branch. The UA4W Championship is its first reader. *)
   TMyCQZoneQuery = function: integer;

   (* MY ITU ZONE, RESOLVED -- a SERVICE, issue 222 (2026-11-05).

      THE STATED MY ITU ZONE IF THERE IS ONE, ELSE THE ITU ZONE CTY.DAT GIVES
      MY CALL; 0 when neither can answer. The ONE engine answer
      (uContestFactory.SessionMyITUZone) that three readers share: what a QSO
      logged now RECORDS as my_itu_zone (uLogStore.LogStoreCurrentMyFacts),
      the ITU zone an export SENDS (PostUnit.ZoneSentForThisContest), and what
      an ITU-zone rule SCORES a QSO that recorded no station by
      (TContestBase.ScoringMyITUZone).

      NOT MyZone. A STATED MY ZONE is a CQ zone, and MyZone carries it as
      stated, in every zone mode -- an IARU entrant who typed MY ZONE 5
      scored W1AW (ITU 8, his own ITU zone) 3 points instead of 1.

      A SERVICE, NOT A VALUE, for MyCQZone's reason: the station context is
      rebuilt on every ActiveContest request, and the CTY lookup is needed by
      one rule, on one branch. *)
   TMyITUZoneQuery = function: integer;

   (* Does the session's domestic QTH table know this QTH? The table the
      engine loaded for this contest and this station -- for a state QSO
      party's out-of-state station, the host's county file. Handed to a
      contest twice, by the same engine function (LOGDUPE.
      DomesticTableKnowsQTH): in TReceivedExchangeSession when an exchange
      is typed, and in TStationContext when a logged QSO is scored (Q107),
      so the two can never answer differently. *)
   TDomesticQTHTest = function(const aQTH: string): boolean;

   (* WHAT THE SESSION'S DOMESTIC QTH TABLE MAKES OF THIS TEXT -- issue 265,
      2026-11-10. The lookup typed entry runs (LOGDUPE.FoundDomesticQTH, so
      GetDomQTH with the OPEN contest's rule, then the file's alias), on a
      scratch exchange: aDomesticQTH is the file's LEFT side as the file
      spells it ('EMA' for 'EM', 'WcF' for 'WF') and aMultiplier the
      multiplier key ('QTH > MULT' lines give a different one). True when
      the table knows the text; aDomesticQTH can still be empty then (the
      'XXX' wildcard). Handed to an ADIF import in TADIFImportSession, by
      LOGDUPE.DomesticQTHAndKeyOf. *)
   TDomesticQTHResolve = function(const aQTH: string;
                                  out aDomesticQTH: string;
                                  out aMultiplier: string): boolean;

   (* WHICH SHEET A "NEW MULTIPLIER" QUESTION IS ASKED OF. *)
   TNewMultiplierKind = (nmkDomestic, nmkDX);

   (* IS THIS QSO'S MULTIPLIER STILL UNWORKED ANYWHERE? -- design 7.13 (NY4I,
      2026-10-13: "All multipliers are based on what was worked before").

      READ-ONLY. The engine answers from the shared multiplier sheet; the
      contest never writes the sheet and never reads the log.

      ANYWHERE MEANS THE SHEET'S ALL-BAND, BOTH-MODE ROW -- not the session's
      by-band or by-mode key. That is RSGB 1.8 MHz's legacy reading, which
      asked mo.IsDmMult / mo.IsDXMult with AllBands and Both, and it is
      transcribed exactly. nmkDomestic asks of aQso.DomMultQTH (with the
      session's domestic multiplier kind), nmkDX of aQso.QTH.Country. An empty
      domestic QTH is "new" to the sheet -- the rule must test for it first,
      as the legacy arm did. *)
   TNewMultiplierQuery = function(const aQso: ContestExchange;
                                  aKind: TNewMultiplierKind): boolean;

   (* WHAT SCORING KNOWS ABOUT US.

      Contest rules are a function of two things: the QSO, and the station
      making it. The QSO arrives as a parameter; this is the other half.

      IT IS A SNAPSHOT, NOT A VIEW OF THE GLOBALS, and that is the point. MyCountry
      and its neighbours live in LOGWIND, PostUnit and elsewhere -- read them
      directly and every one of ~200 contest classes acquires a dependency on the
      display layer and cannot be tested without booting the program. Taken once,
      here, they become data a test can construct.

      IT GROWS AS CONTESTS ARE MOVED. Adding a field is adding one line here and
      one in Refresh; guessing at every field 88 point methods might want, before
      moving them, would be inventing a structure to fit code nobody has read
      yet. *)
   TStationContext = record
      MyCountry: CallString;
      MyContinent: ContinentType;

      (* THE ZONE AS AN INTEGER, converted once here rather than at each use.

         MyZone is a STRING global, and the scoring arms that want it all
         call `Val(MyZone, MyZoneValue, Result)` and compare the result. Doing that per QSO
         in every contest that scores by zone is the sort of repetition that
         eventually disagrees with itself -- and a Val whose error code nobody
         reads is a 0 that looks like zone 0.

         MyZoneValid says whether the conversion worked, so a contest can tell
         "zone 0" from "no zone set" instead of scoring against a silent 0.

         THIS IS MY ZONE, RESOLVED -- design 7.12: the contest's override if
         it stated one (New Contest, its .cfg, its log), else the station's
         MY ZONE -- which is the operator's stated zone, or the zone CTY.DAT
         gives MY CALL IN THE CONTEST'S ZONE MODE. So in an ITU-zone contest
         an unstated zone is the ITU zone, and IARU compares it with the
         worked ITU zone. It is NOT always the CQ zone, whatever 7.12 first
         said: a rule that needs MY CQ ZONE asks MyCQZone below (2026-10-14,
         the UA4W Championship). A class never asks CTY.DAT itself. *)
      MyZone: integer;
      MyZoneValid: boolean;

      (* THE OPERATOR'S OWN MAIDENHEAD GRID.

         Added when ARRL-DIGI moved, which is the growth rule this record's
         header states: a field arrives with the first contest that needs it,
         not in advance. Distance scoring is a function of BOTH grids, and only
         one of them is on the QSO. *)
      MyGrid: string;

      (* THE ENTRANT'S OWN POWER CATEGORY -- Cabrillo CATEGORY-POWER.

         Added when Idaho's QRP rule moved (2026-10-01), by the same growth
         rule. NY4I: "qrp means our power. You can get that from the cabrillo
         fields in the new contest dialog." The New Contest dialog applies its
         CATEGORY-POWER choice as a command, which the settings model aliases
         to Contest.CategoryPower, so uContestFactory.CurrentStation reads it
         from there -- the same value Stew Perry's legacy arm already reads.
         Since M9b (design 7.6) it is the ONLY value: the Cabrillo summary
         window's CATEGORY-POWER row writes this setting too, and a change
         with QSOs logged rescores (uCategoryPowerChange).

         The zero value is cpHIGH, so a test that FillChars this record scores
         as a high-power entrant, which is what every contest did before this
         field existed. *)
      MyPower: tCategoryPower;

      (* THE ENTRANT'S OWN STATION CATEGORY -- Cabrillo CATEGORY-STATION, as
         the file will declare it (uCbrSum.StationCategoryInForce): FIXED,
         MOBILE, PORTABLE, ROVER, EXPEDITION ...; '' when none is stated.
         Issue 133: several QSO parties pay a mobile for each county it
         operates from. Compared without case, as IsMobileOrPortableEntry
         does. *)
      MyStationCategory: string;

      (* THE FOUR `QSO POINTS ...` OVERRIDES the operator has stated.

         Added at M3 (2026-10-01), when ScoreQSO became the one scoring entry
         point: the overrides run INSIDE it, between the band check and the
         contest's rule, so the class must be handed them -- the base never
         reads a global. They are the station's statement, not the contest's,
         which is why they arrive here and not as a class trait.

         The zero value states none of them; see TQSOPointOverride. *)
      PointOverrides: TQSOPointOverrides;

      (* THE STATION'S OWN STATE, PROVINCE OR ISLAND -- MY STATE, as text.

         Added at M4 (2026-10-01), when the RSGB IOTA contest and the PCC
         gained classes: both score against it (IOTA compares it with the
         worked island; PCC asks whether it is all digits). Same growth rule
         as every field here. '' when unset, which both rules test for.

         SINCE M9a (2026-10-02) IT IS THE STATE THE SESSION SENDS --
         FCONTEST.SentMyState, which is MY STATE unless the contest's set-up
         stated another (TSessionDefaults.SentState, design 7.11). Set-up
         used to write that value into MY STATE and this read it back, so
         every rule sees exactly what it saw. *)
      MyState: string;

      (* THE CONTEST TITLE the operator's session carries -- Settings.Contest.
         Title, usually '<year> <name> <call>'.

         Added at M4 for the Batavia FT8 contest, whose legacy arm tests it
         for 'YBDXDI-FT8'. Recorded in the inventory (D7) as a test that
         cannot match with default settings; it is transcribed, not judged. *)
      ContestTitle: string;

      (* THE STATION'S OWN CALLSIGN -- MY CALL.

         Added at M5b (2026-10-02) for the UA4W Championship, whose scoring
         asks which Russian oblast the station's own call is in; that class
         was built on 2026-10-14. Same growth rule as every field here. *)
      MyCall: string;

      (* IS THE STATION IN THE QSO PARTY'S HOST STATE? -- M5b.

         FCONTEST.FoundContest decides it once, as it opens a state QSO party
         (MY STATE is a key of the host's county file), and loads the
         in-state or the out-of-state domestic file by the answer. This is
         that same answer, so the rule a party applies to an exchange and the
         table the exchange was looked up in can never disagree. False for a
         contest that is not a state party, and for a station with no MY
         STATE -- an operator with no state is in nobody's state.

         NY4I, 2026-10-02 (design 7.10): an out-of-state station may work
         only host-state stations. TContestStateQSOPartyBase reads this. *)
      InHostState: boolean;

      (* THE ENTRANT'S OWN MODE CATEGORY -- Cabrillo CATEGORY-MODE.

         Added at M6 (2026-10-02) for the Salmon Run's W7DX bonus, by the
         same growth rule: "A single-mode entry ... may claim the 500-point
         bonus only once", and "contacts on modes other than the mode of
         entry may not be counted for ... bonus credit". It is read from
         Settings.Contest.CategoryMode, the value the Cabrillo header
         writes, so the score and the category the log declares cannot
         disagree.

         THE ZERO VALUE IS cmCW, NOT "UNSTATED" -- the setting has no unstated
         state, and an operator who never chooses one exports CATEGORY-MODE:
         CW. A rule that reads this must say what it does with cmCW.
         SINCE 2026-12-14 the New Contest dialog offers the contest's
         DefaultCategoryMode, which a contest of several modes may state as
         cmUNSET (blank), so a new log may now hold cmUNSET too -- a rule that
         reads this must say what it does with that as well. *)
      MyCategoryMode: tCategoryMode;

      (* WAS MY STATE STATED FOR THIS CONTEST -- New Contest, its .cfg or its
         log -- rather than being the station's everyday MY STATE?

         Added 2026-11-26 for the IARU HF, where the field in MY STATE's place
         is a headquarters or member station's society: a value stated for the
         contest is one, and the station's own state is not (it was sent in
         place of the ITU zone). MyState cannot say which it is. False is the
         zero value: nothing stated for this contest. *)
      MyStateStatedForContest: boolean;

      (* THE REST OF THE STATION'S OWN EXCHANGE -- MY NAME, MY FD CLASS, MY
         SECTION, MY PREC and MY CHECK, as text.

         Added at M7a (2026-10-02), when FCONTEST.FoundContest's arms moved
         into DescribeSession: those arms build the CW exchange messages and
         memories out of them (the Field Days' class and section,
         Sweepstakes' precedence and check, the sprints' name). Same growth
         rule as every field here. '' when unset. *)
      MyName: string;
      MyFDClass: string;
      MySection: string;
      MyPrec: string;
      MyCheck: string;
      (* MY PREFECTURE and MY POWER CLASS, resolved -- the ALL JA's, JIDX's
         and KCJ's sent exchange (schema 14). '' when unset. *)
      MyPrefecture: string;
      MyPowerClass: string;
      (* MY MEMBER NO, resolved -- a club member number (schema 15). '' when
         unset. And whether it was STATED FOR THIS CONTEST (New Contest, its
         .cfg or its log) rather than being the station's everyday number --
         the MyStateStatedForContest question, for the same reason. *)
      MyMemberNo: string;
      MyMemberNoStatedForContest: boolean;
      (* MY BRANCH NUMBER, resolved, as typed -- the Jock White Field Day's
         NZART branch (issue 320). '' when unset. *)
      MyBranchNumber: string;

      (* MY ZONE AS THE SETTING HOLDS IT -- the text, not MyZone's integer.

         Added at M7a for CQExchangeDefault: the default CQ exchange LogCfg
         built put the setting's TEXT into the message, and '05' is not '5'.
         A rule that compares zones reads MyZone. One that SENDS the zone
         asks TContestBase.SentZoneText(aStation) -- the ITU zone in an
         ITU-zone contest, else this text (issue 225); a stated MY ZONE is a
         CQ zone, so reading this directly in an ITU-zone contest sends the
         wrong number. *)
      MyZoneText: string;

      (* MY LICENSE YEAR AS THE SETTING HOLDS IT -- the text as typed, resolved
         (the contest's own value if it stated one, else the station's), issue
         298. NOT what is sent: a contest that exchanges a year sends
         TContestBase.SentZoneText, which reads this through its
         ReceivedYearKind (SentLicenseYearText). '' when unset. *)
      MyLicenseYear: string;

      (* THIS YEAR, FOR THE ONE RULE THAT NEEDS IT -- a contest whose exchange
         is the NUMBER OF YEARS LICENSED derives that count from a stated year
         (SentLicenseYearText), and a two-digit year is read against it
         (LicenseYearValue). uContestFactory.CurrentStation supplies the
         calendar year; 0 is "not supplied", which reads a two-digit year as
         19xx past 1999 and derives no count. It is NOT a clock a scoring rule
         may use: a rule that changes by year asks the QSO's own date. *)
      CurrentYear: integer;

      (* THE SESSION'S CONTEST NAME -- Settings.Contest.Name, as set-up and the
         operator's CONTEST NAME line left it.

         Added at M7b (2026-10-02) for the European VHF contest, whose legacy
         arm measures to the QSO's whole QTH when the name is 'EURASIA' -- an
         event with no ContestType of its own (inventory D7, design Q8).
         Transcribed, not judged. *)
      ContestName: string;

      (* IS A CALL IN THE SESSION'S DOMESTIC COUNTRIES? -- a SERVICE, M7b.
         See TDomesticCountryCallTest. uContestFactory.CurrentStation supplies
         the engine's CTY lookup; the zero value (nil) is "no service", which a
         rule must answer as the engine answers an empty list -- not
         domestic. ARRL 160 is its first reader. *)
      IsDomesticCountryCall: TDomesticCountryCallTest;

      (* MY CQ ZONE, RESOLVED -- a SERVICE, 2026-10-14. See TMyCQZoneQuery.
         uContestFactory.CurrentStation supplies the engine's answer; the
         zero value (nil) is "no service", which a rule answers as zone 0 --
         what CTY.DAT gives a call it cannot place. *)
      MyCQZone: TMyCQZoneQuery;

      (* MY ITU ZONE, RESOLVED -- a SERVICE, issue 222. See TMyITUZoneQuery.
         The zero value (nil) is "no service": 0, unknown. A rule reads it
         through TContestBase.ScoringMyITUZone, which prefers the QSO's own
         recorded zone. *)
      MyITUZone: TMyITUZoneQuery;

      (* IS THIS QSO A NEW MULTIPLIER ON THE SHEET? -- a READ-ONLY SERVICE,
         design 7.13 (2026-10-14). See TNewMultiplierQuery. The zero value
         (nil) is "no sheet": nothing is new. RSGB 1.8 MHz is its first
         reader. *)
      IsNewMultiplierAnywhere: TNewMultiplierQuery;

      (* DOES THE SESSION'S DOMESTIC TABLE KNOW THIS QTH? -- a READ-ONLY
         SERVICE, Q107 (NY4I, 2026-10-16). See TDomesticQTHTest: the SAME
         engine function the typed exchange's session carries, so scoring a
         logged QSO and refusing a typed one ask one table one question. The
         host-area rule (HostAreaRuleCredits) is its reader. The zero value
         (nil) is "no table": it knows no QTH, so an out-of-area entrant
         credits nothing -- the engine with no table loaded answers the same. *)
      IsDomesticQTH: TDomesticQTHTest;

      (* THERE IS NO CLOCK HERE, AND THERE MUST NOT BE ONE.

         A time-of-day rule -- Croatian's 23-05 UTC points, UK/EI's 01-05 --
         reads the hour the QSO was RECORDED in, aQso.tSysTime, never the
         time it is scored at. NY4I, 2026-10-01: "the event source is the wall
         clock recorded in the QSO." M4 added a LogClockUTCHour function here
         that asked the PC's clock, transcribing the legacy arms, and a
         rescore at night doubled a whole log; it is gone (design Q21). The
         clock is not a fact about the station. *)
   end;

   (* THE MY-STATION HALF OF AN EXCHANGE.

      IT LIVED IN uCabrilloExchange AND HAD TO MOVE. That unit needs to ask a
      contest how to format its exchange, and the contest needs this record to
      answer -- which is a cycle if the type stays there. It is contest-model
      data rather than Cabrillo data anyway, and two records that differ by one
      field are two records that drift.

      uCabrilloExchange re-exports it as an alias, so every existing caller and
      both units' tests are untouched. *)
   TMyStationExchange = record
      MyState     : string;
      MyGrid      : string;
      MyName      : string;
      MyZone      : string;
      MyFDClass   : string;
      MySection   : string;
      MyCheck     : string;
      MyPrec      : string;
      MyFOCNumber : string;
      MyPostalCode: string;
      MyPark      : string;
      (* MY PREFECTURE and MY POWER CLASS -- the ALL JA, JIDX and KCJ sent
         exchange (log schema 14). *)
      MyPrefecture: string;
      MyPowerClass: string;
      (* MY MEMBER NO -- a club member number (log schema 15). *)
      MyMemberNo: string;
      (* MY BRANCH NUMBER -- the whole log's, not kept on the QSO (issue 320). *)
      MyBranchNumber: string;
      (* THE STATE THE OPERATOR GAVE FOR THIS LOG, '' when nobody was asked --
         POTA, issue 400. NOT MyState, which falls back to the station's usual
         state: an activation is often in another one, and its export must not
         write a state nobody stated. *)
      MyStatedState: string;
      (* THE QTH THE CONTACT BEFORE THIS ONE GAVE US, '' in the first -- for a
         contest that passes it on (PassesOnReceivedQTH). PostUnit fills it. *)
      QTHReceivedBefore: string;
   end;

   (* WHICH ZONE ONE LOGGED QSO SENDS IN ITS MY ZONE SLOT -- 2026-11-12, the
      European HF Championship's exported year. See SentZoneKindOfQSO, the one
      rule that chooses it, and MyStationExchangeOfQSO, which applies it:

         szkCQZone        the QSO's captured CQ zone
         szkITUZone       the QSO's captured ITU zone
         szkStatedMyZone  the session's MY ZONE as stated -- the slot holds no
                          station zone (a licence year), so no captured zone
                          may replace it *)
   TSentZoneKind = (szkCQZone, szkITUZone, szkStatedMyZone);

   (* WHAT THE CABRILLO EXPORTER HAS DECIDED ABOUT ONE QSO BEFORE IT ASKS THE
      CONTEST FOR THE TWO EXCHANGE COLUMNS -- M4, 2026-10-01.

      CHOOSING THE INPUTS IS THE EXPORTER'S; ARRANGING THEM INTO COLUMNS IS THE
      CONTEST'S. The RST strings are already formatted (599, or an FT8 report
      converted), the his-QTH is already selected, and the previous record's
      values are carried by the exporter's loop -- none of that is a contest
      rule, and a contest asked to format a line must never need the log.

      A RECORD BECAUSE IT IS AN INTERFACE PARAMETER, the one exemption CLAUDE.md
      grants: it is the argument list of three virtuals, and a class here would
      need constructing and freeing per QSO for no gain.

      THERE IS NO SESSION EXCHANGE IN IT any more (M11 S9c, 2026-10-14). The
      exporter used to hand in the exchange shape the session had resolved,
      and a `case` over it chose the layout. Nine contests' shape moved with
      the STATION (ARRL 160, the 7QP, Arizona, NEQP, Texas, the Salmon Run,
      JIDX, PACC; California's two shapes print alike); those classes now test
      the station themselves, through the object PostUnit asks
      (ActiveContest, which holds it), as DescribeSession does. *)
   TCabrilloQSOContext = record
      RSTSent: string;
      RSTReceived: string;
      HisQTH: string;

      (* The previous GOOD QSO's received number, mod 1000 -- Radio YOC sends
         it back. The exporter carries it; nothing here mutates state. *)
      PreviousNumberReceived: integer;

      (* ISSUE 91: THE DIGITS OF THE HIGHEST SERIAL IN THE WHOLE LOG, sent and
         received, counted once by the exporter before the first line. A
         class that zero-pads a serial uses max(its floor, this), so every
         line of one file is as wide as the widest, and the factory never
         queries the log. Zero (an exporter that did not count, a test) is
         "no information": the class's own floor stands. *)
      SerialWidthSent: integer;
      SerialWidthReceived: integer;

      (* Settings.Contest.Title -- read by the shared helpers' 'PGA' test, an
         operator-titled event with no ContestType (inventory D7, design Q8). *)
      ContestTitle: string;
   end;

   (* WHAT THE GENERIC ADIF IMPORTER CAPTURED FOR THE CONTEST TO INTERPRET --
      M5a, 2026-10-01.

      THE IMPORTER NAMES NO CONTEST. uADIF.ApplyADIFFieldsToExchange maps the
      standard tags to the standard fields (CALL, BAND, MODE, RST, SRX, STX,
      QTH, CLASS, CQZ/ITUZ and the rest) and puts every tag whose MEANING
      depends on the contest here, as the raw text ADIF carried. Once the
      WHOLE record has been read -- so the order its tags arrived in no longer
      matters -- the contest named by its CONTEST_ID turns these into the
      fields it keeps, through ApplyADIFImport below.

      TAG SPELLINGS ARE ADIF'S, AND MEANINGS ARE THE CONTEST'S: STATE is a US
      state to one contest, the second half of the exchange to another, and a
      NAQP multiplier to a third.

      A RECORD HERE AS ELSEWHERE IN THIS UNIT BECAUSE IT IS AN INTERFACE
      PARAMETER -- the argument of a virtual. It lived in uADIF until M5a;
      uADIF re-exports it under its old name so no caller moves. *)
   TADIFRecordTemps = record
      SRX_String: string;
      STX_String: string;
      State: string;
      ARRL_Sect: string;
      VE_Prov: string;
      POTARef: string;
      SIG: string;
      SIG_Info: string;
      GridSquare: string;
      FOC_Num: string;
      APP_HQ: string;

      (* The WAG DOK and the RSGB IOTA island: written by those contests'
         exporters and, until M5a, read by nothing. *)
      DOK: string;
      IOTA: string;

      (* The two zones, each by its own tag: both are read into the one Zone,
         and uADIF.ApplyADIFZone takes the one the contest uses. *)
      CQZ: string;
      ITUZ: string;

      (* APP_N1MM_EXCHANGE1, the tag N1MM writes the contest's own exchange
         item into: a class for the Field Days, a membership number for the
         FOC Marathon. WHICH, is the contest's to say -- and the tag can arrive
         before or after CONTEST_ID, which is why it is captured and not read
         as it goes by. *)
      N1MM_Exchange1: string;

      (* OUR STATION, AS THE RECORD STATES IT -- log schema 3, stage 2. Not
         the contest's to interpret: uADIF.MyFactsFromADIF turns these into
         the row's my_* columns. Captured here because this is where a tag
         the record carries beyond ContestExchange is kept. STATION_CALLSIGN
         is MyCall; MY_POTA_REF, or MY_SIG_INFO under MY_SIG POTA, the park. *)
      MyCall: string;
      MyGridSquare: string;
      MyState: string;
      MyCounty: string;
      MyARRLSect: string;
      MySig: string;
      MySigInfo: string;
      MyPOTARef: string;
      MyIOTA: string;
      MyDXCC: string;
      MyCQZone: string;
      MyITUZone: string;
      (* MY_NAME and MY_POSTAL_CODE -- log schema 9. *)
      MyName: string;
      MyPostalCode: string;
      (* APP_TR4W_POWER_CLASS -- log schema 14. *)
      MyPowerClass: string;

      FromWSJTX: boolean;

      (* A NON-BLANK CONTEST_ID NO CONTEST ANSWERS TO, as the record wrote it
         ('' when it named one, or none). The record keeps the contest it was
         given; the import REPORTS the id (issue 119, NY4I 2026-11-19: an
         ADIF id spelled like a Cabrillo name, IL-QSO-PARTY, "would be
         non-compliant ADIF so ignore it. We could report an invalid contest
         ID"). Not the contest's to interpret -- it is never handed one. *)
      UnmatchedContestId: string;
   end;

   (* WHAT THE IMPORT KNOWS ABOUT THE SESSION IT RUNS IN.

      THE CONTEST READS NO GLOBAL, SO THE IMPORTER HANDS THESE IN AS DATA --
      the way TCabrilloQSOContext hands the exporter's decisions to a contest.
      They are the engine's own answers for the contest the OPERATOR has open,
      which is not necessarily the contest a record names (an operator can
      import another contest's log into this one), and the classless default
      below has always read them for whatever contest the record names. That
      is reproduced, not corrected.

      Operator is the logging operator -- a record with none gets it, for every
      contest, before the contest is asked. *)
   TADIFImportSession = record
      Operator: OperatorType;
      (* Does the open contest's received exchange carry a grid square --
         M11 S9b. It was the session's exchange KIND, of which the one
         reader (the base's ApplyADIFImport) tested four members: the Grid
         and Grid2 exchanges, RSTAndOrGrid and RSTAndGrid3. The open contest
         answers it (TContestBase.ReceivesGridSquareExchange). *)
      ReceivesGridSquare: boolean;
      (* The open contest's HasGridSquareMultiplier -- M11 S6 part 1b. It was
         the session's DomesticMult, of which the one reader (the base's
         ApplyADIFImport) tested one member, GridSquares. *)
      CountsGridSquares: boolean;
      (* The open contest's HasDomesticMultiplier -- M11 S6 part 2; it was
         the session's DoingDomesticMults, the kind's "not none". *)
      DoingDomesticMults: boolean;
      (* THE ENGINE'S DOMESTIC QTH LOOKUP -- issue 265, 2026-11-10. An
         imported section written as an alias ('EM') is resolved through it
         to the file's section ('EMA'), as typed entry resolves it (see
         ImportDomesticQTH). It reads the table the engine loaded for the
         OPEN contest, which is the table the import's closing rescore
         scores the record with. nil (NeutralADIFImportSession, a test's
         zeroed record) keeps the text as written. *)
      ResolveDomesticQTH: TDomesticQTHResolve;
   end;

   (* THE ENGINE'S EXCHANGE PARSERS, ONE NAMED METHOD PER FORMAT -- M11 S9d,
      2026-10-15 (plan S9d; NY4I's Q92, option 2).

      An exchange FORMAT is what an RST-and-serial, a name-and-QTH or a
      class-and-section looks like typed: which word is which, and what the
      domestic-QTH table makes of a QTH. LOGSTUFF holds one parser per format
      and they name no contest. They read the engine's tables -- the domestic
      QTH table, CTY.DAT -- so a contest class cannot link them; the engine
      hands an object that implements this class in, through the session, and
      a contest CALLS THE METHOD FOR ITS FORMAT BY NAME
      (TContestBase.ParseReceivedExchangeFormat). No enum selects one.

      UNTIL S9d this was one function taking the exchange KIND --
      LOGSTUFF.ParseExchangeShape, a `case` over ExchangeType -- and the base
      class handed it the session's kind. Each method here is one of that
      machine's reached arms, unchanged and named for the kind it answered
      ('Parse' + the member, less 'Exchange'), so a reader can find the old
      arm. Five arms no registered contest reached went with the machine.

      AN ABSTRACT CLASS, NOT A RECORD OF FUNCTION POINTERS: some fifty
      parsers, and a test double that forgets one fails by name
      (EAbstractError) instead of calling nil. LOGSTUFF's
      TEngineExchangeParsers is the one implementation the program uses; the
      unit tests hand stubs (uTestExchangeParserStub). Each method parses
      aText into aExch and answers whether the exchange is acceptable. *)
   TExchangeParsers = class
   public
      function ParseAgeAndQSONumber(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseClassDomesticOrDXQTH(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseGrid(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseGrid2(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseKidsDay(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseNZFieldDay(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseNameAndDomesticOrDXQTH(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseNameAndPossibleGridSquare(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseNameQTHAndPossibleTenTenNumber(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseQSONumberAndCoordinatesSum(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseQSONumberAndGeoCoordinates(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseQSONumberAndGridSquare(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseQSONumberAndName(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseQSONumberAndPossibleDomesticQTH(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseQSONumberAndPreviousQSONumber(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseQSONumberAndZone(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseQSONumberDomesticOrDXQTH(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseQSONumberDomesticQTH(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseQSONumberNameChapterAndQTH(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseQSONumberNameDomesticOrDXQTH(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseQSONumberPrecedenceCheckDomesticQTH(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseRSTALLJAPrefectureAndPrecedence(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseRSTAge(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseRSTAgeAndPossibleSK(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseRSTAndContinent(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseRSTAndGrid(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseRSTAndGridSquareOrRDA(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseRSTAndOrGrid(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseRSTAndPOTAPark(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseRSTAndQSONumberOrDomesticQTH(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseRSTAndQSONumberOrFrenchDepartment(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseRSTDomesticOrDXQTH(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseRSTDomesticQTH(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseRSTDomesticQTHOrQSONumber(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      (* THE RECEIVED YEAR, after an optional RS(T) -- the European HF
         Championship and KVP (2026-11-11). The word shapes of ParseRSTZone,
         and NO zone rule: it does not ask the CTY zone mode. aKind is the
         contest's stated kind (issue 298, stage 2): it says how many digits
         the year has and its range (ReceivedYearRange). Stored through
         StoreLicenceYear. *)
      function ParseRSTLicenceYear(const aText: string; aKind: TReceivedYearKind;
                                   var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseRSTLongJAPrefecture(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseRSTNameAndQTH(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      (* General QSO: RS(T), name, state and grid in any order, each word read
         by its shape -- LOGSTUFF.ProcessFreeFormRSTNameAndQTHExchange. *)
      function ParseFreeFormRSTNameAndQTH(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseRSTPossibleDomesticQTHAndPower(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseRSTPower(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseRSTPrefecture(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseRSTQSONumber(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseRSTQSONumberAndDomesticQTH(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseRSTQSONumberAndGridSquare(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseRSTQSONumberAndPossibleDomesticQTH(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseRSTQSONumberAndRandomCharacters(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseRSTQTH(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseRSTQTHNameAndFistsNumberOrPower(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseRSTZone(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseRSTZoneAndPossibleDomesticQTH(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseRSTZoneOrDomesticQTH(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
      function ParseRSTZoneOrSociety(const aText: string; var aExch: ContestExchange): boolean; virtual; abstract;
   end;

   (* THE ENGINE'S DEFAULT CW EXCHANGE MESSAGES, ONE NAMED METHOD PER SET --
      M11 S9e part 1, 2026-10-15 (plan F30; NY4I's Q92, option 2).

      Set-up (FCONTEST.FoundContest) installs default CW exchange messages
      -- the CQ, S&P and repeat exchanges and the exchange memories F3-F5,
      Alt-F3 and Alt-F4 -- after the contest has described its session. The
      routines that write them are FCONTEST's (they write the settings and
      the CW memory banks, which a contest class cannot link), so the engine
      hands an object implementing this class in and a contest CALLS THE
      METHOD FOR ITS SET BY NAME (TContestBase.WriteDefaultExchangeMessages).
      No enum selects one. The same technique as TExchangeParsers, for the
      same reason.

      UNTIL S9e this was a `case` over the session's exchange shape at the
      foot of FoundContest. Each method is one of its arms, unchanged:
        WriteNameAndState        -- NameAndDomesticOrDXQTH
        WriteRSTQSONumber        -- RSTQSONumber
        WriteRSTStateOrQSONumber -- RSTDomesticQTH, RSTAndContinent,
                                    RSTAndQSONumberOrFrenchDepartment,
                                    RSTAndQSONumberOrDomesticQTH,
                                    RSTDomesticQTHOrQSONumber
        WriteRSTZone             -- RSTZone, RSTZoneAndPossibleDomesticQTH
        WriteRSTStateOrZone      -- RSTZoneOrSociety
      The two "or" methods keep the arms' own test: the state the contest
      sends (FCONTEST.SentMyState) when it sends one, else the serial or the
      zone. aStateAfterZone is the contest's SendsStateAfterZone (CQ WW
      RTTY's), which the arm was handed. *)
   TExchangeMessageWriters = class
   public
      procedure WriteNameAndState; virtual; abstract;
      procedure WriteRSTQSONumber; virtual; abstract;
      procedure WriteRSTStateOrQSONumber; virtual; abstract;
      (* THE RST AND A LOCATION THE CONTEST NAMES (issue 481): the same set as
         a station that sends its state, with aLocation in its place -- 'DX', or
         the brace word that keys the station's own prefix. *)
      procedure WriteRSTLocation(const aLocation: string); virtual; abstract;
      procedure WriteRSTZone(aStateAfterZone: boolean); virtual; abstract;
      procedure WriteRSTStateOrZone(aStateAfterZone: boolean); virtual; abstract;
      (* THE EXCHANGE THE CONTEST STATES (issue 577): {EXCHANGE}, whose
         text is DescribeSentExchange's when it is sent. No other method
         here knows what a DX entrant sends. *)
      procedure WriteStatedExchange; virtual; abstract;
   end;

   (* CTY.DAT's zone for a callsign, in the session's zone list. *)
   TCallZoneLookup = function(const aCall: string): Byte;

   (* THE COUNTRY A WORD IS A PREFIX OF, by CTY.DAT -- its id, '' when the word
      is no country's prefix (uctydat.ctyCountryOfPrefix; issue 481). *)
   TCountryOfPrefix = function(const aWord: string): string;

   (* WHERE A REFUSAL POINTS -- the word of the typed exchange a contest's
      refusal is about, so live entry puts the caret just after it
      (LOGSTUFF's ExchangeErrorToken, Issue #1010). The engine's parsers set
      it themselves; a CLASS's refusal names its word through this. *)
   TRefusedWordMark = procedure(const aWord: string);

   (* THE ENGINE'S ONE REFUSAL OF A DOMESTIC QTH, for a class whose own rule
      finds the QTH is the word at fault (issue 509): LOGSTUFF's
      RefuseDomesticQTH, which logs the full sentence and shows aStem with the
      brief reason ('Invalid ARRL Section (DP1 not in arrlsect.dom)'). It
      writes the message itself, so the class leaves aErrorMessage empty. *)
   TDomesticQTHRefuse = procedure(const aStem, aQTH, aExchange: string);

   (* A TEXT ANSWER ABOUT A CALL THAT ONLY THE ENGINE HOLDS -- M8. '' when the
      engine has none. *)
   TCallTextLookup = function(const aCall: string): string;

   (* WHAT A CONTEST IS HANDED WHEN THE NEED-MULTIPLIER HINT ASKS IT WHICH
      DOMESTIC MULTIPLIER A CALL IMPLIES -- M8, 2026-10-02. See
      TContestBase.DomesticMultiplierFromCall.

      The contest reads no global, so the engine passes in the two answers
      the rules that moved here asked of it: the initial exchange the session
      remembers for a call (CallsignsList, loaded from the log and the
      initial-exchange file), and CTY.DAT's grid for a call. A RECORD BECAUSE
      IT IS AN INTERFACE PARAMETER, the exemption CLAUDE.md grants -- the
      same shape as TReceivedExchangeSession. A nil lookup is "no service",
      which a rule answers as ''.

      CountryOfCall (Q50, 2026-10-15) is CTY.DAT's country ID for a call --
      what uCallSignRoutines.RussianStationOblast and RussianID are asked of,
      so "is this a Russian station" is the country's answer, never the
      call's first letters. *)
   TMultiplierHintLookups = record
      InitialExchangeOf: TCallTextLookup;
      GridOfCall: TCallTextLookup;
      CountryOfCall: TCallTextLookup;
   end;

   (* WHICH ZONE LIST A CONTEST'S ZONE MULTIPLIER COUNTS -- M11 S5,
      2026-10-14. See TContestBase.ZoneMultiplierZones.

      zmzNotCQOrITU covers TWO cases on purpose, because every reader treats
      them alike: no zone multiplier at all, and one the contest numbers
      itself (the European HF Championship's year licensed, the NZART
      branch, the RF Championship's seven zones). Whether a contest counts a
      zone multiplier at all is TContestBase.HasZoneMultiplier (S5 part 2).

      THIS IS NOT THE CTY ZONE MODE. ZoneModeType (TContestBase.ZoneMode, from
      cfCQZoneMode) says which zone CTY.DAT gives a logged call; this says
      which list the multiplier counts. They disagreed for the Croatian (ITU
      counted over a CQ lookup) until NY4I ruled Q95 on 2026-12-15 and its
      lookup became ITU; CW Open no longer counts zones (issue 277). Keep the
      two facts apart all the same: they are different questions. *)
   TZoneMultiplierZones = (zmzNotCQOrITU, zmzCQZones, zmzITUZones);

   (* WHAT A CONTEST SAYS ABOUT A RECEIVED DOMESTIC QTH -- M11 S6 part 1,
      2026-10-14. See TContestBase.DomesticMultiplierFromQTH.

      dqaDecided: the contest's own rule has answered, and the domestic file
      is not consulted. dqaLookUpDomesticFile: the engine's domestic-file
      lookup follows -- the base's answer, and what the old kind arms did for
      DomesticFile, NumericID and, through a fall-through kept exactly, the
      IOTA reference (plan F6). *)
   TDomesticQTHAnswer = (dqaDecided, dqaLookUpDomesticFile);

   (* A SET OF EXTENDED MODES -- the modes a contest sends to its own export
     file (TContestBase.DistinctAdditionalExportModes). *)
   TExtendedModes = set of ExtendedModeType;

   (* THE FORMAT OF A CONTEST'S SECOND EXPORT FILE (issue 272, NY4I
     2026-11-19). defNone: the contest has none. defADIF: the QSOs of
     DistinctAdditionalExportModes are written to an ADIF file of their own
     and LEFT OUT of the Cabrillo (Vermont: FT8/FT4 go in an ADIF, never in
     the Cabrillo). *)
   TDistinctExportFormat = (defNone, defADIF);

const
   (* THE TWO STANDARD ZONE LISTS' SIZES -- the counts LOGDUPE's
      `case ZoneMult of` gave CQZones and ITUZones until M11 S5. Eight and
      seven contests count them, so each is stated once. *)
   CQ_ZONE_MULTIPLIERS = 40;
   ITU_ZONE_MULTIPLIERS = 75;

(* A CQ ZONE, not an unset or a mistyped one. *)
function IsCQZone(aZone: integer): boolean;

type
   (* Declared below; the session record names it. *)
   TContestBase = class;

   (* WHAT A CONTEST IS HANDED WITH A TYPED EXCHANGE -- M5b, 2026-10-02.

      The counterpart of TADIFImportSession: the contest reads no global, so
      the engine passes in what it knows about the session, its parsers and
      the engine services a rule needs. A RECORD BECAUSE IT IS AN INTERFACE
      PARAMETER, the exemption CLAUDE.md grants.

      Parsers IS THE ENGINE'S PARSER FOR EACH FORMAT (M11 S9d) -- see
      TExchangeParsers. It replaced the session's exchange KIND and the one
      function that took it: a contest no longer says which kind it runs, it
      calls the parser for its format.

      ExchangeFormatOf SAYS WHOSE FORMAT TO PARSE IN, and nil -- what the
      engine hands -- means the contest being asked. It exists for one
      contest: IN7QPNE hands its judging party the session with itself
      named here, so the party's rules judge an exchange parsed in IN7QPNE's
      format. Until S9d that came for free: the party parsed the session's
      KIND, which was IN7QPNE's.

      CallWindowHasCall says the exchange is being entered against a call in
      the call window -- live entry. SAC's rule acts only then.

      MarkRefusedWord names the word a class's refusal is about (nil: no
      caret service; a class asks Assigned first). RTC's serial-0 refusal is
      its first reader (2026-10-23).

      RefuseDomesticQTH refuses a QTH the contest's file does not hold, in
      the words every engine parser uses (nil: no service; a class asks
      Assigned first). Sweepstakes' unknown section is its reader.

      ResolveDomesticQTH is the session's domestic table's answer for a word
      (LOGDUPE.DomesticQTHAndKeyOf, the lookup typed entry runs; the ADIF
      import's TADIFImportSession carries the same one). nil: no service, so
      a reader takes the word as typed. IN7QPNE's county-line rule is its
      first reader (issue 85): a queued county may be typed as an alias
      (ANDME, TOLCT), and only the table knows which party's county it is.

      CountryOfPrefix is CTY.DAT's answer to "is this word a country's prefix"
      -- what a DX station sends in many QSO parties (issue 481). nil: no
      country file to ask, so no word is known to be one. *)
   TReceivedExchangeSession = record
      Parsers: TExchangeParsers;
      ExchangeFormatOf: TContestBase;
      ZoneOfCall: TCallZoneLookup;
      IsDomesticQTH: TDomesticQTHTest;
      CallWindowHasCall: boolean;
      MarkRefusedWord: TRefusedWordMark;
      RefuseDomesticQTH: TDomesticQTHRefuse;
      ResolveDomesticQTH: TDomesticQTHResolve;
      CountryOfPrefix: TCountryOfPrefix;
   end;

   (* A LIST OF IDENTIFIERS A CONTEST ANSWERS TO -- see FormerADIFContestIds. *)
   TContestIdList = array of string;

   (* THE MULTIPLIER SHEET'S COUNTS AND THE QSO COUNTS, as the score reads
      them: by band (AllBands included), by mode (CW, Digital, Phone and
      Both), and for the multipliers by kind. The application copies them
      out of the sheet; the contest never sees the sheet itself. *)
   TScoreMultTotals = array[BandType, CW..Both, RemainingMultiplierType] of longint;
   TScoreQSOTotals = array[BandType, CW..Both] of longint;

   (* WHAT THE FINAL SCORE IS COMPUTED FROM -- M6, 2026-10-02, stage 3 of
      the three scoring stages (docs/CONTEST_OWNERSHIP_DESIGN.md 7.7).

      FILLED BY THE APPLICATION, which owns the log and the sheet
      (uScoreTotals.GatherScoreTotals); the contest reads these and never a
      global. A field arrives with the first rule that needs it, as in
      TStationContext.

      A RECORD BECAUSE IT IS AN INTERFACE PARAMETER -- the argument of the
      score virtuals below -- which is the one exemption CLAUDE.md grants. It
      is pure data with no behaviour; a class would have to be constructed,
      filled and freed by every caller for no gain, as TCabrilloQSOContext
      records for the export.

      THE "Session" FIELDS ARE THE SESSION'S, NOT THE CONTEST'S TRAITS, for
      the reason TCabrilloQSOContext states: set-up (DescribeSession) and the
      operator's statements set them per station, and today's score has
      always read the session's answer. *)
   TScoreTotals = record
      (* The QSO points stored in the log, summed -- for a single-band entry,
         the points of that band only (LOGDUPE's TotalQSOPoints). *)
      QSOPoints: longint;

      (* THE DIGITAL QSOs' SHARE OF QSOPoints -- issue 129 (2026-11-18), for
         a contest whose digital QSOs take a multiplier of their own (the
         South Dakota QSO Party: CW/phone points x geographic multipliers,
         plus digital points x grids). The same band rule as QSOPoints, so
         QSOPoints - DigitalQSOPoints is the CW and phone points
         (LOGDUPE's TotalDigitalQSOPoints, summed by AddToTotalQSOPoints).
         Read by no base formula: a contest that does not ask is unchanged. *)
      DigitalQSOPoints: longint;

      (* QTCs counted as points: TotalNumberQTCsProcessed when QTCs are
         enabled, else 0. Every contest with QTCs on has always added them. *)
      QTCPoints: longint;

      Mults: TScoreMultTotals;
      QSOs: TScoreQSOTotals;

      (* AllBands, or the one band a single-band entry scores (SingleBand). *)
      ScoredBand: BandType;

      (* Does the session count any multiplier at all? False when the four
         Active* multiplier kinds are all None. *)
      SessionCountsMultipliers: boolean;

      (* WHEN THE LOG SAYS ITS CONTEST STARTED -- the contest row's
         start_time, UTC, as TLogRepository.LogStartTime read it when the log
         was opened; 0 when the row records none. Q35 (2026-10-17) is its
         first reader, through LogContestYear below.

         A LOG FACT, NOT A STATION FACT AND NOT THE CLOCK: a 2026 log reopened
         in 2029 carries 2026 here. Nothing WRITES start_time yet (Q99 seeds
         it at New Contest), so today it is 0 for every log and the year comes
         from the QSOs. *)
      LogStartTime: TDateTime;

      (* The session's exchange stood here until M11 S7 (2026-10-14): its one
         reader, CombineScore's FISTS test, is FISTS's own formula now. (Its
         DX multiplier kind stood beside it until M11 S4 part 2.) *)

      (* ~~LiveSessionTally~~ stood here: a count kept while the program ran,
         not from the log -- Missouri's peak-hour tally, 0 after every reload.
         DELETED with TContestBase.TalliesLiveQSO at Q32 (NY4I, 2026-10-15;
         built 2026-10-17): the bonus is counted over the view, from each
         QSO's own logged time, like every other bonus. *)
   end;

   (* A READ-ONLY VIEW OF THE LOGGED QSOs -- what a bonus rule reads (M6).

      EVERY QSO THAT COUNTS TOWARD THE TOTALS (QSOCountsTowardTotals): the
      set the log's loader adds to the sheet when a contest is opened, in log
      order, and every QSO live entry has counted since. Dupes are in it, as
      they are in the loader's walk; a rule that does not want them says so
      (TContestBase.CountsTowardBonus).

      AN ABSTRACT CLASS AND NOT AN ARRAY, so the contest can only READ: there
      is no Add here. The application keeps its list beside the totals
      (uScoreTotals says why, with the measurement); a test hands in its own
      TLoggedQSOList. *)
   TLoggedQSOView = class
   public
      function Count: integer; virtual; abstract;
      function QSO(aIndex: integer): ContestExchange; virtual; abstract;
      (* QSO aIndex's OWN STATION -- its my_* columns (log schema 3, stage 3),
         which a whole-log rule reads instead of today's settings: where a
         rover was for each QSO. NotCapturedMyFacts for a QSO that recorded
         none, which a rule reads as "the session's" (ruling A). A view that
         keeps no stations answers that for every QSO. *)
      function MyFacts(aIndex: integer): TQsoMyFacts; virtual;
   end;

   (* A VIEW HELD IN MEMORY -- what a test fills, and what the application
      keeps beside the totals (uScoreTotals). *)
   TLoggedQSOList = class(TLoggedQSOView)
   private
      FQSOs: array of ContestExchange;
      (* In step with FQSOs. *)
      FMyFacts: array of TQsoMyFacts;
      FCount: integer;
   public
      procedure Add(const aQso: ContestExchange); overload;
      procedure Add(const aQso: ContestExchange;
                    const aMyFacts: TQsoMyFacts); overload;
      function MyFacts(aIndex: integer): TQsoMyFacts; override;
      (* Empties the list and keeps its storage, for the next fill. *)
      procedure Clear;
      function Count: integer; override;
      function QSO(aIndex: integer): ContestExchange; override;
   end;

   (* ONE PART OF A SCORE -- issue 86 (NY4I, 2026-11-15: option 1). A
      contest that is several contests scored at once (IN7QPNE: four QSO
      parties) states each part's numbers; the score display renders them as
      its hint. DATA ONLY: the wording is the display's. *)
   TScorePart = class
   private
      FCaption: string;
      FQSOs: longint;
      FPoints: longint;
      FMultipliers: longint;
      FScore: longint;
   public
      constructor Create(const aCaption: string;
                         aQSOs, aPoints, aMultipliers, aScore: longint);
      (* The part's name as the operator knows it -- a contest's DisplayName. *)
      property Caption: string read FCaption;
      property QSOs: longint read FQSOs;
      property Points: longint read FPoints;
      property Multipliers: longint read FMultipliers;
      property Score: longint read FScore;
   end;

   (* THE PARTS, IN THE CONTEST'S ORDER -- what DescribeScoreParts fills. Owns
      its parts. Empty for every contest scored as one. *)
   TScoreParts = class
   private
      FParts: array of TScorePart;
   public
      destructor Destroy; override;
      procedure Add(const aCaption: string;
                    aQSOs, aPoints, aMultipliers, aScore: longint);
      procedure Clear;
      function Count: integer;
      function Part(aIndex: integer): TScorePart;
   end;

   (* A STATION WHOSE CONTACT EARNS A BONUS -- DECLARED DATA (M6).

      The contest LISTS its bonus stations; the base counts them over the view
      (TContestBase.BonusPoints). The contests that have them -- Missouri's
      W0MA and K0GQ, the Salmon Run's W7DX, British Columbia's VA7ODX --
      differ only in these three values and in which contacts and modes they
      credit, which are the two virtuals beside BonusPoints. Points is paid
      as often as Scope says (TBonusStationScope). *)
   TBonusStationScope = (
      (* ONCE, whatever band or mode -- Missouri's W0MA and K0GQ. *)
      bsOnce,
      (* ONCE IN EACH MODE the contest credits (CW, digital, phone; FM is
         phone) -- the Salmon Run's W7DX. *)
      bsOncePerMode,
      (* ONCE ON EACH BAND IN EACH MODE -- British Columbia's VA7ODX, "Any
         QSO with ... VA7ODX will be worth an additional 20 points", where
         "the same station may be worked ... on each band on CW and Phone"
         (#88, 2026-10-26) -- and Wisconsin's W9FK below 50 MHz. *)
      bsOncePerBandAndMode,
      (* EACH CONTACT accepted by CountsTowardBonus -- Arkansas's WR5P. *)
      bsPerQSO
   );

   TBonusStation = record
      Call: string;
      Points: longint;
      Scope: TBonusStationScope;
   end;
   TBonusStationList = array of TBonusStation;

   (* EVERY VALUE A CONTEST'S SET-UP MAY STATE -- M7a, 2026-10-02.

      One member per value FCONTEST.FoundContest's per-contest arms wrote for
      a contest that has a class: the engine's Active* choices the arms made
      per station, the session settings, the CW exchange messages, what a
      contest sends where MY STATE goes (SentState -- never written into MY
      STATE since M9a), and the domestic file. A member
      arrives with the first contest that states it -- the arms of the
      CLASSLESS contests set more (a zone multiplier, an initial exchange,
      the R150S list) and those join when their contest gains a class.

      M7b (2026-10-02) brought the first of them: the initial exchange and
      the zone multiplier (JIDX, JTDX, KCJ), the DX multiplier limit (NEQP,
      7QP -- DELETED at #88 round 3, 2026-10-26: nothing in D7 or here ever
      READ it; the 7QP's cap of 10 is its CombineWithMultipliers now), the
      R150S list (CQ-M, Gagarin Cup, OZCHR teams), and JIDX's
      refusal of the shared zone-exchange messages (gone at M11 S9e part 1:
      the contest's own choice of messages). M7b batch 2 brought the
      last two the arms wrote: the initial-exchange cursor at the start (IRTS,
      RAEM) and the DXCC multiplier by band (CQMM). *)
   TSessionValue = (
      svExchange,
      svBand, svMode, svDomesticMultByBand, svAllowDupeQSOs,
      svInitialExchange,
      svInitialExchangeCursorAtStart, svDXCCMultByBand,
      svR150SMode,
      svMultByBand, svQSOByMode, svQSOByBand,
      svWARCEnabled, svHFEnabled,
      svContestName, svSentState, svDomesticFile,
      svLiteralDomesticQTH, svDigitalModeEnable, svExchangeMemoryEnable,
      svSprintQSYRule, svMultipleBands, svMultipleModes,
      svInitialExchangeOverwrite, svQSONumberByBand,
      svMinitourDuration, svContactsPerPage, svQTCEnable, svRfoblMode,
      svAutoDupeEnableCQ, svAutoDupeEnableSAndP,
      svCQExchangeCW, svSPExchangeCW, svRepeatSPExchangeCW, svQSLCW,
      svQuickQSLCW1, svQSOBeforeCW, svCallOkNowCW,
      (* THE DIGITAL SET (issue 464): stated by DescribeDigitalMessages,
         never by DescribeSession, and applied by
         FCONTEST.ApplyContestDigitalMessages. *)
      svDigitalCQExchange, svDigitalSPExchange, svDigitalRepeatSPExchange,
      svDigitalQSL, svDigitalQuickQSL, svDigitalQSOBefore, svDigitalCallOkNow,
      svRSTQSONumberExchangeMemories, svOperatorNameSet);
   TSessionValues = set of TSessionValue;

   (* A FUNCTION-KEY MEMORY A CONTEST'S SET-UP FILLS.

      NAMED, NOT CODED: the engine's key codes are TRDOS constants (Tree's F1
      is CHR(112)), and a contest class does not reach into TRDOS for them.
      FCONTEST's applier translates; the class says which key it means. Only
      the keys some contest fills are here. *)
   TSessionMemoryKey = (smkF1, smkF2, smkF3, smkF4, smkF5, smkF6, smkF7, smkF8,
                        smkAltF1, smkAltF2, smkAltF3, smkAltF4, smkAltF5,
                        smkAltF6, smkAltF7);

   (* The CQ memories, the exchange (search-and-pounce) memories, or the
      exchange memories' CAPTIONS -- the key's label in the function-key
      window (the RTC contest names F4 'NR' and F5 'Cl+Ex'; M7b batch 2). *)
   TSessionMemoryBank = (smbCQ, smbExchange, smbExchangeCaption);

   (* ONE MEMORY A CONTEST FILLS -- an element of TSessionDefaults' list.

      A RECORD BECAUSE IT IS AN INTERFACE PARAMETER, the exemption CLAUDE.md
      grants: it is what the defaults object hands FCONTEST's applier, and it
      is pure data. *)
   TSessionMemory = record
      Bank: TSessionMemoryBank;
      Mode: ModeType;
      Key: TSessionMemoryKey;
      Text: string;
   end;

   (* WHAT A CONTEST WANTS ITS SESSION TO START FROM -- M7a, 2026-10-02
      (docs/CONTEST_OWNERSHIP_DESIGN.md section 4.2).

      FILLED BY THE CONTEST (TContestBase.DescribeSession), APPLIED BY
      FCONTEST (ApplySessionDefaults), the only writer. The class touches no
      global: it says what it wants, and the program decides how that reaches
      the engine. That is what lets a test construct a contest, hand it a
      station and read back what it would set up, without booting TR4W.

      A CLASS, NOT A RECORD, because every value has THREE states and a record
      field has two. A contest that names no exchange must leave the engine's
      exchange exactly as the head wrote it -- the trait, or the operator's
      statement -- and "not stated" cannot be spelled as a value of
      ExchangeType, WarcEnabled or the state sent (an empty one is a real
      statement: Canada Day sends none for a non-VE station). So each setter
      records that its value was stated, and the applier writes only what
      was. It also owns two ordered lists, the domestic countries and the
      memories. It is created and freed by the one caller, FoundContest.

      A STATED VALUE OVERWRITES, AS THE ARM DID. Today's precedence is kept
      exactly: the head applies the contest's traits and the operator's
      statements (FCONTEST.ApplyContestTraits), then this, so a value a
      contest states here wins over a statement made BEFORE the CONTEST line
      and loses to one made after it -- what the arm always did. *)
   TSessionDefaults = class
   private
      FStated: TSessionValues;
      FExchange: ExchangeType;
      FBand: BandType;
      FMode: ModeType;
      FDomesticMultByBand: TAdditionalMultByBand;
      FInitialExchange: InitialExchangeType;
      FDXCCMultByBand: TAdditionalMultByBand;
      FMinitourDuration: TTourDuration;
      FContactsPerPage: TContactsPerPage;
      FFlags: array[TSessionValue] of boolean;
      FTexts: array[TSessionValue] of string;
      FDomesticCountries: array of string;
      FMemories: array of TSessionMemory;

      procedure Stated(aValue: TSessionValue);
      procedure SetExchange(aValue: ExchangeType);
      procedure SetBand(aValue: BandType);
      procedure SetMode(aValue: ModeType);
      procedure SetDomesticMultByBand(aValue: TAdditionalMultByBand);
      procedure SetInitialExchange(aValue: InitialExchangeType);
      procedure SetDXCCMultByBand(aValue: TAdditionalMultByBand);
      procedure SetMinitourDuration(aValue: TTourDuration);
      procedure SetContactsPerPage(aValue: TContactsPerPage);
      function GetFlag(aIndex: integer): boolean;
      procedure SetFlag(aIndex: integer; aValue: boolean);
      function GetText(aIndex: integer): string;
      procedure SetText(aIndex: integer; const aValue: string);
      procedure AddMemory(aBank: TSessionMemoryBank; aMode: ModeType;
                          aKey: TSessionMemoryKey; const aText: string);
   public
      (* DID THE CONTEST STATE THIS VALUE? The applier writes nothing else. *)
      function IsStated(aValue: TSessionValue): boolean;

      (* THE ENGINE'S CHOICES -- ActiveExchange, ActiveBand, ActiveMode,
         DomesticMultByBand and tAllowDupeQSOs. (DXMult went with the DX kind
         at M11 S4 part 2, DomesticMult with the domestic kind at M11 S6 part
         2: the contest answers HasDXMultiplier and HasDomesticMultiplier.) *)
      property Exchange: ExchangeType read FExchange write SetExchange;
      property Band: BandType read FBand write SetBand;
      property Mode: ModeType read FMode write SetMode;
      property DomesticMultByBand: TAdditionalMultByBand
         read FDomesticMultByBand write SetDomesticMultByBand;
      property AllowDupeQSOs: boolean index Ord(svAllowDupeQSOs)
         read GetFlag write SetFlag;

      (* The session's InitialExchange (uContestSession, M10 S9a) -- M7b.
         (ZoneMult went with the zone kind at M11 S5 part 2: the contest
         answers HasZoneMultiplier. DXMultLimit stood beside it until #88
         round 3, 2026-10-26: no reader, in D7 or here.) *)
      property InitialExchange: InitialExchangeType
         read FInitialExchange write SetInitialExchange;

      (* THE INITIAL EXCHANGE'S CURSOR AT THE START OF THE WINDOW -- M7b
         batch 2. The engine's InitialExchangeCursorPos (LOGWIND), which the
         IRTS and RAEM arms set to AtStart; True is AtStart, False AtEnd. A
         flag and not the engine's type, which is TRDOS's to declare. *)
      property InitialExchangeCursorAtStart: boolean
         index Ord(svInitialExchangeCursorAtStart) read GetFlag write SetFlag;

      (* DXCCMultByBand -- the CQMM arm's dmbbAllBand (M7b batch 2), the
         DXCC twin of DomesticMultByBand. *)
      property DXCCMultByBand: TAdditionalMultByBand
         read FDXCCMultByBand write SetDXCCMultByBand;

      (* ~~SuppressZoneExchangeMessages~~ (M7b) stood here: the JIDX contests
         refused the closing set-up's zone-exchange messages. It went at M11
         S9e part 1 -- the messages are each contest's own choice
         (TContestBase.WriteDefaultExchangeMessages), and the JIDX choose
         none. *)

      (* THE SESSION'S SETTINGS -- each is the setting of the same name. *)
      property MultByBand: boolean index Ord(svMultByBand) read GetFlag write SetFlag;
      property QSOByMode: boolean index Ord(svQSOByMode) read GetFlag write SetFlag;
      property QSOByBand: boolean index Ord(svQSOByBand) read GetFlag write SetFlag;
      property WARCEnabled: boolean index Ord(svWARCEnabled) read GetFlag write SetFlag;
      property HFEnabled: boolean index Ord(svHFEnabled) read GetFlag write SetFlag;
      property LiteralDomesticQTH: boolean index Ord(svLiteralDomesticQTH)
         read GetFlag write SetFlag;
      property DigitalModeEnable: boolean index Ord(svDigitalModeEnable)
         read GetFlag write SetFlag;
      property ExchangeMemoryEnable: boolean index Ord(svExchangeMemoryEnable)
         read GetFlag write SetFlag;
      property SprintQSYRule: boolean index Ord(svSprintQSYRule)
         read GetFlag write SetFlag;
      property MultipleBands: boolean index Ord(svMultipleBands)
         read GetFlag write SetFlag;
      property MultipleModes: boolean index Ord(svMultipleModes)
         read GetFlag write SetFlag;
      property InitialExchangeOverwrite: boolean index Ord(svInitialExchangeOverwrite)
         read GetFlag write SetFlag;
      property QSONumberByBand: boolean index Ord(svQSONumberByBand)
         read GetFlag write SetFlag;
      property QTCEnable: boolean index Ord(svQTCEnable) read GetFlag write SetFlag;
      property RfoblMode: boolean index Ord(svRfoblMode) read GetFlag write SetFlag;
      property R150SMode: boolean index Ord(svR150SMode) read GetFlag write SetFlag;
      property AutoDupeEnableCQ: boolean index Ord(svAutoDupeEnableCQ)
         read GetFlag write SetFlag;
      property AutoDupeEnableSAndP: boolean index Ord(svAutoDupeEnableSAndP)
         read GetFlag write SetFlag;
      property MinitourDuration: TTourDuration
         read FMinitourDuration write SetMinitourDuration;
      property ContactsPerPage: TContactsPerPage
         read FContactsPerPage write SetContactsPerPage;
      property ContestName: string index Ord(svContestName) read GetText write SetText;

      (* WHAT THE STATION SENDS WHERE MY STATE GOES, IN THIS CONTEST -- a
         contest that sends nothing there for a station outside its country
         (Canada Day, the Russian DX contests) or the grid in its place (the
         Russian cups).

         IT WAS `MyState` UNTIL M9a (2026-10-02), AND THE APPLIER WROTE IT
         INTO THE STATION'S MY STATE. That was design 7.11's defect: MY STATE
         is the operator's, stored in settings/tr4w.json, so a later save
         carried the contest's value out of the contest. FCONTEST's applier
         now holds it as the SESSION's sent state (FCONTEST.SentMyState) and
         MY STATE is never written by set-up. Every reader of the sent
         exchange asks SentMyState. *)
      property SentState: string index Ord(svSentState) read GetText write SetText;

      (* THE DOMESTIC FILE, without its extension -- what the head chose,
         overwritten. An EMPTY one is a statement too: it leaves DOMESTIC
         FILENAME as it stood (the ALRS cup's non-capital Russian station). *)
      property DomesticFile: string index Ord(svDomesticFile) read GetText write SetText;

      (* THE CW EXCHANGE MESSAGES -- CQ EXCHANGE, S&P EXCHANGE and the rest. *)
      property CQExchangeCW: string index Ord(svCQExchangeCW) read GetText write SetText;
      property SPExchangeCW: string index Ord(svSPExchangeCW) read GetText write SetText;
      property RepeatSPExchangeCW: string index Ord(svRepeatSPExchangeCW)
         read GetText write SetText;
      property QSLCW: string index Ord(svQSLCW) read GetText write SetText;
      property QuickQSLCW1: string index Ord(svQuickQSLCW1) read GetText write SetText;
      property QSOBeforeCW: string index Ord(svQSOBeforeCW) read GetText write SetText;
      property CallOkNowCW: string index Ord(svCallOkNowCW) read GetText write SetText;

      (* THE DIGITAL EXCHANGE MESSAGES (issue 464), the same seven as above
         for a Digital (RTTY, PSK) send; see TContestBase.DescribeDigitalMessages. *)
      property DigitalCQExchange: string index Ord(svDigitalCQExchange)
         read GetText write SetText;
      property DigitalSPExchange: string index Ord(svDigitalSPExchange)
         read GetText write SetText;
      property DigitalRepeatSPExchange: string index Ord(svDigitalRepeatSPExchange)
         read GetText write SetText;
      property DigitalQSL: string index Ord(svDigitalQSL) read GetText write SetText;
      property DigitalQuickQSL: string index Ord(svDigitalQuickQSL)
         read GetText write SetText;
      property DigitalQSOBefore: string index Ord(svDigitalQSOBefore)
         read GetText write SetText;
      property DigitalCallOkNow: string index Ord(svDigitalCallOkNow)
         read GetText write SetText;

      (* THE RST-AND-SERIAL EXCHANGE MEMORIES, as FCONTEST's shared set-up
         for that exchange writes them (UK/EI's non-UK station). A shared
         arm, asked for by name rather than copied: it carries a per-language
         caption, and it is the same set the session's closing exchange
         set-up writes for every RST-and-serial contest. *)
      procedure UseRSTQSONumberExchangeMemories;

      (* THE OPERATORS' NAMES FROM TRMASTER.DTA, INDEXED FOR THE SESSION --
         asked for, not stated: FCONTEST's applier builds LOGSCP's operator
         name set (InitOperatorNameSet), which the POTA exchange shape reads to
         tell a name from a park or a state. It is built once per run and
         never unbuilt, so there is nothing to state False. POTA's FoundContest
         arm called it last; the applier calls it last. (2026-10-13, design
         Q6.) *)
      procedure UseOperatorNameSet;

      (* DOMESTIC COUNTRIES, in the order AddDomesticCountry is to see them. *)
      procedure AddDomesticCountry(const aID: string);
      procedure AddDomesticCountries(const aIDs: array of string);
      function DomesticCountryCount: integer;
      function DomesticCountry(aIndex: integer): string;

      (* FUNCTION-KEY MEMORIES, applied in the order they were set. *)
      procedure SetCQMemory(aMode: ModeType; aKey: TSessionMemoryKey;
                            const aText: string);
      procedure SetExchangeMemory(aMode: ModeType; aKey: TSessionMemoryKey;
                                  const aText: string);
      (* An exchange memory's CAPTION, in the same ordered list. *)
      procedure SetExchangeCaptionMemory(aMode: ModeType; aKey: TSessionMemoryKey;
                                         const aText: string);
      function MemoryCount: integer;
      function Memory(aIndex: integer): TSessionMemory;
   end;

   (* ------------------------------------------------------------------------
      M9a (2026-10-02): WHAT A CONTEST TELLS THE DISPLAY AND THE REPORTS.

      EVERY TYPE BELOW IS DATA THE UI ASKS FOR. A contest never touches a
      form, a canvas or a global: the New Contest dialog, the totals window,
      the summary sheet, the Cabrillo writer and the score-posting clients
      ask the contest (ContestIdentity) and render the answer. Each stood as a
      `case Contest of` or an `if Contest = ...` in the unit that renders it.
      ------------------------------------------------------------------------ *)

   (* ONE OF THE STATION'S OWN FIELDS THE NEW CONTEST DIALOG MAY ASK FOR --
      each is the MY ... command of the same name, which is what the dialog
      queues the answer as. It was uNewContest's InitialCommands, a list
      private to the dialog; a contest has to be able to name a field
      without reaching into a UI unit, so the list lives here and the dialog
      reads it. *)
   TNewContestField = (ncfMyCheck, ncfMyFDClass, ncfMyGrid, ncfMyFOC, ncfMyIOTA,
                       ncfMyName, ncfMyPark, ncfMyPrec, ncfMyQTH, ncfMySection,
                       ncfMyState, ncfMyZone, ncfMyPostalCode, ncfMyLicenseYear,
                       ncfMyPrefecture, ncfMyPowerClass,
                       (* MY POWER, the value ARRL DX sends. The same station
                         fact as MY POWER CLASS, asked under its other name. *)
                       ncfMyPower,
                       (* MY MEMBER NO, a club member number (schema 15,
                         2026-12-10). The PCC, Arktika Spring and the
                         Marconi Club QSO Party ask it. *)
                       ncfMyMemberNo,
                       (* MY BRANCH NUMBER -- the Jock White Field Day. *)
                       ncfMyBranchNumber);

   (* WHAT ONE STEP OF A PROMPT DOES, in the dialog's own terms:
        npkField             offer the field's row (the next free one);
        npkFieldWithComment  offer the row, then put the text in the comment;
        npkIAmIn             show the "I am in <region>" box;
        npkIAmInCaption      show the box with this caption as it stands. *)
   TNewContestPromptKind = (npkField, npkFieldWithComment, npkIAmIn, npkIAmInCaption);

   (* WHAT KIND OF VALUE A STARTUP FIELD TAKES -- the dialog picks the control
      and the keyboard filter from it, and Pattern says what is legal. nitAny
      is every prompt that stated no type, which is all of them before this
      type existed. nitParkList is one or more POTA parks, chosen from the
      dialog's park list (issue 398). nitParkState is the state those parks
      are in, asked only when they do not say (issue 400): the dialog shows,
      changes and hides the row as parks are chosen. *)
   TNewContestInputType = (nitAny, nitAlpha, nitNumeric, nitAlphaNumeric,
                           nitParkList, nitParkState);

   (* ONE STEP -- the element of TNewContestPrompts' two lists. A RECORD
      BECAUSE IT IS AN INTERFACE PARAMETER, as TSessionMemory is: pure data
      the prompts object hands the dialog. *)
   TNewContestPrompt = record
      Kind: TNewContestPromptKind;
      Field: TNewContestField;
      Text: string;
      (* WHAT THE ROW IS LABELLED, when not its field's command name -- '' is
         the command name, as before. The European HF Championship and KVP
         ask for the licence year, and read "License year" rather than the
         command name MY LICENSE YEAR (NY4I, 2026-11-11). The label is only
         what the operator reads: the command queued is still the field's
         (uNewContest.RowCommand), as for the host-area MY COUNTY label. *)
      RowLabel: string;
      (* WHAT THE OPERATOR MAY TYPE -- a whole-value regular expression, and
         the kind of value it is. '' and nitAny are "anything", which is what
         every prompt that predates them means. *)
      Pattern: string;
      InputType: TNewContestInputType;
   end;

   (* WHAT THE NEW CONTEST DIALOG ASKS FOR WHEN THIS CONTEST IS CHOSEN -- M9a.

      TWO ORDERED LISTS, because the dialog asks at two moments: when the
      contest is CHOSEN, and when its "I am in ..." box is TICKED. Each step
      is what one line of the dialog's two `case SelectedContest of` did,
      in the order it did it -- the order matters, because rows are handed
      out in the order the fields are asked for, and the last comment wins.

      A CLASS, NOT A RECORD, for TSessionDefaults' reason: it owns two
      ordered lists and the steps that fill them. Filled by
      TContestBase.DescribeNewContestPrompts; read and freed by the dialog. *)
   TNewContestPrompts = class
   private
      FOnChoice: array of TNewContestPrompt;
      FWhenInside: array of TNewContestPrompt;
      procedure AddChoice(aKind: TNewContestPromptKind; aField: TNewContestField;
                          const aText, aRowLabel: string);
   public
      (* THE CTY COUNTRY OF MY CALL, as the dialog has it, for a contest whose
         rows depend on which side the entrant is on (ARRL DX). SET BEFORE
         DescribeNewContestPrompts. '' is "not known" -- no call typed yet, or
         a caller asking what the contest could ever ask (/NEWCONTESTPROMPTS,
         ContestUsesStationFact) -- and such a contest then asks every row. *)
      MyCountry: string;

      (* WHEN THE CONTEST IS CHOSEN. *)
      procedure AskField(aField: TNewContestField);
      procedure AskFieldWithComment(const aComment: string; aField: TNewContestField);
      (* The same, with the row labelled aRowLabel instead of the field's
         command name -- see TNewContestPrompt.RowLabel. *)
      procedure AskFieldWithCommentAndLabel(const aComment: string;
                                            aField: TNewContestField;
                                            const aRowLabel: string);
      (* THE CONTEST STATES EVERYTHING ABOUT ONE STARTUP FIELD: which
         predefined field the answer lands in, the row's label, the sentence
         the operator reads, what is legal to type, and what kind of value it
         is. The fields are all predefined (TNewContestField is a closed set
         backed by a real variable and a real column); the contest only says
         which it needs and how to ask for it. *)
      procedure AddStartUpField(aField: TNewContestField; const aRowLabel,
                                aPrompt, aPattern: string;
                                aType: TNewContestInputType);
      (* "I am in <aRegion>" -- the dialog supplies the words around it. *)
      procedure OfferIAmIn(const aRegion: string);
      (* The box with aCaption as it stands (the IOTA's island station). *)
      procedure OfferIAmInCaption(const aCaption: string);

      (* WHEN THE "I AM IN" BOX IS TICKED -- every arm of the ticked case
         offered one row with a comment. *)
      procedure AskFieldWithCommentWhenInside(const aComment: string;
                                              aField: TNewContestField);
      (* The same, with the row labelled aRowLabel -- see
         TNewContestPrompt.RowLabel (issue 51: a club membership number
         asked under a MY STATE label). *)
      procedure AskFieldWithCommentAndLabelWhenInside(const aComment: string;
                                                      aField: TNewContestField;
                                                      const aRowLabel: string);
      (* THE PARKS BEING ACTIVATED (issue 398): the same step, for MY PARK,
         stating that its value is a list of parks. *)
      procedure AskParkListWhenInside(const aComment: string);
      (* THE STATE THOSE PARKS ARE IN (issue 400), after AskParkListWhenInside.
         aComment is shown when the operator has to type it. *)
      procedure AskParkStateWhenInside(const aComment, aRowLabel: string);

      function ChoiceCount: integer;
      function Choice(aIndex: integer): TNewContestPrompt;
      function InsideCount: integer;
      function Inside(aIndex: integer): TNewContestPrompt;
   end;

   (* WHERE THE STATION IS DECIDES WHAT IT ENTERS -- issue 217 (NY4I,
      2026-11-05: the Florida QSO Party asked a Florida station for its
      county under a MY STATE label, and took anything typed).

      A QSO party's own QTH is ONE field holding one of two things: the
      station's COUNTY when it is inside the host area, its state, province
      or DX when it is outside. Set-up tells them apart by asking whether
      the value is a KEY of the party's county file (FCONTEST.
      FoundMyStateInDomFile). This is what the New Contest dialog needs to
      ask the same question first: an "I am in <Area>" box, and inside it a
      drop-down of exactly those keys, so nothing it offers can set the
      station up out of state.

      Field         the row it governs -- the field the prompts already ask
                    for (MY STATE), so what is queued does not change.
      Area          the words of the box, "I am in <Area>" (QSOPartyArea).
      HostStates    the two-letter states the area IS, blank-separated -- a
                    station outside the area cannot be from one: 'FL', or
                    the 7QP's eight. Typed outside, one would set the
                    station up out of the area it is in.
      PlacesFile    the .dom, without its extension, whose KEYS are the
                    in-area QTHs -- the in-state test's own file.
      PlaceLabel    the row's label while the box is ticked; '' is the
                    dialog's MY COUNTY. A party whose places are not counties
                    names them (the Hawaii QSO Party's districts, #118).
      InsideNotice  the notice while the box is ticked, %s the Area; '' is
                    the dialog's "choose your county" notice.
      OutsideTakesSection  True when a station OUTSIDE the area sends its
                    ARRL or RAC SECTION, not its state or province (the
                    Pennsylvania QSO Party, NY4I 2026-11-20): the free-entry
                    row then takes a section or DX, and is prefilled with
                    the station's MY SECTION. False (the base) for every
                    other party.

      A RECORD BECAUSE IT IS AN INTERFACE PARAMETER -- pure data one getter
      answers, as TTotalsDisplay is. *)
   TNewContestHostArea = record
      Field: TNewContestField;
      Area: string;
      HostStates: string;
      PlacesFile: string;
      PlaceLabel: string;
      InsideNotice: string;
      OutsideTakesSection: boolean;
   end;

   (* WHERE THE "I AM IN <REGION>" BOX IS, IN CTY TERMS -- issue 167. The New
      Contest dialog locates MY CALL at OK and, when the call and the box
      disagree, asks the operator once (uNewContestHome.IAmInVerdict).

      Countries     CTY country IDs, blank-separated, exactly as CTY spells
                    them ('VE CY0 CY9'). Empty: the region is Continent.
      Continent     the region when it is a whole continent (North America);
                    UnknownContinent when Countries says it.
      HomeIsInside  True when EVERY call of the region is inside the box, so
                    a home call with the box cleared is a contradiction too.
                    False when the box is only part of the region (New
                    England is part of K): only a ticked box with a call
                    outside the region is asked about.

      A RECORD BECAUSE IT IS AN INTERFACE PARAMETER -- pure data one getter
      answers, as TNewContestHostArea is. *)
   TNewContestHome = record
      Countries: string;
      Continent: ContinentType;
      HomeIsInside: boolean;
   end;

   (* WHAT THE TOTALS WINDOW SHOWS DIFFERENTLY FOR THIS CONTEST -- M9a
      (uTotal.UpdateTotals2). A RECORD BECAUSE IT IS AN INTERFACE PARAMETER --
      the answer of one getter, pure data -- as TScoreTotals is.

      ShowsModeShares: when QSOs count per mode and both CW and phone have
      QSOs, the left column shows each mode's SHARE of the QSOs ('CW: 60%',
      'PH: 40%') in place of the per-mode QSO rows -- the OZCHR teams'
      display. The domestic-multiplier captions are the row labels for the
      domestic multipliers: all modes, and per mode on CW and on phone.

      The prefix-multiplier captions are the same three labels for the
      prefix multipliers' row (issue 277, 2026-11-11): 'Prefixes', unless the
      contest's key is something else -- the CW Open's is the whole worked
      callsign, so its row says so.

      The zone-multiplier captions are the same three for the zone row
      (2026-11-11): 'Zones', 'CW Zone', 'Ph Zone', unless the contest's "zone"
      is something else -- the European HF Championship's and KVP's is the
      year of first license, kept in the zone slot. *)
   TTotalsDisplay = record
      ShowsModeShares: boolean;
      DomesticMultsCaption: string;
      DomesticMultsCaptionCW: string;
      DomesticMultsCaptionPhone: string;
      PrefixMultsCaption: string;
      PrefixMultsCaptionCW: string;
      PrefixMultsCaptionPhone: string;
      ZoneMultsCaption: string;
      ZoneMultsCaptionCW: string;
      ZoneMultsCaptionPhone: string;
   end;

   (* HOW THIS CONTEST'S SUMMARY SHEET COUNTS -- M9a
      (PostUnit.WriteScoreInformationToSummarySheet). A RECORD BECAUSE IT IS
      AN INTERFACE PARAMETER, as TTotalsDisplay is.

      MultiplierPerBandModeRow: each multiplier column of a band/mode row
      shows 1, and the total row shows the number of rows -- Winter Field
      Day's "one multiplier for each band and mode worked".
      ClaimedScoreIsQSOPoints: the claimed-score line states the QSO point
      total, not the final score -- ARRL Field Day's sheet. *)
   TSummarySheetLayout = record
      MultiplierPerBandModeRow: boolean;
      ClaimedScoreIsQSOPoints: boolean;
   end;

   (* THE MULTIPLIER KINDS ONE COLUMN ADDS TOGETHER. *)
   TRemainingMultiplierKinds = set of RemainingMultiplierType;

   (* ONE MULTIPLIER COLUMN OF THE 3830SCORES.COM SUMMARY TABLE -- the
      column's heading, as the sponsor's 3830 form spells it ('Zones',
      'Countries', 'State/Prov', 'DX'), and the kinds of the multiplier sheet
      (uMults.MTotals) whose counts it shows, added together. A RECORD BECAUSE
      IT IS AN INTERFACE PARAMETER, as TSummarySheetLayout is. *)
   T3830MultiplierColumn = record
      Title: string;
      Kinds: TRemainingMultiplierKinds;
   end;

   T3830MultiplierColumns = array of T3830MultiplierColumn;

   (* WHAT THIS CONTEST'S 3830SCORES REPORT SHOWS -- PostUnit.ExportTo3830Scores
      (NY4I, CQ WW SSB 2026: "allow the contest class to tell the main program
      what to show in the 3830scores report as they can all be different").
      The multiplier columns, left to right. THE ROWS ARE NOT HERE: they are
      the bands the contest credits (UsesBand), so a contest states its bands
      once. See TContestBase.Get3830Summary and uScore3830Report. *)
   T3830SummaryLayout = record
      MultiplierColumns: T3830MultiplierColumns;
   end;

   (* AN OPERATING AID A SPONSOR MAY FORBID -- M9a. WRTC is the contest that
      forbids them: no Super Check Partial (the master file and its window),
      no DX cluster, no live score posting. The menus, OpenTR4WWindow and
      LOGEDIT's Super Check Partial ask TContestBase.PermittedOperatingAids. *)
   TOperatingAid = (oaSuperCheckPartial, oaDXCluster, oaScorePosting);
   TOperatingAids = set of TOperatingAid;

   (* ONE PIECE OF WHAT WE SEND. sepLocation is what a contest sends in the
      state's place: a state, province, county, prefix or DX. *)
   TSentPart = (sepRST, sepSerial, sepCall, sepName, sepLocation, sepZone,
                sepGrid, sepClass, sepSection, sepPrecedence, sepCheck,
                sepPrefecture, sepMemberNo, sepYear, sepTime,
                sepAge, sepCoordinates, sepBranchNumber);

   (* THE EXCHANGE WE SEND, AS THE CONTEST STATES IT -- issue 577; NY4I,
      2026-12-26: "shouldn't the exchange info all come from the contest class".
      The contest names the parts in order (TContestBase.DescribeSentExchange);
      the log's exchange_sent, the UDP broadcast, HamScore, the main window, the
      messages and the ADIF STX_STRING read them here. The Cabrillo column keeps
      its own widths, and uTestSentExchangeDisplay holds it to the same values.

      The text is the logged spelling: 599, never 5NN. A part whose value is
      empty is left out. *)
   TSentParts = set of TSentPart;

   TSentExchange = class
   private
      FMissing: TSentParts;
      FMyCall: string;
      FMy: TMyStationExchange;
      FQso: ContestExchange;
      FParts: array of TSentPart;
      FTexts: array of string;
      function Joined(const aReport: string; aWithCall: boolean): string;
   public
      constructor Create(const aMyCall: string; const aMy: TMyStationExchange;
                         const aQso: ContestExchange);
      procedure Add(aPart: TSentPart; const aText: string);

      procedure RST;
      procedure Serial;
      procedure Call;
      procedure Name;
      procedure State;
      procedure StateOrDX;
      procedure StateOrSerial;
      procedure StateOrZone;
      procedure Location(const aText: string);
      procedure Zone;
      procedure TwoDigitZone;
      procedure Grid;
      procedure GridOf(const aGrid: string);
      (* The first four characters of MY GRID. *)
      procedure Grid4;
      procedure EntryClass;
      procedure Section;
      procedure Precedence;
      procedure Check;
      procedure Prefecture(const aText: string);
      procedure MemberNo(const aText: string);
      procedure BranchNumber;
      procedure Year(const aText: string);
      procedure TimeUTC(const aText: string);

      function Count: integer;
      function Has(aPart: TSentPart): boolean;
      function Text: string;
      (* For a line that already carries our call (Cabrillo). *)
      function TextWithoutCall: string;
      (* With the report as it goes out on the air: 5NN on CW. *)
      function TextOnAir(const aReport: string): string;
      (* As a program message holds it, for the CW sender to key: the serial
         is '#', our call '\' and the time ',', so each is sent the way that
         character always was. A serial with something added to it (PCC's
         '123/M') is keyed as written. *)
      function MessageText(const aReport: string): string;

      (* The parts the contest asked for that had no value. *)
      property Missing: TSentParts read FMissing;
      property My: TMyStationExchange read FMy;
      property Qso: ContestExchange read FQso;
   end;

   (* WHAT A CONTEST CAN TELL ABOUT THE WORKED STATION beyond the words it sent.
      A member arrives with the first contest that needs it. *)
   TWorkedStationFact = (wsfState);

   (* See TContestBase.DescribeWorkedStation. *)
   TWorkedStationFacts = class
   private
      FQso: ContestExchange;
      FTexts: array[TWorkedStationFact] of string;
      function GetText(aFact: TWorkedStationFact): string;
   public
      constructor Create(const aQso: ContestExchange);
      procedure State(const aText: string);
      property Qso: ContestExchange read FQso;
      property Texts[aFact: TWorkedStationFact]: string read GetText;
   end;

   (* THE CONTEST'S YES/NO FACTS, AS ONE SET -- M10 S5, 2026-10-14.

      These were the nine bits of the contest's ContestsBooleanArray word,
      and the members are declared IN BIT ORDER (cfQSOByBand is bit 0,
      cfRTCCapable bit 8), so a set compares bit for bit with the word while
      the word exists (plan S8 deletes it; the base stopped reading it at
      M10 S6 and answers []). The word is gone, so no ordinal is a contract:
      cfErmakSpecification (bit 4) was deleted with issue 74 (2026-11-22),
      and nothing stores, sends or prints the set as a number. Each member
      answers the property of the same name on TContestBase:

        cfQSOByBand, cfQSOByMode       a station may be worked once per
                                       band / per mode
        cfMultByBand, cfMultByMode     a multiplier counts per band / mode
        cfVHFBandsEnabled             the VHF bands are on
        cfCQZoneMode                   CTY.DAT answers CQ zones; absent
                                       means ITU zones (ZoneMode)
        cfCountsDomesticCountries      a domestic country counts as one
        cfRTCCapable                   HamScore's real-time contact upload

      A SET, NOT NINE VIRTUALS, on the radio factory's model
      (TRadioCapabilitySet): a contest states ONE line that a reader can
      take in at a glance, the members cannot be stated twice or disagree,
      and a fact added later is a member, not a getter in 186 classes. The
      nine properties are still asked by name and are answered from it. *)
   TContestFlag = (
      cfQSOByBand,
      cfQSOByMode,
      cfMultByBand,
      cfMultByMode,
      cfVHFBandsEnabled,
      cfCQZoneMode,
      cfCountsDomesticCountries,
      cfRTCCapable
      );
   TContestFlags = set of TContestFlag;

   (* A RECEIVED VALUE THAT HAS A BOX ONLY WHERE A CONTEST NAMES IT -- Edit
      QSO's Contest Specific group (issue 486, NY4I's reading (a),
      2026-12-20). One member per box:
        csvMemberNumber  the worked station's member number
                         (ContestExchange.TenTenNum, rcvd_member_no)
        csvClubMember    the club member's mark it sent
                         (ContestExchange.RcvdIsClubMember)
        csvITURegion     the ITU region a maritime mobile sends
                         (ContestExchange.RcvdITURegion)
        csvParks         the park or parks the worked station is in, a list
                         (uReceivedParks; issue 399)
        csvPrefecture    the Japanese prefecture's number, for the contest
                         that keeps it in its own field
                         (ContestExchange.Prefecture)
      TContestBase.ContestSpecificValues states which a contest shows.

      THE REST ARE NOT STATED THERE (issue 571): a contest already states that
      it receives an age, a chapter, a check, a class, a power or a precedence,
      in ReceivedExchangeFields. ContestShowsSpecificValue reads that one
      statement; a second one could disagree with it. *)
   TContestSpecificValue = (csvMemberNumber, csvClubMember, csvITURegion,
                            csvParks, csvPrefecture,
                            csvAge, csvChapter, csvCheck, csvClass, csvPower,
                            csvPrecedence);
   TContestSpecificValues = set of TContestSpecificValue;

   TContestBase = class
   private
      FContest: TContestHandle;
      (* The contest's id -- its stored name, uContestRegistry.ContestId,
         read once at construction (Q108 S2). *)
      FId: string;
      FStation: TStationContext;
      (* True once SetStation has been called -- see HasStation. *)
      FHasStation: boolean;
      (* THE STATION OF THE QSO BEING SCORED -- what ScoreQSO was handed, for
         the length of that one call; NotCapturedMyFacts otherwise. *)
      FScoringMyFacts: TQsoMyFacts;
      (* ScoreQSO's steps against whatever FStation holds -- see ScoreQSO. *)
      procedure ScoreQSOWithStation(var aQso: ContestExchange);
   protected
      (* "MY BOX'S REGION IS MY DOMESTIC COUNTRIES" -- issue 167. For an
         override of DescribeNewContestHome whose box names exactly the
         countries its DescribeSession states (Canada, Ireland, Spain ...):
         the list is read from that one statement, on a station that has no
         country yet, so it is never typed twice. HomeIsInside is True.
         False when the session states none for such a station: there is
         nothing to check against. *)
      function HomeIsDomesticCountries(out aHome: TNewContestHome): boolean;

      (* THE GETTERS BEHIND THE PROPERTIES BELOW.

         PROPERTIES RATHER THAN BARE FUNCTIONS, on NY4I's question and to match
         the radio factory, which publishes 27 of them in the same shape --
         `property radioPort: integer read GetRadioPort write SetRadioPort`.

         The call syntax is identical either way in Pascal, so this changes no
         caller. What it buys is the seam: a property can later gain a check
         before the value is returned, a setter, or a cached field, without any
         call site moving -- and a descendant overrides the GETTER, so the
         property stays declared once.

         The split is WHAT A CONTEST IS versus WHAT IT DOES. These are the
         former. CalculateQSOPoints, ValidateClass, ValidateDXQTH and the
         exchange formatters take arguments and do work, so they stay
         methods. *)
      function GetDisplayName: string; virtual;
      function GetCabrilloName: string; virtual;
      function GetADIFContestId: string; virtual;
      function GetFormerADIFContestIds: TContestIdList; virtual;
      function GetWA7BNMId: integer; virtual;
      function GetSubmissionEmail: string; virtual;
      function GetDomesticFileName: string; virtual;
      function GetFriendlyName: string; virtual;
      function GetQRZRUId: integer; virtual;
      function GetInitialExchangeKind: InitialExchangeType; virtual;
      function GetExchangeKind: ExchangeType; virtual;

      (* WHEN THE CONTEST RUNS -- Q99 step A, 2026-11-16. A string in the
         grammar of uContestSchedule (docs/CONTEST_SCHEDULES_README.md):
         UTC operating periods as ';'-separated clauses, or the deliberate
         'unscheduled' (General QSO, POTA). DATA ONLY: the class never reads
         a clock, parses, sorts or touches a control; the caller parses it
         once and resolves it against one UTC "now" it captured itself.

         THE BASE ANSWERS '' -- NOT YET STATED, undated and sorted last. That
         is never 'unscheduled', and it is not a default a class may lean on:
         uTestContestSchedule keeps the contests still pending in a visible
         list that only shrinks, and a new contest states its own from its
         first commit (ADDING_A_CONTEST.md A3). Nothing restricts opening a
         contest or logging a QSO by it. *)
      function GetSchedule: string; virtual;

      (* WHICH FIELDS THE RECEIVED EXCHANGE CARRIES -- M11 S9a, 2026-10-14
         (docs/CONTEST_FACTORY_M11_PLAN.md S9a). Start-up puts the answer
         in LOGDUPE.ExchangeInformation, which the log-string parses
         (LOGDUPE, LOGSTUFF), LOGSUBS2's age message, the ADIF RST and zone
         tags (POSTUNIT) and the external logger read.

         It was LOGDUPE.SetUpExchangeInformation, a `case` over the
         session's exchange shape. Each contest now states its own list by
         calling a named helper in uExchangeFields (NY4I's ruling on Q92):
         no enum selects one. A contest whose exchange depends on the
         station tests the station here as DescribeSession does, through
         the same predicate (Station is ActiveContest's).

         THE BASE MARKS NOTHING -- what the machine gave the classless
         DUMMYCONTEST (UnknownExchange had no arm). Every registered contest
         states its list, on its class or its family base. *)
      function GetReceivedExchangeFields: ExchangeInformationRecord; virtual;

      (* THE FORMAT A TYPED EXCHANGE IS PARSED IN -- M11 S9d, 2026-10-15
         (docs/CONTEST_FACTORY_M11_PLAN.md S9d). The base ParseReceivedExchange
         asks this for the plain parse; a rule a contest adds goes on
         ParseReceivedExchange, around it.

         It was LOGSTUFF.ParseExchangeShape, a `case` over the session's
         exchange shape that the base handed the session's kind. Each contest
         now calls the engine's parser for its format by name, on aParsers
         (NY4I's ruling on Q92: no enum selects one). A contest whose format
         depends on the station tests the station here as DescribeSession
         does, through the same predicate as its field list (Station is
         ActiveContest's); one whose format depends on the TEXT chooses by the
         text (Arktika Spring, the PCC).

         THE BASE PARSES NOTHING AND ANSWERS False -- what the machine gave
         the classless DUMMYCONTEST (UnknownExchange had no arm). Every
         registered contest states its format, on its class or its family
         base; uTestExchangeParse fails for one that does not. *)
      function ParseReceivedExchangeFormat(const aText: string;
                                           aParsers: TExchangeParsers;
                                           var aExch: ContestExchange): boolean; virtual;

      (* THE DEFAULT CW EXCHANGE MESSAGES SET-UP INSTALLS -- M11 S9e part 1,
         2026-10-15 (docs/CONTEST_FACTORY_M11_PLAN.md F30). The procedure
         behind SetUpDefaultExchangeMessages: a contest calls the engine's
         writer for its set by name, on aMessages (TExchangeMessageWriters),
         or calls none.

         It was a `case` over the session's exchange shape at the foot of
         FCONTEST.FoundContest. A contest whose set depends on the station
         tests the station here as DescribeSession does, through the same
         predicate as its field list and parse format (Station is
         ActiveContest's).

         THE BASE WRITES NOTHING -- what the `case` did for every shape it
         had no arm for, the classless DUMMYCONTEST's among them. Most
         contests write none: their messages come from DescribeSession's
         memories and LogCfg's defaults. uTestExchangeKindReaders pins every
         contest at every roster station. *)
      procedure WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters); virtual;

      (* THE ADIF STX_STRING -- OUR SIDE OF THE EXCHANGE. The base writes what
         the contest states it sends, DescribeSentExchange's parts, so the file,
         the log and the messages cannot disagree (issue 577). Until 2026-12-27
         each contest stated the string a second time.

         OVERRIDE IT ONLY WHERE THE PARTS ARE KNOWN NOT TO BE THE ANSWER, and
         say why there: uTestADIFSentExchange names each contest that does.

         A plain TContestBase is no contest: it raises EContestNotStated
         and TryFormatADIFSentExchange reports it (plan F26). *)
      function GetADIFSentExchange(const aMy: TMyStationExchange;
                                   const aQso: ContestExchange): string; virtual;

      (* WHAT WE SEND, IN ORDER -- see TSentExchange (issue 577). THE BASE STATES
         NOTHING, and a registered contest that leaves it there fails
         uTestSentExchangeDisplay. *)
      procedure DescribeSentExchange(aSent: TSentExchange); virtual;

      (* THE TWO CABRILLO EXCHANGE COLUMNS -- M11 S9c, 2026-10-14
         (docs/CONTEST_FACTORY_M11_PLAN.md S9c). The getters behind
         FormatCabrilloSentExchange and FormatCabrilloReceivedExchange: each
         contest states the column it writes by calling a named helper in
         uCabrilloExchange (NY4I's ruling on Q92: no enum selects one), or
         builds its own. They were a `case` over the session's exchange shape,
         uCabrilloExchange.FormatCabrilloExchangeOfKind, which this base
         called for every contest without an override.

         The worked QSO carries the serials; aCtx what the exporter decided
         about it (the formatted RSTs, the his-QTH it selected, the previous
         record's values). A contest whose exchange depends on the station
         tests the station here as DescribeSession does (Station is
         ActiveContest's -- PostUnit asks that object).

         THE BASE PRINTS THE ERROR MARKER IN BOTH COLUMNS -- what the machine
         gave the classless DUMMYCONTEST (UnknownExchange had no arm), and the
         loud answer for a contest that forgets to state its columns (Issue
         #1043). Every registered contest states both, on its class or its
         family base. *)
      function GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                       const aQso: ContestExchange;
                                       const aCtx: TCabrilloQSOContext): string; virtual;
      function GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                           const aQso: ContestExchange;
                                           const aCtx: TCabrilloQSOContext): string; virtual;

      (* DOES THE RECEIVED EXCHANGE CARRY A GRID SQUARE? -- M11 S9b. The
         generic ADIF import reads GRIDSQUARE into the exchange of a contest
         that does (the base's ApplyADIFImport, through the import session).
         True for the Grid and Grid2 exchanges (ARRL Digi, WW Digi, Batavia
         FT8, Makrothen) and for the RST-and-grid exchange (the three ARRL
         VHF contests, the CQ VHF, the Stew Perry). THE BASE ANSWERS FALSE.
         Not HasGridSquareMultiplier: the Digi contests carry a grid and count
         no grid multiplier. *)
      function GetReceivesGridSquareExchange: boolean; virtual;
      function GetIsUSQSOParty: boolean; virtual;
      function GetHostState: string; virtual;

      (* WHICH ADIF TAG CARRIES THE QSO'S Power FIELD -- M4, 2026-10-01.

         The Power field holds what the parser put there, and that MEANS
         different things per contest: a power for ARRL DX, the FOC
         membership number for the FOC Marathon. ADIF has a tag for each, and
         which one applies is the contest's knowledge, so uADIF.EmitADIFRecord
         asks rather than testing `ceContest = FOCMARATHON`. The base answers
         RX_PWR, what every other contest has always written. *)
      function GetADIFPowerTag: string; virtual;

      (* DOES ADIF EXPORT WRITE A CONTEST_ID FOR THIS CONTEST? -- M4.

         True for every contest, except an operating mode that is not a contest
         at all: General QSO and POTA say False. uADIF.EmitADIFRecord asks; it
         used to test `ceContest in [POTA, GENERALQSO]`, and POTA kept a test
         of its own there until it gained its class (2026-10-13, design Q6).
         The id itself is still answered -- the score-posting clients send
         it. *)
      function GetWritesADIFContestId: boolean; virtual;

      (* WHAT CONTEST SET-UP READS BESIDES THE ROW -- M2, 2026-10-01.

         FCONTEST.FoundContest's head used to read these straight out of
         ContestsBooleanArray, a word of flag bits per contest. They are facts
         about the contest -- whether a station may be worked once per band or
         per mode, whether a multiplier counts per band or per mode, whether
         the VHF bands are on, which zone list CTY.DAT answers with, whether a
         domestic country counts as a country -- so the contest states them,
         and set-up asks the contest (FCONTEST.ApplyContestTraits).

         A CONTEST STATES THEM ALL AT ONCE, in GetFlags (M10 S5, 2026-10-14):
         every registered contest states its set, in its leaf or -- for the
         CW/SSB pairs, whose set is their family's rule -- on its family base.
         The getters below are NOT virtual any more; each answers from the
         set, so there is one statement per contest and nothing to disagree
         with it.

         THE BASE ANSWERS THE EMPTY SET (M10 S6) -- DUMMYCONTEST's word, 0 --
         and reads no table; Test_MovedRowValuesStillMatchTheArray proves
         every stated set equal to its row, bit by bit, until plan S8 deletes
         the row. *)
      function GetFlags: TContestFlags; virtual;
      function GetQSOByBand: boolean;
      function GetQSOByMode: boolean;
      function GetMultByBand: boolean;
      function GetMultByMode: boolean;
      function GetVHFBandsEnabled: boolean;
      function GetCountsDomesticCountries: boolean;

      (* CQ ZONES OR ITU ZONES -- which list CTY.DAT answers a zone from.

         A STATED MAPPING, NOT A CAST, and that is the fix for inventory defect
         #2 (docs/CONTEST_OWNERSHIP_DESIGN.md section 8.2a). The head wrote
         `ZoneModeType(<flag test> = 0)`: a Boolean cast to an enum. Delphi 7
         gave True the ordinal 1, so the D7 program got ITUZoneMode for a
         contest without the bit and CQZoneMode for one with it. FPC gave 255
         for True -- measured in the contest matrix, 160 of 185 contests --
         which is neither member, so every `case CTY.ctyZoneMode of` in
         uctydat matched no arm and a zone came back 0.

         The array's own legend states the rule this restores: ciCQZoneMode0
         is "ITU ZONE MODE", ciCQZoneMode1 is "CQ ZONE MODE". The bit is
         identical in D7's VC.pas for every contest (compared 2026-10-01).
         Since M10 S5 it is the set's cfCQZoneMode, mapped here. *)
      function GetZoneMode: ZoneModeType;

      (* A QSO PARTY'S OTHER DOMESTIC FILE -- the one an IN-STATE station
         loads. DomesticFileName is the file every other station loads: for a
         state party, the host's counties. '' for a contest that is not a QSO
         party. Default '' (M10 S6); it used to be the QSOParties entry the
         row's P indexed, and since M10 S5 every one of the 22 contests with
         an entry states its own file. *)
      function GetInStateDomesticFileName: string; virtual;

      (* THE AREA A QSO PARTY'S NEW CONTEST PROMPT NAMES -- M10 S5.

         The QSOParties entry's StateName: a two-letter state for a
         single-state party, and for the others what the dialog showed --
         the 7QP's '7th area', 'IN7QPNE', British Columbia's 'VE7'. NOT
         HostState, which was two letters only when it was derived from the
         table (VC.USQSOPartyStateName, deleted at M10 S6).
         Default '' -- not a QSO party (M10 S6). TContestStateQSOPartyBase
         answers its HostState, and the three that are not a two-letter state
         state their own. ASKED BY: the base's DescribeNewContestPrompts and
         the matrix's contest list (since M10 S6). ADIF's STATE asked it too
         (the two-letter ones only) until Q76/Q89, 2026-10-16; it is the
         worked station's now -- ADIFWorkedStationState. *)
      function GetQSOPartyArea: string; virtual;

      (* THE LAST BIT OF THE ROW'S FLAG WORD -- M10 S0, 2026-10-14.

         RTCCapable: the contest takes HamScore's real-time contact upload
         (uHamScore, RTC_CAPABLE_BIT). A member of the set like the others;
         uHamScore's contact upload asks it since M10 S6 (it read
         ContestsBooleanArray before). The matrix does not record it.

         ErmakSpecification stood beside it (MainUnit's ERMAK menu and header
         store) and was deleted with issue 74, 2026-11-22. *)
      function GetRTCCapable: boolean;

      (* DOES THIS CONTEST MARK A REPEATED CONTACT AS A DUPE? -- M3, 2026-10-01.

         A SPONSOR'S DUPE POLICY, AND IT WAS SPELLED AS A POINT METHOD.
         LOGSUBS2 skipped the dupe flag when the global ActiveQSOPointMethod
         was AlwaysOnePointPerQSO, whose only meaning beside OnePointPerQSO is
         VC.pas's own note "Ignores dupes". So the rule was "this contest counts
         every contact", reached through the scoring vocabulary -- and an
         operator's QSO POINT METHOD line reached it too, although it is a
         statement about points.

         THE BASE SAYS TRUE (M10 S4, 2026-10-14). It read the row -- True
         unless the row's point method was AlwaysOnePointPerQSO -- until the
         point method was deleted as a concept. Exactly two rows held that
         value, INTERNETSPRINT and YOUTHCHAMPIONSHIPRF, and they are exactly
         the two classes that override this to say False; so the constant is
         the row's answer for every contest, DUMMYCONTEST included. A contest
         that ignores dupes states it here. *)
      function GetMarksDupes: boolean; virtual;

      (* ~~GetCountyLineCountiesMax~~ AND ~~GetCountyLineAllowed~~ ARE NOT HERE.
         They are on TContestStateQSOPartyBase -- 2026-09-29, NY4I: "Arktika
         Spring is clearly not a qso party so I am not sure why that would be in
         the conversation of two counties", and "ARRL-DIGI is not of course
         either."

         A COUNTY LINE IS A QSO-PARTY CONCEPT, so putting it on the root made
         every contest in the program answer a question only about twenty of
         them can be asked -- and three classes duly answered it, two of which
         (Arktika Spring, ARRL Digital) have no counties at all.

         Moving it down is not tidiness. Nothing outside the QSO-party
         hierarchy can now EXPRESS a county-line rule, which is the same guard
         "a base must never ask which contest it is" buys one level up. *)

      (* THE CABRILLO QSO: LINE LAYOUT.

         A CONTEST-SHAPED FACT THAT WAS WRITTEN AS `if Contest = ...` IN
         PostUnit -- ARKTIKA-SPRING uses a narrower line than everything else --
         which is precisely the shape this factory exists to remove.

         SEPARATE FROM THE EXCHANGE COLUMNS. FormatCabrilloSentExchange and
         FormatCabrilloReceivedExchange arrange the columns; this is the line
         they are placed into, and a contest overrides either without the
         other -- Arktika Spring states its line and keeps the shared columns.

         The base answers CabrilloQSOLineFormatDefault, and PostUnit asks every
         contest through ContestIdentity, so a contest changes nothing here
         until it overrides. *)
      function GetCabrilloQSOLineFormat: string; virtual;

      (* THE WIDTH OF THE CALL COLUMNS A QSO: LINE PADS TO -- the Marconi Day
         review (NY4I, 2026-12-12). The Cabrillo 3.0 template gives each call 13
         columns; every contest wrote 7 for its own call, and 7 is the base's
         answer so no other line moves. A contest whose sponsor's robot reads
         fixed columns states 13 here and lays its exchange columns out to
         match. *)
      function GetCabrilloCallWidth: integer; virtual;

      (* A CATEGORY-TRANSMITTER THE HEADER STATES WHEN THE OPERATOR LEFT IT
         BLANK, for a single-op log: '' (none) in the base. Marconi Day's
         sponsor asks for ONE. An operator's own value always wins, and a
         multi-op log never gets the default. *)
      function GetCabrilloDefaultTransmitter: string; virtual;

      (* DOES THE SPONSOR REPLY BY E-MAIL TO THE EMAIL HEADER TAG? False in the
         base. True makes an export from the open summary window REFUSE while
         the tag is blank (the window stays, so the operator can add it); a
         headless export logs a warning and writes the file. *)
      function GetCabrilloUsesEmailTag: boolean; virtual;

      (* THE CONTEST'S BONUS STATIONS -- declared data, M6. The base has none.
         See TBonusStation and BonusPoints. *)
      function GetBonusStations: TBonusStationList; virtual;

      (* WHAT THE DISPLAY AND THE REPORTS ASK -- M9a. See the properties. *)
      function GetTotalsDisplay: TTotalsDisplay; virtual;
      function GetSummarySheet: TSummarySheetLayout; virtual;
      (* THE 3830SCORES REPORT'S MULTIPLIER COLUMNS -- see the property
         Summary3830. *)
      function Get3830Summary: T3830SummaryLayout; virtual;
      function GetRequiresCabrilloLocation: boolean; virtual;
      function GetReportsRunningScore: boolean; virtual;
      function GetPermittedOperatingAids: TOperatingAids; virtual;
      function GetOffersQTCs: boolean; virtual;
      function GetQTCsOnlyWithEurope: boolean; virtual;
      function GetOffersParkTools: boolean; virtual;
      function GetEditsWorkedState: boolean; virtual;
      function GetSubmitsLogToARRL: boolean; virtual;
      function GetCabrilloOverlayCategories: TArray<string>; virtual;
      function GetCabrilloStationCategories: TArray<string>; virtual;
      function GetZoneColumnHeading: string; virtual;
      function GetPrefixColumnHeading: string; virtual;
      function GetQTHColumnHeading: string; virtual;
      function GetQTHColumnItemsPerLine: integer; virtual;
      function GetMyZoneIsAStationZone: boolean; virtual;
      function GetReceivedYearKind: TReceivedYearKind; virtual;

      (* WHAT THE UI ITSELF ASKS -- M9b. See the properties. *)
      function GetIsActive: boolean; virtual;
      function GetShowsContestStatus: boolean; virtual;
      function GetHasQSOPoints: boolean; virtual;
      function GetMaximumContestDates: integer; virtual;
      function GetMinimumOffTimeMinutes: integer; virtual;
      function GetBandStepIncludesWARC: boolean; virtual;
      function GetPowerFieldIsFOCNumber: boolean; virtual;

      (* WHICH CONTEST THIS INSTANCE IS -- READABLE BY SUBCLASSES, AND NOT TO BE
         BRANCHED ON.

         It exists for diagnostics and for the few places that legitimately need
         to name the contest in a message. A subclass that reads it to decide
         BEHAVIOUR has reintroduced the thing this class removes: state the
         behaviour as an override, or as a trait on the base. *)
      property Contest: TContestHandle read FContest;

      (* THE CONTEST'S ID -- its stored name (for a legacy contest, its
         ContestTypeSA spelling). The base's name fallbacks and its log
         messages read it; the same rule as Contest applies. *)
      property Id: string read FId;

      (* The station, as it was when this contest object was made or last
         refreshed.  Subclasses read this instead of the globals. *)
      property Station: TStationContext read FStation;
   public
      (* aContest is the registry's handle (Q108 S2). The registry makes
         the identity objects; a test makes one with
         Create(ContestHandleOf(<member>)). *)
      constructor Create(aContest: TContestHandle); virtual;

      (* IS THIS THE CONTEST aQso WAS LOGGED IN? -- 2026-10-17. For a caller
         holding an object that carries the station (ActiveContest) and a
         record that may belong to another contest: uADIF.EmitADIFRecord
         asks the station-carrying object only for its own contest's QSOs,
         and the identity object for any other ("a logged QSO reads its
         record"). It is a question, not a handle: Contest stays protected so
         that nothing branches on it. *)
      function IsContestOfQso(const aQso: ContestExchange): boolean;

      property DisplayName: string read GetDisplayName;
      property CabrilloName: string read GetCabrilloName;
      property ADIFContestId: string read GetADIFContestId;
      property Schedule: string read GetSchedule;

      (* DOES THIS CONTEST NAME ITS LOG BY SESSION, NOT ONLY BY DATE? (NY4I,
         2026-12-17: "with multiple CWT's in one day, the date could be an
         issue ... the contest [defines] the format of its database name").
         The base answers False: one running of the contest per date, so the
         name is contest, date, callsign. A contest with SEVERAL sessions in a
         day (the CWT: Thursday 03:00 and 07:00 UTC; the CW Open: three) answers
         True and the START of the session a log made at aNowUTC is for, which
         the name then carries as date and time in Z ("CWOPS 2026-12-17 0700Z
         NY4I.db"). A deliberate, documented answer; uTestLogNaming pins which
         contests state True. *)
      function LogNameSessionStart(const aNowUTC: TDateTime;
                                   out aStartUTC: TDateTime): boolean; virtual;

      (* WHAT THIS CONTEST ADDS TO ITS LOG'S FILE NAME, between the date (and
         time) and the callsign; '' adds nothing (issue 503, NY4I 2026-12-22).
         aMyPark is MY PARK as the New Contest dialog holds it -- the parks
         being activated, 'US-3791,US-1880', or '' for none -- the one fact a
         contest adds today. POTA answers its parks joined with '_' (no spaces,
         so the name needs no quoting in a shell): an activator keeps one log
         per park and the name says which.

         The base answers '': a deliberate, documented answer for every
         contest that leaves it alone, pinned by
         uTestContestPOTA.Test_OnlyPOTAAddsADetailToItsLogName, a registry
         walk naming each contest that adds one. *)
      function LogNameDetail(const aMyPark: string): string; virtual;

      (* EVERY ADIF CONTEST_ID THIS CONTEST HAS BEEN EXPORTED UNDER BEFORE, AND
         IS NO LONGER. Import accepts them; export never writes them.

         NY4I, 2026-09-29, renaming several ids at once: "Yes support old
         spellings." An operator's existing files carry whatever TR4W wrote the
         day they were exported, and a rename must not make those files stop
         resolving to their contest.

         THE CONTEST OWNS ITS OWN HISTORY, rather than a table in the ADIF unit
         owning everyone's. A rename is a change to ONE contest, and the old
         name belongs beside the new one in that contest's file -- where the
         next person to rename it will see both. A central alias table would be
         a second place a contest's identity is written down, which is the
         drift RadioParametersArray demonstrated.

         WHAT GOES HERE is an id TR4W actually EMITTED. That includes the
         export fallback for a contest whose ADIFName was blank -- ADIF export
         wrote the enum's spelling (ContestTypeSA) then -- so a contest that
         gained an ADIF id also lists the spelling it used to be exported under.
         An id that only differed by surrounding whitespace does NOT go here:
         the lookup trims its input.

         EMPTY BY DEFAULT, and empty for every contest that has no class. A
         contest with no class therefore cannot carry a former id -- see the
         lookup, uContestRegistry.FindContestByADIFContestId. *)
      property FormerADIFContestIds: TContestIdList read GetFormerADIFContestIds;

      property WA7BNMId: integer read GetWA7BNMId;
      property SubmissionEmail: string read GetSubmissionEmail;
      property DomesticFileName: string read GetDomesticFileName;
      property FriendlyName: string read GetFriendlyName;
      property QRZRUId: integer read GetQRZRUId;
      property InitialExchangeKind: InitialExchangeType read GetInitialExchangeKind;
      property ExchangeKind: ExchangeType read GetExchangeKind;
      property ReceivedExchangeFields: ExchangeInformationRecord read GetReceivedExchangeFields;
      property ReceivesGridSquareExchange: boolean read GetReceivesGridSquareExchange;
      property IsUSQSOParty: boolean read GetIsUSQSOParty;

      (* ADIF facts -- see the getters. *)
      property ADIFPowerTag: string read GetADIFPowerTag;
      property WritesADIFContestId: boolean read GetWritesADIFContestId;

      (* Set-up's facts -- see the getters. Flags is the contest's whole set;
         each property below answers one member of it. *)
      property Flags: TContestFlags read GetFlags;
      property QSOByBand: boolean read GetQSOByBand;
      property QSOByMode: boolean read GetQSOByMode;
      property MultByBand: boolean read GetMultByBand;
      property MultByMode: boolean read GetMultByMode;
      property VHFBandsEnabled: boolean read GetVHFBandsEnabled;
      property CountsDomesticCountries: boolean read GetCountsDomesticCountries;
      property ZoneMode: ZoneModeType read GetZoneMode;
      property InStateDomesticFileName: string read GetInStateDomesticFileName;
      property QSOPartyArea: string read GetQSOPartyArea;
      property RTCCapable: boolean read GetRTCCapable;

      (* The dupe policy -- see the getter. LOGSUBS2 asks it through
         uContestRegistry.ContestIdentity when a QSO is logged. *)
      property MarksDupes: boolean read GetMarksDupes;

      (* THE TWO-LETTER POSTAL CODE OF THE STATE THIS CONTEST BELONGS TO.

         '' FOR ALMOST EVERY CONTEST, AND THAT IS A REAL ANSWER -- CQ WW has no
         host state. It is the single-state QSO parties that have one, and they
         need it because their QTHString carries a COUNTY: the ADIF exporter
         cannot name the state from the exchange and has to ask the contest. *)
      property HostState: string read GetHostState;

      property CabrilloQSOLineFormat: string read GetCabrilloQSOLineFormat;
      property CabrilloCallWidth: integer read GetCabrilloCallWidth;
      property CabrilloDefaultTransmitter: string read GetCabrilloDefaultTransmitter;
      property CabrilloUsesEmailTag: boolean read GetCabrilloUsesEmailTag;

      (* THE CONTEST'S NAME, for logging and for the "which class am I" question
         a bench session asks. Defaults to the enum's own spelling. *)
      
      (* THE THREE IDENTIFIERS EVERY CONTEST HAS, and TR4QT's
         docs/CONTEST_DEVELOPMENT.md says a contest class "must" define all
         three: the WA7BNM calendar id, the Cabrillo CONTEST: name, and the
         ADIF CONTEST_ID.

         NY4I: "We also need something in the classes where we set the cabrillo
         name and adif name in the factory."

         THEY DEFAULTED TO ContestsArray until M10 S6 -- the strangler: the
         table was the current answer, the class the eventual one. Since M9a
         every class states all three, and since M10 S6 the base answers the
         enum's spelling and reads no table (DUMMYCONTEST, the one contest
         with no class, has blank fields, so the spelling is what it always
         answered).

         THESE GETTERS ARE THE ONLY ANSWER, SINCE M1 (2026-10-01). Every
         consumer outside the factory -- the Cabrillo header, ADIF export, the
         UDP score and contact broadcasts, both score-posting clients, the
         external logger, the summary sheet, the log database and the calendar
         menus -- asks through uContestRegistry.ContestIdentity. Before M1 the
         two-step below existed in seven hand-written copies at those sites,
         and one of them had already drifted (logsubs2's contact broadcast
         tested the ACTIVE contest's CABName and then spelled the QSO's).

         CabrilloName AND ADIFContestId ARE THE SAME TWO-STEP: the row's field,
         else the enum's own spelling. That is what the exporters always wrote
         -- most contests have neither field -- so it is the default here, not
         just the field. Returning '' for the contests with no CABName would
         put an empty CONTEST: line in their headers.

         ADIFContestId WAS ONCE THE OTHER WAY ROUND, and that was inventory
         defect D9. It returned '' for a blank ADIFName, calling that "no ADIF
         id", while export wrote the enum's spelling -- so import
         (uContestRegistry.FindContestByADIFContestId, which matches this
         getter) could not resolve 139 contests' own export. The id is now
         WHAT EXPORT WRITES, by construction: one getter, read by both.

         ONE EXCEPTION, AND IT IS NOT HERE: POTA and GENERALQSO write no
         CONTEST_ID at all. Each says so through WritesADIFContestId -- General
         QSO since M4, POTA since it gained its class (2026-10-13, design Q6).
         Their ids still answer here, because the score-posting clients send
         them. *)
                  
      (* THE REST OF THE ContestsArray ROW.

         NY4I: "we also have to capture the details from the ContestArray such as
         CABName and ADIFName. All that content would be represented or processed
         in the contest class."

         So every field of the row gets an accessor, not only the three
         identifiers, and every one DEFAULTED TO THE ARRAY. That is what made the
         move incremental: a contest states what it wants to own and inherits the
         rest, and a contest with no class is unaffected because nothing reads
         these unless a class exists.

         WHY ACCESSORS RATHER THAN A COPY OF THE ROW. A copied record would be a
         second definition, and the two would drift the moment somebody edited
         the array -- which is the exact failure the radio factory hit with
         RadioParametersArray. Reading through means there is still one answer
         until a contest deliberately overrides.

         SubmissionEmail and DomesticFileName are PAnsiChar in the array, which
         is why they arrive as string here: a contest class should not be handing
         out pointers into a const table.

         SINCE M10 S5 (2026-10-14) NO REGISTERED CLASS INHERITS A NON-NEUTRAL
         VALUE from these defaults: the 15 that did (ARRL DX and SS, CQ WPX and
         WW, Florida, Michigan, General QSO, IARU, the NA Sprints, Winter Field
         Day) state them in the leaf. SINCE M10 S6 THE DEFAULTS READ NO TABLE:
         each is a constant, and the constants are DUMMYCONTEST's neutral row
         (see the implementation). The paragraphs above describe how the
         accessors began. *)
                                                                              
      (* SCORING -- THE ONE PUBLIC ENTRY POINT (M3, 2026-10-01; design 7.7).

         NY4I: "yes one public entry point". Every caller -- the engine's
         LOGSTUFF.CalculateQSOPoints, and through it live entry, the rescore,
         the editable log and the contest matrix; and the unit tests -- scores
         through this, and gets the order below whether or not it knows it:

           1. QSOPoints := 0;
           2. a band the contest does not use (UsesBand) scores 0 -- NY4I,
              2026-10-01, design 7.4 -- and nothing below is asked;
           2b. a worked station the entrant may not credit
              (CreditsWorkedStation -- a QSO party's host-area rule, Q107,
              2026-10-16) scores 0 the same way;
           3. the four QSO POINTS ... overrides the operator stated
              (Station.PointOverrides), each applying to the QSOs it matches;
           4. otherwise the contest's own rule, CalculateQSOPoints.

         That is exactly the order the engine ran it in before M3, moved here
         so it is written once. The overrides come after the band check on
         purpose: an override is the operator's point VALUE for contest QSOs,
         not permission to score one the contest does not count.

         NOT VIRTUAL. It is a template; a contest's rule is CalculateQSOPoints,
         which is protected so that nothing outside the hierarchy can score a
         QSO while skipping steps 1-3.

         A PROCEDURE ON A var RECORD, NOT A FUNCTION RETURNING POINTS. A
         contest's rule writes more than the points -- ARRL DX inhibits the
         multipliers of a W/VE-to-W/VE contact, and thirteen legacy arms write
         InhibitMults, DomMultQTH, DomesticMult, ZoneMult, Prefix or DXQTH. A
         function returning an integer would read as pure and hide those
         writes; this is the shape the engine's own entry already has. *)
      procedure ScoreQSO(var aQso: ContestExchange); overload;

      (* SCORED BY THE QSO'S OWN STATION -- log schema 3, stage 3 (D1).

         A LOGGED QSO READS ITS RECORD (Q13). A rescore, an import or an edit
         hands in the row's my_* facts, and for a row that captured them
         Station.MyGrid IS THE ROW'S GRID for the length of this one call --
         so the thirteen distance rules that read Station.MyGrid score each
         QSO from where it was worked, and none of them changes. Restored in
         a finally, so an exception leaves the station as it found it.

         ONLY THE GRID, ON PURPOSE. The other station facts are not overlaid:
         Station.MyState is the state the session SENDS (FCONTEST.SentMyState),
         not my_state, the place; and an ADIF import names our country and
         call only when the file carries MY_DXCC and STATION_CALLSIGN, so
         overlaying those would turn every other imported QSO's country to
         unknown. Each wants its own decision.

         A ROW NEVER CAPTURED (my_source NULL) IS SCORED AS IT ALWAYS WAS,
         from the session (NY4I, ruling A). A captured row whose grid is
         empty has NO grid -- '' is laid over the session's, never borrowed
         from it -- and each rule then answers "no distance" its own way.

         The one-argument form is live entry: the QSO being logged NOW, whose
         station is the session's, so nothing is overlaid. *)
      procedure ScoreQSO(var aQso: ContestExchange;
                         const aMyFacts: TQsoMyFacts); overload;

      (* What ScoreQSO is scoring by: the facts it was handed, for the length
         of that call, else NotCapturedMyFacts. For a contest that delegates
         its scoring to another contest object (the IN/7QP/NE party), which
         must hand the same QSO's station on. *)
      property ScoringMyFacts: TQsoMyFacts read FScoringMyFacts;

      (* MY ITU ZONE FOR THE QSO BEING SCORED -- issue 222 (NY4I, 2026-11-05:
         a QSO is scored and exported from its own recorded fields; live
         station state is immaterial).

            a captured QSO     its recorded my_itu_zone (ScoringMyFacts);
                               0 is UNKNOWN and is never filled from today's
                               settings (uQsoMyFacts)
            a QSO never captured -- a row from before log schema 3, or the
                               QSO being logged NOW, which live entry scores
                               before the row is written --
                               the session's, Station.MyITUZone: the same
                               engine answer the capture will record, so a
                               later rescore of that row scores it the same

         The value the export prints for the QSO in both cases
         (uContestBase.MyStationExchangeOfQSO over
         PostUnit.ZoneSentForThisContest), with one difference kept on
         purpose: for an uncaptured QSO whose ITU zone NOTHING can resolve
         (no MY ITU ZONE, a call CTY.DAT cannot place), the export falls back
         to the MY ZONE text, while this answers 0 -- what the capture records
         for that QSO, so the live score and a rescore cannot disagree. 0 is
         unknown; a rule must not treat it as a zone. NEVER Station.MyZone:
         see TMyITUZoneQuery. *)
      function ScoringMyITUZone: integer;

      (* THE ZONE THIS CONTEST SENDS FROM aStation, AS TEXT -- issue 225.
         uContestBase.ZoneTextSent over this contest's ZoneMultiplierZones
         and aStation's MyITUZone / MyZoneText: the ITU zone in an ITU-zone
         contest, else the MY ZONE text -- and, for a contest that exchanges
         a licence year (ReceivedYearKind), the year from MY LICENSE YEAR
         (SentLicenseYearText), which is what its slot carries. What a
         CQExchangeDefault that sends a zone sends, so the default CQ message
         and the export agree. *)
      function SentZoneText(const aStation: TStationContext): string;

      (* DOES THIS CONTEST USE THIS BAND? -- the contest owns its bands.

         NY4I, 2026-10-01: a QSO on a band the contest does not use is LOGGED
         normally, "but we should not score it", and it earns no multiplier
         ("correct, no multiplier credit for off-band QSOs"). "This rule
         applies to basically any contest." ~~It is not an automatic X-QSO~~
         -- REVERSED by Q98 (2026-10-15, "automatic X-QSO is OK"): since Q98
         S1 such a QSO IS an X-QSO, derived and never stored -- QSOIsXQSO.

         SO IT IS ONE QUESTION, ASKED WHEREVER A QSO COULD AFFECT THE CONTEST
         -- every time through ContestCreditsBand below, so none can forget
         the classless case:
           points       ScoreQSO (LOGSTUFF.CalculateQSOPoints until M3),
                        BEFORE the four QSO POINTS ... overrides, so an
                        operator's override cannot give an off-band QSO
                        points either;
           multipliers  logdupe's DupeAndMultSheet.SetMultFlags, after it has
                        cleared the four flags, so nothing is set and nothing
                        reaches the multiplier sheet;
           dupes        uCallsigns' TCallsignsList.AddCallsign marks no dupe
                        bit for an off-band QSO, and CallsignIsDupe calls none
                        a dupe (M8) -- "an off-band QSO is not a dupe and
                        makes no later QSO a dupe", NY4I, 7.4;
           the hint     LOGEDIT's need-multiplier display shows no off-band
                        band as needing a multiplier (CreditedBands, M8) --
                        "off-band should not impact need multiplier".

         THE BASE ANSWERS TRUE FOR EVERY BAND, which is exactly what every
         contest did before this existed. A contest that states its bands
         overrides; one that has not yet is unchanged, and a classless contest
         is unchanged by construction because ContestCreditsBand answers True
         for nil. Each contest's band rule is its own move. Idaho was first.

         Q98 S1 (design 8.2v): every contest STATES its bands -- the base
         answer is DUMMYCONTEST's, and uTestContestStatesItsRules'
         Test_EveryContestStatesItsBandsAndModes ratchets the contests that
         have not yet. A contest's bands are an IDENTITY fact, never the
         entrant's: QSOIsXQSO may ask the station-less identity object. *)
      function UsesBand(aBand: BandType): boolean; virtual;

      (* DOES THIS CONTEST CREDIT A QSO IN THIS MODE? -- Q98 S1 (design 8.2v),
         beside UsesBand and asked the same way, through ContestCreditsMode.

         A QSO in a mode the contest does not credit is logged and is an
         automatic X-QSO (QSOIsXQSO): 0 points, no multiplier, no dupe, no
         worked mark, excluded from the totals, X-QSO: in the Cabrillo and
         APP_TR4W_CLAIMEDQSO 0 in the ADIF (NY4I, Q98).

         eNoMode AND eData MEAN "SOME SUBMODE OF aMode". A contest answers
         True for them when it credits any submode of aMode, and tests aExtMode
         only to EXCLUDE submodes it names (CQ WW RTTY's FT8; Nebraska's
         FT8/FT4 at its stage). So an old record with no submode is never
         proven off-mode, and the dupe sheet and the need-multiplier hint,
         which know only the ModeType, can ask too (with eNoMode).

         FM IS ITS OWN ModeType, beside Phone. A contest says whether it
         credits it (open question Q120(a)).

         AN IDENTITY FACT, never the entrant's -- as UsesBand. THE BASE ANSWERS
         TRUE for every mode: "no contest"'s answer, and the start of the
         ratchet in uTestContestStatesItsRules. *)
      function UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean; virtual;

      (* DOES THIS CONTEST CREDIT THIS BAND IN THIS MODE? -- issue 269
         (Vermont, NY4I 2026-11-15: "allow the ft8 and ft4 contacts on the
         other bands").

         UsesBand and UsesMode are asked apart, so "30 m, but only on FT8"
         could not be said. A contest whose band rule depends on the mode
         credits the band in UsesBand and refuses the other modes here.
         Asked ONCE, by QSOIsOffContest, beside them: a QSO it refuses is an
         automatic X-QSO, so ScoreQSO, SetMultFlags, the totals and the dupe
         sheet all follow, as they do for an off-band QSO.

         eNoMode and eData mean "some submode", as for UsesMode. AN IDENTITY
         FACT. THE BASE ANSWERS TRUE: every band UsesBand credits is credited
         in every mode UsesMode credits, which is what every contest did
         before this existed. *)
      function UsesBandInMode(aBand: BandType; aMode: ModeType;
                              aExtMode: ExtendedModeType): boolean; virtual;

      (* THE CATEGORY-MODE THE NEW CONTEST DIALOG OFFERS FIRST (NY4I,
         2026-12-14: "In a contest that is a specific mode, we default to CW
         in the CATEGORY-MODE field ... If we cannot tell, then we should
         leave it blank to hint the user select one").

         A HINT, NOT A RULE: the operator may pick any value, and nothing
         scores, refuses or exports by it. AN IDENTITY FACT, asked of
         ContestIdentity, never of Station.

         STATED BY EVERY CONTEST (NY4I, 2026-12-15: "fix the cause ... if not
         a dedicated mode, then blank is ok (or mixed)"). THE BASE HAS NO
         ANSWER: it raises uContestNotStated.EContestNotStated naming the
         class, and uTestLogColumnsStated's registry walk names every contest
         that states nothing. Until then the base DERIVED it from UsesMode,
         which gave a contest that states no modes the blank whether or not
         it was a one-mode contest -- the cause being fixed.

         A contest of one sponsor mode states it: cmCW, cmSSB, cmFM, cmRTTY,
         cmDIGITAL. A contest of several modes states cmUNSET (the blank
         item, "the operator chooses") or cmMIXED; both are deliberate
         statements, never a fallback. Stating UsesMode instead of this would
         make a contest's other modes automatic X-QSOs, so this states the
         hint and nothing else. Pinned per contest by the MODE lines of
         test/unit/fixtures/log-columns-stated.txt, and by
         uTestDefaultCategoryMode (a stated single mode is one the contest
         credits). *)
      function DefaultCategoryMode: tCategoryMode; virtual;

      (* DOES THIS QSO EARN A MULTIPLIER OF THIS KIND AT ALL? -- M8,
         2026-10-02: stage 2 of design 7.7, "the contest DECLARES the rules;
         the shared sheet keeps the state".

         Asked by logdupe's DupeAndMultSheet.SetMultFlags, through
         ContestCountsMultiplier below, before it asks the sheet whether the
         multiplier is NEW. False means the QSO earns no multiplier of
         aKind whatever the sheet holds; True leaves it to the sheet. aKind
         is one of the sheet's four kinds -- rmDomestic, rmDX, rmZone,
         rmPrefix -- never rmNoRemMultDisplay.

         A RULE ABOUT THE QSO, NOT ABOUT THE LOG. Whether the multiplier was
         worked before is the sheet's question and stays there; this is what
         a sponsor writes as "a DX station is not a multiplier" or "your own
         branch does not count". Each such rule stood in SetMultFlags naming
         its contest (BC, NY and Indiana QSO parties, the PCC, the Jock White
         Field Day) and is the contest's own override now.

         A BAND THE CONTEST DOES NOT USE IS NOT ASKED HERE -- that is UsesBand,
         which SetMultFlags asks first, as ScoreQSO does. A contest never
         restates its band list in this.

         THE BASE ANSWERS TRUE FOR EVERY QSO AND KIND, which is exactly what
         SetMultFlags did for every contest it did not name. *)
      function CountsAsMultiplier(const aQso: ContestExchange;
                                  aKind: RemainingMultiplierType): boolean; virtual;

      (* MAY THIS ENTRANT CREDIT A QSO WITH THIS WORKED STATION AT ALL? --
         Q107 (NY4I, 2026-10-16: "yes, go with your recommendation").

         A QSO party's out-of-area entrant works only the host area. That
         was enforced only when a QSO was TYPED (the M5b refusal, design
         7.10), so an imported, networked or rescored QSO scored against the
         rule. Under Q13 a logged QSO is scored from its record by the
         contest's rules, so the rule is asked here too.

         FALSE MEANS THE QSO IS LOGGED, SCORES 0 AND EARNS NO MULTIPLIER --
         exactly an off-band QSO (UsesBand), and asked in the same two
         places: ScoreQSO, after the band check and BEFORE the four QSO
         POINTS overrides (an override is a point value, not permission to
         score a QSO the contest does not count), and logdupe's
         SetMultFlags, after its band exit, through
         ContestCreditsWorkedStation. So CalculateQSOPoints and
         CountsAsMultiplier never see such a QSO, and a class must not repeat
         the rule there. ~~The dupe sheet is NOT asked (an uncredited QSO is
         still a contact with that call), unlike the band rule.~~ SINCE Q119
         (2026-10-23) such a QSO IS an automatic X-QSO -- QSOIsOffContest asks
         this of an object with a station -- so, like an off-band QSO, it is
         kept off the totals, the sheets and the dupe sheet, and exports as
         X-QSO:. The two direct asks above stay: they also serve a
         station-less object, which the X-QSO predicate does not judge.

         A CLASS THAT STATES THE RULE CALLS HostAreaRuleCredits -- the ONE
         predicate, which its ParseReceivedExchange refusal calls too, with
         the same QTH text and the same table. THE BASE ANSWERS TRUE: a
         contest with no host area credits every worked station, which is
         what every contest did before this existed. *)
      function CreditsWorkedStation(const aQso: ContestExchange): boolean; virtual;

      (* THE DOMESTIC MULTIPLIER A CALL IMPLIES BEFORE ANY EXCHANGE IS TYPED
         -- M8, 2026-10-02.

         The need-multiplier hint (LOGEDIT's EditableLog.GetMultArray, behind
         DetermineIfNewMult and the "needs" display) asks it when no exchange
         has been typed: a Russian station's oblast from its call, a grid
         from CTY.DAT, the exchange the log remembers for that call. Each
         rule stood in GetMultArray's `case Contest of` and is its contest's
         own now. aLookups carries what only the engine holds (see
         TMultiplierHintLookups).

         A HINT, NOT A CREDIT. What the QSO earns is decided from the typed
         exchange by SetMultFlags; this only says what to show while the call
         is in the window. THE BASE ANSWERS '' -- no opinion -- which is what
         GetMultArray did for every contest it did not name. *)
      function DomesticMultiplierFromCall(const aCall: string;
                                          const aLookups: TMultiplierHintLookups): string; virtual;

      (* THE ZONE MULTIPLIER A CALL IMPLIES, FOR A CONTEST THAT NUMBERS ITS OWN
         ZONES -- issue 70 (HB9RB), 2026-11-10.

         The need-multiplier hint (LOGEDIT's GetMultArray) takes a CQ or ITU
         zone from CTY.DAT, or a prior contact's (issue 213). A zone the
         contest numbers itself (ZoneMultiplierZones = zmzNotCQOrITU) has no
         such source, so the hint had no opinion and no call or spot was ever
         shown needing one. GetMultArray asks this instead, for such a contest
         only: TRUE WITH aZone means "the call's zone multiplier is aZone" --
         which may be 0, a real zone where the contest numbers from zero (the
         European HF Championship's year 00), so no zone value means "none".

         A HINT, NOT A CREDIT, as DomesticMultiplierFromCall. THE BASE ANSWERS
         FALSE -- no opinion, what GetMultArray had for every such contest. *)
      function ZoneMultiplierFromCall(const aCall: string;
                                      const aLookups: TMultiplierHintLookups;
                                      out aZone: integer): boolean; virtual;

      (* THE PREFIX MULTIPLIER KEY A QSO EARNS IN THIS CONTEST -- M11 S3,
         2026-10-14 (docs/CONTEST_FACTORY_M11_PLAN.md S3).

         LOGEDIT.SetPrefix asks it, fetching the contest once per QSO; it is
         the only place a prefix KEY is computed (the QSO editor, the log
         read and the binary-log import copy a stored one). The rule stood in
         SetPrefix as `case ContestSession.PrefixMult of`, an enum choosing a
         computation FOR the contest; each prefix contest states its own now,
         calling uPrefixMultiplierKey where the computation is shared.

         TRUE WITH aKey MEANS "THE QSO'S PREFIX IS aKey" -- possibly empty.
         FALSE MEANS "LEAVE THE QSO'S PREFIX AS IT WAS", which is not the
         same thing: several old arms assigned only on a match and the
         rescore runs over a stored record, so the distinction is kept
         exactly. aKey is the field's own type, so no conversion stands
         between the rule and the record.

         A RULE THAT DEPENDS ON THE ENTRANT ASKS Station (UBA, SAC, WAE, the
         All Asian, OK DX, CQ MM, the South American WW, YB DX). Station is
         refreshed on every ActiveContest call, so the rule follows MY CALL
         live. Where the entrant decides whether there is a prefix
         multiplier at all, the key asks HasPrefixMultiplier, so the two
         answers cannot disagree.

         THE BASE ANSWERS FALSE -- what SetPrefix did for every
         NoPrefixMults session. *)
      function PrefixMultiplierKey(const aQso: ContestExchange;
                                   out aKey: PrefixMultiplierString): boolean; virtual;

      (* DOES THIS CONTEST HAVE A PREFIX MULTIPLIER AT THIS STATION? -- M11 S3
         part 2, 2026-10-14 (docs/CONTEST_FACTORY_M11_PLAN.md S3, F20).

         It replaces the session's prefix KIND, deleted with PrefixMultType:
         the engine asked `kind <> NoPrefixMults` (ContestSession's
         DoingPrefixMults) whether to set a prefix at all, size the prefix
         column, count the remaining prefixes and total them. That question
         has no QSO in hand, so it cannot be "does the key assign", and it is
         answered here, per contest, against Station.

         LIVE, NOT FIXED AT SET-UP. The kind was resolved once, by
         FoundContest, while the key read Station on every call; a
         mid-session change of the entrant's country left them disagreeing
         (plan F20). Both read Station now. A contest whose answer depends on
         the entrant tests exactly what its DescribeSession tested to choose
         the kind (UBA, the All Asian, OK DX, WAE, SAC); every other prefix
         contest answers True.

         INVARIANT: PrefixMultiplierKey assigns only where this is True --
         pinned for every contest at every roster station by
         uTestPrefixMultiplierKey. THE BASE ANSWERS FALSE. *)
      function HasPrefixMultiplier: boolean; virtual;

      (* THE KEY THE PREFIX MULTIPLIER SHEET COUNTS FOR THIS QSO -- 2026-12-16
         (ARRL 10 Meter; NY4I, on Edit QSO showing 'R3' in the Prefix box:
         "That is reusing a field").

         The sheet (LOGDUPE.MultiplierKindsCredited, SetMultFlags,
         AddQSOToSheets, CountWorkedMultipliers) asks THIS, never the record's
         Prefix field directly -- the zone kind's pattern
         (ContestZoneMultiplierKey, issue 298 stage 4). A contest whose
         multiplier is not a prefix keeps that value in its own field and
         derives the key here, so Prefix holds what it holds for every other
         QSO.

         THE BASE ANSWERS THE RECORD'S Prefix -- what the sheet read before,
         so every contest that does not override this is unchanged. ARRL 10
         answers R1..R3 from RcvdITURegion. *)
      function PrefixSheetKey(const aQso: ContestExchange): PrefixMultiplierString; virtual;

      (* A SECOND DOMESTIC MULTIPLIER KEY THE SAME QSO EARNS -- issue #317
         (NY4I approved the work 2026-11-13).

         Some state parties give an in-state entrant's QSO with a host county
         BOTH the county and the host STATE as multipliers (Alabama, West
         Virginia, Kentucky, Vermont; NY4I on #114: "AL would get credit for
         working that AL station"). A record carries ONE domestic key, so the
         state is this answer: TRUE WITH aKey means "this QSO also earns the
         domestic multiplier aKey". THE BASE ANSWERS FALSE, and so does every
         contest that does not override it -- Florida, Arkansas and New
         Jersey among them -- so their sheets are untouched.

         ASKED ONLY BY THE SHEET, ONLY FOR A QSO THAT ALREADY EARNS ITS
         DOMESTIC MULTIPLIER (LOGDUPE.AdditionalDomesticMultiplierCredited,
         from AddQSOToSheets): the X-QSO, band, host-area and
         CountsAsMultiplier exclusions are the county's, inherited, never
         restated (a dupe earns no multiplier, so it marks no key).
         aQso.DomMultQTH is filled (from DomesticQTH where empty) before this
         is asked. aKey must be a key of the session's domestic file -- the
         party's .dom names it with an alias nobody can type (`Ky = ^Kentucky`),
         so it is on the remaining-multiplier list and counts there.

         NOTHING IS STORED. No flag, no column, no wire field: the sheet
         re-derives the key from the record every time a QSO reaches
         AddQSOToSheets -- live, LoadinLog, the rescore -- so a load and a
         rescore agree by construction.

         THE SCOPE IS THE COUNTY'S, AND THAT IS LOAD-BEARING. The key is
         marked on the domestic sheet with the domestic band/mode scope
         (MultiplierSheetBand(rmDomestic) / MultiplierSheetMode), because a
         contest has one domestic scope. Since the key is reached only
         through a credited county, it is new exactly on the first credited
         county QSO of each scope.

         PER-QSO READERS ASK THE ENGINE (issue #318, NY4I's option 2): the
         UDP <ismultiplierN> fields and the hourly report's Mults column add
         LOGDUPE's answer for this key (the sheet as it stood when the QSO was
         logged -- AdditionalDomesticMultipliersBeforeSheet live, a
         TAdditionalDomesticMultiplierReplay over the log) to the stored-flag
         count, so the first county QSO of each scope shows two. *)
      function AdditionalDomesticMultiplierKey(const aQso: ContestExchange;
                                               out aKey: string): boolean; virtual;

      (* HOW MANY MULTIPLIER POINTS THE KEY aQso CREDITS IN aKind IS WORTH --
         2026-12-16, the Yuri Gagarin contest (rules.txt lines 214-217: a QSO
         with a cosmonaut "on each band and each mode scores 2 multiplier
         points"; every other multiplier counts 1).

         THE SHEET STILL MARKS A KEY ONCE: the weight is what that one mark
         adds to the totals (uMults.IncrementTotals through the Set*Mult
         routines, from LOGDUPE.AddQSOToSheets -- the one routine live entry,
         the log's load, the rescore and a peer's QSO all reach), and what
         the per-QSO readers count for a stored flag
         (LOGDUPE.StoredMultiplierFlagCount: the UDP <ismultiplierN> fields,
         the hourly report's Mults column). Nothing is stored. The bits, the
         lists, the worked counts and the remaining-multipliers window are
         untouched: a key is worked or not.

         IT MUST BE A FUNCTION OF THE KEY THE QSO CREDITS IN aKind, AND OF
         NOTHING ELSE. Only the first QSO of a key adds to the totals; if two
         QSOs with the same key could weigh differently, the total would
         depend on log order. A weight that needs another fact puts that fact
         into the key first.

         A zero weight is not this answer's to give: a QSO that earns nothing
         is CountsAsMultiplier's. ContestMultiplierWeight treats anything
         below 1 as 1.

         THE BASE ANSWERS 1 for every kind, and so does every contest but the
         Gagarin Cup (rmPrefix, the cosmonauts' codes CG and CV) -- pinned
         over the registry by uTestGagarinCup. *)
      function MultiplierWeight(const aQso: ContestExchange;
                                aKind: RemainingMultiplierType): integer; virtual;

      (* THE DX MULTIPLIER KEY A QSO EARNS IN THIS CONTEST -- M11 S4,
         2026-10-14 (docs/CONTEST_FACTORY_M11_PLAN.md S4).

         LOGDUPE.GetDXQTH asks it, after its own engine head (COUNT DOMESTIC
         COUNTRIES, the WYSIWYG domestic QTH, the domestic-country call),
         which is not a contest rule and stays there. The rule stood in
         GetDXQTH as `case ContestSession.DXMult of`, an enum choosing which
         countries count FOR the contest; each DX contest states its own now,
         calling uDXMultiplierKey where a country list is shared.

         TRUE WITH aKey MEANS "THE QSO'S DX QTH IS aKey" -- possibly empty
         (ARI's first-letter test on an empty country). FALSE MEANS "LEAVE
         THE QSO'S DX QTH AS IT WAS": every arm of the old case assigned only
         on a match, and the rescore runs over a stored record. aKey is the
         field's own type, so no conversion stands between rule and record.

         A RULE THAT DEPENDS ON THE ENTRANT ASKS Station (ARRL DX, ARRL 160,
         the All Asian, JIDX, SAC, Helvetia, WAG, UBA, WAE,
         PACC, RDA, the ALRS cup, YU DX's list, and the parties' host-state
         rules), testing exactly what its DescribeSession tested to choose the
         session's DX kind. Station is refreshed on every ActiveContest call,
         so the rule follows MY CALL live -- and since M11 S4 part 2 so does
         whether GetDXQTH runs at all (HasDXMultiplier, below; F21 closed).

         THE BASE ANSWERS FALSE -- what GetDXQTH did for every NoDXMults
         session. *)
      function DXMultiplierKey(const aQso: ContestExchange;
                               out aKey: DXMultiplierString): boolean; virtual;

      (* DOES THIS CONTEST HAVE A DX MULTIPLIER AT THIS STATION? -- M11 S4
         part 2, 2026-10-14 (docs/CONTEST_FACTORY_M11_PLAN.md S4, F21).

         It replaces the session's DX KIND, deleted with DXMultType: the
         engine asked `kind <> NoDXMults` (ContestSession's DoingDXMults)
         whether to run GetDXQTH at all, flag a DX multiplier, show the DX
         column, list the remaining countries and total them. That question
         has no QSO in hand, so it cannot be "does the key assign", and it is
         answered here, per contest, against Station.

         LIVE, NOT FIXED AT SET-UP. The kind was resolved once, by
         FoundContest, while the key, the country list and the remaining-
         countries filter read Station on every call; a mid-session change of
         the entrant's country, continent or host state left them disagreeing
         (plan F21). All read Station now. A contest whose answer depends on
         the entrant tests exactly what its DescribeSession tested to choose
         the kind, through the private predicate its key and country list
         already ask (ARRL DX, ARRL 160, the All Asian, JIDX, SAC, Helvetia,
         WAG, WAE, PACC, RDA, the ALRS cup and the host-state
         parties); every other DX contest answers True.

         INVARIANT: DXMultiplierKey assigns only where this is True -- pinned
         for every contest at every roster station by uTestDXMultiplierKey.
         THE BASE ANSWERS FALSE. *)
      function HasDXMultiplier: boolean; virtual;

      (* WHICH CTY COUNTRY LIST THIS CONTEST COUNTS -- M11 S4, 2026-10-14.
         ARRLCountryMode is DXCC only; CQCountryMode is DXCC plus the WAE
         countries. The CONTEST setting's effect (uSettingsEffects) asks it
         once, straight after FoundContest, and tells CTY.DAT; it stood there
         as `ContestSession.DXMult in [the six ARRL kinds]`. This is DATA, the
         list CTY.DAT resolves calls against, so CountryModeType outlives the
         DX kind (M11 S4 part 2).

         CQ IS THE ANSWER FOR NO DX MULTIPLIER TOO -- a station that runs
         none gets the CQ list, and so does the North American kind, its
         ARRL-sounding name notwithstanding: the set never held it. A rule
         that depends on the entrant asks Station, as DXMultiplierKey does.
         THE BASE ANSWERS CQCountryMode. *)
      function CountryMode: CountryModeType; virtual;

      (* DOES THE REMAINING-MULTS WINDOW LIST THIS COUNTRY? -- M11 S4,
         2026-10-14. uMults.FillVisibleBytes asks it per CTY country, only
         where the contest has a DX multiplier (HasDXMultiplier). It reproduces the window's
         filters exactly (WAE's European countries for an entrant outside
         Europe, UBA's list for an entrant outside Belgium; the third, the
         non-European countries, ran for no contest) -- NOT the whole DX
         rule, which the window never knew (plan F7). THE BASE ANSWERS
         TRUE. *)
      function ListsRemainingDXCountry(const aCountryID: DXMultiplierString;
                                       aContinent: ContinentType): boolean; virtual;

      (* DOES THIS CONTEST HAVE A ZONE MULTIPLIER AT THIS STATION? -- M11 S5
         part 2, 2026-10-14 (docs/CONTEST_FACTORY_M11_PLAN.md S5).

         It replaces the session's ZONE KIND, deleted with ZoneMultType: the
         engine asked `kind <> NoZoneMults` (ContestSession's DoingZoneMults)
         whether to flag a zone multiplier, set up and list the remaining
         zones, show the zone totals, add the zone to the hint and blank the
         zone column. That question has no QSO in hand, and it is answered
         here, per contest, against Station -- LIVE, as HasDXMultiplier and
         HasPrefixMultiplier are, so a mid-session change of MY CALL without
         a CONTEST change is followed (the kind was resolved once, by
         FoundContest).

         Eighteen contests answer True at every station; JIDX CW and SSB answer
         True for a Japanese entrant only, through the private predicate
         their zone count, zone list and DX answers already ask -- the test
         DescribeSession stated the zone kind under.

         INVARIANT: True exactly where ZoneMultiplierCount is above 0 --
         pinned for every contest at every roster station by
         uTestZoneMultiplier. THE BASE ANSWERS FALSE. *)
      function HasZoneMultiplier: boolean; virtual;

      (* HOW MANY ZONES THIS CONTEST'S ZONE MULTIPLIER HAS -- M11 S5,
         2026-10-14 (docs/CONTEST_FACTORY_M11_PLAN.md S5).

         LOGDUPE.SetUpRemainingMultiplierArrays asks it, where the contest
         has a zone multiplier (HasZoneMultiplier), for MaxNumberOfZones --
         the zones the remaining-mults window walks. It stood there as `case
         ContestSession.ZoneMult of` (CQ 40, ITU 75, the year licensed 100,
         the NZART branch 99, the RF Championship 7; the JA-prefecture arm,
         50, ran for no contest and is gone). A rule that depends on the
         entrant asks Station, testing exactly what its DescribeSession tested
         to state the zone kind (JIDX: a Japanese entrant counts CQ zones).
         THE BASE ANSWERS 0. *)
      function ZoneMultiplierCount: integer; virtual;

      (* WHICH ZONE LIST THE ZONE MULTIPLIER COUNTS -- M11 S5. The one
         question five sites asked of the session kind: the need-multiplier
         hint (CQ or ITU zone of a call), the ITU initial zone, POSTUNIT's
         ZoneSentForThisContest and the ADIF CQZ/ITUZ tag. NOT the CTY zone
         mode -- see TZoneMultiplierZones. A rule that depends on the entrant
         asks Station, as ZoneMultiplierCount does. THE BASE ANSWERS
         zmzNotCQOrITU. *)
      function ZoneMultiplierZones: TZoneMultiplierZones; virtual;

      (* DOES THE ZONE MULTIPLIER NUMBER ITS ZONES FROM ZERO? -- M11 S5. The
         remaining-mults window lists zone i as i - 1 when it does. It stood
         in LOGEDIT.ShowRemMultsInWindow as `ContestSession.ZoneMult =
         EUHFCYear`: True for the European HF Championship and KVP, whose
         "zone" is the year licensed, 00 to 99. THE BASE ANSWERS FALSE. *)
      function NumbersZonesFromZero: boolean; virtual;

      (* DOES THE YEAR WE SEND COUNT AS A MULTIPLIER WORKED? -- issue 378,
         KVP's rule VI. LOGDUPE marks the year a counting contact sent
         (ContestSentMultiplierKey) on the sheet the received years are on, so
         it counts once per band and mode as they do, from the first contact
         there, and receiving the same year adds nothing. THE BASE ANSWERS
         FALSE: a sponsor has to say so. Pinned over the registry. *)
      function SentYearCountsAsWorked: boolean; virtual;

      (* WHAT A RECEIVED DOMESTIC QTH MEANS IN THIS CONTEST -- M11 S6 part 1,
         2026-10-14 (docs/CONTEST_FACTORY_M11_PLAN.md S6).

         LOGDOM.GetDomQTH asks it, after its own engine head (the outputs
         zeroed, the text upper-cased, and the no-domestic-multiplier exit,
         which still asks the session) and before the domestic-file lookup,
         which is the engine's table and stays there. The rule stood in
         GetDomQTH as `if ContestSession.DomesticMult = ...`, six arms
         choosing a shape FOR the contest -- an RDA district, the text as
         written (WYSIWYG), a DOK, an IOTA reference, a grid square, a grid
         field; each contest whose QTH is one of those states its own now,
         calling uDomesticKey where a shape is shared.

         aMultiplier, aQTH AND aFound ARE THE ENGINE'S, ZEROED; a rule writes
         what it decides and leaves the rest. dqaDecided ends the lookup with
         aFound as the answer. dqaLookUpDomesticFile hands on to the file
         lookup WITH WHATEVER WAS WRITTEN -- the RSGB IOTA's valid reference
         reaches the file already found, as GetDomQTH's IOTA arm, which had
         no Exit, always did (plan F6, transcribed and not fixed).

         A RULE THAT DEPENDS ON THE ENTRANT ASKS Station (the ALRS cup, WAG,
         the DARC 10 m), testing exactly what its DescribeSession tests to
         choose the session's domestic kind.

         THE BASE ANSWERS dqaLookUpDomesticFile and writes nothing -- what
         GetDomQTH did for every DomesticFile and NumericID session. *)
      function DomesticMultiplierFromQTH(const aText: Str20;
                                         var aMultiplier: Str10;
                                         var aQTH: Str10;
                                         var aFound: boolean): TDomesticQTHAnswer; virtual;

      (* WHAT THE NEED-MULTIPLIER HINT SHOWS FOR A REMEMBERED EXCHANGE -- M11
         S6 part 1. LOGSTUFF.DomStringParse asks it (behind LOGEDIT's station
         information) with the initial exchange the log remembers for a call,
         upper-cased. It was DomStringParse's copy of GetDomQTH's ladder (plan
         F6), which never consulted the domestic file: a shape answers its
         key, or '' when the text does not have the shape. A rule that
         depends on the entrant asks Station, as DomesticMultiplierFromQTH
         does. THE BASE ANSWERS THE TEXT ITSELF -- what DomStringParse did
         for every other session. *)
      function DomesticMultiplierHint(const aText: Str14): string; virtual;

      (* IS aMultiplier A DOMESTIC MULTIPLIER THE "MULT NEEDS FOR" HEADER AND
         STRIP MAY SHOW? -- issue 209, NY4I 2026-11-05: "rather than checking
         an absolute length, the gate should be if the contest class tells us
         it is an invalid multiplier." LOGEDIT.ShowDomesticMultiplierStatus
         asks it of every text it is handed (the remembered exchange's key,
         a typed QTH's multiplier, a logged QSO's DomMultQTH, a WSJT-X grid).

         It replaced `length(DomesticQTH) < 2`, which Gavin added in 2016
         (D7 6961582d) with no stated reason, and which hid every
         one-character key -- SP DX's and King of Spain's one-letter
         provinces (spdx.dom, ea.dom) and MWC's letters (mwc.dom; no caller
         hands MWC's key over yet -- issue 209).

         THE BASE: non-empty, and for a contest whose domestic multiplier is
         a grid (HasGridSquareMultiplier or HasGridFieldMultiplier) at least
         two characters -- a grid field is two letters, and WSJT-X hands the
         first two of whatever grid it decoded. That is exactly what the old
         guard answered for a grid contest, composed from the class's own
         answers, so no grid class restates it. Override only for a real
         rule of the contest's own. *)
      function IsValidDomesticMultiplier(const aMultiplier: string): boolean; virtual;

      (* IS A REMEMBERED HINT THE DOMESTIC FILE DOES NOT MAP STILL THE
         MULTIPLIER? -- issue 209 option 1, NY4I 2026-11-05. For a contest
         that UsesDomesticFile, LOGDUPE.DomesticMultiplierOfRememberedExchange
         maps the remembered exchange through the file; when nothing in it
         maps (a zone, a name, a class sent with no QTH), the "Mult needs
         for" header names the CALL instead of the bare field. THE BASE
         ANSWERS FALSE. True only where the received field IS the
         multiplier and the file does not list it: YOTA's age
         (CalculateQSOPoints writes it to DomMultQTH; YOTA.dom's lines carry
         no '=', so its table maps nothing). *)
      function UnmappedHintIsTheMultiplier: boolean; virtual;

      (* IS THE DOMESTIC MULTIPLIER THE FOUR-CHARACTER GRID SQUARE, A ROVER
         BEING WORKED AGAIN IN EVERY SQUARE? -- M11 S6 part 1. Four engine
         sites asked `ContestSession.DomesticMult = GridSquares`: a rover is
         never a dupe (LOGEDIT.CallIsADupe), a rover's squares worked before
         zero its points (LOGSUBS2.LogContact), the partial-call mults are
         shown from any window (LOGSUBS2.ShowPartialCallMults), and the grid
         status (LOGSTUFF.DisplayGridSquareStatus). True for the ARRL VHF
         contests, the CQ VHF, the OZHCR VHF and the RTC, each holding its
         own copy (design 1.4). THE BASE ANSWERS FALSE. *)
      function HasGridSquareMultiplier: boolean; virtual;

      (* IS THE DOMESTIC MULTIPLIER THE TWO-LETTER GRID FIELD? -- M11 S6 part
         1. The sheet keys such a multiplier on the field and reads an old
         log's four-character keys too (uMults.IsDmMult), and WSJT-X's
         station hint shows the field (uWSJTX); both asked
         `ContestSession.DomesticMult = GridFields`. True for the Russian
         Cups CW and SSB, TOEC, WW Digi and WWL. THE BASE ANSWERS FALSE. *)
      function HasGridFieldMultiplier: boolean; virtual;

      (* DOES A DOMESTIC QTH TAKE THE PLACE OF THE DX MULTIPLIER? -- M11 S6
         part 1. LOGDUPE.GetDXQTH gives no DX QTH to a QSO that has a
         domestic QTH (unless COUNT DOMESTIC COUNTRIES) in a contest whose
         domestic multiplier is the text as written; it asked
         `ContestSession.DomesticMult = WYSIWYGDomestic`. True for the eleven
         WYSIWYG contests, at the stations that run it (the ALRS cup but for
         a Russian entrant who counts RDA districts, the DARC 10 m for a
         German entrant only). THE BASE ANSWERS FALSE. *)
      function DomesticQTHReplacesDXMultiplier: boolean; virtual;

      (* IS A DOMESTIC QTH THAT LOOKS LIKE A GRID NEVER ONE? -- M11 S6 part 1.
         An RDA district ('MO12') has a grid square's shape; the ADIF tail
         (POSTUNIT) writes such a QTH as GRIDSQUARE unless the contest says
         no. It asked `ContestSession.DomesticMult <> RDADistrict`. True for
         RDA, and for the ALRS cup at a Russian entrant who counts RDA
         districts. THE BASE ANSWERS FALSE. *)
      function DomesticQTHIsNeverAGrid: boolean; virtual;

      (* IS THE DOMESTIC QTH LOOKED UP IN THIS CONTEST'S DOMESTIC FILE? -- M11
         S6 part 1b, 2026-10-14 (docs/CONTEST_FACTORY_M11_PLAN.md S6).

         Two engine sites asked `ContestSession.DomesticMult = DomesticFile`:
         LOGSUBS2.LogContact rewrites a mobile's call to call/QTH in such a
         contest (a QSO party's rover), and uContestReadiness reports such a
         contest with no file named. It is STATED, not derived: the
         contest's domestic file NAME says nothing about it (plan 2.6 -- eight
         contests disagree).

         A CONTEST THAT ANSWERS TRUE STATES NO SHAPE: its
         DomesticMultiplierFromQTH is the base's (consult the file) and none
         of the four flags above is set -- pinned for every contest at every
         roster station by uTestDomesticMultiplier.

         STATED ONCE PER FAMILY WHERE THE RULE IS THE FAMILY'S -- the state
         QSO parties (each counts the counties and states of its .dom),
         Sweepstakes' two modes and the NRAU-Baltic's -- and per class
         otherwise. A rule that depends on the entrant asks Station, testing
         exactly what its DescribeSession tests to state DomesticFile (ARRL
         DX, JIDX, OK DX, UBA, the Ukrainian DX, YU DX).

         THE BASE ANSWERS FALSE -- every contest whose session ran another
         domestic kind, or none. *)
      function UsesDomesticFile: boolean; virtual;

      (* MAY THE STATION SPOT ITSELF IN THIS CONTEST? -- issue 188, 2026-11-19.
         A SPONSOR-RULE FACT, stated per contest with its source, never
         inferred: the SPOTME macro, Control -> Self-spot and the automatic
         trigger all refuse and send nothing where this is False. THE BASE
         ANSWERS FALSE, so a contest whose rules were never read for this does
         not spot its operator. A contest that says True also states
         SelfSpotMinimumMinutes. See uSelfSpotRule for what the answers gate. *)
      function AllowsSelfSpotting: boolean; virtual;

      (* AND FOR THIS ENTRY? For a contest whose rule names who may: the two RAC
         contests by category, New York and Mississippi by the station category,
         Florida by the call. aStationCategory is CATEGORY-STATION as the log
         has it. A rule about the station itself reads Station, so ask the OPEN
         contest (uContestFactory.ActiveContest), never the registry's identity
         object, whose Station is blank. THE BASE ANSWERS AllowsSelfSpotting: a
         rule that names nobody is the same for all. *)
      function AllowsSelfSpottingIn(aAssisted: tCategoryAssisted;
                                    aOperator: tCategoryOperator;
                                    const aStationCategory: string): boolean; virtual;

      (* WHAT THE OPERATOR IS TOLD when AllowsSelfSpottingIn refuses an entry of
         a contest that allows it to others. Every contest that overrides that
         states this too; the base has nothing to say. *)
      function SelfSpotCategoryRefusal: string; virtual;

      (* THE LEAST NUMBER OF MINUTES BETWEEN TWO SELF-SPOTS that this contest's
         stated rule allows; the operator's interval setting is never applied
         below it. 0 where AllowsSelfSpotting is False (there is nothing to
         space). *)
      function SelfSpotMinimumMinutes: integer; virtual;

      (* DOES THIS CONTEST HAVE A DOMESTIC MULTIPLIER AT THIS STATION? -- M11
         S6 part 2, 2026-10-14 (docs/CONTEST_FACTORY_M11_PLAN.md S6, F23).

         It replaces the session's DOMESTIC KIND, deleted with
         DomesticMultType: the engine asked `kind <> NoDomesticMults`
         (ContestSession's DoingDomesticMults) whether to read a domestic QTH
         at all, flag a domestic multiplier, show the domestic column, list
         the remaining domestic multipliers and total them. That question has
         no QSO in hand, and it is answered here, against Station -- LIVE, as
         HasDXMultiplier, HasPrefixMultiplier and HasZoneMultiplier are, so a
         mid-session change of MY CALL without a CONTEST change is followed
         (F23 closed: the kind was resolved once, by FoundContest, while the
         rules read Station).

         COMPOSED ONCE, HERE, FROM WHAT EACH CONTEST ALREADY STATES: a
         contest looks its domestic QTH up in its file (UsesDomesticFile), or
         states one of the shapes whose answers the engine asks
         (HasGridSquareMultiplier, HasGridFieldMultiplier, the WYSIWYG
         DomesticQTHReplacesDXMultiplier, the RDA DomesticQTHIsNeverAGrid).
         So the 94 domestic-file contests and the 22 with such a shape state
         nothing more. THE THREE WHOSE SHAPE HAS NO SUCH ANSWER OVERRIDE IT:
         the RSGB IOTA (an IOTA reference) and WAG and the DARC 10 m (a DOK,
         outside Germany).

         INVARIANT: True exactly where the contest reads a domestic QTH --
         looks it up in its file, or decides at least one text itself --
         pinned for every contest at every roster station by
         uTestDomesticMultiplier. THE BASE'S COMPOSITION IS FALSE FOR A
         CONTEST THAT STATES NONE OF THEM.

         IT NO LONGER ANSWERS "IS A TYPED QTH CHECKED?" ON ITS OWN -- that is
         ChecksQTHAgainstDomesticFile, below, which defaults to this answer. *)
      function HasDomesticMultiplier: boolean; virtual;

      (* IS A RECEIVED QTH CHECKED AGAINST THE SESSION'S DOMESTIC TABLE? --
         2026-12-15 (WRT; NY4I's option B).

         WHY IT IS ITS OWN QUESTION. LOGDOM's TDomQTHTable.GetDomQTH took
         ANY text as a QTH for a contest with no domestic multiplier, so
         "check the QTH" and "count a domestic multiplier" were one switch.
         WRT's state is NO multiplier (the worked call is), yet a W/VE
         station's state must be a real one: NY4I typed 'IA TED' for W8UI
         and it logged name IA, QTH TED. This answer is the lookup's alone;
         every other reader -- flagging, counting, showing, the hint, the
         import's domestic arm, the Cabrillo column -- stays on
         HasDomesticMultiplier.

         THE BASE ANSWERS HasDomesticMultiplier (the virtual, so the three
         shape contests that override it follow), so every contest that does
         not override this behaves exactly as before. WRT alone overrides it.

         INVARIANT: a contest that answers True WITHOUT counting a domestic
         multiplier names a domestic file (DomesticFileName) -- it has no
         shape rule to decide a text, so with no file its table is empty and
         every typed QTH is refused. Pinned over the registry by
         uTestContestWRT, with the closed set of such contests (WRT). *)
      function ChecksQTHAgainstDomesticFile: boolean; virtual;

      (* THE EXCHANGE RULES THE ENGINE DECIDED BY THE SESSION'S SHAPE -- M11
         S7, 2026-10-14 (docs/CONTEST_FACTORY_M11_PLAN.md S7).

         Each was a test of ContestSession.Exchange outside the four shape
         machines: a sponsor's decision written as "the exchange is spelled
         this way". Each is now the contest's own answer, STATED PER CLASS
         FOR EXACTLY THE CONTESTS WHOSE SESSION RAN THE TESTED SHAPES, and
         where the entrant decides that shape, asking Station through the
         test its DescribeSession chooses the shape by. Pinned for every
         contest at every roster station by uTestExchangeRules, with a
         cross-check against the old compares until S9 deletes the shape.

         THE BASE ANSWERS FALSE TO EACH.

         IS A CALL'S /SUFFIX A ROVER'S COUNTY? MainUnit's two rover routines
         strip a /suffix the domestic table knows before the country lookup,
         and offer it as the exchange. S7 transcribed it from the
         RSTDomesticQTH, RSTQTH and RSTDomesticOrDXQTH shapes (25 contests).

         NY4I RULED ON Q94 WITH Q90 (2026-10-14): "yes QSO parties allow it
         but in any contest NY4I/7 or VP9/NY4I is a valid call." A /suffix
         is a county rover ONLY IN A QSO PARTY, and there it is BOTH
         stripped here AND split on export (SplitsRoverCallOnExport, below).
         So every state party answers True on TContestStateQSOPartyBase;
         the multi-state parties (7QP, NEQP, IN7QPNE) state it on their own
         classes; County Hunter keeps its strip (a decision recorded in
         docs/CONTEST_FACTORY_OPEN_QUESTIONS.md Q94, not NY4I's). Every
         other contest leaves the slash call alone -- the ARRL DX, ARRL
         160, PACC, LABRE, TOEC and ALRS stopped stripping. *)
      function StripsRoverCountyFromCall: boolean; virtual;

      (* DOES ADIF EXPORT WRITE A ROVER'S CALL AS THE BARE CALL PLUS
         APP_TR4W_ROVERCALL? -- uADIF.ResolveRoverCall, through
         uContestRegistry.ContestSplitsRoverCallOnExport, and only where the
         /suffix is the QSO's own QTH. M10 S8 put it on the state-party base
         for the fifteen parties whose deleted row said CountyLineAllowed;
         Q90/Q94 (2026-10-14, above) made it every QSO party's answer, and
         it moved here so a multi-state party, which is not on that base,
         can state it. True exactly where StripsRoverCountyFromCall is,
         except County Hunter, which strips and does not split. *)
      function SplitsRoverCallOnExport: boolean; virtual;

      (* IS THE RECEIVED QTH PART OF THE DUPE KEY? -- False (the base): the
         dupe key is the call as logged, on the band and mode, as it has
         always been. True says the same call on the same band and mode is a
         NEW QSO when the QTH it SENT differs: Q118, NY4I 2026-10-17, "New
         QSO per county" for the New York QSO Party, then "All state
         parties" -- TContestStateQSOPartyBase answers True (DXLog's
         DOUBLE_QSO=PER_BAND_MODE_RCVD / _RECINFO for every one of them).

         ONE OF TWO VIRTUALS (DupeKeyTour, below, is the other);
         DupeKeyQualifier, below, is derived from them and is deliberately not
         virtual, so a class cannot say "qualified" while answering no
         qualifier, or the reverse -- the shape CountyLineAllowed uses. Asked
         of ContestIdentity (the answer must not depend on the station; a
         class that ever makes it so must move LOGEDIT's callers to
         ActiveContest). Pinned by uTestNYQPRover. *)
      function DupeKeyIncludesReceivedQTH: boolean; virtual;

      (* WHICH TOUR OF THE CONTEST aQso FALLS IN, FOR A CONTEST THAT ALLOWS A
         REPEAT IN ANOTHER TOUR -- '' (the base): no tours, the dupe key is
         what it always was. A non-empty text names the tour, from the QSO's
         OWN logged time (a logged QSO reads its record), and joins the dupe
         key through DupeKeyQualifier: the same call on the same band in
         another tour is a NEW QSO, and on another band in the same tour it
         already was (the dupe bits are per band). First stated by the Popov
         Youth Cup (RADIO-YOC, SRR 2026 regulation, Q136, 2026-10-22).

         A CHECK MADE BEFORE THE EXCHANGE EXISTS STILL ASKS THE CALL ALONE --
         a station worked in tour 1 shows DUPE in the call window in tour 2
         until the QSO is logged: information, not a gate (NY4I, 2026-10-18,
         Q118). The answer must not depend on the station, as above. *)
      function DupeKeyTour(const aQso: ContestExchange): string; virtual;

      (* DOES THE PLACE A ROVER SENT THE QSO FROM MAKE IT A NEW QSO? -- False
         (the base). NY4I, 2026-11-18, issue 133: "NY4I/PIN is NOT a dupe of
         NY4I/PAS. The dupe key must include the rover's own district (the
         call it sent), as the HQP rules say" ("AH7RF/KOH is a different
         station than AH7RF/KON and can be worked again on the same band and
         mode"). TContestStateQSOPartyBase answers True: every state party
         whose own places a rover may operate from. The place is the record's
         ceRoverQTH (log schema 12), '' for every QSO not sent while roving,
         so a fixed station's key is exactly what it was. The answer must not
         depend on the station, as above. *)
      function DupeKeyIncludesSentQTH: boolean; virtual;

      (* THE TEXT, BESIDES THE CALL, THAT MAKES aQso A NEW QSO FOR DUPES --
         '' when DupeKeyIncludesReceivedQTH is False, else the QSO's own
         received QTH: the domestic QTH the contest's file resolved it to,
         else the text as typed (a DX station's DX), upper case; '' when
         nothing was received, which is the call alone. Then the tour
         (DupeKeyTour), when the contest has tours: '' plus a tour is the
         tour alone. Then, where DupeKeyIncludesSentQTH, the place a rover
         sent the QSO from (ceRoverQTH): a QSO from KON is not a dupe of one
         from KOH.

         READ FROM THE RECORD, never from live state ("a logged QSO reads its
         record"), so the live check at LogContact, the log loader and the
         rescore build one dupe sheet (LOGEDIT.QSOIsADupe and
         AddQSOToDupeSheets). A check made BEFORE the exchange exists has no
         record and asks the call alone (EditableLog.CallIsADupe), as it
         always has: a call worked from one county shows DUPE until the QSO
         from the new county is logged -- NY4I, 2026-10-18, "a reasonable
         compromise" (Q118). *)
      function DupeKeyQualifier(const aQso: ContestExchange): string;

      (* THE RECEIVED QTH AS THE DUPE KEY READS IT, asked only where
         DupeKeyIncludesReceivedQTH. The base: the QTH as described above. A
         contest whose received QTH does not always say which station it was
         overrides (Vermont: an FT8 grid, issue 268). '' is the call alone.
         Must not depend on the station, as above. *)
      function DupeKeyReceivedQTH(const aQso: ContestExchange): string; virtual;

      (* THE PART OF THE DUPE KEY THAT IS KNOWN BEFORE THE EXCHANGE: which of
         the modes sharing one dupe slot a contact is in. '' (the base, for
         every contest but the Vermont QSO Party) is one group: a call worked
         in the slot shows DUPE. A contest that credits two contacts in one
         slot names the group, so a call worked in FT8 does not show DUPE to an
         operator who is about to work it in RTTY (issue 268). aExtMode is
         eNoMode for a typed call or a spot. Asked by EditableLog.CallIsADupe
         and AddQSOToDupeSheets, so both build one key. Must not depend on
         the station, as above. *)
      function DupeGroupBeforeExchange(aMode: ModeType;
                                       aExtMode: ExtendedModeType): string; virtual;

      (* WHICH MODE A QSO IN aMode IS A DUPE IN -- aMode itself (the base):
         where the contest counts QSOs by mode, CW, digital and phone are
         three separate dupe modes, as they always were. A contest whose
         sponsor groups modes for dupes answers the mode it groups aMode
         under: the New England QSO Party (2026-10-23, the neqp.org FAQ: "the
         same station can be contacted on CW and SSB on each band ... digital
         QSOs are considered the same as CW") answers CW for Digital.

         ASKED BY THE DUPE SHEETS ONLY (uCallsigns' MarkDupeBits, DupeBitsSay
         and the dupe-sheet window), through ContestDupeModeOf, which keeps
         the keys Both and NoMode as they are. Never the multiplier sheets --
         a multiplier counted by mode is another rule -- and never the
         points. The QSO's OWN logged mode is what is asked, so live entry,
         the loader, the rescore and import build one sheet. Asked of
         ContestIdentity: the answer must not depend on the station. *)
      function DupeModeOf(aMode: ModeType): ModeType; virtual;

      (* WHICH MODE A QSO IN aMode COUNTS ITS MULTIPLIERS IN -- aMode itself
         (the base): where the contest counts multipliers by mode, CW,
         digital and phone are three separate multiplier modes, as they
         always were. A contest whose sponsor groups modes for multipliers
         answers the mode it groups aMode under: the Louisiana QSO Party
         (issue 122, rule 9.1: "CW/Digital and Phone contacts count as
         separate multipliers") answers CW for Digital, so a parish worked on
         CW and again on RTTY on one band is ONE multiplier.

         THE MULTIPLIER SHEET'S TWIN OF DupeModeOf, and never the same
         answer by inheritance: a contest may group modes for dupes and not
         for multipliers. Asked ONLY through LOGDUPE.MultiplierSlotMode
         (ContestMultiplierModeOf over ContestIdentity), which every write
         to the sheet and every "is it new / how many in this mode" read
         uses (MultiplierSheetMode: SetMultFlags, the spot hint, the
         remaining-multipliers window, the totals window) -- so the sheet is
         written and read in one slot. A per-mode BREAKDOWN of the sheet's
         totals (the summary sheet, score posting, the matrix) reads every
         slot and shows a grouping contest's digital multipliers under CW. It changes nothing where the session does not
         count multipliers by mode (the read key is then Both). Never the
         points, never the dupe sheet. The QSO's OWN logged mode is what is
         asked, so live entry, the loader and the rescore build one sheet.
         Asked of ContestIdentity: the answer must not depend on the station.
         uTestMultiplierMode holds every other contest to identity. *)
      function MultiplierModeOf(aMode: ModeType): ModeType; virtual;

      (* WHOSE COUNTY IS THIS QSO'S QTH? -- the state (or province) of the
         party county the QSO's QTH names, '' when it names none (a state, a
         province, DX, nothing). Read by ADIFWorkedStationState, below, and
         by PostUnit's CNTY block as the county's prefix (Q76/Q89, NY4I
         2026-10-16). The QTH is uADIF.ADIFPartyQTHKey: the domestic table's
         key, else the logged QTH.

         EACH PARTY KNOWS ITS OWN SPELLING. A single-state party
         (TContestStateQSOPartyBase) answers its HostState for any key that
         is not two letters -- every county key in target/dom is longer,
         every state and province key is two. The 7QP's keys lead with the
         state (AZAPH), New England's end with it (ANDME), and IN7QPNE routes
         its own (IN7QPNEPartyOfQTH; Delaware's NDE/KDE/SDE are DE).
         Base ''. *)
      function ADIFCountyState(const aQso: ContestExchange): string; virtual;

      (* THE ADIF STATE OF THE WORKED STATION -- uADIF.GetADIFStateForQSO,
         read by EmitADIFRecord for a QSO carrying a QTH. ADIF's STATE is
         "the contacted station's Primary Administrative Subdivision (e.g.
         US State, JA Island, VE Province)" (Q89), and the entrant's own is
         MY_STATE (Q76, NY4I 2026-10-16).

         A QSO PARTY ANSWERS uADIF.ADIFStateOfPartyQSO(ADIFCountyState(aQso),
         aQso): the county's state for a party county, the QTH itself when
         it is a code ADIF allows for the worked station's country (an
         out-of-state station's state, a VE's province), else '' (DX). Stated
         once on TContestStateQSOPartyBase, and by the 7QP, New England and
         IN7QPNE classes.

         D7, AND THIS PROGRAM UNTIL Q76, wrote the PARTY's state on every QSO
         carrying a QTH -- a Michigan log said STATE:MI for a station in DC
         -- and British Columbia none at all, because the old test wanted a
         two-letter QSOPartyArea and BC's is 'VE7'.

         THE BASE ANSWERS FROM THE GRID THE STATION SENT (NY4I, 2026-11-25:
         "if we can determine the state from the actual grid sent, it seems
         reasonable to set the state"): ADIFReceivedGridSquare, when it has
         one, goes through uADIF.ADIFStateOfGridSquare -- the state only when
         the grid lies in exactly ONE state AND ADIF allows that state for the
         CALL's CTY country (a VE or KP4 call in a border grid gets none).
         '' for every other contest: no other QTH is known to be a state.

         PRECEDENCE: A CLASS THAT OVERRIDES THIS IS AUTHORITATIVE. The QSO
         parties, the ALL JA and POTA state their own rule and the grid is
         never consulted for them, even when they answer ''. Because this is
         the one answer EmitADIFRecord asks, the export file and every
         external logger payload (one generator, ADIFContactForExternal)
         agree. The state is NOT written into QTHString or DomesticQTH: those
         drive multipliers. *)
      function ADIFWorkedStationState(const aQso: ContestExchange): string; virtual;

      (* THE MAIDENHEAD GRID THE WORKED STATION SENT, '' when this contest's
         exchange carries none -- the grid ADIF's GRIDSQUARE is written from.
         The same tests PostUnit applies before it writes GRIDSQUARE: the
         contest's exchange text may hold a grid
         (ExchangeTextMayHoldGridSquare) or its exchange is one
         (ReceivesGridSquareExchange), a domestic QTH that is never a grid
         (the RDA district) is not one, and the text is a well-formed locator
         (IsADIFGridSquare). DomesticQTH first, else QTHString (the digital
         contests keep the grid in both). The RECEIVED grid only: our own
         (MyGridSquare) is never read here. *)
      function ADIFReceivedGridSquare(const aQso: ContestExchange): string;

      (* DOES ADIF EXPORT WRITE CNTY (state,county) FOR A QSO OF THIS PARTY?
         -- PostUnit's CNTY block, beside ADIFCountyState, which is the
         county's prefix (Q89, NY4I 2026-10-16). ADIF's CNTY is an
         ENUMERATION (Secondary Administrative Subdivision, ADIF 3.1.6
         III.B.22) defined for Alaska, Hawaii, the USA, the Russian entities,
         Ukraine, Japan, New Zealand and Spain and NOTHING for Canada, so a
         BC regional district written there is a value the spec does not
         allow: British Columbia answers False and its district goes to the
         sponsor in the Cabrillo exchange only. True on
         TContestStateQSOPartyBase; base False. *)
      function WritesADIFCounty: boolean; virtual;

      (* IS aKey ONE OF THIS CONTEST'S COUNTIES, AND WHAT DOES ITS COUNTY FILE
         CALL IT? -- the name PostUnit's CNTY block (ADIFCountyOfQSO) hands
         ADIFCountyName, for the worked station's CNTY and a rover's or an
         in-state station's my_county (issues 133 and 87, 2026-11-20).
         aName is the line's ^Name, upper cased as the multiplier list holds
         it ('' where the line names none). Read from the contest's OWN
         county file, never from the session's multiplier list: an in-state
         session loads a file that files every county under the host state,
         so the list had no county to name and an in-state station wrote no
         CNTY. Base False: no county file. MAIN THREAD ONLY where it reads
         lazily (TContestStateQSOPartyBase). *)
      function CountyFileCountyName(const aKey: string;
                                    out aName: string): boolean; virtual;

      (* A SECOND EXPORT FILE FOR SOME OF THE CONTEST'S QSOs -- issue 272
         (NY4I, 2026-11-19: "the answer to which contacts go into a separate
         file would be something resident in the contest class").

         DistinctAdditionalExportFormat says whether there is one: defNone,
         the base's answer, leaves every export as it is; defADIF means a
         sponsor who takes those QSOs as an ADIF file and does NOT take them
         in the Cabrillo. DistinctAdditionalExportModes names the extended
         modes (a Digital QSO whose ExtMode is in the set), and
         DistinctAdditionalExportFileTag the text that goes into the file's
         name (uLogDatabase.LogExportFileName: "<log>-<tag>.adi").

         GoesToDistinctAdditionalExport is the per-QSO question the writers
         ask; a contest that needs more than a mode may override it (the
         seam is the predicate, not the set). *)
      function DistinctAdditionalExportFormat: TDistinctExportFormat; virtual;
      function DistinctAdditionalExportModes: TExtendedModes; virtual;
      function DistinctAdditionalExportFileTag: string; virtual;
      function GoesToDistinctAdditionalExport(const aQso: ContestExchange): boolean; virtual;

      (* ONE CABRILLO FILE PER ACTIVATION? -- issues 133 and 87, rover step F
         (NY4I, 2026-11-19: "a contestclass option to split Rover logs").
         False, the base: one Cabrillo for the whole log, however the station
         roved. True: when the log roved (a row has my_rover_qth) from two
         places or more, PostUnit.CreateCabrilloFile writes one file per place
         a QSO was sent from ("<log>-<place>.log"), each with its own CALLSIGN
         (the activation's call, AH7RF/KOH) and sent QTH; a boundary QSO's two
         rows go one to each file; every file's CLAIMED-SCORE is the WHOLE
         log's ("the activations are ALL PART OF THE SAME SCORE"). The ADIF
         stays one file. See uCabrilloActivation. Only the Hawaii QSO Party
         answers True: its rules alone ask for "a separate log for each
         activation". The answer must not depend on the station. *)
      function SplitsCabrilloByActivation: boolean; virtual;

      (* THE COUNTY NAME CNTY WRITES after the state and a comma -- PostUnit's
         CNTY block, asked only where WritesADIFCounty is True and the QTH is
         one of the contest's counties (CountyFileCountyName). aDomesticName
         is the county file's display name (the .dom's ^Name; the session's
         multiplier list until 2026-11-20), which IS the ADIF county for a party whose
         multipliers are counties: the base answers it. A party whose
         multipliers are parts of counties maps them (the Hawaii QSO Party's
         districts, #118); '' writes no CNTY. *)
      function ADIFCountyName(const aQso: ContestExchange;
                              const aDomesticName: string): string; virtual;

      (* DOES ONE SEARCH-AND-POUNCE ENTRY CARRY SEVERAL QTHs? -- NOTHING IN
         THE PROGRAM ASKS THIS SINCE ISSUE 558; the parser queues the further
         QTHs and MainUnit.TryLogContact logs them. MainUnit.ReturnInSAPOpMode,
         after logging, re-entered the first QTH of
         an exchange whose second field is a word. It asked for the
         RSTDomesticQTH and RSTQTH shapes: 21 contests, a subset of the
         rover's (plan F4). *)
      function LogsSeveralQTHsFromOneEntry: boolean; virtual;

      (* MAY THE RECEIVED EXCHANGE BE BLANK? -- ParametersOkay logs a QSO
         with an empty exchange, and LOGSTUFF.ProcessExchange hands an empty
         one to the contest, only where this says so. It
         asked for the RSTNameAndQTH and RSTAndPOTAPark shapes: BWQP, the
         General QSO and POTA. *)
      function AcceptsBlankExchange: boolean; virtual;

      (* STATION VALUES THIS LOG MAY STATE FOR ITSELF THOUGH NEW CONTEST ASKS
         FOR NONE OF THEM -- issue 594 (NY4I, 2026-12-31): rows of This contest's
         values. The base's [] is the answer of every contest whose New Contest
         prompts already name what it sends; General QSO asks nothing there and
         sends a name and a state. *)
      function FactsOfferedUnasked: TStationFacts; virtual;

      (* OF THESE, A BLANK IN THIS LOG IS "SEND NONE", not "as the station".
         The base's [] is ruling Q4 (NY4I, 2026-12-02), a blank follows the
         station, for every contest: an exchange its sponsor fixes has no
         optional value. General QSO's name is one (NY4I, 2026-12-31). *)
      function FactsSentAsNone: TStationFacts; virtual;

      (* HOW MANY CHARACTERS THE EXCHANGE BOX TAKES -- MainUnit.
         CreateMainWindow. 35 was a literal there. An exchange of a few short
         fields never reaches it; POTA's, which may name ten parks, does
         (issue 399), and states its own. The engine's strings on the way to
         the log hold 160: a contest that states more must widen them. *)
      function ExchangeEntryMaxLength: integer; virtual;

      (* MUST THE ENTRY BE REFUSED RATHER THAN TAKE aWord AS THE CALL? --
         MainUnit.ParametersOkay, under CALLSIGN UPDATE ENABLE, asks this of
         the word LOGSTUFF.GetCorrectedCallFromExchangeString would make the
         QSO's call, BEFORE it is taken. True refuses the entry with
         aMessage. aIsDomesticQTH is the engine's domestic table. Base: never (False, ''). Sweepstakes
         asks when the word is also its exchange (NY4I, 2026-11-04: "if
         ambiguous since a99ct is an edge case, we can ask"). *)
      function RefusesCallFromExchangeWord(const aWord: string;
                                           aIsDomesticQTH: TDomesticQTHTest;
                                           out aMessage: string): boolean; virtual;

      (* DOES THE ZONE EXCHANGE CARRY THE STATE SENT? -- FCONTEST's zone
         messages append the state this contest sends (SentMyState, when
         there is one) after the zone. It asked for the
         RSTZoneAndPossibleDomesticQTH shape: CQ WW RTTY. *)
      function SendsStateAfterZone: boolean; virtual;

      (* DOES THE ENTRANT SEND MY SECTION, AND NOT MY STATE? -- issue 553. The
         readiness check asked every contest whose exchange carries a domestic
         QTH for MY STATE, so a Sweepstakes set up in full (precedence, check
         and section) was told that its state was missing. True: Sweepstakes,
         Field Day and Winter Field Day, whose DescribeSession sends
         aStation.MySection. THE BASE ANSWERS FALSE, and
         uTestContestFactory.Test_TheContestsThatSendTheSectionSaySo holds
         every contest's answer against the exchange it really sends. *)
      function SendsSectionNotState: boolean; virtual;

      (* WHAT THE EXCHANGE CARRIES -- M11 S9d, 2026-10-15
         (docs/CONTEST_FACTORY_M11_PLAN.md S9d). The S7 treatment for the
         last readers of the session's shape that decided a rule: each was a
         set of exchange kinds, now the contest's own answer, stated per
         class for exactly the contests whose session ran a kind in the set,
         asking Station where the entrant decides it. Pinned for every
         contest at every roster station by uTestExchangeRules, with a
         cross-check against the old sets until S9e deletes the kind.

         THE BASE ANSWERS FALSE TO EACH.

         DOES THE EXCHANGE CARRY A DOMESTIC QTH? uContestReadiness's
         DOMESTIC_QTH_EXCHANGES: the readiness check reports an empty MY
         STATE for it, and LOGSTUFF's improper-domestic-QTH refusal names MY
         COUNTRY as the setting that chose the exchange (ExchangeModeAttribution).
         A ZONE? ZONE_EXCHANGES: the readiness check reports an empty MY
         ZONE. A GRID SQUARE? GRID_EXCHANGES: an empty MY GRID. ALL THREE
         ARE TRANSCRIBED, NOT JUDGED (plan F28): they are sets of RECEIVED
         kinds standing for what the station SENDS, and the grid one is the
         third grid set in the tree, which disagrees with the other two
         (ReceivesGridSquareExchange, and ExchangeTextMayHoldGridSquare --
         uGridShape.GRID_CARRYING_EXCHANGES until M11 S9e part 1). *)
      function ExchangeCarriesDomesticQTH: boolean; virtual;
      function ExchangeCarriesZone: boolean; virtual;
      function ExchangeCarriesGridSquare: boolean; virtual;

      (* DOES A STATION OF THIS COUNTRY SEND US A ZONE? -- NY4I, 2026-12-15
         (bench: the Croatian DX contest offered CTY.DAT's ITU zone 28 as
         9A4DS's initial exchange, where a Croatian station sends a county).
         aCountryID is the worked call's CTY country ID (QTHRecord.CountryID).
         Asked by LOGEDIT.InitialExchangeEntry's zone arm, through
         ContestReceivedExchangeCarriesZoneFrom: False offers no zone at all
         -- neither the call history's nor CTY.DAT's.

         THE BASE ANSWERS TRUE, DELIBERATELY: the zone arm offered a zone
         for every call before this was asked, and a contest whose exchange
         carries no zone never reaches the question. Every contest but the
         Croatian relies on it, pinned by the registry walk in
         uTestContestCroatian.Test_OnlyTheCroatianWithholdsAZoneFromACountry.
         Only a contest whose sponsor says some country sends no zone
         overrides it. *)
      function ReceivedExchangeCarriesZoneFrom(const aCountryID: string): boolean; virtual;

      (* MAY A WORD OF THIS CONTEST'S EXCHANGE BE READ AS A GRID SQUARE? --
         M11 S9e part 1 (S9f), 2026-10-15. TREE.LooksLikeAGrid asks it FIRST,
         before any string work, and answers False without looking at the
         text when it is False: the call-history window's beam heading
         (LOGWIND, LOGEDIT), the VHF beam heading in the call window
         (MainUnit), the ADIF tail's GRIDSQUARE (PostUnit) and the external
         logger's (uExternalLogger).

         It was `ContestSession.Exchange in uGridShape.GRID_CARRYING_EXCHANGES`
         (RSTAndOrGrid, Grid2, RSTAndGrid3, Grid, RSTQSONumberAndGridSquare,
         RSTNameAndQTH, RSTAndPOTAPark, RSTAndGrid), and each class states it
         for exactly the contests whose session ran one of those kinds: 18,
         the same at every station. TRANSCRIBED, NOT JUDGED (plan F28): it is
         the FOURTH grid answer in the tree -- it holds BWQP, the General QSO
         and POTA (a name-and-QTH or park exchange whose QTH word may be a
         grid) and not the Cup RF or Grid Loc, which ExchangeCarriesGridSquare
         does. THE BASE ANSWERS False.

         NO STATION DECIDES IT, so LooksLikeAGrid asks the contest's IDENTITY
         (uContestRegistry.ContestIdentity, no station, no rebuild) -- pinned
         station-independent by uTestExchangeKindReaders. A contest that ever
         answers it from Station must move that reader to ActiveContest. *)
      function ExchangeTextMayHoldGridSquare: boolean; virtual;

      (* DOES THE PER-QSO EXCHANGE STRING LEAD WITH THE SERIAL? --
         MainUnit.PerQSOExchString, which writes each QSO of a multi-county or
         multi-park entry its own SRX_STRING (Issue #889), leads with the
         received serial where the sponsor's exchange does (the California,
         Pennsylvania and Virginia parties, as its comment says) and with
         the RST everywhere else. It asked for the QSONumberDomesticQTH and
         QSONumberDomesticOrDXQTH shapes (M11 S9d), which the Ural Cup and the
         Ukraine Championship run too. *)
      function PerQSOExchangeLeadsWithSerial: boolean; virtual;

      (* IS THIS CONTEST RUN IN THIS MODE? -- an IDENTITY question, asked of
         an ADIF record, and of nothing else (M7b batch 2, 2026-10-02).

         ADIF's CONTEST_ID cannot always name one contest: RSGB-ROLO is ADIF's
         id for both RSGB RoPoCo runnings, the CW and the SSB, and TR4W keeps
         them as two ContestTypes. Once the whole record is read, the importer
         asks the contests that share the record's id which of them runs in
         its MODE (uContestRegistry.ContestOfADIFRecordMode); the lowest that
         says yes is the record's contest, and when none does the id's own
         answer stands.

         IT DOES NOT SCORE. A QSO in another mode is not refused, credited or
         zeroed by this -- that would be a band-like rule (UsesBand), and no
         contest has stated one for modes. THE BASE ANSWERS TRUE FOR EVERY
         MODE, so a contest that shares no id is untouched by construction. *)
      function RunsInMode(aMode: ModeType): boolean; virtual;

      (* IS THIS RECEIVED CLASS LEGAL FOR THIS CONTEST?

         NY4I, 2026-09-02, on where the exchange rules go: "Shouldn't this class
         have a function called ValidExchange where we move the exchange rules?
         Basically, anywhere the main program goes through a case statement on
         the contest type."

         LOGSTUFF.ValidClass is that case statement in miniature and shows why
         it has to move. One function holds TWO contest-specific facts -- which
         letters are legal (A-F for ARRL Field Day, I/O/H/M for Winter Field
         Day) and which error to show -- so adding a contest with a class means
         editing a shared routine, and the two Field Days, which NY4I says
         "keep diverging with rule changes each year", diverge inside a single
         `if contest = ...`.

         THE BASE ACCEPTS EVERYTHING, because most contests have no class at
         all and "no rule" is the honest answer for them rather than a special
         case. A contest with a class overrides. Since M5b LOGSTUFF.ValidClass
         asks every contest -- ContestIdentity for a classless one -- and its
         own letter loop, which named both Field Days (inventory D1), is
         deleted.

         TR4QT names the equivalent validateReceivedExchange and gives it the
         same shape -- a boolean with the message out by reference, so the
         caller can put the text where it belongs without the rule knowing
         about a UI. *)
      function ValidateClass(const aClass: string;
                             out aErrorMessage: string): boolean; virtual;

      (* WHAT A DX STATION MAY SEND AS ITS QTH.

         The second contest decision inside
         ProcessClassAndDomesticOrDXQTHExchange, and it reads
         `if ((contest = WINTERFIELDDAY) and (TempString = 'MX'))` -- Winter
         Field Day accepts MX where ARRL Field Day does not.

         aResolved is what to STORE, which is not always what was typed: an
         EMPTY exchange resolves to 'DX', because a DX station sending only a
         class is taken to mean DX. Returning a separate value rather than
         editing the input keeps that substitution visible at the call site.

         The base accepts nothing, since a contest with no DX side has no rule
         to state. Only the two Field Days run this exchange type by default;
         since M5b the engine asks EVERY contest (ContestIdentity for a
         classless one) and has no fallback of its own -- the
         `TempString = 'DX'` copy of the Field Day rule that stood in LOGSTUFF
         for a contest with no class (inventory D2) is deleted. *)
      function ValidateDXQTH(const aQTH: string;
                             out aResolved: string;
                             out aErrorMessage: string): boolean; virtual;

      (* THE CONTEST PARSES AND VALIDATES ITS RECEIVED EXCHANGE -- M5b,
         2026-10-02.

         LOGSTUFF.ProcessExchange asks this for every exchange typed or
         re-parsed -- live entry's ParametersOkay, the log-line reader, the
         sender -- after the contest-blind gate (an empty exchange). True
         accepts and False refuses; a refusal that names a reason puts it in
         aErrorMessage, which the engine shows exactly as it shows an
         improper county or a bad ARRL section. An empty message leaves
         whatever the format's parser said.

         THE BASE IS THE PLAIN PARSE IN THE CONTEST'S FORMAT --
         ParseReceivedExchangeFormat, of the contest the session names in
         ExchangeFormatOf, else of this one (M11 S9d; it was
         aSession.ParseShape(aSession.Exchange, ...), the session's kind
         handed to one shared machine). It names no contest. A contest whose
         RULE differs overrides this, and calls inherited, or one of
         aSession.Parsers by name, for what it does not decide itself -- RAC
         takes a VE0 station's serial, LABRE a PY station's state, a state
         party refuses an out-of-state station working another out-of-state
         one (NY4I, design 7.10). A contest whose FORMAT differs overrides
         ParseReceivedExchangeFormat instead.

         AN OVERRIDE APPLIES ITS RULE UNDER THE FORMAT THAT CARRIED IT. Every
         rule that moved here was a branch inside one shape's parser, reached
         only when the session ran that shape; the shape is the class's own
         format now, so no rule tests it (M11 S2 deleted the tests, plan F11;
         S9d the session's kind). *)
      function ParseReceivedExchange(const aText: string;
                                     const aSession: TReceivedExchangeSession;
                                     var aExch: ContestExchange;
                                     out aErrorMessage: string): boolean; virtual;

      (* DOES THIS CONTEST REFUSE THIS QSO RECORD OUTRIGHT? -- 2026-10-23
         (NY4I: "a qso with a serial number of 0 should have never made it
         past input editing (or import)"). '' accepts; any other answer is
         the reason, shown as the caller already shows a refusal.

         A RULE ABOUT THE RECORD ITSELF, asked wherever a record is made or
         changed: the contest's own ParseReceivedExchange after its format's
         parse (typed entry), Edit QSO's save, and the ADIF import, which
         aborts the WHOLE import on the first refusal with nothing written
         (Q112's ruling), or skips it (ImportSkipsRefusedRecord). It is NOT an X-QSO rule: a refused record never
         reaches the log, where an X-QSO is logged and scores nothing
         (QSOIsOffContest).

         Needs no station -- asked of ContestIdentity on import and edit.
         THE BASE ACCEPTS EVERY RECORD, which is what every contest did
         before this existed. RTC is the first (serial 0). *)
      function LoggedQSORefusal(const aQso: ContestExchange): string; virtual;

      (* DOES THE ADIF IMPORT LEAVE OUT A RECORD LoggedQSORefusal REFUSES, AND GO ON?
         -- issue 473. The base's False is NY4I's Q112 ruling for every contest that
         refuses one: the import stops with nothing written. True: that record alone is
         skipped, and the import's report counts it and names the first. ARRL 10 only. *)
      function ImportSkipsRefusedRecord: boolean; virtual;

      (* MAY THIS WORD OF A TYPED EXCHANGE BE A CALLSIGN? -- M5b.

         LOGSTUFF.LooksLikeACallSign decides, from the word's shape, whether a
         call typed into the exchange corrects the call window's. That shape
         test names no contest. A contest whose exchange carries a word that
         looks like a call and is not one says so here: the PCC's 'N/X'.
         The base says nothing against any word. *)
      function MayBeACallsign(const aWord: string): boolean; virtual;

      (* DO WE SEND THE QTH THAT THE CONTACT BEFORE GAVE US? -- the RSGB RoLo
         (issue 35). True makes PostUnit fill
         TMyStationExchange.QTHReceivedBefore, and the CW character '(' send
         QTHPassedOn. The base: no. *)
      function PassesOnReceivedQTH: boolean; virtual;

      (* WHAT SUCH A CONTEST SENDS: aMy.QTHReceivedBefore, or its own QTH in
         the first contact. Asked only where PassesOnReceivedQTH is True. *)
      function QTHPassedOn(const aMy: TMyStationExchange): string; virtual;

      (* THE INITIAL EXCHANGE A CONTEST KNOWS FROM THE WORKED CALL ALONE --
         M5b; its caller moved when Q50 was ruled (2026-10-15).

         Asked by LOGEDIT.InitialExchangeEntry when nothing else -- the
         callsigns list, then the session's initial-exchange arm -- gave an
         answer, with the call AS TYPED and its CTY.DAT country. True and
         aExchange when the contest has an answer; the base has none. The
         Russian DX contest, the RU3AX Memorial and RDA answer a Russian
         station's oblast (uCallSignRoutines.RussianStationOblast) -- the
         fallback D7's InitialExchangeEntry ran for exactly those three.

         Until Q50 ZoneCont.GetVEInitialExchange asked it, which no shipped
         contest reached. *)
      function InitialExchangeFromCall(const aCall: string;
                                       const aCountryID: string;
                                       out aExchange: string): boolean; virtual;

      (* THE EXCHANGE THIS CONTEST REMEMBERS FOR A STATION IN THE LOG, as it is
         offered the next time the station is worked -- issue 518. Asked first
         by LOGDUPE.GetInitialExchangeStringFromContestExchange. True: aText is
         the whole answer ('' for nothing worth remembering). The base answers
         False, and the engine joins the fields of ReceivedExchangeFields in
         its own order. Sweepstakes states its text because the engine's
         fields have no precedence and put the check first. No station
         decides it, so it is asked of ContestIdentity. *)
      function RememberedExchange(const aQso: ContestExchange;
                                  out aText: string): boolean; virtual;

      (* DOES WHAT IS TYPED AT THE START OF THIS PREFILL JOIN ITS FIRST WORD?
         -- issue 518. LOGEDIT.InitialExchangeEntry puts a blank ahead of a
         remembered exchange so that a serial typed at the start stands as a
         word of its own; True leaves the blank out. The base answers False.
         Sweepstakes answers True for a prefill that begins with a precedence:
         28 typed before 'A WCF 92' is '28A WCF 92', and as '28 A WCF 92' the
         serial could not be told from the check. *)
      function PrefillJoinsTypedText(const aPrefill: string): boolean; virtual;

      (* MAY THE RECEIVED EXCHANGE BE PREFILLED? -- three questions, because a
         sponsor can forbid one and not another (NY4I, 2026-12-26, for the
         Makrothen: "Log what you copy").

         FromOutside: from anything but this contest's own log -- the call
         history file, INITIAL.EX, TRMASTER.DTA, and whatever the INITIAL
         EXCHANGE SOURCE setting names. FromCountryFile: a country or a zone
         from CTY.DAT, and the contest's own InitialExchangeFromCall, which
         reads it. With FromOutside False only that last one is left (Vermont:
         a DX station's prefix). FromThisLog: from a contact
         already made with the station in this contest.

         ALL ANSWER TRUE HERE, a deliberate default: few sponsors say
         anything. uTestCallHistory names every contest that answers
         otherwise. Asked in LOGEDIT.InitialExchangeEntry, the one place a
         prefill is made, so no setting can turn a source back on. No station
         decides it, so it is asked of ContestIdentity. *)
      function ExchangeMayBePrefilledFromOutside: boolean; virtual;
      function ExchangeMayBePrefilledFromCountryFile: boolean; virtual;
      function ExchangeMayBePrefilledFromThisLog: boolean; virtual;

      (* WHAT THIS CONTEST PREFILLS FROM A CALL HISTORY FILE -- 2026-11-07
         (NY4I, for the ARRL Sweepstakes; uCallHistory has the format).

         The fields of a history row, IN THE ORDER the remembered exchange is
         written, joined with one blank -- so the text must be the shape this
         contest's prefill and its multiplier hint already read for a QSO the
         log remembers (LOGDUPE.GetInitialExchangeStringFromContestExchange).
         Sweepstakes: Exch1 (its precedence), Sect and CK, 'U MDC 89', as the
         log remembers 'A WCF 92' (RememberedExchange). A field the row lacks
         is left out; a row with none of them is not prefilled.

         THE BASE ANSWERS NONE: the contest does not use a call history file,
         and LOGDUPE.LoadCallHistoryFile reads nothing for it whatever USE
         CALL HISTORY FILE says. No station decides it, so it is asked of
         ContestIdentity. *)
      function CallHistoryFields: TCallHistoryFields; virtual;

      (* THE CALL HISTORY FILE THIS CONTEST LOOKS FOR when CALL HISTORY
         FILENAME names none -- a bare name, found as that setting's is
         (uCallHistory.CallHistoryFilePath). Each running states its own
         because the files are per running. It is the site's own name
         (CallHistorySiteName + '.txt': ARRL-SS-CW.txt), which is also the
         file the Help-menu download writes; '' when the contest has no site
         file. The legacy name (CallHistoryLegacyFileName) is the fallback
         LOGDUPE.LoadCallHistoryFile reads when this file is absent. *)
      function CallHistoryFileName: string; virtual;

      (* THE SITE'S FILE STEM on supercheckhistory.com's N1MM library --
         'ARRL-SS-CW' for https://supercheckhistory.com/downloads/N1MM/
         ARRL-SS-CW.txt. '' (the base) means the site has no file for this
         contest and no download is offered. A contest names its stem only when
         it also states CallHistoryFields: a file it cannot read is no use. *)
      function CallHistorySiteName: string; virtual;

      (* THE CONTEST'S OWN DOWNLOAD SOURCE, when it is not supercheckhistory.com
         (#450: the Marconi Club publishes its member list). '' (the base) is
         the site file of CallHistorySiteName; otherwise the whole https URL,
         fetched by the same Help-menu download under the same rules (manual,
         conditional, the old file kept on any failure) and saved under
         CallHistoryFileName. A contest that states one also states
         CallHistorySiteName (the local file's stem) and, when the body is not
         in the call history layout, CallHistorySourceConverter. Every URL is
         listed in build/referenced-urls.txt. *)
      function CallHistorySourceURL: string; virtual;

      (* WHAT TURNS THAT SOURCE INTO A CALL HISTORY FILE -- nil (the base): the
         body is one already. See uCallHistory.TCallHistorySourceConverter. *)
      function CallHistorySourceConverter: TCallHistorySourceConverter; virtual;

      (* IS THIS CONTEST'S MY STATE A PLACE? -- the ADIF export's question
         before it writes MY_STATE (#450). The base answers True: MY STATE is
         the primary subdivision the station is in, and the export judges it
         as such. A contest whose entrant states something else there for the
         contest (the Marconi Club's MCnnn member number) answers False for
         that value, and MY_STATE is left out: the value is already in
         STX_STRING, and TR4W never exports a MY_STATE that is no
         subdivision. POTA answers False for every value: it decides MY_STATE
         itself, from the parks (EmitADIFExchangeFields), and where it leaves
         one out the station's usual state must not be written instead. *)
      function MyStateIsASubdivision(const aMyState: string): boolean; virtual;

      (* THE ADIF MY_SIG / MY_SIG_INFO A LOGGED QSO OF THIS CONTEST CARRIES
         (2026-12-10): True with a short club token in aSig and the club
         member number in aSigInfo when the QSO sent one -- the PCC, Arktika
         Spring and the Marconi Club. The base answers False and writes
         nothing. A PURE FUNCTION OF THE ROW (aFacts), because the export asks
         ContestIdentity, which has no station: my_member_no, else -- a row or
         a database from before MY MEMBER NO -- my_state where the class's own
         MyStateIsASubdivision says it is no place. uADIF asks it only when
         the QSO recorded no park: a park (POTA) always wins MY_SIG. The import
         never reads a MY_SIG_INFO as a park unless MY_SIG is POTA. *)
      function ADIFMySpecialInterest(const aFacts: TQsoMyFacts;
                                     out aSig, aSigInfo: string): boolean; virtual;

      (* THE NAME THIS CONTEST'S FILE HAD BEFORE THE DOWNLOAD (N1MM's library
         name: SSCW.txt), '' for none. Read only when CALL HISTORY FILENAME is
         blank and CallHistoryFileName's file is not there, so an operator's
         existing file keeps working. *)
      function CallHistoryLegacyFileName: string; virtual;

      (* THE ADIF SRX_STRING -- the worked station's side of the exchange, as
         received. M5b, 2026-10-02: the counterpart of FormatADIFSentExchange.

         The base is what PostUnit's tail always wrote: the received RST in
         front of the typed exchange when the session's exchange carries an
         RST (aExchangeCarriesRST, LOGDUPE's ExchangeInformation.RST), the
         typed exchange as it stands when it does not. The Field Days
         override for a DX station, whose full exchange is its class and
         'DX' (NY4I, design 7.10, Q20).

         A CONTEST THAT STATES A RECEIVED YEAR (ReceivedYearKind, issue 298
         stage 3) writes the RST and the year FROM THE RECORD'S FIELD
         (RSTAndReceivedYearText), not the typed text: an Edit QSO change of
         the year reached the field and not ExchString, so the file carried
         the old year, and the base's import reads the year back out of this
         tag. *)
      function FormatADIFReceivedExchange(const aQso: ContestExchange;
                                          aExchangeCarriesRST: boolean): string; virtual;

      (* THE ADIF EXCHANGE BLOCK -- the SRX_STRING, and whatever a contest
         writes beside it, as ADIF text. Asked by PostUnit's tail emitter
         right after STX_STRING, for every QSO. 2026-10-13, when POTA gained
         its class (design Q6).

         THE BASE IS THE SRX_STRING ALONE: FormatADIFReceivedExchange's
         value, in the tag, which is what the tail wrote for every contest it
         did not name. POTA writes its activation (MY_SIG, MY_SIG_INFO and
         MY_POTA_REF, from aMy.MyPark) before it, and a hunter's state or grid
         after it -- the tail's two `ceContest = POTA` tests, moved in the
         order they wrote. A contest that only changes the SRX_STRING
         overrides FormatADIFReceivedExchange instead.

         aExchangeCarriesRST is FormatADIFReceivedExchange's. (It took the
         session's exchange too until M11 S9b; POTA's test of it was always
         true, and no other contest read it.) *)
      function EmitADIFExchangeFields(const aMy: TMyStationExchange;
                                      const aQso: ContestExchange;
                                      aExchangeCarriesRST: boolean): string; virtual;

      (* THE CONTEST FORMATS ITS OWN EXPORT -- M4, 2026-10-01.

         EVERY CONTEST IS ASKED. PostUnit and uADIF ask
         uContestRegistry.ContestIdentity, which answers a classless contest
         with a plain TContestBase, so there is no switch deciding WHETHER a
         contest formats its export: it always does, and FormatsExchange --
         the opt-in that stood here from phase F -- is gone.

         THE COLUMNS ARE THE CLASSES' since M11 S9c: GetCabrilloSentExchange
         and GetCabrilloReceivedExchange, above, name a helper in
         uCabrilloExchange (what an RST-and-serial or a name-and-QTH line
         looks like) and no exchange kind -- as GetADIFSentExchange has since
         S9b. These two are the public, NON-VIRTUAL callers; the sent one
         logs the Error when a contest's column is the marker (Issue #1043),
         because only it knows the contest's name.

         A CONTEST WITH ITS OWN RULE states it in its override, and owns the
         result. One that only adjusts an input (UK/EI's '--' for an absent
         QTH) changes the context and calls the helper itself.

         THE WIDTHS ARE THE CONTRACT. Cabrillo is a column format and these
         strings are what a robot scorer reads, so an override reproduces its
         arm's widths exactly, trailing spaces included. *)
      function FormatCabrilloSentExchange(const aMy: TMyStationExchange;
                                          const aQso: ContestExchange;
                                          const aCtx: TCabrilloQSOContext): string;
      function FormatCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                              const aQso: ContestExchange;
                                              const aCtx: TCabrilloQSOContext): string;

      (* THE ADIF STX_STRING -- our side of the exchange; GetADIFSentExchange
         is what a contest states. The caller has already decided the QSO is
         a good one.

         TryFormatADIFSentExchange IS THE REPORTING FORM (2026-10-14, plan
         F25/F27, NY4I: "we should report an error as the silent error is not
         good"). A getter that raises, or a contest with no layout, is caught
         HERE: an Error naming the contest, the QSO (call, band, mode, time)
         and the exception is logged, aSent is '' and the answer is False,
         with the reason in aFailure for the caller's once-per-export report.
         The caller leaves STX_STRING out of that record -- a field left out
         is honest, a made-up value is not. It is non-virtual on purpose: a
         contest cannot opt out of being reported.

         FormatADIFSentExchange is the same call for a caller that only wants
         the text ('' on a failure, already logged). *)
      function TryFormatADIFSentExchange(const aMy: TMyStationExchange;
                                         const aQso: ContestExchange;
                                         out aSent: string;
                                         out aFailure: string): boolean;
      function FormatADIFSentExchange(const aMy: TMyStationExchange;
                                      const aQso: ContestExchange): string;

      (* THE CONTEST'S OWN ADIF FIELDS FOR THE WORKED STATION -- M4.

         Asked by PostUnit's tail emitter, for a QSO whose QTHString is not
         empty and is not a grid (a grid has already gone to GRIDSQUARE). What
         it returns is ADIF text, written after CNTY and before the zone: the
         Field Days' ARRL_SECT/CLASS/STATE, Sweepstakes' ARRL_SECT, IARU's
         APP_TR4W_HQ, the RSGB IOTA's IOTA, WAG's DOK, the digital contests'
         GRIDSQUARE.

         TAG SPELLINGS ARE ADIF'S, THE MEANING IS THE CONTEST'S: an override
         calls uADIF.EmitADIFField for the tag and decides what goes in it.

         The base writes nothing -- uADIF.EmitADIFRecord has already written
         the generic QTH, which is all most contests have ever exported. *)
      function EmitADIFContestFields(const aQso: ContestExchange): string; virtual;

      (* THE ADIF FIELDS OF THE WORKED STATION'S EXCHANGE -- 2026-10-17, NY4I:
         "We should not just be exporting all possible fields" and "Shouldn't
         the uADIF exporter be calling the contest class to ask for the
         specific fields it wants to include?"

         Two virtuals, because the two blocks sit apart in the record and the
         record's order is part of the golden corpus's bytes: uADIF.EmitADIFRecord
         asks EmitADIFReportFields where the signal report goes (after the
         timestamps) and EmitADIFReceivedFields where the exchange goes (after
         STATE). Each returns ADIF text and is asked of the contest the QSO was
         logged in (the object carrying the station when the caller has one,
         else the identity object) -- never the live contest.

         THE RST PAIR IS EVERY QSO'S (NY4I, 2026-10-17: "Every QSO"):
         EmitADIFReportFields writes RST_SENT and RST_RCVD for every contest,
         as D7 did, whether or not the class's exchange carries a report.

         EmitADIFReceivedFields WRITES EXACTLY WHAT THE CLASS DECLARES in its
         own ReceivedExchangeFields (ExchangeInformationRecord), field by field:
           QTH            QTH
           Precedence     PRECEDENCE
           Check          CHECK
           Name           NAME
           Power          ADIFPowerTag (RX_PWR; APP_TR4W_FOC_NUM for the FOC
                          Marathon, APP_TR4W_RCVD_POWER_CLASS for the ALL JA)
           QSONumber      SRX
           TenTenNum      TEN_TEN
           Age            AGE
         a field the class does not declare is not written, however the
         record happens to be filled (a stray value in the log is not an
         exchange field) -- by this base. Two overrides write the received
         member number (TenTenNum, #486) under their own tag although their
         field list still names the slot it used to ride in: the CWT
         (APP_TR4W_CWOPS_MEMBER, its QTH slot) and the FOC Marathon
         (APP_TR4W_FOC_NUM, its Power slot). An empty or unset value (an empty text, a zero, the
         $FFFF and -1 sentinels) is not written either. Chapter, ClassEI, Kids,
         RandomChars, Zone and ZoneOrSociety have no tag here: the zone is
         PostUnit's CQZ/ITUZ and the class is EmitADIFContestFields', as ever.

         STX -- OUR OWN SENT SERIAL -- IS WRITTEN WHENEVER THE QSO HAS ONE, and
         is in EmitADIFReceivedFields only because its place in the record is
         between SRX and TEN_TEN. It is not a received field and the class's
         received list says nothing about it: the log numbers every QSO, and
         D7 wrote STX for every contest, serial exchange or not (the golden
         corpus's ARRL DX, CQ WW, IARU and Field Day references all carry it
         with an exchange that sends no serial). A contest that wants it
         gated overrides this method.

         A class with a rule of its own overrides either one and says so in the
         override; one that only changes the tag a field goes to (the FOC
         Marathon, the ALL JA) states ADIFPowerTag. *)
      function EmitADIFReportFields(const aQso: ContestExchange): string; virtual;
      function EmitADIFReceivedFields(const aQso: ContestExchange): string; virtual;

      (* WHERE THE QTH SLOT GOES IN THE ADIF (NY4I, 2026-12-17: ADIF's QTH is a
         city, and the CWT's slot holds a member number, a state or a DX
         prefix). Asked by EmitADIFReceivedFields only for a contest that
         declares QTH and holds one. The base writes it as the ADIF QTH tag,
         which is right for every contest whose QTH IS a place; a contest whose
         slot holds something else overrides this and writes the right tag, or
         nothing. *)
      function ADIFReceivedQTHFields(const aQso: ContestExchange): string; virtual;

      (* THE EDI (REG1TEST) FILE, one for each band -- issue 166. The base
         writes the short header and the line TR4W has always written; a
         contest whose sponsor publishes an EDI format overrides them.
         aValid is False only where EDIListsInvalidContacts is True: a
         deleted contact, or an X-QSO, listed to keep the serials in
         sequence. *)
      function EDIFileName(const aCall, aBandText: string): string; virtual;
      function EDIHeader(aFacts: TEDIHeaderFacts;
                         const aMy: TMyStationExchange): string; virtual;
      function EDIQSORecord(const aQso: ContestExchange;
                            aValid: boolean): string; virtual;
      function EDIListsInvalidContacts: boolean; virtual;

      (* THE CONTEST INTERPRETS AN IMPORTED ADIF RECORD -- M5a, 2026-10-01.

         The other half of EmitADIFContestFields: export turns the QSO into
         tags, this turns the tags back into the QSO. Asked by
         uADIF.InterpretADIFRecord after the WHOLE record is read, the standard
         tags are already in aExch, the operator and the received RST have
         already been taken care of for every contest, and aTemps holds the raw
         text of every tag whose meaning is the contest's.

         WHAT AN OVERRIDE WRITES is the received exchange: ExchString,
         QTHString, DomesticQTH, the class, the zone, the age -- whatever its
         contest keeps. aExch.ceContest is this contest, because that is how
         it was chosen.

         THE BASE IS THE CLASSLESS FALLBACK, which is the arm
         MainUnit.ApplyContestSpecificADIFTail ended in until M5a: a grid
         exchange takes the grid, a contest with domestic multipliers takes
         the QTH tag (else the non-number words of SRX_STRING less its RST,
         ImportDomesticQTHWords -- issue 329), anything else
         keeps SRX_STRING as the exchange. It keys on the SESSION's exchange
         and multiplier kind (aSession), for the reason TCabrilloQSOContext
         records: the session's answer is the engine's, and varies per
         station. An override states its contest's own rule and does not call
         inherited unless it wants this fallback for the cases it does not
         handle. *)
      procedure ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                const aSession: TADIFImportSession;
                                var aExch: ContestExchange); virtual;

      (* THE CONTEST DESCRIBES THE SESSION IT WANTS -- M7a, 2026-10-02
         (docs/CONTEST_OWNERSHIP_DESIGN.md section 4.2).

         ASKED BY FCONTEST.FoundContest, once per set-up, after the head has
         applied the contest's traits and the operator's statements
         (ApplyContestTraits) and decided whether the station is in a QSO
         party's host state. The contest fills aSession with what it wants
         its session to start from -- the CW messages and memories, the
         settings, the domestic countries, and the engine choices it makes
         PER STATION -- and FCONTEST's ApplySessionDefaults writes them. The
         contest writes no global, and reads only aStation: the identity
         object this is asked of (uContestRegistry.ContestIdentity) carries
         no station of its own.

         A CHOICE THAT DEPENDS ON THE STATION IS STATED BOTH WAYS HERE. The
         traits say what a contest IS, the same for everyone; whether an
         Arizona station is in Arizona changes its exchange, and a single
         trait value could not say so (inventory D8). The class states the
         in-state and the out-of-state branch explicitly, on
         aStation.InHostState.

         THE BASE STATES NOTHING, which is exactly what FoundContest did for
         a contest with no arm. A CLASSLESS contest is asked too (its
         identity is a plain TContestBase) and its arm still runs after, in
         FoundContest's `case`, until it gains a class. Each override was its
         contest's FoundContest arm, moved line for line at M7a. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); virtual;

      (* THE DIGITAL MESSAGE DEFAULTS (issue 464, NY4I 2026-12-13): what an
         RTTY or other keyboard-mode operator sends on Enter and F-keys,
         stated apart from DescribeSession because the two have different
         lifecycles. The session is applied when the contest is set up; the
         Digital bank is emptied and restored from the log AFTER that
         (uLogStore.RestoreDigitalMessageBank), so a Digital memory stated in
         DescribeSession would be wiped. FCONTEST.ApplyContestDigitalMessages
         applies THIS one, from that restore (the memories) and from set-up
         (the exchange messages), and never over a key the operator edited.
         Mode is Digital in every memory stated here. THE BASE STATES
         NOTHING: such a contest's Digital bank stays the CW copy it was and
         its Enter paths send the CW messages (uOtherMessages). *)
      procedure DescribeDigitalMessages(const aStation: TStationContext;
                                        aSession: TSessionDefaults); virtual;

      (* SENDS IN MY STATE'S PLACE ONLY WHAT WAS ENTERED FOR THIS CONTEST: with
         nothing entered, nothing -- so the writers and the function keys send
         the serial, the zone or no district. For a contest where only SOME
         entrants send a QTH there, which New Contest asks of them under "I am
         in ..." (D7's "domestic QTH or QSO number" exchanges): D7 sent MY
         STATE when it had one, and this program's station settings give every
         station one. NOT for a contest whose entrants send their everyday
         state (ARRL 10, the ARRL RTTY Roundup). Call it from
         DescribeSession. *)
      procedure SendOnlyAStateStatedForThisContest(const aStation: TStationContext;
                                                   aSession: TSessionDefaults);

      (* SET-UP'S DEFAULT CW EXCHANGE MESSAGES -- M11 S9e part 1. FoundContest
         asks it of the ACTIVE contest (its Station is the entrant's) after
         the contest's DescribeSession has been applied. Not virtual: a
         contest states its set in WriteDefaultExchangeMessages. *)
      procedure SetUpDefaultExchangeMessages(aMessages: TExchangeMessageWriters);

      (* THE SIGNAL REPORT IN THOSE DEFAULT MESSAGES, and in the ones a
         session asks for (UseRSTQSONumberExchangeMemories). THE BASE ANSWERS
         CW_DEFAULT_REPORT. AN RTTY CONTEST ANSWERS RTTY_DEFAULT_REPORT, on its
         own class (NY4I, 2026-11-26: "In an RTTY contest, you should always
         send 599, not 5NN" -- in Baudot "5NN" costs a figures shift and a
         letters shift that "599" does not).

         STATED, NOT WORKED OUT FROM UsesMode: most classes state no modes, so
         the base's "every mode" would answer for them.

         RTTY has no function-key memories of its own; it sends the CW ones as
         written. So a contest with both CW and RTTY has one report for both. *)
      function DefaultSignalReport: string; virtual;

      (* THE CQ EXCHANGE A CONTEST OFFERS WHEN THE OPERATOR HAS NONE -- M7a.

         LogCfg.tSetupExchangeNumbers asks it once the whole configuration is
         read, and puts the answer into CQ EXCHANGE (and what follows from
         it) only where that message is still EMPTY -- so this is a default
         in the strict sense, and anything the operator or DescribeSession
         set wins. It is asked then rather than at DescribeSession because
         the station's lines may follow the CONTEST line, and the text is
         built from them.

         THE BASE OFFERS NOTHING (''), which is what LogCfg gave every
         contest it did not name. Each override was its contest's share of
         LogCfg's `case`, moved at M7a. *)
      function CQExchangeDefault(const aStation: TStationContext): string; virtual;
      (* TSentExchange.StateOrDX's text, for a message with the state alone. *)
      function StateOrDXOf(const aStation: TStationContext): string;

      (* THE REPEAT S&P EXCHANGE A CONTEST OFFERS WHEN THE OPERATOR HAS NONE --
         M7b, 2026-10-02. CQExchangeDefault's sibling, asked by the same
         routine at the same moment and used the same way: LogCfg puts it into
         REPEAT S&P EXCHANGE only where that message is still empty.

         THE BASE OFFERS NOTHING (''), which is what LogCfg gave every contest
         but the four EU Sprints -- the arm that added this. *)
      function RepeatSPExchangeDefault(const aStation: TStationContext): string; virtual;

      (* ------------------------------------------------------------------
         M9a (2026-10-02): THE DISPLAY AND THE REPORTS ASK THE CONTEST.

         Each answer below stood in the unit that renders it, as a test of
         the contest's name. The contest answers with DATA; the dialog, the
         window or the writer renders it, and the contest touches no form,
         canvas or global. Asked of ContestIdentity -- none needs a station
         but CabrilloHeaderLinesBeforeTag, which is handed one.

         EVERY BASE ANSWER IS WHAT THE RENDERING UNIT DID FOR A CONTEST IT DID
         NOT NAME, so a contest that states nothing renders exactly as before.
         ------------------------------------------------------------------ *)

      (* THE NEW CONTEST DIALOG'S PROMPTS FOR THIS CONTEST -- uNewContest's two
         `case SelectedContest of`, one arm per contest, moved line for line.

         THE BASE ASKS A US STATE QSO PARTY'S STATION FOR ITS COUNTY OR STATE,
         in the words that name the party's area (QSOPartyArea since M10 S6,
         so the 7QP's '7th area' too), and asks nothing of any other contest -- the
         head uNewContest ran before its `case`, keyed then on the row's P and
         now on the IsUSQSOParty trait. IN7QPNE's composite class does not
         override it, so it keeps this head. An override calls inherited when its
         contest kept that head (Minnesota) and does not when it did
         not (British Columbia, which the dialog named out of it). *)
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); virtual;

      (* THE SHAPE OF THE RECEIVED EXCHANGE, AS WORDS -- issue 460 (NY4I's
         option B, 2026-12-13). The Digital window highlights the run of
         received words that is this contest's exchange, and a click takes
         the run into the exchange field; uExchangeShape matches the words
         against what this fills, with no side effect (a dry run of
         ProcessExchange beeped, logged and accepted "5NN GA").

         THE BASE DECLARES NOTHING, so a contest that states no shape never
         highlights. An override adds its words in order, from the SAME
         constants its own parse uses (the Field Days pass the class letters
         their ValidateClass passes). Data only: it reads no global and asks
         no table -- the matcher takes the domestic-table test as a callback.
         Asked of ActiveContest (a later shape may depend on Station). The
         caller owns aShape; it arrives empty. *)
      procedure DescribeReceivedExchangeShape(aShape: TExchangeShape); virtual;

      (* DOES THIS CONTEST REFUSE THIS VALUE FOR ONE OF ITS NEW CONTEST ROWS?
         -- Q104 (NY4I, 2026-10-16). '' accepts it; any other answer is the
         message the dialog shows, and OK stays disabled while it stands.
         aValue is the row's text as typed, trimmed. IN7QPNE is the first: a
         station inside one of its four parties is sent to that party.

         THE BASE ACCEPTS EVERY VALUE, and that is not a rule default: it is
         exactly what the dialog did for every contest before Q104 -- it
         checked only that a row was filled -- and it decides no score. Asked
         of ContestIdentity, like the prompts: a value, no station. *)
      function NewContestValueRefusal(aField: TNewContestField;
                                      const aValue: string): string; virtual;

      (* MAY aValue BE THIS STATION FACT IN THIS CONTEST? '' when it may, else
         the reason in the operator's words. For a rule narrower than the
         station's own (uStationFieldCheck), asked where the contest is known:
         Edit QSO and the bulk correction. The base adds no rule. The ALL JA
         takes only its four power class letters. *)
      function StationFactProblem(aFact: TStationFact;
                                  const aValue: string): string; virtual;

      (* DOES THE STATION'S OWN QTH DEPEND ON BEING IN THE HOST AREA? --
         issue 217. True, with the answer in aArea, makes the New Contest
         dialog offer "I am in <Area>" and, ticked, a drop-down of the
         area's places in place of free entry; see TNewContestHostArea.

         THE BASE ANSWERS FOR EVERY US QSO PARTY (IsUSQSOParty), the
         contests whose set-up runs the in-state test -- the same set the
         base's DescribeNewContestPrompts asks "county if in, else state,
         province or DX". A party whose outside rule is NOT that sentence
         states False until its rule is settled: British Columbia (state or
         province, no DX), Ontario and Quebec (empty for DX) and IN7QPNE
         (which refuses an in-area station). Asked of ContestIdentity: no
         station. *)
      function DescribeNewContestHostArea(out aArea: TNewContestHostArea): boolean; virtual;

      (* WHERE IS THE "I AM IN <REGION>" BOX, IN CTY TERMS? -- issue 167.
         True, with the answer in aHome, makes the New Contest dialog check
         MY CALL against the box at OK and ask once when they disagree; see
         TNewContestHome.

         THE BASE ANSWERS FALSE: no check. That is not a rule default -- it
         is what the dialog always did -- and a box whose region DXCC cannot
         decide (an HQ station, a club member, a city) must keep saying so.
         A contest that offers no box states nothing here. *)
      function DescribeNewContestHome(out aHome: TNewContestHome): boolean; virtual;

      (* THE CABRILLO CONTEST: NAME, given the session's contest title and
         name. The base is CabrilloName; General QSO, a log rather than a
         contest, names the title the operator gave it, else the session's
         name (PostUnit's GENERALQSO test, 4.78.3). *)
      function CabrilloContestName(const aContestTitle: string;
                                   const aSessionName: string): string; virtual;

      (* CABRILLO HEADER LINES THIS CONTEST WRITES BEFORE A SUMMARY TAG --
         aTagName without its leading '_' (LOCATION, CLUB, ...), aTagValue the
         text the operator gave it. Each line ends in CRLF; the base writes
         none. Winter Field Day writes ARRL-SECTION and X-EXCHANGE before
         LOCATION. aStation is the station the header is for. *)
      function CabrilloHeaderLinesBeforeTag(const aTagName: string;
                                            const aTagValue: string;
                                            const aStation: TStationContext): string; virtual;

      (* THE CABRILLO MODE COLUMN for one QSO. The base is
         uCabrilloFormat.FormatCabrilloMode without the phone override -- RY or
         DG for digital, else the mode's own spelling (FM is `FM` -- Winter
         Field Day's PH override was deleted at Q54); Delaware writes FM as
         PH and every digital mode as RY. The one-QSO line HamScore uploads
         (uCabrillo) asks this too, so the file and HamScore cannot differ. *)
      function CabrilloModeString(aMode: ModeType;
                                  aExtMode: ExtendedModeType): string; virtual;

      (* THE CANONICAL EXCHANGES A SCORE-REPORTING CLIENT SENDS -- the HamScore
         RTC upload, the UDP contact broadcast and the log's exchange_sent
         column (uExchangeBuilder). TR4W's parser accepts the fields of an
         exchange in any order; a scoreboard wants one spelling of each QSO.

         RECEIVED: the base is the exchange as typed. A contest that knows
         its own fields rebuilds them in its sponsor's order (uCanonicalExchange
         holds the shared pieces); the caller collapses the whitespace.
         A contest that states a received year gets the RST and the year from
         the record's field (RSTAndReceivedYearText, issue 298 stage 3).
         SENT: SentExchange, below. *)
      function CanonicalReceivedExchange(const aQso: ContestExchange): string; virtual;
      (* THE EXCHANGE WE SEND FOR ONE QSO, as DescribeSentExchange states it.
         The caller frees it. *)
      function SentExchange(const aMyCall: string; const aMy: TMyStationExchange;
                            const aQso: ContestExchange): TSentExchange;

      (* THE EXCHANGE THE OPERATOR IS ABOUT TO SEND, AS ONE LINE FOR THE MAIN
         WINDOW -- issue 355 (NY4I, 2026-11-21: "That would have to come from
         the contest class"). DISPLAY ONLY: nothing exported, scored or stored
         reads it, so the corpus and the matrix cannot move.

         aQso is a PROBE the caller builds for the next contact: NumberSent the
         next serial (LOGEDIT.NextSerialToSend), RSTSent the report the
         program will send on the active mode, Band and Mode the active ones.
         aMy is the session's station half (PostUnit.CurrentMyStationExchange,
         what every exporter hands in); aMyCall is MY CALL as it stands now
         (Station.MyCall is a copy taken when the contest opened).

         The parts are SentExchange's, so the window and the log are one
         statement; on CW the report shows as it is sent, 5NN (NY4I,
         2026-12-22). Sweepstakes overrides to write its number as '#123'. *)
      function SentExchangeDisplayText(const aMyCall: string;
                                       const aMy: TMyStationExchange;
                                       const aQso: ContestExchange): string; virtual;

      (* THE type= LABEL OF ONE MULTIPLIER KIND IN THE SCORE-POSTING XML
         (LOGSUBS2's dynamic results), or '' to post no element for it.
         aAllModes says the row is the all-modes one. The base labels every
         kind on every row -- state, country, zone, prefix; WRTC's score
         computer wants HQ and country on the all-modes row only. *)
      function ScorePostingMultiplierType(aKind: RemainingMultiplierType;
                                          aAllModes: boolean): string; virtual;

      (* What the totals window shows differently -- see TTotalsDisplay. *)
      property TotalsDisplay: TTotalsDisplay read GetTotalsDisplay;

      (* How the summary sheet counts -- see TSummarySheetLayout. *)
      property SummarySheet: TSummarySheetLayout read GetSummarySheet;

      (* WHAT THE 3830SCORES REPORT SHOWS -- its multiplier columns; the rows
         are the bands the contest credits (UsesBand). A DISPLAY LAYOUT, NOT A
         RULE: it scores and credits nothing, so the base answers what the
         report showed for every contest before a contest could say (one
         'Mults' column adding every kind), as SummarySheet and TotalsDisplay
         do (M9a). A contest whose 3830 form breaks its multipliers out states
         its columns -- the CQ WW runnings first (design 8.2x). Asked of the
         contest with its station (ActiveContest), so a layout MAY depend on the
         entrant, as ARRL DX's form would. *)
      property Summary3830: T3830SummaryLayout read Get3830Summary;

      (* DOES THE CABRILLO HEADER NEED A LOCATION? The writer refuses to start
         the file without one (TC_LOCATIONFIELDEMPTY) -- ARRL 10 and Winter
         Field Day. The base does not. *)
      property RequiresCabrilloLocation: boolean read GetRequiresCabrilloLocation;

      (* DOES THE HOUR-BY-HOUR REPORT CARRY A RUNNING SCORE COLUMN?
         (PostUnit.PrintHourTotals.) The base does; the Russian cups and
         championships, whose score is not points times multipliers per hour,
         do not. *)
      property ReportsRunningScore: boolean read GetReportsRunningScore;

      (* THE OPERATING AIDS THIS CONTEST ALLOWS -- see TOperatingAid. The base
         allows every one. *)
      property PermittedOperatingAids: TOperatingAids read GetPermittedOperatingAids;

      (* DOES THIS CONTEST EXCHANGE QTCs? The QTC functions menu is offered
         only then -- the two WAE runnings. The base does not. *)
      property OffersQTCs: boolean read GetOffersQTCs;

      (* MUST ONE OF THE TWO QTC STATIONS BE IN EUROPE, AND THE OTHER NOT
         (issue 388)? The WAE CW and SSB runnings say yes; its RTTY running,
         which has no class yet, has a rule of its own. The base, which offers
         no QTCs, does not. *)
      property QTCsOnlyWithEurope: boolean read GetQTCsOnlyWithEurope;

      (* DOES THIS CONTEST OFFER THE PARK TOOLS? -- Download POTA Parks and
         Repeat POTA Parks (2nd Op) on the menus. MainUnit hides both rows
         otherwise; it tested `Contest <> POTA` until POTA gained its class
         (2026-10-13). The base does not. *)
      property OffersParkTools: boolean read GetOffersParkTools;

      (* MAY THE WORKED STATION'S STATE BE TYPED IN EDIT QSO? -- the State/Prov
         box (NY4I, 2026-12-26). It writes ContestExchange.DomesticQTH and the
         domestic multiplier key with it, so only a contest where the state is
         no multiplier may say yes; anywhere else the box is gray and shows
         what the ADIF STATE says. POTA alone says yes. The base says no on
         purpose, and Test_OnlyPOTAEditsTheWorkedState pins every contest. *)
      property EditsWorkedState: boolean read GetEditsWorkedState;

      (* "HERE IS THE CONTACT AS WE RECEIVED IT. WHAT ELSE DOES IT TELL YOU
         ABOUT THE OTHER STATION?" (NY4I, 2026-12-26: the class was first asked
         for a state, "too specific, as state just happens to be in this
         contest"). The class names what it is certain of on aContact and
         writes nothing itself; the base knows nothing. Callers use
         CompleteReceivedContact and RecompleteReceivedContact, which hold the
         rules: what was received always stands. POTA answers from the parks. *)
      procedure DescribeWorkedStation(aContact: TWorkedStationFacts); virtual;

      (* IS THIS CONTEST'S LOG SUBMITTED THROUGH THE ARRL'S PORTAL? -- the
         sponsor's own log submission site, which Tools > Submit ARRL Log
         opens (contest-log-submission.arrl.org). MainUnit greys the row
         otherwise; it was enabled for every contest, the CWT included
         (NY4I, 2026-11-11). True for the ARRL-sponsored contests only:
         ARRL DX and Sweepstakes on their family bases, and ARRL 160, 10 m,
         Digi, the three VHF runnings, the RTTY Roundup and Field Day. The
         base does not. *)
      property SubmitsLogToARRL: boolean read GetSubmitsLogToARRL;

      (* THE CATEGORY-OVERLAY VALUES THIS CONTEST'S SPONSOR NAMES -- the
         Cabrillo summary offers them after the standard overlay list
         (uCbrSum.OverlayValuesFor; a value already on it is offered once),
         and only for this contest: the window asks the session's contest
         each time it opens (NY4I, issue 122, 2026-11-18: "if the rules list
         POTA as an overlay, we have to honor it for this contest"). DATA,
         IN THE SPONSOR'S SPELLING; the class never touches the window. The
         Louisiana QSO Party is the first (rule 5.4: WIRES, TB-WIRES, POTA).
         The base names none, which is the list every contest offered before.
         Asked of ContestIdentity: no station. *)
      property CabrilloOverlayCategories: TArray<string> read GetCabrilloOverlayCategories;

      (* THE CATEGORY-STATION VALUES THE SPONSOR ACCEPTS, when it names its
         own set (NY4I, 2026-11-20, the Florida QSO Party's Cabrillo
         specification: "CATEGORY-STATION: FIXED MOBILE EXPEDITION SCHOOL").
         UNLIKE THE OVERLAY, a stated list REPLACES the standard one: the
         sponsor's set is the whole set (uCbrSum.StationValuesWith composes
         it, blank last). The base names none: the standard Cabrillo list.
         The value chosen is the contest-scoped Settings.Contest.
         CategoryStation. DATA, in the sponsor's spelling; asked of
         ContestIdentity, no station. *)
      property CabrilloStationCategories: TArray<string> read GetCabrilloStationCategories;

      (* THE LOG GRID'S HEADING OVER THE ZONE COLUMN -- what the operator
         reads, asked by uLogGrid for that one column (2026-11-11). The base
         answers ColumnsArray's text, 'Zn' -- and 'Year' for a contest that
         states a received year (ReceivedYearKind <> rykNone; issue 298 stage
         3), so such a contest states nothing here: the European HF
         Championship and KVP stopped overriding it. Edit QSO's year box is
         labelled with it too. ColumnsArray's text itself never changes: it is
         also the COLUMN WIDTH token uCFG matches. *)
      property ZoneColumnHeading: string read GetZoneColumnHeading;

      (* THE LOG GRID'S HEADING OVER THE PREFIX MULTIPLIER COLUMN -- 'Px'
         unless the contest keeps another multiplier in that slot. As with the
         zone heading, ColumnsArray's text itself never changes. *)
      property PrefixColumnHeading: string read GetPrefixColumnHeading;

      (* THE LOG GRID'S HEADING OVER THE QTH COLUMN -- 'QTH' unless the
         contest keeps something else there: POTA's is the park worked. As with
         the two above, ColumnsArray's text itself never changes. *)
      property QTHColumnHeading: string read GetQTHColumnHeading;

      (* IS THE QTH COLUMN A LIST, AND HOW MANY OF ITS ITEMS SHARE A LINE?
         0 is "not a list": one line, cut with an ellipsis, which is every
         contest but POTA (uTestContestDisplay pins which contests answer
         otherwise). Above 0 the text is a comma-separated list: the column is
         sized to no more than this many items, and the rest go on further
         lines of a taller row (NY4I, 2026-12-21: a 4-fer widened the column
         "so much as to make the display a bit farcical"). *)
      property QTHColumnItemsPerLine: integer read GetQTHColumnItemsPerLine;

      (* THE LOG GRID COLUMNS THIS CONTEST SHOWS, AT ITS STATION -- STATED BY
         EVERY CONTEST (NY4I, 2026-12-15: "there are no defaults in the log
         grid except callsign and whatever the domestic multiplier is. That
         should be explicitly stated or we get default cases";
         docs/LOG_COLUMNS_DESIGN.md).

         THE BASE HAS NO ANSWER: it raises uContestNotStated.EContestNotStated
         naming the class. A contest that states nothing fails
         uTestLogColumnsStated's registry walk; it never inherits a set.

         THE SET IS EVERYTHING THE CONTEST SHOWS, the fixed columns included.
         The convention is LOG_COLUMNS_ALWAYS_SHOWN (VC) plus the contest's
         own: `Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColName, logColQTH];`.
         The constant names the twelve every contest shows today (band, date,
         time, sent serial, CALLSIGN, points, mults, computer id, S&P, dupe,
         frequency, operator) once, instead of a copy of twelve names in
         every contest; a contest that unions it has still stated them.
         MainUnit writes
         only the columns outside that constant, so every statement must hold
         all of it -- pinned. The one exception is Pts: a contest with no QSO
         points (HasQSOPoints False, POTA) still unions the constant, and
         ContestLogColumns takes Pts out; MainUnit writes it both ways.

         logColQTC IS NEVER IN IT: the QTC column follows the operator's QTC
         ENABLE, a preference and not a contest fact, and SetColumnsWidth
         applies it itself. Pinned.

         A STATION-DEPENDENT SET decides from this object's Station with the
         SAME private predicate the contest's other answers use (for example
         its HasDXMultiplier's), so the column and the rule cannot disagree.
         Ask an object ActiveContest handed out, never ContestIdentity, which
         has no station. The exact sets every contest states at every roster
         station are pinned by test/unit/fixtures/log-columns-stated.txt. *)
      function LogColumns: TLogColumnSet; virtual;

      (* THE RECEIVED VALUES EDIT QSO GIVES A BOX IN ITS CONTEST SPECIFIC
         GROUP -- STATED BY EVERY CONTEST, [] included (issue 486, NY4I's
         reading (a), 2026-12-20). A box appears only for the contest that
         names it; a contest that names none shows no group at all.

         THE BASE HAS NO ANSWER: it raises uContestNotStated.EContestNotStated
         naming the class (the LogColumns pattern). A contest that states
         nothing fails uTestContestSpecificStated's registry walk, and what
         every contest states is pinned by
         test/unit/fixtures/contest-specific-stated.txt. An identity fact:
         Edit QSO asks the QSO's OWN contest (ceContest), through
         ContestShowsSpecificValue. *)
      function ContestSpecificValues: TContestSpecificValues; virtual;

      (* DOES THE ZONE SLOT OF THE SENT EXCHANGE HOLD A STATION ZONE? --
         2026-11-12. True unless the contest sends a licence year there (it
         states a ReceivedYearKind): then the slot holds the year from MY
         LICENSE YEAR, which CTY.DAT cannot give and a captured zone must
         never replace -- the European HF Championship's and KVP's export sent
         the QSO's ITU zone instead of the year until then. NOT derived from
         ZoneMultiplierZones: zmzNotCQOrITU is also every contest with no zone
         multiplier, and CQ 160, WRTC, EU DX and others send a real zone under
         it. Asked through SentZoneKindOfQSO. MY ZONE is a station zone in
         EVERY contest now: the year is its own setting since issue 298. *)
      property MyZoneIsAStationZone: boolean read GetMyZoneIsAStationZone;

      (* WHAT KIND OF YEAR THIS CONTEST RECEIVES -- issue 298, stage 2
         (2026-11-12); see TReceivedYearKind. The base answers rykNone. A
         contest whose exchange carries a year states its kind here, and the
         rest follows from it: its parser's digits and range (it passes this
         to TExchangeParsers.ParseRSTLicenceYear), the ADIF import (the base's
         ApplyADIFImport reads the year out of SRX_STRING for any stated
         kind), Edit QSO (ApplyEditedReceivedYear), and the log migration's
         "this log's zone column holds years" (uContestRegistry.
         ContestKeepsYearInZoneSlot). The European HF Championship and KVP
         answer rykTwoDigitYear. It is also the SENT side's answer: the year
         such a contest sends is MY LICENSE YEAR read through this kind
         (SentLicenseYearText), and MyZoneIsAStationZone is False for exactly
         these contests. *)
      property ReceivedYearKind: TReceivedYearKind read GetReceivedYearKind;

      (* IS THIS CONTEST STILL RUN? -- M9b. An inactive contest stays in the
         factory so an old log still opens and scores (NY4I, 2026-10-01), and
         the New Contest drop-down lists it after every active one, marked
         (NY4I, 2026-10-02: "inactive contests go at the bottom of the drop
         down"). The base is active; a class says otherwise only on NY4I's
         word -- SA Sprint and Locust today. *)
      property IsActive: boolean read GetIsActive;

      (* DOES CALL ENTRY SHOW THIS CONTEST'S STATUS? -- M9b. Typing or
         answering a call shows whether it is a new multiplier, which bands it
         is needed on, the station's information and the possible calls.
         General QSO is a log, not a contest, and shows none of them; the base
         shows them all. (MainUnit, LOGEDIT, LOGSUBS2, LOGWIND render it.) *)
      property ShowsContestStatus: boolean read GetShowsContestStatus;

      (* DOES THIS CONTEST HAVE QSO POINTS? (NY4I, 2026-12-22, of POTA: "POTA
         does not have points so we need a contest class option to not show
         points.") False hides the log grid's Pts column: ContestLogColumns
         takes logColPoints out of what LogColumns states, so no contest has
         to restate LOG_COLUMNS_ALWAYS_SHOWN to drop it.

         THE BASE ANSWERS TRUE, DELIBERATELY, for every contest that leaves it
         alone -- every contest but POTA scores points. That default is pinned
         by an exhaustive registry walk naming the one contest that answers
         False (uTestPOTALogColumns.Test_OnlyPOTAHasNoQSOPoints); a contest
         that joins it joins that list.

         A DISPLAY STATEMENT TODAY: it changes no score. CalculateQSOPoints
         still runs, and the totals, Cabrillo, ADIF and score reports are not
         asked it yet. *)
      property HasQSOPoints: boolean read GetHasQSOPoints;

      (* HOW MANY DATES A LOG OF THIS CONTEST MAY SPAN BEFORE THE SUMMARY
         WARNS (TC_TOOMANYCONTESTDATES) -- M9b. 0 means it never warns. The
         base is ten; General QSO, a log kept for as long as the station
         operates, is 0. (PostUnit.CheckForNewContestDate renders it.) *)
      property MaximumContestDates: integer read GetMaximumContestDates;

      (* THE SHORTEST GAP BETWEEN QSOs THAT COUNTS AS A BREAK, IN MINUTES --
         Q60, NY4I 2026-10-15. A gap of at most this many minutes is operating
         time; a longer one is off time. The base is 30, the default DXLog.net
         uses for every contest that states no MIN_OFF_TIME; the CQ WW family
         says 60 (CQWW.txt: MIN_OFF_TIME=60). IARU HF states none, so it is 30.
         (PostUnit.CalculateTotals renders it: the summary sheet's OPERATING
         TIME and the per-band times the CT1BOH window shows.)

         It was read from the CONTEST NAME (`Pos('CQ-WW',
         Settings.Contest.Name)`), so a stated CONTEST NAME changed it; and
         MainUnit kept a second copy, 60 for CQ WW AND IARU HF, in a variable
         nothing has read since D7 (the reader was inside a comment). *)
      property MinimumOffTimeMinutes: integer read GetMinimumOffTimeMinutes;

      (* DOES BAND UP/DOWN STEP ONTO 30, 17 AND 12 M? -- M9b. No contest is
         held there, so the base skips them; General QSO steps through them.
         Settings.Bands.WarcEnabled still has the last word either way.
         (LOGSTUFF's band stepping renders it.) *)
      property BandStepIncludesWARC: boolean read GetBandStepIncludesWARC;

      (* DOES THE EXCHANGE'S POWER FIELD HOLD AN FOC MEMBER NUMBER? -- M9b.
         The FOC Marathon's exchange is RST and member number, carried in the
         power field, so the log shows it under FOC# rather than PWR. The base
         does not. (MainUnit's log columns render it.) *)
      property PowerFieldIsFOCNumber: boolean read GetPowerFieldIsFOCNumber;

      (* THE WARNING CALL ENTRY SHOWS FOR THE RADIO'S FREQUENCY, IN kHz, AND
         THE MAIN WINDOW'S MODE, or '' for none -- M9b; the mode since
         2026-12-16, because a sponsor's no-contest segment can differ by mode
         (WAG 2026). A sponsor that confines its contest to part of a band
         says where; WAG's manager asked for the warning (n4af). The base has
         none. MainUnit asks it as a call is typed and shows the answer as a
         notice; the words are the contest's, read when asked so a loaded
         translation reaches the screen. *)
      function CallEntryFrequencyWarning(aFreqKHz: integer;
                                         aMode: ModeType): string; virtual;

      (* WHAT THE OPERATOR SHOULD BE TOLD WHEN THE CONTEST IS OPENED, or ''
         for nothing -- issue 270 (NY4I, 2026-11-19: a stale operator-supplied
         file must not be silent; "inform the user we found a file but it
         appears to be for last year's contest"). Asked ONCE, by
         uProgramMain.ShowContestOpenNotice as the log opens, of the active
         contest (it holds the station); the answer is shown in a message
         box and logged. aCurrentYear is the calendar year
         now, from the engine: a class reads no clock, and this answer is
         display only -- no rule is decided by it. THE BASE SAYS NOTHING. *)
      function ContestOpenNotice(aCurrentYear: integer): string; virtual;

      (* WHAT AN ENTRANT OUTSIDE THE HOST AREA IS TOLD when a typed QTH is a
         place the contest knows but may not be worked from there -- 2026-12-16
         (the Virginia QSO Party: "work Virginia counties and cities only").
         Asked by the engine's parser refusal (LOGSTUFF.RefuseDomesticQTH,
         reason dqrHostAreaOnly, of the active contest) and by the party
         base's own host-area refusal (TContestStateQSOPartyBase.
         OutOfStateRefusalText), so the two say the same thing. '' -- THE
         BASE, and every contest but Virginia -- keeps the shared words: the
         engine's 'Improper domestic QTH!! (NC: work VA stations only)' and
         the party base's SExchangeOutOfStateWorksHostOnly. The rule is not
         changed by an answer, only its words. Pinned over the registry by
         uTestContestVirginiaQP. *)
      function HostAreaRefusalText: string; virtual;

      (* Hands the contest the station it is operating as.

         PUSHED IN, NOT READ. An earlier version had the base reach into LOGWIND
         for MyCountry, which put the display layer in the dependency graph of
         every contest class -- and, worse, of anything that wanted to ASK a
         contest something. uCabrilloExchange is
         dependency-light on purpose and has unit tests that would then have
         needed the program's globals booted.

         So the direction is inverted: uContestFactory reads the globals and
         hands the result down. A contest class now depends on VC, SysUtils,
         the string constants and -- for the tCategoryPower TYPE only, never
         the Settings object -- uSettingsModel, which means a test can
         construct one and ask it to score a QSO without starting TR4W.

         SET BEFORE EVERY SCORE rather than once at construction: MyCountry is
         recomputed whenever MY CALL changes -- from the config, from the log's
         stored settings, from the operator editing it mid-contest -- and a
         contest holding the startup value would score the rest of the log
         against a station that has moved. *)
      (* HOW MANY QTHs MAY ONE ON-AIR EXCHANGE CLAIM?

         THE NAME IS QTH AND NOT COUNTY, BECAUSE THE BASE IS ASKED ABOUT EVERY
         CONTEST. It was ValidateCountyCount, which made CQ WW and the ARRL
         Digital contest answer a question about counties; the thing LOGSTUFF
         actually has in hand at the call site is a count of QTH tokens, and
         that is a question any contest can be asked.

         THE BASE ALWAYS SAYS YES, AND THAT IS BEHAVIOUR-PRESERVING BY
         CONSTRUCTION. TR4W has never counted QTHs for any contest:
         LOGSTUFF.ApplyFirstQTHAndQueueRest queues every valid one the operator
         typed and no site anywhere bounds them. So "no opinion" is not a
         permissive placeholder -- it is an exact statement of what the program
         does, and a contest acquiring a class cannot change it by accident.

         THAT WAS A REAL DEFECT AND THIS IS THE FIX. While the rule lived here,
         the inherited answer read ContestsArray's CountyLineAllowed boolean,
         which is absent from most rows -- so the moment a contest got a class
         of any kind, a two-QTH exchange started being REFUSED for it. Arktika
         Spring hit exactly that.

         VIRTUAL, so a contest that does have a limit can state one.
         TContestStateQSOPartyBase and, since issue 85, the 7QP (four) are
         the overriders; both say it through CountyLineCountAllowed. The
         IN7QPNE composite asks the party a county line belongs to.

         IT TAKES AN INTEGER AND NEVER A LIST, and that is the design rule
         rather than a convenience: a contest that was handed the QTHs would be
         one step from being handed the prior QSOs so it could count them
         itself, and at that point the order in which callers invoke factory
         methods starts changing what a log scores. LOGSTUFF already has the
         count -- it just tokenised the exchange -- so it passes the number and
         asks. *)
      function ValidateQTHCount(aCount: integer;
                                out aErrorMessage: string): boolean; virtual;

      procedure SetStation(const aStation: TStationContext);

      (* HAS THIS OBJECT BEEN GIVEN AN ENTRANT? -- Q119 (2026-10-23).

         False for the registry's station-less identity objects
         (ContestIdentity), True once SetStation has run (ActiveContest, a
         test's object). A rule that depends on WHO IS ENTERING cannot be
         judged without one, so the X-QSO predicate asks the host-area rule
         only of an object that has one -- see QSOIsOffContest. *)
      property HasStation: boolean read FHasStation;

      (* THE FINAL SCORE -- STAGE 3, M6 (2026-10-02; design 5 and 7.7).

         ONE FUNCTION, AND EVERY READER OF THE SCORE ASKS IT: LogEdit.TotalScore
         is its only caller, and the score display, the summary sheet, the
         Cabrillo CLAIMED-SCORE, the XML score report and both score-posting
         clients read TotalScore.

            final score = CombineScore(totals) + BonusPoints(totals, view)

         NOT VIRTUAL, for ScoreQSO's reason: a bonus is added once, after the
         sponsor's formula, and no contest can fold one into the other or apply
         it per QSO. A contest's formula is CombineWithMultipliers; its bonuses
         are BonusStations and BonusPoints. *)
      function FinalScore(const aTotals: TScoreTotals;
                          aView: TLoggedQSOView): longint; overload;
      (* The same with WholeLogMultiplierCount already made: it walks the log,
         and a caller that also shows it need not count twice. *)
      function FinalScore(const aTotals: TScoreTotals;
                          aView: TLoggedQSOView;
                          aWholeLogMultipliers: integer): longint; overload;

      (* THE SCORE THE CABRILLO FILE CLAIMS -- issue 86. FinalScore for every
         contest but one that is several contests at once: IN7QPNE's entrant
         inside one of its parties claims that party's score, the number its
         own sponsor checks. The on-screen score stays FinalScore. Read by
         the Cabrillo CLAIMED-SCORE line and the summary sheet's Claimed
         Score, through LogEdit.ClaimedScore. *)
      function ClaimedScore(const aTotals: TScoreTotals;
                            aView: TLoggedQSOView): longint; virtual;

      (* THE PARTS OF THE SCORE, ONE PER CONTEST SCORED AT ONCE -- issue 86.
         Adds nothing for a contest scored as one (the default). IN7QPNE adds
         one part per party: its QSOs, points, multipliers and score, as that
         party's own class scores them. The score display shows them as its
         hint. Same totals and view as FinalScore. *)
      procedure DescribeScoreParts(const aTotals: TScoreTotals;
                                   aView: TLoggedQSOView;
                                   aParts: TScoreParts); virtual;

      (* THE SPONSOR'S FORMULA, AS A TEMPLATE -- not virtual.

         A SESSION THAT COUNTS NO MULTIPLIER SCORES ITS POINTS. That was the
         first test of LogEdit.TotalScore, ahead of every contest's own rule,
         and it names no contest -- it is the session's answer -- so it is
         stated here, once, and no override can skip it -- the points as the
         contest's CombineWithoutMultipliers states them (the base: the
         points unchanged; the Stew Perry: times its power factor).
         Otherwise the contest's CombineWithMultipliers.

         THE SECOND TEST IS FISTS's OWN SINCE M11 S7 (2026-10-14): "a session
         whose exchange is the FISTS one scores its points" (a D7 note: "Ugly
         fix for FISTS because mults don't work ... too long an exchange")
         named one contest through its exchange shape, and is
         TContestFISTS.CombineWithMultipliers now (plan F12). *)
      function CombineScore(const aTotals: TScoreTotals): longint;

      (* THE BONUSES, ADDED ONCE AFTER THE FORMULA -- never per QSO.

         THE BASE PAYS THE DECLARED BONUS STATIONS over the view (see
         TBonusStation) and nothing else; a contest with none declared adds 0
         and never reads the view. A contest with a rule of its own (North
         Carolina's sweep, Idaho's dormant county) overrides, and adds
         inherited so a declared station is still paid.

         THE VIEW IS READ-ONLY AND IS THE WHOLE LOG, so a bonus is the same
         however the log was reached -- live, reloaded, rescored, edited or
         merged -- which is why it is not decided as each QSO is logged
         (design 7.7). *)
      function BonusPoints(const aTotals: TScoreTotals;
                           aView: TLoggedQSOView): longint; virtual;

      (* ~~TalliesLiveQSO~~ stood here -- "does this live QSO add to the
         session's running tally?", Missouri's peak-hour count, kept only in
         live entry (LOGSUBS2.LogContact) and so lost on every reopen and
         /EXPORT. A defect preserved on purpose at M6 and asked as design
         Q32. NY4I ruled the bonus real and from the log (2026-10-15: "The
         wall clock logged into the log record determines this."), so it is
         Missouri's BonusPoints over the view and the seam is DELETED
         (2026-10-17). No bonus is counted as QSOs are logged any more. *)

      (* The contest's bonus stations -- see TBonusStation. *)
      property BonusStations: TBonusStationList read GetBonusStations;

      (* DOES A SPOT FOR aSpotCall, ON aBand AND aMode, STILL HAVE A BONUS TO
         GIVE? (special calls, 2026-12-20.) False for a call that is no
         declared bonus station (BonusCallMatches, the contest's own matching,
         so a county suffix is honoured), else True when the station's scope
         would pay for one more contact there.

         ONE ANSWER, THE SCORER'S OWN: the question is asked as "would the
         count BonusPoints pays rise if this contact were in the log", by
         counting the view with and without one probe contact on that band and
         mode. Every scope (once, once per mode, once per band and mode, each
         contact), CreditsBonusMode and CountsTowardBonus therefore apply with
         no second copy of the rules -- a rule changed in the scorer changes
         this too. The probe is a plain contact (not a dupe, no flags), so a
         contest whose CountsTowardBonus reads other fields of the contact
         answers for that contact as it would have been scored.

         A contest with no declared bonus station never touches the view. The
         view walk is the scorer's; the caller caches the answer
         (uSpecialCallStatus) and asks again when the log changes. *)
      function BonusStationStillGives(aView: TLoggedQSOView;
                                      const aSpotCall: string;
                                      aBand: BandType;
                                      aMode: ModeType): boolean;

      (* THE WHOLE LOG'S MULTIPLIERS, ADDED TO THE SHEET'S COUNTS -- the one
         statement of where they go, for the score (FinalScore) and for every
         place that shows or posts the counts (uScoreTotals.ReportedMultTotals):
         the scored band's cell and the all-bands cell, in Both and in the slot
         of WholeLogMultiplierMode.

         WholeLogMultiplierCount reads the log; AddWholeLogMultipliers does not,
         so a posting thread may call it with a count the main thread made. *)
      function WholeLogMultiplierCount(const aTotals: TScoreTotals;
                                       aView: TLoggedQSOView): integer;
      procedure AddWholeLogMultipliers(var aMults: TScoreMultTotals;
                                       aScoredBand: BandType;
                                       aCount: integer);
   protected
      (* MULTIPLIERS ONLY THE WHOLE LOG CAN COUNT, so the multiplier sheet
         cannot hold them: a mobile's county with enough contacts sent from it
         (issue 133), Vermont's FT8 grids divided by three (issue 268).
         FinalScore adds them to the domestic multipliers before the formula.
         The class counts only what the sheet did not already count. Base 0. *)
      function WholeLogMultipliers(const aTotals: TScoreTotals;
                                   aView: TLoggedQSOView): integer; virtual;

      (* THE MODE THOSE MULTIPLIERS BELONG TO, for a contest that counts
         multipliers by mode: Vermont's grids come from digital contacts. Both
         -- the base -- for a contest that counts them without regard to mode,
         as Missouri and Tennessee do. *)
      function WholeLogMultiplierMode: ModeType; virtual;

      (* THE CONTEST'S OWN PER-QSO RULE -- step 4 of ScoreQSO, and only that.

         Sets aQso.QSOPoints, and the fields the rule it replaced wrote (see
         ScoreQSO); never dupe state, which is decided elsewhere.

         PROTECTED SINCE M3. It is asked only through ScoreQSO, so it is
         never asked about a QSO on a band the contest does not use, nor about
         one an operator's QSO POINTS ... override has already scored, and it
         always receives QSOPoints = 0. A contest states its bands once, in
         UsesBand, and never repeats that rule here. An override in a
         descendant is declared protected too: a public redeclaration would
         reopen the bypass.

         The base scores nothing. That is deliberate rather than a placeholder:
         the legacy NoQSOPointMethod (the point method, deleted as a concept
         at M10 S4) meant exactly this, so a contest that does not score is
         not a special case. *)
      procedure CalculateQSOPoints(var aQso: ContestExchange); virtual;

      (* THE SPONSOR'S FORMULA WHEN THE SESSION COUNTS MULTIPLIERS -- step 2
         of CombineScore, and only that (M6).

         THE BASE IS LogEdit.TotalScore'S GENERAL CASE, unchanged: the points
         times the sum of every multiplier kind -- on the one band a
         single-band entry scores, else on all bands. A contest whose sponsor
         combines them otherwise overrides: Winter Field Day, WAE's weighted
         multipliers, the Russian cups' points-plus-N-per-multiplier, the Ural
         Cup. Protected, as CalculateQSOPoints is. *)
      function CombineWithMultipliers(const aTotals: TScoreTotals): longint; virtual;

      (* THE SCORE OF A SESSION THAT COUNTS NO MULTIPLIER -- CombineScore's
         first branch. The base is the points (ContestPoints), as it always
         was. A sponsor that scales a multiplier-free total overrides it: the
         Stew Perry's power factor on the final score (2026-12-14). Protected,
         as CombineWithMultipliers is. *)
      function CombineWithoutMultipliers(const aTotals: TScoreTotals): longint; virtual;

      (* MECHANISM FOR THE FORMULAS, not rules: the QSO points plus the QTC
         points, and the general case's multiplier sum. *)
      function ContestPoints(const aTotals: TScoreTotals): longint;
      function SummedMultipliers(const aTotals: TScoreTotals): longint;

      (* MECHANISM: THE GENERAL CASE'S SUM WITH ONE KIND CAPPED -- for a
         sponsor that limits one KIND of multiplier and not the total (#88
         round 3, 2026-10-26: the 7QP's "other DXCC entities (maximum of
         10)" and the Salmon Run's "Up to 10 DXCC entities"). aKind counts at
         most aMaximum on the scored band; every other kind adds as
         SummedMultipliers adds it. California caps the SUM, so it does not
         use this. *)
      function SummedMultipliersWithKindCapped(const aTotals: TScoreTotals;
                                               aKind: RemainingMultiplierType;
                                               aMaximum: longint): longint;

      (* WHICH LOGGED CONTACTS A BONUS STATION'S CONTACT MAY BE.

         The base takes every QSO in the view, dupes included -- exactly the
         QSOs the log's loader handed Missouri's bonus check. A contest whose
         sponsor wants valid contacts only says so (the Salmon Run). *)
      function CountsTowardBonus(const aQso: ContestExchange): boolean; virtual;

      (* MECHANISM: IS aQso A CONTACT THIS CONTEST CREDITS? Not a dupe, and not
         an X-QSO (QSOIsXQSO: the operator's flag, or off the bands, the modes
         or -- for an object with a station -- the host area). What a bonus
         rule that pays "valid contacts" only asks from its CountsTowardBonus
         (British Columbia's VA7ODX, Wisconsin's W9FK; #88, 2026-10-26). *)
      function IsCreditedContact(const aQso: ContestExchange): boolean;

      (* WHICH MODES A bsOncePerMode OR bsOncePerBandAndMode BONUS IS PAID
         IN -- aMode is CW, Digital or Phone (FM is phone). The base pays
         every mode. *)
      function CreditsBonusMode(aMode: ModeType): boolean; virtual;

      (* Default exact call matching. State parties may remove a verified
         county suffix using their own session's county table. *)
      function BonusCallMatches(const aLoggedCall, aBonusCall: string): boolean; virtual;

      (* One view scan for every declared payment scope. bsOnce preserves
         its early exit and optional mode filter for existing callers. *)
      function CountBonusStationContacts(aView: TLoggedQSOView;
         const aCall: string; aScope: TBonusStationScope;
         aAnyMode: boolean; aMode: ModeType): integer;

      (* MECHANISM: was aCall worked in the view, in aMode (CW, Digital or
         Phone) or in any mode when aAnyMode, by a contact CountsTowardBonus
         accepts? Matching is owned by BonusCallMatches. *)
      function BonusStationWorked(aView: TLoggedQSOView;
                                  const aCall: string;
                                  aAnyMode: boolean;
                                  aMode: ModeType): boolean;

      (* MECHANISM: on how many distinct (band, mode) pairs was aCall worked
         in the view, by a contact CountsTowardBonus accepts, in a mode
         (CW, Digital or Phone; FM is phone) CreditsBonusMode pays? *)
      function BonusStationBandModesWorked(aView: TLoggedQSOView;
                                           const aCall: string): integer;

      (* THE PARSE, WHICH IS MECHANISM AND NOT A RULE.

         A Field-Day-shaped class is a transmitter COUNT followed by one
         CATEGORY letter -- "2A", "1O", "10F". Splitting digits from letters and
         checking there is exactly one of the latter is the same work whoever
         asks; WHICH letters are legal, and what to say when they are not, is
         the contest's.

         So the loop lives here once and the rule arrives as two parameters.
         Duplicating this into every contest with a class would be duplicating
         the part that CANNOT differ, which is the opposite of the split that
         makes the two Field Days independent. *)
      function ValidateCountAndLetterClass(const aClass: string;
                                           const aValidLetters: string;
                                           const aBadClassMessage: string;
                                           out aErrorMessage: string): boolean;

      (* Mechanism for ValidateDXQTH: 'DX' and empty always pass, plus whatever
         else the contest allows. *)
      function ValidateDXQTHAllowing(const aQTH: string;
                                     const aAlsoAllowed: string;
                                     out aResolved: string;
                                     out aErrorMessage: string): boolean;

      (* THE GRID SQUARE IS REQUIRED -- Q115 (NY4I, 2026-10-18: "The contest
         class should be stating what is required. Some contests could allow
         just rst but most require more data.").

         MECHANISM, called by a class's own ParseReceivedExchange after
         `inherited`, with what the format's parse answered. A parse that
         accepted with no grid is refused with SExchangeGridRequired; a
         refusal already made passes through untouched, its message with it.

         "No grid" is an empty DomesticQTH: the RST-and/or-grid parse clears
         it first and writes the grid there, so a grid in it is this parse's
         and never a stale one -- which QTHString, cleared only by live entry,
         cannot promise. A contest whose format keeps its grid elsewhere does
         not call this. The base states no requirement. *)
      function RequireReceivedGrid(aAccepted: boolean;
                                   const aExch: ContestExchange;
                                   var aErrorMessage: string): boolean;
   end;

   TContestClass = class of TContestBase;

(* A TContestIdList from literals -- what an override of
   GetFormerADIFContestIds returns: `Result := ContestIdList(['MST']);`.

   ONE COPY OF THE CONSTRUCTION, so no override writes SetLength on its own
   unassigned result -- which FPC rightly warns about, once per class. *)
function ContestIdList(const aIds: array of string): TContestIdList;

(* DOES A QSO ON aBand EARN CREDIT -- points or multipliers -- IN aContest?

   aContest is the active contest's object, or nil for a contest that has no
   class yet; nil answers True, which is today's behaviour for every classless
   contest. This is the ONE place that rule is written, and the two seams that
   decide credit (see TContestBase.UsesBand) both call it, so the points and
   the multipliers cannot disagree about which QSOs count. *)
function ContestCreditsBand(aContest: TContestBase; aBand: BandType): boolean;

(* DOES A QSO IN aMode (aExtMode) EARN CREDIT IN aContest? -- Q98 S1, see
   TContestBase.UsesMode. nil answers True, as ContestCreditsBand. The ONE
   way the mode rule is asked. *)
function ContestCreditsMode(aContest: TContestBase; aMode: ModeType;
                            aExtMode: ExtendedModeType): boolean;

(* THE SAME QUESTION FROM A READER THAT KNOWS ONLY A ModeType KEY -- the dupe
   sheet and the need-multiplier hint (Q98 S1). Both and NoMode are keys, not
   modes, and are credited; any other mode is asked with eNoMode ("some
   submode of it"). *)
function ContestCreditsModeKey(aContest: TContestBase; aMode: ModeType): boolean;

(* IS aQso A QSO aContest DOES NOT CREDIT AT ALL -- off its bands or off its
   modes, or a worked station its entrant may not credit? -- Q98 S1 (design
   8.2v) and Q119. A QSO record (rkQSO) with a band and a mode that
   ContestCreditsBand or ContestCreditsMode refuses, or whose worked station
   CreditsWorkedStation refuses (a QSO party's host-area rule, Q107: an
   out-of-area entrant's QSO with a station outside the host area). A record
   with NoBand or NoMode is NOT off-contest: it is malformed, and already
   counts nowhere. A deleted record is judged the same way -- whether it
   counts is QSOCountsTowardTotals's question.

   SINCE LOG SCHEMA 10 ITS ANSWER FOR A LOGGED QSO IS STORED (ceOffContest,
   qso.is_off_contest) by uContestRegistry.StampOffContest, the one place
   that asks it of a record; readers read the stored answer.

   THE HOST-AREA TERM NEEDS THE ENTRANT, so it is asked only of an object
   that HasStation: the session's (ActiveContest, or
   uContestRegistry.LoggedQSOContest for a logged record). A
   station-less identity object answers the band and mode terms alone, as
   before Q119 -- it cannot know whether the entrant is in the host area. *)
function QSOIsOffContest(aContest: TContestBase; const aQso: ContestExchange): boolean;

(* IS aQso AN X-QSO? -- THE JUDGE (Q98 S1, design 8.2v; Q51).

   The operator's statement (ceXQSO, stored -- Edit QSO's checkbox, or a file
   that said CLAIMEDQSO 0) OR the contest's band/mode/host-area rule
   (QSOIsOffContest, worked out NOW).

   SINCE LOG SCHEMA 10 (NY4I, 2026-11-19) THE RULE'S ANSWER IS STORED, on the
   record as ceOffContest (qso.is_off_contest), by
   uContestRegistry.StampOffContest where a QSO is logged, rescored, imported
   or edited. So this is asked only where a QSO is being JUDGED -- scoring
   (ScoreQSO, CountsAsMultiplier, LOGDUPE's multiplier kinds), live entry --
   and every READER of a logged QSO asks uContestRegistry.StoredQSOIsXQSO,
   which works nothing out. Lint-XQSOReads fails a read of ceXQSO or
   ceOffContest outside their owners, and a call of this, QSOIsOffContest or
   the stamp outside the units that set the stored value.

   THE HOST-AREA RULE IS IN IT SINCE Q119 (ruled 2026-10-22, built
   2026-10-23): a QSO Q107 refuses is logged, scores 0, earns no multiplier,
   is not worked for the dupe sheet and exports as X-QSO: / CLAIMEDQSO 0. *)
function QSOIsXQSO(aContest: TContestBase; const aQso: ContestExchange): boolean;

(* THE BANDS OF A NEED-MULTIPLIER MASK THE CONTEST CREDITS -- M8, design 7.4:
   "off-band should not impact need multiplier".

   aBandMask is the hint's shape (LOGEDIT's GetMultArray): bit Ord(b) set
   means a multiplier is still needed on band b. Every real band the contest
   does not use (ContestCreditsBand) is cleared. The AllBands bit is KEPT --
   it is the any-band key of a contest whose multipliers are not counted per
   band, not a band, so whether to show it is the caller's band question
   (the band the operator is on). nil credits every band, so the mask comes
   back unchanged for a classless contest and for every contest that states
   no bands. *)
function CreditedBands(aContest: TContestBase; aBandMask: Cardinal): Cardinal;

(* A NEED STRIP'S MASK WHERE SOMETHING IS NOT COUNTED PER BAND. Such a mask
   carries its answer in the AllBands key alone, and the strips draw only
   real bands: needed means needed on every band the contest credits, else
   on none. The "QSO needs" and "Mult needs" strips both ask here. *)
function SpreadAllBandsNeed(aContest: TContestBase; aBandMask: Cardinal): Cardinal;

(* ONE 3830SCORES COLUMN -- its heading and the kinds it adds together; what
   a contest's Get3830Summary builds its answer from. *)
function Make3830Column(const aTitle: string;
                        aKinds: TRemainingMultiplierKinds): T3830MultiplierColumn;

(* DOES aQso EARN A MULTIPLIER OF aKind IN aContest AT ALL? -- see
   TContestBase.CountsAsMultiplier. nil answers True: a classless contest's
   multipliers are the sheet's alone, as they always were. The one way the
   sheet asks, as ContestCreditsBand is for the band. *)
function ContestCountsMultiplier(aContest: TContestBase; const aQso: ContestExchange;
                                 aKind: RemainingMultiplierType): boolean;

(* MAY aContest'S ENTRANT CREDIT aQso'S WORKED STATION? -- see
   TContestBase.CreditsWorkedStation (Q107). nil answers True: a classless
   contest has no host area. The one way the sheet asks, as
   ContestCreditsBand is for the band. *)
function ContestCreditsWorkedStation(aContest: TContestBase;
                                     const aQso: ContestExchange): boolean;

(* DOES aContest REFUSE THIS RECORD? -- see TContestBase.LoggedQSORefusal.
   nil (a classless contest) refuses nothing. *)
function ContestLoggedQSORefusal(aContest: TContestBase;
                                 const aQso: ContestExchange): string;

(* THE HOST-AREA RULE -- THE ONE PREDICATE, Q107 (NY4I, 2026-10-16) and
   design 7.10 (2026-10-02): "In QSO parties, out of state stations usually
   only log the state county" -- "true for qso parties in general" (Q29).

   An entrant inside the host area works everyone (True). An entrant outside
   it credits a QSO only when the worked station's received QTH, aWorkedQTH
   (the record's QTHString, as typed or imported), is known to the session's
   domestic table -- which, outside the host area, is the host's county file
   and nothing else. A nil table knows nothing.

   CALLED FROM BOTH SIDES with the same arguments' sources: a contest's
   ParseReceivedExchange refusal hands it aSession.IsDomesticQTH, its
   CreditsWorkedStation hands it Station.IsDomesticQTH -- the same engine
   function (LOGDUPE.DomesticTableKnowsQTH) -- so a QSO refused when typed is
   exactly a QSO that scores 0 when logged another way. *)
function HostAreaRuleCredits(aEntrantInHostArea: boolean;
                             const aWorkedQTH: string;
                             aIsHostQTH: TDomesticQTHTest): boolean;

(* MAY ONE ON-AIR EXCHANGE NAME aCount COUNTIES, WHEN THE RULES ALLOW AT MOST
   aMaxCounties? -- THE ONE STATEMENT OF A COUNTY-LINE MAXIMUM (issue 85,
   2026-11-22). Lifted from TContestStateQSOPartyBase.ValidateQTHCount when the
   7QP, which sits on TContestBase, became its second user.

   One QTH always passes: zero means "no county LINE", not "no county" -- every
   domestic exchange names one. More than one passes up to aMaxCounties, so a
   maximum of High(integer) (the party base's CountyLineCountiesUnlimited)
   accepts any number. A refusal says TC_TOOMANYCOUNTIES with the maximum. *)
function CountyLineCountAllowed(aCount: integer;
                                aMaxCounties: integer;
                                out aErrorMessage: string): boolean;

(* IS THIS DOMESTIC MULTIPLIER A PARTY'S "DX"? -- THE ONE TEST, Q84 (NY4I,
   2026-10-15: "ignore case") and Q49 (2026-10-16).

   A QSO party whose rule is "a DX station is not a multiplier" -- Indiana,
   New York, British Columbia -- asks this of the QSO's domestic multiplier
   (DomMultQTH, the value the session's .dom mapped the QTH to). The files
   spell it as they please: Indiana's says `DX = DX`, IN7QPNE's `dx = dx`,
   British Columbia's `dx=DX`. The RULE ignores case, not the files, so all
   three match 'DX', 'dx' and 'Dx' alike. Until Q84 each tested its own
   spelling with `<>`: BC tested 'dx' against a file that maps to 'DX', so its
   rule never fired (Q49), and Indiana's 'DX' missed IN7QPNE's 'dx'. *)
function DomesticMultiplierIsDX(const aMultiplier: string): boolean;

(* IS THIS DOMESTIC MULTIPLIER THE HOST STATE ITSELF? -- #88 round 3
   (2026-10-26). Several parties' sponsors leave their own state out of an
   in-state entrant's multipliers ("49 American states (excluding
   Michigan)", "the other 49 U.S. states", "do not count Tennessee as a
   state"), and Delaware's in-state file maps its three counties to De, so a
   DE-to-DE QSO's multiplier is De ("only count for QSO point credit"). The
   class asks this of the QSO's DomMultQTH in its own CountsAsMultiplier,
   for an in-state entrant only -- the shared S50.DOM is never edited for
   it. Case and surrounding blanks are ignored, as in DomesticMultiplierIsDX:
   S48.DOM spells the multiplier 'Mi', the class states 'MI'. An empty host
   state matches nothing. *)
function DomesticMultiplierIsHostState(const aMultiplier: string;
                                       const aHostState: string): boolean;

(* A RECEIVED WORD REFUSED BY A CONTEST'S WORD RULE (NY4I's received-exchange
   rulings, 2026-12-16): aMessage goes in aErrorMessage and aWord is marked
   through the session's MarkRefusedWord when it has one. The one statement
   of the refusal a class's ParseReceivedExchange makes before its format's
   parse -- the class answers False itself. *)
procedure RefuseReceivedWord(const aSession: TReceivedExchangeSession;
                             const aWord: string;
                             const aMessage: string;
                             out aErrorMessage: string);

type
   (* A SET OF SUBMODES -- what a contest's DigitalSubmodeAllowed list is. *)
   TExtendedModeSet = set of ExtendedModeType;

const
   (* THE TWO DEFAULT SIGNAL REPORTS -- see TContestBase.DefaultSignalReport. *)
   CW_DEFAULT_REPORT   = '5NN';
   RTTY_DEFAULT_REPORT = '599';

   (* THE DEFAULT EXCHANGE MESSAGE: what the contest states
      (uMessageText.MESSAGE_TOKEN_EXCHANGE, issue 577). *)
   EXCHANGE_MESSAGE = ' {EXCHANGE}';

   (* RTTY, normal or reversed: one mode to every sponsor that names RTTY. *)
   RTTY_SUBMODES: TExtendedModeSet = [eRTTY, eRTTY_R];

   (* A DIGITAL QSO WITH NO SUBMODE RECORDED IS RTTY -- NY4I, 2026-12-16: a
      Digital QSO with no extended mode was historically RTTY (and an ADIF
      import resolves MODE RTTY to eRTTY anyway), so DigitalSubmodeIsRTTY
      credits eNoMode. Its own line because it is a separate ruling from
      RTTY_SUBMODES, not a submode. ContestCreditsModeKey (the dupe sheet,
      the totals, the need-multiplier hint) also asks UsesMode with eNoMode,
      so an RTTY contest relies on it there. *)
   RTTY_UNRECORDED_SUBMODE: TExtendedModeSet = [eNoMode];

   (* THE FT MODES -- FT8, FT4 and FT2: the call-and-grid modes that cannot
      carry a QSO party's exchange. NY4I, issues 88 and 122 (2026-11-19):
      "functionally specifically NOT FT8, FT4 or FT2". *)
   FT_SUBMODES: TExtendedModeSet = [eFT8, eFT4, eFT2];

   (* THE WSJT-X STRUCTURED-MESSAGE MODES -- the FT modes and JT65, FST4 and
      FST4W: "similar modes" to a sponsor who refuses the FT modes (Missouri,
      issue 260) and the sponsor of "WSJT modes do not support the 7QP
      exchange, so are not allowed" (the 7th Call Area QSO Party). *)
   WSJT_SUBMODES: TExtendedModeSet = [eFT8, eFT4, eFT2, eJT65, eFST4, eFST4W];

   (* EVERY SUBMODE -- so an allow-list that is "everything but these" is
      written EVERY_SUBMODE - [...] and still goes through
      DigitalSubmodeAllowed. Such a list, unlike a named one, credits a
      submode appended to ExtendedModeType later: that is what the sponsor's
      "everything that can carry the exchange" means. *)
   EVERY_SUBMODE: TExtendedModeSet = [Low(ExtendedModeType)..High(ExtendedModeType)];

   (* THE FM SUBMODES -- the ones MainUnit.GetModeFromExtendedMode files under
      FM (FM, narrow FM, wide FM and the FM-channel digital voices D-STAR and
      C4FM). A QSO in one may arrive as ModeType FM (live entry) OR as Phone
      with this submode (ADIF import reads MODE FM that way), so a contest
      that refuses FM refuses both -- ModeIsCWOrSSB. *)
   FM_SUBMODES: TExtendedModeSet = [eFM, eFM_N, eWFM, eDStar, eC4FM];

(* IS THIS A CW OR AN SSB QSO? -- for a sponsor whose modes are "CW and SSB"
   (NY4I, 2026-11-20: Ohio, the 7QP and Florida -- "Just CW and SSB", "FM is
   not valid in FQP--just SSB and CW"). CW, or Phone in any submode but the
   FM ones; FM itself, Digital and the rest are not. Phone with eNoMode is
   "some submode" (the UsesMode contract) and is credited. A contest's
   UsesMode calls it -- for its whole answer, or for its CW/phone part. *)
function ModeIsCWOrSSB(aMode: ModeType; aExtMode: ExtendedModeType): boolean;

(* IS THIS DIGITAL SUBMODE ONE THE CONTEST ALLOWS? -- issue 122 (NY4I,
   2026-11-19: "Rather than a list of excluded modes, the contest class should
   indicate the allowed modes. Then if the modes is not valid for that
   contest, it is an X-QSO ... It seems this could be generalized.").

   A contest's UsesMode calls this for its Digital arm with the submodes its
   sponsor allows; everything else is refused, so a submode added to
   ExtendedModeType later (JTTY was) is NOT credited until a contest names
   it. eNoMode and eData are ALWAYS allowed: they mean "some submode" (the
   UsesMode contract), so an old or untyped record is never proven off-mode.

   AND SO ARE eData_R AND eData_FM: radio data modes (DATA-R from CAT,
   rmDATARev; DATA-FM from ADIF) whose real submode was never recorded --
   uADIF.IsGenericDataMode's three. A live RTTY QSO on a radio in DATA-R
   arrives as eData_R, and refusing it would make an X-QSO of a QSO the
   operator made in an allowed mode.

   AN ALLOW-LIST MAY BE "EVERYTHING BUT THESE" (NY4I, issues 88 and 122,
   2026-11-19: a QSO party disallows only the modes that cannot convey its
   exchange -- "functionally specifically NOT FT8, FT4 or FT2"): it is
   written EVERY_SUBMODE - FT_SUBMODES (Louisiana, New York, Illinois,
   Nebraska, Wisconsin) or with more modes taken out (Missouri). A named
   list (Iowa's) credits nothing it does not name. *)
function DigitalSubmodeAllowed(aExtMode: ExtendedModeType;
                               const aAllowed: TExtendedModeSet): boolean;

(* IS THIS DIGITAL SUBMODE CREDITED AS RTTY? -- the ONE answer every RTTY
   contest's UsesMode and the RY Cabrillo column ask (NY4I, 2026-12-16: "RTTY
   will NEVER be FM", and "eData is for items like FT8, etc. We use the
   extended mode of RTTY for RTTY."). RTTY_SUBMODES (eRTTY, eRTTY_R) plus
   RTTY_UNRECORDED_SUBMODE (eNoMode: historically RTTY, NY4I 2026-12-16).

   NOT DigitalSubmodeAllowed(aExtMode, RTTY_SUBMODES): that helper always
   passes the generic data modes eData, eData_R and eData_FM, which suits a
   contest that takes any digital mode but credited an FT8 (eData) or a
   packet (eData_FM) QSO as RTTY. A live RTTY QSO made with the radio in
   DATA-R (eData_R) is therefore NOT credited as RTTY here: the operator's
   submode must say RTTY. The caller tests aMode = Digital itself. *)
function DigitalSubmodeIsRTTY(aExtMode: ExtendedModeType): boolean;

(* THE CABRILLO MODE COLUMN OF A CONTEST WHOSE SPONSOR SAYS EVERY RTTY QSO IS
   'RY' -- the ARRL RTTY Roundup (rule 2.4, "In the Cabrillo formatted log,
   contacts must be coded as RY (RTTY)") and the BARTG RTTY and Sprint ("use
   Cabrillo mode code RY in your log"), and the URC DX RTTY (the sponsor's
   sample QSO lines). RY for a Digital QSO whose submode the contest credits
   as RTTY -- DigitalSubmodeIsRTTY, the same test such a class's UsesMode
   asks. Every other QSO is the base's column (FormatCabrilloMode, no phone
   override), so an FT8, PSK31 or generic data (eData, eData_R, eData_FM)
   QSO -- an X-QSO in such a contest -- still writes DG, and CW and phone are
   unchanged. The shared formatter alone writes DG for eRTTY_R.
   A class calls it from its own CabrilloModeString. *)
function CabrilloModeCreditedRTTYAsRY(aMode: ModeType;
                                      aExtMode: ExtendedModeType): string;

(* THE NOTICE aContest GIVES WHEN IT IS OPENED -- see
   TContestBase.ContestOpenNotice (issue 270). nil (no contest) says
   nothing. *)
function ContestOpenNoticeOf(aContest: TContestBase; aCurrentYear: integer): string;

(* THE CONTEST'S OWN WORDS FOR A HOST-AREA REFUSAL -- see
   TContestBase.HostAreaRefusalText. nil (no contest) says '' -- the shared
   words. *)
function ContestHostAreaRefusalText(aContest: TContestBase): string;

(* THE CATEGORY-MODE aContest OFFERS FIRST -- see
   TContestBase.DefaultCategoryMode. nil (no contest) is cmUNSET; a contest
   that states nothing RAISES, as the method does -- this never swallows it. *)
function ContestDefaultCategoryMode(aContest: TContestBase): tCategoryMode;

(* THE RECEIVED EXCHANGE'S SHAPE aContest DECLARES -- see
   TContestBase.DescribeReceivedExchangeShape (issue 460). aShape is cleared
   first; nil (no contest) leaves it empty, which matches nothing. *)
procedure ContestDescribeReceivedExchangeShape(aContest: TContestBase;
                                               aShape: TExchangeShape);

(* THE PREFIX MULTIPLIER KEY aQso EARNS IN aContest -- see
   TContestBase.PrefixMultiplierKey. nil answers False, leaving the prefix as
   it was: the classless DUMMYCONTEST runs NoPrefixMults. *)
function ContestPrefixMultiplierKey(aContest: TContestBase; const aQso: ContestExchange;
                                   out aKey: PrefixMultiplierString): boolean;

(* DOES aContest HAVE A PREFIX MULTIPLIER AT ITS STATION? -- see
   TContestBase.HasPrefixMultiplier. nil answers False: the classless
   DUMMYCONTEST ran NoPrefixMults. LOGEDIT.DoingPrefixMults asks it of the
   active contest. *)
function ContestHasPrefixMultiplier(aContest: TContestBase): boolean;

(* THE KEY THE PREFIX SHEET COUNTS FOR aQso IN aContest -- see
   TContestBase.PrefixSheetKey. nil answers the record's Prefix, as the
   sheet read it before. *)
function ContestPrefixSheetKey(aContest: TContestBase;
                               const aQso: ContestExchange): PrefixMultiplierString;

(* THE SECOND DOMESTIC MULTIPLIER KEY aQso EARNS IN aContest -- see
   TContestBase.AdditionalDomesticMultiplierKey (#317). nil answers False:
   the classless DUMMYCONTEST earns one domestic key a QSO. *)
function ContestAdditionalDomesticMultiplierKey(aContest: TContestBase;
                                                const aQso: ContestExchange;
                                                out aKey: string): boolean;

(* THE MULTIPLIER POINTS aQso'S KEY IN aKind IS WORTH IN aContest -- see
   TContestBase.MultiplierWeight. nil (the classless DUMMYCONTEST) answers 1,
   and so does any answer below 1: a QSO that earns nothing is
   CountsAsMultiplier's, never a zero weight. *)
function ContestMultiplierWeight(aContest: TContestBase;
                                 const aQso: ContestExchange;
                                 aKind: RemainingMultiplierType): integer;

(* THE DX MULTIPLIER KEY aQso EARNS IN aContest -- see
   TContestBase.DXMultiplierKey. nil answers False, leaving the DX QTH as it
   was: the classless DUMMYCONTEST runs NoDXMults. *)
function ContestDXMultiplierKey(aContest: TContestBase; const aQso: ContestExchange;
                                out aKey: DXMultiplierString): boolean;

(* DOES aContest HAVE A DX MULTIPLIER AT ITS STATION? -- see
   TContestBase.HasDXMultiplier. nil answers False: the classless
   DUMMYCONTEST ran NoDXMults. LOGEDIT.DoingDXMults asks it of the active
   contest; a caller already holding the object asks it here. *)
function ContestHasDXMultiplier(aContest: TContestBase): boolean;

(* THE CTY COUNTRY LIST aContest COUNTS -- see TContestBase.CountryMode. nil
   answers CQCountryMode, as NoDXMults did. *)
function ContestCountryMode(aContest: TContestBase): CountryModeType;

(* DOES THE REMAINING-MULTS WINDOW LIST THIS COUNTRY FOR aContest? -- see
   TContestBase.ListsRemainingDXCountry. nil answers True: no filter. *)
function ContestListsRemainingDXCountry(aContest: TContestBase;
                                        const aCountryID: DXMultiplierString;
                                        aContinent: ContinentType): boolean;

(* DOES aContest HAVE A ZONE MULTIPLIER AT ITS STATION? -- see
   TContestBase.HasZoneMultiplier. nil answers False: the classless
   DUMMYCONTEST ran NoZoneMults. LOGEDIT.DoingZoneMults asks it of the
   active contest; a caller already holding the object asks it here. *)
function ContestHasZoneMultiplier(aContest: TContestBase): boolean;

(* HOW MANY ZONES aContest's ZONE MULTIPLIER HAS -- see
   TContestBase.ZoneMultiplierCount. nil answers 0: the classless
   DUMMYCONTEST ran NoZoneMults. *)
function ContestZoneMultiplierCount(aContest: TContestBase): integer;

(* WHICH ZONE LIST aContest's ZONE MULTIPLIER COUNTS -- see
   TContestBase.ZoneMultiplierZones. nil answers zmzNotCQOrITU. *)
function ContestZoneMultiplierZones(aContest: TContestBase): TZoneMultiplierZones;

(* THE ZONE A CONTEST SENDS, AS TEXT -- issue 225 (2026-11-06). THE ONE RULE
   behind what the export prints (PostUnit.ZoneSentForThisContest), the
   default CW exchange messages FoundContest writes (FCONTEST's
   TEngineExchangeMessageWriters, through that same function) and the
   default CQ exchange an ITU-zone class offers (TContestBase.SentZoneText):

      a contest counting ITU zones     the session's ITU zone (aMyITUZone:
                                       stated MY ITU ZONE, else CTY.DAT's for
                                       MY CALL) when it answers above 0
      anything else, or no answer      aMyZoneText, the MY ZONE text as the
                                       setting holds it ('05' stays '05')

   NEVER the stated MY ZONE in an ITU contest when an ITU zone is known: a
   stated MY ZONE is a CQ zone (issue 222). The service is asked only for an
   ITU-zone contest, so a CQ-zone caller pays no CTY lookup. *)
function ZoneTextSent(aZones: TZoneMultiplierZones;
                      aMyITUZone: TMyITUZoneQuery;
                      const aMyZoneText: string): string;

(* DOES aContest NUMBER ITS ZONES FROM ZERO? -- see
   TContestBase.NumbersZonesFromZero. nil answers False. *)
function ContestNumbersZonesFromZero(aContest: TContestBase): boolean;

(* THE YEAR aQso SENT, AS A KEY OF THE ZONE-KIND SHEET, where the contest counts
   it as worked (TContestBase.SentYearCountsAsWorked). The QSO's own year
   (year_sent), never today's setting. False for a QSO that recorded none. *)
function ContestSentMultiplierKey(aContest: TContestBase; const aQso: ContestExchange;
                                  out aKey: integer): boolean;

(* THE KEY aQso IS COUNTED UNDER ON THE ZONE-KIND MULTIPLIER SHEET -- issue
   298 stage 4 (2026-11-22). The ONE answer every write and read of mo's zone
   table for a logged QSO asks: LOGDUPE's MultiplierKindsCredited (whether the
   kind is credited at all), SetMultFlags (is it new), AddQSOToSheets (mark it)
   and CountWorkedMultipliers (count it).

      a contest that STATES A RECEIVED YEAR (ReceivedYearKind <> rykNone --
      the European HF Championship and KVP): the received year,
      TryLicenceYearOf, when it is a cell of the sheet (0 to
      ZoneMultiplierCount - 1). The year is its own field (RcvdYear,
      rcvd_year); the zone slot is NOT read except through TryLicenceYearOf's
      fallback for a record written before the field existed.
      every other contest: the zone slot, when it holds a zone THE CONTEST
      COUNTS (issue 606): 1 to ZoneMultiplierCount, or from 0 where it numbers
      from zero. A busted 0 or 41 in CQ WW is logged as sent and is no
      multiplier. nil: any zone but DUMMYZONE.

   NY4I on issue 281: "we should not reuse fields especially named as
   something else like Zone." The QSO's zone slot no longer carries the year;
   the SHEET is still mo's numbered zone table (a year contest has no CQ or
   ITU zone multiplier, so the table holds only years there), and the per-QSO
   "new multiplier" flag is still ZoneMult / mult_zone. A multiplier kind and
   column of the year's own is a schema decision, not taken here. *)
function ContestZoneMultiplierKey(aContest: TContestBase; const aQso: ContestExchange;
                                  out aKey: integer): boolean;

(* THE LICENCE YEAR WAS STORED IN THE ZONE SLOT -- 2026-11-11, NY4I's
   coordinator ruling on the European HF Championship and KVP ("the contract is
   the encoding, not the type"). The year the operator was first licensed,
   00..99, is the received exchange field AND the multiplier in those two
   contests; it lives in ContestExchange.Zone (rcvd_zone) and is counted on the
   zone sheet (ZoneMult, mult_zone, mo's zone table, the rmZone window), so no
   column, stored value or export byte changed. What changed is that nothing
   about it asks the CTY zone mode: its parser is ParseRSTLicenceYear. These
   two name the alias; read and write the year through them, never as a
   "zone". A real field of its own is a schema decision, not taken.

   ISSUE 298 STAGE 1 (2026-11-12): THE FIELD EXISTS NOW --
   ContestExchange.RcvdYear / RcvdYearKnown, column rcvd_year (log schema 6).

   STAGE 2 (2026-11-12): THE READERS READ THE FIELD. LicenceYearOf /
   TryLicenceYearOf read RcvdYear; StoreLicenceYear STILL WRITES BOTH, because
   the multiplier sheet (SetMultFlags, mo's zone table, mult_zone) and the
   export (stage 3) still read the zone slot. Stage 4 stops the dual write and
   moves the sheet.

   STAGE 4 (2026-11-22): DONE. StoreLicenceYear writes the field ONLY; the
   multiplier sheet keys on ContestZoneMultiplierKey, which reads the year
   field in a year contest. A new record of a year contest leaves its zone
   slot as it was (DUMMYZONE after a cleared exchange), so rcvd_zone is NULL
   on its row. ClearLicenceYear still sets the zone slot to DUMMYZONE: the
   fallback in TryLicenceYearOf would otherwise read an old record's year back
   from the slot after the operator cleared it. *)

const
   (* "No year" from LicenceYearOf. Never a year: every kind's range is >= 0. *)
   NO_RECEIVED_YEAR = -1;
   (* THE FOUR-DIGIT YEAR'S FLOOR. DXLog's own lists start at 1941 (SCC RTTY)
      and 1945 (IG-RY, RTTYops WW); 1900 sits below both, so no year a DXLog
      file accepts is refused, and it predates any amateur licence. *)
   FOUR_DIGIT_YEAR_FLOOR = 1900;
   (* THE LATEST YEAR A QSO RECORD CAN HOLD: TQSOTime.qtYear is the year less
      2000, two digits. The four-digit ceiling for a QSO with no date. *)
   LATEST_QSO_YEAR = 2099;

(* THE RANGE OF A RECEIVED YEAR OF aKind -- the one statement, asked by the
   parser, Edit QSO and the ADIF import:

      rykTwoDigitYear    0..99    DXLog: EUHFC 00..99, S5 KVP 0-99, ARRL RR
                                  and LU 40m ^[0-9]{2}$
      rykYearsLicensed   0..99    DXLog: HA YL-OM ^[0-9][0-9]?$ (0..99, the
                                  widest), RYBNICKIE 1..99, WIA RD
                                  ^0?[0-9]?[1-9]$ (which refuses 10, 20 ...;
                                  read as a DXLog slip, not copied)
      rykFourDigitYear   1900..aReferenceYear   DXLog: SCC 1941-2030, IG-RY
                                  and RTTYops 1945-2040 -- fixed lists; NY4I:
                                  "up to the current one"
      rykNone            none: answers False

   aReferenceYear is the QSO's OWN year (ReferenceYearOfQSO), never the clock
   -- a rule that changes by year asks the log, not the wall (Q35). *)
function ReceivedYearRange(aKind: TReceivedYearKind; aReferenceYear: integer;
                           out aLow, aHigh: integer): boolean;

(* HOW MANY DIGITS A YEAR OF aKind IS TYPED WITH: one or two for a two-digit
   year ('5' has always been taken as 05) and for a count; exactly four for a
   four-digit year. False for rykNone. The parser's word shape. *)
function ReceivedYearDigits(aKind: TReceivedYearKind;
                            out aFewest, aMost: integer): boolean;

(* THE YEAR A QSO WAS MADE IN, as the four-digit ceiling: its tSysTime's year
   when it has a date, else LATEST_QSO_YEAR (a record not yet stamped -- a
   test, or an import with no QSO_DATE). Live entry stamps the QSO before it
   parses the exchange (MainUnit.ParametersOkay). *)
function ReferenceYearOfQSO(const aQso: ContestExchange): integer;

(* ONE TYPED WORD AS A YEAR OF aKind: all digits, as many as the kind has
   (one or two for a two-digit year or a count, exactly four for a four-digit
   year), and inside ReceivedYearRange. aYear is NO_RECEIVED_YEAR when False. *)
function ReceivedYearFromWord(aKind: TReceivedYearKind; const aWord: string;
                              aReferenceYear: integer; out aYear: integer): boolean;

(* THE YEAR AS THE OPERATOR READS AND TYPES IT: two digits for a two-digit
   year ('05' is 2005), the number otherwise. '' for rykNone or a negative. *)
function ReceivedYearText(aKind: TReceivedYearKind; aYear: integer): string;

(* THE YEAR A MY LICENSE YEAR TEXT NAMES -- the SENT side of the year, issue
   298. The setting holds what the operator typed: four digits ('1985') are a
   year; one or two ('85', '5') are a year's last two digits, read as the
   closest one not after aCurrentYear (85 is 1985 in 2026, 05 is 2005, 26 is
   2026). aCurrentYear 0 reads them as 19xx. Anything else -- empty, three
   digits, a letter, a four-digit year before FOUR_DIGIT_YEAR_FLOOR -- is no
   year: False, aYear NO_RECEIVED_YEAR. *)
function LicenseYearValue(const aText: string; aCurrentYear: integer;
                          out aYear: integer): boolean;

(* WHAT A STATION SENDS FOR ITS LICENCE YEAR, in a contest of aKind, from the
   setting aSetting -- the ONE statement, asked by SessionLicenseYearSent (the
   export and the default CW exchange) and TContestBase.SentZoneText:

      rykTwoDigitYear    '85'   the year's last two digits, zero-padded
      rykFourDigitYear   '1985' the year
      rykYearsLicensed   '41'   the COUNT: a one- or two-digit setting is the
                                count as stated; a four-digit setting is a
                                year and gives aCurrentYear less it (0..99).
                                aCurrentYear 0 cannot derive it: ''.
      rykNone, or no year in the setting: ''

   The kind decides, never the digits typed: '85' is a two-digit year in
   EUHFC and a count of 85 years in a count contest. *)
function SentLicenseYearText(aKind: TReceivedYearKind; const aSetting: string;
                             aCurrentYear: integer): string;

(* THE SAME, AS THE NUMBER A QSO ROW STORES -- issue 300, log schema 8
   (qso.year_sent). The value SentLicenseYearText writes, as the integer the
   contest SENDS, not a resolved year: 85 for a two-digit year, 1985 for a
   four-digit one, 41 for a count of years licensed. Stored that way, the row's
   sent text is ReceivedYearText(aKind, aValue) again with no clock and no
   setting (a QSO record depends on nothing but its own row). False, aValue
   NO_RECEIVED_YEAR, where SentLicenseYearText answers '': rykNone, or no year
   in the setting. SentLicenseYearText is this, formatted. *)
function SentLicenseYearValue(aKind: TReceivedYearKind; const aSetting: string;
                              aCurrentYear: integer; out aValue: integer): boolean;

(* THE YEAR A LOGGED QSO SENT, AS TEXT, for a contest of aKind -- issue 300:
   ReceivedYearText of its recorded value (TQsoMyFacts.YearSent) when the row
   holds one, else ''. The ONE formatter of a stored sent year, asked by
   MyStationExchangeOfQSO (the export) and Edit QSO's box. *)
function SentYearTextOfFacts(aKind: TReceivedYearKind; const aFacts: TQsoMyFacts): string;

(* THE RECEIVED YEAR OF aQso -- RcvdYear when RcvdYearKnown. A RECORD THAT
   NEVER CARRIED THE FIELD falls back to the zone slot, exactly where the log
   migration (schema 6/7) and the .TRW import would have copied it: Known
   False and Zone not DUMMYZONE. That covers a record from before the field
   that no migration saw -- a server log written by a protocol-2 station and
   caught up from. Ask only of a year contest's record: in any other contest
   the zone slot is a zone.

   "A ZERO-FILLED RECORD IS NO YEAR" (VC's note on RcvdYearKnown) HOLDS FOR
   THE FIELD, NOT THROUGH THIS FALLBACK: a FillChar'd record has Zone 0, which
   reads as the year 00 here -- what the zone slot always answered, so nothing
   regresses. STAGE 4 (2026-11-22) KEPT THE FALLBACK: the catch-up path still
   does not fill the field (uGetServerLog.MergeServerLog stores such a record
   with rcvd_year NULL, and no re-carry runs on a log already at 7), and the
   multiplier sheet now reads the year through here (ContestZoneMultiplierKey),
   so such a record still counts. It goes when that path fills the field. *)
function TryLicenceYearOf(const aQso: ContestExchange; out aYear: integer): boolean;
(* The same, NO_RECEIVED_YEAR when there is none. *)
function LicenceYearOf(const aQso: ContestExchange): integer;

(* THE RECEIVED YEAR OF aQso AS THE OPERATOR READS IT, for a contest of aKind
   -- issue 298, stage 3: the ONE answer every display and export of the year
   asks (the log grid's cell, Edit QSO's box, the Cabrillo column, the ADIF
   SRX_STRING, the canonical received exchange). ReceivedYearText over
   TryLicenceYearOf: '05' for a two-digit year, '1985' for a four-digit one, the
   count for years licensed. '' for rykNone or a QSO with no year. *)
function ReceivedYearTextOf(aKind: TReceivedYearKind; const aQso: ContestExchange): string;

(* THE RECEIVED NUMBER OF aQso AS THE OPERATOR READS IT -- the ONE rule the
   log grid's number cell and Edit QSO's 'Number Rcvd' box ask (2026-12-16).
   '' for no number (-1) and for a QSO that carries an ITU region
   (RcvdITURegion <> 0: ARRL 10 Meter's maritime mobile sent its region, not
   a serial, and NumberReceived holds the parser's 0). Every other QSO: the
   number, 0 included. INTERIM with the region's place on the prefix sheet;
   issue 468 gives the region its own multiplier kind. *)
function ReceivedNumberTextOf(const aQso: ContestExchange): string;

(* THE ZONE COLUMN OF A LOGGED QSO AS A NUMBER, for a contest of aKind --
   issue 298, stage 3: the received year (TryLicenceYearOf) in a contest that
   receives one, else the zone slot when it holds a zone (not DUMMYZONE). False:
   nothing to show. For a reader that prints a NUMBER where a zone stood (the
   UDP contact's <zone>); a reader that prints TEXT asks ReceivedYearTextOf. *)
function TryReceivedZoneOrYear(aKind: TReceivedYearKind; const aQso: ContestExchange;
                               out aValue: integer): boolean;

(* THE RECEIVED EXCHANGE OF A YEAR CONTEST: aRST, a blank and the year as
   ReceivedYearTextOf writes it -- aRST alone when the QSO has no year. The ONE
   shape the base's SRX_STRING and canonical received exchange give a contest
   of a stated year kind (issue 298, stage 3), each with its own RST text. *)
function RSTAndReceivedYearText(const aRST: string; aKind: TReceivedYearKind;
                                const aQso: ContestExchange): string;
(* THE ONE WRITER of a received year: the field (RcvdYear, RcvdYearKnown) and
   NOTHING ELSE -- issue 298 stage 4 (2026-11-22). Until then it also copied a
   0..99 year into the zone slot for the multiplier sheet; the sheet asks
   ContestZoneMultiplierKey now, and the zone slot is left as it was. *)
procedure StoreLicenceYear(var aQso: ContestExchange; aYear: integer);
(* THE ONE WRITER of the year a QSO's sender SENT -- issue 300, protocol 4:
   YearSent and YearSentKnown, the pair the multi-op packet carries. aKnown
   False, or a year outside 0..65535, clears both (none: a record is never left
   with a year and Known False, or the reverse). *)
procedure StoreSentLicenceYear(var aQso: ContestExchange; aKnown: boolean;
                               aYear: integer);
(* No year: the field cleared and the zone slot DUMMYZONE -- the slot so that
   TryLicenceYearOf's fallback cannot read a pre-field record's year back out
   of it (stage 4 keeps this one write; see the header above). *)
procedure ClearLicenceYear(var aQso: ContestExchange);

(* EDIT QSO's SAVE OF THE YEAR BOX for a contest of aKind (not rykNone) -- issue
   298, stage 2. Empty: no year (ClearLicenceYear). A year of the kind
   (ReceivedYearFromWord, ceiling the QSO's own year): stored with
   StoreLicenceYear, the field's one writer (stage 1 saved a new zone with
   the OLD rcvd_year; since stage 4 the zone slot is not written). Anything
   else answers False and
   leaves aQso as it was: the caller refuses the save. *)
function ApplyEditedReceivedYear(aKind: TReceivedYearKind; const aText: string;
                                 var aQso: ContestExchange): boolean;

(* THE ADIF IMPORT'S YEAR for a contest of aKind -- issue 298, stage 2. Asked
   by TContestBase.ApplyADIFImport once the whole record is read, because the
   CQZ tag may come before CONTEST_ID. FIRST the received exchange: aSRX less
   its leading RST (uADIF.ExchangeFromSRXString) must be ONE word that is a
   year of the kind -- TR4W writes its year there, and writes no CQZ tag for
   these contests (their zone list is zmzNotCQOrITU). ELSE a value a CQZ or
   ITUZ tag left in the zone slot (what the import did before the field: the
   year was the zone slot), if it is a year of the kind. ELSE no year. *)
procedure ApplyImportedReceivedYear(aKind: TReceivedYearKind; const aSRX: string;
                                    var aQso: ContestExchange);

(* THE ADIF IMPORT'S SENT YEAR for a contest of aKind -- issue 300, the
   sysFile arm of uQsoMyFacts.TSentYearSource. FIRST the file's STX_STRING
   (aSTX) less its leading RST (aQso.RSTSent), when that is ONE word that is
   a year of the kind (ReceivedYearFromWord, ceiling the QSO's own year) --
   the received rule, applied to the sent side. ELSE aFallback (known when
   aFallbackKnown): the year the contest sends now, which is what such a row
   exported before schema 8 and what a QSO logged now records. rykNone: none.
   Sets aFacts' year and nothing else. *)
procedure ApplyImportedSentYear(aKind: TReceivedYearKind; const aSTX: string;
                                const aQso: ContestExchange;
                                aFallbackKnown: boolean; aFallback: integer;
                                var aFacts: TQsoMyFacts);

(* EDIT QSO's SAVE OF THE SENT-YEAR BOX for a contest of aKind -- issue 300.
   Empty: the QSO sent no year. A year of the kind (ReceivedYearFromWord,
   ceiling the QSO's own year): that year. Anything else answers False and
   leaves aFacts as it was: the caller refuses the save. rykNone answers True
   and changes nothing (the box is not shown). *)
function ApplyEditedSentYear(aKind: TReceivedYearKind; const aText: string;
                             const aQso: ContestExchange;
                             var aFacts: TQsoMyFacts): boolean;

(* WHAT KIND OF YEAR aContest RECEIVES -- see TContestBase.ReceivedYearKind.
   nil answers rykNone. *)
function ContestReceivedYearKind(aContest: TContestBase): TReceivedYearKind;

(* DOES aContest USE THIS STATION FACT? -- schema 9 phase 2 (2026-11-17). Asked
   by Edit QSO (which of our station's values a QSO of this contest can be
   corrected in) and by Preferences (which Station-page edits ask whether they
   are the contest's too).

   THE CONTEST'S OWN STATEMENT, NOT A LIST KEPT HERE: the fields its New
   Contest prompts ask for (DescribeNewContestPrompts, both lists -- on
   choice and when "I am in" is ticked), and for MY LICENSE YEAR the
   ReceivedYearKind issue 300 already keys on. The prompts are what a contest
   says it needs from the station at set-up; no class states what its SENT
   exchange is made of in data, so this is the nearest statement that exists.
   MY QTH and MY STATE are one fact. nil answers False. *)
function ContestUsesStationFact(aContest: TContestBase; aFact: TStationFact): boolean;

(* THE STATION FACT A NEW CONTEST FIELD IS. *)
function StationFactOfNewContestField(aField: TNewContestField): TStationFact;

(* DOES aValue MATCH A STARTUP FIELD'S PATTERN AS A WHOLE? '' (no pattern)
  takes anything. The value is trimmed and upper-cased first, so a power
  class typed 'h' is the letter H. The one test the New Contest dialog asks
  (uNewContest.BeginNewContest), so a test can pin a contest's pattern. *)
function StartUpFieldValueAccepted(const aPattern, aValue: string): boolean;

(* WHAT A RECEIVED DOMESTIC QTH MEANS IN aContest -- see
   TContestBase.DomesticMultiplierFromQTH. nil answers dqaLookUpDomesticFile
   and writes nothing: the classless DUMMYCONTEST runs NoDomesticMults, which
   GetDomQTH answers before it asks. *)
function ContestDomesticMultiplierFromQTH(aContest: TContestBase;
                                          const aText: Str20;
                                          var aMultiplier: Str10;
                                          var aQTH: Str10;
                                          var aFound: boolean): TDomesticQTHAnswer;

(* WHAT THE NEED-MULTIPLIER HINT SHOWS FOR aText IN aContest -- see
   TContestBase.DomesticMultiplierHint. nil answers the text itself. *)
function ContestDomesticMultiplierHint(aContest: TContestBase; const aText: Str14): string;

(* MAY THE MULT-NEEDS HEADER SHOW aMultiplier IN aContest -- see
   TContestBase.IsValidDomesticMultiplier (issue 209). nil answers
   non-empty. *)
function ContestIsValidDomesticMultiplier(aContest: TContestBase; const aMultiplier: string): boolean;

(* IS aContest'S UNMAPPED REMEMBERED HINT ITS MULTIPLIER -- see
   TContestBase.UnmappedHintIsTheMultiplier (issue 209). nil answers
   False. *)
function ContestUnmappedHintIsTheMultiplier(aContest: TContestBase): boolean;

(* THE FOUR YES/NO DOMESTIC ANSWERS OF aContest -- see TContestBase.
   HasGridSquareMultiplier, HasGridFieldMultiplier,
   DomesticQTHReplacesDXMultiplier and DomesticQTHIsNeverAGrid. nil answers
   False to each. *)
function ContestHasGridSquareMultiplier(aContest: TContestBase): boolean;
function ContestHasGridFieldMultiplier(aContest: TContestBase): boolean;
function ContestDomesticQTHReplacesDXMultiplier(aContest: TContestBase): boolean;
function ContestDomesticQTHIsNeverAGrid(aContest: TContestBase): boolean;

(* IS aContest's DOMESTIC QTH LOOKED UP IN ITS DOMESTIC FILE? -- see
   TContestBase.UsesDomesticFile. nil answers False: the classless
   DUMMYCONTEST ran NoDomesticMults. *)
function ContestUsesDomesticFile(aContest: TContestBase): boolean;

(* MAY THE STATION SPOT ITSELF IN aContest, AND AT WHAT MINIMUM SPACING? -- see
   TContestBase.AllowsSelfSpotting and SelfSpotMinimumMinutes (issue 188). nil
   answers False and 0: the classless DUMMYCONTEST states no such rule. *)
function ContestAllowsSelfSpotting(aContest: TContestBase): boolean;
function ContestAllowsSelfSpottingIn(aContest: TContestBase;
                                     aAssisted: tCategoryAssisted;
                                     aOperator: tCategoryOperator;
                                     const aStationCategory: string): boolean;
function ContestSelfSpotCategoryRefusal(aContest: TContestBase): string;
function ContestSelfSpotMinimumMinutes(aContest: TContestBase): integer;

(* IS aStationCategory (CATEGORY-STATION) A MOBILE OR A PORTABLE ENTRY? The
   New York and Mississippi QSO parties' self-spotting rules. *)
function IsMobileOrPortableEntry(const aStationCategory: string): boolean;

(* DOES aContest HAVE A DOMESTIC MULTIPLIER AT ITS STATION? -- see
   TContestBase.HasDomesticMultiplier. nil answers False: the classless
   DUMMYCONTEST ran NoDomesticMults. LOGEDIT.DoingDomesticMults asks it of
   the active contest; a caller already holding the object asks it here. *)
function ContestHasDomesticMultiplier(aContest: TContestBase): boolean;

(* IS aContest's RECEIVED QTH CHECKED AGAINST THE DOMESTIC TABLE? -- see
   TContestBase.ChecksQTHAgainstDomesticFile (2026-12-15, WRT). nil answers
   False, as ContestHasDomesticMultiplier does: the classless DUMMYCONTEST
   takes any text. LOGDOM's TDomQTHTable.GetDomQTH is its reader. *)
function ContestChecksQTHAgainstDomesticFile(aContest: TContestBase): boolean;

(* IS aContest's RECEIVED QTH AN ARRL SECTION? -- issue 266, 2026-11-10.
   True exactly where the contest looks its QTH up in arrlsect.dom (the ARRL
   and RAC section list): then the QSO's DomesticQTH is a section key and
   uADIF.ADIFSectionOf names the section. Measured the day it was written:
   the five classes answering True (both Sweepstakes, both Field Days, ARRL
   160) are exactly the five whose ADIF tail writes ARRL_SECT. A text
   compare of the class's own DomesticFileName, not of a loaded file -- a
   <logstem>.DOM beside a log does not change what the contest IS. nil
   answers False. *)
function ContestQTHIsAnARRLSection(aContest: TContestBase): boolean;

(* THE IMPORTED DOMESTIC QTH OF AN EXPLICIT ADIF FIELD -- the QTH tag or
   ARRL_SECT -- RESOLVED AS TYPED ENTRY RESOLVES IT, issue 265, 2026-11-10.
   Writes aText into aExch.DomesticQTH; then, when the session hands in the
   engine's lookup (aSession.ResolveDomesticQTH) and it knows aText as a QTH
   with a name, the file's section and multiplier replace it -- an ARRL_SECT
   of 'EM' is stored as DomesticQTH 'EMA', DomMultQTH 'EMA', exactly what a
   typed EM stores. A text the table does not know, or a session with no
   lookup, keeps the text AS WRITTEN: an explicit ADIF field is the record's
   own statement (NY4I's standing principle; review M5 follow-up,
   2026-11-16). A domestic QTH DERIVED from SRX_STRING goes through
   ImportDerivedDomesticQTH instead. QTHString is not touched: it is the
   operator's literal value, typed or imported (Q45). The Sweepstakes, both
   Field Day and the ARRL 160 imports call it, the base's domestic arm (its
   QTH-tag branch), and (issue 328) ImportDomesticQTHWords for a QTH tag. *)
procedure ImportDomesticQTH(const aSession: TADIFImportSession;
                            const aText: string;
                            var aExch: ContestExchange);

(* THE IMPORTED DOMESTIC QTH DERIVED FROM SRX_STRING -- review M5,
   2026-11-16: typed entry's word rule. With the engine's lookup
   (FoundDomesticQTH, the probe typed entry's word split asks), the words of
   aText that are not all digits are asked whole, then one by one; the first
   the lookup knows with a name is stored. A text it knows no word of stores
   NO DomesticQTH -- it stored the text itself until M5, so a serial, a zone,
   'DARC' or 'FN31' became a QTH (and, in a QSO party, part of the dupe key).
   The received text stays in ExchString. A session with no lookup keeps
   aText as written, as ImportDomesticQTH does. Called where no QTH tag or
   ARRL_SECT names the QTH: ImportDomesticQTHWords and ARRL 160's import. *)
procedure ImportDerivedDomesticQTH(const aSession: TADIFImportSession;
                                   const aText: string;
                                   var aExch: ContestExchange);

(* THE RECEIVED QTH TEXT AN IMPORTED RECORD CARRIES -- issue 328,
   2026-11-15, lifted from ARRL 160's import (issue 275). The record's QTH
   tag (aExch.QTHString, as the generic mapping left it) when it has one,
   else SRX_STRING with the received RST taken off
   (uADIF.ExchangeFromSRXString): TR4W's own export writes '599 CT' there,
   and an SRX_STRING that is nothing but the RST gives ''. Read from aTemps
   and aExch, never from aExch.ExchString, so a contest asked directly (the
   unit tests' Interpret) gets the same answer as the whole import.
   THE STRIP IS EXACT: only a leading IntToStr(aExch.RSTReceived) word comes
   off, so '59 CT' on a record whose RST_RCVD is 599, or any SRX_STRING on a
   record with no RST_RCVD (RSTReceived 0), keeps its RST here. *)
function ImportedReceivedText(const aTemps: TADIFRecordTemps;
                              const aExch: ContestExchange): string;

(* THE WORDS OF aText THAT ARE NOT ALL DIGITS, joined by one blank, in order
   -- issue 328. A word of digits in a received exchange is an RS(T), a zone
   or a serial and never a domestic QTH (no key or alias of s48.dom, p14.dom,
   uba.dom, lz.dom, okom.dom or ukraine.dom is all digits; p14.dom's VO1 and
   VO2 hold a letter and are kept). A word is cut at blanks only. '59 CT' gives 'CT', '101 CT' gives 'CT', '599 8' gives '', and
   '2A CT' gives '2A CT' (both words hold a letter). *)
function NonNumericWords(const aText: string): string;

(* THE IMPORTED DOMESTIC QTH OF AN EXCHANGE WHOSE OTHER WORDS ARE NUMBERS
   -- issue 328, 2026-11-15. aReceived is ImportedReceivedText; when it has
   a word that is not all digits, those words (NonNumericWords) go through
   ImportDomesticQTH when the record has a QTH tag (explicit, kept as written
   when unknown), else ImportDerivedDomesticQTH (NOTHING stored when the
   lookup knows none of them, review M5) -- and the answer is True.
   Otherwise nothing is written and the answer is False, aReceived holding
   what the record carried (possibly '') for a caller that keeps a number.
   Called by the CQ 160 (RS(T) and state, province or zone), UBA DX (RS(T),
   serial and a possible QTH), LZ DX (zone or QTH), OK/OM DX and Ukrainian DX
   (serial or QTH) imports, each of which stored the RAW SRX_STRING, RST and
   all, until issue 328; and (issue 329) by TContestBase.ApplyADIFImport's
   domestic arm for a record with no QTH tag -- every domestic contest
   without an import of its own, OK/OM DX SSB among them -- which took the
   alphabetic prefix of the raw SRX_STRING until then. *)
function ImportDomesticQTHWords(const aTemps: TADIFRecordTemps;
                                const aSession: TADIFImportSession;
                                var aExch: ContestExchange;
                                out aReceived: string): boolean;

(* THREE OF THE EXCHANGE RULES OF aContest -- see TContestBase.
   StripsRoverCountyFromCall, LogsSeveralQTHsFromOneEntry and
   AcceptsBlankExchange (M11 S7). nil answers False to each: the classless
   DUMMYCONTEST ran UnknownExchange, which none of the old compares named.
   MainUnit and LOGSTUFF ask them of the open contest. *)
function ContestStripsRoverCountyFromCall(aContest: TContestBase): boolean;
function ContestLogsSeveralQTHsFromOneEntry(aContest: TContestBase): boolean;
function ContestAcceptsBlankExchange(aContest: TContestBase): boolean;

(* aContest's TContestBase.RefusesCallFromExchangeWord; nil refuses
   nothing. *)
function ContestRefusesCallFromExchangeWord(aContest: TContestBase;
                                            const aWord: string;
                                            aIsDomesticQTH: TDomesticQTHTest;
                                            out aMessage: string): boolean;

(* aContest's TContestBase.DupeKeyQualifier for aQso, and its
   DupeKeyIncludesReceivedQTH; nil (the classless DUMMYCONTEST) answers ''
   and False -- the call alone. *)
function ContestDupeKeyQualifier(aContest: TContestBase; const aQso: ContestExchange): string;
function ContestDupeKeyIncludesReceivedQTH(aContest: TContestBase): boolean;
(* TContestBase.DupeGroupBeforeExchange; nil answers ''. *)
function ContestDupeGroupBeforeExchange(aContest: TContestBase; aMode: ModeType;
                                        aExtMode: ExtendedModeType): string;

(* aContest's TContestBase.DupeModeOf for aMode -- the mode a QSO in aMode is
   a dupe in. Both and NoMode are KEYS, not modes, and are answered as they
   are whatever the class says; nil (the classless DUMMYCONTEST) answers
   aMode. *)
function ContestDupeModeOf(aContest: TContestBase; aMode: ModeType): ModeType;

(* aContest's TContestBase.MultiplierModeOf for aMode -- the mode a QSO in
   aMode counts its multipliers in (issue 122). Both and NoMode are KEYS, not
   modes, and are answered as they are whatever the class says; nil (the
   classless DUMMYCONTEST) answers aMode. *)
function ContestMultiplierModeOf(aContest: TContestBase; aMode: ModeType): ModeType;

(* WHAT aContest's EXCHANGE CARRIES, AND HOW ITS PER-QSO STRING LEADS -- see
   TContestBase.ExchangeCarriesDomesticQTH and its neighbours (M11 S9d). nil
   answers False to each: the classless DUMMYCONTEST ran UnknownExchange,
   which none of the old sets held. *)
function ContestExchangeCarriesDomesticQTH(aContest: TContestBase): boolean;
(* TContestBase.SendsSectionNotState; nil answers False. *)
function ContestSendsSectionNotState(aContest: TContestBase): boolean;
function ContestExchangeCarriesZone(aContest: TContestBase): boolean;
function ContestExchangeCarriesGridSquare(aContest: TContestBase): boolean;
function ContestPerQSOExchangeLeadsWithSerial(aContest: TContestBase): boolean;

(* DOES A STATION OF aCountryID SEND aContest A ZONE? -- see
   TContestBase.ReceivedExchangeCarriesZoneFrom. nil answers True: the
   classless contest offered a zone for every call, as before. *)
function ContestReceivedExchangeCarriesZoneFrom(aContest: TContestBase;
                                                const aCountryID: string): boolean;

(* THE FIELDS aContest's RECEIVED EXCHANGE CARRIES -- see
   TContestBase.ReceivedExchangeFields (M11 S9a). nil marks nothing: the
   classless DUMMYCONTEST ran UnknownExchange, which had no arm. Start-up
   (uProgramMain) asks it of the open contest. *)
function ContestReceivedExchangeFields(aContest: TContestBase): ExchangeInformationRecord;

(* THE LOG GRID COLUMNS aContest SHOWS -- see TContestBase.LogColumns.
   nil (no contest: ActiveContest has no object for it) is
   LOG_COLUMNS_ALWAYS_SHOWN alone, which is what SetColumnsWidth enabled for
   it before contests stated their columns: no field, no prefix or DX
   multiplier. That is the answer for NO contest, not a default for a
   contest; a contest that states nothing RAISES, as the method does.

   THE POINTS COLUMN FOLLOWS TContestBase.HasQSOPoints, HERE AND NOWHERE
   ELSE: a contest with no QSO points (POTA) shows no Pts column whatever its
   LogColumns holds. This is the one place the grid's columns are composed;
   MainUnit.SetColumnsWidth and the stated-columns pin both ask it. *)
function ContestLogColumns(aContest: TContestBase): TLogColumnSet;

(* DOES aContest GIVE aValue A BOX IN EDIT QSO'S CONTEST SPECIFIC GROUP? --
   see TContestBase.ContestSpecificValues (issue 486). nil (no contest) shows
   none: that is the answer for NO contest, not a default for a contest; a
   contest that states nothing RAISES, as the method does. A caller holding a
   handle with no class passes nil (ContestIdentity would hand it a plain
   TContestBase, which raises). *)
function ContestShowsSpecificValue(aContest: TContestBase;
                                   aValue: TContestSpecificValue): boolean;

(* THE VALUES aQso ITSELF HOLDS, of the eight issue 571 moved into the Contest
   Specific group: Edit QSO shows their boxes whatever the contest states, so
   that a value in the log is never hidden. The "unset" rule is
   ReceivedFieldsHeld's. *)
function SpecificValuesHeld(const aQso: ContestExchange): TContestSpecificValues;

(* THE RECEIVED FIELDS aQso HOLDS A VALUE FOR -- the one statement of "this
   field is unset" (2026-11-25). Its readers: the ADIF export
   (TContestBase.EmitADIFReceivedFields writes a declared field only when it
   is held) and the inbound ADIF path's missing-field notice
   (uExchangeHint.ContestMissingFieldsHint). The rules are the export's:
   empty text, a zero, and the serial's -1 and $FFFF sentinels are unset.
   QTH is the RECEIVED text (QTHString), as the export writes it. Zone is held
   when it is neither 0 nor DUMMYZONE (a zone slot that holds a licence year is
   the caller's to judge -- TryLicenceYearOf). RST is held when it is not 0.
   Kids, FOCNumber and ZoneOrSociety have no single field to test and are
   always reported held, so nothing calls them missing. *)
function ReceivedFieldsHeld(const aQso: ContestExchange): ExchangeInformationRecord;

(* THE RECEIVED MEMBER NUMBER (issue #486, NY4I 2026-12-20): one field,
   rcvd_member_no = ContestExchange.TenTenNum, a Word. Ten-Ten's number, and
   since #486 the CWT's, the Marconi Club's and the FOC Marathon's. None is
   $FFFF (and 0, by ReceivedFieldsHeld's rule: no club numbers a member 0), so
   a real number is 1..65534.

   TryMemberNumberOfText: aText is digits and nothing else (leading zeros
   allowed, so '0260' is 260) and its value is 1..65534. False for anything
   else -- letters, a blank, 0, 65535 and over -- and aNumber is then $FFFF.
   The caller decides whether that is a refusal.

   ReceivedMemberNumberText: the number aQso holds, as digits with no leading
   zeros ('' when it holds none). The one way every reader prints it. *)
function TryMemberNumberOfText(const aText: string; out aNumber: Word): boolean;
function ReceivedMemberNumberText(const aQso: ContestExchange): string;

(* DOES aContest'S RECEIVED EXCHANGE CARRY A GRID SQUARE? -- see
   TContestBase.ReceivesGridSquareExchange (M11 S9b). nil answers False: the
   classless DUMMYCONTEST ran UnknownExchange. The ADIF import asks it of the
   open contest. *)
function ContestReceivesGridSquareExchange(aContest: TContestBase): boolean;

(* MAY A WORD OF aContest's EXCHANGE BE A GRID SQUARE? -- see
   TContestBase.ExchangeTextMayHoldGridSquare (M11 S9e part 1). nil answers
   False: the classless DUMMYCONTEST ran UnknownExchange, outside the old
   set. *)
function ContestExchangeTextMayHoldGridSquare(aContest: TContestBase): boolean;

(* THE REPORT IN aContest's DEFAULT MESSAGES -- see
   TContestBase.DefaultSignalReport. nil answers as the base does. *)
function ContestDefaultSignalReport(aContest: TContestBase): string;

(* SET-UP'S DEFAULT CW EXCHANGE MESSAGES FOR aContest -- see
   TContestBase.SetUpDefaultExchangeMessages (M11 S9e part 1). nil writes
   nothing: the classless DUMMYCONTEST ran UnknownExchange, which the old
   `case` had no arm for. *)
procedure ContestSetUpDefaultExchangeMessages(aContest: TContestBase;
                                              aMessages: TExchangeMessageWriters);

(* THE ZONE A CALL-HISTORY (TRMASTER) ENTRY OFFERS AS THE INITIAL EXCHANGE --
   M11 S5. LOGEDIT.InitialExchangeEntry's ZoneInitialExchange arm asks it
   once CD.GetEntry has found the call, with the zone list the contest's
   multiplier counts and the entry's two zone fields.

   THE OLD RULE, EXACTLY (it read `ContestSession.ZoneMult = ITUZones`): a
   contest counting ITU zones offers the entry's ITU zone, and when the entry
   has none offers NOTHING from it -- no fall back to the CQ field; the arm
   goes on to CTY.DAT's zone, in the CTY zone mode. Every other contest
   offers the entry's CQ zone when it has one. True with aZone set when the
   entry decides; False, aZone empty, when CTY.DAT does. Pinned in
   uTestZoneMultiplier. *)
function InitialZoneFromCallHistory(aZones: TZoneMultiplierZones;
                                    const aCQZone: ShortString;
                                    const aITUZone: ShortString;
                                    out aZone: ShortString): boolean;

(* THE FOUR `QSO POINTS ...` OVERRIDES, APPLIED -- the one statement of their
   rule. True, with aQso.QSOPoints set, when one of them matches this QSO;
   False, with aQso untouched, when none does.

   TWO CALLERS, ONE RULE: TContestBase.ScoreQSO for a contest with a class, and
   LOGSTUFF.CalculateQSOPoints for the classless DUMMYCONTEST, which since M10
   S3 scores the overrides and then 0 (the legacy case is deleted). Before M3 the rule was written once, in LOGSTUFF; moving it into
   ScoreQSO as a copy would have been two definitions free to drift.

   First match wins, in the engine's order: domestic CW, DX CW, domestic phone,
   DX phone. "Domestic" is a non-empty DomesticQTH. *)
function ApplyQSOPointOverride(const aOverrides: TQSOPointOverrides;
                               var aQso: ContestExchange): boolean;

(* DOES A LOGGED RECORD COUNT TOWARD THE TOTALS? -- M6, the one statement of
   it. A QSO record, not deleted, with a band and a mode, and not an X-QSO:
   what MainUnit.LoadinLog adds to the sheet and the counters, and so what the
   view a bonus rule reads holds. LoadinLog asks this too, so the totals and
   the view cannot disagree about which QSOs exist. So does the summary
   sheet (POSTUNIT.CalculateTotals, Q51: "x-qso never counts as worked"),
   and since Q98 S1 the live path (LOGSUBS2.LogContact).

   aContest IS THE QSO'S CONTEST (Q98 S1): "not an X-QSO" is QSOIsXQSO, so
   an off-band or off-mode QSO counts nowhere. nil is a classless contest,
   which credits every band and mode.

   SINCE LOG SCHEMA 10 THIS JUDGES: it asks the contest's rule now. Where a
   QSO is being logged (LOGSUBS2.LogContact) that is right; a STORED row is
   asked through uContestRegistry.StoredQSOCountsTowardTotals, which reads the
   rule as it was stamped. nil asks no rule, so (nil, x) is the operator's
   flag alone -- the loader's contest-blind test. *)
function QSOCountsTowardTotals(aContest: TContestBase;
                               const aQso: ContestExchange): boolean;

(* A RECORD THAT CAN COUNT AT ALL: a QSO record (rkQSO), not deleted, with a
   band and a mode. The first half of both QSOCountsTowardTotals and
   uContestRegistry.StoredQSOCountsTowardTotals, which differ only in how they
   ask "is it an X-QSO". *)
function QSORecordCanCount(const aQso: ContestExchange): boolean;

(* OUR SIDE OF ONE LOGGED QSO'S EXCHANGE -- log schema 3, stage 4: the session's
   values (aSession) with the QSO's own recorded station laid over them.

   A ROW THAT RECORDED NO STATION (aFacts never captured) is aSession, exactly
   as before (ruling A). One that did takes its grid, section and park; its
   zone of the kind the contest sends (aZoneSent, from SentZoneKindOfQSO: the
   ITU zone, the CQ zone, or -- szkStatedMyZone, a licence year -- none: the
   session's sent text, the year, stays); and its state ONLY when aSessionSendsMyState -- the session sends MY
   STATE itself in that slot, where a contest that sends something else there
   (the Cup of the RF sends the grid) keeps it. Since log schema 9 it also
   takes its name, FD class, check, precedence, FOC number and postal code --
   they were the session's until then, on the premise that they "do not
   change within a log", and a precedence corrected after logging rewrote
   every earlier Sweepstakes QSO's sent line.

   A ZONE THAT IS THE SAME NUMBER KEEPS THE SESSION'S TEXT: the record holds a
   number, so a stated '05' would otherwise come back '5'.

   THE LICENCE YEAR IS THE ROW'S (issue 300, log schema 8). For a contest that
   sends a year (aYearKind not rykNone) the zone slot carries the year THIS
   QSO SENT, formatted by the kind (SentYearTextOfFacts), and never the
   contest's current year:
      the row holds a year (year_sent)          that year -- a PEER'S row
                                                holds the year THE PEER sent
                                                (protocol 4 carries it), so
                                                it exports the peer's year
      a row logged, edited or imported here     '' -- it sent none
      that holds none
      a PEER'S row ('assumed') that holds none  the session's, as before
                                                schema 8: a row caught up from
                                                a protocol-3 era server log,
                                                or received from a station
                                                that sent none, stores NULL
                                                (nothing invented) and the
                                                export keeps sending what it
                                                always did -- ruling D's
                                                assumption, at read time
      a row that never captured a station       the session's, as ruling A
   aYearKind defaults to rykNone: a caller that asks only for the grid, or a
   contest that sends no year, sees no change. *)
function MyStationExchangeOfQSO(const aSession: TMyStationExchange;
                                const aFacts: TQsoMyFacts;
                                aSessionSendsMyState: boolean;
                                aZoneSent: TSentZoneKind;
                                aYearKind: TReceivedYearKind = rykNone): TMyStationExchange;

(* WHICH ZONE A LOGGED QSO OF aContest SENDS -- the one rule (2026-11-12):

      the slot holds a licence year      szkStatedMyZone (the European HF
      (ContestMyZoneIsAStationZone)      Championship's and KVP's year, MY
                                         LICENSE YEAR)
      a zone multiplier of ITU zones,    szkITUZone
      or a session in ITU zone mode
      anything else                      szkCQZone

   The last two rows are the rule PostUnit wrote inline before 2026-11-12,
   unchanged; only the first is new.

   aContest is the object that holds the station (JIDX's zone list depends on
   the entrant); nil is a classless contest, which sends a station zone.
   PostUnit.CurrentMyStationExchange asks it for every export. *)
function SentZoneKindOfQSO(aContest: TContestBase;
                           aZoneMode: ZoneModeType): TSentZoneKind;

(* A CONTACT BEING LOGGED OR IMPORTED: what the contest can tell about the other
   station (DescribeWorkedStation) fills the fields still blank. What the
   station sent, the operator typed or the file said is never replaced. *)
procedure CompleteReceivedContact(aContest: TContestBase; var aQso: ContestExchange);

(* A CONTACT WHOSE EXCHANGE WAS EDITED: a field that is blank, or holds what the
   old exchange told, follows what the new one tells. Any other value was given
   by the station or corrected by hand, and stands, as does a field this edit
   changed itself. An edit that leaves the exchange alone changes nothing. *)
procedure RecompleteReceivedContact(aContest: TContestBase; const aBefore: ContestExchange;
                                    var aAfter: ContestExchange);

(* DOES aContest's MY ZONE HOLD A STATION ZONE? -- see
   TContestBase.MyZoneIsAStationZone. nil answers True. *)
function ContestMyZoneIsAStationZone(aContest: TContestBase): boolean;

(* WHAT A ROVER'S QSO SENT IN THE STATE SLOT -- issues 133 and 87, log schema
   12. aRoverQTH is the record's ceRoverQTH: the place the station roved from
   for THIS QSO. Non-empty, it is the sent location (a Hawaii district, a
   county), in place of the session's or the row's MY STATE -- the district
   goes in the sent exchange (NY4I, 2026-11-19), never in my_state. Empty
   (every QSO not sent while roving) leaves aMy exactly as it was. *)
function MyStationExchangeWithRoverPlace(const aMy: TMyStationExchange;
                                         const aRoverQTH: string): TMyStationExchange;

(* THE CLUB MEMBER NUMBER A SESSION SENDS -- the PCC, Arktika Spring and the
   Marconi Club QSO Party (2026-12-10, MY MEMBER NO out of MY STATE). MY
   MEMBER NO when it was stated for THIS contest; else MY STATE when it was
   stated for this contest -- a contest database made before MY MEMBER NO
   held the number there; else ''. The station's everyday MY STATE and MY
   MEMBER NO are never the answer: an everyday state is no member number, and
   a number belongs to one club. The caller applies its own contest's rule to
   the answer (IsMemberNumber, all digits, non-empty). *)
function StationClubMemberNumber(const aStation: TStationContext): string;

(* THE CLUB MEMBER NUMBER ONE EXCHANGE SENDS -- a session's
   (PostUnit.CurrentMyStationExchange) or a logged row's
   (MyStationExchangeOfQSO): MyMemberNo, else MyState. A row before schema 15,
   and any row of a contest database made before MY MEMBER NO, holds the
   number in my_state; the session's MyState is its SentState, which the
   three contests' DescribeSession set to the number or ''. The caller applies
   its own contest's rule to the answer. *)
function SentClubMemberNumber(const aMy: TMyStationExchange): string;

(* THE CLUB MEMBER NUMBER ONE LOGGED ROW SENT, from the row alone -- the
   shared half of TContestBase.ADIFMySpecialInterest: my_member_no, else
   my_state where aContest.MyStateIsASubdivision says it is no place. *)
function ClubMemberNumberOfFacts(aContest: TContestBase;
                                 const aFacts: TQsoMyFacts): string;

(* aMy WITH aState IN THE STATE SLOT -- so a contest hands its member number
   (or '' for the serial) to the shared state-or-serial export helpers, which
   read MyState. *)
function MyStationExchangeWithState(const aMy: TMyStationExchange;
                                    const aState: string): TMyStationExchange;

(* aQso EARNS NO MULTIPLIER: its four flags -- domestic, DX, prefix, zone --
   cleared. The one statement of "no multiplier on this record", for the
   three engine sites that said it in four assignments: LOGDUPE.SetMultFlags
   (before it decides the flags), the rescore's actClearMults and its X-QSO
   arm (MainUnit.tUpdateLog, through ClearXQSOScoring). *)
procedure ClearMultiplierFlags(var aQso: ContestExchange);

(* WHAT A RESCORED X-QSO KEEPS OF ITS SCORING: nothing (Q51, NY4I: "x-qso
   never counts as worked ... simply so we do not leave it out of the log").
   Its points 0, no dupe mark and no multiplier flag.

   THE FLAGS ARE THE FINDING (CONTEST_OWNERSHIP_DESIGN.md 8.2v): the rescore
   zeroed the points and the dupe and left the stored flags as they were, so
   every reader of a record's DXMult/ZoneMult -- LOGDUPE.StoredMultiplierFlagCount
   (the UDP fields, the hourly report), the score-posting fields -- could report a multiplier
   for a flagged X-QSO. The record keeps everything else, the QTH it was
   worked with included. *)
procedure ClearXQSOScoring(var aQso: ContestExchange);

(* THE MODE A BONUS IS COUNTED IN: FM is phone, as the engine's totals count
   it; every other mode is itself. *)
function BonusModeOf(aMode: ModeType): ModeType;

(* THE CONTEST YEAR OF A LOG -- Q35 (NY4I, 2026-10-16: "you have to handle
   reviewing an old contest as you need to know which list of counties to
   use"). The ONE statement of it, for any rule that changes from year to
   year; Idaho's dormant-county table is the first reader.

      1. aTotals.LogStartTime's year, when the log records a start;
      2. else the year of the EARLIEST dated QSO in aView;
      3. else 0 -- the log says nothing about its year (no start, and no QSO
         with a date). A caller treats 0 as "unknown" and reports it.

   NEVER THE CLOCK: "a logged QSO reads its record", so the answer is the
   same live, after a reload, a rescore or an /EXPORT, and in 2029.

   THE EARLIEST, NOT THE FIRST IN LOG ORDER: an import or a merge can put an
   older QSO after a newer one, and the contest started with the older. For
   an ordinary log the two are the same QSO. A QSO with no date (tree.pas
   writes a zero month and day for "no time") is skipped. *)
function LogContestYear(const aTotals: TScoreTotals; aView: TLoggedQSOView): integer;

implementation

uses
   utils_text,
   SysUtils,
   (* RegexMatches -- StartUpFieldValueAccepted. *)
   uRegex,
   (* RaiseContestNotStated -- the base's answer to a fact every contest must
      state itself (LogColumns, DefaultCategoryMode, ContestSpecificValues).
      A leaf: SysUtils only. *)
   uContestNotStated,
   (* ContestId -- the contest's stored name, which the name fallbacks
      answer (Q108 S2). *)
   uContestRegistry,
   (* TC_IMPROPERTRANSMITTERCOUNT -- the one message that is NOT contest
      specific: every class-carrying contest counts transmitters the same way. *)
   uTR4WStrings,
   (* SExchangeGridRequired -- RequireReceivedGrid's refusal (Q115). *)
   uAppStrings,
   (* CheckCountAndLetterClass -- the class rule ValidateCountAndLetterClass
      reports. A leaf. *)
   uStationFieldCheck,
   (* THE SHARED EXCHANGE ARMS the base's export defaults call -- M4. Both
      units name this one in their interface for the record types, so the
      reference back is from the implementation, which Pascal allows. They
      name no contest, and depend on VC, SysUtils and Log4D only. *)
   uCabrilloExchange,
   (* The Error a contest with no Cabrillo layout logs (Issue #1043). *)
   Log4D,
   (* FormatCabrilloMode -- the base's Cabrillo mode column (M9a). A leaf: VC
      and SysUtils only. *)
   uCabrilloFormat,
   (* CollapseWhitespace, RSTSentText. A leaf: VC, SysUtils and StrUtils
      only. *)
   uCanonicalExchange,
   (* ExchangeFieldsNone -- the base's received-exchange field list (M11
      S9a). A leaf: VC and SysUtils only. *)
   uExchangeFields,
   (* ResolveSRXString -- the received-exchange half of the ADIF SRX_STRING
      the base's FormatADIFReceivedExchange writes (M5b). The Field Day
      classes already reach uADIF the same way, from their implementation.
      And ExchangeFromSRXString -- the imported year (ApplyImportedReceivedYear,
      issue 298). *)
   uADIF;

var
   logger: TLogLogger;

function ContestIdList(const aIds: array of string): TContestIdList;
var
   i: integer;
begin
   Result := nil;
   SetLength(Result, Length(aIds));
   for i := 0 to High(aIds) do
      begin
      Result[i] := aIds[i];
      end;
end;

constructor TContestBase.Create(aContest: TContestHandle);
begin
   inherited Create;
   FContest := aContest;
   FId := ContestId(aContest);
end;

procedure TContestBase.SetStation(const aStation: TStationContext);
begin
   FStation := aStation;
   FHasStation := True;
end;

function TContestBase.IsContestOfQso(const aQso: ContestExchange): boolean;
begin
   Result := FContest = aQso.ceContest;
end;

function TContestBase.GetDisplayName: string;
begin
   Result := FId;
end;

(* NOT YET STATED -- see the declaration. *)
function TContestBase.GetSchedule: string;
begin
   Result := '';
end;

(* NOTHING ADDED -- see the declaration. *)
function TContestBase.LogNameDetail(const aMyPark: string): string;
begin
   Result := '';
end;

(* ONE RUNNING PER DATE -- see the declaration. *)
function TContestBase.LogNameSessionStart(const aNowUTC: TDateTime;
                                          out aStartUTC: TDateTime): boolean;
begin
   aStartUTC := 0;
   Result := False;
end;

(* THE NEUTRAL DEFAULTS -- M10 S6, 2026-10-14.

   No getter below reads ContestsArray, ContestsBooleanArray or QSOParties.
   Each answers a constant, and the constants ARE DUMMYCONTEST's row: blank
   names (so the enum's spelling, which is what the old two-step gave for a
   blank field), no calendar ids, no e-mail, no domestic file,
   NoInitialExchange, NoDomesticMults, P 0, UnknownExchange, a flag word
   of 0 (the row's NoDXMults and NoZoneMults went with their kinds at
   M11 S4 and S5). DUMMYCONTEST -- the one contest with no class
   -- therefore answers exactly what it did, and every registered contest
   states its own values (M10 S5); Test_MovedRowValuesStillMatchTheArray
   holds each class to its row until plan S8 deletes the tables. *)

function TContestBase.GetCabrilloName: string;
begin
   (* The enum's spelling -- what PostUnit wrote for a blank CABName, and
      DUMMYCONTEST's is blank. See the note on the declaration. *)
   Result := FId;
end;

function TContestBase.GetADIFContestId: string;
begin
   (* The same default as CabrilloName -- see the note on the declaration. *)
   Result := FId;
end;

function TContestBase.GetFormerADIFContestIds: TContestIdList;
begin
   (* No former ids. ContestsArray has no column for them and must not grow
      one -- the array is being retired, not extended. nil IS the empty
      dynamic array; SetLength on an unassigned result draws a warning. *)
   Result := nil;
end;

function TContestBase.GetWA7BNMId: integer;
begin
   (* No calendar entry: 0 disables the calendar menu item. *)
   Result := 0;
end;

function TContestBase.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestBase.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestBase.GetFriendlyName: string;
begin
   (* Same default as CabrilloName: the array's own note said "If blank, use
      ContestTypeSA[ct]". *)
   Result := FId;
end;

function TContestBase.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestBase.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestBase.GetExchangeKind: ExchangeType;
begin
   Result := UnknownExchange;
end;

function TContestBase.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   (* Nothing -- see the declaration. *)
   Result := ExchangeFieldsNone;
end;

function TContestBase.GetIsUSQSOParty: boolean;
begin
   (* The row's P was 0: not a QSO party. *)
   Result := False;
end;

function TContestBase.GetHostState: string;
begin
   (* No host: every party states its own (M10 S5). *)
   Result := '';
end;

function TContestBase.GetCabrilloQSOLineFormat: string;
begin
   Result := CabrilloQSOLineFormatDefault;
end;

function TContestBase.GetCabrilloCallWidth: integer;
begin
   Result := CabrilloCallWidthDefault;
end;

function TContestBase.GetCabrilloDefaultTransmitter: string;
begin
   Result := '';
end;

function TContestBase.GetCabrilloUsesEmailTag: boolean;
begin
   Result := False;
end;

function TContestBase.GetFlags: TContestFlags;
begin
   (* The empty set -- DUMMYCONTEST's word is 0. Every registered contest
      states its own set (M10 S5). *)
   Result := [];
end;

function TContestBase.GetQSOByBand: boolean;
begin
   Result := cfQSOByBand in Flags;
end;

function TContestBase.GetQSOByMode: boolean;
begin
   Result := cfQSOByMode in Flags;
end;

function TContestBase.GetMultByBand: boolean;
begin
   Result := cfMultByBand in Flags;
end;

function TContestBase.GetMultByMode: boolean;
begin
   Result := cfMultByMode in Flags;
end;

function TContestBase.GetVHFBandsEnabled: boolean;
begin
   Result := cfVHFBandsEnabled in Flags;
end;

function TContestBase.GetCountsDomesticCountries: boolean;
begin
   Result := cfCountsDomesticCountries in Flags;
end;

function TContestBase.GetZoneMode: ZoneModeType;
begin
   (* See the declaration: the member present means CQ zones, absent ITU. *)
   if cfCQZoneMode in Flags then
      begin
      Result := CQZoneMode;
      end
   else
      begin
      Result := ITUZoneMode;
      end;
end;

function TContestBase.GetRTCCapable: boolean;
begin
   Result := cfRTCCapable in Flags;
end;

function TContestBase.GetInStateDomesticFileName: string;
begin
   (* Not a QSO party: no in-state file. Every party states its own. *)
   Result := '';
end;

function TContestBase.ValidateQTHCount(aCount: integer;
                                      out aErrorMessage: string): boolean;
begin
   (* NO OPINION, AND THAT IS THE WHOLE IMPLEMENTATION. See the declaration:
      accepting every count is an exact statement of what TR4W does for every
      contest, so a contest joining the factory cannot tighten this by
      inheriting something. A limit has to be stated to exist. *)
   aErrorMessage := '';
   Result := True;
end;

function CountyLineCountAllowed(aCount: integer;
                                aMaxCounties: integer;
                                out aErrorMessage: string): boolean;
begin
   aErrorMessage := '';
   Result := (aCount <= 1) or (aCount <= aMaxCounties);
   if not Result then
      begin
      aErrorMessage := Format(TC_TOOMANYCOUNTIES, [aMaxCounties]);
      end;
end;

function ContestCreditsBand(aContest: TContestBase; aBand: BandType): boolean;
begin
   if aContest = nil then
      begin
      Result := True;
      end
   else
      begin
      Result := aContest.UsesBand(aBand);
      end;
end;

function ContestCreditsMode(aContest: TContestBase; aMode: ModeType;
                            aExtMode: ExtendedModeType): boolean;
begin
   if aContest = nil then
      begin
      Result := True;
      end
   else
      begin
      Result := aContest.UsesMode(aMode, aExtMode);
      end;
end;

function ContestCreditsModeKey(aContest: TContestBase; aMode: ModeType): boolean;
begin
   if (aMode = Both) or (aMode = NoMode) then
      begin
      Result := True;
      end
   else
      begin
      Result := ContestCreditsMode(aContest, aMode, eNoMode);
      end;
end;

function CreditedBands(aContest: TContestBase; aBandMask: Cardinal): Cardinal;
var
   b: BandType;
begin
   Result := aBandMask;
   for b := Low(BandType) to BandLight do
      begin
      if not ContestCreditsBand(aContest, b) then
         begin
         Result := Result and not (Cardinal(1) shl Ord(b));
         end;
      end;
end;

function SpreadAllBandsNeed(aContest: TContestBase; aBandMask: Cardinal): Cardinal;
begin
   if (aBandMask and (Cardinal(1) shl Ord(AllBands))) <> 0 then
      begin
      Result := CreditedBands(aContest, $FFFFFFFF);
      end
   else
      begin
      Result := 0;
      end;
end;

function Make3830Column(const aTitle: string;
                        aKinds: TRemainingMultiplierKinds): T3830MultiplierColumn;
begin
   Result.Title := aTitle;
   Result.Kinds := aKinds;
end;

function ContestCountsMultiplier(aContest: TContestBase; const aQso: ContestExchange;
                                 aKind: RemainingMultiplierType): boolean;
begin
   if aContest = nil then
      begin
      Result := True;
      end
   else
      begin
      Result := aContest.CountsAsMultiplier(aQso, aKind);
      end;
end;

function ContestCreditsWorkedStation(aContest: TContestBase;
                                     const aQso: ContestExchange): boolean;
begin
   if aContest = nil then
      begin
      Result := True;
      end
   else
      begin
      Result := aContest.CreditsWorkedStation(aQso);
      end;
end;

function HostAreaRuleCredits(aEntrantInHostArea: boolean;
                             const aWorkedQTH: string;
                             aIsHostQTH: TDomesticQTHTest): boolean;
begin
   if aEntrantInHostArea then
      begin
      Result := True;
      end
   else if Assigned(aIsHostQTH) then
      begin
      Result := aIsHostQTH(aWorkedQTH);
      end
   else
      begin
      Result := False;
      end;
end;

function DomesticMultiplierIsDX(const aMultiplier: string): boolean;
begin
   (* UnicodeSameText, not SameText: SysUtils' SameText takes AnsiString, and
      `string` is UnicodeString here -- the registry's compare for the same
      reason. *)
   Result := UnicodeSameText(aMultiplier, 'DX');
end;

function DomesticMultiplierIsHostState(const aMultiplier: string;
                                       const aHostState: string): boolean;
begin
   Result := (Trim(aHostState) <> '') and
             UnicodeSameText(Trim(aMultiplier), Trim(aHostState));
end;

procedure RefuseReceivedWord(const aSession: TReceivedExchangeSession;
                             const aWord: string;
                             const aMessage: string;
                             out aErrorMessage: string);
begin
   aErrorMessage := aMessage;
   if Assigned(aSession.MarkRefusedWord) then
      begin
      aSession.MarkRefusedWord(aWord);
      end;
end;

function DigitalSubmodeAllowed(aExtMode: ExtendedModeType;
                               const aAllowed: TExtendedModeSet): boolean;
begin
   Result := (aExtMode in [eNoMode, eData, eData_R, eData_FM]) or
             (aExtMode in aAllowed);
end;

function DigitalSubmodeIsRTTY(aExtMode: ExtendedModeType): boolean;
begin
   Result := (aExtMode in RTTY_SUBMODES) or
             (aExtMode in RTTY_UNRECORDED_SUBMODE);
end;

function CabrilloModeCreditedRTTYAsRY(aMode: ModeType;
                                      aExtMode: ExtendedModeType): string;
begin
   if (aMode = Digital) and
      DigitalSubmodeIsRTTY(aExtMode) then
      begin
      Result := 'RY';
      end
   else
      begin
      Result := FormatCabrilloMode(aMode, aExtMode, False);
      end;
end;

function ModeIsCWOrSSB(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   case aMode of
      CW:
         begin
         Result := True;
         end;
      Phone:
         begin
         Result := not (aExtMode in FM_SUBMODES);
         end;
      else
         begin
         Result := False;
         end;
      end;
end;

function ContestOpenNoticeOf(aContest: TContestBase; aCurrentYear: integer): string;
begin
   if aContest = nil then
      begin
      Result := '';
      end
   else
      begin
      Result := aContest.ContestOpenNotice(aCurrentYear);
      end;
end;

function ContestHostAreaRefusalText(aContest: TContestBase): string;
begin
   if aContest = nil then
      begin
      Result := '';
      end
   else
      begin
      Result := aContest.HostAreaRefusalText;
      end;
end;

function ContestDefaultCategoryMode(aContest: TContestBase): tCategoryMode;
begin
   if aContest = nil then
      begin
      Result := cmUNSET;
      end
   else
      begin
      Result := aContest.DefaultCategoryMode;
      end;
end;

procedure ContestDescribeReceivedExchangeShape(aContest: TContestBase;
                                               aShape: TExchangeShape);
begin
   aShape.Clear;
   if aContest <> nil then
      begin
      aContest.DescribeReceivedExchangeShape(aShape);
      end;
end;

function ContestPrefixMultiplierKey(aContest: TContestBase; const aQso: ContestExchange;
                                   out aKey: PrefixMultiplierString): boolean;
begin
   if aContest = nil then
      begin
      aKey := '';
      Result := False;
      end
   else
      begin
      Result := aContest.PrefixMultiplierKey(aQso, aKey);
      end;
end;

function ContestPrefixSheetKey(aContest: TContestBase;
                               const aQso: ContestExchange): PrefixMultiplierString;
begin
   if aContest = nil then
      begin
      Result := aQso.Prefix;
      end
   else
      begin
      Result := aContest.PrefixSheetKey(aQso);
      end;
end;

function ContestAdditionalDomesticMultiplierKey(aContest: TContestBase;
                                                const aQso: ContestExchange;
                                                out aKey: string): boolean;
begin
   aKey := '';
   if aContest = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := aContest.AdditionalDomesticMultiplierKey(aQso, aKey);
      end;
end;

function ContestMultiplierWeight(aContest: TContestBase;
                                 const aQso: ContestExchange;
                                 aKind: RemainingMultiplierType): integer;
begin
   Result := 1;
   if aContest <> nil then
      begin
      Result := aContest.MultiplierWeight(aQso, aKind);
      end;
   if Result < 1 then
      begin
      Result := 1;
      end;
end;

function ContestHasPrefixMultiplier(aContest: TContestBase): boolean;
begin
   if aContest = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := aContest.HasPrefixMultiplier;
      end;
end;

function ContestDXMultiplierKey(aContest: TContestBase; const aQso: ContestExchange;
                                out aKey: DXMultiplierString): boolean;
begin
   if aContest = nil then
      begin
      aKey := '';
      Result := False;
      end
   else
      begin
      Result := aContest.DXMultiplierKey(aQso, aKey);
      end;
end;

function ContestHasDXMultiplier(aContest: TContestBase): boolean;
begin
   if aContest = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := aContest.HasDXMultiplier;
      end;
end;

function ContestCountryMode(aContest: TContestBase): CountryModeType;
begin
   if aContest = nil then
      begin
      Result := CQCountryMode;
      end
   else
      begin
      Result := aContest.CountryMode;
      end;
end;

function ContestListsRemainingDXCountry(aContest: TContestBase;
                                        const aCountryID: DXMultiplierString;
                                        aContinent: ContinentType): boolean;
begin
   if aContest = nil then
      begin
      Result := True;
      end
   else
      begin
      Result := aContest.ListsRemainingDXCountry(aCountryID, aContinent);
      end;
end;

function ContestHasZoneMultiplier(aContest: TContestBase): boolean;
begin
   if aContest = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := aContest.HasZoneMultiplier;
      end;
end;

function ContestZoneMultiplierCount(aContest: TContestBase): integer;
begin
   if aContest = nil then
      begin
      Result := 0;
      end
   else
      begin
      Result := aContest.ZoneMultiplierCount;
      end;
end;

function ContestZoneMultiplierZones(aContest: TContestBase): TZoneMultiplierZones;
begin
   if aContest = nil then
      begin
      Result := zmzNotCQOrITU;
      end
   else
      begin
      Result := aContest.ZoneMultiplierZones;
      end;
end;

function ZoneTextSent(aZones: TZoneMultiplierZones;
                      aMyITUZone: TMyITUZoneQuery;
                      const aMyZoneText: string): string;
var
   ituZone: integer;
begin
   (* See the declaration. *)
   if (aZones = zmzITUZones) and
      Assigned(aMyITUZone)   then
      begin
      ituZone := aMyITUZone();
      if ituZone > 0 then
         begin
         Result := IntToStr(ituZone);
         Exit;
         end;
      end;
   Result := aMyZoneText;
end;

function ContestNumbersZonesFromZero(aContest: TContestBase): boolean;
begin
   if aContest = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := aContest.NumbersZonesFromZero;
      end;
end;

function ContestSentMultiplierKey(aContest: TContestBase; const aQso: ContestExchange;
                                  out aKey: integer): boolean;
begin
   aKey := 0;
   Result := (aContest <> nil)              and
             aContest.SentYearCountsAsWorked and
             aQso.YearSentKnown             and
             (aQso.YearSent < aContest.ZoneMultiplierCount);
   if Result then
      begin
      aKey := aQso.YearSent;
      end;
end;

function ContestZoneMultiplierKey(aContest: TContestBase; const aQso: ContestExchange;
                                  out aKey: integer): boolean;
var
   first: integer;
begin
   (* See the declaration. *)
   if (aContest <> nil) and (aContest.ReceivedYearKind <> rykNone) then
      begin
      (* THE YEAR, when it is a cell of the sheet. A four-digit year kind has
         no sheet of a hundred cells (no such contest counts one yet), so it
         answers no key rather than an index past the table. *)
      Result := TryLicenceYearOf(aQso, aKey) and
                (aKey >= 0)                   and
                (aKey < aContest.ZoneMultiplierCount);
      end
   else
      begin
      aKey := aQso.Zone;
      Result := aQso.Zone <> DUMMYZONE;
      if Result and (aContest <> nil) then
         begin
         first := 1;
         if aContest.NumbersZonesFromZero then
            begin
            first := 0;
            end;
         Result := (aKey >= first) and
                   (aKey < first + aContest.ZoneMultiplierCount);
         end;
      end;
   if not Result then
      begin
      aKey := DUMMYZONE;
      end;
end;

function ReceivedYearRange(aKind: TReceivedYearKind; aReferenceYear: integer;
                           out aLow, aHigh: integer): boolean;
begin
   (* See the declaration for the evidence behind each row. *)
   aLow := 0;
   aHigh := -1;
   case aKind of
      rykTwoDigitYear, rykYearsLicensed:
         begin
         aLow := 0;
         aHigh := 99;
         end;
      rykFourDigitYear:
         begin
         aLow := FOUR_DIGIT_YEAR_FLOOR;
         aHigh := aReferenceYear;
         end;
   end;
   Result := aLow <= aHigh;
end;

function ReferenceYearOfQSO(const aQso: ContestExchange): integer;
begin
   if (aQso.tSysTime.qtYear = 0)  and
      (aQso.tSysTime.qtMonth = 0) and
      (aQso.tSysTime.qtDay = 0)   then
      begin
      Result := LATEST_QSO_YEAR;
      end
   else
      begin
      Result := 2000 + aQso.tSysTime.qtYear;
      end;
end;

(* See the declaration. EUHFC rule 5: "17 means 2017". *)
function ReceivedYearDigits(aKind: TReceivedYearKind;
                            out aFewest, aMost: integer): boolean;
begin
   aFewest := 0;
   aMost := -1;
   case aKind of
      rykTwoDigitYear, rykYearsLicensed:
         begin
         aFewest := 1;
         aMost := 2;
         end;
      rykFourDigitYear:
         begin
         aFewest := 4;
         aMost := 4;
         end;
   end;
   Result := aFewest <= aMost;
end;

function ReceivedYearFromWord(aKind: TReceivedYearKind; const aWord: string;
                              aReferenceYear: integer; out aYear: integer): boolean;
var
   fewest, most, low, high, value, i: integer;
begin
   aYear := NO_RECEIVED_YEAR;
   Result := False;
   if not ReceivedYearDigits(aKind, fewest, most) then
      begin
      Exit;
      end;
   if (Length(aWord) < fewest) or (Length(aWord) > most) then
      begin
      Exit;
      end;
   value := 0;
   for i := 1 to Length(aWord) do
      begin
      if (aWord[i] < '0') or (aWord[i] > '9') then
         begin
         Exit;
         end;
      value := value * 10 + (Ord(aWord[i]) - Ord('0'));
      end;
   if not ReceivedYearRange(aKind, aReferenceYear, low, high) then
      begin
      Exit;
      end;
   if (value < low) or (value > high) then
      begin
      Exit;
      end;
   aYear := value;
   Result := True;
end;

function ReceivedYearText(aKind: TReceivedYearKind; aYear: integer): string;
begin
   if (aKind = rykNone) or (aYear < 0) then
      begin
      Result := '';
      end
   else if (aKind = rykTwoDigitYear) and (aYear < 10) then
      begin
      Result := '0' + IntToStr(aYear);
      end
   else
      begin
      Result := IntToStr(aYear);
      end;
end;

(* The digits of aText as a number, or -1: all of 1..4 of them, nothing else. *)
function LicenseYearDigits(const aText: string): integer;
var
   i: integer;
begin
   Result := -1;
   if (aText = '') or (Length(aText) > 4) then
      begin
      Exit;
      end;
   Result := 0;
   for i := 1 to Length(aText) do
      begin
      if (aText[i] < '0') or (aText[i] > '9') then
         begin
         Result := -1;
         Exit;
         end;
      Result := Result * 10 + (Ord(aText[i]) - Ord('0'));
      end;
end;

function LicenseYearValue(const aText: string; aCurrentYear: integer;
                          out aYear: integer): boolean;
var
   text: string;
   n: integer;
begin
   (* See the declaration. *)
   aYear := NO_RECEIVED_YEAR;
   Result := False;
   text := Trim(aText);
   n := LicenseYearDigits(text);
   if (n < 0) or (Length(text) = 3) then
      begin
      Exit;
      end;
   if Length(text) = 4 then
      begin
      if n < FOUR_DIGIT_YEAR_FLOOR then
         begin
         Exit;
         end;
      aYear := n;
      end
   else if (aCurrentYear > 0) and (n <= aCurrentYear mod 100) then
      begin
      aYear := (aCurrentYear div 100) * 100 + n;
      end
   else
      begin
      aYear := 1900 + n;
      end;
   Result := True;
end;

function SentLicenseYearValue(aKind: TReceivedYearKind; const aSetting: string;
                              aCurrentYear: integer; out aValue: integer): boolean;
var
   text: string;
   n, year: integer;
begin
   (* See the declaration. *)
   aValue := NO_RECEIVED_YEAR;
   text := Trim(aSetting);
   case aKind of
      rykTwoDigitYear:
         begin
         if LicenseYearValue(text, aCurrentYear, year) then
            begin
            aValue := year mod 100;
            end;
         end;
      rykFourDigitYear:
         begin
         if LicenseYearValue(text, aCurrentYear, year) then
            begin
            aValue := year;
            end;
         end;
      rykYearsLicensed:
         begin
         n := LicenseYearDigits(text);
         if (n >= 0) and (Length(text) <= 2) then
            begin
            aValue := n;
            end
         else if (aCurrentYear > 0) and LicenseYearValue(text, aCurrentYear, year) then
            begin
            n := aCurrentYear - year;
            if (n >= 0) and (n <= 99) then
               begin
               aValue := n;
               end;
            end;
         end;
   end;
   Result := aValue <> NO_RECEIVED_YEAR;
end;

function SentLicenseYearText(aKind: TReceivedYearKind; const aSetting: string;
                             aCurrentYear: integer): string;
var
   value: integer;
begin
   (* See the declaration: the value, formatted -- one rule, two shapes. *)
   Result := '';
   if SentLicenseYearValue(aKind, aSetting, aCurrentYear, value) then
      begin
      Result := ReceivedYearText(aKind, value);
      end;
end;

function SentYearTextOfFacts(aKind: TReceivedYearKind; const aFacts: TQsoMyFacts): string;
begin
   (* See the declaration. ReceivedYearText answers '' for rykNone. *)
   Result := '';
   if aFacts.YearSentKnown then
      begin
      Result := ReceivedYearText(aKind, aFacts.YearSent);
      end;
end;

function TryLicenceYearOf(const aQso: ContestExchange; out aYear: integer): boolean;
begin
   (* See the declaration: the field, else the zone slot where the migration
      would have copied it, else none. *)
   if aQso.RcvdYearKnown then
      begin
      aYear := aQso.RcvdYear;
      Result := True;
      end
   else if aQso.Zone <> DUMMYZONE then
      begin
      aYear := aQso.Zone;
      Result := True;
      end
   else
      begin
      aYear := NO_RECEIVED_YEAR;
      Result := False;
      end;
end;

function LicenceYearOf(const aQso: ContestExchange): integer;
begin
   if not TryLicenceYearOf(aQso, Result) then
      begin
      Result := NO_RECEIVED_YEAR;
      end;
end;

function ReceivedYearTextOf(aKind: TReceivedYearKind; const aQso: ContestExchange): string;
begin
   (* See the declaration. ReceivedYearText answers '' for rykNone and for
      NO_RECEIVED_YEAR, so no case is written twice. *)
   if aKind = rykNone then
      begin
      Result := '';
      end
   else
      begin
      Result := ReceivedYearText(aKind, LicenceYearOf(aQso));
      end;
end;

function ReceivedNumberTextOf(const aQso: ContestExchange): string;
begin
   (* See the declaration. *)
   if (aQso.NumberReceived = -1) or
      (aQso.RcvdITURegion <> 0)  then
      begin
      Result := '';
      end
   else
      begin
      Result := IntToStr(aQso.NumberReceived);
      end;
end;

function TryReceivedZoneOrYear(aKind: TReceivedYearKind; const aQso: ContestExchange;
                               out aValue: integer): boolean;
begin
   (* See the declaration. *)
   if aKind <> rykNone then
      begin
      Result := TryLicenceYearOf(aQso, aValue);
      end
   else if aQso.Zone <> DUMMYZONE then
      begin
      aValue := aQso.Zone;
      Result := True;
      end
   else
      begin
      aValue := 0;
      Result := False;
      end;
end;

function RSTAndReceivedYearText(const aRST: string; aKind: TReceivedYearKind;
                                const aQso: ContestExchange): string;
var
   year: string;
begin
   (* See the declaration. *)
   year := ReceivedYearTextOf(aKind, aQso);
   if year = '' then
      begin
      Result := aRST;
      end
   else
      begin
      Result := aRST + ' ' + year;
      end;
end;

procedure StoreLicenceYear(var aQso: ContestExchange; aYear: integer);
begin
   (* See the declaration. The field only: the multiplier sheet reads it
      through ContestZoneMultiplierKey since stage 4. *)
   aQso.RcvdYear := Word(aYear);
   aQso.RcvdYearKnown := True;
end;

procedure StoreSentLicenceYear(var aQso: ContestExchange; aKnown: boolean;
                               aYear: integer);
begin
   (* See the declaration. The range is checked, not cast: Word(70000) would
      wrap into a plausible-looking year. *)
   if aKnown and (aYear >= 0) and (aYear <= High(Word)) then
      begin
      aQso.YearSent := Word(aYear);
      aQso.YearSentKnown := True;
      end
   else
      begin
      aQso.YearSent := 0;
      aQso.YearSentKnown := False;
      end;
end;

procedure ClearLicenceYear(var aQso: ContestExchange);
begin
   aQso.RcvdYear := 0;
   aQso.RcvdYearKnown := False;
   aQso.Zone := DUMMYZONE;
end;

function ApplyEditedReceivedYear(aKind: TReceivedYearKind; const aText: string;
                                 var aQso: ContestExchange): boolean;
var
   entry: string;
   year: integer;
begin
   (* See the declaration. *)
   entry := Trim(aText);
   if entry = '' then
      begin
      ClearLicenceYear(aQso);
      Result := True;
      Exit;
      end;
   Result := ReceivedYearFromWord(aKind, entry, ReferenceYearOfQSO(aQso), year);
   if Result then
      begin
      StoreLicenceYear(aQso, year);
      end;
end;

procedure ApplyImportedReceivedYear(aKind: TReceivedYearKind; const aSRX: string;
                                    var aQso: ContestExchange);
var
   received: string;
   year: integer;
   reference: integer;
begin
   (* See the declaration. The received exchange first: one word after the
      RST, and a year of the kind. *)
   reference := ReferenceYearOfQSO(aQso);
   received := ExchangeFromSRXString(aSRX, aQso.RSTReceived);
   if (Pos(' ', received) = 0) and
      ReceivedYearFromWord(aKind, received, reference, year) then
      begin
      StoreLicenceYear(aQso, year);
      Exit;
      end;

   (* Else what a CQZ or ITUZ tag left in the zone slot -- the import's only
      carrier of the year before the field existed. *)
   if (aQso.Zone <> DUMMYZONE) and
      ReceivedYearFromWord(aKind, IntToStr(aQso.Zone), reference, year) then
      begin
      StoreLicenceYear(aQso, year);
      Exit;
      end;

   ClearLicenceYear(aQso);
end;

procedure ApplyImportedSentYear(aKind: TReceivedYearKind; const aSTX: string;
                                const aQso: ContestExchange;
                                aFallbackKnown: boolean; aFallback: integer;
                                var aFacts: TQsoMyFacts);
var
   sent: string;
   year: integer;
begin
   (* See the declaration. *)
   if aKind = rykNone then
      begin
      SetFactsYearSent(aFacts, False, 0);
      Exit;
      end;
   sent := ExchangeFromSRXString(aSTX, aQso.RSTSent);
   if (sent <> '') and (Pos(' ', sent) = 0) and
      ReceivedYearFromWord(aKind, sent, ReferenceYearOfQSO(aQso), year) then
      begin
      SetFactsYearSent(aFacts, True, year);
      Exit;
      end;
   SetFactsYearSent(aFacts, aFallbackKnown, aFallback);
end;

function ApplyEditedSentYear(aKind: TReceivedYearKind; const aText: string;
                             const aQso: ContestExchange;
                             var aFacts: TQsoMyFacts): boolean;
var
   text: string;
   year: integer;
begin
   (* See the declaration. *)
   Result := True;
   if aKind = rykNone then
      begin
      Exit;
      end;
   text := Trim(aText);
   if text = '' then
      begin
      SetFactsYearSent(aFacts, False, 0);
      Exit;
      end;
   Result := ReceivedYearFromWord(aKind, text, ReferenceYearOfQSO(aQso), year);
   if Result then
      begin
      SetFactsYearSent(aFacts, True, year);
      end;
end;

function ContestReceivedYearKind(aContest: TContestBase): TReceivedYearKind;
begin
   if aContest = nil then
      begin
      Result := rykNone;
      end
   else
      begin
      Result := aContest.ReceivedYearKind;
      end;
end;

const
   NEW_CONTEST_FIELD_FACT: array[TNewContestField] of TStationFact = (
      sfCheck,        (* ncfMyCheck *)
      sfFdClass,      (* ncfMyFDClass *)
      sfGrid,         (* ncfMyGrid *)
      sfFocNumber,    (* ncfMyFOC *)
      sfIota,         (* ncfMyIOTA *)
      sfName,         (* ncfMyName *)
      sfPark,         (* ncfMyPark *)
      sfPrec,         (* ncfMyPrec *)
      sfState,        (* ncfMyQTH -- MY QTH is MY STATE's second name *)
      sfSection,      (* ncfMySection *)
      sfState,        (* ncfMyState *)
      sfZone,         (* ncfMyZone *)
      sfPostalCode,   (* ncfMyPostalCode *)
      sfLicenseYear,  (* ncfMyLicenseYear *)
      sfPrefecture,   (* ncfMyPrefecture *)
      sfPowerClass,   (* ncfMyPowerClass *)
      sfPowerClass,   (* ncfMyPower *)
      sfMemberNo,     (* ncfMyMemberNo *)
      sfBranchNumber); (* ncfMyBranchNumber *)

function StartUpFieldValueAccepted(const aPattern, aValue: string): boolean;
begin
   (* See the declaration. The pattern is wrapped in its own anchors, so a
      pattern written without ^ and $ still has to match the WHOLE value. *)
   if aPattern = '' then
      begin
      Result := True;
      Exit;
      end;
   Result := RegexMatches('^(' + aPattern + ')$', UpperCase(Trim(aValue)));
end;

function StationFactOfNewContestField(aField: TNewContestField): TStationFact;
begin
   Result := NEW_CONTEST_FIELD_FACT[aField];
end;

function ContestUsesStationFact(aContest: TContestBase; aFact: TStationFact): boolean;
var
   prompts: TNewContestPrompts;
   i: integer;

   function Asks(const aPrompt: TNewContestPrompt): boolean;
   begin
      Result := (aPrompt.Kind in [npkField, npkFieldWithComment]) and
                (NEW_CONTEST_FIELD_FACT[aPrompt.Field] = aFact);
   end;

begin
   (* See the declaration. *)
   Result := False;
   if aContest = nil then
      begin
      Exit;
      end;
   if (aFact = sfLicenseYear) and (aContest.ReceivedYearKind <> rykNone) then
      begin
      Result := True;
      Exit;
      end;

   prompts := TNewContestPrompts.Create;
   try
      aContest.DescribeNewContestPrompts(prompts);
      for i := 0 to prompts.ChoiceCount - 1 do
         begin
         if Asks(prompts.Choice(i)) then
            begin
            Result := True;
            Exit;
            end;
         end;
      for i := 0 to prompts.InsideCount - 1 do
         begin
         if Asks(prompts.Inside(i)) then
            begin
            Result := True;
            Exit;
            end;
         end;
   finally
      prompts.Free;
   end;
end;

function ContestDomesticMultiplierFromQTH(aContest: TContestBase;
                                          const aText: Str20;
                                          var aMultiplier: Str10;
                                          var aQTH: Str10;
                                          var aFound: boolean): TDomesticQTHAnswer;
begin
   if aContest = nil then
      begin
      Result := dqaLookUpDomesticFile;
      end
   else
      begin
      Result := aContest.DomesticMultiplierFromQTH(aText, aMultiplier, aQTH, aFound);
      end;
end;

function ContestDomesticMultiplierHint(aContest: TContestBase; const aText: Str14): string;
begin
   if aContest = nil then
      begin
      Result := string(aText);
      end
   else
      begin
      Result := aContest.DomesticMultiplierHint(aText);
      end;
end;

function ContestIsValidDomesticMultiplier(aContest: TContestBase; const aMultiplier: string): boolean;
begin
   if aContest = nil then
      begin
      Result := aMultiplier <> '';
      end
   else
      begin
      Result := aContest.IsValidDomesticMultiplier(aMultiplier);
      end;
end;

function ContestUnmappedHintIsTheMultiplier(aContest: TContestBase): boolean;
begin
   if aContest = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := aContest.UnmappedHintIsTheMultiplier;
      end;
end;

function ContestHasGridSquareMultiplier(aContest: TContestBase): boolean;
begin
   if aContest = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := aContest.HasGridSquareMultiplier;
      end;
end;

function ContestHasGridFieldMultiplier(aContest: TContestBase): boolean;
begin
   if aContest = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := aContest.HasGridFieldMultiplier;
      end;
end;

function ContestDomesticQTHReplacesDXMultiplier(aContest: TContestBase): boolean;
begin
   if aContest = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := aContest.DomesticQTHReplacesDXMultiplier;
      end;
end;

function ContestDomesticQTHIsNeverAGrid(aContest: TContestBase): boolean;
begin
   if aContest = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := aContest.DomesticQTHIsNeverAGrid;
      end;
end;

function ContestUsesDomesticFile(aContest: TContestBase): boolean;
begin
   if aContest = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := aContest.UsesDomesticFile;
      end;
end;

function ContestAllowsSelfSpotting(aContest: TContestBase): boolean;
begin
   if aContest = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := aContest.AllowsSelfSpotting;
      end;
end;

function ContestAllowsSelfSpottingIn(aContest: TContestBase;
                                     aAssisted: tCategoryAssisted;
                                     aOperator: tCategoryOperator;
                                     const aStationCategory: string): boolean;
begin
   if aContest = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := aContest.AllowsSelfSpottingIn(aAssisted, aOperator, aStationCategory);
      end;
end;

function ContestSelfSpotCategoryRefusal(aContest: TContestBase): string;
begin
   if aContest = nil then
      begin
      Result := '';
      end
   else
      begin
      Result := aContest.SelfSpotCategoryRefusal;
      end;
end;

function IsMobileOrPortableEntry(const aStationCategory: string): boolean;
begin
   Result := UnicodeSameText(Trim(aStationCategory), 'MOBILE') or
             UnicodeSameText(Trim(aStationCategory), 'PORTABLE');
end;

function ContestSelfSpotMinimumMinutes(aContest: TContestBase): integer;
begin
   if aContest = nil then
      begin
      Result := 0;
      end
   else
      begin
      Result := aContest.SelfSpotMinimumMinutes;
      end;
end;

function ContestHasDomesticMultiplier(aContest: TContestBase): boolean;
begin
   if aContest = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := aContest.HasDomesticMultiplier;
      end;
end;

function ContestChecksQTHAgainstDomesticFile(aContest: TContestBase): boolean;
begin
   if aContest = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := aContest.ChecksQTHAgainstDomesticFile;
      end;
end;

function ContestQTHIsAnARRLSection(aContest: TContestBase): boolean;
begin
   if aContest = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := UpperCase(aContest.DomesticFileName) = 'ARRLSECT';
      end;
end;

(* THE NEXT WORD OF aText FROM aPos, cut at blanks; '' when none is left.
   aPos moves past it. The one word cutter of an imported received text,
   shared by NonNumericWords and ImportDomesticQTH. *)
function NextBlankSeparatedWord(const aText: string; var aPos: integer): string;
var
   wordStart: integer;
begin
   while (aPos <= Length(aText)) and
         (aText[aPos] = ' ') do
      begin
      Inc(aPos);
      end;
   wordStart := aPos;
   while (aPos <= Length(aText)) and
         (aText[aPos] <> ' ') do
      begin
      Inc(aPos);
      end;
   Result := Copy(aText, wordStart, aPos - wordStart);
end;

(* STORE aCandidate's ENTRY when the session's lookup knows it WITH A NAME --
   known with no name, the 'XXX' wildcard, is no QTH to store. The one
   resolving step of ImportDomesticQTH and ImportDerivedDomesticQTH. The
   caller has checked that the lookup is assigned. *)
function StoredResolvedDomesticQTH(const aSession: TADIFImportSession;
                                   const aCandidate: string;
                                   var aExch: ContestExchange): boolean;
var
   domesticQTH: string;
   multiplier: string;
begin
   Result := aSession.ResolveDomesticQTH(aCandidate, domesticQTH, multiplier) and
             (domesticQTH <> '');
   if Result then
      begin
      aExch.DomesticQTH := ShortString(domesticQTH);
      aExch.DomMultQTH := ShortString(multiplier);
      end;
end;

procedure ImportDomesticQTH(const aSession: TADIFImportSession;
                            const aText: string;
                            var aExch: ContestExchange);
begin
   (* AN EXPLICIT FIELD: as written, unless the lookup knows it -- see the
      declaration. *)
   aExch.DomesticQTH := ShortString(aText);
   if Assigned(aSession.ResolveDomesticQTH) then
      begin
      StoredResolvedDomesticQTH(aSession, aText, aExch);
      end;
end;

procedure ImportDerivedDomesticQTH(const aSession: TADIFImportSession;
                                   const aText: string;
                                   var aExch: ContestExchange);
var
   candidates: string;
   word: string;
   position: integer;
begin
   (* NO LOOKUP, NO JUDGE: the text as written -- see the declaration. *)
   if not Assigned(aSession.ResolveDomesticQTH) then
      begin
      aExch.DomesticQTH := ShortString(aText);
      Exit;
      end;

   (* TYPED ENTRY'S RULE (review M5, 2026-11-16): a word of digits is never
      the QTH, and the QTH is the FIRST other word the lookup knows, in the
      order written. The words that are not numbers are asked WHOLE first,
      as the text was before M5, so a lookup that takes any text (a contest
      with no domestic multiplier) or a multi-word entry answers as it did.
      A text the lookup knows nothing of stores NO domestic QTH. *)
   aExch.DomesticQTH := '';
   candidates := NonNumericWords(aText);
   if candidates = '' then
      begin
      Exit;
      end;
   if StoredResolvedDomesticQTH(aSession, candidates, aExch) then
      begin
      Exit;
      end;
   position := 1;
   word := NextBlankSeparatedWord(candidates, position);
   while word <> '' do
      begin
      if StoredResolvedDomesticQTH(aSession, word, aExch) then
         begin
         Exit;
         end;
      word := NextBlankSeparatedWord(candidates, position);
      end;
end;

function ImportedReceivedText(const aTemps: TADIFRecordTemps;
                              const aExch: ContestExchange): string;
begin
   if aExch.QTHString <> '' then
      begin
      Result := string(aExch.QTHString);
      end
   else
      begin
      Result := ExchangeFromSRXString(aTemps.SRX_String, aExch.RSTReceived);
      end;
end;

function NonNumericWords(const aText: string): string;
var
   position: integer;
   word: string;
begin
   Result := '';
   position := 1;
   word := NextBlankSeparatedWord(aText, position);
   while word <> '' do
      begin
      if not StringIsAllNumbers(word) then
         begin
         if Result <> '' then
            begin
            Result := Result + ' ';
            end;
         Result := Result + word;
         end;
      word := NextBlankSeparatedWord(aText, position);
      end;
end;

function ImportDomesticQTHWords(const aTemps: TADIFRecordTemps;
                                const aSession: TADIFImportSession;
                                var aExch: ContestExchange;
                                out aReceived: string): boolean;
var
   qth: string;
begin
   aReceived := ImportedReceivedText(aTemps, aExch);
   qth := NonNumericWords(aReceived);
   Result := qth <> '';
   if Result then
      begin
      (* A QTH TAG is explicit; text from SRX_STRING is derived -- see the
         declaration. *)
      if aExch.QTHString <> '' then
         begin
         ImportDomesticQTH(aSession, qth, aExch);
         end
      else
         begin
         ImportDerivedDomesticQTH(aSession, qth, aExch);
         end;
      end;
end;

function ContestStripsRoverCountyFromCall(aContest: TContestBase): boolean;
begin
   if aContest = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := aContest.StripsRoverCountyFromCall;
      end;
end;

function ContestLogsSeveralQTHsFromOneEntry(aContest: TContestBase): boolean;
begin
   if aContest = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := aContest.LogsSeveralQTHsFromOneEntry;
      end;
end;

function ContestRefusesCallFromExchangeWord(aContest: TContestBase;
                                            const aWord: string;
                                            aIsDomesticQTH: TDomesticQTHTest;
                                            out aMessage: string): boolean;
begin
   aMessage := '';
   if aContest = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := aContest.RefusesCallFromExchangeWord(aWord, aIsDomesticQTH, aMessage);
      end;
end;

function ContestAcceptsBlankExchange(aContest: TContestBase): boolean;
begin
   if aContest = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := aContest.AcceptsBlankExchange;
      end;
end;

function ContestDupeKeyQualifier(aContest: TContestBase; const aQso: ContestExchange): string;
begin
   if aContest = nil then
      begin
      Result := '';
      end
   else
      begin
      Result := aContest.DupeKeyQualifier(aQso);
      end;
end;

function ContestDupeGroupBeforeExchange(aContest: TContestBase; aMode: ModeType;
                                        aExtMode: ExtendedModeType): string;
begin
   if aContest = nil then
      begin
      Result := '';
      end
   else
      begin
      Result := aContest.DupeGroupBeforeExchange(aMode, aExtMode);
      end;
end;

function ContestDupeModeOf(aContest: TContestBase; aMode: ModeType): ModeType;
begin
   if (aContest = nil) or (aMode = Both) or (aMode = NoMode) then
      begin
      Result := aMode;
      end
   else
      begin
      Result := aContest.DupeModeOf(aMode);
      end;
end;

function ContestMultiplierModeOf(aContest: TContestBase; aMode: ModeType): ModeType;
begin
   if (aContest = nil) or (aMode = Both) or (aMode = NoMode) then
      begin
      Result := aMode;
      end
   else
      begin
      Result := aContest.MultiplierModeOf(aMode);
      end;
end;

function ContestDupeKeyIncludesReceivedQTH(aContest: TContestBase): boolean;
begin
   if aContest = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := aContest.DupeKeyIncludesReceivedQTH;
      end;
end;

function ContestExchangeCarriesDomesticQTH(aContest: TContestBase): boolean;
begin
   if aContest = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := aContest.ExchangeCarriesDomesticQTH;
      end;
end;

function ContestSendsSectionNotState(aContest: TContestBase): boolean;
begin
   if aContest = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := aContest.SendsSectionNotState;
      end;
end;

function ContestExchangeCarriesZone(aContest: TContestBase): boolean;
begin
   if aContest = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := aContest.ExchangeCarriesZone;
      end;
end;

function ContestReceivedExchangeCarriesZoneFrom(aContest: TContestBase;
                                                const aCountryID: string): boolean;
begin
   if aContest = nil then
      begin
      Result := True;
      end
   else
      begin
      Result := aContest.ReceivedExchangeCarriesZoneFrom(aCountryID);
      end;
end;

function ContestExchangeCarriesGridSquare(aContest: TContestBase): boolean;
begin
   if aContest = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := aContest.ExchangeCarriesGridSquare;
      end;
end;

function ContestPerQSOExchangeLeadsWithSerial(aContest: TContestBase): boolean;
begin
   if aContest = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := aContest.PerQSOExchangeLeadsWithSerial;
      end;
end;

function ReceivedFieldsHeld(const aQso: ContestExchange): ExchangeInformationRecord;
begin
   (* See the declaration for each rule. *)
   Result := ExchangeFieldsNone;
   Result.Age := aQso.Age <> 0;
   Result.Chapter := aQso.Chapter <> '';
   Result.Check := aQso.Check <> 0;
   Result.ClassEI := aQso.ceClass <> '';
   Result.FOCNumber := True;
   Result.Kids := True;
   Result.Name := aQso.Name <> '';
   Result.Power := aQso.Power <> '';
   Result.Precedence := aQso.Precedence <> #0;
   Result.QSONumber := (aQso.NumberReceived > 0) and
                       (aQso.NumberReceived <> $FFFF);
   Result.QTH := aQso.QTHString <> '';
   Result.RandomChars := aQso.RandomCharsReceived <> '';
   Result.RST := aQso.RSTReceived <> 0;
   Result.TenTenNum := (aQso.TenTenNum <> $FFFF) and
                       (aQso.TenTenNum <> 0);
   Result.Zone := (aQso.Zone <> 0) and
                  (aQso.Zone <> DUMMYZONE);
   Result.ZoneOrSociety := True;
end;

function TryMemberNumberOfText(const aText: string; out aNumber: Word): boolean;
var
   i: integer;
   value: Int64;
   code: integer;
begin
   Result := False;
   aNumber := $FFFF;
   (* Digits only; more than ten of them is no member number (and keeps the
      conversion inside Int64). *)
   if (aText = '') or (Length(aText) > 10) then
      begin
      Exit;
      end;
   for i := 1 to Length(aText) do
      begin
      if (aText[i] < '0') or (aText[i] > '9') then
         begin
         Exit;
         end;
      end;
   value := 0;
   ValChecked(aText, value, code);
   if (code <> 0) or (value < 1) or (value > 65534) then
      begin
      Exit;
      end;
   aNumber := Word(value);
   Result := True;
end;

function ReceivedMemberNumberText(const aQso: ContestExchange): string;
begin
   if ReceivedFieldsHeld(aQso).TenTenNum then
      begin
      Result := IntToStr(aQso.TenTenNum);
      end
   else
      begin
      Result := '';
      end;
end;

function ContestReceivedExchangeFields(aContest: TContestBase): ExchangeInformationRecord;
begin
   if aContest = nil then
      begin
      Result := ExchangeFieldsNone;
      end
   else
      begin
      Result := aContest.ReceivedExchangeFields;
      end;
end;

function ContestLogColumns(aContest: TContestBase): TLogColumnSet;
begin
   if aContest = nil then
      begin
      Result := LOG_COLUMNS_ALWAYS_SHOWN;
      end
   else
      begin
      Result := aContest.LogColumns;
      if not aContest.HasQSOPoints then
         begin
         Exclude(Result, logColPoints);
         end;
      end;
end;

(* See the declaration: every contest states its own, so the base raises. *)
function TContestBase.LogColumns: TLogColumnSet;
begin
   RaiseContestNotStated(ClassName, 'log columns');
   Result := [];
end;

function ContestShowsSpecificValue(aContest: TContestBase;
                                   aValue: TContestSpecificValue): boolean;
begin
   Result := False;
   if aContest = nil then
      begin
      Exit;
      end;

   case aValue of
      csvAge:
         begin
         Result := aContest.ReceivedExchangeFields.Age;
         end;
      csvChapter:
         begin
         Result := aContest.ReceivedExchangeFields.Chapter;
         end;
      csvCheck:
         begin
         Result := aContest.ReceivedExchangeFields.Check;
         end;
      csvClass:
         begin
         Result := aContest.ReceivedExchangeFields.ClassEI;
         end;
      csvPower:
         begin
         (* The FOC Marathon's is a member number, which has its own box. *)
         Result := aContest.ReceivedExchangeFields.Power and
                   (not aContest.PowerFieldIsFOCNumber);
         end;
      csvPrecedence:
         begin
         Result := aContest.ReceivedExchangeFields.Precedence;
         end;
   else
      begin
      Result := aValue in aContest.ContestSpecificValues;
      end;
   end;
end;

function SpecificValuesHeld(const aQso: ContestExchange): TContestSpecificValues;
var
   held: ExchangeInformationRecord;
begin
   held := ReceivedFieldsHeld(aQso);
   Result := [];
   if held.Age then
      begin
      Include(Result, csvAge);
      end;
   if held.Chapter then
      begin
      Include(Result, csvChapter);
      end;
   if held.Check then
      begin
      Include(Result, csvCheck);
      end;
   if held.ClassEI then
      begin
      Include(Result, csvClass);
      end;
   if held.Power then
      begin
      Include(Result, csvPower);
      end;
   if held.Precedence then
      begin
      Include(Result, csvPrecedence);
      end;
   if (aQso.Prefecture <> 0) and (aQso.Prefecture <> High(aQso.Prefecture)) then
      begin
      Include(Result, csvPrefecture);
      end;
end;

(* See the declaration: every contest states its own, so the base raises. *)
function TContestBase.ContestSpecificValues: TContestSpecificValues;
begin
   RaiseContestNotStated(ClassName, 'contest-specific values');
   Result := [];
end;

function ContestReceivesGridSquareExchange(aContest: TContestBase): boolean;
begin
   if aContest = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := aContest.ReceivesGridSquareExchange;
      end;
end;

function ContestExchangeTextMayHoldGridSquare(aContest: TContestBase): boolean;
begin
   if aContest = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := aContest.ExchangeTextMayHoldGridSquare;
      end;
end;

function ContestDefaultSignalReport(aContest: TContestBase): string;
begin
   if aContest = nil then
      begin
      Result := CW_DEFAULT_REPORT;
      end
   else
      begin
      Result := aContest.DefaultSignalReport;
      end;
end;

procedure ContestSetUpDefaultExchangeMessages(aContest: TContestBase;
                                              aMessages: TExchangeMessageWriters);
begin
   if aContest <> nil then
      begin
      aContest.SetUpDefaultExchangeMessages(aMessages);
      end;
end;

function InitialZoneFromCallHistory(aZones: TZoneMultiplierZones;
                                    const aCQZone: ShortString;
                                    const aITUZone: ShortString;
                                    out aZone: ShortString): boolean;
begin
   aZone := '';
   Result := False;
   if aZones = zmzITUZones then
      begin
      if aITUZone <> '' then
         begin
         aZone := aITUZone;
         Result := True;
         end;
      end
   else if aCQZone <> '' then
      begin
      aZone := aCQZone;
      Result := True;
      end;
end;

function ApplyQSOPointOverride(const aOverrides: TQSOPointOverrides;
                               var aQso: ContestExchange): boolean;

   function Apply(const aOverride: TQSOPointOverride;
                  aMode: ModeType;
                  aDomestic: boolean): boolean;
   begin
      Result := (aOverride.Stated)                    and
                (aQso.Mode = aMode)                   and
                ((Length(aQso.DomesticQTH) > 0) = aDomestic);
      if Result then
         begin
         aQso.QSOPoints := aOverride.Points;
         end;
   end;

begin
   (* AN EXPLICIT CHAIN, NOT `a or b or c`: Apply writes the points, so the
      first match must stop the rest, and that should not hang on the
      compiler's short-circuit switch. *)
   Result := Apply(aOverrides.DomesticCW, CW, True);
   if not Result then
      begin
      Result := Apply(aOverrides.DXCW, CW, False);
      end;
   if not Result then
      begin
      Result := Apply(aOverrides.DomesticPhone, Phone, True);
      end;
   if not Result then
      begin
      Result := Apply(aOverrides.DXPhone, Phone, False);
      end;
end;

procedure TContestBase.ScoreQSO(var aQso: ContestExchange);
begin
   ScoreQSO(aQso, NotCapturedMyFacts);
end;

procedure TContestBase.ScoreQSO(var aQso: ContestExchange;
                                const aMyFacts: TQsoMyFacts);
var
   sessionGrid: string;
   sessionFacts: TQsoMyFacts;
begin
   if aMyFacts.Source = mfsNotCaptured then
      begin
      ScoreQSOWithStation(aQso);
      Exit;
      end;

   (* THE ROW'S GRID OVER THE SESSION'S, FOR THIS CALL ONLY. Both put back
     whatever the rule does, an exception included. *)
   sessionGrid := FStation.MyGrid;
   sessionFacts := FScoringMyFacts;
   FStation.MyGrid := string(aMyFacts.Grid);
   FScoringMyFacts := aMyFacts;
   try
      ScoreQSOWithStation(aQso);
   finally
      FStation.MyGrid := sessionGrid;
      FScoringMyFacts := sessionFacts;
   end;
end;

function TContestBase.ScoringMyITUZone: integer;
begin
   (* See the declaration. *)
   if FScoringMyFacts.Source <> mfsNotCaptured then
      begin
      Result := FScoringMyFacts.ITUZone;
      end
   else if Assigned(FStation.MyITUZone) then
      begin
      Result := FStation.MyITUZone();
      end
   else
      begin
      Result := 0;
      end;

   if Result < 0 then
      begin
      Result := 0;
      end;
end;

function TContestBase.SentZoneText(const aStation: TStationContext): string;
begin
   (* See the declaration. A contest that exchanges a year sends MY LICENSE
      YEAR in the zone's place (issue 298). *)
   if ReceivedYearKind <> rykNone then
      begin
      Result := SentLicenseYearText(ReceivedYearKind, aStation.MyLicenseYear,
                                    aStation.CurrentYear);
      end
   else
      begin
      Result := ZoneTextSent(ZoneMultiplierZones, aStation.MyITUZone, aStation.MyZoneText);
      end;
end;

(* THE STEPS THEMSELVES, against whatever FStation holds now. *)
procedure TContestBase.ScoreQSOWithStation(var aQso: ContestExchange);
begin
   aQso.QSOPoints := 0;

   (* AN X-QSO SCORES NOTHING -- the band, the mode and the operator's flag,
      through the ONE predicate LOGDUPE.SetMultFlags also asks (Q98 S1,
      design 8.2v). So an operator-flagged QSO scores 0 on every path (Edit
      QSO, the matrix, a peer), not only the rescore. A record with no band
      or mode is not an X-QSO by rule, but scores nothing off its band
      (ContestCreditsBand) as before. *)
   if QSOIsXQSO(Self, aQso) then
      begin
      Exit;
      end;
   if not ContestCreditsBand(Self, aQso.Band) then
      begin
      Exit;
      end;

   (* THE HOST-AREA RULE, Q107 -- before the overrides, as the band rule is.
      See CreditsWorkedStation. *)
   if not CreditsWorkedStation(aQso) then
      begin
      Exit;
      end;

   if ApplyQSOPointOverride(FStation.PointOverrides, aQso) then
      begin
      Exit;
      end;

   CalculateQSOPoints(aQso);
end;

procedure TContestBase.CalculateQSOPoints(var aQso: ContestExchange);
begin
   aQso.QSOPoints := 0;
end;

(* ------------------------------------------------------------------------ *)
(* STAGE 3 -- THE FINAL SCORE (M6)                                          *)
(* ------------------------------------------------------------------------ *)

function TLoggedQSOView.MyFacts(aIndex: integer): TQsoMyFacts;
begin
   Result := NotCapturedMyFacts;
end;

procedure TLoggedQSOList.Add(const aQso: ContestExchange);
begin
   Add(aQso, NotCapturedMyFacts);
end;

procedure TLoggedQSOList.Add(const aQso: ContestExchange;
                             const aMyFacts: TQsoMyFacts);
begin
   if FCount >= Length(FQSOs) then
      begin
      SetLength(FQSOs, FCount * 2 + 16);
      SetLength(FMyFacts, Length(FQSOs));
      end;
   FQSOs[FCount] := aQso;
   FMyFacts[FCount] := aMyFacts;
   inc(FCount);
end;

function TLoggedQSOList.MyFacts(aIndex: integer): TQsoMyFacts;
begin
   Result := FMyFacts[aIndex];
end;

procedure TLoggedQSOList.Clear;
begin
   FCount := 0;
end;

function TLoggedQSOList.Count: integer;
begin
   Result := FCount;
end;

function TLoggedQSOList.QSO(aIndex: integer): ContestExchange;
begin
   Result := FQSOs[aIndex];
end;

constructor TScorePart.Create(const aCaption: string;
                              aQSOs, aPoints, aMultipliers, aScore: longint);
begin
   inherited Create;
   FCaption     := aCaption;
   FQSOs        := aQSOs;
   FPoints      := aPoints;
   FMultipliers := aMultipliers;
   FScore       := aScore;
end;

destructor TScoreParts.Destroy;
begin
   Clear;
   inherited Destroy;
end;

procedure TScoreParts.Add(const aCaption: string;
                          aQSOs, aPoints, aMultipliers, aScore: longint);
var
   n: integer;
begin
   n := Length(FParts);
   SetLength(FParts, n + 1);
   FParts[n] := TScorePart.Create(aCaption, aQSOs, aPoints, aMultipliers, aScore);
end;

procedure TScoreParts.Clear;
var
   i: integer;
begin
   for i := 0 to High(FParts) do
      begin
      FParts[i].Free;
      end;
   FParts := nil;
end;

function TScoreParts.Count: integer;
begin
   Result := Length(FParts);
end;

function TScoreParts.Part(aIndex: integer): TScorePart;
begin
   Result := FParts[aIndex];
end;

procedure TContestBase.DescribeScoreParts(const aTotals: TScoreTotals;
                                          aView: TLoggedQSOView;
                                          aParts: TScoreParts);
begin
   (* One score, no parts. *)
end;

function TContestBase.ClaimedScore(const aTotals: TScoreTotals;
                                   aView: TLoggedQSOView): longint;
begin
   Result := FinalScore(aTotals, aView);
end;

function MyStationExchangeOfQSO(const aSession: TMyStationExchange;
                                const aFacts: TQsoMyFacts;
                                aSessionSendsMyState: boolean;
                                aZoneSent: TSentZoneKind;
                                aYearKind: TReceivedYearKind): TMyStationExchange;
var
   zone, sessionZone, code: integer;
begin
   Result := aSession;

   (* THE YEAR THIS QSO SENT -- see the declaration. Before the never-captured
      exit: a backfilled row holds its year with my_source NULL. *)
   if aYearKind <> rykNone then
      begin
      if aFacts.YearSentKnown then
         begin
         Result.MyZone := SentYearTextOfFacts(aYearKind, aFacts);
         end
      else if not (aFacts.Source in [mfsNotCaptured, mfsAssumed]) then
         begin
         Result.MyZone := '';
         end;
      end;

   if aFacts.Source = mfsNotCaptured then
      begin
      Exit;
      end;

   if aSessionSendsMyState then
      begin
      (* THE UNIT THE QSO WAS SENT FROM, where the row recorded one (log
         schema 13): an in-state party QSO keeps the host state in my_state
         (NY) and the county code it sent (ALB) in my_sent_unit. A row with
         none -- every row before 13, every out-of-state and non-party row --
         sends its my_state, exactly as before. *)
      if aFacts.SentUnit <> '' then
         begin
         Result.MyState := string(aFacts.SentUnit);
         end
      else
         begin
         Result.MyState := string(aFacts.State);
         end;
      end;
   (* THE STATE STATED, WHERE THIS QSO WAS MADE (issue 400): the operator may
      have moved to another park since. An imported row's state is what its file
      says; any other row's is a statement only in a log that was given one. *)
   if (aFacts.Source = mfsImported) or
      (aSession.MyStatedState <> '') then
      begin
      Result.MyStatedState := string(aFacts.State);
      end;
   Result.MyGrid := string(aFacts.Grid);
   Result.MySection := string(aFacts.Section);
   Result.MyPark := string(aFacts.Park);
   (* SCHEMA 9 -- the rest of what this QSO sent, as typed when it was logged
      (NY4I, 2026-11-17: all MY_ values are written to the QSO record). Empty
      is UNKNOWN on a captured row, never today's value. UTF8Decode: the name
      may be Cyrillic, and a string() cast would read the bytes as ANSI. *)
   Result.MyName := UTF8Decode(aFacts.Name);
   Result.MyFDClass := UTF8Decode(aFacts.FdClass);
   Result.MyCheck := UTF8Decode(aFacts.Check);
   Result.MyPrec := UTF8Decode(aFacts.Prec);
   Result.MyPostalCode := UTF8Decode(aFacts.PostalCode);
   Result.MyFOCNumber := UTF8Decode(aFacts.FocNumber);
   (* SCHEMA 14 -- the prefecture and power class this QSO sent (the ALL JA,
      JIDX, KCJ). The same rule: the row's, empty is unknown. *)
   Result.MyPrefecture := UTF8Decode(aFacts.Prefecture);
   Result.MyPowerClass := UTF8Decode(aFacts.PowerClass);
   (* SCHEMA 15 -- the club member number this QSO sent. The same rule. *)
   Result.MyMemberNo := UTF8Decode(aFacts.MemberNo);

   (* A LICENCE YEAR IS NOT A STATION ZONE: the record captured none of it,
      so the session's MY ZONE is sent as stated. *)
   if aZoneSent = szkStatedMyZone then
      begin
      Exit;
      end;

   if aZoneSent = szkITUZone then
      begin
      zone := aFacts.ITUZone;
      end
   else
      begin
      zone := aFacts.CQZone;
      end;
   ValChecked(Result.MyZone, sessionZone, code);
   if (code <> 0) or (sessionZone <> zone) then
      begin
      if zone > 0 then
         begin
         Result.MyZone := string(IntToStr(zone));
         end
      else
         begin
         Result.MyZone := '';
         end;
      end;
end;

function SentZoneKindOfQSO(aContest: TContestBase;
                           aZoneMode: ZoneModeType): TSentZoneKind;
begin
   (* See the declaration. *)
   if not ContestMyZoneIsAStationZone(aContest) then
      begin
      Result := szkStatedMyZone;
      end
   else if (ContestZoneMultiplierZones(aContest) = zmzITUZones) or
           (aZoneMode <> CQZoneMode)                             then
      begin
      Result := szkITUZone;
      end
   else
      begin
      Result := szkCQZone;
      end;
end;

function ContestMyZoneIsAStationZone(aContest: TContestBase): boolean;
begin
   if aContest = nil then
      begin
      Result := True;
      end
   else
      begin
      Result := aContest.MyZoneIsAStationZone;
      end;
end;

function MyStationExchangeWithRoverPlace(const aMy: TMyStationExchange;
                                         const aRoverQTH: string): TMyStationExchange;
begin
   Result := aMy;
   if Trim(aRoverQTH) <> '' then
      begin
      Result.MyState := Trim(aRoverQTH);
      end;
end;

function StationClubMemberNumber(const aStation: TStationContext): string;
begin
   (* See the declaration. *)
   Result := '';
   if aStation.MyMemberNoStatedForContest and (Trim(aStation.MyMemberNo) <> '') then
      begin
      Result := Trim(aStation.MyMemberNo);
      end
   else if aStation.MyStateStatedForContest then
      begin
      Result := aStation.MyState;
      end;
end;

function SentClubMemberNumber(const aMy: TMyStationExchange): string;
begin
   (* See the declaration. *)
   Result := Trim(aMy.MyMemberNo);
   if Result = '' then
      begin
      Result := aMy.MyState;
      end;
end;

function MyStationExchangeWithState(const aMy: TMyStationExchange;
                                    const aState: string): TMyStationExchange;
begin
   Result := aMy;
   Result.MyState := aState;
end;

function QSORecordCanCount(const aQso: ContestExchange): boolean;
begin
   Result := (aQso.ceRecordKind = rkQSO)  and
             (not aQso.ceQSO_Deleted)     and
             (aQso.Band <> NoBand)        and
             (aQso.Mode <> NoMode);
end;

function QSOCountsTowardTotals(aContest: TContestBase;
                               const aQso: ContestExchange): boolean;
begin
   Result := QSORecordCanCount(aQso) and
             (not QSOIsXQSO(aContest, aQso));
end;

function QSOIsOffContest(aContest: TContestBase; const aQso: ContestExchange): boolean;
begin
   Result := False;
   if (aQso.ceRecordKind <> rkQSO) or
      (aQso.Band = NoBand)         or
      (aQso.Mode = NoMode)         then
      begin
      Exit;
      end;
   Result := (not ContestCreditsBand(aContest, aQso.Band))                  or
             (not ContestCreditsMode(aContest, aQso.Mode, aQso.ExtMode))    or
             ((aContest <> nil)                                and
              (not aContest.UsesBandInMode(aQso.Band, aQso.Mode,
                                           aQso.ExtMode)))                  or
             ((aContest <> nil)                                and
              aContest.HasStation                              and
              (not aContest.CreditsWorkedStation(aQso)));
end;

function QSOIsXQSO(aContest: TContestBase; const aQso: ContestExchange): boolean;
begin
   Result := aQso.ceXQSO or QSOIsOffContest(aContest, aQso);
end;

procedure ClearMultiplierFlags(var aQso: ContestExchange);
begin
   aQso.DomesticMult := False;
   aQso.DXMult := False;
   aQso.PrefixMult := False;
   aQso.ZoneMult := False;
end;

procedure ClearXQSOScoring(var aQso: ContestExchange);
begin
   aQso.QSOPoints := 0;
   aQso.ceDupe := False;
   ClearMultiplierFlags(aQso);
end;

function BonusModeOf(aMode: ModeType): ModeType;
begin
   if aMode = FM then
      begin
      Result := Phone;
      end
   else
      begin
      Result := aMode;
      end;
end;

function LogContestYear(const aTotals: TScoreTotals; aView: TLoggedQSOView): integer;
var
   year, month, day: word;
   i: integer;
   qso: ContestExchange;
   key, earliest: longint;
begin
   if aTotals.LogStartTime > 0 then
      begin
      DecodeDate(aTotals.LogStartTime, year, month, day);
      Result := year;
      Exit;
      end;

   Result := 0;
   if aView = nil then
      begin
      Exit;
      end;

   (* qtYear IS THE YEAR MINUS 2000 (uLogBinaryFile.QSOTimeToUnixUTC says
      why), so year-month-day packs into one comparable number. *)
   earliest := 0;
   for i := 0 to aView.Count - 1 do
      begin
      qso := aView.QSO(i);
      if (qso.tSysTime.qtMonth = 0) or
         (qso.tSysTime.qtDay = 0) then
         begin
         Continue;
         end;
      key := (2000 + longint(qso.tSysTime.qtYear)) * 10000 +
             longint(qso.tSysTime.qtMonth) * 100 +
             longint(qso.tSysTime.qtDay);
      if (earliest = 0) or
         (key < earliest) then
         begin
         earliest := key;
         end;
      end;

   if earliest <> 0 then
      begin
      Result := earliest div 10000;
      end;
end;

function TContestBase.FinalScore(const aTotals: TScoreTotals;
                                 aView: TLoggedQSOView): longint;
begin
   Result := FinalScore(aTotals, aView, WholeLogMultiplierCount(aTotals, aView));
end;

function TContestBase.FinalScore(const aTotals: TScoreTotals;
                                 aView: TLoggedQSOView;
                                 aWholeLogMultipliers: integer): longint;
var
   totals: TScoreTotals;
begin
   totals := aTotals;
   AddWholeLogMultipliers(totals.Mults, totals.ScoredBand, aWholeLogMultipliers);
   Result := CombineScore(totals) + BonusPoints(totals, aView);
end;

function TContestBase.WholeLogMultiplierCount(const aTotals: TScoreTotals;
                                              aView: TLoggedQSOView): integer;
begin
   Result := WholeLogMultipliers(aTotals, aView);
end;

procedure TContestBase.AddWholeLogMultipliers(var aMults: TScoreMultTotals;
                                              aScoredBand: BandType;
                                              aCount: integer);

   procedure AddToBand(aBand: BandType);
   begin
      Inc(aMults[aBand, Both, rmDomestic], aCount);
      if WholeLogMultiplierMode <> Both then
         begin
         Inc(aMults[aBand, WholeLogMultiplierMode, rmDomestic], aCount);
         end;
   end;

begin
   AddToBand(AllBands);
   if aScoredBand <> AllBands then
      begin
      AddToBand(aScoredBand);
      end;
end;

function TContestBase.WholeLogMultiplierMode: ModeType;
begin
   Result := Both;
end;

function TContestBase.WholeLogMultipliers(const aTotals: TScoreTotals;
                                          aView: TLoggedQSOView): integer;
begin
   Result := 0;
end;

function TContestBase.CombineScore(const aTotals: TScoreTotals): longint;
begin
   (* LogEdit.TotalScore's first test -- see the declaration. Its second
      is FISTS's own CombineWithMultipliers since M11 S7. *)
   if not aTotals.SessionCountsMultipliers then
      begin
      Result := CombineWithoutMultipliers(aTotals);
      Exit;
      end;

   Result := CombineWithMultipliers(aTotals);
end;

function TContestBase.CombineWithoutMultipliers(const aTotals: TScoreTotals): longint;
begin
   Result := ContestPoints(aTotals);
end;

function TContestBase.ContestPoints(const aTotals: TScoreTotals): longint;
begin
   Result := aTotals.QSOPoints + aTotals.QTCPoints;
end;

function TContestBase.SummedMultipliers(const aTotals: TScoreTotals): longint;
var
   m: RemainingMultiplierType;
begin
   (* THE SCORED BAND'S ROW: the one band a single-band entry scores, else
      AllBands -- TotalScore's two arms, which differed only in that index.
      EVERY KIND, rmNoRemMultDisplay included, as TotalScore summed them; the
      sheet never counts that one, so it adds 0. *)
   Result := 0;
   for m := Low(RemainingMultiplierType) to High(RemainingMultiplierType) do
      begin
      Result := Result + aTotals.Mults[aTotals.ScoredBand, Both, m];
      end;
end;

function TContestBase.SummedMultipliersWithKindCapped(const aTotals: TScoreTotals;
                                                     aKind: RemainingMultiplierType;
                                                     aMaximum: longint): longint;
var
   capped: longint;
begin
   capped := aTotals.Mults[aTotals.ScoredBand, Both, aKind];
   Result := SummedMultipliers(aTotals) - capped;
   if capped > aMaximum then
      begin
      capped := aMaximum;
      end;
   Result := Result + capped;
end;

function TContestBase.CombineWithMultipliers(const aTotals: TScoreTotals): longint;
begin
   Result := ContestPoints(aTotals) * SummedMultipliers(aTotals);
end;

function TContestBase.GetBonusStations: TBonusStationList;
begin
   (* None. nil IS the empty dynamic array. *)
   Result := nil;
end;

function TContestBase.CountsTowardBonus(const aQso: ContestExchange): boolean;
begin
   Result := True;
end;

function TContestBase.IsCreditedContact(const aQso: ContestExchange): boolean;
begin
   Result := (not aQso.ceDupe) and (not QSOIsXQSO(Self, aQso));
end;

function TContestBase.CreditsBonusMode(aMode: ModeType): boolean;
begin
   Result := True;
end;

function TContestBase.BonusCallMatches(const aLoggedCall, aBonusCall: string): boolean;
begin
   Result := aLoggedCall = aBonusCall;
end;

type
   (* THE SCOPES' PAID MARKS. Named types so each starts from Default(), which is the language's own
      clear, instead of a FillChar over the array. *)
   TBonusPaidPairs = array[BandType, ModeType] of boolean;
   TBonusPaidModes = array[ModeType] of boolean;

function TContestBase.CountBonusStationContacts(aView: TLoggedQSOView;
   const aCall: string; aScope: TBonusStationScope;
   aAnyMode: boolean; aMode: ModeType): integer;
var
   paidPairs: TBonusPaidPairs;
   paidModes: TBonusPaidModes;
   i: integer;
   qso: ContestExchange;
   mode: ModeType;
begin
   Result := 0;
   paidPairs := Default(TBonusPaidPairs);
   paidModes := Default(TBonusPaidModes);
   for i := 0 to aView.Count - 1 do
      begin
      qso := aView.QSO(i);
      if not BonusCallMatches(string(qso.Callsign), aCall) then
         begin
         Continue;
         end;
      mode := BonusModeOf(qso.Mode);
      if aScope = bsOnce then
         begin
         if not (aAnyMode or (mode = aMode)) then
            begin
            Continue;
            end;
         end
      else
         begin
         if not (mode in [CW, Digital, Phone]) or
            not CreditsBonusMode(mode) then
            begin
            Continue;
            end;
         if ((aScope = bsOncePerMode) and paidModes[mode]) or
            ((aScope = bsOncePerBandAndMode) and paidPairs[qso.Band, mode]) then
            begin
            Continue;
            end;
         end;
      if not CountsTowardBonus(qso) then
         begin
         Continue;
         end;
      Inc(Result);
      if aScope = bsOnce then
         begin
         Exit;
         end;
      paidModes[mode] := True;
      paidPairs[qso.Band, mode] := True;
      end;
end;

function TContestBase.BonusStationWorked(aView: TLoggedQSOView;
   const aCall: string; aAnyMode: boolean; aMode: ModeType): boolean;
begin
   Result := CountBonusStationContacts(aView, aCall, bsOnce, aAnyMode, aMode) > 0;
end;

function TContestBase.BonusStationBandModesWorked(aView: TLoggedQSOView;
   const aCall: string): integer;
begin
   Result := CountBonusStationContacts(aView, aCall, bsOncePerBandAndMode, True, CW);
end;

function TContestBase.BonusPoints(const aTotals: TScoreTotals;
   aView: TLoggedQSOView): longint;
var
   stations: TBonusStationList;
   i: integer;
begin
   Result := 0;
   stations := BonusStations;
   (* A contest with no bonus station never touches the view. *)
   for i := 0 to High(stations) do
      begin
      Result := Result + stations[i].Points * CountBonusStationContacts(
         aView, stations[i].Call, stations[i].Scope, True, CW);
      end;
end;

type
   (* THE LOG PLUS ONE CONTACT, for BonusStationStillGives: a read-only view
      that answers the wrapped view's contacts and then the probe. *)
   TBonusProbeView = class(TLoggedQSOView)
   private
      FBase: TLoggedQSOView;
      FProbe: ContestExchange;
   public
      constructor Create(aBase: TLoggedQSOView; const aProbe: ContestExchange);
      function Count: integer; override;
      function QSO(aIndex: integer): ContestExchange; override;
   end;

constructor TBonusProbeView.Create(aBase: TLoggedQSOView;
                                   const aProbe: ContestExchange);
begin
   inherited Create;
   FBase := aBase;
   FProbe := aProbe;
end;

function TBonusProbeView.Count: integer;
begin
   Result := FBase.Count + 1;
end;

function TBonusProbeView.QSO(aIndex: integer): ContestExchange;
begin
   if aIndex < FBase.Count then
      begin
      Result := FBase.QSO(aIndex);
      end
   else
      begin
      Result := FProbe;
      end;
end;

function TContestBase.BonusStationStillGives(aView: TLoggedQSOView;
   const aSpotCall: string; aBand: BandType; aMode: ModeType): boolean;
var
   stations: TBonusStationList;
   i: integer;
   probe: ContestExchange;
   withProbe: TBonusProbeView;
begin
   Result := False;
   stations := BonusStations;
   for i := 0 to High(stations) do
      begin
      if not BonusCallMatches(aSpotCall, stations[i].Call) then
         begin
         Continue;
         end;
      probe := Default(ContestExchange);
      probe.Callsign := CallString(aSpotCall);
      probe.Band := aBand;
      probe.Mode := aMode;
      withProbe := TBonusProbeView.Create(aView, probe);
      try
         Result := CountBonusStationContacts(withProbe, stations[i].Call,
                      stations[i].Scope, True, CW) >
                   CountBonusStationContacts(aView, stations[i].Call,
                      stations[i].Scope, True, CW);
      finally
         withProbe.Free;
      end;
      Exit;
      end;
end;

function TContestBase.GetMarksDupes: boolean;
begin
   (* Every contest marks dupes unless it says otherwise -- see the
      declaration. *)
   Result := True;
end;

function TContestBase.UsesBand(aBand: BandType): boolean;
begin
   (* Every band, as before -- see the declaration. Not a permissive
      placeholder: it is an exact statement of what TR4W did for every contest
      until a contest stated its own bands. *)
   Result := True;
end;

function TContestBase.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   (* Every mode, as before -- see the declaration. "No contest"'s answer;
      a contest states its own (Q98). *)
   Result := True;
end;

function TContestBase.UsesBandInMode(aBand: BandType; aMode: ModeType;
                                     aExtMode: ExtendedModeType): boolean;
begin
   (* No band rule that depends on the mode -- see the declaration. *)
   Result := True;
end;

function TContestBase.DefaultCategoryMode: tCategoryMode;
begin
   (* See the declaration: every contest states its own, so the base raises.
      The derivation from UsesMode that stood here until 2026-12-15 survives
      only as the test reference uTestLogColumnsDump.DerivedCategoryMode,
      which seeded the fixture. *)
   RaiseContestNotStated(ClassName, 'category mode');
   Result := cmUNSET;
end;

function TContestBase.CountsAsMultiplier(const aQso: ContestExchange;
                                         aKind: RemainingMultiplierType): boolean;
begin
   (* The sheet decides, as it did for every contest SetMultFlags did not
      name -- see the declaration. *)
   Result := True;
end;

function TContestBase.LoggedQSORefusal(const aQso: ContestExchange): string;
begin
   (* Every record accepted -- see the declaration. *)
   Result := '';
end;

function TContestBase.ImportSkipsRefusedRecord: boolean;
begin
   (* All or nothing -- see the declaration. *)
   Result := False;
end;

function ContestLoggedQSORefusal(aContest: TContestBase;
                                 const aQso: ContestExchange): string;
begin
   if aContest = nil then
      begin
      Result := '';
      end
   else
      begin
      Result := aContest.LoggedQSORefusal(aQso);
      end;
end;

function TContestBase.CreditsWorkedStation(const aQso: ContestExchange): boolean;
begin
   (* No host area: every worked station is credited -- see the declaration. *)
   Result := True;
end;

function TContestBase.DomesticMultiplierFromCall(const aCall: string;
                                                 const aLookups: TMultiplierHintLookups): string;
begin
   (* No opinion, as GetMultArray had for every contest it did not name. *)
   Result := '';
end;

function TContestBase.ZoneMultiplierFromCall(const aCall: string;
                                             const aLookups: TMultiplierHintLookups;
                                             out aZone: integer): boolean;
begin
   (* No opinion -- see the declaration. *)
   aZone := 0;
   Result := False;
end;

function TContestBase.PrefixMultiplierKey(const aQso: ContestExchange;
                                          out aKey: PrefixMultiplierString): boolean;
begin
   (* No prefix multiplier -- see the declaration. *)
   aKey := '';
   Result := False;
end;

function TContestBase.PrefixSheetKey(const aQso: ContestExchange): PrefixMultiplierString;
begin
   (* The record's Prefix -- see the declaration. *)
   Result := aQso.Prefix;
end;

function TContestBase.HasPrefixMultiplier: boolean;
begin
   (* No prefix multiplier -- see the declaration. *)
   Result := False;
end;

function TContestBase.AdditionalDomesticMultiplierKey(const aQso: ContestExchange;
                                                      out aKey: string): boolean;
begin
   (* One domestic key a QSO -- see the declaration (#317). *)
   aKey := '';
   Result := False;
end;

function TContestBase.MultiplierWeight(const aQso: ContestExchange;
                                       aKind: RemainingMultiplierType): integer;
begin
   (* Every multiplier counts one -- see the declaration. *)
   Result := 1;
end;

function TContestBase.DXMultiplierKey(const aQso: ContestExchange;
                                      out aKey: DXMultiplierString): boolean;
begin
   (* No DX multiplier -- see the declaration. *)
   aKey := '';
   Result := False;
end;

function TContestBase.HasDXMultiplier: boolean;
begin
   (* No DX multiplier -- see the declaration. *)
   Result := False;
end;

function TContestBase.CountryMode: CountryModeType;
begin
   (* The CQ list -- see the declaration. *)
   Result := CQCountryMode;
end;

function TContestBase.ListsRemainingDXCountry(const aCountryID: DXMultiplierString;
                                              aContinent: ContinentType): boolean;
begin
   (* No filter -- see the declaration. *)
   Result := True;
end;

function TContestBase.HasZoneMultiplier: boolean;
begin
   (* No zone multiplier -- see the declaration. *)
   Result := False;
end;

function TContestBase.ZoneMultiplierCount: integer;
begin
   (* No zone multiplier -- see the declaration. *)
   Result := 0;
end;

function TContestBase.ZoneMultiplierZones: TZoneMultiplierZones;
begin
   Result := zmzNotCQOrITU;
end;

function TContestBase.NumbersZonesFromZero: boolean;
begin
   Result := False;
end;

function TContestBase.SentYearCountsAsWorked: boolean;
begin
   Result := False;
end;

function TContestBase.DomesticMultiplierFromQTH(const aText: Str20;
                                                var aMultiplier: Str10;
                                                var aQTH: Str10;
                                                var aFound: boolean): TDomesticQTHAnswer;
begin
   (* The domestic file, writing nothing -- see the declaration. *)
   Result := dqaLookUpDomesticFile;
end;

function TContestBase.DomesticMultiplierHint(const aText: Str14): string;
begin
   (* The text itself -- see the declaration. *)
   Result := string(aText);
end;

function TContestBase.UnmappedHintIsTheMultiplier: boolean;
begin
   (* See the declaration. *)
   Result := False;
end;

function TContestBase.IsValidDomesticMultiplier(const aMultiplier: string): boolean;
begin
   (* See the declaration: non-empty; two characters or more for a grid. *)
   if aMultiplier = '' then
      begin
      Result := False;
      end
   else if HasGridSquareMultiplier or HasGridFieldMultiplier then
      begin
      Result := Length(aMultiplier) >= 2;
      end
   else
      begin
      Result := True;
      end;
end;

function TContestBase.HasGridSquareMultiplier: boolean;
begin
   Result := False;
end;

function TContestBase.HasGridFieldMultiplier: boolean;
begin
   Result := False;
end;

function TContestBase.DomesticQTHReplacesDXMultiplier: boolean;
begin
   Result := False;
end;

function TContestBase.DomesticQTHIsNeverAGrid: boolean;
begin
   Result := False;
end;

function TContestBase.UsesDomesticFile: boolean;
begin
   (* No domestic file -- see the declaration. *)
   Result := False;
end;

function TContestBase.AllowsSelfSpotting: boolean;
begin
   (* No stated sponsor rule -- see the declaration. *)
   Result := False;
end;

function TContestBase.AllowsSelfSpottingIn(aAssisted: tCategoryAssisted;
                                           aOperator: tCategoryOperator;
                                           const aStationCategory: string): boolean;
begin
   Result := AllowsSelfSpotting;
end;

function TContestBase.SelfSpotCategoryRefusal: string;
begin
   Result := '';
end;

function TContestBase.SelfSpotMinimumMinutes: integer;
begin
   Result := 0;
end;

function TContestBase.HasDomesticMultiplier: boolean;
begin
   (* The contest's own statements, composed -- see the declaration. *)
   Result := UsesDomesticFile                or
             HasGridSquareMultiplier         or
             HasGridFieldMultiplier          or
             DomesticQTHReplacesDXMultiplier or
             DomesticQTHIsNeverAGrid;
end;

function TContestBase.ChecksQTHAgainstDomesticFile: boolean;
begin
   (* Where a domestic multiplier is counted, and nowhere else -- see the
      declaration. *)
   Result := HasDomesticMultiplier;
end;

function TContestBase.StripsRoverCountyFromCall: boolean;
begin
   (* No rover county -- see the declaration. *)
   Result := False;
end;

function TContestBase.SplitsRoverCallOnExport: boolean;
begin
   (* Not a QSO party: the slash call is the call -- see the declaration. *)
   Result := False;
end;

function TContestBase.DupeKeyIncludesReceivedQTH: boolean;
begin
   (* The call alone is the dupe key -- see the declaration. *)
   Result := False;
end;

function TContestBase.DupeKeyTour(const aQso: ContestExchange): string;
begin
   (* No tours: the dupe key is what it always was -- see the declaration. *)
   Result := '';
end;

function TContestBase.DupeKeyQualifier(const aQso: ContestExchange): string;
var
   tour: string;
begin
   Result := '';
   if DupeKeyIncludesReceivedQTH then
      begin
      Result := DupeKeyReceivedQTH(aQso);
      end;

   (* THE TOUR, AFTER A SEPARATOR NEITHER A QTH NOR A TOUR TEXT CAN HOLD, so
      a QTH and a tour can never spell another QTH's key. *)
   tour := DupeKeyTour(aQso);
   if tour <> '' then
      begin
      Result := Result + #1 + tour;
      end;

   (* THE ROVER'S OWN PLACE, after a separator of its own (#2), so it can
      never spell a received QTH or a tour (issue 133, log schema 12). *)
   if DupeKeyIncludesSentQTH and (Trim(string(aQso.ceRoverQTH)) <> '') then
      begin
      Result := Result + #2 + UpperCase(Trim(string(aQso.ceRoverQTH)));
      end;
end;

function TContestBase.DupeKeyReceivedQTH(const aQso: ContestExchange): string;
begin
   Result := UpperCase(Trim(string(aQso.DomesticQTH)));
   if Result = '' then
      begin
      Result := UpperCase(Trim(string(aQso.QTHString)));
      end;
end;

function TContestBase.DupeGroupBeforeExchange(aMode: ModeType;
                                              aExtMode: ExtendedModeType): string;
begin
   (* One group: the call and the dupe slot decide -- see the declaration. *)
   Result := '';
end;

function TContestBase.DupeKeyIncludesSentQTH: boolean;
begin
   (* A rover's place is not part of the key -- see the declaration. *)
   Result := False;
end;

function TContestBase.DupeModeOf(aMode: ModeType): ModeType;
begin
   (* Every mode is its own dupe mode -- see the declaration. *)
   Result := aMode;
end;

function TContestBase.MultiplierModeOf(aMode: ModeType): ModeType;
begin
   (* Every mode is its own multiplier mode -- see the declaration. *)
   Result := aMode;
end;

function TContestBase.ADIFCountyState(const aQso: ContestExchange): string;
begin
   (* Not a QSO party: no county -- see the declaration. *)
   Result := '';
end;

function TContestBase.ADIFWorkedStationState(const aQso: ContestExchange): string;
begin
   (* Not a QSO party: a state only from the grid the station sent -- see
      the declaration. *)
   Result := ADIFStateOfGridSquare(ADIFReceivedGridSquare(aQso),
                                   string(aQso.QTH.CountryID));
end;

function TContestBase.ADIFReceivedGridSquare(const aQso: ContestExchange): string;
var
   candidate: string;
begin
   Result := '';
   if not (ExchangeTextMayHoldGridSquare or ReceivesGridSquareExchange) then
      begin
      Exit;
      end;
   if DomesticQTHIsNeverAGrid then
      begin
      Exit;
      end;
   candidate := Trim(string(aQso.DomesticQTH));
   if candidate = '' then
      begin
      candidate := Trim(string(aQso.QTHString));
      end;
   if IsADIFGridSquare(candidate) then
      begin
      Result := candidate;
      end;
end;

function TContestBase.WritesADIFCounty: boolean;
begin
   (* Not a party with an ADIF county enumeration -- see the declaration. *)
   Result := False;
end;

function TContestBase.DistinctAdditionalExportFormat: TDistinctExportFormat;
begin
   (* No second file -- see the declaration. *)
   Result := defNone;
end;

function TContestBase.DistinctAdditionalExportModes: TExtendedModes;
begin
   Result := [];
end;

function TContestBase.DistinctAdditionalExportFileTag: string;
begin
   Result := '';
end;

function TContestBase.GoesToDistinctAdditionalExport(const aQso: ContestExchange): boolean;
begin
   Result := (DistinctAdditionalExportFormat <> defNone) and
             (aQso.Mode = Digital) and
             (aQso.ExtMode in DistinctAdditionalExportModes);
end;

function TContestBase.SplitsCabrilloByActivation: boolean;
begin
   (* One Cabrillo for the whole log -- see the declaration. *)
   Result := False;
end;

function TContestBase.CountyFileCountyName(const aKey: string;
                                           out aName: string): boolean;
begin
   (* No county file -- see the declaration. *)
   aName := '';
   Result := False;
end;

function TContestBase.ADIFCountyName(const aQso: ContestExchange;
                                     const aDomesticName: string): string;
begin
   (* The multiplier list's display name -- see the declaration. *)
   Result := aDomesticName;
end;

function TContestBase.LogsSeveralQTHsFromOneEntry: boolean;
begin
   (* One QTH an entry -- see the declaration. *)
   Result := False;
end;

function TContestBase.ExchangeEntryMaxLength: integer;
begin
   Result := 35;
end;

function TContestBase.FactsOfferedUnasked: TStationFacts;
begin
   (* See the declaration. *)
   Result := [];
end;

function TContestBase.FactsSentAsNone: TStationFacts;
begin
   (* See the declaration. *)
   Result := [];
end;

function TContestBase.AcceptsBlankExchange: boolean;
begin
   (* An exchange is required -- see the declaration. *)
   Result := False;
end;

function TContestBase.RefusesCallFromExchangeWord(const aWord: string;
                                                  aIsDomesticQTH: TDomesticQTHTest;
                                                  out aMessage: string): boolean;
begin
   (* The call is taken as it always was -- see the declaration. *)
   aMessage := '';
   Result := False;
end;

function TContestBase.ExchangeCarriesDomesticQTH: boolean;
begin
   (* None -- see the declaration. *)
   Result := False;
end;

function TContestBase.ExchangeCarriesZone: boolean;
begin
   (* None -- see the declaration. *)
   Result := False;
end;

function TContestBase.ExchangeCarriesGridSquare: boolean;
begin
   (* None -- see the declaration. *)
   Result := False;
end;

function TContestBase.ReceivedExchangeCarriesZoneFrom(const aCountryID: string): boolean;
begin
   (* Every country -- see the declaration: deliberate, pinned. *)
   Result := True;
end;

function TContestBase.ExchangeTextMayHoldGridSquare: boolean;
begin
   (* None -- see the declaration. *)
   Result := False;
end;

function TContestBase.PerQSOExchangeLeadsWithSerial: boolean;
begin
   (* The RST leads -- see the declaration. *)
   Result := False;
end;

function TContestBase.SendsStateAfterZone: boolean;
begin
   (* The zone alone -- see the declaration. *)
   Result := False;
end;

function TContestBase.SendsSectionNotState: boolean;
begin
   (* The state, where it sends one -- see the declaration. *)
   Result := False;
end;

function TContestBase.RunsInMode(aMode: ModeType): boolean;
begin
   (* Every mode -- see the declaration. *)
   Result := True;
end;

function TContestBase.ValidateClass(const aClass: string;
                                    out aErrorMessage: string): boolean;
begin
   (* Most contests have no class. Accepting anything is what "this contest has
      no such rule" means -- not a permissive default somebody forgot to
      tighten. *)
   aErrorMessage := '';
   Result := True;
end;

(* A QSO AS A LOG LINE NAMES IT: call, band, mode and the UTC time. One
   spelling for every export Error this unit logs. *)
function DescribeQSOForLog(const aQso: ContestExchange): string;
begin
   Result := Format('%s %s %s %.4d-%.2d-%.2d %.2d%.2dZ',
      [string(aQso.Callsign), ADIFBANDSTRINGSARRAY[aQso.Band],
       ADIFModeString[aQso.Mode], aQso.tSysTime.qtYear + 2000,
       aQso.tSysTime.qtMonth, aQso.tSysTime.qtDay, aQso.tSysTime.qtHour,
       aQso.tSysTime.qtMinute]);
end;

(* THE CONTEST'S TWO CABRILLO COLUMNS -- see the declarations.

   Only the sent half reports a column with no layout, so it is logged once
   per QSO line, not twice -- as the machine did (Issue #1043). *)
function TContestBase.FormatCabrilloSentExchange(const aMy: TMyStationExchange;
                                                 const aQso: ContestExchange;
                                                 const aCtx: TCabrilloQSOContext): string;
begin
   Result := GetCabrilloSentExchange(aMy, aQso, aCtx);
   if Result = CabrilloExchangeErrorMarker then
      begin
      logger.Error(Format(
        'FormatCabrilloSentExchange: contest "%s" states no Cabrillo exchange layout -- ' +
        'wrote ERROR marker to the Cabrillo line for QSO %s. See Issue #1043, plan F26.',
        [FId, DescribeQSOForLog(aQso)]));
      end;
end;

function TContestBase.FormatCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                     const aQso: ContestExchange;
                                                     const aCtx: TCabrilloQSOContext): string;
begin
   Result := GetCabrilloReceivedExchange(aMy, aQso, aCtx);
end;

function TContestBase.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                              const aQso: ContestExchange;
                                              const aCtx: TCabrilloQSOContext): string;
begin
   (* Nothing it could be wrong about -- see the declaration. *)
   Result := CabrilloSentNotHandled(aMy, aQso, aCtx);
end;

function TContestBase.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                  const aQso: ContestExchange;
                                                  const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedNotHandled(aMy, aQso, aCtx);
end;

function TContestBase.TryFormatADIFSentExchange(const aMy: TMyStationExchange;
                                                const aQso: ContestExchange;
                                                out aSent: string;
                                                out aFailure: string): boolean;
begin
   aSent := '';
   aFailure := '';
   try
      aSent := GetADIFSentExchange(aMy, aQso);
      Result := True;
   except
      on E: Exception do
         begin
         Result := False;
         aSent := '';
         aFailure := E.ClassName + ': ' + E.Message;
         logger.Error(Format(
            'ADIF STX_STRING not built for contest "%s", QSO %s -- left out of the record. %s',
            [FId, DescribeQSOForLog(aQso), aFailure]));
         end;
   end;
end;

function TContestBase.FormatADIFSentExchange(const aMy: TMyStationExchange;
                                             const aQso: ContestExchange): string;
var
   failure: string;
begin
   TryFormatADIFSentExchange(aMy, aQso, Result, failure);
end;

function TContestBase.GetADIFSentExchange(const aMy: TMyStationExchange;
                                          const aQso: ContestExchange): string;
var
   sent: TSentExchange;
begin
   if ClassType = TContestBase then
      begin
      RaiseContestNotStated(ClassName, 'sent exchange');
      end;
   (* No call: it has its own tag, and Sweepstakes sends it. *)
   sent := SentExchange('', aMy, aQso);
   try
      Result := sent.TextWithoutCall;
   finally
      sent.Free;
   end;
end;

function TContestBase.SentExchangeDisplayText(const aMyCall: string;
                                              const aMy: TMyStationExchange;
                                              const aQso: ContestExchange): string;
var
   sent: TSentExchange;
begin
   sent := SentExchange(aMyCall, aMy, aQso);
   try
      if aQso.Mode = CW then
         begin
         Result := sent.TextOnAir(DefaultSignalReport);
         end
      else
         begin
         Result := sent.Text;
         end;
   finally
      sent.Free;
   end;
end;

procedure TContestBase.DescribeSentExchange(aSent: TSentExchange);
begin
   (* Nothing -- see the declaration. *)
end;

function TContestBase.SentExchange(const aMyCall: string;
                                   const aMy: TMyStationExchange;
                                   const aQso: ContestExchange): TSentExchange;
begin
   Result := TSentExchange.Create(aMyCall, aMy, aQso);
   DescribeSentExchange(Result);
end;

constructor TSentExchange.Create(const aMyCall: string;
                                 const aMy: TMyStationExchange;
                                 const aQso: ContestExchange);
begin
   inherited Create;
   FMyCall := aMyCall;
   FMy := aMy;
   FQso := aQso;
end;

procedure TSentExchange.Add(aPart: TSentPart; const aText: string);
var
   value: string;
begin
   value := CollapseWhitespace(aText);
   if value = '' then
      begin
      Include(FMissing, aPart);
      Exit;
      end;
   SetLength(FParts, Length(FParts) + 1);
   FParts[High(FParts)] := aPart;
   SetLength(FTexts, Length(FTexts) + 1);
   FTexts[High(FTexts)] := value;
end;

procedure TSentExchange.RST;
begin
   (* An FT8 report is negative, so only 0 means no report was recorded. *)
   if FQso.RSTSent <> 0 then
      begin
      Add(sepRST, IntToStr(FQso.RSTSent));
      end
   else
      begin
      Add(sepRST, RSTSentText(FQso));
      end;
end;

procedure TSentExchange.Serial;
begin
   if FQso.NumberSent > 0 then
      begin
      Add(sepSerial, IntToStr(FQso.NumberSent));
      end;
end;

procedure TSentExchange.Call;
begin
   Add(sepCall, FMyCall);
end;

procedure TSentExchange.Name;
begin
   Add(sepName, FMy.MyName);
end;

procedure TSentExchange.State;
begin
   Location(FMy.MyState);
end;

procedure TSentExchange.StateOrDX;
begin
   Location(SentStateOrDX(FMy));
end;

procedure TSentExchange.StateOrSerial;
begin
   if Trim(FMy.MyState) <> '' then
      begin
      State;
      end
   else
      begin
      Serial;
      end;
end;

procedure TSentExchange.StateOrZone;
begin
   if Trim(FMy.MyState) <> '' then
      begin
      State;
      end
   else
      begin
      Zone;
      end;
end;

procedure TSentExchange.Location(const aText: string);
begin
   Add(sepLocation, aText);
end;

procedure TSentExchange.Zone;
begin
   Add(sepZone, FMy.MyZone);
end;

(* A zone or a year sent as two digits: '5' is '05', '' stays ''. *)
function TwoDigits(const aText: string): string;
begin
   Result := Trim(aText);
   if Length(Result) = 1 then
      begin
      Result := '0' + Result;
      end;
end;

procedure TSentExchange.TwoDigitZone;
begin
   Add(sepZone, TwoDigits(FMy.MyZone));
end;

procedure TSentExchange.Grid;
begin
   GridOf(FMy.MyGrid);
end;

procedure TSentExchange.GridOf(const aGrid: string);
begin
   Add(sepGrid, aGrid);
end;

procedure TSentExchange.Grid4;
begin
   GridOf(Copy(Trim(FMy.MyGrid), 1, 4));
end;

procedure TSentExchange.EntryClass;
begin
   Add(sepClass, FMy.MyFDClass);
end;

procedure TSentExchange.Section;
begin
   Add(sepSection, FMy.MySection);
end;

procedure TSentExchange.Precedence;
begin
   Add(sepPrecedence, FMy.MyPrec);
end;

procedure TSentExchange.Check;
begin
   Add(sepCheck, FMy.MyCheck);
end;

procedure TSentExchange.Prefecture(const aText: string);
begin
   Add(sepPrefecture, aText);
end;

procedure TSentExchange.MemberNo(const aText: string);
begin
   Add(sepMemberNo, aText);
end;

procedure TSentExchange.BranchNumber;
begin
   Add(sepBranchNumber, FMy.MyBranchNumber);
end;

procedure TSentExchange.Year(const aText: string);
begin
   Add(sepYear, TwoDigits(aText));
end;

procedure TSentExchange.TimeUTC(const aText: string);
begin
   Add(sepTime, aText);
end;

function TSentExchange.Count: integer;
begin
   Result := Length(FParts);
end;

function TSentExchange.Has(aPart: TSentPart): boolean;
var
   i: integer;
begin
   Result := False;
   for i := 0 to High(FParts) do
      begin
      if FParts[i] = aPart then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

function TSentExchange.Joined(const aReport: string; aWithCall: boolean): string;
var
   i: integer;
   part: string;
begin
   Result := '';
   for i := 0 to High(FParts) do
      begin
      part := FTexts[i];
      if (FParts[i] = sepRST) and (aReport <> '') then
         begin
         part := aReport;
         end;
      if (FParts[i] = sepCall) and (not aWithCall) then
         begin
         Continue;
         end;
      if Result <> '' then
         begin
         Result := Result + ' ';
         end;
      Result := Result + part;
      end;
end;

function TSentExchange.Text: string;
begin
   Result := Joined('', True);
end;

function TSentExchange.TextWithoutCall: string;
begin
   Result := Joined('', False);
end;

function TSentExchange.TextOnAir(const aReport: string): string;
begin
   Result := Joined(aReport, True);
end;

function TSentExchange.MessageText(const aReport: string): string;
var
   i: integer;
   part: string;
begin
   Result := '';
   for i := 0 to High(FParts) do
      begin
      part := FTexts[i];
      case FParts[i] of
         sepRST:
            begin
            part := aReport;
            end;
         sepSerial:
            begin
            if part = IntToStr(FQso.NumberSent) then
               begin
               part := '#';
               end;
            end;
         sepCall:
            begin
            part := '\';
            end;
         sepTime:
            begin
            part := ',';
            end;
      end;
      if Result <> '' then
         begin
         Result := Result + ' ';
         end;
      Result := Result + part;
      end;
end;

function TContestBase.GetReceivesGridSquareExchange: boolean;
begin
   Result := False;
end;

function TContestBase.EmitADIFContestFields(const aQso: ContestExchange): string;
begin
   (* Nothing beyond the generic QTH uADIF has already written. *)
   Result := '';
end;

function TContestBase.EmitADIFReportFields(const aQso: ContestExchange): string;
begin
   (* The RST pair, for EVERY QSO -- NY4I, 2026-10-17: "Every QSO". It is a
      QSO attribute, as in D7, not a field of the contest's exchange. *)
   Result := EmitADIFField('RST_SENT', IntToStr(aQso.RSTSent)) +
             EmitADIFField('RST_RCVD', IntToStr(aQso.RSTReceived));
end;

function TContestBase.EDIFileName(const aCall, aBandText: string): string;
begin
   Result := aCall + '_' + aBandText + '.EDI';
end;

function TContestBase.EDIHeader(aFacts: TEDIHeaderFacts;
                                const aMy: TMyStationExchange): string;
begin
   Result := StandardEDIHeader(aFacts);
end;

function TContestBase.EDIQSORecord(const aQso: ContestExchange; aValid: boolean): string;
begin
   Result := StandardEDIQSORecord(aQso);
end;

function TContestBase.EDIListsInvalidContacts: boolean;
begin
   Result := False;
end;

function TContestBase.ADIFReceivedQTHFields(const aQso: ContestExchange): string;
begin
   (* A deliberate, documented default: the slot is a place -- see the
      declaration. *)
   Result := EmitADIFField('QTH', string(aQso.QTHString));
end;

function TContestBase.EmitADIFReceivedFields(const aQso: ContestExchange): string;
var
   declared: ExchangeInformationRecord;
   held: ExchangeInformationRecord;
begin
   (* The class's own statement of its exchange, asked once -- see the
      declaration for the field-to-tag table. The order is the record's
      order since D7: QTH, PRECEDENCE, CHECK, NAME, power, SRX, STX, TEN_TEN,
      AGE. *)
   declared := ReceivedExchangeFields;
   (* What the QSO holds, by the one "unset" rule (ReceivedFieldsHeld). *)
   held := ReceivedFieldsHeld(aQso);
   Result := '';

   if declared.QTH and
      held.QTH then
      begin
      Result := Result + ADIFReceivedQTHFields(aQso);
      end;

   if declared.Precedence and
      held.Precedence then
      begin
      Result := Result + EmitADIFField('PRECEDENCE', string(aQso.Precedence));
      end;
   if declared.Check and
      held.Check then
      begin
      Result := Result + EmitADIFField('CHECK', PadInt(aQso.Check, 2));
      end;

   if declared.Name and
      held.Name then
      begin
      Result := Result + EmitADIFField('NAME', string(aQso.Name));
      end;

   (* WHICH TAG THE POWER FIELD GOES TO IS THE CONTEST'S: it holds the FOC
      membership number for the FOC Marathon, the power class letter for the
      ALL JA, a power for everything else. *)
   (* RX_PWR IS AN ADIF NUMBER (watts). A power that is a word -- ARRL DX's
      'K' and 'KW' -- is not one and is left out: it is already in SRX_STRING.
      A contest's own APP_ tag (the membership number, the class letter) is
      not so restricted. *)
   if declared.Power and
      held.Power and
      ((ADIFPowerTag <> 'RX_PWR') or IsADIFNumber(string(aQso.Power))) then
      begin
      Result := Result + EmitADIFField(ADIFPowerTag, string(aQso.Power));
      end;

   (* SRX / STX, the numeric serials. Two "unset" sentinels are in use:
        $FFFF (65535) -- set by uADIF.InitContestExchangeForParse for records
                         built from imported ADIF
        -1            -- left in place by live-entry and binary-log paths for
                         contests that don't use a serial (Field Day on the SRX
                         side: ExchString carries class and section)
      Without the > 0 guard a Field Day record would write <SRX:5>000-1,
      because PadInt(-1, 5) is the text "000-1". *)
   if declared.QSONumber and
      held.QSONumber then
      begin
      Result := Result + EmitADIFField('SRX', PadInt(aQso.NumberReceived, 5));
      end;

   (* STX is OURS, not a received field -- see the declaration. *)
   if (aQso.NumberSent > 0) and
      (aQso.NumberSent <> $FFFF) then
      begin
      Result := Result + EmitADIFField('STX', PadInt(aQso.NumberSent, 5));
      end;

   (* A 10-10 number is never 0, so a zero is as unset as the $FFFF the parse
      leaves for a non-member: the old test wrote <TEN_TEN:5>00000 for any
      path that left the field 0. *)
   if declared.TenTenNum and
      held.TenTenNum then
      begin
      Result := Result + EmitADIFField('TEN_TEN', PadInt(aQso.TenTenNum, 5));
      end;

   if declared.Age and
      held.Age then
      begin
      Result := Result + EmitADIFField('AGE', PadInt(aQso.Age, 3));
      end;
end;

(* The word of aText that the session's lookup resolves to aDomesticQTH, upper
   case; '' when none does. *)
function WordOfDomesticQTH(const aSession: TADIFImportSession;
                           const aText: string;
                           const aDomesticQTH: string): string;
var
   position: integer;
   word, domesticQTH, multiplier: string;
begin
   Result := '';
   if (aDomesticQTH = '') or (not Assigned(aSession.ResolveDomesticQTH)) then
      begin
      Exit;
      end;
   position := 1;
   word := NextBlankSeparatedWord(aText, position);
   while (word <> '') and (Result = '') do
      begin
      if (not StringIsAllNumbers(word))                                  and
         aSession.ResolveDomesticQTH(word, domesticQTH, multiplier)      and
         UnicodeSameText(domesticQTH, aDomesticQTH)                      then
         begin
         Result := UpperCase(word);
         end;
      word := NextBlankSeparatedWord(aText, position);
      end;
end;

function IsCQZone(aZone: integer): boolean;
begin
   Result := (aZone >= 1) and
             (aZone <= CQ_ZONE_MULTIPLIERS);
end;

procedure TContestBase.ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                       const aSession: TADIFImportSession;
                                       var aExch: ContestExchange);
var
   received: string;
begin
   (* THE CLASSLESS FALLBACK, transcribed from the `else` of
      MainUnit.ApplyContestSpecificADIFTail. The first test is the open
      contest's grid-square answers (its multiplier, since M11 S6 part 1b;
      its exchange, since S9b -- which were the session's exchange kinds),
      and the last is the open contest's multiplier flag, so none of it
      names a contest. *)
   if aSession.CountsGridSquares                            or
      aSession.ReceivesGridSquare                           then
      begin
      aExch.QTHString   := ShortString(aTemps.GridSquare);
      aExch.DomesticQTH := ShortString(aTemps.GridSquare);
      aExch.ExchString  := ShortString(IntToStr(aExch.RSTReceived) + ' ' +
                                       aTemps.GridSquare);
      end
   else if aSession.DoingDomesticMults then
      begin
      if aExch.QTHString <> '' then
         begin
         (* The ADIF QTH tag carries the county or state code unambiguously
            for state QSO parties. Prefer it when present: it is the
            operator's literal value, where SRX_STRING below carries the
            RST and any other field of the exchange ("59 MON").
            RESOLVED, NOT COPIED (issue 275 item 2, the QSO-party half of
            issue 265): ImportDomesticQTH stores what typed entry stores --
            an alias as the file's QTH and its multiplier key -- and keeps
            the text as written when the table does not know it: an explicit
            QTH tag is the record's own statement (review M5 follow-up). *)
         ImportDomesticQTH(aSession, string(aExch.QTHString), aExch);
         end
      else
         begin
         (* NO QTH TAG: THE WORDS OF SRX_STRING THAT ARE NOT NUMBERS -- issue
            329, 2026-11-15, through the helper the issue 328 imports share
            (ImportDomesticQTHWords), resolved the same way. This took the
            ALPHA PREFIX of the raw SRX_STRING, which TR4W writes RST first,
            so '599 CT' gave '' and OK/OM DX SSB (which has no import of its
            own) read differently from OK/OM DX CW. A word of letters and
            digits is now kept whole ('MO12' is an RDA district, not 'MO').
            An SRX_STRING of numbers only writes nothing, as before (the
            prefix was ''). The QTH tag branch above is NOT routed through
            the helper: a QTH tag of digits ('45') is the operator's literal
            value and is kept. Text DERIVED from SRX_STRING follows typed
            entry's word rule since review M5 (ImportDerivedDomesticQTH). *)
         ImportDomesticQTHWords(aTemps, aSession, aExch, received);
         (* IN A QSO PARTY THE PLACE IS THE QTH, as typed entry stores it (issue
            562). It was left empty, and whatever asks for the QTH -- the STATE
            and the CNTY of the export, the grid -- had none. *)
         if IsUSQSOParty or WritesADIFCounty then
            begin
            aExch.QTHString := ShortString(
               WordOfDomesticQTH(aSession, received, string(aExch.DomesticQTH)));
            end;
         end;
      end
   else
      begin
      aExch.ExchString := ShortString(aTemps.SRX_String);
      end;

   (* THE RECEIVED YEAR, for a contest that states one -- issue 298, stage 2.
      Here, once the whole record is in, and not at the CQZ tag, because
      CONTEST_ID may come after it. See ApplyImportedReceivedYear. A contest
      that states no kind is untouched: its zone slot is a zone. *)
   if ReceivedYearKind <> rykNone then
      begin
      ApplyImportedReceivedYear(ReceivedYearKind, aTemps.SRX_String, aExch);
      end;
end;

function TContestBase.ParseReceivedExchange(const aText: string;
                                            const aSession: TReceivedExchangeSession;
                                            var aExch: ContestExchange;
                                            out aErrorMessage: string): boolean;
var
   formatOwner: TContestBase;
begin
   (* The plain parse in the contest's format -- see the declaration. *)
   aErrorMessage := '';
   formatOwner := aSession.ExchangeFormatOf;
   if formatOwner = nil then
      begin
      formatOwner := Self;
      end;
   Result := formatOwner.ParseReceivedExchangeFormat(aText, aSession.Parsers, aExch);
end;

function TContestBase.ParseReceivedExchangeFormat(const aText: string;
                                                  aParsers: TExchangeParsers;
                                                  var aExch: ContestExchange): boolean;
begin
   (* No format: what the machine gave UnknownExchange -- see the
      declaration. *)
   Result := False;
end;

procedure TContestBase.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   (* None: the old `case` had no arm for most shapes -- see the
      declaration. *)
end;

function TContestBase.DefaultSignalReport: string;
begin
   Result := CW_DEFAULT_REPORT;
end;

procedure TContestBase.SetUpDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   WriteDefaultExchangeMessages(aMessages);
end;

function TContestBase.MayBeACallsign(const aWord: string): boolean;
begin
   Result := True;
end;

function TContestBase.PassesOnReceivedQTH: boolean;
begin
   Result := False;
end;

function TContestBase.QTHPassedOn(const aMy: TMyStationExchange): string;
begin
   Result := '';
end;

function TContestBase.RememberedExchange(const aQso: ContestExchange;
                                         out aText: string): boolean;
begin
   (* The engine joins the received fields -- see the declaration. *)
   aText := '';
   Result := False;
end;

function TContestBase.PrefillJoinsTypedText(const aPrefill: string): boolean;
begin
   (* What is typed at the start is a word of its own. *)
   Result := False;
end;

function TContestBase.ExchangeMayBePrefilledFromOutside: boolean;
begin
   Result := True;
end;

function TContestBase.ExchangeMayBePrefilledFromCountryFile: boolean;
begin
   Result := True;
end;

function TContestBase.ExchangeMayBePrefilledFromThisLog: boolean;
begin
   Result := True;
end;

function TContestBase.InitialExchangeFromCall(const aCall: string;
                                              const aCountryID: string;
                                              out aExchange: string): boolean;
begin
   aExchange := '';
   Result := False;
end;

function TContestBase.CallHistoryFields: TCallHistoryFields;
begin
   (* No call history -- see the declaration. *)
   Result := nil;
end;

function TContestBase.CallHistoryFileName: string;
begin
   (* The site's name, else none -- see the declaration. *)
   Result := '';
   if CallHistorySiteName <> '' then
      begin
      Result := CallHistorySiteName + '.txt';
      end;
end;

function TContestBase.CallHistorySiteName: string;
begin
   (* No site file -- see the declaration. *)
   Result := '';
end;

function TContestBase.CallHistorySourceURL: string;
begin
   (* The site file -- see the declaration. *)
   Result := '';
end;

function TContestBase.CallHistorySourceConverter: TCallHistorySourceConverter;
begin
   (* The body is a call history file already -- see the declaration. *)
   Result := nil;
end;

function TContestBase.MyStateIsASubdivision(const aMyState: string): boolean;
begin
   (* MY STATE is a place -- see the declaration. *)
   Result := True;
end;

function TContestBase.ADIFMySpecialInterest(const aFacts: TQsoMyFacts;
                                            out aSig, aSigInfo: string): boolean;
begin
   (* No club, no MY_SIG -- see the declaration. *)
   aSig := '';
   aSigInfo := '';
   Result := False;
end;

(* THE SHARED HALF OF ADIFMySpecialInterest for a club contest: the row's
   member number, else its my_state when the contest says that is no place
   (a number held in MY STATE before schema 15). '' when the row sent none. *)
function ClubMemberNumberOfFacts(aContest: TContestBase;
                                 const aFacts: TQsoMyFacts): string;
begin
   Result := Trim(UTF8Decode(aFacts.MemberNo));
   if (Result = '') and (Trim(string(aFacts.State)) <> '') and
      (not aContest.MyStateIsASubdivision(string(aFacts.State))) then
      begin
      Result := Trim(string(aFacts.State));
      end;
end;

function TContestBase.CallHistoryLegacyFileName: string;
begin
   (* No legacy name -- see the declaration. *)
   Result := '';
end;

function TContestBase.FormatADIFReceivedExchange(const aQso: ContestExchange;
                                                 aExchangeCarriesRST: boolean): string;
begin
   (* PostUnit's SRX_STRING arm, moved -- see the declaration. A received
      year is written from its field (issue 298 stage 3). *)
   if ReceivedYearKind <> rykNone then
      begin
      if aExchangeCarriesRST then
         begin
         Result := RSTAndReceivedYearText(IntToStr(aQso.RSTReceived),
                                          ReceivedYearKind, aQso);
         end
      else
         begin
         Result := ReceivedYearTextOf(ReceivedYearKind, aQso);
         end;
      end
   else if aExchangeCarriesRST then
      begin
      Result := ResolveSRXString(aQso);
      end
   else
      begin
      Result := string(aQso.ExchString);
      end;
end;

function TContestBase.EmitADIFExchangeFields(const aMy: TMyStationExchange;
                                             const aQso: ContestExchange;
                                             aExchangeCarriesRST: boolean): string;
begin
   (* PostUnit's SRX_STRING line, moved -- see the declaration. *)
   Result := EmitADIFField('SRX_STRING',
      FormatADIFReceivedExchange(aQso, aExchangeCarriesRST));
end;

function TContestBase.GetADIFPowerTag: string;
begin
   Result := 'RX_PWR';
end;

function TContestBase.GetWritesADIFContestId: boolean;
begin
   Result := True;
end;

function TContestBase.ValidateDXQTH(const aQTH: string;
                                    out aResolved: string;
                                    out aErrorMessage: string): boolean;
begin
   aResolved := aQTH;
   aErrorMessage := '';
   Result := False;
end;

(* The two answers every Field-Day-shaped contest gives, with the extras it
  allows passed in. 'DX' and an empty exchange are common to both runnings;
  Winter Field Day adds 'MX'. *)
function TContestBase.ValidateDXQTHAllowing(const aQTH: string;
                                            const aAlsoAllowed: string;
                                            out aResolved: string;
                                            out aErrorMessage: string): boolean;
begin
   aErrorMessage := '';
   Result := True;

   if (aQTH = 'DX') or (aQTH = '') then
      begin
      (* An empty exchange from a DX station means DX -- the class alone. *)
      aResolved := 'DX';
      Exit;
      end;

   if (aAlsoAllowed <> '') and (aQTH = aAlsoAllowed) then
      begin
      aResolved := aQTH;
      Exit;
      end;

   aResolved := aQTH;
   aErrorMessage := TC_ARRLFIELDDAYIMPROPERDXEXCHANGE;
   Result := False;
end;

function TContestBase.RequireReceivedGrid(aAccepted: boolean;
                                          const aExch: ContestExchange;
                                          var aErrorMessage: string): boolean;
begin
   (* See the declaration. *)
   Result := aAccepted;
   if aAccepted and (aExch.DomesticQTH = '') then
      begin
      aErrorMessage := SExchangeGridRequired;
      Result := False;
      end;
end;

function TContestBase.ValidateCountAndLetterClass(const aClass: string;
                                                  const aValidLetters: string;
                                                  const aBadClassMessage: string;
                                                  out aErrorMessage: string): boolean;
begin
   (* THE RULE IS uStationFieldCheck.CheckCountAndLetterClass, lifted there
     line for line on 2026-11-16 when the Preferences Station page became its
     second user (MY FD CLASS). What stays here is the contest's message. *)
   Result := False;
   aErrorMessage := '';
   case CheckCountAndLetterClass(aClass, aValidLetters) of
      calcBadCount:
         begin
         aErrorMessage := TC_IMPROPERTRANSMITTERCOUNT;
         end;
      calcBadLetter:
         begin
         aErrorMessage := aBadClassMessage;
         end;
      else
         begin
         Result := True;
         end;
   end;
end;

(* ------------------------------------------------------------------------ *)
(* SET-UP -- M7a                                                            *)
(* ------------------------------------------------------------------------ *)

procedure TContestBase.SendOnlyAStateStatedForThisContest(const aStation: TStationContext;
                                                          aSession: TSessionDefaults);
begin
   if not aStation.MyStateStatedForContest then
      begin
      aSession.SentState := '';
      end;
end;

procedure TContestBase.DescribeSession(const aStation: TStationContext;
                                       aSession: TSessionDefaults);
begin
   (* Nothing: see the declaration. *)
end;

procedure TContestBase.DescribeDigitalMessages(const aStation: TStationContext;
                                               aSession: TSessionDefaults);
begin
   (* Nothing: see the declaration. *)
end;

function TContestBase.StateOrDXOf(const aStation: TStationContext): string;
var
   my: TMyStationExchange;
begin
   my := Default(TMyStationExchange);
   my.MyState := aStation.MyState;
   Result := SentStateOrDX(my);
end;

function TContestBase.CQExchangeDefault(const aStation: TStationContext): string;
begin
   Result := '';
end;

function TContestBase.RepeatSPExchangeDefault(const aStation: TStationContext): string;
begin
   Result := '';
end;

(* ------------------------------------------------------------------------ *)
(* THE DISPLAY AND THE REPORTS -- M9a                                        *)
(* ------------------------------------------------------------------------ *)

function TContestBase.GetQSOPartyArea: string;
begin
   (* Not a QSO party: no area. Every one of the 22 parties answers for
      itself (M10 S5). The free function QSOPartyAreaName that read the
      QSOParties entry is deleted (M10 S6). *)
   Result := '';
end;

function TContestBase.NewContestValueRefusal(aField: TNewContestField;
                                             const aValue: string): string;
begin
   (* Every value accepted -- see the declaration. *)
   Result := '';
end;

(* NO SHAPE DECLARED: a contest that states none never highlights (issue 460). *)
procedure TContestBase.DescribeReceivedExchangeShape(aShape: TExchangeShape);
begin
end;

procedure TContestBase.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
var
   area: string;
begin
   (* uNewContest's head, keyed on the trait: a US state QSO party asks for
      the county or the state, in words that name the host twice -- see the
      declaration. *)
   if IsUSQSOParty then
      begin
      area := QSOPartyArea;
      aPrompts.AskFieldWithComment(Format(TC_ENTERYOURCOUNTYORSTATEPOROVINCEDX,
                                          [area, area]),
                                   ncfMyState);
      end;
end;

function TContestBase.DescribeNewContestHostArea(out aArea: TNewContestHostArea): boolean;
begin
   (* The same trait as the head above, and the same field: the dialog's
      box governs the row that head asks for. See the declaration. *)
   aArea.Field := ncfMyState;
   aArea.Area := '';
   aArea.HostStates := '';
   aArea.PlacesFile := '';
   aArea.PlaceLabel := '';
   aArea.InsideNotice := '';
   aArea.OutsideTakesSection := False;
   Result := IsUSQSOParty;
   if Result then
      begin
      (* A single-state party's area is its HostState; a multi-state party
         (the 7QP) has none and states its own list. *)
      aArea.Area := QSOPartyArea;
      aArea.HostStates := HostState;
      aArea.PlacesFile := DomesticFileName;
      end;
end;

function TContestBase.DescribeNewContestHome(out aHome: TNewContestHome): boolean;
begin
   (* No check -- see the declaration. *)
   aHome.Countries := '';
   aHome.Continent := UnknownContinent;
   aHome.HomeIsInside := True;
   Result := False;
end;

function TContestBase.HomeIsDomesticCountries(out aHome: TNewContestHome): boolean;
var
   station: TStationContext;
   session: TSessionDefaults;
   i: integer;
begin
   aHome.Countries := '';
   aHome.Continent := UnknownContinent;
   aHome.HomeIsInside := True;

   (* A STATION WITH NO COUNTRY YET -- the dialog has not set one up. A
      DescribeSession that adds its list only for a station already inside
      (PACC) answers none here, and that override must say its region
      itself. *)
   station := Default(TStationContext);
   session := TSessionDefaults.Create;
   try
      DescribeSession(station, session);
      for i := 0 to session.DomesticCountryCount - 1 do
         begin
         aHome.Countries := Trim(aHome.Countries + ' ' + session.DomesticCountry(i));
         end;
   finally
      session.Free;
      end;
   Result := aHome.Countries <> '';
end;

function TContestBase.CabrilloContestName(const aContestTitle: string;
                                          const aSessionName: string): string;
begin
   Result := CabrilloName;
end;

function TContestBase.CabrilloHeaderLinesBeforeTag(const aTagName: string;
                                                   const aTagValue: string;
                                                   const aStation: TStationContext): string;
begin
   Result := '';
end;

function TContestBase.CabrilloModeString(aMode: ModeType;
                                         aExtMode: ExtendedModeType): string;
begin
   Result := FormatCabrilloMode(aMode, aExtMode, False);
end;

function TContestBase.CanonicalReceivedExchange(const aQso: ContestExchange): string;
begin
   (* The exchange as the operator typed it -- what uExchangeBuilder sent for
      a contest it did not name, "no worse, and avoids fabricating fields".
      A received year is read from its field (issue 298 stage 3). *)
   if ReceivedYearKind <> rykNone then
      begin
      Result := RSTAndReceivedYearText(RSTReceivedText(aQso), ReceivedYearKind, aQso);
      end
   else
      begin
      Result := Trim(string(aQso.ExchString));
      end;
end;

function TContestBase.ScorePostingMultiplierType(aKind: RemainingMultiplierType;
                                                 aAllModes: boolean): string;
const
   (* LOGSUBS2's GetScoresMults, the labels every contest but WRTC posted. *)
   LABELS: array[RemainingMultiplierType] of string =
      ('', 'state', 'country', 'zone', 'prefix');
begin
   Result := LABELS[aKind];
   (* A CONTEST WHOSE DOMESTIC MULTIPLIER IS A GRID SQUARE (RTC, the ARRL VHF
     contests) says so itself, through its own trait, and the scorer's type
     list has the word: gridsquare. 'state' told it a grid was a state
     (RTC, 2026-11-01). *)
   if (aKind = rmDomestic) and HasGridSquareMultiplier then
      begin
      Result := 'gridsquare';
      end;
end;

function TContestBase.GetTotalsDisplay: TTotalsDisplay;
begin
   (* What uTotal showed for every contest it did not name. *)
   Result.ShowsModeShares := False;
   Result.DomesticMultsCaption := TC_DOMMULTS;
   Result.DomesticMultsCaptionCW := 'CW Dom';
   Result.DomesticMultsCaptionPhone := 'Ph Dom';
   Result.PrefixMultsCaption := TC_PREFIX;
   Result.PrefixMultsCaptionCW := 'CW Pfxs';
   Result.PrefixMultsCaptionPhone := 'Ph Pfxs';
   (* THE ZONE ROW COUNTS YEARS in a contest that states a received year
      (issue 298 stage 3; the European HF Championship's and KVP's own
      override until then): the kind decides, so a new year contest gets the
      row for free. 'Years' is right for a count of years licensed too. *)
   if ReceivedYearKind <> rykNone then
      begin
      Result.ZoneMultsCaption := STotalsLicenseYearMults;
      Result.ZoneMultsCaptionCW := 'CW Years';
      Result.ZoneMultsCaptionPhone := 'Ph Years';
      end
   else
      begin
      Result.ZoneMultsCaption := TC_ZONE;
      Result.ZoneMultsCaptionCW := 'CW Zone';
      Result.ZoneMultsCaptionPhone := 'Ph Zone';
      end;
end;

function TContestBase.GetPrefixColumnHeading: string;
begin
   Result := string(ColumnsArray[logColPrefixMult].Text);
end;

function TContestBase.GetQTHColumnHeading: string;
begin
   Result := string(ColumnsArray[logColQTH].Text);
end;

function TContestBase.GetQTHColumnItemsPerLine: integer;
begin
   Result := 0;
end;

(* See the property ZoneColumnHeading. The kind decides (issue 298 stage 3).
   rykYearsLicensed would be labelled 'Year' too -- a count; no contest of
   that kind exists, and its own heading is its first commit's question. *)
function TContestBase.GetZoneColumnHeading: string;
begin
   if ReceivedYearKind <> rykNone then
      begin
      Result := SLogColumnLicenseYear;
      end
   else
      begin
      Result := string(ColumnsArray[logColZoneMult].Text);
      end;
end;

(* See the property MyZoneIsAStationZone. *)
function TContestBase.GetMyZoneIsAStationZone: boolean;
begin
   Result := ReceivedYearKind = rykNone;
end;

(* See the property ReceivedYearKind. *)
function TContestBase.GetReceivedYearKind: TReceivedYearKind;
begin
   Result := rykNone;
end;

function TContestBase.GetSummarySheet: TSummarySheetLayout;
begin
   Result.MultiplierPerBandModeRow := False;
   Result.ClaimedScoreIsQSOPoints := False;
end;

function TContestBase.Get3830Summary: T3830SummaryLayout;
begin
   (* What PostUnit.ExportTo3830Scores showed for every contest until a
      contest could say: ONE column, 'Mults', adding every kind the sheet
      counts. See the property. *)
   SetLength(Result.MultiplierColumns, 1);
   Result.MultiplierColumns[0] := Make3830Column('Mults',
                                                 [rmDomestic, rmDX, rmZone, rmPrefix]);
end;

function TContestBase.GetRequiresCabrilloLocation: boolean;
begin
   Result := False;
end;

function TContestBase.GetReportsRunningScore: boolean;
begin
   Result := True;
end;

function TContestBase.GetPermittedOperatingAids: TOperatingAids;
begin
   Result := [oaSuperCheckPartial, oaDXCluster, oaScorePosting];
end;

function TContestBase.GetOffersQTCs: boolean;
begin
   Result := False;
end;

function TContestBase.GetQTCsOnlyWithEurope: boolean;
begin
   Result := False;
end;

function TContestBase.GetOffersParkTools: boolean;
begin
   Result := False;
end;

procedure TContestBase.DescribeWorkedStation(aContact: TWorkedStationFacts);
begin
   (* Nothing -- see the declaration. *)
end;

constructor TWorkedStationFacts.Create(const aQso: ContestExchange);
begin
   inherited Create;
   FQso := aQso;
end;

procedure TWorkedStationFacts.State(const aText: string);
begin
   FTexts[wsfState] := Trim(aText);
end;

function TWorkedStationFacts.GetText(aFact: TWorkedStationFact): string;
begin
   Result := FTexts[aFact];
end;

(* THE RECORD'S FIELD FOR ONE FACT, read and written here only. *)
function WorkedStationField(const aQso: ContestExchange; aFact: TWorkedStationFact): string;
begin
   Result := '';
   case aFact of
      wsfState:
         begin
         Result := string(aQso.DomesticQTH);
         end;
   end;
end;

procedure SetWorkedStationField(var aQso: ContestExchange; aFact: TWorkedStationFact;
                                const aText: string);
begin
   case aFact of
      wsfState:
         begin
         (* The key follows it: SetMultFlags fills the key only when blank. *)
         aQso.DomesticQTH := ShortString(aText);
         aQso.DomMultQTH := ShortString(aText);
         end;
   end;
end;

(* MAY THE FACT BE STORED IN THIS CONTEST? The state's field is the domestic
   multiplier's too, so only where the state is no multiplier. *)
function TakesWorkedStationFact(aContest: TContestBase; aFact: TWorkedStationFact): boolean;
begin
   Result := False;
   case aFact of
      wsfState:
         begin
         Result := aContest.EditsWorkedState;
         end;
   end;
end;

function WorkedStationFactsOf(aContest: TContestBase;
                              const aQso: ContestExchange): TWorkedStationFacts;
begin
   Result := TWorkedStationFacts.Create(aQso);
   aContest.DescribeWorkedStation(Result);
end;

procedure CompleteReceivedContact(aContest: TContestBase; var aQso: ContestExchange);
var
   facts: TWorkedStationFacts;
   fact: TWorkedStationFact;
begin
   if aContest = nil then
      begin
      Exit;
      end;
   facts := WorkedStationFactsOf(aContest, aQso);
   try
      for fact := Low(TWorkedStationFact) to High(TWorkedStationFact) do
         begin
         if (facts.Texts[fact] <> '')                 and
            (WorkedStationField(aQso, fact) = '')     and
            TakesWorkedStationFact(aContest, fact)    then
            begin
            SetWorkedStationField(aQso, fact, facts.Texts[fact]);
            end;
         end;
   finally
      facts.Free;
   end;
end;

procedure RecompleteReceivedContact(aContest: TContestBase; const aBefore: ContestExchange;
                                    var aAfter: ContestExchange);
var
   was: TWorkedStationFacts;
   now: TWorkedStationFacts;
   fact: TWorkedStationFact;
   held: string;
begin
   if aContest = nil then
      begin
      Exit;
      end;
   was := WorkedStationFactsOf(aContest, aBefore);
   now := WorkedStationFactsOf(aContest, aAfter);
   try
      for fact := Low(TWorkedStationFact) to High(TWorkedStationFact) do
         begin
         held := WorkedStationField(aAfter, fact);
         if (was.Texts[fact] <> now.Texts[fact])            and
            (held = WorkedStationField(aBefore, fact))      and
            ((held = '') or (held = was.Texts[fact]))       and
            TakesWorkedStationFact(aContest, fact)          then
            begin
            SetWorkedStationField(aAfter, fact, now.Texts[fact]);
            end;
         end;
   finally
      now.Free;
      was.Free;
   end;
end;

function TContestBase.GetEditsWorkedState: boolean;
begin
   Result := False;
end;

(* The sponsor's submission portal is the ARRL's only for an ARRL contest --
   see the property SubmitsLogToARRL. *)
function TContestBase.GetSubmitsLogToARRL: boolean;
begin
   Result := False;
end;

(* No sponsor overlays: the standard list alone -- see the property
   CabrilloOverlayCategories. *)
function TContestBase.GetCabrilloOverlayCategories: TArray<string>;
begin
   Result := nil;
end;

(* No sponsor station list: the standard one -- see the property
   CabrilloStationCategories. *)
function TContestBase.GetCabrilloStationCategories: TArray<string>;
begin
   Result := nil;
end;

function TContestBase.GetIsActive: boolean;
begin
   Result := True;
end;

function TContestBase.GetShowsContestStatus: boolean;
begin
   Result := True;
end;

(* See the declaration: True is the documented, pinned default. *)
function TContestBase.GetHasQSOPoints: boolean;
begin
   Result := True;
end;

function TContestBase.GetMaximumContestDates: integer;
begin
   Result := 10;
end;

function TContestBase.GetMinimumOffTimeMinutes: integer;
begin
   Result := 30;
end;

function TContestBase.GetBandStepIncludesWARC: boolean;
begin
   Result := False;
end;

function TContestBase.GetPowerFieldIsFOCNumber: boolean;
begin
   Result := False;
end;

function TContestBase.CallEntryFrequencyWarning(aFreqKHz: integer;
                                                aMode: ModeType): string;
begin
   Result := '';
end;

function TContestBase.ContestOpenNotice(aCurrentYear: integer): string;
begin
   Result := '';
end;

function TContestBase.HostAreaRefusalText: string;
begin
   (* The shared words -- see the declaration. *)
   Result := '';
end;

function TContestBase.StationFactProblem(aFact: TStationFact;
                                         const aValue: string): string;
begin
   Result := '';
end;

procedure TNewContestPrompts.AddChoice(aKind: TNewContestPromptKind;
                                       aField: TNewContestField;
                                       const aText, aRowLabel: string);
var
   n: integer;
begin
   n := Length(FOnChoice);
   SetLength(FOnChoice, n + 1);
   FOnChoice[n].Kind := aKind;
   FOnChoice[n].Field := aField;
   FOnChoice[n].Text := aText;
   FOnChoice[n].RowLabel := aRowLabel;
   FOnChoice[n].Pattern := '';
   FOnChoice[n].InputType := nitAny;
end;

procedure TNewContestPrompts.AddStartUpField(aField: TNewContestField;
                                             const aRowLabel, aPrompt,
                                             aPattern: string;
                                             aType: TNewContestInputType);
begin
   AddChoice(npkFieldWithComment, aField, aPrompt, aRowLabel);
   FOnChoice[High(FOnChoice)].Pattern := aPattern;
   FOnChoice[High(FOnChoice)].InputType := aType;
end;

procedure TNewContestPrompts.AskField(aField: TNewContestField);
begin
   AddChoice(npkField, aField, '', '');
end;

procedure TNewContestPrompts.AskFieldWithComment(const aComment: string;
                                                 aField: TNewContestField);
begin
   AddChoice(npkFieldWithComment, aField, aComment, '');
end;

procedure TNewContestPrompts.AskFieldWithCommentAndLabel(const aComment: string;
                                                         aField: TNewContestField;
                                                         const aRowLabel: string);
begin
   AddChoice(npkFieldWithComment, aField, aComment, aRowLabel);
end;

procedure TNewContestPrompts.OfferIAmIn(const aRegion: string);
begin
   (* The field is not read for a box; ncfMyState is its zero. *)
   AddChoice(npkIAmIn, ncfMyState, aRegion, '');
end;

procedure TNewContestPrompts.OfferIAmInCaption(const aCaption: string);
begin
   AddChoice(npkIAmInCaption, ncfMyState, aCaption, '');
end;

procedure TNewContestPrompts.AskFieldWithCommentWhenInside(const aComment: string;
                                                           aField: TNewContestField);
begin
   AskFieldWithCommentAndLabelWhenInside(aComment, aField, '');
end;

procedure TNewContestPrompts.AskFieldWithCommentAndLabelWhenInside(const aComment: string;
                                                                   aField: TNewContestField;
                                                                   const aRowLabel: string);
var
   n: integer;
begin
   n := Length(FWhenInside);
   SetLength(FWhenInside, n + 1);
   FWhenInside[n].Kind := npkFieldWithComment;
   FWhenInside[n].Field := aField;
   FWhenInside[n].Text := aComment;
   FWhenInside[n].RowLabel := aRowLabel;
   FWhenInside[n].InputType := nitAny;
end;

procedure TNewContestPrompts.AskParkListWhenInside(const aComment: string);
begin
   AskFieldWithCommentWhenInside(aComment, ncfMyPark);
   FWhenInside[High(FWhenInside)].InputType := nitParkList;
end;

procedure TNewContestPrompts.AskParkStateWhenInside(const aComment, aRowLabel: string);
begin
   AskFieldWithCommentAndLabelWhenInside(aComment, ncfMyState, aRowLabel);
   FWhenInside[High(FWhenInside)].InputType := nitParkState;
end;

function TNewContestPrompts.ChoiceCount: integer;
begin
   Result := Length(FOnChoice);
end;

function TNewContestPrompts.Choice(aIndex: integer): TNewContestPrompt;
begin
   Result := FOnChoice[aIndex];
end;

function TNewContestPrompts.InsideCount: integer;
begin
   Result := Length(FWhenInside);
end;

function TNewContestPrompts.Inside(aIndex: integer): TNewContestPrompt;
begin
   Result := FWhenInside[aIndex];
end;

procedure TSessionDefaults.Stated(aValue: TSessionValue);
begin
   Include(FStated, aValue);
end;

function TSessionDefaults.IsStated(aValue: TSessionValue): boolean;
begin
   Result := aValue in FStated;
end;

procedure TSessionDefaults.SetExchange(aValue: ExchangeType);
begin
   FExchange := aValue;
   Stated(svExchange);
end;

procedure TSessionDefaults.SetBand(aValue: BandType);
begin
   FBand := aValue;
   Stated(svBand);
end;

procedure TSessionDefaults.SetMode(aValue: ModeType);
begin
   FMode := aValue;
   Stated(svMode);
end;

procedure TSessionDefaults.SetDomesticMultByBand(aValue: TAdditionalMultByBand);
begin
   FDomesticMultByBand := aValue;
   Stated(svDomesticMultByBand);
end;

procedure TSessionDefaults.SetInitialExchange(aValue: InitialExchangeType);
begin
   FInitialExchange := aValue;
   Stated(svInitialExchange);
end;

procedure TSessionDefaults.SetDXCCMultByBand(aValue: TAdditionalMultByBand);
begin
   FDXCCMultByBand := aValue;
   Stated(svDXCCMultByBand);
end;

procedure TSessionDefaults.SetMinitourDuration(aValue: TTourDuration);
begin
   FMinitourDuration := aValue;
   Stated(svMinitourDuration);
end;

procedure TSessionDefaults.SetContactsPerPage(aValue: TContactsPerPage);
begin
   FContactsPerPage := aValue;
   Stated(svContactsPerPage);
end;

function TSessionDefaults.GetFlag(aIndex: integer): boolean;
begin
   Result := FFlags[TSessionValue(aIndex)];
end;

procedure TSessionDefaults.SetFlag(aIndex: integer; aValue: boolean);
begin
   FFlags[TSessionValue(aIndex)] := aValue;
   Stated(TSessionValue(aIndex));
end;

function TSessionDefaults.GetText(aIndex: integer): string;
begin
   Result := FTexts[TSessionValue(aIndex)];
end;

procedure TSessionDefaults.SetText(aIndex: integer; const aValue: string);
begin
   FTexts[TSessionValue(aIndex)] := aValue;
   Stated(TSessionValue(aIndex));
end;

procedure TSessionDefaults.UseRSTQSONumberExchangeMemories;
begin
   Stated(svRSTQSONumberExchangeMemories);
end;

procedure TSessionDefaults.UseOperatorNameSet;
begin
   Stated(svOperatorNameSet);
end;

procedure TSessionDefaults.AddDomesticCountry(const aID: string);
var
   n: integer;
begin
   n := Length(FDomesticCountries);
   SetLength(FDomesticCountries, n + 1);
   FDomesticCountries[n] := aID;
end;

procedure TSessionDefaults.AddDomesticCountries(const aIDs: array of string);
var
   i: integer;
begin
   for i := Low(aIDs) to High(aIDs) do
      begin
      AddDomesticCountry(aIDs[i]);
      end;
end;

function TSessionDefaults.DomesticCountryCount: integer;
begin
   Result := Length(FDomesticCountries);
end;

function TSessionDefaults.DomesticCountry(aIndex: integer): string;
begin
   Result := FDomesticCountries[aIndex];
end;

procedure TSessionDefaults.AddMemory(aBank: TSessionMemoryBank; aMode: ModeType;
                                     aKey: TSessionMemoryKey; const aText: string);
var
   n: integer;
begin
   n := Length(FMemories);
   SetLength(FMemories, n + 1);
   FMemories[n].Bank := aBank;
   FMemories[n].Mode := aMode;
   FMemories[n].Key := aKey;
   FMemories[n].Text := aText;
end;

procedure TSessionDefaults.SetCQMemory(aMode: ModeType; aKey: TSessionMemoryKey;
                                       const aText: string);
begin
   AddMemory(smbCQ, aMode, aKey, aText);
end;

procedure TSessionDefaults.SetExchangeMemory(aMode: ModeType; aKey: TSessionMemoryKey;
                                             const aText: string);
begin
   AddMemory(smbExchange, aMode, aKey, aText);
end;

procedure TSessionDefaults.SetExchangeCaptionMemory(aMode: ModeType;
                                                    aKey: TSessionMemoryKey;
                                                    const aText: string);
begin
   AddMemory(smbExchangeCaption, aMode, aKey, aText);
end;

function TSessionDefaults.MemoryCount: integer;
begin
   Result := Length(FMemories);
end;

function TSessionDefaults.Memory(aIndex: integer): TSessionMemory;
begin
   Result := FMemories[aIndex];
end;

initialization
   logger := TLogLogger.GetLogger('uContestBase');

end.
