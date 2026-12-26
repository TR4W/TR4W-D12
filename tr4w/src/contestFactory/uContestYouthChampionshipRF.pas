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

(* YOUTH CHAMPIONSHIP OF RUSSIA -- SRR-JR.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: 'russian';  WA7BNM: 0000;  QRZRUID: 331;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: DomesticFile;  P: 0;  AE: AgeAndQSONumberExchange;  XM: ARRLDXCC;
   QP: AlwaysOnePointPerQSO;  ADIFName: '';  CABName: '';
   FriendlyName: ''

  SCORING IS AlwaysOnePointPerQSO, an arm of the legacy LOGSTUFF scoring
  case (deleted at M10 S3; see git history or the D7 tree):

      RXData.QSOPoints := 1;

  so the whole rule is FixedModePoints(Mode, 1, 1, 1) -- CW, phone, everything
  else. Digital scores the phone value, as the legacy arm does.

  FCONTEST had an arm for this contest: a 60-minute tour, RFOBL MODE on,
  phone, and a contest name. uNewContest shares an arm with the All Asian
  and YOTA contests. Both are contest SETUP, not scoring; the arm is
  DescribeSession since M7a, and the prompt moves at M9.

  AlwaysOnePointPerQSO SCORES EXACTLY LIKE OnePointPerQSO, and the
  difference is not scoring. Its meaning -- "ignores dupes" in VC.pas --
  is a DUPE POLICY, and since M3 (2026-10-01) this class states it:
  GetMarksDupes answers False, and LOGSUBS2 asks MarksDupes through
  ContestIdentity rather than testing the global ActiveQSOPointMethod. So an
  operator's QSO POINT METHOD line no longer switches dupe marking for this
  contest, in either direction. The point method itself was deleted as a
  concept at M10 S4 (2026-10-14); this class's GetMarksDupes is now the only
  place the rule is stated. (The Internet Sprint class says the same.)

  FLAGGED, NOT CHANGED: FCONTEST's contest name for this event is
  '?????????? ?????????? ??' -- literal question marks, damaged Cyrillic.
  The D7 source (C:\TR4W, FCONTEST.PAS) holds the same bytes, so this is
  old damage and not a port regression. It is setup and is not touched.

  THE ENUM'S SPELLING IS 'SRR-JR', not the identifier; that is what the
  blank CABName and FriendlyName resolve to.

  NOT A STATE QSO PARTY: P is 0 and DomesticFile names Russian oblasts,
  not a US state's counties. No other family, so it sits on
  TContestBase and states its own points, calling FixedModePoints
  as a helper (TContestFixedPoints retired at M3).

  BLANK CABName, FriendlyName AND ADIFName ALL MEAN "THE ENUM'S SPELLING";
  the getters below state the value each resolves to, never the empty
  string. ADIFName joined the other two at M1 (2026-10-01): a blank one
  was always exported as the enum's spelling, and the id is now what
  export writes, so import matches it.

  EXCHANGE PARSING IS NOT MOVED (M5). EXPORT IS THE CLASS'S, THROUGH HELPERS
  (M11 S9b, S9c): the contest has no export rule of its own, so it states its
  ADIF STX_STRING and its two Cabrillo columns by calling the named helpers
  its exchange uses (uADIFExchange, uCabrilloExchange). *)
unit uContestYouthChampionshipRF;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestYouthChampionshipRF = class(TContestBase)
   public
      (* LOG COLUMNS AND CATEGORY-MODE -- see TContestBase. *)
      function LogColumns: TLogColumnSet; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
      function DefaultCategoryMode: tCategoryMode; override;
   protected
      (* PROTECTED, MATCHING THE BASE -- callers use the properties,
         descendants override the getters. Every getter below states
         the ContestsArray row quoted above. *)
      function GetDisplayName: string; override;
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
      function GetMarksDupes: boolean; override;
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
      (* DOES IT HAVE A DX MULTIPLIER AT THIS STATION? -- see
         TContestBase.HasDXMultiplier (M11 S4 part 2). *)
      function HasDXMultiplier: boolean; override;
      (* THE DX MULTIPLIER -- see TContestBase.DXMultiplierKey (M11 S4). *)
      function DXMultiplierKey(const aQso: ContestExchange;
                               out aKey: DXMultiplierString): boolean; override;
      (* THE CTY COUNTRY LIST -- see TContestBase.CountryMode (M11 S4). *)
      function CountryMode: CountryModeType; override;
   public
      (* THE DOMESTIC FILE -- see TContestBase.UsesDomesticFile (M11 S6). *)
      function UsesDomesticFile: boolean; override;
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   uContestRegistry, uContestFixedPoints,
   uTR4WStrings;

procedure TContestYouthChampionshipRF.CalculateQSOPoints(var aQso: ContestExchange);
begin
   aQso.QSOPoints := FixedModePoints(aQso.Mode, 1, 1, 1);
end;

function TContestYouthChampionshipRF.GetDisplayName: string;
begin
   Result := 'SRR-JR';
end;

function TContestYouthChampionshipRF.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it
      resolves to. *)
   Result := 'SRR-JR';
end;

function TContestYouthChampionshipRF.GetADIFContestId: string;
begin
   (* WHAT TR4W'S ADIF EXPORT WRITES, AND SO WHAT ITS IMPORT MATCHES. The
      row's ADIFName is blank, and export has always written the enum's own
      spelling in its place; this states that id. It was '' until M1
      (2026-10-01), which is why a file TR4W exported for this contest
      never re-imported to it (inventory D9). See
      TContestBase.GetADIFContestId. *)
   Result := 'SRR-JR';
end;

function TContestYouthChampionshipRF.GetWA7BNMId: integer;
begin
   Result := 0;
end;

function TContestYouthChampionshipRF.GetQRZRUId: integer;
begin
   Result := 331;
end;

function TContestYouthChampionshipRF.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestYouthChampionshipRF.GetDomesticFileName: string;
begin
   Result := 'russian';
end;

function TContestYouthChampionshipRF.GetFriendlyName: string;
begin
   (* The row's FriendlyName is blank; this is the enum's
      spelling it resolves to. *)
   Result := 'SRR-JR';
end;

function TContestYouthChampionshipRF.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestYouthChampionshipRF.GetExchangeKind: ExchangeType;
begin
   Result := AgeAndQSONumberExchange;
end;

function TContestYouthChampionshipRF.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsQSONumberAge;
end;

function TContestYouthChampionshipRF.ParseReceivedExchangeFormat(const aText: string;
                                                                 aParsers: TExchangeParsers;
                                                                 var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseAgeAndQSONumber(aText, aExch);
end;

function TContestYouthChampionshipRF.GetADIFSentExchange(const aMy: TMyStationExchange;
                                                         const aQso: ContestExchange): string;
begin
   (* THE STATE AND THE SERIAL -- the same text the Cabrillo sent column
      prints. Plan F25, fixed 2026-10-14 (NY4I): the machine's format for this
      exchange had three specifiers for two arguments, raised, and
      STX_STRING carried a placeholder. *)
   Result := ADIFSentStateQSONumber2(aMy, aQso);
end;

procedure TContestYouthChampionshipRF.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.State;
   aSent.Serial;
end;

function TContestYouthChampionshipRF.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                             const aQso: ContestExchange;
                                                             const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentStateQSONumber2(aMy, aQso, aCtx);
end;

function TContestYouthChampionshipRF.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                                 const aQso: ContestExchange;
                                                                 const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedAgeQSONumber(aMy, aQso, aCtx);
end;

function TContestYouthChampionshipRF.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfCountsDomesticCountries];
end;

function TContestYouthChampionshipRF.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- this is not a US state QSO party. *)
   Result := False;
end;

function TContestYouthChampionshipRF.GetMarksDupes: boolean;
begin
   (* "Ignores dupes" -- the meaning the row's AlwaysOnePointPerQSO carried.
      See the unit header. *)
   Result := False;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7a, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestYouthChampionshipRF.DescribeSession(const aStation: TStationContext;
                                                      aSession: TSessionDefaults);
begin
   aSession.MinitourDuration := 60;
   (* n4af 4.42.7 *)
   aSession.RfoblMode := True;
   aSession.Mode := Phone;
   (* THE NAME IS LITERAL QUESTION MARKS -- Cyrillic lost to an old code-page
      conversion long before this tree; transcribed as it stands. *)
   aSession.ContestName := '?????????? ?????????? ??';
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   The same steps on choosing stood for ALLASIANCW, ALLASIANSSB, YOTA.
   Each contest holds its own copy (design 1.4), so a sponsor
   changing one changes one. *)
procedure TContestYouthChampionshipRF.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.AskFieldWithComment(TC_ENTERYOURAGEINMYSTATEFIELD, ncfMyState);
end;

(* A DX MULTIPLIER AT EVERY STATION -- M11 S4 part 2, 2026-10-14: the trait
   this class stated (`ARRLDXCC`) until the kind was deleted. *)
function TContestYouthChampionshipRF.HasDXMultiplier: boolean;
begin
   Result := True;
end;

(* THE DX MULTIPLIER KEY -- M11 S4, 2026-10-14, moved from LOGDUPE.GetDXQTH.
   Every country counts: the key is the CTY country -- GetDXQTH's `else`
   arm, for the session's ARRLDXCC. *)
function TContestYouthChampionshipRF.DXMultiplierKey(const aQso: ContestExchange;
                                                     out aKey: DXMultiplierString): boolean;
begin
   aKey := aQso.QTH.CountryID;
   Result := True;
end;

(* THE CTY COUNTRY LIST -- M11 S4, 2026-10-14, moved from uSettingsEffects.
   DXCC only, at every station -- the ARRLDXCC kind was in the ARRL set. *)
function TContestYouthChampionshipRF.CountryMode: CountryModeType;
begin
   Result := ARRLCountryMode;
end;


(* THE DOMESTIC QTH IS LOOKED UP IN THIS CONTEST'S DOMESTIC FILE, at every
   station -- M11 S6 part 1b, 2026-10-14. It was the session's
   `= DomesticFile` (the trait); see TContestBase.UsesDomesticFile. *)
function TContestYouthChampionshipRF.UsesDomesticFile: boolean;
begin
   Result := True;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns:
   the received serial and age, and the DX multiplier. *)
function TContestYouthChampionshipRF.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColDXMult, logColAge];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestYouthChampionshipRF.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode.
   Blank: the set-up starts in phone, but no rule on file makes
   this a one-mode contest, so the entrant picks. *)
function TContestYouthChampionshipRF.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(YOUTHCHAMPIONSHIPRF, TContestYouthChampionshipRF);

end.
