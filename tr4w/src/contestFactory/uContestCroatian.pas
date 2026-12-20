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

  WHY IT HAS A CLASS. Its scoring arm read the PC's clock at SCORING time
  (design Q21), and the fix -- read the QSO's own recorded time -- is a
  contest rule, which belongs on the contest. Registering a class makes it
  this contest's scorer, so the whole row and the whole arm come with it;
  Test_MovedRowValuesStillMatchTheArray holds the row, and the contest
  matrix the rest: every line of its record but `contest.class` is
  unchanged, which is the transcription proof (its synthetic QSOs are
  stamped 12:xx UTC, outside the night window).

  MOVED AT M7a: FCONTEST.FoundContest's CROATIAN arm, which gives a 9A
  station CQ DXCC multipliers, is this class's DescribeSession.

  SCORING IS CroatianQSOPointMethod, transcribed in its order, because later
  steps overwrite earlier ones and the order IS the rule:

   1. a 9A station working 9A: 1, and nothing else applies (no doubling);
   2. a 9A station otherwise: by band, Europe 4 4 2 2 2 2, elsewhere
      10 10 8 6 6 6 (160 80 40 20 15 10), and nothing else applies;
   3. anyone else working 9A: 10 10 10 6 6 6;
   4. then, a contact on our own continent: 2 2 2 1 1 1 -- this overwrites
      step 3 for a 9A contact on our continent, as the arm always did;
   5. then, a contact off our continent that is not 9A: 6 6 6 3 3 3;
   6. then the night doubling, below.

  A band outside the six keeps whatever the steps before it wrote -- 0, since
  ScoreQSO zeroes the points first -- exactly as the arm's `case` statements
  without an `else` did.

  THE NIGHT DOUBLING READS THE QSO'S RECORDED TIME, NEVER THE CLOCK. NY4I,
  2026-10-01: "the event source is the wall clock recorded in the QSO". The
  legacy arm called tGetSystemTime, so a rescore at 23:30 UTC doubled every
  QSO in the log. aQso.tSysTime is the time the program stamped when the QSO
  was logged (tGetQSOSystemTime, UTC) or the time ADIF import read from
  TIME_ON, so rescore, edit, import and a multi-op merge all score the hour
  the QSO happened in. Hours 23 and 00-04 UTC double: 23:00 does, 22:59 does
  not, 04:59 does, 05:00 does not.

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
      (* DOES IT HAVE A DX MULTIPLIER AT THIS STATION? -- see
         TContestBase.HasDXMultiplier (M11 S4 part 2). *)
      function HasDXMultiplier: boolean; override;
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

procedure TContestCroatian.CalculateQSOPoints(var aQso: ContestExchange);
var
   rxCty: string;
   qsoHour: integer;
begin
   rxCty := string(aQso.QTH.CountryID);

   (* 1. A 9A station working 9A. *)
   if (Station.MyCountry = '9A') and
      (rxCty = '9A')             then
      begin
      aQso.QSOPoints := 1;
      Exit;
      end;

   (* 2. A 9A station working anyone else. *)
   if Station.MyCountry = '9A' then
      begin
      if aQso.QTH.Continent = Europe then
         begin
         case aQso.Band of
            Band160: aQso.QSOPoints := 4;
            Band80:  aQso.QSOPoints := 4;
            Band40:  aQso.QSOPoints := 2;
            Band20:  aQso.QSOPoints := 2;
            Band15:  aQso.QSOPoints := 2;
            Band10:  aQso.QSOPoints := 2;
         end;
         end;
      if aQso.QTH.Continent <> Europe then
         begin
         case aQso.Band of
            Band160: aQso.QSOPoints := 10;
            Band80:  aQso.QSOPoints := 10;
            Band40:  aQso.QSOPoints := 8;
            Band20:  aQso.QSOPoints := 6;
            Band15:  aQso.QSOPoints := 6;
            Band10:  aQso.QSOPoints := 6;
         end;
         end;
      Exit;
      end;

   (* 3. Anyone else working 9A. *)
   if rxCty = '9A' then
      begin
      case aQso.Band of
         Band160: aQso.QSOPoints := 10;
         Band80:  aQso.QSOPoints := 10;
         Band40:  aQso.QSOPoints := 10;
         Band20:  aQso.QSOPoints := 6;
         Band15:  aQso.QSOPoints := 6;
         Band10:  aQso.QSOPoints := 6;
      end;
      end;

   (* 4. Our own continent -- overwrites step 3, as the arm did. *)
   if aQso.QTH.Continent = Station.MyContinent then
      begin
      case aQso.Band of
         Band160: aQso.QSOPoints := 2;
         Band80:  aQso.QSOPoints := 2;
         Band40:  aQso.QSOPoints := 2;
         Band20:  aQso.QSOPoints := 1;
         Band15:  aQso.QSOPoints := 1;
         Band10:  aQso.QSOPoints := 1;
      end;
      end;

   (* 5. Another continent, not 9A. *)
   if (Station.MyContinent <> aQso.QTH.Continent) and
      (rxCty <> '9A')                            then
      begin
      case aQso.Band of
         Band160: aQso.QSOPoints := 6;
         Band80:  aQso.QSOPoints := 6;
         Band40:  aQso.QSOPoints := 6;
         Band20:  aQso.QSOPoints := 3;
         Band15:  aQso.QSOPoints := 3;
         Band10:  aQso.QSOPoints := 3;
      end;
      end;

   (* 6. THE NIGHT DOUBLING, by the hour the QSO was recorded in (UTC) --
      see the header. Never the clock. *)
   qsoHour := aQso.tSysTime.qtHour;
   if (qsoHour >= 23) or
      (qsoHour < 5)   then
      begin
      aQso.QSOPoints := aQso.QSOPoints + aQso.QSOPoints;
      end;
end;

function TContestCroatian.GetDisplayName: string;
begin
   Result := 'Croatian DX Contest';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row CROATIAN: status candidate; rules
   https://www.hamradio.hr/9a-dx-contest/; rules year 2026/2027. CANDIDATE:
   date from a calendar, not yet checked against the sponsor's rules. *)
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
                SentExchangeAsCroatianRules(aMy, Station.MyCountry = '9A'), aQso);
end;

function TContestCroatian.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                  const aQso: ContestExchange;
                                                  const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTStateOrZone(
                SentExchangeAsCroatianRules(aMy, Station.MyCountry = '9A'), aQso, aCtx);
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

(* DOES IT HAVE A DX MULTIPLIER AT THIS STATION? -- M11 S4 part 2,
   2026-10-14. Yes for a Croatian entrant; none for anyone else. This is the
   station test the session's DX kind was chosen by (the trait, then
   DescribeSession) until that kind was deleted; DXMultiplierKey asks it, so
   the two cannot disagree. *)
function TContestCroatian.HasDXMultiplier: boolean;
begin
   Result := Station.MyCountry = '9A';
end;

(* THE DX MULTIPLIER KEY -- M11 S4, 2026-10-14, moved from LOGDUPE.GetDXQTH.
   Every country, for a Croatian entrant (CQDXCC, which DescribeSession
   states for 9A); none for anyone else, whose session ran the trait's
   NoDXMults. *)
function TContestCroatian.DXMultiplierKey(const aQso: ContestExchange;
                                          out aKey: DXMultiplierString): boolean;
begin
   aKey := '';
   Result := False;
   if HasDXMultiplier then
      begin
      aKey := aQso.QTH.CountryID;
      Result := True;
      end;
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

(* A CROATIAN WORKED STATION -- the CTY country is 9A, the test
   CalculateQSOPoints makes; the three zone rules below share it. *)
function CountryIsCroatia(const aCountryID: string): boolean;
begin
   Result := aCountryID = '9A';
end;

function WorkedStationIsCroatian(const aQso: ContestExchange): boolean;
begin
   Result := CountryIsCroatia(string(aQso.QTH.CountryID));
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
   2026-12-15: stated, never derived).
   A DX column for a Croatian entrant, the one station HasDXMultiplier
   answers for. *)
function TContestCroatian.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColZoneMult,
                                         logColQTH];
   if HasDXMultiplier then
      begin
      Include(Result, logColDXMult);
      end;
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestCroatian.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode; the contest states it.
   blank: Several modes; no sponsor rules on file to say whether the log is one
   mixed category, so the operator picks. *)
function TContestCroatian.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(CROATIAN, TContestCroatian);

end.
