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

(* TEXAS QSO PARTY.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: 'texas_cty';  WA7BNM: 133;  QRZRUID: 0;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: DomesticFile;  P: 4;  AE: RSTDomesticOrDXQTHExchange;
   XM: NoDXMults;  QP: TwoPhoneThreeCW;  ADIFName: 'TX-QSO-PARTY';
   CABName: '';  CountyLineAllowed: True;
   FriendlyName: 'Texas QSO Party'

  ITS CABName IS BLANK IN THE ROW AND BLANK IS NOT THE ANSWER. PostUnit's rule,
  reproduced by TContestBase.GetCabrilloName, is that an empty CABName means
  ContestTypeSA[ct] -- so the CONTEST: line of a submitted log read
  TEXAS QSO PARTY, and returning '' here would put a blank header line in an
  entrant's Cabrillo. ADIFName is the opposite and is stated as it stands.
  Since 2026-10-19 the CONTEST: line is WA7BNM's TXQP (see GetCabrilloName).

  NO COUNTY-LINE MAXIMUM IS ESTABLISHED FOR THIS PARTY, so it inherits
  TContestStateQSOPartyBase's CountyLineCountiesUnlimited. The sponsor writes
  "a county line or junction between 2 or more Texas counties, a separate QSO
  and exchange must be logged for each county", which names no limit.

  ---------------------------------------------------------------------------
  THE 2026 RULES, CHECKED AGAINST THE SPONSOR (2026-11-20; the text is
  docs/ContestRules/QSOParties/Texas/TX-QSO-PARTY-Rules.txt):

  POINTS -- "Count two (2) points per phone QSO ... three (3) points per CW
    and other digital mode QSOs": CW 3, digital 3, phone 2. FM is a voice
    mode and scores with phone. (The legacy arm scored digital the phone
    value.)

  BANDS -- "Operation on all Amateur bands is permitted, except on 60 meters,
    30 meters, 17 meters and 12 meters." UsesBand; cfVHFBandsEnabled.

  MODES -- "Digital modes must be capable of sending and receiving the full
    contest exchange": NY4I's standing reading of that wording (issues 88 and
    122, 2026-11-19) is every digital submode but FT8, FT4 and FT2.

  THE RECEIVED COLUMN of a DX station, for a Texas entrant, is what was
    logged, else its prefix (the party base's DX rule, 2026-11-27).

  NOT BUILT, listed on #88: the 500-point bonus for each Texas mobile worked
    in five counties (the sponsor's wording of the mobile line is garbled and
    which stations are mobiles is not in the log), and the Texas mobile's
    1000 points per county with five QSOs (the entrant's category and county
    do not reach scoring, #133).
 *)
unit uContestTexasQP;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase, uContestStateQSOPartyBase,
   (* TCallHistoryFields, chf... -- CallHistoryFields. *)
   uCallHistory;

type
   TContestTexasQP = class(TContestStateQSOPartyBase)
   public
      (* LOG COLUMNS AND CATEGORY-MODE -- see TContestBase. *)
      function LogColumns: TLogColumnSet; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
      function DefaultCategoryMode: tCategoryMode; override;
   protected
      (* PROTECTED, MATCHING THE BASE -- a class body with no visibility
         section defaults to public, which would make both X.HostState and
         X.GetHostState callable. Callers use the property; descendants
         override the getter. *)
      function GetDisplayName: string; override;
      function GetSchedule: string; override;

      (* THE STATE WHOSE COUNTIES THIS CONTEST'S EXCHANGE NAMES.

         Stated, not derived. The inherited getter would reach ContestsArray's
         P index and arrive at the same 'TX' -- but the base makes it abstract
         for state parties precisely so that answer is never an accident. *)
      function GetHostState: string; override;

      (* THE WHOLE ContestsArray ROW, STATED HERE.

         NY4I, 2026-09-29: "all the info in [the row] should go into the contest
         class." Every getter below returns what the array holds today, so this
         changes no behaviour -- it moves the ANSWER, so that reading this one
         file tells you what the contest is without cross-referencing a 185-row
         table by enum position.

         THE ROW IS NOT DELETED AND MUST NOT BE. It still answers for every
         contest that has no class, and for every accessor a class does not
         override. *)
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
      procedure WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters); override;
      function GetADIFSentExchange(const aMy: TMyStationExchange;
                                   const aQso: ContestExchange): string; override;
      (* WHAT WE SEND, IN ORDER -- see TSentExchange. *)
      procedure DescribeSentExchange(aSent: TSentExchange); override;
      function GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                       const aQso: ContestExchange;
                                       const aCtx: TCabrilloQSOContext): string; override;
      function GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                           const aQso: ContestExchange;
                                           const aCtx: TCabrilloQSOContext): string; override;

      (* STATED AT M10 S5, transcribed from the rows the base read until
         then (ContestsArray, QSOParties, ContestsBooleanArray). The
         flags: see TContestBase.GetFlags. *)
      (* THE DX STATION RULE -- see TDXExchangeRule. *)
      function GetDXExchangeRule: TDXExchangeRule; override;
      function GetInStateDomesticFileName: string; override;
      function GetFlags: TContestFlags; override;
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
   public
      (* Every band but 60, 30, 17 and 12 m, and every digital submode but
         FT8, FT4 and FT2 -- the header. *)
      function UsesBand(aBand: BandType): boolean; override;
      function UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean; override;

      (* SET-UP -- see TContestBase.DescribeSession. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
   private
      (* DOES THIS ENTRANT COUNT A DX MULTIPLIER? -- the station test
         DescribeSession stated the DX kind under (deleted at M11 S4 part 2);
         HasDXMultiplier, the key and the country list ask it, so the answers
         cannot disagree (M11 S4). *)
      function CountsDXMultiplier: boolean;
   public
      (* DOES IT HAVE A DX MULTIPLIER AT THIS STATION? -- see
         TContestBase.HasDXMultiplier (M11 S4 part 2). *)
      function HasDXMultiplier: boolean; override;
      (* THE DX MULTIPLIER -- see TContestBase.DXMultiplierKey (M11 S4). *)
      function DXMultiplierKey(const aQso: ContestExchange;
                               out aKey: DXMultiplierString): boolean; override;
      (* THE CTY COUNTRY LIST -- see TContestBase.CountryMode (M11 S4). *)
      function CountryMode: CountryModeType; override;
      (* SEVERAL QTHs FROM ONE ENTRY -- see TContestBase.LogsSeveralQTHsFromOneEntry (M11 S7). *)
      function LogsSeveralQTHsFromOneEntry: boolean; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesDomesticQTH: boolean; override;
   public
      (* TEXAS IS NOT A STATE MULTIPLIER FOR A TEXAS ENTRANT --
         #88 round 3 (2026-10-26). See the implementation. *)
      function CountsAsMultiplier(const aQso: ContestExchange;
                                  aKind: RemainingMultiplierType): boolean; override;
   public
      (* WHAT THE CALL HISTORY FILE PREFILLS --
         THE COUNTY OR STATE -- the site file QSOP_TX carries Call, Exch1, UserText
         (read 2026-11-20): the county code the station sent (or its state, or
         a DX prefix), which the log remembers as the QTH alone. Its county
         codes were checked against this party's own county file: 101 of 104 non-state values are in texas_cty, the rest DX prefixes.
         See TContestBase.CallHistoryFields. *)
      function CallHistoryFields: TCallHistoryFields; override;

      (* THE SITE'S FILE STEM, typed here: it is not the Cabrillo name
         for every contest. See TContestBase.CallHistorySiteName. *)
      function CallHistorySiteName: string; override;
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   (* DXCCKeyExceptUSACanadaHawaiiAlaska, DXCCCountryMode -- issue #136. *)
   uDXMultiplierKey,
   uContestRegistry;

function TContestTexasQP.GetDisplayName: string;
begin
   Result := 'Texas QSO Party';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row TEXAS QSO PARTY: status verified; rules https://txqp.net/?page_id=23;
   rules year 2026. *)
function TContestTexasQP.GetSchedule: string;
begin
   Result := '3rd full weekend of September at 14:00 UTC for 12h; ' +
             '3rd full weekend of September +1d at 14:00 UTC for 6h';
end;

function TContestTexasQP.GetHostState: string;
begin
   Result := 'TX';
end;

function TContestTexasQP.GetCabrilloName: string;
begin
   (* WA7BNM's Cabrillo name (WA7BNM 133), NY4I 2026-10-19: "do the
      cabrillo renames". TR4W wrote 'TEXAS QSO PARTY', which the sponsor's
      log robot accepted neither as the name nor as an alias
      (docs/UDC_CROSSWALK_FINDINGS.md). Only the Cabrillo CONTEST: line
      (and the UDP <contestname>) moves: the id, the ADIF id and the
      display names are their own literals. TR4W reads no Cabrillo
      CONTEST: value back, so the old name needs no read alias. *)
   Result := 'TXQP';
end;

function TContestTexasQP.GetADIFContestId: string;
begin
   Result := 'TX-QSO-PARTY';
end;

function TContestTexasQP.GetWA7BNMId: integer;
begin
   Result := 133;
end;

function TContestTexasQP.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestTexasQP.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestTexasQP.GetDomesticFileName: string;
begin
   Result := 'texas_cty';
end;

function TContestTexasQP.GetFriendlyName: string;
begin
   Result := 'Texas QSO Party';
end;

function TContestTexasQP.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestTexasQP.GetExchangeKind: ExchangeType;
begin
   Result := RSTDomesticOrDXQTHExchange;
end;

(* A TEXAS ENTRANT RECEIVES THE RST AND A COUNTY, STATE OR COUNTRY
   (RSTDomesticOrDXQTH); ANYONE ELSE THE RST, A NUMBER AND A COUNTY
   (RSTDomesticQTH) -- the two shapes
   DescribeSession chooses between, by the station test CountsDXMultiplier
   asks. M11 S9a. *)
function TContestTexasQP.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   if CountsDXMultiplier then
      begin
      Result := ExchangeFieldsRSTQTH;
      end
   else
      begin
      Result := ExchangeFieldsRSTQSONumberQTH;
      end;
end;

function TContestTexasQP.ParseReceivedExchangeFormat(const aText: string;
                                                     aParsers: TExchangeParsers;
                                                     var aExch: ContestExchange): boolean;
begin
   if CountsDXMultiplier then
      begin
      Result := aParsers.ParseRSTDomesticOrDXQTH(aText, aExch);
      end
   else
      begin
      Result := aParsers.ParseRSTDomesticQTH(aText, aExch);
      end;
end;

procedure TContestTexasQP.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   (* "Texas stations use RS/T and Texas County", the others their state; a DX
      entrant its prefix (issue 481). In state there was no default at all, so
      the log kept the received exchange as the sent one (issue 557). *)
   if EntrantSendsPrefix(Station.MyState, Station.MyCountry) then
      begin
      aMessages.WriteRSTLocation(MessageLocation(Station));
      end
   else
      begin
      aMessages.WriteRSTStateOrQSONumber;
      end;
end;

function TContestTexasQP.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestTexasQP.GetADIFSentExchange(const aMy: TMyStationExchange;
                                             const aQso: ContestExchange): string;
begin
   (* WHAT THE CABRILLO SENT COLUMN SAYS (below): an entrant who counts DX
      sends its state, the others their state, or their prefix with none. *)
   if CountsDXMultiplier then
      begin
      Result := ADIFSentRSTState(aMy, aQso);
      end
   else
      begin
      (* A DX entrant has no state and sends its prefix. *)
      Result := ADIFSentRSTState(SentLocation(aMy), aQso);
      end;
end;

procedure TContestTexasQP.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   if CountsDXMultiplier then
      begin
      aSent.State;
      end
   else
      begin
      aSent.Location(SentLocation(aSent.My).MyState);
      end;
end;

function TContestTexasQP.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                 const aQso: ContestExchange;
                                                 const aCtx: TCabrilloQSOContext): string;
begin
   if CountsDXMultiplier then
      begin
      Result := CabrilloSentRSTState(aMy, aQso, aCtx);
      end
   else
      begin
      Result := CabrilloSentRSTState(SentLocation(aMy), aQso, aCtx);
      end;
end;

function TContestTexasQP.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                     const aQso: ContestExchange;
                                                     const aCtx: TCabrilloQSOContext): string;
begin
   if CountsDXMultiplier then
      begin
      Result := CabrilloReceivedLoggedLocation(aMy, aQso, aCtx);
      end
   else
      begin
      Result := CabrilloReceivedRSTQTHDX(aMy, aQso, aCtx);
      end;
end;

(* The sponsor: "DX stations should send the primary prefix assigned to their country." *)
function TContestTexasQP.GetDXExchangeRule: TDXExchangeRule;
begin
   Result := dxrPrefix;
end;

function TContestTexasQP.GetInStateDomesticFileName: string;
begin
   Result := 'texas';
end;

function TContestTexasQP.GetFlags: TContestFlags;
begin
   (* The VHF bands are credited -- the header. *)
   Result := [cfQSOByBand, cfQSOByMode, cfVHFBandsEnabled];
end;

(* "Count two (2) points per phone QSO ... three (3) points per CW and other
   digital mode QSOs." A case, not FixedModePoints: FM is phone here, and
   that helper files FM with "everything else". A QSO off the bands or modes
   never reaches here. *)
procedure TContestTexasQP.CalculateQSOPoints(var aQso: ContestExchange);
begin
   case aQso.Mode of
      Phone, FM:
         begin
         aQso.QSOPoints := 2;
         end;
      else
         begin
         aQso.QSOPoints := 3;
         end;
      end;
end;

function TContestTexasQP.UsesBand(aBand: BandType): boolean;
begin
   Result := aBand in [Band160, Band80, Band40, Band20, Band15, Band10,
                       Band6, Band2, Band222, Band432, Band902, Band1296,
                       Band2304, Band3456, Band5760, Band10G, Band24G,
                       BandLight];
end;

function TContestTexasQP.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   case aMode of
      CW, Phone, FM:
         begin
         Result := True;
         end;
      Digital:
         begin
         Result := DigitalSubmodeAllowed(aExtMode, EVERY_SUBMODE - FT_SUBMODES);
         end;
      else
         begin
         Result := False;
         end;
      end;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7a, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestTexasQP.DescribeSession(const aStation: TStationContext;
                                          aSession: TSessionDefaults);
begin
   (* BOTH SIDES OF THE STATE LINE, STATED (inventory D8). In state, the
      DX multiplier is HasDXMultiplier's (M11 S4 part 2); outside, the
      exchange is the domestic QTH. *)
   if not aStation.InHostState then
      begin
      aSession.Exchange := RSTDomesticQTHExchange;
      end;
end;

(* THE STATION TEST -- DescribeSession's, asked of Station. See the declaration. *)
function TContestTexasQP.CountsDXMultiplier: boolean;
begin
   Result := Station.InHostState;
end;

(* DOES IT HAVE A DX MULTIPLIER AT THIS STATION? -- M11 S4 part 2,
   2026-10-14. Yes for an entrant inside Texas; none outside. This is the
   station test the session's DX kind was chosen by (the trait, then
   DescribeSession) until that kind was deleted; DXMultiplierKey and the
   country list ask the same predicate, so the answers cannot disagree. *)
function TContestTexasQP.HasDXMultiplier: boolean;
begin
   Result := CountsDXMultiplier;
end;

(* THE DX MULTIPLIER KEY -- M11 S4, 2026-10-14, moved from LOGDUPE.GetDXQTH.
   Every country but the USA, Canada, Hawaii and Alaska, for an entrant inside Texas (ARRLDXCCWithNoUSACanadaKH6OrKL7, which
   DescribeSession stated in state); none for anyone else. *)
function TContestTexasQP.DXMultiplierKey(const aQso: ContestExchange;
                                         out aKey: DXMultiplierString): boolean;
begin
   Result := DXCCKeyExceptUSACanadaHawaiiAlaska(CountsDXMultiplier, aQso, aKey);
end;

(* THE CTY COUNTRY LIST -- M11 S4, 2026-10-14, moved from uSettingsEffects.
   DXCC only where the entrant counts the DX multiplier; the CQ list
   for anyone else, who counts none. *)
function TContestTexasQP.CountryMode: CountryModeType;
begin
   Result := DXCCCountryMode(CountsDXMultiplier);
end;

(* OUT OF THE HOST STATE ONE ENTRY MAY CARRY SEVERAL QTHs (RSTDomesticQTH);
   in it, not (RSTDomesticOrDXQTH) -- M11 S7, 2026-10-14. It was the
   session's shape, and this is the station test DescribeSession chooses the
   shape by; see TContestBase.LogsSeveralQTHsFromOneEntry. *)
function TContestTexasQP.LogsSeveralQTHsFromOneEntry: boolean;
begin
   Result := not CountsDXMultiplier;
end;

(* TEXAS IS NOT A STATE MULTIPLIER FOR A TEXAS ENTRANT -- #88
   round 3 (2026-10-26), the sponsor's 2026 rules:
   "Your multipliers are the number of states worked (not including Texas)".
   texas.dom includes the shared S50.DOM, which holds Tx; an
   in-state entrant's QSO whose domestic multiplier is the host state
   itself earns no multiplier and keeps its points. Outside Texas the
   multipliers are the counties, and none is spelled as the state. The
   shared file is never edited for this: other contests read it. *)
function TContestTexasQP.CountsAsMultiplier(const aQso: ContestExchange;
                                            aKind: RemainingMultiplierType): boolean;
begin
   Result := not (Station.InHostState and
                  DomesticMultiplierIsHostState(string(aQso.DomMultQTH), HostState));
end;

function TContestTexasQP.CallHistoryFields: TCallHistoryFields;
begin
   Result := CallHistoryFieldList([chfExch1]);
end;

function TContestTexasQP.CallHistorySiteName: string;
begin
   Result := 'QSOP_TX';
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns:
   the received QTH; inside Texas the DX multiplier, outside it
   the received serial (CountsDXMultiplier, the predicate the field list
   and HasDXMultiplier answer from). *)
function TContestTexasQP.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColQTH];
   if CountsDXMultiplier then
      begin
      Include(Result, logColDXMult);
      end
   else
      begin
      Include(Result, logColNumberReceive);
      end;
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestTexasQP.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode.
   Blank: the contest runs more than one mode and no rule on file
   makes it a one-mode contest, so the entrant picks (NY4I,
   2026-12-15: "if not a dedicated mode, then blank is ok"). *)
function TContestTexasQP.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(TEXASQSOPARTY, TContestTexasQP);

end.
