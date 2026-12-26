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

(* THE ARRL 10-METER CONTEST.

  The ContestsArray row this class states, verbatim:

   Email: '10meter@arrl.org';  DF: 'arrl10';  WA7BNM: 199;  QRZRUID: 14;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: DomesticFile;  P: 0;  AE: RSTDomesticQTHOrQSONumberExchange;
   XM: ARRLDXCCWithNoUSACanadaKH6OrKL7;  QP: ARRL10QSOPointMethod;
   ADIFName: '';  CABName: '';
   FriendlyName: 'ARRL 10-Meter Contest'

  Blank CABName and ADIFName resolve to the enum's spelling, 'ARRL-10'.

  WHY IT HAS A CLASS. Milestone M7b (2026-10-02) gives every classless
  contest one, and a registered class is the contest's scorer, set-up,
  export, import, parse and final score from the moment it exists -- so the
  whole contest is transcribed here, exactly: the row above as literals
  (Test_MovedRowValuesStillMatchTheArray), and every legacy arm that named it.
  The contest matrix is the proof: every line of its record but
  `contest.class` is unchanged.

  SCORING: ARRL10QSOPointMethod -- 4 on CW, 2 otherwise.

  SET-UP: 10 m; DXCC without the ARRL-section countries; multiple bands
  off; K, VE, KH6, KL and XE are the domestic countries. *)
unit uContestARRL10;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase,
   (* TCallHistoryFields, chf... -- CallHistoryFields. *)
   uCallHistory;

type
   TContestARRL10 = class(TContestBase)
   protected
      (* PROTECTED, MATCHING THE BASE -- callers use the properties,
         descendants override the getters. Every getter below states
         the ContestsArray row quoted above. *)
      (* W/VE (Alaska and Hawaii included) and XE send a state or province;
         a number typed for one is refused (ARRL 10 rules, 4.2 to 4.4). A
         MARITIME MOBILE (/MM) sends its ITU REGION, 1, 2 or 3 (the sponsor:
         "MARITIME MOBILE stations send their ITU REGION (1, 2 or 3)"): the
         number is stored as RcvdITURegion, never as a serial, and any other
         number is refused. An aeronautical mobile (/AM) and a VE0 call that
         is not /MM keep their number as a serial, exactly as before -- the
         rule names maritime mobiles only (2026-12-15). *)
      function ParseReceivedExchange(const aText: string;
                                     const aSession: TReceivedExchangeSession;
                                     var aExch: ContestExchange;
                                     out aErrorMessage: string): boolean; override;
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
      (* 10 m and nothing else -- issue 56; see the body. *)
      function UsesBand(aBand: BandType): boolean; override;
   public
      (* SET-UP -- see TContestBase.DescribeSession. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
   public
      (* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's, moved here at
         M9a. See TContestBase.DescribeNewContestPrompts. *)
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
      function DescribeNewContestHome(out aHome: TNewContestHome): boolean; override;
   protected
      (* THE CABRILLO HEADER -- M9a. *)
      function GetRequiresCabrilloLocation: boolean; override;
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
      (* THE ITU REGION MULTIPLIER (rule 5.2.4) -- see the body of
         PrefixMultiplierKey. *)
      function HasPrefixMultiplier: boolean; override;
      function PrefixMultiplierKey(const aQso: ContestExchange;
                                   out aKey: PrefixMultiplierString): boolean; override;
      function PrefixSheetKey(const aQso: ContestExchange): PrefixMultiplierString; override;
      (* AN IMPORTED /MM RECORD'S REGION -- the parse's rule, read back from
         what our export writes. See the body. *)
      procedure ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                const aSession: TADIFImportSession;
                                var aExch: ContestExchange); override;
      (* A /MM RECORD CARRYING A NUMBER THAT IS NO REGION -- see the body. *)
      function LoggedQSORefusal(const aQso: ContestExchange): string; override;
      (* One bad region number does not cost the operator the file (issue 473). *)
      function ImportSkipsRefusedRecord: boolean; override;
      (* A /MM STATION EARNS ITS REGION ONLY -- no country, no state. See
         TContestBase.CountsAsMultiplier (M8). *)
      function CountsAsMultiplier(const aQso: ContestExchange;
                                  aKind: RemainingMultiplierType): boolean; override;
      (* THE SRX_STRING: a /MM QSO's region, not a serial. See
         TContestBase.FormatADIFReceivedExchange. *)
      function FormatADIFReceivedExchange(const aQso: ContestExchange;
                                          aExchangeCarriesRST: boolean): string; override;
   public
      (* THE DOMESTIC FILE -- see TContestBase.UsesDomesticFile (M11 S6). *)
      function UsesDomesticFile: boolean; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesDomesticQTH: boolean; override;
   protected
      (* THE SPONSOR'S LOG PORTAL -- see TContestBase.SubmitsLogToARRL. *)
      function GetSubmitsLogToARRL: boolean; override;
      (* THE TOTALS GRID'S PREFIX ROW SAYS REGIONS -- a label only; interim
         until issue 468. See the body. *)
      function GetTotalsDisplay: TTotalsDisplay; override;
   public
      (* WHAT THE CALL HISTORY FILE PREFILLS --
         THE STATE OR PROVINCE -- the site file ARRL-10M carries Call, Exch1,
         UserText (read 2026-11-20), Exch1 being the state, province or
         district. The log remembers the QTH alone for this exchange.
         See TContestBase.CallHistoryFields. *)
      function CallHistoryFields: TCallHistoryFields; override;

      (* THE SITE'S FILE STEM, typed here: it is not the Cabrillo name
         for every contest. See TContestBase.CallHistorySiteName. *)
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
   (* ValChecked -- an imported region's digits. FIRST, so SysUtils'
      UpperCase still wins over its own. *)
   utils_text,
   SysUtils,        (* CharInSet, UpperCase *)
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   uDXMultiplierKey,
   uContestRegistry,
   (* MaritimeMobileStation -- the ITU region rule. *)
   uCallSignRoutines,
   (* FixedModePoints -- the helper for a number per mode. *)
   uContestFixedPoints,
   (* SNewContestBox* -- the box names what is sent (issue 167). *)
   uAppStrings,
   uTR4WStrings;

(* AN ITU REGION IS 1, 2 OR 3 -- rule 4.4 ("Maritime mobile stations also
   send their ITU region (1-3)"). The ONE statement of the range, asked by
   the typed parse, the ADIF import and the refusal. *)
function IsITURegion(aValue: integer): boolean;
begin
   Result := (aValue >= 1) and
             (aValue <= 3);
end;

function TContestARRL10.ParseReceivedExchange(const aText: string;
                                              const aSession: TReceivedExchangeSession;
                                              var aExch: ContestExchange;
                                              out aErrorMessage: string): boolean;
var
   call: string;
   i: integer;
begin
   Result := inherited ParseReceivedExchange(aText, aSession, aExch, aErrorMessage);
   if not Result then
      begin
      Exit;
      end;
   (* Letters mean a state or province was typed; the parse judged it. *)
   for i := 1 to Length(aText) do
      begin
      if CharInSet(aText[i], ['A'..'Z', 'a'..'z']) then
         begin
         Exit;
         end;
      end;
   call := UpperCase(string(aExch.Callsign));
   (* A MARITIME MOBILE'S NUMBER IS ITS ITU REGION (2026-12-15). Asked
      before the domestic-call guard below, because it needs no service.
      The region goes in its own field and the serial is cleared (0, which
      writes no SRX and no serial column). NOTHING IS WRITTEN TO Prefix
      (2026-12-16, NY4I: "That is reusing a field"): the sheet derives the
      region key from RcvdITURegion through PrefixSheetKey. *)
   if MaritimeMobileStation(call) then
      begin
      if IsITURegion(aExch.NumberReceived) then
         begin
         aExch.RcvdITURegion := byte(aExch.NumberReceived);
         aExch.NumberReceived := 0;
         end
      else
         begin
         aExch.RcvdITURegion := 0;
         Result := False;
         aErrorMessage := SExchangeImproperITURegion;
         end;
      Exit;
      end;
   if not Assigned(Station.IsDomesticCountryCall) then
      begin
      Exit;
      end;
   (* /AM and VE0 keep their number as a serial, as before the region rule:
      the sponsor's region rule names maritime mobiles only. (VE0 was kept
      here as a Canadian maritime mobile; a VE0 call that is not /MM still
      is.) *)
   if (Copy(call, Length(call) - 2, 3) = '/AM') or
      (Copy(call, 1, 3) = 'VE0')                then
      begin
      Exit;
      end;
   if Station.IsDomesticCountryCall(string(aExch.Callsign)) then
      begin
      Result := False;
      aErrorMessage := TC_IMPROPERDOMESITCQTH;
      end;
end;

procedure TContestARRL10.CalculateQSOPoints(var aQso: ContestExchange);
begin
   aQso.QSOPoints := FixedModePoints(aQso.Mode, 4, 2, 2);
end;

(* THE BANDS: 10 m ONLY -- issue 56 (NY4I, 2024-12-14: "Mult needs for AZ
   ... show all the bands"), and Q98 S3's single-band statement. The
   contest's name says so, its own set-up says so (DescribeSession:
   Band10, MultipleBands off), and DXLog's ARRL_10.txt states BANDS=10.
   Until this statement the class inherited the base's "every band", so
   every needs strip and the totals headers offered 160-15 m. A QSO on any
   other band is logged, scores 0 and earns no multiplier (design 7.4,
   8.2v) -- as in ARRL 160. The modes (DXLog: CW;SSB) are NOT stated here:
   that is the other half of S3 and changes what a digital QSO scores. *)
function TContestARRL10.UsesBand(aBand: BandType): boolean;
begin
   Result := aBand = Band10;
end;

function TContestARRL10.GetDisplayName: string;
begin
   Result := 'ARRL 10-Meter Contest';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-17).
   CANDIDATE: date taken from a calendar, not yet checked against the
   sponsor's rules. *)
function TContestARRL10.GetSchedule: string;
begin
   Result := 'second full weekend of December at 00:00 UTC for 48h';
end;

function TContestARRL10.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it resolves
      to. *)
   Result := 'ARRL-10';
end;

function TContestARRL10.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and
      import matches it (M1). *)
   Result := 'ARRL-10';
end;

function TContestARRL10.GetWA7BNMId: integer;
begin
   Result := 199;
end;

function TContestARRL10.GetQRZRUId: integer;
begin
   Result := 14;
end;

function TContestARRL10.GetSubmissionEmail: string;
begin
   Result := '10meter@arrl.org';
end;

function TContestARRL10.GetDomesticFileName: string;
begin
   Result := 'arrl10';
end;

function TContestARRL10.GetFriendlyName: string;
begin
   Result := 'ARRL 10-Meter Contest';
end;

function TContestARRL10.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestARRL10.GetExchangeKind: ExchangeType;
begin
   Result := RSTDomesticQTHOrQSONumberExchange;
end;

function TContestARRL10.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQSONumberQTH;
end;

function TContestARRL10.ParseReceivedExchangeFormat(const aText: string;
                                                    aParsers: TExchangeParsers;
                                                    var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTDomesticQTHOrQSONumber(aText, aExch);
end;

procedure TContestARRL10.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteRSTStateOrQSONumber;
end;

function TContestARRL10.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestARRL10.GetADIFSentExchange(const aMy: TMyStationExchange;
                                            const aQso: ContestExchange): string;
begin
   Result := ADIFSentRSTStateOrQSONumber(aMy, aQso);
end;

procedure TContestARRL10.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.StateOrSerial;
end;

function TContestARRL10.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                const aQso: ContestExchange;
                                                const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTStateOrQSONumber(aMy, aQso, aCtx);
end;

function TContestARRL10.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                    const aQso: ContestExchange;
                                                    const aCtx: TCabrilloQSOContext): string;
begin
   (* A /MM QSO's received column is its ITU REGION (2026-12-15), written
      as the QTH branch of the helper writes a state: '599 3  '. *)
   if aQso.RcvdITURegion in [1..3] then
      begin
      Result := SysUtils.Format('%-3s %-3s', [aCtx.RSTReceived, IntToStr(aQso.RcvdITURegion)]);
      end
   else
      begin
      Result := CabrilloReceivedRSTQTHOrQSONumber(aMy, aQso, aCtx);
      end;
end;

function TContestARRL10.GetFlags: TContestFlags;
begin
   Result := [cfQSOByMode, cfMultByMode];
end;

function TContestARRL10.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7b, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestARRL10.DescribeSession(const aStation: TStationContext;
                                         aSession: TSessionDefaults);
begin
   aSession.Band := Band10;
   aSession.MultipleBands := False;
   aSession.AddDomesticCountries(DomesticCountriesKVEKH6KL);
   aSession.AddDomesticCountry('XE');
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   The same steps on choosing stood for ARRL160, ARRL_RTTY_ROUNDUP,
   CQ160CW, CQ160SSB, CQWWRTTY.
   The same steps on ticking the box stood for ARRL160, ARRLDXCW,
   ARRL_RTTY_ROUNDUP.
   Each contest holds its own copy (design 1.4), so a sponsor
   changing one changes one. *)
procedure TContestARRL10.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.OfferIAmInCaption(SNewContestBoxInNorthAmerica);
   aPrompts.AskFieldWithCommentAndLabelWhenInside(TC_ENTERTHEQTHTHATYOUWANTTOSEND, ncfMyState,
                                                  SNewContestStateProvinceLabel);
end;

(* THE "I SEND A STATE OR PROVINCE" BOX IS THIS CONTEST'S DOMESTIC LIST -- issue
   167; the continent until review M16 (2026-11-16). Ticking it asks for the
   QTH to send, which the stations of DescribeSession's list send (K, VE,
   KH6, KL, XE): a KH6 entrant (Oceania) was questioned for ticking it and a
   KP4 (North America, a DX station here) was not. *)
function TContestARRL10.DescribeNewContestHome(out aHome: TNewContestHome): boolean;
begin
   Result := HomeIsDomesticCountries(aHome);
end;

(* THE CABRILLO FILE IS NOT STARTED WITHOUT A LOCATION -- PostUnit's guard,
   which named this contest and Winter Field Day, moved here at M9a
   (2026-10-02). Each holds its own copy (design 1.4). *)
function TContestARRL10.GetRequiresCabrilloLocation: boolean;
begin
   Result := True;
end;

(* A DX MULTIPLIER AT EVERY STATION -- M11 S4 part 2, 2026-10-14: the trait
   this class stated (`ARRLDXCCWithNoARRLSections`) until the kind was
   deleted. *)
function TContestARRL10.HasDXMultiplier: boolean;
begin
   Result := True;
end;

(* THE DX MULTIPLIER KEY -- M11 S4, 2026-10-14, moved from LOGDUPE.GetDXQTH.
   Every country but the ARRL section countries -- the
   ARRLDXCCWithNoARRLSections arm. *)
function TContestARRL10.DXMultiplierKey(const aQso: ContestExchange;
                                        out aKey: DXMultiplierString): boolean;
begin
   aKey := '';
   Result := False;
   (* A MARITIME MOBILE IS NO DXCC ENTITY (rule 5.2.4 counts its region
      instead). CTY.DAT already gives a MM/ call no country (uctydat's
      lookup exits for a StandardCall beginning 'MM/'), so the key was ''
      and SetMultFlags counted nothing; this states it rather than leaning
      on the lookup. True with '': the key is empty. *)
   if MaritimeMobileStation(string(aQso.Callsign)) then
      begin
      Result := True;
      Exit;
      end;
   if not IsARRLSectionCountry(aQso.QTH.CountryID) then
      begin
      aKey := aQso.QTH.CountryID;
      Result := True;
      end;
end;

(* THE CTY COUNTRY LIST -- M11 S4, 2026-10-14, moved from uSettingsEffects.
   DXCC only, at every station. *)
function TContestARRL10.CountryMode: CountryModeType;
begin
   Result := ARRLCountryMode;
end;

(* THE ITU REGION MULTIPLIER -- rule 5.2.4 ("ITU REGIONS"), with 5.2.1
   ("Multipliers count once on phone and once on CW"), 2026-12-15.

   WHY THE PREFIX SHEET. The DX sheet is keyed on the worked call's CTY
   country index (LOGDUPE.SetMultFlags asks mo.IsDXMult on it), so a region
   cannot ride DXMultiplierKey: a /MM call has no country. The prefix sheet
   is the string-keyed one, as South Dakota's grid and Atlantic Canada's
   province are. The key is 'R' and the region (R1, R2, R3), never a bare
   digit, so it cannot be mistaken for a call prefix. The mode split is the
   sheet's own: cfMultByMode (GetFlags). At most three per mode.

   True with '' for every other QSO -- "the key is empty", NOT "leave it as
   it was", so a rescore of a QSO whose region was edited away clears it. *)
function TContestARRL10.HasPrefixMultiplier: boolean;
begin
   Result := True;
end;

function TContestARRL10.PrefixMultiplierKey(const aQso: ContestExchange;
                                            out aKey: PrefixMultiplierString): boolean;
begin
   (* WHAT THE RECORD'S Prefix FIELD HOLDS: nothing, for every QSO of this
      contest (2026-12-16) -- as before the region rule, when this contest
      had no prefix multiplier and nothing wrote the field. The region is not
      a prefix; its key is PrefixSheetKey's, from RcvdITURegion. *)
   aKey := '';
   Result := True;
end;

(* THE SHEET'S KEY: R1, R2 or R3 for a /MM QSO with a region, else ''. *)
function TContestARRL10.PrefixSheetKey(const aQso: ContestExchange): PrefixMultiplierString;
begin
   Result := '';
   if MaritimeMobileStation(string(aQso.Callsign)) and
      IsITURegion(aQso.RcvdITURegion)             then
      begin
      Result := PrefixMultiplierString('R' + IntToStr(aQso.RcvdITURegion));
      end;
end;

(* AN IMPORTED /MM RECORD -- 2026-12-16. Our export writes a /MM QSO's
   SRX_STRING as '599 3' (FormatADIFReceivedExchange) and no SRX (the serial
   is 0). The received text is ImportedReceivedText (the QTH tag, else
   SRX_STRING less the RST), taken BEFORE the base runs.

   THE PARSE'S RULE, for a maritime mobile call only:
     - text with a letter: a state was sent; the base's answer stands, no
       region (the parse exits on letters the same way);
     - one word of digits: the value. 1..3 is the region and the serial is
       0; any other number is left in NumberReceived with no region, and
       LoggedQSORefusal refuses the record -- the import stops with the
       reason (Q112), as RTC's serial 0 does;
     - no text: an SRX tag alone (another logger's file) is the value, by the
       same rule; no SRX either is no region -- none is invented.
   Text of several numeric words (an RST the strip did not match) is not
   guessed at: no region, the base's answer stands.
   Every other call is the base's answer, unchanged: a DX call's '599 3'
   stays its serial. *)
procedure TContestARRL10.ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                         const aSession: TADIFImportSession;
                                         var aExch: ContestExchange);
const
   (* uADIF.InitContestExchangeForParse's "no SRX tag" sentinel. *)
   NO_SRX_TAG = $FFFF;
var
   received: string;
   value: Longint;
   code: integer;
   i: integer;
begin
   received := Trim(ImportedReceivedText(aTemps, aExch));
   inherited ApplyADIFImport(aTemps, aSession, aExch);
   if not MaritimeMobileStation(UpperCase(string(aExch.Callsign))) then
      begin
      Exit;
      end;
   aExch.RcvdITURegion := 0;
   if received = '' then
      begin
      if (aExch.NumberReceived < 0) or
         (aExch.NumberReceived = NO_SRX_TAG) then
         begin
         Exit;
         end;
      value := aExch.NumberReceived;
      end
   else
      begin
      for i := 1 to Length(received) do
         begin
         if not CharInSet(received[i], ['0'..'9']) then
            begin
            Exit;
            end;
         end;
      ValChecked(received, value, code);
      if code <> 0 then
         begin
         Exit;
         end;
      end;
   if IsITURegion(value) then
      begin
      aExch.RcvdITURegion := byte(value);
      aExch.NumberReceived := 0;
      end
   else
      begin
      aExch.NumberReceived := value;
      end;
end;

(* A /MM RECORD WITH NO REGION AND A RECEIVED NUMBER THAT IS NO REGION IS
   REFUSED -- 2026-12-16, the import's report of a bad value (NY4I: never
   trust an input file). Asked by ImportFromADIF (the record is skipped and
   reported, ImportSkipsRefusedRecord) and Edit QSO's save. 0, -1 and the import's no-SRX sentinel are "no
   number" and are taken; so is a number 1..3 with no region (a row logged
   before schema 16 stored the region as a serial; it is not refused). *)
function TContestARRL10.LoggedQSORefusal(const aQso: ContestExchange): string;
begin
   Result := '';
   if MaritimeMobileStation(UpperCase(string(aQso.Callsign))) and
      (aQso.RcvdITURegion = 0)                                and
      (aQso.NumberReceived > 0)                               and
      (aQso.NumberReceived <> $FFFF)                          and
      (not IsITURegion(aQso.NumberReceived))                  then
      begin
      Result := SExchangeImproperITURegion;
      end;
end;

function TContestARRL10.ImportSkipsRefusedRecord: boolean;
begin
   Result := True;
end;

(* A MARITIME MOBILE EARNS ITS REGION AND NOTHING ELSE: not a country (5.2.3)
   and not a state (5.2.2). Its exchange is a number, so it carries no state,
   and DXMultiplierKey gives it no country -- this refuses both kinds anyway,
   so a /MM QSO typed with letters cannot earn one. Every other QSO counts
   every kind, as before. *)
function TContestARRL10.CountsAsMultiplier(const aQso: ContestExchange;
                                           aKind: RemainingMultiplierType): boolean;
begin
   Result := True;
   if MaritimeMobileStation(string(aQso.Callsign)) then
      begin
      Result := aKind = rmPrefix;
      end;
end;

(* THE SRX_STRING OF A /MM QSO: the report and the region, from the field --
   not ResolveSRXString's text. Every other QSO is the base's, unchanged. *)
function TContestARRL10.FormatADIFReceivedExchange(const aQso: ContestExchange;
                                                   aExchangeCarriesRST: boolean): string;
begin
   if aQso.RcvdITURegion in [1..3] then
      begin
      if aExchangeCarriesRST then
         begin
         Result := IntToStr(aQso.RSTReceived) + ' ' + IntToStr(aQso.RcvdITURegion);
         end
      else
         begin
         Result := IntToStr(aQso.RcvdITURegion);
         end;
      end
   else
      begin
      Result := inherited FormatADIFReceivedExchange(aQso, aExchangeCarriesRST);
      end;
end;


(* THE DOMESTIC QTH IS LOOKED UP IN THIS CONTEST'S DOMESTIC FILE, at every
   station -- M11 S6 part 1b, 2026-10-14. It was the session's
   `= DomesticFile` (the trait); see TContestBase.UsesDomesticFile. *)
function TContestARRL10.UsesDomesticFile: boolean;
begin
   Result := True;
end;

(* THE SPONSOR'S LOG PORTAL -- an ARRL contest, whose log goes to the
   ARRL's submission site (TContestBase.SubmitsLogToARRL, 2026-11-11). *)
function TContestARRL10.GetSubmitsLogToARRL: boolean;
begin
   Result := True;
end;

(* THE TOTALS GRID'S PREFIX ROW SAYS REGIONS (NY4I, 2026-12-16). The ITU
   region multiplier (rule 5.2.4) is counted on the prefix sheet
   (PrefixSheetKey), so the row read 'Prefixes' for a contest that has no
   prefix multiplier. A label only, as South Dakota's 'Grids' is. INTERIM:
   issue 468 gives the region its own multiplier kind, and this goes with
   it. *)
function TContestARRL10.GetTotalsDisplay: TTotalsDisplay;
begin
   Result := inherited GetTotalsDisplay;
   Result.PrefixMultsCaption := STotalsRegionMults;
   Result.PrefixMultsCaptionCW := 'CW Regs';
   Result.PrefixMultsCaptionPhone := 'Ph Regs';
end;

function TContestARRL10.CallHistoryFields: TCallHistoryFields;
begin
   Result := CallHistoryFieldList([chfExch1]);
end;

function TContestARRL10.CallHistorySiteName: string;
begin
   Result := 'ARRL-10M';
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never a default): the serial or state and the DX multiplier. *)
function TContestARRL10.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColDXMult, logColQTH,
                                           logColITURegion];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). The ITU region a maritime mobile sends (RcvdITURegion, 2026-12-16). *)
function TContestARRL10.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [csvITURegion];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode. Blank: CW, phone and mixed are categories the entrant chooses. *)
function TContestARRL10.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(ARRL10, TContestARRL10);

end.
