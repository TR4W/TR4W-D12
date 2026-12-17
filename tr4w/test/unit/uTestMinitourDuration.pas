unit uTestMinitourDuration;

(* MINITOUR DURATION (issue 484).

  - The setting is 0 ("no minitour") or 5..60 minutes: the vocabulary refuses
    1..4, the type refuses 61, and Preferences offers exactly those values.
  - It is no longer read-only: an operator whose minitour contest has no class
    of its own can set it.
  - Its setter reports a change, which is what shows or hides the tour row
    while the program runs (uSettingsEffects -> MainUnit.ApplyMinitourSetting).
  - The row's arithmetic is D7's: the tour's minute is the UTC minute mod the
    duration, the bar is that fraction full, and minute 0 starts a tour.

  The window itself is not driven here: whether the row is SEEN is on
  BENCH_QUEUE. *)

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TMinitourDurationTests = class(TTestCase)
   protected
      procedure Test_TheDurationIsZeroOrFiveToSixty;
      procedure Test_TheVocabularyIsZeroThenFiveToSixty;
      procedure Test_TheSettingRefusesOneToFourAndSixtyOne;
      procedure Test_TheSettingIsNoLongerReadOnly;
      procedure Test_AChangeIsReportedOnlyWhenTheValueMoves;
      procedure Test_TheCallHistorySettingsReportAChange;
      procedure Test_ThePositionIsTheMinuteModTheDuration;
      procedure Test_TheBarIsThatFractionFull;
      procedure Test_TheMarqueeSweepsAcrossTheBar;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils,
   uSettingsModel,
   uSettingsRegistry,
   uSettingsDeclarations,
   uMinitour;

var
   (* What the settings object reported last, for the change test. *)
   GChangedPaths: string = '';

procedure CaptureChange(const aPath: string);
begin
   GChangedPaths := GChangedPaths + aPath + ';';
end;

procedure TMinitourDurationTests.Test_TheDurationIsZeroOrFiveToSixty;
begin
   BeginTest('Test_TheDurationIsZeroOrFiveToSixty');
   CheckTrue(MinitourDurationAllowed(0), '0 means no minitour');
   CheckTrue(MinitourDurationAllowed(5), '5 is the shortest tour');
   CheckTrue(MinitourDurationAllowed(10), '10, MINITEST''s');
   CheckTrue(MinitourDurationAllowed(60), '60 is the longest tour');
   CheckFalse(MinitourDurationAllowed(1), '1 is not a duration');
   CheckFalse(MinitourDurationAllowed(4), '4 is not a duration');
   CheckFalse(MinitourDurationAllowed(61), '61 is past the longest');
   CheckFalse(MinitourDurationAllowed(-1), 'negative');
   CheckTrue(MinitourRowShown(10), 'a duration shows the row');
   CheckFalse(MinitourRowShown(0), 'no minitour, no row');
end;

procedure TMinitourDurationTests.Test_TheVocabularyIsZeroThenFiveToSixty;
var
   values: TArray<string>;
   i: integer;
begin
   BeginTest('Test_TheVocabularyIsZeroThenFiveToSixty');
   values := MinitourDurationValues;
   CheckEquals(57, integer(Length(values)), '0 and the 56 values 5..60');
   if Length(values) <> 57 then
      begin
      Exit;
      end;
   CheckEquals('0', values[0], 'off first');
   CheckEquals('5', values[1], 'then 5');
   CheckEquals('60', values[56], '60 last');
   for i := 0 to High(values) do
      begin
      CheckTrue(MinitourDurationAllowed(StrToInt(values[i])),
                'offered value ' + values[i] + ' is allowed');
      end;

   (* AND PREFERENCES OFFERS THAT LIST, not the type's 0..60. *)
   values := Settings.AllowedValuesForCommand('MINITOUR DURATION');
   CheckEquals(57, integer(Length(values)), 'Preferences offers 0 and 5..60, not 0..60');
   if Length(values) = 57 then
      begin
      CheckEquals('5', values[1], 'the second offer is 5, not 1');
      end;
end;

procedure TMinitourDurationTests.Test_TheSettingRefusesOneToFourAndSixtyOne;
var
   s: TR4WSettings;
begin
   BeginTest('Test_TheSettingRefusesOneToFourAndSixtyOne');
   s := TR4WSettings.Create;
   try
      CheckTrue(s.TrySetByCommand('MINITOUR DURATION', '15'), '15 is taken');
      CheckEquals(15, s.Contest.MinitourDuration, '15 is held');

      CheckFalse(s.TrySetByCommand('MINITOUR DURATION', '4'), '4 is refused');
      CheckEquals(15, s.Contest.MinitourDuration, 'a refusal leaves 15');

      CheckFalse(s.TrySetByCommand('MINITOUR DURATION', '1'), '1 is refused');
      CheckFalse(s.TrySetByCommand('MINITOUR DURATION', '61'), '61 is refused');
      CheckEquals(15, s.Contest.MinitourDuration, 'still 15');

      CheckTrue(s.TrySetByCommand('MINITOUR DURATION', '5'), '5 is taken');
      CheckEquals(5, s.Contest.MinitourDuration, '5 is held');
      CheckTrue(s.TrySetByCommand('MINITOUR DURATION', '60'), '60 is taken');
      CheckEquals(60, s.Contest.MinitourDuration, '60 is held');
      CheckTrue(s.TrySetByCommand('MINITOUR DURATION', '0'), '0 turns it off');
      CheckEquals(0, s.Contest.MinitourDuration, '0 is held');
   finally
      s.Free;
   end;
end;

procedure TMinitourDurationTests.Test_TheSettingIsNoLongerReadOnly;
var
   setting: TSettingBase;
begin
   BeginTest('Test_TheSettingIsNoLongerReadOnly');
   DeclareAllSettings;
   setting := FindSetting('contest.minitourDuration');
   CheckTrue(setting <> nil, 'contest.minitourDuration is registered');
   if setting <> nil then
      begin
      CheckFalse(setting.ReadOnly,
                 'MINITOUR DURATION is the operator''s to set (issue 484)');
      end;
end;

procedure TMinitourDurationTests.Test_AChangeIsReportedOnlyWhenTheValueMoves;
var
   s: TR4WSettings;
begin
   BeginTest('Test_AChangeIsReportedOnlyWhenTheValueMoves');
   s := TR4WSettings.Create;
   try
      GChangedPaths := '';
      s.OnChanged := @CaptureChange;

      s.Contest.MinitourDuration := 15;
      CheckEquals('Contest.MinitourDuration;', GChangedPaths,
                  'a new duration is reported, by its path');

      GChangedPaths := '';
      s.Contest.MinitourDuration := 15;
      CheckEquals('', GChangedPaths, 'the same duration is not a change');

      s.Contest.MinitourDuration := 0;
      CheckEquals('Contest.MinitourDuration;', GChangedPaths,
                  'turning it off is reported too');
   finally
      s.OnChanged := nil;
      s.Free;
      GChangedPaths := '';
   end;
end;

(* NOT A MINITOUR TEST, but the same shape and the same helper: the two call
   history settings report a change, which is what makes the download's "turn it
   on" take effect at once (uSettingsEffects -> ReloadCallHistoryIfOpen). *)
procedure TMinitourDurationTests.Test_TheCallHistorySettingsReportAChange;
var
   s: TR4WSettings;
begin
   BeginTest('Test_TheCallHistorySettingsReportAChange');
   s := TR4WSettings.Create;
   try
      s.OnChanged := @CaptureChange;

      GChangedPaths := '';
      s.Contest.UseCallHistoryFile := True;
      CheckEquals('Contest.UseCallHistoryFile;', GChangedPaths,
                  'turning the file on is reported, by its path');
      GChangedPaths := '';
      s.Contest.UseCallHistoryFile := True;
      CheckEquals('', GChangedPaths, 'the same value is not a change');

      GChangedPaths := '';
      s.Contest.CallHistoryFilename := 'CWOPS.txt';
      CheckEquals('Contest.CallHistoryFilename;', GChangedPaths,
                  'a new file name is reported');
      GChangedPaths := '';
      s.Contest.CallHistoryFilename := 'CWOPS.txt';
      CheckEquals('', GChangedPaths, 'the same name is not a change');
   finally
      s.OnChanged := nil;
      s.Free;
      GChangedPaths := '';
   end;
end;

procedure TMinitourDurationTests.Test_ThePositionIsTheMinuteModTheDuration;
begin
   BeginTest('Test_ThePositionIsTheMinuteModTheDuration');
   CheckEquals(4, MinitourPosition(4, 10), 'NY4I''s 4.150 screenshot: minute 04, tours of 10');
   CheckEquals(4, MinitourPosition(24, 10), 'the same minute of a later tour');
   CheckEquals(0, MinitourPosition(30, 15), 'a tour of 15 starts at :30');
   CheckEquals(14, MinitourPosition(59, 15), 'the last minute of a tour of 15');
   CheckEquals(5, MinitourPosition(25, 20), 'tours of 20 start at :00, :20, :40');
   CheckEquals(0, MinitourPosition(37, 0), 'no minitour');
   CheckTrue(MinitourStarts(0), 'minute 0 starts a tour');
   CheckFalse(MinitourStarts(1), 'minute 1 does not');
end;

procedure TMinitourDurationTests.Test_TheBarIsThatFractionFull;
begin
   BeginTest('Test_TheBarIsThatFractionFull');
   CheckEquals(34, MinitourFillWidth(85, 4, 10), '4 of 10 of 85 px');
   CheckEquals(0, MinitourFillWidth(85, 0, 10), 'a tour''s start is empty');
   CheckEquals(76, MinitourFillWidth(85, 9, 10), 'the last minute, 9 of 10');
   CheckEquals(85, MinitourFillWidth(85, 10, 10), 'never past the bar');
   CheckEquals(0, MinitourFillWidth(85, 3, 0), 'no minitour, no fill');
   CheckEquals(0, MinitourFillWidth(0, 3, 10), 'no bar, no fill');
end;

procedure TMinitourDurationTests.Test_TheMarqueeSweepsAcrossTheBar;
var
   tick, left, block: integer;
   reachedRight: boolean;
begin
   BeginTest('Test_TheMarqueeSweepsAcrossTheBar');
   block := MinitourMarqueeBlockWidth(80);
   CheckEquals(20, block, 'a quarter of the bar');
   CheckEquals(-20, MinitourMarqueeLeft(0, 80), 'it starts just off the left edge');

   reachedRight := False;
   for tick := 0 to 200 do
      begin
      left := MinitourMarqueeLeft(tick, 80);
      CheckTrue((left >= -block) and (left < 80),
                'tick ' + IntToStr(tick) + ': the block is within one block of the bar');
      if left + block >= 80 then
         begin
         reachedRight := True;
         end;
      end;
   CheckTrue(reachedRight, 'the block reaches the right edge');
   CheckEquals(1, MinitourMarqueeBlockWidth(2), 'a tiny bar still has a block');
end;

procedure TMinitourDurationTests.RunAllTests;
begin
   Test_TheDurationIsZeroOrFiveToSixty;
   Test_TheVocabularyIsZeroThenFiveToSixty;
   Test_TheSettingRefusesOneToFourAndSixtyOne;
   Test_TheSettingIsNoLongerReadOnly;
   Test_AChangeIsReportedOnlyWhenTheValueMoves;
   Test_TheCallHistorySettingsReportAChange;
   Test_ThePositionIsTheMinuteModTheDuration;
   Test_TheBarIsThatFractionFull;
   Test_TheMarqueeSweepsAcrossTheBar;
end;

end.
