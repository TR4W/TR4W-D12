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

(* NORTH CAROLINA QSO PARTY.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: 'nc_cty';  WA7BNM: 265;  QRZRUID: 0;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: DomesticFile;  P: 13;  AE: RSTDomesticQTHExchange;
   XM: NoDXMults;  QP: NCQSOPointMethod;
   ADIFName: 'NC-QSO-PARTY';  CABName: 'NC-QSO-PARTY';
   CountyLineAllowed: True;  FriendlyName: 'North Carolina QSO Party'

  ITS ADIFName WAS A SENTENCE UNTIL 2026-09-29 AND THE ARRAY WAS CORRECTED.
  The row held 'North Carolina QSO Party' where every other contest holds an
  upper-case token -- 'PA-QSO-PARTY', 'TX-QSO-PARTY'. NY4I: "The NC qso party
  adif name is in fact NC-QSO-PARTY." So VC.pas was changed, with his explicit
  approval, and this class states the corrected value.

  THE COMPATIBILITY COST WAS REAL AND IS CLOSED. D7 holds the same sentence,
  so every NC log TR4W has EVER exported carries CONTEST_ID = 'North Carolina
  QSO Party'. NY4I ruled that import accept both spellings while export writes
  only the new one -- "Yes support old spellings" (2026-09-29) -- so the
  sentence is this contest's former id, GetFormerADIFContestIds below.

  ===========================================================================
  THIS CLASS DELIBERATELY CHANGES THE SCORE. IT IS THE ONLY CONTEST IN THE
  MIGRATION THAT DOES, AND IT WAS RULED ON RATHER THAN DECIDED HERE.

  Every other contest moved into this factory reproduces its legacy arm
  exactly, because the one gate that can see scoring --
  test-contest-factory.sh -- compares the factory against TR4W's own former
  output. This one does not, on NY4I's instruction, 2026-09-29: "the rules
  given are it. tarheel was back in 2020 so go with the current rules."

  WHAT THE LEGACY ARM DID, and what has been deleted:
    a flat +50 for each of SEVEN callsigns -- N4T, N4A, N4R, N4H, N4E, W4E,
      N4L, which spell TARHEEL. They were that year's special-event stations;
      the sponsor's current rules specify no callsign bonuses at all.
    a flat +50 when DomesticQTH was 'ALL' or 'COL'. ALL is Alleghany, which is
      one of the ten rare counties below and is now paid on its own merits;
      COL is Columbus, which is not a rare county under the current rules and
      now scores base points like any other.

  WHAT THE SPONSOR PUBLISHES, https://ncqsoparty.org/rules/, and what this
  class implements:
    base points -- phone 2, CW 3, digital 5. UNCHANGED; the legacy arm already
      matched.
    "A QSO with someone in one of these counties will be scored 10X QSO points
      as follows: Phone - 20 points each CW - 30 points each Digital - 50
      points each" -- the ten "Rarest of NC" counties, listed below.

  THE SWEEP -- IMPLEMENTED AT M6 (2026-10-02), the gap this header recorded
  until the final-score seam existed: "If at least one QSO is made with a
  station in five of the 'Rarest of NC' counties, 500 additional bonus points
  are added to the score after multiplication. This would constitute a
  sweep." And: "Add bonus points to score (as applicable) after the
  multiplication."

  So BonusPoints, awarded ONCE for the whole log and never per QSO: five of
  the ten counties below, each by at least one contact, pays 500, and more
  than five pays the same 500. A county counts by the received county the
  per-QSO rule reads (DomesticQTH), from a contact that is not a dupe; a
  county-line station is logged as one QSO per county, so each of its
  counties counts.

  ---------------------------------------------------------------------------
  TWO COUNTIES ON A COUNTY LINE, FROM THE SAME PUBLISHED RULES.

  "A Mobile (while stationary,) Portable, or Expedition may operate on a county
  line and contacts can be used as credit for two counties. A maximum of two
  counties may be worked simultaneously under this provision."

  So GetCountyLineCountiesMax returns 2, the way Florida's does from its own
  rules. That number has been READ OUT OF THE RULES and is not derived from
  ContestsArray's CountyLineAllowed boolean, which carries no limit at all.

  ---------------------------------------------------------------------------
  AN NC ENTRANT'S MULTIPLIERS ARE DATA, IN nc.dom -- #88 round 3
  (2026-10-26), the sponsor's 2026 rules
  (docs/ContestRules/QSOParties/NorthCarolina/NC-QSO-PARTY-Rules.txt): "NC
  participants: Work 100 North Carolina Counties, 49 US States (not NC) plus
  DC, 13 Canadian Provinces/Territories ... plus one DX." Until then nc.dom
  wrote `INCLUDE S50.DOM` and `INCLUDE P13.DOM` without FILE, which the
  loader skipped in silence (D7 too), so an NC entrant could log no US state
  at all ("CT not in nc.dom"). The file now lists the 49 states itself (S50
  would bring NC), DC, P13 and DX, and the loader warns on such a line.

  ---------------------------------------------------------------------------
  BANDS, MODES AND FM, FROM THE SAME RULES (audit against the sponsor,
  2026-11-20). Each was unstated or wrong before.

  BANDS -- "Operate on 80/75, 40, 20, 15, 10, 6, and 2 meters. No 160, WARC,
    or above 2 meters." UsesBand; cfVHFBandsEnabled so 6 m and 2 m can be
    reached. An off-band QSO is an automatic X-QSO, so it earns no rare-county
    points and does not count toward the sweep (BonusPoints asks
    IsCreditedContact).

  MODES -- "Phone - Includes SSB, AM, and FM voice", "CW", "Digital - Except
    for FT-8/4 ..., all other digital modes are allowed and considered one
    mode. (Note: QSO's made using FT-8/4 should not be included.)" UsesMode:
    every digital submode but FT8, FT4 and FT2 (NY4I's standing ruling,
    issue 88, 2026-11-19: "specifically NOT FT8, FT4 or FT2"), uContestBase.
    DigitalSubmodeAllowed over EVERY_SUBMODE - FT_SUBMODES.

  FM IS PHONE -- 2 points, 20 in a rare county. FixedModePoints gives FM its
    "other" number, which here is DIGITAL's 5; the body states FM beside
    Phone.

  NOT BUILT -- "NC stations may include the county from which operation takes
    place in the Multiplier count regardless of whether any QSOs are logged
    from that same county": the multiplier sheet counts a QSO's key, never a
    station fact (a question for NY4I, recorded in the audit report).
 *)
unit uContestNorthCarolinaQP;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase, uContestStateQSOPartyBase,
   (* TCallHistoryFields, chf... -- CallHistoryFields. *)
   uCallHistory;

type
   TContestNorthCarolinaQP = class(TContestStateQSOPartyBase)
   protected
      (* PROTECTED, MATCHING THE BASE -- a class body with no visibility
         section defaults to public, which would make both X.HostState and
         X.GetHostState callable. Callers use the property; descendants
         override the getter. *)
      function GetDisplayName: string; override;
      function GetSchedule: string; override;

      (* THE STATE WHOSE COUNTIES THIS CONTEST'S EXCHANGE NAMES.

         Stated, not derived. The inherited getter would reach ContestsArray's
         P index and arrive at the same answer -- but the base makes it
         abstract for state parties precisely so that answer is never an
         accident. *)
      function GetHostState: string; override;

      (* THE WHOLE ContestsArray ROW, STATED HERE.

         NY4I, 2026-09-29: "all the info in [the row] should go into the contest
         class." Every getter below returns what the array holds today, so this
         changes no behaviour -- it moves the ANSWER, so that reading this one
         file tells you what the contest is without cross-referencing a 185-row
         table by enum position.

         THE ROW IS NOT DELETED AND MUST NOT BE. It still answers for every
         contest that has no class, and for every accessor a class does not
         override. *)
      function GetCabrilloName: string; override;
      function GetADIFContestId: string; override;
      function GetFormerADIFContestIds: TContestIdList; override;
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

      (* STATED AT M10 S5, transcribed from the rows the base read until
         then (ContestsArray, QSOParties, ContestsBooleanArray). The
         flags: see TContestBase.GetFlags. *)
      function GetInStateDomesticFileName: string; override;
      function GetFlags: TContestFlags; override;

      (* Two counties, from the sponsor's rules -- see the header. *)
      function GetCountyLineCountiesMax: integer; override;
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
   public
      (* 80, 40, 20, 15, 10, 6 and 2 m -- see the header. *)
      function UsesBand(aBand: BandType): boolean; override;
      (* CW, phone (FM included) and every digital submode but FT8, FT4 and
         FT2 -- see the header. *)
      function UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean; override;
      (* THE RAREST-OF-NC SWEEP -- see the header. *)
      function BonusPoints(const aTotals: TScoreTotals;
                           aView: TLoggedQSOView): longint; override;
      (* SEVERAL QTHs FROM ONE ENTRY -- see TContestBase.LogsSeveralQTHsFromOneEntry (M11 S7). *)
      function LogsSeveralQTHsFromOneEntry: boolean; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesDomesticQTH: boolean; override;
   public
      (* WHAT THE CALL HISTORY FILE PREFILLS --
         THE COUNTY OR STATE -- the site file QSOP_NC carries Call, Exch1, UserText
         (read 2026-11-20): the QTH the station sent (a county code, a state
         or a DX prefix). This party remembers the QTH alone (its received
         fields carry no name). 281 of 281 non-state rows are county keys of its
         own county file; the rest are DX prefixes and a few spellings it lacks.
         See TContestBase.CallHistoryFields. *)
      function CallHistoryFields: TCallHistoryFields; override;

      (* THE SITE'S FILE STEM. See TContestBase.CallHistorySiteName. *)
      function CallHistorySiteName: string; override;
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
   uADIFExchange,
   uContestFixedPoints,   (* FixedModePoints *)
   uContestRegistry;

const
   (* THE TEN "RAREST OF NC" COUNTIES, as the sponsor lists them and as
      target\dom\nc_cty.dom spells them. Every one of these ten abbreviations
      was checked to exist in that file before it was written here.

      GRAHAM IS 'GRM' AND NOT 'GRA'. BOTH EXIST IN nc_cty.dom -- 'GRA' is a
      different county on line 52, 'GRM' is Graham on line 54 -- so a
      three-letter slip does not fail, it pays ten times the points to the
      wrong county and says nothing. That is the one mistake this list invites,
      so it is written down beside the list rather than in a commit message.

      ONE NAMED SET AND NOT TEN if-BLOCKS: the legacy arm's shape was a list
      pretending to be control flow, which could not be read at a glance or
      changed in one place. The rule is a membership test, so it is written as
      one. *)
   NCRareCounties: array[0..9] of string =
      ('CAB',    (* Cabarrus   *)
       'GRM',    (* Graham -- NOT 'GRA', see above *)
       'VAN',    (* Vance      *)
       'MAC',    (* Macon      *)
       'DAV',    (* Davie      *)
       'CUR',    (* Currituck  *)
       'PAM',    (* Pamlico    *)
       'ALL',    (* Alleghany  *)
       'PER',    (* Person     *)
       'CAS');   (* Caswell    *)

   (* "A QSO with someone in one of these counties will be scored 10X QSO
      points as follows: Phone - 20 points each CW - 30 points each Digital -
      50 points each."

      THE RULE IS A MULTIPLIER AND IS WRITTEN AS ONE. Stating 20 / 30 / 50 as
      three more literals would be a second copy of the base points, free to
      drift from the first the day the sponsor changes one of them -- and the
      sponsor's own wording derives the three numbers exactly this way. *)
   NCRareCountyMultiplier = 10;

   (* "at least one QSO ... in five of the 'Rarest of NC' counties, 500
      additional bonus points" -- the two numbers of the sweep. *)
   NCSweepCounties = 5;
   NCSweepBonus = 500;

function TContestNorthCarolinaQP.GetDisplayName: string;
begin
   Result := 'North Carolina QSO Party';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row NC QSO PARTY: status verified; rules https://ncqsoparty.org/rules/;
   rules year 2026/2027. *)
function TContestNorthCarolinaQP.GetSchedule: string;
begin
   Result := '2026-03-01 at 15:00 UTC for 10h; ' +
             '2027-02-28 at 15:00 UTC for 10h';
end;

function TContestNorthCarolinaQP.GetHostState: string;
begin
   Result := 'NC';
end;

function TContestNorthCarolinaQP.GetCabrilloName: string;
begin
   Result := 'NC-QSO-PARTY';
end;

function TContestNorthCarolinaQP.GetADIFContestId: string;
begin
   Result := 'NC-QSO-PARTY';
end;

function TContestNorthCarolinaQP.GetFormerADIFContestIds: TContestIdList;
begin
   (* The row's ADIFName until 2026-09-29, and D7's -- see the unit header. *)
   Result := ContestIdList(['North Carolina QSO Party']);
end;

function TContestNorthCarolinaQP.GetWA7BNMId: integer;
begin
   Result := 265;
end;

function TContestNorthCarolinaQP.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestNorthCarolinaQP.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestNorthCarolinaQP.GetDomesticFileName: string;
begin
   Result := 'nc_cty';
end;

function TContestNorthCarolinaQP.GetFriendlyName: string;
begin
   Result := 'North Carolina QSO Party';
end;

function TContestNorthCarolinaQP.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestNorthCarolinaQP.GetExchangeKind: ExchangeType;
begin
   Result := RSTDomesticQTHExchange;
end;

function TContestNorthCarolinaQP.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQSONumberQTH;
end;

function TContestNorthCarolinaQP.ParseReceivedExchangeFormat(const aText: string;
                                                             aParsers: TExchangeParsers;
                                                             var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTDomesticQTH(aText, aExch);
end;

procedure TContestNorthCarolinaQP.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteRSTStateOrQSONumber;
end;

function TContestNorthCarolinaQP.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestNorthCarolinaQP.GetADIFSentExchange(const aMy: TMyStationExchange;
                                                     const aQso: ContestExchange): string;
begin
   Result := ADIFSentRSTStateOrDX(aMy, aQso);
end;

procedure TContestNorthCarolinaQP.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.StateOrDX;
end;

function TContestNorthCarolinaQP.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                         const aQso: ContestExchange;
                                                         const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTStateOrDX(aMy, aQso, aCtx);
end;

function TContestNorthCarolinaQP.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                             const aQso: ContestExchange;
                                                             const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQTHDX(aMy, aQso, aCtx);
end;

function TContestNorthCarolinaQP.GetInStateDomesticFileName: string;
begin
   Result := 'nc';
end;

function TContestNorthCarolinaQP.GetFlags: TContestFlags;
begin
   (* cfVHFBandsEnabled: 6 m and 2 m are credited -- see UsesBand. *)
   Result := [cfQSOByBand, cfQSOByMode, cfVHFBandsEnabled];
end;

(* "Operate on 80/75, 40, 20, 15, 10, 6, and 2 meters. No 160, WARC, or above
   2 meters." *)
function TContestNorthCarolinaQP.UsesBand(aBand: BandType): boolean;
begin
   Result := aBand in [Band80, Band40, Band20, Band15, Band10, Band6, Band2];
end;

(* "Phone - Includes SSB, AM, and FM voice"; "Digital - Except for FT-8/4 ...
   all other digital modes are allowed"; "QSO's made using FT-8/4 should not
   be included." eNoMode and the generic data modes mean "some submode" and
   are credited. An identity fact: no station is asked. *)
function TContestNorthCarolinaQP.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   case aMode of
      CW, Phone, FM:
         begin
         Result := True;
         end;
      Digital:
         begin
         Result := DigitalSubmodeAllowed(aExtMode, EVERY_SUBMODE - FT_SUBMODES);
         end;
      else
         begin
         Result := False;
         end;
      end;
end;

function TContestNorthCarolinaQP.GetCountyLineCountiesMax: integer;
begin
   Result := 2;
end;

(* MEMBERSHIP IN THE RARE-COUNTY LIST. An exact, case-sensitive comparison
   against the abbreviations nc_cty.dom holds, which is what the exchange
   parser puts in DomesticQTH -- the same comparison the legacy arm used for
   its own county test. *)
function IsRareNCCounty(const aQTH: string): boolean;
var
   i: integer;
begin
   Result := False;
   for i := Low(NCRareCounties) to High(NCRareCounties) do
      begin
      if aQTH = NCRareCounties[i] then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

(* NCQSOPointMethod, REPLACED BY THE CURRENT PUBLISHED RULES -- see the header
   for what was deleted and who approved it.

   THE BASE IS A THREE-WAY SPLIT AND NOT A TWO-WAY ONE: phone 2, CW 3, digital
   5. Digital is its own number here, unlike most of the state parties, so
   FixedModePoints' third argument is genuinely a third value rather than a
   repeat of one of the others.

   THE RARE-COUNTY BONUS MULTIPLIES THAT BASE, giving the sponsor's phone 20 /
   CW 30 / digital 50 without restating any of them. *)
procedure TContestNorthCarolinaQP.CalculateQSOPoints(var aQso: ContestExchange);
var
   points: integer;
begin
   (* "Phone - 2 points each, CW - 3 points each, Digital - 5 points each",
      and phone "Includes SSB, AM, and FM voice": FM is stated beside Phone,
      because FixedModePoints would give it the digital 5. *)
   if aQso.Mode = FM then
      begin
      points := 2;
      end
   else
      begin
      points := FixedModePoints(aQso.Mode, 3, 2, 5);
      end;

   if IsRareNCCounty(string(aQso.DomesticQTH)) then
      begin
      points := points * NCRareCountyMultiplier;
      end;

   aQso.QSOPoints := points;
end;

function TContestNorthCarolinaQP.BonusPoints(const aTotals: TScoreTotals;
                                             aView: TLoggedQSOView): longint;
var
   worked: array[Low(NCRareCounties)..High(NCRareCounties)] of boolean;
   countiesWorked: integer;
   i, c: integer;
   qso: ContestExchange;
begin
   Result := inherited BonusPoints(aTotals, aView);

   for c := Low(worked) to High(worked) do
      begin
      worked[c] := False;
      end;

   for i := 0 to aView.Count - 1 do
      begin
      qso := aView.QSO(i);
      (* A dupe, or an off-band or off-mode QSO (an X-QSO), pays no sweep. *)
      if not IsCreditedContact(qso) then
         begin
         Continue;
         end;
      for c := Low(NCRareCounties) to High(NCRareCounties) do
         begin
         if string(qso.DomesticQTH) = NCRareCounties[c] then
            begin
            worked[c] := True;
            end;
         end;
      end;

   countiesWorked := 0;
   for c := Low(worked) to High(worked) do
      begin
      if worked[c] then
         begin
         inc(countiesWorked);
         end;
      end;

   if countiesWorked >= NCSweepCounties then
      begin
      Result := Result + NCSweepBonus;
      end;
end;

(* ONE SEARCH-AND-POUNCE ENTRY MAY CARRY SEVERAL QTHs, at every station --
   M11 S7, 2026-10-14. It was the session's RSTDomesticQTH shape; see
   TContestBase.LogsSeveralQTHsFromOneEntry. *)
function TContestNorthCarolinaQP.LogsSeveralQTHsFromOneEntry: boolean;
begin
   Result := True;
end;

function TContestNorthCarolinaQP.CallHistoryFields: TCallHistoryFields;
begin
   Result := CallHistoryFieldList([chfExch1]);
end;

function TContestNorthCarolinaQP.CallHistorySiteName: string;
begin
   Result := 'QSOP_NC';
end;

(* THE LOG GRID'S COLUMNS -- NY4I, 2026-12-15: every contest states them; the
   base has no answer. The set is what its received exchange carries and the
   multipliers it counts. *)
function TContestNorthCarolinaQP.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestNorthCarolinaQP.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- NY4I, 2026-12-15: every contest
   states it; the base has no answer. Blank: the sponsor has Phone, CW and
   Mixed categories (docs/ContestRules/QSOParties/NorthCarolina); the entrant
   chooses. *)
function TContestNorthCarolinaQP.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(NCQSOPARTY, TContestNorthCarolinaQP);

end.
