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

(* WHAT THE UI ITSELF ASKS A CONTEST -- milestone M9b, 2026-10-02
  (docs/CONTEST_OWNERSHIP_DESIGN.md section 8.2n).

  NO AUTOMATED ORACLE SEES A WINDOW. The matrix and the corpus read files; the
  New Contest drop-down, the call-entry displays, the log's columns and the
  summary window's power row are seen only on the bench. So what each of them
  is BUILT FROM is pinned here, without a form:

    * THE DROP-DOWN'S LIST (uContestChoices): every contest once, active
      before inactive, by display name, inactive ones marked, no two lines
      alike.
    * IsActive: exactly the contests NY4I named inactive -- a ratchet.
    * THE CALL-ENTRY AND LOG TRAITS, each contest by contest with every other
      contest's base answer as a ratchet: General QSO's three, the FOC
      Marathon's power column, WAG's frequency windows to the kHz.
    * A CATEGORY-POWER CHANGE (uCategoryPowerChange): when it sets, when it
      rescores, and that re-saving the same value does neither.
    * THE MINIMUM OFF TIME (Q60): 60 for the CQ WW family, 30 for every other
      contest, and PostUnit's gap rule at its edge. No oracle sees it -- the
      summary sheet is not in the matrix or the corpus. *)
unit uTestContestUI;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TContestUITests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_ChoicesListEveryContestOnce;
      procedure Test_IARUSendsASocietyOnlyWhenStatedForTheContest;
      procedure Test_ARRLDXSendsItsPowerOutsideWAndVE;
      procedure Test_ThoseWithNoQTHToSendIgnoreTheEverydayState;
      procedure Test_ARRLDXAsksTheRowItsCallCallsFor;
      procedure Test_OnlyTheALLJALimitsThePowerToItsLetters;
      procedure Test_ChoicesActiveFirstThenByDisplayName;
      procedure Test_ChoicesShowDisplayNamesAndMarkInactive;
      procedure Test_ChoiceCaptionsAreUnique;
      procedure Test_OnlyNamedContestsAreInactive;
      procedure Test_GeneralQSOIsALog;
      procedure Test_FOCMarathonPowerColumn;
      procedure Test_WAGFrequencyWarning;
      procedure Test_CategoryPowerChange;
      procedure Test_Q61_CategoriesAreOneValueEach;
      procedure Test_EveryCategoryMayBeBlank;
      procedure Test_CategoryModeSpellsItsOwnName;
      procedure Test_OnlyCQWWHasASixtyMinuteBreak;
      procedure Test_AGapCountsUpToTheBreak;
      procedure Test_OnlyARRLContestsOfferTheARRLLogPortal;
      procedure Test_OnlyNamedContestsAddCabrilloOverlays;
      procedure Test_OnlyNamedContestsStateCabrilloStationCategories;
      procedure Test_OverlayListComposition;
      procedure Test_TheOverlayIsAContestSetting;
      procedure Test_CategoryAssistedChoosesTheOpeningWindow;
   end;

implementation

uses
   SysUtils,
   VC,
   uContestBase,
   uContestRegistry,
   uContestChoices,
   uCategoryPowerChange,
   (* CategoryOpeningWindow -- issue 201 *)
   uCategoryWindow,
   (* CabrilloTagText -- what a closed summary window answers, Q61 *)
   uCbrSum,
   uSettingsModel,
   uAppStrings,
   uTR4WStrings,
   PostUnit,
   uTestContestObjects,
   (* ContestsToWalk -- the invariants walk the registry (Q108 S1). *)
   uTestRegisteredContests;

const
   (* NY4I, 2026-10-01/02, Arktika Spring 2026-11-26 and TOEC 2026-12-16
      ("it may be retired"): inactive, kept for old logs. Add one only on
      his word, and in the same commit as its class's GetIsActive. *)
   INACTIVE_CONTESTS: array[0..3] of ContestType = (SASPRINT, LQP, ARKTIKA_SPRING, TOEC);

(* Asked of the walked object (issue #96): a contest registered by its id is
  no legacy member, so it is never on the list -- it must be active. *)
function IsListedInactive(aContest: TContestBase): boolean;
var
   i: integer;
begin
   Result := False;
   for i := Low(INACTIVE_CONTESTS) to High(INACTIVE_CONTESTS) do
      begin
      if IsLegacyContest(aContest, INACTIVE_CONTESTS[i]) then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

(* ------------------------------------------------------------------------ *)
(* THE NEW CONTEST DROP-DOWN                                                 *)
(* ------------------------------------------------------------------------ *)

(* THE SPONSOR'S RULE 4 (docs/ContestRules/ARRL/IARU-HF-Rules.pdf): all
  stations send a report and ITU zone; a headquarters station sends its
  society instead. The station's everyday MY STATE was sent in the zone's
  place (2026-11-26). Empty session state is what makes every writer use the
  zone. *)
procedure TContestUITests.Test_IARUSendsASocietyOnlyWhenStatedForTheContest;

   function SessionFor(aStated: boolean; out aSentState: string): boolean;
   var
      station: TStationContext;
      session: TSessionDefaults;
   begin
      station := Default(TStationContext);
      station.MyState := 'FL';
      station.MyStateStatedForContest := aStated;
      session := TSessionDefaults.Create;
      try
         ContestIdentity(IARU).DescribeSession(station, session);
         Result := session.IsStated(svSentState);
         aSentState := session.SentState;
      finally
         session.Free;
      end;
   end;

var
   sent: string;
begin
   BeginTest('Test_IARUSendsASocietyOnlyWhenStatedForTheContest');
   CheckTrue(SessionFor(False, sent), 'the station''s own state: the session states what is sent');
   CheckEquals('', sent, 'and sends nothing there, so the zone is sent');
   CheckFalse(SessionFor(True, sent),
              'a value stated for this contest is left to be sent');
end;

(* NY4I, 2026-11-27: an ARRL DX station outside the USA and Canada sends its
  POWER, from MY POWER. The session sends it where a sent state goes, so the
  function keys and the QSO's record carry it; the everyday state never does. *)
procedure TContestUITests.Test_ARRLDXSendsItsPowerOutsideWAndVE;

   function SentBy(const aCountry, aState, aPower: string; aStated: boolean): string;
   var
      station: TStationContext;
      session: TSessionDefaults;
   begin
      station := Default(TStationContext);
      station.MyCountry := UTF8Encode(aCountry);
      station.MyState := aState;
      station.MyPowerClass := aPower;
      station.MyStateStatedForContest := aStated;
      session := TSessionDefaults.Create;
      try
         ContestIdentity(ARRLDXSSB).DescribeSession(station, session);
         if session.IsStated(svSentState) then
            begin
            Result := session.SentState;
            end
         else
            begin
            Result := '(unchanged)';
            end;
      finally
         session.Free;
      end;
   end;

begin
   BeginTest('Test_ARRLDXSendsItsPowerOutsideWAndVE');
   CheckEquals('KW', SentBy('DL', '', 'KW', False), 'the power, in letters');
   CheckEquals('100', SentBy('DL', 'BY', '100', False), 'the power, not the everyday state');
   CheckEquals('', SentBy('DL', 'BY', '', False),
               'no power: the everyday state is not sent as one');
   CheckEquals('(unchanged)', SentBy('DL', '100', '', True),
               'an older log: the state entered for the contest is its power');
   CheckEquals('(unchanged)', SentBy('K', 'FL', '100', False),
               'a W station sends its state, whatever MY POWER holds');
end;

(* DARC XMAS sends a DOK and RSGB 160 a district where a station has one,
  and New Contest asks for it. The everyday state was sent as either
  (2026-11-28). *)
procedure TContestUITests.Test_ThoseWithNoQTHToSendIgnoreTheEverydayState;
const
   ONLY_STATED: array[0..30] of ContestType = (
      DARCXMAS, RSGB18, ARI_DX, CIS, HADX, HELVETIA, KINGOFSPAINCW, KINGOFSPAINSSB,
      RDA, SPDX, UNDX, YUDX, OKDX, OKOMSSB, PACC, REFCW, REFSSB, UKRAINIAN, WAG, YODX,
      (* issue 577 *)
      DARC10M, UBACW, UBASSB, GAGARINCUP, CQIR, IRTS, UKEI, BSCI, EUDX, IOTA, WWPMC);

   function SentBy(aContest: ContestType; aStated: boolean; const aCountry: AnsiString = ''): string;
   var
      station: TStationContext;
      session: TSessionDefaults;
   begin
      station := Default(TStationContext);
      station.MyState := 'FL';
      station.MyCountry := aCountry;
      station.MyContinent := NorthAmerica;
      station.MyStateStatedForContest := aStated;
      session := TSessionDefaults.Create;
      try
         ContestIdentity(aContest).DescribeSession(station, session);
         if session.IsStated(svSentState) then
            begin
            Result := 'sends "' + session.SentState + '"';
            end
         else
            begin
            Result := 'sends the stated value';
            end;
      finally
         session.Free;
      end;
   end;

var
   i: integer;
   who: string;
begin
   BeginTest('Test_ThoseWithNoQTHToSendIgnoreTheEverydayState');
   (* And D7's "domestic QTH or QSO number" contests (NY4I, 2026-11-28). *)
   for i := Low(ONLY_STATED) to High(ONLY_STATED) do
      begin
      who := ContestWho(ContestIdentity(ONLY_STATED[i]));
      CheckEquals('sends ""', SentBy(ONLY_STATED[i], False),
                  who + ': the everyday state is not sent');
      CheckEquals('sends the stated value', SentBy(ONLY_STATED[i], True),
                  who + ': a value entered for the contest is');
      end;
   (* THEIR W AND VE ENTRANTS SEND THEIR EVERYDAY STATE, and must keep it. *)
   CheckEquals('sends the stated value', SentBy(ARRL10, False), 'ARRL 10 keeps the station state');
   CheckEquals('sends the stated value', SentBy(ARRL_RTTY_ROUNDUP, False, 'K'),
               'the RTTY Roundup too');
   (* "W/VE stations ... with the exception of Alaska and Hawaii": a DX station
      sends a serial (issue 577). *)
   CheckEquals('sends ""', SentBy(ARRL_RTTY_ROUNDUP, False, 'KH6'), 'the Roundup from Hawaii: a serial');
   CheckEquals('sends ""', SentBy(ARRL_RTTY_ROUNDUP, False, 'DL'), 'the Roundup from Germany: a serial');
   (* LABRE: outside Brazil the continent, inside it the state. *)
   CheckEquals('sends "NA"', SentBy(LABRE, False, 'K'), 'LABRE from the US: the continent');
   CheckEquals('sends the stated value', SentBy(LABRE, True, 'K'), 'LABRE: a value entered for it stands');
   CheckEquals('sends the stated value', SentBy(LABRE, False, 'PY'), 'LABRE from Brazil: the state');
end;

procedure TContestUITests.Test_ARRLDXAsksTheRowItsCallCallsFor;

   function Rows(const aCountry: string): string;
   var
      prompts: TNewContestPrompts;
      i: integer;
   begin
      Result := '';
      prompts := TNewContestPrompts.Create;
      try
         prompts.MyCountry := aCountry;
         ContestIdentity(ARRLDXCW).DescribeNewContestPrompts(prompts);
         for i := 0 to prompts.ChoiceCount - 1 do
            begin
            if prompts.Choice(i).Field = ncfMyState then
               begin
               Result := Result + 'state;';
               end;
            if prompts.Choice(i).Field = ncfMyPower then
               begin
               Result := Result + 'power;';
               end;
            end;
      finally
         prompts.Free;
      end;
   end;

begin
   BeginTest('Test_ARRLDXAsksTheRowItsCallCallsFor');
   CheckEquals('state;', Rows('K'), 'a US call');
   CheckEquals('state;', Rows('VE'), 'a Canadian call');
   CheckEquals('power;', Rows('DL'), 'a German call');
   CheckEquals('power;', Rows('KH6'), 'Hawaii is DX in this contest');
   CheckEquals('power;', Rows('KL'), 'and so is Alaska');
   CheckEquals('state;power;', Rows(''), 'no call yet: both');
end;

procedure TContestUITests.Test_OnlyTheALLJALimitsThePowerToItsLetters;
begin
   BeginTest('Test_OnlyTheALLJALimitsThePowerToItsLetters');
   CheckEquals('', ContestIdentity(ALLJA).StationFactProblem(sfPowerClass, 'm'), 'a class letter');
   CheckEquals('', ContestIdentity(ALLJA).StationFactProblem(sfPowerClass, ''), 'none stated');
   CheckTrue(ContestIdentity(ALLJA).StationFactProblem(sfPowerClass, '100') <> '',
             'a power in watts is no ALL JA class');
   CheckEquals('', ContestIdentity(ARRLDXCW).StationFactProblem(sfPowerClass, 'KW'),
               'ARRL DX takes it');
end;

procedure TContestUITests.Test_ChoicesListEveryContestOnce;
var
   choices: TContestChoices;
   contests: TContestIdentityList;
   c: TContestHandle;
   k, i, seen: integer;
begin
   BeginTest('Test_ChoicesListEveryContestOnce');
   choices := TContestChoices.Create;
   try
      (* EVERY REGISTERED CONTEST IS OFFERED, ONCE -- walked over the registry
         (Q108 S1), so a contest registered by its id must appear too.
         DUMMYCONTEST, which has no class, is never offered. *)
      contests := ContestsToWalk;
      CheckEquals(Length(contests), choices.Count, 'one line per registered contest');
      CheckEquals(-1, choices.IndexOf(NoContest), 'DUMMYCONTEST is not offered');

      for k := 0 to High(contests) do
         begin
         c := HandleOf(contests[k]);
         seen := 0;
         for i := 0 to choices.Count - 1 do
            begin
            if choices.Contest[i] = c then
               begin
               inc(seen);
               end;
            end;
         CheckEquals(1, seen, ContestWho(contests[k]) + ' is offered exactly once');
         CheckTrue(choices.IndexOf(c) >= 0, ContestWho(contests[k]) + ': IndexOf finds it');
         if choices.IndexOf(c) >= 0 then
            begin
            CheckTrue(choices.Contest[choices.IndexOf(c)] = c,
                      ContestWho(contests[k]) + ': IndexOf answers its own line');
            end;
         end;
   finally
      choices.Free;
   end;
end;

procedure TContestUITests.Test_ChoicesActiveFirstThenByDisplayName;
var
   choices: TContestChoices;
   i, firstInactive: integer;
   prev, cur: TContestBase;
   who: string;
begin
   BeginTest('Test_ChoicesActiveFirstThenByDisplayName');
   choices := TContestChoices.Create;
   try
      firstInactive := choices.Count;
      for i := 0 to choices.Count - 1 do
         begin
         if not ContestIdentity(choices.Contest[i]).IsActive then
            begin
            firstInactive := i;
            Break;
            end;
         end;

      (* EVERY INACTIVE CONTEST IS AFTER EVERY ACTIVE ONE -- and they are the
         last lines, as many as there are inactive contests. *)
      CheckEquals(Length(INACTIVE_CONTESTS), choices.Count - firstInactive,
                  'the inactive contests are the last lines');
      for i := firstInactive to choices.Count - 1 do
         begin
         CheckFalse(ContestIdentity(choices.Contest[i]).IsActive,
                    'line ' + IntToStr(i) + ' is past the first inactive one, and inactive');
         end;

      (* WITHIN EACH GROUP, BY DISPLAY NAME, case-insensitively; a tie by the
         enum's order. *)
      for i := 1 to choices.Count - 1 do
         begin
         prev := ContestIdentity(choices.Contest[i - 1]);
         cur  := ContestIdentity(choices.Contest[i]);
         if prev.IsActive <> cur.IsActive then
            begin
            Continue;
            end;
         who := prev.DisplayName + ' / ' + cur.DisplayName;
         CheckTrue(UnicodeCompareText(prev.DisplayName, cur.DisplayName) <= 0,
                   who + ': in display-name order');
         if UnicodeCompareText(prev.DisplayName, cur.DisplayName) = 0 then
            begin
            CheckTrue(choices.Contest[i - 1].ToByte < choices.Contest[i].ToByte,
                      who + ': a tie in enum order');
            end;
         end;
   finally
      choices.Free;
   end;
end;

procedure TContestUITests.Test_ChoicesShowDisplayNamesAndMarkInactive;
var
   choices: TContestChoices;
   i, j, shared: integer;
   identity: TContestBase;
   who, name: string;
begin
   BeginTest('Test_ChoicesShowDisplayNamesAndMarkInactive');
   choices := TContestChoices.Create;
   try
      shared := 0;
      for i := 0 to choices.Count - 1 do
         begin
         identity := ContestIdentity(choices.Contest[i]);
         who := ContestId(choices.Contest[i]);

         (* THE DISPLAY NAME, and the token in brackets only where another
            line carries the same name. *)
         name := identity.DisplayName;
         for j := 0 to choices.Count - 1 do
            begin
            if (j <> i) and
               UnicodeSameText(ContestIdentity(choices.Contest[j]).DisplayName, name) then
               begin
               name := name + ' [' + who + ']';
               inc(shared);
               Break;
               end;
            end;

         if identity.IsActive then
            begin
            CheckEquals(name, choices.Caption[i],
                        who + ': the line is the display name');
            end
         else
            begin
            CheckEquals(Format(SContestInactive, [name]),
                        choices.Caption[i], who + ': the line is marked inactive');
            end;
         CheckEquals(choices.Caption[i], ContestChoiceCaption(choices.Contest[i]),
                     who + ': one caption rule');
         end;

      (* THE ENGLISH MARK, as an operator without a catalogue reads it. *)
      (* Its display name since design Q53 (2026-10-17); 'SA-SPRINT' before. *)
      CheckEquals('SA Sprint Contest (inactive)', ContestChoiceCaption(ContestHandleOf(SASPRINT)),
                  'SA Sprint is marked');

      (* NO TWO LINES SHARE A DISPLAY NAME TODAY -- a RATCHET. The one pair
         there was, IARU-HF and WRTC, ended when WRTC took a name of its own
         (NY4I, 2026-10-16, design Q58). A new pair fails here and is a
         display name to ask NY4I for. The bracket rule itself stays in
         uContestChoices for such a pair, and the loop above states it
         independently of that unit -- but with no pair it is exercised by
         nothing, because the rule is inline in ContestChoiceCaption and
         answers only for a real ContestType. *)
      CheckEquals(0, shared, 'no two lines share a display name');
      CheckEquals('IARU HF World Championship', ContestChoiceCaption(ContestHandleOf(IARU)),
                  'IARU-HF is shown bare');
      CheckEquals('World Radiosport Team Championship', ContestChoiceCaption(ContestHandleOf(WRTC)),
                  'WRTC is shown bare, by its own name');
   finally
      choices.Free;
   end;
end;

(* TWO LINES ALIKE WOULD BE ONE CONTEST AN OPERATOR CANNOT PICK -- the radio
  list's rule (a duplicate display name makes a model invisible) applied
  here. *)
procedure TContestUITests.Test_ChoiceCaptionsAreUnique;
var
   choices: TContestChoices;
   i, j: integer;
begin
   BeginTest('Test_ChoiceCaptionsAreUnique');
   choices := TContestChoices.Create;
   try
      for i := 0 to choices.Count - 1 do
         begin
         for j := i + 1 to choices.Count - 1 do
            begin
            CheckFalse(UnicodeSameText(choices.Caption[i], choices.Caption[j]),
                       ContestId(choices.Contest[i]) + ' and ' +
                       ContestId(choices.Contest[j]) +
                       ' share the line "' + choices.Caption[i] + '"');
            end;
         end;
   finally
      choices.Free;
   end;
end;

procedure TContestUITests.Test_OnlyNamedContestsAreInactive;
var
   contests: TContestIdentityList;
   k: integer;
   obj: TContestBase;
begin
   BeginTest('Test_OnlyNamedContestsAreInactive');
   (* EVERY REGISTERED CONTEST, BY THE REGISTRY -- an invariant, so a
      contest registered by its id is held to it too (Q108 S1). *)
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      obj := NewContestLike(contests[k], NoStation);
      try
         CheckEquals(Ord(not IsListedInactive(obj)), Ord(obj.IsActive),
                     ContestWho(obj) + ': IsActive');
      finally
         obj.Free;
      end;
      end;
end;

(* ------------------------------------------------------------------------ *)
(* CALL ENTRY AND THE LOG                                                    *)
(* ------------------------------------------------------------------------ *)

procedure TContestUITests.Test_GeneralQSOIsALog;
var
   contests: TContestIdentityList;
   k: integer;
   obj: TContestBase;
   who: string;
   isLog: boolean;
begin
   BeginTest('Test_GeneralQSOIsALog');
   (* EVERY REGISTERED CONTEST, BY THE REGISTRY -- an invariant, so a
      contest registered by its id is held to it too (Q108 S1). *)
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      obj := NewContestLike(contests[k], NoStation);
      try
         who := ContestWho(obj);
         isLog := IsLegacyContest(obj, GENERALQSO);
         CheckEquals(Ord(not isLog), Ord(obj.ShowsContestStatus),
                     who + ': call entry shows contest status');
         if isLog then
            begin
            CheckEquals(0, obj.MaximumContestDates, who + ': never warns of dates');
            end
         else
            begin
            CheckEquals(10, obj.MaximumContestDates, who + ': warns after ten dates');
            end;
         CheckEquals(Ord(isLog), Ord(obj.BandStepIncludesWARC),
                     who + ': band stepping reaches WARC');
      finally
         obj.Free;
      end;
      end;
end;

procedure TContestUITests.Test_FOCMarathonPowerColumn;
var
   contests: TContestIdentityList;
   k: integer;
   obj: TContestBase;
begin
   BeginTest('Test_FOCMarathonPowerColumn');
   (* EVERY REGISTERED CONTEST, BY THE REGISTRY -- an invariant, so a
      contest registered by its id is held to it too (Q108 S1). *)
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      obj := NewContestLike(contests[k], NoStation);
      try
         CheckEquals(Ord(IsLegacyContest(obj, FOCMARATHON)), Ord(obj.PowerFieldIsFOCNumber),
                     ContestWho(obj) + ': the power field is an FOC number');
      finally
         obj.Free;
      end;
      end;
end;

procedure TContestUITests.Test_WAGFrequencyWarning;
const
   (* THE 2026 RULES' CONTEST-FREE SEGMENTS, BY MODE
      (docs/ContestRules/DARC/WAG-Rules.txt section 2), BOTH ENDS INCLUDED --
      the assumption NY4I accepted. Every segment is pinned just below, at
      its first and last kHz and just above, in BOTH columns; then the gaps
      between the two columns (CW 3600 and 14200 warn, SSB there does not;
      no CW segment on 15 or 10 m), 0 kHz (no radio), and the modes that are
      not CW, which take the SSB column. Each row: mode, kHz, does WAG
      warn. *)
   EDGES: array[0..62] of record
      mode: ModeType;
      kHz: integer;
      warns: boolean;
   end = (
      (* CW, 80 m: 3560-3800 *)
      (mode: VC.CW; kHz: 3559;  warns: False),
      (mode: VC.CW; kHz: 3560;  warns: True),
      (mode: VC.CW; kHz: 3600;  warns: True),
      (mode: VC.CW; kHz: 3650;  warns: True),
      (mode: VC.CW; kHz: 3700;  warns: True),
      (mode: VC.CW; kHz: 3800;  warns: True),
      (mode: VC.CW; kHz: 3801;  warns: False),
      (* CW, 40 m: 7040-7200 *)
      (mode: VC.CW; kHz: 7039;  warns: False),
      (mode: VC.CW; kHz: 7040;  warns: True),
      (mode: VC.CW; kHz: 7200;  warns: True),
      (mode: VC.CW; kHz: 7201;  warns: False),
      (* CW, 20 m: 14060-14350 *)
      (mode: VC.CW; kHz: 14059; warns: False),
      (mode: VC.CW; kHz: 14060; warns: True),
      (mode: VC.CW; kHz: 14200; warns: True),
      (mode: VC.CW; kHz: 14350; warns: True),
      (mode: VC.CW; kHz: 14351; warns: False),
      (* CW, 15 m and 10 m: no segment, so the SSB segments do not warn *)
      (mode: VC.CW; kHz: 21349; warns: False),
      (mode: VC.CW; kHz: 21350; warns: False),
      (mode: VC.CW; kHz: 21400; warns: False),
      (mode: VC.CW; kHz: 21450; warns: False),
      (mode: VC.CW; kHz: 21451; warns: False),
      (mode: VC.CW; kHz: 28224; warns: False),
      (mode: VC.CW; kHz: 28225; warns: False),
      (mode: VC.CW; kHz: 28400; warns: False),
      (mode: VC.CW; kHz: 28401; warns: False),
      (mode: VC.CW; kHz: 0;     warns: False),
      (* SSB, 80 m: 3650-3700; the CW segment around it does not warn *)
      (mode: VC.Phone; kHz: 3649;  warns: False),
      (mode: VC.Phone; kHz: 3650;  warns: True),
      (mode: VC.Phone; kHz: 3700;  warns: True),
      (mode: VC.Phone; kHz: 3701;  warns: False),
      (mode: VC.Phone; kHz: 3560;  warns: False),
      (mode: VC.Phone; kHz: 3600;  warns: False),
      (mode: VC.Phone; kHz: 3800;  warns: False),
      (* SSB, 40 m: 7080-7130 *)
      (mode: VC.Phone; kHz: 7079;  warns: False),
      (mode: VC.Phone; kHz: 7080;  warns: True),
      (mode: VC.Phone; kHz: 7130;  warns: True),
      (mode: VC.Phone; kHz: 7131;  warns: False),
      (mode: VC.Phone; kHz: 7040;  warns: False),
      (mode: VC.Phone; kHz: 7200;  warns: False),
      (* SSB, 20 m: 14100-14125 and 14280-14350; 14060-14099 and 14200 do
         not warn *)
      (mode: VC.Phone; kHz: 14060; warns: False),
      (mode: VC.Phone; kHz: 14099; warns: False),
      (mode: VC.Phone; kHz: 14100; warns: True),
      (mode: VC.Phone; kHz: 14125; warns: True),
      (mode: VC.Phone; kHz: 14126; warns: False),
      (mode: VC.Phone; kHz: 14200; warns: False),
      (mode: VC.Phone; kHz: 14279; warns: False),
      (mode: VC.Phone; kHz: 14280; warns: True),
      (mode: VC.Phone; kHz: 14350; warns: True),
      (mode: VC.Phone; kHz: 14351; warns: False),
      (* SSB, 15 m: 21350-21450 *)
      (mode: VC.Phone; kHz: 21349; warns: False),
      (mode: VC.Phone; kHz: 21350; warns: True),
      (mode: VC.Phone; kHz: 21450; warns: True),
      (mode: VC.Phone; kHz: 21451; warns: False),
      (* SSB, 10 m: 28225-28400 *)
      (mode: VC.Phone; kHz: 28224; warns: False),
      (mode: VC.Phone; kHz: 28225; warns: True),
      (mode: VC.Phone; kHz: 28400; warns: True),
      (mode: VC.Phone; kHz: 28401; warns: False),
      (mode: VC.Phone; kHz: 0;     warns: False),
      (* EVERY MODE BUT CW TAKES THE SSB COLUMN -- the class's statement. *)
      (mode: VC.FM;      kHz: 14110; warns: True),
      (mode: VC.FM;      kHz: 14200; warns: False),
      (mode: VC.NoMode;  kHz: 14110; warns: True),
      (mode: VC.Digital; kHz: 3600;  warns: False),
      (mode: VC.Digital; kHz: 3660;  warns: True));
var
   contests: TContestIdentityList;
   k: integer;
   obj: TContestBase;
   i: integer;
   expected: string;
begin
   BeginTest('Test_WAGFrequencyWarning');
   (* EVERY REGISTERED CONTEST, BY THE REGISTRY -- an invariant, so a
      contest registered by its id is held to it too (Q108 S1). *)
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      obj := NewContestLike(contests[k], NoStation);
      try
         for i := Low(EDGES) to High(EDGES) do
            begin
            expected := '';
            if IsLegacyContest(obj, WAG) and EDGES[i].warns then
               begin
               expected := TC_WAGWarn;
               end;
            CheckEquals(expected,
                        obj.CallEntryFrequencyWarning(EDGES[i].kHz, EDGES[i].mode),
                        ContestWho(obj) + ' at ' + IntToStr(EDGES[i].kHz) +
                        ' kHz in ' + ModeStringArray[EDGES[i].mode]);
            end;
      finally
         obj.Free;
      end;
      end;
end;

(* ------------------------------------------------------------------------ *)
(* CATEGORY-POWER                                                            *)
(* ------------------------------------------------------------------------ *)

procedure TContestUITests.Test_CategoryPowerChange;
var
   from, toPower, got: tCategoryPower;
   change: TCategoryPowerChange;
   who: string;
begin
   BeginTest('Test_CategoryPowerChange');
   for from := Low(tCategoryPower) to High(tCategoryPower) do
      begin
      for toPower := Low(tCategoryPower) to High(tCategoryPower) do
         begin
         who := tCategoryPowerSA[from] + ' -> ' + tCategoryPowerSA[toPower];

         (* NOTHING LOGGED: set it, and no rescore and no reminder. *)
         change := DecideCategoryPowerChange(from, tCategoryPowerSA[toPower], 0, got);
         if from = toPower then
            begin
            CheckTrue(change = cpcUnchanged, who + ', empty log: unchanged');
            end
         else
            begin
            CheckTrue(change = cpcSet, who + ', empty log: set only');
            end;
         CheckTrue(got = toPower, who + ', empty log: the power chosen');

         (* QSOs LOGGED: set it and rescore -- the mid-contest reminder. *)
         change := DecideCategoryPowerChange(from, tCategoryPowerSA[toPower], 42, got);
         if from = toPower then
            begin
            CheckTrue(change = cpcUnchanged, who + ', 42 QSOs: re-saving rescores nothing');
            end
         else
            begin
            CheckTrue(change = cpcSetAndRescore, who + ', 42 QSOs: set and rescore');
            end;
         CheckTrue(got = toPower, who + ', 42 QSOs: the power chosen');
         end;
      end;

   (* THE ROW'S TEXT, AS A COMBO HANDS IT OVER: case and spaces do not matter;
      text that is no power changes nothing and keeps the current one. *)
   change := DecideCategoryPowerChange(cpHIGH, ' qrp ', 5, got);
   CheckTrue((change = cpcSetAndRescore) and (got = cpQRP), 'a lower-case, padded QRP is QRP');
   (* AN EMPTY ROW IS THE BLANK "no power" CHOICE NOW (2026-10-29), not "no
      change": '' is cpUNSET's spelling. The window guards "nothing selected"
      by the row's item index before asking. *)
   change := DecideCategoryPowerChange(cpLOW, '', 5, got);
   CheckTrue((change = cpcSetAndRescore) and (got = cpUNSET),
             'an empty row chooses UNSET, and rescores a logged contest');
   change := DecideCategoryPowerChange(cpUNSET, '', 5, got);
   CheckTrue((change = cpcUnchanged) and (got = cpUNSET), 'UNSET over UNSET changes nothing');
   change := DecideCategoryPowerChange(cpLOW, 'KILOWATT', 5, got);
   CheckTrue((change = cpcUnchanged) and (got = cpLOW), 'a value that is no power changes nothing');
end;

(* ------------------------------------------------------------------------ *)
(* Q61 -- ASSISTED, BAND, MODE, OPERATOR: ONE VALUE EACH                     *)
(* ------------------------------------------------------------------------ *)

(* TWO HALVES, BOTH WITHOUT A FORM.

  THE WINDOW'S RULE (CategoryChoiceIndex): a row commits only a spelling of
  its category that differs from the value in force -- so closing the window
  states nothing the operator did not change, and an ERMAK-only value such as
  MULTI-OP-2, which no setting can hold, is not offered to one.

  WHAT A CLOSED WINDOW ANSWERS (CabrilloTagText), which is what a headless
  /EXPORT and the 3830 report read: the setting, for all five categories. It
  answered the header store for four of them, so MODE was a stale copy and
  ASSISTED, BAND and OPERATOR were empty. *)
procedure TContestUITests.Test_Q61_CategoriesAreOneValueEach;
var
   m: tCategoryMode;
   savedAssisted: tCategoryAssisted;
   savedBand: tCategoryBand;
   savedMode: tCategoryMode;
   savedOperator: tCategoryOperator;
   savedPower: tCategoryPower;
begin
   BeginTest('Test_Q61_CategoriesAreOneValueEach');

   for m := Low(tCategoryMode) to High(tCategoryMode) do
      begin
      CheckEquals(-1, CategoryChoiceIndex(tCategoryModeSA, Ord(m), tCategoryModeSA[m]),
                  tCategoryModeSA[m] + ' over itself: no change');
      end;
   CheckEquals(Ord(cmSSB),
               CategoryChoiceIndex(tCategoryModeSA, Ord(cmCW), ' ssb '),
               'CW -> a padded, lower-case SSB is SSB');
   CheckEquals(Ord(caASSISTED),
               CategoryChoiceIndex(tCategoryAssistedSA, Ord(caNONASSISTED), 'ASSISTED'),
               'NON-ASSISTED -> ASSISTED');
   CheckEquals(Ord(cb40M),
               CategoryChoiceIndex(tCategoryBandSA, Ord(cbALL), '40M'),
               'ALL -> 40M');
   CheckEquals(-1, CategoryChoiceIndex(tCategoryOperatorSA, Ord(coSINGLEOP), 'MULTI-OP-2'),
               'an ERMAK value no setting can hold changes nothing');
   (* '' IS THE BLANK "no band" CHOICE NOW (2026-10-29), cbUNSET's spelling. *)
   CheckEquals(Ord(cbUNSET), CategoryChoiceIndex(tCategoryBandSA, Ord(cbALL), ''),
               'an empty row chooses UNSET');
   CheckEquals(-1, CategoryChoiceIndex(tCategoryBandSA, Ord(cbUNSET), ''),
               'UNSET over UNSET changes nothing');

   (* THE CLOSED WINDOW. The test program never opens it. *)
   CheckFalse(CabrilloSummaryIsOpen, 'the summary window is not open');
   savedAssisted := Settings.Contest.CategoryAssisted;
   savedBand := Settings.Contest.CategoryBand;
   savedMode := Settings.Contest.CategoryMode;
   savedOperator := Settings.Contest.CategoryOperator;
   savedPower := Settings.Contest.CategoryPower;
   try
      Settings.Contest.CategoryAssisted := caASSISTED;
      Settings.Contest.CategoryBand := cb20M;
      Settings.Contest.CategoryMode := cmMIXED;
      Settings.Contest.CategoryOperator := coMULTIOP;
      Settings.Contest.CategoryPower := cpQRP;
      CheckEquals('ASSISTED', CabrilloTagText(ctCategoryAssisted), 'ASSISTED is the setting');
      CheckEquals('20M', CabrilloTagText(ctCategoryBand), 'BAND is the setting');
      CheckEquals('MIXED', CabrilloTagText(ctCategoryMode), 'MODE is the setting');
      CheckEquals('MULTI-OP', CabrilloTagText(ctCategoryOperator), 'OPERATOR is the setting');
      CheckEquals('QRP', CabrilloTagText(ctCategoryPower), 'POWER is still the setting');
   finally
      Settings.Contest.CategoryAssisted := savedAssisted;
      Settings.Contest.CategoryBand := savedBand;
      Settings.Contest.CategoryMode := savedMode;
      Settings.Contest.CategoryOperator := savedOperator;
      Settings.Contest.CategoryPower := savedPower;
   end;
end;

(* ------------------------------------------------------------------------ *)
(* EVERY CATEGORY-* MAY BE BLANK -- NY4I, 2026-10-29                         *)
(* ------------------------------------------------------------------------ *)

(* "NONE of the CATEGORY-* fields is strictly required", and a blank one still
  writes NO header line (since 2026-12-11; from 2026-10-29 it wrote the bare
  'CATEGORY-OVERLAY:').

  FOUR HALVES, ALL WITHOUT A FORM:
    * the six enum settings take '' by name and give '' back (the *UNSET
      member), and a fresh settings object still holds every old default --
      so no contest's export moves;
    * the header line: 'TAG: value', and nothing for any blank tag;
    * every category list the two windows are filled from ends in exactly
      one '', after the values it always offered;
    * a closed summary window answers '' for a blank enum category. *)
procedure TContestUITests.Test_EveryCategoryMayBeBlank;
const
   COMMANDS: array[0..5] of string = (
      'CATEGORY-ASSISTED', 'CATEGORY-BAND', 'CATEGORY-MODE',
      'CATEGORY-OPERATOR', 'CATEGORY-POWER', 'CATEGORY-TRANSMITTER');
   (* The constructor's -- what every contest exported before, unchanged. *)
   DEFAULTS: array[0..5] of string = (
      'NON-ASSISTED', 'ALL', 'CW', 'SINGLE-OP', 'HIGH', 'ONE');
   (* The nine tags, their names, and the FIRST value each list offered
      before the blank -- still first. *)
   CATEGORY_TAGS: array[0..8] of CabrilloTags = (
      ctCategoryAssisted, ctCategoryBand, ctCategoryMode, ctCategoryOperator,
      ctCategoryPower, ctCategoryStation, ctCategoryTime,
      ctCategoryTransmitter, ctCategoryOverlay);
   CATEGORY_NAMES: array[0..8] of string = (
      'CATEGORY-ASSISTED', 'CATEGORY-BAND', 'CATEGORY-MODE',
      'CATEGORY-OPERATOR', 'CATEGORY-POWER', 'CATEGORY-STATION',
      'CATEGORY-TIME', 'CATEGORY-TRANSMITTER', 'CATEGORY-OVERLAY');
   FIRST_VALUES: array[0..8] of string = (
      'NON-ASSISTED', 'ALL', 'CW', 'SINGLE-OP', 'HIGH', 'DISTRIBUTED',
      '6-HOURS', 'ONE', 'CLASSIC');
var
   s: TR4WSettings;
   i, j, blanks: integer;
   v: string;
   values: TArray<string>;
   savedPower: tCategoryPower;
   savedBand: tCategoryBand;
begin
   BeginTest('Test_EveryCategoryMayBeBlank');

   s := TR4WSettings.Create;
   try
      for i := Low(COMMANDS) to High(COMMANDS) do
         begin
         CheckTrue(s.TryGetByCommand(COMMANDS[i], v), COMMANDS[i] + ' reads');
         CheckEquals(DEFAULTS[i], v, COMMANDS[i] + ': the default is unchanged');

         CheckTrue(s.TrySetByCommand(COMMANDS[i], ''), COMMANDS[i] + ' takes a blank');
         CheckTrue(s.TryGetByCommand(COMMANDS[i], v), COMMANDS[i] + ' reads back');
         CheckEquals('', v, COMMANDS[i] + ' is blank');
         CheckTrue(s.CommandIsStated(COMMANDS[i]),
                   COMMANDS[i] + ': a blank is the operator''s statement');

         CheckTrue(s.TrySetByCommand(COMMANDS[i], DEFAULTS[i]),
                   COMMANDS[i] + ' goes back to its default');
         CheckTrue(s.TryGetByCommand(COMMANDS[i], v), COMMANDS[i] + ' reads again');
         CheckEquals(DEFAULTS[i], v, COMMANDS[i] + ': a blank is not sticky');
         end;

      CheckTrue(s.TrySetByCommand('CATEGORY-POWER', ''), 'POWER blank');
      CheckTrue(s.Contest.CategoryPower = cpUNSET, 'blank is cpUNSET');
      CheckTrue(s.TrySetByCommand('CATEGORY-BAND', '   '), 'BAND spaces');
      CheckTrue(s.Contest.CategoryBand = cbUNSET, 'spaces are blank too');
      CheckFalse(s.TrySetByCommand('CATEGORY-MODE', 'TELEPATHY'),
                 'a word that is no mode is still refused');
   finally
      s.Free;
   end;

   (* THE HEADER LINE, exactly as written to the file. *)
   for i := Low(CATEGORY_TAGS) to High(CATEGORY_TAGS) do
      begin
      CheckTrue(CabrilloTagIsCategory(CATEGORY_TAGS[i]),
                CATEGORY_NAMES[i] + ' is a category');
      CheckEquals('',
                  CabrilloHeaderTagLine(CATEGORY_TAGS[i], ''),
                  CATEGORY_NAMES[i] + ' blank: no line at all (2026-12-11)');
      end;
   CheckEquals('CATEGORY-OVERLAY: CLASSIC' + #13#10,
               CabrilloHeaderTagLine(ctCategoryOverlay, 'CLASSIC'),
               'a value is written as it always was');
   CheckEquals('CATEGORY-POWER: HIGH' + #13#10,
               CabrilloHeaderTagLine(ctCategoryPower, 'HIGH'),
               'POWER with a value');
   CheckFalse(CabrilloTagIsCategory(ctClub), 'CLUB is not a category');
   CheckEquals('', CabrilloHeaderTagLine(ctClub, ''),
               'any other blank tag writes nothing, as before');
   CheckEquals('LOCATION: FL' + #13#10, CabrilloHeaderTagLine(ctLocation, 'FL'),
               'any other tag with a value');

   (* THE LISTS: the old values first, in their old places, then one ''. *)
   for i := Low(CATEGORY_TAGS) to High(CATEGORY_TAGS) do
      begin
      values := CategoryValuesFor(CATEGORY_TAGS[i]);
      CheckTrue(Length(values) >= 2, CATEGORY_NAMES[i] + ' offers a list');
      if Length(values) < 2 then
         begin
         Continue;
         end;
      CheckEquals(FIRST_VALUES[i], values[0],
                  CATEGORY_NAMES[i] + ': the first value is where it was');
      CheckEquals('', values[High(values)], CATEGORY_NAMES[i] + ' ends in the blank');
      blanks := 0;
      for j := 0 to High(values) do
         begin
         if values[j] = '' then
            begin
            Inc(blanks);
            end;
         end;
      CheckEquals(1, blanks, CATEGORY_NAMES[i] + ' has exactly one blank');
      end;
   CheckEquals(Ord(High(tCategoryPower)) + 1, Length(CategoryValuesFor(ctCategoryPower)),
               'POWER: one item per member, so a row''s index is the ordinal');
   CheckEquals(NumberOverlayCategories + 1, Length(CategoryValuesFor(ctCategoryOverlay)),
               'OVERLAY: PostUnit''s list plus the blank');

   (* A CLOSED WINDOW ANSWERS THE SETTING, blank included. *)
   CheckFalse(CabrilloSummaryIsOpen, 'the summary window is not open');
   savedPower := Settings.Contest.CategoryPower;
   savedBand := Settings.Contest.CategoryBand;
   try
      Settings.Contest.CategoryPower := cpUNSET;
      Settings.Contest.CategoryBand := cbUNSET;
      CheckEquals('', CabrilloTagText(ctCategoryPower), 'blank POWER answers ''''');
      CheckEquals('', CabrilloTagText(ctCategoryBand), 'blank BAND answers ''''');
      CheckEquals('',
                  CabrilloHeaderTagLine(ctCategoryPower, CabrilloTagText(ctCategoryPower)),
                  'and the export writes no line for it');
   finally
      Settings.Contest.CategoryPower := savedPower;
      Settings.Contest.CategoryBand := savedBand;
   end;
end;

(* ------------------------------------------------------------------------ *)
(* CATEGORY-MODE: EACH MEMBER SPELLS ITS OWN NAME -- issue 37                *)
(* ------------------------------------------------------------------------ *)

(* cmDIGITAL is 'DIGI' and cmRTTY is 'RTTY'. They were swapped, as in D7,
  until 2026-11-08. Every ordinal is pinned to its word in both directions:
  the table, a set by name, and a read back. 'RTTY' and 'DIGI' must both still
  parse, because a log, a .cfg or a peer written before the fix carries those
  words, and the words keep their meaning. A local settings object, so the
  global one is untouched. *)
procedure TContestUITests.Test_CategoryModeSpellsItsOwnName;
const
   EXPECTED: array[tCategoryMode] of string = (
      'CW', 'DIGI', 'RTTY', 'SSB', 'MIXED', 'FM', '');
var
   m: tCategoryMode;
   s: TR4WSettings;
   v: string;
begin
   BeginTest('Test_CategoryModeSpellsItsOwnName');

   for m := Low(tCategoryMode) to High(tCategoryMode) do
      begin
      CheckEquals(EXPECTED[m], tCategoryModeSA[m],
                  'ordinal ' + IntToStr(Ord(m)) + ' spells ' + EXPECTED[m]);
      end;

   s := TR4WSettings.Create;
   try
      for m := Low(tCategoryMode) to High(tCategoryMode) do
         begin
         CheckTrue(s.TrySetByCommand('CATEGORY-MODE', EXPECTED[m]),
                   '''' + EXPECTED[m] + ''' parses');
         CheckEquals(Ord(m), Ord(s.Contest.CategoryMode),
                     '''' + EXPECTED[m] + ''' is ordinal ' + IntToStr(Ord(m)));
         CheckTrue(s.TryGetByCommand('CATEGORY-MODE', v),
                   '''' + EXPECTED[m] + ''' reads back');
         CheckEquals(EXPECTED[m], v, '''' + EXPECTED[m] + ''' round trips');
         end;

      (* THE TWO THAT WERE SWAPPED, by name and in lower case. *)
      CheckTrue(s.TrySetByCommand('CATEGORY-MODE', 'rtty'), 'rtty parses');
      CheckTrue(s.Contest.CategoryMode = cmRTTY, 'RTTY is cmRTTY');
      CheckTrue(s.TrySetByCommand('CATEGORY-MODE', 'digi'), 'digi parses');
      CheckTrue(s.Contest.CategoryMode = cmDIGITAL, 'DIGI is cmDIGITAL');
   finally
      s.Free;
   end;
end;

(* ------------------------------------------------------------------------ *)
(* THE MINIMUM OFF TIME -- Q60, NY4I 2026-10-15                              *)
(* ------------------------------------------------------------------------ *)

(* 60 MINUTES FOR EXACTLY THE CQ WW FAMILY -- CW, SSB and RTTY, the three
  tokens `Pos('CQ-WW', ...)` matched -- and for two whose rules say so, by
  their ids: the RSGB Commonwealth ("off-periods must be a minimum of 60
  minutes in length", #359) and the UKSMG Summer Es ("separated by at least
  one hour of off-time", #166). The base 30 for every other contest, IARU HF
  and WRTC included. A RATCHET: a contest that states another
  break fails here and joins the list on a rule's evidence. *)
procedure TContestUITests.Test_OnlyCQWWHasASixtyMinuteBreak;
var
   q108Contests: TContestIdentityList;
   k: integer;
   obj: TContestBase;
   expected: integer;
begin
   BeginTest('Test_OnlyCQWWHasASixtyMinuteBreak');
   (* EVERY REGISTERED CONTEST, BY THE REGISTRY -- an invariant, so a
      contest registered by its id is held to it too (Q108 S1). *)
   q108Contests := ContestsToWalk;
   for k := 0 to High(q108Contests) do
      begin
      obj := NewContestLike(q108Contests[k], NoStation);
      try
         expected := 30;
         if IsLegacyContest(obj, CQWWCW)  or
            IsLegacyContest(obj, CQWWSSB) or
            IsLegacyContest(obj, CQWWRTTY) or
            (ContestId(HandleOf(obj)) = 'RSGB-COMMONWEALTH') or
            (ContestId(HandleOf(obj)) = 'UKSMG-SUMMER-ES') then
            begin
            expected := 60;
            end;
         CheckEquals(expected, obj.MinimumOffTimeMinutes,
                     ContestWho(obj) + ': the minimum off time');
         (* THE IDENTITY BY ITS HANDLE: by the legacy member, a contest
           registered by its id asked "no contest" (issue #96). *)
         CheckEquals(obj.MinimumOffTimeMinutes,
                     ContestIdentity(HandleOf(obj)).MinimumOffTimeMinutes,
                     ContestWho(obj) + ': the identity gives the same break');
      finally
         obj.Free;
      end;
      end;
   CheckEquals(30, ContestIdentity(IARU).MinimumOffTimeMinutes,
               'IARU HF takes the default 30 (DXLog IARUHF.txt states none)');
end;

(* POSTUNIT.CALCULATETOTALS' RULE, AT ITS EDGE: a gap of exactly the break is
  operating time (`<=`, as it always was), one second more is off time. *)
procedure TContestUITests.Test_AGapCountsUpToTheBreak;
begin
   BeginTest('Test_AGapCountsUpToTheBreak');
   CheckTrue(GapIsOperatingTime(0, 30), 'no gap counts');
   CheckTrue(GapIsOperatingTime(30 * 60, 30), '30:00 counts at a 30-minute break');
   CheckFalse(GapIsOperatingTime(30 * 60 + 1, 30), '30:01 is off time at a 30-minute break');
   CheckTrue(GapIsOperatingTime(45 * 60, 60), '45:00 counts at a 60-minute break');
   CheckTrue(GapIsOperatingTime(60 * 60, 60), '60:00 counts at a 60-minute break');
   CheckFalse(GapIsOperatingTime(60 * 60 + 1, 60), '60:01 is off time at a 60-minute break');

   (* THE TWO ANSWERS, through the contest -- a 45-minute gap is operating
      time in CQ WW and off time in IARU HF. *)
   CheckTrue(GapIsOperatingTime(45 * 60, ContestIdentity(CQWWCW).MinimumOffTimeMinutes),
             'CQ WW CW: a 45-minute gap is operating time');
   CheckFalse(GapIsOperatingTime(45 * 60, ContestIdentity(IARU).MinimumOffTimeMinutes),
              'IARU HF: a 45-minute gap is off time');
end;

(* SUBMIT ARRL LOG IS OFFERED ONLY FOR AN ARRL CONTEST (2026-11-11). The menu
  row opens the ARRL's log submission portal and was enabled for every
  contest, the CWT included; MainUnit now greys it unless the contest says
  SubmitsLogToARRL. EXACTLY the ARRL-sponsored contests in ARRL_PORTAL answer
  True -- a registry walk, so a by-id contest is held to False. IARU HF, the
  Kids Day and every CQ contest are deliberately NOT on it: add one only on
  the sponsor's word that its log goes to that portal. *)
procedure TContestUITests.Test_OnlyARRLContestsOfferTheARRLLogPortal;
const
   ARRL_PORTAL: array[0..11] of ContestType = (
      ARRLDXCW, ARRLDXSSB, ARRLSSCW, ARRLSSSSB, ARRL160, ARRL10, ARRLDIGI,
      ARRLVHFJAN, ARRLVHFJUN, ARRLVHFSEP, ARRL_RTTY_ROUNDUP, ARRLFIELDDAY);
var
   contests: TContestIdentityList;
   obj: TContestBase;
   k, i: integer;
   listed: boolean;
   answered: integer;
begin
   BeginTest('Test_OnlyARRLContestsOfferTheARRLLogPortal');
   answered := 0;
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      obj := contests[k];
      listed := False;
      for i := Low(ARRL_PORTAL) to High(ARRL_PORTAL) do
         begin
         if IsLegacyContest(obj, ARRL_PORTAL[i]) then
            begin
            listed := True;
            end;
         end;
      CheckEquals(Ord(listed), Ord(obj.SubmitsLogToARRL),
                  ContestWho(obj) + ': submits its log to the ARRL''s portal');
      if obj.SubmitsLogToARRL then
         begin
         Inc(answered);
         end;
      end;
   (* Every listed contest was walked and answered -- a member dropped from
      the registry cannot pass by being skipped. *)
   CheckEquals(Length(ARRL_PORTAL), answered, 'every ARRL contest was walked');

   (* By name: the report that started it, and the two nearest neighbours. *)
   CheckFalse(ContestIdentity(CWOPS).SubmitsLogToARRL, 'the CWT is not an ARRL contest');
   CheckFalse(ContestIdentity(IARU).SubmitsLogToARRL, 'IARU HF: not stated');
   CheckFalse(ContestIdentity(DUMMYCONTEST).SubmitsLogToARRL, 'no contest: no ARRL portal');
end;

(* ------------------------------------------------------------------------ *)
(* A SPONSOR'S CATEGORY-OVERLAY VALUES -- issue 122                          *)
(* ------------------------------------------------------------------------ *)

(* CabrilloOverlayCategories. EXACTLY the contests in OVERLAY_SPONSORS (by
  id) name overlays; every other contest names none, so its summary offers
  the standard list as before. A registry walk, so a by-id contest is held
  too. Add one only from its sponsor's rules, in the same commit as its
  class's GetCabrilloOverlayCategories. *)
procedure TContestUITests.Test_OnlyNamedContestsAddCabrilloOverlays;
const
   OVERLAY_SPONSORS: array[0..2] of string = ('LA-QSO-PARTY', 'NY-QSO-PARTY',
                                              'FLORIDA QSO PARTY');
var
   contests: TContestIdentityList;
   obj: TContestBase;
   k, i: integer;
   listed: boolean;
   answered: integer;
begin
   BeginTest('Test_OnlyNamedContestsAddCabrilloOverlays');
   answered := 0;
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      obj := contests[k];
      listed := False;
      for i := Low(OVERLAY_SPONSORS) to High(OVERLAY_SPONSORS) do
         begin
         if ContestId(HandleOf(obj)) = OVERLAY_SPONSORS[i] then
            begin
            listed := True;
            end;
         end;
      CheckEquals(Ord(listed), Ord(Length(obj.CabrilloOverlayCategories) > 0),
                  ContestWho(obj) + ': names its sponsor''s overlays');
      if listed then
         begin
         Inc(answered);
         end;
      end;
   CheckEquals(Length(OVERLAY_SPONSORS), answered, 'every overlay sponsor was walked');
   CheckEquals(0, Length(ContestIdentity(DUMMYCONTEST).CabrilloOverlayCategories),
               'no contest: no overlays');
end;

(* CabrilloStationCategories (2026-11-20). EXACTLY the contests in
  STATION_SPONSORS (by id) name their own CATEGORY-STATION set; every other
  contest names none and offers the standard list. A registry walk. Add one
  only from its sponsor's Cabrillo rules, in the same commit as its class's
  GetCabrilloStationCategories. *)
procedure TContestUITests.Test_OnlyNamedContestsStateCabrilloStationCategories;
const
   STATION_SPONSORS: array[0..0] of string = ('FLORIDA QSO PARTY');
var
   contests: TContestIdentityList;
   obj: TContestBase;
   k, i: integer;
   listed: boolean;
   answered: integer;
begin
   BeginTest('Test_OnlyNamedContestsStateCabrilloStationCategories');
   answered := 0;
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      obj := contests[k];
      listed := False;
      for i := Low(STATION_SPONSORS) to High(STATION_SPONSORS) do
         begin
         if ContestId(HandleOf(obj)) = STATION_SPONSORS[i] then
            begin
            listed := True;
            end;
         end;
      CheckEquals(Ord(listed), Ord(Length(obj.CabrilloStationCategories) > 0),
                  ContestWho(obj) + ': names its sponsor''s station categories');
      if listed then
         begin
         Inc(answered);
         end;
      end;
   CheckEquals(Length(STATION_SPONSORS), answered, 'every station-category sponsor was walked');
   CheckEquals(0, Length(ContestIdentity(DUMMYCONTEST).CabrilloStationCategories),
               'no contest: the standard list');
end;

(* uCbrSum.OverlayValuesWith: the standard list in its old places, then the
  sponsor's values it lacks (once, without case), then one blank, last. *)
procedure TContestUITests.Test_OverlayListComposition;
var
   values, standard: TArray<string>;
   sponsor: TArray<string>;
   la: TContestBase;
   h: TContestHandle;
   i: integer;
begin
   BeginTest('Test_OverlayListComposition');

   (* NO SPONSOR VALUES: exactly CategoryValuesFor's list. *)
   standard := CategoryValuesFor(ctCategoryOverlay);
   values := OverlayValuesWith(OverlayCategory, nil);
   CheckEquals(Length(standard), Length(values), 'no sponsor: the standard length');
   for i := 0 to High(values) do
      begin
      if i <= High(standard) then
         begin
         CheckEquals(standard[i], values[i], 'no sponsor: item ' + IntToStr(i));
         end;
      end;

   (* LOUISIANA: TB-WIRES is standard already, so WIRES and POTA follow. *)
   CheckTrue(FindContestById('LA-QSO-PARTY', h), 'Louisiana is registered');
   la := ContestIdentity(h);
   values := OverlayValuesWith(OverlayCategory, la.CabrilloOverlayCategories);
   CheckEquals(NumberOverlayCategories + 3, Length(values),
               'Louisiana: the standard six, WIRES, POTA, the blank');
   if Length(values) = NumberOverlayCategories + 3 then
      begin
      for i := 0 to NumberOverlayCategories - 1 do
         begin
         CheckEquals(OverlayCategory[i], values[i], 'the standard list keeps its places');
         end;
      CheckEquals('WIRES', values[NumberOverlayCategories], '5.4.1');
      CheckEquals('POTA', values[NumberOverlayCategories + 1], '5.4.3');
      CheckEquals('', values[High(values)], 'the blank, last');
      end;

   (* A DUPLICATE IN ANOTHER CASE, AND A BLANK, ARE NOT OFFERED TWICE. *)
   SetLength(sponsor, 3);
   sponsor[0] := 'tb-wires';
   sponsor[1] := ' ';
   sponsor[2] := 'POTA';
   values := OverlayValuesWith(OverlayCategory, sponsor);
   CheckEquals(NumberOverlayCategories + 2, Length(values), 'only POTA is added');
   if Length(values) = NumberOverlayCategories + 2 then
      begin
      CheckEquals('POTA', values[NumberOverlayCategories], 'POTA after the standard list');
      CheckEquals('', values[High(values)], 'one blank, last');
      end;
end;

(* THE OVERLAY IS THIS CONTEST'S SETTING, SEEDED BY THE STATION DEFAULT --
  issue 122 (NY4I, 2026-11-19). It was a copy in the global header store, so
  a POTA chosen in a Louisiana log showed in every contest. Now: the header
  store does not hold it, the header reads the contest-scoped setting, and
  the window commits a changed choice through the categories' route. *)
procedure TContestUITests.Test_TheOverlayIsAContestSetting;
var
   saved: string;
   value: string;
begin
   BeginTest('Test_TheOverlayIsAContestSetting');
   CheckFalse(CabrilloTagsArray[ctCategoryOverlay].ctrSave,
              'the overlay is not a global header-store value');
   CheckTrue(Settings.CommandIsContestScoped('CATEGORY-OVERLAY'),
             'CATEGORY-OVERLAY is contest-scoped: recorded in the contest log');
   CheckFalse(CabrilloSummaryIsOpen, 'the window is closed, so the header reads the store');

   saved := Settings.Contest.CategoryOverlay;
   try
      Settings.Contest.CategoryOverlay := 'POTA';
      CheckEquals('POTA', CabrilloTagText(ctCategoryOverlay), 'the header reads the setting');
      Settings.Contest.CategoryOverlay := '';
      CheckEquals('', CabrilloTagText(ctCategoryOverlay), 'none stated: blank');
      CheckEquals('',
                  CabrilloHeaderTagLine(ctCategoryOverlay, CabrilloTagText(ctCategoryOverlay)),
                  'and no line is written');
   finally
      Settings.Contest.CategoryOverlay := saved;
   end;

   (* WHAT THE ROW COMMITS. *)
   CheckTrue(OverlayChoiceToCommit(True, 'POTA', '', value), 'a new choice commits');
   CheckEquals('POTA', value, 'the chosen value');
   CheckFalse(OverlayChoiceToCommit(True, 'POTA', 'POTA', value), 'the same value: nothing');
   CheckTrue(OverlayChoiceToCommit(True, '', 'POTA', value), 'the blank item is a choice');
   CheckEquals('', value, 'and clears it');
   CheckFalse(OverlayChoiceToCommit(False, '', 'POTA', value),
              'nothing selected changes nothing');
   CheckFalse(OverlayChoiceToCommit(True, ' WIRES ', 'WIRES', value), 'blanks are trimmed');
end;

(* ------------------------------------------------------------------------ *)
(* THE WINDOW A CONTEST OPENS WITH -- issue 201                              *)
(* ------------------------------------------------------------------------ *)

(* NON-ASSISTED opens the dupe sheet (radio 1's), ASSISTED the band map, and a
  blank category opens nothing: the saved layout stands. Every member is
  asked, so a category added later must be decided here too. *)
procedure TContestUITests.Test_CategoryAssistedChoosesTheOpeningWindow;
var
   a: tCategoryAssisted;
   window: WindowsType;
begin
   BeginTest('Test_CategoryAssistedChoosesTheOpeningWindow');
   CheckTrue(CategoryOpeningWindow(caNONASSISTED, window), 'NON-ASSISTED chooses a window');
   CheckTrue(window = tw_DUPESHEETWINDOW1_INDEX, 'NON-ASSISTED: the dupe sheet, radio 1''s');

   CheckTrue(CategoryOpeningWindow(caASSISTED, window), 'ASSISTED chooses a window');
   CheckTrue(window = tw_BANDMAPWINDOW_INDEX, 'ASSISTED: the band map');

   CheckFalse(CategoryOpeningWindow(caUNSET, window), 'a blank category chooses nothing');

   for a := Low(tCategoryAssisted) to High(tCategoryAssisted) do
      begin
      if CategoryOpeningWindow(a, window) then
         begin
         CheckTrue(window in [tw_BANDMAPWINDOW_INDEX, tw_DUPESHEETWINDOW1_INDEX],
                   tCategoryAssistedSA[a] + ': only ever the band map or the dupe sheet');
         end;
      end;
end;

procedure TContestUITests.RunAllTests;
begin
   Test_IARUSendsASocietyOnlyWhenStatedForTheContest;
   Test_ARRLDXSendsItsPowerOutsideWAndVE;
   Test_ThoseWithNoQTHToSendIgnoreTheEverydayState;
   Test_ARRLDXAsksTheRowItsCallCallsFor;
   Test_OnlyTheALLJALimitsThePowerToItsLetters;
   Test_ChoicesListEveryContestOnce;
   Test_ChoicesActiveFirstThenByDisplayName;
   Test_ChoicesShowDisplayNamesAndMarkInactive;
   Test_ChoiceCaptionsAreUnique;
   Test_OnlyNamedContestsAreInactive;
   Test_GeneralQSOIsALog;
   Test_FOCMarathonPowerColumn;
   Test_WAGFrequencyWarning;
   Test_CategoryPowerChange;
   Test_Q61_CategoriesAreOneValueEach;
   Test_EveryCategoryMayBeBlank;
   Test_CategoryModeSpellsItsOwnName;
   Test_OnlyCQWWHasASixtyMinuteBreak;
   Test_AGapCountsUpToTheBreak;
   Test_OnlyARRLContestsOfferTheARRLLogPortal;
   Test_OnlyNamedContestsAddCabrilloOverlays;
   Test_OnlyNamedContestsStateCabrilloStationCategories;
   Test_TheOverlayIsAContestSetting;
   Test_OverlayListComposition;
   Test_CategoryAssistedChoosesTheOpeningWindow;
end;

end.
