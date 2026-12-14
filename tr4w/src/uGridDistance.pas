unit uGridDistance;
{$I tr4w.inc}

(*
  THE ONE DISTANCE A CONTEST SCORES BY (NY4I, 2026-12-14): kilometres between
  the CENTRES of two four-character Maidenhead grid squares, on a sphere.

  Every contest whose points are a grid distance and whose sponsor measures
  between square centres asks GridSphericalCosineKm, with the radius its
  sponsor names or, where the sponsor names none,
  DEFAULT_GRID_SPHERE_RADIUS_KM -- the radius settled after consultation
  with other contest loggers. The operator's RADIUS OF EARTH setting is NOT
  read here: it is a display setting (LOGGRID's distance and heading), and
  it must never move a contest's points.

  Users and their radii: Stew Perry, Tesla Memorial, ARRL Digital and the
  RU3AX Memorial take the default; the RTC states 6371 km (its rules'
  FN36 -> DM18 = 3664.72 km example); the Makrothen RTTY Contest states
  6378.16 km.

  NOTE: distinct from LOGGRID.GetDistanceBetweenGrids, which pads a 4-char
  grid with 'LL' (not the square's centre) and runs an ellipsoidal geodesic.
  Contests whose sponsor rule text is not in the tree still call that one.

  The haversine this unit held for the RTC (GridHaversineKm) was deleted on
  2026-12-14: on a sphere it is the same distance as the law of cosines
  below, and a measurement over every pair of square centres found no RTC
  tier boundary (2000, 4000, 8000 km) that the two place differently.
*)

interface

const
   (* THE RADIUS A GRID-DISTANCE CONTEST USES WHEN ITS SPONSOR NAMES NONE,
      in kilometres -- defined here and nowhere else. *)
   DEFAULT_GRID_SPHERE_RADIUS_KM = 6371.4;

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

  The one sphere function: every grid-distance contest that measures
  between square centres calls it (see the unit header). *)
function GridSphericalCosineKm(const Grid1, Grid2: string; aRadiusKm: Double): Double;

implementation

uses
   SysUtils,    // UpperCase
   Math,        (* ArcCos *)
   uGridShape;  (* FourCharacterGridSquareOf -- the one grid validity rule *)

const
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
