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

(* THE YURI GAGARIN CONTEST'S "ZONE / CODE" -- NY4I, 2026-12-16.

  THE SPONSOR: docs/ContestRules/Garagin/rules.txt, the 2026 section -- "RS(T)
  plus ITU zone number. Special category stations use a combination of two
  letters for exchange", and its list of 36 codes. So a received exchange is
  RS(T) and an ITU zone 1-90, or one of those codes; anything else is refused.

  THREE HALVES. gc.dom through the real loader (every code known, nothing
  else); the class's statement that it looks the code up there and states no
  shape; and its zone range, through the stubbed parsers
  (uTestExchangeParserStub), whose behaviour here writes the last word as the
  zone -- so what is pinned is the class's own rule after its format's
  parse, not the engine's parser. *)
unit uTestGagarinCup;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework,
   (* ContestExchange -- CheckLoadAndRescoreAgree's parameter. *)
   VC;

type
   TGagarinCupTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_GCDomHoldsExactlyThe2026Codes;
      procedure Test_TheCodeIsLookedUpInGCDom;
      procedure Test_AnITUZoneIsOneToNinety;
      procedure Test_ASpecialStationCountsOncePerBandAndMode;
      procedure Test_OnlyACosmonautKeyWeighsTwo;
      procedure Test_ACosmonautCountsTwoPerBandAndMode;
      procedure Test_TheMeasuredTenMeterSequence;
      procedure Test_ACosmonautCodeComesFromItsCall;
      procedure Test_AStoredCosmonautCodeIsNotRefused;
      procedure CheckLoadAndRescoreAgree(const aWhat: string;
                                         const aLogged: TArray<ContestExchange>);
   end;

implementation

uses
   SysUtils,
   (* VC (ContestExchange, GAGARINCUP, Str10, Str20) is the interface's. *)
   (* TContestBase, TReceivedExchangeSession, TDomesticQTHAnswer *)
   uContestBase,
   (* TC_IMPROPERZONENUMBER *)
   uTR4WStrings,
   (* ContestIdentity -- the identity's scope flags. *)
   uContestRegistry,
   (* Make *)
   uTestContestObjects,
   (* LoadCountyTable, FreeCountyTable, CountyFileKnowsQTH *)
   uTestQSOPartyRules,
   (* StubExchangeParsers *)
   uTestExchangeParserStub,
   (* ContestsToWalk, IsLegacyContest, ContestWho -- the weight's registry walk. *)
   uTestRegisteredContests,
   (* TQSOPartyEngine -- the real engine, with sheets of its own. *)
   uTestQSOPartyEngine,
   (* mo, the multiplier sheet the engine fixture installs. *)
   uMults,
   (* ClearContestExchange, StoredMultiplierFlagCount *)
   LogDupe,
   (* Sheet -- the load and the rescore, modelled. *)
   LogStuff,
   (* RecomputeQSOScoring *)
   MainUnit,
   (* Contest, the session's contest. *)
   PostUnit,
   (* ActiveContest -- the object AddQSOToSheets judges by. *)
   uContestFactory,
   (* GatherScoreTotals -- the final score's multiplier counts, from mo. *)
   uScoreTotals,
   (* Settings -- the session's QSO-by-mode (ActivateGagarin). *)
   uSettingsModel,
   (* SExchangeCosmonautCodeFromOtherCall *)
   uAppStrings;

const
   (* The 2026 list, in the rules' order: 14 stations, 20 Roscosmos
      enterprises, the cosmonauts R3HP (CG) and U4MIR (CV). *)
   GC_2026_CODES: array[0..35] of string = (
      'KP', 'CU', 'CP', 'AL', 'RG', 'YG', 'MP', 'RK', 'LA', 'SA', 'KV', 'PC',
      'AU', 'SS', 'VZ', 'TB', 'AT', 'RV', 'PL', 'SP', 'MK', 'FI', 'YR', 'ZM',
      'IR', 'BZ', 'RA', 'PG', 'AM', 'HA', 'FA', 'PM', 'SZ', 'PR', 'CG', 'CV');

   (* Not on the list: a state, another two letters, a code with a digit. *)
   NOT_CODES: array[0..3] of string = ('KS', 'XX', 'K1', 'KPX');

(* The stub's behaviour: every parser accepts, and the last word of the text,
   when it is a number, is the zone. *)
function LastWordIsTheZone(const aHelper: string; const aText: string;
                           var aExch: ContestExchange): boolean;
var
   text: string;
   lastWord: string;
begin
   text := Trim(aText);
   lastWord := Copy(text, LastDelimiter(' ', text) + 1, Length(text));
   aExch.Zone := StrToIntDef(lastWord, aExch.Zone);
   Result := True;
end;

procedure TGagarinCupTests.Test_GCDomHoldsExactlyThe2026Codes;
var
   i: integer;
begin
   BeginTest('Test_GCDomHoldsExactlyThe2026Codes');
   LoadCountyTable('gc.dom', False);
   try
      for i := Low(GC_2026_CODES) to High(GC_2026_CODES) do
         begin
         CheckTrue(CountyFileKnowsQTH(GC_2026_CODES[i]),
                   'gc.dom knows ' + GC_2026_CODES[i]);
         end;
      for i := Low(NOT_CODES) to High(NOT_CODES) do
         begin
         CheckFalse(CountyFileKnowsQTH(NOT_CODES[i]),
                    'gc.dom does not know ' + NOT_CODES[i]);
         end;
   finally
      FreeCountyTable;
   end;
end;

(* THE CLASS LOOKS THE CODE UP IN ITS FILE AND STATES NO SHAPE -- it answered
   every text itself (the text as received, always found) until 2026-12-16. *)
procedure TGagarinCupTests.Test_TheCodeIsLookedUpInGCDom;
var
   obj: TContestBase;
   multiplier: Str10;
   qth: Str10;
   found: boolean;
begin
   BeginTest('Test_TheCodeIsLookedUpInGCDom');
   obj := Make(GAGARINCUP);
   try
      CheckTrue(obj.UsesDomesticFile, 'GAGARIN-CUP looks its code up in its domestic file');
      CheckEquals('GC', obj.DomesticFileName, 'the file is gc.dom');
      CheckTrue(obj.HasDomesticMultiplier, 'gc.dom makes it a domestic-file contest (the code counts on the prefix sheet: CountsAsMultiplier)');
      multiplier := '';
      qth := '';
      found := False;
      CheckTrue(obj.DomesticMultiplierFromQTH('XX', multiplier, qth, found) = dqaLookUpDomesticFile,
                'any text is handed to the file');
      CheckFalse(found, 'and nothing is found before it');
      CheckFalse(obj.DomesticQTHReplacesDXMultiplier, 'no WYSIWYG answer is left');
   finally
      obj.Free;
   end;
end;

(* AN ITU ZONE IS 1 TO 90 -- the format's zone arm limits CQ zones only. A
   refusal leaves the record as it was. *)
procedure TGagarinCupTests.Test_AnITUZoneIsOneToNinety;
const
   ACCEPTED: array[0..3] of string = ('599 1', '599 29', '599 90', '59 75');
   REFUSED: array[0..2] of string = ('599 0', '599 91', '599 99');
var
   obj: TContestBase;
   session: TReceivedExchangeSession;
   exch: ContestExchange;
   msg: string;
   i: integer;
begin
   BeginTest('Test_AnITUZoneIsOneToNinety');
   session := Default(TReceivedExchangeSession);
   session.Parsers := StubExchangeParsers(@LastWordIsTheZone);
   obj := Make(GAGARINCUP);
   try
      for i := Low(ACCEPTED) to High(ACCEPTED) do
         begin
         exch := Default(ContestExchange);
         msg := '';
         CheckTrue(obj.ParseReceivedExchange(ACCEPTED[i], session, exch, msg),
                   '''' + ACCEPTED[i] + ''' is taken: ' + msg);
         end;
      for i := Low(REFUSED) to High(REFUSED) do
         begin
         exch := Default(ContestExchange);
         exch.Zone := 17;
         msg := '';
         CheckFalse(obj.ParseReceivedExchange(REFUSED[i], session, exch, msg),
                    '''' + REFUSED[i] + ''' is refused');
         CheckEquals(TC_IMPROPERZONENUMBER, msg, '''' + REFUSED[i] + ''': the zone message');
         CheckEquals(17, exch.Zone, '''' + REFUSED[i] + ''': the record is left as it was');
         end;

      (* A CODE IS NO ZONE: the letter arm is the file's to judge. *)
      exch := Default(ContestExchange);
      msg := '';
      CheckTrue(obj.ParseReceivedExchange('599 KP', session, exch, msg),
                '''599 KP'' is not refused by the zone rule: ' + msg);
   finally
      obj.Free;
   end;
end;

(* A QSO WHOSE RECEIVED QTH IS aCode, worked by aCall in aMode. *)
function SpecialQso(const aCall: string; const aCode: string;
                    aMode: ModeType): ContestExchange;
begin
   Result := Default(ContestExchange);
   Result.Callsign := CallString(aCall);
   Result.QTH.CountryID := 'UA';
   Result.QTH.Prefix := 'RT3';
   Result.Mode := aMode;
   Result.Band := Band20;
   Result.DomesticQTH := Str10(aCode);
   Result.DomMultQTH := DomesticMultiplierString(aCode);
   Result.QTHString := Str10(aCode);
end;

(* THE SPECIAL STATIONS COUNT "ON EACH BAND AND EACH MODE", ONCE -- rules.txt
   lines 174-176, 2026-12-16. The key is the code and the mode, on the prefix
   sheet (the band is the sheet's, cfMultByBand); the zone stays per band only,
   so the contest does NOT state cfMultByMode. The code is no domestic
   multiplier (it counted there too, per band only), and the record's Prefix
   holds nothing -- RT3F earned its multiplier twice, by call on the prefix
   sheet and by code CP on the domestic one, and RK1G, R3K, RS3A, UP7Z and
   UN/RA3VM, no 2026 special stations, earned one. The cosmonauts' second
   point (lines 214-217) is the WEIGHT of their key, not a second key --
   Test_ACosmonautCountsTwoPerBandAndMode. *)
procedure TGagarinCupTests.Test_ASpecialStationCountsOncePerBandAndMode;
const
   STALE_CALLS: array[0..5] of string = ('RK1G', 'R3K', 'RS3A', 'RT3F', 'UP7Z', 'UN/RA3VM');
var
   obj: TContestBase;
   key: PrefixMultiplierString;
   i: integer;
   ordinary: ContestExchange;
begin
   BeginTest('Test_ASpecialStationCountsOncePerBandAndMode');
   CheckTrue(ContestIdentity(GAGARINCUP).MultByBand, 'GAGARIN-CUP: multipliers per band');
   CheckFalse(ContestIdentity(GAGARINCUP).MultByMode,
              'GAGARIN-CUP: the zone is per band only, so the sheet is not per mode -- the key carries it');

   obj := Make(GAGARINCUP);
   try
      CheckTrue(obj.HasPrefixMultiplier, 'the special stations are the prefix sheet''s');
      CheckEquals('CPCW', string(obj.PrefixSheetKey(SpecialQso('RT3F', 'CP', CW))),
                  'RT3F CP in CW: CPCW');
      CheckEquals('CPPH', string(obj.PrefixSheetKey(SpecialQso('RT3F', 'CP', Phone))),
                  'RT3F CP in SSB: CPPH, a second multiplier');
      CheckEquals('CPPH', string(obj.PrefixSheetKey(SpecialQso('RT3F', 'cp', FM))),
                  'FM is phone, as the dupe sheet files it; case is folded');
      CheckEquals('KPCW', string(obj.PrefixSheetKey(SpecialQso('UA1OLM', 'KP', CW))),
                  'UA1OLM KP in CW: KPCW');
      CheckEquals('CGCW', string(obj.PrefixSheetKey(SpecialQso('R3HP', 'CG', CW))),
                  'R3HP CG in CW: CGCW, one key (its second point is the key''s weight)');

      ordinary := SpecialQso('UA9ABC', '', CW);
      ordinary.Zone := 31;
      CheckEquals('', string(obj.PrefixSheetKey(ordinary)), 'a zone QSO has no special-station key');

      for i := Low(STALE_CALLS) to High(STALE_CALLS) do
         begin
         ordinary := SpecialQso(STALE_CALLS[i], '', CW);
         ordinary.Zone := 29;
         CheckEquals('', string(obj.PrefixSheetKey(ordinary)),
                     STALE_CALLS[i] + ' sending a zone earns no special-station key');
         CheckTrue(obj.PrefixMultiplierKey(ordinary, key), STALE_CALLS[i] + ': the Prefix field is stated');
         CheckEquals('', string(key), STALE_CALLS[i] + ': and holds nothing');
         end;

      CheckFalse(obj.CountsAsMultiplier(SpecialQso('RT3F', 'CP', CW), rmDomestic),
                 'the code is no domestic multiplier (RT3F counted twice)');
      CheckTrue(obj.CountsAsMultiplier(SpecialQso('RT3F', 'CP', CW), rmPrefix),
                'the code counts on the prefix sheet');
      CheckTrue(obj.CountsAsMultiplier(SpecialQso('RT3F', 'CP', CW), rmZone),
                'the zone kind is the sheet''s');
   finally
      obj.Free;
   end;
end;

(* ---------------------------------------------------------------------------
   THE COSMONAUTS' TWO MULTIPLIER POINTS -- rules.txt lines 214-217 (2026):
   "QSOs made with Russian cosmonauts (Alexander Volkov, U4MIR and Alexander
   Grebionkin, R3HP) on each band and each mode scores 2 multiplier points"
   (codes CG, CV). TContestBase.MultiplierWeight: the sheet marks the key
   once, and the mark is worth 2 in the totals and in the per-QSO count.
   --------------------------------------------------------------------------- *)

(* EVERY CONTEST WEIGHS EVERY KEY 1, BUT THE GAGARIN CUP'S CG AND CV PREFIX
   KEYS -- a registry walk, so a contest that starts weighing a multiplier
   must be added here, on purpose. The QSOs carry what a weight might read: a
   cosmonaut's code, another special code, a zone, a prefix, a DX QTH. *)
procedure TGagarinCupTests.Test_OnlyACosmonautKeyWeighsTwo;
var
   contests: TContestIdentityList;
   qsos: array[0..4] of ContestExchange;
   i, q: integer;
   kind: RemainingMultiplierType;
   expected: integer;
   isGagarin: boolean;
begin
   BeginTest('Test_OnlyACosmonautKeyWeighsTwo');
   qsos[0] := SpecialQso('R3HP', 'CG', CW);
   qsos[1] := SpecialQso('U4MIR', 'CV', Phone);
   qsos[2] := SpecialQso('RT3F', 'CP', CW);
   qsos[3] := SpecialQso('UA9ABC', '', CW);
   qsos[3].Zone := 31;
   qsos[4] := SpecialQso('DL1ABC', '', Digital);
   qsos[4].Prefix := 'DL1';
   qsos[4].DXQTH := 'DL';
   qsos[4].Zone := 28;

   contests := ContestsToWalk;
   for i := 0 to High(contests) do
      begin
      isGagarin := IsLegacyContest(contests[i], GAGARINCUP);
      for q := Low(qsos) to High(qsos) do
         begin
         for kind := Low(RemainingMultiplierType) to High(RemainingMultiplierType) do
            begin
            expected := 1;
            if isGagarin and (kind = rmPrefix) and (q <= 1) then
               begin
               expected := 2;
               end;
            CheckEquals(expected, ContestMultiplierWeight(contests[i], qsos[q], kind),
               Format('%s: QSO %d, kind %d', [ContestWho(contests[i]), q, Ord(kind)]));
            end;
         end;
      end;
   CheckEquals(1, ContestMultiplierWeight(nil, qsos[0], rmPrefix), 'no contest weighs 1');
end;

(* THE GAGARIN CUP'S MULTIPLIER POINTS SO FAR: every kind, all bands, both
   modes -- what SummedMultipliers adds for an all-band entry. *)
function GagarinSheetMultipliers: integer;
var
   kind: RemainingMultiplierType;
begin
   Result := 0;
   for kind := Low(RemainingMultiplierType) to High(RemainingMultiplierType) do
      begin
      Result := Result + mo.MTotals[AllBands, Both, kind];
      end;
end;

(* THE SESSION AS FCONTEST SETS IT UP FOR THE GAGARIN CUP. The fixture applies
   the identity's flags and a DescribeSession-stated MultByBand; this contest
   states QSOByMode in DescribeSession (not in GetFlags), so it is applied
   here -- without it an SSB QSO with a station worked in CW would be a dupe.
   The engine restores Settings.Qso.ByMode when it is freed. *)
procedure ActivateGagarin(aEngine: TQSOPartyEngine);
begin
   aEngine.Activate(False);
   Settings.Qso.ByMode := True;
end;

(* ONE QSO THROUGH THE REAL ENTRY PATH (ParametersOkay, SetMultFlags,
   AddQSOToSheets), from a record ClearContestExchange'd as the program's own
   entry record is between QSOs -- so a special station's QSO carries
   DUMMYZONE, not the 0 of Default(ContestExchange). *)
function EnterGagarinQSO(const aCall, aExch: string;
                         aBand: BandType; aMode: ModeType;
                         var aLogged: TArray<ContestExchange>): ContestExchange;
var
   start: ContestExchange;
   accepted: boolean;
begin
   ClearContestExchange(start);
   EnterQSOFromRecord(start, aCall, aExch, aBand, aMode, eNoMode, accepted, Result);
   if not accepted then
      begin
      raise Exception.Create(Format('Gagarin test QSO %s ''%s'' was refused: %s',
                                    [aCall, aExch, string(ExchangeErrorMessage)]));
      end;
   SetLength(aLogged, Length(aLogged) + 1);
   aLogged[High(aLogged)] := Result;
end;

(* THE LOAD (stored flags trusted) AND THE RESCORE (flags re-derived) over
   aLogged give the live sheet's totals -- the weight is the key's, so the
   order-independent answer every path reaches. *)
procedure TGagarinCupTests.CheckLoadAndRescoreAgree(const aWhat: string;
                                                    const aLogged: TArray<ContestExchange>);
var
   live, k: integer;
   rx: ContestExchange;
begin
   live := GagarinSheetMultipliers;
   mo.ClearAllMults;
   for k := 0 to High(aLogged) do
      begin
      rx := aLogged[k];
      Sheet.AddQSOToSheets(@rx, False);
      end;
   CheckEquals(live, GagarinSheetMultipliers, aWhat + ': a load re-derives the live total');

   mo.ClearAllMults;
   for k := 0 to High(aLogged) do
      begin
      rx := aLogged[k];
      RecomputeQSOScoring(rx);
      Sheet.AddQSOToSheets(@rx, False);
      end;
   CheckEquals(live, GagarinSheetMultipliers, aWhat + ': a rescore re-derives the live total');
end;

(* EACH COSMONAUT COUNTS 2, ONCE PER BAND AND MODE; ANOTHER SPECIAL STATION 1;
   A ZONE 1, PER BAND ONLY. Through the real engine, as the program enters
   them; the per-QSO count (the UDP <ismultiplierN> fields, the hourly Mults
   column) adds up to the sheet. *)
procedure TGagarinCupTests.Test_ACosmonautCountsTwoPerBandAndMode;
const
   (* What each QSO below adds to the sheet. *)
   ADDS: array[0..7] of integer = (2, 0, 2, 2, 2, 1, 1, 0);
var
   engine: TQSOPartyEngine;
   logged: TArray<ContestExchange>;
   before, k, perQSO: integer;

   procedure Take(const aCall, aExch: string; aBand: BandType; aMode: ModeType;
                  const aWhat: string);
   begin
      before := GagarinSheetMultipliers;
      EnterGagarinQSO(aCall, aExch, aBand, aMode, logged);
      CheckEquals(ADDS[High(logged)], GagarinSheetMultipliers - before, aWhat);
   end;

begin
   BeginTest('Test_ACosmonautCountsTwoPerBandAndMode');
   logged := nil;
   engine := TQSOPartyEngine.Create(ContestHandleOf(GAGARINCUP));
   try
      ActivateGagarin(engine);
      Take('R3HP', '599 CG', Band20, CW, 'R3HP CG, 20 m CW: two multiplier points');
      Take('R3HP', '599 CG', Band20, CW, 'R3HP again, 20 m CW: nothing more');
      Take('R3HP', '599 CG', Band40, CW, 'R3HP on 40 m CW: another band, two again');
      Take('R3HP', '59 CG', Band20, Phone, 'R3HP on 20 m SSB: another mode, two again');
      Take('U4MIR', '599 CV', Band20, CW, 'U4MIR CV, 20 m CW: the other cosmonaut, two');
      Take('RT3F', '599 CP', Band20, CW, 'RT3F CP, 20 m CW: another special station, one');
      Take('UK3EDE', '599 23', Band20, CW, 'UK3EDE zone 23, 20 m CW: a zone, one');
      Take('UK8AAA', '59 23', Band20, Phone, 'zone 23 again on 20 m, in SSB: zones are per band only');
      CheckEquals(9, mo.MTotals[AllBands, Both, rmPrefix], 'four cosmonaut keys at 2, one station at 1');
      CheckEquals(1, mo.MTotals[AllBands, Both, rmZone], 'one zone');
      CheckEquals(0, mo.MTotals[AllBands, Both, rmDomestic], 'the code is no domestic multiplier');
      CheckEquals(0, mo.MTotals[AllBands, Both, rmDX], 'no DX multiplier');

      perQSO := 0;
      for k := 0 to High(logged) do
         begin
         CheckEquals(ADDS[k], StoredMultiplierFlagCount(ActiveContest(Contest), logged[k]),
                     Format('QSO %d (%s): the per-QSO multiplier count', [k + 1, string(logged[k].Callsign)]));
         perQSO := perQSO + StoredMultiplierFlagCount(ActiveContest(Contest), logged[k]);
         end;
      CheckEquals(GagarinSheetMultipliers, perQSO, 'the per-QSO counts add up to the sheet');

      CheckLoadAndRescoreAgree('cosmonauts', logged);
   finally
      engine.Free;
   end;
end;

(* NY4I'S MEASURED 10 m CW SEQUENCE (2026-12-16; DXLog counted the
   cosmonauts 1 each, and the sponsor wins): R3HP CG, UK3EDE zone 23, U4MIR
   CV, entrant NY4I in North America. Points 4 + 4 + 4 = 12 (another
   continent, 10 m, CW); multipliers zone 1 + R3HP 2 + U4MIR 2 = 5; score 60. *)
procedure TGagarinCupTests.Test_TheMeasuredTenMeterSequence;
var
   engine: TQSOPartyEngine;
   logged: TArray<ContestExchange>;
   points, k: integer;
   totals: TScoreTotals;
begin
   BeginTest('Test_TheMeasuredTenMeterSequence');
   logged := nil;
   engine := TQSOPartyEngine.Create(ContestHandleOf(GAGARINCUP));
   try
      ActivateGagarin(engine);
      EnterGagarinQSO('R3HP', '599 CG', Band10, CW, logged);
      EnterGagarinQSO('UK3EDE', '599 23', Band10, CW, logged);
      EnterGagarinQSO('U4MIR', '599 CV', Band10, CW, logged);

      points := 0;
      for k := 0 to High(logged) do
         begin
         CheckEquals(4, logged[k].QSOPoints,
                     string(logged[k].Callsign) + ': another continent, 10 m CW, 4 points');
         points := points + logged[k].QSOPoints;
         end;
      CheckEquals(12, points, 'points 4 + 4 + 4');
      CheckEquals(4, mo.MTotals[AllBands, Both, rmPrefix], 'R3HP 2 + U4MIR 2');
      CheckEquals(1, mo.MTotals[AllBands, Both, rmZone], 'zone 23');
      CheckEquals(5, GagarinSheetMultipliers, 'five multipliers');

      (* THE FINAL SCORE AS LOGEDIT.TotalScore COMBINES IT: the multiplier
         counts gathered from the sheet, the points summed here (the harness
         does not run LogContact, whose totals GatherScoreTotals also reads). *)
      GatherScoreTotals(Contest, totals);
      totals.QSOPoints := points;
      CheckEquals(60, ActiveContest(Contest).CombineScore(totals), '12 points x 5 multipliers');

      CheckLoadAndRescoreAgree('10 m sequence', logged);
   finally
      engine.Free;
   end;
end;

(* ---------------------------------------------------------------------------
   A COSMONAUT'S CODE COMES FROM ITS CALL -- NY4I, 2026-12-16. CG is R3HP's,
   CV is U4MIR's (rules.txt lines 214-217); typed from any other call the
   entry is refused. The call is compared whole, as the dupe sheet keys it,
   so R3HP/P is refused too. No other code is judged by its call, and R3HP
   sending another code is taken. Through the REAL engine: the stubbed parsers
   write no code, so they could not reach the rule.
   --------------------------------------------------------------------------- *)
procedure TGagarinCupTests.Test_ACosmonautCodeComesFromItsCall;
var
   engine: TQSOPartyEngine;
   before: integer;

   procedure Accept(const aCall, aExch: string; aBand: BandType; const aWhat: string);
   var
      start, rx: ContestExchange;
      accepted: boolean;
   begin
      ClearContestExchange(start);
      EnterQSOFromRecord(start, aCall, aExch, aBand, CW, eNoMode, accepted, rx);
      CheckTrue(accepted, aWhat + ': ' + string(ExchangeErrorMessage));
   end;

   procedure Refuse(const aCall, aExch: string; aBand: BandType;
                    const aCode, aCosmonaut: string; const aWhat: string);
   var
      start, rx: ContestExchange;
      accepted: boolean;
   begin
      before := GagarinSheetMultipliers;
      ClearContestExchange(start);
      EnterQSOFromRecord(start, aCall, aExch, aBand, CW, eNoMode, accepted, rx);
      CheckFalse(accepted, aWhat + ': refused');
      CheckEquals(UnicodeFormat(SExchangeCosmonautCodeFromOtherCall, [aCode, aCosmonaut]),
                  string(ExchangeErrorMessage), aWhat + ': the cosmonaut message');
      CheckEquals(before, GagarinSheetMultipliers, aWhat + ': the sheet is untouched');
   end;

begin
   BeginTest('Test_ACosmonautCodeComesFromItsCall');
   engine := TQSOPartyEngine.Create(ContestHandleOf(GAGARINCUP));
   try
      ActivateGagarin(engine);
      Accept('R3HP', '599 CG', Band20, 'CG from R3HP');
      Refuse('UK3EDE', '599 CG', Band20, 'CG', 'R3HP', 'CG from UK3EDE');
      Refuse('R3HP/P', '599 CG', Band15, 'CG', 'R3HP', 'CG from R3HP/P (the call is compared whole)');
      Accept('U4MIR', '599 CV', Band20, 'CV from U4MIR');
      Refuse('R3HP', '599 CV', Band40, 'CV', 'U4MIR', 'CV from R3HP');
      Accept('UK3EDE', '599 CP', Band40, 'CP from UK3EDE: no other code is judged by its call');
      Accept('R3HP', '599 CP', Band10, 'CP from R3HP: a cosmonaut sending another code is taken');
   finally
      engine.Free;
   end;
end;

(* A LOGGED RECORD IS NEVER REFUSED -- the call rule is typed entry's alone.
   A stored CG from another call (an import, an older log) has no record
   refusal, keeps its key and its weight, and the rescore credits it. *)
procedure TGagarinCupTests.Test_AStoredCosmonautCodeIsNotRefused;
var
   obj: TContestBase;
   engine: TQSOPartyEngine;
   rx: ContestExchange;
begin
   BeginTest('Test_AStoredCosmonautCodeIsNotRefused');
   obj := Make(GAGARINCUP);
   try
      rx := SpecialQso('UK3EDE', 'CG', CW);
      CheckEquals('', ContestLoggedQSORefusal(obj, rx), 'no record refusal (import, Edit QSO)');
      CheckEquals('CGCW', string(obj.PrefixSheetKey(rx)), 'the stored key stands');
      CheckEquals(2, ContestMultiplierWeight(obj, rx, rmPrefix), 'and weighs 2');
   finally
      obj.Free;
   end;

   engine := TQSOPartyEngine.Create(ContestHandleOf(GAGARINCUP));
   try
      ActivateGagarin(engine);
      rx := SpecialQso('UK3EDE', 'CG', CW);
      RecomputeQSOScoring(rx);
      Sheet.AddQSOToSheets(@rx, False);
      CheckEquals(2, mo.MTotals[AllBands, Both, rmPrefix], 'the rescore credits the stored CG');
   finally
      engine.Free;
   end;
end;

procedure TGagarinCupTests.RunAllTests;
begin
   Test_GCDomHoldsExactlyThe2026Codes;
   Test_TheCodeIsLookedUpInGCDom;
   Test_AnITUZoneIsOneToNinety;
   Test_ASpecialStationCountsOncePerBandAndMode;
   Test_OnlyACosmonautKeyWeighsTwo;
   Test_ACosmonautCountsTwoPerBandAndMode;
   Test_TheMeasuredTenMeterSequence;
   Test_ACosmonautCodeComesFromItsCall;
   Test_AStoredCosmonautCodeIsNotRefused;
end;

end.
