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

(* THE DARC CONTESTS' RECEIVED WORD -- NY4I, 2026-12-16, after issue 467's
  audit (docs/CONTEST_QTH_REFUSAL_AUDIT.csv: '599 123 FL' and '599 123 XQZ'
  were both taken by WAG, the DARC Christmas contest and the DARC 10 m).

  THE SPONSOR: WAG-Rules.txt 4 and DARC-XMAS-RULES.txt 4 -- a German station
  sends RS(T) + DOK, or NM when it is no member; everyone else RS(T) + serial
  (docs/ContestRules/DARC/NonGerman.cbr: '59 0001', '59 R04', '599 C25').
  The rule is uDomesticKey.IsDARCExchangeWord; each of the three classes asks
  it in ParseReceivedExchange before its format's parse.

  TWO HALVES. The word rule itself, and each contest's refusal through the
  stubbed parsers (uTestExchangeParserStub), whose behaviour here accepts
  everything: an accepted text therefore says only that THE DARC RULE did not
  refuse it -- what the engine's real parser does with it is the battery's
  (uTestExchangeParse, code v) and the contest matrix's. *)
unit uTestDARCExchange;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TDARCExchangeTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_TheWordRule;
      procedure Test_EachDARCContestRefusesWithTheDOKMessage;
      procedure Test_NMIsAcceptedAndCountsAsNoMultiplier;
      procedure Test_DARC10MCountsTheWholeDOK;
      procedure Test_EachDARCContestGermanStationSendsDOKOrNM;
      procedure Test_WAGGermanEntrantMatchesN1MM;
      procedure Test_DARC10MGermanEntrantMatchesN1MM;
   end;

implementation

uses
   SysUtils,
   (* ContestExchange, ContestType *)
   VC,
   (* TContestBase, TReceivedExchangeSession *)
   uContestBase,
   (* IsDARCExchangeWord, DARCExchangeHasImproperWord, DOKKey *)
   uDomesticKey,
   (* SExchangeImproperDOKOrSerial *)
   uAppStrings,
   (* Make *)
   uTestContestObjects,
   (* StubExchangeParsers *)
   uTestExchangeParserStub,
   (* THE REAL ENGINE -- Test_WAGGermanEntrantMatchesN1MM, as
      uTestContestCroatian drives it. *)
   uSettingsModel,
   uMults,
   uCallsigns,
   uCTYDAT,
   uContestFactory,
   uContestRegistry,
   ZoneCont,
   LogDupe,
   LogDom,
   LogEdit,
   LogWind,
   LogStuff,
   (* Contest, the session's contest. *)
   PostUnit,
   FCONTEST,
   MainUnit;

const
   (* NY4I's cases, 2026-12-16. '123X' IS taken: four characters with a
      letter is a special DOK. 'ABCDEFGH' is the 8-character cap (an
      assumption NY4I accepted), 'ABCDEFGHI' one over it. *)
   ACCEPTED: array[0..10] of string = (
      '599 123', '599 NM', '599 nm', '599 P03', '599 F41', '599 Z17',
      '599 60CHILD', 'P03 599', '123', '599 123X', '599 ABCDEFGH');
   REFUSED: array[0..7] of string = (
      '599 FL', '599 XQZ', '599 R0O', '599 P3', '599 AB', '599 ABCDEFGHI',
      '599 !!', '599 123 FL');
   (* The word each REFUSED text is refused on. *)
   REFUSED_WORD: array[0..7] of string = (
      'FL', 'XQZ', 'R0O', 'P3', 'AB', 'ABCDEFGHI', '!!', 'FL');

   DARC_CONTESTS: array[0..2] of ContestType = (WAG, DARCXMAS, DARC10M);

var
   GMarked: string;

(* The stub's behaviour: every parser accepts. *)
function AcceptEverything(const aHelper: string; const aText: string;
                          var aExch: ContestExchange): boolean;
begin
   Result := True;
end;

procedure RecordMarkedWord(const aWord: string);
begin
   GMarked := aWord;
end;

procedure TDARCExchangeTests.Test_TheWordRule;
var
   i: integer;
   refused: string;
   key: ShortString;
begin
   BeginTest('Test_TheWordRule');
   for i := Low(ACCEPTED) to High(ACCEPTED) do
      begin
      CheckFalse(DARCExchangeHasImproperWord(ACCEPTED[i], refused),
                 '''' + ACCEPTED[i] + ''' is taken (refused on ''' + refused + ''')');
      CheckEquals('', refused, '''' + ACCEPTED[i] + ''': no word named');
      end;
   for i := Low(REFUSED) to High(REFUSED) do
      begin
      CheckTrue(DARCExchangeHasImproperWord(REFUSED[i], refused),
                '''' + REFUSED[i] + ''' is refused');
      CheckEquals(REFUSED_WORD[i], refused, '''' + REFUSED[i] + ''': the word named');
      end;
   CheckTrue(IsDARCExchangeWord('0001'), 'a serial with leading zeros');
   CheckFalse(IsDARCExchangeWord(''), 'no word is no word');
   (* THE MULTIPLIER IS UNCHANGED: DOKKey's first letter, figures before it
      skipped (WAG-Rules.txt 5: "For special DOK, the first letter also
      counts"). *)
   CheckTrue(DOKKey('60CHILD', key), '60CHILD has a key');
   CheckEquals('C', string(key), '60CHILD counts C');
   CheckTrue(DOKKey('P03', key), 'P03 has a key');
   CheckEquals('P', string(key), 'P03 counts P');
   (* NM counts as no multiplier (WAG rule 5, XMAS rule 4). *)
   CheckFalse(DOKKey('NM', key), 'NM is no multiplier');
   CheckEquals('', string(key), 'NM leaves no key');
end;

procedure TDARCExchangeTests.Test_EachDARCContestRefusesWithTheDOKMessage;
var
   c: integer;
   i: integer;
   obj: TContestBase;
   session: TReceivedExchangeSession;
   exch: ContestExchange;
   msg: string;
   who: string;
begin
   BeginTest('Test_EachDARCContestRefusesWithTheDOKMessage');
   session := Default(TReceivedExchangeSession);
   session.Parsers := StubExchangeParsers(@AcceptEverything);
   session.MarkRefusedWord := @RecordMarkedWord;
   for c := Low(DARC_CONTESTS) to High(DARC_CONTESTS) do
      begin
      obj := Make(DARC_CONTESTS[c]);
      try
         for i := Low(ACCEPTED) to High(ACCEPTED) do
            begin
            who := string(ContestTypeSA[DARC_CONTESTS[c]]) + ' ''' + ACCEPTED[i] + '''';
            exch := Default(ContestExchange);
            exch.NumberSent := 1;
            msg := '';
            CheckTrue(obj.ParseReceivedExchange(ACCEPTED[i], session, exch, msg),
                      who + ' is not refused by the DARC rule: ' + msg);
            end;
         for i := Low(REFUSED) to High(REFUSED) do
            begin
            who := string(ContestTypeSA[DARC_CONTESTS[c]]) + ' ''' + REFUSED[i] + '''';
            exch := Default(ContestExchange);
            exch.NumberSent := 1;
            msg := '';
            GMarked := '';
            CheckFalse(obj.ParseReceivedExchange(REFUSED[i], session, exch, msg),
                       who + ' is refused');
            CheckEquals(SExchangeImproperDOKOrSerial, msg, who + ': the DOK message');
            CheckEquals(REFUSED_WORD[i], GMarked, who + ': the word marked');
            end;
      finally
         obj.Free;
      end;
      end;
end;

(* A QSO whose multiplier fields are its domestic answer, and nothing else. *)
function DomesticQso(const aKey: string; const aQTH: string): ContestExchange;
begin
   Result := Default(ContestExchange);
   Result.Callsign := 'DL1ABC';
   Result.QTH.CountryID := 'DL';
   Result.QTH.Prefix := 'DL1';
   Result.DXQTH := 'DL';
   Result.DomMultQTH := ShortString(aKey);
   Result.DomesticQTH := ShortString(aQTH);
   Result.QTHString := ShortString(aQTH);
end;

(* NM IS ACCEPTED AND IS NO MULTIPLIER -- 2026-12-16. WAG-Rules.txt 4 and 5,
   DARC-XMAS-RULES.txt 4, 10mContestRules.txt lines 24, 26 and 90: a German
   non-member sends NM, and NM does not count as a multiplier. DOKKey answered
   "no DOK" for NM, so at an entrant outside DL (the zero station's country is
   '') the domestic lookup was NOT FOUND and the engine refused '599 NM' in WAG
   and '599 123 NM' in the DARC 10 m; the Christmas contest (the text as
   received) and a DL entrant in the 10 m took NM and counted it. Now it is
   found everywhere and CountsAsMultiplier refuses it, the domestic kind only. *)
procedure TDARCExchangeTests.Test_NMIsAcceptedAndCountsAsNoMultiplier;
var
   c: integer;
   obj: TContestBase;
   station: TStationContext;
   multiplier: Str10;
   qth: Str10;
   found: boolean;
   who: string;
begin
   BeginTest('Test_NMIsAcceptedAndCountsAsNoMultiplier');
   CheckTrue(IsDARCNoMember('NM'), 'NM is the non-member word');
   CheckTrue(IsDARCNoMember('nm'), 'case is folded');
   CheckFalse(IsDARCNoMember('NMA'), 'NMA is not');
   CheckFalse(IsDARCNoMember(''), 'nothing is not');

   for c := Low(DARC_CONTESTS) to High(DARC_CONTESTS) do
      begin
      obj := Make(DARC_CONTESTS[c], NoStation);
      try
         who := string(ContestTypeSA[DARC_CONTESTS[c]]);
         multiplier := 'STALE';
         qth := '';
         found := False;
         obj.DomesticMultiplierFromQTH('NM', multiplier, qth, found);
         CheckTrue(found, who + ': NM is found, so it is not refused');
         CheckEquals('NM', string(qth), who + ': NM is the QTH');
         CheckEquals('NM', string(multiplier), who + ': NM is the key, never a stale one');

         CheckFalse(obj.CountsAsMultiplier(DomesticQso('NM', 'NM'), rmDomestic),
                    who + ': NM earns no domestic multiplier');
         CheckFalse(obj.CountsAsMultiplier(DomesticQso('N', 'NM'), rmDomestic),
                    who + ': nor does a row keyed N before 2026-12-16 whose QTH is NM');
         CheckTrue(obj.CountsAsMultiplier(DomesticQso('NM', 'NM'), rmDX),
                   who + ': the worked country is still the sheet''s');
         CheckTrue(obj.CountsAsMultiplier(DomesticQso('NM', 'NM'), rmPrefix),
                   who + ': the prefix is still the sheet''s');
         CheckTrue(obj.CountsAsMultiplier(DomesticQso('P03', 'P03'), rmDomestic),
                   who + ': a DOK does');
      finally
         obj.Free;
      end;
      end;

   (* THE DARC 10 M AT A GERMAN ENTRANT -- the text as received: NM is found
      there too, and counts nothing. *)
   station := NoStation;
   station.MyCountry := 'DL';
   obj := Make(DARC10M, station);
   try
      multiplier := '';
      qth := '';
      found := False;
      obj.DomesticMultiplierFromQTH('NM', multiplier, qth, found);
      CheckTrue(found, 'DARC-10M at DL: NM is found');
      CheckFalse(obj.CountsAsMultiplier(DomesticQso('NM', 'NM'), rmDomestic),
                 'DARC-10M at DL: NM earns no domestic multiplier');
      CheckEquals('', obj.DomesticMultiplierHint('NM'), 'DARC-10M at DL: NM hints nothing');
   finally
      obj.Free;
   end;
end;

(* EACH DIFFERENT DOK IS A MULTIPLIER IN THE DARC 10 M -- 10mContestRules.txt
   lines 26 and 96, 2026-12-16. WAG keeps the first letter (WAG-Rules.txt 5). *)
procedure TDARCExchangeTests.Test_DARC10MCountsTheWholeDOK;
var
   obj: TContestBase;
   key: ShortString;
   multiplier: Str10;
   qth: Str10;
   found: boolean;
begin
   BeginTest('Test_DARC10MCountsTheWholeDOK');
   CheckTrue(WholeDOKKey('P03', key), 'P03 is a DOK');
   CheckEquals('P03', string(key), 'P03 is its own key');
   CheckTrue(WholeDOKKey('60CHILD', key), '60CHILD is a DOK');
   CheckEquals('60CHILD', string(key), '60CHILD is its own key');
   CheckFalse(WholeDOKKey('NM', key), 'NM is no DOK');
   CheckEquals('', string(key), 'NM leaves no key');
   CheckFalse(WholeDOKKey('123', key), 'digits are no DOK');

   obj := Make(DARC10M, NoStation);
   try
      multiplier := '';
      qth := '';
      found := False;
      obj.DomesticMultiplierFromQTH('P41', multiplier, qth, found);
      CheckTrue(found, 'DARC-10M: P41 is found');
      CheckEquals('P41', string(multiplier), 'DARC-10M: P41 counts P41, not P');
      CheckEquals('P41', obj.DomesticMultiplierHint('P41'), 'DARC-10M: the hint is the whole DOK');
   finally
      obj.Free;
   end;

   obj := Make(WAG, NoStation);
   try
      multiplier := '';
      qth := '';
      found := False;
      obj.DomesticMultiplierFromQTH('P41', multiplier, qth, found);
      CheckEquals('P', string(multiplier), 'WAG: P41 still counts its first letter');
   finally
      obj.Free;
   end;
end;

(* A GERMAN STATION SENDS ITS DOK OR NM, IN ALL THREE DARC CONTESTS --
   10mContestRules.txt lines 24 and 90; WAG-Rules.txt 4 ("German stations give
   RS/RST + DOK", a non-member "will send NM"); DARC-XMAS-RULES.txt 4 ("German
   stations send RS(T) and their DOK", a non-member "NM"); 2026-12-16. The
   worked station's country is DL; a serial alone from anybody else stays
   accepted (10 m line 91; WAG 4 "Non-German stations give the usual RS/RST +
   serial number"; XMAS 4 "All stations outside of Germany, send only: RS(T)
   + serial number"). A refusal leaves the record as it was. The rule is ONE
   predicate, uDomesticKey.DARCGermanStationLacksDOKOrNM, pinned first. *)
procedure TDARCExchangeTests.Test_EachDARCContestGermanStationSendsDOKOrNM;
var
   c: integer;
   obj: TContestBase;
   session: TReceivedExchangeSession;
   exch: ContestExchange;
   msg: string;
   who: string;
begin
   BeginTest('Test_EachDARCContestGermanStationSendsDOKOrNM');
   CheckTrue(DARCGermanStationLacksDOKOrNM('DL', '599 123'), 'DL, serial alone: lacks');
   CheckFalse(DARCGermanStationLacksDOKOrNM('DL', '599 123 P03'), 'DL with a DOK');
   CheckFalse(DARCGermanStationLacksDOKOrNM('DL', '599 NM'), 'DL with NM');
   CheckFalse(DARCGermanStationLacksDOKOrNM('G', '599 123'), 'not DL: a serial alone');

   session := Default(TReceivedExchangeSession);
   session.Parsers := StubExchangeParsers(@AcceptEverything);
   session.MarkRefusedWord := @RecordMarkedWord;
   for c := Low(DARC_CONTESTS) to High(DARC_CONTESTS) do
      begin
      who := string(ContestTypeSA[DARC_CONTESTS[c]]) + ': ';
      obj := Make(DARC_CONTESTS[c]);
      try
         exch := Default(ContestExchange);
         exch.NumberSent := 1;
         exch.QTH.CountryID := 'DL';
         exch.NumberReceived := 77;
         msg := '';
         CheckFalse(obj.ParseReceivedExchange('599 123', session, exch, msg),
                    who + 'a DL station''s serial alone is refused');
         CheckEquals(SExchangeGermanStationSendsDOKOrNM, msg, who + 'with the DOK-or-NM message');
         CheckEquals(77, exch.NumberReceived, who + 'and the record is left as it was');

         exch := Default(ContestExchange);
         exch.NumberSent := 1;
         exch.QTH.CountryID := 'DL';
         msg := '';
         CheckTrue(obj.ParseReceivedExchange('599 123 P03', session, exch, msg),
                   who + 'a DL station with its DOK is taken: ' + msg);

         (* WAG and the Christmas contest: a German station sends RS(T) + DOK,
            no serial (WAG 4, XMAS 4). Not the 10 m, whose German station
            sends a serial too (line 24) and whose format requires it. *)
         if DARC_CONTESTS[c] <> DARC10M then
            begin
            exch := Default(ContestExchange);
            exch.NumberSent := 1;
            exch.QTH.CountryID := 'DL';
            msg := '';
            CheckTrue(obj.ParseReceivedExchange('599 P03', session, exch, msg),
                      who + 'a DL station with RS(T) and DOK, no serial, is not refused by the DARC rule: ' + msg);
            end;

         exch := Default(ContestExchange);
         exch.NumberSent := 1;
         exch.QTH.CountryID := 'DL';
         msg := '';
         CheckTrue(obj.ParseReceivedExchange('599 123 NM', session, exch, msg),
                   who + 'a DL station with NM is taken: ' + msg);

         exch := Default(ContestExchange);
         exch.NumberSent := 1;
         exch.QTH.CountryID := 'G';
         msg := '';
         CheckTrue(obj.ParseReceivedExchange('599 123', session, exch, msg),
                   who + 'a station outside DL sends a serial alone: ' + msg);
      finally
         obj.Free;
      end;
      end;
end;

(* WAG AT A GERMAN ENTRANT, THROUGH THE REAL ENGINE -- 2026-12-16, against
   N1MM's WAG module as NY4I measured it (entrant DL1ABC, 10 m CW, five QSOs):

     DL2AAA 599 A01   1 point   multiplier (DL, the first German contact)
     DL3BBB 599 A01   1 point   no multiplier
     DL4CCC 599 B02   1 point   no multiplier (a German entrant counts no DOK)
     DL5DDD 599 NM    1 point   no multiplier
     OK1AAA 599 005   3 points  multiplier (OK)

   7 points x 2 multipliers = 14. WAG-Rules.txt 5 (every DXCC/WAE area,
   Germany included, per band once in CW and once in SSB) and 6 (a German
   station: 1 for a German, 3 for a European, 5 for a DX station).

   Driven as uTestContestCroatian drives its contest: MainUnit.ParametersOkay
   with the shipped cty.dat, then the multiplier sheet as LogContact feeds it,
   with what FoundContest sets from the class (the scope flags, COUNT DOMESTIC
   COUNTRIES, DescribeSession's domestic country DL). Before the fix DL2AAA
   got no DX QTH -- LOGDUPE.GetDXQTH gives a domestic-country call none unless
   the contest counts domestic countries -- and so no multiplier. *)
procedure TDARCExchangeTests.Test_WAGGermanEntrantMatchesN1MM;
type
   TWAGCase = record
      Call: string;
      Exch: string;
      Points: integer;
      DXMult: boolean;
      DXKey: string;
   end;
const
   CASES: array[0..4] of TWAGCase = (
      (Call: 'DL2AAA'; Exch: '599 A01'; Points: 1; DXMult: True;  DXKey: 'DL'),
      (Call: 'DL3BBB'; Exch: '599 A01'; Points: 1; DXMult: False; DXKey: 'DL'),
      (Call: 'DL4CCC'; Exch: '599 B02'; Points: 1; DXMult: False; DXKey: 'DL'),
      (Call: 'DL5DDD'; Exch: '599 NM';  Points: 1; DXMult: False; DXKey: 'DL'),
      (Call: 'OK1AAA'; Exch: '599 005'; Points: 3; DXMult: True;  DXKey: 'OK'));
var
   savedContest: TContestHandle;
   savedTable: TDomQTHTable;
   savedMyCountry: string;
   savedDomesticFilename: string;
   savedZoneMode: ZoneModeType;
   savedMultByBand: boolean;
   savedMultByMode: boolean;
   savedCountDomestic: boolean;
   savedActiveMode: ModeType;
   savedCallWindow: CallString;
   savedList: TCallsignsList;
   savedQualified: TQualifiedDupeSheet;
   savedCountries: array of string;
   identity: TContestBase;
   ctyPath: string;
   rx: ContestExchange;
   accepted: boolean;
   i: integer;
   totalPoints: integer;
   multipliers: integer;
   who: string;

   function Enter(const aCall: string; const aExch: string; aBand: BandType;
                  aMode: ModeType; aFreqHz: integer;
                  var aRX: ContestExchange): boolean;
   begin
      aRX := Default(ContestExchange);
      ActiveMode := aMode;
      CallWindowString := CallString(aCall);
      ExchangeErrorMessage := '';
      Result := ParametersOkay(CallString(aCall), Str40(aExch), aBand, aMode,
                               aFreqHz, aRX);
      aRX.ceRecordKind := rkQSO;
      aRX.ceContest := Contest;
      if Result then
         begin
         Sheet.SetMultFlags(aRX);
         Sheet.AddQSOToSheets(@aRX, False);
         AddQSOToDupeSheets(aRX, False);
         end;
   end;

begin
   BeginTest('Test_WAGGermanEntrantMatchesN1MM');
   ctyPath := ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' +
              PathDelim + 'target' + PathDelim + 'cty.dat';
   CheckTrue(ctyLoadInCountryFile(ctyPath, False, False, True), 'cty.dat loads');

   identity := ContestIdentity(WAG);
   (* THE CLASS'S STATEMENTS THIS RESULT RESTS ON -- rule 5. *)
   CheckTrue(identity.MultByBand, 'WAG: multipliers per band');
   CheckTrue(identity.MultByMode, 'WAG: multipliers once in CW and once in SSB');
   CheckTrue(identity.CountsDomesticCountries, 'WAG: Germany is a country multiplier too');

   savedContest := Contest;
   savedTable := DomQTHTable;
   savedMyCountry := Settings.My.Country;
   savedDomesticFilename := Settings.Contest.DomesticFilename;
   savedZoneMode := CTY.ctyZoneMode;
   savedMultByBand := Settings.Mult.ByBand;
   savedMultByMode := Settings.Mult.ByMode;
   savedCountDomestic := Settings.Contest.CountDomesticCountries;
   savedActiveMode := ActiveMode;
   savedCallWindow := CallWindowString;
   savedList := CallsignsList;
   savedQualified := QualifiedDupes;
   SetLength(savedCountries, DomesticCountries.Count);
   for i := 0 to DomesticCountries.Count - 1 do
      begin
      savedCountries[i] := string(DomesticCountries.IDs[i]);
      end;
   DomQTHTable := TDomQTHTable.Create;
   CallsignsList := TCallsignsList.Create;
   QualifiedDupes := TQualifiedDupeSheet.Create;
   try
      (* WHAT FoundContest SETS: the entrant, WAG's (empty) domestic file, the
         scope flags and COUNT DOMESTIC COUNTRIES from the class, and the
         domestic country DescribeSession states (DL). *)
      Settings.My.DeriveCountry('DL');
      Settings.Contest.DomesticFilename := '';
      Contest := ContestHandleOf(WAG);
      ReleaseActiveContest;
      CTY.ctyZoneMode := identity.ZoneMode;
      Settings.Mult.ByBand := identity.MultByBand;
      Settings.Mult.ByMode := identity.MultByMode;
      Settings.Contest.CountDomesticCountries := identity.CountsDomesticCountries;
      DomesticCountries.Clear;
      DomesticCountries.Add('DL');
      mo.ClearAllMults;
      ActiveContest(Contest);
      CheckFalse(ContestHasDomesticMultiplier(ActiveContest(Contest)),
                 'WAG at DL: no DOK multiplier');
      CheckTrue(ContestHasDXMultiplier(ActiveContest(Contest)),
                'WAG at DL: the DXCC/WAE multiplier');

      totalPoints := 0;
      multipliers := 0;
      for i := Low(CASES) to High(CASES) do
         begin
         who := 'WAG at DL1ABC: ' + CASES[i].Call + ' ' + CASES[i].Exch;
         accepted := Enter(CASES[i].Call, CASES[i].Exch, Band10, CW, 28025000, rx);
         CheckTrue(accepted, who + ' is taken: ' + string(ExchangeErrorMessage));
         CheckEquals(CASES[i].Points, rx.QSOPoints, who + ': points');
         CheckEquals(CASES[i].DXKey, string(rx.DXQTH), who + ': the DX multiplier key');
         if CASES[i].DXMult then
            begin
            CheckTrue(rx.DXMult, who + ': a new DX multiplier');
            end
         else
            begin
            CheckFalse(rx.DXMult, who + ': no new DX multiplier');
            end;
         CheckFalse(rx.DomesticMult, who + ': no DOK multiplier');
         CheckFalse(rx.PrefixMult, who + ': no prefix multiplier');
         CheckFalse(rx.ZoneMult, who + ': no zone multiplier');
         totalPoints := totalPoints + rx.QSOPoints;
         if rx.DXMult then
            begin
            multipliers := multipliers + 1;
            end;
         end;
      CheckEquals(7, totalPoints, 'WAG at DL1ABC: 7 points, as N1MM');
      CheckEquals(2, multipliers, 'WAG at DL1ABC: 2 multipliers (DL, OK), as N1MM');

      (* RULE 5'S SCOPE, beyond N1MM's five: DL again in SSB on 10 m is a new
         multiplier (once in CW and once in SSB), and DL in CW on 15 m (per
         band); a European station is 3 points and a DX station 5 (rule 6). *)
      accepted := Enter('DL6EEE', '59 A01', Band10, Phone, 28500000, rx);
      CheckTrue(accepted, 'WAG at DL: DL6EEE 59 A01 on 10 m SSB is taken: ' + string(ExchangeErrorMessage));
      CheckTrue(rx.DXMult, 'WAG at DL: DL on 10 m SSB is a new multiplier (once in SSB)');
      accepted := Enter('DL7FFF', '599 A01', Band15, CW, 21025000, rx);
      CheckTrue(accepted, 'WAG at DL: DL7FFF on 15 m CW is taken: ' + string(ExchangeErrorMessage));
      CheckTrue(rx.DXMult, 'WAG at DL: DL on 15 m CW is a new multiplier (per band)');
      accepted := Enter('W1AW', '599 001', Band10, CW, 28025000, rx);
      CheckTrue(accepted, 'WAG at DL: W1AW is taken: ' + string(ExchangeErrorMessage));
      CheckEquals(5, rx.QSOPoints, 'WAG at DL: a DX station is 5 points');
      CheckEquals('K', string(rx.DXQTH), 'WAG at DL: W1AW counts K');
   finally
      mo.ClearAllMults;
      DomesticCountries.Clear;
      for i := 0 to High(savedCountries) do
         begin
         DomesticCountries.Add(CallString(savedCountries[i]));
         end;
      QualifiedDupes.Free;
      QualifiedDupes := savedQualified;
      CallsignsList.Free;
      CallsignsList := savedList;
      DomQTHTable.Free;
      DomQTHTable := savedTable;
      CallWindowString := savedCallWindow;
      ActiveMode := savedActiveMode;
      Settings.Contest.CountDomesticCountries := savedCountDomestic;
      Settings.Mult.ByMode := savedMultByMode;
      Settings.Mult.ByBand := savedMultByBand;
      CTY.ctyZoneMode := savedZoneMode;
      Settings.Contest.DomesticFilename := savedDomesticFilename;
      Settings.My.DeriveCountry(savedMyCountry);
      ExchangeErrorMessage := '';
      Contest := savedContest;
      ReleaseActiveContest;
   end;
end;

(* THE DARC 10 M AT A GERMAN ENTRANT MATCHES N1MM -- NY4I's measurement,
   2026-12-16 (N1MM module DARC10M, entrant DL1ABC, 10 m CW), seven QSOs:

     DL2AAA 599 001 A01   DL as a country (new) and DOK A01 (new)
     DL3BBB 599 002 A01   nothing new
     DL4CCC 599 003 B02   DOK B02 (new)
     DL5DDD 599 004 NM    nothing: NM is no multiplier
     OK1AAA 599 005       OK as a country (new); a serial only, no DOK
     DL6EEE 599 006 A02   DOK A02 (new): the key is the WHOLE DOK
     DL7FFF 599 007 A01   nothing new

   1 point each = 7; countries 2 (DL once, OK); DOKs 3 (A01, B02, A02);
   7 x (2 + 3) = 35 -- a double multiplier on purpose, country AND DOK
   (10mContestRules.txt lines 24-27 and 96). Until 2026-12-16 the DL country
   earned nothing (Germany is a domestic country and COUNT DOMESTIC COUNTRIES
   was off) and the DOK took the DX multiplier's place at a German entrant.
   Driven as Test_WAGGermanEntrantMatchesN1MM drives WAG. *)
procedure TDARCExchangeTests.Test_DARC10MGermanEntrantMatchesN1MM;
type
   TDARC10MCase = record
      Call: string;
      Exch: string;
      DXMult: boolean;
      DXKey: string;
      DOKMult: boolean;
   end;
const
   CASES: array[0..6] of TDARC10MCase = (
      (Call: 'DL2AAA'; Exch: '599 001 A01'; DXMult: True;  DXKey: 'DL'; DOKMult: True),
      (Call: 'DL3BBB'; Exch: '599 002 A01'; DXMult: False; DXKey: 'DL'; DOKMult: False),
      (Call: 'DL4CCC'; Exch: '599 003 B02'; DXMult: False; DXKey: 'DL'; DOKMult: True),
      (Call: 'DL5DDD'; Exch: '599 004 NM';  DXMult: False; DXKey: 'DL'; DOKMult: False),
      (Call: 'OK1AAA'; Exch: '599 005';     DXMult: True;  DXKey: 'OK'; DOKMult: False),
      (Call: 'DL6EEE'; Exch: '599 006 A02'; DXMult: False; DXKey: 'DL'; DOKMult: True),
      (Call: 'DL7FFF'; Exch: '599 007 A01'; DXMult: False; DXKey: 'DL'; DOKMult: False));
var
   savedContest: TContestHandle;
   savedTable: TDomQTHTable;
   savedMyCountry: string;
   savedDomesticFilename: string;
   savedZoneMode: ZoneModeType;
   savedMultByBand: boolean;
   savedMultByMode: boolean;
   savedCountDomestic: boolean;
   savedActiveMode: ModeType;
   savedCallWindow: CallString;
   savedList: TCallsignsList;
   savedQualified: TQualifiedDupeSheet;
   savedCountries: array of string;
   identity: TContestBase;
   ctyPath: string;
   rx: ContestExchange;
   accepted: boolean;
   i: integer;
   totalPoints: integer;
   countries: integer;
   doks: integer;
   who: string;

   function Enter(const aCall: string; const aExch: string;
                  var aRX: ContestExchange): boolean;
   begin
      aRX := Default(ContestExchange);
      ActiveMode := CW;
      CallWindowString := CallString(aCall);
      ExchangeErrorMessage := '';
      Result := ParametersOkay(CallString(aCall), Str40(aExch), Band10, CW,
                               28025000, aRX);
      aRX.ceRecordKind := rkQSO;
      aRX.ceContest := Contest;
      if Result then
         begin
         Sheet.SetMultFlags(aRX);
         Sheet.AddQSOToSheets(@aRX, False);
         AddQSOToDupeSheets(aRX, False);
         end;
   end;

begin
   BeginTest('Test_DARC10MGermanEntrantMatchesN1MM');
   ctyPath := ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' +
              PathDelim + 'target' + PathDelim + 'cty.dat';
   CheckTrue(ctyLoadInCountryFile(ctyPath, False, False, True), 'cty.dat loads');

   identity := ContestIdentity(DARC10M);
   (* THE CLASS'S STATEMENTS THIS RESULT RESTS ON -- line 26, "per mode". *)
   CheckTrue(identity.MultByMode, 'DARC-10M: multipliers per mode');
   CheckTrue(identity.CountsDomesticCountries, 'DARC-10M: Germany is a country multiplier too');

   savedContest := Contest;
   savedTable := DomQTHTable;
   savedMyCountry := Settings.My.Country;
   savedDomesticFilename := Settings.Contest.DomesticFilename;
   savedZoneMode := CTY.ctyZoneMode;
   savedMultByBand := Settings.Mult.ByBand;
   savedMultByMode := Settings.Mult.ByMode;
   savedCountDomestic := Settings.Contest.CountDomesticCountries;
   savedActiveMode := ActiveMode;
   savedCallWindow := CallWindowString;
   savedList := CallsignsList;
   savedQualified := QualifiedDupes;
   SetLength(savedCountries, DomesticCountries.Count);
   for i := 0 to DomesticCountries.Count - 1 do
      begin
      savedCountries[i] := string(DomesticCountries.IDs[i]);
      end;
   DomQTHTable := TDomQTHTable.Create;
   CallsignsList := TCallsignsList.Create;
   QualifiedDupes := TQualifiedDupeSheet.Create;
   try
      (* WHAT FoundContest SETS: the entrant, the contest's (empty) domestic
         file, the scope flags and COUNT DOMESTIC COUNTRIES from the class, and
         the domestic country DescribeSession states (DL). *)
      Settings.My.DeriveCountry('DL');
      Settings.Contest.DomesticFilename := identity.DomesticFileName;
      Contest := ContestHandleOf(DARC10M);
      ReleaseActiveContest;
      CTY.ctyZoneMode := identity.ZoneMode;
      Settings.Mult.ByBand := identity.MultByBand;
      Settings.Mult.ByMode := identity.MultByMode;
      Settings.Contest.CountDomesticCountries := identity.CountsDomesticCountries;
      DomesticCountries.Clear;
      DomesticCountries.Add('DL');
      mo.ClearAllMults;
      ActiveContest(Contest);
      CheckTrue(ContestHasDomesticMultiplier(ActiveContest(Contest)),
                'DARC-10M at DL: the DOK multiplier');
      CheckTrue(ContestHasDXMultiplier(ActiveContest(Contest)),
                'DARC-10M at DL: the WAE/DXCC multiplier');
      CheckFalse(ContestDomesticQTHReplacesDXMultiplier(ActiveContest(Contest)),
                 'DARC-10M at DL: the DOK does not take the country''s place');

      totalPoints := 0;
      countries := 0;
      doks := 0;
      for i := Low(CASES) to High(CASES) do
         begin
         who := 'DARC-10M at DL1ABC: ' + CASES[i].Call + ' ' + CASES[i].Exch;
         accepted := Enter(CASES[i].Call, CASES[i].Exch, rx);
         CheckTrue(accepted, who + ' is taken: ' + string(ExchangeErrorMessage));
         CheckEquals(1, rx.QSOPoints, who + ': 1 point');
         CheckEquals(CASES[i].DXKey, string(rx.DXQTH), who + ': the country key');
         if CASES[i].DXMult then
            begin
            CheckTrue(rx.DXMult, who + ': a new country');
            end
         else
            begin
            CheckFalse(rx.DXMult, who + ': no new country');
            end;
         if CASES[i].DOKMult then
            begin
            CheckTrue(rx.DomesticMult, who + ': a new DOK');
            end
         else
            begin
            CheckFalse(rx.DomesticMult, who + ': no new DOK');
            end;
         CheckFalse(rx.PrefixMult, who + ': no prefix multiplier');
         CheckFalse(rx.ZoneMult, who + ': no zone multiplier');
         totalPoints := totalPoints + rx.QSOPoints;
         if rx.DXMult then
            begin
            countries := countries + 1;
            end;
         if rx.DomesticMult then
            begin
            doks := doks + 1;
            end;
         end;
      CheckEquals(7, totalPoints, 'DARC-10M at DL1ABC: 7 points, as N1MM');
      CheckEquals(2, countries, 'DARC-10M at DL1ABC: 2 countries (DL, OK), as N1MM');
      CheckEquals(3, doks, 'DARC-10M at DL1ABC: 3 DOKs (A01, B02, A02), as N1MM');
      CheckEquals(35, totalPoints * (countries + doks),
                  'DARC-10M at DL1ABC: 7 x (2 + 3) = 35, as N1MM');
   finally
      mo.ClearAllMults;
      DomesticCountries.Clear;
      for i := 0 to High(savedCountries) do
         begin
         DomesticCountries.Add(CallString(savedCountries[i]));
         end;
      QualifiedDupes.Free;
      QualifiedDupes := savedQualified;
      CallsignsList.Free;
      CallsignsList := savedList;
      DomQTHTable.Free;
      DomQTHTable := savedTable;
      CallWindowString := savedCallWindow;
      ActiveMode := savedActiveMode;
      Settings.Contest.CountDomesticCountries := savedCountDomestic;
      Settings.Mult.ByMode := savedMultByMode;
      Settings.Mult.ByBand := savedMultByBand;
      CTY.ctyZoneMode := savedZoneMode;
      Settings.Contest.DomesticFilename := savedDomesticFilename;
      Settings.My.DeriveCountry(savedMyCountry);
      ExchangeErrorMessage := '';
      Contest := savedContest;
      ReleaseActiveContest;
   end;
end;

procedure TDARCExchangeTests.RunAllTests;
begin
   Test_TheWordRule;
   Test_EachDARCContestRefusesWithTheDOKMessage;
   Test_NMIsAcceptedAndCountsAsNoMultiplier;
   Test_DARC10MCountsTheWholeDOK;
   Test_EachDARCContestGermanStationSendsDOKOrNM;
   Test_WAGGermanEntrantMatchesN1MM;
   Test_DARC10MGermanEntrantMatchesN1MM;
end;

end.
