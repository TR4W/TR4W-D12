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

(* THE YURI GAGARIN INTERNATIONAL DX CONTEST.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: 'GC';  WA7BNM: 367;  QRZRUID: 82;
   Pxm: GCStation;  ZnM: ITUZones;  AIE: ZoneInitialExchange;
   DM: WYSIWYGDomestic;  P: 0;  AE: RSTZoneorDomesticQTH;
   XM: NoDXMults;  QP: GagarinCupQSOPointMethod;
   ADIFName: '';  CABName: '';
   FriendlyName: 'Yuri Gagarin International DX Contest'

  Blank CABName and ADIFName resolve to the enum's spelling, 'GAGARIN-CUP'.
  The Cabrillo name is 'GC' since 2026-10-22 (design Q127); the ADIF id and
  the stored id keep 'GAGARIN-CUP'.

  WHY IT HAS A CLASS. Milestone M7b (2026-10-02) gives every classless
  contest one, and a registered class is the contest's scorer, set-up,
  export, import, parse and final score from the moment it exists -- so the
  whole contest is transcribed here, exactly: the row above as literals
  (Test_MovedRowValuesStillMatchTheArray), and every legacy arm that named it.
  The contest matrix is the proof: every line of its record but
  `contest.class` is unchanged.

  SCORING: GagarinCupQSOPointMethod -- another continent 4, another country
  3, our own 2; tripled on 160 and 80 m, doubled on 40 m; 100 on 2 m and 50
  on 2304 MHz whatever came before; then doubled on phone.

  SET-UP: the R150S list on, the contest name, QSOs by mode, and initial
  exchange overwrite on. *)
unit uContestGagarinCup;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestGagarinCup = class(TContestBase)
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
      (* SET-UP -- see TContestBase.DescribeSession. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
   public
      (* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's, moved here at
         M9a. See TContestBase.DescribeNewContestPrompts. *)
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
   public
      (* DOES IT HAVE A PREFIX MULTIPLIER AT THIS STATION? -- see
         TContestBase.HasPrefixMultiplier (M11 S3 part 2). *)
      function HasPrefixMultiplier: boolean; override;
      (* THE PREFIX MULTIPLIER -- see TContestBase.PrefixMultiplierKey
         (M11 S3). *)
      function PrefixMultiplierKey(const aQso: ContestExchange;
                                   out aKey: PrefixMultiplierString): boolean; override;
      (* THE SPECIAL STATION'S KEY: its code and the mode -- see the body
         and TContestBase.PrefixSheetKey. *)
      function PrefixSheetKey(const aQso: ContestExchange): PrefixMultiplierString; override;
      (* THE CODE IS NO DOMESTIC MULTIPLIER -- see the body and
         TContestBase.CountsAsMultiplier. *)
      function CountsAsMultiplier(const aQso: ContestExchange;
                                  aKind: RemainingMultiplierType): boolean; override;
      (* A COSMONAUT'S KEY IS WORTH TWO MULTIPLIER POINTS -- see the body and
         TContestBase.MultiplierWeight. *)
      function MultiplierWeight(const aQso: ContestExchange;
                                aKind: RemainingMultiplierType): integer; override;
   public
      (* DOES IT HAVE A ZONE MULTIPLIER? -- see
         TContestBase.HasZoneMultiplier (M11 S5 part 2). *)
      function HasZoneMultiplier: boolean; override;
      (* THE ZONE MULTIPLIER -- see TContestBase.ZoneMultiplierCount and
         ZoneMultiplierZones (M11 S5). *)
      function ZoneMultiplierCount: integer; override;
      function ZoneMultiplierZones: TZoneMultiplierZones; override;
   public
      (* THE DOMESTIC FILE -- see TContestBase.UsesDomesticFile (M11 S6) and
         the body: gc.dom, the sponsor's special-station codes, at every
         station since 2026-12-16. *)
      function UsesDomesticFile: boolean; override;
   public
      (* "ZONE / CODE" (NY4I, 2026-12-16): an ITU zone 1-90 or a gc.dom
         code -- see the body. Public, as on TContestBase. *)
      function ParseReceivedExchange(const aText: string;
                                     const aSession: TReceivedExchangeSession;
                                     var aExch: ContestExchange;
                                     out aErrorMessage: string): boolean; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesDomesticQTH: boolean; override;
      function ExchangeCarriesZone: boolean; override;
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   uContestRegistry,
   (* UpperCase, Trim -- PrefixSheetKey. *)
   SysUtils,
   uTR4WStrings,
   (* SExchangeCosmonautCodeFromOtherCall -- ParseReceivedExchange. *)
   uAppStrings;

const
   (* THE HIGHEST ITU ZONE A RECEIVED EXCHANGE MAY CARRY -- NY4I, 2026-12-16:
      "an ITU zone 1-90" (the 75 land zones and the ocean zones above them).
      NOT ITU_ZONE_MULTIPLIERS (75), which is the size of the multiplier
      list ZoneMultiplierCount states: a zone above 75 was refused by it. *)
   GAGARIN_HIGHEST_ITU_ZONE = 90;

(* THE COSMONAUTS' CODES AND THEIR CALLS -- rules.txt lines 214-217 (2026):
   Alexander Grebionkin, R3HP, code CG; Alexander Volkov, U4MIR, code CV. The
   ONE statement of the list: MultiplierWeight asks it for the weight, and
   ParseReceivedExchange for the call a typed code must come from. '' for any
   other code. *)
function CosmonautCallOfCode(const aCode: string): string;
begin
   Result := '';
   if aCode = 'CG' then
      begin
      Result := 'R3HP';
      end
   else if aCode = 'CV' then
      begin
      Result := 'U4MIR';
      end;
end;

(* THE CODE A PARSED EXCHANGE CARRIES, upper case: the domestic file's answer
   (DomesticQTH, the field PrefixSheetKey reads first), else the word as typed
   (QTHString). '' for a zone exchange. *)
function ReceivedCodeOfParse(const aExch: ContestExchange): string;
begin
   Result := UpperCase(Trim(string(aExch.DomesticQTH)));
   if Result = '' then
      begin
      Result := UpperCase(Trim(string(aExch.QTHString)));
      end;
end;

procedure TContestGagarinCup.CalculateQSOPoints(var aQso: ContestExchange);
var
   rxCty: CallString;
begin
   rxCty := aQso.QTH.CountryID;

   if aQso.QTH.Continent <> Station.MyContinent then
      begin
      aQso.QSOPoints := 4;
      end
   else if rxCty <> Station.MyCountry then
      begin
      aQso.QSOPoints := 3;
      end
   else
      begin
      aQso.QSOPoints := 2;
      end;

   if aQso.Band in [Band160, Band80] then
      begin
      aQso.QSOPoints := aQso.QSOPoints * 3;
      end;
   if aQso.Band in [Band40] then
      begin
      aQso.QSOPoints := aQso.QSOPoints * 2;
      end;
   if aQso.Band = Band2 then
      begin
      aQso.QSOPoints := 100;
      end;
   if aQso.Band = Band2304 then
      begin
      aQso.QSOPoints := 50;
      end;
   if aQso.Mode = Phone then
      begin
      aQso.QSOPoints := aQso.QSOPoints * 2;
      end;
end;

function TContestGagarinCup.GetDisplayName: string;
begin
   Result := 'Yuri Gagarin International DX Contest';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row GAGARIN-CUP: status candidate; rules
   https://gccontest.ru/en/rules-gc-2026/; rules year 2026. CANDIDATE: date
   from a calendar, not yet checked against the sponsor's rules. *)
function TContestGagarinCup.GetSchedule: string;
begin
   Result := '2026-04-11 at 12:00 UTC for 24h';
end;

function TContestGagarinCup.GetCabrilloName: string;
begin
   (* WA7BNM's Cabrillo name (WA7BNM 367), design Q127 (2026-10-22),
      following NY4I's 2026-10-19 WA7BNM renames. TR4W wrote the enum's
      spelling 'GAGARIN-CUP' (D7's blank CABName). Only the Cabrillo
      CONTEST: line (and the UDP <contestname>) moves: the stored id
      ContestTypeSA and the ADIF id keep 'GAGARIN-CUP'. TR4W reads no
      Cabrillo CONTEST: value back, so the old name needs no read alias. *)
   Result := 'GC';
end;

function TContestGagarinCup.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and
      import matches it (M1). *)
   Result := 'GAGARIN-CUP';
end;

function TContestGagarinCup.GetWA7BNMId: integer;
begin
   Result := 367;
end;

function TContestGagarinCup.GetQRZRUId: integer;
begin
   Result := 82;
end;

function TContestGagarinCup.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestGagarinCup.GetDomesticFileName: string;
begin
   Result := 'GC';
end;

function TContestGagarinCup.GetFriendlyName: string;
begin
   Result := 'Yuri Gagarin International DX Contest';
end;

function TContestGagarinCup.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := ZoneInitialExchange;
end;

function TContestGagarinCup.GetExchangeKind: ExchangeType;
begin
   Result := RSTZoneOrDomesticQTH;
end;

function TContestGagarinCup.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTZoneQTH;
end;

function TContestGagarinCup.ParseReceivedExchangeFormat(const aText: string;
                                                        aParsers: TExchangeParsers;
                                                        var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTZoneOrDomesticQTH(aText, aExch);
end;

function TContestGagarinCup.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestGagarinCup.ExchangeCarriesZone: boolean;
begin
   Result := True;
end;

function TContestGagarinCup.GetADIFSentExchange(const aMy: TMyStationExchange;
                                                const aQso: ContestExchange): string;
begin
   Result := ADIFSentRSTZoneOrState(aMy, aQso);
end;

procedure TContestGagarinCup.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.StateOrZone;
end;

function TContestGagarinCup.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                    const aQso: ContestExchange;
                                                    const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTStateOrZone(aMy, aQso, aCtx);
end;

function TContestGagarinCup.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                        const aQso: ContestExchange;
                                                        const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQTHOrZone(aMy, aQso, aCtx);
end;

function TContestGagarinCup.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand,
              cfMultByBand,
              cfVHFBandsEnabled];
end;

function TContestGagarinCup.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7b, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestGagarinCup.DescribeSession(const aStation: TStationContext;
                                             aSession: TSessionDefaults);
begin
   aSession.R150SMode := True;
   aSession.ContestName := 'Yuri Gagarin International DX Contest';
   aSession.QSOByMode := True;
   aSession.InitialExchangeOverwrite := True;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts. *)
procedure TContestGagarinCup.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.OfferIAmIn(TC_GC);
   aPrompts.AskFieldWithCommentWhenInside(TC_GAGARIN, ncfMyState);
end;

(* A PREFIX MULTIPLIER AT EVERY STATION -- M11 S3 part 2, 2026-10-14:
   the trait this class stated (`GCStation`) until the kind was deleted. *)
function TContestGagarinCup.HasPrefixMultiplier: boolean;
begin
   Result := True;
end;

(* THE RECORD'S Prefix FIELD HOLDS NOTHING -- 2026-12-16. The special-station
   multiplier is not a prefix: its key is PrefixSheetKey's (ARRL 10's
   pattern), from the received code and the mode.

   WHAT STOOD HERE: six callsigns -- RK1G, R3K, RS3A, RT3F, UP7Z, UN/RA3VM --
   SetPrefix's `GCStation` arm, a list from an earlier year. Against the 2026
   list (docs/ContestRules/Garagin/rules.txt lines 177-217) five of them are
   no special station, and RT3F, which is, earned its multiplier TWICE: once
   on this sheet by its call and once on the domestic sheet by its code CP
   (gc.dom, UsesDomesticFile). Every other 2026 station earned it once, per
   band only. *)
function TContestGagarinCup.PrefixMultiplierKey(const aQso: ContestExchange;
                                                out aKey: PrefixMultiplierString): boolean;
begin
   aKey := '';
   Result := True;
end;

(* THE SPECIAL-STATION MULTIPLIER -- rules.txt lines 174-176: "QSO with special
   stations according to the list below count as 1 point for multiplier on
   each band and each mode", while "Each ITU zone worked on each band counts
   as 1 point". The zone is per band only, and the sheet has ONE mode scope
   (Settings.Mult.ByMode, cfMultByMode) for every kind, so the mode rides in
   THIS key -- the Atlantic Canada QSO Party's pattern: the code the station
   sent (gc.dom, refused when typed otherwise) and CW, PH (phone and FM, as
   the dupe sheet files FM) or DG. The band is the sheet's (cfMultByBand).

   A PURE FUNCTION OF THE RECORD -- DomesticQTH, else DomMultQTH, and Mode --
   so live entry, the rescore and the log's reload give the same key. A code
   the session's table does not know (an imported record keeps its QTH as
   written) is no key; with no table (Station.IsDomesticQTH nil) the stored
   code is taken.

   THE COSMONAUTS' SECOND POINT (lines 214-217, R3HP CG and U4MIR CV "on each
   band and each mode scores 2 multiplier points") is MultiplierWeight's, on
   THIS key: the sheet marks CGCW once, as any key, and the mark is worth 2. *)
function TContestGagarinCup.PrefixSheetKey(const aQso: ContestExchange): PrefixMultiplierString;
var
   code: string;
   suffix: string;
begin
   Result := '';
   code := UpperCase(Trim(string(aQso.DomesticQTH)));
   if code = '' then
      begin
      code := UpperCase(Trim(string(aQso.DomMultQTH)));
      end;
   if code = '' then
      begin
      Exit;
      end;
   if Assigned(Station.IsDomesticQTH) and
      (not Station.IsDomesticQTH(code)) then
      begin
      Exit;
      end;
   case aQso.Mode of
      CW:
         begin
         suffix := 'CW';
         end;
      Phone, FM:
         begin
         suffix := 'PH';
         end;
      Digital:
         begin
         suffix := 'DG';
         end;
      else
         begin
         Exit;
         end;
      end;
   Result := PrefixMultiplierString(code + suffix);
end;

(* THE CODE COUNTS ON THE PREFIX SHEET, NOT THE DOMESTIC ONE -- 2026-12-16.
   gc.dom is the contest's domestic file (it validates the typed code), so the
   lookup fills DomMultQTH and the domestic sheet would count the code per
   band in every mode -- a second multiplier beside PrefixSheetKey's. *)
function TContestGagarinCup.CountsAsMultiplier(const aQso: ContestExchange;
                                               aKind: RemainingMultiplierType): boolean;
begin
   Result := inherited CountsAsMultiplier(aQso, aKind);
   if aKind = rmDomestic then
      begin
      Result := False;
      end;
end;

(* THE COSMONAUTS SCORE 2 MULTIPLIER POINTS -- rules.txt lines 214-217 (the
   2026 section): "QSOs made with Russian cosmonauts (Alexander Volkov, U4MIR
   and Alexander Grebionkin, R3HP) on each band and each mode scores 2
   multiplier points", their codes CG (35, R3HP) and CV (36, U4MIR). Every
   other special station counts 1 "on each band and each mode" (lines
   175-176) and an ITU zone 1 per band.

   A FUNCTION OF THE KEY ALONE, as TContestBase.MultiplierWeight requires:
   the first two characters of PrefixSheetKey's key are the code it was built
   from, so CGCW, CGPH, CGDG, CVCW, CVPH and CVDG are each worth 2, and each
   is marked once per band (cfMultByBand) -- a second QSO with the same
   cosmonaut on the same band and mode adds nothing.

   THE CALL IS NOT ASKED HERE. A weight that also tested the call would break
   the rule above: a CG from a miscopied call would mark CGCW at 1 and the
   real R3HP, later, would add nothing -- the total would depend on log order.
   The call is judged where the code is TYPED (ParseReceivedExchange, NY4I
   2026-12-16: a cosmonaut code must come from its call); a stored record is
   weighed by its key as it stands. *)
function TContestGagarinCup.MultiplierWeight(const aQso: ContestExchange;
                                             aKind: RemainingMultiplierType): integer;
var
   code: string;
begin
   Result := 1;
   if aKind <> rmPrefix then
      begin
      Exit;
      end;
   code := Copy(string(PrefixSheetKey(aQso)), 1, 2);
   if CosmonautCallOfCode(code) <> '' then
      begin
      Result := 2;
      end;
end;

(* THE ZONE MULTIPLIER -- M11 S5, 2026-10-14: the ITU zones, at every
   station. What the trait's ITUZones gave LOGDUPE's zone count and the
   zone-list readers (LOGEDIT, POSTUNIT) through the session kind until
   S5. *)
function TContestGagarinCup.ZoneMultiplierCount: integer;
begin
   Result := ITU_ZONE_MULTIPLIERS;
end;

(* IT HAS A ZONE MULTIPLIER, AT EVERY STATION -- M11 S5 part 2,
   2026-10-14: the answer the session kind gave (`kind <> NoZoneMults`)
   before the kind was deleted. *)
function TContestGagarinCup.HasZoneMultiplier: boolean;
begin
   Result := True;
end;

function TContestGagarinCup.ZoneMultiplierZones: TZoneMultiplierZones;
begin
   Result := zmzITUZones;
end;


(* THE SPECIAL-STATION CODE IS LOOKED UP IN gc.dom -- NY4I, 2026-12-16
   (field "Zone / Code"). docs/ContestRules/Garagin/rules.txt, the 2026
   section: "RS(T) plus ITU zone number. Special category stations use a
   combination of two letters for exchange", and its list of 36 -- 14
   stations, 20 Roscosmos enterprises, and the cosmonauts R3HP (CG) and U4MIR
   (CV). gc.dom holds exactly those 36 codes, `CODE = CODE` (the left side is
   the stored QTH and the multiplier key as written -- LOGDOM keeps its case --
   so it is upper case; the file had 13 codes, `kp = KP`). The callsign is NOT
   in the file: a code is taken from any call -- but the cosmonauts' two,
   which ParseReceivedExchange takes from R3HP (CG) and U4MIR (CV) only.

   So this class states the domestic file and NO SHAPE (the RDA's pattern):
   UsesDomesticFile, GetDomesticFileName 'GC', and the base's
   DomesticMultiplierFromQTH (dqaLookUpDomesticFile). Until 2026-12-16 it
   answered dqaDecided for ANY text (D7's WYSIWYGDomestic arm), so every word
   was a multiplier and gc.dom was loaded but never asked. An unlisted code
   is now refused with the standard improper-domestic-QTH message
   (LOGSTUFF.ProcessRSTAndDomesticQTHExchange, the format's letter arm). Its
   DomesticQTHReplacesDXMultiplier went with the shape: it has no DX
   multiplier. *)
function TContestGagarinCup.UsesDomesticFile: boolean;
begin
   Result := True;
end;

(* AN ITU ZONE IS 1 TO 90 -- NY4I, 2026-12-16. The format's zone arm
   (ProcessRSTAndZoneExchange, taken for a text of digits and blanks -- the
   format's own routing) limits only CQ zones, and this contest counts ITU
   zones, so 0 and 91..99 were taken. Such an entry is refused with the zone
   parser's own message. The format parses onto a COPY, so a refusal writes
   nothing to the record.

   A COSMONAUT'S CODE COMES FROM ITS CALL -- NY4I, 2026-12-16. CG is R3HP's
   and CV is U4MIR's (CosmonautCallOfCode); typed from any other call it is
   refused with SExchangeCosmonautCodeFromOtherCall. The call is the parsed
   record's (the entry's call, or the word the parse took as the call), and
   it is compared WHOLE, as the dupe sheet keys it: R3HP/P is not R3HP. No
   other code is judged by its call, and R3HP sending another code is not
   refused. ONLY TYPED ENTRY parses (LOGSTUFF.ProcessExchange): a logged
   record -- the load, the rescore, an ADIF import, Edit QSO -- is never
   refused, and its weight and key read the record as it stands. *)
function TContestGagarinCup.ParseReceivedExchange(const aText: string;
                                                  const aSession: TReceivedExchangeSession;
                                                  var aExch: ContestExchange;
                                                  out aErrorMessage: string): boolean;
var
   parsed: ContestExchange;
   index: integer;
   zoneArm: boolean;
   code: string;
   cosmonautCall: string;
begin
   parsed := aExch;
   Result := inherited ParseReceivedExchange(aText, aSession, parsed, aErrorMessage);
   if not Result then
      begin
      Exit;
      end;

   zoneArm := True;
   for index := 1 to Length(aText) do
      begin
      if (aText[index] <> ' ') and
         ((aText[index] < '0') or (aText[index] > '9')) then
         begin
         zoneArm := False;
         Break;
         end;
      end;

   if zoneArm and
      ((parsed.Zone < 1) or (parsed.Zone > GAGARIN_HIGHEST_ITU_ZONE)) then
      begin
      Result := False;
      aErrorMessage := TC_IMPROPERZONENUMBER;
      Exit;
      end;

   if not zoneArm then
      begin
      code := ReceivedCodeOfParse(parsed);
      cosmonautCall := CosmonautCallOfCode(code);
      if (cosmonautCall <> '') and
         (UpperCase(Trim(string(parsed.Callsign))) <> cosmonautCall) then
         begin
         Result := False;
         RefuseReceivedWord(aSession, code,
                            UnicodeFormat(SExchangeCosmonautCodeFromOtherCall,
                                          [code, cosmonautCall]),
                            aErrorMessage);
         Exit;
         end;
      end;

   aExch := parsed;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never derived). *)
function TContestGagarinCup.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColZoneMult,
                                         logColPrefixMult,
                                         logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestGagarinCup.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode; the contest states it.
   blank: Several modes; no sponsor rules on file, so the operator picks. *)
function TContestGagarinCup.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(GAGARINCUP, TContestGagarinCup);

end.
