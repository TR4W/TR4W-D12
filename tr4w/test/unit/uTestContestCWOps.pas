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

(* THE CWT'S RECEIVED EXCHANGE, THROUGH THE REAL ENGINE (2026-12-16).

  The sponsor (quoted by NY4I): "Call CQ CWT. Exchange: just send your First
  Name and CWops member number. Non-members will send First Name, and State,
  Province, or DX Country prefix." NY4I's rulings the same day are in
  uContestCWOps' header; each test below names the one it holds.

  Every exchange goes through MainUnit.ParametersOkay (uTestEngineEntry's
  Enter, 20 m CW) with cty.dat loaded, so the worked call's CTY country is
  looked up exactly as live entry looks it up before the parse. The CWT has
  no domestic file and states no domestic countries: the session is set up
  with neither, as FoundContest leaves it. *)
unit uTestContestCWOps;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TContestCWOpsTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_CWTMemberSendsNameAndNumber;
      procedure Test_CWTNonMemberSendsStateOrProvince;
      procedure Test_CWTDXNonMemberSendsItsPrefix;
      procedure Test_CWTDXNameAloneLogsTheCallsPrefix;
      procedure Test_CWTWAndVENameAloneIsRefused;
      procedure Test_CWTBadLocationIsRefused;
      procedure Test_CWTTwoLocationsAreReadNameFirst;
      procedure Test_CWTMemberNumberAndLocationIsRefused;
      procedure Test_CWTAdifWritesNoQTH;
      (* aExch from aCall is TAKEN, with this name and logged location. *)
      procedure CheckTaken(const aCall: string; const aExch: string;
                           const aName: string; const aQTH: string);
      (* aExch from aCall is TAKEN as a member: this name and number. *)
      procedure CheckMember(const aCall: string; const aExch: string;
                            const aName: string; aNumber: integer);
      procedure Test_CWTCabrilloAndCanonicalUnchanged;
      procedure Test_CWTImportReadsTheMemberNumber;
      (* aExch from aCall is REFUSED, with aMessage. *)
      procedure CheckRefused(const aCall: string; const aExch: string;
                             const aMessage: string);
   end;

implementation

uses
   SysUtils,
   VC,
   uContestBase,
   uContestRegistry,
   uADIF,               (* EmitADIFRecord, ImportADIFFromString *)
   (* ActiveContest. *)
   uContestFactory,
   uAppStrings,
   LogStuff,
   PostUnit,
   MainUnit,
   (* SetUpSession, RestoreSession, LoadCountryFile, Enter -- the engine
      entry harness. LAST, so its names win. *)
   uTestEngineEntry;

(* ---------------------------------------------------------------------------
   HELPERS
   --------------------------------------------------------------------------- *)

(* THE SESSION AS FoundContest LEAVES THE CWT: no domestic countries, no
   domestic file. *)
procedure BeginSession;
var
   noCountries: array of string;
begin
   noCountries := nil;
   SetUpSession(CWOPS, noCountries, '');
end;

(* aExch from aCall is TAKEN, with this name and this logged location. *)
procedure TContestCWOpsTests.CheckTaken(const aCall: string; const aExch: string;
                     const aName: string; const aQTH: string);
var
   rx: ContestExchange;
begin
   CheckTrue(Enter(aCall, aExch, rx),
                   aCall + ' ' + aExch + ' is taken: ' + string(ExchangeErrorMessage));
   CheckEquals(aName, string(rx.Name), aCall + ' ' + aExch + ': the name');
   CheckEquals(aQTH, string(rx.QTHString), aCall + ' ' + aExch + ': the logged location');
   CheckEquals($FFFF, Integer(rx.TenTenNum), aCall + ' ' + aExch + ': no member number');
end;

(* aExch from aCall is TAKEN as a MEMBER: the name, the number in its own
   field (TenTenNum, #486) and no location. *)
procedure TContestCWOpsTests.CheckMember(const aCall: string; const aExch: string;
                                         const aName: string; aNumber: integer);
var
   rx: ContestExchange;
begin
   CheckTrue(Enter(aCall, aExch, rx),
                   aCall + ' ' + aExch + ' is taken: ' + string(ExchangeErrorMessage));
   CheckEquals(aName, string(rx.Name), aCall + ' ' + aExch + ': the name');
   CheckEquals(aNumber, Integer(rx.TenTenNum), aCall + ' ' + aExch + ': the member number');
   CheckEquals('', string(rx.QTHString), aCall + ' ' + aExch + ': no location');
   CheckEquals(0, Integer(rx.Age), aCall + ' ' + aExch + ': no age');
end;

(* aExch from aCall is REFUSED, with aMessage. *)
procedure TContestCWOpsTests.CheckRefused(const aCall: string; const aExch: string;
                       const aMessage: string);
var
   rx: ContestExchange;
begin
   CheckFalse(Enter(aCall, aExch, rx), aCall + ' ' + aExch + ' is refused');
   CheckEquals(aMessage, string(ExchangeErrorMessage),
                     aCall + ' ' + aExch + ': the refusal');
end;

(* ---------------------------------------------------------------------------
   THE TESTS
   --------------------------------------------------------------------------- *)

(* A MEMBER: the name and the member number, in either order (ruling 3, kind
   based); the number may be several digits; a name that is also a state
   (Al) is the name beside a number. *)
procedure TContestCWOpsTests.Test_CWTMemberSendsNameAndNumber;
begin
   BeginTest('Test_CWTMemberSendsNameAndNumber');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   BeginSession;
   try
      CheckMember('W1AW', 'TOM 1234', 'TOM', 1234);
      CheckMember('W1AW', '1234 TOM', 'TOM', 1234);
      CheckMember('G3EDG', 'BOB 12', 'BOB', 12);
      CheckMember('W1AW', 'AL 3456', 'AL', 3456);
      (* The field's range, 1..65534 (#486); leading zeros are the value. *)
      CheckMember('W1AW', 'TOM 65534', 'TOM', 65534);
      CheckMember('W1AW', 'TOM 0123', 'TOM', 123);
      CheckMember('W1AW', 'TOM 1', 'TOM', 1);
   finally
      RestoreSession;
   end;
end;

(* A NON-MEMBER IN THE USA OR CANADA: the name and the state or province, in
   either order. *)
procedure TContestCWOpsTests.Test_CWTNonMemberSendsStateOrProvince;
begin
   BeginTest('Test_CWTNonMemberSendsStateOrProvince');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   BeginSession;
   try
      CheckTaken('W1AW', 'TOM FL', 'TOM', 'FL');
      CheckTaken('W1AW', 'FL TOM', 'TOM', 'FL');
      CheckTaken('VE3XYZ', 'JIM ON', 'JIM', 'ON');
      CheckTaken('VE3XYZ', 'ON JIM', 'JIM', 'ON');
   finally
      RestoreSession;
   end;
end;

(* A DX NON-MEMBER: the name and its country prefix, the worked call's own
   CTY country (G3EDG: G). An entered prefix replaces the implied one. *)
procedure TContestCWOpsTests.Test_CWTDXNonMemberSendsItsPrefix;
begin
   BeginTest('Test_CWTDXNonMemberSendsItsPrefix');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   BeginSession;
   try
      CheckTaken('G3EDG', 'BOB G', 'BOB', 'G');
      CheckTaken('G3EDG', 'G BOB', 'BOB', 'G');
      CheckTaken('DL1ABC', 'HANS DL', 'HANS', 'DL');
   finally
      RestoreSession;
   end;
end;

(* A DX STATION THAT SENDS ONLY ITS NAME: the prefix is implied from the call
   and LOGGED as the location (NY4I: "G3EDG: the prefix is G"), so the
   Cabrillo received column carries it -- the CWT counts no domestic
   multiplier, so PostUnit writes QTHString. *)
procedure TContestCWOpsTests.Test_CWTDXNameAloneLogsTheCallsPrefix;
var
   rx: ContestExchange;
begin
   BeginTest('Test_CWTDXNameAloneLogsTheCallsPrefix');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   BeginSession;
   try
      CheckTaken('G3EDG', 'BOB', 'BOB', 'G');
      CheckTaken('DL1ABC', 'HANS', 'HANS', 'DL');
      CheckTrue(Enter('G3EDG', 'BOB', rx), 'G3EDG BOB is taken');
      CheckEquals('G', CabrilloReceivedQTH(ContestHasDomesticMultiplier(ActiveContest(Contest)), rx),
                  'G3EDG BOB: the Cabrillo QTH is the implied prefix');
   finally
      RestoreSession;
   end;
end;

(* A W OR VE STATION THAT SENDS ONLY ITS NAME: refused -- its state or
   province cannot be worked out from the call (NY4I). Hawaii and Alaska are
   US states and are treated the same. *)
procedure TContestCWOpsTests.Test_CWTWAndVENameAloneIsRefused;
begin
   BeginTest('Test_CWTWAndVENameAloneIsRefused');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   BeginSession;
   try
      CheckRefused('W1AW', 'TOM', SExchangeCWTNeedsLocationOrMember);
      CheckRefused('VE3XYZ', 'JIM', SExchangeCWTNeedsLocationOrMember);
      CheckRefused('KH6ABC', 'LEI', SExchangeCWTNeedsLocationOrMember);
   finally
      RestoreSession;
   end;
end;

(* A LOCATION THAT IS NOT ONE is refused, never taken: an unknown word, the
   letters DX, another country's prefix, and a third letter word -- beside one
   location (TOM FL BOB) or beside a name-first pair (TOM FL CT: TOM in FL,
   so CT is neither). *)
procedure TContestCWOpsTests.Test_CWTBadLocationIsRefused;
begin
   BeginTest('Test_CWTBadLocationIsRefused');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   BeginSession;
   try
      CheckRefused('W1AW', 'TOM XQZ', UnicodeFormat(SExchangeImproperCWTWord, ['XQZ']));
      CheckRefused('G3EDG', 'BOB DX', UnicodeFormat(SExchangeImproperCWTWord, ['DX']));
      CheckRefused('G3EDG', 'BOB DL', UnicodeFormat(SExchangeImproperCWTWord, ['DL']));
      CheckRefused('W1AW', 'TOM FL BOB', UnicodeFormat(SExchangeImproperCWTWord, ['BOB']));
      CheckRefused('W1AW', 'TOM FL CT', UnicodeFormat(SExchangeImproperCWTWord, ['CT']));
   finally
      RestoreSession;
   end;
end;

(* TWO WORDS THAT COULD BOTH BE THE LOCATION are read NAME FIRST, the
   sponsor's order (NY4I, 2026-12-16: "If you have an ambiguity such as AL MA,
   then we revert back to the normal order ... AL MA is Al in Mass."). So MA
   AL is the name-first reading too: a name MA in Alabama. A DX call's prefix
   beside a state is the same ambiguity: AL DL from DL1ABC is Al in DL. *)
procedure TContestCWOpsTests.Test_CWTTwoLocationsAreReadNameFirst;
begin
   BeginTest('Test_CWTTwoLocationsAreReadNameFirst');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   BeginSession;
   try
      CheckTaken('W1AW', 'AL MA', 'AL', 'MA');
      CheckTaken('W1AW', 'MA AL', 'MA', 'AL');
      CheckTaken('DL1ABC', 'AL DL', 'AL', 'DL');
   finally
      RestoreSession;
   end;
end;

(* A MEMBER SENDS ITS NUMBER, NOT A LOCATION ("just send your First Name and
   CWops member number"): both together are refused. *)
procedure TContestCWOpsTests.Test_CWTMemberNumberAndLocationIsRefused;
begin
   BeginTest('Test_CWTMemberNumberAndLocationIsRefused');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   BeginSession;
   try
      CheckRefused('W1AW', 'TOM 1234 FL', SExchangeCWTMemberOrLocation);
      CheckRefused('G3EDG', 'BOB G 12', SExchangeCWTMemberOrLocation);
      CheckRefused('W1AW', '1234', SExchangeCWTNeedsLocationOrMember);
      (* A NUMBER THE MEMBER-NUMBER FIELD CANNOT HOLD (#486) is no member
         number and is refused with the words for any such word, never cut:
         0 (CWops numbers from 1), 65535 (the field's "none") and above. *)
      CheckRefused('W1AW', 'TOM 0', UnicodeFormat(SExchangeImproperCWTWord, ['0']));
      CheckRefused('W1AW', 'TOM 65535', UnicodeFormat(SExchangeImproperCWTWord, ['65535']));
      CheckRefused('W1AW', 'TOM 99999', UnicodeFormat(SExchangeImproperCWTWord, ['99999']));
   finally
      RestoreSession;
   end;
end;

(* THE ADIF NEVER CARRIES A QTH FOR THE CWT (NY4I, 2026-12-17, from his own
   export: <QTH:4>2891, <QTH:1>I). A member number is the application field, a
   US state or Canadian province is STATE, a DX prefix is nothing (DXCC says
   the country, and PFX is the WPX prefix). The import reads the slot back
   from SRX_STRING, so a re-import loses nothing. *)
procedure TContestCWOpsTests.Test_CWTAdifWritesNoQTH;
var
   rx: ContestExchange;
   adif: string;
   records: TContestExchangeArray;
begin
   BeginTest('Test_CWTAdifWritesNoQTH');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   BeginSession;
   try
      CheckTrue(Enter('W1AW', 'TOM 1234', rx), 'member taken');
      rx.ceContest := ContestHandleOf(CWOPS);
      adif := EmitADIFRecord(rx);
      CheckEquals(0, Pos('<QTH', adif), 'a member: no QTH');
      CheckEquals(0, Pos('<STATE', adif), 'a member: no STATE');
      CheckTrue(Pos('<APP_TR4W_CWOPS_MEMBER:4>1234', adif) > 0, 'a member: the number');
      CheckTrue(Pos('<NAME:3>TOM', adif) > 0, 'a member: the name');

      CheckTrue(Enter('W1AW', 'TOM FL', rx), 'US non-member taken');
      rx.ceContest := ContestHandleOf(CWOPS);
      adif := EmitADIFRecord(rx);
      CheckEquals(0, Pos('<QTH', adif), 'a US state: no QTH');
      CheckTrue(Pos('<STATE:2>FL', adif) > 0, 'a US state: STATE');
      CheckEquals(0, Pos('APP_TR4W_CWOPS_MEMBER', adif), 'a US state: no member number');

      CheckTrue(Enter('G3EDG', 'BOB G', rx), 'DX non-member taken');
      rx.ceContest := ContestHandleOf(CWOPS);
      adif := EmitADIFRecord(rx);
      CheckEquals(0, Pos('<QTH', adif), 'a DX prefix: no QTH');
      CheckEquals(0, Pos('<STATE', adif), 'a DX prefix: no STATE');
      CheckEquals(0, Pos('<PFX', adif), 'a DX prefix: no PFX');
      CheckEquals(0, Pos('APP_TR4W_CWOPS_MEMBER', adif), 'a DX prefix: no member number');

      (* The re-import: the slot is the last word of SRX_STRING. *)
      CheckEquals(1, ImportADIFFromString(
         '<CALL:4>OK5O <CONTEST_ID:9>CWOPS-CWT <NAME:4>RUDA <SRX_STRING:9>RUDA 2891 <EOR>',
         records), 'one record');
      (* #486: the number in its own field, nothing in QTH, no Age. *)
      CheckEquals(2891, Integer(records[0].TenTenNum), 'import: member number back');
      CheckEquals('', string(records[0].QTHString), 'import: no location for a member');
      CheckEquals(0, Integer(records[0].Age), 'import: the CWT has no age');
      CheckEquals(1, ImportADIFFromString(
         '<CALL:6>IK2CLB <CONTEST_ID:9>CWOPS-CWT <NAME:5>MARCO <SRX_STRING:7>MARCO I <EOR>',
         records), 'one record');
      CheckEquals('I', string(records[0].QTHString), 'import: DX prefix back');
   finally
      RestoreSession;
   end;
end;

(* THE CABRILLO COLUMN DOES NOT MOVE (#486): a member's QSO holds its number
   in TenTenNum and no location, and the line is the one the QTH slot gave --
   '  TOM        1234', CabrilloReceivedNameQTH's '  %-10s %-4s' of the name
   and the number. A non-member's is its location, as ever. The canonical
   received exchange (uExchangeBuilder) is 'TOM 1234' the same way. *)
procedure TContestCWOpsTests.Test_CWTCabrilloAndCanonicalUnchanged;
var
   rx: ContestExchange;
   contestObject: TContestBase;
   my: TMyStationExchange;
   ctx: TCabrilloQSOContext;
begin
   BeginTest('Test_CWTCabrilloAndCanonicalUnchanged');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   BeginSession;
   try
      contestObject := ContestIdentity(ContestHandleOf(CWOPS));
      my := Default(TMyStationExchange);
      ctx := Default(TCabrilloQSOContext);

      CheckTrue(Enter('W1AW', 'TOM 1234', rx), 'member taken');
      (* PostUnit hands the location in as HisQTH: empty for a member. *)
      ctx.HisQTH := CabrilloReceivedQTH(False, rx);
      CheckEquals('  TOM        1234', contestObject.FormatCabrilloReceivedExchange(my, rx, ctx),
                  'a member: the number where the QTH slot printed it');
      CheckEquals('TOM 1234', contestObject.CanonicalReceivedExchange(rx),
                  'a member: the canonical exchange');

      CheckTrue(Enter('W1AW', 'TOM FL', rx), 'non-member taken');
      ctx.HisQTH := CabrilloReceivedQTH(False, rx);
      CheckEquals('  TOM        FL  ', contestObject.FormatCabrilloReceivedExchange(my, rx, ctx),
                  'a non-member: the location');
      CheckEquals('TOM FL', contestObject.CanonicalReceivedExchange(rx),
                  'a non-member: the canonical exchange');
   finally
      RestoreSession;
   end;
end;

(* A DIGITS-ONLY QTH TAG IS THE MEMBER NUMBER (#486): another logger's QTH, or
   a TR4W export made before 2026-12-17, both wrote <QTH>1234 for a member.
   It goes to TenTenNum, and the old arm's Age copy is gone. A number the
   field cannot hold stays in QTH as received. And our own export of the
   imported QSO writes the same APP_TR4W_CWOPS_MEMBER tag. *)
procedure TContestCWOpsTests.Test_CWTImportReadsTheMemberNumber;
var
   records: TContestExchangeArray;
   adif: string;
begin
   BeginTest('Test_CWTImportReadsTheMemberNumber');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   BeginSession;
   try
      CheckEquals(1, ImportADIFFromString(
         '<CALL:4>W1AW <CONTEST_ID:9>CWOPS-CWT <NAME:3>JOE <QTH:2>45 <SRX_STRING:6>JOE 45 <EOR>',
         records), 'one record');
      CheckEquals(45, Integer(records[0].TenTenNum), 'the QTH tag''s digits are the number');
      CheckEquals('', string(records[0].QTHString), 'no location');
      CheckEquals(0, Integer(records[0].Age), 'no age');

      CheckEquals(1, ImportADIFFromString(
         '<CALL:4>W1AW <CONTEST_ID:9>CWOPS-CWT <NAME:3>JOE <QTH:5>70000 <EOR>',
         records), 'one record');
      CheckEquals('70000', string(records[0].QTHString), 'too large: kept as received');
      CheckFalse(ReceivedFieldsHeld(records[0]).TenTenNum, 'and no member number');

      (* NUMBER FIRST, as typed entry takes it: the number, not the name, is
         the slot. Before #486 this came back as a QTH of TOM. *)
      CheckEquals(1, ImportADIFFromString(
         '<CALL:4>W1AW <CONTEST_ID:9>CWOPS-CWT <NAME:3>TOM <SRX_STRING:8>1234 TOM <EOR>',
         records), 'one record');
      CheckEquals(1234, Integer(records[0].TenTenNum), 'number first: the number');
      CheckEquals('', string(records[0].QTHString), 'number first: no location');

      CheckEquals(1, ImportADIFFromString(
         '<CALL:4>OK5O <CONTEST_ID:9>CWOPS-CWT <NAME:4>RUDA <SRX_STRING:9>RUDA 2891 <EOR>',
         records), 'one record');
      records[0].ceContest := ContestHandleOf(CWOPS);
      adif := EmitADIFRecord(records[0]);
      CheckTrue(Pos('<APP_TR4W_CWOPS_MEMBER:4>2891', adif) > 0, 'the round trip: ' + adif);
      CheckEquals(0, Pos('<QTH', adif), 'the round trip: no QTH');
      CheckEquals(0, Pos('<AGE', adif), 'the round trip: no AGE');
   finally
      RestoreSession;
   end;
end;

procedure TContestCWOpsTests.RunAllTests;
begin
   Test_CWTAdifWritesNoQTH;
   Test_CWTMemberSendsNameAndNumber;
   Test_CWTNonMemberSendsStateOrProvince;
   Test_CWTDXNonMemberSendsItsPrefix;
   Test_CWTDXNameAloneLogsTheCallsPrefix;
   Test_CWTWAndVENameAloneIsRefused;
   Test_CWTBadLocationIsRefused;
   Test_CWTTwoLocationsAreReadNameFirst;
   Test_CWTMemberNumberAndLocationIsRefused;
   Test_CWTCabrilloAndCanonicalUnchanged;
   Test_CWTImportReadsTheMemberNumber;
end;

end.
