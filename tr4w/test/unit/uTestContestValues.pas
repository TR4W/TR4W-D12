(* THE CONTEST VALUES WINDOW'S RULES (uContestValues; plan
  docs/CONTEST_VALUES_WINDOW_PLAN.md 2.4, 2.5 and stage 4, 2026-12-03). The
  form renders these; these pin:
    takes effect   the static per-fact table (state, zones, grid: set-up at
                   the next open; a value the contest asks for: CW messages
                   at the next open; else the next contact)
    logged         one value, several values with counts, none, and the
                   rows that are not ours apart
    old filter     the default is the value the contest sent before,
                   compared as the column stores it (a zone '05' is 5)
    drop-downs     precedence letters and current sections only
    refusals       a station value by the Station page's rule; an operator
                   by Login's tiers and the column's width
    correctable    never the park or the license year; never to a blank
    categories     the stated CATEGORY-* words *)
unit uTestContestValues;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework,
   VC;                  (* ContestType, TContestHandle, TR4W_LOG_FILENAME *)

type
   TContestValuesTests = class(TTestCase)
   protected
      procedure Test_TakesEffectIsAStaticPerFactTable;
      procedure Test_TheLoggedContactsColumn;
      procedure Test_TheDefaultOldValueIsWhatTheContestSentBefore;
      procedure Test_DropDownsOnlyWhereTheChoicesAreKnown;
      procedure Test_RefusedValuesAndOperatorCalls;
      procedure Test_WhichRowsMayBeCorrected;
      procedure Test_TheCategoryLine;
      procedure Test_TheParksHaveNoStationValue;
      procedure Test_TheWindowChecksTheParksAgainstTheState;
   public
      procedure RunAllTests; override;
   end;

   (* AN EMPTY LOG OF A CONTEST in a temporary folder, open while this lives; the
     contest, the log's name and the station's state are put back after it. Used
     by uTestParkPicker too. *)
   TScratchLog = class
   private
      FContest: TContestHandle;
      FLog, FState, FDir: string;
      FSilent: boolean;
   public
      constructor Create(aContest: ContestType);
      destructor Destroy; override;
   end;

implementation

uses
   Classes, SysUtils,
   uSettingsModel,
   uCFG,                (* registers the settings' value checks *)
   uStationFactRecord,
   uLogRepository,
   uAppStrings,
   utils_text,          (* UnicodeFormat *)
   Forms,
   Graphics,            (* clInfoBk *)
   StdCtrls,            (* cbGrayed *)
   uContestRegistry,    (* ContestHandleOf *)
   PostUnit,            (* Contest *)
   uLogStore,           (* LogStoreClose *)
   uPOTAActivation,     (* ParkStateConflict *)
   uTestPOTAParkChoice, (* LoadTestParks *)
   uContestValuesForm,
   uContestValues;

constructor TScratchLog.Create(aContest: ContestType);
begin
   inherited Create;
   FContest := Contest;
   FLog     := CharBufferText(TR4W_LOG_FILENAME);
   FState   := Settings.My.State;
   FSilent  := tSilentExport;
   LogStoreClose;
   FDir := IncludeTrailingPathDelimiter(GetTempDir) + 'tr4w_values_' + IntToStr(GetProcessID);
   ForceDirectories(FDir);
   SetCharBuffer(TR4W_LOG_FILENAME, IncludeTrailingPathDelimiter(FDir) + 'values.trw');
   tSilentExport := True;
   Contest := ContestHandleOf(aContest);
end;

destructor TScratchLog.Destroy;
var
   db: string;
begin
   LogStoreClose;
   Settings.My.ClearContestOverride(sfPark);
   Settings.My.ClearContestOverride(sfState);
   Settings.My.State := FState;
   Contest := FContest;
   tSilentExport := FSilent;
   SetCharBuffer(TR4W_LOG_FILENAME, FLog);
   db := IncludeTrailingPathDelimiter(FDir) + 'values.db';
   DeleteFile(db);
   DeleteFile(db + '-wal');
   DeleteFile(db + '-shm');
   RemoveDir(FDir);
   inherited Destroy;
end;

function FactKey(aFact: TStationFact): TLoggedValueKey;
begin
   Result.IsOperator := False;
   Result.Fact := aFact;
end;

function OperatorKey: TLoggedValueKey;
begin
   Result.IsOperator := True;
   Result.Fact := Low(TStationFact);
end;

procedure TContestValuesTests.Test_TakesEffectIsAStaticPerFactTable;
var
   fact: TStationFact;
begin
   BeginTest('contest values: when a change takes effect, per fact');
   for fact in [sfState, sfZone, sfItuZone, sfGrid] do
      begin
      CheckTrue(StationFactLiveness(False, fact) = vlSetupAtOpen,
                StationFactCommand(fact) + ': read by the contest''s set-up');
      CheckTrue(StationFactLiveness(True, fact) = vlSetupAtOpen,
                StationFactCommand(fact) + ': set-up whether asked or not');
      end;
   CheckTrue(StationFactLiveness(True, sfPrec) = vlMessagesAtOpen,
             'an asked-for precedence is in the CW messages built at open');
   CheckTrue(StationFactLiveness(False, sfPrec) = vlNextContact,
             'a precedence the contest does not use only reaches the next QSO');
   CheckTrue(StationFactLiveness(True, sfName) = vlMessagesAtOpen, 'name in the messages');
   CheckFalse(LivenessText(vlNextContact) = LivenessText(vlMessagesAtOpen),
              'the three words differ');
   CheckFalse(LivenessText(vlMessagesAtOpen) = LivenessText(vlSetupAtOpen),
              'the three words differ');
end;

procedure TContestValuesTests.Test_TheLoggedContactsColumn;
var
   t: TLoggedValueTally;
   text: string;
begin
   BeginTest('contest values: the Logged contacts column');
   CheckEquals('', LoggedValuesText(nil), 'an unreadable log says nothing');
   t := TLoggedValueTally.Create;
   try
      CheckEquals(SContestValuesLoggedNone, LoggedValuesText(t), 'no contacts');
      t.Add('FL');
      t.Add('FL');
      CheckEquals('FL', LoggedValuesText(t), 'all agree: the one value');
      t.Add('GA');
      t.Add('');
      text := LoggedValuesText(t);
      CheckTrue(Pos('FL 2', text) > 0, 'several values: FL with its count -- ' + text);
      CheckTrue(Pos('GA 1', text) > 0, 'several values: GA with its count -- ' + text);
      CheckTrue(Pos(SContestValuesValueNone + ' 1', text) > 0,
                'a NULL value is "(none)" -- ' + text);
      t.NotCaptured := 3;
      t.NotOurs := 2;
      text := LoggedValuesText(t);
      CheckTrue(Pos(UnicodeFormat(SContestValuesNotRecorded, [3]), text) > 0,
                'never-recorded rows apart -- ' + text);
      CheckTrue(Pos(UnicodeFormat(SContestValuesOtherStations, [2]), text) > 0,
                'other stations'' rows apart -- ' + text);
   finally
      t.Free;
   end;
end;

procedure TContestValuesTests.Test_TheDefaultOldValueIsWhatTheContestSentBefore;
var
   t: TLoggedValueTally;
begin
   BeginTest('contest values: the default old-value filter (Q7)');
   CheckEquals('5', string(StoredTextOf(FactKey(sfZone), '05')),
               'a zone is stored as its number');
   CheckEquals('U', string(StoredTextOf(FactKey(sfPrec), ' U ')), 'text trimmed');
   CheckEquals('', string(StoredTextOf(FactKey(sfZone), '')), 'no zone is none');
   t := TLoggedValueTally.Create;
   try
      t.Add('4');
      t.Add('5');
      CheckEquals(1, DefaultOldFilterIndex(t, FactKey(sfZone), '05'),
                  'the zone the contest sent, matched as the column stores it');
      CheckEquals(-1, DefaultOldFilterIndex(t, FactKey(sfZone), '14'),
                  'no logged contact holds it');
      CheckEquals(-1, DefaultOldFilterIndex(nil, FactKey(sfZone), '5'), 'no tally');
   finally
      t.Free;
   end;
   t := TLoggedValueTally.Create;
   try
      t.Add('NY4I');
      t.Add('W1AW');
      CheckEquals(1, DefaultOldFilterIndex(t, OperatorKey, 'W1AW'),
                  'the operator logged in before the edit');
   finally
      t.Free;
   end;
end;

procedure TContestValuesTests.Test_DropDownsOnlyWhereTheChoicesAreKnown;
var
   list: TStringList;
begin
   BeginTest('contest values: drop-downs where the choices are known (#401)');
   list := TStringList.Create;
   try
      StationFactChoices(sfPrec, list);
      CheckEquals(6, list.Count, 'the six precedence letters');
      CheckTrue(list.IndexOf('U') >= 0, 'U is a precedence');
      StationFactChoices(sfSection, list);
      CheckTrue(list.IndexOf('NFL') >= 0, 'a current section');
      CheckTrue(list.IndexOf('DX') >= 0, 'DX, as the Station page accepts');
      CheckTrue(list.IndexOf('GTA') < 0, 'a section ADIF deleted is not offered');
      StationFactChoices(sfState, list);
      CheckEquals(0, list.Count, 'MY STATE is typed: a contest may send a county there');
      StationFactChoices(sfCheck, list);
      CheckEquals(0, list.Count, 'MY CHECK is typed');
   finally
      list.Free;
   end;
end;

procedure TContestValuesTests.Test_RefusedValuesAndOperatorCalls;
begin
   BeginTest('contest values: refused values and operator calls');
   CheckEquals('', ContestValueProblem(nil, sfCheck, ''), 'a blank follows the station');
   CheckEquals('', ContestValueProblem(nil, sfCheck, '80'), 'two digits');
   CheckFalse(ContestValueProblem(nil, sfCheck, '8') = '', 'one digit is refused');
   CheckFalse(ContestValueProblem(nil, sfPrec, 'X') = '', 'X is no precedence');
   CheckEquals('', OperatorCallProblem('ny4i'), 'a good US call, any case');
   CheckEquals('', OperatorCallProblem('DL1ABC'), 'a good non-US call');
   CheckFalse(OperatorCallProblem('') = '', 'an operator is never none');
   CheckFalse(OperatorCallProblem('NOT A CALL') = '', 'not a callsign');
   CheckFalse(OperatorCallProblem('VE3ABCDEFGH') = '', 'wider than the operator column');
end;

procedure TContestValuesTests.Test_WhichRowsMayBeCorrected;
begin
   BeginTest('contest values: which rows may be corrected on logged contacts');
   CheckTrue(RowIsCorrectable(OperatorKey), 'Operator');
   CheckTrue(RowIsCorrectable(FactKey(sfPrec)), 'precedence');
   CheckTrue(RowIsCorrectable(FactKey(sfZone)), 'the zone (in the bulk whitelist)');
   CheckFalse(RowIsCorrectable(FactKey(sfPark)), 'never the park');
   CheckFalse(RowIsCorrectable(FactKey(sfLicenseYear)), 'never the license year');
   CheckTrue(CorrectionOffered(FactKey(sfPrec), 'U'), 'to a stated value');
   CheckFalse(CorrectionOffered(FactKey(sfPrec), '  '), 'never to a blank');
   CheckFalse(CorrectionOffered(FactKey(sfPark), 'K-1234'), 'not the park, whatever the value');
end;

procedure TContestValuesTests.Test_TheCategoryLine;
var
   s: TR4WSettings;
begin
   BeginTest('contest values: the stated categories line');
   CheckEquals('', StatedCategoriesText(nil), 'no settings');
   s := TR4WSettings.Create;
   try
      s.Contest.CategoryPower := Low(tCategoryPower);
      CheckTrue(Pos(tCategoryPowerSA[Low(tCategoryPower)], StatedCategoriesText(s)) > 0,
                'a stated power category is listed');
      s.Contest.CategoryPower := High(tCategoryPower);
      CheckTrue(Pos(tCategoryPowerSA[Low(tCategoryPower)], StatedCategoriesText(s)) = 0,
                'an unset one is not');
   finally
      s.Free;
   end;
end;

(* ISSUE 512: the parks are the log's, so the row neither follows a station nor
  says it does. *)
procedure TContestValuesTests.Test_TheParksHaveNoStationValue;
var
   s: TR4WSettings;
begin
   BeginTest('contest values: the parks have no station value');
   s := TR4WSettings.Create;
   try
      s.My.Park := 'US-0001';
      CheckEquals('', StationDefaultText(s, sfPark), 'no station default');
      CheckEquals(SContestValuesValueNone, ContestValueSourceText(s, sfPark), 'none stated');
      s.TryOverrideForContest('MY PARK', 'US-1234');
      CheckEquals(SContestValuesSourceStated, ContestValueSourceText(s, sfPark), 'stated');
      s.TryOverrideForContest('MY PARK', '');
      CheckEquals(SContestValuesValueNone, ContestValueSourceText(s, sfPark),
                  'an empty statement is none');
   finally
      s.Free;
   end;
   CheckEquals('US-1234,US-0100', ContestValueToState(sfPark, ' us-1234, US-0100 '),
               'stated in New Contest''s form');
   CheckEquals('U', ContestValueToState(sfPrec, ' U '), 'any other value as typed');
end;

(* The real window over a scratch POTA log. *)
procedure TContestValuesTests.Test_TheWindowChecksTheParksAgainstTheState;
const
   COL_SENDS  = 1;
   COL_FOLLOW = 2;
var
   picture: TBitmap;
   form: TfrmContestValues;
   log: TScratchLog;
   parks, state: integer;

   function RowNamed(aFact: TStationFact): integer;
   var
      r: integer;
   begin
      Result := -1;
      for r := form.grdValues.FixedRows to form.grdValues.RowCount - 1 do
         begin
         if UTF8Decode(form.grdValues.Cells[0, r]) = StationFactCaption(aFact) then
            begin
            Result := r;
            end;
         end;
   end;

   procedure TypeIn(aRow: integer; const aText: string);
   begin
      form.grdValues.Cells[COL_SENDS, aRow] := UTF8Encode(aText);
      form.grdValuesSetEditText(form.grdValues, COL_SENDS, aRow, UTF8Encode(aText));
   end;

   function Problem: string;
   begin
      Result := UTF8Decode(form.lblProblem.Caption);
   end;

begin
   BeginTest('contest values: the window refuses a park that is not in the state');
   Application.Initialize;
   LoadTestParks;
   form := nil;
   log := TScratchLog.Create(POTA);
   try
      Settings.My.State := 'FL';
      Settings.TryOverrideForContest('MY PARK', 'US-1234');
      Settings.TryOverrideForContest('MY STATE', 'FL');

      form := TfrmContestValues.Create(nil);
      form.Prepare(cvoValues);
      parks := RowNamed(sfPark);
      state := RowNamed(sfState);
      CheckTrue(parks > 0, 'a POTA log has a Park row');
      CheckTrue(state > 0, 'and a state row');
      if (parks > 0) and (state > 0) then
         begin
         CheckEquals('US-1234', string(form.grdValues.Cells[COL_SENDS, parks]), 'the log''s park');
         CheckEquals('', string(form.grdValues.Cells[COL_FOLLOW, parks]), 'with nothing to follow');
         picture := nil;
         form.grdValuesUserCheckboxBitmap(form.grdValues, COL_FOLLOW, parks, cbGrayed, picture);
         CheckTrue((picture <> nil) and (picture.Width = 0), 'and no check box is drawn there');
         picture := nil;
         form.grdValuesUserCheckboxBitmap(form.grdValues, COL_FOLLOW, form.grdValues.RowCount - 1,
                                          cbGrayed, picture);
         CheckTrue((picture <> nil) and (picture.Width = 0), 'nor on the last row, the operator''s');
         picture := nil;
         form.grdValuesUserCheckboxBitmap(form.grdValues, COL_FOLLOW, state, cbUnchecked, picture);
         CheckTrue(picture = nil, 'the state row keeps its own');
         picture := nil;
         form.grdValuesUserCheckboxBitmap(form.grdValues, COL_FOLLOW, 0, cbGrayed, picture);
         CheckTrue(picture = nil, 'the header draws as ever');

         TypeIn(parks, 'US-1234,US-0100');
         CheckTrue(Pos(ParkStateConflict('US-0100', 'FL'), Problem) > 0,
                   'a Tennessee park, in FL, is refused: ' + Problem);
         CheckEquals('', string(form.grdValues.Cells[COL_FOLLOW, parks]), 'still nothing to follow');
         CheckEquals(clRed, form.lblProblem.Font.Color, 'in red');
         TypeIn(parks, 'US-1234,IS-2710');
         CheckTrue(Pos('IS-2710', Problem) > 0, 'a park the list does not hold is named: ' + Problem);
         CheckFalse(Pos('US-1234', Problem) > 0, 'and the listed one is not');
         CheckEquals(clInfoBk, form.lblProblem.Color, 'as a caution');
         CheckEquals(clInfoText, form.lblProblem.Font.Color, 'not in red');
         TypeIn(parks, 'US-0100');
         TypeIn(state, 'TN');
         CheckEquals('', Problem, 'the state corrected clears it');
         TypeIn(state, '');
         CheckTrue(Problem <> '', 'a blank state follows the station''s FL, and is refused');
         TypeIn(parks, 'abcdedf');
         CheckTrue(Pos(SStationFieldPark, Problem) > 0, 'a park that is none says so: ' + Problem);
         TypeIn(parks, '');
         CheckEquals('', Problem, 'no park is a hunter''s log');
         end;
   finally
      form.Free;
      log.Free;
   end;
end;

procedure TContestValuesTests.RunAllTests;
begin
   Test_TakesEffectIsAStaticPerFactTable;
   Test_TheLoggedContactsColumn;
   Test_TheDefaultOldValueIsWhatTheContestSentBefore;
   Test_DropDownsOnlyWhereTheChoicesAreKnown;
   Test_RefusedValuesAndOperatorCalls;
   Test_WhichRowsMayBeCorrected;
   Test_TheCategoryLine;
   Test_TheParksHaveNoStationValue;
   Test_TheWindowChecksTheParksAgainstTheState;
end;

end.
