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

(* THE FOC MARATHON -- the First Class CW Operators' Club's annual event.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: '';  WA7BNM: 0;  QRZRUID: 0;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: DomesticFile;  P: 0;  AE: RSTPowerExchange;
   XM: CQDXCC;  QP: FOCMarathonQSOPointMethod;  ADIFName: '';
   CABName: '';  FriendlyName: ''

  Blank ADIFName, CABName and FriendlyName are the enum's spelling,
  'FOC MARATHON'.

  WHY IT HAS A CLASS NOW. M4 (2026-10-01) made every contest format its own
  export, and this contest's rule was a `Contest = FOCMARATHON` test inside a shared
  exporter -- which the base may never contain. A class to hold that rule
  needed the whole row and the scoring arm with it, because registering a
  class makes the class this contest's scorer too. Both are transcribed
  exactly; Test_MovedRowValuesStillMatchTheArray holds the row, and the
  contest matrix the scoring and the export -- every line of its record
  but `contest.class` is unchanged, which is the proof. EXCHANGE PARSING
  (M5b) and set-up (M7a) have moved since.

  SCORING IS FOCMarathonQSOPointMethod, transcribed exactly:

      if RXData.Callsign = 'G4FOC' then RXData.QSOPoints := 2
      else RXData.QSOPoints := 1;

  THE EXCHANGE IS RST AND THE FOC MEMBERSHIP NUMBER -- and the number rides
  in the QSO's Power field, because the exchange this contest runs
  (RSTPowerExchange) is ARRL DX's shape. Three places knew that by name:
  uCabrilloExchange and uADIFExchange swapped MY FOC NUMBER in for MY STATE
  on the sent side, and uADIF wrote the received number as FOC_NUM instead
  of RX_PWR. All three are this class's now (the Cabrillo received column
  is the shared RST-and-Power helper's answer, and is stated here so the
  exchange is read in one file). *)
unit uContestFOCMarathon;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestFOCMarathon = class(TContestBase)
   public
      (* The log grid's columns and the New Contest dialog's
         CATEGORY-MODE -- stated by the contest (NY4I, 2026-12-15). *)
      function LogColumns: TLogColumnSet; override;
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

      (* Its yes/no facts -- see TContestBase.GetFlags (M10 S5). *)
      function GetFlags: TContestFlags; override;
      function GetIsUSQSOParty: boolean; override;
      function GetADIFPowerTag: string; override;
      (* THE LOG'S FOC# COLUMN -- M9b. See the body. *)
      function GetPowerFieldIsFOCNumber: boolean; override;
      (* THE CONTEST'S OWN RULE -- see the header. Protected, as on
         TContestBase: ScoreQSO is the one public scoring entry. *)
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
   public
      function GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                       const aQso: ContestExchange;
                                       const aCtx: TCabrilloQSOContext): string; override;
      function GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                           const aQso: ContestExchange;
                                           const aCtx: TCabrilloQSOContext): string; override;
      function GetADIFSentExchange(const aMy: TMyStationExchange;
                                   const aQso: ContestExchange): string; override;
      procedure ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                const aSession: TADIFImportSession;
                                var aExch: ContestExchange); override;
   public
      (* SET-UP -- see TContestBase.DescribeSession. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
   public
      (* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's, moved here at
         M9a. See TContestBase.DescribeNewContestPrompts. *)
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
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
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   SysUtils, uContestRegistry,
   uTR4WStrings;

procedure TContestFOCMarathon.CalculateQSOPoints(var aQso: ContestExchange);
begin
   if aQso.Callsign = 'G4FOC' then
      begin
      aQso.QSOPoints := 2;
      end
   else
      begin
      aQso.QSOPoints := 1;
      end;
end;

(* RST AND OUR MEMBERSHIP NUMBER, in the RSTPowerExchange widths. *)
function TContestFOCMarathon.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                     const aQso: ContestExchange;
                                                     const aCtx: TCabrilloQSOContext): string;
begin
   Result := Format('%-3s %-7s', [aCtx.RSTSent, aMy.MyFOCNumber]);
end;

(* RST AND HIS MEMBERSHIP NUMBER, which the parser put in Power. *)
function TContestFOCMarathon.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                         const aQso: ContestExchange;
                                                         const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTPower(aMy, aQso, aCtx);
end;

function TContestFOCMarathon.GetADIFSentExchange(const aMy: TMyStationExchange;
                                                 const aQso: ContestExchange): string;
begin
   Result := Format('%-3d %-7s', [aQso.RSTSent, aMy.MyFOCNumber]);
end;

(* Power holds his membership number. ADIF 3.1.6 has no field for it, so the
   tag is our own application-defined one (it was 'FOC_NUM' until 2026-10-23;
   the import still reads that). *)
function TContestFOCMarathon.GetADIFPowerTag: string;
begin
   Result := 'APP_TR4W_FOC_NUM';
end;

function TContestFOCMarathon.GetDisplayName: string;
begin
   (* The contest's human name: the DXLog name (design Q53,
      docs/Q53_CONTEST_NAMES.csv). *)
   Result := 'FOC Marathon';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row FOC MARATHON: status candidate; rules
   https://www.g4foc.org/wp-content/uploads/tylerdata/2026_Marathon_Summary_Sheet.pdf;
   rules year 2026/2027. CANDIDATE: date from a calendar, not yet checked
   against the sponsor's rules. *)
function TContestFOCMarathon.GetSchedule: string;
begin
   Result := '1st Friday of February at 21:00 UTC for 48h';
end;

function TContestFOCMarathon.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it resolves
      to. *)
   Result := 'FOC MARATHON';
end;

function TContestFOCMarathon.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and
      import matches it (M1). *)
   Result := 'FOC MARATHON';
end;

function TContestFOCMarathon.GetWA7BNMId: integer;
begin
   Result := 0;
end;

function TContestFOCMarathon.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestFOCMarathon.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestFOCMarathon.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestFOCMarathon.GetFriendlyName: string;
begin
   (* The display name above -- design Q53. *)
   Result := 'FOC Marathon';
end;

function TContestFOCMarathon.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestFOCMarathon.GetExchangeKind: ExchangeType;
begin
   Result := RSTPowerExchange;
end;

function TContestFOCMarathon.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTPower;
end;

function TContestFOCMarathon.ParseReceivedExchangeFormat(const aText: string;
                                                         aParsers: TExchangeParsers;
                                                         var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTPower(aText, aExch);
end;

function TContestFOCMarathon.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand];
end;

function TContestFOCMarathon.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* THE MEMBERSHIP NUMBER, FROM FOC_NUM -- or from N1MM's APP_N1MM_EXCHANGE1
   when the record has no FOC_NUM (M5a).

   Export writes the number as FOC_NUM (ADIFPowerTag). The old import read N1MM's
   tag into Power as the tag went by and then OVERWROTE it with FOC_NUM, empty
   or not, so a record that carried only N1MM's tag came in with no number in
   either tag order. The tag now counts, and a record with neither still comes
   in with an empty number, as before. *)
procedure TContestFOCMarathon.ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                              const aSession: TADIFImportSession;
                                              var aExch: ContestExchange);
begin
   if (aTemps.FOC_Num = '') and (aTemps.N1MM_Exchange1 <> '') then
      begin
      aExch.Power := ShortString(aTemps.N1MM_Exchange1);
      end
   else
      begin
      aExch.Power := ShortString(aTemps.FOC_Num);
      end;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7a, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestFOCMarathon.DescribeSession(const aStation: TStationContext;
                                              aSession: TSessionDefaults);
begin
   aSession.ExchangeMemoryEnable := True;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts. *)
procedure TContestFOCMarathon.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.AskFieldWithComment(TC_ENTERYOURFOCNUMBER, ncfMyFOC);
end;

(* THE MEMBER NUMBER RIDES IN THE POWER FIELD (RSTPowerExchange; the ADIF
   import above fills aExch.Power from FOC_NUM), so the log shows it under
   FOC#, not PWR. MainUnit's three `Contest = FOCMARATHON` tests (n4af
   4.32.5) moved here at M9b, 2026-10-02. *)
function TContestFOCMarathon.GetPowerFieldIsFOCNumber: boolean;
begin
   Result := True;
end;

(* A DX MULTIPLIER AT EVERY STATION -- M11 S4 part 2, 2026-10-14: the trait
   this class stated (`CQDXCC`) until the kind was deleted. *)
function TContestFOCMarathon.HasDXMultiplier: boolean;
begin
   Result := True;
end;

(* THE DX MULTIPLIER KEY -- M11 S4, 2026-10-14, moved from LOGDUPE.GetDXQTH.
   Every country counts: the key is the CTY country -- GetDXQTH's `else`
   arm, for the session's CQDXCC. *)
function TContestFOCMarathon.DXMultiplierKey(const aQso: ContestExchange;
                                             out aKey: DXMultiplierString): boolean;
begin
   aKey := aQso.QTH.CountryID;
   Result := True;
end;


(* THE DOMESTIC QTH IS LOOKED UP IN THIS CONTEST'S DOMESTIC FILE, at every
   station -- M11 S6 part 1b, 2026-10-14. It was the session's
   `= DomesticFile` (the trait); see TContestBase.UsesDomesticFile. *)
function TContestFOCMarathon.UsesDomesticFile: boolean;
begin
   Result := True;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never derived). *)
function TContestFOCMarathon.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColDXMult,
                                         logColFOC];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode; the contest states it.
   CW: The FOC is a CW club and its marathon is CW, by the sponsor's name
   (no rules on file). *)
function TContestFOCMarathon.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmCW;
end;

initialization
   RegisterContest(FOCMARATHON, TContestFOCMarathon);

end.
