unit uTestGridDistanceScoring;
{$I ..\..\src\tr4w.inc}

(* THE CONTESTS SCORED BY GRID DISTANCE ON THE ONE SPHERE (NY4I, 2026-12-14).

  Every contest whose sponsor measures between the CENTRES of two grid
  squares asks uGridDistance.GridSphericalCosineKm: the default sphere
  (DEFAULT_GRID_SPHERE_RADIUS_KM, 6371.4 km) where the sponsor names no
  radius, the sponsor's own radius where it does (the RTC's 6371 km). The
  operator's RADIUS OF EARTH moves no contest's points.

  Pinned here, each against its sponsor's own words:
    - the Stew Perry: 1 + km div 500 ("1750 kilometers ... 4 QSO points"),
      the centres (FN42 -> CM48 was 5000 km and 11 points from the old
      padded sub-square; between the centres it is 4986 km and 10), and the
      power factor on the FINAL score -- LOW x1.5 rounded down, QRP x3 --
      with no factor on a QSO;
    - the Tesla Memorial's tiers (KN04 -> MN20: 3601 km and 28 points
      before, 3590.8 km and 24 between the centres);
    - the RTC's example, FN36 -> DM18 = 3664.72 km;
    - the ARRL Digital's example, 1,565 km -> 5 points;
    - the IARU Region 1 VHF+ rule the European VHF follows: truncate the km
      and add 1, between six-character locator centres (a four-character
      one at its MM subsquare), on the default sphere;
    - RADIUS OF EARTH changes none of their points, nor those of a
      contest still on LOGGRID's ellipsoid (WWL). *)

interface

uses
   uTR4WTestFramework;

type
   TGridDistanceScoringTests = class(TTestCase)
   protected
      procedure CheckNear(expected, actual, tolerance: Double; const ctx: string);

      procedure Test_StewPerrySponsorExample;
      procedure Test_StewPerryMeasuresBetweenTheCentres;
      procedure Test_StewPerryHasNoPerQSOPowerFactor;
      procedure Test_StewPerryPowerFactorIsOnTheFinalScore;
      procedure Test_StewPerryFinalScoreThroughTheContest;
      procedure Test_TeslaTiers;
      procedure Test_TeslaMeasuresBetweenTheCentres;
      procedure Test_RTCSponsorExample;
      procedure Test_ARRLDigiSponsorExample;
      procedure Test_IARUKilometrePointsTruncateAndAddOne;
      procedure Test_IARULocatorCentres;
      procedure Test_EuropeanVHFScoresTheIARURule;
      procedure Test_RadiusOfEarthMovesNoContestsPoints;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils,
   uSettingsModel,   (* Settings.GridMap.RadiusOfEarth; cpLOW, cpQRP *)
   VC,
   uContestBase,
   uContestStewPerry,
   uContestTesla,
   uContestRTC,
   uContestARRLDigi,
   uGridDistance,
   uTestContestObjects;   (* Make, NoStation *)

procedure TGridDistanceScoringTests.CheckNear(expected, actual, tolerance: Double;
                                              const ctx: string);
begin
   Check(Abs(expected - actual) <= tolerance,
         Format('%s: expected %.6f, got %.6f', [ctx, expected, actual]));
end;

(* One QSO through the contest's real scoring entry (ScoreQSO: the band
   check, the overrides, then the class's rule). The record arrives holding
   99 so a path that wrote nothing cannot pass as a zero. *)
function PointsOf(aContest: ContestType; const aMyGrid, aReceived: string;
                  aBand: BandType; aMode: ModeType;
                  aPower: tCategoryPower): integer;
var
   obj: TContestBase;
   station: TStationContext;
   qso: ContestExchange;
begin
   station := NoStation;
   station.MyGrid := aMyGrid;
   station.MyPower := aPower;
   obj := Make(aContest, station);
   try
      qso.Clear;
      qso.Callsign := 'W1AW';
      qso.Band := aBand;
      qso.Mode := aMode;
      qso.QTHString := ShortString(aReceived);
      qso.DomesticQTH := ShortString(aReceived);
      qso.QSOPoints := 99;
      obj.ScoreQSO(qso);
      Result := qso.QSOPoints;
   finally
      obj.Free;
   end;
end;

procedure TGridDistanceScoringTests.Test_StewPerrySponsorExample;
begin
   BeginTest('Stew Perry: "1750 kilometers away will count for 4 QSO points"');
   CheckEquals(4, StewPerryPointsForDistance(1750), 'the sponsor''s example');
   CheckEquals(1, StewPerryPointsForDistance(0), 'the minimum, one point');
   CheckEquals(1, StewPerryPointsForDistance(499), '499 km');
   CheckEquals(2, StewPerryPointsForDistance(500), '500 km: an additional point');
   CheckEquals(10, StewPerryPointsForDistance(4999), '4999 km');
   CheckEquals(11, StewPerryPointsForDistance(5000), '5000 km');
end;

procedure TGridDistanceScoringTests.Test_StewPerryMeasuresBetweenTheCentres;
begin
   BeginTest('Stew Perry: the distance is between the square centres');
   CheckNear(4986.422, GridSphericalCosineKm('FN42', 'CM48', DEFAULT_GRID_SPHERE_RADIUS_KM),
             0.001, 'FN42 -> CM48 between the centres');
   CheckEquals(10, PointsOf(STEWPERRY, 'FN42', 'CM48', Band160, CW, cpHIGH),
               'FN42 -> CM48: 4986 km, 10 points (the padded sub-square gave 11)');
   CheckEquals(10, PointsOf(STEWPERRY, 'CM48', 'FN42', Band160, CW, cpHIGH),
               'and the same the other way');
   CheckEquals(10, PointsOf(STEWPERRY, 'FN42ab', 'CM48', Band160, CW, cpHIGH),
               'a six-character MY GRID is its square');
   CheckEquals(1, PointsOf(STEWPERRY, 'FN42', 'FN42', Band160, CW, cpHIGH),
               'the same square: the minimum');
   CheckEquals(1, PointsOf(STEWPERRY, 'FN42', '', Band160, CW, cpHIGH),
               'no received grid: the minimum');
   CheckEquals(1, PointsOf(STEWPERRY, '', 'CM48', Band160, CW, cpHIGH),
               'no MY GRID: the minimum');
   CheckEquals(1, PointsOf(STEWPERRY, 'FN42', 'ZZ99', Band160, CW, cpHIGH),
               'a text that is no grid: the minimum');
end;

procedure TGridDistanceScoringTests.Test_StewPerryHasNoPerQSOPowerFactor;
begin
   BeginTest('Stew Perry: no power factor on a QSO');
   CheckEquals(10, PointsOf(STEWPERRY, 'FN42', 'CM48', Band160, CW, cpLOW),
               'a LOW entrant''s QSO is the distance points alone');
   CheckEquals(10, PointsOf(STEWPERRY, 'FN42', 'CM48', Band160, CW, cpQRP),
               'a QRP entrant''s QSO is the distance points alone');
end;

procedure TGridDistanceScoringTests.Test_StewPerryPowerFactorIsOnTheFinalScore;
begin
   BeginTest('Stew Perry: LOW x1.5 (rounded down), QRP x3, on the total');
   CheckEquals(150, StewPerryPowerScaledScore(100, cpLOW), 'LOW, even total');
   CheckEquals(151, StewPerryPowerScaledScore(101, cpLOW), 'LOW, odd total: 151.5 rounded down');
   CheckEquals(1, StewPerryPowerScaledScore(1, cpLOW), 'LOW, 1.5 rounded down');
   CheckEquals(303, StewPerryPowerScaledScore(101, cpQRP), 'QRP');
   CheckEquals(101, StewPerryPowerScaledScore(101, cpHIGH), 'HIGH: no factor');
   CheckEquals(101, StewPerryPowerScaledScore(101, cpUNSET), 'no stated power: no factor');
   CheckEquals(0, StewPerryPowerScaledScore(0, cpQRP), 'nothing worked');
end;

procedure TGridDistanceScoringTests.Test_StewPerryFinalScoreThroughTheContest;
var
   obj: TContestBase;
   station: TStationContext;
   totals: TScoreTotals;
   view: TLoggedQSOList;
begin
   BeginTest('Stew Perry: FinalScore and ClaimedScore carry the power factor');
   station := NoStation;
   station.MyGrid := 'FN42';
   obj := Make(STEWPERRY, station);
   view := TLoggedQSOList.Create;
   try
      totals := Default(TScoreTotals);
      totals.ScoredBand := AllBands;
      totals.SessionCountsMultipliers := False;
      totals.QSOPoints := 101;

      station.MyPower := cpHIGH;
      obj.SetStation(station);
      CheckEquals(101, obj.FinalScore(totals, view), 'HIGH: the points');
      CheckEquals(101, obj.ClaimedScore(totals, view), 'HIGH: Cabrillo claims the same');

      station.MyPower := cpLOW;
      obj.SetStation(station);
      CheckEquals(151, obj.FinalScore(totals, view), 'LOW: 101 x 1.5 rounded down');
      CheckEquals(151, obj.ClaimedScore(totals, view), 'LOW: Cabrillo claims the same');

      station.MyPower := cpQRP;
      obj.SetStation(station);
      CheckEquals(303, obj.FinalScore(totals, view), 'QRP: 101 x 3');
      CheckEquals(303, obj.ClaimedScore(totals, view), 'QRP: Cabrillo claims the same');
   finally
      view.Free;
      obj.Free;
   end;
end;

procedure TGridDistanceScoringTests.Test_TeslaTiers;
begin
   BeginTest('Tesla Memorial: the sponsor''s tiers');
   CheckEquals(10, TeslaPointsForDistance(0), '0 km');
   CheckEquals(10, TeslaPointsForDistance(600), 'up to 600 km');
   CheckEquals(13, TeslaPointsForDistance(601), '601 km');
   CheckEquals(13, TeslaPointsForDistance(1200), '1200 km');
   CheckEquals(16, TeslaPointsForDistance(1201), '1201 km');
   CheckEquals(20, TeslaPointsForDistance(2400), '2400 km');
   CheckEquals(24, TeslaPointsForDistance(2401), '2401 km');
   CheckEquals(24, TeslaPointsForDistance(3600), '3600 km: the sponsor''s "3600 - 4800" is a typo for 3601 (NY4I); 24');
   CheckEquals(28, TeslaPointsForDistance(3601), '3601 km');
   CheckEquals(32, TeslaPointsForDistance(6000), '6000 km');
   CheckEquals(36, TeslaPointsForDistance(7200), '7200 km');
   CheckEquals(40, TeslaPointsForDistance(8400), '8400 km');
   CheckEquals(45, TeslaPointsForDistance(8401), 'above 8401 km');
end;

procedure TGridDistanceScoringTests.Test_TeslaMeasuresBetweenTheCentres;
begin
   BeginTest('Tesla Memorial: the distance is between the square centres');
   CheckNear(3590.827, GridSphericalCosineKm('KN04', 'MN20', DEFAULT_GRID_SPHERE_RADIUS_KM),
             0.001, 'KN04 -> MN20 between the centres');
   CheckEquals(24, PointsOf(TESLA, 'KN04', 'MN20', Band40, CW, cpHIGH),
               'KN04 -> MN20: 3591 km, 24 points (the padded sub-square gave 28)');
   CheckEquals(24, TeslaQSOPoints('KN04', 'MN20'), 'the pure function agrees');
   CheckEquals(10, PointsOf(TESLA, 'KN04', 'KN04', Band80, CW, cpHIGH), 'the same square');
end;

procedure TGridDistanceScoringTests.Test_RTCSponsorExample;
begin
   BeginTest('RTC: "The distance between FN36 and DM18 is: 3664.72 km"');
   CheckNear(3664.72, RTCDistanceKm('FN36', 'DM18'), 0.005, 'FN36 -> DM18');
   CheckNear(3664.72, RTCDistanceKm('DM18', 'FN36'), 0.005, 'DM18 -> FN36');
   CheckNear(0.0, RTCDistanceKm('FN36', 'XX'), 0.0, 'a text that is no grid');
end;

procedure TGridDistanceScoringTests.Test_ARRLDigiSponsorExample;
begin
   BeginTest('ARRL Digital: "1,565 km ... a total of 5 QSO points"');
   CheckEquals(5, ARRLDigiPointsForDistance(1565), 'the sponsor''s example');
   CheckEquals(2, ARRLDigiPointsForDistance(0), 'the minimum distance point is one');
   CheckEquals(2, ARRLDigiPointsForDistance(499.9), 'under 500 km');
   CheckEquals(2, ARRLDigiPointsForDistance(500), '500 km: 1 + 1');
   CheckEquals(3, ARRLDigiPointsForDistance(500.01), 'just past 500 km: rounded up');
   CheckEquals(2, ARRLDigiDistancePoints('EL88', 'EL88ab'),
               'the same square, typed differently: still the minimum');
end;

(* THE OPERATOR'S RADIUS OF EARTH IS A DISPLAY SETTING. Each contest scores
   the same QSO with the setting at 0 (the built-in radius) and at an
   absurd 1000 km; the points must not move. WWL and the European VHF are
   still on LOGGRID's ellipsoid (their sponsors' texts are not in the tree)
   and are here for that reason: that path, too, no longer reads it. *)
procedure TGridDistanceScoringTests.Test_RadiusOfEarthMovesNoContestsPoints;
var
   savedRadius: double;

   procedure CheckUnmoved(aContest: ContestType; const aName, aMyGrid, aReceived: string;
                          aBand: BandType; aMode: ModeType);
   var
      atDefault, atSmall: integer;
   begin
      Settings.GridMap.RadiusOfEarth := 0;
      atDefault := PointsOf(aContest, aMyGrid, aReceived, aBand, aMode, cpHIGH);
      Settings.GridMap.RadiusOfEarth := 1000;
      atSmall := PointsOf(aContest, aMyGrid, aReceived, aBand, aMode, cpHIGH);
      CheckEquals(atDefault, atSmall, aName + ': RADIUS OF EARTH moved the points');
      Check(atDefault > 1, aName + ': the QSO was measured (' + IntToStr(atDefault) + ')');
   end;

begin
   BeginTest('RADIUS OF EARTH moves no contest''s points');
   savedRadius := Settings.GridMap.RadiusOfEarth;
   try
      CheckUnmoved(STEWPERRY, 'Stew Perry', 'FN42', 'CM48', Band160, CW);
      CheckUnmoved(TESLA, 'Tesla', 'KN04', 'MN20', Band40, CW);
      CheckUnmoved(ARRLDIGI, 'ARRL Digital', 'EL88', 'CM87', Band20, Digital);
      CheckUnmoved(WWL, 'WWL', 'EM17', 'FN31', Band20, CW);
      CheckUnmoved(EUROPEANVHF, 'European VHF', 'JO22', 'JN18', Band432, CW);
   finally
      Settings.GridMap.RadiusOfEarth := savedRadius;
   end;
end;

(* THE IARU REGION 1 VHF+ RULE (docs/ContestRules/IARU/
   Rules-IARU-R1-VHF-up-Contests.txt, "Scoring"): "the calculated distance
   in kilometres will be truncated to an integer value and 1 km will be
   added". *)
procedure TGridDistanceScoringTests.Test_IARUKilometrePointsTruncateAndAddOne;
begin
   BeginTest('IARU points: truncate the km, add one');
   CheckEquals(101, KilometrePointsOf(100.9), '100.9 km');
   CheckEquals(101, KilometrePointsOf(100.0), 'exactly 100 km');
   CheckEquals(100, KilometrePointsOf(99.999), '99.999 km');
   CheckEquals(1, KilometrePointsOf(0.0), 'the same locator, 0 km');
   CheckEquals(1, KilometrePointsOf(0.999), '0.999 km');
end;

(* The centre of a SIX-character locator, and a four-character one measured
   at its MM subsquare ("MM will be added"). Expected kilometres computed
   independently (Python, the same law of cosines, 6371.4 km). *)
procedure TGridDistanceScoringTests.Test_IARULocatorCentres;
var
   km: Double;
begin
   BeginTest('IARU locator centres');
   CheckTrue(TryLocatorSphericalCosineKm('JN45LL', 'JO62QM', DEFAULT_GRID_SPHERE_RADIUS_KM, km),
             'JN45LL -> JO62QM measured');
   CheckNear(846.349371, km, 0.001, 'JN45LL -> JO62QM');

   CheckTrue(TryLocatorSphericalCosineKm('JO20DB', 'IN55CC', DEFAULT_GRID_SPHERE_RADIUS_KM, km),
             'the sponsor''s two example locators measured');
   CheckNear(1188.966133, km, 0.001, 'JO20DB -> IN55CC');

   CheckTrue(TryLocatorSphericalCosineKm('JO22', 'JN18', DEFAULT_GRID_SPHERE_RADIUS_KM, km),
             'four characters measured');
   CheckNear(466.694350, km, 0.001, 'JO22 -> JN18 (at JO22MM -> JN18MM)');

   (* Not the whole square's centre: JO22XX is a corner subsquare. *)
   CheckTrue(TryLocatorSphericalCosineKm('JO22XX', 'JN18AA', DEFAULT_GRID_SPHERE_RADIUS_KM, km),
             'corner subsquares measured');
   CheckNear(616.837439, km, 0.001, 'JO22XX -> JN18AA');

   CheckTrue(TryLocatorSphericalCosineKm('jn45ll', 'JN45LL', DEFAULT_GRID_SPHERE_RADIUS_KM, km),
             'the same locator, case-blind, is measured');
   CheckNear(0.0, km, 0.000001, 'the same locator is 0 km');

   CheckFalse(TryLocatorSphericalCosineKm('JN45LL', '', DEFAULT_GRID_SPHERE_RADIUS_KM, km),
              'a blank locator is never measured');
   CheckNear(0.0, km, 0.0, 'blank: 0 km');
   CheckFalse(TryLocatorSphericalCosineKm('', 'JN45LL', DEFAULT_GRID_SPHERE_RADIUS_KM, km),
              'no MY GRID is never measured');
   CheckFalse(TryLocatorSphericalCosineKm('JN45LL', 'ZZ99', DEFAULT_GRID_SPHERE_RADIUS_KM, km),
              'ZZ99 is no locator');
   CheckFalse(TryLocatorSphericalCosineKm('JN45LL', 'JO6', DEFAULT_GRID_SPHERE_RADIUS_KM, km),
              'three characters is no locator');

   (* The four-character entry is untouched: the whole square's centre. *)
   CheckNear(4986.422, GridSphericalCosineKm('FN42', 'CM48', DEFAULT_GRID_SPHERE_RADIUS_KM),
             0.01, 'GridSphericalCosineKm unchanged');
end;

(* EUROPEAN VHF through its real scoring entry. The 9A band factors are not
   exercised here (NoStation has no country). *)
procedure TGridDistanceScoringTests.Test_EuropeanVHFScoresTheIARURule;
begin
   BeginTest('European VHF scores the IARU R1 rule');
   CheckEquals(847, PointsOf(EUROPEANVHF, 'JN45LL', 'JO62QM', Band2, CW, cpHIGH),
               'JN45LL -> JO62QM: 846.35 km is 847');
   CheckEquals(1189, PointsOf(EUROPEANVHF, 'JO20DB', 'IN55CC', Band2, CW, cpHIGH),
               'JO20DB -> IN55CC: 1188.97 km is 1189');
   CheckEquals(467, PointsOf(EUROPEANVHF, 'JO22', 'JN18', Band2, CW, cpHIGH),
               'four characters: 466.69 km is 467');
   CheckEquals(5, PointsOf(EUROPEANVHF, 'JN45LL', 'JN45LM', Band2, CW, cpHIGH),
               'neighbouring subsquares: 4.63 km is 5');
   CheckEquals(1, PointsOf(EUROPEANVHF, 'JN45LL', 'JN45LL', Band2, CW, cpHIGH),
               'the same locator: 0 km is 1');
   CheckEquals(0, PointsOf(EUROPEANVHF, 'JN45LL', '', Band2, CW, cpHIGH),
               'a blank locator scores nothing');
   CheckEquals(0, PointsOf(EUROPEANVHF, '', 'JN45LL', Band2, CW, cpHIGH),
               'no MY GRID scores nothing');
   CheckEquals(0, PointsOf(EUROPEANVHF, 'JN45LL', 'ZZ99', Band2, CW, cpHIGH),
               'a text that is no locator scores nothing');
end;

procedure TGridDistanceScoringTests.RunAllTests;
begin
   Test_StewPerrySponsorExample;
   Test_StewPerryMeasuresBetweenTheCentres;
   Test_StewPerryHasNoPerQSOPowerFactor;
   Test_StewPerryPowerFactorIsOnTheFinalScore;
   Test_StewPerryFinalScoreThroughTheContest;
   Test_TeslaTiers;
   Test_TeslaMeasuresBetweenTheCentres;
   Test_RTCSponsorExample;
   Test_ARRLDigiSponsorExample;
   Test_IARUKilometrePointsTruncateAndAddOne;
   Test_IARULocatorCentres;
   Test_EuropeanVHFScoresTheIARURule;
   Test_RadiusOfEarthMovesNoContestsPoints;
end;

end.
