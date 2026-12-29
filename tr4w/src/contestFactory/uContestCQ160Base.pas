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

(* THE CQ 160-METER CONTEST -- the rules of both runnings, CW and SSB.

  THE EXCHANGE (sponsor, https://cq160.com/rules.htm and
  https://cq160.com/rules/rules_cq160_2026.pdf, section IV, read 2026-12-29):

      "RS(T) and state for U.S., province for Canada, and CQ Zone for DX.
      Note: Zones are location indicators only and do not count for
      multipliers."

  So a DX station sends its CQ zone, 1 to 40, never its country prefix (issue
  331): '599 14' is taken and '599 DL' is refused. The zone is kept in Zone and
  there is no zone multiplier. A DX call that sends a state is taken too, as in
  D7 (4.77.6).

  ONE CLASS FOR BOTH, since issue 331. Each running had its own copy, and the
  copies had drifted: only the CW one gave a canonical received exchange, and
  neither gave a DX station's zone in it.

  SCORING, transcribed from CQ160QSOPointMethod (4.77.6):

      same country 2, else same continent 5, else 10.

  THE ADIF IMPORT (issue 328): the QTH tag, else SRX_STRING less the received
  RST, resolved through the domestic table without its number words. When only
  number words are left, the last one is the zone a DX station sent (issue 331).

  THIS UNIT NAMES NO CONTEST and registers none. *)
unit uContestCQ160Base;

{$I tr4w.inc}

interface

uses
   VC, uContestBase,
   (* TCallHistoryFields, chf... -- CallHistoryFields. *)
   uCallHistory;

type
   TContestCQ160Base = class(TContestBase)
   protected
      (* PROTECTED, MATCHING THE BASE -- callers use the properties,
         descendants override the getters. *)
      function GetDomesticFileName: string; override;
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
      (* THE CONTEST'S OWN RULE -- see the header. Protected, as on
         TContestBase: ScoreQSO is the one public scoring entry. *)
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
   public
      procedure ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                const aSession: TADIFImportSession;
                                var aExch: ContestExchange); override;
   public
      (* 160 m and nothing else -- Q71; see the body. *)
      function UsesBand(aBand: BandType): boolean; override;
   public
      (* SET-UP -- see TContestBase.DescribeSession. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
      (* LogCfg's default CQ exchange -- see TContestBase.CQExchangeDefault. *)
      function CQExchangeDefault(const aStation: TStationContext): string; override;
   public
      (* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's, moved here at
         M9a. See TContestBase.DescribeNewContestPrompts. *)
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
      function DescribeNewContestHome(out aHome: TNewContestHome): boolean; override;
   public
      (* THE CANONICAL RECEIVED EXCHANGE -- see
         TContestBase.CanonicalReceivedExchange (M9a). *)
      function CanonicalReceivedExchange(const aQso: ContestExchange): string; override;
   public
      (* DOES IT HAVE A DX MULTIPLIER AT THIS STATION? -- see
         TContestBase.HasDXMultiplier (M11 S4 part 2). *)
      function HasDXMultiplier: boolean; override;
      (* THE DX MULTIPLIER -- see TContestBase.DXMultiplierKey (M11 S4). *)
      function DXMultiplierKey(const aQso: ContestExchange;
                               out aKey: DXMultiplierString): boolean; override;
   public
      (* THE DOMESTIC FILE -- see TContestBase.UsesDomesticFile (M11 S6). *)
      function UsesDomesticFile: boolean; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesDomesticQTH: boolean; override;
      function ExchangeCarriesZone: boolean; override;
   public
      (* WHAT THE CALL HISTORY FILE PREFILLS --
         THE STATE, PROVINCE OR ZONE -- the site file CQ-160-CW carries Call, Exch1,
         UserText (read 2026-11-20): a state or province, or a CQ zone for a
         DX station (written with a leading zero, "08"), as the log remembers
         one or the other. The SSB file is INFERRED, not sampled.
         See TContestBase.CallHistoryFields. *)
      function CallHistoryFields: TCallHistoryFields; override;
   public
      (* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns. *)
      function LogColumns: TLogColumnSet; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   uDXMultiplierKey,
   (* ValChecked. FIRST among these, so SysUtils' names still win. *)
   utils_text,
   SysUtils,
   (* LastNumberWord -- the zone word of an imported exchange. *)
   uDomesticKey,
   (* SNewContestBox* -- the box names what is sent (issue 167). *)
   uAppStrings,
   uTR4WStrings,
   uCanonicalExchange;

(* A CQ ZONE, not an unset or a mistyped one. *)
function IsCQZone(aZone: integer): boolean;
begin
   Result := (aZone >= 1) and
             (aZone <= CQ_ZONE_MULTIPLIERS);
end;

procedure TContestCQ160Base.CalculateQSOPoints(var aQso: ContestExchange);
var
   rxCty: CallString;
begin
   rxCty := aQso.QTH.CountryID;

   if rxCty = Station.MyCountry then
      begin
      aQso.QSOPoints := 2;
      end
   else if (rxCty <> Station.MyCountry) and
           (aQso.QTH.Continent = Station.MyContinent) then
      begin
      aQso.QSOPoints := 5;
      end
   else
      begin
      aQso.QSOPoints := 10;
      end;
end;

procedure TContestCQ160Base.ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                            const aSession: TADIFImportSession;
                                            var aExch: ContestExchange);
var
   received: string;
   zone: integer;
   code: integer;
begin
   (* See the header. A record with no QTH word keeps its DomesticQTH. *)
   if ImportDomesticQTHWords(aTemps, aSession, aExch, received) then
      begin
      Exit;
      end;
   (* Out of range, the record's own CQZ (if any) stands. *)
   ValChecked(LastNumberWord(received), zone, code);
   if (code = 0) and IsCQZone(zone) then
      begin
      aExch.Zone := zone;
      end;
end;

function TContestCQ160Base.GetDomesticFileName: string;
begin
   Result := 's48p14dc';
end;

function TContestCQ160Base.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := ZoneInitialExchange;
end;

function TContestCQ160Base.GetExchangeKind: ExchangeType;
begin
   Result := RSTZoneOrDomesticQTH;
end;

function TContestCQ160Base.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTZoneQTH;
end;

function TContestCQ160Base.ParseReceivedExchangeFormat(const aText: string;
                                                       aParsers: TExchangeParsers;
                                                       var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTZoneOrDomesticQTH(aText, aExch);
end;

function TContestCQ160Base.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestCQ160Base.ExchangeCarriesZone: boolean;
begin
   Result := True;
end;

procedure TContestCQ160Base.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.StateOrZone;
end;

function TContestCQ160Base.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                   const aQso: ContestExchange;
                                                   const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTStateOrZone(aMy, aQso, aCtx);
end;

function TContestCQ160Base.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                       const aQso: ContestExchange;
                                                       const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQTHOrZone(aMy, aQso, aCtx);
end;

function TContestCQ160Base.GetFlags: TContestFlags;
begin
   Result := [cfCQZoneMode];
end;

function TContestCQ160Base.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* 160 M AND NOTHING ELSE -- Q71, NY4I 2026-10-15: "a 1.8 MHz contest like
   this (and ARRL-160 or CQ-160) would only allow points for 160." The class
   credited every band, as its row always had. A QSO on any other band is
   logged, scores 0 and earns no multiplier (design 7.4). *)
function TContestCQ160Base.UsesBand(aBand: BandType): boolean;
begin
   Result := aBand = Band160;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7a, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestCQ160Base.DescribeSession(const aStation: TStationContext;
                                            aSession: TSessionDefaults);
begin
   aSession.MultipleBands := False;
   aSession.AddDomesticCountries(DomesticCountriesKVE);
end;

(* THE CQ EXCHANGE THIS CONTEST OFFERS WHEN THE OPERATOR HAS NONE --
   LogCfg.tSetupExchangeNumbers' arm for it, moved here at M7a. See
   TContestBase.CQExchangeDefault. *)
function TContestCQ160Base.CQExchangeDefault(const aStation: TStationContext): string;
begin
   if aStation.MyState <> '' then
      begin
      Result := ' 5NN ' + aStation.MyState;
      end
   else
      begin
      Result := ' 5NN ' + aStation.MyZoneText;
      end;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   The same steps on choosing stood for ARRL10, ARRL160,
   ARRL_RTTY_ROUNDUP, CQWWRTTY; on ticking the box, for CQWWRTTY. *)
procedure TContestCQ160Base.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.OfferIAmInCaption(SNewContestBoxSendsStateOrProvince);
   aPrompts.AskFieldWithCommentAndLabelWhenInside(TC_ENTERSTATEFORUSPROVINCEFORCANADA, ncfMyState,
                                                  SNewContestStateProvinceLabel);
end;

(* THE "I SEND A STATE OR PROVINCE" BOX IS THIS CONTEST'S DOMESTIC LIST -- issue
   167; the continent until review M16 (2026-11-16). Ticking it asks for a
   US state or Canadian province, which only the stations of
   DescribeSession's list (K, VE) send: an XE entrant ticking it was not
   questioned. *)
function TContestCQ160Base.DescribeNewContestHome(out aHome: TNewContestHome): boolean;
begin
   Result := HomeIsDomesticCountries(aHome);
end;

(* THE CANONICAL RECEIVED EXCHANGE -- uExchangeBuilder's arm for this
   contest, moved here at M9a (2026-10-02): the RST and the state or
   province -- or, from a DX station, the zone (issue 331; it was dropped, and
   the SSB running had no answer at all). See
   TContestBase.CanonicalReceivedExchange; the caller collapses the
   whitespace. *)
function TContestCQ160Base.CanonicalReceivedExchange(const aQso: ContestExchange): string;
var
   location: string;
begin
   location := Trim(string(aQso.QTHString));
   if (location = '') and IsCQZone(aQso.Zone) then
      begin
      location := IntToStr(aQso.Zone);
      end;
   Result := RSTReceivedText(aQso) + ' ' + location;
end;

(* A DX MULTIPLIER AT EVERY STATION -- M11 S4 part 2, 2026-10-14: the trait
   this class stated (`CQDXCCWithNoUSAOrCanada`) until the kind was deleted. *)
function TContestCQ160Base.HasDXMultiplier: boolean;
begin
   Result := True;
end;

(* THE DX MULTIPLIER KEY -- M11 S4, 2026-10-14, moved from LOGDUPE.GetDXQTH.
   Every country but the USA and Canada -- the CQDXCCWithNoUSAOrCanada arm. *)
function TContestCQ160Base.DXMultiplierKey(const aQso: ContestExchange;
                                           out aKey: DXMultiplierString): boolean;
begin
   aKey := '';
   Result := False;
   if not IsUSAOrCanadaCountry(aQso.QTH.CountryID) then
      begin
      aKey := aQso.QTH.CountryID;
      Result := True;
      end;
end;

(* THE DOMESTIC QTH IS LOOKED UP IN THIS CONTEST'S DOMESTIC FILE, at every
   station -- M11 S6 part 1b, 2026-10-14. It was the session's
   `= DomesticFile` (the trait); see TContestBase.UsesDomesticFile. *)
function TContestCQ160Base.UsesDomesticFile: boolean;
begin
   Result := True;
end;

function TContestCQ160Base.CallHistoryFields: TCallHistoryFields;
begin
   Result := CallHistoryFieldList([chfExch1]);
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never a default): the state, province or zone and the DX multiplier. *)
function TContestCQ160Base.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColDXMult, logColZoneMult, logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestCQ160Base.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

end.
