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

(* FLORIDA QSO PARTY.

  THE 2026 RULES, CHECKED AGAINST THE SPONSOR (#88, 2026-10-26). The texts are
  docs/ContestRules/QSOParties/Florida/ (the rules page, the state and
  province list, the county list and the Cabrillo specification).

  POINTS -- "Each complete non-duplicate Phone contact is worth 1 point per
    band. Each complete non-duplicate CW contact is worth 2 points per band."

  MODES -- "No digital QSOs are allowed in the FQP", and NY4I, 2026-11-20:
    "FM is not valid in FQP--just SSB and CW." UsesMode credits CW and phone;
    a digital or FM QSO is an automatic X-QSO. Until #88 the legacy
    OnePhoneTwoCW arm scored digital the phone value, 1, and until
    2026-11-20 FM scored as phone.

  BANDS -- "No 160 or 80 meters, WARC or VHF bands." 40, 20, 15 and 10 m.

  POWER -- "Calculate the Power Multiplier after you have calculated your QSO
    Points times Multiplier": QRP (5 W or less) x3, LOW (under 100 W) x2,
    HIGH x1, and "If no power is indicated ... it will default to High
    Power." CombineWithMultipliers, from Station.MyPower (the entrant's
    CATEGORY-POWER); FloridaPowerMultiplier is the mapping.

  MULTIPLIERS -- "A multiplier is counted once per mode, regardless of the
    number of bands" (cfMultByMode). For a Florida entrant: "50 States
    (including Florida); District of Columbia (DC); 13 Canadian Provinces ...;
    DXCC Countries (outside the US and Canada); Maritime Mobile (ITU Regions
    R1, R2, R3). There is no in-state County multiplier." florida.dom holds the
    states, DC and the provinces, each county mapped to Fl; the DXCC country is
    the DX multiplier (DXMultiplierKey), which leaves out KH6 and KL7 because
    "US (including KH6/KL7) operators send State" -- they count once, as the
    states HI and AK. For an entrant outside Florida: the 67 counties
    (florida_cty.dom).

  EXCHANGE SENT -- "Florida operators send county ... US (including KH6/KL7)
    operators send State. Canadian operators send province ... DX (including
    KP4, etc.) operators send DXCC prefix." A station that states a location
    (MY STATE) sends it; a DX entrant, which has none, sends its own country
    through the party base's SentLocation -- the CQ exchange, the Cabrillo
    sent column and the ADIF STX_STRING (audit 2026-11-20; until then a DX
    entrant's sent column was empty).

  SCHEDULE -- "Starts the last Saturday of April", the LAST, not the 4th
    (audit 2026-11-20).

  DX LOGGED (NY4I, 2026-11-27) -- a DX station sends its prefix, so "DX" is
    not an exchange it can send. In live entry, a DX call's location must be
    a country prefix, stored without the CTY file's '/x' tail ('E5'; DX or
    nothing typed stores the call's, issue 481), OR any location the session's table knows (a
    KP4 call in Georgia); the exchange is filled with the prefix when nothing
    else filled it. A report with no location is still taken. NOT CHECKED: a
    maritime mobile (its ITU region is taken as typed), an unknown country.
    Imports and edits are not refused (neither runs this parse) -- an N1MM or older log carrying 'DX' still loads, and
    exports the call's prefix.

  MARITIME MOBILE R1/R2/R3 -- NOT BUILT (2026-11-20). "Maritime mobile
    operators send ITU Region (1, 2 or 3)" and "Maritime Mobile (ITU Regions
    R1, R2, R3)" is a multiplier. MEASURED: the DX multiplier sheet is keyed
    by the CTY country index of the worked call (LOGDUPE.SetMultFlags asks
    mo.IsDXMult(QTH.Country ...)), never by DXMultiplierKey's text, so a /MM
    station cannot carry a region there; the string-keyed sheet is the PREFIX
    one, and making Florida a prefix contest changes pins frozen for every
    legacy contest (uTestPrefixMultiplierKey). It needs a ruling on which
    seam. Until then a /MM station is an ordinary QSO that earns points.

  SPECIAL 1x1 (2026-11-20) -- "The final score is based on total QSOs. No
    multipliers": the QSO points alone, no geographic and no power
    multiplier. Recognised by the CALL (one letter, a digit, one letter); the
    sponsor names no CATEGORY-STATION for it. Questions on the report.

  MOBILES AND EXPEDITIONS (2026-11-20) -- "Florida Mobiles and Expeditions
    that move to a new county are considered to be a new station and may be
    contacted again" (the worked side) is the party base's rover machinery:
    the dupe key carries the received county and the county the rover sent
    from (DupeKeyIncludesReceivedQTH / DupeKeyIncludesSentQTH), the sent
    column follows each QSO's own county, a county line takes two
    (GetCountyLineCountiesMax). The entrant's OWN score is cumulative: one
    log, every QSO of every county scored (a new county is a new QSO), and a
    multiplier earned once -- the sheet never resets for a county. The
    sentence "multipliers counted once overall" could also mean once across
    MODES (against "once per mode" for everyone else); that reading is NOT
    built: it is a question for NY4I (the entrant's CATEGORY-STATION itself
    reaches scoring since issue 133). The 2-county minimum for a Mobile is a category fact,
    not scored. One Cabrillo for the whole log: the FQP specification has no
    per-county file (SplitsCabrilloByActivation stays False).

  NOT BUILT -- "A penalty of one additional QSO is assessed for an
    incorrectly logged callsign or QTH, or if you are not in the other
    station's log": a log checker's rule, it needs the other station's log.

  CABRILLO -- CONTEST: FCG-FQP, the sponsor's Cabrillo specification
    (docs/ContestRules/QSOParties/Florida/Cabrillo-Specification-V3-FQP-1.md):
    CATEGORY-OVERLAY DRIVER, NO-DRIVER and SWL added to the standard list;
    CATEGORY-STATION offered as the sponsor's whole set, FIXED, MOBILE,
    EXPEDITION and SCHOOL (2026-11-20). Both are contest-scoped settings
    (Settings.Contest.CategoryOverlay / CategoryStation), recorded in the
    log and seeded by the station default.

  SPECIAL BONUS CALLS (NY4I, 2026-11-20): the FQP announces its 1x1
    "Spelling Bee" calls each year and they carry NO extra points for the
    stations that work them, so there is nothing to score and no list is
    kept; a release names them only if a rule ever pays for them. The 1x1
    ENTRANT's own score rule (QSO points alone) is CombineWithMultipliers'. *)
unit uContestFloridaQP;

{$I tr4w.inc}

interface

uses
   (* cpLOW / cpQRP -- the entrant's CATEGORY-POWER, as TStationContext
      carries it. First, so VC's names win wherever the two overlap. *)
   uSettingsModel,
   VC, uContestBase, uContestStateQSOPartyBase,
   (* TCallHistoryFields, chf... -- CallHistoryFields. *)
   uCallHistory;

type
   TContestFloridaQP = class(TContestStateQSOPartyBase)
   public
      (* The log grid's columns and the New Contest dialog's
         CATEGORY-MODE -- stated by the contest (NY4I, 2026-12-15). *)
      function LogColumns: TLogColumnSet; override;
      (* SELF-SPOTTING, for some entries only -- see
         TContestBase.AllowsSelfSpottingIn. *)
      function AllowsSelfSpotting: boolean; override;
      function AllowsSelfSpottingIn(aAssisted: tCategoryAssisted;
                                    aOperator: tCategoryOperator;
                                    const aStationCategory: string): boolean; override;
      function SelfSpotCategoryRefusal: string; override;
      function SelfSpotMinimumMinutes: integer; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
      function DefaultCategoryMode: tCategoryMode; override;
   protected

      (* THE STATE WHOSE COUNTIES THIS CONTEST'S EXCHANGE NAMES.

         Stated, not derived. The inherited getter would reach ContestsArray's
         P index and arrive at the same 'FL' -- but the base makes it abstract
         for state parties precisely so that answer is never an accident, and
         three separate places in this tree used to hand-type it. *)
      function GetHostState: string; override;

      (* TWO, FROM THE PUBLISHED RULES: "Florida stations on a county line
         (maximum of two counties) may be claimed as a separate QSO and
         multiplier from each county."

         THIS IS NEW BEHAVIOUR AND WAS CHOSEN, NOT MOVED. TR4W has never
         enforced any limit -- LOGSTUFF.ApplyFirstQTHAndQueueRest queues every
         valid county the operator typed -- and NY4I, 2026-09-28: "It has not
         enforced a limit. It relied upon participants not being given more
         than the ones allowed. But knowing and setting a limit makes our edit
         checking of the exchange more robust."

         So Florida is the first contest whose exchange is actually bounded,
         and it is bounded because its number is KNOWN. Michigan's is not, and
         is deliberately left unlimited rather than inferred from this one. *)
      function GetCountyLineCountiesMax: integer; override;
      (* THE GETTERS BEHIND TContestBase's PROPERTIES.

         PROTECTED, MATCHING THE BASE. Left public -- which is what the first
         conversion did, because a class body with no section defaults to
         public -- BOTH X.CabrilloName and X.GetCabrilloName are callable on
         this object. Two ways to ask the same question is exactly the
         ambiguity a property removes, so the getter is not part of the
         surface: callers use the property, descendants override the getter. *)
      function GetDisplayName: string; override;
      function GetSchedule: string; override;
      function GetCabrilloName: string; override;
      function GetADIFContestId: string; override;
      function GetFriendlyName: string; override;
      (* THE FQP CABRILLO SPECIFICATION'S CATEGORY-OVERLAY values that the
         standard list lacks: DRIVER, NO-DRIVER, SWL. *)
      function GetCabrilloOverlayCategories: TArray<string>; override;
      (* THE FQP CABRILLO SPECIFICATION'S CATEGORY-STATION values, the whole
         set: FIXED, MOBILE, EXPEDITION, SCHOOL. *)
      function GetCabrilloStationCategories: TArray<string>; override;

      (* STATED AT M10 S5, transcribed from the rows the base read until
         then (ContestsArray, QSOParties, ContestsBooleanArray). The
         flags: see TContestBase.GetFlags. *)
      function GetWA7BNMId: integer; override;
      function GetDomesticFileName: string; override;
      function GetExchangeKind: ExchangeType; override;
      function GetReceivedExchangeFields: ExchangeInformationRecord; override;
      function ParseReceivedExchangeFormat(const aText: string;
                                           aParsers: TExchangeParsers;
                                           var aExch: ContestExchange): boolean; override;
      (* "DX (including KP4, etc.) operators send DXCC prefix" -- the call gives
         it, so nothing or DX typed stores it (NY4I, 2026-12-23, issue 481). *)
      function GetDXExchangeRule: TDXExchangeRule; override;
      function GetInStateDomesticFileName: string; override;
      function GetFlags: TContestFlags; override;
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;

      (* Points times the multipliers, then times the power multiplier -- the
         header. *)
      function CombineWithMultipliers(const aTotals: TScoreTotals): longint; override;
   public
      constructor Create(aContest: TContestHandle); override;

      (* 40, 20, 15 and 10 m -- the header. *)
      function UsesBand(aBand: BandType): boolean; override;

      (* CW and phone (SSB); no FM, no digital -- the header. *)
      function UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean; override;

      function GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                       const aQso: ContestExchange;
                                       const aCtx: TCabrilloQSOContext): string; override;
      function GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                           const aQso: ContestExchange;
                                           const aCtx: TCabrilloQSOContext): string; override;
      (* WHAT WE SEND, IN ORDER -- see TSentExchange. *)
      procedure DescribeSentExchange(aSent: TSentExchange); override;
      (* ' 5NN ' and the county, state, province or DXCC prefix this station
         sends -- the header's EXCHANGE paragraph. *)
      function CQExchangeDefault(const aStation: TStationContext): string; override;
   public
      (* DOES IT HAVE A DX MULTIPLIER AT THIS STATION? -- see
         TContestBase.HasDXMultiplier (M11 S4 part 2). *)
      function HasDXMultiplier: boolean; override;
      (* THE DX MULTIPLIER -- see TContestBase.DXMultiplierKey (M11 S4). *)
      function DXMultiplierKey(const aQso: ContestExchange;
                               out aKey: DXMultiplierString): boolean; override;
      (* THE CTY COUNTRY LIST -- see TContestBase.CountryMode (M11 S4). *)
      function CountryMode: CountryModeType; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesDomesticQTH: boolean; override;
   public
      (* WHAT THE CALL HISTORY FILE PREFILLS --
         THE COUNTY OR STATE -- the site file QSOP_FL carries Call, Exch1, UserText
         (read 2026-11-20): the county code the station sent (or its state, or
         a DX prefix), which the log remembers as the QTH alone. Its county
         codes were checked against this party's own county file: 58 of 61 non-state values are in florida_cty, the rest DX prefixes.
         See TContestBase.CallHistoryFields. *)
      function CallHistoryFields: TCallHistoryFields; override;

      (* THE SITE'S FILE STEM, typed here: it is not the Cabrillo name
         for every contest. See TContestBase.CallHistorySiteName. *)
      function CallHistorySiteName: string; override;
   end;

(* THE POWER MULTIPLIER FOR A CATEGORY-POWER -- QRP x3, LOW x2, anything else
   (HIGH, or none stated) x1. Public so the tests assert the mapping itself,
   not only a product. *)
function FloridaPowerMultiplier(aPower: tCategoryPower): longint;

(* A SPECIAL 1x1 CALL -- one prefix letter (K, N, W), a digit, one suffix
   letter: W4F, K4Q. See CombineWithMultipliers for why the call shape is the
   test. Public so the tests assert the shape itself. *)
function FloridaIsOneByOneCall(const aCall: string): boolean;

implementation

uses
   uCabrilloExchange,
   uExchangeFields,
   SysUtils,
   (* DXCCKeyExceptUSACanadaHawaiiAlaska, DXCCCountryMode -- issue #136. *)
   uDXMultiplierKey,
   uAppStrings,      (* SSelfSpotOneByOneOnly *)
   uContestRegistry;

function FloridaPowerMultiplier(aPower: tCategoryPower): longint;
begin
   case aPower of
      cpLOW:
         begin
         Result := 2;
         end;
      cpQRP:
         begin
         Result := 3;
         end;
      else
         begin
         (* "If no power is indicated ... it will default to High Power." *)
         Result := 1;
         end;
      end;
end;

constructor TContestFloridaQP.Create(aContest: TContestHandle);
begin
   inherited Create(aContest);
end;

(* CW 2, PHONE 1 -- the header. A digital or FM QSO never reaches here
   (UsesMode), nor an off-band one (UsesBand), nor a station an out-of-state
   entrant may not credit (CreditsWorkedStation). Both and NoMode are not
   modes a contact is made in. *)
procedure TContestFloridaQP.CalculateQSOPoints(var aQso: ContestExchange);
begin
   case aQso.Mode of
      CW:
         begin
         aQso.QSOPoints := 2;
         end;
      Phone:
         begin
         aQso.QSOPoints := 1;
         end;
      else
         begin
         aQso.QSOPoints := 0;
         end;
      end;
end;

function FloridaIsOneByOneCall(const aCall: string): boolean;
begin
   Result := (Length(aCall) = 3) and
             (aCall[1] in ['K', 'N', 'W']) and
             (aCall[2] in ['0'..'9']) and
             (aCall[3] in ['A'..'Z']);
end;

(* SPECIAL 1x1 STATIONS -- "Special 1x1 callsign Florida QSO Party Spelling Bee
   stations - The final score is based on total QSOs. No multipliers." and
   "Special 1x1 stations have no multiplier to encourage them to run." Their
   score is the QSO points alone.

   TWO CHOICES, BOTH FOR NY4I (see the report): (1) the sponsor names no
   Cabrillo CATEGORY-STATION value for a 1x1 (the FQP specification lists
   FIXED, MOBILE, EXPEDITION and SCHOOL), so the station is recognised by its
   CALL, which is what "1x1 callsign" says; (2) "no multipliers" is read to
   include the power multiplier, "based on total QSOs".

   OTHERWISE points x multipliers, then the power multiplier. *)
function TContestFloridaQP.CombineWithMultipliers(const aTotals: TScoreTotals): longint;
begin
   if FloridaIsOneByOneCall(UpperCase(Station.MyCall)) then
      begin
      Result := ContestPoints(aTotals);
      Exit;
      end;
   Result := inherited CombineWithMultipliers(aTotals) *
             FloridaPowerMultiplier(Station.MyPower);
end;

(* THE FQP CABRILLO SPECIFICATION (V3, docs/ContestRules/QSOParties/Florida):
   "CATEGORY-OVERLAY: DRIVER ... NO-DRIVER ... NOVICE-TECH ROOKIE YOUTH YL
   SWL". The standard list already holds ROOKIE, YOUTH, NOVICE-TECH and YL;
   these three are the ones it lacks. *)
function TContestFloridaQP.GetCabrilloOverlayCategories: TArray<string>;
begin
   Result := nil;
   SetLength(Result, 3);
   Result[0] := 'DRIVER';
   Result[1] := 'NO-DRIVER';
   Result[2] := 'SWL';
end;

(* THE FQP CABRILLO SPECIFICATION: "CATEGORY-STATION: FIXED MOBILE
   EXPEDITION SCHOOL" -- the sponsor's whole set (NY4I, 2026-11-20: "Check
   the file in the rules for the STATION and OVERLAY values"). The Cabrillo
   summary offers exactly these, then the blank. *)
function TContestFloridaQP.GetCabrilloStationCategories: TArray<string>;
begin
   Result := nil;
   SetLength(Result, 4);
   Result[0] := 'FIXED';
   Result[1] := 'MOBILE';
   Result[2] := 'EXPEDITION';
   Result[3] := 'SCHOOL';
end;

function TContestFloridaQP.UsesBand(aBand: BandType): boolean;
begin
   Result := aBand in [Band40, Band20, Band15, Band10];
end;

(* "No digital QSOs are allowed in the FQP"; NY4I, 2026-11-20: "FM is not
   valid in FQP--just SSB and CW." CW, and Phone in any submode but the FM
   ones (an imported FM QSO is Phone with an FM submode) -- eNoMode included,
   as the contract asks: uContestBase.ModeIsCWOrSSB. No submode of FM or
   Digital is credited. An identity fact: no station is asked. *)
function TContestFloridaQP.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   Result := ModeIsCWOrSSB(aMode, aExtMode);
end;

function TContestFloridaQP.GetDisplayName: string;
begin
   Result := 'Florida QSO Party';
end;

(* WHEN IT RUNS -- the sponsor's rules (checked 2026-11-20): "CONTEST PERIOD:
   Starts the last Saturday of April", "Saturday 16:00:00Z - Sunday
   01:59:59Z; Sunday 12:00:00Z - 21:59:59Z". The LAST Saturday, not the 4th:
   they differ when April has five (2028: the 22nd against the 29th). *)
function TContestFloridaQP.GetSchedule: string;
begin
   Result := 'last Saturday of April at 16:00 UTC for 10h; ' +
             'last Saturday of April +1d at 12:00 UTC for 10h';
end;

(* STATED, NOT INHERITED -- M9a (2026-10-02): every contest class states its
   identity, and this is the value the row gave it. *)
function TContestFloridaQP.GetCabrilloName: string;
begin
   Result := 'FCG-FQP';
end;

(* STATED, NOT INHERITED -- M9a (2026-10-02): every contest class states its
   identity, and this is the value the row gave it. *)
function TContestFloridaQP.GetADIFContestId: string;
begin
   Result := 'FL-QSO-PARTY';
end;

(* STATED, NOT INHERITED -- M9a (2026-10-02): every contest class states its
   identity, and this is the value the row gave it. *)
function TContestFloridaQP.GetFriendlyName: string;
begin
   Result := 'Florida QSO Party';
end;

function TContestFloridaQP.GetWA7BNMId: integer;
begin
   Result := 325;
end;

function TContestFloridaQP.GetDomesticFileName: string;
begin
   Result := 'florida_cty';
end;

function TContestFloridaQP.GetExchangeKind: ExchangeType;
begin
   Result := RSTDomesticOrDXQTHExchange;
end;

function TContestFloridaQP.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQTH;
end;

function TContestFloridaQP.ParseReceivedExchangeFormat(const aText: string;
                                                       aParsers: TExchangeParsers;
                                                       var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTDomesticOrDXQTH(aText, aExch);
end;

function TContestFloridaQP.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestFloridaQP.GetInStateDomesticFileName: string;
begin
   Result := 'florida';
end;

function TContestFloridaQP.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfQSOByMode, cfMultByMode];
end;

function TContestFloridaQP.GetHostState: string;
begin
   Result := 'FL';
end;

function TContestFloridaQP.GetCountyLineCountiesMax: integer;
begin
   Result := 2;
end;

(* THE EXCHANGE IS RST AND A COUNTY, OR RST AND A COUNTRY PREFIX.

   THE RECEIVED SIDE CARRIES THE ONE RULE THAT IS ACTUALLY FLORIDA'S, and it was
   sitting in a shared arm as two `if Contest = FLORIDAQSOPARTY` tests. A
   station outside Florida is identified by its DXCC PREFIX rather than by the
   DXQTH text every other contest on that arm uses, and the test is made twice
   because a non-Florida station reaches it two ways: with no QTH string at all,
   or with the literal 'DX'.

   THAT IS EXACTLY THE SHAPE THIS FACTORY EXISTS TO REMOVE -- a contest's rule
   written where the contest's name has to be asked for. It is expressed here as
   behaviour instead.

   THE LEGACY FLORIDA-NAMED TESTS WERE DELETED ON 2026-09-29: this class's
   override is the only route, so a branch testing for Florida BY NAME could
   only ever be reached by Florida. The SENT column is the plain RST-and-state
   helper (M11 S9c); the received one is Florida's own. *)
function TContestFloridaQP.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                   const aQso: ContestExchange;
                                                   const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTState(SentLocation(aMy), aQso, aCtx);
end;

(* The party base's: what was logged, else the DX station's prefix. *)
function TContestFloridaQP.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                       const aQso: ContestExchange;
                                                       const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedLoggedLocation(aMy, aQso, aCtx);
end;

function TContestFloridaQP.GetDXExchangeRule: TDXExchangeRule;
begin
   Result := dxrPrefix;
end;

procedure TContestFloridaQP.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.Location(SentLocation(aSent.My).MyState);
end;

(* "DX (including KP4, etc.) operators send DXCC prefix": a DX entrant has no
   MY STATE and sends its own prefix (the party base's MessageLocation: the
   brace word that keys it); a Florida station its county,
   anyone else its state or province, as stated. *)
function TContestFloridaQP.CQExchangeDefault(const aStation: TStationContext): string;
begin
   Result := ' 5NN ' + MessageLocation(aStation);
end;

(* A DX MULTIPLIER AT EVERY STATION -- M11 S4 part 2, 2026-10-14: the trait
   this class stated (`ARRLDXCCWithNoUSAOrCanada`) until the kind was
   deleted. *)
function TContestFloridaQP.HasDXMultiplier: boolean;
begin
   Result := True;
end;

(* THE DX MULTIPLIER KEY -- M11 S4, 2026-10-14, moved from LOGDUPE.GetDXQTH.
   "DXCC Countries (outside the US and Canada)", where "US (including
   KH6/KL7) operators send State": Hawaii and Alaska are the states HI and AK
   in florida.dom, so they are not also a DXCC multiplier (#88, 2026-10-26;
   until then this was every country but the USA and Canada, and only the
   session's domestic-country list kept KH6 and KL from counting twice). *)
function TContestFloridaQP.DXMultiplierKey(const aQso: ContestExchange;
                                           out aKey: DXMultiplierString): boolean;
begin
   Result := DXCCKeyExceptUSACanadaHawaiiAlaska(True, aQso, aKey);
end;

(* THE CTY COUNTRY LIST -- M11 S4, 2026-10-14, moved from uSettingsEffects.
   DXCC only, at every station. *)
function TContestFloridaQP.CountryMode: CountryModeType;
begin
   Result := DXCCCountryMode(True);
end;

function TContestFloridaQP.CallHistoryFields: TCallHistoryFields;
begin
   Result := CallHistoryFieldList([chfExch1]);
end;

function TContestFloridaQP.CallHistorySiteName: string;
begin
   Result := 'QSOP_FL';
end;

(* "No self-spotting or asking to be spotted (except by the special 1x1
   stations)." (FL-QSO-PARTY-Rules.txt) *)
function TContestFloridaQP.AllowsSelfSpotting: boolean;
begin
   Result := True;
end;

(* The CALL says it, as it does for the score -- see CombineWithMultipliers. *)
function TContestFloridaQP.AllowsSelfSpottingIn(aAssisted: tCategoryAssisted;
   aOperator: tCategoryOperator; const aStationCategory: string): boolean;
begin
   Result := FloridaIsOneByOneCall(UpperCase(Station.MyCall));
end;

function TContestFloridaQP.SelfSpotCategoryRefusal: string;
begin
   Result := SSelfSpotOneByOneOnly;
end;

(* TEN MINUTES IS NOT THE SPONSOR'S NUMBER: the rules state no interval. It is
   the community minimum NY4I gave for issue 188, as Sweepstakes states it
   (TContestARRLSSBase.SelfSpotMinimumMinutes). *)
function TContestFloridaQP.SelfSpotMinimumMinutes: integer;
begin
   Result := 10;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never derived). *)
function TContestFloridaQP.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColDXMult,
                                         logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestFloridaQP.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode; the contest states it.
   blank: CW and SSB (UsesMode); the operator picks. *)
function TContestFloridaQP.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(FLORIDAQSOPARTY, TContestFloridaQP);

end.
