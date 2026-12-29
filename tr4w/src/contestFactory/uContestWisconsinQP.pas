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

(* WISCONSIN QSO PARTY.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: 'wisconsin_cty';  WA7BNM: 330;  QRZRUID: 0;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: DomesticFile;  P: 7;  AE: RSTDomesticQTHExchange;
   XM: NoDXMults;  QP: OnePhoneTwoCW;  ADIFName: 'WI-QSO-PARTY';
   CABName: 'WIQP';  CountyLineAllowed: True;
   FriendlyName: 'Wisconsin QSO Party'

  ---------------------------------------------------------------------------
  THE 2026 RULES, CHECKED AGAINST THE SPONSOR (#88, 2026-10-26). The texts are
  docs/ContestRules/QSOParties/Wisconsin/ (the rules, the Cabrillo page and
  the multiplier list).

  POINTS -- "Phone contacts count 1 point; CW and Digital contacts count 2
    points." FM is phone. Until #88 the legacy OnePhoneTwoCW arm scored
    digital the phone value, 1.

  MODES -- "CW, Phone and Digital (RTTY, PSK, Olivia, Feld-Hell). FT8/FT4
    QSO's are not accepted." UsesMode refuses FT8 and FT4 -- only the two the
    sponsor names (Missouri's "or similar" also refuses JT65; each states its
    own list) -- so such a QSO is an automatic X-QSO.

  BANDS -- "All amateur bands and modes not prohibited for contesting may be
    used." Read as every band but the WARC bands (30, 17 and 12 m), where
    contesting is prohibited by band-plan convention (60 m has no BandType).
    The VHF bands are credited, so cfVHFBandsEnabled is stated.

  COUNTY LINES -- "Mobiles or portables may not sit on a county line", and a
    fixed station has one location: GetCountyLineCountiesMax is 0, as
    Michigan's. A rover is still not a county line.

  W9FK -- "Add 100 points for each time you work W9FK on each band and mode
    below 50Mhz", added after multiplying: a declared bonus station paid
    once on each band in each mode (bsOncePerBandAndMode), by a contact that
    is neither a dupe nor an X-QSO and is below 6 m (CountsTowardBonus).

  CABRILLO -- "CONTEST: WI-QSO-PARTY", and the QSO columns are the location
    alone: "RST columns are not needed"; "The received exchange for QSO's with
    stations outside the U.S. states and Canadian provinces should show 'DX'."
    The Cabrillo name is write-only; the stored id (WISCONSIN QSO PARTY) and
    the ADIF id (WI-QSO-PARTY) do not move.

  POWER MULTIPLIER, resolved #88 comment 6861756129: HIGH x1, LOW x1.5,
    QRP x2. NY4I directs the standard Free Pascal Round function. It applies
    to points times multipliers, before the separately added W9FK bonus.

  NOT BUILT, listed on #88:
    * THE MOBILE/PORTABLE 500-POINT COUNTY BONUS: the
      entrant's category reaches scoring (issue 133), but "outside the home
      county" needs the home county, which no setting holds.
  A WISCONSIN ENTRANT'S DX QSO (built 2026-11-20): "Non-Wisconsin stations
    send State or Province or Country" and "DX countries worked count for QSO
    points but not as multipliers". A Wisconsin entrant is given the
    domestic-or-DX parse (a typed "599 DL" is logged, scores its points and
    earns no multiplier -- wisconsin.dom has no DX entry); an entrant
    elsewhere works Wisconsin stations only. The received Cabrillo column is
    the domestic QTH, else DX (CabrilloReceivedDomesticQTHOrDX).
 *)
unit uContestWisconsinQP;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode; cpLOW, cpQRP --
      CombineWithMultipliers. FIRST, so VC's names win, as in uContestBase. *)
   uSettingsModel,
   VC, uContestBase, uContestStateQSOPartyBase,
   (* TCallHistoryFields, chf... -- CallHistoryFields. *)
   uCallHistory;

type
   TContestWisconsinQP = class(TContestStateQSOPartyBase)
   public
      (* LOG COLUMNS AND CATEGORY-MODE -- see TContestBase. *)
      function LogColumns: TLogColumnSet; override;
      (* SELF-SPOTTING -- see TContestBase.AllowsSelfSpotting. *)
      function AllowsSelfSpotting: boolean; override;
      function SelfSpotMinimumMinutes: integer; override;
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
         P index and arrive at the same 'WI' -- but the base makes it abstract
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
      (* WHAT WE SEND, IN ORDER -- see TSentExchange. *)
      procedure DescribeSentExchange(aSent: TSentExchange); override;
   public
      (* NO REPORT IS SENT ON THE AIR ("Wisconsin stations send County.
         Non-Wisconsin stations send State or Province or Country."), so
         neither ADIF exchange string carries one (2026-11-27). *)
      function FormatADIFReceivedExchange(const aQso: ContestExchange;
         aExchangeCarriesRST: boolean): string; override;
   protected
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

      (* No county line -- the header. *)
      function GetCountyLineCountiesMax: integer; override;

      (* W9FK, 100 once on each band in each mode below 50 MHz -- the header. *)
      function GetBonusStations: TBonusStationList; override;

      (* A W9FK contact pays only if it is neither a dupe nor an X-QSO and is
         below 50 MHz -- the header. *)
      function CountsTowardBonus(const aQso: ContestExchange): boolean; override;
   public
      (* SET-UP -- an entrant outside Wisconsin works Wisconsin stations only. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
      function CombineWithMultipliers(const aTotals: TScoreTotals): longint; override;
      (* Every band but WARC -- the header. *)
      function UsesBand(aBand: BandType): boolean; override;

      (* CW, phone (FM is phone) and digital but FT8 and FT4 -- the header. *)
      function UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean; override;

      (* LogCfg's default CQ exchange -- see TContestBase.CQExchangeDefault. *)
      function CQExchangeDefault(const aStation: TStationContext): string; override;
      (* SEVERAL QTHs FROM ONE ENTRY -- see TContestBase.LogsSeveralQTHsFromOneEntry (M11 S7). *)
      function LogsSeveralQTHsFromOneEntry: boolean; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesDomesticQTH: boolean; override;
   public
      (* WHAT THE CALL HISTORY FILE PREFILLS --
         THE COUNTY OR STATE -- the site file QSOP_WI carries Call, Exch1, UserText
         (read 2026-11-20): the QTH the station sent (a county code, a state
         or a DX prefix). This party remembers the QTH alone (its received
         fields carry no name). 225 of 225 non-state rows are county keys of its
         own county file; the rest are DX prefixes and a few spellings it lacks.
         See TContestBase.CallHistoryFields. *)
      function CallHistoryFields: TCallHistoryFields; override;

      (* THE SITE'S FILE STEM. See TContestBase.CallHistorySiteName. *)
      function CallHistorySiteName: string; override;
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   uADIF,            (* ExchangeFromSRXString *)
   uContestRegistry;

function TContestWisconsinQP.GetDisplayName: string;
begin
   Result := 'Wisconsin QSO Party';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row WISCONSIN QSO PARTY: status candidate; rules
   https://www.warac.org/wqp/wiqp_rules.htm; rules year 2026. CANDIDATE:
   date from a calendar, not yet checked against the sponsor's rules. *)
function TContestWisconsinQP.GetSchedule: string;
begin
   Result := '3rd Sunday of March at 18:00 UTC for 7h';
end;

function TContestWisconsinQP.GetHostState: string;
begin
   Result := 'WI';
end;

function TContestWisconsinQP.GetCabrilloName: string;
begin
   (* The sponsor's Cabrillo page: "CONTEST: WI-QSO-PARTY" (#88). TR4W wrote
      'WIQP' until then. Write-only, so the old name needs no read alias. *)
   Result := 'WI-QSO-PARTY';
end;

function TContestWisconsinQP.GetADIFContestId: string;
begin
   Result := 'WI-QSO-PARTY';
end;

function TContestWisconsinQP.GetWA7BNMId: integer;
begin
   Result := 330;
end;

function TContestWisconsinQP.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestWisconsinQP.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestWisconsinQP.GetDomesticFileName: string;
begin
   Result := 'wisconsin_cty';
end;

function TContestWisconsinQP.GetFriendlyName: string;
begin
   Result := 'Wisconsin QSO Party';
end;

function TContestWisconsinQP.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestWisconsinQP.GetExchangeKind: ExchangeType;
begin
   (* The in-state entrant's kind; DescribeSession states the other. *)
   Result := RSTDomesticOrDXQTHExchange;
end;

procedure TContestWisconsinQP.DescribeSession(const aStation: TStationContext;
                                              aSession: TSessionDefaults);
begin
   if not aStation.InHostState then
      begin
      aSession.Exchange := RSTDomesticQTHExchange;
      end;
end;

function TContestWisconsinQP.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   if Station.InHostState then
      begin
      Result := ExchangeFieldsRSTQTH;
      end
   else
      begin
      Result := ExchangeFieldsRSTQSONumberQTH;
      end;
end;

function TContestWisconsinQP.ParseReceivedExchangeFormat(const aText: string;
                                                         aParsers: TExchangeParsers;
                                                         var aExch: ContestExchange): boolean;
begin
   if Station.InHostState then
      begin
      Result := aParsers.ParseRSTDomesticOrDXQTH(aText, aExch);
      end
   else
      begin
      Result := aParsers.ParseRSTDomesticQTH(aText, aExch);
      end;
end;

procedure TContestWisconsinQP.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteStatedExchange;
end;

function TContestWisconsinQP.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

procedure TContestWisconsinQP.DescribeSentExchange(aSent: TSentExchange);
begin
   (* The location alone: "RST columns are not needed". *)
   aSent.StateOrDX;
end;

function TContestWisconsinQP.FormatADIFReceivedExchange(
   const aQso: ContestExchange; aExchangeCarriesRST: boolean): string;
begin
   (* What was typed, less a report typed in front of it. *)
   Result := ExchangeFromSRXString(string(aQso.ExchString), aQso.RSTReceived);
end;

function TContestWisconsinQP.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                     const aQso: ContestExchange;
                                                     const aCtx: TCabrilloQSOContext): string;
begin
   (* The location alone -- "RST columns are not needed". *)
   Result := CabrilloSentStateOrDX(aMy, aQso, aCtx);
end;

function TContestWisconsinQP.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                         const aQso: ContestExchange;
                                                         const aCtx: TCabrilloQSOContext): string;
begin
   (* The location alone, 'DX' for a station outside the US and Canada. *)
   if Station.InHostState then
      begin
      Result := CabrilloReceivedDomesticQTHOrDX(aMy, aQso, aCtx);
      end
   else
      begin
      Result := CabrilloReceivedQTHDX(aMy, aQso, aCtx);
      end;
end;

(* The sponsor: "Non-Wisconsin stations send State or Province or Country." Its Cabrillo shows DX whatever was logged. *)
function TContestWisconsinQP.GetDXExchangeRule: TDXExchangeRule;
begin
   Result := dxrPrefixOrDX;
end;

function TContestWisconsinQP.GetInStateDomesticFileName: string;
begin
   Result := 'wisconsin';
end;

function TContestWisconsinQP.GetFlags: TContestFlags;
begin
   (* The VHF bands are credited -- the header. *)
   Result := [cfQSOByBand, cfQSOByMode, cfVHFBandsEnabled];
end;

(* CW 2, DIGITAL 2, PHONE 1 -- the header. FM is phone. A QSO off the bands
   or modes never reaches here (UsesBand, UsesMode), nor one an out-of-state
   entrant may not credit (CreditsWorkedStation). Both and NoMode are not
   modes a contact is made in. *)
procedure TContestWisconsinQP.CalculateQSOPoints(var aQso: ContestExchange);
begin
   case aQso.Mode of
      CW, Digital:
         begin
         aQso.QSOPoints := 2;
         end;
      Phone, FM:
         begin
         aQso.QSOPoints := 1;
         end;
      else
         begin
         aQso.QSOPoints := 0;
         end;
      end;
end;

function TContestWisconsinQP.GetCountyLineCountiesMax: integer;
begin
   (* "Mobiles or portables may not sit on a county line." Zero, so the
      derived CountyLineAllowed reads False, as Michigan's. *)
   Result := 0;
end;

function TContestWisconsinQP.CombineWithMultipliers(const aTotals: TScoreTotals): longint;
var
   factor: double;
begin
   case Station.MyPower of
      cpLOW:
         begin
         factor := 1.5;
         end;
      cpQRP:
         begin
         factor := 2;
         end;
      else
         begin
         factor := 1;
         end;
      end;
   Result := Round(inherited CombineWithMultipliers(aTotals) * factor);
end;

function TContestWisconsinQP.GetBonusStations: TBonusStationList;
begin
   Result := nil;
   SetLength(Result, 1);
   Result[0].Call := 'W9FK';
   Result[0].Points := 100;
   Result[0].Scope := bsOncePerBandAndMode;
end;

(* "on each band and mode below 50Mhz": a credited contact (not a dupe, not
   an X-QSO) on 160-10 m. *)
function TContestWisconsinQP.CountsTowardBonus(const aQso: ContestExchange): boolean;
begin
   Result := IsCreditedContact(aQso) and
             (aQso.Band in [Band160, Band80, Band40, Band20, Band15, Band10]);
end;

(* "All amateur bands and modes not prohibited for contesting may be used":
   every band but the WARC bands, where contesting is prohibited by band-plan
   convention. *)
function TContestWisconsinQP.UsesBand(aBand: BandType): boolean;
begin
   Result := aBand in [Band160, Band80, Band40, Band20, Band15, Band10,
                       Band6, Band2, Band222, Band432, Band902, Band1296,
                       Band2304, Band3456, Band5760, Band10G, Band24G,
                       BandLight];
end;

(* "FT8/FT4 QSO's are not accepted." The submode is tested only to EXCLUDE
   the two named: eNoMode and eData mean "some digital submode" and are
   credited, as the contract asks (ADDING_A_CONTEST, UsesMode). An identity
   fact: no station is asked. FT2 is refused with them since it existed
   (NY4I, issues 88 and 122, 2026-11-19: "NOT FT8, FT4 or FT2"):
   FT_SUBMODES. *)
function TContestWisconsinQP.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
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

(* THE CQ EXCHANGE THIS CONTEST OFFERS WHEN THE OPERATOR HAS NONE --
   LogCfg.tSetupExchangeNumbers' arm for it, moved here at M7a. See
   TContestBase.CQExchangeDefault. *)
function TContestWisconsinQP.CQExchangeDefault(const aStation: TStationContext): string;
begin
   Result := EXCHANGE_MESSAGE;
end;

(* ONE SEARCH-AND-POUNCE ENTRY MAY CARRY SEVERAL QTHs, at every station --
   M11 S7, 2026-10-14. It was the session's RSTDomesticQTH shape; see
   TContestBase.LogsSeveralQTHsFromOneEntry. *)
function TContestWisconsinQP.LogsSeveralQTHsFromOneEntry: boolean;
begin
   (* The session's shape: the domestic QTH outside the state, where it
      was True; in the state the domestic-or-DX exchange, where it was
      not. No station may sit on a county line anyway. *)
   Result := not Station.InHostState;
end;

function TContestWisconsinQP.CallHistoryFields: TCallHistoryFields;
begin
   Result := CallHistoryFieldList([chfExch1]);
end;

function TContestWisconsinQP.CallHistorySiteName: string;
begin
   Result := 'QSOP_WI';
end;

(* "Spotting may be used. Self-spotting is allowed."
   (WI-QSO-PARTY-Rules.txt) *)
function TContestWisconsinQP.AllowsSelfSpotting: boolean;
begin
   Result := True;
end;

(* TEN MINUTES IS NOT THE SPONSOR'S NUMBER: the rules state no interval. It is
   the community minimum NY4I gave for issue 188, as Sweepstakes states it
   (TContestARRLSSBase.SelfSpotMinimumMinutes). *)
function TContestWisconsinQP.SelfSpotMinimumMinutes: integer;
begin
   Result := 10;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns:
   the received QTH, and the received serial for an entrant
   outside Wisconsin (Station.InHostState, the test the field list asks). *)
function TContestWisconsinQP.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColQTH];
   if not Station.InHostState then
      begin
      Include(Result, logColNumberReceive);
      end;
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestWisconsinQP.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode.
   Blank: the contest runs more than one mode and no rule on file
   makes it a one-mode contest, so the entrant picks (NY4I,
   2026-12-15: "if not a dedicated mode, then blank is ok"). *)
function TContestWisconsinQP.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(WISCONSINQSOPARTY, TContestWisconsinQP);

end.
