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

(* THE RSGB ISLANDS ON THE AIR CONTEST.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: '';  WA7BNM: 75;  QRZRUID: 29;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: IOTADomestic;  P: 0;  AE: RSTQSONumberAndPossibleDomesticQTHExchange;
   XM: NoDXMults;  QP: IOTAQSOPointMethod;  ADIFName: '';
   CABName: '';  FriendlyName: 'RSGB IOTA Contest'

  Blank ADIFName and CABName are the enum's spelling, 'RSGB-IOTA'.

  WHY IT HAS A CLASS NOW. M4 (2026-10-01) made every contest format its own
  export, and this contest's rule was a `Contest = IOTA` test inside a shared
  exporter -- which the base may never contain. A class to hold that rule
  needed the whole row and the scoring arm with it, because registering a
  class makes the class this contest's scorer too. Both are transcribed
  exactly; Test_MovedRowValuesStillMatchTheArray holds the row, and the
  contest matrix the scoring and the export -- every line of its record
  but `contest.class` is unchanged, which is the proof. EXCHANGE PARSING
  (M5b) and set-up (M7a) have moved since.

  SCORING IS IOTAQSOPointMethod. A station that states no MY STATE (no
  island): 15 for an island QSO, 2 otherwise. An island station: 15 for a
  DIFFERENT island, 5 for its own island or a non-island station. The arm
  computes the island station's answer twice -- once only when MY STATE holds
  a '-', then again unconditionally -- and the second always wins; the first
  gives the same answer wherever it applies, so the rule is stated once here.
  DomesticQTH is the worked island, the corrected reference (AF1 -> AF-001).

  TWO EXPORT RULES WERE `Contest = IOTA` TESTS. Cabrillo: a QSO with no
  island gets '------' in the received QTH column (this class sets it; the
  shared RSTQSONumberAndPossibleDomesticQTHExchange arm lays out the line).
  ADIF: the worked island goes to the IOTA tag. Import does not read IOTA
  back yet (uADIF has the tag name and no arm) -- M5's. *)
unit uContestRSGBIOTA;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestRSGBIOTA = class(TContestBase)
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
      (* WHAT WE SEND, IN ORDER -- see TSentExchange. *)
      procedure DescribeSentExchange(aSent: TSentExchange); override;
      function GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                       const aQso: ContestExchange;
                                       const aCtx: TCabrilloQSOContext): string; override;

      (* Its yes/no facts -- see TContestBase.GetFlags (M10 S5). *)
      function GetFlags: TContestFlags; override;
      function GetIsUSQSOParty: boolean; override;
      (* THE CONTEST'S OWN RULE -- see the header. Protected, as on
         TContestBase: ScoreQSO is the one public scoring entry. *)
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
   public
      function GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                           const aQso: ContestExchange;
                                           const aCtx: TCabrilloQSOContext): string; override;
      function EmitADIFContestFields(const aQso: ContestExchange): string; override;
      procedure ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                const aSession: TADIFImportSession;
                                var aExch: ContestExchange); override;
   public
      (* LogCfg's default CQ exchange -- see TContestBase.CQExchangeDefault. *)
      function CQExchangeDefault(const aStation: TStationContext): string; override;
   public
      (* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's, moved here at
         M9a. See TContestBase.DescribeNewContestPrompts. *)
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
      (* SET-UP -- see TContestBase.DescribeSession. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
   public
      (* THE DOMESTIC QTH -- see TContestBase.DomesticMultiplierFromQTH
         (M11 S6). *)
      function DomesticMultiplierFromQTH(const aText: Str20;
                                         var aMultiplier: Str10;
                                         var aQTH: Str10;
                                         var aFound: boolean): TDomesticQTHAnswer; override;
      (* THE NEED-MULTIPLIER HINT -- see
         TContestBase.DomesticMultiplierHint (M11 S6). *)
      function DomesticMultiplierHint(const aText: Str14): string; override;
   public
      (* DOES IT HAVE A DOMESTIC MULTIPLIER AT THIS STATION? -- see
         TContestBase.HasDomesticMultiplier (M11 S6 part 2). *)
      function HasDomesticMultiplier: boolean; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesDomesticQTH: boolean; override;
   public
      (* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns
         (2026-12-15). *)
      function LogColumns: TLogColumnSet; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
      (* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
         TContestBase.DefaultCategoryMode (2026-12-15). *)
      function DefaultCategoryMode: tCategoryMode; override;
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   (* GetContinentFromString, StringIsAllNumbers, UpperCase -- the IOTA
      arm's own three (M11 S6). *)
   utils_text,
   SysUtils, uContestRegistry,
   (* EmitADIFField -- the tag spellings are ADIF's. *)
   uADIF,
   uTR4WStrings;

procedure TContestRSGBIOTA.CalculateQSOPoints(var aQso: ContestExchange);
begin
   if Station.MyState = '' then
      begin
      if aQso.DomesticQTH <> '' then
         begin
         aQso.QSOPoints := 15;
         end
      else
         begin
         aQso.QSOPoints := 2;
         end;
      Exit;
      end;

   if (aQso.DomesticQTH <> '')                                and
      (Station.MyState <> string(aQso.DomesticQTH)) then
      begin
      aQso.QSOPoints := 15;
      end
   else
      begin
      aQso.QSOPoints := 5;
      end;
end;

function TContestRSGBIOTA.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                      const aQso: ContestExchange;
                                                      const aCtx: TCabrilloQSOContext): string;
var
   ctx: TCabrilloQSOContext;
begin
   ctx := aCtx;
   if ctx.HisQTH = '' then
      begin
      ctx.HisQTH := '------';
      end;
   Result := CabrilloReceivedRSTQSONumberQTH(aMy, aQso, ctx);
end;

(* THE WORKED ISLAND, as its corrected reference. *)
function TContestRSGBIOTA.EmitADIFContestFields(const aQso: ContestExchange): string;
begin
   Result := '';
   if IsADIFIOTARef(string(aQso.DomesticQTH)) then
      begin
      Result := EmitADIFField('IOTA', string(aQso.DomesticQTH));
      end;
end;

function TContestRSGBIOTA.GetDisplayName: string;
begin
   Result := 'RSGB IOTA Contest';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row RSGB-IOTA: status candidate; rules
   https://www.rsgbcc.org/hf/rules/2026/riota.shtml; rules year 2026/2027.
   CANDIDATE: date from a calendar, not yet checked against the sponsor's
   rules. *)
function TContestRSGBIOTA.GetSchedule: string;
begin
   Result := '4th Saturday of July at 12:00 UTC for 24h';
end;

function TContestRSGBIOTA.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it resolves
      to. *)
   Result := 'RSGB-IOTA';
end;

function TContestRSGBIOTA.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and
      import matches it (M1). *)
   Result := 'RSGB-IOTA';
end;

function TContestRSGBIOTA.GetWA7BNMId: integer;
begin
   Result := 75;
end;

function TContestRSGBIOTA.GetQRZRUId: integer;
begin
   Result := 29;
end;

function TContestRSGBIOTA.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestRSGBIOTA.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestRSGBIOTA.GetFriendlyName: string;
begin
   Result := 'RSGB IOTA Contest';
end;

function TContestRSGBIOTA.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestRSGBIOTA.GetExchangeKind: ExchangeType;
begin
   Result := RSTQSONumberAndPossibleDomesticQTHExchange;
end;

function TContestRSGBIOTA.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQSONumberQTH;
end;

function TContestRSGBIOTA.ParseReceivedExchangeFormat(const aText: string;
                                                      aParsers: TExchangeParsers;
                                                      var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTQSONumberAndPossibleDomesticQTH(aText, aExch);
end;

function TContestRSGBIOTA.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

procedure TContestRSGBIOTA.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.Serial;
   aSent.State;
end;

function TContestRSGBIOTA.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                  const aQso: ContestExchange;
                                                  const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTQSONumberState(aMy, aQso, aCtx);
end;

procedure TContestRSGBIOTA.DescribeSession(const aStation: TStationContext;
                                           aSession: TSessionDefaults);
begin
   (* The everyday MY STATE is never one of these (issue 577): only what New
      Contest was told is sent. *)
   SendOnlyAStateStatedForThisContest(aStation, aSession);
end;

function TContestRSGBIOTA.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfQSOByMode, cfMultByBand, cfMultByMode];
end;

function TContestRSGBIOTA.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* THE ISLAND COMES BACK FROM THE IOTA TAG (M5a). Export writes the QSO's
   DomesticQTH as IOTA (EmitADIFContestFields); a record from another logger has
   no such tag and is read as every contest without a rule of its own is. *)
procedure TContestRSGBIOTA.ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                           const aSession: TADIFImportSession;
                                           var aExch: ContestExchange);
begin
   inherited ApplyADIFImport(aTemps, aSession, aExch);
   if aTemps.IOTA <> '' then
      begin
      aExch.DomesticQTH := ShortString(aTemps.IOTA);
      end;
end;

(* THE CQ EXCHANGE THIS CONTEST OFFERS WHEN THE OPERATOR HAS NONE --
   LogCfg.tSetupExchangeNumbers' arm for it, moved here at M7a. See
   TContestBase.CQExchangeDefault. *)
function TContestRSGBIOTA.CQExchangeDefault(const aStation: TStationContext): string;
begin
   if aStation.MyState <> '' then
      begin
      Result := ' 5NN # ' + aStation.MyState;
      end
   else
      begin
      Result := ' 5NN #';
      end;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts. *)
procedure TContestRSGBIOTA.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.OfferIAmInCaption(TC_ISLANDSTATION);
   aPrompts.AskFieldWithCommentWhenInside(TC_ENTERYOURIOTAREFERENCEDESIGNATOR, ncfMyState);
end;

(* AN IOTA REFERENCE AS RECEIVED -- three to five characters, a continent
   and a number, written CC-NNN ('EU12' gives 'EU-012'). The test both of
   the old arms made, once: GetDomQTH's and DomStringParse's IOTA arms
   (plan F6) differed in what they did with the answer, not in this. Its
   three outcomes are theirs: malformed (a length out of range, or a
   number that is not all digits), a continent nobody knows, a reference.

   THE DASH IS ACCEPTED (issue 282 item 5, 2026-11-12). A reference is
   written 'EU-005' on the air and in the IOTA directory; D7 refused it as
   six characters. NY4I's ruling on the issue -- "If the operator entered an
   invalid code anywhere and we know it to be invalid, we should tell them"
   -- means refusing a VALID reference is the wrong answer, so ONE dash
   straight after the continent is dropped before the length is judged
   ('EU-5' is 'EU5'). This reading of the ruling is the agent's; item 5 was
   not answered in terms. Nothing else about the text changes. *)
type
   TIOTAReading = (irMalformed, irUnknownContinent, irReference);

function ReadIOTAReference(const aText: ShortString; out aKey: ShortString): TIOTAReading;
var
   undashed: ShortString;
   continent: ShortString;
   number: ShortString;
begin
   aKey := '';
   Result := irMalformed;
   undashed := aText;
   if (Length(undashed) > 3) and (undashed[3] = '-') then
      begin
      Delete(undashed, 3, 1);
      end;

   if (Length(undashed) < 3) or (Length(undashed) > 5) then
      begin
      Exit;
      end;

   continent := ShortString(utils_text.UpperCase(Copy(undashed, 1, 2)));
   if GetContinentFromString(continent) = UnknownContinent then
      begin
      Result := irUnknownContinent;
      Exit;
      end;

   number := Copy(undashed, 3, Length(undashed) - 2);
   if not StringIsAllNumbers(number) then
      begin
      Exit;
      end;

   while Length(number) < 3 do
      begin
      number := '0' + number;
      end;

   aKey := continent + '-' + number;
   Result := irReference;
end;

(* THE DOMESTIC QTH -- M11 S6 part 1, 2026-10-14, moved from LOGDOM.GetDomQTH's
   IOTADomestic arm (the trait), its flow kept exactly. A malformed text is
   not found and ends the lookup. A valid reference is found -- and then,
   because the arm had no Exit, the domestic file is consulted too, which
   keeps the reference unless the file knows the text (plan F6). A text
   with no known continent is not found and goes to the file the same
   way. *)
function TContestRSGBIOTA.DomesticMultiplierFromQTH(const aText: Str20;
                                                    var aMultiplier: Str10;
                                                    var aQTH: Str10;
                                                    var aFound: boolean): TDomesticQTHAnswer;
var
   key: ShortString;
begin
   case ReadIOTAReference(aText, key) of
      irMalformed:
         begin
         Result := dqaDecided;
         end;
      irUnknownContinent:
         begin
         Result := dqaLookUpDomesticFile;
         end;
   else
      begin
      aMultiplier := key;
      aQTH := aMultiplier;
      aFound := True;
      Result := dqaLookUpDomesticFile;
      end;
   end;
end;

(* THE NEED-MULTIPLIER HINT -- M11 S6 part 1, moved from LOGSTUFF.
   DomStringParse's IOTADomestic arm: the reference, or '' for anything
   else. The arm used the unit global LOGWIND.ContinentString as scratch;
   nothing read it (plan F6), so a local does the same. *)
function TContestRSGBIOTA.DomesticMultiplierHint(const aText: Str14): string;
var
   key: ShortString;
begin
   if ReadIOTAReference(aText, key) = irReference then
      begin
      Result := string(key);
      end
   else
      begin
      Result := '';
      end;
end;


(* AN IOTA REFERENCE IS THE DOMESTIC MULTIPLIER, at every station -- M11 S6
   part 2, 2026-10-14. Its own answer, because the IOTA reference has no
   shape flag for the base to compose (TContestBase.HasDomesticMultiplier);
   the trait said IOTADomestic. *)
function TContestRSGBIOTA.HasDomesticMultiplier: boolean;
begin
   Result := True;
end;

(* THE LOG GRID'S COLUMNS -- NY4I, 2026-12-15: every contest states them; the
   base has no answer. The set is what its received exchange carries and the
   multipliers it counts. *)
function TContestRSGBIOTA.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestRSGBIOTA.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- NY4I, 2026-12-15: every contest
   states it; the base has no answer. Blank: CW and SSB, and no sponsor rule
   on file says which mode category the entrant chooses. *)
function TContestRSGBIOTA.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(IOTA, TContestRSGBIOTA);

end.
