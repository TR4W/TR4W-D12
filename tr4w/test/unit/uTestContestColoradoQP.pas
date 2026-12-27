(*
 Copyright Thomas M. Schaefer, NY4I (c) 2026.

 This file is part of TR4W  (TEST)

 TR4W is free software: you can redistribute it and/or
 modify it under the terms of the GNU General Public License as
 published by the Free Software Foundation, either version 2 of the
 License, or (at your option) any later version.

 TR4W is distributed in the hope that it will be useful,
 but WITHOUT ANY WARRANTY; without even the implied warranty of
 MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 GNU General Public License for more details.

 You should have received a copy of the GNU General
     Public License along with TR4W in  GPL_License.TXT.
If not, ref:
http://www.gnu.org/licenses/gpl-3.0.txt
 *)

(* THE COLORADO QSO PARTY'S 2026 RULES (2026-12-20). The sponsor's text is
  docs/ContestRules/QSOParties/Colorado/CO-QSO-PARTY-Rules.txt; each test
  quotes the rule it holds.

  THE SPONSOR PUBLISHES NO SAMPLE CABRILLO LINE (its rules ask only for "a
  Cabrillo log file"), so the columns here are its stated exchange -- RST, then
  the county, state, province or DX -- in the layout every RST and QTH party
  writes. That is a weaker source than a sample line (issue 361).

  NOT PINNED, because the rules do not say: whether CO is a multiplier for a
  Colorado station. See the class header. *)
unit uTestContestColoradoQP;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TContestColoradoQPTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_ColoradoRulesAsStated;
      procedure Test_ColoradoBands;
      procedure Test_ColoradoCreditsCWAndPhoneOnly;
      procedure Test_ColoradoPoints;
      procedure Test_ColoradoInStateTable;
      procedure Test_ColoradoExchangeExport;
      procedure Test_ColoradoADIFImport;
      procedure Test_ColoradoOutOfStateEngine;
      procedure Test_ColoradoInStateEngine;
      procedure Test_ColoradoOldNameLogStillExports;
   end;

implementation

uses
   SysUtils,
   VC,
   uSettingsModel,
   uMults,
   uContestBase,
   uContestFactory,
   uContestRegistry,
   uContestStateQSOPartyBase,
   uContestColoradoQP,
   uADIF,
   uPendingCounties,
   LogDupe,
   LogDom,
   LogStuff,
   uTestContestObjects,
   uTestQSOPartyRules,
   uTestQSOPartyEngine;

function PartyHandle: TContestHandle;
begin
   Result := ContestHandleOf(COLORADOQSOPARTY);
end;

procedure TContestColoradoQPTests.Test_ColoradoRulesAsStated;
var
   identity: TContestBase;
begin
   BeginTest('Test_ColoradoRulesAsStated');
   identity := ContestIdentity(COLORADOQSOPARTY);
   CheckTrue(identity is TContestColoradoQP, 'the registered class');
   CheckTrue(identity.Flags = [cfQSOByBand, cfQSOByMode, cfMultByMode, cfVHFBandsEnabled],
             '"Multipliers are per mode, not per band"; 6 m and 2 m are offered');
   CheckTrue(identity.DupeKeyIncludesReceivedQTH,
             '"same call, band, mode, and Colorado county"');
   CheckEquals(CountyLineCountiesUnlimited,
               TContestStateQSOPartyBase(identity).CountyLineCountiesMax,
               '"Two or more counties may be claimed": no maximum is stated');
   CheckTrue(identity.LogsSeveralQTHsFromOneEntry, 'a county line is one entry');
   CheckFalse(identity.HasDXMultiplier, '"one DX multiplier" is one entry of the file');
   CheckTrue(identity.AllowsSelfSpotting,
             '"Spotting and assisted operation, including self-spotting, are permitted"');
end;

(* "80, 40, 20, 15, 10, 6, and 2 meters." *)
procedure TContestColoradoQPTests.Test_ColoradoBands;
var
   band: BandType;
begin
   BeginTest('Test_ColoradoBands');
   for band := Low(BandType) to High(BandType) do
      begin
      CheckTrue(ContestIdentity(COLORADOQSOPARTY).UsesBand(band) =
                (band in [Band80, Band40, Band20, Band15, Band10, Band6, Band2]),
                'band ' + IntToStr(Ord(band)));
      end;
end;

(* "CW and Phone (SSB, AM, FM). Digital modes are not permitted." *)
procedure TContestColoradoQPTests.Test_ColoradoCreditsCWAndPhoneOnly;
var
   identity: TContestBase;
   mode: ModeType;
   ext: ExtendedModeType;
   qso: ContestExchange;
begin
   BeginTest('Test_ColoradoCreditsCWAndPhoneOnly');
   identity := ContestIdentity(COLORADOQSOPARTY);
   for mode := Low(ModeType) to High(ModeType) do
      begin
      for ext := Low(ExtendedModeType) to High(ExtendedModeType) do
         begin
         CheckTrue(identity.UsesMode(mode, ext) = (mode in [CW, Phone, FM]),
                   ModeStringArray[mode] + '/' + ExtendedModeStringArray[ext]);
         end;
      end;
   qso := PartyQso('K0AAA', Band20, Digital, eRTTY);
   CheckTrue(QSOIsXQSO(identity, qso), 'RTTY is an X-QSO');
   qso := PartyQso('K0AAA', Band160, CW, eCW);
   CheckTrue(QSOIsXQSO(identity, qso), 'so is CW on 160 m');
   qso := PartyQso('K0AAA', Band6, Phone, eFM);
   CheckFalse(QSOIsXQSO(identity, qso), 'FM on 6 m is a good QSO');
end;

(* "Two points are awarded for each valid QSO between a Colorado station and
   any other station." *)
procedure TContestColoradoQPTests.Test_ColoradoPoints;
var
   inState: boolean;
begin
   BeginTest('Test_ColoradoPoints');
   for inState := False to True do
      begin
      CheckEquals(2, PartyPoints(COLORADOQSOPARTY, inState, Band20, CW, eCW), 'CW');
      CheckEquals(2, PartyPoints(COLORADOQSOPARTY, inState, Band80, Phone, eUSB), 'phone');
      CheckEquals(2, PartyPoints(COLORADOQSOPARTY, inState, Band2, FM, eFM), 'FM on 2 m');
      CheckEquals(0, PartyPoints(COLORADOQSOPARTY, inState, Band20, Digital, eRTTY), 'RTTY');
      CheckEquals(0, PartyPoints(COLORADOQSOPARTY, inState, Band20, Digital, eFT8), 'FT8');
      CheckEquals(0, PartyPoints(COLORADOQSOPARTY, inState, Band160, CW, eCW), '160 m');
      CheckEquals(0, PartyPoints(COLORADOQSOPARTY, inState, Band30, CW, eCW), '30 m');
      end;
end;

(* THE IN-STATE FILE, AS THE ENGINE READS IT. *)
procedure TContestColoradoQPTests.Test_ColoradoInStateTable;
begin
   BeginTest('Test_ColoradoInStateTable');
   CheckEquals('MD', InStateMultiplierOf(COLORADOQSOPARTY, 'MD'), 'Maryland');
   CheckEquals('MD', InStateMultiplierOf(COLORADOQSOPARTY, 'DC'),
               '"The District of Columbia counts as Maryland."');
   CheckTrue(CountsForEntrant(COLORADOQSOPARTY, True,
                              InStateMultiplierOf(COLORADOQSOPARTY, 'DC'), rmDomestic),
             'and Maryland through DC is a multiplier');
   (* The shared S48.DOM gives Connecticut the alias CON and Minnesota MIN; the
      county file is read first, so the county the station sent wins. *)
   CheckEquals('CON', InStateMultiplierOf(COLORADOQSOPARTY, 'CON'), 'Conejos, not Connecticut');
   CheckEquals('MIN', InStateMultiplierOf(COLORADOQSOPARTY, 'MIN'), 'Mineral, not Minnesota');
   CheckEquals('CT', InStateMultiplierOf(COLORADOQSOPARTY, 'CT'), 'Connecticut');
   CheckEquals('MN', InStateMultiplierOf(COLORADOQSOPARTY, 'MN'), 'Minnesota');
   CheckEquals('ADA', InStateMultiplierOf(COLORADOQSOPARTY, 'ADA'), 'a county is its own');
   (* "The States of Alaska and Hawaii shall count only as state multipliers." *)
   CheckEquals('AK', InStateMultiplierOf(COLORADOQSOPARTY, 'AK'), 'Alaska');
   CheckEquals('HI', InStateMultiplierOf(COLORADOQSOPARTY, 'HI'), 'Hawaii');
   CheckEquals('LA', InStateMultiplierOf(COLORADOQSOPARTY, 'LA'), 'Louisiana');
   CheckEquals('NL', InStateMultiplierOf(COLORADOQSOPARTY, 'NL'), 'a province');
   CheckEquals('DX', InStateMultiplierOf(COLORADOQSOPARTY, 'DX'), 'the one DX');
   CheckEquals('', InStateMultiplierOf(COLORADOQSOPARTY, 'BOB'), 'a name is no QTH');
end;

(* "Colorado stations send RST plus the 3-character Colorado county
   abbreviation. Stations outside Colorado send RST plus their State, Canadian
   Province or Territory, or "DX"". *)
procedure TContestColoradoQPTests.Test_ColoradoExchangeExport;
var
   party: TContestBase;
   my: TMyStationExchange;
   qso: ContestExchange;
   ctx: TCabrilloQSOContext;
   station: TStationContext;
begin
   BeginTest('Test_ColoradoExchangeExport');
   station := NoStation;
   party := Make(COLORADOQSOPARTY, station);
   try
      my := Default(TMyStationExchange);
      my.MyName := 'TOM';
      my.MyState := 'ADA';
      qso := PartyQso('W3AAA', Band20, CW, eCW);
      qso.RSTSent := 599;
      qso.RSTReceived := 599;
      qso.QTHString := 'PA';
      qso.DomesticQTH := 'PA';
      ctx := Default(TCabrilloQSOContext);
      ctx.RSTSent := '599';
      ctx.RSTReceived := '599';
      ctx.HisQTH := 'PA';
      CheckEquals('599 ADA    ', party.FormatCabrilloSentExchange(my, qso, ctx),
                  'Cabrillo sent: RST and county, no name');
      CheckEquals('599 PA     ', party.FormatCabrilloReceivedExchange(my, qso, ctx),
                  'Cabrillo received: RST and state');
      CheckEquals('599 ADA    ', party.FormatADIFSentExchange(my, qso), 'ADIF sent');
      my.MyState := '';
      CheckEquals('599 DX     ', party.FormatCabrilloSentExchange(my, qso, ctx),
                  'a DX entrant sends DX');
      CheckEquals('599 DX     ', party.FormatADIFSentExchange(my, qso),
                  'and its ADIF says so');
      station.MyState := 'ADA';
      CheckEquals(EXCHANGE_MESSAGE, party.CQExchangeDefault(station), 'the CW exchange of a county');
      CheckEquals(EXCHANGE_MESSAGE, party.CQExchangeDefault(NoStation), 'and of a DX station');
   finally
      party.Free;
   end;
end;

(* THE NEW EXCHANGE COMES BACK FROM ADIF: TR4W's own SRX_STRING, RST first, and
   a QTH tag. *)
procedure TContestColoradoQPTests.Test_ColoradoADIFImport;

   procedure CheckImport(const aSRXString, aQTHTag, aExpected: string);
   var
      temps: TADIFRecordTemps;
      session: TADIFImportSession;
      exch: ContestExchange;
   begin
      temps := Default(TADIFRecordTemps);
      temps.SRX_String := aSRXString;
      exch := Default(ContestExchange);
      exch.ceContest := PartyHandle;
      exch.RSTReceived := 599;
      exch.QTHString := ShortString(aQTHTag);
      session := NeutralADIFImportSession;
      session.DoingDomesticMults := True;
      ContestIdentity(COLORADOQSOPARTY).ApplyADIFImport(temps, session, exch);
      CheckEquals(aExpected, string(exch.DomesticQTH),
                  'SRX_STRING "' + aSRXString + '", QTH "' + aQTHTag + '"');
   end;

begin
   BeginTest('Test_ColoradoADIFImport');
   CheckImport('599 ADA', '', 'ADA');
   CheckImport('599 DX', '', 'DX');
   CheckImport('599 ADA', 'ADA', 'ADA');
end;

(* A STATION OUTSIDE COLORADO, through the real parser, dupe sheet and
   multiplier sheet: "each Colorado county worked", per mode. *)
procedure TContestColoradoQPTests.Test_ColoradoOutOfStateEngine;
var
   engine: TQSOPartyEngine;
   rx: ContestExchange;
   accepted: boolean;
   dupe: boolean;
begin
   BeginTest('Test_ColoradoOutOfStateEngine');
   engine := TQSOPartyEngine.Create(PartyHandle);
   try
      engine.Activate(False);
      CheckEquals(64, mo.DomList.Count, '"Maximum multipliers per mode: 64"');

      dupe := engine.Enter('K0AAA', '599 ADA', Band20, CW, eCW, accepted, rx);
      CheckTrue(accepted, 'RST and county: ' + string(ExchangeErrorMessage));
      CheckFalse(dupe, 'the first contact');
      CheckEquals(2, Integer(rx.QSOPoints), 'two points');
      CheckTrue(rx.DomesticMult, 'a new county');
      CheckEquals('599 ADA    ', PartyReceivedCabrilloColumn(PartyHandle, rx),
                  'its received Cabrillo column');

      engine.Enter('K0AAA', 'ADA', Band40, CW, eCW, accepted, rx);
      CheckTrue(accepted, 'the county alone, with the default RST');
      CheckFalse(rx.DomesticMult, 'not a multiplier again on another band');

      dupe := engine.Enter('K0AAA', '59 ADA', Band20, Phone, eUSB, accepted, rx);
      CheckFalse(dupe, 'another mode is no dupe');
      CheckTrue(rx.DomesticMult, 'and the county counts again, once per mode');
      CheckEquals(2, Integer(rx.QSOPoints), 'phone is two points as well');

      (* A dupe is the "same call, band, mode, and Colorado county". *)
      dupe := engine.Enter('K0AAA', '599 BOU', Band20, CW, eCW, accepted, rx);
      CheckFalse(dupe, 'the same call from another county');
      CheckTrue(rx.DomesticMult, 'which is a new multiplier');
      dupe := engine.Enter('K0AAA', '599 BOU', Band20, CW, eCW, accepted, rx);
      CheckTrue(dupe, 'the same county again is a dupe');
      CheckEquals(0, Integer(rx.QSOPoints), 'worth nothing');

      (* "QSOs must include at least one Colorado station". *)
      engine.Enter('W3AAA', '599 PA', Band20, CW, eCW, accepted, rx);
      CheckFalse(accepted, 'Pennsylvania is no Colorado station');
      engine.Enter('DL1AAA', '599 DX', Band20, CW, eCW, accepted, rx);
      CheckFalse(accepted, 'nor is a DX station');
      engine.Enter('K0BBB', '599 BOB', Band20, CW, eCW, accepted, rx);
      CheckFalse(accepted, 'a name alone is no exchange');
      engine.Enter('K0BBB', '', Band20, CW, eCW, accepted, rx);
      CheckFalse(accepted, 'nor is nothing');

      (* "for example, ELP/TEL, BEN/KIO/PRO where more counties meet". *)
      ClearPendingCounties;
      engine.Enter('K0LIN', '599 ELP/TEL', Band20, CW, eCW, accepted, rx);
      CheckTrue(accepted, 'a two-county line');
      CheckEquals('ELP', UpperCase(string(rx.DomMultQTH)), 'the first county is this QSO''s');
      CheckEquals(1, PendingCountiesCount, 'and the second waits to be logged');
      ClearPendingCounties;
      engine.Enter('K0LIN', '599 BEN/KIO/PRO', Band20, CW, eCW, accepted, rx);
      CheckTrue(accepted, 'a three-county line');
      CheckEquals(2, PendingCountiesCount, 'two more to be logged');
      ClearPendingCounties;

      engine.Enter('K0RY', '599 WEL', Band20, Digital, eRTTY, accepted, rx);
      CheckTrue(accepted, 'an RTTY contact can be logged');
      CheckTrue(LoggedQSOIsXQSO(rx), 'as an X-QSO');
      CheckEquals(0, Integer(rx.QSOPoints), 'worth nothing');
      CheckFalse(rx.DomesticMult, 'and no multiplier');
      engine.Enter('K0TB', '599 WEL', Band160, CW, eCW, accepted, rx);
      CheckTrue(LoggedQSOIsXQSO(rx), '160 m is an X-QSO too');
      engine.Enter('K0RY', '599 WEL', Band20, CW, eCW, accepted, rx);
      CheckTrue(rx.DomesticMult, 'neither marked Weld as worked');
   finally
      engine.Free;
   end;
end;

(* A COLORADO STATION: "each Colorado county, U.S. state, Canadian province or
   territory, and one DX multiplier if any DX station is worked", per mode. *)
procedure TContestColoradoQPTests.Test_ColoradoInStateEngine;
var
   engine: TQSOPartyEngine;
   rx: ContestExchange;
   accepted: boolean;
begin
   BeginTest('Test_ColoradoInStateEngine');
   engine := TQSOPartyEngine.Create(PartyHandle);
   try
      engine.Activate(True);
      CheckEquals(128, mo.DomList.Count, '"Maximum multipliers per mode: 128"');

      engine.Enter('W3AAA', '599 PA', Band20, CW, eCW, accepted, rx);
      CheckTrue(accepted, 'Pennsylvania: ' + string(ExchangeErrorMessage));
      CheckEquals(2, Integer(rx.QSOPoints), 'two points');
      CheckTrue(rx.DomesticMult, 'a new state');
      engine.Enter('W3AAA', '599 PA', Band40, CW, eCW, accepted, rx);
      CheckFalse(rx.DomesticMult, 'not again on another band');
      engine.Enter('W3AAA', '59 PA', Band20, Phone, eUSB, accepted, rx);
      CheckTrue(rx.DomesticMult, 'again on phone');

      engine.Enter('VE1AAA', '599 NS', Band20, CW, eCW, accepted, rx);
      CheckTrue(accepted, 'Nova Scotia');
      CheckTrue(rx.DomesticMult, 'a province');
      CheckFalse(rx.DXMult, 'Canada is not DX');

      engine.Enter('DL1AAA', '599 DX', Band20, CW, eCW, accepted, rx);
      CheckTrue(accepted, 'DX: ' + string(ExchangeErrorMessage));
      CheckTrue(rx.DomesticMult, 'the one DX multiplier');
      CheckFalse(rx.DXMult, 'is no country multiplier');
      CheckEquals('599 DX     ', PartyReceivedCabrilloColumn(PartyHandle, rx),
                  'its received Cabrillo column');
      engine.Enter('JA1AAA', '599 DX', Band20, CW, eCW, accepted, rx);
      CheckTrue(accepted, 'a second DX country');
      CheckFalse(rx.DomesticMult, 'is the same one multiplier');
      CheckEquals(2, Integer(rx.QSOPoints), 'and still two points');
      engine.Enter('JA1AAA', '59 DX', Band20, Phone, eUSB, accepted, rx);
      CheckTrue(rx.DomesticMult, 'DX counts again on phone');

      engine.Enter('W3DC', '599 DC', Band20, CW, eCW, accepted, rx);
      CheckTrue(accepted, 'the District of Columbia');
      CheckTrue(rx.DomesticMult, 'is a multiplier');
      engine.Enter('W3MD', '599 MD', Band20, CW, eCW, accepted, rx);
      CheckTrue(accepted, 'Maryland');
      CheckFalse(rx.DomesticMult, 'is the same multiplier');

      engine.Enter('KL7AA', '599 AK', Band20, CW, eCW, accepted, rx);
      CheckTrue(accepted, 'Alaska');
      CheckTrue(rx.DomesticMult, 'is a state');
      CheckFalse(rx.DXMult, 'only');
      engine.Enter('KH6AA', '599 HI', Band20, CW, eCW, accepted, rx);
      CheckTrue(accepted, 'Hawaii');
      CheckTrue(rx.DomesticMult, 'is a state');
      CheckFalse(rx.DXMult, 'only');

      engine.Enter('K0AAA', '599 CON', Band20, CW, eCW, accepted, rx);
      CheckTrue(accepted, 'a Colorado county');
      CheckTrue(rx.DomesticMult, 'is a multiplier');
      engine.Enter('W1AAA', '599 CT', Band20, CW, eCW, accepted, rx);
      CheckTrue(rx.DomesticMult, 'and Connecticut is another');
   finally
      engine.Free;
   end;
end;

(* A LOG MADE WITH THE NAME EXCHANGE (before 2026-12-20): the record holds a
   name, and a DX QSO a QTHString with no DomesticQTH. It exports in today's
   exchange, with no blank column and no name. *)
procedure TContestColoradoQPTests.Test_ColoradoOldNameLogStillExports;
var
   engine: TQSOPartyEngine;
   rx: ContestExchange;
   text: string;
begin
   BeginTest('Test_ColoradoOldNameLogStillExports');
   engine := TQSOPartyEngine.Create(PartyHandle);
   try
      engine.Activate(True);
      rx := PartyQso('DL1AAA', Band20, CW, eCW);
      rx.ceContest := PartyHandle;
      rx.Frequency := 14025000;
      rx.RSTSent := 599;
      rx.RSTReceived := 599;
      rx.Name := 'BOB';
      rx.QTHString := 'DX';
      rx.DomesticQTH := '';
      CheckEquals('599 DX     ', PartyReceivedCabrilloColumn(PartyHandle, rx),
                  'an old DX QSO');
      text := EmitADIFRecord(rx);
      CheckTrue(Pos('<CALL:6>DL1AAA', text) > 0, 'its ADIF record is written: ' + text);
      CheckTrue(Pos('<NAME:', text) = 0, 'without the name: ' + text);
      rx.QTHString := 'PA';
      rx.DomesticQTH := 'PA';
      CheckEquals('599 PA     ', PartyReceivedCabrilloColumn(PartyHandle, rx),
                  'an old Pennsylvania QSO');
   finally
      engine.Free;
   end;
end;

procedure TContestColoradoQPTests.RunAllTests;
begin
   Test_ColoradoRulesAsStated;
   Test_ColoradoBands;
   Test_ColoradoCreditsCWAndPhoneOnly;
   Test_ColoradoPoints;
   Test_ColoradoInStateTable;
   Test_ColoradoExchangeExport;
   Test_ColoradoADIFImport;
   Test_ColoradoOutOfStateEngine;
   Test_ColoradoInStateEngine;
   Test_ColoradoOldNameLogStillExports;
end;

end.
