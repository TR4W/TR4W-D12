(*
 Copyright Thomas M. Schaefer, NY4I (c) 2027.

 This file is part of TR4W  (TEST)

 TR4W is free software: you can redistribute it and/or
 modify it under the terms of the GNU General Public License as
 published by the Free Software Foundation, either version 2 of the
 License, or (at your option) any later version.
 *)

(* THE RSGB COMMONWEALTH CONTEST -- issue 359. The rules are
  docs/ContestRules/Commonwealth; each test quotes the rule it holds. Every call
  here is invented but for the two the project allows. *)
unit uTestContestRSGBCommonwealth;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TContestRSGBCommonwealthTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_Identity;
      procedure Test_BandsAndMode;
      procedure Test_EveryListedAreaIsRead;
      procedure Test_CallAreas;
      procedure Test_Points;
      procedure Test_HQRules;
      procedure Test_Bonus;
      procedure Test_Parse;
      procedure Test_ParseRefusals;
      procedure Test_RealEngine;
      procedure Test_ExportColumns;
      procedure Test_ADIFImport;
      procedure Test_SelfSpotting;
   end;

implementation

uses
   Classes,
   SysUtils,
   VC,
   uSettingsModel,
   uAppStrings,
   uTR4WStrings,
   uMults,
   uCTYDAT,
   uContestBase,
   uContestFactory,
   uContestRegistry,
   uContestRSGBCommonwealth,
   uTestContestObjects,
   uTestExchangeParserStub,
   uTestQSOPartyEngine,
   LogDupe,
   LogEdit,
   LogStuff,
   PostUnit;

function TheContest: TContestHandle;
begin
   if not FindContestById(RSGB_COMMONWEALTH_CONTEST_ID, Result) then
      begin
      raise Exception.Create('RSGB-COMMONWEALTH is not registered');
      end;
end;

function Entrant(const aCall, aCountry: string; aContinent: ContinentType;
                 const aCategory: string = 'FIXED'): TStationContext;
begin
   Result := NoStation;
   Result.MyCall := aCall;
   Result.MyCountry := CallString(aCountry);
   Result.MyContinent := aContinent;
   Result.MyStationCategory := aCategory;
end;

function Worked(const aCall, aCountry: string; aContinent: ContinentType;
                aBand: BandType = Band20; const aQTH: string = ''): ContestExchange;
begin
   Result := Default(ContestExchange);
   Result.ceRecordKind := rkQSO;
   Result.ceContest := TheContest;
   Result.Callsign := CallString(aCall);
   Result.QTH.CountryID := ShortString(aCountry);
   Result.QTH.Continent := aContinent;
   Result.Band := aBand;
   Result.Mode := CW;
   Result.ExtMode := eCW;
   Result.QTHString := ShortString(aQTH);
   Result.RSTSent := 599;
   Result.RSTReceived := 599;
   Result.NumberSent := 3;
   Result.NumberReceived := 801;
end;

function PointsOf(const aStation: TStationContext; const aQso: ContestExchange): integer;
var
   rules: TContestBase;
   qso: ContestExchange;
begin
   rules := Make(TheContest, aStation);
   try
      qso := aQso;
      qso.QSOPoints := 99;
      rules.ScoreQSO(qso);
      Result := qso.QSOPoints;
   finally
      rules.Free;
   end;
end;

function AreaOf(const aCall, aCountry: string): string;
var
   area: string;
begin
   case CommonwealthPlaceOf(aCall, aCountry, area) of
      cplNotListed:
         begin
         Result := 'not listed' + area;
         end;
      cplUnknownDistrict:
         begin
         Result := 'district unknown' + area;
         end;
   else
      begin
      Result := area;
      end;
   end;
end;

procedure TContestRSGBCommonwealthTests.Test_Identity;
var
   identity: TContestBase;
   legacy: integer;
begin
   BeginTest('Test_Identity');
   CheckTrue(ContestClassFor(TheContest) = TContestRSGBCommonwealth, 'the id resolves to its class');
   CheckFalse(ContestLegacyNumber(TheContest, legacy), 'a new contest has no legacy number');
   identity := ContestIdentity(TheContest);
   CheckEquals('RSGB Commonwealth Contest', identity.DisplayName, 'display name');
   CheckEquals('RSGB-COMMONWEALTH', identity.CabrilloName, 'the sponsor''s sample log');
   CheckEquals('RSGB-COMMONWEALTH', identity.ADIFContestId, 'ADIF 3.1.8');
   CheckEquals('', identity.DomesticFileName, 'no domestic file');
   CheckTrue(identity.Flags = [cfQSOByBand], 'a station once on each band');
   CheckFalse(identity.HasDXMultiplier, 'no multiplier');
   CheckFalse(identity.HasZoneMultiplier, 'no multiplier');
   CheckFalse(identity.HasPrefixMultiplier, 'no multiplier');
   CheckFalse(identity.HasDomesticMultiplier, 'no multiplier');
   CheckEquals(60, identity.MinimumOffTimeMinutes, '"off-periods must be a minimum of 60 minutes"');
end;

(* "CW only"; "3.5, 7, 14, 21 and 28 MHz". *)
procedure TContestRSGBCommonwealthTests.Test_BandsAndMode;
var
   identity: TContestBase;
   b: BandType;
begin
   BeginTest('Test_BandsAndMode');
   identity := ContestIdentity(TheContest);
   for b := Low(BandType) to High(BandType) do
      begin
      CheckTrue(identity.UsesBand(b) = (b in [Band80, Band40, Band20, Band15, Band10]),
                'band ' + IntToStr(Ord(b)));
      end;
   CheckTrue(ContestCreditsMode(identity, CW, eCW), 'CW');
   CheckFalse(ContestCreditsMode(identity, Phone, eUSB), 'not phone');
   CheckFalse(ContestCreditsMode(identity, Digital, eRTTY), 'not RTTY');
end;

(* THE SPONSOR'S LIST, LINE BY LINE: a call made from the first prefix of each
   line, looked up in the shipped country file, is in a listed area -- and no
   two lines are the same area. The lines whose first word is no callsign
   prefix are left out here and tested by name below. *)
procedure TContestRSGBCommonwealthTests.Test_EveryListedAreaIsRead;
var
   source: TStringList;
   areas: TStringList;
   i: integer;
   line, prefix, area: string;
   qth: QTHRecord;
   tested: integer;
begin
   BeginTest('Test_EveryListedAreaIsRead');
   CheckTrue(ctyLoadInCountryFile(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' +
      PathDelim + 'target' + PathDelim + 'cty.dat', False, False, True), 'cty.dat loads');
   source := TStringList.Create;
   areas := TStringList.Create;
   try
      source.LoadFromFile(AnsiString(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' +
         PathDelim + '..' + PathDelim + 'docs' + PathDelim + 'ContestRules' + PathDelim +
         'Commonwealth' + PathDelim + 'call-areas.txt'));
      tested := 0;
      for i := 4 to source.Count - 1 do
         begin
         line := TrimLeft(string(source[i]));
         (* The saved text marks each table column with a bar. *)
         if Copy(line, 1, 2) = '| ' then
            begin
            line := Copy(line, 3, MaxInt);
            end;
         if Pos(' ', line) = 0 then
            begin
            Continue;
            end;
         prefix := Copy(line, 1, Pos(' ', line) - 1);
         (* Islands that only some calls of a prefix belong to, lines with
            several prefixes, and headings. *)
         if (Pos('/', prefix) > 0) or (Pos(',', line) > 0) or
            (Pos(' ' + prefix + ' ', ' 3D2 E5 VK0 VP6 VP8 VK9C VK9L VK9M VK9N VK9W VK9X CY0 CY9 Updated ZL0 9M0 ') > 0) then
            begin
            Continue;
            end;
         qth := Default(QTHRecord);
         ctyLocateCall(CallString(prefix + 'AAA'), qth);
         if CommonwealthPlaceOf(prefix + 'AAA', string(qth.CountryID), area) <> cplListed then
            begin
            CheckTrue(False, 'the list''s "' + line + '" (' + string(qth.CountryID) + ') is not read');
            Continue;
            end;
         CheckTrue(areas.IndexOf(AnsiString(area)) < 0, line + ': its own area, not ' + area);
         areas.Add(AnsiString(area));
         Inc(tested);
         end;
      CheckTrue(tested > 80, 'the sponsor''s list was read (' + IntToStr(tested) + ')');
   finally
      areas.Free;
      source.Free;
   end;
end;

procedure TContestRSGBCommonwealthTests.Test_CallAreas;
begin
   BeginTest('Test_CallAreas');
   CheckEquals('VE3', AreaOf('VE3AAA', 'VE'), 'VE3');
   CheckEquals('VE3', AreaOf('VA3AAA', 'VE'), 'VA3 is VE3');
   CheckEquals('VE3', AreaOf('VX3AAA', 'VE'), 'a special prefix of VE3');
   CheckEquals('VO1', AreaOf('VO1AAA', 'VE'), 'VO1');
   CheckEquals('VY2', AreaOf('VY2AAA', 'VE'), 'VY2');
   CheckEquals('not listed', AreaOf('VE0AAA', 'VE'), 'VE0 is not on the list');
   CheckEquals('VK3', AreaOf('VK3AAA', 'VK'), 'VK3');
   CheckEquals('VK3', AreaOf('VK2AAA/3', 'VK'), 'a portable call''s district');
   CheckEquals('district unknown', AreaOf('VK100AA', 'VK'), 'no district to read');
   CheckEquals('ZL4', AreaOf('ZM4AAA', 'ZL'), 'ZM4 is ZL4');
   CheckEquals('not listed', AreaOf('ZL5AAA', 'ZL'), 'ZL5 is not on the list');
   CheckEquals('ZS6', AreaOf('ZS6AAA', 'ZS'), 'ZS6');
   CheckEquals('not listed', AreaOf('ZS7AAA', 'ZS'), 'ZS7 is not on the list');
   CheckEquals('GM', AreaOf('GM3AAA', '*GM/s'), 'Shetland is Scotland');
   CheckEquals('9M0', AreaOf('9M0AAA', '1S'), 'Spratly, a 9M0 station');
   CheckEquals('not listed', AreaOf('DX0AAA', '1S'), 'Spratly, another country''s station');
   CheckEquals('VP8 ANTARCTICA', AreaOf('VP8AAA', 'CE9'), 'Antarctica, a VP8 station');
   CheckEquals('not listed', AreaOf('KC4AAA', 'CE9'), 'Antarctica, another country''s station');
   CheckEquals('not listed', AreaOf('NY4I', 'K'), 'not in the Commonwealth');
   CheckEquals('not listed', AreaOf('', ''), 'an unknown country');
end;

(* "Each QSO with a station in the same continent scores 5 points ... different
   continent scores 10 points"; 4(a), 4(b) and 4(d). *)
procedure TContestRSGBCommonwealthTests.Test_Points;
var
   english, canadian: TStationContext;
begin
   BeginTest('Test_Points');
   english := Entrant('G3AAA', 'G', Europe);
   canadian := Entrant('VE3AAA', 'VE', NorthAmerica);
   CheckEquals(10, PointsOf(english, Worked('VE3AAA', 'VE', NorthAmerica)), 'another continent');
   CheckEquals(5, PointsOf(english, Worked('9H1AAA', '9H', Europe)), 'the same continent');
   CheckEquals(0, PointsOf(english, Worked('G4AAA', 'G', Europe)), 'my own area');
   CheckEquals(0, PointsOf(english, Worked('GM4AAA', 'GM', Europe)), 'another UK area');
   CheckEquals(0, PointsOf(english, Worked('NY4I', 'K', NorthAmerica)), 'not in the Commonwealth');
   CheckEquals(5, PointsOf(canadian, Worked('VA2AAA', 'VE', NorthAmerica)), 'another Canadian area');
   CheckEquals(0, PointsOf(canadian, Worked('VA3AAA', 'VE', NorthAmerica)), 'my own Canadian area');
   CheckEquals(10, PointsOf(canadian, Worked('VK100AA', 'VK', Oceania)), 'a district that cannot be read');
   CheckEquals(0, PointsOf(Entrant('NY4I', 'K', NorthAmerica),
                           Worked('G4AAA', 'G', Europe)), 'an entrant outside the Commonwealth');
   CheckEquals(0, PointsOf(english, Worked('VE3AAA', 'VE', NorthAmerica, Band160)), 'not on 160 m');
end;

(* "entrants may contact any HQ station (including any in their own call area)
   for points and bonuses"; "even if both stations are in the same Commonwealth
   Call area". *)
procedure TContestRSGBCommonwealthTests.Test_HQRules;
var
   english, headquarters: TStationContext;
begin
   BeginTest('Test_HQRules');
   english := Entrant('G3AAA', 'G', Europe);
   headquarters := Entrant('G6AAA', 'G', Europe, 'HQ');
   CheckEquals(5, PointsOf(english, Worked('G5AAA', 'G', Europe, Band20, 'HQ')), 'HQ in my own area');
   CheckEquals(5, PointsOf(english, Worked('GW5AAA', 'GW', Europe, Band20, 'HQ')), 'HQ in another UK area');
   CheckEquals(5, PointsOf(headquarters, Worked('G4AAA', 'G', Europe)), 'an HQ entrant works its own area');
   CheckEquals(0, PointsOf(english, Worked('NY4I', 'K', NorthAmerica, Band20, 'HQ')),
               'HQ from outside the Commonwealth');
end;

(* "A bonus of 20 points is earned for each of the first three contacts with a
   Commonwealth Call Area on each band." *)
procedure TContestRSGBCommonwealthTests.Test_Bonus;
var
   rules: TContestBase;
   view: TLoggedQSOList;
   totals: TScoreTotals;
   qso: ContestExchange;

   procedure Log(const aQso: ContestExchange; aExpected: integer; const aWhat: string);
   begin
      view.Add(aQso);
      CheckEquals(aExpected, rules.FinalScore(totals, view), aWhat);
   end;

begin
   BeginTest('Test_Bonus');
   rules := Make(TheContest, Entrant('G3AAA', 'G', Europe));
   view := TLoggedQSOList.Create;
   try
      totals := Default(TScoreTotals);
      totals.ScoredBand := AllBands;
      totals.QSOPoints := 1000;
      Log(Worked('VE3AAA', 'VE', NorthAmerica), 1020, 'the first in VE3');
      Log(Worked('VA3BBB', 'VE', NorthAmerica), 1040, 'the second');
      qso := Worked('VA3BBB', 'VE', NorthAmerica);
      qso.ceDupe := True;
      Log(qso, 1040, 'a duplicate');
      Log(Worked('VE3CCC', 'VE', NorthAmerica), 1060, 'the third');
      Log(Worked('VE3DDD', 'VE', NorthAmerica), 1060, 'the fourth');
      Log(Worked('VE3AAA', 'VE', NorthAmerica, Band40), 1080, 'VE3 on another band');
      Log(Worked('VE2AAA', 'VE', NorthAmerica), 1100, 'VE2 is another area');
      Log(Worked('VE3EEE', 'VE', NorthAmerica, Band20, 'HQ'), 1120, 'an HQ station is an additional area');
      Log(Worked('VE2FFF', 'VE', NorthAmerica, Band20, 'HQ'), 1140, 'another HQ station is another');
      Log(Worked('GM4AAA', 'GM', Europe), 1140, 'a UK station does not count for bonus points');
      Log(Worked('NY4I', 'K', NorthAmerica), 1140, 'nor one outside the Commonwealth');
      Log(Worked('VK100AA', 'VK', Oceania), 1140, 'nor one whose area is not known');
      Log(Worked('VK3AAA', 'VK', Oceania, Band160), 1140, 'nor one on 160 m');
   finally
      view.Free;
      rules.Free;
   end;
end;

var
   GAskedText: string;

function StubParse(const aHelper: string; const aText: string;
                   var aExch: ContestExchange): boolean;
begin
   GAskedText := aHelper + ' ' + aText;
   Result := True;
end;

function ParseAs(const aText: string; out aExch: ContestExchange; out aMessage: string): boolean;
var
   rules: TContestBase;
   session: TReceivedExchangeSession;
begin
   GAskedText := '';
   aExch := Default(ContestExchange);
   session := Default(TReceivedExchangeSession);
   session.Parsers := StubExchangeParsers(@StubParse);
   rules := Make(TheContest, Entrant('G3AAA', 'G', Europe));
   try
      Result := rules.ParseReceivedExchange(aText, session, aExch, aMessage);
   finally
      rules.Free;
   end;
end;

procedure TContestRSGBCommonwealthTests.Test_Parse;

   procedure Takes(const aText, aParsed, aQTH: string);
   var
      exch: ContestExchange;
      msg: string;
   begin
      CheckTrue(ParseAs(aText, exch, msg), aText + ': ' + msg);
      CheckEquals('ParseRSTQSONumber ' + aParsed, GAskedText, aText + ': the report and serial');
      CheckEquals(aQTH, string(exch.QTHString), aText + ': HQ');
   end;

begin
   BeginTest('Test_Parse');
   Takes('599 72', '599 72', '');
   Takes('599 801 HQ', '599 801', 'HQ');
   Takes('801 hq', '801', 'HQ');
   Takes('801HQ', '801', 'HQ');
   Takes('HQ 801', '801', 'HQ');
   Takes('5NN T1', '599 01', '');
   Takes('599 0', '599 0', '');
end;

procedure TContestRSGBCommonwealthTests.Test_ParseRefusals;
var
   exch: ContestExchange;
   msg: string;
   rules: TContestBase;
begin
   BeginTest('Test_ParseRefusals');
   CheckFalse(ParseAs('599 72 KENT', exch, msg), 'a word that is neither a number nor HQ');
   CheckEquals(SExchangeImproperCommonwealthWord, msg, 'and it says what to send');
   CheckFalse(ParseAs('599 HQX', exch, msg), 'HQX is not HQ');
   CheckFalse(ParseAs('HQ', exch, msg), 'HQ with no serial');
   CheckEquals(TC_NOQSONUMBERFOUND, msg, 'no serial');
   CheckFalse(ParseAs('', exch, msg), 'nothing');

   (* T1HQ has a callsign's shape: the operator is asked, never answered for. *)
   rules := Make(TheContest, Entrant('G3AAA', 'G', Europe));
   try
      CheckTrue(rules.RefusesCallFromExchangeWord('T1HQ', nil, msg), 'T1HQ');
      CheckTrue(Pos('T1 HQ', msg) > 0, 'it offers T1 HQ: ' + msg);
      CheckFalse(rules.RefusesCallFromExchangeWord('VE3AAA', nil, msg), 'a call is a call');
      CheckFalse(rules.RefusesCallFromExchangeWord('HQ', nil, msg), 'HQ alone');
   finally
      rules.Free;
   end;
end;

(* THROUGH MainUnit.ParametersOkay, as Enter does, with the shipped cty.dat. *)
procedure TContestRSGBCommonwealthTests.Test_RealEngine;
var
   engine: TQSOPartyEngine;
   rx: ContestExchange;
   accepted: boolean;
begin
   BeginTest('Test_RealEngine');
   engine := TQSOPartyEngine.Create(TheContest);
   try
      Contest := TheContest;
      Settings.Qso.ByBand := True;
      Settings.Qso.ByMode := False;
      ReleaseActiveContest;
      engine.Enter('VA3AAA', '599 801 HQ', Band80, CW, eCW, accepted, rx);
      CheckTrue(accepted, '599 801 HQ: ' + string(ExchangeErrorMessage));
      CheckEquals(801, rx.NumberReceived, 'the serial');
      CheckEquals('HQ', string(rx.QTHString), 'HQ');
      CheckEquals('VE', string(rx.QTH.CountryID), 'the country');

      engine.Enter('VK3AAA', '599 0', Band40, CW, eCW, accepted, rx);
      CheckTrue(accepted, '"if you are not sent an exchange, log a zero": ' + string(ExchangeErrorMessage));
      CheckEquals(0, rx.NumberReceived, 'the zero');
      CheckEquals('', string(rx.QTHString), 'no HQ');

      engine.Enter('VK3BBB', '599 12 NSW', Band40, CW, eCW, accepted, rx);
      CheckFalse(accepted, 'a third word is refused');
   finally
      engine.Free;
   end;
end;

(* The sponsor's sample, docs/ContestRules/Commonwealth/cabrillo-format.txt:
     599 0003 -- <call> 599 801 HQ *)
procedure TContestRSGBCommonwealthTests.Test_ExportColumns;
var
   rules: TContestBase;
   my: TMyStationExchange;
   ctx: TCabrilloQSOContext;
begin
   BeginTest('Test_ExportColumns');
   rules := Make(TheContest, Entrant('GW3AAA', 'GW', Europe));
   try
      my := Default(TMyStationExchange);
      my.MyState := 'FL';
      ctx := Default(TCabrilloQSOContext);
      ctx.RSTSent := '599';
      ctx.RSTReceived := '599';
      CheckEquals('599 0003     --', TrimRight(rules.FormatCabrilloSentExchange(my,
         Worked('VA3AAA', 'VE', NorthAmerica, Band80, 'HQ'), ctx)), 'sent');
      CheckEquals('599 0801   HQ', TrimRight(rules.FormatCabrilloReceivedExchange(my,
         Worked('VA3AAA', 'VE', NorthAmerica, Band80, 'HQ'), ctx)), 'received from HQ');
      CheckEquals('599 0801   --', TrimRight(rules.FormatCabrilloReceivedExchange(my,
         Worked('VA3AAA', 'VE', NorthAmerica), ctx)), 'received from another');
      CheckEquals('599 3', rules.FormatADIFSentExchange(my,
         Worked('VA3AAA', 'VE', NorthAmerica)), 'ADIF holds what was sent: no dashes, no state');

      rules.SetStation(Entrant('G6AAA', 'G', Europe, 'HQ'));
      CheckEquals('599 0003     HQ', TrimRight(rules.FormatCabrilloSentExchange(my,
         Worked('VA3AAA', 'VE', NorthAmerica), ctx)), 'an HQ station sends HQ');
      CheckEquals('599 3 HQ', rules.FormatADIFSentExchange(my,
         Worked('VA3AAA', 'VE', NorthAmerica)), 'and so does its ADIF');
      CheckEquals(0, Pos('<QTH', UpperCase(rules.EmitADIFReceivedFields(
         Worked('VA3AAA', 'VE', NorthAmerica, Band80, 'HQ')))), 'HQ is no QTH in ADIF');
   finally
      rules.Free;
   end;
end;

procedure TContestRSGBCommonwealthTests.Test_ADIFImport;
var
   identity: TContestBase;
   temps: TADIFRecordTemps;
   session: TADIFImportSession;
   exch: ContestExchange;
begin
   BeginTest('Test_ADIFImport');
   identity := ContestIdentity(TheContest);
   session := Default(TADIFImportSession);
   temps := Default(TADIFRecordTemps);
   temps.SRX_String := '599 801 HQ';
   exch := Worked('VA3AAA', 'VE', NorthAmerica);
   identity.ApplyADIFImport(temps, session, exch);
   CheckEquals('HQ', string(exch.QTHString), 'HQ comes back from our own export');
   temps.SRX_String := '599 801';
   exch := Worked('VA3AAA', 'VE', NorthAmerica, Band20, 'TORONTO');
   identity.ApplyADIFImport(temps, session, exch);
   CheckEquals('', string(exch.QTHString), 'a town is not part of this exchange');
end;

(* 4(l): "Assisted entries may spot their own station on the DX cluster ... no
   more frequently than every 10 minutes." *)
procedure TContestRSGBCommonwealthTests.Test_SelfSpotting;
var
   identity: TContestBase;
begin
   BeginTest('Test_SelfSpotting');
   identity := ContestIdentity(TheContest);
   CheckTrue(identity.AllowsSelfSpottingIn(caASSISTED, coSINGLEOP, 'FIXED'), 'assisted');
   CheckTrue(identity.AllowsSelfSpottingIn(caNONASSISTED, coMULTIOP, 'FIXED'), 'multi-operator is an assisted section');
   CheckFalse(identity.AllowsSelfSpottingIn(caNONASSISTED, coSINGLEOP, 'FIXED'), 'not assisted');
   CheckEquals(10, identity.SelfSpotMinimumMinutes, 'the sponsor''s ten minutes');
end;

procedure TContestRSGBCommonwealthTests.RunAllTests;
begin
   Test_Identity;
   Test_BandsAndMode;
   Test_EveryListedAreaIsRead;
   Test_CallAreas;
   Test_Points;
   Test_HQRules;
   Test_Bonus;
   Test_Parse;
   Test_ParseRefusals;
   Test_RealEngine;
   Test_ExportColumns;
   Test_ADIFImport;
   Test_SelfSpotting;
end;

end.
