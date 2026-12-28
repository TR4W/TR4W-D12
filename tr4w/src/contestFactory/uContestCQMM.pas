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

(* THE CQMM DX CONTEST.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: '';  WA7BNM: 21;  QRZRUID: 34;
   Pxm: SouthAmericanPrefixes;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: NoDomesticMults;  P: 0;  AE: RSTAndContinentExchange;
   XM: CQDXCC;  QP: CQMMQSOPointMethod;
   ADIFName: '';  CABName: '';
   FriendlyName: 'CQMM DX Contest'

  THE CABRILLO CONTEST: NAME IS WA7BNM'S CQMMDX SINCE 2026-10-19 (see
  GetCabrilloName), not the enum's spelling the paragraph below
  describes.

  Blank CABName and ADIFName resolve to the enum's spelling, 'CQMM'.

  WHY IT HAS A CLASS. Milestone M7b (2026-10-02) gives every classless
  contest one -- this is batch 2 -- and a registered class is the contest's
  scorer, set-up, export, import, parse and final score from the moment it
  exists, so the whole contest is transcribed here, exactly: the row above
  as literals (Test_MovedRowValuesStillMatchTheArray), and every legacy arm
  that named it, each arm deleted from the shared code it stood in. The
  contest matrix was the proof on that day; the sponsor's rules below have
  moved its record since.

  THE SPONSOR'S RULES, READ 2026-12-28 (cqmmdx_rules_en.docx.md, supplied by
  NY4I), changed six things here. Until then no current rules were at hand
  and D7 stood (Q98 (c)):

    * "Mode: Only CW (A1A)" (3.1): phone and digital were scored.
    * "Bands: 80, 40, 20, 15 and 10 meters" (3.2): UsesBand, as Q44 decided.
      Another band also earned its multiplier.
    * "Maritime Mobile Station (/MM) worth 3 points regardless band, country
      or continent" (9.5) and "does not count as valid multiplier" (10).
    * Multipliers are "valid for all country, regardless of continents": "the
      different PREFIXES in South America" by band (10.1). A South American
      station counted North America's too.
    * "All countries on the DXCC list" (10.2): CountryMode. Sicily, IT9, was a
      country beside Italy.
    * "QSO with same DXCC worth 1 point" (9.1) is asked before the continent: a
      country in two continents, or a mistyped continent, scored 3.

  SCORING (9): another continent 3, another country 2, our own 1, the first
  two doubled on 80 and 40 m; 10 for a member (M), a QRP station (Q) or a YL
  (Y), the letter after the continent. C, a multi-operator station (8.4), is
  worth what its continent is.

  SET-UP: DXCC multipliers once over all bands (10.2,
  TSessionDefaults.DXCCMultByBand, M7b batch 2); 80 m.

  NOT MOVED, ON PURPOSE: LOGEDIT's remaining-multiplier display and
  MainUnit's prefix rule read this contest's prefix kinds, not its name --
  shared multiplier code, M8. *)
unit uContestCQMM;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestCQMM = class(TContestBase)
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
      procedure WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters); override;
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
      (* 80 to 10 m, CW only (rules 3.1, 3.2) -- see the header. *)
      function UsesBand(aBand: BandType): boolean; override;
      function UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean; override;
      (* A /MM STATION IS NOT A MULTIPLIER (rule 10) -- see
         TContestBase.CountsAsMultiplier. *)
      function CountsAsMultiplier(const aQso: ContestExchange;
                                  aKind: RemainingMultiplierType): boolean; override;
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
   public
      (* THE CTY COUNTRY LIST -- see TContestBase.CountryMode (M11 S4). *)
      function CountryMode: CountryModeType; override;
      (* DOES IT HAVE A DX MULTIPLIER AT THIS STATION? -- see
         TContestBase.HasDXMultiplier (M11 S4 part 2). *)
      function HasDXMultiplier: boolean; override;
      (* THE DX MULTIPLIER -- see TContestBase.DXMultiplierKey (M11 S4). *)
      function DXMultiplierKey(const aQso: ContestExchange;
                               out aKey: DXMultiplierString): boolean; override;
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
   uContestRegistry,
   uCallSignRoutines,   (* MaritimeMobileStation *)
   uTR4WStrings;

function TContestCQMM.UsesBand(aBand: BandType): boolean;
begin
   Result := aBand in [Band80, Band40, Band20, Band15, Band10];
end;

function TContestCQMM.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   Result := aMode = CW;
end;

function TContestCQMM.CountsAsMultiplier(const aQso: ContestExchange;
                                         aKind: RemainingMultiplierType): boolean;
begin
   Result := not MaritimeMobileStation(string(aQso.Callsign));
end;

(* Rule 9. The band and the mode are asked before this is. /MM first: "regardless
   band, country or continent". *)
procedure TContestCQMM.CalculateQSOPoints(var aQso: ContestExchange);
var
   rxCty: CallString;
   ptsMult: integer;
begin
   if MaritimeMobileStation(string(aQso.Callsign)) then
      begin
      aQso.QSOPoints := 3;
      Exit;
      end;

   rxCty := aQso.QTH.CountryID;
   ptsMult := integer(aQso.Band in [Band40, Band80]) + 1;
   if rxCty = Station.MyCountry then
      begin
      aQso.QSOPoints := 1;
      end
   else if aQso.QTH.Continent <> Station.MyContinent then
      begin
      aQso.QSOPoints := 3 * ptsMult;
      end
   else
      begin
      aQso.QSOPoints := 2 * ptsMult;
      end;

   if Length(aQso.QTHString) = 3 then
      begin
      if aQso.QTHString[3] in ['M', 'Q', 'Y'] then
         begin
         aQso.QSOPoints := 10;
         end;
      end;
end;

function TContestCQMM.GetDisplayName: string;
begin
   Result := 'CQMM DX Contest';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row CQMM: status candidate; rules https://www.cqmmdx.com/rules; rules
   year 2026/2027. *)
function TContestCQMM.GetSchedule: string;
begin
   Result := '3rd Saturday of April at 09:00 UTC for 39h';
end;

function TContestCQMM.GetCabrilloName: string;
begin
   (* WA7BNM's Cabrillo name (WA7BNM 21), NY4I 2026-10-19: "do the
      cabrillo renames". TR4W wrote 'CQMM', which the sponsor's log robot
      accepted neither as the name nor as an alias
      (docs/UDC_CROSSWALK_FINDINGS.md). Only the Cabrillo CONTEST: line
      (and the UDP <contestname>) moves: the id, the ADIF id and the
      display names are their own literals. TR4W reads no Cabrillo
      CONTEST: value back, so the old name needs no read alias. *)
   Result := 'CQMMDX';
end;

function TContestCQMM.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and
      import matches it (M1). *)
   Result := 'CQMM';
end;

function TContestCQMM.GetWA7BNMId: integer;
begin
   Result := 21;
end;

function TContestCQMM.GetQRZRUId: integer;
begin
   Result := 34;
end;

function TContestCQMM.GetSubmissionEmail: string;
begin
   Result := 'cwjf@cqmmdx.com';   (* rule 15 a: "sent by email to" *)
end;

function TContestCQMM.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestCQMM.GetFriendlyName: string;
begin
   Result := 'CQMM DX Contest';
end;

function TContestCQMM.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestCQMM.GetExchangeKind: ExchangeType;
begin
   Result := RSTAndContinentExchange;
end;

function TContestCQMM.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQTH;
end;

function TContestCQMM.ParseReceivedExchangeFormat(const aText: string;
                                                  aParsers: TExchangeParsers;
                                                  var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTAndContinent(aText, aExch);
end;

procedure TContestCQMM.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteStatedExchange;
end;

procedure TContestCQMM.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.State;
end;

function TContestCQMM.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                              const aQso: ContestExchange;
                                              const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTState(aMy, aQso, aCtx);
end;

function TContestCQMM.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                  const aQso: ContestExchange;
                                                  const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTContinent(aMy, aQso, aCtx);
end;

function TContestCQMM.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfMultByBand];
end;

function TContestCQMM.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7b batch 2, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestCQMM.DescribeSession(const aStation: TStationContext;
                                       aSession: TSessionDefaults);
begin
   aSession.DXCCMultByBand := dmbbAllBand;
   aSession.Band := Band80;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts. *)
procedure TContestCQMM.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.AskFieldWithComment(TC_ENTERYOURCONTINENT, ncfMyState);
end;

(* A PREFIX MULTIPLIER AT EVERY STATION -- M11 S3 part 2, 2026-10-14:
   the trait this class stated (`SouthAmericanPrefixes`) until the kind was deleted. *)
function TContestCQMM.HasPrefixMultiplier: boolean;
begin
   Result := True;
end;

(* THE PREFIX MULTIPLIER KEY -- South America's prefixes, for every entrant
   (rule 10.1). *)
function TContestCQMM.PrefixMultiplierKey(const aQso: ContestExchange;
                                          out aKey: PrefixMultiplierString): boolean;
begin
   aKey := '';
   Result := False;
   if aQso.QTH.Continent = SouthAmerica then
      begin
      aKey := aQso.QTH.Prefix;
      Result := True;
      end;
end;

(* THE DXCC LIST, not CTY.DAT's DXCC + WAE (rule 10.2). *)
function TContestCQMM.CountryMode: CountryModeType;
begin
   Result := ARRLCountryMode;
end;

(* A DX MULTIPLIER AT EVERY STATION (rule 10.2). *)
function TContestCQMM.HasDXMultiplier: boolean;
begin
   Result := True;
end;

(* THE DX MULTIPLIER KEY -- M11 S4, 2026-10-14, moved from LOGDUPE.GetDXQTH.
   Every country counts: the key is the CTY country. *)
function TContestCQMM.DXMultiplierKey(const aQso: ContestExchange;
                                      out aKey: DXMultiplierString): boolean;
begin
   aKey := aQso.QTH.CountryID;
   Result := True;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never a default): the continent or club, the country and the prefix. *)
function TContestCQMM.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColDXMult, logColPrefixMult, logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestCQMM.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode. CW: "The category-mode must be CW" (the
   sponsor's Cabrillo page). *)
function TContestCQMM.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmCW;
end;

initialization
   RegisterContest(CQMM, TContestCQMM);

end.
