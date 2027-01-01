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

(* THE RULES OF THE "THIS CONTEST'S VALUES" WINDOW, as data -- plan
  docs/CONTEST_VALUES_WINDOW_PLAN.md 2.1, 2.4, 2.5 and stage 4 (2026-12-03).

  uContestValuesForm renders these answers and calls the engine; every
  decision it would otherwise make lives here, with no form and no log
  write, so it is unit tested (uTestContestValues):
    - what each column says (source, station default, logged contacts,
      when a change takes effect);
    - which values have a drop-down and what it offers;
    - whether a typed value is refused, and why;
    - which old value the correction narrows to by default;
    - whether a row may be corrected on logged contacts at all.

  The rows themselves are uStationFactChange.ContestValueRows plus Operator;
  the engine is uLogStore's (LogStorePlanLoggedValues and friends). This unit
  adds no second list of facts and no second engine. *)
unit uContestValues;

{$I tr4w.inc}

interface

uses
   Classes,
   uSettingsModel,      (* TR4WSettings, TStationFact *)
   uContestBase,        (* TContestBase *)
   uStationFactRecord,  (* TLoggedValueKey, the bulk whitelist *)
   uLogRepository;      (* TLoggedValueTally *)

type
   (* WHEN A CHANGED VALUE REACHES WHAT TR4W SENDS (plan 3, stage 4).
        vlNextContact          the next QSO captures it, and nothing else
                               reads it earlier
        vlMessagesAtOpen       the next QSO, unless the contest built its
                               exchange from it as it opened: then the old
                               value is sent AND recorded until the next start
                               (uOpenLogExchange, issue 592)
        vlSetupAtOpen          as above, and the contest's set-up read it
                               too (CurrentStation / DescribeSession: the
                               zone mode, host-area membership, SentMyState,
                               distance scoring) -- so scoring context moves
                               at the next open *)
   TValueLiveness = (vlNextContact, vlMessagesAtOpen, vlSetupAtOpen);

(* WHEN A CHANGE OF aFact TAKES EFFECT. aUsedByContest is
  ContestUsesStationFact for the open contest: a value the contest's prompts
  ask for is assumed to be in its CW exchange messages. A STATIC TABLE,
  sampled from the readers of Settings.My.Resolved* (plan 3), NOT walked per
  contest class: state, both zones and the grid are read by the contest's
  set-up; every other value only by the messages and the QSO capture. *)
function StationFactLiveness(aUsedByContest: boolean; aFact: TStationFact): TValueLiveness;
function LivenessText(aLiveness: TValueLiveness): string;

(* THE SAME FOR aContest. A value it offers without asking for it at New Contest
  (TContestBase.FactsOfferedUnasked) is in no message it writes, and is sent
  through {EXCHANGE}, which reads it as it is keyed. *)
function ContestFactLiveness(aContest: TContestBase; aFact: TStationFact): TValueLiveness;

(* THE SOURCE COLUMN for a fact (uStationFactChange.ContestValueSource in
  words), and for the Operator row. *)
function ContestValueSourceText(aSettings: TR4WSettings; aFact: TStationFact): string;
function OperatorSourceText: string;

(* THE STATION DEFAULT COLUMN: the station's value, and for MY ZONE worked out
  from MY CALL (not typed) it says so (plan risk 2), so it does not read as a
  stated default. Both zones are the station's, whichever the contest counts
  (uStationZones, issue 530). *)
function StationDefaultText(aSettings: TR4WSettings; aFact: TStationFact): string;

(* A VALUE AS THE LOG COLUMN STORES IT, in words: the UTF-8 decoded, '' as
  SContestValuesValueNone. *)
function LoggedValueText(const aStored: AnsiString): string;

(* THE LOGGED CONTACTS COLUMN from a tally: the one value when all agree, else
  "several values (FL 120, GA 3)"; never-recorded rows and other stations'
  rows apart. nil (the log could not be read) is ''. *)
function LoggedValuesText(aTally: TLoggedValueTally): string;

(* A VALUE AS THE COLUMN STORES IT -- what an old-value filter must hold to
  match: a zone's decimal digits without leading zeros (the column is an
  integer), anything else trimmed and UTF8Encoded. *)
function StoredTextOf(aKey: TLoggedValueKey; const aValue: string): AnsiString;

(* THE DEFAULT OLD-VALUE FILTER (ruling Q7): the tally's value that equals
  what this contest sent before the edit (aSentBefore, as Resolved gave it),
  compared as the column stores it -- or -1 when no logged contact holds it.
  An index into aTally.Values. *)
function DefaultOldFilterIndex(aTally: TLoggedValueTally; aKey: TLoggedValueKey;
                               const aSentBefore: string): integer;

(* THE FIRST LOGGED VALUE THAT IS NOT aNewValue, or -1: what there is to correct when
  the contest sends aNewValue already. *)
function OtherLoggedValueIndex(aTally: TLoggedValueTally; aKey: TLoggedValueKey;
                               const aNewValue: string): integer;

(* THE DROP-DOWN FOR A FACT, where the choices are known (#401): MY PREC's
  letters and MY SECTION's current sections (plus DX). Every other fact --
  MY STATE included, because some contests send a county there -- is typed
  text, and aList is left empty. aList is cleared first. *)
procedure StationFactChoices(aFact: TStationFact; aList: TStrings);

(* WHY A TYPED VALUE IS REFUSED, or ''. A fact: the Station page's rule
  (uStationFieldCheck.StationFieldProblem), then the open contest's narrower
  one (aContest.StationFactProblem; nil skips it). A blank is accepted (it
  states nothing; the row then follows the station on OK). *)
function ContestValueProblem(aContest: TContestBase; aFact: TStationFact;
                             const aText: string): string;

(* DOES THIS CONTEST ASK AN OPERATOR FOR A LIST OF PARKS, and for the state they
  are in? The two steps as the contest words them for New Contest (nitParkList,
  nitParkState), so the park picker of this window reads the same (issue 524).
  aState.InputType is nitAny for a contest that asks for no state. *)
function ParkPromptsOf(aContest: TContestBase; out aParks, aState: TNewContestPrompt): boolean;

(* A TYPED VALUE AS THE CONTEST STATES IT: trimmed, and a park list in the form
  New Contest stores ('us-1234, US-0100' is 'US-1234,US-0100'), so a contact
  and its ADIF read the same whichever window the parks came from. *)
function ContestValueToState(aFact: TStationFact; const aText: string): string;

(* WHY A TYPED OPERATOR CALL IS REFUSED, or '' -- Login's two tiers (a US
  prefix is held to the US form; anything else need only be a good call),
  and the column's width. A blank is refused: an operator is never none. *)
function OperatorCallProblem(const aText: string): string;

(* MAY LOGGED CONTACTS BE CORRECTED FOR THIS ROW? Operator, and the facts on
  uStationFactRecord.STATION_FACT_BULK_CORRECTABLE -- never the park or the
  license year (plan 2.4). And only to a stated value: a correction's new
  text is never '' (TStationValueCorrectionPlan.NewText). *)
function RowIsCorrectable(aKey: TLoggedValueKey): boolean;
function CorrectionOffered(aKey: TLoggedValueKey; const aNewValue: string): boolean;

(* THE "ONLY CONTACTS HOLDING" CHOICES, as LCL text in aList (cleared
  first): SContestValuesEveryContact first for a fact -- never for Operator
  (ruling Q8: a multi-op log is never flattened) -- then each value the
  tally holds, in its order (LoggedValueText). *)
procedure LoggedValueFilterChoices(aKey: TLoggedValueKey; aTally: TLoggedValueTally;
                                   aList: TStrings);

(* WHICH FILTER A CHOSEN TEXT NAMES: every contact (aFilterOn False; a fact
  only) or one of the tally's values (aFilterOn True, aOldText as the column
  stores it). False when the text names neither. *)
function LoggedValueFilterOf(aKey: TLoggedValueKey; aTally: TLoggedValueTally;
                             const aChoice: string; out aFilterOn: boolean;
                             out aOldText: AnsiString): boolean;

(* THE CATEGORY LINE under the grid: each stated CATEGORY-* (Cabrillo
  spelling) of aSettings.Contest, joined by ', '; '' when none is stated. *)
function StatedCategoriesText(aSettings: TR4WSettings): string;

implementation

uses
   uStationZones,       (* StationValueShown -- the station's own zones *)
   SysUtils,
   utils_text,          (* UnicodeFormat *)
   uAppStrings,
   uStationFactChange,  (* ContestValueSource *)
   uStationFieldCheck,  (* StationFieldProblem, PRECEDENCE_LETTERS *)
   uPOTAReference,      (* IsPOTAParkList, NormalizedPOTAParkList *)
   uARRLSections,       (* CurrentARRLSection *)
   uCallSignRoutines;   (* IsAUSPrefix, IsAGoodUSCall, IsAGoodCall *)

function StationFactLiveness(aUsedByContest: boolean; aFact: TStationFact): TValueLiveness;
begin
   (* See the declaration. *)
   if aFact in [sfState, sfZone, sfItuZone, sfGrid] then
      begin
      Result := vlSetupAtOpen;
      end
   else if aUsedByContest then
      begin
      Result := vlMessagesAtOpen;
      end
   else
      begin
      Result := vlNextContact;
      end;
end;

function ContestFactLiveness(aContest: TContestBase; aFact: TStationFact): TValueLiveness;
begin
   if (aContest <> nil) and (aFact in aContest.FactsOfferedUnasked) then
      begin
      Result := vlNextContact;
      end
   else
      begin
      Result := StationFactLiveness(ContestUsesStationFact(aContest, aFact), aFact);
      end;
end;

function LivenessText(aLiveness: TValueLiveness): string;
begin
   case aLiveness of
      vlMessagesAtOpen:
         begin
         Result := SContestValuesMessagesAtOpen;
         end;
      vlSetupAtOpen:
         begin
         Result := SContestValuesSetupAtOpen;
         end;
      else
         begin
         Result := SContestValuesNextContact;
         end;
   end;
end;

function ContestValueSourceText(aSettings: TR4WSettings; aFact: TStationFact): string;
begin
   if not StationHoldsFact(aFact) then
      begin
      (* THE CONTEST'S, OR NONE: there is no station value to follow or to
        match (issue 512). *)
      Result := SContestValuesValueNone;
      if (aSettings <> nil) and
         (Trim(aSettings.My.ContestOverride(aFact)) <> '') then
         begin
         Result := SContestValuesSourceStated;
         end;
      Exit;
      end;
   case ContestValueSource(aSettings, aFact) of
      cvsStated:
         begin
         Result := SContestValuesSourceStated;
         end;
      cvsStatedSameAsStation:
         begin
         Result := SContestValuesSourceSame;
         end;
      else
         begin
         Result := SContestValuesSourceFollows;
         end;
   end;
end;

function OperatorSourceText: string;
begin
   Result := SContestValuesSourceOperator;
end;

function StationDefaultText(aSettings: TR4WSettings; aFact: TStationFact): string;
var
   stated: boolean;
begin
   Result := '';
   if aSettings = nil then
      begin
      Exit;
      end;
   Result := StationValueShown(aSettings, aFact, stated);
   if (not stated) and (Trim(Result) <> '') then
      begin
      Result := UnicodeFormat(SContestValuesFromMyCall, [Result]);
      end;
end;

function LoggedValueText(const aStored: AnsiString): string;
begin
   if aStored = '' then
      begin
      Result := SContestValuesValueNone;
      end
   else
      begin
      Result := UTF8Decode(aStored);
      end;
end;

function LoggedValuesText(aTally: TLoggedValueTally): string;
var
   i: integer;
   list: string;
   apart: string;
begin
   Result := '';
   if aTally = nil then
      begin
      Exit;
      end;

   if aTally.Count = 0 then
      begin
      Result := SContestValuesLoggedNone;
      end
   else if aTally.Count = 1 then
      begin
      Result := LoggedValueText(aTally.Values[0]);
      end
   else
      begin
      list := '';
      for i := 0 to aTally.Count - 1 do
         begin
         if list <> '' then
            begin
            list := list + ', ';
            end;
         list := list + UnicodeFormat(SContestValuesValueCount,
                                      [LoggedValueText(aTally.Values[i]), aTally.Counts[i]]);
         end;
      Result := UnicodeFormat(SContestValuesSeveral, [list]);
      end;

   (* The rows that are not ours to count, apart (plan 2.4). *)
   apart := '';
   if aTally.NotCaptured > 0 then
      begin
      apart := UnicodeFormat(SContestValuesNotRecorded, [aTally.NotCaptured]);
      end;
   if aTally.NotOurs > 0 then
      begin
      if apart <> '' then
         begin
         apart := apart + ', ';
         end;
      apart := apart + UnicodeFormat(SContestValuesOtherStations, [aTally.NotOurs]);
      end;
   if apart <> '' then
      begin
      Result := Result + '; ' + apart;
      end;
end;

function StoredTextOf(aKey: TLoggedValueKey; const aValue: string): AnsiString;
var
   text: string;
   zone: Longint;
   code: integer;
begin
   text := Trim(aValue);
   if (not aKey.IsOperator) and (aKey.Fact in [sfZone, sfItuZone]) and (text <> '') then
      begin
      (* An integer column: '05' is stored as 5. A value that is no number
         cannot match a stored zone, so it is kept as typed. *)
      zone := -1;
      ValChecked(text, zone, code);
      if (code = 0) and (zone >= 0) then
         begin
         Result := AnsiString(IntToStr(zone));
         Exit;
         end;
      end;
   Result := UTF8Encode(text);
end;

function DefaultOldFilterIndex(aTally: TLoggedValueTally; aKey: TLoggedValueKey;
                               const aSentBefore: string): integer;
var
   i: integer;
   wanted: AnsiString;
begin
   Result := -1;
   if aTally = nil then
      begin
      Exit;
      end;
   wanted := StoredTextOf(aKey, aSentBefore);
   for i := 0 to aTally.Count - 1 do
      begin
      if aTally.Values[i] = wanted then
         begin
         Result := i;
         Exit;
         end;
      end;
end;

function OtherLoggedValueIndex(aTally: TLoggedValueTally; aKey: TLoggedValueKey;
                               const aNewValue: string): integer;
var
   i: integer;
begin
   Result := -1;
   if aTally = nil then
      begin
      Exit;
      end;
   for i := 0 to aTally.Count - 1 do
      begin
      if aTally.Values[i] <> StoredTextOf(aKey, aNewValue) then
         begin
         Result := i;
         Exit;
         end;
      end;
end;

procedure StationFactChoices(aFact: TStationFact; aList: TStrings);
var
   i: integer;
begin
   if aList = nil then
      begin
      Exit;
      end;
   aList.Clear;
   case aFact of
      sfPrec:
         begin
         for i := 1 to Length(PRECEDENCE_LETTERS) do
            begin
            aList.Add(LclText(Copy(PRECEDENCE_LETTERS, i, 1)));
            end;
         end;
      sfSection:
         begin
         for i := 0 to CurrentARRLSectionCount - 1 do
            begin
            aList.Add(LclText(CurrentARRLSection(i)));
            end;
         (* What a station outside the US and Canada sends in Field Day;
            StationFieldProblem accepts it. *)
         aList.Add(LclText('DX'));
         end;
   end;
end;

function ContestValueProblem(aContest: TContestBase; aFact: TStationFact;
                             const aText: string): string;
var
   text: string;
begin
   text := Trim(aText);
   Result := '';
   if text = '' then
      begin
      Exit;
      end;
   Result := StationFieldProblem(StationFactCommand(aFact), text);
   if (Result = '') and (aContest <> nil) then
      begin
      Result := aContest.StationFactProblem(aFact, text);
      end;
end;

function ParkPromptsOf(aContest: TContestBase; out aParks, aState: TNewContestPrompt): boolean;
var
   prompts: TNewContestPrompts;
   i: integer;
begin
   Result := False;
   aParks := Default(TNewContestPrompt);
   aState := Default(TNewContestPrompt);
   if aContest = nil then
      begin
      Exit;
      end;
   prompts := TNewContestPrompts.Create;
   try
      aContest.DescribeNewContestPrompts(prompts);
      for i := 0 to prompts.InsideCount - 1 do
         begin
         if prompts.Inside(i).InputType = nitParkList then
            begin
            aParks := prompts.Inside(i);
            Result := True;
            end
         else if prompts.Inside(i).InputType = nitParkState then
            begin
            aState := prompts.Inside(i);
            end;
         end;
   finally
      prompts.Free;
   end;
end;

function ContestValueToState(aFact: TStationFact; const aText: string): string;
begin
   Result := Trim(aText);
   if (aFact = sfPark) and IsPOTAParkList(Result) then
      begin
      Result := UpperCase(NormalizedPOTAParkList(Result));
      end;
end;

function OperatorCallProblem(const aText: string): string;
var
   call: string;
   accepted: boolean;
begin
   Result := '';
   call := UpperCase(Trim(aText));
   if (call = '') or (Length(UTF8Encode(call)) > OPERATOR_CALL_MAX_BYTES) then
      begin
      Result := SContestValuesOperatorProblem;
      Exit;
      end;
   (* Login's two tiers (MainUnit.ApplyOperatorLogin asks the same). *)
   if IsAUSPrefix(call) then
      begin
      accepted := IsAGoodUSCall(call);
      end
   else
      begin
      accepted := IsAGoodCall(call);
      end;
   if not accepted then
      begin
      Result := SContestValuesOperatorProblem;
      end;
end;

function RowIsCorrectable(aKey: TLoggedValueKey): boolean;
begin
   Result := aKey.IsOperator or STATION_FACT_BULK_CORRECTABLE[aKey.Fact];
end;

function CorrectionOffered(aKey: TLoggedValueKey; const aNewValue: string): boolean;
begin
   Result := RowIsCorrectable(aKey) and (Trim(aNewValue) <> '');
end;

procedure LoggedValueFilterChoices(aKey: TLoggedValueKey; aTally: TLoggedValueTally;
                                   aList: TStrings);
var
   i: integer;
begin
   if aList = nil then
      begin
      Exit;
      end;
   aList.Clear;
   if not aKey.IsOperator then
      begin
      aList.Add(LclText(SContestValuesEveryContact));
      end;
   if aTally <> nil then
      begin
      for i := 0 to aTally.Count - 1 do
         begin
         aList.Add(LclText(LoggedValueText(aTally.Values[i])));
         end;
      end;
end;

function LoggedValueFilterOf(aKey: TLoggedValueKey; aTally: TLoggedValueTally;
                             const aChoice: string; out aFilterOn: boolean;
                             out aOldText: AnsiString): boolean;
var
   i: integer;
   choice: string;
begin
   aFilterOn := False;
   aOldText := '';
   choice := Trim(aChoice);
   Result := (not aKey.IsOperator) and (choice = SContestValuesEveryContact);
   if Result or (aTally = nil) then
      begin
      Exit;
      end;
   for i := 0 to aTally.Count - 1 do
      begin
      if choice = LoggedValueText(aTally.Values[i]) then
         begin
         aFilterOn := True;
         aOldText := aTally.Values[i];
         Result := True;
         Exit;
         end;
      end;
end;

function StatedCategoriesText(aSettings: TR4WSettings): string;
var
   words: string;

   procedure AddWord(const aWord: string);
   begin
      if aWord = '' then
         begin
         Exit;
         end;
      if words <> '' then
         begin
         words := words + ', ';
         end;
      words := words + aWord;
   end;

begin
   Result := '';
   words := '';
   if aSettings = nil then
      begin
      Exit;
      end;
   AddWord(tCategoryOperatorSA[aSettings.Contest.CategoryOperator]);
   AddWord(tCategoryAssistedSA[aSettings.Contest.CategoryAssisted]);
   AddWord(tCategoryBandSA[aSettings.Contest.CategoryBand]);
   AddWord(tCategoryModeSA[aSettings.Contest.CategoryMode]);
   AddWord(tCategoryPowerSA[aSettings.Contest.CategoryPower]);
   AddWord(tCategoryTransmitterSA[aSettings.Contest.CategoryTransmitter]);
   AddWord(Trim(aSettings.Contest.CategoryStation));
   AddWord(Trim(aSettings.Contest.CategoryOverlay));
   Result := words;
end;

end.
