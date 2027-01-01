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

(* POTA AS A CONTEST CLASS -- design Q6, ruled by NY4I 2026-10-13.

  WHAT THE MATRIX CANNOT SEE. The contest matrix's POTA record proves the
  move left set-up, scoring and export unchanged, but its synthetic QSOs
  carry no park: their QTH is a state, their exchange empty. So the three
  branches that only a park, a state or a grid in the EXCHANGE reach -- and
  the two leaves lifted for them -- are pinned here, each against the line
  of PostUnit, MainUnit or FCONTEST it was moved from:

    * the class, on the base, stating its row and writing no CONTEST_ID;
    * one point a contact, every mode;
    * the set-up FoundContest's arm wrote, value for value, and the operator
      name set asked for;
    * the ADIF activation block, in the order the tail wrote it, for a park,
      a state, a grid and nothing; the park tags; the SRX_STRING;
    * the ADIF import, for POTA_REF, SIG/SIG_INFO, a state and none;
    * the park tools offered by POTA alone;
    * uPOTAReference.LooksLikeAState and uGridShape.LooksLikeGridSquare.

  IsValidPOTAPark and ResolvePOTAParkFromADIF keep their own tests in
  uTestRegexValidators, which moved with them. *)
unit uTestContestPOTA;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TContestPOTATests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure LoadParkFixture;
      procedure Test_POTAIsAClassOnTheBase;
      procedure Test_POTAScoresOnePointEveryMode;
      procedure Test_POTASessionIsFoundContestsArm;
      procedure Test_POTAExportsItsActivation;
      procedure Test_TheTypedExchangeSurvivesAnImport;
      procedure Test_POTAWorkedStationDXCCIsItsCallsigns;
      procedure Test_POTAMyDXCCAndStateComeFromMyPark;
      procedure Test_AnActivationFromSeveralParks;
      procedure Test_TheStateOfAnActivation;
      procedure Test_AParkNotInTheStateIsRefused;
      procedure Test_ParksInASpotComment;
      procedure Test_OnlyPOTARecordsTheParksAStationIsIn;
      procedure Test_OnlyPOTAAddsADetailToItsLogName;
      procedure Test_POTAPrefixDXCC;
      procedure Test_TheBaseExchangeBlockIsTheSRXString;
      procedure Test_POTAImportsAParkOrAState;
      procedure Test_OnlyPOTAOffersTheParkTools;
      procedure Test_AParkDoesNotReplaceAStateCorrectedByHand;
      procedure Test_OnlyPOTAEditsTheWorkedState;
      procedure Test_TheParksSettleTheState;
      procedure Test_ACorrectedExchangeGivesTheStateANewContactGets;
      procedure Test_AnEditedStateTakesTheQTHThatRepeatedIt;
      procedure Test_LooksLikeAState;
      procedure Test_LooksLikeGridSquare;
      (* Pointer audit 5.6 (2026-11-05): the startup load's parsed list is
        handed over as a TStringList, where it was an LPARAM. Written against
        the LPARAM shape first. *)
      procedure Test_ApplyLoadedParksTakesTheParsedList;
   end;

implementation

uses
   LogDupe,         (* ClearContestExchange *)
   MainUnit,        (* ParseADIFRecord -- the file import's own reader *)
   uAppStrings,     (* SParkNotInState -- the refusal's exact words *)
   SysUtils,
   VC,
   uContestBase,
   uContestRegistry,
   uADIF,
   uPOTAReference,
   uGridShape,
   uPOTAParks,
   uPOTAActivation,
   uReceivedParks,
   uQsoMyFacts,
   Classes,
   uTestContestObjects,
   LogStuff,             (* ExchangeErrorMessage *)
   PostUnit,             (* Contest *)
   uEditedExchange,
   uTestEngineEntry,     (* SetUpSession, Enter, RestoreSession *)
   (* IdentitiesToWalk, IsLegacyContest, HandleOf, ContestWho -- the two
      every-contest invariants walk the registry (issue #135). *)
   uTestRegisteredContests;

(* A QSO WITH THE FIELDS THE POTA RULES READ, everything else zero. *)
function POTAQso(const aQTH, aExch: string): ContestExchange;
begin
   Result.Clear;
   Result.ceContest := ContestHandleOf(POTA);
   Result.Band := Band20;
   Result.Mode := CW;
   Result.RSTReceived := 599;
   Result.QTHString := ShortString(aQTH);
   Result.ExchString := ShortString(aExch);
end;

(* THE SAME, WORKED FROM aCall, which CTY.DAT put in the entity aCountryID
   (the primary prefix: 'K', 'VE', 'DL', '*GM/s') -- the one thing the
   worked station's DXCC is read from (Q62). *)
function POTAQsoFrom(const aCall, aCountryID, aQTH, aExch: string): ContestExchange;
begin
   Result := POTAQso(aQTH, aExch);
   Result.Callsign := ShortString(aCall);
   Result.QTH.CountryID := ShortString(aCountryID);
end;

(* THE PARK LIST OUR PARK IS LOOKED UP IN, in the real file's shape
   (all_parks_ext.csv: entityId is POTA's own ADIF DXCC code, locationDesc the
   subdivision or subdivisions). It REPLACES whatever list is loaded, so a
   developer's downloaded list cannot change an answer here. *)
procedure TContestPOTATests.LoadParkFixture;
var
   csv: TStringList;
   path: string;
begin
   path := IncludeTrailingPathDelimiter(GetTempDir) + 'tr4w-pota-park-fixture-' + IntToStr(GetProcessID) + '.csv';
   csv := TStringList.Create;
   try
      csv.Add('"reference","name","active","entityId","locationDesc","latitude","longitude","grid"');
      csv.Add('"US-0663","A Georgia Park","1","291","US-GA","33.0","-84.0","EM83aa"');
      csv.Add('"US-0002","An Alaska Park","1","6","US-AK","59.0","-156.4","BO19sc"');
      csv.Add('"US-0100","A Hawaii Park","1","110","US-HI","19.5","-155.5","BL19aa"');
      csv.Add('"US-0015","A Park In Three States","1","291","US-DC,US-MD,US-WV","39.6","-77.8","FM19co"');
      csv.Add('"CA-0001","A British Columbia Park","1","1","CA-BC","49.1","-123.1","CN89jc"');
      csv.Add('"GB-0349","An English Park","1","223","GB-ENG","50.5","-3.7","IO80cn"');
      csv.Add('"VE-0001","A Row Without An Entity","1","","","","",""');
      csv.Add('"US-0664","A Second Georgia Park","1","291","US-GA","33.1","-84.1","EM83ab"');
      csv.Add('"US-0700","A Florida Park","1","291","US-FL","28.0","-82.0","EL88aa"');
      csv.Add('"US-4562","Pacific Crest Trail","1","291","US-CA,US-OR,US-WA","41.8","-121.8","CN91cx"');
      csv.Add('"US-1100","A California Park","1","291","US-CA","37.0","-122.0","CM97aa"');
      csv.SaveToFile(path);
   finally
      csv.Free;
      end;
   CheckEquals(11, LoadPOTAParks(path), 'the park fixture loads');
   DeleteFile(path);
end;

(* OUR SIDE, WITH ONLY MY PARK SET. *)
function MyPark(const aPark: string): TMyStationExchange;
begin
   Result.MyState := '';
   Result.MyGrid := '';
   Result.MyName := '';
   Result.MyZone := '';
   Result.MyFDClass := '';
   Result.MySection := '';
   Result.MyCheck := '';
   Result.MyPrec := '';
   Result.MyFOCNumber := '';
   Result.MyPostalCode := '';
   Result.MyPark := aPark;
   Result.MyStatedState := '';
end;

function ExchangeBlock(const aMy: TMyStationExchange;
                       const aQso: ContestExchange): string;
begin
   Result := ContestIdentity(POTA).EmitADIFExchangeFields(aMy, aQso, True);
end;

procedure TContestPOTATests.Test_POTAIsAClassOnTheBase;
var
   obj: TContestBase;
begin
   BeginTest('Test_POTAIsAClassOnTheBase');
   CheckTrue(ContestClassFor(POTA) <> nil, 'POTA has a registered class');
   obj := Make(POTA);
   try
      CheckEquals('TContestPOTA', obj.ClassName, 'the POTA class');
      CheckTrue(obj.ClassParent = TContestBase, 'sits on TContestBase directly');
      CheckEquals('Parks on the Air(r) Logging', obj.DisplayName, 'display name: the friendly name');
      CheckEquals('POTA', obj.CabrilloName, 'Cabrillo name: the enum spelling');
      CheckEquals('POTA', obj.ADIFContestId, 'ADIF id: the enum spelling');
      CheckFalse(obj.WritesADIFContestId, 'an activation writes no CONTEST_ID');
      CheckTrue(obj.IsActive, 'active');
      CheckFalse(obj.IsUSQSOParty, 'P 0');
      CheckEquals(Ord(RSTAndPOTAPark), Ord(obj.ExchangeKind), 'the POTA exchange shape');
   finally
      obj.Free;
      end;
end;

(* The legacy LOGSTUFF OnePointPerQSO arm (deleted at M10 S3):
   `RXData.QSOPoints := 1`, whatever the mode. *)
procedure TContestPOTATests.Test_POTAScoresOnePointEveryMode;
var
   obj: TContestBase;
   qso: ContestExchange;
   m: ModeType;
begin
   BeginTest('Test_POTAScoresOnePointEveryMode');
   obj := Make(POTA);
   try
      for m := CW to FM do
         begin
         qso := POTAQso('US-1234', '');
         qso.Mode := m;
         qso.QSOPoints := 99;
         obj.ScoreQSO(qso);
         CheckEquals(1, qso.QSOPoints, 'one point, mode ' + IntToStr(Ord(m)));
         end;
   finally
      obj.Free;
      end;
end;

(* FCONTEST.FoundContest's POTA arm, value for value. *)
procedure TContestPOTATests.Test_POTASessionIsFoundContestsArm;
var
   obj: TContestBase;
   session: TSessionDefaults;
   memory: TSessionMemory;
begin
   BeginTest('Test_POTASessionIsFoundContestsArm');
   obj := Make(POTA);
   session := TSessionDefaults.Create;
   try
      obj.DescribeSession(NoStation, session);
      CheckTrue(session.IsStated(svAllowDupeQSOs) and session.AllowDupeQSOs, 'dupes allowed');
      CheckTrue(session.IsStated(svAutoDupeEnableCQ) and not session.AutoDupeEnableCQ,
                'auto-dupe off running');
      CheckTrue(session.IsStated(svAutoDupeEnableSAndP) and not session.AutoDupeEnableSAndP,
                'auto-dupe off searching');
      CheckEquals('POTA', session.ContestName, 'the session name');
      CheckTrue(session.IsStated(svWARCEnabled) and session.WARCEnabled, 'WARC on');
      CheckEquals('73 \ EE', session.QSLCW, 'the QSL message');
      CheckTrue(session.IsStated(svOperatorNameSet), 'the operator name set asked for');
      CheckFalse(session.IsStated(svExchange), 'no exchange stated -- the row''s stands');

      CheckEquals(2, session.MemoryCount, 'two CQ memories');
      memory := session.Memory(0);
      CheckTrue((memory.Bank = smbCQ) and (memory.Mode = CW) and (memory.Key = smkF1),
                'F1 first');
      CheckEquals('CQ^POTA \ \ ', memory.Text, 'CQ F1');
      memory := session.Memory(1);
      CheckTrue((memory.Bank = smbCQ) and (memory.Mode = CW) and (memory.Key = smkF2),
                'then F2');
      CheckEquals('CQ^POTA CQ^POTA \ \ FD', memory.Text, 'CQ F2');
   finally
      session.Free;
      obj.Free;
      end;
end;

(* EXPORT, IMPORT, EXPORT: the second is the first (issue 593). The import took the
   report off the SRX_STRING, so what was typed changed on the way round. *)
procedure TContestPOTATests.Test_TheTypedExchangeSurvivesAnImport;
const
   TYPED: array[0..5] of string = ('599 us1234 nice view', '599 us1234', 'us1234 nice view',
                                   '599', '599 599 us1234', 'US-1234');
var
   sent: string;
   rx: ContestExchange;
   i: integer;
begin
   BeginTest('Test_TheTypedExchangeSurvivesAnImport');
   LoadParkFixture;
   for i := 0 to High(TYPED) do
      begin
      sent := ExchangeBlock(MyPark('US-0663'), POTAQso('US-1234', TYPED[i]));
      rx := Default(ContestExchange);
      ClearContestExchange(rx);
      rx.ceContest := ContestHandleOf(POTA);
      CheckTrue(MainUnit.ParseADIFRecord('<CALL:5>K1ABC <BAND:3>20m <MODE:2>CW ' +
                '<QSO_DATE:8>20261231 <TIME_ON:6>120000 <RST_SENT:3>599 <RST_RCVD:3>599 ' +
                sent + '<SIG:4>POTA <SIG_INFO:7>US-1234 <EOR>', rx), 'read: ' + TYPED[i]);
      CheckEquals(TYPED[i], string(rx.ExchString), 'the exchange as typed');
      CheckEquals('US-1234', ReceivedParkList(rx), 'and the park');
      CheckEquals(EmitADIFField('SRX_STRING', TYPED[i]),
                  EmitADIFField('SRX_STRING',
                     ContestIdentity(POTA).FormatADIFReceivedExchange(rx, True)),
                  'exported again');
      end;
end;

(* PostUnit's tail, as it wrote a POTA QSO: the activation, the SRX_STRING,
   then a state or a grid when the QTH is not a park. *)
procedure TContestPOTATests.Test_POTAExportsItsActivation;
var
   my: TMyStationExchange;
   activation: string;
begin
   BeginTest('Test_POTAExportsItsActivation');
   LoadParkFixture;
   my := MyPark('US-0663');
   (* OUR PARK IS IN GEORGIA (the fixture): MY_DXCC 291 and MY_STATE GA follow
      the park tags, Q62. *)
   activation := EmitADIFField('MY_SIG', 'POTA') +
                 EmitADIFField('MY_SIG_INFO', 'US-0663') +
                 EmitADIFField('MY_POTA_REF', 'US-0663') +
                 EmitADIFField('MY_DXCC', '291') +
                 EmitADIFField('MY_STATE', 'GA');

   (* A PARK WORKED, WITH WORDS OF HIS OWN: the SRX_STRING is all of it as typed
      (NY4I, 2026-12-31). The QSO here carries no country, so no DXCC. *)
   CheckEquals(activation + EmitADIFField('SRX_STRING', '599 us1234 nice view'),
               ExchangeBlock(my, POTAQso('US-1234', '599 us1234 nice view')),
               'a park: activation, then what was typed');

   (* NOTHING TYPED (WSJT-X, a file without an SRX_STRING): the park. *)
   CheckEquals(activation + EmitADIFField('SRX_STRING', 'US-1234'),
               ExchangeBlock(my, POTAQso('US-1234', '')),
               'a park and nothing typed: the park');

   (* A HUNTER WHO SENT A STATE -- DXCC from his callsign's country (Q62; it
      was the literal 291), STATE as sent. *)
   CheckEquals(activation + EmitADIFField('SRX_STRING', 'PA') +
               EmitADIFField('DXCC', '291') + EmitADIFField('STATE', 'PA'),
               ExchangeBlock(my, POTAQsoFrom('W3ABC', 'K', '', 'PA')),
               'a state: DXCC and STATE after it');

   (* A HUNTER WHO SENT A GRID. (Until M11 S9b this was asked of the
      session's exchange too, and a second case fed a session that carried no
      grid; POTA's session exchange cannot be anything else, so that case is
      gone with the argument.) *)
   CheckEquals(activation + EmitADIFField('SRX_STRING', 'FN31') +
               EmitADIFField('GRIDSQUARE', 'FN31'),
               ExchangeBlock(my, POTAQso('', 'FN31')),
               'a grid: GRIDSQUARE after it');

   (* NOTHING RECOGNISABLE: the exchange as typed, nothing after it. *)
   CheckEquals(activation + EmitADIFField('SRX_STRING', 'JOE'),
               ExchangeBlock(my, POTAQso('CT', 'JOE')),
               'neither: the typed exchange');

   (* NO MY PARK: MY_SIG alone, as the matrix's records show it. *)
   CheckEquals(EmitADIFField('MY_SIG', 'POTA'),
               ExchangeBlock(MyPark(''), POTAQso('CT', '')),
               'no park of our own, nothing received');

   (* THE RECEIVED EXCHANGE IGNORES THE RST FLAG. *)
   CheckEquals('US-1234', ContestIdentity(POTA).FormatADIFReceivedExchange(
               POTAQso('US-1234', ''), True), 'the park, never the RST');
   CheckEquals('PA', ContestIdentity(POTA).FormatADIFReceivedExchange(
               POTAQso('', 'PA'), True), 'else the exchange, never the RST');

   (* THE PARK TAGS -- PostUnit's location arm. *)
   CheckEquals(EmitADIFField('SIG', 'POTA') + EmitADIFField('SIG_INFO', 'US-1234') +
               EmitADIFField('POTA_REF', 'US-1234'),
               ContestIdentity(POTA).EmitADIFContestFields(POTAQso('US-1234', '')),
               'a park: SIG, SIG_INFO and POTA_REF');
   CheckEquals('', ContestIdentity(POTA).EmitADIFContestFields(POTAQso('CT', '')),
               'not a park: nothing');
end;

(* Q62, THE WORKED STATION'S HALF: DXCC IS THE CALLSIGN'S COUNTRY, NEVER THE
   SHAPE OF WHAT IT SENT. *)
procedure TContestPOTATests.Test_POTAWorkedStationDXCCIsItsCallsigns;
var
   my: TMyStationExchange;
   header: string;
begin
   BeginTest('Test_POTAWorkedStationDXCCIsItsCallsigns');
   my := MyPark('');
   header := EmitADIFField('MY_SIG', 'POTA');

   (* A CANADIAN HUNTER who sent a province: Canada (1), not the US (291) the
      old export wrote for anything that looked like a state. STATE stays ON. *)
   CheckEquals(header + EmitADIFField('SRX_STRING', 'ON') +
               EmitADIFField('DXCC', '1') + EmitADIFField('STATE', 'ON'),
               ExchangeBlock(my, POTAQsoFrom('VE3ABC', 'VE', '', 'ON')),
               'VE3ABC sending ON is DXCC 1');

   (* A US HUNTER: 291, as before. *)
   CheckEquals(header + EmitADIFField('SRX_STRING', 'PA') +
               EmitADIFField('DXCC', '291') + EmitADIFField('STATE', 'PA'),
               ExchangeBlock(my, POTAQsoFrom('W3ABC', 'K', '', 'PA')),
               'W3ABC sending PA is DXCC 291');

   (* PARK-TO-PARK: the hunter is in a park of his own, which used to get no
      DXCC at all. His country is his callsign's, here Germany (230). *)
   CheckEquals(header + EmitADIFField('SRX_STRING', 'DE-0123') +
               EmitADIFField('DXCC', '230'),
               ExchangeBlock(my, POTAQsoFrom('DL1ABC', 'DL', 'DE-0123', '')),
               'a park-to-park QSO: DXCC 230 from the call');

   (* ALASKA AND HAWAII ARE ENTITIES OF THEIR OWN IN CTY.DAT AND IN DXCC. *)
   CheckEquals(header + EmitADIFField('SRX_STRING', 'AK') +
               EmitADIFField('DXCC', '6') + EmitADIFField('STATE', 'AK'),
               ExchangeBlock(my, POTAQsoFrom('KL7ABC', 'KL', '', 'AK')),
               'KL7ABC is DXCC 6');

   (* A SUB-ENTITY'S STARRED ID (Shetland) IS THE DXCC ENTITY IT COUNTS FOR. *)
   CheckEquals(header + EmitADIFField('SRX_STRING', 'JOE') +
               EmitADIFField('DXCC', '279'),
               ExchangeBlock(my, POTAQsoFrom('GM3ABC', '*GM/s', 'CT', 'JOE')),
               'Shetland is Scotland, 279');

   (* NO COUNTRY, OR ONE THE TABLE DOES NOT KNOW: the tag is left out, never
      guessed. *)
   CheckEquals(header + EmitADIFField('SRX_STRING', 'JOE'),
               ExchangeBlock(my, POTAQsoFrom('XX1ABC', '', 'CT', 'JOE')),
               'no country: no DXCC');
   CheckEquals(header + EmitADIFField('SRX_STRING', 'JOE'),
               ExchangeBlock(my, POTAQsoFrom('XX1ABC', 'QQ9', 'CT', 'JOE')),
               'an entity not in the table: no DXCC');
end;

(* Q62, OUR HALF: MY_DXCC AND MY_STATE FROM OUR PARK, in the park list. *)
procedure TContestPOTATests.Test_POTAMyDXCCAndStateComeFromMyPark;

   function Mine(const aPark: string): string;
   begin
      Result := ExchangeBlock(MyPark(aPark), POTAQso('CT', ''));
   end;

   function Tags(const aPark, aDXCC, aState: string): string;
   begin
      Result := EmitADIFField('MY_SIG', 'POTA') +
                EmitADIFField('MY_SIG_INFO', aPark) +
                EmitADIFField('MY_POTA_REF', aPark) +
                EmitADIFField('MY_DXCC', aDXCC) +
                EmitADIFField('MY_STATE', aState);
   end;

begin
   BeginTest('Test_POTAMyDXCCAndStateComeFromMyPark');
   LoadParkFixture;

   (* A US PARK: the USA and its state. *)
   CheckEquals(Tags('US-0663', '291', 'GA'), Mine('US-0663'), 'a Georgia park');

   (* A CANADIAN PARK: Canada and its province. (The reference POTA gives
      Canada is CA-, not VE-.) *)
   CheckEquals(Tags('CA-0001', '1', 'BC'), Mine('CA-0001'), 'a British Columbia park');

   (* THE LIST'S ENTITY, NOT THE REFERENCE'S TWO LETTERS: US-0002 is Alaska. *)
   CheckEquals(Tags('US-0002', '6', 'AK'), Mine('US-0002'), 'an Alaska park is DXCC 6');
   CheckEquals(Tags('US-0100', '110', 'HI'), Mine('US-0100'), 'a Hawaii park is DXCC 110');

   (* A PARK IN SEVERAL STATES names no one state: MY_DXCC alone. *)
   CheckEquals(Tags('US-0015', '291', ''), Mine('US-0015'),
               'a three-state park: MY_DXCC, no MY_STATE');

   (* A COUNTRY ADIF HAS NO STATE LIST FOR: MY_DXCC alone. *)
   CheckEquals(Tags('GB-0349', '223', ''), Mine('GB-0349'),
               'an English park: MY_DXCC, no MY_STATE');

   (* A PARK THE LIST DOES NOT HOLD: its prefix names the entity (US is 291),
      the state is unknowable. *)
   CheckEquals(Tags('US-9999', '291', ''), Mine('US-9999'),
               'a US park not in the list: DXCC from its prefix, no state');
   (* A ROW WITH NO ENTITY IS NOT A KNOWN PARK; VE is Venezuela in POTA, and
      is not in the prefix table, so neither tag. *)
   CheckEquals(Tags('VE-0001', '', ''), Mine('VE-0001'), 'a row with no entity');
   (* A PREFIX THAT NAMES SEVERAL ENTITIES (GB is England, Scotland, Wales,
      Northern Ireland) or none: neither tag. *)
   CheckEquals(Tags('GB-9999', '', ''), Mine('GB-9999'), 'an ambiguous prefix');
   CheckEquals(Tags('QQ-9999', '', ''), Mine('QQ-9999'), 'an unknown prefix');
   CheckEquals(Tags('DE-9999', '230', ''), Mine('DE-9999'), 'a German park: DE is 230');
   CheckEquals(Tags('CA-9999', '1', ''), Mine('CA-9999'), 'a Canadian park: CA is 1');

   (* NO PARK OF OUR OWN: nothing to look up. *)
   CheckEquals(Tags('', '', ''), Mine(''), 'no MY PARK');
end;

(* AN ACTIVATION FROM SEVERAL PARKS (issue 397): MY PARK 'US-0663,US-0664'.
  STX_STRING is the report and the state, MY_POTA_REF is ADIF's
  POTARefList, MY_SIG_INFO is the text as typed, and MY_DXCC / MY_STATE are
  written only where the parks agree. *)
procedure TContestPOTATests.Test_AnActivationFromSeveralParks;
var
   contest: TContestBase;
   qso: ContestExchange;
   fields: TADIFFieldList;
   temps: TADIFRecordTemps;

   function Block(const aPark: string): string;
   begin
      Result := ExchangeBlock(MyPark(aPark), POTAQso('CT', ''));
   end;

   function Tags(const aSigInfo, aRef, aDXCC, aState: string): string;
   begin
      Result := EmitADIFField('MY_SIG', 'POTA') +
                EmitADIFField('MY_SIG_INFO', aSigInfo) +
                EmitADIFField('MY_POTA_REF', aRef) +
                EmitADIFField('MY_DXCC', aDXCC) +
                EmitADIFField('MY_STATE', aState);
   end;

begin
   BeginTest('Test_AnActivationFromSeveralParks');
   LoadParkFixture;
   contest := ContestIdentity(POTA);

   (* STX_STRING: the report and the state, as sent. The parks are in
      MY_SIG_INFO and MY_POTA_REF below (issue 577). *)
   CheckEquals('599 FL',
               contest.FormatADIFSentExchange(
                  MyStationExchangeWithState(MyPark('US-0663,US-0664'), 'FL'), POTAQso('CT', '')),
               'STX_STRING is the report and the state');
   (* What goes out on the air is the report and the state (issue 577). *)
   CheckEquals('5NN FL',
               contest.SentExchangeDisplayText('NY4I',
                  MyStationExchangeWithState(MyPark('US-0663,US-0664'), 'FL'), POTAQso('CT', '')),
               'the panel shows the report and the state');

   (* THE EXPORT: MY_POTA_REF is the list with no space; MY_SIG_INFO is as typed. *)
   CheckEquals(Tags('US-0663,US-0664', 'US-0663,US-0664', '291', 'GA'),
               Block('US-0663,US-0664'),
               'two Georgia parks: one DXCC, one state');
   CheckEquals(Tags('US-0663, US-0664', 'US-0663,US-0664', '291', 'GA'),
               Block('US-0663, US-0664'),
               'MY_SIG_INFO is the text as typed, MY_POTA_REF is the list form');

   (* PARKS THAT DISAGREE: the shared DXCC, no state; two countries, neither. *)
   CheckEquals(Tags('US-0663,US-0002', 'US-0663,US-0002', '', ''),
               Block('US-0663,US-0002'),
               'Georgia and Alaska are different DXCC entities: neither tag');
   CheckEquals(Tags('US-0663,US-0015', 'US-0663,US-0015', '291', ''),
               Block('US-0663,US-0015'),
               'Georgia and a three-state park: DXCC agrees, no state');
   CheckEquals(Tags('US-0663,CA-0001', 'US-0663,CA-0001', '', ''),
               Block('US-0663,CA-0001'),
               'USA and Canada: neither tag');
   CheckEquals(Tags('US-0663,US-0700', 'US-0663,US-0700', '291', ''),
               Block('US-0663,US-0700'),
               'Georgia and Florida: DXCC only');
   CheckEquals(Tags('US-0663,CA-9999', 'US-0663,CA-9999', '', ''),
               Block('US-0663,CA-9999'),
               'USA and an unlisted Canadian park: two entities, neither tag');
   (* A PARK THE LIST DOES NOT HOLD: its prefix gives the DXCC when it agrees,
      the state is unknowable. *)
   CheckEquals(Tags('US-0663,US-9999', 'US-0663,US-9999', '291', ''),
               Block('US-0663,US-9999'),
               'one known park and one unlisted US park: nobody stated the state');
   CheckEquals(Tags('US-9998,US-9999', 'US-9998,US-9999', '291', ''),
               Block('US-9998,US-9999'),
               'two unlisted US parks: DXCC 291, no state');
   CheckEquals(Tags('US-0663,QQ-9999', 'US-0663,QQ-9999', '', ''),
               Block('US-0663,QQ-9999'),
               'an unknown prefix: no DXCC');
   CheckEquals(Tags('US-0663,GB-9999', 'US-0663,GB-9999', '', ''),
               Block('US-0663,GB-9999'),
               'a known US park and an ambiguous prefix: neither tag');

   (* NOT A LIST OF PARKS (a stray comma): no MY_POTA_REF, as for any bad park. *)
   CheckEquals(EmitADIFField('MY_SIG', 'POTA') +
               EmitADIFField('MY_SIG_INFO', 'US-0663,') +
               EmitADIFField('SRX_STRING', ''),
               ExchangeBlock(MyPark('US-0663,'), POTAQso('CT', '')),
               'a stray comma is not a park list');

   (* THE IMPORT READS THE LIST BACK. *)
   InitContestExchangeForParse(qso);
   ParseADIFFieldsList('<CALL:4>W1AW <BAND:3>20m <MODE:2>CW <QSO_DATE:8>20261001 ' +
                       '<TIME_ON:4>1200 <MY_SIG:4>POTA <MY_POTA_REF:15>US-0663,US-0664 <EOR>',
                       fields);
   ApplyADIFFieldsToExchange(fields, qso, temps);
   CheckEquals('US-0663,US-0664', string(MyFactsFromADIF(temps).Park),
               'a multi-park MY_POTA_REF round-trips through the import');
end;

(* WHICH STATE THE ACTIVATION IS IN -- issue 400. MY_STATE and the location in
  MY_POTA_REF are one answer: the state the parks share, or the one the
  operator stated for this log. *)
procedure TContestPOTATests.Test_TheStateOfAnActivation;
var
   states: TPOTAParkArray;
   noneShared: boolean;
   session: TMyStationExchange;
   facts: TQsoMyFacts;
   got: TMyStationExchange;
   rec: ContestExchange;
   fields: TADIFFieldList;
   temps: TADIFRecordTemps;
   qso: ContestExchange;

   function Block(const aPark, aStated: string): string;
   var
      mine: TMyStationExchange;
   begin
      mine := MyPark(aPark);
      mine.MyStatedState := aStated;
      Result := ExchangeBlock(mine, POTAQso('CT', ''));
   end;

   function Tags(const aSigInfo, aRef, aDXCC, aState: string): string;
   begin
      Result := EmitADIFField('MY_SIG', 'POTA') +
                EmitADIFField('MY_SIG_INFO', aSigInfo) +
                EmitADIFField('MY_POTA_REF', aRef) +
                EmitADIFField('MY_DXCC', aDXCC) +
                EmitADIFField('MY_STATE', aState);
   end;

begin
   BeginTest('Test_TheStateOfAnActivation');
   LoadParkFixture;

   CheckEquals(Ord(psqChoose), Ord(ParkStateQuestion('US-4562', states, noneShared)), 'three states');
   CheckEquals(3, Length(states), 'all offered');
   CheckEquals(Ord(psqKnown), Ord(ParkStateQuestion('US-4562,US-1100', states, noneShared)),
               'the trail and a California park');
   CheckEquals('CA', states[0], 'are in California');
   CheckEquals(Ord(psqType), Ord(ParkStateQuestion('US-4562,US-0700', states, noneShared)),
               'the trail and a Florida park');
   CheckTrue(noneShared, 'have no state in common');
   CheckEquals(Ord(psqType), Ord(ParkStateQuestion('US-9999', states, noneShared)), 'not in the list');
   CheckFalse(noneShared, 'which is not the same thing');
   CheckEquals(Ord(psqType), Ord(ParkStateQuestion('US-1100,US-9999', states, noneShared)),
               'a California park and an unlisted one: the operator says');
   CheckEquals(0, Length(states), 'and California is not offered as the answer');
   CheckFalse(noneShared, 'the list does not say they are apart');
   CheckEquals(Ord(psqType), Ord(ParkStateQuestion('US-9999,US-1100', states, noneShared)),
               'in the other order too');
   CheckEquals(Ord(psqChoose), Ord(ParkStateQuestion('US-4562,US-9999', states, noneShared)),
               'the trail and an unlisted one: still a choice');
   CheckEquals(Ord(psqNone), Ord(ParkStateQuestion('GB-0349', states, noneShared)), 'England');
   CheckEquals(Ord(psqNone), Ord(ParkStateQuestion('', states, noneShared)), 'no park');

   (* NY4I's own example. *)
   CheckEquals(Tags('US-4562', 'US-4562@US-CA', '291', 'CA'), Block('US-4562', 'CA'),
               'the trail, in California');
   CheckEquals(Tags('US-4562,US-1100', 'US-4562@US-CA,US-1100', '291', 'CA'),
               Block('US-4562,US-1100', ''),
               'California is the only one possible; the one-state park is plain');
   CheckEquals(Tags('US-4562,US-1100', 'US-4562@US-CA,US-1100', '291', 'CA'),
               Block('US-4562,US-1100', 'FL'), 'whatever was stated');
   CheckEquals(Tags('US-4562', 'US-4562', '291', ''), Block('US-4562', ''),
               'nobody was asked: neither is written');
   CheckEquals(Tags('US-4562', 'US-4562', '291', ''), Block('US-4562', 'FL'),
               'the trail is not in Florida');
   CheckEquals(Tags('US-9999', 'US-9999', '291', 'GA'), Block('US-9999', 'ga'),
               'an unlisted park, and the state given for it');
   CheckEquals(Tags('US-1100,US-9999', 'US-1100,US-9999', '291', ''),
               Block('US-1100,US-9999', ''),
               'a listed and an unlisted park, nobody asked: no state is made up');
   CheckEquals(Tags('US-1100,US-9999', 'US-1100,US-9999', '291', 'CA'),
               Block('US-1100,US-9999', 'CA'), 'and the one stated is written');
   CheckEquals(Tags('US-4562,US-9999', 'US-4562@US-OR,US-9999', '291', 'OR'),
               Block('US-4562,US-9999', 'OR'), 'the trail beside an unlisted park');
   CheckEquals(Tags('US-0663,US-0700', 'US-0663,US-0700', '291', 'GA'),
               Block('US-0663,US-0700', 'GA'), 'no shared state: the one given');

   (* THE STATION'S USUAL STATE IS NOT A STATEMENT. A log made before issue 400
      recorded it with every QSO. *)
   session := MyPark('US-4562');
   facts := NotCapturedMyFacts;
   facts.Source := mfsLogged;
   facts.Park := 'US-4562';
   facts.State := 'OR';
   got := MyStationExchangeOfQSO(session, facts, False, szkCQZone);
   CheckEquals('', got.MyStatedState, 'an old log: nobody stated Oregon');
   session.MyStatedState := 'WA';
   got := MyStationExchangeOfQSO(session, facts, False, szkCQZone);
   CheckEquals('OR', got.MyStatedState, 'the QSO keeps the state it was made in');
   session.MyStatedState := '';
   facts.Source := mfsImported;
   got := MyStationExchangeOfQSO(session, facts, False, szkCQZone);
   CheckEquals('OR', got.MyStatedState, 'an imported QSO''s is its file''s');

   (* AND THE GENERIC EXPORT DOES NOT ADD IT where POTA wrote none. *)
   rec := POTAQso('CT', '');
   facts.Source := mfsLogged;
   facts.State := 'FL';
   facts.Country := 'K';
   CheckEquals(0, Pos('<MY_STATE', EmitADIFMyStationFields(rec, facts, Block('US-4562', ''))),
               'the station''s usual state is not written for POTA');

   (* OUR OWN FILE READ BACK. *)
   InitContestExchangeForParse(qso);
   ParseADIFFieldsList('<CALL:4>W1AW <MY_SIG:4>POTA <MY_POTA_REF:21>US-4562@US-CA,US-1100 <EOR>',
                       fields);
   ApplyADIFFieldsToExchange(fields, qso, temps);
   facts := MyFactsFromADIF(temps);
   CheckEquals('US-4562,US-1100', string(facts.Park), 'the parks');
   CheckEquals('CA', string(facts.State), 'and the state');
end;

(* THE PREFIX TABLE, EVERY ROW (numbers checked against the park list's
  entityId column and adifmt's DXCC_Entity_Code, 2026-12-02), and what must
  answer 0: a prefix naming several entities, an unlisted one, a malformed
  reference. *)
(* ISSUE 502, NY4I 2026-12-21: BLOCK. A chosen park that is not in the state
  the operator says he is in refuses OK in New Contest and Save in
  Preferences; both ask ParkStateConflict. NY4I's case: GA entered for a
  multi-state trail, then a Florida-only park added. *)
procedure TContestPOTATests.Test_AParkNotInTheStateIsRefused;

   function Refusal(const aPark, aIn, aState: string): string;
   begin
      Result := UnicodeFormat(SParkNotInState, [aPark, aIn, aState]);
   end;

begin
   BeginTest('Test_AParkNotInTheStateIsRefused');
   LoadParkFixture;

   (* One single-state park, in the state and not. *)
   CheckEquals('', ParkStateConflict('US-0700', 'FL'), 'a Florida park, in FL');
   CheckEquals('', ParkStateConflict('US-0700', ' fl '), 'as typed, any case and spacing');
   CheckEquals(Refusal('US-0700 A Florida Park', 'FL', 'GA'),
               ParkStateConflict('US-0700', 'GA'),
               'a Florida park, and GA: named, with where it is');

   (* A park in several states. *)
   CheckEquals('', ParkStateConflict('US-4562', 'OR'), 'the trail is in Oregon');
   CheckEquals(Refusal('US-4562 Pacific Crest Trail', 'CA, OR, WA', 'GA'),
               ParkStateConflict('US-4562', 'GA'),
               'the trail is not in Georgia: all its states are named');

   (* Two parks with no state in common: whichever state, one is refused. *)
   CheckEquals(Refusal('US-0700 A Florida Park', 'FL', 'GA'),
               ParkStateConflict('US-0663,US-0700', 'GA'),
               'Georgia and Florida parks, GA: the Florida one');
   CheckEquals(Refusal('US-0663 A Georgia Park', 'GA', 'FL'),
               ParkStateConflict('US-0663,US-0700', 'FL'),
               'and FL: the Georgia one');

   (* NY4I: THE PARK MAY HAVE BEEN ADDED BY MISTAKE. Asked of the parks as
     they stand, so taking it out clears the refusal. *)
   CheckEquals('', ParkStateConflict('US-0663', 'GA'),
               'the Florida park removed: GA is right again');

   (* The list cannot judge: never a refusal. *)
   CheckEquals('', ParkStateConflict('US-9999', 'GA'), 'a park not in the list');
   CheckEquals('', ParkStateConflict('US-9999,US-0700', 'FL'),
               'an unlisted park beside a Florida one, in FL');
   CheckEquals('', ParkStateConflict('GB-0349', 'GA'), 'an English park has no state here');

   (* Canada is judged too. *)
   CheckEquals('', ParkStateConflict('CA-0001', 'BC'), 'a British Columbia park, in BC');
   CheckEquals(Refusal('CA-0001 A British Columbia Park', 'BC', 'ON'),
               ParkStateConflict('CA-0001', 'ON'), 'and not in Ontario');

   (* Nothing to judge against. *)
   CheckEquals('', ParkStateConflict('US-0700', ''), 'no state entered');
   CheckEquals('', ParkStateConflict('US-0700', 'Pinellas'),
               'a county or other QTH is not a state code');
   CheckEquals('', ParkStateConflict('', 'GA'), 'no park');
end;

(* ISSUE 500: A CLICKED SPOT'S COMMENT NAMES THE PARKS, and the exchange takes
  them. The words that count, their order, and a reference cut short by the
  32 characters the spot keeps. *)
procedure TContestPOTATests.Test_ParksInASpotComment;

   function Parks(const aComment: string; aMayBeCut: boolean = False): string;
   var
      found: TPOTAParkArray;
      i: integer;
   begin
      found := POTAParksInComment(aComment, aMayBeCut);
      Result := '';
      for i := 0 to High(found) do
         begin
         if Result <> '' then
            begin
            Result := Result + ' ';
            end;
         Result := Result + found[i];
         end;
   end;

begin
   BeginTest('Test_ParksInASpotComment');
   CheckEquals('', Parks(''), 'no comment');
   CheckEquals('', Parks('<FT8> CQ POTA'), 'a comment with no park');
   CheckEquals('US-3014', Parks('<FT8> US-3014 Garner State P'), 'NY4I''s example');
   CheckEquals('US-0663 US-1234', Parks('US-0663 US-1234 2fer'), 'an n-fer, in order');
   CheckEquals('US-0663 US-1234', Parks('US-0663,US-1234'), 'a comma separates');
   CheckEquals('US-0663 US-1234', Parks('US-0663/US-1234'), 'and a slash');
   CheckEquals('US-12345', Parks('POTA us-12345 CW'), 'five digits, any case: upper case');
   CheckEquals('US-0663', Parks('US-0663 again US-0663'), 'each park once');
   CheckEquals('', Parks('XUS-1234 599 K-1234 US-123'), 'words that only look like parks');
   CheckEquals('CA-0001', Parks('CA-0001 BC'), 'a Canadian park');

   (* THE NOTES ARE FULL: the last word may be cut. *)
   CheckEquals('US-0663', Parks('US-0663 US-1234', True),
               'full notes ending in a reference: that one is left out');
   CheckEquals('US-0663 US-1234', Parks('US-0663 US-1234 ', True),
               'a separator after it: it was not cut');
   CheckEquals('US-0663 US-1234', Parks('US-0663 US-1234 St', True),
               'a cut word after it: only that word is lost');
   CheckEquals('US-0663 US-1234', Parks('US-0663 US-1234'),
               'not full: the last reference is whole');
end;

(* THE GATE ON ISSUE 500: tSetExchWindSpotParks fills the exchange only for a
  contest that records the parks the worked station is in (csvParks). Every
  registered contest is asked, so another contest's exchange is never given a
  spot's parks. A contest with no class is asked as the app asks it --
  ContestShowsSpecificValue with nil -- because its plain TContestBase raises. *)
procedure TContestPOTATests.Test_OnlyPOTARecordsTheParksAStationIsIn;
var
   identities: TContestIdentityList;
   k: integer;
   obj: TContestBase;
begin
   BeginTest('Test_OnlyPOTARecordsTheParksAStationIsIn');
   identities := IdentitiesToWalk;
   for k := 0 to High(identities) do
      begin
      if ContestClassFor(HandleOf(identities[k])) = nil then
         begin
         CheckFalse(ContestShowsSpecificValue(nil, csvParks),
                    ContestWho(identities[k]) + ': no class, no parks');
         Continue;
         end;
      obj := Make(HandleOf(identities[k]), NoStation);
      try
         CheckEquals(Ord(IsLegacyContest(identities[k], POTA)),
                     Ord(ContestShowsSpecificValue(obj, csvParks)),
                     ContestWho(identities[k]) + ': a spot''s parks go in its exchange');
      finally
         obj.Free;
         end;
      end;
end;

(* ISSUE 503: POTA PUTS THE PARKS BEING ACTIVATED IN ITS LOG'S NAME, every
  one, joined with '_'; a hunter (no park) adds nothing. The base adds nothing
  for any other contest: every registered contest is asked with a park list,
  and only POTA answers. A list that only a decision grows. *)
procedure TContestPOTATests.Test_OnlyPOTAAddsADetailToItsLogName;
var
   identities: TContestIdentityList;
   k: integer;
   obj: TContestBase;
   potaObj: TContestBase;
begin
   BeginTest('Test_OnlyPOTAAddsADetailToItsLogName');
   (* potaObj, not pota: Pascal is case-insensitive, and a variable named pota
      would hide the contest POTA below. *)
   potaObj := Make(ContestHandleOf(POTA), NoStation);
   try
      CheckEquals('US-3791', potaObj.LogNameDetail('US-3791'), 'one park');
      CheckEquals('US-3791_US-1880', potaObj.LogNameDetail('US-3791,US-1880'),
                  'NY4I''s two: all of them, joined with _');
      CheckEquals('US-0663_US-1234_US-5678', potaObj.LogNameDetail('US-0663,US-1234,US-5678'),
                  'a 3-fer');
      CheckEquals('US-3791', potaObj.LogNameDetail('us-3791'), 'upper case');
      CheckEquals('', potaObj.LogNameDetail(''), 'a hunter: nothing');
      CheckEquals('', potaObj.LogNameDetail('not a park'), 'what is no park list adds nothing');
   finally
      potaObj.Free;
   end;

   identities := IdentitiesToWalk;
   for k := 0 to High(identities) do
      begin
      obj := Make(HandleOf(identities[k]), NoStation);
      try
         CheckEquals(Ord(IsLegacyContest(identities[k], POTA)),
                     Ord(obj.LogNameDetail('US-3791') <> ''),
                     ContestWho(identities[k]) + ': adds to its log''s name');
      finally
         obj.Free;
         end;
      end;
end;

procedure TContestPOTATests.Test_POTAPrefixDXCC;

   procedure Pin(const aPrefix: string; aDXCC: integer);
   begin
      CheckEquals(aDXCC, POTAPrefixDXCC(aPrefix + '-0001'), aPrefix);
   end;

begin
   BeginTest('Test_POTAPrefixDXCC');
   Pin('AR', 100); Pin('AT', 206); Pin('AU', 150); Pin('BE', 209);
   Pin('BR', 108); Pin('CA', 1);   Pin('CH', 287); Pin('CZ', 503);
   Pin('DE', 230); Pin('DK', 221); Pin('FI', 224); Pin('HR', 497);
   Pin('HU', 239); Pin('IE', 245); Pin('JP', 339); Pin('KR', 137);
   Pin('MX', 50);  Pin('NL', 263); Pin('PL', 269); Pin('RO', 275);
   Pin('SE', 284); Pin('SI', 499); Pin('SK', 504); Pin('TH', 387);
   Pin('US', 291); Pin('ZA', 462);

   CheckEquals(291, POTAPrefixDXCC('us-12345'), 'lower case, five digits');
   CheckEquals(0, POTAPrefixDXCC('VE-0001'), 'VE is Venezuela in POTA: not in the table');
   CheckEquals(0, POTAPrefixDXCC('JA-0001'), 'JA is not a POTA prefix');
   CheckEquals(0, POTAPrefixDXCC('GB-0001'), 'GB spans four entities');
   CheckEquals(0, POTAPrefixDXCC('FR-0001'), 'FR spans several entities');
   CheckEquals(0, POTAPrefixDXCC('QQ-0001'), 'an unknown prefix');
   CheckEquals(0, POTAPrefixDXCC('US-12'), 'a malformed reference');
   CheckEquals(0, POTAPrefixDXCC(''), 'nothing');
end;

(* EVERY OTHER CONTEST'S BLOCK IS THE SRX_STRING THE TAIL ALWAYS WROTE --
   every identity the registry answers with, by-id contests included
   (issue #135). *)
procedure TContestPOTATests.Test_TheBaseExchangeBlockIsTheSRXString;
var
   identities: TContestIdentityList;
   k: integer;
   qso: ContestExchange;
   contest: TContestBase;
begin
   BeginTest('Test_TheBaseExchangeBlockIsTheSRXString');
   identities := IdentitiesToWalk;
   for k := 0 to High(identities) do
      begin
      contest := identities[k];
      if IsLegacyContest(contest, POTA) then
         begin
         Continue;
         end;
      qso := POTAQso('CT', '123');
      qso.ceContest := HandleOf(contest);
      CheckEquals(EmitADIFField('SRX_STRING', contest.FormatADIFReceivedExchange(qso, True)),
                  contest.EmitADIFExchangeFields(MyPark('US-0663'), qso, True),
                  ContestWho(contest) + ': the SRX_STRING alone');
      end;
end;

(* MainUnit.ApplyClasslessADIFImport's POTA arm. *)
procedure TContestPOTATests.Test_POTAImportsAParkOrAState;

   function Imported(const aPOTARef, aSIG, aSIGInfo, aState: string): ContestExchange;
   var
      t: TADIFRecordTemps;
   begin
      InitADIFRecordTemps(t);
      t.POTARef := aPOTARef;
      t.SIG := aSIG;
      t.SIG_Info := aSIGInfo;
      t.State := aState;
      InitContestExchangeForParse(Result);
      Result.ceContest := ContestHandleOf(POTA);
      Result.QTHString := 'KEPT';
      Result.DomesticQTH := 'KEPT';
      ContestIdentity(POTA).ApplyADIFImport(t, NeutralADIFImportSession, Result);
   end;

var
   x: ContestExchange;
begin
   BeginTest('Test_POTAImportsAParkOrAState');
   x := Imported('US-1234', 'POTA', 'US-9999', 'PA');
   CheckEquals('US-1234', string(x.QTHString), 'POTA_REF wins');
   CheckEquals('PA', string(x.DomesticQTH), 'and the STATE beside a park is kept');

   x := Imported('US-3791', '', '', 'AR');
   CheckEquals('US-3791', string(x.QTHString), 'a park with no @location');
   CheckEquals('AR', string(x.DomesticQTH), 'its state is the STATE field');

   x := Imported('US-1234', '', '', '');
   CheckEquals('KEPT', string(x.DomesticQTH), 'a park and no STATE: the domestic QTH is left');
   x := Imported('US-1234', '', '', 'XX');
   CheckEquals('KEPT', string(x.DomesticQTH), 'a park and no real state: the same');

   x := Imported('', 'POTA', 'US-5678', '');
   CheckEquals('US-5678', string(x.QTHString), 'SIG/SIG_INFO when SIG is POTA');

   x := Imported('', 'WWFF', 'US-5678', 'PA');
   CheckEquals('PA', string(x.QTHString), 'not a POTA SIG: the state');
   CheckEquals('PA', string(x.DomesticQTH), 'the state is the domestic QTH too');

   x := Imported('', '', '', 'XX');
   CheckEquals('KEPT', string(x.QTHString), 'neither: what the generic import gave');
   CheckEquals('KEPT', string(x.DomesticQTH), 'neither: the domestic QTH kept');
end;

(* ONLY POTA -- among every identity the registry answers with, by-id
   contests included (issue #135). *)
procedure TContestPOTATests.Test_OnlyPOTAOffersTheParkTools;
var
   identities: TContestIdentityList;
   k: integer;
   obj: TContestBase;
begin
   BeginTest('Test_OnlyPOTAOffersTheParkTools');
   identities := IdentitiesToWalk;
   for k := 0 to High(identities) do
      begin
      obj := Make(HandleOf(identities[k]), NoStation);
      try
         CheckEquals(Ord(IsLegacyContest(identities[k], POTA)), Ord(obj.OffersParkTools),
                     ContestWho(identities[k]) + ': the park tools');
      finally
         obj.Free;
         end;
      end;
end;

(* ONLY POTA lets the state be typed in Edit QSO: the box writes the domestic
   multiplier key, so a contest that counts states must not say yes. *)
(* ISSUE 571: an ADIF contact with a STATE and no park holds the state in the
   QTH too, and an edit of State/Prov left the old one there -- in the log's
   Park/QTH column and in the UDP message, beside the new state. *)
procedure TContestPOTATests.Test_AnEditedStateTakesTheQTHThatRepeatedIt;

   (* The QTH after the edit; the last two are the boxes as saved. *)
   function EditedQTH(const aOldQTH, aOldState, aQTHBox, aStateBox: string): string;
   var
      before: ContestExchange;
      after: ContestExchange;
   begin
      before := POTAQso(aOldQTH, '');
      before.DomesticQTH := ShortString(aOldState);
      after := before;
      SetReceivedQTHText(after, AnsiString(aQTHBox));
      after.DomesticQTH := ShortString(aStateBox);
      QTHFollowsEditedState(before, after);
      Result := string(ReceivedQTHText(after));
   end;

var
   temps: TADIFRecordTemps;
   session: TADIFImportSession;
   before: ContestExchange;
   after: ContestExchange;
begin
   BeginTest('Test_AnEditedStateTakesTheQTHThatRepeatedIt');

   temps := Default(TADIFRecordTemps);
   temps.State := 'CA';
   session := Default(TADIFImportSession);
   before := POTAQso('', '');
   ContestIdentity(POTA).ApplyADIFImport(temps, session, before);
   CheckEquals('CA', string(before.QTHString), 'the import: the QTH is the state');
   CheckEquals('CA', string(before.DomesticQTH), 'the import: and so is the state');
   after := before;
   after.DomesticQTH := 'OH';
   QTHFollowsEditedState(before, after);
   CheckEquals('OH', string(ReceivedQTHText(after)), 'imported with no park: the QTH follows');

   CheckEquals('OH', EditedQTH('CA', 'CA', 'CA', 'OH'), 'the state alone was edited');
   CheckEquals('', EditedQTH('CA', 'CA', 'CA', ''), 'the state was cleared');
   CheckEquals('CA', EditedQTH('CA', 'CA', 'CA', 'CA'), 'nothing was edited');
   CheckEquals('Dayton', EditedQTH('CA', 'CA', 'Dayton', 'OH'), 'the QTH was edited too');
   CheckEquals('', EditedQTH('CA', 'CA', '', 'OH'), 'the QTH was cleared too');
   CheckEquals('Fresno', EditedQTH('Fresno', 'CA', 'Fresno', 'OH'), 'a QTH of its own stands');
   CheckEquals('', EditedQTH('', '', '', 'OH'), 'no state and no QTH before: only the state');
   CheckEquals('US-0663', EditedQTH('US-0663', 'GA', 'US-0663', 'SC'), 'a park stands');
   CheckEquals('US-0663,US-0664',
               EditedQTH('CA', 'CA', 'US-0663,US-0664', 'GA'), 'parks typed in the edit stand');
end;

procedure TContestPOTATests.Test_TheParksSettleTheState;

   function LoggedState(const aParks, aGiven: string): string;
   var
      q: ContestExchange;
   begin
      q := POTAQso(aParks, '');
      q.DomesticQTH := ShortString(aGiven);
      CompleteReceivedContact(ContestIdentity(POTA), q);
      Result := string(q.DomesticQTH);
   end;

   (* aHeld is the state before the edit, aTyped the State box as saved. *)
   function EditedState(const aOldPark, aHeld, aNewPark, aTyped: string): string;
   var
      before: ContestExchange;
      after: ContestExchange;
   begin
      before := POTAQso(aOldPark, '');
      before.DomesticQTH := ShortString(aHeld);
      after := POTAQso(aNewPark, '');
      after.DomesticQTH := ShortString(aTyped);
      RecompleteReceivedContact(ContestIdentity(POTA), before, after);
      Result := string(after.DomesticQTH);
   end;

var
   q: ContestExchange;
begin
   BeginTest('Test_TheParksSettleTheState');
   LoadParkFixture;
   CheckEquals('GA', LoggedState('US-0663', ''), 'one park in one state');
   CheckEquals('BC', LoggedState('CA-0001', ''), 'a Canadian park');
   CheckEquals('', LoggedState('US-4562', ''), 'a park in three states settles nothing');
   CheckEquals('', LoggedState('US-9999', ''), 'a park the list does not hold');
   CheckEquals('', LoggedState('GB-0349', ''), 'a country with no states here');
   CheckEquals('', LoggedState('', ''), 'no park');
   CheckEquals('FL', LoggedState('US-0663', 'FL'), 'the state the station gave stands');

   CheckEquals('GA', StateOfWorkedParks('US-0663,US-0664'), 'two parks in one state');
   CheckEquals('CA', StateOfWorkedParks('US-4562,US-1100'), 'the one state both are in');
   CheckEquals('', StateOfWorkedParks('US-0663,US-0700'), 'two parks that share no state');
   CheckEquals('', StateOfWorkedParks('US-4562@US-CA,US-1100@US-OR'),
               'two locations that disagree, though the list has both parks in one state');
   CheckEquals('', StateOfWorkedParks('US-1100,US-9999'), 'one of the parks is not known');
   CheckEquals('OR', StateOfWorkedParks('US-4562@US-OR'), 'the location given with the park');

   CheckEquals('GA', EditedState('', '', 'US-0663', ''), 'edit: a park given fills a blank state');
   CheckEquals('FL', EditedState('', 'FL', 'US-0663', 'FL'), 'edit: a park replaces no state the station gave');
   CheckEquals('FL', EditedState('US-0663', 'GA', 'US-0700', 'GA'), 'edit: another park, its state');
   CheckEquals('TX', EditedState('US-0663', 'TX', 'US-0700', 'TX'), 'edit: a state corrected by hand stays');
   CheckEquals('SC', EditedState('', 'FL', 'US-0663', 'SC'), 'edit: the state typed in it stands');
   CheckEquals('FL', EditedState('US-0663', 'FL', 'US-0663', 'FL'), 'edit: the same park changes nothing');
   CheckEquals('', EditedState('US-0663', 'GA', 'US-4562', 'GA'), 'edit: the old park''s state goes with it');
   CheckEquals('FL', EditedState('US-0663', 'FL', 'US-4562', 'FL'), 'edit: a state the station gave stays');

   q := POTAQso('US-0663', '');
   CompleteReceivedContact(ContestIdentity(CQWWCW), q);
   CheckEquals('', string(q.DomesticQTH), 'no other contest reads a park');
end;

(* NY4I, 2026-12-28: 'FL' corrected to 'US-1880' lost the state that a new
   contact with that park gets. *)
procedure TContestPOTATests.Test_ACorrectedExchangeGivesTheStateANewContactGets;

   procedure Check(const aOldText, aNewText, aState: string);
   var
      corrected: ContestExchange;
      logged: ContestExchange;
      refusal: string;
      entered: boolean;
   begin
      entered := Enter('K6RB', aOldText, corrected);
      CheckTrue(entered, aOldText + ' is entered: ' + ExchangeErrorMessage);
      corrected.ceContest := Contest;
      CheckTrue(ApplyEditedExchange(corrected, aOldText, aNewText, refusal), 'read: ' + refusal);
      entered := Enter('K6RB', aNewText, logged);
      CheckTrue(entered, aNewText + ' is entered: ' + ExchangeErrorMessage);
      CheckEquals(aState, string(logged.DomesticQTH), aNewText + ', a new contact');
      CheckEquals(aState, string(corrected.DomesticQTH), aOldText + ' corrected to ' + aNewText);
   end;

const
   COUNTRIES: array[0..1] of string = ('K', 'VE');
begin
   BeginTest('Test_ACorrectedExchangeGivesTheStateANewContactGets');
   LoadParkFixture;
   SetUpSession(POTA, COUNTRIES, '');
   try
      Check('FL', 'US-0663', 'GA');
      Check('US-0663 FL', 'US-0663', 'GA');
      Check('US-0663', 'US-0700', 'FL');
      Check('FL', 'US-4562', '');
      Check('US-0663', 'FL', 'FL');
   finally
      RestoreSession;
   end;
end;

(* A STATE CORRECTED BY HAND IS NOT THE PARK'S TO REPLACE (Codex's review of
   issue 580): the state is corrected first, the exchange later, as Edit QSO does
   both -- read by ApplyEditedExchange, then the save's own completion. *)
procedure TContestPOTATests.Test_AParkDoesNotReplaceAStateCorrectedByHand;

   procedure Check(const aOldText, aNewText: string);
   var
      loaded: ContestExchange;
      edited: ContestExchange;
      refusal: string;
      entered: boolean;
   begin
      entered := Enter('K6RB', aOldText, loaded);
      CheckTrue(entered, aOldText + ' is entered: ' + ExchangeErrorMessage);
      loaded.ceContest := Contest;
      loaded.DomesticQTH := 'TX';
      loaded.DomMultQTH := 'TX';
      edited := loaded;
      CheckTrue(ApplyEditedExchange(edited, aOldText, aNewText, refusal), 'read: ' + refusal);
      CheckEquals('TX', string(edited.DomesticQTH), aOldText + ' to ' + aNewText);
      RecompleteReceivedContact(ContestIdentity(POTA), loaded, edited);
      CheckEquals('TX', string(edited.DomesticQTH), aOldText + ' to ' + aNewText + ', saved');
   end;

const
   COUNTRIES: array[0..1] of string = ('K', 'VE');
begin
   BeginTest('Test_AParkDoesNotReplaceAStateCorrectedByHand');
   LoadParkFixture;
   SetUpSession(POTA, COUNTRIES, '');
   try
      Check('579 FL', 'US-0663');
      Check('US-0663', 'US-0700');
      Check('US-0663', 'US-4562');
   finally
      RestoreSession;
   end;
end;

procedure TContestPOTATests.Test_OnlyPOTAEditsTheWorkedState;
var
   identities: TContestIdentityList;
   k: integer;
begin
   BeginTest('Test_OnlyPOTAEditsTheWorkedState');
   identities := IdentitiesToWalk;
   for k := 0 to High(identities) do
      begin
      CheckEquals(Ord(IsLegacyContest(identities[k], POTA)),
                  Ord(identities[k].EditsWorkedState),
                  ContestWho(identities[k]) + ': the State/Prov box');
      end;
end;

(* Tree's list, moved: the states, DC and the provinces, upper case only. *)
procedure TContestPOTATests.Test_LooksLikeAState;
begin
   BeginTest('Test_LooksLikeAState');
   CheckTrue(LooksLikeAState('PA'), 'a state');
   CheckTrue(LooksLikeAState('DC'), 'DC');
   CheckTrue(LooksLikeAState('ON'), 'a province');
   CheckTrue(LooksLikeAState('NU'), 'the last of Tree''s chain');
   CheckTrue(LooksLikeAState('TX'), 'listed twice, still once');
   CheckFalse(LooksLikeAState('pa'), 'case-sensitive, as Tree''s was');
   CheckFalse(LooksLikeAState('PR'), 'Puerto Rico was never in it');
   CheckFalse(LooksLikeAState('XX'), 'not a state');
   CheckFalse(LooksLikeAState(''), 'empty');
   CheckFalse(LooksLikeAState('PAX'), 'three letters');
end;

(* Tree's character walk, moved: four or six, A..R twice, two digits. *)
procedure TContestPOTATests.Test_LooksLikeGridSquare;
begin
   BeginTest('Test_LooksLikeGridSquare');
   CheckTrue(LooksLikeGridSquare('FN31'), 'four');
   CheckTrue(LooksLikeGridSquare('fn31pr'), 'six, lower case');
   CheckTrue(LooksLikeGridSquare('AR09'), 'the edges, A and R');
   CheckTrue(LooksLikeGridSquare('FN31!!'), 'characters 5 and 6 are not examined');
   CheckFalse(LooksLikeGridSquare('SN31'), 'S is past R');
   CheckFalse(LooksLikeGridSquare('FN3A'), 'a letter where a digit goes');
   CheckFalse(LooksLikeGridSquare('FN31P'), 'five');
   CheckFalse(LooksLikeGridSquare('FN3'), 'three');
   CheckFalse(LooksLikeGridSquare(''), 'empty');
   (* The contest question LooksLikeAGrid asks first -- it was the POTA
      shape's membership of uGridShape.GRID_CARRYING_EXCHANGES, deleted at
      M11 S9e part 1 for the contest's own answer. *)
   CheckTrue(ContestIdentity(POTA).ExchangeTextMayHoldGridSquare, 'POTA''s exchange word may be a grid');
   CheckFalse(ContestIdentity(CQWPXCW).ExchangeTextMayHoldGridSquare, 'an RST-and-serial contest''s may not');
end;

(* THE HAND-OVER FROM THE ASYNCHRONOUS LOAD. The parse thread builds a list
   and the main thread hands it to ApplyLoadedParks, which takes ownership --
   the unit frees it on the next load or at finalization, so this test frees
   nothing it applied. A nil list changes nothing. The fixture is put back
   at the end for any test that runs after. *)
procedure TContestPOTATests.Test_ApplyLoadedParksTakesTheParsedList;
var
   parsed: TStringList;
   dxcc: integer;
   locations: string;
begin
   BeginTest('Test_ApplyLoadedParksTakesTheParsedList');
   parsed := TStringList.Create;
   parsed.Add('US-9999=A Handed-Over Park'#9'291'#9'US-GA');
   ApplyLoadedParks(parsed);
   CheckTrue(POTAParksLoaded, 'the handed-over list is the loaded list');
   CheckEquals('A Handed-Over Park', GetPOTAParkName('us-9999'), 'and answers the lookup');
   CheckTrue(GetPOTAParkEntity('US-9999', dxcc, locations), 'with its entity');
   CheckEquals(291, dxcc, 'the entity is the row''s');
   CheckEquals('US-GA', locations, 'and so is the place');
   CheckEquals('', GetPOTAParkName('US-0663'), 'the list it replaced is gone');

   ApplyLoadedParks(nil);
   CheckEquals('A Handed-Over Park', GetPOTAParkName('US-9999'), 'a nil hand-over leaves the list alone');

   LoadParkFixture;
end;

procedure TContestPOTATests.RunAllTests;
begin
   Test_POTAIsAClassOnTheBase;
   Test_POTAScoresOnePointEveryMode;
   Test_POTASessionIsFoundContestsArm;
   Test_POTAExportsItsActivation;
   Test_TheTypedExchangeSurvivesAnImport;
   Test_POTAWorkedStationDXCCIsItsCallsigns;
   Test_POTAMyDXCCAndStateComeFromMyPark;
   Test_AnActivationFromSeveralParks;
   Test_TheStateOfAnActivation;
   Test_AParkNotInTheStateIsRefused;
   Test_ParksInASpotComment;
   Test_OnlyPOTARecordsTheParksAStationIsIn;
   Test_OnlyPOTAAddsADetailToItsLogName;
   Test_POTAPrefixDXCC;
   Test_TheBaseExchangeBlockIsTheSRXString;
   Test_POTAImportsAParkOrAState;
   Test_OnlyPOTAOffersTheParkTools;
   Test_AParkDoesNotReplaceAStateCorrectedByHand;
   Test_OnlyPOTAEditsTheWorkedState;
   Test_TheParksSettleTheState;
   Test_ACorrectedExchangeGivesTheStateANewContactGets;
   Test_AnEditedStateTakesTheQTHThatRepeatedIt;
   Test_LooksLikeAState;
   Test_LooksLikeGridSquare;
   Test_ApplyLoadedParksTakesTheParsedList;
end;

end.
