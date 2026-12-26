unit uTestBandMapOrder;

(* THE BAND MAP'S PURE ARITHMETIC (issues 82 and 246): the beam-heading order
  and the centring column. Every case is one a wrong implementation gets wrong
  quietly -- above all the wrap at 0/360, where a plain subtraction ranks a
  spot at 10 degrees as 340 away from a beam on 350. *)

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TBandMapOrderTests = class(TTestCase)
   protected
      procedure Test_AngularDistance_WrapsAtNorth;
      procedure Test_AngularDistance_NeverPastHalfTurn;
      procedure Test_AngularDistance_OutOfRangeInputs;
      procedure Test_Rank_NoHeadingIsLast;
      procedure Test_Rank_NoReferenceIsAbsolute;
      procedure Test_Order_NearestTheBeamFirst;
      procedure Test_Order_WrapsAcrossNorth;
      procedure Test_Order_TiesKeepFrequencyOrder;
      procedure Test_Order_NoReferenceIsAbsoluteHeading;
      procedure Test_Order_NoHeadingGoesToTheEnd;
      procedure Test_Order_EmptyAndSingle;
      procedure Test_Window_ByHeadingNotByDistance;
      procedure Test_Window_TurningTheBeamKeepsTheOrder;
      procedure Test_Window_TheLimitKeepsTheNearest;
      procedure Test_Window_Empty;
      procedure Test_FirstSpotAbove_Basics;
      procedure Test_CentreLeftCol_Middle;
      procedure Test_CentreLeftCol_Clamps;
      procedure Test_CentreLeftCol_EverythingFits;
      procedure Test_SpotNearRadio_GuardBand;
      procedure Test_SpotNearRadio_NoRadio;
      procedure Test_NearestSpot_Basics;
      procedure Test_NearestSpot_AnyOrderAndTies;
      procedure Test_NearestSpot_EmptyOrNoRadio;
      procedure Test_DisplayLimit_IsACeiling;
      procedure Test_DisplayLimit_UnknownWindowUsesTheSetting;
      procedure Test_DisplayLimit_EvenAndFloored;
      procedure Test_TextSize_DefaultsAreUnchanged;
      procedure Test_TextSize_RowAndColumnNeverShrinkBelowTheSettings;
      procedure Test_TextSize_GrowsWithTheText;
      procedure Test_TextSize_Step;
      procedure Test_FollowsRadio_ModeChangeAtSameFrequency;
      procedure Test_AClusterSpotOn14240IsBand20Phone;
      procedure Test_HeldForDoubleClick;
      procedure Test_BeamOutline_ClosestToTheBeam;
      procedure Test_BeamOutline_ReportedHeadingFirst;
      procedure Test_Step_NextRowAsShownAndWraps;
      procedure Test_Step_TheEntryMovedOrWentAway;
      procedure Test_Step_AnotherListStartsAtTheTop;
      procedure Test_Step_AfterAnEntryTheOperatorTuned;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   VC,
   logwind,   (* GetBandMapBandModeFromFrequency, BandMapModeCutoffFrequency *)
   uBandMapOrder;

procedure TBandMapOrderTests.Test_AngularDistance_WrapsAtNorth;
begin
   BeginTest('Test_AngularDistance_WrapsAtNorth');
   CheckEquals(20, AngularDistance(350, 10), 'beam on 350, spot at 10: 20 degrees, not 340');
   CheckEquals(20, AngularDistance(10, 350), 'and symmetric');
   CheckEquals(1,  AngularDistance(359, 0), '359 and 0 are one degree apart');
   CheckEquals(0,  AngularDistance(0, 0), 'same heading');
   CheckEquals(90, AngularDistance(45, 135), 'no wrap needed');
end;

procedure TBandMapOrderTests.Test_AngularDistance_NeverPastHalfTurn;
begin
   BeginTest('Test_AngularDistance_NeverPastHalfTurn');
   CheckEquals(180, AngularDistance(0, 180), 'straight behind');
   CheckEquals(179, AngularDistance(0, 181), 'one past behind wraps the other way');
   CheckEquals(179, AngularDistance(0, 179), 'one short of behind');
end;

procedure TBandMapOrderTests.Test_AngularDistance_OutOfRangeInputs;
begin
   BeginTest('Test_AngularDistance_OutOfRangeInputs');
   CheckEquals(0, AngularDistance(360, 0), '360 is north');
   CheckEquals(10, AngularDistance(365, 355), 'values past 359 are normalised');
end;

procedure TBandMapOrderTests.Test_Rank_NoHeadingIsLast;
begin
   BeginTest('Test_Rank_NoHeadingIsLast');
   CheckTrue(BeamRank(NO_HEADING, 90) > BeamRank(180, 0),
             'a spot with no heading ranks after the farthest real one (angular)');
   CheckTrue(BeamRank(NO_HEADING, NO_HEADING) > BeamRank(359, NO_HEADING),
             'and after the largest absolute heading');
end;

procedure TBandMapOrderTests.Test_Rank_NoReferenceIsAbsolute;
begin
   BeginTest('Test_Rank_NoReferenceIsAbsolute');
   CheckEquals(270, BeamRank(270, NO_HEADING), 'no beam: rank is the heading itself');
   CheckEquals(0,   BeamRank(360, NO_HEADING), '360 normalises to 0');
end;

procedure TBandMapOrderTests.Test_Order_NearestTheBeamFirst;
var
   headings: array of integer;
   order: array of integer;
begin
   BeginTest('Test_Order_NearestTheBeamFirst');
   SetLength(headings, 4);
   SetLength(order, 4);
   headings[0] := 200;
   headings[1] := 95;
   headings[2] := 10;
   headings[3] := 120;
   OrderByBeam(headings, 100, order);
   CheckEquals(1, order[0], '95 is 5 away: first');
   CheckEquals(3, order[1], '120 is 20 away');
   CheckEquals(2, order[2], '10 is 90 away');
   CheckEquals(0, order[3], '200 is 100 away: last');
end;

procedure TBandMapOrderTests.Test_Order_WrapsAcrossNorth;
var
   headings: array of integer;
   order: array of integer;
begin
   BeginTest('Test_Order_WrapsAcrossNorth');
   SetLength(headings, 4);
   SetLength(order, 4);
   headings[0] := 170;
   headings[1] := 5;
   headings[2] := 340;
   headings[3] := 355;
   OrderByBeam(headings, 350, order);
   CheckEquals(3, order[0], '355 is 5 from a beam on 350');
   CheckEquals(2, order[1], '340 is 10 away');
   CheckEquals(1, order[2], '5 is 15 away ACROSS NORTH -- a plain subtraction says 345');
   CheckEquals(0, order[3], '170 is 180 away');
end;

procedure TBandMapOrderTests.Test_Order_TiesKeepFrequencyOrder;
var
   headings: array of integer;
   order: array of integer;
begin
   BeginTest('Test_Order_TiesKeepFrequencyOrder');
   SetLength(headings, 4);
   SetLength(order, 4);
   (* Positions are frequency order. 10 and 350 are both 10 from north; 90
     and 90 tie exactly. *)
   headings[0] := 350;
   headings[1] := 90;
   headings[2] := 10;
   headings[3] := 90;
   OrderByBeam(headings, 0, order);
   CheckEquals(0, order[0], 'tie at 10 degrees: the lower frequency first');
   CheckEquals(2, order[1], 'then the other one');
   CheckEquals(1, order[2], 'tie at 90: the lower frequency first');
   CheckEquals(3, order[3], 'then the other');
end;

procedure TBandMapOrderTests.Test_Order_NoReferenceIsAbsoluteHeading;
var
   headings: array of integer;
   order: array of integer;
begin
   BeginTest('Test_Order_NoReferenceIsAbsoluteHeading');
   SetLength(headings, 3);
   SetLength(order, 3);
   headings[0] := 300;
   headings[1] := 20;
   headings[2] := 180;
   OrderByBeam(headings, NO_HEADING, order);
   CheckEquals(1, order[0], 'north first: 20');
   CheckEquals(2, order[1], '180');
   CheckEquals(0, order[2], '300 last, 0 to 359 ascending -- option (a), the no-rotator fallback');
end;

procedure TBandMapOrderTests.Test_Order_NoHeadingGoesToTheEnd;
var
   headings: array of integer;
   order: array of integer;
begin
   BeginTest('Test_Order_NoHeadingGoesToTheEnd');
   SetLength(headings, 4);
   SetLength(order, 4);
   headings[0] := NO_HEADING;
   headings[1] := 180;
   headings[2] := NO_HEADING;
   headings[3] := 0;
   OrderByBeam(headings, 0, order);
   CheckEquals(3, order[0], 'the spot on the beam');
   CheckEquals(1, order[1], 'the spot behind it');
   CheckEquals(0, order[2], 'then the headingless, in frequency order');
   CheckEquals(2, order[3], 'second headingless');
end;

procedure TBandMapOrderTests.Test_Order_EmptyAndSingle;
var
   headings: array of integer;
   order: array of integer;
begin
   BeginTest('Test_Order_EmptyAndSingle');
   SetLength(headings, 0);
   SetLength(order, 0);
   OrderByBeam(headings, 0, order);
   Check(True, 'an empty list is not an error');

   SetLength(headings, 1);
   SetLength(order, 1);
   headings[0] := 77;
   OrderByBeam(headings, 0, order);
   CheckEquals(0, order[0], 'one spot stays');
end;

(* NY4I, 2026-12-25: "stations in similar beamheadings are grouped together".
  With the beam on 37, 21 and 342 are 16 and 55 degrees away; by distance they
  sat among the others, by heading each is with its own direction. *)
procedure TBandMapOrderTests.Test_Window_ByHeadingNotByDistance;
var
   headings: array of integer;
   order: array of integer;
begin
   BeginTest('Test_Window_ByHeadingNotByDistance');
   SetLength(headings, 6);
   SetLength(order, 6);
   headings[0] := 342;
   headings[1] := 21;
   headings[2] := NO_HEADING;
   headings[3] := 120;
   headings[4] := 21;
   headings[5] := 37;
   CheckEquals(6, BeamWindow(headings, 37, 30, order), 'they all fit');
   CheckEquals(1, order[0], '21, the lower frequency');
   CheckEquals(4, order[1], '21, the other one beside it');
   CheckEquals(5, order[2], '37, the beam itself: not first');
   CheckEquals(3, order[3], '120');
   CheckEquals(0, order[4], '342');
   CheckEquals(2, order[5], 'no heading: last');
end;

procedure TBandMapOrderTests.Test_Window_TurningTheBeamKeepsTheOrder;
var
   headings: array of integer;
   first: array of integer;
   order: array of integer;
   beam: integer;
   i: integer;
begin
   BeginTest('Test_Window_TurningTheBeamKeepsTheOrder');
   SetLength(headings, 4);
   SetLength(first, 4);
   SetLength(order, 4);
   headings[0] := 200;
   headings[1] := 5;
   headings[2] := 355;
   headings[3] := 90;
   CheckEquals(4, BeamWindow(headings, NO_HEADING, 4, first), 'no beam: all shown');
   beam := 0;
   while beam < 360 do
      begin
      CheckEquals(4, BeamWindow(headings, beam, 4, order), 'all shown');
      for i := 0 to High(order) do
         begin
         CheckEquals(first[i], order[i], 'the same row wherever the beam points');
         end;
      beam := beam + 45;
      end;
end;

procedure TBandMapOrderTests.Test_Window_TheLimitKeepsTheNearest;
var
   headings: array of integer;
   order: array of integer;
begin
   BeginTest('Test_Window_TheLimitKeepsTheNearest');
   SetLength(headings, 5);
   SetLength(order, 5);
   headings[0] := 170;
   headings[1] := 5;
   headings[2] := 340;
   headings[3] := NO_HEADING;
   headings[4] := 100;
   CheckEquals(2, BeamWindow(headings, 350, 2, order), 'the limit is the count');
   CheckEquals(1, order[0], '5 is 15 from a beam on 350, ACROSS NORTH: kept');
   CheckEquals(2, order[1], '340 is 10 away: kept, and shown after 5');

   CheckEquals(4, BeamWindow(headings, 350, 4, order), 'four of five');
   CheckEquals(0, order[2], '170 in its own place');
   CheckEquals(2, order[3], '340 last: the one with no heading was dropped');

   CheckEquals(0, BeamWindow(headings, 350, 0, order), 'a limit of 0 shows none');
end;

procedure TBandMapOrderTests.Test_Window_Empty;
var
   headings: array of integer;
   order: array of integer;
begin
   BeginTest('Test_Window_Empty');
   SetLength(headings, 0);
   SetLength(order, 0);
   CheckEquals(0, BeamWindow(headings, 90, 30, order), 'an empty list is not an error');
end;

procedure TBandMapOrderTests.Test_FirstSpotAbove_Basics;
var
   freqs: array of integer;
begin
   BeginTest('Test_FirstSpotAbove_Basics');
   SetLength(freqs, 4);
   freqs[0] := 14010;
   freqs[1] := 14020;
   freqs[2] := 14030;
   freqs[3] := 14040;
   CheckEquals(2, FirstSpotAbove(freqs, 14025), 'between two spots: the one above');
   CheckEquals(2, FirstSpotAbove(freqs, 14020), 'ON a spot: the next one above, not that spot');
   CheckEquals(0, FirstSpotAbove(freqs, 13000), 'below every spot: the first');
   CheckEquals(3, FirstSpotAbove(freqs, 15000), 'above every spot: the last');
   SetLength(freqs, 0);
   CheckEquals(-1, FirstSpotAbove(freqs, 14000), 'no spots');
end;

procedure TBandMapOrderTests.Test_CentreLeftCol_Middle;
begin
   BeginTest('Test_CentreLeftCol_Middle');
   CheckEquals(3, CentreLeftCol(5, 5, 20), 'column 5 in the middle of five: left is 3');
   CheckEquals(4, CentreLeftCol(7, 6, 20), 'an even count puts the target just right of middle');
   CheckEquals(9, CentreLeftCol(10, 3, 30), 'three visible: left is target - 1');
end;

procedure TBandMapOrderTests.Test_CentreLeftCol_Clamps;
begin
   BeginTest('Test_CentreLeftCol_Clamps');
   CheckEquals(0, CentreLeftCol(1, 5, 20), 'near the start: not below 0');
   CheckEquals(0, CentreLeftCol(0, 5, 20), 'the first column');
   CheckEquals(15, CentreLeftCol(19, 5, 20), 'the last column: scrolled as far right as it goes');
   CheckEquals(15, CentreLeftCol(18, 5, 20), 'near the end: clamped so no blank space shows');
end;

procedure TBandMapOrderTests.Test_CentreLeftCol_EverythingFits;
begin
   BeginTest('Test_CentreLeftCol_EverythingFits');
   CheckEquals(0, CentreLeftCol(2, 8, 4), 'fewer columns than fit: nowhere to scroll');
   CheckEquals(0, CentreLeftCol(0, 1, 1), 'a one-column grid');
end;

(* ISSUE 65 (a): the red frequency field. *)
procedure TBandMapOrderTests.Test_SpotNearRadio_GuardBand;
begin
   BeginTest('Test_SpotNearRadio_GuardBand');
   CheckTrue(SpotNearRadio(14025200, 14025000, 200), 'exactly the guard band away: inside');
   CheckTrue(SpotNearRadio(14024800, 14025000, 200), 'below the radio counts too');
   CheckFalse(SpotNearRadio(14025201, 14025000, 200), 'one hertz past: outside');
   CheckTrue(SpotNearRadio(14025000, 14025000, 0), 'guard band 0: an exact match is near');
   CheckFalse(SpotNearRadio(14025001, 14025000, 0), 'guard band 0: one hertz off is not');
end;

procedure TBandMapOrderTests.Test_SpotNearRadio_NoRadio;
begin
   BeginTest('Test_SpotNearRadio_NoRadio');
   CheckFalse(SpotNearRadio(0, 0, 0), 'no radio: even a 0 Hz spot is not marked');
   CheckFalse(SpotNearRadio(150, 0, 200), 'no radio: inside the guard band of 0 is still not marked');
   CheckFalse(SpotNearRadio(14025000, -1, 65535), 'a negative frequency is no radio');
end;

(* ISSUE 65 (b): the outline goes on ONE spot. *)
procedure TBandMapOrderTests.Test_NearestSpot_Basics;
var
   freqs: array of integer;
begin
   BeginTest('Test_NearestSpot_Basics');
   SetLength(freqs, 4);
   freqs[0] := 14010000;
   freqs[1] := 14020000;
   freqs[2] := 14030000;
   freqs[3] := 14040000;
   CheckEquals(1, NearestSpotIndex(freqs, 14024000), 'between two: the closer, below');
   CheckEquals(2, NearestSpotIndex(freqs, 14026000), 'between two: the closer, above');
   CheckEquals(2, NearestSpotIndex(freqs, 14030000), 'on a spot: that spot');
   CheckEquals(0, NearestSpotIndex(freqs, 7000000), 'below every spot: the lowest');
   CheckEquals(3, NearestSpotIndex(freqs, 21000000), 'above every spot: the highest');
end;

procedure TBandMapOrderTests.Test_NearestSpot_AnyOrderAndTies;
var
   freqs: array of integer;
begin
   BeginTest('Test_NearestSpot_AnyOrderAndTies');
   (* Beam-heading order is not frequency order. *)
   SetLength(freqs, 4);
   freqs[0] := 14040000;
   freqs[1] := 14010000;
   freqs[2] := 14031000;
   freqs[3] := 14020000;
   CheckEquals(2, NearestSpotIndex(freqs, 14032000), 'unsorted: still the closest');
   CheckEquals(1, NearestSpotIndex(freqs, 14015000),
               'equidistant (5 kHz each side): the FIRST position wins');
   SetLength(freqs, 1);
   freqs[0] := 3500000;
   CheckEquals(0, NearestSpotIndex(freqs, 28000000), 'one spot: it is the nearest, however far');
end;

procedure TBandMapOrderTests.Test_NearestSpot_EmptyOrNoRadio;
var
   freqs: array of integer;
begin
   BeginTest('Test_NearestSpot_EmptyOrNoRadio');
   SetLength(freqs, 0);
   CheckEquals(-1, NearestSpotIndex(freqs, 14025000), 'an empty map: no outline');
   SetLength(freqs, 2);
   freqs[0] := 14010000;
   freqs[1] := 14020000;
   CheckEquals(-1, NearestSpotIndex(freqs, 0), 'no radio frequency: no outline');
   CheckEquals(-1, NearestSpotIndex(freqs, -5), 'a negative frequency is no radio');
end;

(* ISSUE 65, question 2: BAND MAP DISPLAY LIMIT is a ceiling on what fits. *)
procedure TBandMapOrderTests.Test_DisplayLimit_IsACeiling;
begin
   BeginTest('Test_DisplayLimit_IsACeiling');
   CheckEquals(40, EffectiveDisplayLimit(164, 10, 4), 'fewer fit than the setting: what fits');
   CheckEquals(164, EffectiveDisplayLimit(164, 30, 10), 'more fit than the setting: the setting');
   CheckEquals(30, EffectiveDisplayLimit(30, 6, 5), 'exactly the setting fits');
end;

procedure TBandMapOrderTests.Test_DisplayLimit_UnknownWindowUsesTheSetting;
begin
   BeginTest('Test_DisplayLimit_UnknownWindowUsesTheSetting');
   CheckEquals(164, EffectiveDisplayLimit(164, 0, 4), 'no rows known: the setting');
   CheckEquals(164, EffectiveDisplayLimit(164, 10, 0), 'no whole column fits: the setting');
   CheckEquals(164, EffectiveDisplayLimit(164, -3, -1), 'a nonsense size: the setting');
end;

procedure TBandMapOrderTests.Test_DisplayLimit_EvenAndFloored;
begin
   BeginTest('Test_DisplayLimit_EvenAndFloored');
   CheckEquals(20, EffectiveDisplayLimit(164, 7, 3),
               '21 fit: 20, because an odd limit centres one short anyway');
   CheckEquals(2, EffectiveDisplayLimit(164, 1, 1),
               'one cell fits: 2, never 1 -- a limit of 1 centres on NO spot');
   CheckEquals(30, EffectiveDisplayLimit(31, 40, 40), 'an odd setting is evened too');
end;

(* THE TEXT SIZE MENU. The pin that matters is the first: at the default size
  and the default row height and column width the cell is EXACTLY what it was
  before the menu existed (row 14, column 135, text 13). *)
procedure TBandMapOrderTests.Test_TextSize_DefaultsAreUnchanged;
begin
   BeginTest('Test_TextSize_DefaultsAreUnchanged');
   CheckEquals(13, BandMapTextHeight(3), 'size 3 is a 13-pixel text, as before');
   CheckEquals(14, BandMapRowHeight(14, 3), 'the default row height is unchanged');
   CheckEquals(135, BandMapColumnWidth(135, 3), 'the default column width is unchanged');
   CheckEquals(3, BANDMAP_REFERENCE_SIZE, 'the reference is the setting default');
   CheckEquals(6, BandMapTextHeight(-4), 'the floor of the range is 6 pixels');
end;

procedure TBandMapOrderTests.Test_TextSize_RowAndColumnNeverShrinkBelowTheSettings;
var
   size: integer;
begin
   BeginTest('Test_TextSize_RowAndColumnNeverShrinkBelowTheSettings');
   for size := -4 to 3 do
      begin
      CheckEquals(14, BandMapRowHeight(14, size),
                  'smaller text keeps the operator''s row height');
      CheckEquals(135, BandMapColumnWidth(135, size),
                  'smaller text keeps the operator''s column width');
      end;
   CheckEquals(50, BandMapRowHeight(50, 12), 'a tall row setting is kept at any size');
   CheckEquals(200, BandMapColumnWidth(200, -4), 'a wide column setting is kept');
   CheckEquals(100, BandMapColumnWidth(100, -4), 'the minimum width setting is kept');
end;

procedure TBandMapOrderTests.Test_TextSize_GrowsWithTheText;
var
   size, rowPrev, colPrev: integer;
begin
   BeginTest('Test_TextSize_GrowsWithTheText');
   rowPrev := 0;
   colPrev := 0;
   for size := -4 to 12 do
      begin
      CheckTrue(BandMapRowHeight(14, size) >= rowPrev, 'the row never shrinks as the text grows');
      CheckTrue(BandMapColumnWidth(135, size) >= colPrev, 'the column never shrinks as the text grows');
      CheckTrue(BandMapRowHeight(14, size) > BandMapTextHeight(size),
                'a row is always taller than its text');
      rowPrev := BandMapRowHeight(14, size);
      colPrev := BandMapColumnWidth(135, size);
      end;
   CheckEquals(23, BandMapRowHeight(14, 12), 'the largest text: 22 pixels plus one');
   CheckEquals(228, BandMapColumnWidth(135, 12), 'the largest text: 135 * 22 div 13');
   CheckEquals(14, BandMapRowHeight(12, 3),
               'a 12-pixel row setting is raised to fit the 13-pixel text');
end;

procedure TBandMapOrderTests.Test_TextSize_Step;
begin
   BeginTest('Test_TextSize_Step');
   CheckEquals(4, SteppedBandMapSize(3, 1, -4, 12), 'larger');
   CheckEquals(2, SteppedBandMapSize(3, -1, -4, 12), 'smaller');
   CheckEquals(12, SteppedBandMapSize(12, 1, -4, 12), 'larger is held at the maximum');
   CheckEquals(-4, SteppedBandMapSize(-4, -1, -4, 12), 'smaller is held at the minimum');
   CheckEquals(0, SteppedBandMapSize(0, 0, -4, 12), 'no step is no change');
end;

procedure TBandMapOrderTests.Test_FollowsRadio_ModeChangeAtSameFrequency;
begin
   BeginTest('Test_FollowsRadio_ModeChangeAtSameFrequency');
   (* The K4 sequence of 2026-11-22: frequency first, mode a poll later. *)
   CheckTrue(BandMapFollowsRadio(0, 14230000, 14230000, True),
             'no frequency move, mode differs: follow');
   CheckTrue(BandMapFollowsRadio(30000, 14230000, 18097000, False),
             'frequency moved to a new place: follow');
   CheckFalse(BandMapFollowsRadio(0, 14230000, 14230000, False),
              'nothing changed: do not follow');
   CheckFalse(BandMapFollowsRadio(30000, 14230000, 14230000, False),
              'moved but already at the cursor: do not follow');
   CheckFalse(BandMapFollowsRadio(30000, 0, 14230000, True),
              'a radio that reports no frequency never moves the map');
end;

(* A CLUSTER SPOT AT 14240.0 IS 20 m PHONE (NY4I, 2026-11-22: the radio was on
  14.230 SSB and no spot showed). The spot's mode comes from its FREQUENCY
  alone, so with the band map on 20 m Phone the filter must pass it. *)
procedure TBandMapOrderTests.Test_AClusterSpotOn14240IsBand20Phone;
var
   savedCutoff: LongInt;
   band: BandType;
   mode: ModeType;
begin
   BeginTest('Test_AClusterSpotOn14240IsBand20Phone');
   savedCutoff := BandMapModeCutoffFrequency[Band20];
   BandMapModeCutoffFrequency[Band20] := 14100000;
   try
      band := NoBand;
      mode := NoMode;
      GetBandMapBandModeFromFrequency(14240000, band, mode);
      CheckEquals(Ord(Band20), Ord(band), '14240.0 is on 20 m');
      CheckEquals(Ord(Phone), Ord(mode), '14240.0 is above the 14100 cutoff: Phone');
      GetBandMapBandModeFromFrequency(14025000, band, mode);
      CheckEquals(Ord(CW), Ord(mode), '14025.0 is below the cutoff: CW');
   finally
      BandMapModeCutoffFrequency[Band20] := savedCutoff;
   end;
end;

(* ISSUE 406: which row NEXTBANDMAP goes to. The rows are the list as the map
  shows it. *)
function StepFrom(const aAnchorFreq: integer; const aAnchorCall: string;
                  const aAnchorRow: integer; const aBeamOrder: boolean;
                  const aFrequencies: array of integer;
                  const aCalls: array of string): integer;
var
   anchor: TBandMapStepAnchor;
begin
   anchor := TBandMapStepAnchor.Create;
   try
      if aAnchorCall <> '' then
         begin
         anchor.Remember(aAnchorFreq, aAnchorCall, aAnchorRow, 1);
         end;
      Result := NextStepRow(aFrequencies, aCalls, anchor, aBeamOrder, 1);
   finally
      anchor.Free;
   end;
end;

procedure TBandMapOrderTests.Test_Step_NextRowAsShownAndWraps;
begin
   BeginTest('Test_Step_NextRowAsShownAndWraps');
   CheckEquals(-1, StepFrom(0, '', 0, False, [], []), 'nothing to step to');
   CheckEquals(0, StepFrom(0, '', 0, False, [100, 200], ['A', 'B']),
      'nothing remembered: the first row');
   CheckEquals(1, StepFrom(100, 'A', 0, False, [100, 200], ['A', 'B']), 'the row below');
   CheckEquals(0, StepFrom(200, 'B', 1, False, [100, 200], ['A', 'B']), 'wraps');
   (* NY4I: a spot entered between two entries comes next. *)
   CheckEquals(1, StepFrom(21001000, 'W4AFC', 0, False,
      [21001000, 21001500, 21002000], ['W4AFC', 'K1NEW', 'AF4O']),
      'a spot that arrived between two entries is next');
   (* Beam order: the rows are not in frequency order, and the order shown wins. *)
   CheckEquals(2, StepFrom(21005000, 'W4AFC', 1, True,
      [21009000, 21005000, 21001000], ['X1X', 'W4AFC', 'AF4O']),
      'beam order: the row below, though its frequency is lower');
end;

procedure TBandMapOrderTests.Test_Step_TheEntryMovedOrWentAway;
begin
   BeginTest('Test_Step_TheEntryMovedOrWentAway');
   CheckEquals(2, StepFrom(21025600, 'VE3EJ', 1, False,
      [21024000, 21025640, 21025900], ['A', 'VE3EJ', 'VE3ZR']),
      're-spotted 40 Hz away: the same entry, so on to the next');
   CheckEquals(0, StepFrom(21025000, 'VE3EJ', 0, False,
      [21090000, 21091000], ['VE3EJ', 'B']),
      'the same call far away is another entry: first row above where we were');
   CheckEquals(1, StepFrom(21002000, 'GONE', 1, False,
      [21001000, 21003000], ['A', 'C']),
      'gone, frequency order: the next higher frequency, not the top again');
   CheckEquals(0, StepFrom(21009000, 'GONE', 2, False,
      [21001000, 21003000], ['A', 'C']), 'gone from the top: wraps');
   CheckEquals(1, StepFrom(21002000, 'GONE', 1, True,
      [21009000, 21001000, 21005000], ['A', 'B', 'C']),
      'gone, beam order: the row that moved into its place');
   CheckEquals(0, StepFrom(21002000, 'GONE', 3, True,
      [21009000, 21001000], ['A', 'B']), 'gone from the end in beam order: wraps');
end;

(* ISSUE 405: in beam order the outline marks the spot the beam is on. *)
procedure TBandMapOrderTests.Test_BeamOutline_ClosestToTheBeam;
begin
   BeginTest('Test_BeamOutline_ClosestToTheBeam');
   CheckEquals(1, BeamOutlineRow([100, 45, 200], [14001000, 14090000, 14002000],
      50, 14001000), 'closest to the beam, though far from the radio');
   CheckEquals(1, BeamOutlineRow([100, 10], [14001000, 14002000], 350, 14001000),
      'across north: 10 is 20 degrees from 350, 100 is 110');
   CheckEquals(2, BeamOutlineRow([50, 50, 50], [14001000, 14050000, 14012000],
      50, 14011000), 'a tie goes to the one nearest the radio');
   CheckEquals(0, BeamOutlineRow([50, 50], [14001000, 14050000], 50, 0),
      'a tie with no radio: the first');
   CheckEquals(1, BeamOutlineRow([NO_HEADING, 200], [14001000, 14050000],
      10, 14001000), 'a spot with no heading never wins on the beam');
   CheckEquals(0, BeamOutlineRow([NO_HEADING, NO_HEADING], [14001000, 14050000],
      10, 14001000), 'no row has a heading: nearest the radio');
   CheckEquals(1, BeamOutlineRow([100, 200], [14001000, 14050000],
      NO_HEADING, 14049000), 'no commanded heading: nearest the radio, as before');
   CheckEquals(-1, BeamOutlineRow([100], [14001000], NO_HEADING, 0),
      'no heading and no radio: nothing');
   CheckEquals(-1, BeamOutlineRow([], [], 90, 14001000), 'no rows');
end;

(* ISSUE 405: the outline follows the rotator's report, then the commanded
  heading, then the radio. *)
procedure TBandMapOrderTests.Test_BeamOutline_ReportedHeadingFirst;
begin
   BeginTest('Test_BeamOutline_ReportedHeadingFirst');
   CheckEquals(200, OutlineHeading(200, 50), 'the report wins');
   CheckEquals(0, OutlineHeading(0, 50), 'a report of north is a report');
   CheckEquals(50, OutlineHeading(NO_HEADING, 50), 'no reading: the commanded heading');
   CheckEquals(200, OutlineHeading(200, NO_HEADING), 'a reading before any turn');
   CheckEquals(NO_HEADING, OutlineHeading(NO_HEADING, NO_HEADING), 'neither');
   CheckEquals(1, BeamOutlineRow([50, 200], [14001000, 14050000],
      OutlineHeading(200, 50), 14001000), 'the row the beam is really on');
   CheckEquals(0, BeamOutlineRow([50, 200], [14001000, 14050000],
      OutlineHeading(NO_HEADING, NO_HEADING), 14001000), 'neither: nearest the radio');
end;

(* ISSUE 494: a spot the operator double-clicked is remembered like one the
  command tuned to (row unknown, -1), so the next step is the row after it. *)
procedure TBandMapOrderTests.Test_Step_AfterAnEntryTheOperatorTuned;
var
   anchor: TBandMapStepAnchor;
begin
   BeginTest('Test_Step_AfterAnEntryTheOperatorTuned');
   anchor := TBandMapStepAnchor.Create;
   try
      anchor.Remember(28001000, 'B', 0, 1);
      anchor.Remember(28007000, 'D', -1, 1);
      CheckEquals(0, NextStepRow([28001000, 28003000, 28005000, 28007000],
         ['B', 'C', 'X', 'D'], anchor, False, 1),
         'after the clicked last row it wraps, not after the older entry');
      anchor.Remember(28003000, 'C', -1, 1);
      CheckEquals(2, NextStepRow([28001000, 28003000, 28005000, 28007000],
         ['B', 'C', 'X', 'D'], anchor, True, 1),
         'beam order, clicked entry present: the row after it');
      anchor.Remember(28099000, 'GONE', -1, 1);
      CheckEquals(0, NextStepRow([28001000, 28003000],
         ['B', 'C'], anchor, True, 1),
         'beam order, clicked entry gone, row unknown: the top');
   finally
      anchor.Free;
   end;
end;

procedure TBandMapOrderTests.Test_Step_AnotherListStartsAtTheTop;
var
   anchor: TBandMapStepAnchor;
begin
   BeginTest('Test_Step_AnotherListStartsAtTheTop');
   anchor := TBandMapStepAnchor.Create;
   try
      anchor.Remember(21009000, 'GONE', 2, BandMapListKey(4, 0));
      CheckEquals(0, NextStepRow([28009000, 28001000, 28005000, 28007000],
         ['A', 'B', 'C', 'D'], anchor, True, BandMapListKey(5, 0)),
         'beam order, another band: the top, not the old row number');
      CheckEquals(2, NextStepRow([28009000, 28001000, 28005000, 28007000],
         ['A', 'B', 'C', 'D'], anchor, True, BandMapListKey(4, 0)),
         'the same list still resumes at the row');
   finally
      anchor.Free;
   end;
   Check(BandMapListKey(1, 2) <> BandMapListKey(2, 1), 'band and mode are not swapped');
   Check(BandMapListKey(STEP_ANY, 0) <> BandMapListKey(0, 0), 'ALL BANDS is its own list');
   Check(BandMapListKey(0, STEP_ANY) <> BandMapListKey(0, 0), 'so is ALL MODES');
end;

(* ISSUE 403: how long the map holds still after a click. *)
procedure TBandMapOrderTests.Test_HeldForDoubleClick;
begin
   BeginTest('Test_HeldForDoubleClick');
   CheckTrue(HeldForDoubleClick(1000, 1000, 500), 'at the click');
   CheckTrue(HeldForDoubleClick(1499, 1000, 500), 'just inside the double click time');
   CheckFalse(HeldForDoubleClick(1500, 1000, 500), 'and released when it has passed');
   CheckFalse(HeldForDoubleClick(100, 0, 500), 'no click waiting');
   CheckFalse(HeldForDoubleClick(1000, 1000, 0), 'a widget set with no double click time');
   CheckFalse(HeldForDoubleClick(900, 1000, 500), 'never held by a click not yet made');
end;

procedure TBandMapOrderTests.RunAllTests;
begin
   Test_HeldForDoubleClick;
   Test_Step_AnotherListStartsAtTheTop;
   Test_Step_AfterAnEntryTheOperatorTuned;
   Test_BeamOutline_ClosestToTheBeam;
   Test_BeamOutline_ReportedHeadingFirst;
   Test_Step_NextRowAsShownAndWraps;
   Test_Step_TheEntryMovedOrWentAway;
   Test_AClusterSpotOn14240IsBand20Phone;
   Test_FollowsRadio_ModeChangeAtSameFrequency;
   Test_AngularDistance_WrapsAtNorth;
   Test_AngularDistance_NeverPastHalfTurn;
   Test_AngularDistance_OutOfRangeInputs;
   Test_Rank_NoHeadingIsLast;
   Test_Rank_NoReferenceIsAbsolute;
   Test_Order_NearestTheBeamFirst;
   Test_Order_WrapsAcrossNorth;
   Test_Order_TiesKeepFrequencyOrder;
   Test_Order_NoReferenceIsAbsoluteHeading;
   Test_Order_NoHeadingGoesToTheEnd;
   Test_Order_EmptyAndSingle;
   Test_Window_ByHeadingNotByDistance;
   Test_Window_TurningTheBeamKeepsTheOrder;
   Test_Window_TheLimitKeepsTheNearest;
   Test_Window_Empty;
   Test_FirstSpotAbove_Basics;
   Test_CentreLeftCol_Middle;
   Test_CentreLeftCol_Clamps;
   Test_CentreLeftCol_EverythingFits;
   Test_SpotNearRadio_GuardBand;
   Test_SpotNearRadio_NoRadio;
   Test_NearestSpot_Basics;
   Test_NearestSpot_AnyOrderAndTies;
   Test_NearestSpot_EmptyOrNoRadio;
   Test_DisplayLimit_IsACeiling;
   Test_DisplayLimit_UnknownWindowUsesTheSetting;
   Test_DisplayLimit_EvenAndFloored;
   Test_TextSize_DefaultsAreUnchanged;
   Test_TextSize_RowAndColumnNeverShrinkBelowTheSettings;
   Test_TextSize_GrowsWithTheText;
   Test_TextSize_Step;
end;

end.
