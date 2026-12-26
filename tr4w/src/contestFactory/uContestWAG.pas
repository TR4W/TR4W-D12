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

(* THE WORKED ALL GERMANY CONTEST.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: '';  WA7BNM: 163;  QRZRUID: 74;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: NoDomesticMults;  P: 0;  AE: RSTAndQSONumberOrDomesticQTHExchange;
   XM: NoDXMults;  QP: WAGQSOPointMethod;  ADIFName: '';
   CABName: '';  FriendlyName: 'Worked All Germany Contest'

  Blank ADIFName and CABName are the enum's spelling, 'WAG'.

  WHY IT HAS A CLASS NOW. M4 (2026-10-01) made every contest format its own
  export, and this contest's rule was a `Contest = WAG` test inside a shared
  exporter -- which the base may never contain. A class to hold that rule
  needed the whole row and the scoring arm with it, because registering a
  class makes the class this contest's scorer too. Both are transcribed
  exactly; Test_MovedRowValuesStillMatchTheArray holds the row, and the
  contest matrix the scoring and the export -- every line of its record
  but `contest.class` is unchanged, which is the proof. EXCHANGE PARSING
  (M5b) and set-up (M7a) have moved since.

  SCORING IS WAGQSOPointMethod, transcribed exactly. A German station (our
  country DL): 1 for another German, 3 for a European, 5 otherwise. Anyone
  else: 3 for a German, 0 otherwise.

  ITS ADIF FIELD: a German station's DOK goes to the DOK tag -- the WAG arm
  of postunit's EmitContestSpecificTailForExport. Import does not read DOK
  back (uADIF has no DOK field) -- M5's. *)
unit uContestWAG;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestWAG = class(TContestBase)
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
      (* EVERY WORD RECEIVED IS RS(T), A SERIAL, NM OR A DOK (NY4I,
         2026-12-16) -- uDomesticKey.IsDARCExchangeWord; any other is refused
         before the format's parse. A DL station's exchange must carry its
         DOK or NM (see the body). *)
      function ParseReceivedExchange(const aText: string;
                                     const aSession: TReceivedExchangeSession;
                                     var aExch: ContestExchange;
                                     out aErrorMessage: string): boolean; override;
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
      function EmitADIFContestFields(const aQso: ContestExchange): string; override;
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
      function DescribeNewContestHome(out aHome: TNewContestHome): boolean; override;
   public
      (* WHERE ON THE BAND, IN WHICH MODE, THE SPONSOR WANTS NO WAG QSO --
         M9b; by mode since 2026-12-16. See the body. *)
      function CallEntryFrequencyWarning(aFreqKHz: integer;
                                         aMode: ModeType): string; override;
   public
      (* DOES IT HAVE A DX MULTIPLIER AT THIS STATION? -- see
         TContestBase.HasDXMultiplier (M11 S4 part 2). *)
      function HasDXMultiplier: boolean; override;
      (* THE DX MULTIPLIER -- see TContestBase.DXMultiplierKey (M11 S4). *)
      function DXMultiplierKey(const aQso: ContestExchange;
                               out aKey: DXMultiplierString): boolean; override;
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
      (* NM COUNTS AS NO DOMESTIC MULTIPLIER -- see the body and
         TContestBase.CountsAsMultiplier. *)
      function CountsAsMultiplier(const aQso: ContestExchange;
                                  aKind: RemainingMultiplierType): boolean; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesDomesticQTH: boolean; override;
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   (* RDADistrictKey, DOKKey, GridSquareKey, GridFieldKey -- the shared
      domestic-QTH shapes (M11 S6). *)
   uDomesticKey,
   SysUtils, uContestRegistry,
   (* EmitADIFField -- the tag spellings are ADIF's. *)
   uADIF,
   (* SExchangeImproperDOKOrSerial, SExchangeGermanStationSendsDOKOrNM *)
   uAppStrings,
   uTR4WStrings;

procedure TContestWAG.CalculateQSOPoints(var aQso: ContestExchange);
begin
   if Station.MyCountry = 'DL' then
      begin
      if aQso.QTH.CountryID = 'DL' then
         begin
         aQso.QSOPoints := 1;
         end
      else if aQso.QTH.Continent = Europe then
         begin
         aQso.QSOPoints := 3;
         end
      else
         begin
         aQso.QSOPoints := 5;
         end;
      end
   else
      begin
      if aQso.QTH.CountryID = 'DL' then
         begin
         aQso.QSOPoints := 3;
         end
      else
         begin
         aQso.QSOPoints := 0;
         end;
      end;
end;

function TContestWAG.EmitADIFContestFields(const aQso: ContestExchange): string;
begin
   (* DARC_DOK, ADIF's own field. It was written as 'DOK' until 2026-10-23,
     which is no ADIF field; the import still reads both. *)
   Result := EmitADIFField('DARC_DOK', string(aQso.QTHString));
end;

function TContestWAG.GetDisplayName: string;
begin
   Result := 'Worked All Germany Contest';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row WAG: status candidate; rules
   https://www.darc.de/der-club/referate/conteste/wag-contest/en/rules/;
   rules year 2026/2027. CANDIDATE: date from a calendar, not yet checked
   against the sponsor's rules. *)
function TContestWAG.GetSchedule: string;
begin
   Result := '3rd Saturday of October at 15:00 UTC for 24h';
end;

function TContestWAG.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it resolves
      to. *)
   Result := 'WAG';
end;

function TContestWAG.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and
      import matches it (M1). *)
   Result := 'WAG';
end;

function TContestWAG.GetWA7BNMId: integer;
begin
   Result := 163;
end;

function TContestWAG.GetQRZRUId: integer;
begin
   Result := 74;
end;

function TContestWAG.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestWAG.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestWAG.GetFriendlyName: string;
begin
   Result := 'Worked All Germany Contest';
end;

function TContestWAG.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestWAG.GetExchangeKind: ExchangeType;
begin
   Result := RSTAndQSONumberOrDomesticQTHExchange;
end;

function TContestWAG.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQSONumberQTH;
end;

function TContestWAG.ParseReceivedExchangeFormat(const aText: string;
                                                 aParsers: TExchangeParsers;
                                                 var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTAndQSONumberOrDomesticQTH(aText, aExch);
end;

(* A GERMAN STATION SENDS ITS DOK OR NM -- WAG-Rules.txt 4: "German stations
   give RS/RST + DOK", and a non-member "will send NM"; 2026-12-16. At EVERY
   entrant: DL-to-DL QSOs count (same rule 4), and a German station sends its
   DOK to a German entrant too. The worked station's country is the one live
   entry located before the parse (CTY's DL). '599 123' from a DL call is
   refused with SExchangeGermanStationSendsDOKOrNM; a serial alone from any
   other station stays accepted ("Non-German stations give the usual RS/RST +
   serial number"). The format parses onto a COPY, so a refusal writes
   nothing to the record -- the DARC 10 m's shape, the rule
   uDomesticKey.DARCGermanStationLacksDOKOrNM. *)
function TContestWAG.ParseReceivedExchange(const aText: string;
                                           const aSession: TReceivedExchangeSession;
                                           var aExch: ContestExchange;
                                           out aErrorMessage: string): boolean;
var
   refused: string;
   parsed: ContestExchange;
begin
   if DARCExchangeHasImproperWord(aText, refused) then
      begin
      Result := False;
      aErrorMessage := SExchangeImproperDOKOrSerial;
      if Assigned(aSession.MarkRefusedWord) then
         begin
         aSession.MarkRefusedWord(refused);
         end;
      Exit;
      end;

   parsed := aExch;
   Result := inherited ParseReceivedExchange(aText, aSession, parsed, aErrorMessage);
   if not Result then
      begin
      Exit;
      end;

   if DARCGermanStationLacksDOKOrNM(string(parsed.QTH.CountryID), aText) then
      begin
      Result := False;
      aErrorMessage := SExchangeGermanStationSendsDOKOrNM;
      Exit;
      end;

   aExch := parsed;
end;

procedure TContestWAG.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteRSTStateOrQSONumber;
end;

function TContestWAG.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestWAG.GetADIFSentExchange(const aMy: TMyStationExchange;
                                         const aQso: ContestExchange): string;
begin
   Result := ADIFSentRSTStateOrQSONumber(aMy, aQso);
end;

procedure TContestWAG.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.StateOrSerial;
end;

function TContestWAG.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                             const aQso: ContestExchange;
                                             const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTStateOrQSONumber(aMy, aQso, aCtx);
end;

function TContestWAG.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                 const aQso: ContestExchange;
                                                 const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQTHOrQSONumber(aMy, aQso, aCtx);
end;

(* THE MULTIPLIER SCOPE AND GERMANY AS A COUNTRY -- WAG-Rules.txt 5 ("Each
   DXCC/WAE area plus IG9/IH9 counts one multiplier point per band once in CW
   and once in SSB (new from 2024)"; the German districts "per band once in
   CW and once in SSB" too); 2026-12-16, measured against N1MM's WAG module
   (DL1ABC, 10 m CW: DL2AAA earns the DL multiplier, OK1AAA the OK one, 7
   points x 2 = 14).

   cfMultByMode: once in CW and once in SSB, for both multipliers. The row
   (D7's ciMM0) counted each once per band only.

   cfCountsDomesticCountries: a German entrant's DXCC/WAE multipliers include
   DL itself. DescribeSession states DL as the domestic country (the format
   reads a DL station's word as its DOK, LOGSTUFF.
   ProcessRSTAndQSONumberOrDomesticQTHExchange), and with this flag off
   LOGDUPE.GetDXQTH gave a domestic-country call no DX QTH -- so DL earned no
   multiplier, which D7's FoundContest arm left "to count manually after the
   contest" (ciCDC0). At an entrant outside Germany it changes nothing:
   HasDXMultiplier is False there, so no DX QTH is set either way. *)
function TContestWAG.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfQSOByMode, cfMultByBand, cfMultByMode,
              cfCQZoneMode, cfCountsDomesticCountries];
end;

function TContestWAG.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* WAG WRITES ITS DOK AS THE DOK TAG AND READS IT BACK (M5a). Export puts the
   QSO's QTHString in DOK (EmitADIFContestFields), so a record that carries one
   gets it back as the QTH -- the round trip the design asks of every class.
   A record with no DOK (a non-German station's, or another logger's) takes
   its QTH tag, else SRX_STRING less the received RST --
   uContestBase.ImportedReceivedText (issue 328, 2026-11-15). This arm took
   the RAW SRX_STRING until then, so an RST-only record came back with a QTH
   of '599' over its QTH tag, and '599 B01' kept the RST. *)
procedure TContestWAG.ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                      const aSession: TADIFImportSession;
                                      var aExch: ContestExchange);
begin
   aExch.QTHString := ShortString(ImportedReceivedText(aTemps, aExch));
   if aTemps.DOK <> '' then
      begin
      aExch.QTHString := ShortString(aTemps.DOK);
      end;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7a, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestWAG.DescribeSession(const aStation: TStationContext;
                                      aSession: TSessionDefaults);
begin
   SendOnlyAStateStatedForThisContest(aStation, aSession);
   (* A German station counts countries, everyone else counts DOKs. DL is the
      domestic country so a DL station's word is read as its DOK; Germany
      still counts as a country for a German entrant (cfCountsDomesticCountries,
      GetFlags) -- D7 left it to be counted by hand after the contest. *)
   (* The DOKs an entrant outside Germany counts are the class's own rule
      (DomesticMultiplierFromQTH, HasDomesticMultiplier); the statement here
      went with the domestic kind, M11 S6 part 2. *)
   aSession.LiteralDomesticQTH := True;
   aSession.AddDomesticCountry('DL');
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   The same steps on choosing stood for DARC10M, DARCXMAS.
   The same steps on ticking the box stood for DARC10M, DARCXMAS.
   Each contest holds its own copy (design 1.4), so a sponsor
   changing one changes one. *)
procedure TContestWAG.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.OfferIAmIn(TC_GERMANY);
   aPrompts.AskFieldWithCommentWhenInside(TC_ENTERYOURDOK, ncfMyState);
end;

(* THE BOX'S REGION IS THE DOMESTIC COUNTRIES DescribeSession states --
   issue 167. The New Contest dialog asks once when MY CALL and the box
   disagree. *)
function TContestWAG.DescribeNewContestHome(out aHome: TNewContestHome): boolean;
begin
   Result := HomeIsDomesticCountries(aHome);
end;

(* THE SPONSOR'S CONTEST-FREE SEGMENTS, BY MODE -- the 2026 rules,
   docs/ContestRules/DARC/WAG-Rules.txt section 2 ("Modes and bands"), kept
   free for JOTA:

     80 m  CW 3560-3800       SSB 3650-3700
     40 m  CW 7040-7200       SSB 7080-7130
     20 m  CW 14060-14350     SSB 14100-14125 and 14280-14350
     15 m  (no CW segment)    SSB 21350-21450
     10 m  (no CW segment)    SSB 28225-28400

   WHAT CHANGED (2026-12-16, NY4I). Until then this held MainUnit.WagCheck's
   seven windows ("added by n4af at behest of wag contest mgr", 4.90.3),
   moved here at M9b: one list for every mode, every bound EXCLUSIVE, so a CW
   station at 3600 kHz got no warning and an SSB station at 14200 kHz got
   one. The sponsor's segments differ by mode, so the warning now asks the
   main window's mode.

   BOTH ENDS ARE INCLUDED -- AN ASSUMPTION. The rules give the segments as
   "3560 - 3800 kHz" and do not say whether the ends are inside; NY4I
   accepted reading them as inside. The rules add "(sideband is part of the
   signal)", which this check of the dial frequency does not model.

   THE MODE: CW is the CW column; every other mode is the SSB column, because
   WAG is a CW and SSB contest (a Phone, FM, Digital or unreported mode is
   held to the SSB segments). MainUnit asks this as a call is typed and shows
   the answer as a notice. *)
function TContestWAG.CallEntryFrequencyWarning(aFreqKHz: integer;
                                               aMode: ModeType): string;
type
   TWAGFreeSegment = record
      Mode: ModeType;     (* CW, or Phone for the SSB column *)
      LowKHz: integer;    (* included *)
      HighKHz: integer;   (* included *)
   end;
const
   SEGMENTS: array[0..8] of TWAGFreeSegment = (
      (Mode: CW;    LowKHz: 3560;  HighKHz: 3800),
      (Mode: CW;    LowKHz: 7040;  HighKHz: 7200),
      (Mode: CW;    LowKHz: 14060; HighKHz: 14350),
      (Mode: Phone; LowKHz: 3650;  HighKHz: 3700),
      (Mode: Phone; LowKHz: 7080;  HighKHz: 7130),
      (Mode: Phone; LowKHz: 14100; HighKHz: 14125),
      (Mode: Phone; LowKHz: 14280; HighKHz: 14350),
      (Mode: Phone; LowKHz: 21350; HighKHz: 21450),
      (Mode: Phone; LowKHz: 28225; HighKHz: 28400));
var
   column: ModeType;
   i: integer;
begin
   Result := '';
   if aMode = CW then
      begin
      column := CW;
      end
   else
      begin
      column := Phone;
      end;
   for i := Low(SEGMENTS) to High(SEGMENTS) do
      begin
      if (SEGMENTS[i].Mode = column)          and
         (aFreqKHz >= SEGMENTS[i].LowKHz)     and
         (aFreqKHz <= SEGMENTS[i].HighKHz)    then
         begin
         Result := TC_WAGWarn;
         Exit;
         end;
      end;
end;

(* DOES IT HAVE A DX MULTIPLIER AT THIS STATION? -- M11 S4 part 2,
   2026-10-14. Yes for a German entrant; none for anyone else, whose
   multiplier is the DOK. This is the station test the session's DX kind was
   chosen by (the trait, then DescribeSession) until that kind was deleted;
   DXMultiplierKey asks it, so the two cannot disagree. *)
function TContestWAG.HasDXMultiplier: boolean;
begin
   Result := Station.MyCountry = 'DL';
end;

(* THE DX MULTIPLIER KEY -- M11 S4, 2026-10-14, moved from LOGDUPE.GetDXQTH.
   Every country, for a German entrant (CQDXCC, which DescribeSession
   states for DL); none for anyone else, whose multiplier is the DOK. *)
function TContestWAG.DXMultiplierKey(const aQso: ContestExchange;
                                     out aKey: DXMultiplierString): boolean;
begin
   aKey := '';
   Result := False;
   if HasDXMultiplier then
      begin
      aKey := aQso.QTH.CountryID;
      Result := True;
      end;
end;


(* THE DOMESTIC QTH -- M11 S6 part 1, 2026-10-14, moved from LOGDOM.GetDomQTH.
   An entrant outside Germany counts DOKs (the DOKCodes arm, which
   DescribeSession states for anyone but DL); the multiplier is the text's
   first letter, found only if it has one, and the QTH is the text either
   way. A German entrant counts no domestic multiplier, so the engine never
   asks; the base answers. *)
function TContestWAG.DomesticMultiplierFromQTH(const aText: Str20;
                                               var aMultiplier: Str10;
                                               var aQTH: Str10;
                                               var aFound: boolean): TDomesticQTHAnswer;
var
   key: ShortString;
begin
   if Station.MyCountry <> 'DL' then
      begin
      (* NM IS ACCEPTED AND FOUND (2026-12-16; WAG-Rules.txt 4 and 5): a
         German non-member sends it, so it is the QTH -- DOKKey alone answered
         "not found" for it, which refused '599 NM' from a DL call. It is the
         key here and CountsAsMultiplier credits it as none; an empty key
         would not do, as SetMultFlags fills an empty DomMultQTH from the
         DomesticQTH. *)
      if IsDARCNoMember(string(aText)) then
         begin
         aFound := True;
         aMultiplier := aText;
         end
      else
         begin
         aFound := DOKKey(aText, key);
         if aFound then
            begin
            aMultiplier := key;
            end;
         end;
      (* THE QTH IS THE TEXT EVEN WHEN NO DOK WAS FOUND -- the arm's order. *)
      aQTH := aText;
      Result := dqaDecided;
      end
   else
      begin
      Result := inherited DomesticMultiplierFromQTH(aText, aMultiplier, aQTH, aFound);
      end;
end;

(* THE NEED-MULTIPLIER HINT -- M11 S6 part 1, moved from LOGSTUFF.
   DomStringParse's DOKCodes arm, for an entrant outside Germany: the DOK's
   letter. A German entrant's session had no arm there: the text itself. *)
function TContestWAG.DomesticMultiplierHint(const aText: Str14): string;
var
   key: ShortString;
begin
   if Station.MyCountry <> 'DL' then
      begin
      if DOKKey(aText, key) then
         begin
         Result := string(key);
         end
      else
         begin
         (* NO LETTER, NO HINT -- an empty hint, F6 fixed 2026-10-14.
            DomStringParse returned its local TempMultiplier here without
            ever assigning it, so the hint was whatever the stack held; the
            S6 move transcribed that read on purpose and this commit ends it.
            The other DOK contest's class holds the same copy and changed
            with it. *)
         Result := '';
         end;
      end
   else
      begin
      Result := inherited DomesticMultiplierHint(aText);
      end;
end;


(* A DOK IS THE DOMESTIC MULTIPLIER FOR AN ENTRANT OUTSIDE GERMANY; a German
   entrant counts none -- M11 S6 part 2, 2026-10-14. The station test its
   DescribeSession stated DOKCodes under, which DomesticMultiplierFromQTH and
   the hint ask too. Its own answer, because a DOK has no shape flag for the
   base to compose. *)
function TContestWAG.HasDomesticMultiplier: boolean;
begin
   Result := Station.MyCountry <> 'DL';
end;

(* NM IS NO MULTIPLIER -- WAG-Rules.txt 5 ("NM ... does not count as a
   multiplier"); 2026-12-16. Asked of the domestic kind only. The key
   SetMultFlags filled (DomMultQTH) and the QSO's QTH are both asked: a row
   logged before 2026-12-16 carries DOKKey's old key 'N' for NM, which only
   its QTH still says is NM. *)
function TContestWAG.CountsAsMultiplier(const aQso: ContestExchange;
                                        aKind: RemainingMultiplierType): boolean;
begin
   Result := True;
   if aKind = rmDomestic then
      begin
      Result := not QSOQTHIsDARCNoMember(string(aQso.DomMultQTH),
                                         string(aQso.DomesticQTH),
                                         string(aQso.QTHString));
      end;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns:
   the received serial and DOK, and the DX multiplier for a
   German entrant (HasDXMultiplier). *)
function TContestWAG.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColQTH];
   if HasDXMultiplier then
      begin
      Include(Result, logColDXMult);
      end;
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestWAG.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode.
   Blank: the contest runs more than one mode and no rule on file
   makes it a one-mode contest, so the entrant picks (NY4I,
   2026-12-15: "if not a dedicated mode, then blank is ok"). *)
function TContestWAG.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(WAG, TContestWAG);

end.
