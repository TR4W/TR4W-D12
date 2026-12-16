(*
 Copyright Thomas M. Schaefer, NY4I (c) 2026.

 This file is part of TR4W  (SRC)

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

(* THE ARRL 10 METER CONTEST'S MEXICAN STATES -- issue 167, NY4I
  2026-11-19: "for a contest with the Mexican state in the exchange, we need
  to expand our definition of state. Check DXLog's ARRL_10.txt."

  THE SPONSOR (ARRL 10 Meter rules v2.0, 2026, 4.2 and 5.2.2): W/VE AND
  MEXICAN stations send their state or province, and the Mexican states are
  multipliers. The ARRL's 10-meter page links dxxe.org's list of the 32
  states, which DXLog's ARRL_10.txt copies: AGS BAC BCS CAM CHI CHH CMX COA
  COL DGO EMX GTO GRO HGO JAL MIC MOR NAY NLE OAX PUE QRO QUI SLP SIN SON TAB
  TAM TLX VER YUC ZAC.

  WHAT WAS ALREADY THERE: arrl10.dom includes MEXICO.DOM, and the contest's
  domestic list has XE, so 31 of the 32 were taken. WHAT WAS NOT: Mexico
  City. The Distrito Federal (DF) became Ciudad de Mexico (CMX) in January
  2016, and mexico.dom still read `DFE = DFE,DF` -- a typed CMX was refused,
  and a DF contact went into the Cabrillo file as DFE, which is on no list.
  Its line is `CMX = CMX,DFE,DF` now: the multiplier is the sponsor's CMX,
  and the two old spellings are the same multiplier.

  Through the real engine (MainUnit.ParametersOkay, arrl10.dom and its
  INCLUDEs loaded), an XE station worked by a US entrant. *)
unit uTestARRL10MexicanStates;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TARRL10MexicanStatesTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_EveryMexicanStateOfTheSponsorsListIsTaken;
      procedure Test_MexicoCityIsCMXHoweverItIsTyped;
      procedure Test_AMaritimeMobileSendsItsITURegion;
      procedure Test_AnITURegionIsOneTwoOrThree;
      procedure Test_AirMobileAndVE0KeepTheirSerial;
      procedure Test_AnOrdinaryDXNumberIsStillASerial;
      procedure Test_AStateIsUnchangedByTheRegionRule;
      procedure Test_TheRegionIsAMultiplierPerRegion;
      procedure Test_TheRegionIsExportedNotASerial;
      procedure Test_AnImportedRegionRoundTrips;
      procedure Test_AnImportedRegionFourIsRefused;
      procedure Test_AnImportedDXNumberIsStillASerial;
      procedure Test_AnImportWithNoRegionInventsNone;
   end;

implementation

uses
   SysUtils,
   (* ContestExchange, ContestType *)
   VC,
   (* ExchangeErrorMessage *)
   LogStuff,
   (* TContestBase -- the class's own answers, asked of its identity. *)
   uContestBase,
   (* ContestIdentity *)
   uContestRegistry,
   (* SExchangeImproperITURegion *)
   uAppStrings,
   (* MultiplierKindsCredited -- the credit chain the sheet asks. *)
   LogDupe,
   (* ParseADIFRecord, ClearContestExchange -- the operator's import. *)
   MainUnit,
   (* Enter, SetUpSession, RestoreSession, LoadCountryFile -- last, so its
      names win. *)
   uTestEngineEntry;

const
   (* The sponsor's list (dxxe.org, linked from the ARRL's 10-meter page),
      as DXLog's ARRL_10.txt spells it. *)
   MEXICAN_STATES: array[0..31] of string = (
      'AGS', 'BAC', 'BCS', 'CAM', 'CHI', 'CHH', 'CMX', 'COA',
      'COL', 'DGO', 'EMX', 'GTO', 'GRO', 'HGO', 'JAL', 'MIC',
      'MOR', 'NAY', 'NLE', 'OAX', 'PUE', 'QRO', 'QUI', 'SLP',
      'SIN', 'SON', 'TAB', 'TAM', 'TLX', 'VER', 'YUC', 'ZAC');

procedure SetUpARRL10;
begin
   SetUpSession(ARRL10, ['K', 'VE', 'KH6', 'KL', 'XE'], 'arrl10.dom');
end;

procedure TARRL10MexicanStatesTests.Test_EveryMexicanStateOfTheSponsorsListIsTaken;
var
   rx: ContestExchange;
   state: string;
   who: string;
begin
   BeginTest('Test_EveryMexicanStateOfTheSponsorsListIsTaken');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   SetUpARRL10;
   try
      for state in MEXICAN_STATES do
         begin
         who := 'XE1ABC 599 ' + state;
         CheckTrue(Enter('XE1ABC', '599 ' + state, rx),
                   who + ' is taken: ' + string(ExchangeErrorMessage));
         CheckEquals(state, string(rx.DomesticQTH), who + ': the state');
         CheckEquals(state, string(rx.DomMultQTH), who + ': the multiplier');
         end;
   finally
      RestoreSession;
   end;
end;

procedure TARRL10MexicanStatesTests.Test_MexicoCityIsCMXHoweverItIsTyped;
var
   rx: ContestExchange;

   procedure MexicoCity(const aTyped: string);
   var
      who: string;
   begin
      who := 'XE1ABC 599 ' + aTyped;
      CheckTrue(Enter('XE1ABC', '599 ' + aTyped, rx),
                who + ' is taken: ' + string(ExchangeErrorMessage));
      CheckEquals(aTyped, string(rx.QTHString), who + ': QTHString is what was typed');
      CheckEquals('CMX', string(rx.DomesticQTH), who + ': Mexico City is CMX');
      CheckEquals('CMX', string(rx.DomMultQTH), who + ': one multiplier, CMX');
   end;

begin
   BeginTest('Test_MexicoCityIsCMXHoweverItIsTyped');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   SetUpARRL10;
   try
      MexicoCity('CMX');
      MexicoCity('DF');
      MexicoCity('DFE');
   finally
      RestoreSession;
   end;
end;

(* THE ITU REGION OF A MARITIME MOBILE (2026-12-15). The sponsor: "MARITIME
  MOBILE stations send their ITU REGION (1, 2 or 3)", and 5.2.4 counts ITU
  REGIONS as multipliers. NY4I typed W1AW/MM 3 and the log stored
  serial_received = 3. Through the real engine (ParametersOkay). *)
procedure TARRL10MexicanStatesTests.Test_AMaritimeMobileSendsItsITURegion;
var
   rx: ContestExchange;
begin
   BeginTest('Test_AMaritimeMobileSendsItsITURegion');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   SetUpARRL10;
   try
      CheckTrue(Enter('W1AW/MM', '599 3', rx),
                'W1AW/MM 599 3 is taken: ' + string(ExchangeErrorMessage));
      CheckEquals(3, rx.RcvdITURegion, 'the region is stored');
      CheckEquals(0, rx.NumberReceived, 'and is not a serial');
      (* NOT REUSED (2026-12-16, NY4I on Edit QSO's Prefix box: "That is
         reusing a field"): the Prefix field holds nothing for an ARRL 10
         QSO; the sheet's key comes from the region field. *)
      CheckEquals('', string(rx.Prefix), 'the Prefix field is not the region');
      CheckEquals('R3', string(ContestPrefixSheetKey(ContestIdentity(ARRL10), rx)),
                  'the sheet''s key is the region''s');
      CheckEquals('', string(rx.DXQTH), 'no DXCC country for a /MM call');
      CheckEquals('', string(rx.DomesticQTH), 'no state for a /MM call');
      (* AND THE QSO IS STILL A MULTIPLIER QSO, with Prefix empty: the
         credit chain SetMultFlags, AddQSOToSheets and the worked counts ask.
         On 10 m (Enter logs on 20 m, a band this contest does not credit). *)
      rx.Band := Band10;
      rx.Mode := CW;
      CheckTrue(rmPrefix in MultiplierKindsCredited(ContestIdentity(ARRL10), rx),
                'the region is credited on the prefix sheet');
   finally
      RestoreSession;
   end;
end;

procedure TARRL10MexicanStatesTests.Test_AnITURegionIsOneTwoOrThree;
var
   rx: ContestExchange;
begin
   BeginTest('Test_AnITURegionIsOneTwoOrThree');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   SetUpARRL10;
   try
      CheckFalse(Enter('W1AW/MM', '599 4', rx), 'region 4 is refused');
      CheckEquals(SExchangeImproperITURegion, string(ExchangeErrorMessage),
                  'region 4: the region message');
      CheckFalse(Enter('W1AW/MM', '599 0', rx), 'region 0 is refused');
      CheckEquals(SExchangeImproperITURegion, string(ExchangeErrorMessage),
                  'region 0: the region message');
      CheckTrue(Enter('W1AW/MM', '599 1', rx),
                'region 1 is taken: ' + string(ExchangeErrorMessage));
      CheckEquals(1, rx.RcvdITURegion, 'region 1');
   finally
      RestoreSession;
   end;
end;

(* /AM AND VE0 ARE UNCHANGED: the region rule names maritime mobiles only. *)
procedure TARRL10MexicanStatesTests.Test_AirMobileAndVE0KeepTheirSerial;
var
   rx: ContestExchange;
begin
   BeginTest('Test_AirMobileAndVE0KeepTheirSerial');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   SetUpARRL10;
   try
      CheckTrue(Enter('W1AW/AM', '599 3', rx),
                'W1AW/AM 599 3 is taken: ' + string(ExchangeErrorMessage));
      CheckEquals(3, rx.NumberReceived, '/AM: a serial, as before');
      CheckEquals(0, rx.RcvdITURegion, '/AM: no region');
      CheckTrue(Enter('VE0ABC', '599 7', rx),
                'VE0ABC 599 7 is taken: ' + string(ExchangeErrorMessage));
      CheckEquals(7, rx.NumberReceived, 'VE0: a serial, as before');
      CheckEquals(0, rx.RcvdITURegion, 'VE0: no region');
   finally
      RestoreSession;
   end;
end;

procedure TARRL10MexicanStatesTests.Test_AnOrdinaryDXNumberIsStillASerial;
var
   rx: ContestExchange;
begin
   BeginTest('Test_AnOrdinaryDXNumberIsStillASerial');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   SetUpARRL10;
   try
      CheckTrue(Enter('DL1ABC', '599 3', rx),
                'DL1ABC 599 3 is taken: ' + string(ExchangeErrorMessage));
      CheckEquals(3, rx.NumberReceived, 'a DX serial');
      CheckEquals(0, rx.RcvdITURegion, 'no region');
      CheckEquals('', string(rx.Prefix), 'no region multiplier key');
   finally
      RestoreSession;
   end;
end;

procedure TARRL10MexicanStatesTests.Test_AStateIsUnchangedByTheRegionRule;
var
   rx: ContestExchange;
begin
   BeginTest('Test_AStateIsUnchangedByTheRegionRule');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   SetUpARRL10;
   try
      CheckTrue(Enter('K1ABC', '599 CT', rx),
                'K1ABC 599 CT is taken: ' + string(ExchangeErrorMessage));
      CheckEquals('CT', UpperCase(string(rx.DomesticQTH)), 'the state (the list spells it Ct)');
      CheckEquals(0, rx.RcvdITURegion, 'no region');
      CheckEquals('', string(rx.Prefix), 'no region multiplier key');
      CheckFalse(Enter('K1ABC', '599 3', rx), 'a K call still may not send a number');
   finally
      RestoreSession;
   end;
end;

(* THE MULTIPLIER, AS THE CLASS STATES IT: one key per region, the sheet split
   by mode (cfMultByMode, rule 5.2.1), and a /MM QSO earns no other kind. The
   per-mode count itself is the sheet's, which this does not drive: two
   region-3 QSOs on CW share the key R3 (one multiplier), SSB is a separate
   sheet slot, region 1 is another key. *)
procedure TARRL10MexicanStatesTests.Test_TheRegionIsAMultiplierPerRegion;
var
   c: TContestBase;
   q1, q2, q3: ContestExchange;
   k1, k2, k3: PrefixMultiplierString;
begin
   BeginTest('Test_TheRegionIsAMultiplierPerRegion');
   c := ContestIdentity(ARRL10);
   CheckTrue(c.HasPrefixMultiplier, 'the region rides the prefix sheet');
   CheckTrue(cfMultByMode in c.Flags, 'multipliers count once per mode (5.2.1)');

   q1 := Default(ContestExchange);
   q1.Callsign := 'W1AW/MM';
   q1.RcvdITURegion := 3;
   q2 := Default(ContestExchange);
   q2.Callsign := 'K2XX/MM';
   q2.RcvdITURegion := 3;
   q3 := Default(ContestExchange);
   q3.Callsign := 'K3YY/MM';
   q3.RcvdITURegion := 1;
   (* The Prefix FIELD is written empty for every QSO (2026-12-16) ... *)
   CheckTrue(c.PrefixMultiplierKey(q1, k1), 'the Prefix field is answered');
   CheckEquals('', string(k1), 'and is empty for a /MM QSO');
   (* ... and the sheet's key is the region's. *)
   k1 := c.PrefixSheetKey(q1);
   k2 := c.PrefixSheetKey(q2);
   k3 := c.PrefixSheetKey(q3);
   CheckEquals('R3', string(k1), 'region 3');
   CheckEquals(string(k1), string(k2), 'the same region is the same multiplier');
   CheckEquals('R1', string(k3), 'region 1 is another');

   CheckTrue(c.CountsAsMultiplier(q1, rmPrefix), '/MM: the region counts');
   CheckFalse(c.CountsAsMultiplier(q1, rmDX), '/MM: no DXCC multiplier');
   CheckFalse(c.CountsAsMultiplier(q1, rmDomestic), '/MM: no state multiplier');

   q1.Callsign := 'DL1ABC';
   CheckTrue(c.PrefixMultiplierKey(q1, k1), 'a DX call: the key is answered');
   CheckEquals('', string(k1), 'a DX call: the Prefix field is empty');
   CheckEquals('', string(c.PrefixSheetKey(q1)), 'a DX call has no region key');
   CheckTrue(c.CountsAsMultiplier(q1, rmDX), 'a DX call counts its country');
end;

procedure TARRL10MexicanStatesTests.Test_TheRegionIsExportedNotASerial;
var
   c: TContestBase;
   q: ContestExchange;
begin
   BeginTest('Test_TheRegionIsExportedNotASerial');
   c := ContestIdentity(ARRL10);
   q := Default(ContestExchange);
   q.Callsign := 'W1AW/MM';
   q.RSTReceived := 599;
   q.RcvdITURegion := 2;
   CheckEquals('599 2', c.FormatADIFReceivedExchange(q, True), 'SRX_STRING: report and region');
   CheckEquals('2', c.FormatADIFReceivedExchange(q, False), 'SRX_STRING: the region');
end;

(* AN ADIF RECORD OF THIS CONTEST: the call, 10 m CW, and aExchangeTags --
   for the round trip, the class's own EmitADIFExchangeFields, the block the
   Cabrillo/ADIF export tail (PostUnit) writes. *)
function ARRL10Record(const aCall: string; const aExchangeTags: string): string;
begin
   Result := '<CALL:' + IntToStr(Length(aCall)) + '>' + aCall +
             '<BAND:3>10m<MODE:2>CW<QSO_DATE:8>20261212<TIME_ON:4>1200' +
             '<RST_SENT:3>599<RST_RCVD:3>599' +
             aExchangeTags +
             '<CONTEST_ID:7>ARRL-10<EOR>';
end;

function ADIFTag(const aName: string; const aValue: string): string;
begin
   Result := '<' + aName + ':' + IntToStr(Length(aValue)) + '>' + aValue;
end;

(* THE ROUND TRIP (2026-12-16): a /MM QSO exported by the class and read back
   through the operator's import (MainUnit.ParseADIFRecord, CONTEST_ID
   ARRL-10) has its region again, serial 0, no state, Prefix empty. *)
procedure TARRL10MexicanStatesTests.Test_AnImportedRegionRoundTrips;
var
   c: TContestBase;
   q: ContestExchange;
   rx: ContestExchange;
   exported: string;
begin
   BeginTest('Test_AnImportedRegionRoundTrips');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   SetUpARRL10;
   try
      c := ContestIdentity(ARRL10);
      q := Default(ContestExchange);
      q.Callsign := 'W1AW/MM';
      q.RSTReceived := 599;
      q.RcvdITURegion := 2;
      exported := c.EmitADIFExchangeFields(Default(TMyStationExchange), q, True);
      CheckEquals('<SRX_STRING:5>599 2 ', exported, 'the export writes the region');

      ClearContestExchange(rx);
      CheckTrue(ParseADIFRecord(ARRL10Record('W1AW/MM', exported), rx), 'the record parses');
      CheckEquals(2, rx.RcvdITURegion, 'the region is back');
      CheckEquals(0, rx.NumberReceived, 'and is not a serial');
      CheckEquals('', string(rx.DomesticQTH), 'no state');
      CheckEquals('', string(rx.Prefix), 'the Prefix field is not the region');
      CheckEquals('', ContestLoggedQSORefusal(ContestIdentity(rx.ceContest), rx),
                  'the record is not refused');

      (* ANOTHER LOGGER'S FILE: an SRX tag alone carries the value too. *)
      ClearContestExchange(rx);
      CheckTrue(ParseADIFRecord(ARRL10Record('W1AW/MM', ADIFTag('SRX', '3')), rx), 'an SRX record parses');
      CheckEquals(3, rx.RcvdITURegion, 'SRX 3 is region 3');
      CheckEquals(0, rx.NumberReceived, 'and is not a serial');
   finally
      RestoreSession;
   end;
end;

(* REGION 4 IS A BAD VALUE: the import refuses the record with the region
   message -- what ImportFromADIF asks of every record (all or nothing,
   Q112). The same for an SRX tag of 4. *)
procedure TARRL10MexicanStatesTests.Test_AnImportedRegionFourIsRefused;
var
   rx: ContestExchange;
begin
   BeginTest('Test_AnImportedRegionFourIsRefused');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   SetUpARRL10;
   try
      ClearContestExchange(rx);
      CheckTrue(ParseADIFRecord(ARRL10Record('W1AW/MM', ADIFTag('SRX_STRING', '599 4')), rx),
                'the record parses');
      CheckEquals(0, rx.RcvdITURegion, 'no region');
      CheckEquals(SExchangeImproperITURegion,
                  ContestLoggedQSORefusal(ContestIdentity(rx.ceContest), rx),
                  'region 4 is refused');

      ClearContestExchange(rx);
      CheckTrue(ParseADIFRecord(ARRL10Record('W1AW/MM', ADIFTag('SRX', '4')), rx), 'an SRX record parses');
      CheckEquals(0, rx.RcvdITURegion, 'SRX 4: no region');
      CheckEquals(SExchangeImproperITURegion,
                  ContestLoggedQSORefusal(ContestIdentity(rx.ceContest), rx),
                  'SRX 4 is refused');
   finally
      RestoreSession;
   end;
end;

(* AN ORDINARY DX CALL'S '599 3' STAYS ITS SERIAL -- with the tags the export
   writes for a DX serial (SRX and SRX_STRING). *)
procedure TARRL10MexicanStatesTests.Test_AnImportedDXNumberIsStillASerial;
var
   c: TContestBase;
   q: ContestExchange;
   rx: ContestExchange;
   exported: string;
begin
   BeginTest('Test_AnImportedDXNumberIsStillASerial');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   SetUpARRL10;
   try
      c := ContestIdentity(ARRL10);
      q := Default(ContestExchange);
      q.Callsign := 'DL1ABC';
      q.RSTReceived := 599;
      q.NumberReceived := 3;
      exported := c.EmitADIFReceivedFields(q) +
                  c.EmitADIFExchangeFields(Default(TMyStationExchange), q, True);
      ClearContestExchange(rx);
      CheckTrue(ParseADIFRecord(ARRL10Record('DL1ABC', exported), rx), 'the record parses: ' + exported);
      CheckEquals(3, rx.NumberReceived, 'a DX serial');
      CheckEquals(0, rx.RcvdITURegion, 'no region');
      CheckEquals('', ContestLoggedQSORefusal(ContestIdentity(rx.ceContest), rx),
                  'not refused');
   finally
      RestoreSession;
   end;
end;

(* A /MM RECORD WITH NO VALUE INVENTS NO REGION and is not refused. *)
procedure TARRL10MexicanStatesTests.Test_AnImportWithNoRegionInventsNone;
var
   rx: ContestExchange;
begin
   BeginTest('Test_AnImportWithNoRegionInventsNone');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   SetUpARRL10;
   try
      ClearContestExchange(rx);
      CheckTrue(ParseADIFRecord(ARRL10Record('W1AW/MM', ''), rx), 'the record parses');
      CheckEquals(0, rx.RcvdITURegion, 'no region');
      CheckEquals('', ContestLoggedQSORefusal(ContestIdentity(rx.ceContest), rx),
                  'not refused');
   finally
      RestoreSession;
   end;
end;

procedure TARRL10MexicanStatesTests.RunAllTests;
begin
   Test_EveryMexicanStateOfTheSponsorsListIsTaken;
   Test_MexicoCityIsCMXHoweverItIsTyped;
   Test_AMaritimeMobileSendsItsITURegion;
   Test_AnITURegionIsOneTwoOrThree;
   Test_AirMobileAndVE0KeepTheirSerial;
   Test_AnOrdinaryDXNumberIsStillASerial;
   Test_AStateIsUnchangedByTheRegionRule;
   Test_TheRegionIsAMultiplierPerRegion;
   Test_TheRegionIsExportedNotASerial;
   Test_AnImportedRegionRoundTrips;
   Test_AnImportedRegionFourIsRefused;
   Test_AnImportedDXNumberIsStillASerial;
   Test_AnImportWithNoRegionInventsNone;
end;

end.
