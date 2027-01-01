(*
 Copyright Thomas M. Schaefer, NY4I (c) 2027.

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

(* THE UKSMG SUMMER ES CONTEST (UK Six Metre Group) -- added 2027-01-01,
  issue 166.

  THE SOURCES, all the sponsor's, in docs/ContestRules/UKSMG:
    rules.txt                 the 2027 rules
    cabrillo-file-format.txt  the QSO line and its column widths
    adif-file-format.txt      the sponsor's ADIF fields
    edi-file-format.txt       the format the sponsor prefers

  A NEW CONTEST, SO IT REGISTERS BY ITS ID: 'UKSMG-SUMMER-ES', ADIF's own
  contest id. It is stored data from today and never given to another contest.
  The sponsor's Cabrillo name is another word: UKSMG.

  THE CONTEST, rule by rule, and where each lives:
    * schedule -- "Saturday 19 June 2027 at 13:00 UTC to Sunday 20 June 2027
      at 13:00 UTC -- 24 hours": GetSchedule.
    * band -- "on the Six Metre band": UsesBand.
    * modes -- "SSB, CW, FM, AM, SSTV and RTTY. MGM contacts are not
      permitted": UsesMode.
    * exchange -- "RS(T), Serial Number (starting at 001), Six Character Grid
      Square (e.g. IO90IR) and your UKSMG Membership Number":
      ParseReceivedExchange. A received four-character square is valid.
    * score -- "Total Kilometres + (Total DXCC x 500) + (Total Grid Squares x
      500) + (Total Members x 500) + (Total Committee Calls x 1,000)":
      CalculateQSOPoints (the kilometers), CombineWithMultipliers (the 500s)
      and GetBonusStations (the 1,000s). The sponsor's example, 145,000 km, 34,
      120, 55 and 2, is 251,500.
    * distance to a four-character square -- "calculated from the midpoint of
      the large four-character grid square received": TryGridMidpointKm.

  THE MEMBER NUMBER has its own field, TenTenNum, as the Marconi Club's
  (issue 486). It is the multiplier of the prefix sheet, whose key is a plain
  string. A non-member sends none on the air and a 0 in the log file.

  THE GRID SQUARE is the domestic multiplier: the first four characters.
  HasGridSquareMultiplier IS FALSE ON PURPOSE. That answer also makes a rover
  a new station in every square, and these rules have no such allowance.

  READINGS THE SPONSOR DOES NOT SETTLE, each the smallest one:
    * Each contact's distance is cut to whole kilometers. The rules say "1
      point per kilometre" and no more. The Earth's radius is TR4W's default.
    * A station counts once, in whichever mode: no dupe rule is printed.
    * SSTV has no submode in TR4W, so an SSTV contact logged as digital is not
      credited. Logged as phone it is.
    * The 2027 date is the third Saturday of June. The sponsor moved the date
      this year and states no rule for other years.

  THE LOG FILE, either of two. Cabrillo: GetCabrilloSentExchange and
  GetCabrilloReceivedExchange. EDI, which the sponsor prefers: EDIHeader and
  EDIQSORecord, from edi-file-format.txt, and these readings of it:
    * PExch is 'JO65FR 1520', as its notes say; its example has the number
      alone. A non-member's number is 0 in both places.
    * The bonus of each new square, country and member is this year's 500;
      the page's example is of older rules. The committee's 1,000s have no
      line of their own and are in CToSc.
    * What TR4W does not know -- the equipment, the power in watts, the
      antenna, the telephone number -- is left blank. *)
unit uContestUKSMGSummerEs;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   uEDIFile,            (* TEDIHeaderFacts *)
   VC, uContestBase;

const
   (* ITS ID -- stored data; see the header. *)
   UKSMG_SUMMER_ES_CONTEST_ID = 'UKSMG-SUMMER-ES';

type
   TContestUKSMGSummerEs = class(TContestBase)
   public
      (* LOG COLUMNS AND CATEGORY-MODE -- see TContestBase. *)
      function LogColumns: TLogColumnSet; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
      function DefaultCategoryMode: tCategoryMode; override;
   protected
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
      function GetReceivesGridSquareExchange: boolean; override;
      function ParseReceivedExchangeFormat(const aText: string;
                                           aParsers: TExchangeParsers;
                                           var aExch: ContestExchange): boolean; override;
      procedure WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters); override;
      (* WHAT WE SEND, IN ORDER -- see TSentExchange. *)
      procedure DescribeSentExchange(aSent: TSentExchange); override;
      function GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                       const aQso: ContestExchange;
                                       const aCtx: TCabrilloQSOContext): string; override;
      function GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                           const aQso: ContestExchange;
                                           const aCtx: TCabrilloQSOContext): string; override;
      function EDIFileName(const aCall, aBandText: string): string; override;
      function EDIHeader(aFacts: TEDIHeaderFacts;
                         const aMy: TMyStationExchange): string; override;
      function EDIQSORecord(const aQso: ContestExchange;
                            aValid: boolean): string; override;
      function EDIListsInvalidContacts: boolean; override;
      (* THE GRID IS NOT WRITTEN IN ADIF'S QTH: GRIDSQUARE holds it. *)
      function ADIFReceivedQTHFields(const aQso: ContestExchange): string; override;
      (* "two segments separated by at least one hour of off-time". *)
      function GetMinimumOffTimeMinutes: integer; override;

      (* Its yes/no facts -- see TContestBase.GetFlags. *)
      function GetFlags: TContestFlags; override;
      function GetIsUSQSOParty: boolean; override;
      (* THE CONTEST'S OWN RULES -- see the header. *)
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
      function CombineWithMultipliers(const aTotals: TScoreTotals): longint; override;
      function GetBonusStations: TBonusStationList; override;
      function CountsTowardBonus(const aQso: ContestExchange): boolean; override;
   public
      (* A MEMBERSHIP NUMBER: "in the range 1 - 9999", digits only. *)
      class function TryMembershipNumber(const aText: string; out aNumber: Word): boolean;
      (* THE SQUARE A GRID TEXT COUNTS FOR, its first four characters in
         capitals; '' for a text that is no grid. *)
      class function GridSquareOf(const aText: string): string;
      (* THE NUMBER THIS STATION SENDS, '' for a non-member. *)
      class function SentMembershipNumber(const aMy: TMyStationExchange): string;
   public
      function UsesBand(aBand: BandType): boolean; override;
      function UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean; override;
      function RunsInMode(aMode: ModeType): boolean; override;
      (* "Aeronautical mobile contacts are not permitted." *)
      function CreditsWorkedStation(const aQso: ContestExchange): boolean; override;
      function ParseReceivedExchange(const aText: string;
                                     const aSession: TReceivedExchangeSession;
                                     var aExch: ContestExchange;
                                     out aErrorMessage: string): boolean; override;
      (* A GRID WORD IS NEVER A CALL -- see TContestBase.MayBeACallsign. *)
      function MayBeACallsign(const aWord: string): boolean; override;
      procedure ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                const aSession: TADIFImportSession;
                                var aExch: ContestExchange); override;
      (* "599 52 JN71QQ 9999", from the record's own fields. *)
      function FormatADIFReceivedExchange(const aQso: ContestExchange;
                                          aExchangeCarriesRST: boolean): string; override;
      (* SRX_STRING, and ADIF's own field for the number: UKSMG. *)
      function EmitADIFExchangeFields(const aMy: TMyStationExchange;
                                      const aQso: ContestExchange;
                                      aExchangeCarriesRST: boolean): string; override;
   public
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
      function NewContestValueRefusal(aField: TNewContestField;
                                      const aValue: string): string; override;
      function StationFactProblem(aFact: TStationFact;
                                  const aValue: string): string; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase. *)
      function ExchangeCarriesGridSquare: boolean; override;
      function ExchangeTextMayHoldGridSquare: boolean; override;
   public
      (* THE MULTIPLIERS: the grid square (domestic), the DXCC entity and the
         member number (the string-key sheet). *)
      function HasDomesticMultiplier: boolean; override;
      function DomesticMultiplierFromQTH(const aText: Str20;
                                         var aMultiplier: Str10;
                                         var aQTH: Str10;
                                         var aFound: boolean): TDomesticQTHAnswer; override;
      function DomesticMultiplierHint(const aText: Str14): string; override;
      function HasDXMultiplier: boolean; override;
      function DXMultiplierKey(const aQso: ContestExchange;
                               out aKey: DXMultiplierString): boolean; override;
      function CountryMode: CountryModeType; override;
      function HasPrefixMultiplier: boolean; override;
      function PrefixMultiplierKey(const aQso: ContestExchange;
                                   out aKey: PrefixMultiplierString): boolean; override;
      function GetPrefixColumnHeading: string; override;
      function GetTotalsDisplay: TTotalsDisplay; override;
      function HasZoneMultiplier: boolean; override;
   end;

implementation

uses
   SysUtils,
   uADIF,               (* EmitADIFField *)
   uAppStrings,
   uTR4WStrings,        (* TC_ENTERYOURSIXDIGITGRIDSQUARE and its neighbors *)
   uExchangeFields,
   uCabrilloExchange,
   uContestRegistry,
   uDomesticKey,        (* NextExchangeWord, IsCWCutNumberWord, CWNumbersAsDigits *)
   uGridDistance,       (* TryGridMidpointKm *)
   uGridShape;          (* IsGoodLookingGrid, FourCharacterGridSquareOf *)

const
   (* "A weighting factor of 500 is applied to each multiplier." *)
   MULTIPLIER_WEIGHT = 500;
   COMMITTEE_BONUS = 1000;

   (* "An additional 1,000 points will be awarded for working each participating
      UKSMG Committee Member": the 2027 list, rules.txt. CHECK IT EACH YEAR. *)
   COMMITTEE_CALLS: array[0..10] of string = (
      'G5KW', 'G4IFX', 'EA5NW', 'G3OIL', 'SA4BKD', 'M1ABK', 'G0GCQ', 'G4FVP',
      'G8FXM', 'G0VUH', 'G3XDV');

class function TContestUKSMGSummerEs.TryMembershipNumber(const aText: string;
                                                         out aNumber: Word): boolean;
begin
   Result := TryMemberNumberOfText(Trim(aText), aNumber) and (aNumber <= 9999);
   if not Result then
      begin
      aNumber := $FFFF;
      end;
end;

class function TContestUKSMGSummerEs.GridSquareOf(const aText: string): string;
begin
   Result := '';
   if IsGoodLookingGrid(Trim(aText)) then
      begin
      Result := UpperCase(FourCharacterGridSquareOf(Trim(aText)));
      end;
end;

class function TContestUKSMGSummerEs.SentMembershipNumber(const aMy: TMyStationExchange): string;
var
   number: Word;
begin
   Result := '';
   (* MY MEMBER NO alone. SentClubMemberNumber also reads MY STATE, for logs
      older than that field; this contest has none. *)
   if TryMembershipNumber(aMy.MyMemberNo, number) then
      begin
      Result := IntToStr(number);
      end;
end;

(* "1 point per kilometre". Whole kilometers -- the header. A contact with no
   grid has no distance: 0 points. *)
procedure TContestUKSMGSummerEs.CalculateQSOPoints(var aQso: ContestExchange);
var
   km: Double;
begin
   aQso.QSOPoints := 0;
   km := 0;
   if TryGridMidpointKm(Station.MyGrid, string(aQso.QTHString),
                        DEFAULT_GRID_SPHERE_RADIUS_KM, km) then
      begin
      aQso.QSOPoints := Trunc(km);
      end;
end;

(* The kilometers, plus 500 for each DXCC entity, grid square and member. The
   committee's 1,000s are added by the base, from GetBonusStations. *)
function TContestUKSMGSummerEs.CombineWithMultipliers(const aTotals: TScoreTotals): longint;
begin
   Result := ContestPoints(aTotals) + MULTIPLIER_WEIGHT * SummedMultipliers(aTotals);
end;

function TContestUKSMGSummerEs.GetBonusStations: TBonusStationList;
var
   i: integer;
begin
   Result := nil;
   SetLength(Result, Length(COMMITTEE_CALLS));
   for i := 0 to High(COMMITTEE_CALLS) do
      begin
      Result[i].Call := COMMITTEE_CALLS[i];
      Result[i].Points := COMMITTEE_BONUS;
      Result[i].Scope := bsOnce;
      end;
end;

function TContestUKSMGSummerEs.CountsTowardBonus(const aQso: ContestExchange): boolean;
begin
   Result := IsCreditedContact(aQso);
end;

(* [RST] SERIAL GRID [MEMBER NUMBER], in that order: a number after the grid is
   the member number and one before it is the report or the serial. A 0 after
   the grid is a station that says it is no member. Each refusal names its
   word. *)
function TContestUKSMGSummerEs.ParseReceivedExchange(const aText: string;
                                                     const aSession: TReceivedExchangeSession;
                                                     var aExch: ContestExchange;
                                                     out aErrorMessage: string): boolean;
var
   index: integer;
   token: string;
   digits: string;
   numbers: string;
   grid: string;
   numberCount: integer;
   member: Word;
   memberSeen: boolean;
   key: PrefixMultiplierString;
begin
   Result := False;
   aErrorMessage := '';
   numbers := '';
   grid := '';
   numberCount := 0;
   member := $FFFF;
   memberSeen := False;

   index := 1;
   while NextExchangeWord(aText, index, token) do
      begin
      if IsGoodLookingGrid(token) and (grid = '') then
         begin
         grid := UpperCase(token);
         end
      else if not IsCWCutNumberWord(token) then
         begin
         RefuseReceivedWord(aSession, token, SExchangeImproperUKSMGWord, aErrorMessage);
         Exit;
         end
      else
         begin
         digits := CWNumbersAsDigits(token);
         if grid = '' then
            begin
            numbers := numbers + digits + ' ';
            inc(numberCount);
            if numberCount > 2 then
               begin
               RefuseReceivedWord(aSession, token, SExchangeImproperUKSMGWord, aErrorMessage);
               Exit;
               end;
            end
         else
            begin
            if memberSeen or
               ((digits <> '0') and (not TryMembershipNumber(digits, member))) then
               begin
               RefuseReceivedWord(aSession, token,
                                  UnicodeFormat(SExchangeImproperUKSMGMember, [token]),
                                  aErrorMessage);
               Exit;
               end;
            memberSeen := True;
            end;
         end;
      end;

   if grid = '' then
      begin
      aErrorMessage := SExchangeGridRequired;
      Exit;
      end;
   if numberCount = 0 then
      begin
      aErrorMessage := TC_NOQSONUMBERFOUND;
      Exit;
      end;

   Result := inherited ParseReceivedExchange(numbers + grid, aSession, aExch, aErrorMessage);
   if Result then
      begin
      aExch.TenTenNum := member;
      (* The engine asks for the key before the exchange is read, so it is set
         again now that the number is known (the Marconi Club's pattern). *)
      if PrefixMultiplierKey(aExch, key) then
         begin
         aExch.Prefix := key;
         end;
      end;
end;

function TContestUKSMGSummerEs.MayBeACallsign(const aWord: string): boolean;
begin
   Result := not IsGoodLookingGrid(aWord);
end;

(* THE GRID from GRIDSQUARE, else from SRX_STRING; THE MEMBER NUMBER from
   SRX_STRING, where our own export writes it after the grid. A number alone in
   SRX_STRING is not read: it may be the serial. *)
procedure TContestUKSMGSummerEs.ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                                const aSession: TADIFImportSession;
                                                var aExch: ContestExchange);
var
   index: integer;
   token: string;
   grid: string;
   number: Word;
   key: PrefixMultiplierString;
begin
   inherited ApplyADIFImport(aTemps, aSession, aExch);
   grid := '';
   number := $FFFF;
   index := 1;
   while NextExchangeWord(aTemps.SRX_String, index, token) do
      begin
      if IsGoodLookingGrid(token) then
         begin
         grid := UpperCase(token);
         end
      else if grid <> '' then
         begin
         TryMembershipNumber(token, number);
         end;
      end;
   if IsGoodLookingGrid(Trim(aTemps.GridSquare)) then
      begin
      grid := UpperCase(Trim(aTemps.GridSquare));
      end;

   aExch.QTHString := ShortString(grid);
   aExch.DomesticQTH := ShortString(grid);
   (* The sheet's key is the square, so it is not left to be filled from the
      six characters. *)
   aExch.DomMultQTH := ShortString(GridSquareOf(grid));
   aExch.TenTenNum := number;
   if PrefixMultiplierKey(aExch, key) then
      begin
      aExch.Prefix := key;
      end;
   aExch.ExchString := ShortString(FormatADIFReceivedExchange(aExch, True));
end;

function TContestUKSMGSummerEs.FormatADIFReceivedExchange(const aQso: ContestExchange;
                                                          aExchangeCarriesRST: boolean): string;
var
   member: string;
begin
   Result := '';
   if aExchangeCarriesRST then
      begin
      Result := IntToStr(aQso.RSTReceived);
      end;
   if ReceivedFieldsHeld(aQso).QSONumber then
      begin
      Result := Result + ' ' + IntToStr(aQso.NumberReceived);
      end;
   Result := Trim(Result + ' ' + Trim(string(aQso.QTHString)));
   member := ReceivedMemberNumberText(aQso);
   if member <> '' then
      begin
      Result := Result + ' ' + member;
      end;
end;

function TContestUKSMGSummerEs.EmitADIFExchangeFields(const aMy: TMyStationExchange;
                                                      const aQso: ContestExchange;
                                                      aExchangeCarriesRST: boolean): string;
begin
   (* ADIF 3.1.8: UKSMG, "the contacted station's UKSMG member number". *)
   Result := inherited EmitADIFExchangeFields(aMy, aQso, aExchangeCarriesRST) +
             EmitADIFField('UKSMG', ReceivedMemberNumberText(aQso));
end;

function TContestUKSMGSummerEs.ADIFReceivedQTHFields(const aQso: ContestExchange): string;
begin
   Result := '';
end;

function TContestUKSMGSummerEs.HasDomesticMultiplier: boolean;
begin
   Result := True;
end;

(* A GRID GIVES ITS SQUARE; anything else is not found, and no domestic file is
   asked. *)
function TContestUKSMGSummerEs.DomesticMultiplierFromQTH(const aText: Str20;
                                                         var aMultiplier: Str10;
                                                         var aQTH: Str10;
                                                         var aFound: boolean): TDomesticQTHAnswer;
var
   square: string;
begin
   square := GridSquareOf(string(aText));
   if square <> '' then
      begin
      aMultiplier := ShortString(square);
      aQTH := aText;
      aFound := True;
      end;
   Result := dqaDecided;
end;

function TContestUKSMGSummerEs.DomesticMultiplierHint(const aText: Str14): string;
begin
   Result := GridSquareOf(string(aText));
end;

function TContestUKSMGSummerEs.HasDXMultiplier: boolean;
begin
   Result := True;
end;

(* "multipliers for DXCC entities": every country, our own included. *)
function TContestUKSMGSummerEs.DXMultiplierKey(const aQso: ContestExchange;
                                               out aKey: DXMultiplierString): boolean;
begin
   aKey := aQso.QTH.CountryID;
   Result := True;
end;

(* DXCC: CTY.DAT's extra CQ entities are not counted apart. *)
function TContestUKSMGSummerEs.CountryMode: CountryModeType;
begin
   Result := ARRLCountryMode;
end;

function TContestUKSMGSummerEs.HasPrefixMultiplier: boolean;
begin
   Result := True;
end;

(* THE MEMBER NUMBER, '' for a non-member. Always decided, so a corrected
   contact never keeps an old key. *)
function TContestUKSMGSummerEs.PrefixMultiplierKey(const aQso: ContestExchange;
                                                   out aKey: PrefixMultiplierString): boolean;
begin
   aKey := ShortString(ReceivedMemberNumberText(aQso));
   Result := True;
end;

function TContestUKSMGSummerEs.GetPrefixColumnHeading: string;
begin
   Result := SLogColumnMemberNumber;
end;

function TContestUKSMGSummerEs.GetTotalsDisplay: TTotalsDisplay;
begin
   Result := inherited GetTotalsDisplay;
   Result.PrefixMultsCaption := STotalsMemberMults;
   Result.PrefixMultsCaptionCW := 'CW Mems';
   Result.PrefixMultsCaptionPhone := 'Ph Mems';
end;

function TContestUKSMGSummerEs.HasZoneMultiplier: boolean;
begin
   Result := False;
end;

function TContestUKSMGSummerEs.GetDisplayName: string;
begin
   Result := 'UKSMG Summer Es Contest';
end;

function TContestUKSMGSummerEs.GetFriendlyName: string;
begin
   Result := 'UKSMG Summer Es Contest';
end;

(* WHEN IT RUNS -- "Saturday 19 June 2027 at 13:00 UTC". CANDIDATE: that is the
   third Saturday of June; the sponsor moved the 2027 date and states no rule
   for other years. *)
function TContestUKSMGSummerEs.GetSchedule: string;
begin
   Result := '3rd Saturday of June at 13:00 UTC for 24h';
end;

function TContestUKSMGSummerEs.GetCabrilloName: string;
begin
   (* The sponsor's sample log: "CONTEST: UKSMG". *)
   Result := 'UKSMG';
end;

function TContestUKSMGSummerEs.GetADIFContestId: string;
begin
   (* ADIF 3.1.8's Contest_ID list, and the sponsor's ADIF sample. *)
   Result := 'UKSMG-SUMMER-ES';
end;

function TContestUKSMGSummerEs.GetWA7BNMId: integer;
begin
   (* Not looked up. *)
   Result := 0;
end;

function TContestUKSMGSummerEs.GetQRZRUId: integer;
begin
   (* Not looked up. *)
   Result := 0;
end;

function TContestUKSMGSummerEs.GetSubmissionEmail: string;
begin
   (* Logs are uploaded: "Online Log Entry System". *)
   Result := '';
end;

function TContestUKSMGSummerEs.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestUKSMGSummerEs.GetInitialExchangeKind: InitialExchangeType;
begin
   (* A serial changes every contact: nothing is pre-filled. *)
   Result := NoInitialExchange;
end;

function TContestUKSMGSummerEs.GetExchangeKind: ExchangeType;
begin
   Result := RSTQSONumberAndGridSquareExchange;
end;

(* RST, serial and grid. The member number has its own ADIF field, UKSMG, and
   is not declared as the TEN_TEN number. *)
function TContestUKSMGSummerEs.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQSONumberQTH;
end;

function TContestUKSMGSummerEs.GetReceivesGridSquareExchange: boolean;
begin
   Result := True;
end;

function TContestUKSMGSummerEs.ExchangeCarriesGridSquare: boolean;
begin
   Result := True;
end;

function TContestUKSMGSummerEs.ExchangeTextMayHoldGridSquare: boolean;
begin
   Result := True;
end;

function TContestUKSMGSummerEs.ParseReceivedExchangeFormat(const aText: string;
                                                           aParsers: TExchangeParsers;
                                                           var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTQSONumberAndGridSquare(aText, aExch);
end;

procedure TContestUKSMGSummerEs.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteStatedExchange;
end;

(* "G5KW de G7RAU ur 599 067 IO90IR / 2952" -- and "There is no need for non
   members to send "0" as their membership number over the air". *)
procedure TContestUKSMGSummerEs.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.Serial;
   aSent.Grid;
   if SentMembershipNumber(aSent.My) <> '' then
      begin
      aSent.MemberNo(SentMembershipNumber(aSent.My));
      end;
end;

(* THE SPONSOR'S QSO LINE: 'nnn nnnn ****** nnnn' for each station, the member
   number "left justified", and "'0' must be recorded in the Cabrillo file" for
   a non-member. *)
function UKSMGColumns(const aRSTSerialGrid, aMember: string): string;
var
   member: string;
begin
   member := aMember;
   if member = '' then
      begin
      member := '0';
      end;
   Result := UnicodeFormat('%-15s %-4s', [TrimRight(aRSTSerialGrid), member]);
end;

function TContestUKSMGSummerEs.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                       const aQso: ContestExchange;
                                                       const aCtx: TCabrilloQSOContext): string;
begin
   (* The blank before the other station's call: PostUnit writes none. *)
   Result := UKSMGColumns(CabrilloSentRSTQSONumberGrid(aMy, aQso, aCtx),
                          SentMembershipNumber(aMy)) + ' ';
end;

function TContestUKSMGSummerEs.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                           const aQso: ContestExchange;
                                                           const aCtx: TCabrilloQSOContext): string;
begin
   Result := UKSMGColumns(CabrilloReceivedRSTQSONumberGrid(aMy, aQso, aCtx),
                          ReceivedMemberNumberText(aQso));
end;

(* "Your EDI log file should be named and submitted as YOURCALL.edi." *)
function TContestUKSMGSummerEs.EDIFileName(const aCall, aBandText: string): string;
begin
   Result := aCall + '.edi';
end;

(* "a membership number of 20 should be entered as 0020"; 0 for none. *)
function EDIMemberNumber(const aMember: string): string;
begin
   Result := '0';
   if aMember <> '' then
      begin
      Result := StringOfChar('0', 4 - Length(aMember)) + aMember;
      end;
end;

function TContestUKSMGSummerEs.EDIHeader(aFacts: TEDIHeaderFacts;
                                         const aMy: TMyStationExchange): string;
var
   text: string;

   procedure Line(const aTag, aValue: string);
   begin
      text := text + aTag + '=' + Trim(aValue) + #13#10;
   end;

   (* The number of new ones, and what they add to the score. *)
   procedure Claimed(const aCountTag, aBonusTag: string; aCount: integer);
   begin
      Line(aCountTag, UnicodeFormat('%d;%d;1', [aCount, MULTIPLIER_WEIGHT]));
      Line(aBonusTag, IntToStr(aCount * MULTIPLIER_WEIGHT));
   end;

begin
   text := '[REG1TEST;1]'#13#10;
   Line('TName', 'UKSMG Summer Es Contest');
   Line('TDate', aFacts.FirstDay + ';' + aFacts.LastDay);
   Line('PCall', aFacts.Call);
   Line('PWWLo', UpperCase(aFacts.Grid));
   Line('PExch', UpperCase(aFacts.Grid) + ' ' + EDIMemberNumber(SentMembershipNumber(aMy)));
   Line('PAdr1', aFacts.Street);
   Line('PAdr2', aFacts.City);
   Line('PSect', aFacts.Section);
   Line('PBand', aFacts.BandText);
   Line('PClub', aFacts.Club);
   Line('RName', aFacts.Name);
   Line('RCall', aFacts.Call);
   Line('RAdr1', aFacts.Street);
   Line('RAdr2', '');
   Line('RPoCo', aFacts.PostalCode);
   Line('RCity', aFacts.City);
   Line('RCoun', aFacts.Country);
   Line('RPhon', '');
   Line('RHBBS', '');
   Line('MOpe1', aFacts.Operators);
   Line('MOpe2', '');
   Line('STXEq', '');
   Line('SPowe', '');
   Line('SRXEq', '');
   Line('SAnte', '');
   Line('SAntH', '');
   Line('CQSOs', IntToStr(aFacts.ValidQSOs) + ';1');
   Line('CQSOP', IntToStr(aFacts.Points));
   Claimed('CWWLs', 'CWWLB', aFacts.NewSquares);
   Claimed('CExcs', 'CExcB', aFacts.NewExchanges);
   Claimed('CDXCs', 'CDXCB', aFacts.NewCountries);
   Line('CToSc', IntToStr(aFacts.ClaimedScore));
   if aFacts.BestCall = '' then
      begin
      Line('CODXC', '');
      end
   else
      begin
      Line('CODXC', UnicodeFormat('%s;%s;%d', [aFacts.BestCall, aFacts.BestGrid,
                                               aFacts.BestPoints]));
      end;
   text := text + '[Remarks]'#13#10;
   if Trim(aFacts.Soapbox) <> '' then
      begin
      text := text + Trim(aFacts.Soapbox) + #13#10;
      end;
   Result := text + UnicodeFormat('[QSORecords;%d]'#13#10, [aFacts.Lines]);
end;

(* "Date;Time;Call;Mode code;Sent-RST;Sent QSO number;Received-RST;Received QSO
   number;Received exchange;Received-WWL;QSO-Points;New-Exchange-(N);
   New-WWL-(N);New-DXCC-(N);Duplicate-QSO-(D)". A contact that does not count
   is "ERROR", its sent serial and 0 points. *)
function TContestUKSMGSummerEs.EDIQSORecord(const aQso: ContestExchange;
                                            aValid: boolean): string;
var
   modeCode, points: integer;
begin
   if not aValid then
      begin
      Result := EDIDateAndTime(aQso) + ';ERROR;;;' + EDISerialText(aQso.NumberSent) +
                ';;;;;0;;;;'#13#10;
      Exit;
      end;
   case aQso.Mode of
      CW:      modeCode := 2;
      Digital: modeCode := 7;
      FM:      modeCode := 6;
   else
      modeCode := 1;
   end;
   if aQso.ExtMode = eAM then
      begin
      modeCode := 5;
      end
   else if aQso.ExtMode = eFM then
      begin
      modeCode := 6;
      end;
   points := aQso.QSOPoints;
   if aQso.ceDupe then
      begin
      points := 0;
      end;
   Result := UnicodeFormat('%s;%s;%d;%d;%s;%d;%s;%s;%s;%d;%s;%s;%s;%s'#13#10,
                           [EDIDateAndTime(aQso), string(aQso.Callsign), modeCode,
                            aQso.RSTSent, EDISerialText(aQso.NumberSent),
                            aQso.RSTReceived, EDISerialText(aQso.NumberReceived),
                            EDIMemberNumber(ReceivedMemberNumberText(aQso)),
                            UpperCase(string(aQso.QTHString)), points,
                            EDIFlag(aQso.PrefixMult, 'N'), EDIFlag(aQso.DomesticMult, 'N'),
                            EDIFlag(aQso.DXMult, 'N'), EDIFlag(aQso.ceDupe, 'D')]);
end;

(* "incomplete or otherwise invalid QSO's should be included to keep the Serial
   Numbers sent in sequence". *)
function TContestUKSMGSummerEs.EDIListsInvalidContacts: boolean;
begin
   Result := True;
end;

function TContestUKSMGSummerEs.GetMinimumOffTimeMinutes: integer;
begin
   Result := 60;
end;

(* ONE BAND, and a station once on it -- the header. *)
function TContestUKSMGSummerEs.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfVHFBandsEnabled];
end;

function TContestUKSMGSummerEs.GetIsUSQSOParty: boolean;
begin
   Result := False;
end;

function TContestUKSMGSummerEs.UsesBand(aBand: BandType): boolean;
begin
   Result := aBand = Band6;
end;

function TContestUKSMGSummerEs.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   Result := (aMode in [CW, Phone, FM]) or
             ((aMode = Digital) and DigitalSubmodeIsRTTY(aExtMode));
end;

function TContestUKSMGSummerEs.RunsInMode(aMode: ModeType): boolean;
begin
   Result := aMode in [CW, Phone, FM, Digital];
end;

function TContestUKSMGSummerEs.CreditsWorkedStation(const aQso: ContestExchange): boolean;
var
   call: string;
begin
   call := UpperCase(Trim(string(aQso.Callsign)));
   Result := inherited CreditsWorkedStation(aQso) and
             (Copy(call, Length(call) - 2, 3) <> '/AM');
end;

(* SET-UP: 6 m, and the HF bands off. *)
procedure TContestUKSMGSummerEs.DescribeSession(const aStation: TStationContext;
                                                aSession: TSessionDefaults);
begin
   aSession.Band := Band6;
   aSession.HFEnabled := False;
end;

(* The grid, and the member number for a member. *)
procedure TContestUKSMGSummerEs.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.AskFieldWithComment(TC_ENTERYOURSIXDIGITGRIDSQUARE, ncfMyGrid);
   aPrompts.OfferIAmIn(TC_ARKTIKACLUB);
   aPrompts.AskFieldWithCommentAndLabelWhenInside(TC_ENTERYOURMEMBERSHIPNUMBER,
                                                  ncfMyMemberNo,
                                                  SNewContestMemberNumberLabel);
end;

(* A member's number, 1 to 9999. The grid is judged by the dialog's own rule. *)
function TContestUKSMGSummerEs.NewContestValueRefusal(aField: TNewContestField;
                                                      const aValue: string): string;
var
   number: Word;
begin
   Result := inherited NewContestValueRefusal(aField, aValue);
   if (aField = ncfMyMemberNo) and (not TryMembershipNumber(aValue, number)) then
      begin
      Result := UnicodeFormat(SNewContestFieldValueRefused, [SNewContestMemberNumberLabel]);
      end;
end;

(* "all stations entering the contest must send a Six Character Grid Square",
   and a member number that is one, or none. *)
function TContestUKSMGSummerEs.StationFactProblem(aFact: TStationFact;
                                                  const aValue: string): string;
var
   number: Word;
begin
   Result := inherited StationFactProblem(aFact, aValue);
   if (aFact = sfMemberNo) and (Trim(aValue) <> '') and
      (not TryMembershipNumber(aValue, number)) then
      begin
      Result := UnicodeFormat(SNewContestFieldValueRefused, [SNewContestMemberNumberLabel]);
      end;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns: the serial, the grid
   in the QTH column, and the member number in the PX column, headed Mem #. *)
function TContestUKSMGSummerEs.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColQTH,
                                         logColPrefixMult, logColDXMult];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES: the member number (issue 486). *)
function TContestUKSMGSummerEs.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [csvMemberNumber];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- several modes, one entry; the
   sponsor's sample writes MIXED. *)
function TContestUKSMGSummerEs.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmMIXED;
end;

initialization
   RegisterContestById(UKSMG_SUMMER_ES_CONTEST_ID, TContestUKSMGSummerEs);

end.
