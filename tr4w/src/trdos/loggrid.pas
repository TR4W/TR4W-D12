{
 Copyright Larry Tyree, N6TR, 2011,2012,2013,2014,2015.

 This file is part of TR4W    (TRDOS)

 TR4W is free software: you can redistribute it and/or
 modify it under the terms of the GNU General Public License as
 published by the Free Software Foundation, either version 2 of the
 License, or (at your option) any later version.

 TR4W is distributed in the hope that it will be useful,
 but WITHOUT ANY WARRANTY; without even the implied warranty of
 MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 GNU General Public License for more details.

 You should have received a copy of the GNU General
     Public License along with TR4W.  If not, see
 <http: www.gnu.org/licenses/>.
 }
unit LogGrid;
{$I ..\tr4w.inc}

{$IMPORTEDDATA OFF}

{ Minus lon is east }

interface

uses
  StrUtils,
  TF,
  VC,
  utils_text,
  utils_math,
  uTR4WStrings;

(* DistanceDisplayType MOVED to uSettingsModel, 2026-09-13 -- it described a
  SETTING. Nothing else in this unit declares a type, so the section went
  with it. *)

function ConvertLatLonToGrid(Lat, Lon: REAL): GridString;
(* GRID ARGUMENTS ARE string, NOT GridString, SINCE 2026-09-12.

  The operator's own grid left this unit for Settings.My.Grid, which is a
  native string, and a string handed to a GridString parameter is a
  NARROWING conversion at every one of the thirty-odd call sites. Widening
  the parameter instead costs nothing: every other caller passes a
  ShortString, and a ShortString handed to a string parameter widens
  silently and correctly.

  ConvertLatLonToGrid still RETURNS GridString, deliberately -- its result
  is assigned to GridString fields in CTY.DAT records, and widening a
  return type moves the narrowing rather than removing it. *)
function GetBeamHeading(MyGrid, HisGrid: string): integer;
(* THE TWO ELLIPSOID DISTANCES, km, rounded (2026-12-14).

  GetDistanceBetweenGrids is the SCORING one: it measures on the built-in
  equatorial radius (6378137 m) whatever the operator's RADIUS OF EARTH
  says, so that setting never moves a contest's points. The contests that
  still score by it are those whose sponsor text is not in the tree; a
  contest whose sponsor measures between square centres on a sphere asks
  uGridDistance.GridSphericalCosineKm instead.

  GetDisplayDistanceBetweenGrids is the SAME measurement on the operator's
  RADIUS OF EARTH (0 = the built-in radius): the distance SHOWN beside a
  call. Nothing scores by it. *)
function GetDistanceBetweenGrids(Grid1, Grid2: string): integer;
function GetDisplayDistanceBetweenGrids(Grid1, Grid2: string): integer;
function GetEuropeanDistanceBetweenGrids(Grid1, Grid2: string): integer;
procedure GetLatLon(Grid: string; var Lat, Lon: REAL);
function GetSunriseSunsetString(Lat: REAL; Lon: REAL): string;
function LooksLikeAGeoCoordinates(Coordinates: Str40; var LatValue, LongValue: integer): boolean;
//function LooksLikeRadio160Square(Square: Str20): boolean;

(* THIS UNIT NOW EXPORTS NO STATE AT ALL. RadiusOfEarth went on 2026-09-12
  and DistanceMode on 2026-09-13; both are settings and both are properties
  on Settings now. What is left is grid arithmetic, which is what the unit
  was always for. *)

implementation

uses
   uSettingsModel,   (* Settings.GridMap.RadiusOfEarth *)
   uGridShape;       (* IsGoodLookingGrid -- Q37 *)

const
  (* The built-in equatorial radius, metres (K6SE, Dec '98): the scoring
    distance's radius, and the display's when RADIUS OF EARTH is 0. *)
  DefaultRadiusOfEarth                  = 6378137.0;

(* THE OPERATOR'S RADIUS OF EARTH, in metres -- the DISPLAY's radius only
  (the distance and heading shown beside a call). A positive setting is km;
  anything else is the built-in radius. *)
function DisplayRadiusOfEarthM: REAL;
begin
  if Settings.GridMap.RadiusOfEarth > 0 then
     begin
     Result := Settings.GridMap.RadiusOfEarth * 1000;
     end
  else
     begin
     Result := DefaultRadiusOfEarth;
     end;
end;

(* CONVERTS A GRID TO THE LAT/LON OF ITS CENTRE -- AND REFUSES ONE THAT IS NOT
  A GRID. Q37 (NY4I, 2026-10-15): this read characters 1 to 6 of whatever it
  was handed, so a grid shorter than four (an empty QTH reached it as 'LL')
  was read past its end and a malformed grid's distance followed the heap --
  identical ALRS QSOs scored 43, 42 and 42. Now a text that is not a grid
  (uGridShape.IsGoodLookingGrid, the predicate the grid exchange parsers
  refuse a typed one by) answers False with Lat and Lon 0, and is never read:
  "a malformed grid should never have been logged", and one a log already
  holds scores as no distance. *)
function ConvertGridToLatLon(Grid: string; var Lat, Lon: REAL): boolean;

var
  LonMin, londeg, latmin, latdeg        : REAL;
//  GR                                    : GridRec;
begin
{
  asm
    mov eax, Grid
    mov dword ptr GR, eax
  end;
}
  Lat := 0;
  Lon := 0;
  Result := IsGoodLookingGrid(Grid);
  if not Result then
     begin
     Exit;
     end;
  Grid := UpperCase(Grid);

  (* PAD A FOUR-CHARACTER GRID TO SIX, BY APPENDING.

    This wrote Grid[5] and Grid[6] directly, which on a ShortString leaves
    the LENGTH BYTE saying four while the two characters sit past the end.
    It read back correctly only because indexing a ShortString is not
    bounds-checked. Concatenation says the same thing and means it. *)
  if length(Grid) = 4 then
     begin
     Grid := Grid + 'LL';
     end;

  LonMin := (5 * (Ord(Grid[5]) - Ord('A'))) + 2.5; { center }
  londeg := 180 - (20 * (Ord(Grid[1]) - Ord('A'))) { tens of deg }
    - (2 * (Ord(Grid[3]) - Ord('0'))); { two deg }

  Lon := londeg - (LonMin / 60);

  latdeg := -90 + (10 * (Ord(Grid[2]) - Ord('A'))) { tens of deg }
    + (Ord(Grid[4]) - Ord('0')); { degrees }

  latmin := 2.5 * (Ord(Grid[6]) - Ord('A')) { minutes }
    + 1.25; { for center }

  Lat := latdeg + (latmin / 60);
end;

function ConvertLatLonToGrid(Lat, Lon: REAL): GridString;

{ This procedure will convert a latitude and longitude to a grid square. }
{ Minus lat is east }

var
  c                                     : integer;

  G4, { R, M,} L4                       : REAL;
  m1, m2, m3, m4, m5, m6                : AnsiChar;
//  GR                                    : GridRec;
begin
  { First we do the longitude stuff - chars 1 3 and 5 }

  G4 := 180 - Lon;

  c := Trunc(G4 / 20); { Get first letter of Grid }
  m1 := AnsiChar(c + Ord('A'));

  G4 := G4 - c * 20; { Remove that compoenent }

  c := Trunc(G4 / 2); { Get third letter of Grid}
  m3 := AnsiChar(c + Ord('0'));

  G4 := G4 - c * 2; { Remove that component }

  c := Trunc(G4 / (2 / 24)); { Get fifth letter }
  m5 := AnsiChar(c + Ord('A'));

  { Similar process for longitude }

  L4 := Lat + 90;

  c := Trunc(L4 / 10);
  m2 := AnsiChar(c + Ord('A'));

  L4 := L4 - c * 10;

  c := Trunc(L4);
  m4 := AnsiChar(c + Ord('0'));

  L4 := L4 - c;

  c := Trunc(L4 / (1 / 24));
  m6 := AnsiChar(c + Ord('A'));
{
  GR[1] := m1;
  GR[2] := m2;
  GR[3] := m3;
  GR[4] := m4;
  RESULT := PDWORD(@GR)^;
}
  ConvertLatLonToGrid := m1 + m2 + m3 + m4 + m5 + m6;
end;

procedure Calc_GeoDist(MyLat, MyLon, HisLat, HisLon: REAL;
  aEquatorialRadiusM: REAL; var Az, Baz, Dist: REAL);

{Taken directly from:       }
{Thomas, P.D., 1970, Spheroidal geodesics, reference systems,}
{    & local geometry, U.S. Naval Oceanographic Office SP-138,}
{    165 pp.}

{ assumes North Latitude and East Longitude are positive}

{MyLat, MyLon = MyLat, MyLon}
{HisLat, HisLon = HisLat, HisLon}
{Az, BAz = direct & reverse azimuith}
{Dist = Dist (km); Deg = central angle, discarded }

const
  {     AL = 6378206.4;   { Clarke 1866 ellipsoid - Equatorial radius in km }
  {     BL = 6356583.8;   { Polar radius in km }

  BL                                    = 6356752.3; { Calculated from K6SE data - Dec '98 - no longer used }

  f                                     = 1.0 / 298.257223563; { Flattening constant based on actual Earth size }
  BDA                                   = 1.0 - f; { Polar diameter divided by equatorial diameter }

  D2R                                   = PI / 180.0; { degrees to radians conversion factor }
  Pi2                                   = 2.0 * PI;

label
  1, 2, 3, 4, 5, 6, 7, 8, 9;

var
  P1R, P2R,
    L1R, L2R,
    DLR,
    T1R, T2R,
    TM, DTM,
    STM, CTM,
    SDTM, CDTM,
    KL, KK,
    SDLMR, TL,
    CD, DL, SD,
    t, U, V, d, X, e, Y, a,
    FF64, TDLPM,
    HAPBR, HAMBR,
    al, A1M2, A2M1                      : REAL;

begin
  (* THE RADIUS IS THE CALLER'S (2026-12-14): the scoring distance passes
    DefaultRadiusOfEarth, the display distance the operator's setting. *)
  al := aEquatorialRadiusM;

  P1R := MyLat * D2R;
  P2R := HisLat * D2R;
  L1R := -MyLon * D2R;
  L2R := -HisLon * D2R;

  DLR := L2R - L1R;
  T1R := ArcTan(BDA * Tan(P1R));
  T2R := ArcTan(BDA * Tan(P2R));

  TM := (T1R + T2R) / 2.0;
  DTM := (T2R - T1R) / 2.0;
  STM := SIN(TM);
  CTM := cos(TM);
  SDTM := SIN(DTM);
  CDTM := cos(DTM);
  SDLMR := SIN(DLR / 2.0);

  TL := SDTM * SDTM + SDLMR * SDLMR * (CDTM * CDTM - STM * STM);
  CD := 1.0 - 2.0 * TL;


  KL := STM * CDTM;
  KK := SDTM * CTM;
  TL := SDTM * SDTM + SDLMR * SDLMR * (CDTM * CDTM - STM * STM);
  DL := ArcCos(CD);
  SD := SIN(DL);

  { Anti divide by zero techniques }

  if SD = 0 then
     begin
     SD := 0.000000001;
     end;

  t := DL / SD;
  U := 2.0 * KL * KL / (1.0 - TL);

  { Anti divide by zero techniques }

  if TL = 0 then
     begin
     TL := 0.000000001;
     end;

  V := 2.0 * KK * KK / TL;
  d := 4.0 * t * t;
  X := U + V;
  e := -2.0 * CD;
  Y := U - V;
  a := -d * e;
  FF64 := f * f / 64.0;
  Dist := al * SD * (t - (f / 4.0) * (t * X - Y) + FF64 * (X * (a + (t - (a + e) / 2.0) * X) + Y * (-2.0 * d + e * Y) + d * X * Y)) / 1000.0;
  TDLPM := Tan((DLR + (-((e * (4.0 - X) + 2.0 * Y) * ((f / 2.0) * t + FF64 * (32.0 * t + (a - 20.0 * t) * X - 2.0 * (d + 2.0) * Y)) / 4.0) * Tan(DLR))) / 2.0);
  HAPBR := ArcTan2 {ATan2}(SDTM, (CTM * TDLPM));
  HAMBR := ArcTan2 {ATan2}(CDTM, (STM * TDLPM));
  A1M2 := Pi2 + HAMBR - HAPBR;
  A2M1 := Pi2 - HAMBR - HAPBR;

  1:
  if (A1M2 >= 0.0) and (A1M2 < Pi2) then
     begin
     goto 5
     end
  else
     begin
     goto 2;
     end;

  2:
  if A1M2 >= Pi2 then
     begin
     goto 3
     end
  else
     begin
     goto 4;
     end;

  3: A1M2 := A1M2 - Pi2;
  goto 1;

  4: A1M2 := A1M2 + Pi2;
  goto 1;

  5:
  if (A2M1 >= 0.0) and (A2M1 < Pi2) then
     begin
     goto 9
     end
  else
     begin
     goto 6;
     end;

  6:
  if A2M1 >= Pi2 then
     begin
     goto 7
     end
  else
     begin
     goto 8;
     end;

  7: A2M1 := A2M1 - Pi2;
  goto 5;

  8: A2M1 := A2M1 + Pi2;
  goto 5;

  9: Az := A1M2 / D2R;
  Baz := A2M1 / D2R;

end; {Calc_GeoDist}

function GridEllipsoidDistance(Grid1, Grid2: string; aEquatorialRadiusM: REAL): integer;

(* This function returns the distance between the two grids specified in
  kilometers, on an ellipsoid of the given equatorial radius in metres. *)

var
  Lat1, Lat2, Lon1, Lon2                : REAL;
  ShortHeading, LongHeading, Distance   : REAL;

begin
  (* NO DISTANCE TO OR FROM A TEXT THAT IS NOT A GRID -- Q37. This padded
    anything that was not six characters with 'LL' and measured it, so an
    empty grid became 'LL' and was read past its end, and 'CT' became
    'CTLLLL' and was measured as letters. Both are 0 now, the answer the
    callers already give two identical grids. *)
  if (not IsGoodLookingGrid(Grid1)) or (not IsGoodLookingGrid(Grid2)) then
     begin
     GridEllipsoidDistance := 0;
     Exit;
     end;

  if length(Grid1) <> 6 then
     begin
     Grid1 := Grid1 + 'LL';
     end;
  Grid1 := UpperCase(Grid1);

  if length(Grid2) <> 6 then
     begin
     Grid2 := Grid2 + 'LL';
     end;
  Grid2 := UpperCase(Grid2);

  if Grid1 = Grid2 then
     begin
     GridEllipsoidDistance := 0;
     Exit;
     end;

  ConvertGridToLatLon(Grid1, Lat1, Lon1);
  ConvertGridToLatLon(Grid2, Lat2, Lon2);

  Calc_GeoDist(Lat1, Lon1, Lat2, Lon2, aEquatorialRadiusM,
     ShortHeading, LongHeading, Distance);
  GridEllipsoidDistance := round(Distance);
end;

function GetDistanceBetweenGrids(Grid1, Grid2: string): integer;
begin
   (* SCORING: the built-in radius, never the setting -- see the interface. *)
   Result := GridEllipsoidDistance(Grid1, Grid2, DefaultRadiusOfEarth);
end;

function GetDisplayDistanceBetweenGrids(Grid1, Grid2: string): integer;
begin
   Result := GridEllipsoidDistance(Grid1, Grid2, DisplayRadiusOfEarthM);
end;

function GetEuropeanDistanceBetweenGrids(Grid1, Grid2: string): integer;

const
  r                                     = PI / 180; {to Radian}
  {     RZ=(180 * 111.2)/PI;}
  RZ                                    = 6369; {produces same results as DL2NBU, LOCATOR 9.97b and others }
var
  c1, c2, N1, N2, C3, C4, CC1, CC2, NN1, NN2, CC3, CC4: integer;
  X, KM, a, b, FX, FY                   : REAL;
begin
  Result := 0;
  (* NO DISTANCE TO OR FROM A TEXT THAT IS NOT A GRID -- Q37. Only an EMPTY
    grid was refused here, and characters 5 and 6 were read whatever the
    length, so a four-character grid was read past its end. A grid that is
    not one is refused, and a four-character one is centred ('LL') as
    GetDistanceBetweenGrids centres it. *)
  if (not IsGoodLookingGrid(Grid1)) or (not IsGoodLookingGrid(Grid2)) then
     begin
     Exit;
     end;
  if length(Grid1) = 4 then
     begin
     Grid1 := Grid1 + 'LL';
     end;
  if length(Grid2) = 4 then
     begin
     Grid2 := Grid2 + 'LL';
     end;

  Grid1 := UpperCase(Grid1);
  Grid2 := UpperCase(Grid2);

  c1 := Ord(Grid1[1]) - 74;
  c2 := Ord(Grid1[2]) - 74;
  N1 := Ord(Grid1[3]) - 48;
  N2 := Ord(Grid1[4]) - 48;
  C3 := Ord(Grid1[5]) - 65;
  C4 := Ord(Grid1[6]) - 65;
  CC1 := Ord(Grid2[1]) - 74;
  CC2 := Ord(Grid2[2]) - 74;
  NN1 := Ord(Grid2[3]) - 48;
  NN2 := Ord(Grid2[4]) - 48;
  CC3 := Ord(Grid2[5]) - 65;
  CC4 := Ord(Grid2[6]) - 65;
  a := r * (c1 * 20 + N1 * 2 + C3 / 12);
  b := r * (c2 * 10 + N2 + C4 / 24);
  FX := r * (CC1 * 20 + NN1 * 2 + CC3 / 12);
  FY := r * (CC2 * 10 + NN2 + CC4 / 24);
  X := SIN(b) * SIN(FY) + cos(b) * cos(FY) * cos(FX - a);
  KM := RZ * ArcTan(Sqrt(1 - SQR(X)) / X) + 0.5;
  GetEuropeanDistanceBetweenGrids := round(KM);

end;

function GetBeamHeading(MyGrid, HisGrid: string): integer;

var
  Lat1, Lat2, Lon1, Lon2                : REAL;
  ShortHeading, LongHeading, Distance   : REAL;

begin
  Result := -1; //wli
  (* NO HEADING TO OR FROM A TEXT THAT IS NOT A GRID -- Q37; the length
    alone was tested, so 'ZZ99' was measured as a grid. *)
  if (not IsGoodLookingGrid(MyGrid)) or (not IsGoodLookingGrid(HisGrid)) then
     begin
     Exit;
     end;

//  if (length(MyGrid) <> 4) and (length(MyGrid) <> 6) then Exit;
//  if (length(HisGrid) <> 4) and (length(HisGrid) <> 6) then Exit;

  if length(MyGrid) <> 6 then
     begin
     MyGrid := MyGrid + 'LL';
     end;
  MyGrid := UpperCase(MyGrid);

  if length(HisGrid) <> 6 then
     begin
     HisGrid := HisGrid + 'LL';
     end;
  HisGrid := UpperCase(HisGrid);

  if HisGrid = MyGrid then
     begin
     GetBeamHeading := 0;
     Exit;
     end;

  ConvertGridToLatLon(MyGrid, Lat1, Lon1);
  ConvertGridToLatLon(HisGrid, Lat2, Lon2);

  Calc_GeoDist(Lat1, Lon1, Lat2, Lon2, DisplayRadiusOfEarthM,
     ShortHeading, LongHeading, Distance);
  GetBeamHeading := round(ShortHeading);
end;

procedure GetLatLon(Grid: string; var Lat, Lon: REAL);


begin
//  if length(Grid) <> 6 then Grid := Grid + 'LL';
//  strU(@Grid);
  ConvertGridToLatLon(Grid, Lat, Lon);
end;

function DayOfYear(Year, Month, Day: Word): integer;

var
  TempDay                               : integer;

begin
  TempDay := Trunc((30.55556 * Month) + Day - 30);

  Year := Year mod 100;

  if Month > 2 then
    if (Year mod 4 = 0) and (Year <> 0) then { Leap year }
       begin
       TempDay := TempDay - 1
       end
    else
       begin
       TempDay := TempDay - 2;
       end;
  DayOfYear := TempDay;
end;

function CalculateTime(Year: integer;
  Month: integer;
  Day: integer;
  Lat: REAL;
  Lon: REAL;
  Sunrise: boolean;
  var Hours: integer; var Minutes: integer): boolean;

var
  DOY                                   : Word;
  Doy1, UTC, UTCrad, T1, T2, T3, q, DECSol, Anm, RAsol, LONsol: REAL;


begin
  Lat := Lat * PI / 180;

  DOY := DayOfYear(Year, Month, Day);

  if Sunrise then
     begin
     Doy1 := DOY + Lon / 360.0 + 0.25
     end
  else
     begin
     Doy1 := DOY + Lon / 360.0 + 0.75;
     end;

  { Calculate Solar Mean Anomaly - Anm }

  Anm := (0.017202 * Doy1) - 0.0574039;

  { anm = 0.017202*doy1 - 0.0574039; }

  { Calculate Solar True Longitude - LONsol }

  LONsol := Anm + (0.033405 * SIN(Anm)) + (3.49066E-04 * SIN(2 * Anm)) + 4.93289;

  { lonsol = anm + 0.0334405 * sin(anm) +
                   3.49066e-4 * sin(2*anm) +
                   4.93289; }

  { Force LONsol to be in the range 0 to 2pi by adding/subtracting 2pi }

  while LONsol > (2 * PI) do
     begin
     LONsol := LONsol - (2 * PI);
     end;

  while LONsol < 0 do
     begin
     LONsol := LONsol + (2 * PI);
     end;

  {   if (lonsol<0)
   lonsol += (2*PI);

      if (lonsol>(2*PI))
   lonsol -= (2*PI); }

  { Calculate Solar RightAscension - RAsol }

  RAsol := ArcTan(0.91746 * (SIN(LONsol) / cos(LONsol)));

  if (LONsol >= 0) and (LONsol <= (PI / 2)) then
     begin
     RAsol := RAsol + (0 * PI)
     end
  else
    if (LONsol > (PI / 2)) and (LONsol <= (3 * PI) / 2) then
       begin
       RAsol := RAsol + (1 * PI)
       end
    else
      if (LONsol > ((3 * PI) / 2)) then
         begin
         RAsol := RAsol + (2 * PI);
         end;

  {   if (lonsol<(PI/2))
   k1 = 0;
      else if (lonsol>(3*PI/2))
   k1 = 2;
      else k1 = 1; }

  {   rasol = atan(0.91746*tan(lonsol)) + k1*PI; }

  { Calculate Solar Declination - DECsol }

  q := 0.39872 * SIN(LONsol);

  DECSol := q / Sqrt(1 - (q * q));

  {   q = 0.39872*sin(lonsol);
      decsol = q/sqrt(1 - q*q); }

  { Calculate Local Apparent Time for Desired Event - T3 }

  T1 := -0.01483 / (cos(ArcTan(DECSol)) * cos(Lat)) - DECSol * Tan(Lat);

  {   t1 = -0.01483/(cos(atan(decsol))*cos(lat)) - decsol*tan(lat); }

  if (T1 > 1) or (T1 < -1) then
     begin
     CalculateTime := False;
     Exit;
     end;

  T2 := -ArcTan(T1 / Sqrt(1 - (T1 * T1))) + (PI / 2);

  if Sunrise then
     begin
     T2 := (2 * PI) - T2;
     end;

  {   t2 = -atan(t1/sqrt(1 - t1*t1)) + PI/2;
      if (sr == TRUE)
   t2 = 2*PI - t2; }

  T3 := T2 + RAsol - (0.0172028 * Doy1) - 1.73364;

  {   t3 = t2 + rasol - 0.0172028*doy - 1.73364; }

  UTCrad := T3 + Lon * PI / 180;

  if UTCrad < 0 then
     begin
     UTCrad := UTCrad + 2 * PI;
     end;
  if UTCrad > 2 * PI then
     begin
     UTCrad := UTCrad - 2 * PI;
     end;

  {   utcrad = t3 + lon*PI/180;
      if (utcrad < 0)
   utcrad += (2*PI);
      if (utcrad >(2*PI))
   utcrad -= (2*PI);  }

  UTC := UTCrad * 12 / PI;

  {   utc = utcrad*12/PI;
      utc_hr = (int)(utc);
      utc_min = 60.0*(utc - utc_hr); }

  Hours := round(Int(UTC));
  Minutes := round(Frac(UTC) * 60);

  if Minutes = 60 then
     begin
     Minutes := 0;
     inc(Hours);

     if Hours = 24 then
        begin
        Hours := 0;
        end;
     end;
  Result := True; //wli
end;

function GetSunriseSunsetString(Lat: REAL; Lon: REAL): string;

var
  Year, Month, Day, DayOfWeek           : Word;
  HourString, MinuteString, SunString   : Str80;
  Hour, Minute                          : integer;

begin
  GetDate(Year, Month, Day, DayOfWeek);

  if CalculateTime(Year, Month, Day, Lat, Lon, True, Hour, Minute) then
     begin
     Str(Hour, HourString);
     Str(Minute, MinuteString);
     if length(HourString) = 1 then
        begin
        HourString := '0' + HourString;
        end;
     if length(MinuteString) = 1 then
        begin
        MinuteString := '0' + MinuteString;
        end;
     SunString := HourString + MinuteString + 'z/';
     end
  else
     begin
     if Lat > 0 then
        begin
        if (Month >= 3) and (Month <= 9) then
           begin
           GetSunriseSunsetString := TC_ALLSUN
           end
        else
           begin
           GetSunriseSunsetString := TC_ALLDARK;
           end;
        end
     else
       if (Month >= 3) and (Month <= 9) then
          begin
          GetSunriseSunsetString := TC_ALLDARK
          end
       else
          begin
          GetSunriseSunsetString := TC_ALLSUN;
          end;
     Exit;
     end;

  if CalculateTime(Year, Month, Day, Lat, Lon, False, Hour, Minute) then
     begin
     Str(Hour, HourString);
     Str(Minute, MinuteString);
     if length(HourString) = 1 then
        begin
        HourString := '0' + HourString;
        end;
     if length(MinuteString) = 1 then
        begin
        MinuteString := '0' + MinuteString;
        end;

     SunString := SunString + HourString + MinuteString + 'z';
     end
  else
     begin
     if Lat > 0 then
        begin
        if (Month >= 3) and (Month <= 9) then
           begin
           GetSunriseSunsetString := TC_ALLSUN
           end
        else
           begin
           GetSunriseSunsetString := TC_ALLDARK;
           end;
        end
     else
       if (Month >= 3) and (Month <= 9) then
          begin
          GetSunriseSunsetString := TC_ALLDARK
          end
       else
          begin
          GetSunriseSunsetString := TC_ALLSUN;
          end;
     Exit;
     end;

  GetSunriseSunsetString := SunString;
end;


function LooksLikeAGeoCoordinates(Coordinates: Str40; var LatValue, LongValue: integer): boolean;
var

  LatPos                                : Cardinal;
  CharPosition                          : Cardinal;
  ConvResult                            : integer;
  TempStr10                             : Str10;
  {
      Number = Lat LatChar Lon LonChar = 51n59o
  }

begin
  Result := False;
  if length(Coordinates) < 4 then Exit;
  LatPos := 0;
  for CharPosition := 2 to 3 do
    if (Coordinates[CharPosition] = 'N') or (Coordinates[CharPosition] = 'S') then
       begin
       LatPos := CharPosition;
       end;

  if LatPos = 0 then Exit;
  if (Coordinates[length(Coordinates)] <> 'O') and
  (Coordinates[length(Coordinates)] <> 'E') and
  (Coordinates[length(Coordinates)] <> 'W') then Exit;

  TempStr10 := Copy(Coordinates, 1, LatPos - 1);
  ValChecked(TempStr10, LatValue, ConvResult);
  if ConvResult <> 0 then Exit;
  if LatValue > 89 then Exit;
  if length(TempStr10) > 2 then Exit;

  TempStr10 := Copy(Coordinates, LatPos + 1, length(Coordinates) - LatPos - 1);
  ValChecked(TempStr10, LongValue, ConvResult);
  if ConvResult <> 0 then Exit;
  if LongValue > 179 then Exit;
  if length(TempStr10) > 3 then Exit;

  if Coordinates[LatPos] = 'S' then LatValue := 90 - LatValue else LatValue := 90 + LatValue;
  if Coordinates[length(Coordinates)] = 'W' then LongValue := 180 - LongValue else LongValue := 180 + LongValue;
  Result := True;
end;


end.

