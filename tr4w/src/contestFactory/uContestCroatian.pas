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

(* THE CROATIAN DX CONTEST.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: 'croat';  WA7BNM: 206;  QRZRUID: 91;
   Pxm: NoPrefixMults;  ZnM: ITUZones;  AIE: ZoneInitialExchange;
   DM: DomesticFile;  P: 0;  AE: RSTZONEORDOMESTICQTH;
   XM: NODXMULTS;  QP: CroatianQSOPointMethod;  ADIFName: '';
   CABName: '';  FriendlyName: 'Croatian DX Contest'

  Blank ADIFName and CABName are the enum's spelling, 'CROATIAN'.

  THE ROW IS HISTORY; THE SPONSOR'S RULES ARE THE AUTHORITY (NY4I,
  2026-12-20): docs/ContestRules/9ADX-rules.txt (English, October 2026) and
  9ADX-rules-HR.txt (Croatian). Its NODXMULTS and its point method were wrong
  against them -- see SCORING and MULTIPLIERS.

  SCORING, the rules' "Points" (160 80 40 20 15 10 m). Exactly one row
  applies to a QSO:

   a 9A entrant   working 9A                      1  1  1  1  1  1
                  working Europe                  4  4  2  2  2  2
                  working outside Europe         10 10  8  6  6  6
   anyone else    working 9A, wherever he is     10 10 10  6  6  6
                  working another continent       6  6  6  3  3  3
                  working his own continent       2  2  2  1  1  1

  THEN THE NIGHT POINTS: 2 ADDED to each QSO made 23:00 to 04:59 UTC, for
  every entrant and every row above, 9A working 9A included. "QSO points ...
  are increased by 2 for each QSO made in that period"; the Croatian text is
  explicit, "pridodaju se 2 boda za svaku vezu" (2 points are added for each
  QSO). A QSO worth 0 -- a band the contest does not use -- gains nothing.

  CORRECTED 2026-12-20. The legacy arm (CroatianQSOPointMethod, transcribed
  here on 2026-10-01) DOUBLED the night QSO, gave a 9A entrant nothing at
  night, and overwrote the 9A row with the own-continent one, so a European
  entrant got 2 / 1 for a 9A station instead of 10 / 6.

  THE NIGHT POINTS READ THE QSO'S RECORDED TIME, NEVER THE CLOCK. NY4I,
  2026-10-01: "the event source is the wall clock recorded in the QSO"
  (design Q21). The legacy arm called tGetSystemTime, so a rescore at 23:30
  UTC moved every QSO in the log. aQso.tSysTime is the time the program
  stamped when the QSO was logged (tGetQSOSystemTime, UTC) or the time ADIF
  import read from TIME_ON, so rescore, edit, import and a multi-op merge all
  score the hour the QSO happened in. The rule names Saturday 23:00 to Sunday
  04:59; the contest runs Saturday 14:00 to Sunday 13:59, so the hour alone
  says it.

  MULTIPLIERS, each on each band and mode, "for both 9A and DX stations": the
  9A county abbreviations (croat.dom), the ITU zones, and the "countries
  listed on DXCC and WAE lists". Until 2026-12-20 the countries counted for a
  9A entrant only.

  BANDS AND MODES: 160, 80, 40, 20, 15 and 10 m, CW and SSB. Any other QSO
  is an automatic X-QSO (TContestBase.UsesBand / UsesMode).

  ZONES ARE ITU, AND A 9A STATION SENDS NONE (NY4I, 2026-12-15; sponsor:
  docs/ContestRules/9ADX-rules.txt). International stations send RS(T) and
  their ITU zone; Croatian stations send RS(T) and a county abbreviation
  (croat.dom). The CTY lookup is ITU (GetFlags), a 9A QSO's zone stays
  blank (ParseReceivedExchange), and only a QSO carrying a zone 1..75 from a
  non-9A station earns the zone multiplier (CountsAsMultiplier). *)
unit uContestCroatian;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestCroatian = class(TContestBase)
   public
      (* The log grid's columns and the New Contest dialog's
         CATEGORY-MODE -- stated by the contest (NY4I, 2026-12-15). *)
      function LogColumns: TLogColumnSet; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
      function DefaultCategoryMode: tCategoryMode; override;
      (* THE BANDS AND MODES IT CREDITS -- see TContestBase.UsesBand and
         UsesMode. *)
      function UsesBand(aBand: BandType): boolean; override;
      function UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean; override;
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

      (* Its yes/no facts -- see TContestBase.GetFlags (M10 S5). *)
      function GetFlags: TContestFlags; override;
      function GetIsUSQSOParty: boolean; override;
      (* THE CONTEST'S OWN RULE -- see the header. Protected, as on
         TContestBase: ScoreQSO is the one public scoring entry. *)
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
   public
      (* DOES IT HAVE A DX MULTIPLIER? -- see
         TContestBase.HasDXMultiplier (M11 S4 part 2). *)
      function HasDXMultiplier: boolean; override;
      (* THE CTY COUNTRY LIST, DXCC + WAE -- see TContestBase.CountryMode. *)
      function CountryMode: CountryModeType; override;
      (* THE DX MULTIPLIER -- see TContestBase.DXMultiplierKey (M11 S4). *)
      function DXMultiplierKey(const aQso: ContestExchange;
                               out aKey: DXMultiplierString): boolean; override;
   public
      (* DOES IT HAVE A ZONE MULTIPLIER? -- see
         TContestBase.HasZoneMultiplier (M11 S5 part 2). *)
      function HasZoneMultiplier: boolean; override;
      (* ONLY A QSO THAT CARRIES A ZONE EARNS ONE -- see the header and
         TContestBase.CountsAsMultiplier. *)
      function CountsAsMultiplier(const aQso: ContestExchange;
                                  aKind: RemainingMultiplierType): boolean; override;
      (* A CROATIAN STATION SENDS NO ZONE -- see the header. Public, as on
         TContestBase. *)
      function ParseReceivedExchange(const aText: string;
                                     const aSession: TReceivedExchangeSession;
                                     var aExch: ContestExchange;
                                     out aErrorMessage: string): boolean; override;
      (* THE ZONE MULTIPLIER -- see TContestBase.ZoneMultiplierCount and
         ZoneMultiplierZones (M11 S5). *)
      function ZoneMultiplierCount: integer; override;
      function ZoneMultiplierZones: TZoneMultiplierZones; override;
   public
      (* THE DOMESTIC FILE -- see TContestBase.UsesDomesticFile (M11 S6). *)
      function UsesDomesticFile: boolean; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesDomesticQTH: boolean; override;
      function ExchangeCarriesZone: boolean; override;
      (* A CROATIAN STATION SENDS NO ZONE -- see the header and
         TContestBase.ReceivedExchangeCarriesZoneFrom. *)
      function ReceivedExchangeCarriesZoneFrom(const aCountryID: string): boolean; override;
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   uContestRegistry;

const
   (* What each QSO made 23:00 to 04:59 UTC gains -- see the header. *)
   NIGHT_POINTS = 2;

(* CROATIA -- the CTY country is 9A. One test for the entrant and the worked
   station, so the points, the multipliers and the exchange agree. *)
function CountryIsCroatia(const aCountryID: string): boolean;
begin
   Result := aCountryID = '9A';
end;

function WorkedStationIsCroatian(const aQso: ContestExchange): boolean;
begin
   Result := CountryIsCroatia(string(aQso.QTH.CountryID));
end;

(* ONE ROW OF THE RULES' POINTS TABLE. Every row gives 160 and 80 m one value
   and 20, 15 and 10 m another; 40 m differs from row to row. 0 on any band
   the contest does not use. *)
function PointsByBand(aBand: BandType;
                      a160And80, a40, a20To10: integer): integer;
begin
   case aBand of
      Band160, Band80:
         begin
         Result := a160And80;
         end;
      Band40:
         begin
         Result := a40;
         end;
      Band20, Band15, Band10:
         begin
         Result := a20To10;
         end;
      else
         begin
         Result := 0;
         end;
      end;
end;

(* MADE IN THE NIGHT PERIOD, by the hour the QSO was RECORDED in (UTC), never
   the clock -- see the header. *)
function MadeAtNight(const aQso: ContestExchange): boolean;
begin
   Result := (aQso.tSysTime.qtHour >= 23) or
             (aQso.tSysTime.qtHour < 5);
end;

(* THE SPONSOR'S TABLE -- see the header. The cases are exclusive, and the
   night points are added in one place, after them. *)
procedure TContestCroatian.CalculateQSOPoints(var aQso: ContestExchange);
var
   points: integer;
begin
   if CountryIsCroatia(string(Station.MyCountry)) then
      begin
      if WorkedStationIsCroatian(aQso) then
         begin
         points := PointsByBand(aQso.Band, 1, 1, 1);
         end
      else if aQso.QTH.Continent = Europe then
         begin
         points := PointsByBand(aQso.Band, 4, 2, 2);
         end
      else
         begin
         points := PointsByBand(aQso.Band, 10, 8, 6);
         end;
      end
   else if WorkedStationIsCroatian(aQso) then
      begin
      (* Asked BEFORE the continent: a European entrant gets it too. *)
      points := PointsByBand(aQso.Band, 10, 10, 6);
      end
   else if aQso.QTH.Continent = Station.MyContinent then
      begin
      points := PointsByBand(aQso.Band, 2, 2, 1);
      end
   else
      begin
      points := PointsByBand(aQso.Band, 6, 6, 3);
      end;

   if (points > 0)      and
      MadeAtNight(aQso) then
      begin
      points := points + NIGHT_POINTS;
      end;

   aQso.QSOPoints := points;
end;

(* "160, 80, 40, 20, 15 and 10 meters". *)
function TContestCroatian.UsesBand(aBand: BandType): boolean;
begin
   Result := aBand in [Band160, Band80, Band40, Band20, Band15, Band10];
end;

(* "On both CW and SSB modes" -- the shared test for a sponsor who says
   exactly that: no digital, and no FM. An identity fact: no station is
   asked. *)
function TContestCroatian.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   Result := ModeIsCWOrSSB(aMode, aExtMode);
end;

function TContestCroatian.GetDisplayName: string;
begin
   Result := 'Croatian DX Contest';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row CROATIAN: status verified, 2026-12-20, against the sponsor's rules
   (docs/ContestRules/9ADX-rules.txt, https://www.hamradio.hr/9a-dx-contest/):
   "3rd full weekend in December from 1400 UTC on Saturday until 13:59 UTC on
   Sunday"; "in the year 2026 ... on the 19th and 20th of December". The 3rd
   Saturday always opens the 3rd full weekend. *)
function TContestCroatian.GetSchedule: string;
begin
   Result := '3rd Saturday of December at 14:00 UTC for 24h';
end;

function TContestCroatian.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it resolves
      to. *)
   Result := 'CROATIAN';
end;

function TContestCroatian.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and
      import matches it (M1). *)
   Result := 'CROATIAN';
end;

function TContestCroatian.GetWA7BNMId: integer;
begin
   Result := 206;
end;

function TContestCroatian.GetQRZRUId: integer;
begin
   Result := 91;
end;

function TContestCroatian.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestCroatian.GetDomesticFileName: string;
begin
   Result := 'croat';
end;

function TContestCroatian.GetFriendlyName: string;
begin
   Result := 'Croatian DX Contest';
end;

function TContestCroatian.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := ZoneInitialExchange;
end;

function TContestCroatian.GetExchangeKind: ExchangeType;
begin
   Result := RSTZoneOrDomesticQTH;
end;

function TContestCroatian.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTZoneQTH;
end;

function TContestCroatian.ParseReceivedExchangeFormat(const aText: string;
                                                      aParsers: TExchangeParsers;
                                                      var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTZoneOrDomesticQTH(aText, aExch);
end;

function TContestCroatian.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestCroatian.ExchangeCarriesZone: boolean;
begin
   Result := True;
end;

(* WHAT THIS QSO SENT, AS THE SHARED "STATE, ELSE ZONE" HELPERS SHOULD SEE IT
   -- NY4I, 2026-12-15 (sponsor, docs/ContestRules/9ADX-rules.txt; DXLog's
   9ADX.txt agrees: *9A>EXCHANGE/MYITUZONE). A Croatian entrant sends its
   county, which is its MY STATE; every other entrant sends its ITU zone,
   even when MY STATE is set (a US or VE operator's always is). So outside
   9A the state is withheld and the helpers print the zone. The zone they
   print is aMy.MyZone: SessionZoneTextSent and the QSO's my_itu_zone
   (MyStationExchangeOfQSO, szkITUZone), the ITU zone in this ITU contest. *)
function SentExchangeAsCroatianRules(const aMy: TMyStationExchange;
                                     aEntrantIsCroatian: boolean): TMyStationExchange;
begin
   Result := aMy;
   if not aEntrantIsCroatian then
      begin
      Result.MyState := '';
      end;
end;

function TContestCroatian.GetADIFSentExchange(const aMy: TMyStationExchange;
                                              const aQso: ContestExchange): string;
begin
   Result := ADIFSentRSTZoneOrState(
                SentExchangeAsCroatianRules(aMy, CountryIsCroatia(string(Station.MyCountry))), aQso);
end;

procedure TContestCroatian.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   if CountryIsCroatia(string(Station.MyCountry)) then
      begin
      aSent.StateOrZone;
      end
   else
      begin
      aSent.Zone;
      end;
end;

function TContestCroatian.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                  const aQso: ContestExchange;
                                                  const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTStateOrZone(
                SentExchangeAsCroatianRules(aMy, CountryIsCroatia(string(Station.MyCountry))), aQso, aCtx);
end;

function TContestCroatian.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                      const aQso: ContestExchange;
                                                      const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQTHOrZone(aMy, aQso, aCtx);
end;

function TContestCroatian.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand,
              cfQSOByMode,
              cfMultByBand,
              cfMultByMode];
   (* NO cfCQZoneMode SINCE 2026-12-15 (plan F5 / Q95, NY4I's ruling): the
      sponsor's exchange and multiplier are the ITU zone, so CTY.DAT must
      give a logged call its ITU zone. It gave the CQ zone, and ADIF wrote
      that as ITUZ. *)
end;

function TContestCroatian.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* COUNTRIES COUNT FOR EVERY ENTRANT -- the rules, "for both 9A and DX
   stations: ... countries listed on DXCC and WAE lists, on each band and
   mode". Until 2026-12-20 only a Croatian entrant had them, as D7's
   FoundContest arm did. *)
function TContestCroatian.HasDXMultiplier: boolean;
begin
   Result := True;
end;

(* THE COUNTRY MULTIPLIER -- every country, the entrant's own and Croatia
   included: the rules leave none out. The key is the CTY country on the list
   CountryMode names. *)
function TContestCroatian.DXMultiplierKey(const aQso: ContestExchange;
                                          out aKey: DXMultiplierString): boolean;
begin
   aKey := aQso.QTH.CountryID;
   Result := True;
end;

(* "DXCC AND WAE LISTS" -- CQCountryMode is CTY.DAT's DXCC + WAE list, the
   one CQ WW counts: Sicily is *IT9, not Italy. It is the base's answer too;
   stated here because the sponsor states it. The ADIF DXCC of a WAE country
   is its DXCC entity's (uDXCCEntities), so the export is not touched. *)
function TContestCroatian.CountryMode: CountryModeType;
begin
   Result := CQCountryMode;
end;

(* THE ZONE MULTIPLIER -- M11 S5, 2026-10-14: the ITU zones, at every
   station. What the trait's ITUZones gave LOGDUPE's zone count and the
   zone-list readers (LOGEDIT, POSTUNIT) through the session kind until
   S5.

   PLAN F5 / Q95, FIXED 2026-12-15 (NY4I's ruling). This contest counted
   ITU zones while its CTY zone mode was CQ (cfCQZoneMode in GetFlags), so a
   logged zone was a CQ zone and ADIF wrote it as ITUZ -- W1AW, CQ zone 5,
   exported as ITU 5. GetFlags no longer states cfCQZoneMode, so the lookup
   is ITU too (W1AW is 8). Both facts are still pinned side by side in
   uTestZoneMultiplier. *)
function TContestCroatian.ZoneMultiplierCount: integer;
begin
   Result := ITU_ZONE_MULTIPLIERS;
end;

(* IT HAS A ZONE MULTIPLIER, AT EVERY STATION -- M11 S5 part 2,
   2026-10-14: the answer the session kind gave (`kind <> NoZoneMults`)
   before the kind was deleted. *)
function TContestCroatian.HasZoneMultiplier: boolean;
begin
   Result := True;
end;

function TContestCroatian.ZoneMultiplierZones: TZoneMultiplierZones;
begin
   Result := zmzITUZones;
end;

(* A CROATIAN STATION SENDS NO ZONE, SO NONE IS OFFERED FOR ITS CALL --
   NY4I, 2026-12-15 (bench: 9A4DS pre-filled '28', CTY.DAT's ITU zone). *)
function TContestCroatian.ReceivedExchangeCarriesZoneFrom(const aCountryID: string): boolean;
begin
   Result := not CountryIsCroatia(aCountryID);
end;

(* ONLY A QSO THAT CARRIES A ZONE EARNS THE ZONE MULTIPLIER -- 2026-12-15,
   NY4I. A Croatian station sends its county, never a zone (sponsor rules,
   docs/ContestRules/9ADX-rules.txt), so a 9A QSO earns no zone multiplier
   whatever zone the record holds -- an ADIF import or a peer's record can
   carry the zone another logger filled from CTY.DAT. And a zone outside
   1..75 (0, DUMMYZONE) is no zone: ContestZoneMultiplierKey would take 0
   as a key. Every other kind is the sheet's question, as in the base. *)
function TContestCroatian.CountsAsMultiplier(const aQso: ContestExchange;
                                             aKind: RemainingMultiplierType): boolean;
begin
   Result := True;
   if aKind = rmZone then
      begin
      Result := (not WorkedStationIsCroatian(aQso)) and
                (aQso.Zone >= 1)                     and
                (aQso.Zone <= ITU_ZONE_MULTIPLIERS);
      end;
end;

(* A CROATIAN STATION SENDS NO ZONE -- 2026-12-15, NY4I. Its exchange is a
   county abbreviation (croat.dom), and where in Croatia it is cannot be
   known, so the record's zone stays blank (DUMMYZONE, which the log grid
   shows as empty -- 0 would print as a zone). Only an accepted entry is
   touched; the format parses as before. The worked station's country is
   the one ParametersOkay located before the parse (not in QSL AND LOG
   mode, where CountsAsMultiplier above still withholds the multiplier). *)
function TContestCroatian.ParseReceivedExchange(const aText: string;
                                                const aSession: TReceivedExchangeSession;
                                                var aExch: ContestExchange;
                                                out aErrorMessage: string): boolean;
begin
   Result := inherited ParseReceivedExchange(aText, aSession, aExch, aErrorMessage);
   if Result and WorkedStationIsCroatian(aExch) then
      begin
      aExch.Zone := DUMMYZONE;
      end;
end;


(* THE DOMESTIC QTH IS LOOKED UP IN THIS CONTEST'S DOMESTIC FILE, at every
   station -- M11 S6 part 1b, 2026-10-14. It was the session's
   `= DomesticFile` (the trait); see TContestBase.UsesDomesticFile. *)
function TContestCroatian.UsesDomesticFile: boolean;
begin
   Result := True;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never derived). The three multipliers: the country,
   the zone and the county (QTH), at every station. *)
function TContestCroatian.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColDXMult,
                                         logColZoneMult,
                                         logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestCroatian.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode; the contest states it.
   blank: the rules have Mixed, CW and SSB categories (A01-A10, B01-B10), so
   the operator picks. *)
function TContestCroatian.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(CROATIAN, TContestCroatian);

end.
