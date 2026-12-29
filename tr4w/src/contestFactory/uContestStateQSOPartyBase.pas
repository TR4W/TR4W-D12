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

(* SINGLE-STATE QSO PARTIES -- A MECHANISM BASE, AND A DELIBERATELY THIN ONE.

  NY4I, 2026-09-28: "qso parties should be the same base class in there somehow
  as they have many similarities".

  THE NAME CARRIES THE RULE, AND IT IS NOT AN ACCIDENT THAT IT IS LONG. This was
  TContestQSOPartyBase for about an hour, until NY4I ruled on NAQP: "NAQP is not
  really in the same league as a state qso party so no need to derive that from
  the base qso party." He is right, and a class called "QSO party base" would
  have invited exactly that derivation -- reasonably, because the name said so.
  A name that states the boundary is the cheapest guard available.

  WHICH KIND OF BASE THIS IS DECIDES WHAT MAY GO IN IT. ADDING_A_CONTEST.md
  draws the line: a FAMILY base (TContestARRLDXBase) is two runnings of ONE
  contest, where a rule change reaches both by definition. This is the other
  kind -- a shared MECHANISM across contests run by
  different people, and there are of the order of twenty sponsors involved. NY4I
  has already ruled on what that implies, about the two Field Days: "They keep
  diverging with rule changes each year."

  SO THE TEST FOR MEMBERSHIP IS NOT "DO FLORIDA AND MICHIGAN BOTH DO THIS". It
  is "could a sponsor change this next year without it being a different kind of
  contest". Almost everything two state parties appear to share fails that test,
  which is why this class is two members long.

  ---------------------------------------------------------------------------
  WHO BELONGS HERE

  THE SINGLE-STATE PARTIES WITH COUNTY MULTIPLIERS. Thirteen carried
  CountyLineAllowed: True in ContestsArray when this was written (fifteen by
  M10 S8, which deleted the table and kept that set as
  SplitsRoverCallOnExport), and a handful more are single-state with no flag
  set at all (Arizona, British Columbia, New York, Virginia) -- whose correct
  value is simply unknown rather than False. (The rover split is no longer
  that set: since Q90/Q94, 2026-10-14, every party here splits and strips.)

  NOT THE LOCUST QSO PARTY, which this list named until M3 (2026-10-01). It is
  a QSO party by name only: K6VVA's event, P 0 in its row, no host state and no
  counties. It is uContestLocustQP, directly on TContestBase.

  NOT NAQP (CW / SSB / RTTY). It is a QSO party by NAME only: its exchange is a
  name plus a state, province or country, its multipliers are not counties, and
  it has neither an in-state/out-of-state axis nor any county-line concept.
  Nothing this class holds would apply to it. That is a recorded decision, not
  an omission -- see the quotation above.

  NOT THE MULTI-STATE PARTIES, AND THAT ONE IS OPEN RATHER THAN SETTLED. 7QP,
  the New England QSO Party and the combined Indiana / 7th-area / New England /
  Delaware entry DO have county multipliers, so they are much closer to this
  base than NAQP is -- but MainUnit.pas already records why they are held apart:
  the CountyLineAllowed flag "is set to True only for the 13 single-state QSO
  parties (VC.pas). Multi-state QPs (7QP / NEQP / etc.) are deliberately not
  flagged -- they need their own per-state county-line handling, tracked
  separately."

  They are left out because designing for one speculatively is how a mechanism
  base becomes a family base with flags in it. A multi-state party should arrive
  and prove whether it fits.

  M7b (2026-10-02): 7QP and NEQP ARRIVED, AND DID NOT FIT. Each is its own
  class on TContestBase (uContestSevenQP, uContestNewEnglandQP): this base's
  out-of-state refusal and county-line rule assume ONE host state, and neither
  contest has ever been held to them. 7QP's row still makes set-up run the
  party head for it (its IsUSQSOParty), which is what it always did. Whether
  the multi-state parties want a base of their own is a design question in
  docs/CONTEST_OWNERSHIP_DESIGN.md (Q40).

  ---------------------------------------------------------------------------
  WHAT WAS MEASURED, FLORIDA AGAINST MICHIGAN, BEFORE WRITING THIS

    SHARED, AND IDENTICAL IN MECHANISM
      the P index in ContestsArray, giving a host state and a domestic file
      in-state versus out-of-state (FCONTEST.FoundMyStateInDomFile), which
        selects <state>.dom or <state>_cty.dom and sets MultipliersIsCounties
      county-line operation: a contact on a boundary is N separate QSOs
      Add_KVEKH6KL -- K, VE, KH6 and KL count as domestic countries
      TotalScore: points times mults, with no QSO-party arm at all

    NOT SHARED, THOUGH IT LOOKS IT
      THE EXCHANGE. Florida is RSTDomesticOrDXQTHExchange and Michigan is
        RSTDomesticQTHExchange -- different parsers, and the difference is real:
        Florida accepts a DX station's free-text QTH and Michigan does not.
      DX MULTIPLIERS. Florida counts DXCC outside the USA and Canada; Michigan
        counts none.
      QSO POINTS. Both are OnePhoneTwoCW, and that is a coincidence of two
        sponsors: California is three points flat, Texas is TwoPhoneThreeCW and
        North Carolina has a method of its own. Points stay in the class.
      THE CABRILLO RECEIVED COLUMN. Florida identifies a DX station by its DXCC
        PREFIX where every other contest on that arm uses the DXQTH text.
      THE COUNTY LINE ITSELF. Florida allows two counties; Michigan forbids
        simultaneous operation in more than one. Opposite ends of one axis --
        which is why the axis is on the base and the number is in the class.

  ONLY THE FIRST GROUP COULD HAVE COME IN HERE, AND MOST OF IT STILL DID NOT,
  because it is not a RULE a contest object answers -- FoundMyStateInDomFile
  reads a file, Add_KVEKH6KL mutates a global table, and both belong to FCONTEST
  until the setup migration (ADDING_A_CONTEST.md section 6.4). Putting a
  file-reading step behind a contest accessor would make a class that cannot be
  constructed in a test, which is the one property uContestBase was careful to
  buy.

  WHAT IS LEFT IS THE PART THAT IS PURE FACT: which state, and whether a county
  line may be claimed.

  COUNTY LINES ARE NOT A COLLECTION, AND THE DESIGN SURVIVED THE TEST. Florida's
  rules say a county-line contact "may be claimed as a separate QSO and
  multiplier from each county" -- so it is N log entries, not one entry with N
  keys, and TR4W already writes it that way: one row per county sharing the
  transmitted serial number, with ceClearDupeSheet set on the follow-ups so the
  generic dupe check does not blank them. The application owns that queue
  (LOGSTUFF.ApplyFirstQTHAndQueueRest and MainUnit.TEntryLegs);
  the contest states only HOW MANY counties are legal. Nothing here is ever
  handed a list. *)
unit uContestStateQSOPartyBase;

{$I tr4w.inc}

interface

uses
   (* TStringList -- the multi-province district-to-province map. *)
   Classes,
   VC,
   uQsoMyFacts,   (* TQsoMyFacts -- where a QSO was sent from *)
   (* TLogLogger -- ReportNoTableForYear writes to its caller's logger. *)
   Log4D,
   uContestBase;

const
   (* NO LIMIT IS ENFORCED ANYWHERE IN TR4W TODAY -- measured, not assumed:
      LOGSTUFF.ApplyFirstQTHAndQueueRest pushes EVERY valid county after the
      first onto uPendingCounties and MainUnit.TEntryLegs makes
      one QSO for each. Nothing counts them, so "two versus four" is a
      behaviour this program does not have.

      This value is what a QSO party means when it permits county-line
      operation without stating a limit, which is every party until somebody
      characterises one.

      IT LIVES HERE AND NOT ON TContestBase (moved 2026-09-29). It is only
      meaningful to a contest that HAS counties, and a constant reachable from
      the root invites the same mistake the accessors did. *)
   CountyLineCountiesUnlimited = High(integer);

type
   (* WHAT A PARTY TAKES AS A DX STATION'S LOCATION -- NY4I, 2026-11-27, and
      2026-12-23 (issue 481): "Since we know the prefix from the call, we do not
      actually have to log it. ... If they give a prefix, and it does not match,
      we should use that".

      A party STATES one (GetDXExchangeRule); the base's answer checks nothing,
      which is right for a party whose DX stations send the letters DX.
        dxrNotChecked   no check, no prefill
        dxrPrefix       the sponsor's log holds the country prefix. Nothing or
                        DX typed stores the prefix of the call's country, and an
                        older or imported DX exports as it
        dxrPrefixOrDX   the sponsor says "country" or "entity" and not how it is
                        written: DX is kept, and exported, as logged

      EITHER WAY ANY COUNTRY'S PREFIX IS TAKEN AS TYPED, and a word that is no
      prefix and no location the party knows is refused.

      NEVER WITH THE NUMBER-AND-LOCATION FORMAT: its engine parser puts the
      call's country in QTHString whatever a DX station sent, so there is
      nothing left to check. Such a party calls DXStationSentDXOrNothing or
      DXStationSentDXOrPrefix, whichever its sponsor and NY4I's ruling allow.
      uTestDXStationExchange walks the registry for it. *)
   TDXExchangeRule = (dxrNotChecked, dxrPrefix, dxrPrefixOrDX);

   TContestStateQSOPartyBase = class(TContestBase)
   private
      (* ReportNoTableForYear's latch: has this object reported, and for
         which year. One latch per object -- every party that reports has
         ONE year table. Main thread only, as the score is. *)
      FReportedNoTableForYear: boolean;
      FReportedNoTableYear: integer;

      (* A MULTI-PROVINCE PARTY'S COUNTY FILE AS KEY=PROVINCE -- read once, on
         the first ADIF STATE asked, by CountyFileHostState; nil until a read
         found the file (a missing file is asked again next time, so a test
         that points the dom directory at the tree is not stuck with an
         empty map). Owned and freed here. MAIN THREAD ONLY, as the export
         that asks it is: the identity object is shared, and this is its
         one lazily written field. *)
      FCountyHostStates: TStringList;

      (* THE SAME FILE AS KEY=^NAME (issues 133 and 87, 2026-11-20): every
         county key the file declares, with its display name ('' for none).
         Read by the same one read as FCountyHostStates (ReadCountyFile), on
         the first CNTY or MY_CNTY asked; nil until a read found the file.
         Owned and freed here; MAIN THREAD ONLY, as above. *)
      FCountyNames: TStringList;

      (* THE ONE READ OF THE COUNTY FILE behind both maps above. False, with
         both left nil, when the file is not there. *)
      function ReadCountyFile: boolean;

      (* The domestic key the multiplier sheet credits for a QSO. *)
      function CreditedDomesticKey(const aQso: ContestExchange): string;
      (* Is aKey (upper case) a county of the host area? *)
      function IsHostCounty(const aKey: string): boolean;
      (* The county, or the state, this station sent the QSO from. *)
      function CountySentFrom(const aQso: ContestExchange;
                              const aFacts: TQsoMyFacts): string;
      (* A credited contact, on the band a single-band entry scores. *)
      function CountsOnScoredBand(const aTotals: TScoreTotals;
                                  const aQso: ContestExchange): boolean;
   protected
      (* On the band a single-band entry scores; any band for every other. *)
      class function IsOnScoredBand(const aTotals: TScoreTotals;
                                    const aQso: ContestExchange): boolean;
      (* AN IN-STATE ENTRANT'S HOST-COUNTY QSO ALSO EARNS THE HOST STATE --
         issue #317. A HELPER a party CALLS from its
         AdditionalDomesticMultiplierKey override (Alabama, West Virginia,
         Kentucky, Vermont, New York ...), never a rule this base applies: Arkansas and New
         Jersey exclude their own state, and Florida's in-state file maps a
         county to Fl already.

         TRUE WITH aKey = HostState when the station is in the host state and
         the QSO's DOMESTIC MULTIPLIER KEY -- DomMultQTH, else DomesticQTH, the
         sheet's own fill rule -- is a host county: longer than two
         characters, not the engine's XXX placeholder, and known to the
         session's table (Station.IsDomesticQTH). It reads the key the sheet
         CREDITS, never the typed QTHString: a rover row carries its county in
         DomMultQTH with no DomesticQTH, and a typed text the sheet did not
         credit earns nothing.

         THE TABLE RULE IT RELIES ON: in each of these parties' in-state files
         every key longer than two characters is a host county (the states
         and provinces are two letters). Pinned per party. *)
      function InStateCountyEarnsHostState(const aQso: ContestExchange;
                                           out aKey: string): boolean;
      (* IS THE QSO'S CREDITED DOMESTIC KEY A HOST COUNTY? The test above,
         without its in-state condition -- one statement, asked by it and by a
         rule that scores a host-county QSO differently (South Carolina, issue
         111: an SC entrant scores 2 with an SC county, 4 with anyone else). *)
      function QSOCreditsHostCounty(const aQso: ContestExchange): boolean;

      (* THE COUNTIES THIS ENTRANT OPERATED FROM -- issue 133, HELPERS a party
         with a mobile rule CALLS; which entrants earn it, how many contacts a
         county needs and what it pays are each sponsor's rule.

         Every host county at least aMinimum credited contacts (no dupe, no
         X-QSO) were SENT from, on the band a single-band entry scores or on
         all. A county line is one row per county, so each gets its contacts.
         None for an entrant outside the host area. *)
      function CountiesActivated(const aTotals: TScoreTotals;
                                 aView: TLoggedQSOView;
                                 aMinimum: integer): TArray<string>;
      (* OF THOSE, HOW MANY ARE NO MULTIPLIER YET -- not worked on any scored
         band, so the sheet has not counted them. *)
      function ActivatedCountiesNotWorked(const aTotals: TScoreTotals;
                                          aView: TLoggedQSOView;
                                          aMinimum: integer): integer;
      (* Strip only trailing county keys verified by the session table.
         Preserve portable and district suffixes, including W1AW/5. *)
      function CallWithoutRoverCounty(const aCall: string): string;
      function BonusCallMatches(const aLoggedCall, aBonusCall: string): boolean; override;
      (* IT IS ONE, AND THE CLASS SAYS SO RATHER THAN THE TABLE SAYING SO.

         The inherited answer read ContestsArray[c].P <> 0 until M10 S6, and P
         was an INDEX into QSOParties -- so "is this a QSO party" was answered
         by a file-name lookup table being non-empty (both tables are deleted,
         M10 S8; the base answers False). A class in this hierarchy IS
         one by construction, which is the whole point of there being a
         hierarchy. *)
      function GetIsUSQSOParty: boolean; override;

      (* EVERY STATE PARTY MUST NAME ITS STATE, AND ABSTRACT IS WHAT ENFORCES
         IT.

         The inherited getter derives the answer from the P index, so a state
         party that forgot to state its state would still get one -- until
         somebody added a contest whose row had not been filled in, at which
         point it would answer '' and the ADIF exporter would quietly emit no
         STATE field. A silently-defaulted accessor reading as a legal empty
         string is CLAUDE.md note 9 exactly.

         Abstract turns that into a compile error instead: a state party that
         does not override this cannot be instantiated.

         THE VALUE IS ADIF CODES: the host's two-letter state or province
         ('GA', 'BC'), or -- for a party whose host area is SEVERAL provinces
         or states -- all of them, blank-separated ('AB SK MB', the Canadian
         Prairies; 'NB NS PE NL', Atlantic Canada next). 2026-11-18, issue
         117. Blank-separated because that is the New Contest box's
         HostStates contract already (the 7QP states its eight there), so an
         outside entrant typing one of them is refused with no other change.
         Such a party's county file names each county's own code with '>'
         ('AIR > Ab = AIR'), and the ADIF STATE of a county is that code
         (ADIFCountyState, CountyFileHostState). The registry walks
         (uTestContestFactory.Test_EveryStatePartyNamesItsState, a closed
         list of multi-province parties; uTestContestExport.
         Test_EveryPartyAndOnlyAPartyWritesAState) hold every code to a
         two-letter ADIF primary subdivision and every county to one of
         them. *)
      function GetHostState: string; override; abstract;

      (* DOES THE HOST AREA SPAN SEVERAL STATES OR PROVINCES? -- more than
         one code in HostState. The one question ADIFCountyState branches
         on; a single-host party's answer is False and its export is
         unchanged. *)
      function HostSpansSeveralStates: boolean;

      (* THE ADIF STATE OF ONE OF A MULTI-PROVINCE PARTY'S COUNTIES -- the
         '>' target its county file (DomesticFileName) gives aKey, upper-
         cased, when that target is one of HostState's codes; '' otherwise
         (an unknown key, a file with no target for it, a target that is not
         one of the host's codes: no value is invented). The file is read
         through uAppPaths.ShippedDomFilePath and uDomFileKeys.
         DomFileOnDiskKeyTargets, once; see FCountyHostStates. *)
      function CountyFileHostState(const aKey: string): string;

      (* THE AREA THE NEW CONTEST PROMPT NAMES IS THE HOST STATE -- M10 S5.

         A FAMILY RULE, not a coincidence: a single-state party's area is its
         state by definition, so stating it a second time in each class would
         be two statements of one fact, free to disagree. British Columbia,
         whose host is not a two-letter state, states its own. *)
      function GetQSOPartyArea: string; override;

      (* THE COUNTY-LINE RULE, AS A COUNT -- AND THE BOOLEAN DERIVED FROM IT.

         IT MOVED HERE FROM TContestBase ON 2026-09-29. NY4I: "Arktika Spring
         is clearly not a qso party so I am not sure why that would be in the
         conversation of two counties", and "Generally qso parties will have
         QSO PARTY or QP in their name (NAQP an exception)." On the root, every
         contest in the program answered a county-line question and three
         classes had written an answer down; two of them have no counties.

         NY4I, 2026-09-28, on the shape itself: "some qso parties allow county
         line operation where you can claim multiple counties and some do not
         so that is a good item to keep in mind too. Some allow 2 counties,
         some like california qso party allow a junction of 4 counties."

         A BOOLEAN CANNOT SAY THAT. Three answers exist -- none, two, and
         California's four-county junction -- and a flag expresses only the
         first distinction, so the wrong answer reads as a legal one. That is
         CLAUDE.md note 9 with a different noun.

         ONE VALUE, TWO READINGS. The count is the stored rule; the boolean is
         computed from it, on NY4I's own sketch ("CountyLineAllowed could be a
         property that returns a boolean where the accessor states return
         FCountyLineCountiesAllowed > 0"). A site that only cares WHETHER reads
         better asking CountyLineAllowed; a site that needs the limit asks for
         the number. Nothing is stored twice, so the two cannot disagree.

         AND THE BOOLEAN IS DELIBERATELY NOT VIRTUAL. If both were virtual a
         descendant could override the boolean to True while the count still
         answered 0, and the two would contradict each other silently. Leaving
         it non-virtual makes the contradiction unrepresentable rather than
         merely discouraged -- so this is a decision, not a missing keyword. *)
      function GetCountyLineCountiesMax: integer; virtual;
      function GetCountyLineAllowed: boolean;

      (* A DX ENTRANT SENDS ITS OWN COUNTRY -- a HELPER a party CALLS, never a
         rule this base applies. Lifted 2026-10-26 from the North Dakota QSO
         Party when the Oklahoma QSO Party became its second user (the rule
         "do not duplicate code": copies drift).

         Some sponsors have a DX station send its DXCC prefix ("DX Stations
         give RST and DX country" -- North Dakota; "DX stations ... send
         signal report and DXCC prefix" -- Oklahoma); others have it send the
         letters DX (Georgia: the StateOrDX export helpers). Which one is
         each sponsor's rule, so nothing here is asked unless a class asks:
         a party whose DX entrant sends "DX" never calls these, and that is
         why they are not virtual and not wired into an export.

         THE ONE STATEMENT: a station that states a location (MY STATE, the
         state the session SENDS -- design 7.11/7.12: an in-state station's
         county, anyone else's state or province) sends it AS STATED; one
         that states none -- a DX entrant -- sends its own country, the
         country FCONTEST derives from MY CALL (Settings.My.Country, which
         CurrentStation hands every contest object as MyCountry).

         LocationOrOwnCountry is the rule over plain values, so the CQ
         exchange (which is handed its station) and the exports (which ask
         the object's Station) say it once -- the country as it is sent, with
         no CTY.DAT tail (issue 481). SentLocation is the export form:
         the sent exchange with MY STATE filled in, handed to the column
         helpers unchanged, so the column format stays theirs. Pinned by
         uTestContestStateQSOPartyBase. *)
      class function LocationOrOwnCountry(const aLocation: string;
                                          const aCountry: CallString): string;

      (* THE WORKED DX STATION -- see TDXExchangeRule. DXStationPrefix is the
         one statement of "a DX station" for the refusal, the prefill and the
         export: the prefix its CTY.DAT country gives, or '' when the call is
         not one -- an unknown country, the USA, Canada, Hawaii or Alaska (they
         send a state or province), or maritime mobile (NY4I, 2026-11-27: no
         resolution; logged as typed, DX when nothing was). *)
      class function DXStationPrefix(const aCall: string;
                                     const aCountryID: ShortString): string;

      (* IS THE WORKED STATION DX? -- a country CTY.DAT placed, not the USA,
         Canada, Hawaii or Alaska, and not a maritime mobile. DXStationPrefix's
         test without the prefix: a '*' entity (Sicily on the CQ list) is DX
         with no prefix known here. *)
      class function IsDXStation(const aCall: string;
                                 const aCountryID: ShortString): boolean;

      function GetDXExchangeRule: TDXExchangeRule; virtual;

      (* DOES THIS ENTRANT SEND ITS COUNTRY PREFIX? -- a DX entrant of a
         dxrPrefix party. A DX entrant states no location: MY STATE empty, or
         the 'DX' the New Contest dialog takes. *)
      function EntrantSendsPrefix(const aMyState: string;
                                  const aMyCountry: CallString): boolean;

      (* THE LOCATION IN THIS ENTRANT'S DEFAULT MESSAGES: the brace word that
         keys its own prefix ({MY_DXCC_PREFIX}, NY4I 2026-12-23) where the
         sponsor asks a DX entrant for it, else LocationOrOwnCountry. *)
      function MessageLocation(const aStation: TStationContext): string;

      (* THE LOCATION WORD AS TYPED: the first of the exchange's words (the
         engine's three-word split) that is not all digits, upper case; ''
         when there is none. For a format whose parser does not keep it. *)
      class function TypedLocationWord(const aText: string): string;

      (* DID A DX STATION SEND DX, OR NOTHING, WHICH MEANS DX? -- a HELPER a
         party with the number-and-location format CALLS where its sponsor takes
         no prefix (Virginia). NY4I, 2026-12-23, issue 481: "if they are missing
         and it is DX, then we take the implied DX (just like we do in field day
         for example)" -- the Field Days' own mechanism, ValidateDXQTHAllowing.
         The caller has asked IsDXStation. *)
      function DXStationSentDXOrNothing(const aText: string): boolean;

      (* THE SAME, OR A COUNTRY PREFIX -- for a party where he takes one too
         (California: "I would accept DX or a prefix"). *)
      function DXStationSentDXOrPrefix(const aText: string;
                                       const aSession: TReceivedExchangeSession;
                                       const aExch: ContestExchange): boolean;

      (* IS THE WORKED STATION'S PREFIX SUPPLIED FOR WHAT WAS LOGGED? True,
         with the prefix, for a DX station logged with no location, or with DX
         in a dxrPrefix party. Every export asks this one. An IMPORTED DX is in
         DomesticQTH too (an explicit ADIF field is kept as written), so both
         fields are read. *)
      function SuppliedDXPrefix(const aQso: ContestExchange;
                                out aPrefix: string): boolean;

      (* THE RECEIVED COLUMN, A HELPER a party with a rule calls: WHAT WAS
         LOGGED, or the DX station's prefix (SuppliedDXPrefix).

         NOT aCtx.HisQTH for a DX station: that holds a DOMESTIC QTH only, so
         an export writing it leaves the column blank for a copied 'DL'. And
         not CabrilloReceivedRSTDomesticQTHOrDXQTH, which writes the call's
         DXQTH over what was typed. *)
      function CabrilloReceivedLoggedLocation(const aMy: TMyStationExchange;
         const aQso: ContestExchange; const aCtx: TCabrilloQSOContext): string;
      function SentLocation(const aMy: TMyStationExchange): TMyStationExchange;

      (* A RULE THAT CHANGES BY YEAR, ASKED FOR A YEAR IT HAS NO TABLE FOR,
         SAYS SO -- a HELPER a party CALLS, never a rule this base applies.
         Lifted 2026-10-26 from the Idaho QSO Party (its dormant-county
         table, Q35) and the Nebraska QSO Party (its rare-grid list), which
         carried the same latch word for word, when the New Mexico QSO Party
         (its W1AW/5 bonus, "for 2026 only") became the third user.

         THE YEAR IS THE CALLER'S: uContestBase.LogContestYear, the log's
         year and never the clock. This only REPORTS: the caller pays
         nothing for such a year, because there is no table to pay from.

         ONE Error per year per object, however often the score is asked
         (it is asked after every QSO); a different year reports again.
         AN ERROR, NOT A WARNING: Log4D's root level defaults to Error, so a
         Warn would not reach tr4w.log on a default station, and a claimed
         score that leaves out a bonus is worth an operator's attention.
         Written to aLogger -- the caller's unit logger, so the line names
         the contest's unit as it always did.

         Year 0 is a log that says nothing about its year (no start time and
         no dated QSO). aTable names the table ("dormant-county bonus
         table"), aRule what is left out ("the dormant-county bonus for
         BUT"), aSource where each year's table comes from. Pinned by
         uTestContestStateQSOPartyBase. *)
      procedure ReportNoTableForYear(aLogger: TLogLogger;
                                     aYear: integer;
                                     const aTable: string;
                                     const aRule: string;
                                     const aSource: string);

      (* WHAT AN OUT-OF-STATE ENTRANT IS TOLD when a typed QTH is no host
         county (ParseReceivedExchange's host-area refusal). Base: the shared
         SExchangeOutOfStateWorksHostOnly over HostState -- unless the
         contest states its own words in TContestBase.HostAreaRefusalText
         (Virginia, 2026-12-16: counties and independent cities), which the
         engine's parser refusal asks too. A party states those words THERE,
         never by overriding this. The rule itself is not changed -- only its
         words. *)
      function OutOfStateRefusalText: string; virtual;
   public
      (* Frees the multi-province map (FCountyHostStates). *)
      destructor Destroy; override;

      property CountyLineCountiesMax: integer read GetCountyLineCountiesMax;
      property CountyLineAllowed: boolean read GetCountyLineAllowed;

      (* A /SUFFIX IS A ROVER'S COUNTY IN EVERY STATE PARTY -- stripped live
         AND split on ADIF export. NY4I's ruling on Q94 with Q90,
         2026-10-14: "yes QSO parties allow it but in any contest NY4I/7 or
         VP9/NY4I is a valid call." See TContestBase.StripsRoverCountyFromCall
         and SplitsRoverCallOnExport.

         STATED ONCE, HERE, because the ruling is about what a state QSO
         party IS, not about one sponsor's rules. Before it the two answers
         were per-class transcriptions that disagreed: California, Colorado,
         Minnesota, Ohio and Pennsylvania split but did not strip; Arizona,
         British Columbia, the Salmon Run and New York stripped but did not
         split; Virginia did neither. Every party now does both.

         A ROVER IS STILL NOT A COUNTY LINE (plan S7): CountyLineAllowed,
         which the import's dupe bypass asks, is unchanged and derives from
         nothing here. Pinned by uTestExchangeRules and
         Test_EveryQSOPartySplitsARoverCallOnExport. *)
      function StripsRoverCountyFromCall: boolean; override;
      function SplitsRoverCallOnExport: boolean; override;

      (* A NEW QSO PER COUNTY RECEIVED, IN EVERY STATE PARTY -- Q118. NY4I,
         2026-10-17: "New QSO per county" (for NYQP), then "All state
         parties". The same call on the same band and mode is a new QSO when
         the QTH it sent differs -- a mobile signing its bare call that has
         moved county. Every one of these parties' DXLog definitions says
         DOUBLE_QSO=PER_BAND_MODE_RCVD, or _RECINFO (California, Pennsylvania,
         Virginia, whose QTH follows a serial). STATED ONCE, HERE, for the
         same reason the rover answers above are. The multi-state parties
         (7QP, New England, IN7QPNE) are not on this base and do not answer
         it. See TContestBase.DupeKeyIncludesReceivedQTH. *)
      function DupeKeyIncludesReceivedQTH: boolean; override;

      (* AND THE PLACE OUR ROVER SENT IT FROM -- every state party (NY4I,
         2026-11-18, issue 133: "NY4I/PIN is NOT a dupe of NY4I/PAS"). See
         TContestBase.DupeKeyIncludesSentQTH. *)
      function DupeKeyIncludesSentQTH: boolean; override;

      (* THE WORKED STATION'S ADIF STATE, AND ITS COUNTY AS CNTY -- Q76/Q89
         (NY4I, 2026-10-16). See TContestBase.ADIFCountyState,
         ADIFWorkedStationState and WritesADIFCounty. STATED ONCE, HERE: a
         QTH key that is not two letters AND that the party's table resolves
         -- the record's DomesticQTH, else the typed QTH when
         Station.IsDomesticQTH knows it (a rover's) -- is one of this party's
         counties, so the worked station is in the host (HostState -- 'BC'
         for British Columbia, which wrote no STATE until Q89); anything
         else is judged by uADIF.ADIFStateOfPartyQSO. A typed QTH the table
         does not know (a DX station's 'KP4') is no county, so it gets
         neither STATE nor CNTY (issue #134, 2026-10-27). British Columbia overrides
         WritesADIFCounty -- ADIF has no Canadian county enumeration.
         A MULTI-PROVINCE host (HostSpansSeveralStates) answers the county's
         own province from its county file instead of HostState
         (CountyFileHostState, 2026-11-18, issue 117); the key is resolved
         exactly as above. *)
      function ADIFCountyState(const aQso: ContestExchange): string; override;
      function ADIFWorkedStationState(const aQso: ContestExchange): string; override;
      function WritesADIFCounty: boolean; override;

      (* A COUNTY OF THIS PARTY IS A KEY OF ITS COUNTY FILE (DomesticFileName,
         the shipped copy through uAppPaths.ShippedDomFilePath) -- the same
         answer for an in-state and an out-of-state session. See
         TContestBase.CountyFileCountyName. The key is matched as the
         multiplier list matched it: upper cased, cut to ten characters. *)
      function CountyFileCountyName(const aKey: string;
                                    out aName: string): boolean; override;

      (* THE ONLY OVERRIDE OF THE BASE'S VALIDATOR IN THIS TREE.

         TContestBase.ValidateQTHCount always passes, because TR4W has never
         counted QTHs for any contest. A state QSO party is the one kind of
         contest for which a number exists in a rulebook, so it is the one kind
         that may refuse.

         SEMANTICS UNCHANGED FROM THE VERSION THAT LIVED ON THE ROOT: one QTH
         always passes (zero means "no county LINE", not "no county" -- every
         domestic exchange names one), CountyLineCountiesUnlimited accepts any
         number, and a stated maximum refuses more with TC_TOOMANYCOUNTIES.

         A COUNTY-LINE CONTACT IS N SEPARATE QSOs, NOT ONE QSO WITH N KEYS.
         Florida's rules: "Florida stations on a county line (maximum of two
         counties) may be claimed as a separate QSO and multiplier from each
         county." TR4W already writes it that way -- one row per county sharing
         the transmitted serial number, with ceClearDupeSheet set on the
         follow-ups so the generic dupe check does not blank them. *)
      function ValidateQTHCount(aCount: integer;
                                out aErrorMessage: string): boolean; override;

      (* AN OUT-OF-STATE STATION WORKS ONLY THE HOST STATE -- M5b, NY4I's
         ruling of 2026-10-02 (design 7.10):

           "In QSO parties, out of state stations usually only log the state
           county. It's not valid for a fl station to work an Idaho or VE
           station in the NC QSO party." In-state stations work everyone.
           "It's an invalid station so we should refuse to log it and show an
           error like we would with an invalid county."

         THE DEFAULT FOR EVERY SINGLE-STATE PARTY, so it is here; a party
         whose sponsor rules otherwise overrides. None does today -- every
         class's header was read for an exception and none states one.

         WHO IS OUT OF STATE: Station.InHostState, the answer set-up took
         when it chose which domestic file to load. WHO IS HOST STATE: a
         station whose received QTH the session's domestic table knows
         (aSession.IsDomesticQTH) -- for an out-of-state station that table
         is the host's COUNTY file, which holds the host's counties and
         nothing else (Test_EveryPartyCountyFileHoldsOnlyCounties holds that;
         NC's file held the states and provinces until M5b). So an exchange
         the shape accepted whose QTH is not a host county is the DX branch of
         a DomesticOrDX shape -- a station outside the host state -- and is
         refused. A county the shape parser itself refused is refused as it
         always was, with its own message.

         ASKED OF THE TABLE, NOT READ OFF DomesticQTH. The DX branch never
         writes DomesticQTH, so a value left in the record by an earlier
         attempt would read as a host county. And the table's own
         placeholder, 'XXX' -- a QTH not yet copied -- is accepted by the
         table as before: it says nothing about where the station is.

         THE TEST IS uContestBase.HostAreaRuleCredits, and since Q107 it is
         asked of a LOGGED QSO too -- CreditsWorkedStation below. *)
      function ParseReceivedExchange(const aText: string;
                                     const aSession: TReceivedExchangeSession;
                                     var aExch: ContestExchange;
                                     out aErrorMessage: string): boolean; override;

      (* AND A LOGGED QSO IS HELD TO THE SAME RULE -- Q107 (NY4I,
         2026-10-16). An out-of-state entrant's QSO whose received QTH the
         session's table does not know (not a host county) is logged, scores
         0 and earns no multiplier, however it arrived: an ADIF import, a
         network peer, a rescore. The SAME predicate as the refusal above
         (HostAreaRuleCredits), the same QTH text (the record's QTHString)
         and the same table (Station.IsDomesticQTH is the engine function
         the typed session carries), so a QSO refused when typed is exactly
         a QSO that scores 0 when logged another way. Stated ONCE, here,
         for every single-state party. See TContestBase.CreditsWorkedStation. *)
      function CreditsWorkedStation(const aQso: ContestExchange): boolean; override;

      (* THE PREFIX IS FILLED IN FROM THE CALL for a party with a DX rule,
         when nothing else filled the exchange. Needs no station. *)
      function InitialExchangeFromCall(const aCall: string;
                                       const aCountryID: string;
                                       out aExchange: string): boolean; override;
      (* THE ADIF QTH OF A DX STATION IN A dxrPrefix PARTY says what the
         Cabrillo column says -- the prefix, for a row that holds DX. *)
      function ADIFReceivedQTHFields(const aQso: ContestExchange): string; override;
   public
      (* AND SO DOES ITS SRX_STRING. *)
      function FormatADIFReceivedExchange(const aQso: ContestExchange;
                                          aExchangeCarriesRST: boolean): string; override;

      (* A DX STATION'S OWN PREFIX IS NO STATE. 'G' is England from a G3 call and
         Georgia in the state files, so an imported English contact had Georgia
         for its multiplier (the contest matrix, 2026-12-24). Typed entry never
         looks a DX call up there. The caller has located the call. *)
      procedure ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                const aSession: TADIFImportSession;
                                var aExch: ContestExchange); override;

      property DXExchangeRule: TDXExchangeRule read GetDXExchangeRule;

      (* THE DOMESTIC FILE -- see TContestBase.UsesDomesticFile (M11 S6). *)
      function UsesDomesticFile: boolean; override;
   end;

(* A RECEIVED GRID IS THE QSO'S RECEIVED QTH, and no county, state or
   multiplier key -- how every party whose FT8 exchange is a grid stores it
   (Hawaii, Mississippi, South Dakota, Vermont), typed or imported. *)
procedure StoreReceivedGrid(const aGrid: string; var aExch: ContestExchange);

(* THAT QSO'S SRX_STRING: "[report] GRID", from the fields -- an imported QSO
   has no typed text. *)
function ReceivedGridText(const aGrid: string; const aQso: ContestExchange;
                          aExchangeCarriesRST: boolean): string;

implementation

uses
   SysUtils,        (* Format *)
   uTR4WStrings,    (* was TC_TOOMANYCOUNTIES, now said by uContestBase.
                       CountyLineCountAllowed (issue 85); kept so this
                       unit's name resolution is unchanged *)
   uAppStrings,     (* SExchangeOutOfStateWorksHostOnly *)
   uAppPaths,       (* ShippedDomFilePath -- the party's county file *)
   uDomFileKeys,    (* DomFileKeyTargets, DomFileKeyNames, DOM_EXTENSION *)
   uCallSignRoutines, (* MaritimeMobileStation, CountryIDAsSent *)
   uExchangeTokens,   (* SplitExchangeInThree -- the engine's own split *)
   utils_text,        (* StringIsAllNumbers *)
   uMessageText,      (* MESSAGE_TOKEN_MY_DXCC_PREFIX *)
   uDXMultiplierKey,  (* IsUSACanadaHawaiiOrAlaskaCountry *)
   uCabrilloExchange, (* CabrilloReceivedRSTDomesticQTHOrDXQTH *)
   uADIF;           (* ADIFStateOfPartyQSO -- Q76/Q89 *)

procedure StoreReceivedGrid(const aGrid: string; var aExch: ContestExchange);
begin
   aExch.QTHString := ShortString(aGrid);
   aExch.DomesticQTH := '';
   aExch.DomMultQTH := '';
end;

function ReceivedGridText(const aGrid: string; const aQso: ContestExchange;
                          aExchangeCarriesRST: boolean): string;
begin
   Result := aGrid;
   if aExchangeCarriesRST then
      begin
      Result := IntToStr(aQso.RSTReceived) + ' ' + aGrid;
      end;
end;

(* WHERE aCounty STANDS IN aCounties, or -1. An empty name is never found. *)
function IndexOfCounty(const aCounties: TArray<string>; const aCounty: string): integer;
var
   i: integer;
begin
   Result := -1;
   if aCounty = '' then
      begin
      Exit;
      end;
   for i := 0 to High(aCounties) do
      begin
      if aCounties[i] = aCounty then
         begin
         Result := i;
         Exit;
         end;
      end;
end;

function TContestStateQSOPartyBase.CallWithoutRoverCounty(const aCall: string): string;
var
   slash: integer;
   county: string;
begin
   Result := Trim(aCall);
   if not Assigned(Station.IsDomesticQTH) then
      begin
      Exit;
      end;
   while True do
      begin
      slash := Length(Result);
      while slash > 0 do
         begin
         if Result[slash] = '/' then
            begin
            Break;
            end;
         Dec(slash);
         end;
      if slash = 0 then
         begin
         Exit;
         end;
      county := UpperCase(Copy(Result, slash + 1, Length(Result) - slash));
      if (Length(county) <= 2) or (county = 'XXX') or
         not Station.IsDomesticQTH(county) then
         begin
         Exit;
         end;
      Result := Copy(Result, 1, slash - 1);
      end;
end;

function TContestStateQSOPartyBase.BonusCallMatches(
   const aLoggedCall, aBonusCall: string): boolean;
begin
   Result := UnicodeSameText(CallWithoutRoverCounty(aLoggedCall), aBonusCall);
end;

function TContestStateQSOPartyBase.InStateCountyEarnsHostState(
   const aQso: ContestExchange; out aKey: string): boolean;
begin
   aKey := '';
   Result := False;
   if not Station.InHostState then
      begin
      Exit;
      end;

   if QSOCreditsHostCounty(aQso) then
      begin
      aKey := HostState;
      Result := True;
      end;
end;

function TContestStateQSOPartyBase.QSOCreditsHostCounty(const aQso: ContestExchange): boolean;
begin
   Result := IsHostCounty(CreditedDomesticKey(aQso));
end;

function TContestStateQSOPartyBase.CreditedDomesticKey(const aQso: ContestExchange): string;
begin
   (* The sheet's key: DomMultQTH, filled from DomesticQTH where empty. *)
   Result := UpperCase(Trim(string(aQso.DomMultQTH)));
   if Result = '' then
      begin
      Result := UpperCase(Trim(string(aQso.DomesticQTH)));
      end;
end;

function TContestStateQSOPartyBase.IsHostCounty(const aKey: string): boolean;
begin
   (* XXX is the engine's unknown QTH placeholder, not a county. *)
   Result := (Length(aKey) > 2) and (aKey <> 'XXX') and
             Assigned(Station.IsDomesticQTH) and
             Station.IsDomesticQTH(aKey);
end;

function TContestStateQSOPartyBase.CountySentFrom(const aQso: ContestExchange;
                                                  const aFacts: TQsoMyFacts): string;
begin
   (* The order MyStationExchangeOfQSO and MyStationExchangeWithRoverPlace
      give the sent column: the rover's place, the row's own unit, the state
      an older row sent, and the session's for a row that recorded none. *)
   Result := Trim(string(aQso.ceRoverQTH));
   if Result = '' then
      begin
      if aFacts.Source = mfsNotCaptured then
         begin
         Result := Station.MyState;
         end
      else if aFacts.SentUnit <> '' then
         begin
         Result := string(aFacts.SentUnit);
         end
      else
         begin
         Result := string(aFacts.State);
         end;
      end;
   Result := UpperCase(Trim(Result));
end;

function TContestStateQSOPartyBase.CountsOnScoredBand(const aTotals: TScoreTotals;
                                                      const aQso: ContestExchange): boolean;
begin
   Result := IsCreditedContact(aQso) and IsOnScoredBand(aTotals, aQso);
end;

class function TContestStateQSOPartyBase.IsOnScoredBand(const aTotals: TScoreTotals;
                                                        const aQso: ContestExchange): boolean;
begin
   Result := (aTotals.ScoredBand = AllBands) or (aQso.Band = aTotals.ScoredBand);
end;

function TContestStateQSOPartyBase.CountiesActivated(const aTotals: TScoreTotals;
                                                     aView: TLoggedQSOView;
                                                     aMinimum: integer): TArray<string>;
var
   names: TArray<string>;
   contacts: TArray<integer>;
   county: string;
   qso: ContestExchange;
   i, at: integer;
begin
   Result := nil;
   if not Station.InHostState then
      begin
      Exit;
      end;

   names := nil;
   contacts := nil;
   for i := 0 to aView.Count - 1 do
      begin
      qso := aView.QSO(i);
      if not CountsOnScoredBand(aTotals, qso) then
         begin
         Continue;
         end;
      county := CountySentFrom(qso, aView.MyFacts(i));
      if not IsHostCounty(county) then
         begin
         Continue;
         end;

      at := IndexOfCounty(names, county);
      if at < 0 then
         begin
         at := Length(names);
         SetLength(names, at + 1);
         SetLength(contacts, at + 1);
         names[at] := county;
         contacts[at] := 0;
         end;
      Inc(contacts[at]);
      end;

   for i := 0 to High(names) do
      begin
      if contacts[i] >= aMinimum then
         begin
         SetLength(Result, Length(Result) + 1);
         Result[High(Result)] := names[i];
         end;
      end;
end;

function TContestStateQSOPartyBase.ActivatedCountiesNotWorked(
   const aTotals: TScoreTotals; aView: TLoggedQSOView; aMinimum: integer): integer;
var
   counties: TArray<string>;
   qso: ContestExchange;
   i, at: integer;
begin
   counties := CountiesActivated(aTotals, aView, aMinimum);
   Result := Length(counties);
   for i := 0 to aView.Count - 1 do
      begin
      if Result = 0 then
         begin
         Exit;
         end;
      qso := aView.QSO(i);
      if CountsOnScoredBand(aTotals, qso) then
         begin
         at := IndexOfCounty(counties, CreditedDomesticKey(qso));
         if at >= 0 then
            begin
            (* Worked: blanked, so a second contact there is not counted. *)
            counties[at] := '';
            Dec(Result);
            end;
         end;
      end;
end;

function TContestStateQSOPartyBase.OutOfStateRefusalText: string;
begin
   (* THE CONTEST'S OWN WORDS FIRST -- TContestBase.HostAreaRefusalText, the
      one statement the engine's parser refusal asks too (2026-12-16). *)
   Result := HostAreaRefusalText;
   if Result = '' then
      begin
      Result := Format(SExchangeOutOfStateWorksHostOnly, [HostState]);
      end;
end;

(* IS aWord THE PREFIX OF A DX COUNTRY? By the country table, never by shape.
   A prefix of the USA or Canada ('N', 'VA') is none: no DX station sends one,
   and most are typing errors. No service: no word is known to be one. *)
function IsDXCountryPrefix(const aSession: TReceivedExchangeSession;
                           const aWord: string): boolean;
var
   country: string;
begin
   Result := False;
   if Assigned(aSession.CountryOfPrefix) then
      begin
      country := aSession.CountryOfPrefix(aWord);
      Result := (country <> '') and
                (not IsUSACanadaHawaiiOrAlaskaCountry(ShortString(country)));
      end;
end;

function TContestStateQSOPartyBase.ParseReceivedExchange(const aText: string;
                                                         const aSession: TReceivedExchangeSession;
                                                         var aExch: ContestExchange;
                                                         out aErrorMessage: string): boolean;
var
   prefix: string;
   typed: string;
begin
   Result := inherited ParseReceivedExchange(aText, aSession, aExch, aErrorMessage);
   if not Result then
      begin
      Exit;
      end;

   if not HostAreaRuleCredits(Station.InHostState,
                              string(aExch.QTHString),
                              aSession.IsDomesticQTH) then
      begin
      Result := False;
      RefuseReceivedWord(aSession, Trim(string(aExch.QTHString)), OutOfStateRefusalText,
                         aErrorMessage);
      Exit;
      end;

   (* THE DX RULE -- live entry only; never LoggedQSORefusal, which would
      abort a whole import over an older log's 'DX'. *)
   if GetDXExchangeRule = dxrNotChecked then
      begin
      Exit;
      end;
   prefix := DXStationPrefix(string(aExch.Callsign), aExch.QTH.CountryID);
   typed := UpperCase(Trim(string(aExch.QTHString)));
   if (prefix = '') or (typed = prefix) then
      begin
      Exit;
      end;
   (* THE PREFIX IS IMPLIED BY THE CALL. Stored, so the log, the dupe key and
      the export hold one spelling of one station. *)
   if (typed = '') or (typed = 'DX') then
      begin
      if GetDXExchangeRule = dxrPrefix then
         begin
         aExch.QTHString := ShortString(prefix);
         end;
      Exit;
      end;
   if IsDXCountryPrefix(aSession, typed) then
      begin
      Exit;
      end;
   (* ANY LOCATION THE SESSION'S TABLE KNOWS IS TAKEN, whatever the call: the
      country follows the CALL, and a KP4 call in Georgia or in a county of
      the host need not sign portable. A rover's county is one of these too. *)
   if Assigned(aSession.IsDomesticQTH) and aSession.IsDomesticQTH(typed) then
      begin
      Exit;
      end;
   Result := False;
   RefuseReceivedWord(aSession, typed, UnicodeFormat(SExchangeDXSendsPrefix, [prefix]),
                      aErrorMessage);
end;

function TContestStateQSOPartyBase.GetDXExchangeRule: TDXExchangeRule;
begin
   Result := dxrNotChecked;
end;

class function TContestStateQSOPartyBase.IsDXStation(const aCall: string;
   const aCountryID: ShortString): boolean;
begin
   Result := (aCountryID <> '') and
             (not IsUSACanadaHawaiiOrAlaskaCountry(aCountryID)) and
             (not MaritimeMobileStation(aCall));
end;

(* The country id as it is sent (CountryIDAsSent): the tail of 'E5/s' cannot
   be typed either -- TR4W reads 'E5/S' in the exchange as a corrected
   callsign. *)
class function TContestStateQSOPartyBase.DXStationPrefix(const aCall: string;
   const aCountryID: ShortString): string;
begin
   Result := '';
   (* A '*' ENTRY IS THE CQ LIST'S, NOT A DXCC COUNTRY ('*IT9' for Sicily),
      and a party that counts no DX looks calls up on that list. Its DXCC
      prefix is not known here, so nothing is offered or required. *)
   if IsDXStation(aCall, aCountryID) and
      (aCountryID[1] <> '*')         then
      begin
      Result := CountryIDAsSent(string(aCountryID));
      end;
end;

function TContestStateQSOPartyBase.EntrantSendsPrefix(const aMyState: string;
   const aMyCountry: CallString): boolean;
var
   location: string;
begin
   location := UpperCase(Trim(aMyState));
   Result := (GetDXExchangeRule = dxrPrefix) and
             ((location = '') or (location = 'DX')) and
             IsDXStation('', aMyCountry);
end;

function TContestStateQSOPartyBase.MessageLocation(const aStation: TStationContext): string;
begin
   if EntrantSendsPrefix(aStation.MyState, aStation.MyCountry) then
      begin
      Result := '{' + string(MESSAGE_TOKEN_MY_DXCC_PREFIX) + '}';
      end
   else
      begin
      Result := LocationOrOwnCountry(aStation.MyState, aStation.MyCountry);
      end;
end;

class function TContestStateQSOPartyBase.TypedLocationWord(const aText: string): string;
var
   firstWord, secondWord, thirdWord: Str10;
begin
   Result := '';
   (* The cast is a typed exchange returning to the width it was typed in. *)
   SplitExchangeInThree(ShortString(aText), firstWord, secondWord, thirdWord);
   if (firstWord <> '') and (not StringIsAllNumbers(string(firstWord))) then
      begin
      Result := string(firstWord);
      end
   else if (secondWord <> '') and (not StringIsAllNumbers(string(secondWord))) then
      begin
      Result := string(secondWord);
      end
   else if (thirdWord <> '') and (not StringIsAllNumbers(string(thirdWord))) then
      begin
      Result := string(thirdWord);
      end;
   Result := UpperCase(Trim(Result));
end;

function TContestStateQSOPartyBase.DXStationSentDXOrNothing(const aText: string): boolean;
var
   resolved: string;
   unusedMessage: string;
begin
   Result := ValidateDXQTHAllowing(TypedLocationWord(aText), '', resolved, unusedMessage);
end;

function TContestStateQSOPartyBase.DXStationSentDXOrPrefix(const aText: string;
   const aSession: TReceivedExchangeSession; const aExch: ContestExchange): boolean;
var
   word: string;
begin
   word := TypedLocationWord(aText);
   Result := DXStationSentDXOrNothing(aText)                              or
             (word = CountryIDAsSent(string(aExch.QTH.CountryID)))    or
             IsDXCountryPrefix(aSession, word);
end;

(* A '/SUFFIX' of three or more letters is a rover's county ('KG1S/MON',
   'W9ABC/COOK'), and CTY.DAT may read such a call as a foreign one, so
   nothing is offered for it. *)
function TContestStateQSOPartyBase.InitialExchangeFromCall(const aCall: string;
   const aCountryID: string; out aExchange: string): boolean;
var
   slash: integer;
   i: integer;
   letters: boolean;
begin
   aExchange := '';
   Result := False;
   if GetDXExchangeRule = dxrNotChecked then
      begin
      Result := inherited InitialExchangeFromCall(aCall, aCountryID, aExchange);
      Exit;
      end;
   slash := Length(aCall);
   while (slash > 0) and (aCall[slash] <> '/') do
      begin
      Dec(slash);
      end;
   if (slash > 0) and (Length(aCall) - slash >= 3) then
      begin
      letters := True;
      for i := slash + 1 to Length(aCall) do
         begin
         if not (aCall[i] in ['A'..'Z']) then
            begin
            letters := False;
            end;
         end;
      if letters then
         begin
         Exit;
         end;
      end;
   aExchange := DXStationPrefix(aCall, ShortString(aCountryID));
   Result := aExchange <> '';
end;

function TContestStateQSOPartyBase.SuppliedDXPrefix(const aQso: ContestExchange;
   out aPrefix: string): boolean;
var
   logged: string;
   domestic: string;
begin
   aPrefix := '';
   Result := False;
   logged := UpperCase(Trim(string(aQso.QTHString)));
   domestic := UpperCase(Trim(string(aQso.DomesticQTH)));
   if GetDXExchangeRule = dxrPrefix then
      begin
      if logged = 'DX' then
         begin
         logged := '';
         end;
      if domestic = 'DX' then
         begin
         domestic := '';
         end;
      end;
   if (logged = '') and (domestic = '') then
      begin
      aPrefix := DXStationPrefix(string(aQso.Callsign), aQso.QTH.CountryID);
      Result := aPrefix <> '';
      end;
end;

(* A dxrPrefixOrDX party's ADIF stays what was logged: its sponsor does not say
   how a country is written. *)
function TContestStateQSOPartyBase.ADIFReceivedQTHFields(const aQso: ContestExchange): string;
var
   prefix: string;
begin
   if (GetDXExchangeRule = dxrPrefix) and
      SuppliedDXPrefix(aQso, prefix)  then
      begin
      Result := EmitADIFField('QTH', prefix);
      end
   else
      begin
      Result := inherited ADIFReceivedQTHFields(aQso);
      end;
end;

function TContestStateQSOPartyBase.FormatADIFReceivedExchange(
   const aQso: ContestExchange; aExchangeCarriesRST: boolean): string;
var
   prefix: string;
   supplied: boolean;
begin
   (* WHAT WAS TYPED, less a DX or nothing the prefix stands in for. The prefix
      is in QTHString once live entry has stored it, so the text is asked. *)
   supplied := False;
   if GetDXExchangeRule = dxrPrefix then
      begin
      supplied := SuppliedDXPrefix(aQso, prefix);
      if (not supplied) and (aQso.DomesticQTH = '') then
         begin
         prefix := DXStationPrefix(string(aQso.Callsign), aQso.QTH.CountryID);
         supplied := (prefix <> '') and
                     (UpperCase(Trim(string(aQso.QTHString))) = prefix) and
                     (TypedLocationWord(string(aQso.ExchString)) <> prefix);
         end;
      end;
   if supplied then
      begin
      Result := IntToStr(aQso.RSTReceived) + ' ' + prefix;
      end
   else
      begin
      Result := inherited FormatADIFReceivedExchange(aQso, aExchangeCarriesRST);
      end;
end;

procedure TContestStateQSOPartyBase.ApplyADIFImport(const aTemps: TADIFRecordTemps;
   const aSession: TADIFImportSession; var aExch: ContestExchange);
var
   prefix: string;
   location: string;
begin
   inherited ApplyADIFImport(aTemps, aSession, aExch);
   prefix := DXStationPrefix(string(aExch.Callsign), aExch.QTH.CountryID);
   if prefix = '' then
      begin
      Exit;
      end;
   location := UpperCase(Trim(string(aExch.QTHString)));
   if location = '' then
      begin
      location := TypedLocationWord(string(aExch.ExchString));
      end;
   if location = prefix then
      begin
      aExch.DomesticQTH := '';
      aExch.DomMultQTH := '';
      end;
end;

function TContestStateQSOPartyBase.CabrilloReceivedLoggedLocation(
   const aMy: TMyStationExchange; const aQso: ContestExchange;
   const aCtx: TCabrilloQSOContext): string;
var
   logged: string;
   prefix: string;
begin
   if SuppliedDXPrefix(aQso, prefix) then
      begin
      Result := UnicodeFormat('%-3s %-7s', [aCtx.RSTReceived, prefix]);
      Exit;
      end;
   logged := Trim(string(aQso.QTHString));
   if (aQso.DomesticQTH = '') and
      (logged <> '')          and
      (not IsUSACanadaHawaiiOrAlaskaCountry(aQso.QTH.CountryID)) then
      begin
      Result := UnicodeFormat('%-3s %-7s', [aCtx.RSTReceived, logged]);
      Exit;
      end;
   if (logged <> '') and
      IsUSACanadaHawaiiOrAlaskaCountry(aQso.QTH.CountryID) then
      begin
      Result := UnicodeFormat('%-3s %-7s', [aCtx.RSTReceived, aCtx.HisQTH]);
      Exit;
      end;
   Result := CabrilloReceivedRSTDomesticQTHOrDXQTH(aMy, aQso, aCtx);
end;

function TContestStateQSOPartyBase.CreditsWorkedStation(const aQso: ContestExchange): boolean;
begin
   (* The refusal's predicate, on the record -- see the declaration. *)
   Result := HostAreaRuleCredits(Station.InHostState,
                                 string(aQso.QTHString),
                                 Station.IsDomesticQTH);
end;

function TContestStateQSOPartyBase.GetIsUSQSOParty: boolean;
begin
   Result := True;
end;

function TContestStateQSOPartyBase.GetQSOPartyArea: string;
begin
   Result := HostState;
end;

function TContestStateQSOPartyBase.GetCountyLineCountiesMax: integer;
begin
   (* UNLIMITED, UNCONDITIONALLY -- AND DELIBERATELY NOT READ FROM
      ContestsArray[c].CountyLineAllowed.

      That field is a BOOLEAN and carries no limit, so the best it could say is
      "allowed, number unknown" -- which is this value -- while its False arm
      would say zero, and zero REFUSES a second QTH. Eleven of the thirteen
      flagged parties have no published number in this tree, and a party
      wrongly capped would reject a valid junction in the middle of a contest,
      failing only for the operator who is right.

      Unlimited is also what the program actually does: nothing counts the
      queued counties. So this describes TR4W today, and a party that KNOWS its
      number overrides -- Florida with two, Michigan with none, both quoting
      their sponsors. *)
   Result := CountyLineCountiesUnlimited;
end;

function TContestStateQSOPartyBase.GetCountyLineAllowed: boolean;
begin
   Result := GetCountyLineCountiesMax > 0;
end;

(* The stated location as stated; the own country when none is stated -- see
   the declaration. *)
class function TContestStateQSOPartyBase.LocationOrOwnCountry(const aLocation: string;
                                                              const aCountry: CallString): string;
begin
   if Trim(aLocation) = '' then
      begin
      Result := CountryIDAsSent(string(aCountry));
      end
   else
      begin
      Result := aLocation;
      end;
end;

function TContestStateQSOPartyBase.SentLocation(const aMy: TMyStationExchange): TMyStationExchange;
begin
   Result := aMy;
   if EntrantSendsPrefix(aMy.MyState, Station.MyCountry) then
      begin
      (* 'DX' stated is no prefix either (issue 481). *)
      Result.MyState := CountryIDAsSent(string(Station.MyCountry));
      end
   else
      begin
      Result.MyState := LocationOrOwnCountry(aMy.MyState, Station.MyCountry);
      end;
end;

(* Once per year per object -- see the declaration. *)
procedure TContestStateQSOPartyBase.ReportNoTableForYear(aLogger: TLogLogger;
                                                         aYear: integer;
                                                         const aTable: string;
                                                         const aRule: string;
                                                         const aSource: string);
begin
   if FReportedNoTableForYear and
      (FReportedNoTableYear = aYear) then
      begin
      Exit;
      end;
   FReportedNoTableForYear := True;
   FReportedNoTableYear := aYear;

   if aYear = 0 then
      begin
      aLogger.Error(UnicodeFormat(
         '%s: the log records no contest year (no start time and no dated QSO), ' +
         'so %s cannot be decided and is NOT in the score.',
         [DisplayName, aRule]));
      end
   else
      begin
      aLogger.Error(UnicodeFormat(
         '%s: TR4W has no %s for the %d contest, so %s is NOT in the score. ' +
         'Each year''s %s is the sponsor''s (%s) and is added to %s.',
         [DisplayName, aTable, aYear, aRule, aTable, aSource, string(UnitName)]));
      end;
end;

function TContestStateQSOPartyBase.StripsRoverCountyFromCall: boolean;
begin
   (* Every state party -- see the declaration (Q94, 2026-10-14). *)
   Result := True;
end;

function TContestStateQSOPartyBase.SplitsRoverCallOnExport: boolean;
begin
   (* Every state party -- see the declaration (Q90, 2026-10-14). *)
   Result := True;
end;

function TContestStateQSOPartyBase.DupeKeyIncludesReceivedQTH: boolean;
begin
   (* Every state party -- see the declaration (Q118, 2026-10-17). *)
   Result := True;
end;

function TContestStateQSOPartyBase.DupeKeyIncludesSentQTH: boolean;
begin
   (* Every state party -- see the declaration (issue 133, 2026-11-18). *)
   Result := True;
end;

function TContestStateQSOPartyBase.ADIFCountyState(const aQso: ContestExchange): string;
var
   key: string;
   typed: string;
begin
   (* A key that is not two letters AND that the party's table resolved is a
      county of this party -- see the declaration (Q76/Q89, 2026-10-16; #134).
      The record's DomesticQTH is what the table answered when the QSO was
      logged. A rover's QSO carries none (the county came from the call's
      /SUFFIX, after the exchange was parsed), so the typed QTH is asked of
      the SAME table the score asks (Station.IsDomesticQTH). A DX QSO's typed
      'KP4' is in no county file, so it is not a county however long it is. *)
   key := Trim(string(aQso.DomesticQTH));
   if (key = '') and
      Assigned(Station.IsDomesticQTH) then
      begin
      typed := Trim(string(aQso.QTHString));
      (* A DX station's own prefix is asked of no table: 'G' from England is an
         alias of Georgia there, and the contact was exported with the HOST's
         state (issue 562). *)
      if (typed <> '')                                                and
         (UpperCase(typed) <> DXStationPrefix(string(aQso.Callsign),
                                              aQso.QTH.CountryID))    and
         Station.IsDomesticQTH(typed)                                 then
         begin
         key := typed;
         end;
      end;
   if (key = '') or (Length(key) = 2) then
      begin
      Result := '';
      end
   else if HostSpansSeveralStates then
      begin
      (* Which of the host's provinces: the county file says (issue 117). *)
      Result := CountyFileHostState(key);
      end
   else
      begin
      Result := HostState;
      end;
end;

function TContestStateQSOPartyBase.HostSpansSeveralStates: boolean;
begin
   Result := Pos(' ', Trim(HostState)) > 0;
end;

function TContestStateQSOPartyBase.ReadCountyFile: boolean;
var
   path: string;
   lines: TStringList;
begin
   Result := (FCountyHostStates <> nil) and (FCountyNames <> nil);
   if Result then
      begin
      Exit;
      end;

   path := ShippedDomFilePath(DomesticFileName + string(DOM_EXTENSION));
   if not FileExists(path) then
      begin
      (* No file: nothing cached, asked again next time -- see the field. *)
      Exit;
      end;

   lines := TStringList.Create;
   try
      (* EXPLICIT AT THE BOUNDARY: TStrings.LoadFromFile takes the RTL's
        AnsiString file name. *)
      lines.LoadFromFile(AnsiString(path));
      FreeAndNil(FCountyHostStates);
      FreeAndNil(FCountyNames);
      FCountyHostStates := TStringList.Create;
      FCountyNames := TStringList.Create;
      DomFileKeyTargets(lines, FCountyHostStates);
      DomFileKeyNames(lines, FCountyNames);
   finally
      lines.Free;
   end;
   Result := True;
end;

function TContestStateQSOPartyBase.CountyFileCountyName(const aKey: string;
                                                        out aName: string): boolean;
var
   key: string;
   index: integer;
begin
   aName := '';
   Result := False;
   key := Copy(UpperCase(Trim(aKey)), 1, DOM_KEY_WIDTH_MAX);
   if (key = '') or (not ReadCountyFile) then
      begin
      Exit;
      end;
   index := FCountyNames.IndexOfName(AnsiString(key));
   if index >= 0 then
      begin
      aName := string(FCountyNames.ValueFromIndex[index]);
      Result := True;
      end;
end;

function TContestStateQSOPartyBase.CountyFileHostState(const aKey: string): string;
begin
   Result := '';
   if not ReadCountyFile then
      begin
      Exit;
      end;

   Result := string(FCountyHostStates.Values[AnsiString(UpperCase(Trim(aKey)))]);
   (* ONE two-letter code, and one of the host's: a malformed target
      ('AB SK') is no province. *)
   if (Length(Result) <> 2) or
      (Pos(' ' + Result + ' ', ' ' + UpperCase(Trim(HostState)) + ' ') = 0) then
      begin
      Result := '';
      end;
end;

destructor TContestStateQSOPartyBase.Destroy;
begin
   FCountyHostStates.Free;
   FCountyNames.Free;
   inherited Destroy;
end;

function TContestStateQSOPartyBase.ADIFWorkedStationState(const aQso: ContestExchange): string;
begin
   Result := ADIFStateOfPartyQSO(ADIFCountyState(aQso), aQso);
end;

function TContestStateQSOPartyBase.WritesADIFCounty: boolean;
begin
   (* Every US state party -- see the declaration (Q89, 2026-10-16). *)
   Result := True;
end;

function TContestStateQSOPartyBase.ValidateQTHCount(aCount: integer;
                                        out aErrorMessage: string): boolean;
begin
   (* uContestBase.CountyLineCountAllowed is the one statement of the rule
      (issue 85): CountyLineCountiesUnlimited is High(integer), which it
      accepts for any count. *)
   Result := CountyLineCountAllowed(aCount, GetCountyLineCountiesMax, aErrorMessage);
end;


(* EVERY STATE QSO PARTY LOOKS ITS DOMESTIC QTH UP IN ITS DOMESTIC FILE -- the
   host's counties, or the states and provinces outside it -- M11 S6 part
   1b, 2026-10-14. Stated ONCE, here, because it is this family's rule:
   all twenty parties' traits said DomesticFile at every station. A party
   whose sponsor changes that overrides it. See
   TContestBase.UsesDomesticFile. *)
function TContestStateQSOPartyBase.UsesDomesticFile: boolean;
begin
   Result := True;
end;

end.
