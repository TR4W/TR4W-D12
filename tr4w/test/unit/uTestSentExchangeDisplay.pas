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
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   VC,
   uContestBase,
   uContestRegistry,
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
end;

end.
