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

(* THE BARTG CONTESTS -- the BARTG HF RTTY Contest (uContestBARTGRTTY) and the
  Sprint series (uContestBARTGSprintBase): the January Sprint, and since
  2026-12-28 (issue 466) the Sprint75 and the Sprint PSK63. The leaf they
  share is uBARTGRules. The rules are the four texts in
  docs/ContestRules/BARTG; each test quotes the rule it holds.

  THE EXPECTED EXPORT COLUMNS ARE NOT FROM A SPONSOR SAMPLE: the rules give
  the exchange's order ("G3XXX 599 156 1749", "G3XXX 156") and no Cabrillo
  QSO line, and no template was found. They pin what the classes write in
  that order; a sponsor sample, when found, is the authority over them. *)
unit uTestContestBARTG;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TContestBARTGTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_Identity;
      procedure Test_Schedules;
      procedure Test_BandsAndMode;
      procedure Test_CallAreaKey;
      procedure Test_MultiplierScope;
      procedure Test_ReceivedTime;
      procedure Test_HFParseNeedsTheTime;
      procedure Test_SprintParse;
      procedure Test_HFExportColumns;
      procedure Test_SprintExportColumns;
      procedure Test_ScoreIsPointsTimesMultipliersTimesContinents;
      procedure Test_DigitalMessages;
      procedure Test_TimeTokenDoublesAsTheSavedTime;
      procedure Test_Sprint75AndPSK63Identity;
      procedure Test_Sprint75AndPSK63Schedules;
      procedure Test_TheSeriesSharesItsRules;
      procedure Test_PSK63Mode;
   end;

implementation

uses
   SysUtils,
   DateUtils,
   VC,
   uContestBase,
   uContestRegistry,
   uContestSchedule,
   uContestBARTGRTTY,
   uContestBARTGSprint,
   uContestBARTGSprint75,
   uContestBARTGPSK63,
   uBARTGRules,
   uDigitalContestMessages,
   uTestContestObjects,
   uTestRegisteredContests,
   uTestExchangeParserStub;

(* ---------------------------------------------------------------------------
   HELPERS
   --------------------------------------------------------------------------- *)

function HandleOfId(const aId: string): TContestHandle;
begin
   if not FindContestById(aId, Result) then
      begin
      raise Exception.Create(aId + ' is not registered');
      end;
end;

function HFHandle: TContestHandle;
begin
   Result := HandleOfId(BARTG_RTTY_CONTEST_ID);
end;

function SprintHandle: TContestHandle;
begin
   Result := HandleOfId(BARTG_SPRINT_CONTEST_ID);
end;

function Sprint75Handle: TContestHandle;
begin
   Result := HandleOfId(BARTG_SPRINT75_CONTEST_ID);
end;

function PSK63Handle: TContestHandle;
begin
   Result := HandleOfId(BARTG_PSK63_CONTEST_ID);
end;

function BARTGQso(const aCall, aCountryID: string; aContinent: ContinentType): ContestExchange;
begin
   Result := Default(ContestExchange);
   Result.Callsign := CallString(aCall);
   Result.QTH.CountryID := DXMultiplierString(aCountryID);
   Result.QTH.Continent := aContinent;
   Result.Band := Band20;
   Result.Mode := Digital;
   Result.ExtMode := eRTTY;
end;

function PointsFor(aHandle: TContestHandle; aBand: BandType; aMode: ModeType;
                   aExtMode: ExtendedModeType): integer;
var
   contestObject: TContestBase;
   qso: ContestExchange;
begin
   contestObject := Make(aHandle, NoStation);
   try
      qso := BARTGQso('G3XXX', 'G', Europe);
      qso.Band := aBand;
      qso.Mode := aMode;
      qso.ExtMode := aExtMode;
      qso.QSOPoints := 99;
      contestObject.ScoreQSO(qso);
      Result := qso.QSOPoints;
   finally
      contestObject.Free;
   end;
end;

function AreaKey(const aCall, aCountryID: string): string;
var
   key: PrefixMultiplierString;
begin
   if not BARTGCallAreaKey(BARTGQso(aCall, aCountryID, NorthAmerica), key) then
      begin
      Result := '<left as it was>';
      Exit;
      end;
   Result := string(key);
end;

var
   GAsked: string;
   GAskedText: string;

function StubParse(const aHelper: string; const aText: string;
                   var aExch: ContestExchange): boolean;
begin
   GAsked := aHelper;
   GAskedText := aText;
   Result := True;
end;

function StubIsDomesticQTH(const aQTH: string): boolean;
begin
   Result := False;
end;

function StubSession: TReceivedExchangeSession;
begin
   Result := Default(TReceivedExchangeSession);
   Result.Parsers := StubExchangeParsers(@StubParse);
   Result.IsDomesticQTH := @StubIsDomesticQTH;
end;

(* ---------------------------------------------------------------------------
   IDENTITY
   --------------------------------------------------------------------------- *)

procedure TContestBARTGTests.Test_Identity;
var
   hf: TContestBase;
   sprint: TContestBase;
begin
   BeginTest('Test_Identity');
   hf := ContestIdentity(HFHandle);
   sprint := ContestIdentity(SprintHandle);

   CheckEquals('BARTG HF RTTY Contest', hf.DisplayName, 'HF display name');
   (* The Cabrillo specification's CONTEST list (wwrof.org) and WA7BNM's
      Cabrillo names, ref 309: BARTG-RTTY. ADIF 3.1.6's Contest_ID: the same. *)
   CheckEquals('BARTG-RTTY', hf.CabrilloName, 'HF Cabrillo CONTEST:');
   CheckEquals('BARTG-RTTY', hf.ADIFContestId, 'HF ADIF CONTEST_ID');
   CheckEquals(309, hf.WA7BNMId, 'HF WA7BNM id');
   CheckTrue(hf.Flags = [cfQSOByBand, cfMultByBand], 'HF: QSOs and multipliers per band');
   CheckEquals('599', hf.DefaultSignalReport, 'HF: an RTTY contest reports 599');

   CheckEquals('BARTG January Sprint Contest', sprint.DisplayName, 'Sprint display name');
   (* WA7BNM's Cabrillo names, ref 230: BARTG-SPRINT; ADIF 3.1.6: the same. *)
   CheckEquals('BARTG-SPRINT', sprint.CabrilloName, 'Sprint Cabrillo CONTEST:');
   CheckEquals('BARTG-SPRINT', sprint.ADIFContestId, 'Sprint ADIF CONTEST_ID');
   CheckEquals(230, sprint.WA7BNMId, 'Sprint WA7BNM id');
   (* "Multipliers and call areas count only once in the contest regardless
      of band". *)
   CheckTrue(sprint.Flags = [cfQSOByBand], 'Sprint: QSOs per band, multipliers once');
end;

(* HF: "the third full weekend of March from 0200 UTC on Saturday until 0159
   UTC on the Monday". Sprint: "the fourth full weekend of January from 1200
   UTC on the Saturday to 1159 UTC on the Sunday". 2027: March 20, January
   23 (2026 ran March 21 and January 24). *)
procedure TContestBARTGTests.Test_Schedules;
var
   schedule: TContestSchedule;
   parseError: string;
   key: TDateTime;
begin
   BeginTest('Test_Schedules');
   CheckTrue(TryParseContestSchedule(ContestIdentity(HFHandle).Schedule, schedule, parseError),
             'HF schedule parses: ' + parseError);
   CheckTrue(TryScheduleSortKey(schedule, EncodeDateTime(2027, 1, 1, 0, 0, 0, 0), key), 'HF key');
   CheckEquals('2027-03-20 02:00', FormatDateTime('yyyy-mm-dd hh:nn', key), 'HF 2027 start');
   CheckTrue(TryScheduleSortKey(schedule, EncodeDateTime(2027, 3, 22, 1, 58, 0, 0), key),
             'HF running at Monday 01:58');
   CheckEquals('2027-03-22 01:58', FormatDateTime('yyyy-mm-dd hh:nn', key), 'still running');

   CheckTrue(TryParseContestSchedule(ContestIdentity(SprintHandle).Schedule, schedule, parseError),
             'Sprint schedule parses: ' + parseError);
   CheckTrue(TryScheduleSortKey(schedule, EncodeDateTime(2027, 1, 1, 0, 0, 0, 0), key), 'Sprint key');
   CheckEquals('2027-01-23 12:00', FormatDateTime('yyyy-mm-dd hh:nn', key), 'Sprint 2027 start');
end;

(* "80m, 40m, 20m, 15m & 10m" and "RTTY only" -- both contests. *)
procedure TContestBARTGTests.Test_BandsAndMode;
var
   h: TContestHandle;
   pass: integer;
begin
   BeginTest('Test_BandsAndMode');
   for pass := 0 to 1 do
      begin
      if pass = 0 then
         begin
         h := HFHandle;
         end
      else
         begin
         h := SprintHandle;
         end;
      CheckEquals(1, PointsFor(h, Band80, Digital, eRTTY), '80 m RTTY: 1 point');
      CheckEquals(1, PointsFor(h, Band10, Digital, eRTTY), '10 m RTTY: 1 point');
      CheckEquals(0, PointsFor(h, Band160, Digital, eRTTY), '160 m: off-band');
      CheckEquals(0, PointsFor(h, Band30, Digital, eRTTY), '30 m: off-band');
      CheckEquals(0, PointsFor(h, Band20, Digital, eFT8), 'FT8: not RTTY');
      CheckEquals(0, PointsFor(h, Band20, Digital, ePSK31), 'PSK31: not RTTY');
      CheckEquals(0, PointsFor(h, Band20, CW, eNoMode), 'CW: not RTTY');
      end;
end;

(* "All DXCC countries (including JA, W, VE and VK) and all JA, W, VE and VK
   call areas count as multipliers", and "W0XXX operating from call area 5
   must sign W0XXX/5". *)
procedure TContestBARTGTests.Test_CallAreaKey;
begin
   BeginTest('Test_CallAreaKey');
   CheckEquals('K1', AreaKey('W1AW', 'K'), 'W1AW: W call area 1');
   CheckEquals('K5', AreaKey('W0XXX/5', 'K'), 'W0XXX/5: the area signed, 5');
   CheckEquals('VE3', AreaKey('VE3ABC', 'VE'), 'VE3ABC: VE area 3');
   CheckEquals('JA7', AreaKey('JA7XYZ', 'JA'), 'JA7XYZ: JA area 7');
   CheckEquals('VK2', AreaKey('VK2AB', 'VK'), 'VK2AB: VK area 2');
   CheckEquals('', AreaKey('DL1ABC', 'DL'), 'DL1ABC: a country only, the key is empty');
   CheckEquals('', AreaKey('G3XXX', 'G'), 'G3XXX: a country only');
end;

(* The DX sheet counts every country (the ARRL DXCC list); the prefix sheet
   counts the call area. *)
procedure TContestBARTGTests.Test_MultiplierScope;
var
   pass: integer;
   obj: TContestBase;
   dxKey: DXMultiplierString;
begin
   BeginTest('Test_MultiplierScope');
   for pass := 0 to 1 do
      begin
      if pass = 0 then
         begin
         obj := Make(HFHandle, NoStation);
         end
      else
         begin
         obj := Make(SprintHandle, NoStation);
         end;
      try
         CheckTrue(obj.HasDXMultiplier, 'a country multiplier');
         CheckTrue(obj.HasPrefixMultiplier, 'a call-area multiplier');
         CheckFalse(obj.HasZoneMultiplier, 'no zone');
         CheckFalse(obj.HasDomesticMultiplier, 'no domestic multiplier');
         CheckTrue(obj.CountryMode = ARRLCountryMode, '"All DXCC countries"');
         CheckTrue(obj.DXMultiplierKey(BARTGQso('W1AW', 'K', NorthAmerica), dxKey), 'W keyed');
         CheckEquals('K', string(dxKey), 'W counts as a country too ("including JA, W, VE and VK")');
         CheckTrue(obj.DXMultiplierKey(BARTGQso('DL1ABC', 'DL', Europe), dxKey), 'DL keyed');
         CheckEquals('DL', string(dxKey), 'DL');
      finally
         obj.Free;
      end;
      end;
end;

procedure TContestBARTGTests.Test_ReceivedTime;
var
   q: ContestExchange;
begin
   BeginTest('Test_ReceivedTime');
   CheckTrue(IsBARTGTime('0000'), '0000');
   CheckTrue(IsBARTGTime('2359'), '2359');
   CheckFalse(IsBARTGTime('2400'), '2400 is no time');
   CheckFalse(IsBARTGTime('1260'), '1260 is no time');
   CheckFalse(IsBARTGTime('159'), 'three figures: "A full four figure UTC time"');
   CheckFalse(IsBARTGTime('17A9'), 'a letter');

   q := BARTGQso('G3XXX', 'G', Europe);
   q.ExchString := '599 156 1749';
   CheckEquals('1749', BARTGReceivedTime(q), 'the last word of the typed exchange');
   q.ExchString := '599 156';
   CheckEquals('', BARTGReceivedTime(q), 'no time recorded');

   q.tSysTime.qtHour := 7;
   q.tSysTime.qtMinute := 5;
   CheckEquals('0705', BARTGSentTime(q), 'the sent time is the QSO''s own, HHMM');
end;

(* "Example: G3XXX 599 156 1749" -- the RST-and-serial format reads all but
   the time, and an exchange without the time is refused. *)
procedure TContestBARTGTests.Test_HFParseNeedsTheTime;
var
   obj: TContestBase;
   exch: ContestExchange;
   msg: string;
begin
   BeginTest('Test_HFParseNeedsTheTime');
   obj := Make(HFHandle, NoStation);
   try
      GAsked := '';
      GAskedText := '';
      exch := Default(ContestExchange);
      CheckTrue(obj.ParseReceivedExchange('599 156 1749', StubSession, exch, msg), '599 156 1749');
      CheckEquals('ParseRSTQSONumber', GAsked, 'the RST-and-serial format');
      CheckEquals('599 156', GAskedText, 'handed the exchange without its time');

      GAsked := '';
      CheckFalse(obj.ParseReceivedExchange('599 156', StubSession, exch, msg), 'no time: refused');
      CheckTrue(msg <> '', 'with a reason');
      CheckEquals('', GAsked, 'and the format is not asked');
      CheckFalse(obj.ParseReceivedExchange('1749', StubSession, exch, msg), 'the time alone: refused');
      CheckFalse(obj.ParseReceivedExchange('599 156 2460', StubSession, exch, msg), 'no such time');
   finally
      obj.Free;
   end;
end;

(* "No RST to be sent" -- "Example: G3XXX 156". *)
procedure TContestBARTGTests.Test_SprintParse;
var
   obj: TContestBase;
   exch: ContestExchange;
   msg: string;
begin
   BeginTest('Test_SprintParse');
   obj := Make(SprintHandle, NoStation);
   try
      GAsked := '';
      GAskedText := '';
      exch := Default(ContestExchange);
      CheckTrue(obj.ParseReceivedExchange('156', StubSession, exch, msg), '156');
      CheckEquals('ParseRSTQSONumber', GAsked, 'the RST-and-serial format, which takes a serial alone');
      CheckEquals('156', GAskedText, 'the text as typed');
   finally
      obj.Free;
   end;
end;

(* The exchange in the sponsor's order: RST, serial, time. NOT a sponsor
   sample -- see the unit header. *)
procedure TContestBARTGTests.Test_HFExportColumns;
var
   obj: TContestBase;
   my: TMyStationExchange;
   qso: ContestExchange;
   ctx: TCabrilloQSOContext;
begin
   BeginTest('Test_HFExportColumns');
   obj := Make(HFHandle, NoStation);
   try
      my := Default(TMyStationExchange);
      qso := BARTGQso('G3XXX', 'G', Europe);
      qso.RSTSent := 599;
      qso.RSTReceived := 599;
      qso.NumberSent := 7;
      qso.NumberReceived := 156;
      qso.tSysTime.qtHour := 17;
      qso.tSysTime.qtMinute := 49;
      qso.ExchString := '599 156 1748';
      ctx := Default(TCabrilloQSOContext);
      ctx.RSTSent := '599';
      ctx.RSTReceived := '599';

      CheckEquals('RY', obj.CabrilloModeString(Digital, eRTTY), '"use Cabrillo mode code RY"');
      CheckEquals('599 007 1749 ', obj.FormatCabrilloSentExchange(my, qso, ctx),
                  'sent: RST, serial from 001, the QSO''s time');
      CheckEquals('599 156 1748', obj.FormatCabrilloReceivedExchange(my, qso, ctx),
                  'received: RST, serial, the time received');
      CheckEquals('599 7 1749', obj.FormatADIFSentExchange(my, qso),
                  'ADIF STX_STRING: RST, serial, time');

      qso.ExchString := '599 156';
      CheckEquals('599 156     ', obj.FormatCabrilloReceivedExchange(my, qso, ctx),
                  'no time recorded: the column is blank, the line stays aligned');
   finally
      obj.Free;
   end;
end;

procedure TContestBARTGTests.Test_SprintExportColumns;
var
   obj: TContestBase;
   my: TMyStationExchange;
   qso: ContestExchange;
   ctx: TCabrilloQSOContext;
begin
   BeginTest('Test_SprintExportColumns');
   obj := Make(SprintHandle, NoStation);
   try
      my := Default(TMyStationExchange);
      qso := BARTGQso('G3XXX', 'G', Europe);
      qso.RSTSent := 599;
      qso.NumberSent := 7;
      qso.NumberReceived := 156;
      ctx := Default(TCabrilloQSOContext);
      ctx.RSTSent := '599';
      ctx.RSTReceived := '599';
      CheckEquals('RY', obj.CabrilloModeString(Digital, eRTTY), 'RY');
      CheckEquals('007 ', obj.FormatCabrilloSentExchange(my, qso, ctx), 'sent: the serial alone');
      CheckEquals('156', obj.FormatCabrilloReceivedExchange(my, qso, ctx), 'received: the serial alone');
      CheckEquals('7', obj.FormatADIFSentExchange(my, qso), 'ADIF STX_STRING: the serial alone');
   finally
      obj.Free;
   end;
end;

(* "SCORING: QSO points x multipliers x continents"; "Continents count as a
   multiplier but only count once regardless of band. A maximum of 6". *)
procedure TContestBARTGTests.Test_ScoreIsPointsTimesMultipliersTimesContinents;
var
   pass: integer;
   obj: TContestBase;
   totals: TScoreTotals;
   view: TLoggedQSOList;
   q: ContestExchange;
begin
   BeginTest('Test_ScoreIsPointsTimesMultipliersTimesContinents');
   for pass := 0 to 1 do
      begin
      if pass = 0 then
         begin
         obj := Make(HFHandle, NoStation);
         end
      else
         begin
         obj := Make(SprintHandle, NoStation);
         end;
      view := TLoggedQSOList.Create;
      try
         totals := Default(TScoreTotals);
         totals.QSOPoints := 10;
         totals.ScoredBand := AllBands;
         totals.SessionCountsMultipliers := True;
         totals.Mults[AllBands, Both, rmDX] := 3;
         totals.Mults[AllBands, Both, rmPrefix] := 2;
         CheckEquals(50, obj.CombineScore(totals), 'points x (countries + call areas)');

         CheckEquals(0, obj.FinalScore(totals, view), 'no continent: x 0');

         view.Add(BARTGQso('W1AW', 'K', NorthAmerica));
         view.Add(BARTGQso('G3XXX', 'G', Europe));
         q := BARTGQso('DL1ABC', 'DL', Europe);
         q.Band := Band40;
         view.Add(q);
         CheckEquals(100, obj.FinalScore(totals, view), 'two continents, Europe once over the bands');

         q := BARTGQso('ZS1ABC', 'ZS', Africa);
         q.ceDupe := True;
         view.Add(q);
         CheckEquals(100, obj.FinalScore(totals, view), 'a dupe earns no continent');
         q := BARTGQso('ZS1ABC', 'ZS', Africa);
         q.Band := Band160;
         view.Add(q);
         CheckEquals(100, obj.FinalScore(totals, view), 'an off-band QSO earns no continent');
         q := BARTGQso('XX1XX', '', UnknownContinent);
         view.Add(q);
         CheckEquals(100, obj.FinalScore(totals, view), 'an unknown continent is none');

         view.Add(BARTGQso('ZS1ABC', 'ZS', Africa));
         view.Add(BARTGQso('JA1ABC', 'JA', Asia));
         view.Add(BARTGQso('VK2AB', 'VK', Oceania));
         view.Add(BARTGQso('PY1AB', 'PY', SouthAmerica));
         CheckEquals(300, obj.FinalScore(totals, view), 'six continents');
         view.Add(BARTGQso('KC4AAA', 'CE9', Antartica));
         CheckEquals(300, obj.FinalScore(totals, view), 'a seventh: "A maximum of 6"');
      finally
         view.Free;
         obj.Free;
      end;
      end;
end;

(* THE DIGITAL MESSAGES, byte for byte, as stated (tokens unexpanded): 599
   once, each element twice, no DE (NY4I, 2026-12-14). The HF time's second
   copy is '.', the time ',' saved, so both copies say the same minute. *)
procedure TContestBARTGTests.Test_DigitalMessages;
var
   session: TSessionDefaults;
begin
   BeginTest('Test_DigitalMessages');
   session := TSessionDefaults.Create;
   try
      ContestIdentity(HFHandle).DescribeDigitalMessages(NoStation, session);
      CheckEquals(' 599 # # , . @ ', session.DigitalCQExchange, 'HF run exchange');
      CheckEquals(#13#10 + '@ 599 # # , . \ ', session.DigitalSPExchange, 'HF S&P exchange');
      CheckEquals(#13#10 + '# # . . ', session.DigitalRepeatSPExchange, 'HF repeat: the saved time');
      CheckEquals(#13#10 + '@ TU \ CQ ', session.DigitalQSL, 'HF QSL');
      CheckEquals(#13#10 + 'CQ TEST \ \ CQ ', session.Memory(0).Text, 'HF CQ');
   finally
      session.Free;
   end;

   session := TSessionDefaults.Create;
   try
      ContestIdentity(SprintHandle).DescribeDigitalMessages(NoStation, session);
      CheckEquals(' # # @ ', session.DigitalCQExchange, 'Sprint run exchange: no RST');
      CheckEquals(#13#10 + '@ # # \ ', session.DigitalSPExchange, 'Sprint S&P exchange');
      CheckEquals(#13#10 + '# # ', session.DigitalRepeatSPExchange, 'Sprint repeat');
      CheckEquals(#13#10 + 'CQ TEST \ \ CQ ', session.Memory(0).Text, 'Sprint CQ');
   finally
      session.Free;
   end;
end;

(* The builder's one new rule: only the time token changes on its second
   copy; every other piece is itself twice, as before. *)
procedure TContestBARTGTests.Test_TimeTokenDoublesAsTheSavedTime;
begin
   BeginTest('Test_TimeTokenDoublesAsTheSavedTime');
   CheckEquals('# # , .', DoubledExchange(['#', SENT_UTC_TIME_TOKEN]), 'first send');
   CheckEquals('# # . .', RepeatedExchange(['#', SENT_UTC_TIME_TOKEN]), 'repeat');
   CheckEquals('TOM TOM & &', DoubledExchange(['TOM', '&']), 'other pieces unchanged');
   CheckEquals('TOM TOM & &', RepeatedExchange(['TOM', '', '&']), 'empty left out');
end;

(* ---------------------------------------------------------------------------
   THE SPRINT75 AND THE SPRINT PSK63 -- issue 466
   --------------------------------------------------------------------------- *)

procedure TContestBARTGTests.Test_Sprint75AndPSK63Identity;
var
   s75: TContestBase;
   psk: TContestBase;
   legacy: ContestType;
begin
   BeginTest('Test_Sprint75AndPSK63Identity');
   s75 := ContestIdentity(Sprint75Handle);
   psk := ContestIdentity(PSK63Handle);
   CheckFalse(TryLegacyContestOf(s75, legacy), 'the Sprint75 has no legacy number');
   CheckFalse(TryLegacyContestOf(psk, legacy), 'nor has the PSK63');

   CheckEquals('BARTG Sprint75 Contest', s75.DisplayName, 'Sprint75 display name');
   (* WA7BNM and DXLog.net's BARTG_S75 both write the January Sprint's name. *)
   CheckEquals('BARTG-SPRINT', s75.CabrilloName, 'Sprint75 Cabrillo CONTEST:');
   CheckEquals('BARTG-SPRINT75', s75.ADIFContestId, 'Sprint75 ADIF CONTEST_ID');
   CheckEquals(513, s75.WA7BNMId, 'Sprint75 WA7BNM id');

   CheckEquals('BARTG Sprint PSK63 Contest', psk.DisplayName, 'PSK63 display name');
   (* DXLog.net's BARTG_PSK63: CABRILLO_CONTEST_NAME=BARTG-PSK63. *)
   CheckEquals('BARTG-PSK63', psk.CabrilloName, 'PSK63 Cabrillo CONTEST:');
   CheckEquals('BARTG-PSK63', psk.ADIFContestId, 'PSK63 ADIF CONTEST_ID');
   CheckEquals(703, psk.WA7BNMId, 'PSK63 WA7BNM id');
end;

(* Sprint75: "the fourth Sunday of April from 1700 UTC until 2059 UTC"; PSK63:
   "the third Sunday of September from 1700 UTC until 2059 UTC". 2027: April
   25 and September 19. *)
procedure TContestBARTGTests.Test_Sprint75AndPSK63Schedules;

   procedure CheckRun(aHandle: TContestHandle; aMonth, aDay: integer; const aDate: string);
   var
      schedule: TContestSchedule;
      parseError: string;
      key: TDateTime;
   begin
      CheckTrue(TryParseContestSchedule(ContestIdentity(aHandle).Schedule, schedule, parseError),
                'the schedule parses: ' + parseError);
      CheckTrue(TryScheduleSortKey(schedule, EncodeDateTime(2027, 1, 1, 0, 0, 0, 0), key), 'key');
      CheckEquals(aDate + ' 17:00', FormatDateTime('yyyy-mm-dd hh:nn', key), '2027 start');
      CheckTrue(TryScheduleSortKey(schedule, EncodeDateTime(2027, aMonth, aDay, 20, 58, 0, 0), key),
                'at 20:58');
      CheckEquals(aDate + ' 20:58', FormatDateTime('yyyy-mm-dd hh:nn', key), 'still running');
      CheckTrue(TryScheduleSortKey(schedule, EncodeDateTime(2027, aMonth, aDay, 21, 1, 0, 0), key),
                'at 21:01');
      CheckEquals('2028', FormatDateTime('yyyy', key), 'over until next year');
   end;

begin
   BeginTest('Test_Sprint75AndPSK63Schedules');
   CheckRun(Sprint75Handle, 4, 25, '2027-04-25');
   CheckRun(PSK63Handle, 9, 19, '2027-09-19');
end;

(* The words the three texts share: the serial alone, 1 point, a station once
   on each band, multipliers once in the contest, points x multipliers x
   continents. *)
procedure TContestBARTGTests.Test_TheSeriesSharesItsRules;
var
   pass: integer;
   h: TContestHandle;
   ext: ExtendedModeType;
   who: string;
   obj: TContestBase;
   exch: ContestExchange;
   qso: ContestExchange;
   my: TMyStationExchange;
   ctx: TCabrilloQSOContext;
   key: PrefixMultiplierString;
   msg: string;
   band: BandType;
   expected: integer;
   totals: TScoreTotals;
   view: TLoggedQSOList;
   session: TSessionDefaults;
begin
   BeginTest('Test_TheSeriesSharesItsRules');
   for pass := 0 to 2 do
      begin
      ext := eRTTY;
      case pass of
         0:
            begin
            h := SprintHandle;
            end;
         1:
            begin
            h := Sprint75Handle;
            end;
         else
            begin
            h := PSK63Handle;
            ext := ePSK63;
            end;
         end;
      who := ContestIdentity(h).DisplayName + ': ';

      for band := Low(BandType) to High(BandType) do
         begin
         expected := 0;
         if band in [Band80, Band40, Band20, Band15, Band10] then
            begin
            expected := 1;
            end;
         CheckEquals(expected, PointsFor(h, band, Digital, ext), who + 'band ' + IntToStr(Ord(band)));
         end;
      CheckEquals(0, PointsFor(h, Band20, Digital, eFT8), who + 'FT8');
      CheckEquals(0, PointsFor(h, Band20, Digital, ePSK31), who + 'PSK31');
      CheckEquals(0, PointsFor(h, Band20, CW, eCW), who + 'CW');
      CheckEquals(0, PointsFor(h, Band20, Phone, eUSB), who + 'phone');

      obj := Make(h, NoStation);
      view := TLoggedQSOList.Create;
      session := TSessionDefaults.Create;
      try
         CheckTrue(obj.Flags = [cfQSOByBand], who + 'QSOs per band, multipliers once');
         CheckTrue(obj.HasDXMultiplier and obj.HasPrefixMultiplier, who + 'countries and call areas');
         CheckTrue(obj.CountryMode = ARRLCountryMode, who + '"All DXCC countries"');
         CheckTrue(obj.PrefixMultiplierKey(BARTGQso('W0XXX/5', 'K', NorthAmerica), key), who + 'area');
         CheckEquals('K5', string(key), who + 'W0XXX/5 is call area 5');

         exch := Default(ContestExchange);
         CheckTrue(obj.ParseReceivedExchange('156', StubSession, exch, msg), who + 'the serial alone');
         CheckEquals('ParseRSTQSONumber', GAsked, who + 'the format');

         my := Default(TMyStationExchange);
         ctx := Default(TCabrilloQSOContext);
         ctx.RSTSent := '599';
         ctx.RSTReceived := '599';
         qso := BARTGQso('G3XXX', 'G', Europe);
         qso.ExtMode := ext;
         qso.NumberSent := 7;
         qso.NumberReceived := 156;
         CheckEquals('007', Trim(obj.FormatCabrilloSentExchange(my, qso, ctx)), who + 'sent');
         CheckEquals('156', Trim(obj.FormatCabrilloReceivedExchange(my, qso, ctx)), who + 'received');

         totals := Default(TScoreTotals);
         totals.QSOPoints := 10;
         totals.ScoredBand := AllBands;
         totals.SessionCountsMultipliers := True;
         totals.Mults[AllBands, Both, rmDX] := 3;
         totals.Mults[AllBands, Both, rmPrefix] := 2;
         view.Add(qso);
         qso := BARTGQso('W1AW', 'K', NorthAmerica);
         qso.ExtMode := ext;
         view.Add(qso);
         CheckEquals(100, obj.FinalScore(totals, view), who + '10 x 5 x 2 continents');

         obj.DescribeSession(NoStation, session);
         CheckTrue(session.Mode = Digital, who + 'starts in Digital');
         obj.DescribeDigitalMessages(NoStation, session);
         CheckEquals(' # # @ ', session.DigitalCQExchange, who + 'the serial twice, no RST');
      finally
         session.Free;
         view.Free;
         obj.Free;
      end;
      end;
end;

(* "PSK63 only (use Cabrillo mode code PS in your log)". *)
procedure TContestBARTGTests.Test_PSK63Mode;
var
   psk: TContestBase;
   ext: ExtendedModeType;
begin
   BeginTest('Test_PSK63Mode');
   psk := ContestIdentity(PSK63Handle);
   for ext := Low(ExtendedModeType) to High(ExtendedModeType) do
      begin
      CheckTrue(psk.UsesMode(Digital, ext) = (ext in [ePSK63, eNoMode]),
                'credits PSK63 alone: ' + ExtendedModeStringArray[ext]);
      end;
   CheckEquals('PS', psk.CabrilloModeString(Digital, ePSK63), 'PSK63 is PS');
   CheckEquals('PS', psk.CabrilloModeString(Digital, eNoMode), 'no submode stated: PS');
   CheckEquals('RY', psk.CabrilloModeString(Digital, eRTTY), 'an RTTY X-QSO is still RY');
   CheckEquals('DG', psk.CabrilloModeString(Digital, eFT8), 'an FT8 one DG');
   CheckEquals('CW', psk.CabrilloModeString(CW, eCW), 'and a CW one CW');
   CheckEquals(0, PointsFor(PSK63Handle, Band20, Digital, eRTTY), 'RTTY earns nothing');
end;

procedure TContestBARTGTests.RunAllTests;
begin
   Test_Identity;
   Test_Schedules;
   Test_BandsAndMode;
   Test_CallAreaKey;
   Test_MultiplierScope;
   Test_ReceivedTime;
   Test_HFParseNeedsTheTime;
   Test_SprintParse;
   Test_HFExportColumns;
   Test_SprintExportColumns;
   Test_ScoreIsPointsTimesMultipliersTimesContinents;
   Test_DigitalMessages;
   Test_TimeTokenDoublesAsTheSavedTime;
   Test_Sprint75AndPSK63Identity;
   Test_Sprint75AndPSK63Schedules;
   Test_TheSeriesSharesItsRules;
   Test_PSK63Mode;
end;

end.
