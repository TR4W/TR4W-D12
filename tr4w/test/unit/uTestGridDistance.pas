unit uTestGridDistance;
{$I ..\..\src\tr4w.inc}

(*
  Unit tests for uGridDistance.GridSphericalCosineKm -- THE ONE SPHERE
  between the centres of two 4-character Maidenhead grid squares
  (2026-12-14). Until then the RTC had its own haversine here (Issue #902);
  the two are the same great-circle distance, and the RTC's own example is
  kept as the fixture, on the RTC's 6371 km.

  The headline fixture FN36 -> DM18 = 3664.72 km comes straight from the RTC
  rules. The same pair on the default sphere (DEFAULT_GRID_SPHERE_RADIUS_KM)
  is 3664.95 km.
*)

interface

uses
   SysUtils, uTR4WTestFramework, uGridDistance;

type
   TGridDistanceTests = class(TTestCase)
   protected
      procedure CheckNear(expected, actual, tolerance: Double; const ctx: string);

      procedure Test_FN36_to_DM18_RulesFixture;
      procedure Test_Symmetry;
      procedure Test_SameGrid_IsZero;
      procedure Test_ShortGrid_ReturnsZero;
      procedure Test_CaseInsensitive;
      procedure Test_LongGrid_UsesFirstFour;
   public
      procedure RunAllTests; override;
   end;

implementation

procedure TGridDistanceTests.CheckNear(expected, actual, tolerance: Double;
                                       const ctx: string);
var
   diff: Double;
begin
   diff := Abs(expected - actual);
   if diff <= tolerance then
      begin
      Check(True, '');
      end
   else
      begin
      Check(False, Format('%s: expected %.4f, got %.4f (diff %.4f, tol %.4f)',
                          [ctx, expected, actual, diff, tolerance]));
      end;
end;

procedure TGridDistanceTests.Test_FN36_to_DM18_RulesFixture;
begin
   BeginTest('Test_FN36_to_DM18_RulesFixture');
   (* The RTC rules' reference value, to its two published decimals. *)
   CheckNear(3664.72, GridSphericalCosineKm('FN36', 'DM18', 6371.0), 0.005, 'FN36->DM18');
   CheckNear(3664.95, GridSphericalCosineKm('FN36', 'DM18', DEFAULT_GRID_SPHERE_RADIUS_KM),
             0.005, 'FN36->DM18 on the default sphere');
end;

procedure TGridDistanceTests.Test_Symmetry;
begin
   BeginTest('Test_Symmetry');
   (* Distance is symmetric: d(A,B) = d(B,A). *)
   CheckNear(GridSphericalCosineKm('FN36', 'DM18', 6371.0),
             GridSphericalCosineKm('DM18', 'FN36', 6371.0), 1.0e-9, 'symmetry');
end;

procedure TGridDistanceTests.Test_SameGrid_IsZero;
begin
   BeginTest('Test_SameGrid_IsZero');
   (* Center-to-center distance of a grid with itself is exactly 0. *)
   CheckNear(0.0, GridSphericalCosineKm('EL88', 'EL88', 6371.0), 1.0e-9, 'EL88->EL88');
end;

procedure TGridDistanceTests.Test_ShortGrid_ReturnsZero;
begin
   BeginTest('Test_ShortGrid_ReturnsZero');
   (* Guard: a text that is not a grid on either side returns 0. *)
   CheckNear(0.0, GridSphericalCosineKm('FN3', 'DM18', 6371.0), 0.0, 'short grid1');
   CheckNear(0.0, GridSphericalCosineKm('FN36', 'DM', 6371.0),  0.0, 'short grid2');
   CheckNear(0.0, GridSphericalCosineKm('', '', 6371.0),        0.0, 'both empty');
end;

procedure TGridDistanceTests.Test_CaseInsensitive;
begin
   BeginTest('Test_CaseInsensitive');
   (* FourCharacterGridSquareOf is case-blind, so lowercase grids match. *)
   CheckNear(GridSphericalCosineKm('FN36', 'DM18', 6371.0),
             GridSphericalCosineKm('fn36', 'dm18', 6371.0), 1.0e-9, 'case-insensitive');
end;

procedure TGridDistanceTests.Test_LongGrid_UsesFirstFour;
begin
   BeginTest('Test_LongGrid_UsesFirstFour');
   (* A 6-char grid is measured by its 4-char square's centre. *)
   CheckNear(GridSphericalCosineKm('FN36', 'DM18', 6371.0),
             GridSphericalCosineKm('FN36ux', 'DM18qr', 6371.0), 1.0e-9, '6-char uses first 4');
end;

procedure TGridDistanceTests.RunAllTests;
begin
   Test_FN36_to_DM18_RulesFixture;
   Test_Symmetry;
   Test_SameGrid_IsZero;
   Test_ShortGrid_ReturnsZero;
   Test_CaseInsensitive;
   Test_LongGrid_UsesFirstFour;
end;

end.
