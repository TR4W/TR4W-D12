(* THE STATES NEAR US, FOR A CLUSTER COMMAND (issue 426, NY4I's design).

   {MY_STATE_DISTANCE:200} in cluster_commands.txt is every US state within 200
   of our grid, nearest first: 'FL,GA'. The number is miles or kilometers, as
   DISTANCE MODE says.

   MEASURED TO THE NEAREST POINT OF EACH STATE'S BOUNDING BOX, on a sphere. A box
   holds its whole state, so a state within the distance is never missed; one a
   little beyond it is listed now and then. Against the Census outlines, 21
   cases missed none and 5 named one state too many.

   THE BOXES are the Census Bureau's, from the list in issue 426 (gist
   a8dx/2340f9527af64f8ef8439366de981168): the 50 states, DC and the five
   territories. ALASKA IS TWO BOXES here, from the Census 2023 1:20,000,000
   outline: the list's one box runs from -179 to +179 because the Aleutians cross
   the date line, which put a station in England inside Alaska.

   A LEAF but for the grid conversion, so the unit tests link it. *)
unit uStateDistance;

{$I tr4w.inc}

interface

const
   STATE_DISTANCE_TOKEN = 'MY_STATE_DISTANCE';

(* Is aToken (as the parser hands it over: trimmed, upper case) this token, with
   a number or without one? *)
function IsStateDistanceToken(const aToken: string): boolean;

(* THE LIST FOR aToken, 'FL,GA'. '' when there is none to give -- no distance or
   one that is not a whole number above zero, a grid that is not one, no state
   that near -- and an empty value stops the command (uClusterTokens). *)
function StateDistanceTokenValue(const aToken: string; const aGrid: string;
                                 aInMiles: boolean): string;

(* The states within aDistanceKm of the middle of aGrid, nearest first. *)
function StatesWithinDistance(const aGrid: string; aDistanceKm: double): string;

implementation

uses
   Math,
   LogGrid,       (* ConvertGridToLatLon *)
   utils_text;    (* ValChecked *)

const
   EARTH_RADIUS_KM = 6371.0088;
   KM_PER_MILE     = 1.609344;

type
   TStatesInRange = class
   private
      FLatitude:   double;     (* degrees, north positive *)
      FLongitude:  double;     (* degrees, EAST positive, as the boxes are *)
      FDistanceKm: double;
      FCodes:      array of string;
      FDistances:  array of double;
      function DistanceToBox(aWest, aSouth, aEast, aNorth: double): double;
      procedure Consider(const aCode: string; aWest, aSouth, aEast, aNorth: double);
      procedure ConsiderEveryState;
   public
      constructor Create(aLatitude, aLongitude, aDistanceKm: double);
      function AsList: string;
   end;

constructor TStatesInRange.Create(aLatitude, aLongitude, aDistanceKm: double);
begin
   inherited Create;
   FLatitude   := aLatitude;
   FLongitude  := aLongitude;
   FDistanceKm := aDistanceKm;
   ConsiderEveryState;
end;

(* aTo - aFrom, the short way round: above -180, up to 180. *)
function LongitudeDifference(aFrom, aTo: double): double;
begin
   Result := aTo - aFrom;
   while Result > 180 do
      begin
      Result := Result - 360;
      end;
   while Result <= -180 do
      begin
      Result := Result + 360;
      end;
end;

function TStatesInRange.DistanceToBox(aWest, aSouth, aEast, aNorth: double): double;
var
   edge:     double;
   across:   double;
   nearest:  double;
   haversin: double;
begin
   (* North or south of the box, or in it: straight up or down to it. *)
   if (FLongitude >= aWest) and (FLongitude <= aEast) then
      begin
      Result := EARTH_RADIUS_KM *
                DegToRad(Abs(FLatitude - EnsureRange(FLatitude, aSouth, aNorth)));
      Exit;
      end;

   if Abs(LongitudeDifference(FLongitude, aWest)) <
      Abs(LongitudeDifference(FLongitude, aEast)) then
      begin
      edge := aWest;
      end
   else
      begin
      edge := aEast;
      end;
   across := DegToRad(LongitudeDifference(FLongitude, edge));

   (* The nearest point of a meridian is not at our own latitude. A quarter of
      the way round the world or more, it is the pole. *)
   if Abs(across) < Pi / 2 then
      begin
      nearest := RadToDeg(ArcTan(Tan(DegToRad(FLatitude)) / Cos(across)));
      end
   else
      begin
      nearest := Sign(FLatitude) * 90;
      end;
   nearest := EnsureRange(nearest, aSouth, aNorth);

   haversin := Sqr(Sin(DegToRad(nearest - FLatitude) / 2)) +
               Cos(DegToRad(FLatitude)) * Cos(DegToRad(nearest)) *
               Sqr(Sin(across / 2));
   Result := 2 * EARTH_RADIUS_KM * ArcSin(Min(1.0, Sqrt(haversin)));
end;

(* Kept nearest first; of two as near, the one looked at first. *)
procedure TStatesInRange.Consider(const aCode: string;
                                  aWest, aSouth, aEast, aNorth: double);
var
   distance: double;
   i:        integer;
begin
   distance := DistanceToBox(aWest, aSouth, aEast, aNorth);
   if distance > FDistanceKm then
      begin
      Exit;
      end;
   SetLength(FCodes, Length(FCodes) + 1);
   SetLength(FDistances, Length(FDistances) + 1);
   i := High(FCodes);
   while (i > 0) and (FDistances[i - 1] > distance) do
      begin
      FCodes[i]     := FCodes[i - 1];
      FDistances[i] := FDistances[i - 1];
      Dec(i);
      end;
   FCodes[i]     := aCode;
   FDistances[i] := distance;
end;

procedure TStatesInRange.ConsiderEveryState;
begin
   (*       code   west        south      east        north *)
   Consider('AL',  -88.473227,  30.223334,  -84.889080,  35.008028);
   Consider('AK', -179.174265,  51.214183, -129.982348,  71.365162);
   Consider('AK',  172.458911,  51.337239,  180.000000,  53.008568);
   Consider('AS', -171.089874, -14.548699, -168.143300, -11.046934);
   Consider('AZ', -114.816510,  31.332177, -109.045223,  37.004260);
   Consider('AR',  -94.617919,  33.004106,  -89.644395,  36.499600);
   Consider('CA', -124.409591,  32.534156, -114.131211,  42.009518);
   Consider('CO', -109.060253,  36.992426, -102.041524,  41.003444);
   Consider('MP',  144.886331,  14.110472,  146.064818,  20.553802);
   Consider('CT',  -73.727775,  40.980144,  -71.786994,  42.050587);
   Consider('DE',  -75.788658,  38.451013,  -75.048939,  39.839007);
   Consider('DC',  -77.119759,  38.791645,  -76.909395,  38.995110);
   Consider('FL',  -87.634938,  24.523096,  -80.031362,  31.000888);
   Consider('GA',  -85.605165,  30.357851,  -80.839729,  35.000659);
   Consider('GU',  144.618068,  13.234189,  144.956712,  13.654383);
   Consider('HI', -178.334698,  18.910361, -154.806773,  28.402123);
   Consider('ID', -117.243027,  41.988057, -111.043564,  49.001146);
   Consider('IL',  -91.513079,  36.970298,  -87.494756,  42.508481);
   Consider('IN',  -88.097760,  37.771742,  -84.784579,  41.760592);
   Consider('IA',  -96.639704,  40.375501,  -90.140061,  43.501196);
   Consider('KS', -102.051744,  36.993016,  -94.588413,  40.003162);
   Consider('KY',  -89.571509,  36.497129,  -81.964971,  39.147458);
   Consider('LA',  -94.043147,  28.928609,  -88.817017,  33.019457);
   Consider('ME',  -71.083924,  42.977764,  -66.949895,  47.459686);
   Consider('MD',  -79.487651,  37.911717,  -75.048939,  39.723043);
   Consider('MA',  -73.508142,  41.237964,  -69.928393,  42.886589);
   Consider('MI',  -90.418136,  41.696118,  -82.413474,  48.238800);
   Consider('MN',  -97.239209,  43.499356,  -89.491739,  49.384358);
   Consider('MS',  -91.655009,  30.173943,  -88.097888,  34.996052);
   Consider('MO',  -95.774704,  35.995683,  -89.098843,  40.613640);
   Consider('MT', -116.050003,  44.358221, -104.039138,  49.001390);
   Consider('NE', -104.053514,  39.999998,  -95.308290,  43.001708);
   Consider('NV', -120.005746,  35.001857, -114.039648,  42.002207);
   Consider('NH',  -72.557247,  42.696990,  -70.610621,  45.305476);
   Consider('NJ',  -75.559614,  38.928519,  -73.893979,  41.357423);
   Consider('NM', -109.050173,  31.332301, -103.001964,  37.000232);
   Consider('NY',  -79.762152,  40.496103,  -71.856214,  45.015850);
   Consider('NC',  -84.321869,  33.842316,  -75.460621,  36.588117);
   Consider('ND', -104.048900,  45.935054,  -96.554507,  49.000574);
   Consider('OH',  -84.820159,  38.403202,  -80.518693,  41.977523);
   Consider('OK', -103.002565,  33.615833,  -94.430662,  37.002206);
   Consider('OR', -124.566244,  41.991794, -116.463504,  46.292035);
   Consider('PA',  -80.519891,  39.719800,  -74.689516,  42.269860);
   Consider('PR',  -67.945404,  17.883280,  -65.220703,  18.515683);
   Consider('RI',  -71.862772,  41.146339,  -71.120570,  42.018798);
   Consider('SC',  -83.353910,  32.034600,  -78.542030,  35.215402);
   Consider('SD', -104.057698,  42.479635,  -96.436589,  45.945450);
   Consider('TN',  -90.310298,  34.982972,  -81.646900,  36.678118);
   Consider('TX', -106.645646,  25.837377,  -93.508292,  36.500704);
   Consider('VI',  -65.085452,  17.673976,  -64.564907,  18.412655);
   Consider('UT', -114.052962,  36.997968, -109.041058,  42.001567);
   Consider('VT',  -73.437740,  42.726853,  -71.464555,  45.016659);
   Consider('VA',  -83.675395,  36.540738,  -75.242266,  39.466012);
   Consider('WA', -124.763068,  45.543541, -116.915989,  49.002494);
   Consider('WV',  -82.644739,  37.201483,  -77.719519,  40.638801);
   Consider('WI',  -92.888114,  42.491983,  -86.805415,  47.080621);
   Consider('WY', -111.056888,  40.994746, -104.052160,  45.005904);
end;

function TStatesInRange.AsList: string;
var
   i: integer;
begin
   Result := '';
   for i := 0 to High(FCodes) do
      begin
      (* A state in two boxes is named once, where it is nearest. *)
      if Pos(',' + FCodes[i] + ',', ',' + Result + ',') = 0 then
         begin
         if Result <> '' then
            begin
            Result := Result + ',';
            end;
         Result := Result + FCodes[i];
         end;
      end;
end;

function StatesWithinDistance(const aGrid: string; aDistanceKm: double): string;
var
   latitude: REAL;
   west:     REAL;
   states:   TStatesInRange;
begin
   Result := '';
   (* LOGGRID counts longitude west of Greenwich as positive. *)
   if not ConvertGridToLatLon(aGrid, latitude, west) then
      begin
      Exit;
      end;
   states := TStatesInRange.Create(latitude, -west, aDistanceKm);
   try
      Result := states.AsList;
   finally
      states.Free;
   end;
end;

function IsStateDistanceToken(const aToken: string): boolean;
begin
   Result := (aToken = STATE_DISTANCE_TOKEN) or
             (Pos(STATE_DISTANCE_TOKEN + ':', aToken) = 1);
end;

function StateDistanceTokenValue(const aToken: string; const aGrid: string;
                                 aInMiles: boolean): string;
var
   distance: integer;
   code:     integer;
   km:       double;
begin
   Result := '';
   if not IsStateDistanceToken(aToken) then
      begin
      Exit;
      end;
   ValChecked(Copy(aToken, Length(STATE_DISTANCE_TOKEN) + 2, MaxInt), distance, code);
   if (code <> 0) or (distance <= 0) then
      begin
      Exit;
      end;
   km := distance;
   if aInMiles then
      begin
      km := km * KM_PER_MILE;
      end;
   Result := StatesWithinDistance(aGrid, km);
end;

end.
