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

(* CALIFORNIA QSO PARTY.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: 'california_cty';  WA7BNM: 140;  QRZRUID: 0;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: DomesticFile;  P: 6;  AE: QSONumberDomesticOrDXQTHExchange;
   XM: NoDXMults;  QP: ThreePointsPerQSO;  ADIFName: 'CA-QSO-PARTY';  CABName: '';
   CountyLineAllowed: True;  FriendlyName: 'California QSO Party'

  ITS FORMER ADIF ID IS 'CALIFORNIA QSO PARTY'. The ADIF id was blank until
  2026-09-29, and while it was, ADIF export fell back to the enum's spelling
  -- so every file exported before then carries CONTEST_ID 'CALIFORNIA QSO
  PARTY'. Import accepts it, export never writes it: NY4I, "Yes support old
  spellings."

  FOUR COUNTIES, AND THE NUMBER IS THE SPONSOR'S RATHER THAN A GUESS. NY4I,
  2026-09-29: "4 since that is the intersection of 4 counties with common 90
  degree angle borders." A four-county junction is the most counties that can
  physically meet at a point, and CQP lets a station on one claim all four.

  IT IS THE LARGEST OF THE THREE ANSWERS THAT EXIST SO FAR -- Michigan none,
  Florida two, California four -- which is precisely why the rule is a COUNT on
  the base and not a boolean. A flag can express only the first distinction and
  the wrong answer would read as a legal one.

  ---------------------------------------------------------------------------
  THE 2026 RULES, CHECKED AGAINST THE SPONSOR (#88, 2026-10-26). The text is
  docs/ContestRules/QSOParties/California/CA-QSO-PARTY-Rules.txt.

  POINTS -- "Each complete non-duplicate Phone contact is worth 3 points.
    **NEW IN 2026**"; "Each complete non-duplicate CW contact is worth 3
    points." FM is phone.

  MODES -- "MODES: CW, Phone". A digital QSO is an automatic X-QSO
    (UsesMode); CalculateQSOPoints never sees one.

  BANDS -- "BANDS: 160, 80, 40, 20, 15, and 10 meters". UsesBand.

  THE MULTIPLIER CAP -- "California Stations: Maximum of 58 Scored
    Multipliers out of 63 Total Multipliers"; "The final score is the total
    number of QSO Points multiplied by the total number of scored
    multipliers (58 maximum)." CombineWithMultipliers caps the sum. An
    entrant outside California counts the 58 counties, so the cap never
    bites there.

  A DX STATION'S LOCATION -- "QSO number and 2-letter State, Canadian
    province/territory, or "DX"" (line 94). NY4I, 2026-12-23 (issue 481): DX, a
    country prefix or nothing is taken, nothing meaning DX; another word is
    refused (ParseReceivedExchange). The log line says DX for all three. *)
unit uContestCaliforniaQP;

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
   TContestCaliforniaQP = class(TContestStateQSOPartyBase)
   protected
      (* PROTECTED, MATCHING THE BASE -- a class body with no visibility
         section defaults to public, which would make both X.HostState and
         X.GetHostState callable. Callers use the property; descendants
         override the getter. *)
      function GetDisplayName: string; override;
      function GetSchedule: string; override;

      (* THE STATE WHOSE COUNTIES THIS CONTEST'S EXCHANGE NAMES.

         Stated, not derived. The inherited getter would reach ContestsArray's
         P index and arrive at the same 'CA' -- but the base makes it abstract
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
      function GetFormerADIFContestIds: TContestIdList; override;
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

      (* STATED AT M10 S5, transcribed from the rows the base read until
         then (ContestsArray, QSOParties, ContestsBooleanArray). The
         flags: see TContestBase.GetFlags. *)
      function GetInStateDomesticFileName: string; override;
      function GetFlags: TContestFlags; override;

      (* The county-line maximum, from the sponsor -- see the header. *)
      function GetCountyLineCountiesMax: integer; override;
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;

      (* Points times the multipliers, at most 58 of them -- the header. *)
      function CombineWithMultipliers(const aTotals: TScoreTotals): longint; override;
   public
      (* 160, 80, 40, 20, 15 and 10 m -- the header. *)
      function UsesBand(aBand: BandType): boolean; override;

      (* CW and phone (FM is phone); no digital -- the header. *)
      function UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean; override;
   public
      (* The received column -- see the implementation. *)
      function GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                           const aQso: ContestExchange;
                                           const aCtx: TCabrilloQSOContext): string; override;
   public
      (* WHAT A CALIFORNIA ENTRANT TAKES FROM A DX STATION -- the header. *)
      function ParseReceivedExchange(const aText: string;
                                     const aSession: TReceivedExchangeSession;
                                     var aExch: ContestExchange;
                                     out aErrorMessage: string): boolean; override;
   public
      (* SET-UP -- see TContestBase.DescribeSession. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
      (* LogCfg's default CQ exchange -- see TContestBase.CQExchangeDefault. *)
      function CQExchangeDefault(const aStation: TStationContext): string; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesDomesticQTH: boolean; override;
      function PerQSOExchangeLeadsWithSerial: boolean; override;
   public
      (* WHAT THE CALL HISTORY FILE PREFILLS --
         THE COUNTY OR STATE -- the site file QSOP_CA carries Call, Exch1, UserText
         (read 2026-11-20): the QTH the station sent (a county code, a state
         or a DX prefix). This party remembers the QTH alone (its received
         fields carry no name). 738 of 738 non-state rows are county keys of its
         own county file; the rest are DX prefixes and a few spellings it lacks.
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
   SysUtils,
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   uAppStrings,     (* SExchangeDXSendsDXOrPrefix *)
   uContestRegistry;

const
   (* "Maximum of 58 Scored Multipliers out of 63 Total Multipliers" -- the
      sponsor's MULTIPLIERS section, and its SCORE: "the total number of
      scored multipliers (58 maximum)". *)
   CQP_MAXIMUM_SCORED_MULTIPLIERS = 58;

(* THE RECEIVED COUNTY IS THE QSO'S OWN QTHString, OR 'DX' -- M4, 2026-10-01.

   PostUnit's Cabrillo writer carried this as `if Contest in [CALQSOPARTY]`:
   whatever his-QTH the exporter had chosen, California's column took the
   QSO's QTHString, and 'DX' when the QSO earned no domestic multiplier
   (DomMultQTH empty) -- an out-of-state or DX station. That is California's
   rule about its own column, so it is stated here and the shared helper
   (uCabrilloExchange) still lays out the line.

   The writer also set the record's DomMultQTH to 'DX' while doing it. Nothing
   downstream read that -- the arm reads only the his-QTH, and the next record
   replaces the whole exchange -- so the copy is not made. *)
function TContestCaliforniaQP.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                          const aQso: ContestExchange;
                                                          const aCtx: TCabrilloQSOContext): string;
var
   ctx: TCabrilloQSOContext;
begin
   ctx := aCtx;
   ctx.HisQTH := string(aQso.QTHString);
   if aQso.DomMultQTH = '' then
      begin
      ctx.HisQTH := 'DX';
      end;
   Result := CabrilloReceivedQSONumberQTH(aMy, aQso, ctx);
end;

function TContestCaliforniaQP.GetDisplayName: string;
begin
   Result := 'California QSO Party';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row CALIFORNIA QSO PARTY: status verified; rules https://www.cqp.org/;
   rules year 2026. *)
function TContestCaliforniaQP.GetSchedule: string;
begin
   Result := '1st full weekend of October at 16:00 UTC for 30h';
end;

function TContestCaliforniaQP.GetHostState: string;
begin
   Result := 'CA';
end;

function TContestCaliforniaQP.GetCabrilloName: string;
begin
   (* WA7BNM's Cabrillo name (WA7BNM 140), NY4I 2026-10-19: "do the
      cabrillo renames". TR4W wrote 'CALIFORNIA QSO PARTY', which the
      sponsor's log robot accepted neither as the name nor as an alias
      (docs/UDC_CROSSWALK_FINDINGS.md). Only the Cabrillo CONTEST: line
      (and the UDP <contestname>) moves: the id, the ADIF id and the
      display names are their own literals. TR4W reads no Cabrillo
      CONTEST: value back, so the old name needs no read alias. *)
   Result := 'CA-QSO-PARTY';
end;

function TContestCaliforniaQP.GetADIFContestId: string;
begin
   (* STATED, NOT LEFT BLANK. The row held '' until 2026-09-29; ADIF 3.1.7
      defines CA-QSO-PARTY and NY4I had VC.pas corrected.

      ADIFName IS WHAT ADIF EXPORT WRITES AS CONTEST_ID (NY4I, who wrote
      that code), and it is also what import matches on. A BLANK IS NOT
      'no id' -- export falls back to the contest's quoted name -- so a
      blank row still produced a CONTEST_ID, just not the standard one.
      Stating it means the exported file now carries the ADIF identifier
      a sponsor's robot expects, and the class cannot drift from it. *)
   Result := 'CA-QSO-PARTY';
end;

function TContestCaliforniaQP.GetFormerADIFContestIds: TContestIdList;
begin
   (* What ADIF export wrote while the row's ADIFName was blank: the enum's
      spelling. See the unit header. *)
   Result := ContestIdList(['CALIFORNIA QSO PARTY']);
end;

function TContestCaliforniaQP.GetWA7BNMId: integer;
begin
   Result := 140;
end;

function TContestCaliforniaQP.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestCaliforniaQP.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestCaliforniaQP.GetDomesticFileName: string;
begin
   Result := 'california_cty';
end;

function TContestCaliforniaQP.GetFriendlyName: string;
begin
   Result := 'California QSO Party';
end;

function TContestCaliforniaQP.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestCaliforniaQP.GetExchangeKind: ExchangeType;
begin
   Result := QSONumberDomesticOrDXQTHExchange;
end;

(* THE NUMBER AND THE QTH AT EVERY STATION -- M11 S9a. DescribeSession
   chooses between QSONumberDomesticOrDXQTH (in state) and
   QSONumberDomesticQTH (outside), and both carry this one field set, so no
   station test is needed here. *)
function TContestCaliforniaQP.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsQSONumberQTH;
end;

function TContestCaliforniaQP.ParseReceivedExchangeFormat(const aText: string;
                                                          aParsers: TExchangeParsers;
                                                          var aExch: ContestExchange): boolean;
begin
   if Station.InHostState then
      begin
      Result := aParsers.ParseQSONumberDomesticOrDXQTH(aText, aExch);
      end
   else
      begin
      Result := aParsers.ParseQSONumberDomesticQTH(aText, aExch);
      end;
end;

(* The word is read from the typed text: for a DX call the engine's parser
   keeps the number and puts the call's country in QTHString. *)
function TContestCaliforniaQP.ParseReceivedExchange(const aText: string;
                                                    const aSession: TReceivedExchangeSession;
                                                    var aExch: ContestExchange;
                                                    out aErrorMessage: string): boolean;
var
   word: string;
begin
   Result := inherited ParseReceivedExchange(aText, aSession, aExch, aErrorMessage);
   if Result                                                     and
      Station.InHostState                                        and
      IsDXStation(string(aExch.Callsign), aExch.QTH.CountryID)   and
      (not DXStationSentDXOrPrefix(aText, aSession, aExch))      then
      begin
      Result := False;
      word := TypedLocationWord(aText);
      RefuseReceivedWord(aSession, word,
                         UnicodeFormat(SExchangeDXSendsDXOrPrefix, [word]), aErrorMessage);
      end;
end;

function TContestCaliforniaQP.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestCaliforniaQP.PerQSOExchangeLeadsWithSerial: boolean;
begin
   Result := True;
end;

function TContestCaliforniaQP.GetADIFSentExchange(const aMy: TMyStationExchange;
                                                  const aQso: ContestExchange): string;
var
   sent: TMyStationExchange;
begin
   (* "Stations outside of California send QSO number and 2-letter State,
      Canadian province/territory, or "DX"": a DX entrant has no state, so
      the helper is handed DX in its place (2026-11-20 audit). *)
   sent := aMy;
   sent.MyState := SentStateOrDX(aMy);
   Result := ADIFSentQSONumberThenState(sent, aQso);
end;

procedure TContestCaliforniaQP.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.Serial;
   aSent.StateOrDX;
end;

function TContestCaliforniaQP.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                      const aQso: ContestExchange;
                                                      const aCtx: TCabrilloQSOContext): string;
var
   sent: TMyStationExchange;
begin
   (* A DX entrant sends DX -- see GetADIFSentExchange. *)
   sent := aMy;
   sent.MyState := SentStateOrDX(aMy);
   Result := CabrilloSentQSONumberState(sent, aQso, aCtx);
end;

function TContestCaliforniaQP.GetInStateDomesticFileName: string;
begin
   Result := 'california';
end;

function TContestCaliforniaQP.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfQSOByMode];
end;

function TContestCaliforniaQP.GetCountyLineCountiesMax: integer;
begin
   Result := 4;
end;

(* CW 3, PHONE 3 -- the header. FM is phone. A digital QSO never reaches
   here (UsesMode), nor an off-band one (UsesBand), nor a station an
   out-of-state entrant may not credit (CreditsWorkedStation). Both and
   NoMode are not modes a contact is made in. *)
procedure TContestCaliforniaQP.CalculateQSOPoints(var aQso: ContestExchange);
begin
   case aQso.Mode of
      CW:
         begin
         aQso.QSOPoints := 3;
         end;
      Phone, FM:
         begin
         aQso.QSOPoints := 3;
         end;
      else
         begin
         aQso.QSOPoints := 0;
         end;
      end;
end;

function TContestCaliforniaQP.CombineWithMultipliers(const aTotals: TScoreTotals): longint;
var
   multipliers: longint;
begin
   multipliers := SummedMultipliers(aTotals);
   if multipliers > CQP_MAXIMUM_SCORED_MULTIPLIERS then
      begin
      multipliers := CQP_MAXIMUM_SCORED_MULTIPLIERS;
      end;
   Result := ContestPoints(aTotals) * multipliers;
end;

function TContestCaliforniaQP.UsesBand(aBand: BandType): boolean;
begin
   Result := aBand in [Band160, Band80, Band40, Band20, Band15, Band10];
end;

(* "MODES: CW, Phone". Any submode of CW, Phone or FM is credited -- eNoMode
   and eData included, as the contract asks -- and no submode of Digital
   is. An identity fact: no station is asked. *)
function TContestCaliforniaQP.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   Result := aMode in [CW, Phone, FM];
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7a, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestCaliforniaQP.DescribeSession(const aStation: TStationContext;
                                               aSession: TSessionDefaults);
begin
   (* BOTH SIDES OF THE STATE LINE, STATED (inventory D8). *)
   if aStation.InHostState then
      begin
      aSession.Exchange := QSONumberDomesticOrDXQTHExchange;
      end
   else
      begin
      aSession.Exchange := QSONumberDomesticQTHExchange;
      end;
end;

(* THE CQ EXCHANGE THIS CONTEST OFFERS WHEN THE OPERATOR HAS NONE --
   LogCfg.tSetupExchangeNumbers' arm for it, moved here at M7a. See
   TContestBase.CQExchangeDefault. *)
function TContestCaliforniaQP.CQExchangeDefault(const aStation: TStationContext): string;
begin
   Result := ' # ' + aStation.MyState;
   if Trim(aStation.MyState) = '' then
      begin
      (* A DX entrant sends DX, not a bare serial number. *)
      Result := ' # DX';
      end;
end;

function TContestCaliforniaQP.CallHistoryFields: TCallHistoryFields;
begin
   Result := CallHistoryFieldList([chfExch1]);
end;

function TContestCaliforniaQP.CallHistorySiteName: string;
begin
   Result := 'QSOP_CA';
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never a default): the serial and the county, state or province. *)
function TContestCaliforniaQP.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestCaliforniaQP.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode. Blank: CW and phone (FM) are credited; the entrant picks the category. *)
function TContestCaliforniaQP.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(CALQSOPARTY, TContestCaliforniaQP);

end.
