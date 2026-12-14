unit uGridDistance;
{$I tr4w.inc}

(*
  Pure distances, in kilometres, between the CENTERS of two 4-character
  Maidenhead grid squares: GridHaversineKm (the RTC's, R = 6371 km) and
  GridSphericalCosineKm (the Makrothen RTTY Contest's, radius a parameter).

  Extracted from LOGGRID.RTCGridDistance (Issue #902, RTC contest scoring) so
  the math can be unit-tested without linking the heavy trdos LOGGRID unit.
  LOGGRID.RTCGridDistance is now a thin delegate to GridHaversineKm.

  Reference fixture from the RTC rules: FN36 -> DM18 = 3664.72 km.

  NOTE: distinct from LOGGRID.GetDistanceBetweenGrids, which pads 4-char grids
  with 'LL' (half-sub-square offset) and uses a Vincenty-style geodesic.  RTC
  rules require the geometric center of the 4-char square AND Haversine, so the
  two are numerically different by design.

  Uses utils_math.ArcTan2 (the x86 FPATAN inline-asm helper) deliberately, to
  keep bit-for-bit numeric parity with the original LOGGRID implementation. See
  uTestUtilsMath for the asm-freeze rationale ahead of the Phase 3 64-bit port.
*)

interface

// Haversine km between the centers of two 4-char Maidenhead grids.
// Returns 0.0 if either grid is shorter than 4 characters.
function GridHaversineKm(const Grid1, Grid2: string): Double;

(* THE SPHERICAL LAW OF COSINES between the CENTRES of two grid squares, on a
  sphere of radius aRadiusKm -- the Makrothen RTTY Contest's distance
  (docs/ContestRules/Makrothen/rules.txt, "Distance Calculation"; NY4I
  2026-12-14), written in the sponsor's own three-term form, in Double, so
  it gives the official log checker's figure (CM87 -> EL49 on 6378.16 km is
  3084.2234824787):

     acos(cos a1 cos b1 cos a2 cos b2 + cos a1 sin b1 cos a2 sin b2
          + sin a1 sin a2) * radius

  a = latitude, b = longitude, in radians.

  Each grid is read through uGridShape.FourCharacterGridSquareOf: case-blind,
  a six-character locator is measured by its four-character square (the
  rules measure squares), and a text that is not a grid (Q37: empty, short,
  malformed) answers 0.0 -- never a distance computed from garbage. The
  cosine sum is clamped to [-1, 1] so the same square is 0.0, not a NaN
  from rounding past 1.

  A SEPARATE FUNCTION FROM GridHaversineKm ON PURPOSE: the RTC's rules name
  the haversine and 6371 km, and its results must not move. The two share
  the square's centre (GridCenterDeg). *)
function GridSphericalCosineKm(const Grid1, Grid2: string; aRadiusKm: Double): Double;

implementation

uses
   SysUtils,    // UpperCase
   Math,        (* ArcCos *)
   uGridShape,  (* FourCharacterGridSquareOf -- the one grid validity rule *)
   utils_math;  // ArcTan2

const
   R_EARTH_KM = 6371.0;
   DEG2RAD    = Pi / 180.0;

procedure GridCenterDeg(const G: string; var Lat, Lon: Double);
var
   g4: string;
begin
   g4 := UpperCase(G);
   // 4-char Maidenhead: 20 deg lon field x 2 deg lon square;
   //                    10 deg lat field x 1 deg lat square.
   // Center = corner + half square width.
   Lon := -180.0
        + (Ord(g4[1]) - Ord('A')) * 20.0
        + (Ord(g4[3]) - Ord('0')) *  2.0
        + 1.0;
   Lat :=  -90.0
        + (Ord(g4[2]) - Ord('A')) * 10.0
        + (Ord(g4[4]) - Ord('0')) *  1.0
        + 0.5;
end;

function GridHaversineKm(const Grid1, Grid2: string): Double;
var
   Lat1, Lon1, Lat2, Lon2 : Double;
   dLat, dLon, A, C       : Double;
begin
   Result := 0.0;
   if (Length(Grid1) < 4) or (Length(Grid2) < 4) then
      begin
      Exit;
      end;

   GridCenterDeg(Grid1, Lat1, Lon1);
   GridCenterDeg(Grid2, Lat2, Lon2);

   Lat1 := Lat1 * DEG2RAD;
   Lat2 := Lat2 * DEG2RAD;
   dLat := Lat2 - Lat1;
   dLon := (Lon2 - Lon1) * DEG2RAD;

   A := Sin(dLat / 2.0) * Sin(dLat / 2.0)
      + Cos(Lat1) * Cos(Lat2) * Sin(dLon / 2.0) * Sin(dLon / 2.0);
   C := 2.0 * ArcTan2(Sqrt(A), Sqrt(1.0 - A));

   Result := R_EARTH_KM * C;
end;

function GridSphericalCosineKm(const Grid1, Grid2: string; aRadiusKm: Double): Double;
var
   square1, square2       : string;
   Lat1, Lon1, Lat2, Lon2 : Double;
   cosineSum              : Double;
begin
   Result := 0.0;

   square1 := FourCharacterGridSquareOf(Grid1);
   square2 := FourCharacterGridSquareOf(Grid2);
   if (square1 = '') or (square2 = '') then
      begin
      Exit;
      end;

   GridCenterDeg(square1, Lat1, Lon1);
   GridCenterDeg(square2, Lat2, Lon2);

   Lat1 := Lat1 * DEG2RAD;
   Lon1 := Lon1 * DEG2RAD;
   Lat2 := Lat2 * DEG2RAD;
   Lon2 := Lon2 * DEG2RAD;

   cosineSum := Cos(Lat1) * Cos(Lon1) * Cos(Lat2) * Cos(Lon2)
              + Cos(Lat1) * Sin(Lon1) * Cos(Lat2) * Sin(Lon2)
              + Sin(Lat1) * Sin(Lat2);

   if cosineSum > 1.0 then
      begin
      cosineSum := 1.0;
      end
   else if cosineSum < -1.0 then
      begin
      cosineSum := -1.0;
      end;

   Result := ArcCos(cosineSum) * aRadiusKm;
end;

end.
