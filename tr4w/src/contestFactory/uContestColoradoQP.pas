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

(* COLORADO QSO PARTY.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: 'colorado_cty';  WA7BNM: 431;  QRZRUID: 0;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: DomesticFile;  P: 12;  AE: NameAndDomesticOrDXQTHExchange;
   XM: NoDXMults;  QP: TwoPointsPerQSO;  ADIFName: 'CO-QSO-PARTY';
   CABName: 'COQP';  CountyLineAllowed: True;
   FriendlyName: 'Colorado QSO Party'

  (AE is no longer the class's answer -- EXCHANGE, below.)

  ---------------------------------------------------------------------------
  THE 2026 RULES, CHECKED AGAINST THE SPONSOR (2026-12-20). The text is
  docs/ContestRules/QSOParties/Colorado/CO-QSO-PARTY-Rules.txt (revised by
  the sponsor August 24, 2026). Until then this class was D7's row.

  EXCHANGE -- "Colorado stations send RST plus the 3-character Colorado
    county abbreviation. Stations outside Colorado send RST plus their State,
    Canadian Province or Territory, or "DX" 2-character abbreviation." No name
    and no serial. The row's NameAndDomesticOrDXQTH asked for a name instead
    of the report. It is RSTDomesticQTHExchange now, as the Ohio QSO Party's,
    whose multipliers are the same: a DX station's "DX" is looked up in the
    file (colorado.dom's Dx entry). The received fields are the RST and the
    QTH, with no serial, as the New Jersey QSO Party's.

    A LOG MADE BEFORE THIS holds a name and, for a DX station, a QTHString
    and no DomesticQTH. It opens as it is. Its Cabrillo and ADIF are written in
    today's exchange: the name is not in either, and the received column of a
    QSO with no DomesticQTH is DX (CabrilloReceivedRSTDomesticQTHOrDX; the
    helper Ohio uses would leave that column blank).

  BANDS -- "80, 40, 20, 15, 10, 6, and 2 meters." No 160 m, no WARC.
    UsesBand; cfVHFBandsEnabled so 6 m and 2 m can be reached.

  MODES -- "CW and Phone (SSB, AM, FM). Digital modes are not permitted."
    UsesMode: a digital QSO is an automatic X-QSO.

  POINTS -- "Two points are awarded for each valid QSO between a Colorado
    station and any other station."

  MULTIPLIERS -- "Multipliers are per mode, not per band" (cfMultByMode).
    In Colorado: "each Colorado county, U.S. state, Canadian province or
    territory, and one DX multiplier if any DX station is worked". Outside:
    "each Colorado county worked". "The District of Columbia counts as
    Maryland" (colorado.dom's Dc > Md, as Indiana's). "The States of Alaska
    and Hawaii shall count only as state multipliers"; "Neither the USA nor
    Canada counts as DX". The DX multiplier is the file's one Dx entry, so
    HasDXMultiplier stays False.

    THE RULES DO NOT SAY WHETHER COLORADO IS A STATE FOR A COLORADO STATION,
    and nothing here decides it. "Maximum multipliers per mode: 128" is 64
    counties, 50 states, 13 provinces and territories and 1 DX, so it counts
    CO, which the file has always held; but a Colorado station sends its
    county, never CO, so a correct exchange cannot earn it.

  SCORE -- points x multipliers, both modes combined into one total (the
    base's).

  "QSOs must include at least one Colorado station" is the party base's
    host-area rule. "Duplicate QSOs (i.e., same call, band, mode, and Colorado
    county)" is its dupe key.

  COUNTY LINES -- "Two or more counties may be claimed ... (for example,
    ELP/TEL, BEN/KIO/PRO where more counties meet) ... each county is logged
    as its own entry and counts as a separate QSO". NO MAXIMUM IS STATED:
    looked up 2026-12-20, so the party base's CountyLineCountiesUnlimited is
    the sponsor's answer and no longer "not looked up yet".

  SELF-SPOTTING -- "Spotting and assisted operation, including self-spotting,
    are permitted." AllowsSelfSpotting.

  NOT BUILT -- THE MOBILE AND PORTABLE BONUS, issue #133: "Colorado Mobile and
    Portable stations shall receive a 500-point bonus for each Colorado county
    activated, with at least 15 QSOs per county required to earn the bonus",
    added after multiplying. It needs the entrant's station category and the
    county each QSO was sent from in scoring. Until #133 the score is points
    x multipliers only.

  NOT REPRESENTABLE, CONDUCT RULES ONLY -- one transmitter on the air at a
    time; no cross-mode, cross-band, repeater or satellite QSOs; the
    county-line distances. Nothing built.
  ---------------------------------------------------------------------------

  THE ROW'S Email AND DF WERE SWAPPED, AND ARE CORRECTED -- in the row and here
  together, 2026-10-01 (M2, inventory defect #5). Email held 'colorado_cty',
  a domestic file name, and DF was empty, where every other state party names
  its <state>_cty county file in DF. It came from D7: C:\TR4W VC.pas carries
  the same Email: 'colorado_cty' with DF: nil, so it was never a port
  regression.

  IT WAS INERT UNTIL M2 AND WOULD NOT HAVE STAYED SO. FCONTEST took a party's
  files from QSOParties[P] and never asked DF, so the empty name cost nothing
  -- but the in-state test read DF, and once M2 made that test work (defect
  #1) and set-up began asking the contest for its county file, an empty DF
  would have left Colorado the one party whose stations could never be in
  state. The sponsor's submission address is not known here, so Email is
  blank, as it is for most parties (the 2026 rules take logs by web upload and
  give no address).
 *)
unit uContestColoradoQP;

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
   TContestColoradoQP = class(TContestStateQSOPartyBase)
   protected
      (* PROTECTED, MATCHING THE BASE -- a class body with no visibility
         section defaults to public, which would make both X.HostState and
         X.GetHostState callable. Callers use the property; descendants
         override the getter. *)
      function GetDisplayName: string; override;
      function GetSchedule: string; override;

      (* THE STATE WHOSE COUNTIES THIS CONTEST'S EXCHANGE NAMES.

         Stated, not derived. The inherited getter would reach ContestsArray's
         P index and arrive at the same 'CO' -- but the base makes it abstract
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
      function GetInStateDomesticFileName: string; override;
      function GetFlags: TContestFlags; override;
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
   public
      (* 80 to 10 m without WARC, 6 m and 2 m; CW and phone -- the header. *)
      function UsesBand(aBand: BandType): boolean; override;
      function UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean; override;
      (* SEVERAL COUNTIES FROM ONE ENTRY -- the RSTDomesticQTH shape's rule
         (M11 S7), and the sponsor's county lines: ELP/TEL. *)
      function LogsSeveralQTHsFromOneEntry: boolean; override;
      (* LogCfg's default CQ exchange -- see TContestBase.CQExchangeDefault. *)
      function CQExchangeDefault(const aStation: TStationContext): string; override;
      (* SELF-SPOTTING IS PERMITTED -- the header. See
         TContestBase.AllowsSelfSpotting. *)
      function AllowsSelfSpotting: boolean; override;
      function SelfSpotMinimumMinutes: integer; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesDomesticQTH: boolean; override;
   public
      (* WHAT THE CALL HISTORY FILE PREFILLS --
         THE COUNTY OR STATE -- the site file QSOP_CO carries Call, Exch1, UserText
         (read 2026-11-20): the QTH the station sent. This party remembers the
         QTH alone (its received fields carry no name). 101 of 101 non-state
         rows are county keys of its own county file.
         See TContestBase.CallHistoryFields. *)
      function CallHistoryFields: TCallHistoryFields; override;

      (* THE SITE'S FILE STEM. See TContestBase.CallHistorySiteName. *)
      function CallHistorySiteName: string; override;
   public
      (* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns. *)
      function LogColumns: TLogColumnSet; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
      (* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
         TContestBase.DefaultCategoryMode. *)
      function DefaultCategoryMode: tCategoryMode; override;
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   uContestFixedPoints,   (* FixedModePoints *)
   uContestRegistry;

function TContestColoradoQP.GetDisplayName: string;
begin
   Result := 'Colorado QSO Party';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row COLORADO QSO PARTY: status verified; rules
   https://coloradoqsoparty.org/getting-started/rules/; rules year 2026.
   Checked against the saved 2026 rules (2026-12-20): "the second Saturday in
   September each year", "14:00 UTC Saturday through 03:59 UTC Sunday". *)
function TContestColoradoQP.GetSchedule: string;
begin
   Result := '2nd Saturday of September at 14:00 UTC for 14h';
end;

function TContestColoradoQP.GetHostState: string;
begin
   Result := 'CO';
end;

function TContestColoradoQP.GetCabrilloName: string;
begin
   Result := 'COQP';
end;

function TContestColoradoQP.GetADIFContestId: string;
begin
   Result := 'CO-QSO-PARTY';
end;

function TContestColoradoQP.GetWA7BNMId: integer;
begin
   Result := 431;
end;

function TContestColoradoQP.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestColoradoQP.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestColoradoQP.GetDomesticFileName: string;
begin
   Result := 'colorado_cty';
end;

function TContestColoradoQP.GetFriendlyName: string;
begin
   Result := 'Colorado QSO Party';
end;

function TContestColoradoQP.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestColoradoQP.GetExchangeKind: ExchangeType;
begin
   (* "Colorado stations send RST plus the 3-character Colorado county
      abbreviation" -- no name, no serial. *)
   Result := RSTDomesticQTHExchange;
end;

function TContestColoradoQP.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQTH;
end;

function TContestColoradoQP.ParseReceivedExchangeFormat(const aText: string;
                                                        aParsers: TExchangeParsers;
                                                        var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTDomesticQTH(aText, aExch);
end;

procedure TContestColoradoQP.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteRSTStateOrQSONumber;
end;

function TContestColoradoQP.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestColoradoQP.GetADIFSentExchange(const aMy: TMyStationExchange;
                                                const aQso: ContestExchange): string;
begin
   (* A DX entrant sends "DX". *)
   Result := ADIFSentRSTStateOrDX(aMy, aQso);
end;

procedure TContestColoradoQP.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.StateOrDX;
end;

function TContestColoradoQP.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                    const aQso: ContestExchange;
                                                    const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTStateOrDX(aMy, aQso, aCtx);
end;

function TContestColoradoQP.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                        const aQso: ContestExchange;
                                                        const aCtx: TCabrilloQSOContext): string;
begin
   (* Not Ohio's CabrilloReceivedRSTQTHDX: a DX QSO of a log made with the name
      exchange has a QTHString and no DomesticQTH, and that helper would leave
      its column blank -- the header. *)
   Result := CabrilloReceivedRSTDomesticQTHOrDX(aMy, aQso, aCtx);
end;

function TContestColoradoQP.GetInStateDomesticFileName: string;
begin
   Result := 'colorado';
end;

function TContestColoradoQP.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfQSOByMode, cfMultByMode, cfVHFBandsEnabled];
end;

(* "80, 40, 20, 15, 10, 6, and 2 meters." *)
function TContestColoradoQP.UsesBand(aBand: BandType): boolean;
begin
   Result := aBand in [Band80, Band40, Band20, Band15, Band10, Band6, Band2];
end;

(* "CW and Phone (SSB, AM, FM). Digital modes are not permitted." Any submode
   of CW, Phone or FM is credited and no submode of Digital is. An identity
   fact: no station is asked. *)
function TContestColoradoQP.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   Result := aMode in [CW, Phone, FM];
end;

function TContestColoradoQP.LogsSeveralQTHsFromOneEntry: boolean;
begin
   Result := True;
end;

(* "5NN <county or state>", and DX for a station with neither. *)
function TContestColoradoQP.CQExchangeDefault(const aStation: TStationContext): string;
var
   my: TMyStationExchange;
begin
   my := Default(TMyStationExchange);
   my.MyState := aStation.MyState;
   Result := ' 5NN ' + SentStateOrDX(my);
end;

(* "Spotting and assisted operation, including self-spotting, are permitted." *)
function TContestColoradoQP.AllowsSelfSpotting: boolean;
begin
   Result := True;
end;

(* TEN MINUTES IS NOT THE SPONSOR'S NUMBER: the rules state no interval. It is
   the community minimum NY4I gave for issue 188, as Sweepstakes states it
   (TContestARRLSSBase.SelfSpotMinimumMinutes). *)
function TContestColoradoQP.SelfSpotMinimumMinutes: integer;
begin
   Result := 10;
end;

(* TWO POINTS FOR CW AND PHONE: "Two points are awarded for each valid QSO
   between a Colorado station and any other station." The third number
   is FM's: FixedModePoints does not fold FM into Phone. Digital never reaches
   here -- UsesMode refuses it. *)
procedure TContestColoradoQP.CalculateQSOPoints(var aQso: ContestExchange);
begin
   aQso.QSOPoints := FixedModePoints(aQso.Mode, 2, 2, 2);
end;

function TContestColoradoQP.CallHistoryFields: TCallHistoryFields;
begin
   Result := CallHistoryFieldList([chfExch1]);
end;

function TContestColoradoQP.CallHistorySiteName: string;
begin
   Result := 'QSOP_CO';
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never a default): the county, state, province or DX. *)
function TContestColoradoQP.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestColoradoQP.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode. Blank: "CW, Phone, or Mixed" are each a
   category, so the operator picks. *)
function TContestColoradoQP.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(COLORADOQSOPARTY, TContestColoradoQP);

end.
