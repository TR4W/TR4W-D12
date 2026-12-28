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

(* THE LABRE DX CONTEST.

  The ContestsArray row this class states, verbatim:

   Email: 'logs@labre.org.br';  DF: 'brazil';  WA7BNM: 761;  QRZRUID: 0;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;  DM: DomesticFile;  P: 0;
   AE: RSTDomesticOrDXQTHExchange;  XM: ARRLDXCC;  QP: LABREQSOPointMethod;
   ADIFName: '';  CABName: 'LABRE-DX';  FriendlyName: 'LABRE DX Contest'

  A blank ADIFName resolves to the enum's spelling, 'LABRE'; the CABName is
  stated, and is not.

  WHY IT HAS A CLASS NOW. M5b (2026-10-02) moved exchange parsing onto the
  contest, and this contest's parse rule was `if (Contest = LABRE)` in
  LOGSTUFF.ProcessExchange's case. A class to hold that rule needed the whole
  row and the scoring arm with it, because registering a class makes the
  class this contest's scorer too. Both are transcribed exactly;
  Test_MovedRowValuesStillMatchTheArray holds the row, and the contest matrix
  the rest -- every line of its record but `contest.class` is unchanged.

  SCORING, transcribed from LABREQSOPointMethod: another continent 6 on 160,
  80 and 40 m and 3 elsewhere; the same continent but another country 4 and
  2; the same country 2 and 1.
  ITS PARSE: a Brazilian station sends its state, so a PY station -- or a
  PY0F one, Fernando de Noronha being a Table 1 code (2026-10-19) -- is
  parsed as a domestic QTH and never as DX; everybody else is the shape's
  own rule. *)
unit uContestLABRE;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestLABRE = class(TContestBase)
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
   private
      (* DOES THE WORKED STATION SEND A TABLE 1 CODE? -- see the body. *)
      function SendsBrazilianState(const aExch: ContestExchange): boolean;
   public
      (* A STATION IN BRAZIL SENDS A STATE -- see the header and
         SendsBrazilianState. Under the shape the rule stood in. *)
      function ParseReceivedExchange(const aText: string;
                                     const aSession: TReceivedExchangeSession;
                                     var aExch: ContestExchange;
                                     out aErrorMessage: string): boolean; override;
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
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesDomesticQTH: boolean; override;
   end;

implementation

uses
   (* UpperCase -- the continent test. FIRST, as in uContestRDA, so it can
      shadow no TR4W name. *)
   SysUtils,
   uExchangeFields,
   uCabrilloExchange,
   uContestRegistry,
   uTR4WStrings,
   (* NextExchangeWord -- the received word. *)
   uDomesticKey,
   (* SExchangeImproperLABREStateOrContinent *)
   uAppStrings;

procedure TContestLABRE.CalculateQSOPoints(var aQso: ContestExchange);
var
   rxCty: CallString;
begin
   rxCty := aQso.QTH.CountryID;

   if aQso.QTH.Continent <> Station.MyContinent then
      begin
      case aQso.Band of
         Band160:
            begin
            aQso.QSOPoints := 6;
            end;
         Band80:
            begin
            aQso.QSOPoints := 6;
            end;
         Band40:
            begin
            aQso.QSOPoints := 6;
            end;
         else
            begin
            aQso.QSOPoints := 3;
            end;
      end;
      end;

   if aQso.QTH.Continent = Station.MyContinent then
      begin
      if rxCty <> Station.MyCountry then
         begin
         case aQso.Band of
            Band160:
               begin
               aQso.QSOPoints := 4;
               end;
            Band80:
               begin
               aQso.QSOPoints := 4;
               end;
            Band40:
               begin
               aQso.QSOPoints := 4;
               end;
            else
               begin
               aQso.QSOPoints := 2;
               end;
         end;
         end;
      end;

   if rxCty = Station.MyCountry then
      begin
      case aQso.Band of
         Band160:
            begin
            aQso.QSOPoints := 2;
            end;
         Band80:
            begin
            aQso.QSOPoints := 2;
            end;
         Band40:
            begin
            aQso.QSOPoints := 2;
            end;
         else
            begin
            aQso.QSOPoints := 1;
            end;
      end;
      end;
end;

(* A STATION THAT SENDS ONE OF TABLE 1'S CODES -- 2026-10-19.

   The 2026 rules (section V): a station in Brazil sends its Table 1 code,
   anybody else a continent. Table 1 lists the 26 states, DF and Fernando de
   Noronha (FN) -- and Fernando de Noronha is its own DXCC entity, PY0F, so
   the test that stood here (`CountryID = 'PY'`) sent a PY0F station's FN
   to the DX shape: accepted as text, its DXCC entity credited, FN never
   looked up in brazil.dom and so never a state multiplier (measured with
   the contest matrix's parse section). Both multipliers count under the
   rules (VI.C: DXCC entities AND Brazilian states).

   PY0S (St Peter & St Paul) and PY0T (Trindade & Martim Vaz) are NOT here:
   Table 1 has no code for either and the rules say nothing of them, so they
   stay on the contest's format (a continent or a text). Open for NY4I. *)
function TContestLABRE.SendsBrazilianState(const aExch: ContestExchange): boolean;
begin
   Result := (aExch.QTH.CountryID = 'PY')   or
             (aExch.QTH.CountryID = 'PY0F');
end;

(* THE 2026 RULES' CONTINENTS (section V) -- what a station outside Brazil
   sends. None is a brazil.dom key. *)
const
   LABRE_CONTINENTS: array[0..6] of string = (
      'AF', 'AN', 'AS', 'EU', 'OC', 'NA', 'SA');

function IsLABREContinent(const aWord: string): boolean;
var
   index: integer;
begin
   Result := False;
   for index := Low(LABRE_CONTINENTS) to High(LABRE_CONTINENTS) do
      begin
      if UpperCase(aWord) = LABRE_CONTINENTS[index] then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

(* EVERY WORD RECEIVED IS THE RS(T), A brazil.dom CODE (HQ included) OR A
   CONTINENT (field State / Continent; NY4I, 2026-12-16). A VALUE CHECK ONLY:
   the rule is by location, so nothing here asks which call sent it. The
   code is asked of the session's table (brazil.dom, this contest's file);
   with no table only the continents and the RS(T) are taken. *)
function IsLABREExchangeWord(const aWord: string;
                             const aSession: TReceivedExchangeSession): boolean;
var
   index: integer;
begin
   Result := aWord <> '';
   for index := 1 to Length(aWord) do
      begin
      if (aWord[index] < '0') or (aWord[index] > '9') then
         begin
         Result := False;
         Break;
         end;
      end;
   if Result then
      begin
      Exit;
      end;
   Result := IsLABREContinent(aWord) or
             (Assigned(aSession.IsDomesticQTH) and aSession.IsDomesticQTH(aWord));
end;

function TContestLABRE.ParseReceivedExchange(const aText: string;
                                            const aSession: TReceivedExchangeSession;
                                            var aExch: ContestExchange;
                                            out aErrorMessage: string): boolean;
var
   index: integer;
   word: string;
   sentAContinent: boolean;
begin
   sentAContinent := False;
   index := 1;
   while NextExchangeWord(aText, index, word) do
      begin
      if not IsLABREExchangeWord(word, aSession) then
         begin
         Result := False;
         RefuseReceivedWord(aSession, word, SExchangeImproperLABREStateOrContinent,
                            aErrorMessage);
         Exit;
         end;
      if IsLABREContinent(word) then
         begin
         sentAContinent := True;
         end;
      end;

   (* NO SHAPE TEST -- THIS CONTEST'S SESSION ALWAYS PARSES
      RSTDomesticOrDXQTHExchange, its trait, and no DescribeSession
      states another, so the test that stood here was always true.
      Deleted at M11 S2 (plan F11).
      A CONTINENT FROM A BRAZILIAN CALL IS TAKEN AS SENT (NY4I, 2026-12-16:
      no call cross-check), so it goes to the format, not the state parse. *)
   if SendsBrazilianState(aExch) and (not sentAContinent) then
      begin
      aErrorMessage := '';
      Result := aSession.Parsers.ParseRSTDomesticQTH(aText, aExch);
      Exit;
      end;

   Result := inherited ParseReceivedExchange(aText, aSession, aExch, aErrorMessage);
end;

function TContestLABRE.GetDisplayName: string;
begin
   Result := 'LABRE DX Contest';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row LABRE: status candidate; rules
   https://www.labre.org.br/contest/wp-content/uploads/2026/01/Regulamento-Contest-LABRE-DX-2026-Ingles.pdf;
   rules year 2026/2027. CANDIDATE: date from a calendar, not yet checked
   against the sponsor's rules. *)
function TContestLABRE.GetSchedule: string;
begin
   Result := '3rd Saturday of July at 00:00 UTC for 48h';
end;

function TContestLABRE.GetCabrilloName: string;
begin
   Result := 'LABRE-DX';
end;

function TContestLABRE.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and import matches it (M1). *)
   Result := 'LABRE';
end;

function TContestLABRE.GetWA7BNMId: integer;
begin
   Result := 761;
end;

function TContestLABRE.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestLABRE.GetSubmissionEmail: string;
begin
   Result := 'logs@labre.org.br';
end;

function TContestLABRE.GetDomesticFileName: string;
begin
   Result := 'brazil';
end;

function TContestLABRE.GetFriendlyName: string;
begin
   Result := 'LABRE DX Contest';
end;

function TContestLABRE.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestLABRE.GetExchangeKind: ExchangeType;
begin
   Result := RSTDomesticOrDXQTHExchange;
end;

function TContestLABRE.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQTH;
end;

function TContestLABRE.ParseReceivedExchangeFormat(const aText: string;
                                                   aParsers: TExchangeParsers;
                                                   var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTDomesticOrDXQTH(aText, aExch);
end;

function TContestLABRE.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

procedure TContestLABRE.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.State;
end;

function TContestLABRE.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                               const aQso: ContestExchange;
                                               const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTState(aMy, aQso, aCtx);
end;

function TContestLABRE.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                   const aQso: ContestExchange;
                                                   const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQTHOrDXQTH(aMy, aQso, aCtx);
end;

function TContestLABRE.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfQSOByMode, cfMultByBand];
end;

function TContestLABRE.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7a, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestLABRE.DescribeSession(const aStation: TStationContext;
                                        aSession: TSessionDefaults);
begin
   aSession.SetCQMemory(CW, smkF1, 'CQ TEST \ \ LABRE');
   aSession.SetCQMemory(CW, smkF2, 'CQ TEST \ \ LABRE');
   aSession.CQExchangeCW := EXCHANGE_MESSAGE;
   aSession.SPExchangeCW := EXCHANGE_MESSAGE;
   aSession.QSLCW := '73 \ ';
   (* THE RECEIVED QTH IS SHOWN AND EXPORTED AS LOGGED (2026-11-20). PostUnit's
     Cabrillo writer said so for this contest by its NAME --
     `Settings.Contest.Name = 'LABRE'` in CabrilloReceivedQTH, since D7 -- and
     that arm is deleted for this statement, which the writer and the log
     window read through LITERAL DOMESTIC QTH. A PY station's state is its own
     brazil.dom key, so only a DX station's column differs from the resolved
     reading. As for every contest that states it, an operator's later
     LITERAL DOMESTIC QTH = FALSE now wins; the name arm overrode it. *)
   aSession.LiteralDomesticQTH := True;
   (* "For stations outside Brazil: shall inform RS(T) followed by a 2-digit code
      for the continent where the station is based" (issue 577). Every entity
      that begins with PY is Brazil's. A value entered for this contest stands. *)
   if (Copy(string(aStation.MyCountry), 1, 2) <> 'PY') and
      (not aStation.MyStateStatedForContest)           then
      begin
      aSession.SentState := '';
      if aStation.MyContinent <> UnknownContinent then
         begin
         aSession.SentState := ContinentTypeSA[aStation.MyContinent];
         end;
      end;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts. *)
procedure TContestLABRE.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.AskFieldWithComment(TC_LABRE, ncfMyState);
end;

(* A DX MULTIPLIER AT EVERY STATION -- M11 S4 part 2, 2026-10-14: the trait
   this class stated (`ARRLDXCC`) until the kind was deleted. *)
function TContestLABRE.HasDXMultiplier: boolean;
begin
   Result := True;
end;

(* THE DX MULTIPLIER KEY -- M11 S4, 2026-10-14, moved from LOGDUPE.GetDXQTH.
   Every country counts: the key is the CTY country -- GetDXQTH's `else`
   arm, for the session's ARRLDXCC. *)
function TContestLABRE.DXMultiplierKey(const aQso: ContestExchange;
                                       out aKey: DXMultiplierString): boolean;
begin
   aKey := aQso.QTH.CountryID;
   Result := True;
end;

(* THE CTY COUNTRY LIST -- M11 S4, 2026-10-14, moved from uSettingsEffects.
   DXCC only, at every station -- the ARRLDXCC kind was in the ARRL set. *)
function TContestLABRE.CountryMode: CountryModeType;
begin
   Result := ARRLCountryMode;
end;


(* THE DOMESTIC QTH IS LOOKED UP IN THIS CONTEST'S DOMESTIC FILE, at every
   station -- M11 S6 part 1b, 2026-10-14. It was the session's
   `= DomesticFile` (the trait); see TContestBase.UsesDomesticFile. *)
function TContestLABRE.UsesDomesticFile: boolean;
begin
   Result := True;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never derived). *)
function TContestLABRE.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColDXMult,
                                         logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestLABRE.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode; the contest states it.
   blank: Several modes; no sponsor rules on file, so the operator picks. *)
function TContestLABRE.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(LABRE, TContestLABRE);

end.
