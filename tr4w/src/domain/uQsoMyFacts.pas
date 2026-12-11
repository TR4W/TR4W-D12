unit uQsoMyFacts;
{$I ..\tr4w.inc}

(* OUR STATION, AS IT WAS FOR ONE QSO -- the qso row's my_* columns (schema 3).

  NY4I, 2026-10-18: "our grid is an event source along with all the MY_ values
  for the contest where needed. The QSO record should have all the MY_ values
  (such as MY_GRID)." A rover moves; a station corrects its grid mid-contest;
  a rescore, an edit or an export a month later must read what was true WHEN
  THE QSO WAS LOGGED, never today's settings (Q13: a logged QSO reads its
  record, not live state).

  They travel beside ContestExchange, in this record, and live in their own
  columns. (They were put here because ContestExchange was then a frozen
  376-byte record with deployed readers; since issue 386 batch B it is not,
  but nothing has moved them.)

  A RECORD BECAUSE IT IS AN INTERFACE PARAMETER, the exemption CLAUDE.md
  grants: the argument of the repository's insert, update and read, handed
  by value, with no behaviour of its own.

  THE MEANING OF "NOTHING" IS CARRIED BY Source, NOT BY NULL (NY4I, ruling A,
  2026-10-18):

    mfsNotCaptured   my_source IS NULL -- the row was written before this
                     build captured anything (every log before schema 3, every
                     corpus fixture, a .TRW migration). A reader that needs a
                     value FALLS BACK to the session's, and says so once.
    anything else    captured. An empty field (or a zone of 0) means UNKNOWN,
                     and a reader must NEVER borrow today's value for it.

  The per-value NULL cannot carry that distinction on its own: the
  repository's BindText stores '' as NULL for every optional column. So the
  marker is a column of its own, and it doubles as the provenance NY4I asked
  for (ruling D: a peer's QSO is stamped with THIS station's values, MARKED
  as assumed).

  A LEAF: no database, no settings, no program state -- the repository, the
  store and the editor all speak it, and the rules below are unit-tested.

  SCHEMA 9 (2026-11-17, NY4I: "ALL MY_ VALUES GET WRITTEN TO THE QSO
  RECORD"): NAME, FD CLASS, CHECK, PRECEDENCE, POSTAL CODE AND FOC NUMBER
  joined the record. Until then the exporter took them from TODAY's settings
  for every QSO, on the premise that "they do not change within a log" -- and
  a Sweepstakes precedence corrected after logging rewrote what every earlier
  QSO claimed to have sent. Every station fact (uSettingsModel.TStationFact)
  is now either kept here or listed, with its reason, in
  uLogStore.STATION_FACT_IN_RECORD; the compiler demands a row for a new one.

  CHECK IS NOT A SECOND COPY OF THE SENT LICENCE YEAR, though both are
  usually "the year first licensed". They are two settings sent by two
  different sets of contests: MY CHECK is the Sweepstakes check (the operator's
  or the club station's first-licence year, two digits, sent as typed), MY
  LICENSE YEAR is what a contest stating a ReceivedYearKind sends (EUHFC, KVP
  ...), formatted by that kind. Folding Check into YearSent would need
  Sweepstakes to state a ReceivedYearKind, and that would set off the
  machinery built for those contests: the v6/v7 migration's
  rcvd_year := rcvd_zone carry on Sweepstakes logs (whose received check is in
  rcvd_check, not the zone), the schema-8 backfill, and Preferences' licence
  year correction, all reading MY LICENSE YEAR. No row ever holds both: a
  contest sends one or the other. So Check is a field of its own, TEXT, so
  '07' survives. *)

interface

type
   TQsoMyFactsSource = (
      mfsNotCaptured,   (* my_source NULL -- see above *)
      mfsLogged,        (* this station's values, captured as it logged the QSO *)
      mfsAssumed,       (* a multi-op PEER's QSO, stamped with THIS station's
                           values because the V1 packet carries none (ruling D) *)
      mfsImported,      (* read from an imported file's own MY_* fields *)
      mfsEdited,        (* the operator changed them in Edit QSO (ruling B) *)
      mfsStamped);      (* an IMPORTED QSO given THIS contest's values at import
                           time, as a new QSO would be (NY4I, 2026-10-18: the
                           file named none, or the operator chose the
                           contest's over the file's) *)

   (* ONE STATION FACT, for the import's report: which a file names, and
      which differ from the contest's. *)
   TMyFactField = (mffCall, mffGrid, mffState, mffCounty, mffSection, mffPark,
                   mffIota, mffCountry, mffCQZone, mffITUZone,
                   (* schema 9: the two of the six that ADIF 3.1.6 has a tag
                      for. FD class, check, precedence and FOC number have
                      none -- see MyFactsForImport. *)
                   mffName, mffPostalCode,
                   (* schema 14: the power class, in TR4W's own tag. *)
                   mffPowerClass);
   TMyFactFields = set of TMyFactField;

   TQsoMyFacts = record
      Source: TQsoMyFactsSource;
      Call: AnsiString;        (* the call SETTING as set (VE3FRV/W2) -- ADIF STATION_CALLSIGN.
                                  Since schema 13 never the rover's places: they
                                  are RoverPlaces. A schema-12 rover row holds the
                                  call as signed (NY4I/KIN/QUE) and no places. *)
      Grid: AnsiString;        (* MY_GRIDSQUARE *)
      State: AnsiString;       (* MY_STATE -- the PRIMARY subdivision we are in *)
      County: AnsiString;      (* MY_CNTY  -- the SECONDARY subdivision *)
      Section: AnsiString;     (* MY_ARRL_SECT *)
      Park: AnsiString;        (* MY_SIG_INFO / MY_POTA_REF *)
      Iota: AnsiString;        (* MY_IOTA *)
      Country: AnsiString;     (* our CTY.DAT country prefix *)
      Continent: AnsiString;   (* our continent, as cty_continent spells it *)
      CQZone: integer;         (* MY_CQ_ZONE; 0 = unknown *)
      ITUZone: integer;        (* MY_ITU_ZONE; 0 = unknown *)

      (* THE LICENCE YEAR THIS QSO SENT -- qso.year_sent, log schema 8 (issue
         300). The number AS THE CONTEST SENDS IT (uContestBase.
         SentLicenseYearValue): 85 for a two-digit year, 1985 for a four-digit
         one, a count of years licensed -- so the sent text is rebuilt from
         the row alone. TWO FIELDS, NOT A SENTINEL, for RcvdYear's reason: 0
         is a real value (00 = first licensed in 2000) and a zero record must
         read as "none". YearSent means something only when YearSentKnown.

         UNLIKE THE OTHER FIELDS IT DOES NOT FOLLOW Source: a row backfilled
         at the schema-8 migration holds a year with my_source still NULL,
         and the year is the row's own. The repository reads it whatever the
         source; see TSentYearSource for where a new row's year comes from. *)
      YearSent: integer;
      YearSentKnown: boolean;

      (* SCHEMA 9 -- the rest of what this QSO sent of our station, AS TYPED
         (the contest's override if it stated one, else the station's, at the
         moment of logging). They FOLLOW Source, like the schema-3 fields: on
         a never-captured row they are empty and a reader falls back to the
         session; on a captured row empty means UNKNOWN.

         Name and PostalCode are UTF-8 (UTF8Encode of the setting): a name
         may be Cyrillic. A reader turns them back with UTF8Decode, never a
         string() cast. The other four are ASCII by construction. *)
      Name: AnsiString;        (* MY NAME -- ADIF MY_NAME *)
      FdClass: AnsiString;     (* MY FD CLASS -- the Field Day class, '2A' *)
      Check: AnsiString;       (* MY CHECK -- the Sweepstakes check, '07' *)
      Prec: AnsiString;        (* MY PREC -- the Sweepstakes precedence *)
      PostalCode: AnsiString;  (* MY POSTAL CODE -- ADIF MY_POSTAL_CODE *)
      FocNumber: AnsiString;   (* MY FOC NUMBER -- the FOC Marathon's *)

      (* SCHEMA 13 (issues 133 and 87, NY4I 2026-11-20). They FOLLOW Source
         like the rest; empty means "as before" on any row.
         SentUnit     the contest's own unit the QSO was SENT from (KIN, ALB,
                      KOH): the sent exchange's slot reads it, so State can
                      be the host's primary subdivision (NY) and County the
                      unit's ADIF county (NY,Kings). Empty: the slot sends
                      State, as every row before 13 did.
         RoverPlaces  every place of the rover's operation when the QSO was
                      logged, '/'-joined (KIN/QUE). The Cabrillo and on-air
                      call is AssembledCall(Call, RoverPlaces); ADIF writes
                      Call alone. Empty: Call is signed as stored -- which,
                      on a schema-12 rover row, is already NY4I/KIN/QUE. *)
      SentUnit: AnsiString;
      RoverPlaces: AnsiString;

      (* SCHEMA 14 (the ALL JA, NY4I 2026-11-23). They FOLLOW Source like the
         schema-9 fields; NULL is unknown and no row is backfilled.
         Prefecture  MY PREFECTURE -- the JARL number this QSO sent (12, 101);
                     ADIF MY_STATE, written only by a contest that sends it
         PowerClass  MY POWER CLASS -- the letter this QSO sent (H M L P);
                     ADIF APP_TR4W_POWER_CLASS *)
      Prefecture: AnsiString;
      PowerClass: AnsiString;

      (* SCHEMA 15 (NY4I, 2026-12-10). FOLLOWS Source like the schema-9
         fields; NULL is unknown and no row is backfilled.
         MemberNo  MY MEMBER NO -- the club member number this QSO sent
                   (MC123, 343), as text. NOT a wire column: a peer's row is
                   stamped with THIS station's number on arrival
                   (TLogRepository.SaveWireRow). *)
      MemberNo: AnsiString;
   end;

   (* WHERE A NEW ROW'S year_sent COMES FROM -- issue 300 (NY4I, 2026-11-13: a
      QSO record depends on nothing but its own row). SentYearSourceOf is the
      rule; the store asks it when a row is written.

         sysNone          the contest sends no year (or the record is not a
                          QSO): year_sent is NULL
         sysThisStation   logged here: the year this station sends now --
                          MY LICENSE YEAR, the contest's statement or the
                          station's (uContestFactory.SessionLicenseYearSent)
         sysPeer          a multi-op PEER's QSO: the year THE PEER sent. The
                          protocol-4 QSO packet carries it
                          (ContestExchange.YearSent / YearSentKnown); a packet
                          with none stores NONE -- never this station's year,
                          which my_source 'assumed' would otherwise stamp on it
         sysFile          imported: the year the file's STX_STRING sent *)
   TSentYearSource = (sysNone, sysThisStation, sysPeer, sysFile);

(* The value a row written before schema 3 reads back as. *)
function NotCapturedMyFacts: TQsoMyFacts;

(* my_source as stored. mfsNotCaptured is '' -- which the repository binds as
   NULL, and NULL is what "never captured" is. *)
function MyFactsSourceToken(aSource: TQsoMyFactsSource): AnsiString;
function TokenToMyFactsSource(const aToken: AnsiString): TQsoMyFactsSource;

(* Do the two hold different VALUES? Source is not compared: it says where the
   values came from, not what they are, and the editor asks this to decide
   whether the operator changed anything. *)
function MyFactsValuesDiffer(const a, b: TQsoMyFacts): boolean;

(* Do the two hold a different SENT YEAR (issue 300)? Asked apart from the
   station's values: the year has its own provenance (a backfilled row holds
   one with my_source NULL), so correcting it alone must not mark a
   never-captured row's station as edited -- that would turn its empty
   columns from "fall back to the session" into "unknown". *)
function MyFactsYearSentDiffers(const a, b: TQsoMyFacts): boolean;

(* OUR STATION AS AN EDIT QSO SAVE LEAVES IT -- the one rule behind
   uEditQSO.MyFactsAsSaved (phase 2 of schema 9, 2026-11-17).

     aShown    what the dialog showed: the row's facts as recorded
     aTyped    aShown with the operator's text in place of each shown value
     aSession  this station's values now (uLogStore.LogStoreCurrentMyFacts)

   NOTHING CHANGED: aShown, its source included -- an edit changes only what
   was edited (Q13) -- carrying aTyped's sent year, which is an edit of its
   own (MyFactsYearSentDiffers).

   SOMETHING CHANGED: marked mfsEdited. On a CAPTURED row that is aTyped. On a
   NEVER-CAPTURED row (my_source NULL) it is aSession with the changed values
   laid over it, and that is the fix for the hazard schema 9 exposed: a
   never-captured row FALLS BACK to the session for every value it lacks,
   while a captured one reads an empty value as UNKNOWN. Taking aTyped as it
   stood -- the shown blanks plus one corrected grid -- turned a Sweepstakes
   row's precedence and check, which exported the session's, into blanks. The
   untouched values are therefore frozen at exactly what the row exported
   before the edit: the session's. A value the operator did change wins; a
   blank cannot be "changed to blank" on such a row, because it was shown
   blank. The sent year is aTyped's in both cases. *)
function MyFactsAfterEdit(const aShown, aTyped, aSession: TQsoMyFacts): TQsoMyFacts;

(* DID THIS STATION LOG THE QSO, or did it arrive from a multi-op peer?

   Every local logging path stamps the record with this station's computer id
   before it is stored (MainUnit.AddRecordToLogAndSendToNetwork, the entry
   path, WSJT-X); a QSO that arrived over the network carries the PEER's,
   because a network requires every station to have a distinct id. So the id
   on the record answers the question without the caller having to say. A
   single-op station has no id (#0) on both sides, and logs everything
   itself. *)
function QsoWasLoggedHere(aQsoComputerID, aOurComputerID: AnsiChar): boolean;

(* WHERE A NEW ROW'S SENT YEAR COMES FROM -- see TSentYearSource.
   aContestSendsYear: the QSO's contest states a ReceivedYearKind (it sends
   the year it receives). aSource: the row's my_source as it is being written.
   mfsNotCaptured (a note, a QTC) and every row of a contest that sends no
   year answer sysNone. *)
function SentYearSourceOf(aContestSendsYear: boolean;
                          aSource: TQsoMyFactsSource): TSentYearSource;

(* aFacts with its sent year set to aYear (aKnown) or cleared. *)
procedure SetFactsYearSent(var aFacts: TQsoMyFacts; aKnown: boolean; aYear: integer);

(* ---------------------------------------------------------------------------
  THE IMPORT RULE -- NY4I, 2026-10-18, replacing stage 2's "an absent tag is
  unknown" for an import:

    "So the use case is I start a contest, then import. Therefore you apply
     the set my fields as if it were a new QSO. If the import has its own my
     fields, we should report that and ask the user if they should override
     the contest."
  --------------------------------------------------------------------------- *)

(* The fields aFacts holds a value for -- what a file NAMED. *)
function MyFactsFieldsPresent(const aFacts: TQsoMyFacts): TMyFactFields;

(* The fields aFile names whose value is not aContest's. A field the file does
   not name is not a difference: the file said nothing about it. *)
function MyFactsFieldsDiffering(const aFile, aContest: TQsoMyFacts): TMyFactFields;

(* A field's value as text, and the ADIF tag it travels in -- for the report. *)
function MyFactFieldValue(const aFacts: TQsoMyFacts; aField: TMyFactField): AnsiString;
function MyFactFieldTag(aField: TMyFactField): string;

(* WHAT AN IMPORTED ROW RECORDS AS OUR STATION.

    the file named none (aFile never captured)  -> the contest's, stamped
    the operator chose the file's (aUseFile)    -> the file's, as named: a
                                                   field it did not name is
                                                   UNKNOWN, never filled in
    the operator chose the contest's            -> the contest's, stamped,
                                                   every field

   aContest is this station's values at import time (uLogStore.
   LogStoreCurrentMyFacts) -- what a QSO logged now would record.

   THE FOUR FACTS ADIF HAS NO TAG FOR (FD class, check, precedence, FOC
   number) ARE aContest's IN EVERY CASE: a file cannot name what the standard
   gives it no field for, so keeping "the file's" of them would only make
   them unknown.

   THE SENT YEAR IS aFile's IN EVERY CASE (issue 300): the year a record sent
   comes from its STX_STRING (uContestBase.ApplyImportedSentYear), not from a
   MY_ tag, so the station answer does not move it. *)
function MyFactsForImport(const aFile, aContest: TQsoMyFacts;
                          aUseFile: boolean): TQsoMyFacts;

(* ---------------------------------------------------------------------------
  WHAT AN EXPORT WRITES FOR A LOGGED QSO -- log schema 3, stage 4: a logged
  QSO reads its record, never today's settings (Q13).
  --------------------------------------------------------------------------- *)

(* OUR CALL ON A LOGGED QSO -- D5: the call it recorded (my_call); else the call
   the log's entry declared (contest.my_call); and only when neither is known,
   aSessionCall -- today's MY CALL. *)
function ExportCallOf(const aFacts: TQsoMyFacts;
                      const aDeclaredCall, aSessionCall: AnsiString): AnsiString;

(* THE CALL AS SIGNED ON THE AIR AND IN CABRILLO -- ASSEMBLED FROM ITS PARTS
   (NY4I, 2026-11-20, ruling 6: never strip a suffix): the call setting as set
   (aCall, which may hold slashes of its own -- VE3FRV/W2) and, when roving,
   the places (aPlaces, '/'-joined -- KIN/QUE): VE3FRV/W2/KIN/QUE. No places,
   or no call: aCall unchanged. The ONE assembly: uRoverState.RovingCall (the
   call keyed now) and the Cabrillo export (the call a stored row signed) both
   call it. *)
function AssembledCall(const aCall, aPlaces: string): string;

(* WHAT AN IMPORTED QSO SAID IT SENT, to be written back VERBATIM: its
   exchange_sent, when the row was imported (its file's or the contest's
   station) and the file carried an STX_STRING. '' means "build it" -- every
   QSO logged here, whose exchange_sent is the contest's CANONICAL spelling
   (the RTC and UDP one) rather than the ADIF one, and every row that never
   recorded its station. *)
function RecordedSentExchange(const aFacts: TQsoMyFacts;
                              const aExchangeSent: AnsiString): AnsiString;

implementation

uses
   SysUtils;   (* SameText *)

const
   SOURCE_TOKENS: array[TQsoMyFactsSource] of AnsiString = (
      '', 'logged', 'assumed', 'imported', 'edited', 'stamped');

   FIELD_TAGS: array[TMyFactField] of string = (
      'STATION_CALLSIGN', 'MY_GRIDSQUARE', 'MY_STATE', 'MY_CNTY',
      'MY_ARRL_SECT', 'MY_POTA_REF', 'MY_IOTA', 'MY_DXCC', 'MY_CQ_ZONE',
      'MY_ITU_ZONE', 'MY_NAME', 'MY_POSTAL_CODE', 'APP_TR4W_POWER_CLASS');

function NotCapturedMyFacts: TQsoMyFacts;
begin
   Result := Default(TQsoMyFacts);
   Result.Source := mfsNotCaptured;
end;

function MyFactsSourceToken(aSource: TQsoMyFactsSource): AnsiString;
begin
   Result := SOURCE_TOKENS[aSource];
end;

function TokenToMyFactsSource(const aToken: AnsiString): TQsoMyFactsSource;
var
   s: TQsoMyFactsSource;
begin
   (* '' is NULL, which is "never captured". *)
   Result := mfsNotCaptured;
   if aToken = '' then
      begin
      Exit;
      end;

   for s := Succ(mfsNotCaptured) to High(TQsoMyFactsSource) do
      begin
      if aToken = SOURCE_TOKENS[s] then
         begin
         Result := s;
         Exit;
         end;
      end;

   (* A TOKEN THIS BUILD DOES NOT KNOW. Only a newer build could have written
      one, and VerifyIdentity refuses a newer schema, so this is a row edited
      by hand. Its values were captured by SOMETHING, so it is not "never
      captured" -- which would let a reader replace them with today's -- and
      the honest reading of a stated value of unknown provenance is that an
      operator put it there. *)
   Result := mfsEdited;
end;

function MyFactsValuesDiffer(const a, b: TQsoMyFacts): boolean;
begin
   Result := (a.Call <> b.Call)           or
             (a.Grid <> b.Grid)           or
             (a.State <> b.State)         or
             (a.County <> b.County)       or
             (a.Section <> b.Section)     or
             (a.Park <> b.Park)           or
             (a.Iota <> b.Iota)           or
             (a.Country <> b.Country)     or
             (a.Continent <> b.Continent) or
             (a.CQZone <> b.CQZone)       or
             (a.ITUZone <> b.ITUZone)     or
             (a.Name <> b.Name)           or
             (a.FdClass <> b.FdClass)     or
             (a.Check <> b.Check)         or
             (a.Prec <> b.Prec)           or
             (a.PostalCode <> b.PostalCode) or
             (a.FocNumber <> b.FocNumber) or
             (a.SentUnit <> b.SentUnit)   or
             (a.RoverPlaces <> b.RoverPlaces) or
             (a.Prefecture <> b.Prefecture) or
             (a.PowerClass <> b.PowerClass) or
             (a.MemberNo <> b.MemberNo);
end;

function MyFactsYearSentDiffers(const a, b: TQsoMyFacts): boolean;
begin
   Result := (a.YearSentKnown <> b.YearSentKnown) or
             (a.YearSentKnown and (a.YearSent <> b.YearSent));
end;

(* aBase with every value aTyped changed from aShown laid over it. *)
function OverlayChangedFacts(const aBase, aShown, aTyped: TQsoMyFacts): TQsoMyFacts;

   procedure Take(var aInto: AnsiString; const aWas, aNow: AnsiString);
   begin
      if aNow <> aWas then
         begin
         aInto := aNow;
         end;
   end;

begin
   Result := aBase;
   Take(Result.Call, aShown.Call, aTyped.Call);
   Take(Result.Grid, aShown.Grid, aTyped.Grid);
   Take(Result.State, aShown.State, aTyped.State);
   Take(Result.County, aShown.County, aTyped.County);
   Take(Result.Section, aShown.Section, aTyped.Section);
   Take(Result.Park, aShown.Park, aTyped.Park);
   Take(Result.Iota, aShown.Iota, aTyped.Iota);
   Take(Result.Country, aShown.Country, aTyped.Country);
   Take(Result.Continent, aShown.Continent, aTyped.Continent);
   Take(Result.Name, aShown.Name, aTyped.Name);
   Take(Result.FdClass, aShown.FdClass, aTyped.FdClass);
   Take(Result.Check, aShown.Check, aTyped.Check);
   Take(Result.Prec, aShown.Prec, aTyped.Prec);
   Take(Result.PostalCode, aShown.PostalCode, aTyped.PostalCode);
   Take(Result.FocNumber, aShown.FocNumber, aTyped.FocNumber);
   Take(Result.SentUnit, aShown.SentUnit, aTyped.SentUnit);
   Take(Result.RoverPlaces, aShown.RoverPlaces, aTyped.RoverPlaces);
   Take(Result.Prefecture, aShown.Prefecture, aTyped.Prefecture);
   Take(Result.PowerClass, aShown.PowerClass, aTyped.PowerClass);
   Take(Result.MemberNo, aShown.MemberNo, aTyped.MemberNo);
   if aTyped.CQZone <> aShown.CQZone then
      begin
      Result.CQZone := aTyped.CQZone;
      end;
   if aTyped.ITUZone <> aShown.ITUZone then
      begin
      Result.ITUZone := aTyped.ITUZone;
      end;
end;

function MyFactsAfterEdit(const aShown, aTyped, aSession: TQsoMyFacts): TQsoMyFacts;
begin
   (* See the declaration. *)
   if not MyFactsValuesDiffer(aTyped, aShown) then
      begin
      Result := aShown;
      end
   else if aShown.Source = mfsNotCaptured then
      begin
      Result := OverlayChangedFacts(aSession, aShown, aTyped);
      Result.Source := mfsEdited;
      end
   else
      begin
      Result := aTyped;
      Result.Source := mfsEdited;
      end;
   SetFactsYearSent(Result, aTyped.YearSentKnown, aTyped.YearSent);
end;

function QsoWasLoggedHere(aQsoComputerID, aOurComputerID: AnsiChar): boolean;
begin
   Result := aQsoComputerID = aOurComputerID;
end;

function SentYearSourceOf(aContestSendsYear: boolean;
                          aSource: TQsoMyFactsSource): TSentYearSource;
begin
   Result := sysNone;
   if not aContestSendsYear then
      begin
      Exit;
      end;
   case aSource of
      mfsLogged, mfsEdited:
         begin
         Result := sysThisStation;
         end;
      mfsAssumed:
         begin
         Result := sysPeer;
         end;
      mfsImported, mfsStamped:
         begin
         Result := sysFile;
         end;
   else
      begin
      Result := sysNone;
      end;
   end;
end;

procedure SetFactsYearSent(var aFacts: TQsoMyFacts; aKnown: boolean; aYear: integer);
begin
   aFacts.YearSentKnown := aKnown and (aYear >= 0);
   if aFacts.YearSentKnown then
      begin
      aFacts.YearSent := aYear;
      end
   else
      begin
      aFacts.YearSent := 0;
      end;
end;

function MyFactFieldValue(const aFacts: TQsoMyFacts; aField: TMyFactField): AnsiString;

   function Zone(aZone: integer): AnsiString;
   begin
      Result := '';
      if aZone > 0 then
         begin
         Str(aZone, Result);
         end;
   end;

begin
   case aField of
      mffCall:    Result := aFacts.Call;
      mffGrid:    Result := aFacts.Grid;
      mffState:   Result := aFacts.State;
      mffCounty:  Result := aFacts.County;
      mffSection: Result := aFacts.Section;
      mffPark:    Result := aFacts.Park;
      mffIota:    Result := aFacts.Iota;
      mffCountry: Result := aFacts.Country;
      mffCQZone:  Result := Zone(aFacts.CQZone);
      mffITUZone: Result := Zone(aFacts.ITUZone);
      mffName:    Result := aFacts.Name;
      mffPostalCode: Result := aFacts.PostalCode;
      mffPowerClass: Result := aFacts.PowerClass;
   else
      Result := '';
   end;
end;

function MyFactFieldTag(aField: TMyFactField): string;
begin
   Result := FIELD_TAGS[aField];
end;

function MyFactsFieldsPresent(const aFacts: TQsoMyFacts): TMyFactFields;
var
   f: TMyFactField;
begin
   Result := [];
   if aFacts.Source = mfsNotCaptured then
      begin
      Exit;
      end;
   for f := Low(TMyFactField) to High(TMyFactField) do
      begin
      if Length(MyFactFieldValue(aFacts, f)) > 0 then
         begin
         Include(Result, f);
         end;
      end;
end;

function MyFactsFieldsDiffering(const aFile, aContest: TQsoMyFacts): TMyFactFields;
var
   f: TMyFactField;
begin
   Result := [];
   for f := Low(TMyFactField) to High(TMyFactField) do
      begin
      if (f in MyFactsFieldsPresent(aFile)) and
         (not SameText(MyFactFieldValue(aFile, f), MyFactFieldValue(aContest, f))) then
         begin
         Include(Result, f);
         end;
      end;
end;

function ExportCallOf(const aFacts: TQsoMyFacts;
                      const aDeclaredCall, aSessionCall: AnsiString): AnsiString;
begin
   if (aFacts.Source <> mfsNotCaptured) and (Length(aFacts.Call) > 0) then
      begin
      Result := aFacts.Call;
      end
   else if Length(aDeclaredCall) > 0 then
      begin
      Result := aDeclaredCall;
      end
   else
      begin
      Result := aSessionCall;
      end;
end;

function AssembledCall(const aCall, aPlaces: string): string;
begin
   Result := aCall;
   if (aCall <> '') and (Trim(aPlaces) <> '') then
      begin
      Result := aCall + '/' + Trim(aPlaces);
      end;
end;

function RecordedSentExchange(const aFacts: TQsoMyFacts;
                              const aExchangeSent: AnsiString): AnsiString;
begin
   Result := '';
   if aFacts.Source in [mfsImported, mfsStamped] then
      begin
      Result := aExchangeSent;
      end;
end;

function MyFactsForImport(const aFile, aContest: TQsoMyFacts;
                          aUseFile: boolean): TQsoMyFacts;
begin
   if (aFile.Source <> mfsNotCaptured) and aUseFile then
      begin
      Result := aFile;
      Result.Source := mfsImported;
      (* A FIELD NO ADIF TAG CAN NAME IS NOT ONE THE FILE LEFT UNSAID. ADIF
         3.1.6 has no MY_ tag for the Field Day class, the Sweepstakes check
         and precedence or the FOC number, so "the file's, as named" has
         nothing to say about them; leaving them unknown would make every
         imported Sweepstakes QSO without an STX_STRING export a blank
         precedence and check. They are the contest's, as for a QSO logged
         now. *)
      Result.FdClass := aContest.FdClass;
      Result.Check := aContest.Check;
      Result.Prec := aContest.Prec;
      Result.FocNumber := aContest.FocNumber;
      (* SCHEMA 14: THE PREFECTURE IS THE SAME CASE. Its export tag, MY_STATE,
         is read into State -- the place -- because the importer cannot tell a
         JARL number from another country's subdivision code without the
         contest; so the file names no prefecture, and it is the contest's.
         The power class has its own tag (APP_TR4W_POWER_CLASS) and stays the
         file's, as named. *)
      Result.Prefecture := aContest.Prefecture;
      (* SCHEMA 15: THE MEMBER NUMBER TOO. ADIF has no MY_ tag for a club
         member number, so the file names none and it is the contest's. *)
      Result.MemberNo := aContest.MemberNo;
      end
   else
      begin
      Result := aContest;
      Result.Source := mfsStamped;
      end;
   (* THE SENT YEAR IS THE RECORD'S, whichever station the operator chose
      (issue 300): it is what the file's STX_STRING sent, not a MY_ tag. *)
   SetFactsYearSent(Result, aFile.YearSentKnown, aFile.YearSent);
end;

end.
