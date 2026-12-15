(*
 Copyright Thomas M. Schaefer, NY4I (c) 2026.

 This file is part of TR4W    (SRC)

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
 *)

(* WW DIGI: A WSJT-X QSO WITH NO GRID (NY4I, 2026-12-14, from the WW Digi FAQ:
  "I work a station and they do not give me their grid ... log the grid as
  ZZ00"). See uContestWWDigi's header.

  Driven through the real inbound path (ParseInboundADIF then
  CheckParsedInboundQso, as uTestInboundADIFRecord does), with WSJT-X's
  Logged ADIF message in its own shape: a header naming PROGRAMID WSJT-X,
  which is what sets TADIFRecordTemps.FromWSJTX. The multiplier is pinned
  through the real sheet (Sheet.SetMultFlags), and the rescore through
  RecomputeQSOScoring, the loop body of the Rescore menu. "No distance is
  measured" cannot be proven by the points alone -- the sphere gives a
  non-grid distance 0, which also scores 1 -- so it is also pinned by reading
  the class's source: the grid test comes before WWDigiQSOPoints.

  THE DISTANCE RULE (docs/ContestRules/wwdigi26_eng.md, section IV, 2026-12-14):
  1 + (km div 3000) between the four-character square centres on the default
  sphere. The sponsor's "5541 km = 2 points" names no grids, so the
  boundaries are pinned with real squares whose sphere distance falls just
  either side of 3000 and 6000 km, the km asserted beside the points. *)
unit uTestContestWWDigi;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TContestWWDigiTests = class(TTestCase)
   private
      procedure CheckPair(const aMyGrid, aTheirGrid: string;
                          aExpectedKm: double; aExpectedPoints: integer);
   protected
      procedure Test_AWSJTXRecordWithNoGridIsLoggedZZ00;
      procedure Test_AWSJTXRecordWithAGridIsUnchanged;
      procedure Test_ZZ00ScoresOnePointAndIsNeverMeasured;
      procedure Test_ARealGridScoresByDistance;
      procedure Test_ZZ00IsNoGridFieldMultiplier;
      procedure Test_ZZ00IsExportedToCabrilloAndNotToADIF;
      procedure Test_TypedZZ00IsStillRefused;
      procedure Test_TheRescoreGivesZZ00OnePoint;
      procedure Test_ARRLDigiKeepsABlankGridBlank;
      procedure Test_PointsChangeAtEach3000KmOnTheSphere;
      procedure Test_TheSameSquareIsOnePointHoweverWritten;
      procedure Test_RadiusOfEarthMovesNoPoints;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils,
   VC,
   uContestBase,
   uContestRegistry,
   uContestFactory,
   uContestWWDigi,
   uInboundQso,
   uADIF,
   uGridDistance,        (* GridSphericalCosineKm, DEFAULT_GRID_SPHERE_RADIUS_KM *)
   uSettingsModel,       (* Settings.GridMap.RadiusOfEarth *)
   LogDupe,
   LogStuff,             (* Sheet *)
   uMults,
   uTestContestObjects,
   uTestAutomaticXQSO,   (* SourceText *)
   PostUnit,
   MainUnit,
   uTestEngineEntry;

(* ONE ADIF FIELD, as WSJT-X writes it: lower-case name, a blank after. *)
function Tag(const aName, aValue: string): string;
begin
   Result := '<' + aName + ':' + IntToStr(Length(aValue)) + '>' + aValue + ' ';
end;

(* WSJT-X'S LOGGED ADIF MESSAGE: a header naming the program, then one record.
   aGrid '' writes no GRIDSQUARE at all, as WSJT-X does when none was decoded. *)
function WSJTXLogged(const aCall, aGrid: string): string;
begin
   Result := Tag('adif_ver', '3.1.0') + Tag('programid', 'WSJT-X') + '<EOH> ' +
             Tag('call', aCall);
   if aGrid <> '' then
      begin
      Result := Result + Tag('gridsquare', aGrid);
      end;
   Result := Result + Tag('mode', 'FT8') +
             Tag('rst_sent', '-17') + Tag('rst_rcvd', '-12') +
             Tag('qso_date', '20260829') + Tag('time_on', '121345') +
             Tag('qso_date_off', '20260829') + Tag('time_off', '121445') +
             Tag('band', '20m') + Tag('freq', '14.075950') +
             Tag('station_callsign', 'NY4I') + Tag('my_gridsquare', 'EL98') +
             Tag('tx_pwr', '100') + Tag('operator', 'NY4I') + '<EOR>';
end;

(* The inbound path short of LogContact. *)
function Inbound(const aAdif: string; var aRX: ContestExchange): boolean;
begin
   Result := ParseInboundADIF(aAdif, aRX);
   if Result then
      begin
      Result := CheckParsedInboundQso(aRX, 'test');
      end;
end;

(* A logged WW Digi FT8 QSO on 20 m with the given received grid, as an
   IMPORT stores it (WSJT-X included): DomesticQTH only, QTHString empty --
   what Test_AWSJTXRecordWithAGridIsUnchanged measures. *)
function DigiQso(const aGrid: string): ContestExchange;
begin
   Result.Clear;
   Result.ceContest := ContestHandleOf(WWDIGI);
   Result.ceRecordKind := rkQSO;
   Result.Callsign := 'W1AW';
   Result.Band := Band20;
   Result.Mode := Digital;
   Result.ExtMode := eFT8;
   Result.Zone := DUMMYZONE;
   Result.DomesticQTH := ShortString(aGrid);
end;

(* The same QSO as TYPED entry stores it: QTHString too. *)
function TypedDigiQso(const aGrid: string): ContestExchange;
begin
   Result := DigiQso(aGrid);
   Result.QTHString := ShortString(aGrid);
end;

function StationAt(const aGrid: string): TStationContext;
begin
   Result := NoStation;
   Result.MyGrid := aGrid;
end;

procedure TContestWWDigiTests.Test_AWSJTXRecordWithNoGridIsLoggedZZ00;
var
   rx: ContestExchange;
begin
   BeginTest('WW Digi: a WSJT-X record with no grid is logged with ZZ00');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   SetUpSession(WWDIGI, DomesticCountriesKVE, '');
   try
      ClearContestExchange(rx);
      CheckTrue(Inbound(WSJTXLogged('W1DJG', ''), rx), 'checked');
      CheckEquals(WWDIGI_NO_GRID, string(rx.DomesticQTH), 'the received grid is ZZ00');
      CheckEquals('', string(rx.QTHString), 'stored where an imported grid is');
      CheckEquals(1, rx.QSOPoints, 'scored 1 point on the way in');
      CheckEquals('', string(rx.ExchString), 'the exchange text stays empty');
      CheckEquals(-12, rx.RSTReceived, 'the record''s report is kept');
   finally
      RestoreSession;
   end;
end;

procedure TContestWWDigiTests.Test_AWSJTXRecordWithAGridIsUnchanged;
var
   rx: ContestExchange;
begin
   BeginTest('WW Digi: a WSJT-X record with a grid keeps it');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   SetUpSession(WWDIGI, DomesticCountriesKVE, '');
   try
      ClearContestExchange(rx);
      CheckTrue(Inbound(WSJTXLogged('W1DJG', 'FN41'), rx), 'checked');
      CheckEquals('FN41', string(rx.DomesticQTH), 'the record''s grid');
      CheckEquals('FN41', string(rx.ExchString), 'and its exchange');
      CheckEquals('', string(rx.QTHString), 'an import leaves QTHString as it was');
   finally
      RestoreSession;
   end;
end;

procedure TContestWWDigiTests.Test_ZZ00ScoresOnePointAndIsNeverMeasured;
var
   c: TContestBase;
   qso: ContestExchange;
   source: string;
   body: string;
   gridTest: integer;
   distance: integer;
begin
   BeginTest('WW Digi: ZZ00, or no grid at all, scores 1 point and is never measured');
   c := Make(WWDIGI, StationAt('EL98'));
   try
      qso := DigiQso(WWDIGI_NO_GRID);
      c.ScoreQSO(qso);
      CheckEquals(1, qso.QSOPoints, 'ZZ00 scores the base point');

      qso := DigiQso('');
      c.ScoreQSO(qso);
      CheckEquals(1, qso.QSOPoints, 'a blank received grid scores the base point');
   finally
      c.Free;
      end;

   (* THE SOURCE: the no-grid exit comes before the distance is asked. *)
   source := SourceText('contestFactory' + PathDelim + 'uContestWWDigi.pas');
   body := Copy(source, Pos('procedure TContestWWDigi.CalculateQSOPoints', source), MaxInt);
   (* The routine's own closing end is the first one at the line's start. *)
   body := Copy(body, 1, Pos(#10 + 'end;', body));
   gridTest := Pos('IsGoodLookingGrid', body);
   distance := Pos('WWDigiQSOPoints', body);
   CheckTrue(gridTest > 0, 'CalculateQSOPoints asks whether the grid is one');
   CheckTrue(distance > gridTest, 'and asks it before any distance is measured');
end;

procedure TContestWWDigiTests.Test_ARealGridScoresByDistance;
var
   c: TContestBase;
   qso: ContestExchange;
   expected: integer;
begin
   BeginTest('WW Digi: a real grid scores 1 + km div 3000, typed or imported');
   c := Make(WWDIGI, StationAt('EL98'));
   try
      (* EL98 -> JO40 is 7605.8 km on the sphere: 1 + 2. *)
      expected := 3;
      CheckEquals(expected, WWDigiQSOPoints('EL98', 'JO40'), 'EL98 to JO40: 1 + 7605 div 3000');

      qso := TypedDigiQso('JO40');
      c.ScoreQSO(qso);
      CheckEquals(expected, qso.QSOPoints, 'typed: the distance rule');

      (* AN IMPORTED ROW (QTHString empty) was measured from '' -- 1 point --
         until WWDigiReceivedGrid (2026-12-14). *)
      qso := DigiQso('JO40');
      c.ScoreQSO(qso);
      CheckEquals(expected, qso.QSOPoints, 'imported: the distance rule');
   finally
      c.Free;
      end;
end;

procedure TContestWWDigiTests.Test_ZZ00IsNoGridFieldMultiplier;
var
   c: TContestBase;
   rx: ContestExchange;
   savedContest: TContestHandle;
begin
   BeginTest('WW Digi: ZZ00 is no grid-field multiplier');
   c := Make(WWDIGI, NoStation);
   try
      CheckFalse(c.CountsAsMultiplier(DigiQso(WWDIGI_NO_GRID), rmDomestic),
                 'ZZ00 is no domestic (grid-field) multiplier');
      CheckFalse(c.CountsAsMultiplier(DigiQso(''), rmDomestic),
                 'nor is no grid');
      CheckTrue(c.CountsAsMultiplier(DigiQso('FN31'), rmDomestic),
                'FN31 imported is (the control)');
      CheckTrue(c.CountsAsMultiplier(TypedDigiQso('FN31'), rmDomestic),
                'FN31 typed is');
      CheckTrue(c.CountsAsMultiplier(DigiQso(WWDIGI_NO_GRID), rmDX),
                'no other kind is touched');
   finally
      c.Free;
      end;

   (* THROUGH THE REAL SHEET. *)
   savedContest := Contest;
   try
      Contest := ContestHandleOf(WWDIGI);
      ReleaseActiveContest;
      mo.ClearAllMults;
      rx := DigiQso(WWDIGI_NO_GRID);
      Sheet.SetMultFlags(rx);
      CheckFalse(rx.DomesticMult, 'the sheet credits ZZ00 no multiplier');
      Sheet.AddQSOToSheets(@rx, False);
      CheckEquals(0, Integer(mo.MTotals[AllBands, Both, rmDomestic]),
                  'and counts none');

      rx := DigiQso('FN31');
      Sheet.SetMultFlags(rx);
      CheckTrue(rx.DomesticMult, 'FN31 is a new multiplier (the control)');
   finally
      mo.ClearAllMults;
      Contest := savedContest;
      ReleaseActiveContest;
      end;
end;

procedure TContestWWDigiTests.Test_ZZ00IsExportedToCabrilloAndNotToADIF;
var
   c: TContestBase;
   qso: ContestExchange;
   my: TMyStationExchange;
   ctx: TCabrilloQSOContext;
   adif: string;
begin
   BeginTest('WW Digi: ZZ00 goes to Cabrillo, and ADIF carries no grid');
   c := Make(WWDIGI, NoStation);
   try
      my := Default(TMyStationExchange);
      ctx := Default(TCabrilloQSOContext);
      ctx.RecordNumber := 1;
      qso := DigiQso(WWDIGI_NO_GRID);
      qso.RSTReceived := -12;
      CheckEquals('ZZ00       ', c.FormatCabrilloReceivedExchange(my, qso, ctx),
                  'the Cabrillo received column is ZZ00');

      adif := EmitADIFRecord(qso, c) +
              c.EmitADIFContestFields(qso) +
              c.EmitADIFExchangeFields(my, qso, True);
      CheckEquals(0, Pos('GRIDSQUARE', UpperCase(adif)), 'no GRIDSQUARE tag');
      CheckEquals(0, Pos('ZZ00', adif), 'ZZ00 is nowhere in the ADIF: ' + adif);

      (* THE CONTROL: a real grid is still written -- an imported row's too,
         which exported a blank grid until WWDigiReceivedGrid. *)
      qso := DigiQso('FN31');
      adif := EmitADIFRecord(qso, c) + c.EmitADIFContestFields(qso);
      CheckTrue(Pos('<GRIDSQUARE:4>FN31', adif) > 0, 'FN31 is the GRIDSQUARE');
      CheckEquals('FN31       ', c.FormatCabrilloReceivedExchange(my, qso, ctx),
                  'and the Cabrillo received column');
      qso := TypedDigiQso('FN31');
      CheckEquals('FN31       ', c.FormatCabrilloReceivedExchange(my, qso, ctx),
                  'typed: the Cabrillo received column');
   finally
      c.Free;
      end;
end;

procedure TContestWWDigiTests.Test_TypedZZ00IsStillRefused;
var
   rx: ContestExchange;
begin
   BeginTest('WW Digi: typed entry still refuses ZZ00');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   SetUpSession(WWDIGI, DomesticCountriesKVE, '');
   try
      CheckFalse(Enter('W1AW', 'ZZ00', rx), 'ZZ00 typed is refused');
      CheckTrue(Enter('W1AW', 'FN31', rx), 'FN31 typed is taken (the control)');
   finally
      RestoreSession;
   end;
end;

procedure TContestWWDigiTests.Test_TheRescoreGivesZZ00OnePoint;
var
   rx: ContestExchange;
   savedContest: TContestHandle;
begin
   BeginTest('WW Digi: the rescore gives a ZZ00 QSO 1 point and no multiplier');
   savedContest := Contest;
   try
      Contest := ContestHandleOf(WWDIGI);
      ReleaseActiveContest;
      mo.ClearAllMults;
      rx := DigiQso(WWDIGI_NO_GRID);
      rx.QSOPoints := 7;
      rx.DomesticMult := True;
      RecomputeQSOScoring(rx);
      CheckEquals(1, rx.QSOPoints, 'one point');
      CheckFalse(rx.DomesticMult, 'no multiplier');
   finally
      mo.ClearAllMults;
      Contest := savedContest;
      ReleaseActiveContest;
      end;
end;

procedure TContestWWDigiTests.Test_ARRLDigiKeepsABlankGridBlank;
var
   rx: ContestExchange;
begin
   BeginTest('ARRL Digi: a WSJT-X record with no grid is NOT given ZZ00');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   SetUpSession(ARRLDIGI, DomesticCountriesKVE, '');
   try
      ClearContestExchange(rx);
      CheckTrue(ParseInboundADIF(WSJTXLogged('W1DJG', ''), rx), 'parsed');
      CheckEquals('', string(rx.QTHString), 'no QTH');
      CheckEquals('', string(rx.DomesticQTH), 'no domestic QTH');

      (* AS FOUND, NOT CHANGED (2026-12-14): ARRL Digi's import, a copy of WW
         Digi's, also leaves an imported grid out of QTHString, which its
         scoring measures from. Reported, out of scope. *)
      ClearContestExchange(rx);
      CheckTrue(ParseInboundADIF(WSJTXLogged('W1DJG', 'FN41'), rx), 'parsed');
      CheckEquals('', string(rx.QTHString), 'ARRL Digi: QTHString empty');
      CheckEquals('FN41', string(rx.DomesticQTH), 'ARRL Digi: the grid is DomesticQTH');
   finally
      RestoreSession;
   end;
end;

(* THE QSO POINTS THE CLASS GIVES a typed QSO received from aTheirGrid by a
   station at aMyGrid -- the whole path, ScoreQSO to CalculateQSOPoints. *)
function ClassPoints(const aMyGrid, aTheirGrid: string): integer;
var
   c: TContestBase;
   qso: ContestExchange;
begin
   c := Make(WWDIGI, StationAt(aMyGrid));
   try
      qso := TypedDigiQso(aTheirGrid);
      c.ScoreQSO(qso);
      Result := qso.QSOPoints;
   finally
      c.Free;
      end;
end;

(* ONE BOUNDARY PAIR: the sphere's km (to a hundredth) and the points, both
   through WWDigiQSOPoints and through the class. *)
procedure TContestWWDigiTests.CheckPair(const aMyGrid, aTheirGrid: string;
                                        aExpectedKm: double; aExpectedPoints: integer);
var
   km: double;
   name: string;
begin
   name := aMyGrid + ' -> ' + aTheirGrid;
   km := GridSphericalCosineKm(aMyGrid, aTheirGrid, DEFAULT_GRID_SPHERE_RADIUS_KM);
   Check(Abs(km - aExpectedKm) < 0.01,
         name + ': ' + FloatToStr(km) + ' km on the sphere, expected ' +
         FloatToStr(aExpectedKm));
   CheckEquals(aExpectedPoints, WWDigiQSOPoints(aMyGrid, aTheirGrid),
               name + ': WWDigiQSOPoints');
   CheckEquals(aExpectedPoints, ClassPoints(aMyGrid, aTheirGrid),
               name + ': the class');
end;

(* THE SPONSOR'S STEP, at real squares just either side of 3000 and 6000 km
   on the default sphere. FN31 -> DO54 is 2998.2 km here and was 3006 km
   (2 points) on LOGGRID's ellipsoid from the 'LL' sub-square: the pair the
   move changes. *)
procedure TContestWWDigiTests.Test_PointsChangeAtEach3000KmOnTheSphere;
begin
   BeginTest('WW Digi: 1 + km div 3000 between square centres on the sphere');
   CheckPair('FN31', 'EL30', 2998.7063, 1);
   CheckPair('FN31', 'DO54', 2998.2236, 1);
   CheckPair('FN31', 'HN10', 3001.4077, 2);
   CheckPair('FN31', 'LQ08', 5998.6043, 2);
   CheckPair('FN31', 'DI58', 6000.3368, 3);
end;

(* THE SAME SQUARE IS 0 km, 1 point -- and a six-character grid is measured
   at its FOUR-character square's centre, so EL98 and EL98ab are one square,
   on either side. *)
procedure TContestWWDigiTests.Test_TheSameSquareIsOnePointHoweverWritten;
begin
   BeginTest('WW Digi: the same square is 1 point, four or six characters');
   CheckEquals(1, ClassPoints('EL98', 'EL98'), 'EL98 to EL98');
   CheckEquals(1, ClassPoints('EL98', 'EL98ab'), 'a six-character grid in our square');
   CheckEquals(1, ClassPoints('EL98xx', 'EL98'), 'a six-character MY GRID in his square');
   CheckEquals(ClassPoints('FN31', 'DI58'), ClassPoints('FN31pr', 'DI58aa'),
               'six characters are measured at the four-character centre');
end;

(* THE OPERATOR'S RADIUS OF EARTH IS A DISPLAY SETTING: the same QSO at 0
   (the built-in radius) and at an absurd 1000 km scores the same. *)
procedure TContestWWDigiTests.Test_RadiusOfEarthMovesNoPoints;
var
   savedRadius: double;
   atDefault: integer;
   atSmall: integer;
begin
   BeginTest('WW Digi: RADIUS OF EARTH moves no points');
   savedRadius := Settings.GridMap.RadiusOfEarth;
   try
      Settings.GridMap.RadiusOfEarth := 0;
      atDefault := ClassPoints('FN31', 'DI58');
      Settings.GridMap.RadiusOfEarth := 1000;
      atSmall := ClassPoints('FN31', 'DI58');
      CheckEquals(3, atDefault, 'FN31 -> DI58 at the built-in radius');
      CheckEquals(atDefault, atSmall, 'RADIUS OF EARTH moved the points');
   finally
      Settings.GridMap.RadiusOfEarth := savedRadius;
   end;
end;

procedure TContestWWDigiTests.RunAllTests;
begin
   Test_AWSJTXRecordWithNoGridIsLoggedZZ00;
   Test_AWSJTXRecordWithAGridIsUnchanged;
   Test_ZZ00ScoresOnePointAndIsNeverMeasured;
   Test_ARealGridScoresByDistance;
   Test_ZZ00IsNoGridFieldMultiplier;
   Test_ZZ00IsExportedToCabrilloAndNotToADIF;
   Test_TypedZZ00IsStillRefused;
   Test_TheRescoreGivesZZ00OnePoint;
   Test_ARRLDigiKeepsABlankGridBlank;
   Test_PointsChangeAtEach3000KmOnTheSphere;
   Test_TheSameSquareIsOnePointHoweverWritten;
   Test_RadiusOfEarthMovesNoPoints;
end;

end.
