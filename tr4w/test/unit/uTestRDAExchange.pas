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

(* THE RDAC'S DOMESTIC FILE -- NY4I, 2026-12-16: rda.dom, the award's
  district list, is the RDAC's domestic file. The session loads it, a
  Russian station's district is looked up in it, and each entry is its own
  multiplier; anything the file does not hold is refused with the standard
  improper-domestic-QTH refusal.

  THE SOURCE: docs/ContestRules/RDAC/rda_eng.txt ("TOTAL - 2784 areas",
  last update 01.01.2026). AB-01 is a deleted row of the list; TB-02 is the
  rules' own example (8.2); MO-01 a valid row. tr4w/target/dom/rda.dom is
  generated from it by tools/rda/make_rda_dom.py: 2784 entries.

  THREE HALVES.
    - The file through the REAL loader (uTestQSOPartyRules.LoadCountyTable,
      LOGDOM.EnumDOMFILE): its multiplier count, which keys it holds and
      which it does not, and that each key is its own multiplier.
    - The class: it names the file and states no shape, at a Russian and a
      foreign entrant.
    - The exchange through the REAL ENGINE (uTestEngineEntry.Enter,
      MainUnit.ParametersOkay) with rda.dom loaded as FoundContest loads it.
      rdac-rules.txt 8: a Russian station sends RS(T) + its RDA number, a
      station outside Russia RS(T) + a serial -- decided by the WORKED call
      (ParseRSTDomesticQTHOrQSONumber), the same at either entrant. *)
unit uTestRDAExchange;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TRDAExchangeTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_TheShippedFileIsTheAwardsListThroughTheLoader;
      procedure Test_TheRDACNamesItsFileAndStatesNoShape;
      procedure Test_RealEngineTakesAListedDistrictOrASerial;
   end;

implementation

uses
   SysUtils,
   (* ContestExchange, RDA *)
   VC,
   uSettingsModel,
   uMults,
   (* TContestBase, the nil-safe Contest... answers, DomesticCountriesRussia *)
   uContestBase,
   uContestRegistry,
   uContestFactory,
   (* TC_IMPROPERDOMESITCQTH *)
   uTR4WStrings,
   (* TDomQTHEntry *)
   LogDom,
   (* Sheet -- SetMultFlags, as LogContact asks it. *)
   LogStuff,
   (* MakeContestOrNil *)
   uTestContestObjects,
   (* MatrixStation, SessionContestName *)
   uTestContestKindPin,
   (* LoadCountyTable, FreeCountyTable, CountyTable *)
   uTestQSOPartyRules,
   (* SetUpSession, RestoreSession, LoadCountryFile, Enter -- the engine entry
      harness. LAST, so its names win. *)
   uTestEngineEntry;

const
   (* rda_eng.txt's 2784 valid areas. *)
   RDA_FILE_ENTRIES = 2784;

   (* On the list: the rules' example and a valid row. *)
   LISTED: array[0..1] of string = (
      'TB02', 'MO01');
   (* Not on the list: a deleted district, the hyphenated example, a code no
      region has, a state, a grid square, and four codes the list does not
      hold. *)
   NOT_LISTED: array[0..8] of string = (
      'AB01', 'TB-02', 'XX99', 'CT', 'FN31', 'DO00', 'HE00', 'LU00', 'ZP00');

procedure TRDAExchangeTests.Test_TheShippedFileIsTheAwardsListThroughTheLoader;
var
   i: integer;
   entry: TDomQTHEntry;
begin
   BeginTest('Test_TheShippedFileIsTheAwardsListThroughTheLoader');
   (* Each key its own multiplier: no `KEY > Mult` line, and MultipliersIsCounties
      off as an RDAC session runs. *)
   LoadCountyTable('rda.dom', False);
   try
      CheckEquals(RDA_FILE_ENTRIES, mo.DomList.Count,
                  'rda.dom: the 2784 valid districts, each a multiplier');
      for i := Low(LISTED) to High(LISTED) do
         begin
         CheckTrue(CountyTable.FindAlias(LISTED[i], entry), LISTED[i] + ' is in rda.dom');
         if CountyTable.FindAlias(LISTED[i], entry) then
            begin
            CheckEquals(LISTED[i], string(entry.Multiplier), LISTED[i] + ' is its own multiplier');
            CheckEquals(LISTED[i], string(entry.DomQTH), LISTED[i] + ' is its own QTH');
            end;
         end;
      for i := Low(NOT_LISTED) to High(NOT_LISTED) do
         begin
         CheckFalse(CountyTable.FindAlias(NOT_LISTED[i], entry), NOT_LISTED[i] + ' is not in rda.dom');
         end;
      (* THE DISPLAY NAME IS NO ALIAS: the ^NAME after the comma is the
         remaining-multipliers window's name, never a key. *)
      CheckFalse(CountyTable.FindAlias('MAIKOP', entry), 'a district name is not a key');
   finally
      FreeCountyTable;
   end;
end;

procedure TRDAExchangeTests.Test_TheRDACNamesItsFileAndStatesNoShape;
const
   ENTRANTS: array[0..1] of string = ('UA', 'K');
var
   i: integer;
   obj: TContestBase;
   station: TStationContext;
   multiplier: Str10;
   qth: Str10;
   found: boolean;
begin
   BeginTest('Test_TheRDACNamesItsFileAndStatesNoShape');
   CheckEquals('rda', ContestIdentity(ContestHandleOf(RDA)).DomesticFileName,
               'RDAC names rda.dom');
   for i := Low(ENTRANTS) to High(ENTRANTS) do
      begin
      station := MatrixStation('UA3AAA', ENTRANTS[i], Europe, '', 'DX', '', False,
                               SessionContestName(ContestHandleOf(RDA), False));
      obj := MakeContestOrNil(ContestHandleOf(RDA), station);
      try
         CheckTrue(ContestUsesDomesticFile(obj), ENTRANTS[i] + ' entrant: the domestic file');
         CheckTrue(ContestHasDomesticMultiplier(obj), ENTRANTS[i] + ' entrant: a domestic multiplier');
         CheckFalse(ContestDomesticQTHIsNeverAGrid(obj), ENTRANTS[i] + ' entrant: no shape flag');
         multiplier := '';
         qth := '';
         found := False;
         CheckTrue(ContestDomesticMultiplierFromQTH(obj, 'MO12', multiplier, qth, found) =
                   dqaLookUpDomesticFile,
                   ENTRANTS[i] + ' entrant: a district is the file''s to answer');
         CheckFalse(found, ENTRANTS[i] + ' entrant: the shape decides nothing');
      finally
         obj.Free;
      end;
      end;
end;

procedure TRDAExchangeTests.Test_RealEngineTakesAListedDistrictOrASerial;
const
   ENTRANTS: array[0..1] of string = ('K', 'UA');
var
   e: integer;
   i: integer;
   rx: ContestExchange;
   accepted: boolean;
   savedSheet: TMultsObject;
begin
   BeginTest('Test_RealEngineTakesAListedDistrictOrASerial');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   (* A SHEET OF ITS OWN: the load adds 2784 multipliers to mo.DomList. *)
   savedSheet := mo;
   mo := TMultsObject.Create;
   try
      (* The domestic countries RDAC's DescribeSession states. *)
      SetUpSession(RDA, DomesticCountriesRussia, 'rda.dom');
      try
         for e := Low(ENTRANTS) to High(ENTRANTS) do
            begin
            (* THE ENTRANT DECIDES NOTHING HERE -- the worked call does. *)
            Settings.My.DeriveCountry(ENTRANTS[e]);
            ReleaseActiveContest;

            (* A RUSSIAN STATION: RS(T) + a listed district, any case. *)
            for i := Low(LISTED) to High(LISTED) do
               begin
               accepted := Enter('UA3ABC', '599 ' + LISTED[i], rx);
               CheckTrue(accepted, ENTRANTS[e] + ' entrant, UA3ABC 599 ' + LISTED[i] +
                         ' is taken: ' + string(ExchangeErrorMessage));
               CheckEquals(LISTED[i], UpperCase(string(rx.DomesticQTH)),
                           ENTRANTS[e] + ' entrant, UA3ABC 599 ' + LISTED[i] + ': the district');
               end;
            accepted := Enter('UA3ABC', '599 tb02', rx);
            CheckTrue(accepted, ENTRANTS[e] + ' entrant, 599 tb02 is taken (case folded): ' +
                      string(ExchangeErrorMessage));
            CheckEquals('TB02', UpperCase(string(rx.DomesticQTH)),
                        ENTRANTS[e] + ' entrant, 599 tb02: the district');

            (* ANYTHING THE FILE DOES NOT HOLD: the standard refusal. *)
            for i := Low(NOT_LISTED) to High(NOT_LISTED) do
               begin
               accepted := Enter('UA3ABC', '599 ' + NOT_LISTED[i], rx);
               CheckFalse(accepted, ENTRANTS[e] + ' entrant, UA3ABC 599 ' + NOT_LISTED[i] +
                          ' is refused');
               CheckEquals(1, Pos(TC_IMPROPERDOMESITCQTH, string(ExchangeErrorMessage)),
                           ENTRANTS[e] + ' entrant, UA3ABC 599 ' + NOT_LISTED[i] +
                           ': the improper-domestic-QTH refusal, got ' +
                           string(ExchangeErrorMessage));
               end;

            (* A STATION OUTSIDE RUSSIA: RS(T) + a serial (rule 8.1). *)
            accepted := Enter('DL1ABC', '599 123', rx);
            CheckTrue(accepted, ENTRANTS[e] + ' entrant, DL1ABC 599 123 is taken: ' +
                      string(ExchangeErrorMessage));
            CheckEquals(123, rx.NumberReceived,
                        ENTRANTS[e] + ' entrant, DL1ABC 599 123: the serial');
            accepted := Enter('DL1ABC', '123', rx);
            CheckTrue(accepted, ENTRANTS[e] + ' entrant, DL1ABC 123 is taken: ' +
                      string(ExchangeErrorMessage));
            CheckEquals(123, rx.NumberReceived,
                        ENTRANTS[e] + ' entrant, DL1ABC 123: the serial');

            (* ...AND NOTHING ELSE: a letter word is no serial. *)
            accepted := Enter('DL1ABC', '599 XQZ', rx);
            CheckFalse(accepted, ENTRANTS[e] + ' entrant, DL1ABC 599 XQZ is refused');
            end;

         (* THE DISTRICT IS THE MULTIPLIER -- on an empty sheet, as LogContact
            would ask it. *)
         accepted := Enter('UA3ABC', '599 TB02', rx);
         CheckTrue(accepted, 'UA3ABC 599 TB02 is taken');
         mo.ClearAllMults;
         Sheet.SetMultFlags(rx);
         CheckTrue(rx.DomesticMult, 'UA3ABC 599 TB02: a new district multiplier');
         CheckEquals('TB02', UpperCase(string(rx.DomMultQTH)), 'UA3ABC 599 TB02: the multiplier key');
         mo.ClearAllMults;
      finally
         RestoreSession;
      end;
   finally
      mo.Free;
      mo := savedSheet;
   end;
end;

procedure TRDAExchangeTests.RunAllTests;
begin
   Test_TheShippedFileIsTheAwardsListThroughTheLoader;
   Test_TheRDACNamesItsFileAndStatesNoShape;
   Test_RealEngineTakesAListedDistrictOrASerial;
end;

end.
