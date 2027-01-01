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

(* General QSO.

  OnePointPerQSO -- the plainest rule there is, and the default for 31 contests. GENERAL QSO is TR4W's everyday non-contest logging mode, so this is the one that runs when nothing else does.

  ON TContestBase SINCE M3 (2026-10-01): TContestFixedPoints, the mechanism
  base it descended from, retired (CONTEST_OWNERSHIP_DESIGN.md 1.5). The one
  point is stated here, through the FixedModePoints helper. *)
unit uContestGeneralQSO;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestGeneralQSO = class(TContestBase)
   public
      (* The log grid's columns and the New Contest dialog's
         CATEGORY-MODE -- stated by the contest (NY4I, 2026-12-15). *)
      function LogColumns: TLogColumnSet; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
      function DefaultCategoryMode: tCategoryMode; override;
   protected
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
      function GetWritesADIFContestId: boolean; override;
      (* THE GETTERS BEHIND TContestBase's PROPERTIES.

         PROTECTED, MATCHING THE BASE. Left public -- which is what the first
         conversion did, because a class body with no section defaults to
         public -- BOTH X.CabrilloName and X.GetCabrilloName are callable on
         this object. Two ways to ask the same question is exactly the
         ambiguity a property removes, so the getter is not part of the
         surface: callers use the property, descendants override the getter. *)
      function GetDisplayName: string; override;
      function GetSchedule: string; override;
      function GetCabrilloName: string; override;
      function GetADIFContestId: string; override;
      function GetFriendlyName: string; override;

      (* STATED AT M10 S5, transcribed from the rows the base read until
         then (ContestsArray, QSOParties, ContestsBooleanArray). The
         flags: see TContestBase.GetFlags. *)
      function GetInitialExchangeKind: InitialExchangeType; override;
      function GetExchangeKind: ExchangeType; override;
      function GetReceivedExchangeFields: ExchangeInformationRecord; override;
      function ParseReceivedExchangeFormat(const aText: string;
                                           aParsers: TExchangeParsers;
                                           var aExch: ContestExchange): boolean; override;
      function GetFlags: TContestFlags; override;
   public
      function GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                       const aQso: ContestExchange;
                                       const aCtx: TCabrilloQSOContext): string; override;
      function GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                           const aQso: ContestExchange;
                                           const aCtx: TCabrilloQSOContext): string; override;
      (* WHAT WE SEND, IN ORDER -- see TSentExchange. *)
      procedure DescribeSentExchange(aSent: TSentExchange); override;
      procedure ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                const aSession: TADIFImportSession;
                                var aExch: ContestExchange); override;
      (* WHAT THE UI ASKS -- M9b. General QSO is a log, not a contest: call
         entry shows no contest status, the summary never warns of too many
         dates, and band stepping reaches the WARC bands. Each was an
         `if Contest <> GENERALQSO` in the code that showed it. *)
      function GetShowsContestStatus: boolean; override;
      function GetMaximumContestDates: integer; override;
      function GetBandStepIncludesWARC: boolean; override;
   public
      (* SET-UP -- see TContestBase.DescribeSession. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
   public
      (* THE CABRILLO CONTEST: NAME -- M9a. *)
      function CabrilloContestName(const aContestTitle: string;
                                   const aSessionName: string): string; override;
      (* A BLANK EXCHANGE -- see TContestBase.AcceptsBlankExchange (M11 S7). *)
      function AcceptsBlankExchange: boolean; override;
      (* THIS LOG'S OWN NAME AND STATE, and a blank name is sent as none: W1AW/4
         sends 5NN FL (NY4I, 2026-12-31) -- see TContestBase. *)
      function FactsOfferedUnasked: TStationFacts; override;
      function FactsSentAsNone: TStationFacts; override;
   public
      (* MAY AN EXCHANGE WORD BE A GRID? -- see
         TContestBase.ExchangeTextMayHoldGridSquare (M11 S9e part 1). *)
      function ExchangeTextMayHoldGridSquare: boolean; override;
   public
      (* THE TYPED STATE IS THE WORKED STATION'S ADIF STATE (NY4I, 2026-12-02)
         -- see TContestBase.ADIFWorkedStationState. *)
      function ADIFWorkedStationState(const aQso: ContestExchange): string; override;
      (* A SIX- OR EIGHT-CHARACTER GRID IS NOT A CALLSIGN -- see
         TContestBase.MayBeACallsign. *)
      function MayBeACallsign(const aWord: string): boolean; override;
   end;

implementation

uses
   uCabrilloExchange,
   uExchangeFields,
   (* IsADIFPrimarySubdivision, IsADIFGridSquare. *)
   uADIF,
   SysUtils, uContestRegistry, uContestFixedPoints;

procedure TContestGeneralQSO.CalculateQSOPoints(var aQso: ContestExchange);
begin
   aQso.QSOPoints := FixedModePoints(aQso.Mode, 1, 1, 1);
end;

function TContestGeneralQSO.GetDisplayName: string;
begin
   Result := 'General QSO/DX Logging';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row GENERAL QSO: status unscheduled; rules none recorded; rules year none
   recorded. *)
function TContestGeneralQSO.GetSchedule: string;
begin
   Result := 'unscheduled';
end;

(* STATED, NOT INHERITED -- M9a (2026-10-02): every contest class states its
   identity, and this is the value the row gave it. *)
function TContestGeneralQSO.GetCabrilloName: string;
begin
   Result := 'GENERAL QSO';
end;

(* STATED, NOT INHERITED -- M9a (2026-10-02): every contest class states its
   identity, and this is the value the row gave it. *)
function TContestGeneralQSO.GetADIFContestId: string;
begin
   Result := 'GENERAL QSO';
end;

(* STATED, NOT INHERITED -- M9a (2026-10-02): every contest class states its
   identity, and this is the value the row gave it. *)
function TContestGeneralQSO.GetFriendlyName: string;
begin
   Result := 'General QSO/DX Logging';
end;

function TContestGeneralQSO.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NameQTHInitialExchange;
end;

function TContestGeneralQSO.GetExchangeKind: ExchangeType;
begin
   Result := RSTNameAndQTHExchange;
end;

function TContestGeneralQSO.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTNameQTH;
end;

function TContestGeneralQSO.ParseReceivedExchangeFormat(const aText: string;
                                                        aParsers: TExchangeParsers;
                                                        var aExch: ContestExchange): boolean;
begin
   (* FREE-FORM, EACH WORD READ BY ITS SHAPE (NY4I, 2026-12-02): a lone state
      is the QTH, never the name -- see
      LOGSTUFF.ProcessFreeFormRSTNameAndQTHExchange. *)
   Result := aParsers.ParseFreeFormRSTNameAndQTH(aText, aExch);
end;

function TContestGeneralQSO.ExchangeTextMayHoldGridSquare: boolean;
begin
   Result := True;
end;

(* THE STATE THE STATION SENT, WHEN ADIF ALLOWS IT FOR THE CALL'S DXCC (NY4I,
   2026-12-02). The free-form parser stores a typed state in QTHString, and
   takes it as a state only when the CALL's country has states or provinces
   (uADIF.IsStateOrProvinceOfCallsCountry); the export asks the narrower,
   per-DXCC question, IsADIFPrimarySubdivision, so a W call that sent HI
   keeps HI as its QTH and writes no STATE (ADIF's HI belongs to DXCC 110) --
   never a value EmitADIFContact would have to move out as non-compliant.
   Anything else in QTHString (a grid, a QTH logged by an older parser that
   is no state) falls to the base: the state of the received grid. *)
function TContestGeneralQSO.ADIFWorkedStationState(const aQso: ContestExchange): string;
var
   typed: string;
begin
   typed := UpperCase(Trim(string(aQso.QTHString)));
   if IsADIFPrimarySubdivision(Trim(string(aQso.QTH.CountryID)), typed) then
      begin
      Result := typed;
      end
   else
      begin
      Result := inherited ADIFWorkedStationState(aQso);
      end;
end;

(* A GRID TYPED IN THE EXCHANGE IS NOT A CALL CORRECTION (2026-12-02). With
   CALLSIGN UPDATE ENABLE on, ParametersOkay takes the last exchange word that
   LOGSTUFF.LooksLikeACallSign accepts as the call, and a six-character grid
   has a call's shape -- EM17KS is letters, digits, letters -- so '59 TOM
   EM17KS' logged the QSO with EM17KS. This exchange holds grids
   (ExchangeTextMayHoldGridSquare), so a word that is a full Maidenhead grid
   (six or eight characters; a four-character one ends in a digit and is
   never a call) is not offered as one. The cost: a call of exactly that shape
   (a grid-shaped special-event call) is corrected in the call window, not by
   typing it in the exchange. *)
function TContestGeneralQSO.MayBeACallsign(const aWord: string): boolean;
begin
   Result := not ((Length(aWord) >= 6) and IsADIFGridSquare(aWord));
end;

function TContestGeneralQSO.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfQSOByMode];
end;

(* THE EXCHANGE IS RST, A NAME AND A QTH -- the plain ragchew-style log.

   SYMMETRIC, which is rare enough here to be worth saying: both sides use the
   same three widths, because General QSO has no rule about who sends what. It
   is the fallback contest, so there is nothing contest-specific to encode.

   BOTH COLUMNS ARE HELPERS (M11 S9c): the RST-name-and-QTH layout is
   uCabrilloExchange's, which the BWQP calls too.

   NO CONTEST_ID IN ADIF (WritesADIFContestId False): General QSO is an
   operating mode, not a contest, and uADIF.EmitADIFRecord has never written
   one for it. It tested `ceContest in [POTA, GENERALQSO]` until M4. *)
function TContestGeneralQSO.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                    const aQso: ContestExchange;
                                                    const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTNameState(aMy, aQso, aCtx);
end;

function TContestGeneralQSO.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                        const aQso: ContestExchange;
                                                        const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTNameQTH(aMy, aQso, aCtx);
end;

procedure TContestGeneralQSO.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.Name;
   aSent.State;
end;

function TContestGeneralQSO.GetWritesADIFContestId: boolean;
begin
   (* An operating mode, not a contest -- see the note above
      FormatCabrilloSentExchange. *)
   Result := False;
end;

(* THE GRID IS THE EXCHANGE, for any ADIF source -- not just WSJT-X, which does
   not always include PROGRAMID. Gating on that flag left ExchString empty
   when PROGRAMID was absent. A record with no grid keeps what the generic
   import gave it: this contest has no other rule. *)
procedure TContestGeneralQSO.ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                             const aSession: TADIFImportSession;
                                             var aExch: ContestExchange);
begin
   if aTemps.GridSquare <> '' then
      begin
      aExch.ExchString  := ShortString(aTemps.GridSquare);
      aExch.QTHString   := ShortString(aTemps.GridSquare);
      aExch.DomesticQTH := ShortString(aTemps.GridSquare);
      end;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7a, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestGeneralQSO.DescribeSession(const aStation: TStationContext;
                                             aSession: TSessionDefaults);
begin
   aSession.AutoDupeEnableCQ := False;
   aSession.AutoDupeEnableSAndP := False;
   aSession.ContestName := 'General QSOs';
   aSession.WARCEnabled := True;
end;

(* THE CABRILLO CONTEST: LINE NAMES WHAT THE OPERATOR CALLED THIS LOG --
   PostUnit's GENERALQSO test (4.78.3, "ALLOW CUSTOM CONFIG Contest Title or
   Contest Name"), moved here at M9a (2026-10-02). General QSO is a log, not
   a contest, so the title the operator gave it, else the session's contest
   name, else the Cabrillo name. *)
function TContestGeneralQSO.CabrilloContestName(const aContestTitle: string;
                                                const aSessionName: string): string;
begin
   if Length(aContestTitle) <> 0 then
      begin
      Result := aContestTitle;
      end
   else if Length(aSessionName) <> 0 then
      begin
      Result := aSessionName;
      end
   else
      begin
      Result := inherited CabrilloContestName(aContestTitle, aSessionName);
      end;
end;

(* MainUnit (station information and possible calls), LOGEDIT (the
   domestic-multiplier status), LOGSUBS2 x2 and LOGWIND (multiplier and QSO
   status) each skipped these for General QSO -- M9b. *)
function TContestGeneralQSO.GetShowsContestStatus: boolean;
begin
   Result := False;
end;

(* PostUnit.CheckForNewContestDate tested `( NumberDates > 10 ) and
   ( Contest <> GENERALQSO )` (4.72.1): a log never warns -- M9b. *)
function TContestGeneralQSO.GetMaximumContestDates: integer;
begin
   Result := 0;
end;

(* LOGSTUFF's band stepping skipped a WARC band when `CONTEST <> GeneralQSO`
   (n4af 4.37.11), so General QSO alone steps onto WARC -- M9b. *)
function TContestGeneralQSO.GetBandStepIncludesWARC: boolean;
begin
   Result := True;
end;

(* THE RECEIVED EXCHANGE MAY BE BLANK, at every station -- M11 S7,
   2026-10-14. It was the session's RSTNameAndQTH shape; see
   TContestBase.AcceptsBlankExchange. *)
function TContestGeneralQSO.FactsOfferedUnasked: TStationFacts;
begin
   Result := [sfName, sfState];
end;

function TContestGeneralQSO.FactsSentAsNone: TStationFacts;
begin
   Result := [sfName];
end;

function TContestGeneralQSO.AcceptsBlankExchange: boolean;
begin
   Result := True;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never derived). *)
function TContestGeneralQSO.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColName,
                                         logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestGeneralQSO.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode; the contest states it.
   blank: A general log, any mode; the operator picks. *)
function TContestGeneralQSO.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(GENERALQSO, TContestGeneralQSO);

end.
