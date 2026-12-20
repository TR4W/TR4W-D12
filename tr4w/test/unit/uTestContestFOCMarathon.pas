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

(* THE FOC MARATHON'S MEMBERSHIP NUMBER IS ITS OWN FIELD (issue #486, NY4I
  2026-12-20).

  The number rode in Power (the exchange is ARRL DX's RST and Power). Since
  #486 the parse and the import put a number the received member-number field
  holds (TenTenNum, rcvd_member_no, 1..65534) there and empty Power; anything
  else stays in Power as before (no sponsor rules on file to refuse it by).
  Every output is unchanged: the Cabrillo column, the APP_TR4W_FOC_NUM tag
  and its place in the record, and the remembered exchange.

  Each exchange goes through MainUnit.ParametersOkay (uTestEngineEntry's
  Enter, 20 m CW). *)
unit uTestContestFOCMarathon;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TContestFOCMarathonTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_FOCNumberIsTheMemberNumber;
      procedure Test_FOCOutputsAreUnchanged;
   end;

implementation

uses
   SysUtils,
   VC,
   uContestBase,
   uContestRegistry,
   uADIF,               (* EmitADIFRecord *)
   LogStuff,
   PostUnit,
   MainUnit,
   (* SetUpSession, RestoreSession, LoadCountryFile, Enter -- the engine
      entry harness. LAST, so its names win. *)
   uTestEngineEntry;

procedure BeginSession;
var
   noCountries: array of string;
begin
   noCountries := nil;
   SetUpSession(FOCMARATHON, noCountries, '');
end;

(* THE PARSE: a number the field holds is the member number and Power is
   empty; anything else is Power, as before, and no member number. *)
procedure TContestFOCMarathonTests.Test_FOCNumberIsTheMemberNumber;
var
   rx: ContestExchange;
begin
   BeginTest('Test_FOCNumberIsTheMemberNumber');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   BeginSession;
   try
      CheckTrue(Enter('G3ABC', '599 1234', rx), '599 1234 is taken: ' + string(ExchangeErrorMessage));
      CheckEquals(1234, Integer(rx.TenTenNum), '599 1234: the member number');
      CheckEquals('', string(rx.Power), '599 1234: Power is empty');

      CheckTrue(Enter('G3ABC', '599 65534', rx), '599 65534 is taken');
      CheckEquals(65534, Integer(rx.TenTenNum), 'the largest number the field holds');

      CheckTrue(Enter('G3ABC', '599 KW', rx), '599 KW is taken, as before');
      CheckEquals('KW', string(rx.Power), 'a word stays in Power');
      CheckFalse(ReceivedFieldsHeld(rx).TenTenNum, 'and is no member number');

      CheckTrue(Enter('G3ABC', '599 70000', rx), '599 70000 is taken, as before');
      CheckEquals('70000', string(rx.Power), 'too large for the field: stays in Power');
      CheckFalse(ReceivedFieldsHeld(rx).TenTenNum, 'and is no member number');

      CheckTrue(Enter('G3ABC', '599 0', rx), '599 0 is taken, as before');
      CheckEquals('0', string(rx.Power), '0 is no member number: stays in Power');
   finally
      RestoreSession;
   end;
end;

(* THE OUTPUTS, BYTE FOR BYTE WHAT POWER GAVE: the Cabrillo received column
   is CabrilloReceivedRSTPower's '%-3s %-7s'; the ADIF tag is
   APP_TR4W_FOC_NUM, ahead of STX as before. (The remembered exchange,
   LOGDUPE.GetInitialExchangeStringFromContestExchange, is not pinned here:
   it first reads ContestSession.Exchange, which this harness does not set,
   so the answer would depend on the suite's order.) *)
procedure TContestFOCMarathonTests.Test_FOCOutputsAreUnchanged;
var
   rx: ContestExchange;
   contestObject: TContestBase;
   my: TMyStationExchange;
   ctx: TCabrilloQSOContext;
   adif: string;
begin
   BeginTest('Test_FOCOutputsAreUnchanged');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   BeginSession;
   try
      contestObject := ContestIdentity(ContestHandleOf(FOCMARATHON));
      my := Default(TMyStationExchange);
      ctx := Default(TCabrilloQSOContext);
      ctx.RSTReceived := '599';

      CheckTrue(Enter('G3ABC', '599 1234', rx), 'member taken');
      CheckEquals('599 1234   ', contestObject.FormatCabrilloReceivedExchange(my, rx, ctx),
                  'Cabrillo: the number where Power printed it');

      rx.ceContest := ContestHandleOf(FOCMARATHON);
      adif := EmitADIFRecord(rx);
      CheckTrue(Pos('<APP_TR4W_FOC_NUM:4>1234', adif) > 0, 'ADIF: the tag: ' + adif);
      CheckEquals(0, Pos('<TEN_TEN', adif), 'ADIF: no TEN_TEN tag');
      if Pos('<STX:', adif) > 0 then
         begin
         CheckTrue(Pos('<APP_TR4W_FOC_NUM:', adif) < Pos('<STX:', adif),
                   'ADIF: the tag ahead of STX, as before');
         end;

      CheckTrue(Enter('G3ABC', '599 KW', rx), 'a word taken');
      CheckEquals('599 KW     ', contestObject.FormatCabrilloReceivedExchange(my, rx, ctx),
                  'Cabrillo: a word in Power prints as before');
   finally
      RestoreSession;
   end;
end;

procedure TContestFOCMarathonTests.RunAllTests;
begin
   Test_FOCNumberIsTheMemberNumber;
   Test_FOCOutputsAreUnchanged;
end;

end.
