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
  6378.16 km. The European VHF (the IARU Region 1 VHF+ rules) takes the
  default through TryLocatorSphericalCosineKm, between six-character LOCATOR
  centres. The rules' "factor of 111.2" km a degree is a radius of
  111.2 x 180 / Pi = 6371.29 km, NOT exactly the default (6371.4, the ruled
  radius): about 15 m at 850 km, which can move a truncation only for a
  distance within that of a whole kilometre. Kept on the one ruled radius
  (NY4I, 2026-12-14); open for NY4I.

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

(* THE SAME SPHERE BETWEEN THE CENTRES OF TWO SIX-CHARACTER LOCATORS -- the
  IARU Region 1 VHF+ rules (docs/ContestRules/IARU/
  Rules-IARU-R1-VHF-up-Contests.txt, "Scoring"): "The centre of each locator
  square is used", and the exchange is a "QTH locator (6 digit)". Where a
  four-character locator is received the rules add "MM" (50 MHz outside
  Region 1), so a four-character locator -- received or MY GRID -- is
  measured at the centre of its MM subsquare, not of the whole square.

  NOT A SECOND FORMULA: the same law of cosines as GridSphericalCosineKm,
  through one private core; only the centre differs, because the sponsor's
  locator differs. False, with aKm 0.0, when either text is not a grid
  (uGridShape.IsGoodLookingGrid, blanks trimmed): never measured. The same
  locator twice is True and 0.0. *)
function TryLocatorSphericalCosineKm(const Locator1, Locator2: string;
                                     aRadiusKm: Double;
                                     var aKm: Double): boolean;

(* THE SAME SPHERE, EACH GRID MEASURED AT ITS OWN MIDPOINT: a six-character
  locator at the center of its subsquare, a four-character one at the center
  of its whole square. The UKSMG Summer Es Contest (docs/ContestRules/UKSMG/
  rules.txt): "calculated from the midpoint of the large four-character grid
  square received". TryLocatorSphericalCosineKm puts a four-character one in
  the MM subsquare instead, as the IARU rules say, which is a few kilometers
  away. False, with aKm 0.0, when either text is not a grid. *)
function TryGridMidpointKm(const Grid1, Grid2: string;
                           aRadiusKm: Double;
                           var aKm: Double): boolean;

(* ONE POINT PER KILOMETRE, IARU STYLE: "the calculated distance in
  kilometres will be truncated to an integer value and 1 km will be added"
  (the IARU Region 1 VHF+ rules). 100.9 km is 101; exactly 100.0 is 101;
  0 km (the same locator) is 1. A negative distance cannot arise and is
  read as 0. *)
function KilometrePointsOf(aKm: Double): integer;

implementation

uses
   SysUtils,    // UpperCase
   Math,        (* ArcCos *)
   uGridShape;  (* FourCharacterGridSquareOf, IsGoodLookingGrid -- the one grid validity rule *)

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

(* The centre of a six-character locator's subsquare (2.5' of latitude by 5'
  of longitude cells: 1/24 and 1/12 of a degree), the caller having checked
  it is a grid and padded a four-character one with 'MM'. *)
procedure LocatorCentreDeg(const L: string; var Lat, Lon: Double);
var
   l6: string;
begin
   l6 := UpperCase(L);
   Lon := -180.0
        + (Ord(l6[1]) - Ord('A')) * 20.0
        + (Ord(l6[3]) - Ord('0')) *  2.0
        + (Ord(l6[5]) - Ord('A')) * (2.0 / 24.0)
        + (1.0 / 24.0);
   Lat :=  -90.0
        + (Ord(l6[2]) - Ord('A')) * 10.0
        + (Ord(l6[4]) - Ord('0')) *  1.0
        + (Ord(l6[6]) - Ord('A')) * (1.0 / 24.0)
        + (1.0 / 48.0);
end;

(* THE ONE LAW OF COSINES -- both entries above measure through it, from
  two centres in degrees. *)
function SphericalCosineKmBetweenDeg(Lat1, Lon1, Lat2, Lon2: Double;
                                     aRadiusKm: Double): Double;
var
   cosineSum : Double;
begin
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

function GridSphericalCosineKm(const Grid1, Grid2: string; aRadiusKm: Double): Double;
var
   square1, square2       : string;
   Lat1, Lon1, Lat2, Lon2 : Double;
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

   Result := SphericalCosineKmBetweenDeg(Lat1, Lon1, Lat2, Lon2, aRadiusKm);
end;

(* A locator as the IARU rules measure it: six characters, a four-character
  one with 'MM' added; '' when the text is not a grid. *)
function SixCharacterLocatorOf(const aText: string): string;
begin
   Result := Trim(aText);
   if not IsGoodLookingGrid(Result) then
      begin
      Result := '';
      Exit;
      end;

   if Length(Result) = 4 then
      begin
      Result := Result + 'MM';
      end;
end;

function TryLocatorSphericalCosineKm(const Locator1, Locator2: string;
                                     aRadiusKm: Double;
                                     var aKm: Double): boolean;
var
   locator6a, locator6b   : string;
   Lat1, Lon1, Lat2, Lon2 : Double;
begin
   aKm := 0.0;
   Result := False;

   locator6a := SixCharacterLocatorOf(Locator1);
   locator6b := SixCharacterLocatorOf(Locator2);
   if (locator6a = '') or (locator6b = '') then
      begin
      Exit;
      end;

   LocatorCentreDeg(locator6a, Lat1, Lon1);
   LocatorCentreDeg(locator6b, Lat2, Lon2);

   aKm := SphericalCosineKmBetweenDeg(Lat1, Lon1, Lat2, Lon2, aRadiusKm);
   Result := True;
end;

(* The midpoint of a text that is a grid of four or six characters. *)
function TryGridMidpointDeg(const aGrid: string; var Lat, Lon: Double): boolean;
var
   grid: string;
begin
   grid := Trim(aGrid);
   Result := IsGoodLookingGrid(grid);
   if Result then
      begin
      if Length(grid) = 4 then
         begin
         GridCenterDeg(grid, Lat, Lon);
         end
      else
         begin
         LocatorCentreDeg(grid, Lat, Lon);
         end;
      end;
end;

function TryGridMidpointKm(const Grid1, Grid2: string;
                           aRadiusKm: Double;
                           var aKm: Double): boolean;
var
   Lat1, Lon1, Lat2, Lon2 : Double;
begin
   aKm := 0.0;
   Lat1 := 0.0;
   Lon1 := 0.0;
   Lat2 := 0.0;
   Lon2 := 0.0;
   Result := TryGridMidpointDeg(Grid1, Lat1, Lon1) and
             TryGridMidpointDeg(Grid2, Lat2, Lon2);
   if Result then
      begin
      aKm := SphericalCosineKmBetweenDeg(Lat1, Lon1, Lat2, Lon2, aRadiusKm);
      end;
end;

function KilometrePointsOf(aKm: Double): integer;
begin
   if aKm < 0.0 then
      begin
      aKm := 0.0;
      end;

   (* Trunc is Int64; a distance on the Earth is far inside integer. *)
   Result := integer(Trunc(aKm)) + 1;
end;

end.
