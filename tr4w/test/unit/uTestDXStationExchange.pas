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

(* WHAT A DX STATION SENDS IN A QSO PARTY -- issue 481.

  NY4I, 2026-12-23: "Since we know the prefix from the call, we do not actually
  have to log it. We just store a prefix from the exchange from the callsign
  country. If they give a prefix, and it does not match, we should use that",
  and for California "I would accept DX or a prefix. And note if they are
  missing and it is DX, then we take the implied DX".

  The typed half runs the real engine (TQSOPartyEngine: ParametersOkay, the
  shipped .dom files and CTY.DAT) for every party; the export half reads what
  it stored, and what an imported older log holds. *)
unit uTestDXStationExchange;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TDXStationExchangeTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_TheRulesAreTheSponsors;
      procedure Test_NoDXRuleWithAFormatThatDropsTheWord;
      procedure Test_ACountryPrefixIsJudgedByTheTable;
      procedure Test_PrefixPartiesStoreThePrefix;
      procedure Test_CountryPartiesKeepDXAsLogged;
      procedure Test_AnImportedDXIsTakenAndExportsThePrefix;
      procedure Test_CaliforniaInState;
      procedure Test_VirginiaInStateTakesDXOrNothing;
      procedure Test_ADXEntrantsMessagesSendThePrefix;
      procedure Test_EveryPartyHasADefaultExchange;
      procedure Test_AnImportedPrefixIsNoState;
      procedure Test_AnEnglishContactIsExportedWithNoState;
      procedure Test_TheMacroKeysTheOwnPrefix;
      procedure Test_577_TheExchangeWordKeysWhatTheContestStates;
      procedure Test_MinnesotaLocationIsDX;
      procedure Test_VirginiaDXEntrantSendsDX;
   end;

implementation

uses
   SysUtils,
   uSettingsModel,
   VC,
   uContestBase,
   uContestStateQSOPartyBase,
   uContestRegistry,
   uContestFactory,
   uCTYDAT,
   uCallSignRoutines,   (* CountryIDAsSent *)
   uADIF,
   MainUnit,            (* ParseADIFRecord *)
   LogStuff,            (* ExchangeErrorMessage *)
   LogWind,             (* ActiveMode *)
   LogSend,             (* SendCrypticCWString *)
   FCONTEST,            (* MyDXCCPrefix *)
   uDigitalEngine,
   uMessageText,
   uExchangeBuilder,    (* BuildSentExchangeText *)
   uQsoMyFacts,         (* NotCapturedMyFacts *)
   PostUnit,            (* EmitContestSpecificTailForExport *)
   uAppStrings,
   uTestEngineEntry,    (* SetUpSession *)
   uTestContestObjects,
   uTestQSOPartyEngine,
   uTestQSOPartyRules,
   uTestRegisteredContests,
   uTestExchangeParserStub;

const
   (* THE SPONSORS THAT ASK FOR THE PREFIX, or list it in the log (Vermont). *)
   PREFIX_PARTIES: array[0..7] of string = (
      'AL-QSO-PARTY', 'ARIZONA QSO PARTY', 'FLORIDA QSO PARTY', 'IDAHO QSO PARTY',
      'OK-QSO-PARTY', 'SALMON RUN', 'TEXAS QSO PARTY', 'VT-QSO-PARTY');

   (* THE SPONSORS THAT SAY "COUNTRY" OR "ENTITY" and not how it is written. *)
   COUNTRY_PARTIES: array[0..9] of string = (
      'IL-QSO-PARTY', 'LA-QSO-PARTY', 'MS-QSO-PARTY', 'NE-QSO-PARTY', 'ND-QSO-PARTY',
      'ON-QSO-PARTY', 'SD-QSO-PARTY', 'TENNESSEE QSO PARTY', 'WV-QSO-PARTY',
      'WISCONSIN QSO PARTY');

   MACRO = '{MY_DXCC_PREFIX}';

type
   TCaptureText = class(TDigitalEngine)
   public
      Sent: string;
      procedure SendText(const aText: AnsiString); override;
      procedure EndMessage; override;
      procedure Abort; override;
      function IsBusy: boolean; override;
      function Name: string; override;
   end;

procedure TCaptureText.SendText(const aText: AnsiString);
begin
   Sent := Sent + string(aText);
end;

procedure TCaptureText.EndMessage;
begin
end;

procedure TCaptureText.Abort;
begin
end;

function TCaptureText.IsBusy: boolean;
begin
   Result := False;
end;

function TCaptureText.Name: string;
begin
   Result := 'capture481';
end;

function PartyHandle(const aId: string): TContestHandle;
begin
   if not FindContestById(aId, Result) then
      begin
      raise Exception.Create('no contest ' + aId);
      end;
end;

function IsNamed(const aId: string; const aNames: array of string): boolean;
var
   i: integer;
begin
   Result := False;
   for i := Low(aNames) to High(aNames) do
      begin
      Result := Result or (aNames[i] = aId);
      end;
end;

function RuleOf(aContest: TContestBase): TDXExchangeRule;
begin
   Result := dxrNotChecked;
   if aContest is TContestStateQSOPartyBase then
      begin
      Result := TContestStateQSOPartyBase(aContest).DXExchangeRule;
      end;
end;

(* What the ADIF export writes for the location: the QTH field, then the
   SRX_STRING. *)
function ADIFLocation(const aRX: ContestExchange): string;
var
   party: TContestBase;
   fields: string;
   start: integer;
begin
   party := ActiveContest(aRX.ceContest);
   fields := party.EmitADIFReceivedFields(aRX);
   start := Pos('<QTH:', fields);
   Result := '(no QTH)';
   if start > 0 then
      begin
      Result := Copy(fields, start, Length(fields));
      Result := Copy(Result, Pos('>', Result) + 1, Length(Result));
      Result := Trim(Copy(Result, 1, Pos('<', Result + '<') - 1));
      end;
   Result := Result + '|' + Trim(party.FormatADIFReceivedExchange(aRX, True));
end;

function EntrantIn(const aCountry, aState: string): TStationContext;
begin
   Result := NoStation;
   Result.MyCountry := CallString(aCountry);
   Result.MyState := aState;
end;

(* --------------------------------------------------------------------------- *)

procedure TDXStationExchangeTests.Test_TheRulesAreTheSponsors;
var
   contests: TContestIdentityList;
   i: integer;
   id: string;
   expected: TDXExchangeRule;
begin
   BeginTest('Test_TheRulesAreTheSponsors');
   contests := ContestsToWalk;
   for i := Low(contests) to High(contests) do
      begin
      id := ContestId(HandleOf(contests[i]));
      expected := dxrNotChecked;
      if IsNamed(id, PREFIX_PARTIES) then
         begin
         expected := dxrPrefix;
         end
      else if IsNamed(id, COUNTRY_PARTIES) then
         begin
         expected := dxrPrefixOrDX;
         end;
      CheckEquals(Ord(expected), Ord(RuleOf(contests[i])), id);
      end;
end;

var
   GParserAsked: string;

function RecordParser(const aHelper: string; const aText: string;
                      var aExch: ContestExchange): boolean;
begin
   GParserAsked := aHelper;
   Result := False;
end;

(* THE ENGINE'S NUMBER-AND-LOCATION PARSER REPLACES WHAT A DX STATION SENT WITH
   THE CALL'S COUNTRY (LOGSTUFF.ProcessQSONumberAndDomesticOrDXQTHExchange), so
   a DX rule would judge a word nobody typed: it could never fail. A party that
   needs both reads the typed text: California calls DXStationSentDXOrPrefix,
   Virginia DXStationSentDXOrNothing. *)
procedure TDXStationExchangeTests.Test_NoDXRuleWithAFormatThatDropsTheWord;
const
   DROPS_THE_WORD = 'ParseQSONumberDomesticOrDXQTH';
var
   contests: TContestIdentityList;
   i: integer;
   inState: boolean;
   station: TStationContext;
   party: TContestBase;
   session: TReceivedExchangeSession;
   rx: ContestExchange;
   refusal: string;
   id: string;
   dropping: integer;
begin
   BeginTest('Test_NoDXRuleWithAFormatThatDropsTheWord');
   session := Default(TReceivedExchangeSession);
   session.Parsers := StubExchangeParsers(@RecordParser);
   dropping := 0;
   contests := ContestsToWalk;
   for i := Low(contests) to High(contests) do
      begin
      if not (contests[i] is TContestStateQSOPartyBase) then
         begin
         Continue;
         end;
      id := ContestId(HandleOf(contests[i]));
      for inState := False to True do
         begin
         station := NoStation;
         station.InHostState := inState;
         party := Make(HandleOf(contests[i]), station);
         try
            GParserAsked := '';
            rx := Default(ContestExchange);
            rx.Callsign := 'DL1ABC';
            party.ParseReceivedExchange('123 DL', session, rx, refusal);
            CheckTrue(GParserAsked <> '', id + ': a parser was asked');
            if GParserAsked = DROPS_THE_WORD then
               begin
               Inc(dropping);
               CheckEquals(Ord(dxrNotChecked), Ord(RuleOf(party)),
                           id + ' states a DX rule and runs ' + DROPS_THE_WORD +
                           ', which discards the word it would check: read the typed text, as California does');
               end;
         finally
            party.Free;
         end;
         end;
      end;
   (* California in state, Virginia on both sides: the walk does see them. *)
   CheckEquals(3, dropping, 'the entrants that run that format');
end;

procedure TDXStationExchangeTests.Test_ACountryPrefixIsJudgedByTheTable;
var
   engine: TQSOPartyEngine;
   i: integer;
   id: string;
begin
   BeginTest('Test_ACountryPrefixIsJudgedByTheTable');
   engine := TQSOPartyEngine.Create(PartyHandle('OK-QSO-PARTY'));
   try
      CheckEquals('DL', ctyCountryOfPrefix('DL'), 'a country id');
      CheckEquals('DL', ctyCountryOfPrefix('dk'), 'another prefix of it, in any case');
      CheckEquals('F', ctyCountryOfPrefix('F'), 'one letter');
      CheckEquals('KP4', ctyCountryOfPrefix('WP4'), 'a US possession');
      CheckEquals('K', ctyCountryOfPrefix('N'), 'the USA');
      CheckEquals('UA', ctyCountryOfPrefix('RZ'), 'a Russian block with no record of its own');
      CheckEquals('UA', ctyCountryOfPrefix('RA3'), 'and with its digit');
      CheckEquals('UA9', ctyCountryOfPrefix('RA9'), 'Asiatic Russia has its own');
      CheckEquals('', ctyCountryOfPrefix('RST'), 'not a prefix');
      CheckTrue(Pos('E5/', ctyCountryOfPrefix('E5')) = 1, 'an id without its tail');
      CheckEquals('', ctyCountryOfPrefix('XYZZY'), 'a word that only starts with one');
      CheckEquals('', ctyCountryOfPrefix('DL1ABC'), 'a call');
      CheckEquals('', ctyCountryOfPrefix('ZZZ'), 'not a prefix');
      CheckEquals('', ctyCountryOfPrefix('E5/S'), 'nobody sends the tail');
      CheckEquals('', ctyCountryOfPrefix('123'), 'a number');
      CheckEquals('', ctyCountryOfPrefix(''), 'nothing');
      for i := 0 to ctyGetTotalCountries - 1 do
         begin
         id := CountryIDAsSent(ctyGetCountryIdByIndex(i));
         CheckTrue(ctyCountryOfPrefix(id) <> '', 'every country''s own prefix is one: ' + id);
         end;
   finally
      engine.Free;
   end;
end;

(* NOTHING OR DX STORES THE CALL'S PREFIX; A PREFIX OF ANOTHER COUNTRY IS TAKEN
   AS TYPED; anything else is refused. Every party of the list, in its host
   state, and both exports of what was stored. *)
procedure TDXStationExchangeTests.Test_PrefixPartiesStoreThePrefix;
var
   engine: TQSOPartyEngine;
   h: TContestHandle;
   p: integer;
   id: string;
   rx: ContestExchange;
   accepted: boolean;

   procedure Taken(const aCall, aTyped, aLocation, aWhat: string);
   begin
      engine.Enter(aCall, aTyped, Band20, CW, eCW, accepted, rx);
      CheckTrue(accepted, id + ': ' + aWhat + ': ' + string(ExchangeErrorMessage));
      CheckEquals(aLocation, string(rx.QTHString), id + ': stored, ' + aWhat);
      CheckEquals('599 ' + aLocation, Trim(PartyReceivedCabrilloColumn(h, rx)),
                  id + ': Cabrillo, ' + aWhat);
      CheckEquals(aLocation + '|599 ' + aLocation, ADIFLocation(rx),
                  id + ': ADIF, ' + aWhat);
   end;

begin
   BeginTest('Test_PrefixPartiesStoreThePrefix');
   for p := Low(PREFIX_PARTIES) to High(PREFIX_PARTIES) do
      begin
      id := PREFIX_PARTIES[p];
      h := PartyHandle(id);
      engine := TQSOPartyEngine.Create(h);
      try
         engine.Activate(True);
         Taken('DL1AAA', '599', 'DL', 'a report alone');
         Taken('DL2BBB', '599 DX', 'DL', 'DX');
         Taken('DL3CCC', '599 DL', 'DL', 'the prefix');
         Taken('DL4DDD', '599 F', 'F', 'a prefix of another country');
         Taken('DL5EEE', '599 DK', 'DK', 'another prefix of its own');
         Taken('KP4AAA', '599', 'KP4', 'Puerto Rico');
         Taken('E51AAA', '599 DX', 'E5', 'a country whose id has a tail');
         engine.Enter('DL6FFF', '599 XYZZY', Band20, CW, eCW, accepted, rx);
         CheckFalse(accepted, id + ': a word that is no prefix is refused');
         CheckEquals('A DX station sends its country prefix: DL',
                     string(ExchangeErrorMessage), id + ': and says what is sent');
         engine.Enter('DL7GGG', '599 VA9', Band20, CW, eCW, accepted, rx);
         CheckFalse(accepted, id + ': a prefix of Canada is not a DX station''s');
      finally
         engine.Free;
      end;
      end;
end;

(* A SPONSOR THAT SAYS "COUNTRY": DX stays DX, in the log and in both exports.
   Wisconsin's own Cabrillo page shows DX for every DX station, and it carries
   no report. *)
procedure TDXStationExchangeTests.Test_CountryPartiesKeepDXAsLogged;
var
   engine: TQSOPartyEngine;
   h: TContestHandle;
   p: integer;
   id: string;
   rx: ContestExchange;
   accepted: boolean;
begin
   BeginTest('Test_CountryPartiesKeepDXAsLogged');
   for p := Low(COUNTRY_PARTIES) to High(COUNTRY_PARTIES) do
      begin
      id := COUNTRY_PARTIES[p];
      h := PartyHandle(id);
      engine := TQSOPartyEngine.Create(h);
      try
         engine.Activate(True);
         engine.Enter('DL1AAA', '599 DX', Band20, CW, eCW, accepted, rx);
         CheckTrue(accepted, id + ': DX is taken: ' + string(ExchangeErrorMessage));
         CheckEquals('DX', string(rx.QTHString), id + ': and stays DX');
         CheckTrue(Pos('DX', PartyReceivedCabrilloColumn(h, rx)) > 0, id + ': Cabrillo DX');
         engine.Enter('DL2BBB', '599 F', Band20, CW, eCW, accepted, rx);
         CheckTrue(accepted, id + ': a prefix of another country: ' + string(ExchangeErrorMessage));
         CheckEquals('F', string(rx.QTHString), id + ': as typed');
         engine.Enter('DL3CCC', '599 XYZZY', Band20, CW, eCW, accepted, rx);
         CheckFalse(accepted, id + ': a word that is no prefix is refused');
      finally
         engine.Free;
      end;
      end;
end;

(* AN OLDER LOG, or another program's, HOLDS DX. It is never refused -- the
   import asks LoggedQSORefusal and stops the whole file on a refusal -- and it
   exports the prefix. *)
procedure TDXStationExchangeTests.Test_AnImportedDXIsTakenAndExportsThePrefix;

   function Tag(const aName, aValue: string): string;
   begin
      Result := '<' + aName + ':' + IntToStr(Length(aValue)) + '>' + aValue + ' ';
   end;

var
   engine: TQSOPartyEngine;
   h: TContestHandle;
   p: integer;
   id: string;
   party: TContestBase;

   procedure Imported(const aTags, aColumn, aADIF, aWhat: string);
   var
      rx: ContestExchange;
   begin
      rx.Clear;
      rx.ceContest := h;
      CheckTrue(ParseADIFRecord(Tag('CALL', 'DL1ABC') + Tag('BAND', '20m') +
                   Tag('MODE', 'CW') + Tag('QSO_DATE', '20261105') +
                   Tag('TIME_ON', '120000') + Tag('RST_SENT', '599') +
                   Tag('RST_RCVD', '599') + Tag('CONTEST_ID', party.ADIFContestId) +
                   aTags + '<EOR>', rx), id + ': parsed, ' + aWhat);
      CheckEquals('', ContestLoggedQSORefusal(ActiveContest(h), rx), id + ': not refused, ' + aWhat);
      CheckEquals(aColumn, Trim(PartyReceivedCabrilloColumn(h, rx)), id + ': Cabrillo, ' + aWhat);
      if aADIF <> '' then
         begin
         CheckEquals(aADIF, ADIFLocation(rx), id + ': ADIF, ' + aWhat);
         end;
   end;

begin
   BeginTest('Test_AnImportedDXIsTakenAndExportsThePrefix');
   for p := Low(PREFIX_PARTIES) to High(PREFIX_PARTIES) do
      begin
      id := PREFIX_PARTIES[p];
      h := PartyHandle(id);
      engine := TQSOPartyEngine.Create(h);
      try
         engine.Activate(True);
         party := ContestIdentity(h);
         Imported(Tag('QTH', 'DX') + Tag('SRX_STRING', '599 DX'), '599 DL', 'DL|599 DL', 'DX in both fields');
         Imported(Tag('SRX_STRING', '599 DX'), '599 DL', '', 'DX in SRX_STRING');
         Imported('', '599 DL', '', 'no location');
         Imported(Tag('QTH', 'DL') + Tag('SRX_STRING', '599 DL'), '599 DL', '', 'the prefix');
      finally
         engine.Free;
      end;
      end;

   (* California and Virginia write DX for a DX station whatever was logged. *)
   for p := 0 to 1 do
      begin
      if p = 0 then
         begin
         id := 'CALIFORNIA QSO PARTY';
         end
      else
         begin
         id := 'VAQP';
         end;
      h := PartyHandle(id);
      engine := TQSOPartyEngine.Create(h);
      try
         engine.Activate(True);
         party := ContestIdentity(h);
         Imported(Tag('SRX', '12') + Tag('SRX_STRING', '0012 DX'), '0012 DX', '', 'DX');
      finally
         engine.Free;
      end;
      end;
end;

(* "number and 2-letter State, Canadian province/territory, or "DX""
   (CA-QSO-PARTY-Rules.txt:94), and NY4I: DX, a prefix, or nothing. *)
procedure TDXStationExchangeTests.Test_CaliforniaInState;
var
   engine: TQSOPartyEngine;
   h: TContestHandle;
   rx: ContestExchange;
   accepted: boolean;

   procedure Taken(const aCall, aTyped, aWhat: string);
   begin
      engine.Enter(aCall, aTyped, Band20, CW, eCW, accepted, rx);
      CheckTrue(accepted, aWhat + ': ' + string(ExchangeErrorMessage));
      CheckEquals('0123 DX', Trim(PartyReceivedCabrilloColumn(h, rx)), aWhat + ': the log says DX');
   end;

   procedure Refused(const aCall, aTyped, aWord: string);
   begin
      engine.Enter(aCall, aTyped, Band20, CW, eCW, accepted, rx);
      CheckFalse(accepted, aTyped + ' from ' + aCall + ' is refused');
      CheckEquals('A DX station sends DX or its country prefix, not ' + aWord,
                  string(ExchangeErrorMessage), 'and says why');
   end;

begin
   BeginTest('Test_CaliforniaInState');
   h := PartyHandle('CALIFORNIA QSO PARTY');
   engine := TQSOPartyEngine.Create(h);
   try
      engine.Activate(True);
      Taken('DL1AAA', '123 DX', 'DX');
      Taken('DL2BBB', '123 DL', 'its prefix');
      Taken('DL3CCC', '123 F', 'another country''s prefix');
      Taken('DL4DDD', '123', 'nothing: DX is implied');
      Taken('E51AAA', '123 E5', 'a prefix whose id has a tail');
      Refused('DL5EEE', '123 ZZZ', 'ZZZ');
      Refused('DL6FFF', '123 NC', 'NC');
      engine.Enter('W1AW', '123 CT', Band20, CW, eCW, accepted, rx);
      CheckTrue(accepted, 'a state from a US station: ' + string(ExchangeErrorMessage));
      engine.Enter('K6AAA', '123 MEND', Band20, CW, eCW, accepted, rx);
      CheckTrue(accepted, 'a county from a California station: ' + string(ExchangeErrorMessage));
   finally
      engine.Free;
   end;
end;

(* 'QTH (... State, Province or "DX" for others)' (2027_VAQP_Rules.md:55): DX, or
   nothing, which means DX. A prefix is refused, as any other word is: NY4I,
   2026-12-16, and 2026-12-23, "we follow what the sponsor wants". *)
procedure TDXStationExchangeTests.Test_VirginiaInStateTakesDXOrNothing;
var
   engine: TQSOPartyEngine;
   h: TContestHandle;
   rx: ContestExchange;
   accepted: boolean;

   procedure Refused(const aCall, aTyped: string);
   begin
      engine.Enter(aCall, aTyped, Band20, CW, eCW, accepted, rx);
      CheckFalse(accepted, aTyped + ' from ' + aCall + ' is refused');
      CheckEquals(SExchangeImproperVAQPLocation, string(ExchangeErrorMessage),
                  aTyped + ': in Virginia''s words');
   end;

   procedure Taken(const aCall, aTyped: string);
   begin
      engine.Enter(aCall, aTyped, Band20, CW, eCW, accepted, rx);
      CheckTrue(accepted, aTyped + ': ' + string(ExchangeErrorMessage));
      CheckEquals('0012 DX', Trim(PartyReceivedCabrilloColumn(h, rx)), aTyped + ': the log says DX');
   end;

begin
   BeginTest('Test_VirginiaInStateTakesDXOrNothing');
   h := PartyHandle('VAQP');
   engine := TQSOPartyEngine.Create(h);
   try
      engine.Activate(True);
      Taken('DL1AAA', '12 DX');
      Taken('DL3CCC', '12');
      Refused('DL2BBB', '12 DL');
      Refused('DL5EEE', '12 F');
      Refused('DL4DDD', '12 ZZZ');
      engine.Enter('W1AW', '12', Band20, CW, eCW, accepted, rx);
      CheckFalse(accepted, 'a US station''s missing location is not implied');
   finally
      engine.Free;
   end;
end;

(* WHEN WE ARE THE DX STATION. *)
type
   TNotingWriters = class(TExchangeMessageWriters)
   public
      Text: string;
      procedure WriteNameAndState; override;
      procedure WriteRSTQSONumber; override;
      procedure WriteRSTStateOrQSONumber; override;
      procedure WriteRSTLocation(const aLocation: string); override;
      procedure WriteRSTZone(aStateAfterZone: boolean); override;
      procedure WriteRSTStateOrZone(aStateAfterZone: boolean); override;
      procedure WriteStatedExchange; override;
   end;

procedure TNotingWriters.WriteNameAndState;
begin
   Text := Text + 'name';
end;

procedure TNotingWriters.WriteRSTQSONumber;
begin
   Text := Text + 'number';
end;

procedure TNotingWriters.WriteRSTStateOrQSONumber;
begin
   Text := Text + 'state or number';
end;

procedure TNotingWriters.WriteStatedExchange;
begin
   Text := Text + EXCHANGE_MESSAGE;
end;

procedure TNotingWriters.WriteRSTLocation(const aLocation: string);
begin
   Text := Text + aLocation;
end;

procedure TNotingWriters.WriteRSTZone(aStateAfterZone: boolean);
begin
   Text := Text + 'zone';
end;

procedure TNotingWriters.WriteRSTStateOrZone(aStateAfterZone: boolean);
begin
   Text := Text + 'state or zone';
end;

procedure TDXStationExchangeTests.Test_ADXEntrantsMessagesSendThePrefix;

   (* The set FoundContest writes, else the CQ exchange LogCfg offers. *)
   function MessageOf(const aId: string; const aStation: TStationContext): string;
   var
      party: TContestBase;
      writers: TNotingWriters;
   begin
      party := Make(PartyHandle(aId), aStation);
      writers := TNotingWriters.Create;
      try
         ContestSetUpDefaultExchangeMessages(party, writers);
         Result := writers.Text;
         if Result = '' then
            begin
            Result := party.CQExchangeDefault(aStation);
            end;
         Result := Trim(StringReplace(Result, '5NN', '', []));
      finally
         writers.Free;
         party.Free;
      end;
   end;

   function SentColumn(const aId, aCountry, aState: string): string;
   var
      party: TContestBase;
      my: TMyStationExchange;
      ctx: TCabrilloQSOContext;
      qso: ContestExchange;
   begin
      party := Make(PartyHandle(aId), EntrantIn(aCountry, aState));
      try
         my := Default(TMyStationExchange);
         my.MyState := aState;
         ctx := Default(TCabrilloQSOContext);
         ctx.RSTSent := '599';
         qso := Default(ContestExchange);
         qso.RSTSent := 599;
         Result := Trim(party.FormatCabrilloSentExchange(my, qso, ctx));
      finally
         party.Free;
      end;
   end;

var
   p: integer;
   id: string;
begin
   BeginTest('Test_ADXEntrantsMessagesSendThePrefix');
   for p := Low(PREFIX_PARTIES) to High(PREFIX_PARTIES) do
      begin
      id := PREFIX_PARTIES[p];
      if id = 'VT-QSO-PARTY' then
         begin
         (* "DX stations ... send signal report": nothing after it on the air. *)
         CheckEquals('', MessageOf(id, EntrantIn('DL', '')), id + ': a report only');
         end
      else
         begin
         CheckEquals(MACRO, MessageOf(id, EntrantIn('DL', '')), id + ': a DX entrant');
         CheckEquals(MACRO, MessageOf(id, EntrantIn('DL', 'DX')), id + ': MY STATE says DX');
         end;
      CheckTrue(Pos(MACRO, MessageOf(id, EntrantIn('K', 'PA'))) = 0, id + ': a US entrant has none');
      CheckEquals('599 DL', SentColumn(id, 'DL', ''), id + ': Cabrillo sent');
      CheckEquals('599 DL', SentColumn(id, 'DL', 'DX'), id + ': Cabrillo sent, MY STATE says DX');
      CheckEquals('599 E5', SentColumn(id, 'E5/s', ''), id + ': no CTY.DAT tail');
      CheckEquals('599 PA', SentColumn(id, 'K', 'PA'), id + ': a stated state');
      end;

   (* A sponsor that only says "country": as before, less the tail. *)
   CheckEquals('SV', MessageOf('IL-QSO-PARTY', EntrantIn('SV/a', '')), 'Illinois: the country');

   (* "DX stations send signal report and "DX"" (NEWE-2026-Rules.txt:10). *)
   CheckEquals('DX', MessageOf('NEWEQP', EntrantIn('DL', '')), 'New England: DX');
   CheckEquals('state or number', MessageOf('NEWEQP', EntrantIn('K', 'KS')), 'New England: a US entrant');
end;

(* 'G' IS ENGLAND FROM A G3 CALL AND GEORGIA IN THE STATE FILES. An imported
  English contact was given Georgia as its multiplier. *)
procedure TDXStationExchangeTests.Test_AnImportedPrefixIsNoState;
var
   engine: TQSOPartyEngine;
   h: TContestHandle;
   party: TContestBase;
   p: integer;
   id: string;

   function Tag(const aName, aValue: string): string;
   begin
      Result := '<' + aName + ':' + IntToStr(Length(aValue)) + '>' + aValue + ' ';
   end;

   (* The multiplier the import gives, upper case. *)
   function MultOf(const aCall, aTags: string): string;
   var
      rx: ContestExchange;
   begin
      rx.Clear;
      rx.ceContest := h;
      CheckTrue(ParseADIFRecord(Tag('CALL', aCall) + Tag('BAND', '20m') +
                   Tag('MODE', 'CW') + Tag('QSO_DATE', '20261105') +
                   Tag('TIME_ON', '120000') + Tag('RST_SENT', '599') +
                   Tag('RST_RCVD', '599') + Tag('CONTEST_ID', party.ADIFContestId) +
                   aTags + '<EOR>', rx), id + ': parsed');
      Result := UpperCase(string(rx.DomMultQTH));
      if Result = '' then
         begin
         CheckEquals('', string(rx.DomesticQTH), id + ': nor a domestic QTH');
         end;
   end;

begin
   BeginTest('Test_AnImportedPrefixIsNoState');
   for p := Low(PREFIX_PARTIES) to High(PREFIX_PARTIES) do
      begin
      id := PREFIX_PARTIES[p];
      h := PartyHandle(id);
      engine := TQSOPartyEngine.Create(h);
      try
         engine.Activate(True);
         party := ContestIdentity(h);
         CheckEquals('', MultOf('G3ABC', Tag('SRX_STRING', '599 G')), id + ': G from England');
         CheckEquals('', MultOf('G3ABC', Tag('QTH', 'G') + Tag('SRX_STRING', '599 G')),
                     id + ': and in the QTH field');
         CheckEquals('GA', MultOf('W1AW/4', Tag('SRX_STRING', '599 GA')), id + ': GA from a US call');
         CheckEquals('GA', MultOf('KP4AA', Tag('SRX_STRING', '599 GA')),
                     id + ': a Puerto Rico call in Georgia sends GA');
      finally
         engine.Free;
      end;
      end;
end;

(* AND IT IS EXPORTED WITH NO STATE. The party looked the logged 'G' up again,
  found Georgia, and gave the English station the HOST's state. The whole ADIF
  record is read, for a contact typed or logged as 'G' and for one imported with
  <QTH:G><SRX_STRING:599 G>, in every state party. *)
procedure TDXStationExchangeTests.Test_AnEnglishContactIsExportedWithNoState;
const
   NO_TAGS: array[0..3] of string = ('<STATE:', '<CNTY:', '<APP_TR4W_NONCOMPLIANT_STATE:',
                                     '<APP_TR4W_NONCOMPLIANT_CNTY:');
var
   h: TContestHandle;
   party: TContestBase;
   engine: TQSOPartyEngine;
   rx: ContestExchange;
   exported: string;
   parties: integer;

   function Tag(const aName, aValue: string): string;
   begin
      Result := '<' + aName + ':' + IntToStr(Length(aValue)) + '>' + aValue + ' ';
   end;

   procedure CheckExport(const aWhat: string);
   var
      text: string;
      name: string;
   begin
      text := UpperCase(EmitADIFContact(rx, NotCapturedMyFacts, '',
                                        @EmitContestSpecificTailForExport, ActiveContest(h)));
      CheckTrue(Pos('<CALL:5>G3ABC', text) > 0, ContestId(h) + ': exported, ' + aWhat);
      for name in NO_TAGS do
         begin
         CheckEquals(0, Pos(name, text), ContestId(h) + ': no ' + name + ' ' + aWhat + ': ' + text);
         end;
   end;

begin
   BeginTest('Test_AnEnglishContactIsExportedWithNoState');
   parties := 0;
   for h in KnownContests do
      begin
      if (ContestClassFor(h) = nil) or (not ContestIdentity(h).IsUSQSOParty) then
         begin
         Continue;
         end;
      Inc(parties);
      party := ContestIdentity(h);
      engine := TQSOPartyEngine.Create(h);
      try
         engine.Activate(True);

         rx.Clear;
         rx.ceContest := h;
         CheckTrue(ParseADIFRecord(Tag('CALL', 'G3ABC') + Tag('BAND', '20m') +
                      Tag('MODE', 'CW') + Tag('QSO_DATE', '20261105') +
                      Tag('TIME_ON', '120000') + Tag('RST_SENT', '599') +
                      Tag('RST_RCVD', '599') + Tag('CONTEST_ID', party.ADIFContestId) +
                      Tag('QTH', 'G') + Tag('SRX_STRING', '599 G') + '<EOR>', rx),
                   ContestId(h) + ': parsed');
         CheckExport('imported');

         rx.DomesticQTH := '';
         rx.DomMultQTH := '';
         rx.QTHString := 'G';
         rx.ExchString := '599 G';
         CheckExport('typed');

         (* A US STATE GIVEN ONLY IN SRX_STRING IS EXPORTED. It counted in the log
            and the record went out with no STATE. Florida stands for them. *)
         if ContestId(h) = 'FLORIDA QSO PARTY' then
            begin
            rx.Clear;
            rx.ceContest := h;
            CheckTrue(ParseADIFRecord(Tag('CALL', 'W1AW/4') + Tag('BAND', '20m') +
                         Tag('MODE', 'CW') + Tag('QSO_DATE', '20261105') +
                         Tag('TIME_ON', '120000') + Tag('RST_SENT', '599') +
                         Tag('RST_RCVD', '599') + Tag('CONTEST_ID', party.ADIFContestId) +
                         Tag('SRX_STRING', '599 GA') + '<EOR>', rx), 'Georgia: parsed');
            exported := UpperCase(EmitADIFContact(rx, NotCapturedMyFacts, '',
                                     @EmitContestSpecificTailForExport, ActiveContest(h)));
            CheckTrue(Pos('<STATE:2>GA', exported) > 0, 'Georgia out of SRX_STRING: ' + exported);
            CheckTrue(Pos('<DXCC:3>291', exported) > 0, 'with its country');
            CheckEquals('GA', string(rx.QTHString), 'stored as typed entry stores it');

            (* AND A COUNTY, which went out with a state and no CNTY. *)
            rx.Clear;
            rx.ceContest := h;
            CheckTrue(ParseADIFRecord(Tag('CALL', 'W4ABC') + Tag('BAND', '20m') +
                         Tag('MODE', 'CW') + Tag('QSO_DATE', '20261105') +
                         Tag('TIME_ON', '120000') + Tag('RST_SENT', '599') +
                         Tag('RST_RCVD', '599') + Tag('CONTEST_ID', party.ADIFContestId) +
                         Tag('SRX_STRING', '599 PIN') + '<EOR>', rx), 'a county: parsed');
            exported := UpperCase(EmitADIFContact(rx, NotCapturedMyFacts, '',
                                     @EmitContestSpecificTailForExport, ActiveContest(h)));
            CheckTrue(Pos('<STATE:2>FL', exported) > 0, 'a county out of SRX_STRING: ' + exported);
            CheckTrue(Pos('<CNTY:11>FL,PINELLAS', exported) > 0, 'and its CNTY: ' + exported);
            end;
      finally
         engine.Free;
      end;
      end;
   CheckTrue(parties > 40, 'the parties were walked');
end;

(* ISSUE 557. A party with no default exchange keyed nothing, and its log kept
  the received exchange as the sent one: Texas in state; Idaho, Pennsylvania and
  Virginia everywhere. EVERY STATE QSO PARTY, inside its state, outside it and
  from DX, has one that holds our own location. *)
procedure TDXStationExchangeTests.Test_EveryPartyHasADefaultExchange;

   (* What {EXCHANGE} stands for: the contest's own statement. *)
   function Stated(aParty: TContestBase; const aStation: TStationContext): string;
   var
      my: TMyStationExchange;
      probe: ContestExchange;
      sent: TSentExchange;
   begin
      my := Default(TMyStationExchange);
      my.MyState := aStation.MyState;
      my.MyName := 'TOM';
      probe := Default(ContestExchange);
      probe.Mode := CW;
      probe.RSTSent := 599;
      probe.NumberSent := 1;
      sent := aParty.SentExchange('NY4I', my, probe);
      try
         Result := ' ' + sent.MessageText('5NN');
      finally
         sent.Free;
      end;
   end;

   (* The three places FoundContest and LogCfg take it from, in their order. *)
   function MessageOf(aHandle: TContestHandle; const aStation: TStationContext): string;
   var
      party: TContestBase;
      writers: TNotingWriters;
      session: TSessionDefaults;
   begin
      party := Make(aHandle, aStation);
      writers := TNotingWriters.Create;
      session := TSessionDefaults.Create;
      try
         ContestSetUpDefaultExchangeMessages(party, writers);
         Result := writers.Text;
         if Result = 'state or number' then
            begin
            Result := ' 5NN ' + aStation.MyState;
            end;
         if Result = 'name' then
            begin
            Result := ' TOM ' + aStation.MyState;
            end;
         if Result = '' then
            begin
            party.DescribeSession(aStation, session);
            Result := session.CQExchangeCW;
            end;
         if Result = '' then
            begin
            Result := party.CQExchangeDefault(aStation);
            end;
         if Result = EXCHANGE_MESSAGE then
            begin
            Result := Stated(party, aStation);
            end;
      finally
         session.Free;
         writers.Free;
         party.Free;
      end;
   end;

   function Inside(const aCounty: string): TStationContext;
   begin
      Result := EntrantIn('K', aCounty);
      Result.InHostState := True;
   end;

const
   (* Each sponsor says the report and DX (issue 540): BC-QSO-PARTY-Rules.txt:126,
      CO-QSO-PARTY-Rules.txt:33, Indiana :67, Missouri :50, New York .md:61, North
      Carolina :83. *)
   REPORT_AND_DX: array[0..5] of string = ('BCQP', 'COLORADO QSO PARTY', 'IN QSO PARTY',
                                           'MISSOURI QSO PARTY', 'NY-QSO-PARTY', 'NC QSO PARTY');
var
   handle: TContestHandle;
   parties: integer;
   id: string;
begin
   BeginTest('Test_EveryPartyHasADefaultExchange');
   parties := 0;
   for handle in KnownContests do
      begin
      if (ContestClassFor(handle) = nil) or
         (not ContestIdentity(handle).IsUSQSOParty) then
         begin
         Continue;
         end;
      Inc(parties);
      CheckTrue(Pos(' ADA', MessageOf(handle, Inside('ADA'))) > 0,
                ContestId(handle) + ': in state, our county');
      CheckTrue(Pos(' ZQ', MessageOf(handle, EntrantIn('K', 'ZQ'))) > 0,
                ContestId(handle) + ': out of state, our state');
      CheckTrue(Trim(MessageOf(handle, EntrantIn('DL', ''))) <> '',
                ContestId(handle) + ': from DX, something');
      end;
   CheckTrue(parties > 40, 'the parties were walked');

   CheckEquals(' # ACC', MessageOf(PartyHandle('VAQP'), Inside('ACC')), 'Virginia: number and county');
   CheckEquals(' # KS', MessageOf(PartyHandle('VAQP'), EntrantIn('K', 'KS')), 'Virginia: a state');
   CheckEquals(' # DX', MessageOf(PartyHandle('VAQP'), EntrantIn('DL', '')), 'Virginia: DX');
   CheckEquals(' # ADA', MessageOf(PartyHandle('PA QSO PARTY'), Inside('ADA')), 'Pennsylvania: number and county');
   CheckEquals(' # WCF', MessageOf(PartyHandle('PA QSO PARTY'), EntrantIn('K', 'WCF')), 'Pennsylvania: a section');
   CheckEquals(' # DX', MessageOf(PartyHandle('PA QSO PARTY'), EntrantIn('DL', '')), 'Pennsylvania: DX');
   CheckEquals(' 5NN ADA', MessageOf(PartyHandle('IDAHO QSO PARTY'), Inside('ADA')), 'Idaho: a county');
   CheckEquals(' 5NN KS', MessageOf(PartyHandle('IDAHO QSO PARTY'), EntrantIn('K', 'KS')), 'Idaho: a state');
   (* Each of these keyed a serial number for a DX entrant until issue 577. *)
   CheckEquals(' 5NN DX', MessageOf(PartyHandle('MICHIGAN QSO PARTY'), EntrantIn('DL', '')), 'Michigan: DX');
   CheckEquals(' 5NN DX', MessageOf(PartyHandle('OHIO QSO PARTY'), EntrantIn('DL', '')), 'Ohio: DX');
   CheckEquals(' 5NN DX', MessageOf(PartyHandle('7QP'), EntrantIn('DL', '')), '7QP: DX');
   for id in REPORT_AND_DX do
      begin
      CheckEquals(' 5NN DX', MessageOf(PartyHandle(id), EntrantIn('DL', '')), id + ': DX');
      end;
   CheckEquals(' 5NN DL', MessageOf(PartyHandle('TENNESSEE QSO PARTY'), EntrantIn('DL', '')), 'Tennessee: the country');
   CheckEquals(' DX', MessageOf(PartyHandle('WISCONSIN QSO PARTY'), EntrantIn('DL', '')), 'Wisconsin: DX and no report');
   CheckEquals(' KS', MessageOf(PartyHandle('WISCONSIN QSO PARTY'), EntrantIn('K', 'KS')), 'Wisconsin: a state');
end;

procedure TDXStationExchangeTests.Test_TheMacroKeysTheOwnPrefix;
var
   capture: TCaptureText;
   previous: TDigitalEngine;
   savedMode: ModeType;
   savedCountry: string;
   savedMessage: string;
   rx: ContestExchange;

   function Keyed(const aCountry, aText: string): string;
   begin
      Settings.My.DeriveCountry(aCountry);
      capture.Sent := '';
      SendCrypticCWString(ShortString(UTF8Encode(aText)));
      Result := capture.Sent;
   end;

begin
   BeginTest('Test_TheMacroKeysTheOwnPrefix');
   savedMode := ActiveMode;
   savedCountry := Settings.My.Country;
   savedMessage := Settings.Messages.CqExchangeCw;
   capture := TCaptureText.Create;
   previous := InstallDigitalEngine(capture);
   try
      ActiveMode := Digital;
      CheckEquals('5NN DL', Trim(Keyed('DL', '5NN {MY_DXCC_PREFIX}')), 'Germany');
      CheckEquals('KP4 KP4', Trim(Keyed('KP4', '{MY_DXCC_PREFIX} {my_dxcc_prefix}')), 'twice, in any case');
      CheckEquals('E5', Trim(Keyed('E5/s', '{MY_DXCC_PREFIX}')), 'the tail is not sent');
      CheckEquals('K', Trim(Keyed('K', '{MY_DXCC_PREFIX}')), 'a US station''s own message');
      CheckEquals('GM', Trim(Keyed('*GM/s', '{MY_DXCC_PREFIX}')), 'nor the CQ list''s star');

      (* The scoreboard's copy of what was sent is the contest's own statement
         (issue 577), whatever the message says. *)
      Settings.My.DeriveCountry('DL');
      Settings.Messages.CqExchangeCw := ' 5NN SOMETHING ELSE';
      rx.Clear;
      rx.ceContest := PartyHandle('OK-QSO-PARTY');
      CheckEquals(0, Pos('SOMETHING', BuildSentExchangeText(rx)), 'BuildSentExchangeText');
   finally
      InstallDigitalEngine(previous);
      capture.Free;
      ActiveMode := savedMode;
      Settings.My.DeriveCountry(savedCountry);
      Settings.Messages.CqExchangeCw := savedMessage;
   end;
end;

(* ISSUE 577: {EXCHANGE} keys what the contest states, and {MY_...} one value of ours. *)
procedure TDXStationExchangeTests.Test_577_TheExchangeWordKeysWhatTheContestStates;
var
   capture: TCaptureText;
   previous: TDigitalEngine;
   savedMode: ModeType;

   function Keyed(const aText: string): string;
   begin
      capture.Sent := '';
      SendCrypticCWString(ShortString(UTF8Encode(aText)));
      Result := Trim(capture.Sent);
   end;

   procedure State(const aCommand, aValue: string);
   begin
      CheckTrue(Settings.TryOverrideForContest(aCommand, aValue), aCommand);
   end;

begin
   BeginTest('Test_577_TheExchangeWordKeysWhatTheContestStates');
   savedMode := ActiveMode;
   capture := TCaptureText.Create;
   previous := InstallDigitalEngine(capture);
   SetUpSession(POTA, ['K', 'VE'], '');
   try
      ActiveMode := Digital;
      State('MY STATE', 'FL');
      State('MY SECTION', 'WCF');
      State('MY FD CLASS', '1D');
      CheckEquals('TU 599 FL', Keyed('TU {EXCHANGE}'), 'POTA: the report and the state');
      CheckEquals('599 FL 599 FL', Keyed('{exchange} {EXCHANGE}'), 'twice, in any case');
      CheckEquals('1D WCF FL', Keyed('{MY_CLASS} {MY_SECTION} {MY_STATE}'), 'one value each');
      State('MY SECTION', '');
      CheckEquals('', Keyed('{MY_SECTION}'), 'no value: nothing is sent for it');
   finally
      Settings.My.ClearContestOverride(sfState);
      Settings.My.ClearContestOverride(sfSection);
      Settings.My.ClearContestOverride(sfFdClass);
      RestoreSession;
      InstallDigitalEngine(previous);
      capture.Free;
      ActiveMode := savedMode;
   end;
end;

(* MN-QSO-PARTY-Rules.txt:51 -- "DX Stations: First name only. Section should be
   logged as DX." -- and :195, the Cabrillo template's ex2 -- "MN - 3 letter
   county abbrev., W/VE - 2 letter state/province, DX for non-W/VE". *)
procedure TDXStationExchangeTests.Test_MinnesotaLocationIsDX;
var
   engine: TQSOPartyEngine;
   h: TContestHandle;
   rx: ContestExchange;
   accepted: boolean;
   party: TContestBase;
   my: TMyStationExchange;
   ctx: TCabrilloQSOContext;
begin
   BeginTest('Test_MinnesotaLocationIsDX');
   h := PartyHandle('MINNESOTA QSO PARTY');
   engine := TQSOPartyEngine.Create(h);
   try
      engine.Activate(True);
      engine.Enter('DL1AAA', 'HANS', Band20, CW, eCW, accepted, rx);
      CheckTrue(accepted, 'a first name only: ' + string(ExchangeErrorMessage));
      CheckEquals('HANS       DX', Trim(PartyReceivedCabrilloColumn(h, rx)), 'received: the name and DX');
      engine.Enter('W1AW', 'BOB CT', Band20, CW, eCW, accepted, rx);
      CheckTrue(accepted, 'a state: ' + string(ExchangeErrorMessage));
      CheckEquals('BOB        CT', Trim(PartyReceivedCabrilloColumn(h, rx)), 'received: the state');
   finally
      engine.Free;
   end;

   party := Make(h, EntrantIn('DL', ''));
   try
      my := Default(TMyStationExchange);
      my.MyName := 'HANS';
      ctx := Default(TCabrilloQSOContext);
      rx := Default(ContestExchange);
      CheckEquals('HANS       DX', Trim(party.FormatCabrilloSentExchange(my, rx, ctx)),
                  'sent: a DX entrant with no MY STATE');
      my.MyState := 'TX';
      CheckEquals('HANS       TX', Trim(party.FormatCabrilloSentExchange(my, rx, ctx)), 'sent: a state');
   finally
      party.Free;
   end;
end;

(* VA-QSO-PARTY-Rules.txt:113 -- 'QTH (Virginia County or Independent City for
   VA stations; State, Province or "DX" for others).' *)
procedure TDXStationExchangeTests.Test_VirginiaDXEntrantSendsDX;
var
   party: TContestBase;
   my: TMyStationExchange;
   ctx: TCabrilloQSOContext;
   qso: ContestExchange;
begin
   BeginTest('Test_VirginiaDXEntrantSendsDX');
   party := Make(PartyHandle('VAQP'), EntrantIn('DL', ''));
   try
      my := Default(TMyStationExchange);
      ctx := Default(TCabrilloQSOContext);
      qso := Default(ContestExchange);
      qso.NumberSent := 12;
      CheckEquals('12   DX', Trim(party.FormatCabrilloSentExchange(my, qso, ctx)), 'Cabrillo');
      CheckTrue(Pos('DX', party.FormatADIFSentExchange(my, qso)) > 0, 'ADIF STX_STRING');
      my.MyState := 'KS';
      CheckEquals('12   KS', Trim(party.FormatCabrilloSentExchange(my, qso, ctx)), 'a state');
   finally
      party.Free;
   end;
end;

procedure TDXStationExchangeTests.RunAllTests;
begin
   Test_TheRulesAreTheSponsors;
   Test_NoDXRuleWithAFormatThatDropsTheWord;
   Test_ACountryPrefixIsJudgedByTheTable;
   Test_PrefixPartiesStoreThePrefix;
   Test_CountryPartiesKeepDXAsLogged;
   Test_AnImportedDXIsTakenAndExportsThePrefix;
   Test_CaliforniaInState;
   Test_VirginiaInStateTakesDXOrNothing;
   Test_ADXEntrantsMessagesSendThePrefix;
   Test_EveryPartyHasADefaultExchange;
   Test_AnImportedPrefixIsNoState;
   Test_AnEnglishContactIsExportedWithNoState;
   Test_TheMacroKeysTheOwnPrefix;
   Test_577_TheExchangeWordKeysWhatTheContestStates;
   Test_MinnesotaLocationIsDX;
   Test_VirginiaDXEntrantSendsDX;
end;

end.
