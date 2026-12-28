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

(* THE BLACK SEA CUP INTERNATIONAL.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: '';  WA7BNM: 470;  QRZRUID: 232;
   Pxm: NoPrefixMults;  ZnM: ITUZones;  AIE: ZoneInitialExchange;
   DM: WYSIWYGDomestic;  P: 0;  AE: RSTZoneOrSocietyExchange;
   XM: BlackSeaCountries;  QP: BSCIQSOPointMethod;
   ADIFName: '';  CABName: '';
   FriendlyName: 'Black Sea Cup International'

  Blank CABName and ADIFName resolve to the enum's spelling, 'BLACK SEA CUP'.

  WHY IT HAS A CLASS. Milestone M7b (2026-10-02) gives every classless
  contest one -- this is batch 2 -- and a registered class is the contest's
  scorer, set-up, export, import, parse and final score from the moment it
  exists, so the whole contest is transcribed here, exactly: the row above
  as literals (Test_MovedRowValuesStillMatchTheArray), and every legacy arm
  that named it, each arm deleted from the shared code it stood in. The
  contest matrix is the proof: every line of its record but `contest.class`
  is unchanged.

  SCORING: BSCIQSOPointMethod -- our own ITU zone 1, our continent 3,
  elsewhere 5; 10 for a Black Sea country or a station sending a QTH that
  starts BS.

  OUR ZONE IS MY ITU ZONE FOR THE QSO -- issue 225 (2026-11-06), as IARU's
  since issue 222: TContestBase.ScoringMyITUZone, the QSO's recorded
  my_itu_zone, or for a QSO that recorded no station the session's ITU zone;
  0 is unknown and earns no same-zone point. It was Station.MyZone (the
  legacy arm's Val of MY ZONE), which is a CQ zone whenever MY ZONE is
  STATED. The sponsor rule is definitive: WA7BNM's calendar (ref 470,
  revised 2026-02-16) -- "1 point per QSO with same ITU Zone, 3 points per
  QSO with different ITU Zone same continent, 5 points per QSO with
  different ITU Zone different continent, 10 points per QSO with Black Sea
  Region countries or BSCC Members"; DXLog's BSCC.txt scores against
  CONFIG->ITUZONE too. The sponsor's page (bscc.ucoz.ru) could not be
  reached; the contest is listed inactive since 2019. Pinned by
  uTestITUZoneContests.

  NOT BUILT, FOR NY4I: DXLog scores an HQ station (an abbreviation, not a
  zone) 1 point; WA7BNM's text says nothing of HQ points, and this class has
  no HQ arm (an HQ in a Black Sea country is 10 here). Issue 225.

  SET-UP: the sent state only (DescribeSession) -- no FoundContest or LogCfg arm named it. *)
unit uContestBSCI;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestBSCI = class(TContestBase)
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
      (* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's, moved here at
         M9a. See TContestBase.DescribeNewContestPrompts. *)
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
      (* SET-UP -- see TContestBase.DescribeSession. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
   public
      (* DOES IT HAVE A DX MULTIPLIER AT THIS STATION? -- see
         TContestBase.HasDXMultiplier (M11 S4 part 2). *)
      function HasDXMultiplier: boolean; override;
      (* THE DX MULTIPLIER -- see TContestBase.DXMultiplierKey (M11 S4). *)
      function DXMultiplierKey(const aQso: ContestExchange;
                               out aKey: DXMultiplierString): boolean; override;
   public
      (* DOES IT HAVE A ZONE MULTIPLIER? -- see
         TContestBase.HasZoneMultiplier (M11 S5 part 2). *)
      function HasZoneMultiplier: boolean; override;
      (* THE ZONE MULTIPLIER -- see TContestBase.ZoneMultiplierCount and
         ZoneMultiplierZones (M11 S5). *)
      function ZoneMultiplierCount: integer; override;
      function ZoneMultiplierZones: TZoneMultiplierZones; override;
   public
      (* THE DOMESTIC QTH -- see TContestBase.DomesticMultiplierFromQTH
         (M11 S6). *)
      function DomesticMultiplierFromQTH(const aText: Str20;
                                         var aMultiplier: Str10;
                                         var aQTH: Str10;
                                         var aFound: boolean): TDomesticQTHAnswer; override;
      (* see TContestBase.DomesticQTHReplacesDXMultiplier (M11 S6). *)
      function DomesticQTHReplacesDXMultiplier: boolean; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesZone: boolean; override;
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
   uCallSignRoutines,
   uTR4WStrings;

(* BSCIQSOPointMethod -- the legacy LOGSTUFF arm for this
   contest's point method, moved here as it stood (M7b batch 2). The arm
   was deleted at M10 S3; see git history or the D7 tree. *)
procedure TContestBSCI.CalculateQSOPoints(var aQso: ContestExchange);
var
   rxCty: CallString;
   myITUZone: integer;
begin
   rxCty := aQso.QTH.CountryID;

   (* MY ITU ZONE FOR THIS QSO, never the stated MY ZONE -- issue 225, see
      the header. 0 is unknown and matches nothing. *)
   myITUZone := ScoringMyITUZone;
   if (myITUZone > 0) and (aQso.Zone = myITUZone) then
      begin
      aQso.QSOPoints := 1;
      end
   else if aQso.QTH.Continent = Station.MyContinent then
      begin
      aQso.QSOPoints := 3;
      end
   else
      begin
      aQso.QSOPoints := 5;
      end;

   if (BlackSeaRegionCountry(rxCty))         or
      (Copy(aQso.QTHString, 1, 2) = 'BS') then
      begin
      aQso.QSOPoints := 10;
      end;
end;

function TContestBSCI.GetDisplayName: string;
begin
   Result := 'Black Sea Cup International';
end;

function TContestBSCI.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it resolves
      to. *)
   Result := 'BLACK SEA CUP';
end;

function TContestBSCI.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and
      import matches it (M1). *)
   Result := 'BLACK SEA CUP';
end;

function TContestBSCI.GetWA7BNMId: integer;
begin
   Result := 470;
end;

function TContestBSCI.GetQRZRUId: integer;
begin
   Result := 232;
end;

function TContestBSCI.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestBSCI.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestBSCI.GetFriendlyName: string;
begin
   Result := 'Black Sea Cup International';
end;

function TContestBSCI.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := ZoneInitialExchange;
end;

function TContestBSCI.GetExchangeKind: ExchangeType;
begin
   Result := RSTZoneOrSocietyExchange;
end;

function TContestBSCI.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTZoneQTH;
end;

function TContestBSCI.ParseReceivedExchangeFormat(const aText: string;
                                                  aParsers: TExchangeParsers;
                                                  var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTZoneOrSociety(aText, aExch);
end;

procedure TContestBSCI.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteRSTStateOrZone(SendsStateAfterZone);
end;

function TContestBSCI.ExchangeCarriesZone: boolean;
begin
   Result := True;
end;

procedure TContestBSCI.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.StateOrZone;
end;

function TContestBSCI.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                              const aQso: ContestExchange;
                                              const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTStateOrZone(aMy, aQso, aCtx);
end;

function TContestBSCI.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                  const aQso: ContestExchange;
                                                  const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQTHOrZone(aMy, aQso, aCtx);
end;

procedure TContestBSCI.DescribeSession(const aStation: TStationContext;
                                       aSession: TSessionDefaults);
begin
   (* The everyday MY STATE is never one of these (issue 577): only what New
      Contest was told is sent. *)
   SendOnlyAStateStatedForThisContest(aStation, aSession);
end;

function TContestBSCI.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfQSOByMode, cfMultByBand];
end;

function TContestBSCI.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   The same steps on choosing stood for IARU.
   The same steps on ticking the box stood for IARU.
   Each contest holds its own copy (design 1.4), so a sponsor
   changing one changes one. *)
procedure TContestBSCI.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.OfferIAmIn(TC_HQ_OR_MEMBER);
   aPrompts.AskFieldWithCommentWhenInside('', ncfMyState);
end;

(* A DX MULTIPLIER AT EVERY STATION -- M11 S4 part 2, 2026-10-14: the trait
   this class stated (`BlackSeaCountries`) until the kind was deleted. *)
function TContestBSCI.HasDXMultiplier: boolean;
begin
   Result := True;
end;

(* THE DX MULTIPLIER KEY -- M11 S4, 2026-10-14, moved from LOGDUPE.GetDXQTH.
   The Black Sea region's countries -- the BlackSeaCountries arm. *)
function TContestBSCI.DXMultiplierKey(const aQso: ContestExchange;
                                      out aKey: DXMultiplierString): boolean;
begin
   aKey := '';
   Result := False;
   if BlackSeaRegionCountry(aQso.QTH.CountryID) then
      begin
      aKey := aQso.QTH.CountryID;
      Result := True;
      end;
end;

(* THE ZONE MULTIPLIER -- M11 S5, 2026-10-14: the ITU zones, at every
   station. What the trait's ITUZones gave LOGDUPE's zone count and the
   zone-list readers (LOGEDIT, POSTUNIT) through the session kind until
   S5. *)
function TContestBSCI.ZoneMultiplierCount: integer;
begin
   Result := ITU_ZONE_MULTIPLIERS;
end;

(* IT HAS A ZONE MULTIPLIER, AT EVERY STATION -- M11 S5 part 2,
   2026-10-14: the answer the session kind gave (`kind <> NoZoneMults`)
   before the kind was deleted. *)
function TContestBSCI.HasZoneMultiplier: boolean;
begin
   Result := True;
end;

function TContestBSCI.ZoneMultiplierZones: TZoneMultiplierZones;
begin
   Result := zmzITUZones;
end;


(* THE DOMESTIC QTH -- M11 S6 part 1, 2026-10-14, moved from LOGDOM.GetDomQTH's
   WYSIWYGDomestic arm (the trait): the text as received is both the multiplier and
   the QTH, cut to the field's ten characters, and it is always found. *)
function TContestBSCI.DomesticMultiplierFromQTH(const aText: Str20;
                                                var aMultiplier: Str10;
                                                var aQTH: Str10;
                                                var aFound: boolean): TDomesticQTHAnswer;
begin
   aMultiplier := aText;
   aQTH := aText;
   aFound := True;
   Result := dqaDecided;
end;

(* A DOMESTIC QTH TAKES THE PLACE OF THE DX MULTIPLIER -- M11 S6 part 1,
   moved from LOGDUPE.GetDXQTH's `= WYSIWYGDomestic` guard (the trait). See
   TContestBase.DomesticQTHReplacesDXMultiplier. *)
function TContestBSCI.DomesticQTHReplacesDXMultiplier: boolean;
begin
   Result := True;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never a default): the zone or member, the country and the zone multiplier. *)
function TContestBSCI.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColDXMult, logColZoneMult, logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestBSCI.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode. Blank: no rules text in the tree names its mode categories. *)
function TContestBSCI.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(BSCI, TContestBSCI);

end.
