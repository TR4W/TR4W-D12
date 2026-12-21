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

(* WHAT A CONTEST TELLS THE DISPLAY AND THE REPORTS -- milestone M9a,
  2026-10-02 (docs/CONTEST_OWNERSHIP_DESIGN.md section 8.2m).

  NO AUTOMATED ORACLE SEES MOST OF THIS. The golden corpus sees the Cabrillo
  header and mode column (the Winter Field Day set, the General QSO set);
  the contest matrix sees set-up, so it sees MY STATE no longer being
  written. Nothing sees the New Contest dialog, the totals window, the
  summary sheet, the hour-by-hour report, the score-posting XML, the
  HamScore canonical exchanges or the WRTC menus. So the moves are pinned
  here, against the arms they replaced:

    * THE NEW CONTEST PROMPTS, FOR EVERY CONTEST. ExpectedOnChoice and
      ExpectedWhenTicked below were GENERATED from the two `case
      SelectedContest of` statements as they stood at 69828f2a, by a parse of
      that source -- not from the classes -- and the party head is computed
      here from the row's P and the QSOParties table, as the dialog computed
      it. Every contest's prompts must render to exactly that.
    * THE OTHER SEAMS, contest by contest, and every other contest's base
      answer as a ratchet: a contest that starts answering differently fails.
    * DESIGN 7.11: SET-UP NEVER WRITES MY STATE, for every contest and three
      kinds of station; the state SENT is the contest's.
    * NY4I's RULING: EVERY CONTEST CLASS STATES ITS DISPLAY NAME, CABRILLO NAME
      AND ADIF ID ITSELF, and its display name is its human name. *)
unit uTestContestDisplay;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TContestDisplayTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_NewContestPromptsAreTheDialogsArms;
      procedure Test_ARowIsLabelledForWhatItHolds;
      procedure Test_AddStartUpFieldStoresItsPatternAndType;
      procedure Test_TheAllJAAsksItsTwoStartUpFields;
      procedure Test_NoContestAsksTwoFieldsForOneSlot;
      procedure Test_TotalsDisplay;
      procedure Test_OnlyMultiSessionContestsNameTheirLogBySession;
      procedure Test_ZoneColumnHeading;
      procedure Test_OnlyPOTAsQTHColumnIsAListOfParks;
      procedure Test_OnlyAYearContestAsksForTheLicenseYear;
      procedure Test_SummarySheet;
      procedure Test_CabrilloHeaderAndMode;
      procedure Test_RTTYOnlyContestsWriteEveryCreditedQSOAsRY;
      procedure Test_WinterFieldDayFMIsWrittenFMAndScoredAsPhone;
      procedure Test_HamScoreLineAsksTheContestForTheMode;
      procedure Test_HamScoreStoredQsoReadsItsRecord;
      procedure Test_HamScoreStoredQsoGridIsTheFinalExportsGrid;
      procedure Test_HamScoreStoredQsoFollowsAnEditedSerial;
      procedure Test_HourTotalsRunningScore;
      procedure Test_OperatingAidsAndScorePosting;
      procedure Test_QTCMenu;
      procedure Test_CanonicalReceivedExchanges;
      procedure Test_CanonicalSentExchanges;
      procedure Test_SetUpNeverWritesMyState;
      procedure Test_EveryClassStatesItsIdentity;
   end;

implementation

uses
   SysUtils,
   StrUtils,         (* ExtractWord -- the words of a Cabrillo line *)
   VC,
   uQsoMyFacts,      (* a stored QSO's own station -- issue 95 *)
   uLogSource,       (* ExportCallFor -- the final export's answer for our call *)
   uContestBase,
   uContestRegistry,
   uTR4WStrings,
   uAppStrings,      (* SNewContestIN7QPNECountyOrState -- Q87 *)
   uSettingsModel,
   (* SentMyState, ApplyContestSentState, ClearContestSentState -- 7.11. *)
   FCONTEST,
   (* BuildRxExchangeText / BuildSentExchangeText -- the real dispatchers. *)
   uExchangeBuilder,
   (* BuildSingleQsoCabrilloLine -- HamScore's one-QSO line (Q54). *)
   uCabrillo,
   (* FormatCabrilloMode -- the base's column, what an uncredited QSO keeps. *)
   uCabrilloFormat,
   (* BARTG_RTTY_CONTEST_ID, BARTG_SPRINT_CONTEST_ID, URC_DX_RTTY_CONTEST_ID
      -- by-id contests. *)
   uContestBARTGRTTY,
   uContestBARTGSprint,
   uContestURCDXRTTY,
   uTestContestObjects,
   (* ALLJA_PREFECTURE_PATTERN, ALLJA_POWER_CLASS_PATTERN -- 2026-11-23. *)
   uContestAllJA,
   (* ContestsToWalk, ContestWho, ClassStatesItself -- Q108 S1. *)
   uTestRegisteredContests;

(* THE MEMBER A CLOSED-LIST TEST'S ARMS ARE ASKED ABOUT, for aObj from a
   registry walk (issue #135): its legacy member -- or, for a contest
   registered by its id, DUMMYCONTEST, which no arm names, so a by-id contest
   is held to every OTHER contest's answer unless the test names it by id.
   A failure message names aObj (ContestWho), never this member. *)
function ArmMemberOf(aObj: TContestBase): ContestType;
begin
   TryLegacyContestOf(aObj, Result);
end;

(* WHICH CLASS SUPPLIES THE CABRILLO LOCATION AND MODE ANSWERS -- for a
   contest registered by its id, which no closed list names: the frozen lists
   hold the legacy contests, and a by-id contest is held to the base's answer
   exactly where nothing above TContestBase states one
   (uTestRegisteredContests.ClassOverridesTheBase). So a new contest that
   states its own rule needs no entry here; its own unit pins the value. *)
type
   TCabrilloCracker = class(TContestBase);
   TRequiresLocationGetter = function: boolean of object;
   TCabrilloModeGetter = function(aMode: ModeType; aExtMode: ExtendedModeType): string of object;

function RequiresLocationCode(aObj: TContestBase): CodePointer;
var
   getter: TRequiresLocationGetter;
begin
   getter := TCabrilloCracker(aObj).GetRequiresCabrilloLocation;
   Result := TMethod(getter).Code;
end;

function CabrilloModeStringCode(aObj: TContestBase): CodePointer;
var
   getter: TCabrilloModeGetter;
begin
   getter := aObj.CabrilloModeString;
   Result := TMethod(getter).Code;
end;

(* ------------------------------------------------------------------------ *)
(* THE NEW CONTEST PROMPTS                                                   *)
(* ------------------------------------------------------------------------ *)

(* ONE STEP, AS TEXT -- what the dialog would have done, comparable. *)
function StepField(aField: TNewContestField): string;
begin
   Result := 'row ' + IntToStr(Ord(aField)) + ';';
end;

function StepComment(const aText: string; aField: TNewContestField): string;
begin
   Result := 'row ' + IntToStr(Ord(aField)) + ' comment "' + aText + '";';
end;

(* A ROW THE CONTEST LABELS ITSELF (TNewContestPrompt.RowLabel, 2026-11-11):
  the comment step, then the label it reads instead of the command name. A
  step with no label renders as StepComment, so every other row is unchanged. *)
function StepCommentLabelled(const aText: string; aField: TNewContestField;
                             const aRowLabel: string): string;
begin
   Result := 'row ' + IntToStr(Ord(aField)) + ' comment "' + aText + '"' +
             ' label "' + aRowLabel + '";';
end;

function StepBox(const aRegion: string): string;
begin
   Result := 'box in "' + aRegion + '";';
end;

function StepCaption(const aCaption: string): string;
begin
   Result := 'box "' + aCaption + '";';
end;

function Rendered(const aStep: TNewContestPrompt): string;
begin
   Result := '';
   case aStep.Kind of
      npkField:
         begin
         Result := StepField(aStep.Field);
         end;
      npkFieldWithComment:
         begin
         if aStep.RowLabel <> '' then
            begin
            Result := StepCommentLabelled(aStep.Text, aStep.Field, aStep.RowLabel);
            end
         else
            begin
            Result := StepComment(aStep.Text, aStep.Field);
            end;
         end;
      npkIAmIn:
         begin
         Result := StepBox(aStep.Text);
         end;
      npkIAmInCaption:
         begin
         Result := StepCaption(aStep.Text);
         end;
   end;
end;

(* THE QSO-PARTY HEAD AS THE DIALOG COMPUTED IT: the row's P indexed the
  QSOParties table, and British Columbia was named out of it.

  A LITERAL SINCE M10 S8, which deleted both tables. Each area below is the
  StateName of the QSOParties entry the contest's row indexed, printed from
  the tables by a program linking VC before they were deleted: the 22 rows
  with P <> 0, less British Columbia, which this has always left out. *)
function ExpectedHead(aContest: ContestType): string;
var
   state: string;
begin
   Result := '';
   case aContest of
      SEVENQP:
         begin
         state := '7th area';
         end;
      ArizonaQsoParty:
         begin
         state := 'AZ';
         end;
      CALQSOPARTY:
         begin
         state := 'CA';
         end;
      FLORIDAQSOPARTY:
         begin
         state := 'FL';
         end;
      MICHQSOPARTY:
         begin
         state := 'MI';
         end;
      MINNQSOPARTY:
         begin
         state := 'MN';
         end;
      MOQSOPARTY:
         begin
         state := 'MO';
         end;
      NCQSOPARTY:
         begin
         state := 'NC';
         end;
      OHIOQSOPARTY:
         begin
         state := 'OH';
         end;
      SALMONRUN:
         begin
         state := 'WA';
         end;
      TEXASQSOPARTY:
         begin
         state := 'TX';
         end;
      WISCONSINQSOPARTY:
         begin
         state := 'WI';
         end;
      NYQP:
         begin
         state := 'NY';
         end;
      TENNESSEEQSOPARTY:
         begin
         state := 'TN';
         end;
      COLORADOQSOPARTY:
         begin
         state := 'CO';
         end;
      PAQSOPARTY:
         begin
         state := 'PA';
         end;
      INQSOPARTY:
         begin
         state := 'IN';
         end;
      VAQP:
         begin
         state := 'VA';
         end;
      IN7QPNE:
         begin
         (* Its own words since Q87 (2026-10-14), not the area twice. *)
         Result := StepComment(SNewContestIN7QPNECountyOrState, ncfMyState);
         Exit;
         end;
      IDAHOQSOPARTY:
         begin
         state := 'ID';
         end;
      DELAWAREQSOPARTY:
         begin
         state := 'DE';
         end;
      NEBRASKAQSO:
         begin
         state := 'NE';
         end;
   else
      begin
      Exit;
      end;
   end;
   Result := StepComment(Format(TC_ENTERYOURCOUNTYORSTATEPOROVINCEDX, [state, state]),
                         ncfMyState);
end;

(* GENERATED from the dialog's two `case` statements at 69828f2a -- see the
  unit header. POTA's two arms were added by hand when it gained its class
  (2026-10-13), and RSGB 1.8's and the UA4W Championship's when they gained
  theirs (2026-10-14), each copied from ClasslessPrompts as it stood before
  that routine was deleted. *)
function ExpectedOnChoice(aContest: ContestType): string;
begin
   Result := '';
   case aContest of
      ALLASIANCW:
         begin
         Result := StepComment(TC_ENTERYOURAGEINMYSTATEFIELD, ncfMyState);
         end;
      ALLASIANSSB:
         begin
         Result := StepComment(TC_ENTERYOURAGEINMYSTATEFIELD, ncfMyState);
         end;
      ALRS_UA1DZ_CUP:
         begin
         Result := StepComment(TC_ENTERYOURRDAIDORGRID, ncfMyState);
         end;
      ARI_DX:
         begin
         Result := StepBox(TC_ITALY);
         end;
      ARKTIKA_SPRING:
         begin
         Result := StepBox(TC_ARKTIKACLUB);
         end;
      ARRL10:
         begin
         (* issue 167, NY4I 2026-11-19: the box names what is sent. *)
         Result := StepCaption(SNewContestBoxInNorthAmerica);
         end;
      ARRL160:
         begin
         (* issue 167, NY4I 2026-11-19: the box names what is sent. *)
         Result := StepCaption(SNewContestBoxSendsARRLOrRACSection);
         end;
      ARRLDIGI:
         begin
         Result := StepComment(TC_ENTERYOURFOURDIGITGRIDSQUARE, ncfMyGrid);
         end;
      ARRLDXCW:
         begin
         (* The call is not known here, so both sides' rows are listed. *)
         Result := StepComment(SNewContestEnterStateSent, ncfMyState) +
                   StepComment(SNewContestEnterPowerSent, ncfMyPower);
         end;
      ARRLDXSSB:
         begin
         (* The call is not known here, so both sides' rows are listed. *)
         Result := StepComment(SNewContestEnterStateSent, ncfMyState) +
                   StepComment(SNewContestEnterPowerSent, ncfMyPower);
         end;
      ARRLFIELDDAY:
         begin
         Result := StepCommentLabelled('Enter your Field Day class, for example 2A',
                                       ncfMyFDClass, 'MY FD CLASS') +
                   StepField(ncfMySection);
         end;
      ARRLSSCW:
         begin
         Result := StepComment(TC_ENTERYOURPRECEDENCECHECKSECTION, ncfMyPrec) + StepField(ncfMyCheck) + StepField(ncfMySection);
         end;
      ARRLSSSSB:
         begin
         Result := StepComment(TC_ENTERYOURPRECEDENCECHECKSECTION, ncfMyPrec) + StepField(ncfMyCheck) + StepField(ncfMySection);
         end;
      ARRLVHFJAN:
         begin
         Result := StepComment(TC_ENTERYOURFOURDIGITGRIDSQUARE, ncfMyGrid);
         end;
      ARRLVHFJUN:
         begin
         Result := StepComment(TC_ENTERYOURFOURDIGITGRIDSQUARE, ncfMyGrid);
         end;
      ARRLVHFSEP:
         begin
         Result := StepComment(TC_ENTERYOURFOURDIGITGRIDSQUARE, ncfMyGrid);
         end;
      ARRL_RTTY_ROUNDUP:
         begin
         (* issue 167, NY4I 2026-11-19: the box names what is sent. *)
         Result := StepCaption(SNewContestBoxSendsStateOrProvince);
         end;
      BATAVIA_FT8:
         begin
         Result := StepComment(TC_ENTERYOURFOURDIGITGRIDSQUARE, ncfMyGrid);
         end;
      BCQP:
         begin
         Result := StepComment(TC_ENTERYOURISTRICTIFINVE7, ncfMyState);
         end;
      BSCI:
         begin
         Result := StepBox(TC_HQ_OR_MEMBER);
         end;
      CANADA_DAY:
         begin
         Result := StepBox(TC_CANADA);
         end;
      CANADA_WINTER:
         begin
         Result := StepBox(TC_CANADA);
         end;
      CIS:
         begin
         Result := StepBox(TC_CIS);
         end;
      CQ160CW:
         begin
         (* issue 167, NY4I 2026-11-19: the box names what is sent. *)
         Result := StepCaption(SNewContestBoxSendsStateOrProvince);
         end;
      CQ160SSB:
         begin
         (* issue 167, NY4I 2026-11-19: the box names what is sent. *)
         Result := StepCaption(SNewContestBoxSendsStateOrProvince);
         end;
      CQIR:
         begin
         Result := StepBox(TC_IRELAND);
         end;
      CQMM:
         begin
         Result := StepComment(TC_ENTERYOURCONTINENT, ncfMyState);
         end;
      CQVHF:
         begin
         Result := StepComment(TC_ENTERYOURFOURDIGITGRIDSQUARE, ncfMyGrid);
         end;
      CQWWRTTY:
         begin
         (* issue 167, NY4I 2026-11-19: the box names what is sent. *)
         Result := StepCaption(SNewContestBoxSendsStateOrProvince);
         end;
      CUPRFCW:
         begin
         Result := StepComment(TC_ENTERYOURFOURDIGITGRIDSQUARE, ncfMyGrid);
         end;
      CUPRFDIG:
         begin
         Result := StepComment(TC_ENTERYOURFOURDIGITGRIDSQUARE, ncfMyGrid);
         end;
      CUPRFSSB:
         begin
         Result := StepComment(TC_ENTERYOURFOURDIGITGRIDSQUARE, ncfMyGrid);
         end;
      CUPURAL:
         begin
         Result := StepComment(TC_ENTERFIRSTTWOLETTERSOFYOURGRID, ncfMyState);
         end;
      CWOPEN:
         begin
         Result := StepComment(TC_ENTERYOURNAME, ncfMyName);
         end;
      CWOPS:
         begin
         (* The QTH-or-member row names what it holds (2026-11-11). *)
         Result := StepField(ncfMyName) +
                   StepCommentLabelled(TC_ENTERYOURNAMEANDQTH, ncfMyState,
                                       SNewContestQTHOrMemberLabel);
         end;
      DARC10M:
         begin
         Result := StepBox(TC_GERMANY);
         end;
      DARCXMAS:
         begin
         Result := StepBox(TC_GERMANY);
         end;
      EUDX:
         begin
         Result := StepBox(TC_EUDX);
         end;
      EUROPEANHFC:
         begin
         Result := StepCommentLabelled(TC_ENTERTHELASTTWODIGITSOFTHEYEAR, ncfMyLicenseYear,
                                       SNewContestLicenseYearLabel);
         end;
      EUROPEANVHF:
         begin
         Result := StepComment(TC_ENTERYOURSIXDIGITGRIDSQUARE, ncfMyGrid);
         end;
      EUSPRINT_AUTUMN_CW:
         begin
         Result := StepComment(TC_ENTERYOURNAME, ncfMyName);
         end;
      EUSPRINT_AUTUMN_SSB:
         begin
         Result := StepComment(TC_ENTERYOURNAME, ncfMyName);
         end;
      EUSPRINT_SPRING_CW:
         begin
         Result := StepComment(TC_ENTERYOURNAME, ncfMyName);
         end;
      EUSPRINT_SPRING_SSB:
         begin
         Result := StepComment(TC_ENTERYOURNAME, ncfMyName);
         end;
      FOCMARATHON:
         begin
         Result := StepComment(TC_ENTERYOURFOCNUMBER, ncfMyFOC);
         end;
      GAGARINCUP:
         begin
         Result := StepBox(TC_GC);
         end;
      HADX:
         begin
         Result := StepBox(TC_HUNGARY);
         end;
      HELVETIA:
         begin
         Result := StepBox(TC_SWITZERLAND);
         end;
      IARU:
         begin
         Result := StepBox(TC_HQ_OR_MEMBER);
         end;
      IOTA:
         begin
         Result := StepCaption(TC_ISLANDSTATION);
         end;
      IRTS:
         begin
         Result := StepBox(TC_IRTS);
         end;
      JIDXCW:
         begin
         Result := StepBox(TC_JAPAN);
         end;
      JIDXSSB:
         begin
         Result := StepBox(TC_JAPAN);
         end;
      KCJ:
         begin
         Result := StepComment(TC_PREF_OR_CQZONE, ncfMyPrefecture);
         end;
      ALLJA:
         begin
         (* AddStartUpField (2026-11-23): each row labelled with its command. *)
         Result := StepCommentLabelled(TC_PREFECTURE, ncfMyPrefecture, 'MY PREFECTURE') +
                   StepCommentLabelled(SNewContestEnterPowerClass, ncfMyPowerClass,
                                       'MY POWER CLASS');
         end;
      KINGOFSPAINCW:
         begin
         Result := StepBox(TC_SPAIN);
         end;
      KINGOFSPAINSSB:
         begin
         Result := StepBox(TC_SPAIN);
         end;
      KVP:
         begin
         Result := StepCommentLabelled(TC_ENTERTHELASTTWODIGITSOFTHEYEAR, ncfMyLicenseYear,
                                       SNewContestLicenseYearLabel);
         end;
      LABRE:
         begin
         Result := StepComment(TC_LABRE, ncfMyState);
         end;
      LQP:
         begin
         (* No member number in the LQP exchange (issue 290). *)
         Result := StepField(ncfMyName) + StepComment(SNewContestEnterNameAndQTH, ncfMyState);
         end;
      LZDX:
         begin
         Result := StepBox(TC_BULGARIA);
         end;
      MAKROTHEN:
         begin
         Result := StepComment(TC_ENTERYOURFOURDIGITGRIDSQUARE, ncfMyGrid);
         end;
      MINNQSOPARTY:
         begin
         Result := StepField(ncfMyName);
         end;
      MST:
         begin
         Result := StepComment(TC_ENTERYOURNAME, ncfMyName);
         end;
      NAQSOCW:
         begin
         Result := StepComment(TC_ENTERYOURNAMEANDSTATE, ncfMyState) + StepField(ncfMyName);
         end;
      NAQSORTTY:
         begin
         Result := StepComment(TC_ENTERYOURNAMEANDSTATE, ncfMyState) + StepField(ncfMyName);
         end;
      NAQSOSSB:
         begin
         Result := StepComment(TC_ENTERYOURNAMEANDSTATE, ncfMyState) + StepField(ncfMyName);
         end;
      NASPRINTCW:
         begin
         Result := StepComment(TC_ENTERYOURQTHANDTHENAME, ncfMyState) + StepField(ncfMyName);
         end;
      NASPRINTRTTY:
         begin
         Result := StepComment(TC_ENTERYOURQTHANDTHENAME, ncfMyState) + StepField(ncfMyName);
         end;
      NCCCSPRINT:
         begin
         (* No member number in the NCCC Sprint exchange (issue 290). *)
         Result := StepField(ncfMyName) + StepComment(SNewContestEnterNameAndQTH, ncfMyState);
         end;
      NEWENGLANDQSO:
         begin
         Result := StepBox(TC_NEWENGLAND);
         end;
      NRAUBALTICCW:
         begin
         Result := StepComment(TC_ENTERYOURPROVINCEID, ncfMyState);
         end;
      NRAUBALTICSSB:
         begin
         Result := StepComment(TC_ENTERYOURPROVINCEID, ncfMyState);
         end;
      NZFIELDDAY:
         begin
         (* The branch is kept in MY ZONE and the row says so (issue 287). *)
         Result := StepComment(TC_ENTERYOURBRANCHNUMBER, ncfMyZone);
         end;
      OKDX:
         begin
         Result := StepBox(TC_CZECHREPUBLICORINSLOVAKIA);
         end;
      OKOMSSB:
         begin
         Result := StepBox(TC_CZECHREPUBLICORINSLOVAKIA);
         end;
      OLDNEWYEAR:
         begin
         Result := StepComment(TC_ENTERSUMOFYOURAGEANDAMOUNT, ncfMyQTH);
         end;
      OZCR_O:
         begin
         Result := StepComment(TC_OZCR, ncfMyState);
         end;
      OZHCRVHF:
         begin
         Result := StepComment(TC_ENTERYOURSIXDIGITGRIDSQUARE, ncfMyGrid);
         end;
      PACC:
         begin
         Result := StepBox(TC_NETHERLANDS);
         end;
      PCC:
         begin
         Result := StepBox(TC_ARKTIKACLUB);
         end;
      POTA:
         begin
         Result := StepCaption('Activator');
         end;
      R9W_UW9WK_MEMORIAL:
         begin
         Result := StepComment(TC_STATIONCLASS, ncfMyState);
         end;
      RADIOMEMORY:
         begin
         Result := StepComment(TC_AGECALLSIGNAGE, ncfMyQTH);
         end;
      RADIOVHFFD:
         begin
         Result := StepComment(TC_ENTERYOURSIXDIGITGRIDSQUARE, ncfMyGrid);
         end;
      RADIOYOC:
         begin
         (* Q136 (2026-10-22): the age it sends, in MY STATE. *)
         Result := StepComment(TC_ENTERYOURAGEINMYSTATEFIELD, ncfMyState);
         end;
      RAEM:
         begin
         Result := StepComment(TC_ENTERYOURGEOGRAPHICALCOORDINATES, ncfMyQTH);
         end;
      RDA:
         begin
         Result := StepBox(TC_RUSSIA);
         end;
      REFCW:
         begin
         Result := StepBox(TC_FRANCE);
         end;
      REFSSB:
         begin
         Result := StepBox(TC_FRANCE);
         end;
      RFASCHAMPIONSHIPCW:
         begin
         Result := StepComment(TC_RFAS, ncfMyQTH);
         end;
      RFCHAMPIONSHIPCW:
         begin
         Result := StepComment(TC_ENTERYOURZONE, ncfMyState);
         end;
      RFCHAMPIONSHIPSSB:
         begin
         Result := StepComment(TC_ENTERYOURZONE, ncfMyState);
         end;
      RSGB18:
         begin
         Result := StepBox(TC_UK);
         end;
      RSGB_ROPOCO_CW:
         begin
         Result := StepComment(TC_ENTERYOURPOSTCODE, ncfMyPostalCode);
         end;
      RSGB_ROPOCO_SSB:
         begin
         Result := StepComment(TC_ENTERYOURPOSTCODE, ncfMyPostalCode);
         end;
      RTC:
         begin
         Result := StepComment(TC_ENTERYOURFOURDIGITGRIDSQUARE, ncfMyGrid);
         end;
      RU3AXMEMORIAL:
         begin
         (* Issue 57 (2025 rules, rule 4): the exchange is the grid. *)
         Result := StepComment(TC_ENTERYOURFOURDIGITGRIDSQUARE, ncfMyGrid);
         end;
      RUSSIANDX:
         begin
         Result := StepBox(TC_RUSSIA);
         end;
      SPDX:
         begin
         Result := StepBox(TC_POLAND);
         end;
      SPRINTSSB:
         begin
         Result := StepComment(TC_ENTERYOURQTHANDTHENAME, ncfMyState) + StepField(ncfMyName);
         end;
      SST:
         begin
         Result := StepComment(TC_ENTERYOURNAMEANDSTATE, ncfMyState) + StepField(ncfMyName);
         end;
      STEWPERRY:
         begin
         Result := StepComment(TC_ENTERYOURFOURDIGITGRIDSQUARE, ncfMyGrid);
         end;
      TESLA:
         begin
         Result := StepComment(TC_ENTERYOURFOURDIGITGRIDSQUARE, ncfMyGrid);
         end;
      UA4WCHAMPIONSHIP:
         begin
         (* The translated constant since 2026-10-17 (Q71, NY4I "Da"); it was
            the fixed literal 'Enter your RDA (for Russian stations) or four
            digit grid square:'. *)
         Result := StepComment(TC_ENTERYOURRDAIDORGRID, ncfMyQTH);
         end;
      UBACW:
         begin
         Result := StepBox(TC_BELGIUM);
         end;
      UBASSB:
         begin
         Result := StepBox(TC_BELGIUM);
         end;
      UKEI:
         begin
         Result := StepBox(TC_UKEI);
         end;
      UKRAINECHAMPIONSHIP:
         begin
         Result := StepComment(TC_ENTERYOUROBLASTID, ncfMyState);
         end;
      UKRAINIAN:
         begin
         Result := StepBox(TC_UKRAINE);
         end;
      UNDX:
         begin
         Result := StepBox(TC_KAZAKHSTAN);
         end;
      WAG:
         begin
         Result := StepBox(TC_GERMANY);
         end;
      WINTERFIELDDAY:
         begin
         Result := StepField(ncfMyFDClass) + StepField(ncfMySection);
         end;
      WWDIGI:
         begin
         Result := StepComment(TC_ENTERYOURFOURDIGITGRIDSQUARE, ncfMyGrid);
         end;
      WWPMC:
         begin
         Result := StepBox('PMC');
         end;
      YODX:
         begin
         Result := StepBox(TC_ROMANIA);
         end;
      YOTA:
         begin
         Result := StepComment(TC_ENTERYOURAGEINMYSTATEFIELD, ncfMyState);
         end;
      YOUTHCHAMPIONSHIPRF:
         begin
         Result := StepComment(TC_ENTERYOURAGEINMYSTATEFIELD, ncfMyState);
         end;
      YUDX:
         begin
         Result := StepBox(TC_YUGOSLAVIA);
         end;
   end;
end;

function ExpectedWhenTicked(aContest: ContestType): string;
begin
   Result := '';
   case aContest of
      ALRS_UA1DZ_CUP:
         begin
         Result := StepComment(TC_ENTERYOURRDAIDORGRID, ncfMyState);
         end;
      ARI_DX:
         begin
         Result := StepComment(TC_ENTERYOURPROVINCEID, ncfMyState);
         end;
      ARKTIKA_SPRING:
         begin
         (* The membership row names what it holds (issue 51), and is MY
            MEMBER NO since 2026-12-10. *)
         Result := StepCommentLabelled(TC_ENTERYOURMEMBERSHIPNUMBER, ncfMyMemberNo,
                                       SNewContestMemberNumberLabel);
         end;
      ARRL10:
         begin
         Result := StepCommentLabelled(TC_ENTERTHEQTHTHATYOUWANTTOSEND, ncfMyState,
                                       SNewContestStateProvinceLabel);
         end;
      ARRL160:
         begin
         (* The row names the ARRL/RAC section it holds (2026-12-02). *)
         Result := StepCommentLabelled(TC_ENTERTHEQTHTHATYOUWANTTOSEND, ncfMyState,
                                       SNewContestHostAreaSectionLabel);
         end;
      ARRL_RTTY_ROUNDUP:
         begin
         Result := StepCommentLabelled(TC_ENTERTHEQTHTHATYOUWANTTOSEND, ncfMyState,
                                       SNewContestStateProvinceLabel);
         end;
      BSCI:
         begin
         Result := StepComment('', ncfMyState);
         end;
      CANADA_DAY:
         begin
         Result := StepComment(TC_ENTERYOURPROVINCEID, ncfMyState);
         end;
      CANADA_WINTER:
         begin
         Result := StepComment(TC_ENTERYOURPROVINCEID, ncfMyState);
         end;
      CIS:
         begin
         Result := StepComment(TC_ENTERYOUROBLASTID, ncfMyState);
         end;
      CQ160CW:
         begin
         Result := StepCommentLabelled(TC_ENTERSTATEFORUSPROVINCEFORCANADA, ncfMyState,
                                       SNewContestStateProvinceLabel);
         end;
      CQ160SSB:
         begin
         Result := StepCommentLabelled(TC_ENTERSTATEFORUSPROVINCEFORCANADA, ncfMyState,
                                       SNewContestStateProvinceLabel);
         end;
      CQIR:
         begin
         Result := StepComment(TC_ENTERYOURCOUNTYCODE, ncfMyState);
         end;
      CQWWRTTY:
         begin
         Result := StepCommentLabelled(TC_ENTERSTATEFORUSPROVINCEFORCANADA, ncfMyState,
                                       SNewContestStateProvinceLabel);
         end;
      DARC10M:
         begin
         Result := StepComment(TC_ENTERYOURDOK, ncfMyState);
         end;
      DARCXMAS:
         begin
         Result := StepComment(TC_ENTERYOURDOK, ncfMyState);
         end;
      EUDX:
         begin
         Result := StepComment(TC_ENTERYOURDISTRICTABBREVIATION, ncfMyState);
         end;
      GAGARINCUP:
         begin
         Result := StepComment(TC_GAGARIN, ncfMyState);
         end;
      HADX:
         begin
         Result := StepComment(TC_ENTERYOURCOUNTYCODE, ncfMyState);
         end;
      HELVETIA:
         begin
         Result := StepComment(TC_ENTERYOURPROVINCEID, ncfMyState);
         end;
      IARU:
         begin
         Result := StepComment('', ncfMyState);
         end;
      IOTA:
         begin
         Result := StepComment(TC_ENTERYOURIOTAREFERENCEDESIGNATOR, ncfMyState);
         end;
      IRTS:
         begin
         Result := StepComment(TC_ENTERYOURCOUNTYCODE, ncfMyState);
         end;
      JIDXCW:
         begin
         Result := StepComment(TC_PREFECTURE, ncfMyPrefecture);
         end;
      JIDXSSB:
         begin
         Result := StepComment(TC_PREFECTURE, ncfMyPrefecture);
         end;
      KINGOFSPAINCW:
         begin
         Result := StepComment(TC_ENTERYOURPROVINCEID, ncfMyState);
         end;
      KINGOFSPAINSSB:
         begin
         Result := StepComment(TC_ENTERYOURPROVINCEID, ncfMyState);
         end;
      LZDX:
         begin
         Result := StepComment(TC_ENTERYOURDISTRICTABBREVIATION, ncfMyState);
         end;
      NEWENGLANDQSO:
         begin
         Result := StepComment(TC_NEWENGLANDSTATEABREVIATION, ncfMyState);
         end;
      OKDX:
         begin
         Result := StepComment(TC_ENTERYOURDISTRICTABBREVIATION, ncfMyState);
         end;
      OKOMSSB:
         begin
         Result := StepComment(TC_ENTERYOURDISTRICTABBREVIATION, ncfMyState);
         end;
      PACC:
         begin
         Result := StepComment(TC_ENTERYOURPROVINCEID, ncfMyState);
         end;
      PCC:
         begin
         (* The membership row names what it holds (issue 51), and is MY
            MEMBER NO since 2026-12-10. *)
         Result := StepCommentLabelled(TC_ENTERYOURMEMBERSHIPNUMBER, ncfMyMemberNo,
                                       SNewContestMemberNumberLabel);
         end;
      POTA:
         begin
         Result := StepComment(SParkListPrompt, ncfMyPark) +
                   StepCommentLabelled(SParkStateType, ncfMyState, SParkStateLabel);
         end;
      RDA:
         begin
         Result := StepComment(TC_ENTERYOURRDAID, ncfMyState);
         end;
      REFCW:
         begin
         Result := StepComment(TC_DEPARTMENT, ncfMyState);
         end;
      REFSSB:
         begin
         Result := StepComment(TC_DEPARTMENT, ncfMyState);
         end;
      RSGB18:
         begin
         Result := StepComment(TC_ENTERYOURDISTRICTABBREVIATION, ncfMyState);
         end;
      RUSSIANDX:
         begin
         Result := StepComment(TC_ENTERYOUROBLASTID, ncfMyState);
         end;
      SPDX:
         begin
         Result := StepComment(TC_ENTERYOURDISTRICTABBREVIATION, ncfMyState);
         end;
      UBACW:
         begin
         Result := StepComment(TC_ENTERYOURPROVINCEID, ncfMyState);
         end;
      UBASSB:
         begin
         Result := StepComment(TC_ENTERYOURPROVINCEID, ncfMyState);
         end;
      UKEI:
         begin
         Result := StepComment(TC_ENTERYOURDISTRICTCODE, ncfMyState);
         end;
      UKRAINIAN:
         begin
         Result := StepComment(TC_ENTERYOUROBLASTID, ncfMyState);
         end;
      UNDX:
         begin
         Result := StepComment(TC_ENTERYOUROBLASTID, ncfMyState);
         end;
      WAG:
         begin
         Result := StepComment(TC_ENTERYOURDOK, ncfMyState);
         end;
      WWPMC:
         begin
         Result := StepComment(TC_ENTERYOURCITYIDENTIFIER, ncfMyState);
         end;
      YODX:
         begin
         Result := StepComment(TC_ENTERYOURDISTRICTABBREVIATION, ncfMyState);
         end;
      YUDX:
         begin
         Result := StepComment(TC_ENTERYOURCOUNTYCODE, ncfMyState);
         end;
   end;
end;

(* What a contest's prompts render to at one of the two moments. *)
function RenderedPrompts(aContest: ContestType; aTicked: boolean): string;
var
   obj: TContestBase;
   prompts: TNewContestPrompts;
   i: integer;
begin
   Result := '';
   obj := Make(aContest);
   prompts := TNewContestPrompts.Create;
   try
      obj.DescribeNewContestPrompts(prompts);
      if aTicked then
         begin
         for i := 0 to prompts.InsideCount - 1 do
            begin
            Result := Result + Rendered(prompts.Inside(i));
            end;
         end
      else
         begin
         for i := 0 to prompts.ChoiceCount - 1 do
            begin
            Result := Result + Rendered(prompts.Choice(i));
            end;
         end;
   finally
      prompts.Free;
      obj.Free;
      end;
end;

(* EVERY CONTEST -- class or not -- prompts exactly as the dialog's arms did:
  the party head, then the arm, on choosing; the arm on ticking the box. *)
procedure TContestDisplayTests.Test_NewContestPromptsAreTheDialogsArms;
var
   c: ContestType;
   who: string;
begin
   BeginTest('Test_NewContestPromptsAreTheDialogsArms');
   for c := Low(ContestType) to High(ContestType) do
      begin
      who := string(ContestTypeSA[c]);
      CheckEquals(ExpectedHead(c) + ExpectedOnChoice(c), RenderedPrompts(c, False),
                  who + ' on choosing');
      CheckEquals(ExpectedWhenTicked(c), RenderedPrompts(c, True),
                  who + ' on ticking the box');
      end;

   (* Two the parse could get wrong, written out by hand. *)
   CheckEquals(StepComment(TC_ENTERYOURNAMEANDSTATE, ncfMyState) + StepField(ncfMyName),
               RenderedPrompts(NAQSOCW, False), 'NAQP: the state row first, then the name');
   CheckEquals(StepComment(Format(TC_ENTERYOURCOUNTYORSTATEPOROVINCEDX, ['CO', 'CO']), ncfMyState),
               RenderedPrompts(COLORADOQSOPARTY, False),
               'Colorado: the head alone -- its exchange has no name (2026 rules)');
   CheckEquals(StepComment(Format(TC_ENTERYOURCOUNTYORSTATEPOROVINCEDX, ['MN', 'MN']), ncfMyState) +
               StepField(ncfMyName),
               RenderedPrompts(MINNQSOPARTY, False), 'Minnesota: the head, then the name');
   CheckEquals(StepComment(Format(TC_ENTERYOURCOUNTYORSTATEPOROVINCEDX, ['7th area', '7th area']),
                           ncfMyState),
               RenderedPrompts(SEVENQP, False), '7QP: its own words for its area');
   CheckEquals(StepComment(TC_ENTERYOURISTRICTIFINVE7, ncfMyState),
               RenderedPrompts(BCQP, False), 'British Columbia: no head');
end;

(* A ROW IS LABELLED FOR WHAT IT HOLDS (NY4I, 2026-11-11). Three contests
  name a row themselves (TNewContestPrompt.RowLabel), and each still asks
  for the field whose command is queued (uTestNewContestHostArea drives the
  dialog for that):
    - the European HF Championship and KVP ask for the year of the first
      licence, kept in MY ZONE; the row read MY ZONE. Their one step is
      labelled SNewContestLicenseYearLabel.
    - the CWT asks for a QTH or a CWops member number, kept in MY STATE; the
      row read MY STATE. Its SECOND step (after MY NAME) is labelled
      SNewContestQTHOrMemberLabel.
  The Locust QSO Party and the NCCC Sprint show the same prompt words but
  take no member number (a name and a QTH), so their rows keep MY STATE.
  The Jock White Field Day asks for its NZART branch number, kept in MY
  ZONE, and its row reads MY ZONE ON PURPOSE (issue 287, NY4I's ruling on
  issue 320: "every label that shows it says Zone"); issue 320 moves the
  branch to its own MY BRANCH NUMBER setting.
  PCC and Arktika Spring label the row they ask on TICKING (issue 51) --
  ExpectedInsideRowLabel below -- and so does the ARRL 160 (2026-12-02):
  its W/VE entrant sends an ARRL/RAC section, kept in MY STATE, so its
  ticked row reads MY SECTION. ARRL 10 and the RTTY Roundup ask the same
  words for a state or province and keep MY STATE.
  Every other step of every contest gives no label, so its row reads its
  command name as before: a registry walk, so a by-id contest is held too. *)

(* The one labelled step aContest states on choosing, or False when it
  labels none. A function, not a typed-constant table: the labels are
  resourcestrings. *)
function ExpectedLabelledRow(aContest: TContestBase;
                             out aStep: integer;
                             out aField: TNewContestField;
                             out aComment, aRowLabel: string): boolean;
begin
   Result := True;
   if IsLegacyContest(aContest, EUROPEANHFC) or IsLegacyContest(aContest, KVP) then
      begin
      aStep := 0;
      aField := ncfMyLicenseYear;
      aComment := TC_ENTERTHELASTTWODIGITSOFTHEYEAR;
      aRowLabel := SNewContestLicenseYearLabel;
      end
   else if IsLegacyContest(aContest, CWOPS) then
      begin
      aStep := 1;
      aField := ncfMyState;
      aComment := TC_ENTERYOURNAMEANDQTH;
      aRowLabel := SNewContestQTHOrMemberLabel;
      end
   else
      begin
      Result := False;
      aStep := -1;
      aField := ncfMyState;
      aComment := '';
      aRowLabel := '';
      end;
end;

(* THE ROW LABEL A CONTEST GIVES WHEN ITS "I AM IN" BOX IS TICKED (issue 51):
  PCC and Arktika Spring ask a club member for its number, kept in MY MEMBER
  NO since 2026-12-10 (MY STATE before), and label that row SNewContestMemberNumberLabel. ARRL 160's reads MY
  SECTION, and the state-or-province rows read MY STATE/PROV. Every other
  contest's ticked rows give no label. *)
function ExpectedInsideRowLabel(aContest: TContestBase): string;
begin
   (* The club-member boxes -- PCC's, Arktika Spring's and, by its id (a by-id
      contest has no member to name), the Marconi Club QSO Party Day's (#450). *)
   if IsLegacyContest(aContest, PCC) or IsLegacyContest(aContest, ARKTIKA_SPRING) or
      (ContestId(HandleOf(aContest)) = 'MCD-QSO-PARTY') then
      begin
      Result := SNewContestMemberNumberLabel;
      end
   else if IsLegacyContest(aContest, ARRL160) then
      begin
      Result := SNewContestHostAreaSectionLabel;
      end
   else if IsLegacyContest(aContest, ARRL10)            or
           IsLegacyContest(aContest, ARRL_RTTY_ROUNDUP) or
           IsLegacyContest(aContest, CQ160CW)           or
           IsLegacyContest(aContest, CQ160SSB)          or
           IsLegacyContest(aContest, CQWWRTTY) then
      begin
      Result := SNewContestStateProvinceLabel;
      end
   else
      begin
      Result := '';
      end;
end;

(* ADDSTARTUPFIELD STATES THE WHOLE FIELD (2026-11-23): the step is a comment
  row of that field, with its label, its sentence, its pattern and its kind.
  Every other way of asking leaves the pattern '' and the kind nitAny. *)
procedure TContestDisplayTests.Test_AddStartUpFieldStoresItsPatternAndType;
var
   prompts: TNewContestPrompts;
   step: TNewContestPrompt;
begin
   BeginTest('Test_AddStartUpFieldStoresItsPatternAndType');
   prompts := TNewContestPrompts.Create;
   try
      prompts.AskFieldWithComment('plain', ncfMyName);
      prompts.AddStartUpField(ncfMyZone, 'THE LABEL', 'the sentence', '^[0-9]+$',
                              nitAlphaNumeric);
      CheckEquals(2, prompts.ChoiceCount, 'two steps');
      step := prompts.Choice(0);
      CheckEquals('', step.Pattern, 'a plain step states no pattern');
      CheckEquals(Ord(nitAny), Ord(step.InputType), 'and no kind');
      step := prompts.Choice(1);
      CheckEquals(Ord(npkFieldWithComment), Ord(step.Kind), 'a row with a comment');
      CheckEquals(Ord(ncfMyZone), Ord(step.Field), 'of its field');
      CheckEquals('THE LABEL', step.RowLabel, 'its label');
      CheckEquals('the sentence', step.Text, 'its sentence');
      CheckEquals('^[0-9]+$', step.Pattern, 'its pattern');
      CheckEquals(Ord(nitAlphaNumeric), Ord(step.InputType), 'its kind');
   finally
      prompts.Free;
   end;
end;

(* THE ALL JA ASKS ITS TWO FIELDS WITH THE SPONSOR'S VALUES (NY4I,
  2026-11-23): the prefecture numbers of DXLog's ALLJA.txt (02..48 and
  Hokkaido's 101..114), numeric; the power class letter, alphabetic. The
  dialog's test, StartUpFieldValueAccepted, trims and upper-cases. *)
procedure TContestDisplayTests.Test_TheAllJAAsksItsTwoStartUpFields;
const
   PREF_TAKEN: array[0..5] of string = ('02', '48', '101', '114', '12', ' 25 ');
   PREF_REFUSED: array[0..8] of string = ('01', '49', '50', '115', 'H', '2', '100',
                                         '0', '');
   POWER_TAKEN: array[0..5] of string = ('H', 'M', 'L', 'P', 'h', ' p ');
   POWER_REFUSED: array[0..4] of string = ('X', 'HM', '1', 'Q', '');
var
   obj: TContestBase;
   prompts: TNewContestPrompts;
   i: integer;
begin
   BeginTest('Test_TheAllJAAsksItsTwoStartUpFields');
   obj := ContestIdentity(ALLJA);
   prompts := TNewContestPrompts.Create;
   try
      obj.DescribeNewContestPrompts(prompts);
      CheckEquals(2, prompts.ChoiceCount, 'ALL JA: two steps');
      if prompts.ChoiceCount = 2 then
         begin
         CheckEquals(Ord(ncfMyPrefecture), Ord(prompts.Choice(0).Field), 'the prefecture first');
         CheckEquals(ALLJA_PREFECTURE_PATTERN, prompts.Choice(0).Pattern, 'its pattern');
         CheckEquals(Ord(nitNumeric), Ord(prompts.Choice(0).InputType), 'numeric');
         CheckEquals(Ord(ncfMyPowerClass), Ord(prompts.Choice(1).Field), 'then the power class');
         CheckEquals(ALLJA_POWER_CLASS_PATTERN, prompts.Choice(1).Pattern, 'its pattern');
         CheckEquals(Ord(nitAlpha), Ord(prompts.Choice(1).InputType), 'alphabetic');
         end;
   finally
      prompts.Free;
   end;

   for i := Low(PREF_TAKEN) to High(PREF_TAKEN) do
      begin
      CheckTrue(StartUpFieldValueAccepted(ALLJA_PREFECTURE_PATTERN, PREF_TAKEN[i]),
                'prefecture "' + PREF_TAKEN[i] + '" is taken');
      end;
   for i := Low(PREF_REFUSED) to High(PREF_REFUSED) do
      begin
      CheckFalse(StartUpFieldValueAccepted(ALLJA_PREFECTURE_PATTERN, PREF_REFUSED[i]),
                 'prefecture "' + PREF_REFUSED[i] + '" is refused');
      end;
   for i := Low(POWER_TAKEN) to High(POWER_TAKEN) do
      begin
      CheckTrue(StartUpFieldValueAccepted(ALLJA_POWER_CLASS_PATTERN, POWER_TAKEN[i]),
                'power class "' + POWER_TAKEN[i] + '" is taken');
      end;
   for i := Low(POWER_REFUSED) to High(POWER_REFUSED) do
      begin
      CheckFalse(StartUpFieldValueAccepted(ALLJA_POWER_CLASS_PATTERN, POWER_REFUSED[i]),
                 'power class "' + POWER_REFUSED[i] + '" is refused');
      end;

   (* No pattern takes anything, and a pattern written without anchors still
     has to match the WHOLE value. *)
   CheckTrue(StartUpFieldValueAccepted('', 'anything at all'), 'no pattern: anything');
   CheckTrue(StartUpFieldValueAccepted('[0-9]+', '123'), 'an unanchored pattern, whole');
   CheckFalse(StartUpFieldValueAccepted('[0-9]+', '12A'), 'an unanchored pattern is anchored');
end;

(* NO CONTEST ASKS TWO FIELDS THAT LAND IN ONE SLOT (2026-11-23): two rows
  editing one station fact would let the second silently overwrite the first.
  Every step a contest states -- on choosing and on ticking its box -- is
  mapped to its fact (StationFactOfNewContestField); the same FIELD twice is
  one row, so only two DIFFERENT fields with one fact fail. Measured when
  written: no contest asks both ncfMyQTH and ncfMyState (the only two fields
  sharing a slot, sfState), so there is no recorded exception. *)
procedure TContestDisplayTests.Test_NoContestAsksTwoFieldsForOneSlot;
var
   contests: TContestIdentityList;
   obj: TContestBase;
   prompts: TNewContestPrompts;
   fields: array of TNewContestField;
   k, i, j: integer;
   who: string;

   procedure Note(const aStep: TNewContestPrompt);
   begin
      if aStep.Kind in [npkField, npkFieldWithComment] then
         begin
         SetLength(fields, Length(fields) + 1);
         fields[High(fields)] := aStep.Field;
         end;
   end;

begin
   BeginTest('Test_NoContestAsksTwoFieldsForOneSlot');
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      obj := contests[k];
      who := ContestWho(obj);
      SetLength(fields, 0);
      prompts := TNewContestPrompts.Create;
      try
         obj.DescribeNewContestPrompts(prompts);
         for i := 0 to prompts.ChoiceCount - 1 do
            begin
            Note(prompts.Choice(i));
            end;
         for i := 0 to prompts.InsideCount - 1 do
            begin
            Note(prompts.Inside(i));
            end;
      finally
         prompts.Free;
         end;
      for i := 0 to High(fields) do
         begin
         for j := i + 1 to High(fields) do
            begin
            if fields[i] <> fields[j] then
               begin
               CheckFalse(StationFactOfNewContestField(fields[i]) =
                          StationFactOfNewContestField(fields[j]),
                          who + ': fields ' + IntToStr(Ord(fields[i])) + ' and ' +
                          IntToStr(Ord(fields[j])) + ' land in one slot');
               end;
            end;
         end;
      end;
end;

procedure TContestDisplayTests.Test_ARowIsLabelledForWhatItHolds;
var
   contests: TContestIdentityList;
   obj: TContestBase;
   prompts: TNewContestPrompts;
   step: TNewContestPrompt;
   k, i: integer;
   labelled: boolean;
   labelledStep: integer;
   field: TNewContestField;
   comment, rowLabel: string;
   who: string;
begin
   BeginTest('Test_ARowIsLabelledForWhatItHolds');
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      obj := contests[k];
      who := ContestWho(obj);
      labelled := ExpectedLabelledRow(obj, labelledStep, field, comment, rowLabel);
      prompts := TNewContestPrompts.Create;
      try
         obj.DescribeNewContestPrompts(prompts);
         if labelled then
            begin
            CheckTrue(labelledStep < prompts.ChoiceCount, who + ': the labelled step is there');
            if labelledStep < prompts.ChoiceCount then
               begin
               step := prompts.Choice(labelledStep);
               CheckEquals(Ord(npkFieldWithComment), Ord(step.Kind), who + ': a row with a comment');
               CheckEquals(Ord(field), Ord(step.Field),
                           who + ': the row still queues its field''s command');
               CheckEquals(comment, step.Text, who + ': beside its prompt');
               CheckEquals(rowLabel, step.RowLabel, who + ': the row names what it holds');
               end;
            end;
         for i := 0 to prompts.ChoiceCount - 1 do
            begin
            (* THE ALL JA STATES ITS TWO STARTUP FIELDS WHOLE (AddStartUpField,
              2026-11-23), each labelled with its own command name: pinned by
              name in Test_TheAllJAAsksItsTwoStartUpFields, not here. *)
            if IsLegacyContest(obj, ALLJA) or
               IsLegacyContest(obj, ARRLFIELDDAY) then
               begin
               Continue;
               end;
            if (not labelled) or (i <> labelledStep) then
               begin
               CheckEquals('', prompts.Choice(i).RowLabel,
                           who + ': no row label on choosing, step ' + IntToStr(i));
               end;
            end;
         for i := 0 to prompts.InsideCount - 1 do
            begin
            if prompts.Inside(i).InputType = nitParkState then
               begin
               (* THE STATE OF AN ACTIVATOR'S PARKS (issue 400): POTA alone. *)
               CheckTrue(IsLegacyContest(obj, POTA), who + ': asks the parks'' state');
               CheckEquals(SParkStateLabel, prompts.Inside(i).RowLabel,
                           who + ': the state row names itself');
               end
            else
               begin
               CheckEquals(ExpectedInsideRowLabel(obj), prompts.Inside(i).RowLabel,
                           who + ': the row label on ticking');
               end;
            end;
      finally
         prompts.Free;
         end;
      end;

   (* THE CWT BY NAME, so an emptied registry or a renamed member cannot pass
      it by skipping: MY NAME, then the labelled MY STATE row. *)
   CheckEquals(StepField(ncfMyName) +
               StepCommentLabelled(TC_ENTERYOURNAMEANDQTH, ncfMyState,
                                   SNewContestQTHOrMemberLabel),
               RenderedPrompts(CWOPS, False), 'CWT: MY NAME, then the QTH-or-member row');

   (* THE ARRL 160 AND ARRL 10 BY NAME (2026-12-02): both ask "the QTH that
      you want to send" when their box is ticked, and both queue MY STATE.
      The ARRL 160's entrant sends an ARRL/RAC section, so its row reads MY
      SECTION; the ARRL 10's sends a state or province, so its row reads MY
      STATE/PROV. *)
   CheckEquals(StepCommentLabelled(TC_ENTERTHEQTHTHATYOUWANTTOSEND, ncfMyState,
                                   SNewContestHostAreaSectionLabel),
               RenderedPrompts(ARRL160, True),
               'ARRL 160: the ticked row reads MY SECTION and queues MY STATE');
   CheckEquals('MY SECTION', SNewContestHostAreaSectionLabel,
               'the section label is the words MY SECTION');
   CheckEquals(StepCommentLabelled(TC_ENTERTHEQTHTHATYOUWANTTOSEND, ncfMyState,
                                   SNewContestStateProvinceLabel),
               RenderedPrompts(ARRL10, True),
               'ARRL 10: the ticked row reads MY STATE/PROV');

   (* THE JOCK WHITE FIELD DAY BY NAME (issue 287): the branch-number prompt
      sits beside a row that says what it edits -- MY ZONE, unlabelled, since
      the branch is kept in the zone until issue 320. *)
   CheckEquals(StepComment(TC_ENTERYOURBRANCHNUMBER, ncfMyZone),
               RenderedPrompts(NZFIELDDAY, False),
               'JWFD: the branch prompt beside the MY ZONE row');

   (* ONLY THE CWT ASKS FOR A MEMBER NUMBER (issue 290): the Locust QSO Party
      and the NCCC Sprint take a name and a QTH, so their prompt does not
      offer one. Pinned against the words as well as the constant, so a
      later edit that puts 'member' back into the shared text fails here. *)
   CheckEquals(StepField(ncfMyName) + StepComment(SNewContestEnterNameAndQTH, ncfMyState),
               RenderedPrompts(LQP, False), 'LQP: MY NAME, then name-and-QTH, no member number');
   CheckEquals(StepField(ncfMyName) + StepComment(SNewContestEnterNameAndQTH, ncfMyState),
               RenderedPrompts(NCCCSPRINT, False),
               'NCCC Sprint: MY NAME, then name-and-QTH, no member number');
   CheckEquals(0, Pos('MEMBER', UpperCase(SNewContestEnterNameAndQTH)),
               'the LQP/NCCC prompt does not mention a member number');
   CheckTrue(Pos('MEMBER', UpperCase(TC_ENTERYOURNAMEANDQTH)) > 0,
             'the CWT prompt still offers the member number');
end;

(* ------------------------------------------------------------------------ *)
(* THE TOTALS WINDOW, THE SUMMARY SHEET, THE HOUR TOTALS                     *)
(* ------------------------------------------------------------------------ *)

(* WHICH CONTESTS NAME THEIR LOG BY SESSION (NY4I, 2026-12-17): the base says
   False (one running per date); the CWT and the CW Open, several sessions a
   day, say True and a start. A list that only a decision grows. The start
   for the CWT at 06:16Z on Thursday 2026-12-17 is that day's 07:00. *)
procedure TContestDisplayTests.Test_OnlyMultiSessionContestsNameTheirLogBySession;
var
   identities: TContestIdentityList;
   k: integer;
   obj: TContestBase;
   start: TDateTime;
   found: string;
begin
   BeginTest('Test_OnlyMultiSessionContestsNameTheirLogBySession');
   identities := IdentitiesToWalk;
   found := '';
   for k := 0 to High(identities) do
      begin
      obj := Make(HandleOf(identities[k]), NoStation);
      try
         if obj.LogNameSessionStart((EncodeDate(2026, 12, 17) + EncodeTime(6, 16, 0, 0)), start) then
            begin
            found := found + ContestId(HandleOf(identities[k])) + ';';
            if ContestId(HandleOf(identities[k])) = 'CWOPS' then
               begin
               CheckTrue(Abs(start - (EncodeDate(2026, 12, 17) + EncodeTime(7, 0, 0, 0))) < 1 / 86400,
                         'the CWT at 06:16Z is for the 07:00Z session');
               end;
            end
         else
            begin
            CheckTrue(start = 0, ContestWho(identities[k]) + ': no start when it names none');
            end;
      finally
         obj.Free;
      end;
      end;
   CheckTrue(Pos('CWOPS;', found) > 0, 'the CWT names its log by session');
   CheckTrue(Pos('CWOPEN;', found) > 0, 'the CW Open names its log by session');
   CheckEquals(2, Length(found) - Length(StringReplace(found, ';', '', [rfReplaceAll])),
               'no other contest does, until one is decided: ' + found);
end;

procedure TContestDisplayTests.Test_TotalsDisplay;
var
   identities: TContestIdentityList;
   k: integer;
   c: ContestType;
   obj: TContestBase;
   d: TTotalsDisplay;
   who: string;
begin
   BeginTest('Test_TotalsDisplay');
   identities := IdentitiesToWalk;
   for k := 0 to High(identities) do
      begin
      c := ArmMemberOf(identities[k]);
      who := ContestWho(identities[k]);
      obj := Make(HandleOf(identities[k]), NoStation);
      try
         d := obj.TotalsDisplay;
         case c of
            IARU:
               begin
               CheckEquals(TC_HQMULTS, d.DomesticMultsCaption, 'IARU: HQ multipliers');
               CheckEquals('CW HQ', d.DomesticMultsCaptionCW, 'IARU on CW');
               CheckEquals('Ph HQ', d.DomesticMultsCaptionPhone, 'IARU on phone');
               CheckFalse(d.ShowsModeShares, 'IARU shows QSO rows');
               end;
            RUSSIANDX, RU3AXMEMORIAL:
               begin
               CheckEquals(TC_OBLASTS, d.DomesticMultsCaption, who + ': oblasts');
               CheckEquals('CW Dom', d.DomesticMultsCaptionCW, who + ' on CW');
               CheckEquals('Ph Dom', d.DomesticMultsCaptionPhone, who + ' on phone');
               CheckFalse(d.ShowsModeShares, who + ' shows QSO rows');
               end;
            OZCR_O:
               begin
               CheckTrue(d.ShowsModeShares, 'the OZCHR teams show mode shares');
               CheckEquals(TC_DOMMULTS, d.DomesticMultsCaption, 'OZCHR teams: the usual label');
               end;
            CWOPEN:
               begin
               (* Issue 277: the multiplier is each different callsign, so
                 the prefix row says Calls -- and nothing else moves. *)
               CheckEquals(STotalsCallsignMults, d.PrefixMultsCaption, 'CW Open: callsign multipliers');
               CheckEquals('CW Calls', d.PrefixMultsCaptionCW, 'CW Open on CW');
               CheckEquals('Ph Calls', d.PrefixMultsCaptionPhone, 'CW Open on phone');
               CheckFalse(d.ShowsModeShares, 'CW Open shows QSO rows');
               CheckEquals(TC_DOMMULTS, d.DomesticMultsCaption, 'CW Open: the usual domestic label');
               end;
         else
            begin
            CheckFalse(d.ShowsModeShares, who + ' shows QSO rows');
            CheckEquals(TC_DOMMULTS, d.DomesticMultsCaption, who + ' label');
            CheckEquals('CW Dom', d.DomesticMultsCaptionCW, who + ' CW label');
            CheckEquals('Ph Dom', d.DomesticMultsCaptionPhone, who + ' phone label');
            end;
         end;
      (* THE PREFIX ROW SAYS PREFIXES EVERYWHERE BUT THE CW OPEN (issue 277)
        -- a contest that labels it otherwise is added to the arm above, on
        its sponsor's rule, never by widening this test. The South Dakota QSO
        Party (issue 129) keeps its digital GRIDS on the prefix sheet: its
        row says so; so does the Mississippi QSO Party's (issue 123), for its
        FT4/FT8 grids. *)
      if (ContestId(HandleOf(identities[k])) = 'SD-QSO-PARTY') or
         (ContestId(HandleOf(identities[k])) = 'MS-QSO-PARTY') then
         begin
         CheckEquals(STotalsGridMults, d.PrefixMultsCaption, who + ': grids');
         CheckEquals('Grids', d.PrefixMultsCaption, who + ': the English caption');
         CheckEquals('CW Grids', d.PrefixMultsCaptionCW, who + ' on CW');
         CheckEquals('Ph Grids', d.PrefixMultsCaptionPhone, who + ' on phone');
         end
      (* THE ATLANTIC CANADA QSO PARTY (issue 116) keeps an in-region
        entrant's Atlantic province, per band and mode, on the prefix sheet:
        its row says PROVINCES. *)
      else if ContestId(HandleOf(identities[k])) = 'AC-QSO-PARTY' then
         begin
         CheckEquals(STotalsProvinceMults, d.PrefixMultsCaption, who + ': provinces');
         CheckEquals('Provinces', d.PrefixMultsCaption, who + ': the English caption');
         CheckEquals('CW Provs', d.PrefixMultsCaptionCW, who + ' on CW');
         CheckEquals('Ph Provs', d.PrefixMultsCaptionPhone, who + ' on phone');
         end
      (* THE VERMONT QSO PARTY (issue 270) keeps its approved club stations
        on the prefix sheet, keyed on the club's call: its row says CLUBS. *)
      else if ContestId(HandleOf(identities[k])) = 'VT-QSO-PARTY' then
         begin
         CheckEquals(STotalsClubStationMults, d.PrefixMultsCaption, who + ': club stations');
         CheckEquals('Clubs', d.PrefixMultsCaption, who + ': the English caption');
         CheckEquals('CW Clubs', d.PrefixMultsCaptionCW, who + ' on CW');
         CheckEquals('Ph Clubs', d.PrefixMultsCaptionPhone, who + ' on phone');
         end
      (* WRT, THE WEEKLY RTTY TEST (issue 25): "Each unique call (once per
        session) is a multiplier" -- the CW Open's rule, so its row says
        CALLS too. *)
      else if ContestId(HandleOf(identities[k])) = 'WRT' then
         begin
         CheckEquals(STotalsCallsignMults, d.PrefixMultsCaption, who + ': callsign multipliers');
         CheckEquals('CW Calls', d.PrefixMultsCaptionCW, who + ' on CW');
         CheckEquals('Ph Calls', d.PrefixMultsCaptionPhone, who + ' on phone');
         end
      (* THE CWT (CWOPS): "multiply total points by the number of unique
        callsigns worked" -- the worked call is the multiplier, so CALLS. It
        said Prefixes until 2026-12-17. *)
      else if ContestId(HandleOf(identities[k])) = 'CWOPS' then
         begin
         CheckEquals(STotalsCallsignMults, d.PrefixMultsCaption, who + ': callsign multipliers');
         end
      (* THE MARCONI CLUB's multiplier is each member worked, on the prefix
        sheet: its row says MEMBERS. *)
      else if ContestId(HandleOf(identities[k])) = 'MCD-QSO-PARTY' then
         begin
         CheckEquals('Members', d.PrefixMultsCaption, who + ': members');
         CheckEquals('CW Mems', d.PrefixMultsCaptionCW, who + ' on CW');
         CheckEquals('Ph Mems', d.PrefixMultsCaptionPhone, who + ' on phone');
         end
      (* THE ARRL 10-METER CONTEST counts its maritime mobiles' ITU REGIONS on
        the prefix sheet (2026-12-16): its row says REGIONS. Interim until
        issue 468 gives the region its own multiplier kind. *)
      else if c = ARRL10 then
         begin
         CheckEquals(STotalsRegionMults, d.PrefixMultsCaption, who + ': regions');
         CheckEquals('Regions', d.PrefixMultsCaption, who + ': the English caption');
         CheckEquals('CW Regs', d.PrefixMultsCaptionCW, who + ' on CW');
         CheckEquals('Ph Regs', d.PrefixMultsCaptionPhone, who + ' on phone');
         end
      else if c <> CWOPEN then
         begin
         CheckEquals(TC_PREFIX, d.PrefixMultsCaption, who + ' prefix label');
         CheckEquals('CW Pfxs', d.PrefixMultsCaptionCW, who + ' CW prefix label');
         CheckEquals('Ph Pfxs', d.PrefixMultsCaptionPhone, who + ' phone prefix label');
         end;
      (* THE ZONE ROW SAYS ZONES EVERYWHERE BUT WHERE THE "ZONE" IS THE YEAR
        OF FIRST LICENSE (2026-11-11) -- since issue 298 stage 3 decided by
        the stated kind, which the European HF Championship and KVP state
        (asserted first, so the arm cannot be vacuous). Every other contest
        renders as before. *)
      if IsLegacyContest(identities[k], EUROPEANHFC) or
         IsLegacyContest(identities[k], KVP) then
         begin
         CheckTrue(identities[k].ReceivedYearKind <> rykNone, who + ': states a year kind');
         end;
      if identities[k].ReceivedYearKind <> rykNone then
         begin
         CheckEquals(STotalsLicenseYearMults, d.ZoneMultsCaption, who + ': years');
         CheckEquals('Years', d.ZoneMultsCaption, who + ': the English caption');
         CheckEquals('CW Years', d.ZoneMultsCaptionCW, who + ' on CW');
         CheckEquals('Ph Years', d.ZoneMultsCaptionPhone, who + ' on phone');
         end
      else
         begin
         CheckEquals(TC_ZONE, d.ZoneMultsCaption, who + ' zone label');
         CheckEquals('CW Zone', d.ZoneMultsCaptionCW, who + ' CW zone label');
         CheckEquals('Ph Zone', d.ZoneMultsCaptionPhone, who + ' phone zone label');
         end;
      finally
         obj.Free;
         end;
      end;
end;

(* THE LOG GRID'S HEADING OVER THE ZONE COLUMN (2026-11-11): 'Zn' --
   ColumnsArray's own text, which is also the COLUMN WIDTH token and is never
   changed -- for every registered contest but the two whose "zone" is the
   year of first license. Asked of the identity: no station decides it. *)
procedure TContestDisplayTests.Test_ZoneColumnHeading;
var
   identities: TContestIdentityList;
   k: integer;
   who: string;
begin
   BeginTest('Test_ZoneColumnHeading');
   CheckEquals('Zn', string(ColumnsArray[logColZoneMult].Text),
               'the column''s own text -- the COLUMN WIDTH token -- is unchanged');
   identities := IdentitiesToWalk;
   for k := 0 to High(identities) do
      begin
      who := ContestWho(identities[k]);
      (* The kind decides since issue 298 stage 3; EUHFC and KVP state one. *)
      if IsLegacyContest(identities[k], EUROPEANHFC) or
         IsLegacyContest(identities[k], KVP) then
         begin
         CheckTrue(identities[k].ReceivedYearKind <> rykNone, who + ': states a year kind');
         end;
      if identities[k].ReceivedYearKind <> rykNone then
         begin
         CheckEquals(SLogColumnLicenseYear, identities[k].ZoneColumnHeading, who + ': year');
         CheckEquals('Year', identities[k].ZoneColumnHeading, who + ': the English heading');
         end
      else
         begin
         CheckEquals('Zn', identities[k].ZoneColumnHeading, who + ': zone');
         end;
      end;
end;

(* THE QTH COLUMN IS 'QTH', ONE LINE A ROW, for every registered contest but
   POTA, whose QTH is the parks worked. *)
procedure TContestDisplayTests.Test_OnlyPOTAsQTHColumnIsAListOfParks;
var
   identities: TContestIdentityList;
   k: integer;
   who: string;
begin
   BeginTest('Test_OnlyPOTAsQTHColumnIsAListOfParks');
   identities := IdentitiesToWalk;
   for k := 0 to High(identities) do
      begin
      who := ContestWho(identities[k]);
      if IsLegacyContest(identities[k], POTA) then
         begin
         CheckEquals('Park', identities[k].QTHColumnHeading, who + ': the heading');
         CheckEquals(2, identities[k].QTHColumnItemsPerLine, who + ': two parks to a line');
         end
      else
         begin
         CheckEquals(string(ColumnsArray[logColQTH].Text), identities[k].QTHColumnHeading,
                     who + ': the column''s own heading');
         CheckEquals(0, identities[k].QTHColumnItemsPerLine, who + ': one line');
         end;
      end;
end;

(* THE LICENSE YEAR IS ITS OWN SETTING (issue 298): a contest that states a
   received year kind asks the New Contest dialog for MY LICENSE YEAR, and no
   other contest does. Before, the year lived in MY ZONE and Preferences, the
   New Contest row and the tooltip each overrode the zone's words. *)
procedure TContestDisplayTests.Test_OnlyAYearContestAsksForTheLicenseYear;
var
   identities: TContestIdentityList;
   prompts: TNewContestPrompts;
   k, i: integer;
   asks: boolean;
   who: string;
begin
   BeginTest('Test_OnlyAYearContestAsksForTheLicenseYear');
   identities := IdentitiesToWalk;
   for k := 0 to High(identities) do
      begin
      who := ContestWho(identities[k]);
      prompts := TNewContestPrompts.Create;
      try
         identities[k].DescribeNewContestPrompts(prompts);
         asks := False;
         for i := 0 to prompts.ChoiceCount - 1 do
            begin
            if prompts.Choice(i).Field = ncfMyLicenseYear then
               begin
               asks := True;
               end;
            end;
      finally
         prompts.Free;
      end;
      CheckTrue((identities[k].ReceivedYearKind <> rykNone) = asks,
                who + ': asks for MY LICENSE YEAR exactly when it exchanges a year');
      end;
end;

procedure TContestDisplayTests.Test_SummarySheet;
var
   identities: TContestIdentityList;
   k: integer;
   c: ContestType;
   obj: TContestBase;
   s: TSummarySheetLayout;
   who: string;
begin
   BeginTest('Test_SummarySheet');
   identities := IdentitiesToWalk;
   for k := 0 to High(identities) do
      begin
      c := ArmMemberOf(identities[k]);
      who := ContestWho(identities[k]);
      obj := Make(HandleOf(identities[k]), NoStation);
      try
         s := obj.SummarySheet;
         (* NO CONTEST SINCE 2026-11-19: Winter Field Day's 2027 rules took
            away the one multiplier per band and mode it was for. *)
         CheckFalse(s.MultiplierPerBandModeRow,
                    who + ': one multiplier per band/mode row');
         CheckEquals(Ord(c = ARRLFIELDDAY), Ord(s.ClaimedScoreIsQSOPoints),
                     who + ': claims the QSO points');
      finally
         obj.Free;
         end;
      end;
end;

procedure TContestDisplayTests.Test_HourTotalsRunningScore;
var
   identities: TContestIdentityList;
   k: integer;
   c: ContestType;
   obj: TContestBase;
begin
   BeginTest('Test_HourTotalsRunningScore');
   identities := IdentitiesToWalk;
   for k := 0 to High(identities) do
      begin
      c := ArmMemberOf(identities[k]);
      obj := Make(HandleOf(identities[k]), NoStation);
      try
         CheckEquals(Ord(not (c in [CUPRFCW, CUPRFSSB, RU3AXMEMORIAL, CUPURAL,
                                    UKRAINECHAMPIONSHIP, RFCHAMPIONSHIPCW,
                                    RFCHAMPIONSHIPSSB])),
                     Ord(obj.ReportsRunningScore),
                     ContestWho(identities[k]) + ': the hour report''s score column');
      finally
         obj.Free;
         end;
      end;
end;

(* ------------------------------------------------------------------------ *)
(* THE CABRILLO HEADER AND MODE COLUMN                                       *)
(* ------------------------------------------------------------------------ *)

(* EVERY QSO AN RTTY-ONLY CONTEST CREDITS IS 'RY' IN ITS CABRILLO, AND ONLY
   THOSE -- the sponsors' own words: the ARRL RTTY Roundup's rule 2.4 ("In the
   Cabrillo formatted log, contacts must be coded as RY (RTTY)",
   docs/ContestRules/ARRL/RTTY-RU-Rules.pdf), the BARTG RTTY and Sprint's
   "use Cabrillo mode code RY in your log", and the URC DX RTTY's sample QSO
   lines (docs/ContestRules/URC/rules.md). Every ModeType x ExtendedModeType:
   RY exactly where the class's UsesMode credits the QSO (RTTY, reversed RTTY
   and eNoMode, historically RTTY; the base wrote DG for eRTTY_R),
   else the base's FormatCabrilloMode column, so an FT8, PSK31 or generic
   data (eData, eData_R, eData_FM) X-QSO writes DG and CW and phone are
   unchanged (NY4I, 2026-12-16: "RTTY will NEVER be FM"; "eData is for items
   like FT8"). The shared helper, uContestBase.CabrilloModeCreditedRTTYAsRY,
   is held to the same table. *)
procedure TContestDisplayTests.Test_RTTYOnlyContestsWriteEveryCreditedQSOAsRY;
var
   handles: array[0..3] of TContestHandle;
   otherRTTY: array[0..3] of TContestHandle;
   k: integer;
   rules: TContestBase;
   who: string;
   mode: ModeType;
   ext: ExtendedModeType;
   expected: string;
begin
   BeginTest('Test_RTTYOnlyContestsWriteEveryCreditedQSOAsRY');
   handles[0] := ContestHandleOf(ARRL_RTTY_ROUNDUP);
   CheckTrue(FindContestById(BARTG_RTTY_CONTEST_ID, handles[1]), 'BARTG RTTY is registered');
   CheckTrue(FindContestById(BARTG_SPRINT_CONTEST_ID, handles[2]), 'the BARTG Sprint is registered');
   CheckTrue(FindContestById(URC_DX_RTTY_CONTEST_ID, handles[3]), 'the URC DX RTTY is registered');

   for k := 0 to High(handles) do
      begin
      rules := ContestIdentity(handles[k]);
      who := ContestWho(rules);
      for mode := Low(ModeType) to High(ModeType) do
         begin
         for ext := Low(ExtendedModeType) to High(ExtendedModeType) do
            begin
            if (mode = Digital) and rules.UsesMode(mode, ext) then
               begin
               expected := 'RY';
               end
            else
               begin
               expected := FormatCabrilloMode(mode, ext, False);
               end;
            CheckEquals(expected, rules.CabrilloModeString(mode, ext),
                        who + ': mode ' + IntToStr(Ord(mode)) +
                        ', submode ' + IntToStr(Ord(ext)));
            (* AND IT CREDITS EXACTLY RTTY -- the shared predicate's set. *)
            CheckTrue(rules.UsesMode(mode, ext) =
                      ((mode = Digital) and (ext in [eNoMode, eRTTY, eRTTY_R])),
                      who + ' credits RTTY only: mode ' + IntToStr(Ord(mode)) +
                      ', submode ' + IntToStr(Ord(ext)));
            end;
         end;
      CheckEquals('RY', rules.CabrilloModeString(Digital, eRTTY), who + ': RTTY');
      CheckEquals('RY', rules.CabrilloModeString(Digital, eRTTY_R), who + ': reversed RTTY');
      CheckEquals('RY', rules.CabrilloModeString(Digital, eNoMode),
                  who + ': no submode (historically RTTY, NY4I 2026-12-16)');
      CheckEquals('DG', rules.CabrilloModeString(Digital, eData), who + ': DATA is not RTTY');
      CheckEquals('DG', rules.CabrilloModeString(Digital, eData_R), who + ': DATA-R is not RTTY');
      CheckEquals('DG', rules.CabrilloModeString(Digital, eData_FM), who + ': DATA-FM is never RTTY');
      CheckFalse(rules.UsesMode(Digital, eData), who + ': DATA is an X-QSO');
      CheckFalse(rules.UsesMode(Digital, eData_R), who + ': DATA-R is an X-QSO');
      CheckFalse(rules.UsesMode(Digital, eData_FM), who + ': DATA-FM is an X-QSO');
      CheckEquals('DG', rules.CabrilloModeString(Digital, eFT8), who + ': FT8 is not RTTY');
      CheckEquals('DG', rules.CabrilloModeString(Digital, eFT4), who + ': FT4 is not RTTY');
      CheckEquals('DG', rules.CabrilloModeString(Digital, ePSK31), who + ': PSK31 is not RTTY');
      CheckEquals('DG', rules.CabrilloModeString(Digital, eJTTY), who + ': JTTY is not RTTY');
      CheckEquals('CW', rules.CabrilloModeString(CW, eCW), who + ': CW');
      CheckEquals('PH', rules.CabrilloModeString(Phone, eUSB), who + ': phone');
      CheckEquals('FM', rules.CabrilloModeString(FM, eFM), who + ': FM');
      end;

   (* The helper itself, over the same table. *)
   for mode := Low(ModeType) to High(ModeType) do
      begin
      for ext := Low(ExtendedModeType) to High(ExtendedModeType) do
         begin
         if (mode = Digital) and
            (ext in [eNoMode, eRTTY, eRTTY_R]) then
            begin
            expected := 'RY';
            end
         else
            begin
            expected := FormatCabrilloMode(mode, ext, False);
            end;
         CheckEquals(expected, CabrilloModeCreditedRTTYAsRY(mode, ext),
                     'the helper: mode ' + IntToStr(Ord(mode)) +
                     ', submode ' + IntToStr(Ord(ext)));
         end;
      end;

   (* THE PREDICATE ITSELF, EXACTLY -- uContestBase.DigitalSubmodeIsRTTY:
      eRTTY, eRTTY_R and eNoMode (historically RTTY, NY4I 2026-12-16). Never
      eData, eData_R or eData_FM. This set, the two above and
      RTTY_UNRECORDED_SUBMODE change together. *)
   for ext := Low(ExtendedModeType) to High(ExtendedModeType) do
      begin
      CheckTrue(DigitalSubmodeIsRTTY(ext) = (ext in [eNoMode, eRTTY, eRTTY_R]),
                'DigitalSubmodeIsRTTY: submode ' + IntToStr(Ord(ext)));
      end;
   CheckFalse(DigitalSubmodeIsRTTY(eData_FM), 'RTTY will NEVER be FM');
   CheckFalse(DigitalSubmodeIsRTTY(eData), 'DATA is for FT8 and the like, not RTTY');
   CheckFalse(DigitalSubmodeIsRTTY(eData_R), 'DATA-R is not RTTY');

   (* THE OTHER RTTY CONTESTS, whose Cabrillo is not the RY helper's: CQ WW
      RTTY, WRT, the Kansas QSO Party's digital arm and Rus WW Digi (which
      also credits PSK63) refuse the generic data modes, and a DATA-FM QSO
      keeps the shared formatter's column -- DG, never RY. *)
   otherRTTY[0] := ContestHandleOf(CQWWRTTY);
   CheckTrue(FindContestById('WRT', otherRTTY[1]), 'WRT is registered');
   CheckTrue(FindContestById('KS-QSO-PARTY', otherRTTY[2]), 'Kansas is registered');
   CheckTrue(FindContestById('RUS-WW-DIGI', otherRTTY[3]), 'Rus WW Digi is registered');
   for k := 0 to High(otherRTTY) do
      begin
      rules := ContestIdentity(otherRTTY[k]);
      who := ContestWho(rules);
      CheckTrue(rules.UsesMode(Digital, eRTTY), who + ': RTTY is credited');
      CheckFalse(rules.UsesMode(Digital, eData_FM), who + ': RTTY will NEVER be FM');
      CheckFalse(rules.UsesMode(Digital, eData), who + ': DATA is not RTTY');
      CheckFalse(rules.UsesMode(Digital, eData_R), who + ': DATA-R is not RTTY');
      CheckEquals(FormatCabrilloMode(Digital, eData_FM, False),
                  rules.CabrilloModeString(Digital, eData_FM),
                  who + ': DATA-FM keeps the shared formatter''s column');
      CheckEquals('DG', rules.CabrilloModeString(Digital, eData_FM), who + ': DATA-FM is DG');
      end;
end;

procedure TContestDisplayTests.Test_CabrilloHeaderAndMode;
var
   identities: TContestIdentityList;
   k: integer;
   c: ContestType;
   obj: TContestBase;
   station: TStationContext;
   who: string;
   isLegacy: boolean;
begin
   BeginTest('Test_CabrilloHeaderAndMode');
   station := NoStation;
   station.MyFDClass := '2O';
   identities := IdentitiesToWalk;
   for k := 0 to High(identities) do
      begin
      isLegacy := TryLegacyContestOf(identities[k], c);
      who := ContestWho(identities[k]);
      obj := Make(HandleOf(identities[k]), NoStation);
      try
         (* THE LEGACY CONTESTS, FROZEN: exactly these four (New York since
            NY4I's answer on issue 88, 2026-11-19). A contest
            registered by its id requires none unless its class states the
            rule (see RequiresLocationCode) -- New Mexico and Ontario do,
            from their sponsors' rules, pinned by their own units. *)
         if isLegacy then
            begin
            CheckEquals(Ord(c in [ARRL10, WINTERFIELDDAY, DELAWAREQSOPARTY, NYQP]),
                        Ord(obj.RequiresCabrilloLocation),
                        who + ': needs a LOCATION');
            end
         else if not ClassOverridesTheBase(identities[k], RequiresLocationCode) then
            begin
            CheckFalse(obj.RequiresCabrilloLocation,
                       who + ': states no LOCATION rule, so needs none');
            end;
         if c <> WINTERFIELDDAY then
            begin
            CheckEquals('', obj.CabrilloHeaderLinesBeforeTag('LOCATION', 'FL', station),
                        who + ': no lines before LOCATION');
            end;
         (* FM AS PHONE AND EVERY DIGITAL MODE AS RY: of the legacy contests,
            the Delaware QSO Party alone (uTestContestDelawareQP). Winter
            Field Day wrote FM as PH until Q54 (NY4I, 2026-10-16) and writes
            FM now, as every other contest does. A contest registered by its
            id is held to the base's column unless its class states its own
            (New Mexico: "Use RY to designate all digital modes", pinned by
            uTestContestNewMexicoQP). *)
         if (isLegacy and (c <> DELAWAREQSOPARTY)) or
            ((not isLegacy) and
             (not ClassOverridesTheBase(identities[k], CabrilloModeStringCode))) then
            begin
            CheckEquals('FM', obj.CabrilloModeString(FM, eFM),
                        who + ': FM is FM');
            CheckEquals('DG', obj.CabrilloModeString(Digital, eFT8), who + ' FT8');
            end;
         if c <> GENERALQSO then
            begin
            CheckEquals(obj.CabrilloName, obj.CabrilloContestName('A TITLE', 'A NAME'),
                        who + ': the CONTEST: name is the Cabrillo name');
            end;
         (* The base column, every contest: digital RY or DG, CW, phone.
            RTTY as RY holds for every legacy contest and every by-id contest
            that does not state its own column; one that does pins it in its
            own test (the Hawaii QSO Party writes DG for every digital mode,
            NY4I 2026-11-17, uTestContestHawaiiQP). *)
         if isLegacy or
            (not ClassOverridesTheBase(identities[k], CabrilloModeStringCode)) then
            begin
            CheckEquals('RY', obj.CabrilloModeString(Digital, eRTTY), who + ' RTTY');
            CheckEquals('RY', obj.CabrilloModeString(Digital, eNoMode), who + ' digital');
            end;
         CheckEquals('CW', obj.CabrilloModeString(CW, eCW), who + ' CW');
         CheckEquals('PH', obj.CabrilloModeString(Phone, eUSB), who + ' phone');
      finally
         obj.Free;
         end;
      end;

   obj := Make(WINTERFIELDDAY);
   try
      CheckEquals('ARRL-SECTION: FL'#13#10'X-EXCHANGE: 2O'#13#10,
                  obj.CabrilloHeaderLinesBeforeTag('LOCATION', 'FL', station),
                  'Winter Field Day: section and class before LOCATION');
      CheckEquals('', obj.CabrilloHeaderLinesBeforeTag('CLUB', 'FL', station),
                  'and before no other tag');
      (* Q54: FM IS WRITTEN FM, NOT PH -- FM is a valid Cabrillo mode and the
         WFD rules list it. Named here as well as in the loop above, so a
         restored override fails on a line that says why. *)
      CheckEquals('FM', obj.CabrilloModeString(FM, eFM), 'Winter Field Day writes FM as FM (Q54)');
   finally
      obj.Free;
      end;

   obj := Make(GENERALQSO);
   try
      CheckEquals('A TITLE', obj.CabrilloContestName('A TITLE', 'A NAME'), 'General QSO: the title');
      CheckEquals('A NAME', obj.CabrilloContestName('', 'A NAME'), 'else the session name');
      CheckEquals(obj.CabrilloName, obj.CabrilloContestName('', ''), 'else the Cabrillo name');
   finally
      obj.Free;
      end;
end;

(* ONE FM QSO FOR aContest on 2 m -- a band every contest here credits. *)
function FMQSO(aContest: ContestType): ContestExchange;
begin
   Result.Clear;
   Result.ceContest := ContestHandleOf(aContest);
   Result.Callsign := 'W1AW';
   Result.Band := Band2;
   Result.Mode := FM;
   Result.ExtMode := eFM;
   Result.QSOPoints := 99;
end;

(* Q54 (NY4I, 2026-10-16): THE MODE COLUMN SAYS FM, THE POINTS SAY PHONE.
   Deleting the PH override changed what the Cabrillo line writes; it must
   not change the score, which counts FM as phone (1 point, CW and digital
   2) -- that rule lives in CalculateQSOPoints, not the mode column. *)
procedure TContestDisplayTests.Test_WinterFieldDayFMIsWrittenFMAndScoredAsPhone;
var
   obj: TContestBase;
   q: ContestExchange;
begin
   BeginTest('Test_WinterFieldDayFMIsWrittenFMAndScoredAsPhone');
   obj := Make(WINTERFIELDDAY);
   try
      CheckEquals('FM', obj.CabrilloModeString(FM, eFM), 'FM is written FM');
      q := FMQSO(WINTERFIELDDAY);
      obj.ScoreQSO(q);
      CheckEquals(1, q.QSOPoints, 'an FM contact scores as phone, 1 point');
      q := FMQSO(WINTERFIELDDAY);
      q.Mode := CW;
      q.ExtMode := eCW;
      obj.ScoreQSO(q);
      CheckEquals(2, q.QSOPoints, 'and CW still scores 2');
   finally
      obj.Free;
      end;
end;

(* HAMSCORE'S ONE-QSO LINE ASKS THE QSO'S CONTEST FOR THE MODE (Q54) -- the
   same CabrilloModeString the Cabrillo file writes, so the two cannot drift.
   Delaware is the proof that it ASKS: it alone writes FM as PH, so a line
   built from the base helper would say FM where the contest says PH. *)
procedure TContestDisplayTests.Test_HamScoreLineAsksTheContestForTheMode;
var
   line: string;
begin
   BeginTest('Test_HamScoreLineAsksTheContestForTheMode');
   line := string(BuildSingleQsoCabrilloLine(FMQSO(WINTERFIELDDAY)));
   CheckTrue(Pos(' FM ', line) > 0, 'Winter Field Day FM goes to HamScore as FM: ' + line);
   CheckTrue(Pos(' PH ', line) = 0, 'and not as PH: ' + line);

   line := string(BuildSingleQsoCabrilloLine(FMQSO(DELAWAREQSOPARTY)));
   CheckTrue(Pos(' PH ', line) > 0, 'Delaware FM goes to HamScore as PH, its file''s spelling: ' + line);
   CheckTrue(Pos(' FM ', line) = 0, 'and not as FM: ' + line);
end;

(* ISSUE 95 (R6 of the Codex review; NY4I's ruling Q13: a logged QSO reads its
   record, never live state). HamScore's one-QSO line is also built when Edit
   QSO or the Tools resync re-emits a STORED QSO, possibly after MY CALL, the
   grid or the CQ exchange has changed. It then says what the record says, by
   the routines the final Cabrillo writer asks.

   THE WORDS OF THE LINE, 1-BASED: QSO:, freq, mode, date, time, OUR CALL (6),
   then the sent exchange, then his call and what he sent. *)
function CanonicalQSO(aContest: TContestHandle): ContestExchange; overload;
begin
   Result.Clear;
   Result.ceContest := aContest;
   Result.Callsign := 'W1AW';
   Result.Mode := CW;
   Result.RSTReceived := 0;
   Result.NumberReceived := 123;
   Result.NumberSent := 7;
   Result.Zone := 5;
   Result.QTHString := ' CT ';
   Result.Power := '100';
   Result.Age := 40;
   Result.Name := ' JOE ';
   Result.ceClass := '2A';
   Result.ExchString := '  raw   exch ';
end;

function CanonicalQSO(aContest: ContestType): ContestExchange; overload;
begin
   Result := CanonicalQSO(ContestHandleOf(aContest));
end;

function LineWord(const aLine: string; aWord: integer): string;
begin
   Result := ExtractWord(aWord, aLine, [' ']);
end;

(* A QSO that can be written as a line: a band for the frequency column and a
   mode the contest can spell. *)
function StoredQSO(aContest: ContestType): ContestExchange;
begin
   Result := CanonicalQSO(aContest);
   Result.Band := Band20;
   Result.ExtMode := eCW;
end;

(* A ROW THAT RECORDED THE STATION, as the log stores one logged here. *)
function LoggedFacts(const aCall, aGrid: string): TQsoMyFacts;
begin
   Result := NotCapturedMyFacts;
   Result.Source := mfsLogged;
   Result.Call := AnsiString(aCall);
   Result.Grid := AnsiString(aGrid);
end;

procedure TContestDisplayTests.Test_HamScoreStoredQsoReadsItsRecord;
var
   savedCall, savedTemplate, savedGrid: string;
   q: ContestExchange;
   facts: TQsoMyFacts;
   recordedSent: AnsiString;
   atLogTime, reEmitted, legacy, imported: string;
begin
   BeginTest('Test_HamScoreStoredQsoReadsItsRecord');
   savedCall := Settings.My.Call;
   savedTemplate := Settings.Messages.CqExchangeCw;
   savedGrid := Settings.My.Grid;
   try
      q := StoredQSO(CQWWCW);

      (* A: the station as the QSO was logged. The store captures the facts
         and BuildSentExchangeText's output at that moment. *)
      Settings.My.Call := 'N0AAA';
      Settings.My.Grid := 'EL88';
      Settings.Messages.CqExchangeCw := '5nn #';
      facts := LoggedFacts('N0AAA', 'EL88');
      recordedSent := AnsiString(BuildSentExchangeText(q));
      CheckEquals('599 7', string(recordedSent), 'A sent 599 and serial 7');

      (* THE JUST-LOGGED PATH: the record and the session are equal at that
         moment, so the line is what it was before the fix -- whether the
         exchange is handed in or built from the session. *)
      atLogTime := string(BuildSingleQsoCabrilloLine(q, facts, ''));
      CheckEquals(atLogTime, string(BuildSingleQsoCabrilloLine(q, facts, recordedSent)),
                  'just logged: the recorded sent exchange is the session''s');
      CheckEquals(atLogTime, string(BuildSingleQsoCabrilloLine(q)),
                  'just logged: and the one-argument form is the same line');
      CheckEquals('N0AAA', LineWord(atLogTime, 6), 'just logged: our call');
      CheckEquals('599', LineWord(atLogTime, 7), 'just logged: RST sent');
      CheckEquals('7', LineWord(atLogTime, 8), 'just logged: serial sent');

      (* B: the operator changes MY CALL and the grid. (The CQ exchange
         template is changed further down: it is a session setting, not a
         fact the QSO recorded, so a stored QSO follows today's -- NY4I,
         2026-10-23: the sent exchange is rebuilt from the record.) *)
      Settings.My.Call := 'K9BBB';
      Settings.My.Grid := 'FN42';

      (* A STORED QSO RE-EMITTED: Edit QSO, or the Tools -> HamScore resync. *)
      reEmitted := string(BuildSingleQsoCabrilloLine(q, facts, recordedSent));
      CheckEquals(atLogTime, reEmitted, 'the re-emitted line is the one logged');
      CheckEquals(ExportCallFor(facts), LineWord(reEmitted, 6),
                  'our call is the one the final export writes for the row');
      CheckEquals('N0AAA', LineWord(reEmitted, 6), 'A''s call, not today''s');
      CheckEquals(0, Pos('K9BBB', reEmitted), 'today''s MY CALL is nowhere in it');

      (* A ROW THAT NEVER CAPTURED ITS STATION (written before schema 3) FALLS
         BACK TO THE SESSION, exactly as the final export does (ruling A). *)
      Settings.Messages.CqExchangeCw := 'TEST #';
      legacy := string(BuildSingleQsoCabrilloLine(q, NotCapturedMyFacts, ''));
      CheckEquals(ExportCallFor(NotCapturedMyFacts), LineWord(legacy, 6),
                  'a legacy row''s call is the final export''s fallback');
      CheckEquals('K9BBB', LineWord(legacy, 6), 'which is the session''s call');
      CheckEquals('TEST', LineWord(legacy, 7), 'and the session''s CQ exchange');
      CheckEquals('7', LineWord(legacy, 8), 'filled with the QSO''s serial');

      (* AN IMPORTED ROW SENT WHAT ITS FILE SAYS, verbatim. *)
      facts := LoggedFacts('W1IMP/P', 'DM79');
      facts.Source := mfsImported;
      imported := string(BuildSingleQsoCabrilloLine(q, facts, 'IMPORTED 55'));
      CheckEquals('W1IMP/P', LineWord(imported, 6), 'an imported row''s own call');
      CheckEquals('IMPORTED', LineWord(imported, 7), 'and its file''s sent exchange');
      CheckEquals('55', LineWord(imported, 8), 'to the end');
   finally
      Settings.My.Call := savedCall;
      Settings.Messages.CqExchangeCw := savedTemplate;
      Settings.My.Grid := savedGrid;
      end;
end;

(* AN EDITED SENT SERIAL SHOWS (NY4I, 2026-10-23: "HamScore should follow the
   edited serial"). exchange_sent is captured once at log time and is
   insert-only, so it still says serial 7 after the operator corrects it to 12;
   the re-emitted line is built from the record, as the final export is. RTC's
   Cabrillo sent column carries the serial and the grid, so the two can be
   compared on both. *)
procedure TContestDisplayTests.Test_HamScoreStoredQsoFollowsAnEditedSerial;
var
   savedGrid, savedTemplate: string;
   q: ContestExchange;
   facts: TQsoMyFacts;
   staleSent: AnsiString;
   session, my: TMyStationExchange;
   justLogged, edited, exportSent: string;
begin
   BeginTest('Test_HamScoreStoredQsoFollowsAnEditedSerial');
   savedGrid := Settings.My.Grid;
   savedTemplate := Settings.Messages.CqExchangeCw;
   try
      Settings.My.Grid := 'EL88';
      Settings.Messages.CqExchangeCw := '5nn #';

      (* RTC: serial and grid. *)
      q := StoredQSO(RTC);
      facts := LoggedFacts('N0AAA', 'EL88');
      staleSent := AnsiString(BuildSentExchangeText(q));
      justLogged := string(BuildSingleQsoCabrilloLine(q, facts, staleSent));
      CheckTrue(Pos(' 7 EL88 ', justLogged) > 0, 'just logged: serial 7: ' + justLogged);
      CheckEquals(justLogged, string(BuildSingleQsoCabrilloLine(q, facts, '')),
                  'just logged: the same line without a stored text');

      q.NumberSent := 12;
      edited := string(BuildSingleQsoCabrilloLine(q, facts, staleSent));
      CheckTrue(Pos(' 12 EL88 ', edited) > 0,
                'the edited serial shows: ' + edited);
      CheckEquals(0, Pos(' 7 ', edited), 'and the old one is gone: ' + edited);

      session := Default(TMyStationExchange);
      session.MyGrid := 'EL88';
      my := MyStationExchangeOfQSO(session, facts, True, szkCQZone);
      exportSent := ContestIdentity(q.ceContest).FormatCabrilloSentExchange(
                       my, q, Default(TCabrilloQSOContext));
      CheckTrue(Pos('12', exportSent) > 0,
                'the final export sends the same serial: ' + exportSent);

      (* A template contest: the serial comes through the CQ template. *)
      q := StoredQSO(CQWWCW);
      facts := LoggedFacts('N0AAA', 'EL88');
      staleSent := AnsiString(BuildSentExchangeText(q));
      q.NumberSent := 12;
      edited := string(BuildSingleQsoCabrilloLine(q, facts, staleSent));
      CheckEquals('599', LineWord(edited, 7), 'CQ WW: RST');
      CheckEquals('12', LineWord(edited, 8), 'CQ WW: the edited serial');

      (* AN IMPORTED ROW CANNOT BE REBUILT: its file's text is what it sent. *)
      facts.Source := mfsImported;
      edited := string(BuildSingleQsoCabrilloLine(q, facts, 'IMPORTED 55'));
      CheckEquals('IMPORTED', LineWord(edited, 7), 'imported: the file''s text');
   finally
      Settings.My.Grid := savedGrid;
      Settings.Messages.CqExchangeCw := savedTemplate;
      end;
end;

(* The grid, which is the station-dependent half of an RTC exchange: the
   re-emitted line and the final export's sent column come from the same
   record, so both say A's grid. *)
procedure TContestDisplayTests.Test_HamScoreStoredQsoGridIsTheFinalExportsGrid;
var
   savedGrid: string;
   q: ContestExchange;
   facts: TQsoMyFacts;
   recordedSent: AnsiString;
   session, my: TMyStationExchange;
   reEmitted, exportSent: string;
begin
   BeginTest('Test_HamScoreStoredQsoGridIsTheFinalExportsGrid');
   savedGrid := Settings.My.Grid;
   try
      q := StoredQSO(RTC);
      Settings.My.Grid := 'EL88';
      facts := LoggedFacts('N0AAA', 'EL88');
      recordedSent := AnsiString(BuildSentExchangeText(q));
      CheckEquals('7 EL88', string(recordedSent), 'A sent its serial and grid');

      Settings.My.Grid := 'FN42';
      reEmitted := string(BuildSingleQsoCabrilloLine(q, facts, recordedSent));
      CheckTrue(Pos(' 7 EL88 ', reEmitted) > 0,
                'the re-emitted line sends A''s grid: ' + reEmitted);
      CheckEquals(0, Pos('FN42', reEmitted), 'not today''s grid: ' + reEmitted);

      (* THE FINAL EXPORT'S SENT COLUMN for the same row: today's station,
         overlaid by what the row recorded (CurrentMyStationExchange). *)
      session := Default(TMyStationExchange);
      session.MyGrid := 'FN42';
      my := MyStationExchangeOfQSO(session, facts, True, szkCQZone);
      exportSent := ContestIdentity(q.ceContest).FormatCabrilloSentExchange(
                       my, q, Default(TCabrilloQSOContext));
      CheckTrue(Pos('EL88', exportSent) > 0,
                'the final export sends A''s grid too: ' + exportSent);
      CheckEquals(0, Pos('FN42', exportSent), 'and not today''s: ' + exportSent);
   finally
      Settings.My.Grid := savedGrid;
      end;
end;

(* ------------------------------------------------------------------------ *)
(* WRTC, WAE                                                                 *)
(* ------------------------------------------------------------------------ *)

procedure TContestDisplayTests.Test_OperatingAidsAndScorePosting;
const
   BASE_LABELS: array[RemainingMultiplierType] of string =
      ('', 'state', 'country', 'zone', 'prefix');
var
   identities: TContestIdentityList;
   k: integer;
   c: ContestType;
   obj: TContestBase;
   m: RemainingMultiplierType;
   who: string;
   expectedLabel: string;
begin
   BeginTest('Test_OperatingAidsAndScorePosting');
   identities := IdentitiesToWalk;
   for k := 0 to High(identities) do
      begin
      c := ArmMemberOf(identities[k]);
      who := ContestWho(identities[k]);
      obj := Make(HandleOf(identities[k]), NoStation);
      try
         if c = WRTC then
            begin
            CheckTrue(obj.PermittedOperatingAids = [], 'WRTC allows no aid');
            for m := Low(RemainingMultiplierType) to High(RemainingMultiplierType) do
               begin
               CheckEquals('', obj.ScorePostingMultiplierType(m, False),
                           'WRTC posts no multiplier on a mode row');
               end;
            CheckEquals('HQ', obj.ScorePostingMultiplierType(rmDomestic, True), 'WRTC: HQ');
            CheckEquals('country', obj.ScorePostingMultiplierType(rmDX, True), 'WRTC: country');
            CheckEquals('', obj.ScorePostingMultiplierType(rmZone, True), 'WRTC: no zone');
            CheckEquals('', obj.ScorePostingMultiplierType(rmPrefix, True), 'WRTC: no prefix');
            end
         else if c = IN7QPNE then
            begin
            (* NOT POSTED ANYWHERE (design 7.14, 2026-10-14): Super Check
               Partial and the cluster stay, score posting goes. Nothing is
               posted, so its labels are never asked. *)
            CheckTrue(obj.PermittedOperatingAids = [oaSuperCheckPartial, oaDXCluster],
                      'IN7QPNE allows every aid but score posting');
            end
         else
            begin
            CheckTrue(obj.PermittedOperatingAids = [oaSuperCheckPartial, oaDXCluster, oaScorePosting],
                      who + ' allows every aid');
            for m := Low(RemainingMultiplierType) to High(RemainingMultiplierType) do
               begin
               (* A grid-square contest labels its domestic multiplier
                  gridsquare, by its own trait; every other label is the base's. *)
               expectedLabel := BASE_LABELS[m];
               if (m = rmDomestic) and obj.HasGridSquareMultiplier then
                  begin
                  expectedLabel := 'gridsquare';
                  end;
               CheckEquals(expectedLabel, obj.ScorePostingMultiplierType(m, False),
                           who + ' labels');
               CheckEquals(expectedLabel, obj.ScorePostingMultiplierType(m, True),
                           who + ' labels, all modes');
               end;
            end;
      finally
         obj.Free;
         end;
      end;
end;

procedure TContestDisplayTests.Test_QTCMenu;
var
   identities: TContestIdentityList;
   k: integer;
   c: ContestType;
   obj: TContestBase;
begin
   BeginTest('Test_QTCMenu');
   identities := IdentitiesToWalk;
   for k := 0 to High(identities) do
      begin
      c := ArmMemberOf(identities[k]);
      obj := Make(HandleOf(identities[k]), NoStation);
      try
         CheckEquals(Ord(c in [DARCWAEDCCW..DARCWAEDCSSB]), Ord(obj.OffersQTCs),
                     ContestWho(identities[k]) + ': the QTC menu');
      finally
         obj.Free;
         end;
      end;
end;

(* ------------------------------------------------------------------------ *)
(* THE CANONICAL EXCHANGES -- through the real dispatchers                   *)
(* ------------------------------------------------------------------------ *)

(* ONE QSO WITH EVERY FIELD A CANONICAL FORM READS, each distinct, spaces
  around the text fields so the trimming shows. *)
procedure TContestDisplayTests.Test_CanonicalReceivedExchanges;
var
   identities: TContestIdentityList;
   k: integer;
   c: ContestType;
   q: ContestExchange;
   expected: string;
begin
   BeginTest('Test_CanonicalReceivedExchanges');
   identities := IdentitiesToWalk;
   for k := 0 to High(identities) do
      begin
      c := ArmMemberOf(identities[k]);
      q := CanonicalQSO(HandleOf(identities[k]));
      (* WRT, THE WEEKLY RTTY TEST (issue 25), has the name-and-QTH exchange of
        CW Ops: it has no legacy arm of its own, so it is named by id. *)
      if ContestId(HandleOf(identities[k])) = 'WRT' then
         begin
         c := CWOPS;
         end;
      case c of
         CQWPXCW, CQWPXSSB, DARCWAEDCCW:
            begin
            expected := '599 123';
            end;
         CQWWCW, CQWWSSB, IARU:
            begin
            expected := '599 5';
            end;
         CQ160CW, ARRLDXCW, ARRLDXSSB:
            begin
            expected := '599 CT';
            end;
         ALLASIANCW, ALLASIANSSB:
            begin
            expected := '599 40';
            end;
         CWOPS, SST, NAQSOCW, NAQSOSSB, NAQSORTTY:
            begin
            expected := 'JOE CT';
            end;
         CWOPEN:
            begin
            expected := '123 JOE';
            end;
         RTC:
            begin
            expected := '123 CT';
            end;
         ARRLFIELDDAY, WINTERFIELDDAY:
            begin
            expected := '2A CT';
            end;
         (* THE RECEIVED YEAR, from the record (issue 298 stage 3): the QSO
            never carried the field, so its zone slot's 5 is the year 05. *)
         EUROPEANHFC, KVP:
            begin
            expected := '599 05';
            end;
      else
         begin
         (* The exchange as typed, collapsed -- every contest the builder
            did not name. *)
         expected := 'raw exch';
         end;
      end;
      CheckEquals(expected, BuildRxExchangeText(q), ContestWho(identities[k]) + ' received');
      end;

   (* ARRL DX's DX side: no state, so the power. *)
   q := CanonicalQSO(ARRLDXCW);
   q.QTHString := '';
   CheckEquals('599 100', BuildRxExchangeText(q), 'ARRL DX from a DX station: RST and power');
   (* An explicit RST, and phone's default. *)
   q := CanonicalQSO(CQWWSSB);
   q.Mode := Phone;
   CheckEquals('59 5', BuildRxExchangeText(q), 'CQ WW on phone: 59 by default');
   q.RSTReceived := 57;
   CheckEquals('57 5', BuildRxExchangeText(q), 'CQ WW: the RST received');
end;

procedure TContestDisplayTests.Test_CanonicalSentExchanges;
var
   identities: TContestIdentityList;
   k: integer;
   q: ContestExchange;
   savedTemplate: string;
   savedGrid: string;
   savedYear: string;
   savedYearStated: boolean;
begin
   BeginTest('Test_CanonicalSentExchanges');
   savedTemplate := Settings.Messages.CqExchangeCw;
   savedGrid := Settings.My.Grid;
   savedYearStated := Settings.My.HasContestOverride(sfLicenseYear);
   savedYear := Settings.My.ContestOverride(sfLicenseYear);
   try
      Settings.My.Grid := ' FN42 ';
      Settings.Messages.CqExchangeCw := ' 5nn  # ';
      Settings.My.SetContestOverride(sfLicenseYear, '1985');
      identities := IdentitiesToWalk;
      for k := 0 to High(identities) do
         begin
         q := CanonicalQSO(HandleOf(identities[k]));
         if IsLegacyContest(identities[k], RTC) then
            begin
            CheckEquals('7 FN42', BuildSentExchangeText(q), 'RTC: serial and grid, no RST');
            end
         else if ContestReceivedYearKind(identities[k]) <> rykNone then
            begin
            (* A CONTEST THAT SENDS A LICENCE YEAR builds from the QSO's RST and
              the year it sends -- not the template (issue 300). *)
            CheckEquals('599 ' + SentLicenseYearText(ContestReceivedYearKind(identities[k]),
                                                     '1985', 2026),
                        BuildSentExchangeText(q),
                        ContestWho(identities[k]) + ': its RST and the year it sends');
            end
         else
            begin
            CheckEquals('599 7', BuildSentExchangeText(q),
                        ContestWho(identities[k]) + ': the template, filled');
            end;
         end;

      (* No template: the exchange as typed, trimmed and NOT collapsed. *)
      Settings.Messages.CqExchangeCw := '';
      CheckEquals('raw   exch', BuildSentExchangeText(CanonicalQSO(CQWWCW)),
                  'no template: the typed exchange');
      CheckEquals('7 FN42', BuildSentExchangeText(CanonicalQSO(RTC)),
                  'RTC reads no template');
   finally
      Settings.Messages.CqExchangeCw := savedTemplate;
      Settings.My.Grid := savedGrid;
      if savedYearStated then
         begin
         Settings.My.SetContestOverride(sfLicenseYear, savedYear);
         end
      else
         begin
         Settings.My.ClearContestOverride(sfLicenseYear);
         end;
      end;
end;

(* ------------------------------------------------------------------------ *)
(* DESIGN 7.11 -- SET-UP NEVER WRITES MY STATE                               *)
(* ------------------------------------------------------------------------ *)

function Station(const aCall, aCountry, aState, aGrid: string): TStationContext;
begin
   Result := NoStation;
   Result.MyCall := aCall;
   Result.MyCountry := CallString(aCountry);
   Result.MyState := aState;
   Result.MyGrid := aGrid;
end;

procedure TContestDisplayTests.Test_SetUpNeverWritesMyState;
var
   stations: array[0..2] of TStationContext;
   contests: TContestIdentityList;
   k, i: integer;
   obj: TContestBase;
   session: TSessionDefaults;
   saved: string;
   who: string;

   (* What one contest's set-up does to MY STATE, and what it sends. aObj is
      a contest object of the test's own, and is freed here. *)
   procedure SetUpWith(aObj: TContestBase; const aStation: TStationContext;
                       out aSent: string; out aStated: boolean);
   begin
      Settings.My.State := aStation.MyState;
      ClearContestSentState;
      obj := aObj;
      session := TSessionDefaults.Create;
      try
         obj.DescribeSession(aStation, session);
         ApplyContestSentState(session);
         aStated := session.IsStated(svSentState);
      finally
         session.Free;
         obj.Free;
         end;
      aSent := SentMyState;
   end;

   procedure SetUpFor(aContest: ContestType; const aStation: TStationContext;
                      out aSent: string; out aStated: boolean);
   begin
      SetUpWith(Make(aContest), aStation, aSent, aStated);
   end;

var
   sent: string;
   stated: boolean;
begin
   BeginTest('Test_SetUpNeverWritesMyState');
   stations[0] := Station('K0AAA', 'K', 'KS', 'EM17');
   stations[1] := Station('VE3AAA', 'VE', 'ON', 'FN03');
   stations[2] := Station('DL1AAA', 'DL', '', 'JO62');
   saved := Settings.My.State;
   try
      (* AN INVARIANT, SO IT WALKS THE REGISTRY (Q108 S1): no contest's set-up
         writes MY STATE, and one that states no SentState sends MY STATE. *)
      contests := ContestsToWalk;
      for k := 0 to High(contests) do
         begin
         for i := Low(stations) to High(stations) do
            begin
            who := ContestWho(contests[k]) + ' for ' + stations[i].MyCall;
            SetUpWith(NewContestLike(contests[k], NoStation), stations[i], sent, stated);
            CheckEquals(stations[i].MyState, Settings.My.State, who + ': MY STATE is untouched');
            if not stated then
               begin
               CheckEquals(stations[i].MyState, sent, who + ': sends MY STATE');
               end;
            end;
         end;
      (* AND "NO CONTEST", WHICH HAS NO CLASS: the base states nothing. *)
      for i := Low(stations) to High(stations) do
         begin
         SetUpFor(DUMMYCONTEST, stations[i], sent, stated);
         CheckEquals(stations[i].MyState, Settings.My.State, 'no contest: MY STATE is untouched');
         CheckTrue((not stated) and (sent = stations[i].MyState), 'no contest: sends MY STATE');
         end;

      (* THE SEVEN THAT STATE ONE, side by side. *)
      SetUpFor(CANADA_DAY, stations[0], sent, stated);
      CheckTrue(stated and (sent = ''), 'Canada Day: a K station sends no state');
      CheckEquals('KS', Settings.My.State, 'and keeps its MY STATE');
      SetUpFor(CANADA_DAY, stations[1], sent, stated);
      CheckTrue((not stated) and (sent = 'ON'), 'Canada Day: a VE station sends its province');
      SetUpFor(CANADA_WINTER, stations[0], sent, stated);
      CheckTrue(stated and (sent = ''), 'Canada Winter: a K station sends no state');
      SetUpFor(RUSSIANDX, stations[0], sent, stated);
      CheckTrue(stated and (sent = ''), 'Russian DX: a K station sends no oblast');
      SetUpFor(RU3AXMEMORIAL, stations[1], sent, stated);
      CheckTrue(stated and (sent = ''), 'RU3AX Memorial: a VE station sends no oblast');
      SetUpFor(CUPRFCW, stations[0], sent, stated);
      CheckTrue(stated and (sent = 'EM17'), 'Cup RF CW: the grid is sent');
      CheckEquals('KS', Settings.My.State, 'and MY STATE stays KS');
      SetUpFor(CUPRFSSB, stations[1], sent, stated);
      CheckTrue(stated and (sent = 'FN03'), 'Cup RF SSB: the grid is sent');
      SetUpFor(CUPRFDIG, stations[2], sent, stated);
      CheckTrue(stated and (sent = 'JO62'), 'Cup RF digital: the grid is sent');

      (* THE NEXT SET-UP STARTS FROM MY STATE. *)
      ClearContestSentState;
      CheckEquals(Settings.My.State, SentMyState, 'cleared: MY STATE is sent');
   finally
      ClearContestSentState;
      Settings.My.State := saved;
      end;
end;

(* ------------------------------------------------------------------------ *)
(* NY4I: EVERY CLASS STATES ITS IDENTITY                                     *)
(* ------------------------------------------------------------------------ *)

type
   (* THE PROTECTED GETTERS, REACHED THE WAY A DESCENDANT REACHES THEM -- the
      only way to ask WHICH CLASS SUPPLIES a getter without a flag in every
      class to keep in step. The comparison itself is
      uTestRegisteredContests.ClassStatesItself (Q108 S1). *)
   TIdentityCracker = class(TContestBase);
   TIdentityGetter = function: string of object;

function DisplayNameCode(aObj: TContestBase): CodePointer;
var
   getter: TIdentityGetter;
begin
   getter := TIdentityCracker(aObj).GetDisplayName;
   Result := TMethod(getter).Code;
end;

function CabrilloNameCode(aObj: TContestBase): CodePointer;
var
   getter: TIdentityGetter;
begin
   getter := TIdentityCracker(aObj).GetCabrilloName;
   Result := TMethod(getter).Code;
end;

function ADIFContestIdCode(aObj: TContestBase): CodePointer;
var
   getter: TIdentityGetter;
begin
   getter := TIdentityCracker(aObj).GetADIFContestId;
   Result := TMethod(getter).Code;
end;

(* THE CONTESTS WHOSE DISPLAY NAME IS STILL THEIR ENUM SPELLING -- their row
  had no FriendlyName, so there was no human name to state. A RATCHET: a
  contest given a human name leaves this list, and a new contest may not join
  it.

  DESIGN Q53 (NY4I, 2026-10-16; docs/Q53_CONTEST_NAMES.csv) named 24 of them
  on 2026-10-17 and they left. What stays: the 17 for which no name was found
  -- NY4I: they keep their internal name, which each class states --, MINITEST
  (to be retired, Q10) and SOUTHAMERICANWW (Q102), and the six not in Q53's
  CSV (ARCI, GRIDLOC, JALONGPREFECT, QCWAGOLDEN, WWL, XMAS). *)
const
   ENUM_SPELLED_DISPLAY_NAMES: array[0..24] of ContestType = (
      APSPRINT, ARCI, GRIDLOC, JALONGPREFECT, MINITEST, OZCR_O, OZCR_Z,
      OZHCRVHF, QCWAGOLDEN, R9W_UW9WK_MEMORIAL, RADIOMEMORY, RADIOVHFFD,
      RADIOYOC, REGION1FIELDDAY, REGION1FIELDDAY_RCC_CW,
      REGION1FIELDDAY_RCC_SSB, RFCHAMPIONSHIPCW, RFCHAMPIONSHIPSSB,
      SOUTHAMERICANWW, UCG, UKEI, UKRAINECHAMPIONSHIP, WWL, XMAS,
      YOUTHCHAMPIONSHIPRF);

(* Asked of the walked object (issue #96): a contest registered by its id is
  no legacy member, so it is never on the list. *)
function IsEnumSpelledDisplayName(aContest: TContestBase): boolean;
var
   i: integer;
begin
   Result := False;
   for i := Low(ENUM_SPELLED_DISPLAY_NAMES) to High(ENUM_SPELLED_DISPLAY_NAMES) do
      begin
      if IsLegacyContest(aContest, ENUM_SPELLED_DISPLAY_NAMES[i]) then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

procedure TContestDisplayTests.Test_EveryClassStatesItsIdentity;
const
   KIND_NAMES: array[0..2] of string = ('DisplayName', 'CabrilloName', 'ADIFContestId');
var
   contests: TContestIdentityList;
   codeOf: array[0..2] of TContestMethodCode;
   k, kind: integer;
   obj, parent: TContestBase;
   who: string;
begin
   BeginTest('Test_EveryClassStatesItsIdentity');
   codeOf[0] := DisplayNameCode;
   codeOf[1] := CabrilloNameCode;
   codeOf[2] := ADIFContestIdCode;

   (* EVERY REGISTERED CONTEST, by the registry (Q108 S1), so a contest
      registered by its id is asked too. *)
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      obj := contests[k];
      who := ContestWho(obj);
      (* STATED IN THE CLASS ITSELF: the getter is not the one its parent
         supplies -- a family base stating a name for its members would give
         two contests one name. *)
      for kind := Low(codeOf) to High(codeOf) do
         begin
         CheckTrue(ClassStatesItself(obj, codeOf[kind]), who + ' states its ' + KIND_NAMES[kind]);
         end;

      CheckTrue(obj.DisplayName <> '', who + ': a display name');
      (* THE HUMAN NAME: the friendly name where the contest has one. *)
      (* THE CONTEST'S OWN ID, never ContestTypeSA of its legacy member: a
        contest registered by its id has none, and was compared with
        "DUMMY CONTEST" until issue #96. For a legacy contest the id IS the
        enum spelling. *)
      if obj.FriendlyName <> ContestId(HandleOf(obj)) then
         begin
         CheckEquals(obj.FriendlyName, obj.DisplayName, who + ': display name is the friendly name');
         end;
      CheckEquals(Ord(IsEnumSpelledDisplayName(obj)),
                  Ord(obj.DisplayName = ContestId(HandleOf(obj))),
                  who + ': display name is the enum spelling only where listed');
      end;

   (* THE CHECK CAN FAIL -- a negative control. The ARRL DX family base states
      no display name, so it answers with TContestBase's getter, and the
      comparison above must see them as the same. *)
   obj := TContestClass(ContestClassFor(ARRLDXCW).ClassParent).Create(ContestHandleOf(ARRLDXCW));
   parent := TContestBase.Create(ContestHandleOf(ARRLDXCW));
   try
      CheckFalse(ClassStatesItself(obj, DisplayNameCode),
                 'a class that states no display name is seen not to');
      CheckFalse(ClassOverridesTheBase(obj, DisplayNameCode),
                 'and is seen to run the base''s getter');
      CheckTrue(DisplayNameCode(obj) = DisplayNameCode(parent),
                'the same code as a plain TContestBase');
   finally
      parent.Free;
      obj.Free;
      end;
end;

procedure TContestDisplayTests.RunAllTests;
begin
   Test_NewContestPromptsAreTheDialogsArms;
   Test_ARowIsLabelledForWhatItHolds;
   Test_AddStartUpFieldStoresItsPatternAndType;
   Test_TheAllJAAsksItsTwoStartUpFields;
   Test_NoContestAsksTwoFieldsForOneSlot;
   Test_TotalsDisplay;
   Test_OnlyMultiSessionContestsNameTheirLogBySession;
   Test_ZoneColumnHeading;
   Test_OnlyPOTAsQTHColumnIsAListOfParks;
   Test_OnlyAYearContestAsksForTheLicenseYear;
   Test_SummarySheet;
   Test_CabrilloHeaderAndMode;
   Test_RTTYOnlyContestsWriteEveryCreditedQSOAsRY;
   Test_WinterFieldDayFMIsWrittenFMAndScoredAsPhone;
   Test_HamScoreLineAsksTheContestForTheMode;
   Test_HamScoreStoredQsoReadsItsRecord;
   Test_HamScoreStoredQsoGridIsTheFinalExportsGrid;
   Test_HamScoreStoredQsoFollowsAnEditedSerial;
   Test_HourTotalsRunningScore;
   Test_OperatingAidsAndScorePosting;
   Test_QTCMenu;
   Test_CanonicalReceivedExchanges;
   Test_CanonicalSentExchanges;
   Test_SetUpNeverWritesMyState;
   Test_EveryClassStatesItsIdentity;
end;

end.
