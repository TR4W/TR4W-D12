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

(* PARKS ON THE AIR -- an activation, logged as a contest.

  NY4I, 2026-10-13 (design Q6): "yes, make POTA a contest class. while it is
  not a contest per se, just like with GENERAL QSO, we treat it that way."
  General QSO is the precedent: registered without being a contest, on
  TContestBase, writing no ADIF CONTEST_ID. No TActivityBase until a second
  activity (SOTA, WWFF) shows what is genuinely shared (design section 6).

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: '';  WA7BNM: 0000;  QRZRUID: 0;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: NoDomesticMults;  P: 0;  AE: RSTAndPOTAPark;
   XM: NoDXMults;  QP: OnePointPerQSO;  ADIFName: '';  CABName: '';
   FriendlyName: 'Parks on the Air(r) Logging'

  Blank ADIFName and CABName are the enum's spelling, 'POTA'.

  WHAT MOVED HERE, EACH SITE DELETED WHERE IT STOOD (2026-10-13):

    FCONTEST.FoundContest's arm       DescribeSession
    MainUnit.ApplyClasslessADIFImport ApplyADIFImport (the routine is gone:
                                      POTA was its last contest)
    PostUnit's ADIF tail, x3          EmitADIFExchangeFields,
                                      FormatADIFReceivedExchange and
                                      EmitADIFContestFields
    uADIF's `ceContest <> POTA`       WritesADIFContestId
    uNewContest.ClasslessPrompts, x2  DescribeNewContestPrompts
    MainUnit's menu test              OffersParkTools
    LOGSTUFF's OnePointPerQSO arm     CalculateQSOPoints (the arm was
                                      deleted at M10 S3)

  The three TRDOS helpers those sites called are leaves now --
  uPOTAReference (IsValidPOTAPark, ResolvePOTAParkFromADIF, LooksLikeAState)
  and uGridShape (Tree.LooksLikeAGrid's two halves).

  WHAT DID NOT MOVE, AND WHY. The EXCHANGE SHAPE RSTAndPOTAPark is the
  engine's until M10 retires the shared shapes (Q4): LOGSTUFF's parser for
  it (ProcessRSTAndPOTAPark) reads the downloaded park list, MY PARK and the
  operator name set, and the base's ParseReceivedExchange already hands the
  session's shape to it -- so a POTA exchange parses exactly as it did.
  The park list, its download and the park-name display are POTA DATA, not
  rules (uPOTAParks, MainUnit).

  ONE CONTACT IS ONE RECORD (issue 399, NY4I 2026-12-21): a station in several
  parks at once -- a two-fer, an n-fer -- is one row, one QSO and one point,
  with every park in it (uReceivedParks), and one ADIF record whose POTA_REF and
  SIG_INFO are the list. Until then it was a row per park,
  linked like a county line; a log made before still holds such rows, and the
  export makes one record of them (uADIF.MergeLinkedADIFContacts). *)
unit uContestPOTA;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestPOTA = class(TContestBase)
   protected
      (* PROTECTED, MATCHING THE BASE -- callers use the properties,
         descendants override the getters. Every getter below states
         the ContestsArray row quoted above. *)
      function GetDisplayName: string; override;
      function GetSchedule: string; override;
      function GetCabrilloName: string; override;
      function GetADIFContestId: string; override;
      function GetWA7BNMId: integer; override;
      function GetQRZRUId: integer; override;
      function GetSubmissionEmail: string; override;
      function GetDomesticFileName: string; override;
      function GetFriendlyName: string; override;
      function GetInitialExchangeKind: InitialExchangeType; override;
      function GetExchangeKind: ExchangeType; override;
      function GetReceivedExchangeFields: ExchangeInformationRecord; override;
      function ParseReceivedExchangeFormat(const aText: string;
                                           aParsers: TExchangeParsers;
                                           var aExch: ContestExchange): boolean; override;
      (* WHAT WE SEND, IN ORDER -- see TSentExchange. *)
      procedure DescribeSentExchange(aSent: TSentExchange); override;
      function GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                       const aQso: ContestExchange;
                                       const aCtx: TCabrilloQSOContext): string; override;
      function GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                           const aQso: ContestExchange;
                                           const aCtx: TCabrilloQSOContext): string; override;

      (* Its yes/no facts -- see TContestBase.GetFlags (M10 S5). *)
      function GetFlags: TContestFlags; override;
      function GetIsUSQSOParty: boolean; override;
      function GetWritesADIFContestId: boolean; override;
      function GetOffersParkTools: boolean; override;
      function GetEditsWorkedState: boolean; override;
      (* NO QSO POINTS -- see TContestBase.HasQSOPoints (NY4I, 2026-12-22). *)
      function GetHasQSOPoints: boolean; override;
      (* THE CONTEST'S OWN RULE. Protected, as on TContestBase: ScoreQSO is
         the one public scoring entry. *)
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
   public
      (* ADIF EXPORT -- PostUnit's tail. *)
      function FormatADIFReceivedExchange(const aQso: ContestExchange;
                                          aExchangeCarriesRST: boolean): string; override;
      function EmitADIFExchangeFields(const aMy: TMyStationExchange;
                                      const aQso: ContestExchange;
                                      aExchangeCarriesRST: boolean): string; override;
      function EmitADIFContestFields(const aQso: ContestExchange): string; override;
      (* POTA WRITES ITS OWN STATE AND DXCC in EmitADIFExchangeFields, so it
         answers '' to the base's grid rule: uADIF would otherwise write a
         second DXCC beside the one this class writes. A hunter's grid-derived
         state is written there, after its DXCC. *)
      function ADIFWorkedStationState(const aQso: ContestExchange): string; override;
      (* POTA WRITES ITS OWN MY_STATE in EmitADIFExchangeFields, or leaves it
         out because it cannot be told. False for every value, so that uADIF
         does not add the station's usual state where this class wrote none
         (issue 400). *)
      function MyStateIsASubdivision(const aMyState: string): boolean; override;
      (* ADIF IMPORT. *)
      procedure ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                const aSession: TADIFImportSession;
                                var aExch: ContestExchange); override;
   public
      (* SET-UP -- see TContestBase.DescribeSession. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
   public
      (* THE NEW CONTEST DIALOG'S PROMPTS. *)
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
      function NewContestValueRefusal(aField: TNewContestField;
                                      const aValue: string): string; override;
      (* A BLANK EXCHANGE -- see TContestBase.AcceptsBlankExchange (M11 S7). *)
      function AcceptsBlankExchange: boolean; override;
      (* ROOM FOR A LIST OF PARKS -- see TContestBase.ExchangeEntryMaxLength
         (issue 399). *)
      function ExchangeEntryMaxLength: integer; override;
   public
      (* MAY AN EXCHANGE WORD BE A GRID? -- see
         TContestBase.ExchangeTextMayHoldGridSquare (M11 S9e part 1). *)
      function ExchangeTextMayHoldGridSquare: boolean; override;
   public
      (* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns
         (2026-12-15). *)
      function LogColumns: TLogColumnSet; override;
      (* THE QTH COLUMN HOLDS THE PARKS WORKED: headed so, two to a line -- see
         TContestBase.QTHColumnItemsPerLine (2026-12-21). *)
      function GetQTHColumnHeading: string; override;
      function GetQTHColumnItemsPerLine: integer; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
      (* THE PARKS IN THE LOG'S NAME -- see TContestBase.LogNameDetail. *)
      function LogNameDetail(const aMyPark: string): string; override;
      (* The state the parks are in -- see TContestBase.DescribeWorkedStation. *)
      procedure DescribeWorkedStation(aContact: TWorkedStationFacts); override;
      (* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
         TContestBase.DefaultCategoryMode (2026-12-15). *)
      function DefaultCategoryMode: tCategoryMode; override;
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   SysUtils, uContestRegistry, uContestFixedPoints,
   (* EmitADIFField -- the tags this contest writes. *)
   uADIF,
   (* IsPOTAParkList, NormalizedPOTAParkList, SplitPOTAParkList,
      ResolvePOTAParkFromADIF, LooksLikeAState. *)
   uPOTAReference,
   (* ReceivedParkList, SetReceivedParks -- the parks worked. *)
   uReceivedParks,
   (* LooksLikeGridSquare. *)
   uGridShape,
   (* SParkListPrompt, SStationFieldPark. *)
   uAppStrings,
   (* Where OUR park is: the downloaded park list's entity and subdivision. *)
   uPOTAParks,
   (* Which state the activation is in: ActivationState, ParksWithLocation,
      ParkStateQuestion (issue 400). *)
   uPOTAActivation,
   Log4D;

var
   logger: TLogLogger;
   (* The last MY PARK reported as unknown, so a log of a thousand
      QSOs says it once and not a thousand times. *)
   lastUnlocatedPark: string;

(* OUR OWN DXCC AND STATE, FROM OUR PARKS -- Q62 (NY4I, 2026-10-17: "when they
   set up and select their park ... we should see they are in Canada") and
   issue 400.

   MY_DXCC: each park's entity is the park list's own entityId (US-0002 is
   Alaska, 6) and, for a park the list does not hold, the one its prefix names
   (uPOTAReference.POTAPrefixDXCC, 0 when that names several or none). Written
   when every park names the SAME entity: "if ambiguous, don't" (NY4I,
   2026-12-02).

   MY_STATE: uPOTAActivation.ActivationState -- the one state the parks share,
   else the one the operator stated for this log. Written only when ADIF has a
   Primary Administrative Subdivision of that code for that entity (the US,
   Alaska, Hawaii and Canada). aState is that answer, '' when there is none.

   Whatever could not be told is said once in the log, not once per QSO. *)
function MyStationLocationFields(const aMyPark, aState: string): string;
var
   parks: TPOTAParkArray;
   i: integer;
   dxcc: integer;
   firstDXCC: integer;
   locations: string;
   dxccKnown: boolean;
   unlisted: string;
   states: TPOTAParkArray;
   noSharedState: boolean;
begin
   Result := '';
   unlisted := '';
   parks := SplitPOTAParkList(aMyPark);
   if Length(parks) = 0 then
      begin
      Exit;
      end;

   firstDXCC := 0;
   dxccKnown := True;
   for i := 0 to High(parks) do
      begin
      if not GetPOTAParkEntity(parks[i], dxcc, locations) then
         begin
         dxcc := POTAPrefixDXCC(parks[i]);
         if unlisted <> '' then
            begin
            unlisted := unlisted + ',';
            end;
         unlisted := unlisted + parks[i];
         end;

      if i = 0 then
         begin
         firstDXCC := dxcc;
         end;
      if (dxcc <= 0) or (dxcc <> firstDXCC) then
         begin
         dxccKnown := False;
         end;
      end;

   if dxccKnown then
      begin
      Result := EmitADIFField('MY_DXCC', IntToStr(firstDXCC));
      if (aState <> '') and
         IsADIFPrimarySubdivisionOfDXCC(firstDXCC, aState) then
         begin
         Result := Result + EmitADIFField('MY_STATE', aState);
         end;
      end;

   if aMyPark = lastUnlocatedPark then
      begin
      Exit;
      end;
   if (aState = '') and
      (ParkStateQuestion(aMyPark, states, noSharedState) <> psqNone) then
      begin
      lastUnlocatedPark := aMyPark;
      logger.Warn(Format(
         'POTA ADIF: no state is known for park(s) %s, so MY_STATE is left ' +
         'out. State it for this log: MY STATE.', [aMyPark]));
      end;
   if unlisted <> '' then
      begin
      lastUnlocatedPark := aMyPark;
      logger.Warn(Format(
         'POTA ADIF: park(s) %s not in the park list. Written: %s. Download ' +
         'the park list (Help menu).', [unlisted, Trim(Result)]));
      end;
end;

(* ONE POINT A CONTACT, whatever the mode -- the legacy LOGSTUFF
   OnePointPerQSO arm (deleted at M10 S3), `RXData.QSOPoints := 1`, through
   the FixedModePoints helper. *)
procedure TContestPOTA.CalculateQSOPoints(var aQso: ContestExchange);
begin
   aQso.QSOPoints := FixedModePoints(aQso.Mode, 1, 1, 1);
end;

(* POTA HAS NO QSO POINTS (NY4I, 2026-12-22: "POTA does not have points so we
   need a contest class option to not show points"). It hides the log grid's
   Pts column (uContestBase.ContestLogColumns). It is a display statement
   today: CalculateQSOPoints above still gives a contact its 1, which the
   totals and exports read, until NY4I decides each of those. *)
function TContestPOTA.GetHasQSOPoints: boolean;
begin
   Result := False;
end;

function TContestPOTA.GetDisplayName: string;
begin
   (* The human name, the row's FriendlyName (M9a). *)
   Result := 'Parks on the Air(r) Logging';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row POTA: status unscheduled; rules none recorded; rules year none
   recorded. *)
function TContestPOTA.GetSchedule: string;
begin
   Result := 'unscheduled';
end;

function TContestPOTA.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it resolves
      to. *)
   Result := 'POTA';
end;

function TContestPOTA.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank, so the enum's spelling. Export writes NO
      CONTEST_ID for an activation (WritesADIFContestId); the score-posting
      clients still send this. *)
   Result := 'POTA';
end;

function TContestPOTA.GetWA7BNMId: integer;
begin
   Result := 0;
end;

function TContestPOTA.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestPOTA.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestPOTA.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestPOTA.GetFriendlyName: string;
begin
   Result := 'Parks on the Air(r) Logging';
end;

function TContestPOTA.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestPOTA.GetExchangeKind: ExchangeType;
begin
   Result := RSTAndPOTAPark;
end;

function TContestPOTA.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQTH;
end;

function TContestPOTA.ParseReceivedExchangeFormat(const aText: string;
                                                  aParsers: TExchangeParsers;
                                                  var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTAndPOTAPark(aText, aExch);
end;

procedure TContestPOTA.DescribeWorkedStation(aContact: TWorkedStationFacts);
begin
   aContact.State(StateOfWorkedParks(ReceivedParkList(aContact.Qso)));
end;

function TContestPOTA.ExchangeTextMayHoldGridSquare: boolean;
begin
   Result := True;
end;

procedure TContestPOTA.DescribeSentExchange(aSent: TSentExchange);
begin
   (* NY4I, 2026-12-26. An activation states the state it is in (issue 400). *)
   aSent.RST;
   if aSent.My.MyStatedState <> '' then
      begin
      aSent.Location(aSent.My.MyStatedState);
      end
   else
      begin
      aSent.State;
      end;
end;

function TContestPOTA.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                              const aQso: ContestExchange;
                                              const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentNotHandled(aMy, aQso, aCtx);
end;

function TContestPOTA.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                  const aQso: ContestExchange;
                                                  const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedNotHandled(aMy, aQso, aCtx);
end;

function TContestPOTA.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfQSOByMode];
end;

function TContestPOTA.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* AN ACTIVATION, NOT A CONTEST: no CONTEST_ID in ADIF. uADIF.EmitADIFRecord
   tested `rec.ceContest <> POTA` until this class existed. *)
function TContestPOTA.GetWritesADIFContestId: boolean;
begin
   Result := False;
end;

(* MainUnit hid Download POTA Parks and Repeat POTA Parks (2nd Op) when
   `Contest <> POTA`. *)
function TContestPOTA.GetOffersParkTools: boolean;
begin
   Result := True;
end;

(* A contact from WSJT-X has no typed exchange, so without this it could never
   be given its state (NY4I, 2026-12-26). It is no multiplier here. *)
function TContestPOTA.GetEditsWorkedState: boolean;
begin
   Result := True;
end;

(* THE SRX_STRING IS THE EXCHANGE AS TYPED, every word of it and nothing added,
   whatever the exchange's RST flag says (NY4I, 2026-12-31: "POTA is ... more
   WYSIWYG"; free text beside a park was in the log and not in the ADIF). The
   parks have tags of their own (EmitADIFContestFields). A contact with nothing
   typed -- from WSJT-X, or a file without an SRX_STRING -- gives its parks. *)
function TContestPOTA.FormatADIFReceivedExchange(const aQso: ContestExchange;
                                                 aExchangeCarriesRST: boolean): string;
begin
   Result := string(aQso.ExchString);
   if Result = '' then
      begin
      Result := ReceivedParkList(aQso);
      end;
end;

(* THE ACTIVATION, THE SRX_STRING, AND WHERE A HUNTER NOT IN A PARK IS --
   PostUnit's tail, in the order it wrote them:

     MY_SIG, MY_SIG_INFO, MY_POTA_REF   our park, MY PARK
     MY_DXCC, MY_STATE                  OUR place, from our park (Q62)
     SRX_STRING                         FormatADIFReceivedExchange above
     DXCC                               the worked station's, from its
                                        CALLSIGN (Q62) -- every QSO, a park
                                        hunter's too
     STATE                              the state typed in the exchange, with
                                        a park or without one
     GRIDSQUARE                         a hunter who sent a grid

   THE TYPED STATE (NY4I, 2026-12-22: "A state typed in the exchange should go
   in the ADIF state") is DomesticQTH, where ProcessRSTAndPOTAPark keeps it.
   Until then only ExchString was read, and not at all for a QSO with a park,
   so '599 OH' and '599 US-1880 FL' wrote no STATE. A section ('EMA') is no
   state and is not written. A park's own '@US-CA' is not turned into a STATE
   here: it stays in POTA_REF. A lone state or a grid in ExchString is looked
   for only when the QSO's QTH is not a park.

   Q62 (NY4I, 2026-10-17): DXCC used to be the literal 291 for anything that
   LOOKED like a state, so a hunter in Ontario was the USA, and a hunter who
   sent a park got none. STATE stays what the hunter sent. ADIF 3.1: DXCC is
   the contacted station's entity code, MY_DXCC the logging station's; STATE
   and MY_STATE are the contacted / logging station's Primary Administrative
   Subdivision, an enumeration that exists only for some DXCC entities.

   A GRID IS ALWAYS LOOKED FOR (M11 S9b). This used to ask whether the
   SESSION'S exchange could carry one (GRID_CARRYING_EXCHANGES, handed in as
   data). POTA's session exchange is its own, RSTAndPOTAPark, which is in
   that set, and nothing else can set it: the answer was always yes. *)
function TContestPOTA.EmitADIFExchangeFields(const aMy: TMyStationExchange;
                                             const aQso: ContestExchange;
                                             aExchangeCarriesRST: boolean): string;
var
   myState: string;
   typedState: string;
begin
   (* On first need: a headless /EXPORT never starts the startup load. *)
   EnsurePOTAParksLoaded;
   myState := ActivationState(aMy.MyPark, aMy.MyStatedState);
   Result := EmitADIFField('MY_SIG', 'POTA');
   Result := Result + EmitADIFField('MY_SIG_INFO', aMy.MyPark);
   (* MY_POTA_REF IS A POTA REFERENCE LIST (IsPOTAParkList): a park that is
     not one stays in MY_SIG_INFO, which takes any text, and is not written
     here. *)
   (* SEVERAL PARKS (issue 397): ADIF's POTARefList, comma-delimited, no
     spaces -- 'US-1234,US-9876'.
     A PARK IN SEVERAL STATES SAYS WHICH ONE WE ARE IN (issue 400):
     'US-4562@US-CA', the same state MY_STATE gives below. MY_SIG_INFO above
     keeps the plain references. *)
   if IsPOTAParkList(aMy.MyPark) then
      begin
      Result := Result + EmitADIFField('MY_POTA_REF',
                                       ParksWithLocation(aMy.MyPark, myState));
      end;
   Result := Result + MyStationLocationFields(aMy.MyPark, myState);
   Result := Result + EmitADIFField('SRX_STRING',
      FormatADIFReceivedExchange(aQso, aExchangeCarriesRST));
   Result := Result + EmitADIFField('DXCC', ADIFWorkedStationDXCC(aQso));

   typedState := UnicodeUpperCase(Trim(string(aQso.DomesticQTH)));
   if LooksLikeAState(typedState) then
      begin
      Result := Result + EmitADIFField('STATE', typedState);
      Exit;
      end;

   if ReceivedParkList(aQso) <> '' then
      begin
      Exit;
      end;

   if LooksLikeAState(string(aQso.ExchString)) then
      begin
      Result := Result + EmitADIFField('STATE', string(aQso.ExchString));
      end
   else
      begin
      if LooksLikeGridSquare(string(aQso.ExchString)) and
         IsADIFGridSquare(string(aQso.ExchString)) then
         begin
         Result := Result + EmitADIFField('GRIDSQUARE', string(aQso.ExchString));
         (* THE HUNTER SENT A GRID, NO STATE (NY4I, 2026-11-25): its state when
            the grid lies in one state and ADIF allows it for the call's
            country. DXCC was written above, so it is not repeated. *)
         Result := Result + EmitADIFField('STATE',
            ADIFStateOfGridSquare(string(aQso.ExchString),
                                  string(aQso.QTH.CountryID)));
         end;
      end;
end;

function TContestPOTA.ADIFWorkedStationState(const aQso: ContestExchange): string;
begin
   (* POTA writes its own STATE -- see the declaration. *)
   Result := '';
end;

(* THE PARKS WORKED, IN ALL THREE TAGS ADIF HAS FOR THEM -- SIG, SIG_INFO and
   POTA_REF, whose type is a comma-separated list (POTARefList) and which
   alone may carry a location ('US-4562@US-CA', issue 400). PostUnit's
   location `case` named POTA for this; a QTH that is not a park writes nothing
   here, as the arm did. *)
function TContestPOTA.EmitADIFContestFields(const aQso: ContestExchange): string;
var
   parks: string;
begin
   Result := '';
   parks := ReceivedParkList(aQso);
   if parks <> '' then
      begin
      Result := EmitADIFField('SIG', 'POTA');
      Result := Result + EmitADIFField('SIG_INFO', ParksWithoutLocation(parks));
      Result := Result + EmitADIFField('POTA_REF', parks);
      end;
end;

(* THE PARKS A RECORD NAMES, ELSE THE STATE IT NAMES -- MainUnit's
   ApplyClasslessADIFImport arm, moved whole. It replaced the base's default
   there rather than adding to it, so this does not call inherited: a record
   naming neither keeps what the generic import gave it.
   A LIST TOO LONG FOR THE RECORD (more than 28 parks) KEEPS ITS FIRST PARK
   and is reported in the log by name, never cut without a word.
   A PARK'S RECORD KEEPS ITS STATE TOO (NY4I, 2026-12-22: "imports will most
   likely not have the full park definition with @us-ar so the state should be
   set from the <state> field"). It was read only when there was no park. *)
procedure TContestPOTA.ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                       const aSession: TADIFImportSession;
                                       var aExch: ContestExchange);
var
   parkRef: string;
begin
   (* THE SRX_STRING WHOLE, a leading report included: FormatADIFReceivedExchange
      writes what was typed, and this is its inverse. The common import took the
      report off, so a second export lost it (issue 593). *)
   if Trim(aTemps.SRX_String) <> '' then
      begin
      aExch.ExchString := ShortString(Trim(aTemps.SRX_String));
      end;

   parkRef := ResolvePOTAParkFromADIF(aTemps.POTARef, aTemps.SIG, aTemps.SIG_Info);
   if parkRef <> '' then
      begin
      if not SetReceivedParks(aExch, parkRef) then
         begin
         SetReceivedParks(aExch, SplitPOTAReferenceList(parkRef)[0]);
         logger.Error(Format('POTA ADIF import: %s names more parks than one ' +
            'contact holds. Only the first was kept, of: %s',
            [string(aExch.Callsign), parkRef]));
         end;
      if LooksLikeAState(aTemps.State) then
         begin
         aExch.DomesticQTH := ShortString(aTemps.State);
         end;
      end
   else
      begin
      if LooksLikeAState(aTemps.State) then
         begin
         aExch.QTHString   := ShortString(aTemps.State);
         aExch.DomesticQTH := ShortString(aTemps.State);
         end;
      end;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as it
   stood (2026-10-13). See TContestBase.DescribeSession: this writes no global
   and reads nothing of aStation. Dupes are allowed -- a hunter works the
   same activator again from another park -- and auto-dupe is off both
   ways. The arm's last line built the operator name set from TRMASTER.DTA;
   that is an engine action, so it is asked for (UseOperatorNameSet) and the
   applier runs it last, where the arm did. *)
procedure TContestPOTA.DescribeSession(const aStation: TStationContext;
                                       aSession: TSessionDefaults);
begin
   aSession.AllowDupeQSOs := True;
   aSession.AutoDupeEnableCQ := False;
   aSession.AutoDupeEnableSAndP := False;
   aSession.ContestName := 'POTA';
   aSession.WARCEnabled := True;
   aSession.SetCQMemory(CW, smkF1, 'CQ^POTA \ \ ');
   aSession.SetCQMemory(CW, smkF2, 'CQ^POTA CQ^POTA \ \ FD');
   aSession.QSLCW := '73 \ EE';
   aSession.UseOperatorNameSet;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest.ClasslessPrompts' two POTA
   arms, moved as they stood (2026-10-13): the "I am in" box captioned
   'Activator' on choosing, and MY PARK with its comment when it is ticked.
   'Activator' was a literal in the dialog, not a TC_ string; it is kept as
   one.
   MY PARK IS A LIST SINCE 2026-12-20 (issue 398): an activator may be in
   several parks at once, so the dialog shows its park list for the row. *)
procedure TContestPOTA.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.OfferIAmInCaption('Activator');
   aPrompts.AskParkListWhenInside(SParkListPrompt);
   (* WHICH STATE, when the parks do not say (issue 400). It is this log's MY
      STATE only; the station's usual state is not touched. *)
   aPrompts.AskParkStateWhenInside(SParkStateType, SParkStateLabel);
end;

(* A PARK VALUE THAT IS NOT ONE IS NOT QUEUED (issue 398). The park list can
   only give a good one; this is the contest's own statement of the rule,
   the export's and Tools > This contest's values' (IsPOTAParkList). *)
function TContestPOTA.NewContestValueRefusal(aField: TNewContestField;
                                             const aValue: string): string;
begin
   Result := '';
   if (aField = ncfMyPark) and
      (not IsPOTAParkList(aValue)) then
      begin
      Result := SStationFieldPark;
      end;
   if (aField = ncfMyState) and
      (not LooksLikeAState(UpperCase(aValue))) then
      begin
      Result := UnicodeFormat(SParkStateRefused, [aValue]);
      end;
end;

(* POTA DECIDES MY_STATE ITSELF -- see the declaration (issue 400). *)
function TContestPOTA.MyStateIsASubdivision(const aMyState: string): boolean;
begin
   Result := False;
end;

(* THE RECEIVED EXCHANGE MAY BE BLANK, at every station -- M11 S7,
   2026-10-14. It was the session's RSTAndPOTAPark shape; see
   TContestBase.AcceptsBlankExchange. *)
function TContestPOTA.AcceptsBlankExchange: boolean;
begin
   Result := True;
end;

(* A REPORT AND TEN PARKS OF FIVE DIGITS ARE 92 CHARACTERS (issue 399); 120
   leaves room for a name or a state beside them. *)
function TContestPOTA.ExchangeEntryMaxLength: integer;
begin
   Result := 120;
end;

(* THE LOG GRID'S COLUMNS -- NY4I, 2026-12-15: every contest states them; the
   base has no answer. The set is what its received exchange carries and the
   multipliers it counts.
   ISSUE 506 (NY4I, 2026-12-22): "POTA log grid should show QTH and Park and
   signal report since in POTA operators do tend to give different signal
   reports." So, beside the parks (the QTH column, headed Park): both reports,
   RSTSent and RSTReceived, as ProcessRSTAndPOTAPark stores them, and the state
   (or section) the station gave, which that parser keeps in DomesticQTH, with
   or without a park.
   The Pts column in LOG_COLUMNS_ALWAYS_SHOWN is NOT shown: POTA has no QSO
   points (GetHasQSOPoints), and ContestLogColumns takes it out. *)
function TContestPOTA.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColRSTSent,
                                         logColRSTReceived,
                                         logColState,
                                         logColQTH];
end;

function TContestPOTA.GetQTHColumnHeading: string;
begin
   Result := SLogColumnPark;
end;

function TContestPOTA.GetQTHColumnItemsPerLine: integer;
begin
   Result := 2;
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). The parks the worked station
   is in: the QTH box has ten characters, which is one park (issue 399). *)
(* ISSUE 503: 'POTA 2026-12-22 US-3791_US-1880 NY4I.db'. EVERY park, joined
  with '_'. A hunter's log has no park and keeps 'POTA <date> <call>.db'. The
  list is taken as SplitPOTAParkList reads it, so a stray piece that is no park
  adds nothing. *)
function TContestPOTA.LogNameDetail(const aMyPark: string): string;
var
   parks: TPOTAParkArray;
   i: integer;
begin
   Result := '';
   parks := SplitPOTAParkList(aMyPark);
   for i := 0 to High(parks) do
      begin
      if Result <> '' then
         begin
         Result := Result + '_';
         end;
      Result := Result + UpperCase(parks[i]);
      end;
end;

function TContestPOTA.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [csvParks];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- NY4I, 2026-12-15: every contest
   states it; the base has no answer. Blank: a park activation log, in
   whatever mode the operator works. *)
function TContestPOTA.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   logger := TLogLogger.GetLogger('uContestPOTA');
   RegisterContest(POTA, TContestPOTA);

end.
