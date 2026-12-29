unit uTestSentExchangeDisplay;

(* WHAT WE SEND, AS EACH CONTEST STATES IT -- issues 355 and 577.

  TContestBase.DescribeSentExchange names the parts in order; the main window
  (SentExchangeDisplayText), the log, the UDP broadcast and HamScore read them.
  Every registered contest is walked: one that states nothing fails. *)

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TSentExchangeDisplayTests = class(TTestCase)
   protected
      procedure Test_SweepstakesClassStatesTheOnAirLine;
      procedure Test_RSTAndSerialIsWhatTheContestStates;
      procedure Test_RSTAndZoneIsWhatTheContestStates;
      procedure Test_RSTAndStateIsWhatTheContestStates;
      procedure Test_CWShowsTheReportAsSent;
      procedure Test_ASerialEqualToTheReportStaysASerial;
      procedure Test_PhoneAndRTTYShowTheReportAsLogged;
      procedure Test_EveryContestStatesWhatItSends;
      procedure Test_TheCabrilloLineLeavesOurCallOut;
      procedure Test_TheFilesHoldTheStatedExchange;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils,
   VC,
   uContestBase,
   (* CabrilloExchangeErrorMarker. *)
   uCabrilloExchange,
   uContestRegistry,
   (* PinStation -- the seven roster stations. *)
   uTestExchangeFields,
   (* ContestsToWalk, ContestWho -- the registry walk. *)
   uTestRegisteredContests;

(* A probe for the next contact: serial, RST, CW on 20 m. *)
function Probe(const aSerial, aRST: integer): ContestExchange;
begin
   Result := Default(ContestExchange);
   Result.NumberSent := aSerial;
   Result.RSTSent := aRST;
   Result.Mode := CW;
   Result.Band := Band20;
end;

function Station: TMyStationExchange;
begin
   Result := Default(TMyStationExchange);
   Result.MyPrec := 'U';
   Result.MyCheck := '99';
   Result.MySection := 'CT';
   Result.MyZone := '5';
   Result.MyState := 'SP';
   Result.MyName := 'TOM';
   Result.MyGrid := 'EL88';
end;

(* The probe on another mode. *)
function ProbeOn(const aSerial, aRST: integer; aMode: ModeType): ContestExchange;
begin
   Result := Probe(aSerial, aRST);
   Result.Mode := aMode;
end;

procedure TSentExchangeDisplayTests.Test_SweepstakesClassStatesTheOnAirLine;
begin
   BeginTest('Test_SweepstakesClassStatesTheOnAirLine');
   (* The ADIF STX_STRING is '%-4d %s %s %-3s ' -- no call; the display puts
      MY CALL between precedence and check. *)
   CheckEquals('#123 U K1ABC 99 CT',
               ContestIdentity(ARRLSSCW).SentExchangeDisplayText('K1ABC', Station, Probe(123, 599)),
               'Sweepstakes CW');
end;

procedure TSentExchangeDisplayTests.Test_RSTAndSerialIsWhatTheContestStates;
begin
   BeginTest('Test_RSTAndSerialIsWhatTheContestStates');
   (* CQ WPX: '%-3d %03d ' -- '599 123 ' squeezed; on CW the report is
      shown as sent, 5NN. *)
   CheckEquals('5NN 123',
               ContestIdentity(CQWPXCW).SentExchangeDisplayText('K1ABC', Station, Probe(123, 599)),
               'CQ WPX CW: RST and serial');
end;

procedure TSentExchangeDisplayTests.Test_RSTAndZoneIsWhatTheContestStates;
begin
   BeginTest('Test_RSTAndZoneIsWhatTheContestStates');
   (* CQ WW: '%-3d %-7.2d' over zone 5 -- '599 05     ' squeezed, 5NN on CW. *)
   CheckEquals('5NN 05',
               ContestIdentity(CQWWCW).SentExchangeDisplayText('K1ABC', Station, Probe(123, 599)),
               'CQ WW CW: RST and zone');
end;

procedure TSentExchangeDisplayTests.Test_RSTAndStateIsWhatTheContestStates;
begin
   BeginTest('Test_RSTAndStateIsWhatTheContestStates');
   (* CQMM: ADIFSentRSTState, '%-3d %-7s' -- '599 SP     ' squeezed, 5NN on CW. *)
   CheckEquals('5NN SP',
               ContestIdentity(CQMM).SentExchangeDisplayText('K1ABC', Station, Probe(123, 599)),
               'CQMM: RST and state');
end;

procedure TSentExchangeDisplayTests.Test_CWShowsTheReportAsSent;
begin
   BeginTest('Test_CWShowsTheReportAsSent');
   (* NY4I, 2026-12-22, from a CROATIAN run: the line read '599 8'. A
      non-Croatian entrant sends RST and ITU zone (ADIFSentRSTZoneOrState
      with the state withheld). *)
   CheckEquals('5NN 5',
               ContestIdentity(CROATIAN).SentExchangeDisplayText('K1ABC', Station, Probe(123, 599)),
               'CROATIAN CW: 5NN and the zone');
end;

procedure TSentExchangeDisplayTests.Test_ASerialEqualToTheReportStaysASerial;
begin
   BeginTest('Test_ASerialEqualToTheReportStaysASerial');
   (* CW OPEN: ADIFSentQSONumberName, '%-3d %-7s' -- serial and name, no
      report. At QSO 599 the serial is not a report. *)
   CheckEquals('599 TOM',
               ContestIdentity(CWOPEN).SentExchangeDisplayText('K1ABC', Station, Probe(599, 599)),
               'CW OPEN at QSO 599: the serial stays');
   CheckEquals('5NN 599',
               ContestIdentity(CQWPXCW).SentExchangeDisplayText('K1ABC', Station, Probe(599, 599)),
               'CQ WPX at QSO 599: the report goes out as 5NN, the serial stays');
end;

procedure TSentExchangeDisplayTests.Test_PhoneAndRTTYShowTheReportAsLogged;
begin
   BeginTest('Test_PhoneAndRTTYShowTheReportAsLogged');
   CheckEquals('59 05',
               ContestIdentity(CQWWCW).SentExchangeDisplayText('K1ABC', Station, ProbeOn(123, 59, Phone)),
               'phone: 59');
   CheckEquals('599 05',
               ContestIdentity(CQWWCW).SentExchangeDisplayText('K1ABC', Station, ProbeOn(123, 599, Digital)),
               'RTTY: 599');
end;

procedure TSentExchangeDisplayTests.Test_EveryContestStatesWhatItSends;
var
   contests: TContestIdentityList;
   k: integer;
   sent: TSentExchange;
   missing: string;
begin
   BeginTest('Test_EveryContestStatesWhatItSends');
   contests := ContestsToWalk;
   missing := '';
   for k := 0 to High(contests) do
      begin
      sent := contests[k].SentExchange('K1ABC', Station, Probe(123, 599));
      try
         if sent.Count = 0 then
            begin
            missing := missing + ' [' + ContestWho(contests[k]) + ']';
            end;
      finally
         sent.Free;
      end;
      end;
   CheckEquals('', missing,
               'contests that state no sent exchange (DescribeSentExchange, docs/ADDING_A_CONTEST.md)');
end;

procedure TSentExchangeDisplayTests.Test_TheCabrilloLineLeavesOurCallOut;
var
   sent: TSentExchange;
begin
   BeginTest('Test_TheCabrilloLineLeavesOurCallOut');
   sent := ContestIdentity(ARRLSSCW).SentExchange('K1ABC', Station, Probe(123, 599));
   try
      CheckEquals('123 U K1ABC 99 CT', sent.Text, 'the exchange as sent');
      CheckEquals('123 U 99 CT', sent.TextWithoutCall, 'a line that has a call column of its own');
      CheckEquals('# U \ 99 CT', sent.MessageText('5NN'), 'as a message holds it');
   finally
      sent.Free;
   end;
end;

(* The words of a column, one space apart, with no zeros before a number: a
   file pads a serial and a zone, and the exchange does not. *)
function Values(const aText: string): string;
var
   k: integer;
   starts: boolean;
begin
   Result := '';
   starts := True;
   for k := 1 to Length(aText) do
      begin
      if aText[k] = ' ' then
         begin
         starts := True;
         end
      else if (not starts) or (aText[k] <> '0') or (k = Length(aText)) or
              (not CharInSet(aText[k + 1], ['0'..'9'])) then
         begin
         if starts and (Result <> '') then
            begin
            Result := Result + ' ';
            end;
         Result := Result + aText[k];
         starts := False;
         end;
      end;
end;

(* THE FILES HOLD WHAT THE CONTEST SAYS IT SENDS -- issue 577. Every registered
   contest at every roster station, all values set: the ADIF STX_STRING and the
   Cabrillo sent column against DescribeSentExchange.

   A contest that may differ is in the list below WITH ITS REASON, and one that
   no longer differs must leave it. *)
procedure TSentExchangeDisplayTests.Test_TheFilesHoldTheStatedExchange;
type
   TException = record
      Id: string;
      Why: string;
   end;
const
   (* ADIF: neither statement could be settled. *)
   ADIF_DIFFERS: array[0..2] of TException = (
      (Id: 'ALRS-UA1DZ-CUP'; Why: 'grid or state: the sponsor''s rules were not found'),
      (Id: 'RSGB-ROPOCO-CW'; Why: 'the postcode sent is the one received before'),
      (Id: 'RSGB-ROPOCO-SSB'; Why: 'the postcode sent is the one received before'));
   CABRILLO_DIFFERS: array[0..8] of TException = (
      (Id: 'ALRS-UA1DZ-CUP'; Why: 'as ADIF'),
      (Id: 'RSGB-ROPOCO-CW'; Why: 'the column has the postcode received before'),
      (Id: 'RSGB-ROPOCO-SSB'; Why: 'the column has the postcode received before'),
      (Id: 'ARRL-160'; Why: 'DX fills the column of a station that sends no section'),
      (Id: 'MINNESOTA QSO PARTY'; Why: 'DX fills the column of a station that sends its name'),
      (Id: 'NM-QSO-PARTY'; Why: 'the sponsor logs DX where a prefix is sent'),
      (Id: 'VT-QSO-PARTY'; Why: 'rule 10(C) logs the prefix, rule 6(C) sends the report'),
      (Id: 'RSGB-160'; Why: '-- fills the district column'),
      (Id: 'RTC'; Why: 'the column has a report that is not sent'));
   (* No Cabrillo layout: the column is CabrilloExchangeErrorMarker. *)
   NO_CABRILLO: array[0..12] of string = (
      'ARCI', 'COUNTY HUNTER', 'FISTS', 'GRID LOC', 'JA LONG PREFECT',
      'KIDS DAY', 'POTA', 'QCWA', 'QCWA GOLDEN', 'TEN TEN', 'R4W-CHAMP',
      'WWL', 'XMAS');
var
   contests: TContestIdentityList;
   k: integer;
   s: TPinStation;
   obj: TContestBase;
   sent: TSentExchange;
   my: TMyStationExchange;
   qso: ContestExchange;
   ctx: TCabrilloQSOContext;
   id, stated, column, where: string;
   adif, cabrillo, marker: boolean;

   function Listed(const aList: array of TException): boolean;
   var
      n: integer;
   begin
      Result := False;
      for n := Low(aList) to High(aList) do
         begin
         Result := Result or (aList[n].Id = id);
         end;
   end;

   function HasNoCabrillo: boolean;
   var
      n: integer;
   begin
      Result := False;
      for n := Low(NO_CABRILLO) to High(NO_CABRILLO) do
         begin
         Result := Result or (NO_CABRILLO[n] = id);
         end;
   end;

begin
   BeginTest('Test_TheFilesHoldTheStatedExchange');
   contests := ContestsToWalk;
   qso := Probe(7, 599);
   ctx := Default(TCabrilloQSOContext);
   ctx.RSTSent := '599';
   ctx.PreviousQTH := 'PQ12';
   for k := 0 to High(contests) do
      begin
      id := ContestId(HandleOf(contests[k]));
      adif := False;
      cabrillo := False;
      marker := False;
      for s := Low(TPinStation) to High(TPinStation) do
         begin
         obj := NewContestLike(contests[k], PinStation(s, HandleOf(contests[k])));
         try
            my := Station;
            my.MyState := PinStationState(s);
            my.MyStatedState := my.MyState;
            my.MyFDClass := '1D';
            my.MyFOCNumber := '1234';
            my.MyMemberNo := '1234';
            my.MyBranchNumber := '32';
            my.MyPostalCode := '33701';
            my.MyPark := 'US-1234';
            if s = psJA then
               begin
               my.MyPrefecture := '13';
               my.MyPowerClass := 'M';
               end;
            sent := obj.SentExchange(PinStationCall(s), my, qso);
            try
               stated := Values(sent.TextWithoutCall);
            finally
               sent.Free;
            end;
            where := id + ' at ' + PinStationCall(s);
            column := Values(obj.FormatADIFSentExchange(my, qso));
            if column <> stated then
               begin
               adif := True;
               if not Listed(ADIF_DIFFERS) then
                  begin
                  CheckEquals(stated, column, where + ': ADIF STX_STRING');
                  end;
               end;
            column := Values(obj.FormatCabrilloSentExchange(my, qso, ctx));
            if column = CabrilloExchangeErrorMarker then
               begin
               marker := True;
               end
            else if column <> stated then
               begin
               cabrillo := True;
               if not Listed(CABRILLO_DIFFERS) then
                  begin
                  CheckEquals(stated, column, where + ': the Cabrillo sent column');
                  end;
               end;
         finally
            obj.Free;
         end;
         end;
      CheckTrue(Listed(ADIF_DIFFERS) = adif, id + ': listed as an ADIF exception');
      CheckTrue(Listed(CABRILLO_DIFFERS) = cabrillo, id + ': listed as a Cabrillo exception');
      CheckTrue(HasNoCabrillo = marker, id + ': listed as having no Cabrillo layout');
      end;
end;

procedure TSentExchangeDisplayTests.RunAllTests;
begin
   Test_SweepstakesClassStatesTheOnAirLine;
   Test_RSTAndSerialIsWhatTheContestStates;
   Test_RSTAndZoneIsWhatTheContestStates;
   Test_RSTAndStateIsWhatTheContestStates;
   Test_CWShowsTheReportAsSent;
   Test_ASerialEqualToTheReportStaysASerial;
   Test_PhoneAndRTTYShowTheReportAsLogged;
   Test_EveryContestStatesWhatItSends;
   Test_TheCabrilloLineLeavesOurCallOut;
   Test_TheFilesHoldTheStatedExchange;
end;

end.
