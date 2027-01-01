(*
 Copyright Thomas M. Schaefer, NY4I (c) 2027.

 This file is part of TR4W  (TEST)

 TR4W is free software: you can redistribute it and/or
 modify it under the terms of the GNU General Public License as
 published by the Free Software Foundation, either version 2 of the
 License, or (at your option) any later version.
 *)

(* THE UKSMG SUMMER ES CONTEST -- issue 166. The rules are
  docs/ContestRules/UKSMG; each test quotes the rule it holds. Calls and member
  numbers are invented. The committee's calls are read from the class. *)
unit uTestContestUKSMGSummerEs;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TContestUKSMGSummerEsTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_Identity;
      procedure Test_BandAndModes;
      procedure Test_Kilometers;
      procedure Test_SponsorsScoreExample;
      procedure Test_CommitteeCallsPayOnce;
      procedure Test_MultiplierKeys;
      procedure Test_Parse;
      procedure Test_ParseRefusals;
      procedure Test_RealEngineCountsEachMultiplierOnce;
      procedure Test_ExportColumns;
      procedure Test_ADIFRoundTrip;
      procedure Test_MemberNumberAtNewContest;
      procedure Test_TheEDIFile;
      procedure Test_OtherContestsKeepTheirEDIFile;
   end;

implementation

uses
   SysUtils,
   VC,
   uSettingsModel,
   uAppStrings,
   uTR4WStrings,
   uMults,
   uGridDistance,
   uContestBase,
   uContestFactory,
   uContestRegistry,
   uContestUKSMGSummerEs,
   uEDIFile,
   uTestContestObjects,
   uTestExchangeParserStub,
   uTestQSOPartyEngine,
   LogDupe,
   LogEdit,
   LogStuff,
   PostUnit;

function TheContest: TContestHandle;
begin
   if not FindContestById(UKSMG_SUMMER_ES_CONTEST_ID, Result) then
      begin
      raise Exception.Create('UKSMG-SUMMER-ES is not registered');
      end;
end;

function Entrant: TStationContext;
begin
   Result := NoStation;
   Result.MyGrid := 'IO90IR';
   Result.MyCountry := 'G';
   Result.MyContinent := Europe;
end;

function Worked(const aCall, aGrid: string; aMember: Word = $FFFF;
                aBand: BandType = Band6): ContestExchange;
begin
   Result := Default(ContestExchange);
   Result.ceRecordKind := rkQSO;
   Result.ceContest := TheContest;
   Result.Callsign := CallString(aCall);
   Result.Band := aBand;
   Result.Mode := CW;
   Result.ExtMode := eCW;
   Result.QTHString := ShortString(aGrid);
   Result.DomesticQTH := ShortString(aGrid);
   Result.TenTenNum := aMember;
   Result.RSTSent := 599;
   Result.RSTReceived := 599;
   Result.NumberSent := 1;
   Result.NumberReceived := 52;
end;

function PointsOf(const aQso: ContestExchange): integer;
var
   rules: TContestBase;
   qso: ContestExchange;
begin
   rules := Make(TheContest, Entrant);
   try
      qso := aQso;
      rules.ScoreQSO(qso);
      Result := qso.QSOPoints;
   finally
      rules.Free;
   end;
end;

procedure TContestUKSMGSummerEsTests.Test_Identity;
var
   identity: TContestBase;
   legacy: integer;
begin
   BeginTest('Test_Identity');
   CheckTrue(ContestClassFor(TheContest) = TContestUKSMGSummerEs, 'the id resolves to its class');
   CheckFalse(ContestLegacyNumber(TheContest, legacy), 'a new contest has no legacy number');
   identity := ContestIdentity(TheContest);
   CheckEquals('UKSMG Summer Es Contest', identity.DisplayName, 'display name');
   CheckEquals('UKSMG', identity.CabrilloName, 'the sponsor''s sample log');
   CheckEquals('UKSMG-SUMMER-ES', identity.ADIFContestId, 'the sponsor''s ADIF sample');
   CheckTrue(identity.Flags = [cfQSOByBand, cfVHFBandsEnabled], 'one band; each multiplier once');
   CheckTrue(identity.HasDXMultiplier, 'DXCC entities');
   CheckTrue(identity.HasDomesticMultiplier, 'grid squares');
   CheckTrue(identity.HasPrefixMultiplier, 'members');
   CheckFalse(identity.HasZoneMultiplier, 'no zones');
   CheckFalse(identity.HasGridSquareMultiplier, 'a rover is not a new station in every square');
   CheckTrue(identity.CountryMode = ARRLCountryMode, 'DXCC entities only');
   CheckFalse(identity.AllowsSelfSpotting, '"self-spotting ... is not allowed"');
end;

(* "on the Six Metre band"; "SSB, CW, FM, AM, SSTV and RTTY. MGM contacts are
   not permitted." *)
procedure TContestUKSMGSummerEsTests.Test_BandAndModes;
var
   identity: TContestBase;
   b: BandType;
begin
   BeginTest('Test_BandAndModes');
   identity := ContestIdentity(TheContest);
   for b := Low(BandType) to High(BandType) do
      begin
      CheckTrue(identity.UsesBand(b) = (b = Band6), 'band ' + IntToStr(Ord(b)));
      end;
   CheckTrue(ContestCreditsMode(identity, CW, eCW), 'CW');
   CheckTrue(ContestCreditsMode(identity, Phone, eUSB), 'SSB');
   CheckTrue(ContestCreditsMode(identity, Phone, eFM), 'FM');
   CheckTrue(ContestCreditsMode(identity, Phone, eAM), 'AM');
   CheckTrue(ContestCreditsMode(identity, Digital, eRTTY), 'RTTY');
   CheckFalse(ContestCreditsMode(identity, Digital, eFT8), 'FT8 is MGM');
   CheckFalse(ContestCreditsMode(identity, Digital, eData), 'generic data is not RTTY');
   CheckEquals(0, PointsOf(Worked('I7AAA', 'JN71QQ', $FFFF, Band10)), 'a 10 m contact');
   CheckEquals(0, PointsOf(Worked('I7AAA/AM', 'JN71QQ')), '"Aeronautical mobile contacts are not permitted"');
end;

(* "1 point per kilometre"; "calculated from the midpoint of the large
   four-character grid square received". The reference distances were worked
   out apart from the program (Python, the spherical law of cosines, 6371.4
   km). *)
procedure TContestUKSMGSummerEsTests.Test_Kilometers;
var
   km: Double;
begin
   BeginTest('Test_Kilometers');
   CheckEquals(1623, PointsOf(Worked('I7AAA', 'JN71QQ')), 'a six-character locator');
   CheckEquals(5266, PointsOf(Worked('W1AW', 'FN41')), 'the midpoint of a four-character square');
   CheckEquals(0, PointsOf(Worked('G4AAA', 'IO90IR')), 'the same locator');
   CheckEquals(0, PointsOf(Worked('G4AAA', '')), 'no grid, no distance');
   CheckFalse(TryGridMidpointKm('IO90IR', 'NOGRID', DEFAULT_GRID_SPHERE_RADIUS_KM, km), 'not a grid');
   CheckTrue(km = 0.0, 'and no distance');
end;

(* "a station with 145,000 km, 34 DXCC entities, 120 Grid Squares, 55 Members
   and 2 Committee callsigns worked would score ... 251,500". *)
procedure TContestUKSMGSummerEsTests.Test_SponsorsScoreExample;
var
   rules: TContestBase;
   view: TLoggedQSOList;
   totals: TScoreTotals;
begin
   BeginTest('Test_SponsorsScoreExample');
   rules := Make(TheContest, Entrant);
   view := TLoggedQSOList.Create;
   try
      totals := Default(TScoreTotals);
      totals.ScoredBand := AllBands;
      totals.SessionCountsMultipliers := True;
      totals.QSOPoints := 145000;
      totals.Mults[AllBands, Both, rmDX] := 34;
      totals.Mults[AllBands, Both, rmDomestic] := 120;
      totals.Mults[AllBands, Both, rmPrefix] := 55;
      CheckEquals(249500, rules.FinalScore(totals, view), 'with no committee station');
      view.Add(Worked(rules.BonusStations[0].Call, 'IO90IR'));
      view.Add(Worked(rules.BonusStations[1].Call, 'IO91WP'));
      CheckEquals(251500, rules.FinalScore(totals, view), 'the sponsor''s example');
   finally
      view.Free;
      rules.Free;
   end;
end;

procedure TContestUKSMGSummerEsTests.Test_CommitteeCallsPayOnce;
var
   rules: TContestBase;
   view: TLoggedQSOList;
   totals: TScoreTotals;
   qso: ContestExchange;
   i: integer;
begin
   BeginTest('Test_CommitteeCallsPayOnce');
   rules := Make(TheContest, Entrant);
   view := TLoggedQSOList.Create;
   try
      totals := Default(TScoreTotals);
      totals.ScoredBand := AllBands;
      totals.SessionCountsMultipliers := True;
      CheckEquals(11, Length(rules.BonusStations), 'the sponsor''s 2027 list');
      for i := 0 to High(rules.BonusStations) do
         begin
         view.Add(Worked(rules.BonusStations[i].Call, 'IO90IR'));
         end;
      CheckEquals(11000, rules.FinalScore(totals, view), 'each one once');
      view.Add(Worked(rules.BonusStations[0].Call, 'IO90IR'));
      CheckEquals(11000, rules.FinalScore(totals, view), 'never twice');
      view.Clear;
      qso := Worked(rules.BonusStations[0].Call, 'IO90IR');
      qso.ceDupe := True;
      view.Add(qso);
      CheckEquals(0, rules.FinalScore(totals, view), 'a duplicate pays nothing');
   finally
      view.Free;
      rules.Free;
   end;
end;

procedure TContestUKSMGSummerEsTests.Test_MultiplierKeys;
var
   identity: TContestBase;
   prefix: PrefixMultiplierString;
   dx: DXMultiplierString;
   qso: ContestExchange;
begin
   BeginTest('Test_MultiplierKeys');
   identity := ContestIdentity(TheContest);
   qso := Worked('I7AAA', 'JN71QQ', 1234);
   qso.QTH.CountryID := 'I';
   CheckTrue(identity.PrefixMultiplierKey(qso, prefix), 'the member key is decided');
   CheckEquals('1234', string(prefix), 'the member number');
   CheckTrue(identity.DXMultiplierKey(qso, dx), 'the DXCC key is decided');
   CheckEquals('I', string(dx), 'the country');
   CheckTrue(identity.PrefixMultiplierKey(Worked('I7AAA', 'JN71QQ'), prefix), 'a non-member too');
   CheckEquals('', string(prefix), 'and it is no multiplier');
   CheckEquals('JN71', identity.DomesticMultiplierHint('jn71qq'), 'the square of a locator');
   CheckEquals('', identity.DomesticMultiplierHint('NOGRID'), 'not a grid');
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
   rules := Make(TheContest, Entrant);
   try
      Result := rules.ParseReceivedExchange(aText, session, aExch, aMessage);
   finally
      rules.Free;
   end;
end;

procedure TContestUKSMGSummerEsTests.Test_Parse;

   procedure Takes(const aText, aParsed: string; aMember: integer);
   var
      exch: ContestExchange;
      msg: string;
   begin
      CheckTrue(ParseAs(aText, exch, msg), aText + ': ' + msg);
      CheckEquals('ParseRSTQSONumberAndGridSquare ' + aParsed, GAskedText, aText);
      CheckEquals(aMember, exch.TenTenNum, aText + ': the member number');
   end;

begin
   BeginTest('Test_Parse');
   Takes('599 052 JN71QQ 1234', '599 052 JN71QQ', 1234);
   Takes('599 052 JN71QQ', '599 052 JN71QQ', $FFFF);
   Takes('52 jn71qq 7', '52 JN71QQ', 7);
   Takes('59 123 FN41', '59 123 FN41', $FFFF);
   Takes('599 052 JN71QQ 0', '599 052 JN71QQ', $FFFF);
   Takes('5NN T52 JN71QQ 9999', '599 052 JN71QQ', 9999);
   CheckFalse(ContestIdentity(TheContest).MayBeACallsign('JN71QQ'), 'a grid is never taken as the call');
   CheckTrue(ContestIdentity(TheContest).MayBeACallsign('I7AAA'), 'a call may be');
end;

procedure TContestUKSMGSummerEsTests.Test_ParseRefusals;
var
   exch: ContestExchange;
   msg: string;
begin
   BeginTest('Test_ParseRefusals');
   CheckFalse(ParseAs('599 52', exch, msg), 'no grid');
   CheckEquals(SExchangeGridRequired, msg, 'it asks for the grid');
   CheckFalse(ParseAs('JN71QQ', exch, msg), 'no serial');
   CheckEquals(TC_NOQSONUMBERFOUND, msg, 'it asks for the serial');
   CheckFalse(ParseAs('599 52 JN71QQ 10000', exch, msg), 'member numbers are 1 to 9999');
   CheckEquals(UnicodeFormat(SExchangeImproperUKSMGMember, ['10000']), msg, 'it names the number');
   CheckFalse(ParseAs('599 52 JN71QQ 12 13', exch, msg), 'two member numbers');
   CheckFalse(ParseAs('599 52 1234 JN71QQ', exch, msg), 'three numbers before the grid');
   CheckFalse(ParseAs('599 52 JN7Q', exch, msg), 'a misspelled grid');
   CheckEquals(SExchangeImproperUKSMGWord, msg, 'it says what to send');
   CheckFalse(ParseAs('599 52 JN71QQ JO65', exch, msg), 'two grids');
end;

(* THROUGH MainUnit.ParametersOkay and the real multiplier sheet. *)
procedure TContestUKSMGSummerEsTests.Test_RealEngineCountsEachMultiplierOnce;
var
   engine: TQSOPartyEngine;
   rx: ContestExchange;
   accepted: boolean;
begin
   BeginTest('Test_RealEngineCountsEachMultiplierOnce');
   engine := TQSOPartyEngine.Create(TheContest);
   try
      Contest := TheContest;
      Settings.Qso.ByBand := True;
      Settings.Qso.ByMode := False;
      Settings.Mult.ByBand := False;
      Settings.Mult.ByMode := False;
      DomesticMultByBand := dmbbDefauld;
      ReleaseActiveContest;

      engine.Enter('I7AAA', '599 52 JN71QQ 1234', Band6, CW, eCW, accepted, rx);
      CheckTrue(accepted, 'a member: ' + string(ExchangeErrorMessage));
      CheckEquals(52, rx.NumberReceived, 'the serial');
      CheckEquals('JN71QQ', UpperCase(string(rx.QTHString)), 'the grid');
      CheckEquals('JN71', string(rx.DomMultQTH), 'the square');
      CheckEquals(1234, rx.TenTenNum, 'the member number');
      CheckTrue(rx.DomesticMult, 'a new square');
      CheckTrue(rx.DXMult, 'a new country');
      CheckTrue(rx.PrefixMult, 'a new member');

      engine.Enter('I7BBB', '599 3 JN71AA', Band6, CW, eCW, accepted, rx);
      CheckTrue(accepted, 'a non-member: ' + string(ExchangeErrorMessage));
      CheckFalse(rx.DomesticMult, 'the same square, another locator');
      CheckFalse(rx.DXMult, 'the same country');
      CheckFalse(rx.PrefixMult, 'no member number, no member');

      engine.Enter('DL1AAA', '59 4 JO62 1234', Band6, Phone, eUSB, accepted, rx);
      CheckTrue(accepted, 'a four-character square: ' + string(ExchangeErrorMessage));
      CheckTrue(rx.DomesticMult, 'a new square');
      CheckTrue(rx.DXMult, 'a new country');
      CheckFalse(rx.PrefixMult, 'the same member number again, on phone');

      engine.Enter('DL2AAA', '599 52', Band6, CW, eCW, accepted, rx);
      CheckFalse(accepted, 'no grid is refused');
   finally
      engine.Free;
   end;
end;

(* The sponsor's template: 'nnn nnnn ****** nnnn' for each station, and "0" in
   the file for a non-member. *)
procedure TContestUKSMGSummerEsTests.Test_ExportColumns;
var
   rules: TContestBase;
   my: TMyStationExchange;
   ctx: TCabrilloQSOContext;
begin
   BeginTest('Test_ExportColumns');
   rules := Make(TheContest, Entrant);
   try
      my := Default(TMyStationExchange);
      my.MyGrid := 'JO65FR';
      my.MyMemberNo := '1520';
      ctx := Default(TCabrilloQSOContext);
      ctx.RSTSent := '599';
      ctx.RSTReceived := '599';
      ctx.HisQTH := 'JN71QQ';
      CheckEquals('599 0001 JO65FR 1520 ',
                  rules.FormatCabrilloSentExchange(my, Worked('I7AAA', 'JN71QQ', 9999), ctx), 'sent by a member');
      CheckEquals('599 0052 JN71QQ 9999',
                  rules.FormatCabrilloReceivedExchange(my, Worked('I7AAA', 'JN71QQ', 9999), ctx), 'received from a member');
      CheckEquals('599 0052 JN71QQ 0   ',
                  rules.FormatCabrilloReceivedExchange(my, Worked('I7AAA', 'JN71QQ'), ctx), 'received from a non-member');
      CheckEquals('599 1 JO65FR 1520',
                  rules.FormatADIFSentExchange(my, Worked('I7AAA', 'JN71QQ')), 'ADIF, a member');

      ctx.HisQTH := 'FN41';
      CheckEquals('599 0052 FN41   0   ',
                  rules.FormatCabrilloReceivedExchange(my, Worked('W1AW', 'FN41'), ctx), 'a four-character square');

      my.MyMemberNo := '';
      my.MyState := '99';
      CheckEquals('599 0001 JO65FR 0    ',
                  rules.FormatCabrilloSentExchange(my, Worked('I7AAA', 'JN71QQ'), ctx), 'sent by a non-member');
      CheckEquals('599 1 JO65FR',
                  rules.FormatADIFSentExchange(my, Worked('I7AAA', 'JN71QQ')),
                  '"no need for non members to send 0 ... over the air"');
   finally
      rules.Free;
   end;
end;

procedure TContestUKSMGSummerEsTests.Test_ADIFRoundTrip;
var
   identity: TContestBase;
   temps: TADIFRecordTemps;
   session: TADIFImportSession;
   exch: ContestExchange;
   fields: string;
begin
   BeginTest('Test_ADIFRoundTrip');
   identity := ContestIdentity(TheContest);
   fields := identity.EmitADIFExchangeFields(Default(TMyStationExchange),
                                             Worked('I7AAA', 'JN71QQ', 1234), True);
   CheckTrue(Pos('<SRX_STRING:18>599 52 JN71QQ 1234', fields) > 0, 'SRX_STRING: ' + fields);
   CheckTrue(Pos('<UKSMG:4>1234', fields) > 0, 'ADIF''s UKSMG field: ' + fields);
   fields := identity.EmitADIFExchangeFields(Default(TMyStationExchange),
                                             Worked('I7AAA', 'JN71QQ'), True);
   CheckEquals(0, Pos('<UKSMG', fields), 'no number, no UKSMG field');

   session := Default(TADIFImportSession);
   temps := Default(TADIFRecordTemps);
   temps.SRX_String := '599 52 JN71QQ 1234';
   temps.GridSquare := 'JN71QQ';
   exch := Worked('I7AAA', '');
   identity.ApplyADIFImport(temps, session, exch);
   CheckEquals('JN71QQ', string(exch.QTHString), 'the grid');
   CheckEquals('JN71', string(exch.DomMultQTH), 'its square');
   CheckEquals(1234, exch.TenTenNum, 'the member number');
   CheckEquals('1234', string(exch.Prefix), 'and its key');

   temps.SRX_String := '052';
   temps.GridSquare := 'jn71';
   exch := Worked('I7AAA', '');
   identity.ApplyADIFImport(temps, session, exch);
   CheckEquals('JN71', string(exch.QTHString), 'another logger''s grid');
   CheckEquals($FFFF, exch.TenTenNum, 'a serial is not a member number');
end;

procedure TContestUKSMGSummerEsTests.Test_MemberNumberAtNewContest;
var
   identity: TContestBase;
   number: Word;
begin
   BeginTest('Test_MemberNumberAtNewContest');
   identity := ContestIdentity(TheContest);
   CheckEquals('', identity.NewContestValueRefusal(ncfMyMemberNo, '1520'), 'a member number');
   CheckTrue(identity.NewContestValueRefusal(ncfMyMemberNo, '0') <> '', '0 is no member number');
   CheckTrue(identity.NewContestValueRefusal(ncfMyMemberNo, '12345') <> '', 'nor is 12345');
   CheckTrue(identity.NewContestValueRefusal(ncfMyMemberNo, 'FL') <> '', 'nor is a state');
   CheckTrue(TContestUKSMGSummerEs.TryMembershipNumber('0009', number), '0009');
   CheckEquals(9, number, 'is 9');
end;

function EDIContact(const aCall, aGrid: string; aMember: Word; aMinute, aSent,
                    aReceived, aPoints: integer): ContestExchange;
begin
   Result := Worked(aCall, aGrid, aMember);
   Result.Band := Band6;
   Result.Mode := CW;
   Result.ExtMode := eCW;
   Result.tSysTime.qtYear := 27;
   Result.tSysTime.qtMonth := 6;
   Result.tSysTime.qtDay := 19;
   Result.tSysTime.qtHour := 14;
   Result.tSysTime.qtMinute := aMinute;
   Result.RSTSent := 599;
   Result.RSTReceived := 589;
   Result.NumberSent := aSent;
   Result.NumberReceived := aReceived;
   Result.QSOPoints := aPoints;
end;

(* Against the sponsor's page, edi-file-format.txt. *)
procedure TContestUKSMGSummerEsTests.Test_TheEDIFile;
var
   identity: TContestBase;
   facts: TEDIHeaderFacts;
   my: TMyStationExchange;
   first, second, dupe: ContestExchange;
   header: string;

   procedure Holds(const aLine: string);
   begin
      CheckTrue(Pos(#13#10 + aLine + #13#10, header) > 0, aLine + ' in ' + header);
   end;

begin
   BeginTest('Test_TheEDIFile');
   identity := ContestIdentity(TheContest);
   CheckEquals('W1AW.edi', identity.EDIFileName('W1AW', '6'), 'the file');
   CheckTrue(identity.EDIListsInvalidContacts, 'the serials stay in sequence');

   first := EDIContact('I7AAA', 'jn71qq', 20, 1, 1, 2, 1700);
   first.PrefixMult := True;
   first.DomesticMult := True;
   first.DXMult := True;
   second := EDIContact('I7BBB', 'JN71', $FFFF, 9, 12, 102, 1500);
   second.Mode := Phone;
   second.ExtMode := eSSB;
   dupe := EDIContact('I7AAA', 'JN71QQ', 20, 15, 13, 7, 0);
   dupe.ceDupe := True;
   CheckEquals('270619;1401;I7AAA;2;599;001;589;002;0020;JN71QQ;1700;N;N;N;'#13#10,
               identity.EDIQSORecord(first, True), 'three new multipliers');
   CheckEquals('270619;1409;I7BBB;1;599;012;589;102;0;JN71;1500;;;;'#13#10,
               identity.EDIQSORecord(second, True), 'a non-member is 0');
   CheckEquals('270619;1415;I7AAA;2;599;013;589;007;0020;JN71QQ;0;;;;D'#13#10,
               identity.EDIQSORecord(dupe, True), 'a dupe');
   CheckEquals('270619;1409;ERROR;;;012;;;;;0;;;;'#13#10,
               identity.EDIQSORecord(second, False), 'an invalid one');
   second.ExtMode := eAM;
   CheckTrue(Pos(';I7BBB;5;', identity.EDIQSORecord(second, True)) > 0, 'AM');
   second.Mode := FM;
   second.ExtMode := eFM;
   CheckTrue(Pos(';I7BBB;6;', identity.EDIQSORecord(second, True)) > 0, 'FM');
   second.Mode := Digital;
   second.ExtMode := eRTTY;
   CheckTrue(Pos(';I7BBB;7;', identity.EDIQSORecord(second, True)) > 0, 'RTTY');

   my := Default(TMyStationExchange);
   my.MyMemberNo := '1520';
   facts := TEDIHeaderFacts.Create;
   try
      facts.Call := 'W1AW';
      facts.Grid := 'FN31PR';
      facts.BandText := '50 MHz';
      facts.Name := 'HIRAM';
      facts.Street := '225 Main St';
      facts.City := 'Newington';
      facts.Section := 'SINGLE-OP';
      facts.Soapbox := 'Good opening';
      facts.ClaimedScore := 5700;
      facts.Add(first, True);
      facts.Add(second, True);
      facts.Add(dupe, False);
      header := identity.EDIHeader(facts, my);
      CheckEquals(1, Pos('[REG1TEST;1]'#13#10, header), 'the identifier is first');
      Holds('TName=UKSMG Summer Es Contest');
      Holds('TDate=20270619;20270619');
      Holds('PCall=W1AW');
      Holds('PWWLo=FN31PR');
      Holds('PExch=FN31PR 1520');
      Holds('PBand=50 MHz');
      Holds('RName=HIRAM');
      Holds('CQSOs=2;1');
      Holds('CQSOP=3200');
      Holds('CWWLs=1;500;1');
      Holds('CWWLB=500');
      Holds('CExcs=1;500;1');
      Holds('CDXCs=1;500;1');
      Holds('CToSc=5700');
      Holds('CODXC=I7AAA;JN71QQ;1700');
      Holds('[Remarks]'#13#10'Good opening');
      Holds('[QSORecords;3]');
      my.MyMemberNo := '';
      header := identity.EDIHeader(facts, my);
      Holds('PExch=FN31PR 0');
   finally
      facts.Free;
   end;
end;

(* The text TR4W has always written, for a contest that states nothing. *)
procedure TContestUKSMGSummerEsTests.Test_OtherContestsKeepTheirEDIFile;
var
   identity: TContestBase;
   facts: TEDIHeaderFacts;
   qso: ContestExchange;
begin
   BeginTest('Test_OtherContestsKeepTheirEDIFile');
   identity := ContestIdentity(ContestHandleOf(ARRLVHFJUN));
   CheckEquals('W1AW_6.EDI', identity.EDIFileName('W1AW', '6'), 'the file');
   CheckFalse(identity.EDIListsInvalidContacts, 'contacts only');
   qso := EDIContact('I7AAA', 'JN71', 20, 1, 1, -1, 3);
   qso.DomesticMult := True;
   qso.PrefixMult := True;
   CheckEquals('270619;1401;I7AAA;2;599;001;589;-01;;JN71;3;;N;;'#13#10,
               identity.EDIQSORecord(qso, True), 'the line');
   facts := TEDIHeaderFacts.Create;
   try
      facts.SessionName := 'ARRL-VHF-JUN';
      facts.Call := 'W1AW';
      facts.Grid := 'FN31PR';
      facts.BandText := '50 MHz';
      facts.Name := 'HIRAM';
      facts.AddressLine := '225 Main St Newington ';
      facts.Section := 'SINGLE-OP';
      facts.SessionQSOs := 7;
      CheckEquals('[REG1TEST;1]'#13#10'TName=ARRL-VHF-JUN'#13#10'PCall=W1AW'#13#10 +
                  'PWWLo=FN31PR'#13#10'PBand=50 MHz'#13#10'RName=HIRAM'#13#10 +
                  'PAdr1=225 Main St Newington '#13#10'PSect=SINGLE-OP'#13#10 +
                  '[QSORecords;7]'#13#10,
                  identity.EDIHeader(facts, Default(TMyStationExchange)), 'the header');
   finally
      facts.Free;
   end;
end;

procedure TContestUKSMGSummerEsTests.RunAllTests;
begin
   Test_Identity;
   Test_BandAndModes;
   Test_Kilometers;
   Test_SponsorsScoreExample;
   Test_CommitteeCallsPayOnce;
   Test_MultiplierKeys;
   Test_Parse;
   Test_ParseRefusals;
   Test_RealEngineCountsEachMultiplierOnce;
   Test_ExportColumns;
   Test_ADIFRoundTrip;
   Test_MemberNumberAtNewContest;
   Test_TheEDIFile;
   Test_OtherContestsKeepTheirEDIFile;
end;

end.
