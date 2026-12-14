unit uTestMakrothenScoring;
{$I ..\..\src\tr4w.inc}

(* THE MAKROTHEN RTTY CONTEST'S QSO POINTS, AGAINST THE SPONSOR'S RULES
  (docs/ContestRules/Makrothen/rules.txt, "QSO Points" and "Distance
  Calculation"; NY4I 2026-12-14).

  The rules: a perfect sphere of radius 6378.16 km, the CENTRE of each
  four-character square, the spherical law of cosines in the sponsor's own
  form; the distance rounded DOWN is the "points per kilometer", then 40 m
  multiplies it by 1.5 and 80 m by 2.0, rounded DOWN again; two stations in
  the same square score 100 on every band with no band factor.

  The sponsor's worked example, pinned through the contest's real scoring
  entry (ScoreQSO, which runs the band check and the point overrides and
  then the class's CalculateQSOPoints): CM87 to EL49 is 3084.2234824787 km,
  so 3084 on 20/15/10 m, 4626 on 40 m and 6168 on 80 m -- in both
  directions. Also pinned: a six-character received grid is measured by its
  four-character square (the rules exchange four), and a received text that
  is no grid scores 0, as it has since Q37. *)

interface

uses
   uTR4WTestFramework;

type
   TMakrothenScoringTests = class(TTestCase)
   protected
      procedure CheckNear(expected, actual, tolerance: Double; const ctx: string);
      function PointsFor(const aMyGrid, aReceived: string; aBand: integer): integer;

      procedure Test_SponsorWorkedExampleOnEveryBand;
      procedure Test_SponsorWorkedExampleReverseDirection;
      procedure Test_SameSquareIsOneHundredOnEveryBand;
      procedure Test_SixCharacterReceivedGridIsItsSquare;
      procedure Test_NoGridScoresNothing;
      procedure Test_GridCaseDoesNotMatter;
      procedure Test_SponsorDistance;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils,
   VC,
   uContestBase,
   uContestRegistry,
   uContestMakrothen,
   uGridDistance,
   uTestContestObjects;   (* NoStation *)

procedure TMakrothenScoringTests.CheckNear(expected, actual, tolerance: Double;
                                           const ctx: string);
begin
   Check(Abs(expected - actual) <= tolerance,
         Format('%s: expected %.10f, got %.10f', [ctx, expected, actual]));
end;

(* aBand is a BandType's ordinal, so the table below can loop over it. *)
function TMakrothenScoringTests.PointsFor(const aMyGrid, aReceived: string;
                                          aBand: integer): integer;
var
   obj: TContestBase;
   station: TStationContext;
   qso: ContestExchange;
begin
   obj := ContestClassFor(MAKROTHEN).Create(ContestHandleOf(MAKROTHEN));
   try
      station := NoStation;
      station.MyGrid := aMyGrid;
      obj.SetStation(station);

      qso.Clear;
      qso.Mode := Digital;
      qso.Band := BandType(aBand);
      qso.QTHString := aReceived;
      qso.DomesticQTH := aReceived;
      (* Arrives holding 99, so a path that forgot to write the points
         cannot pass as a zero. *)
      qso.QSOPoints := 99;
      obj.ScoreQSO(qso);
      Result := qso.QSOPoints;
   finally
      obj.Free;
   end;
end;

procedure TMakrothenScoringTests.Test_SponsorWorkedExampleOnEveryBand;
begin
   BeginTest('Makrothen: CM87 to EL49, the sponsor''s worked example');
   CheckEquals(6168, PointsFor('CM87', 'EL49', Ord(Band80)), '80 m: 3084 x 2.0');
   CheckEquals(4626, PointsFor('CM87', 'EL49', Ord(Band40)), '40 m: 3084 x 1.5');
   CheckEquals(3084, PointsFor('CM87', 'EL49', Ord(Band20)), '20 m');
   CheckEquals(3084, PointsFor('CM87', 'EL49', Ord(Band15)), '15 m');
   CheckEquals(3084, PointsFor('CM87', 'EL49', Ord(Band10)), '10 m');
end;

procedure TMakrothenScoringTests.Test_SponsorWorkedExampleReverseDirection;
begin
   BeginTest('Makrothen: EL49 to CM87 scores the same');
   CheckEquals(6168, PointsFor('EL49', 'CM87', Ord(Band80)), '80 m reverse');
   CheckEquals(4626, PointsFor('EL49', 'CM87', Ord(Band40)), '40 m reverse');
   CheckEquals(3084, PointsFor('EL49', 'CM87', Ord(Band20)), '20 m reverse');
end;

procedure TMakrothenScoringTests.Test_SameSquareIsOneHundredOnEveryBand;
begin
   BeginTest('Makrothen: same square is 100 on every band, no band factor');
   CheckEquals(100, PointsFor('CM87', 'CM87', Ord(Band80)), '80 m same square');
   CheckEquals(100, PointsFor('CM87', 'CM87', Ord(Band40)), '40 m same square');
   CheckEquals(100, PointsFor('CM87', 'CM87', Ord(Band20)), '20 m same square');
   CheckEquals(100, PointsFor('CM87', 'CM87', Ord(Band15)), '15 m same square');
   CheckEquals(100, PointsFor('CM87', 'CM87', Ord(Band10)), '10 m same square');
   (* MY GRID may be stated with six characters; the square is its first four. *)
   CheckEquals(100, PointsFor('CM87wx', 'CM87', Ord(Band40)), 'six-character MY GRID, same square');
end;

procedure TMakrothenScoringTests.Test_SixCharacterReceivedGridIsItsSquare;
begin
   BeginTest('Makrothen: a six-character grid is measured by its square''s centre');
   CheckEquals(3084, PointsFor('CM87', 'EL49ab', Ord(Band20)), 'received EL49ab');
   CheckEquals(6168, PointsFor('CM87xx', 'EL49', Ord(Band80)), 'MY GRID CM87xx');
end;

procedure TMakrothenScoringTests.Test_NoGridScoresNothing;
begin
   BeginTest('Makrothen: no grid, no distance (Q37)');
   CheckEquals(0, PointsFor('CM87', '', Ord(Band20)), 'empty received grid');
   CheckEquals(0, PointsFor('CM87', '', Ord(Band80)), 'empty received grid, 80 m');
   CheckEquals(0, PointsFor('CM87', 'CT', Ord(Band40)), 'a received text that is no grid');
   CheckEquals(0, PointsFor('', 'EL49', Ord(Band20)), 'no MY GRID');
   CheckEquals(0, PointsFor('CM87', 'ZZ99', Ord(Band20)), 'four characters that are no grid');
   CheckEquals(0, PointsFor('', '', Ord(Band20)), 'neither grid: never the same-square 100');
end;

procedure TMakrothenScoringTests.Test_GridCaseDoesNotMatter;
begin
   BeginTest('Makrothen: a grid typed in lower case is the same square');
   CheckEquals(100, PointsFor('cm87', 'CM87', Ord(Band20)), 'lower-case MY GRID, same square');
   CheckEquals(3084, PointsFor('CM87', 'el49', Ord(Band20)), 'lower-case received grid');
end;

procedure TMakrothenScoringTests.Test_SponsorDistance;
begin
   BeginTest('Makrothen: the sponsor formula''s distance, CM87 to EL49');
   CheckNear(3084.2234824787,
             GridSphericalCosineKm('CM87', 'EL49', MAKROTHEN_EARTH_RADIUS_KM),
             1.0e-6, 'CM87 -> EL49');
   CheckNear(3084.2234824787,
             GridSphericalCosineKm('EL49', 'CM87', MAKROTHEN_EARTH_RADIUS_KM),
             1.0e-6, 'EL49 -> CM87');
   CheckNear(0.0, GridSphericalCosineKm('CM87', 'CM87', MAKROTHEN_EARTH_RADIUS_KM),
             1.0e-6, 'same square');
   CheckNear(0.0, GridSphericalCosineKm('CM87', 'CT', MAKROTHEN_EARTH_RADIUS_KM),
             0.0, 'no grid');
end;

procedure TMakrothenScoringTests.RunAllTests;
begin
   Test_SponsorWorkedExampleOnEveryBand;
   Test_SponsorWorkedExampleReverseDirection;
   Test_SameSquareIsOneHundredOnEveryBand;
   Test_SixCharacterReceivedGridIsItsSquare;
   Test_NoGridScoresNothing;
   Test_GridCaseDoesNotMatter;
   Test_SponsorDistance;
end;

end.
