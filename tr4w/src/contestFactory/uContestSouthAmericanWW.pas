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

(* THE SOUTH AMERICAN WW CONTEST.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: '';  WA7BNM: 0000;  QRZRUID: 0;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: NoDomesticMults;  P: 0;  AE: RSTAndContinentExchange;
   XM: NoDXMults;  QP: SouthAmericanWWQSOPointMethod;
   ADIFName: '';  CABName: '';
   FriendlyName: ''

  Blank CABName, ADIFName and FriendlyName resolve to the enum's spelling, 'SOUTH AMERICAN WW'.

  WHY IT HAS A CLASS. Milestone M7b (2026-10-02) gives every classless
  contest one -- this is batch 2 -- and a registered class is the contest's
  scorer, set-up, export, import, parse and final score from the moment it
  exists, so the whole contest is transcribed here, exactly: the row above
  as literals (Test_MovedRowValuesStillMatchTheArray), and every legacy arm
  that named it, each arm deleted from the shared code it stood in. The
  contest matrix is the proof: every line of its record but `contest.class`
  is unchanged.

  SCORING: SouthAmericanWWQSOPointMethod -- a South American station: 2 in
  South America, 10 outside it; anyone else: 10 for South America, 2
  otherwise.

  SET-UP, both branches stated (the arm stated both): a South American
  station counts non-South-American prefixes, anyone else South American
  ones. *)
unit uContestSouthAmericanWW;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestSouthAmericanWW = class(TContestBase)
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

      (* Its yes/no facts -- see TContestBase.GetFlags (M10 S5). *)
      function GetFlags: TContestFlags; override;
      function GetIsUSQSOParty: boolean; override;
      (* THE CONTEST'S OWN RULE -- see the header. Protected, as on
         TContestBase: ScoreQSO is the one public scoring entry. *)
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
   public
      (* DOES IT HAVE A PREFIX MULTIPLIER AT THIS STATION? -- see
         TContestBase.HasPrefixMultiplier (M11 S3 part 2). *)
      function HasPrefixMultiplier: boolean; override;
      (* THE PREFIX MULTIPLIER -- see TContestBase.PrefixMultiplierKey
         (M11 S3). *)
      function PrefixMultiplierKey(const aQso: ContestExchange;
                                   out aKey: PrefixMultiplierString): boolean; override;
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   uContestRegistry;

(* SouthAmericanWWQSOPointMethod -- the legacy LOGSTUFF arm for this
   contest's point method, moved here as it stood (M7b batch 2). The arm
   was deleted at M10 S3; see git history or the D7 tree. *)
procedure TContestSouthAmericanWW.CalculateQSOPoints(var aQso: ContestExchange);
begin
   if Station.MyContinent = SouthAmerica then
      begin
      if aQso.QTH.Continent = SouthAmerica then
         begin
         aQso.QSOPoints := 2;
         end
      else
         begin
         aQso.QSOPoints := 10;
         end;
      end
   else if aQso.QTH.Continent = SouthAmerica then
      begin
      aQso.QSOPoints := 10;
      end
   else
      begin
      aQso.QSOPoints := 2;
      end;
end;

function TContestSouthAmericanWW.GetDisplayName: string;
begin
   Result := 'SOUTH AMERICAN WW';
end;

function TContestSouthAmericanWW.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it resolves
      to. *)
   Result := 'SOUTH AMERICAN WW';
end;

function TContestSouthAmericanWW.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and
      import matches it (M1). *)
   Result := 'SOUTH AMERICAN WW';
end;

function TContestSouthAmericanWW.GetWA7BNMId: integer;
begin
   Result := 0;
end;

function TContestSouthAmericanWW.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestSouthAmericanWW.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestSouthAmericanWW.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestSouthAmericanWW.GetFriendlyName: string;
begin
   (* The row's FriendlyName is blank; this is the enum's spelling it
      resolves to. *)
   Result := 'SOUTH AMERICAN WW';
end;

function TContestSouthAmericanWW.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestSouthAmericanWW.GetExchangeKind: ExchangeType;
begin
   Result := RSTAndContinentExchange;
end;

function TContestSouthAmericanWW.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQTH;
end;

function TContestSouthAmericanWW.ParseReceivedExchangeFormat(const aText: string;
                                                             aParsers: TExchangeParsers;
                                                             var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTAndContinent(aText, aExch);
end;

procedure TContestSouthAmericanWW.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteRSTStateOrQSONumber;
end;

function TContestSouthAmericanWW.GetADIFSentExchange(const aMy: TMyStationExchange;
                                                     const aQso: ContestExchange): string;
begin
   Result := ADIFSentRSTState(aMy, aQso);
end;

procedure TContestSouthAmericanWW.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.State;
end;

function TContestSouthAmericanWW.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                         const aQso: ContestExchange;
                                                         const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTState(aMy, aQso, aCtx);
end;

function TContestSouthAmericanWW.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                             const aQso: ContestExchange;
                                                             const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTContinent(aMy, aQso, aCtx);
end;

function TContestSouthAmericanWW.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfQSOByMode, cfMultByBand];
end;

function TContestSouthAmericanWW.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* A PREFIX MULTIPLIER AT EVERY STATION -- M11 S3 part 2, 2026-10-14. Its
   DescribeSession stated one of two prefix kinds at every station, and
   stated nothing else; it went with the kind. *)
function TContestSouthAmericanWW.HasPrefixMultiplier: boolean;
begin
   Result := True;
end;

(* THE PREFIX MULTIPLIER KEY -- M11 S3, 2026-10-14, moved from
   LOGEDIT.SetPrefix.
   From inside South America, everyone else's CTY prefix
   (`NonSouthAmericanPrefixes`); from anywhere else, South America's
   (`SouthAmericanPrefixes`) -- the two kinds DescribeSession chose between,
   by its own station test. *)
function TContestSouthAmericanWW.PrefixMultiplierKey(const aQso: ContestExchange;
                                                     out aKey: PrefixMultiplierString): boolean;
begin
   aKey := '';
   Result := False;
   if Station.MyContinent = SouthAmerica then
      begin
      if aQso.QTH.Continent <> SouthAmerica then
         begin
         aKey := aQso.QTH.Prefix;
         Result := True;
         end;
      end
   else
      begin
      if aQso.QTH.Continent = SouthAmerica then
         begin
         aKey := aQso.QTH.Prefix;
         Result := True;
         end;
      end;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns:
   the prefix multiplier and the received QTH. *)
function TContestSouthAmericanWW.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColPrefixMult, logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestSouthAmericanWW.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode.
   Blank: the contest runs more than one mode and no rule on file
   makes it a one-mode contest, so the entrant picks (NY4I,
   2026-12-15: "if not a dedicated mode, then blank is ok"). *)
function TContestSouthAmericanWW.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(SOUTHAMERICANWW, TContestSouthAmericanWW);

end.
