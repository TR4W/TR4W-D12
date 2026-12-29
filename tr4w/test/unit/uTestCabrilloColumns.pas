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

(* THE TWO CABRILLO EXCHANGE COLUMNS EVERY CONTEST WRITES, AT EVERY ROSTER
  STATION -- M11 S9c, 2026-10-14 (docs/CONTEST_FACTORY_M11_PLAN.md S9c).

  WHY IT EXISTS. S9c moves the fourth exchange-shape machine,
  uCabrilloExchange.FormatCabrilloExchangeOfKind (the `case` over the
  session's exchange shape that built the sent and received columns of a
  QSO: line), into the classes: each states its two columns by calling named
  helpers in uCabrilloExchange. The corpus sees thirteen contests' columns
  and the matrix a handful, so this pins ALL of them.

  HOW THE LITERALS WERE MADE. The OLD machine, run for every ContestType at
  the seven roster stations (uTestExchangeFields.TPinStation) with eight
  inputs, and the text it returned laid out below grouped by output (43
  groups; four move with the station). NOT from the new code: from the
  program as it stood before S9c, through the contest's
  FormatCabrilloSentExchange / FormatCabrilloReceivedExchange with the
  session's exchange in the context (uTestContestKindPin.Kinds). RUN GREEN
  AGAINST THE OLD CODE before anything moved, then the same tables green
  against the classes.

  THE EIGHT INPUTS (station, QSO and exporter context together):
    0  a full exchange     (FL, EL88AA, TOM, zone 5; his GA, BOB, serial 12)
    1  an empty one        (RST 59/58, serial 123 sent, nothing else)
    2  OVER-LONG values    (a 26-character state, a 10-character grid, long
                            names and a postal code; the first record)
    3  a state of TRC      (the one value two arms test)
    4  a contest title PGA (the other)
    5  negative serials    (-5 sent, -1 received; an all-digit state)
    6  no his-QTH selected (but a QTH on the QSO; no state; the first record)
    7  no QTH on the QSO   (but a DX QTH and a selected his-QTH)

  THE MARKER IS PART OF THE ORACLE. Fifteen registered contests (ALL JA,
  ARCI, County Hunter, FISTS, Grid Loc, JA Long Prefecture, Kids Day, NZ
  Field Day, POTA, QCWA, QCWA Golden, TEN-TEN, the UA4W Championship, WWL,
  Xmas) and the classless DUMMYCONTEST write CabrilloExchangeErrorMarker in
  both columns, because the machine never had an arm for their shape. They
  are pinned as they are.

  NEVER REGENERATE IT TO CLEAR A FAILURE -- the uTestContestKindPin rule. A
  failure means a contest's Cabrillo line changed. *)
unit uTestCabrilloColumns;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TCabrilloColumnsTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_EveryContestWritesItsPinnedColumns;
      procedure Test_EachHelperWritesItsColumn;
      procedure Test_TheBaseWritesTheMarker;
      procedure Test_SerialWidthIsTheLogs;
      procedure Test_TheALLJALineIsJARLsSample;
      procedure Test_CroatianSendsCountyOrITUZone;
   end;

implementation

uses
   SysUtils,
   VC,
   uContestBase,
   uCabrilloExchange,
   uTestContestObjects,
   uTestExchangeFields;

const
   VARIANTS = 8;

type
   TColumnHelper = function(const aMy: TMyStationExchange;
                            const aQso: ContestExchange;
                            const aCtx: TCabrilloQSOContext): string;

(* The eight inputs -- see the header. *)
function PinMy(aVariant: integer): TMyStationExchange;
begin
   Result := Default(TMyStationExchange);
   case aVariant of
      0, 4:
         begin
         Result.MyState := 'FL';
         Result.MyGrid := 'EL88AA';
         Result.MyName := 'TOM';
         Result.MyZone := '5';
         Result.MyBranchNumber := '5';
         Result.MyFDClass := '1D';
         Result.MySection := 'WCF';
         Result.MyCheck := '84';
         Result.MyPrec := 'A';
         Result.MyFOCNumber := '1234';
         Result.MyPostalCode := '33701';
         Result.MyPark := 'K-1234';
         end;
      1:
         begin
         (* Everything empty. *)
         end;
      2:
         begin
         Result.MyState := 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
         Result.MyGrid := 'EL88AA55JJ';
         Result.MyName := 'TOMASZ-THE-VERY-LONG-NAME';
         Result.MyZone := '12';
         Result.MyBranchNumber := '12';
         Result.MyFDClass := '1D';
         Result.MySection := 'WCF';
         Result.MyCheck := '84';
         Result.MyPrec := 'A';
         Result.MyFOCNumber := '1234567890';
         Result.MyPostalCode := 'AB12CD34EF56GH78IJ90KL';
         Result.MyPark := 'K-12345678901';
         end;
      3:
         begin
         Result.MyState := 'TRC';
         Result.MyGrid := 'EL88AA';
         Result.MyName := 'TOM';
         Result.MyZone := '5';
         Result.MyBranchNumber := '5';
         end;
      5:
         begin
         Result.MyState := '99';
         Result.MyGrid := 'EL88AA';
         Result.MyName := 'TOM';
         Result.MyZone := '5';
         Result.MyBranchNumber := '5';
         Result.MyFDClass := '1D';
         Result.MySection := 'WCF';
         Result.MyCheck := '84';
         Result.MyPrec := 'A';
         Result.MyFOCNumber := '1234';
         end;
      6:
         begin
         Result.MyZone := '9';
         Result.MyBranchNumber := '9';
         Result.MyName := 'TOM';
         Result.MyGrid := 'EL88AA';
         Result.MyPostalCode := '33701';
         end;
      7:
         begin
         Result.MyState := 'FL';
         Result.MyZone := '5';
         Result.MyBranchNumber := '5';
         Result.MyName := 'TOM';
         Result.MyGrid := 'EL88AA';
         end;
   end;
end;

function PinQso(aVariant: integer): ContestExchange;
begin
   Result.Clear;
   Result.RSTSent := 599;
   Result.RSTReceived := 579;
   Result.NumberSent := 7;
   Result.NumberReceived := 12;
   Result.Zone := 14;
   Result.Age := 33;
   Result.Name := 'BOB';
   Result.QTHString := 'GA';
   Result.DXQTH := 'DL';
   Result.DomMultQTH := 'GA';
   Result.Power := '100';
   Result.ceClass := '2A';
   Result.Precedence := 'B';
   Result.Check := 77;
   case aVariant of
      1:
         begin
         Result.RSTSent := 59;
         Result.RSTReceived := 58;
         Result.NumberSent := 123;
         Result.NumberReceived := 0;
         Result.Zone := 0;
         Result.Age := 0;
         Result.Name := '';
         Result.QTHString := '';
         Result.DXQTH := '';
         Result.DomMultQTH := '';
         Result.Power := '';
         Result.ceClass := '';
         Result.Precedence := #0;
         Result.Check := 0;
         end;
      2:
         begin
         Result.NumberSent := 4567;
         Result.NumberReceived := 4567;
         Result.Zone := 40;
         Result.Age := 99;
         Result.Name := 'TOMASZ-THE';
         Result.QTHString := 'ABCDEFGHIJ';
         Result.DXQTH := 'ABCDEF';
         Result.Power := '123456';
         end;
      3:
         begin
         Result.QTHString := 'TRC';
         end;
      5:
         begin
         Result.NumberSent := -5;
         Result.NumberReceived := -1;
         end;
      6:
         begin
         Result.QTHString := 'XY';
         Result.DXQTH := 'ZZ';
         Result.DomMultQTH := '';
         end;
      7:
         begin
         Result.QTHString := '';
         Result.DXQTH := 'ZZ';
         Result.DomMultQTH := '';
         end;
   end;
end;

function PinCtx(aVariant: integer): TCabrilloQSOContext;
begin
   Result := Default(TCabrilloQSOContext);
   Result.RSTSent := '599';
   Result.RSTReceived := '579';
   Result.HisQTH := 'GA';
   Result.PreviousQTH := 'PQ12';
   Result.PreviousNumberReceived := 321;
   Result.RecordNumber := 2;
   Result.ContestTitle := '';
   case aVariant of
      1:
         begin
         Result.RSTSent := '59';
         Result.RSTReceived := '58';
         Result.HisQTH := '';
         Result.PreviousQTH := '';
         Result.PreviousNumberReceived := 0;
         end;
      2:
         begin
         Result.HisQTH := 'ABCDEFGHIJ';
         Result.PreviousQTH := 'ABCDEFGHIJ';
         Result.PreviousNumberReceived := 4567;
         Result.RecordNumber := 1;
         end;
      3:
         begin
         Result.HisQTH := 'TRC';
         end;
      4:
         begin
         Result.ContestTitle := 'PGA';
         end;
      5:
         begin
         Result.PreviousNumberReceived := -3;
         end;
      6:
         begin
         Result.HisQTH := '';
         Result.RecordNumber := 1;
         end;
      7:
         begin
         Result.HisQTH := 'GA';
         end;
   end;
end;

(* WHAT THE PROGRAM ANSWERS -- PostUnit asks the contest object that holds the
   station for the two columns. BEFORE THE MOVE the context carried the
   session's exchange, resolved the way start-up resolves it: the trait, and
   the contest's DescribeSession over it (uTestContestKindPin.Kinds) -- the
   run that made the literals. *)
procedure ProgramColumns(aContest: ContestType; const aStation: TStationContext;
                         aVariant: integer; out aSent, aRec: string);
var
   obj: TContestBase;
   ctx: TCabrilloQSOContext;
begin
   ctx := PinCtx(aVariant);
   obj := Make(aContest, aStation);
   try
      aSent := obj.FormatCabrilloSentExchange(PinMy(aVariant), PinQso(aVariant), ctx);
      aRec := obj.FormatCabrilloReceivedExchange(PinMy(aVariant), PinQso(aVariant), ctx);
   finally
      obj.Free;
      end;
end;

(* The eight literals of one group, by variant. *)
procedure Take(aVariant: integer; const aSents, aRecs: array of string;
               out aSent, aRec: string);
begin
   aSent := aSents[aVariant];
   aRec := aRecs[aVariant];
end;

(* THE PINNED COLUMNS, laid out from the old machine's output. *)
procedure PinnedColumns(aContest: ContestType; aStation: TPinStation;
                        aVariant: integer; out aSent, aRec: string);
begin
   aSent := '<not pinned>';
   aRec := '<not pinned>';
   case aContest of
      NZFIELDDAY:
         begin
         (* RS(T), serial, branch -- issue 368. Serial and zone variants as
            the CQ WW and APSPRINT rows above: the branch is MY BRANCH NUMBER
            (issue 320) / the record's zone, two digits. *)
         Take(aVariant,
              ['599 007 05 ',
               '59  123 00 ',
               '599 4567 12 ',
               '599 007 05 ',
               '599 007 05 ',
               '599 -05 05 ',
               '599 007 09 ',
               '599 007 05 '],
              ['579 012 14',
               '58  000 00',
               '579 4567 40',
               '579 012 14',
               '579 012 14',
               '579 4294967295 14',
               '579 012 14',
               '579 012 14'],
              aSent, aRec);
         end;
      ALLJA:
         begin
         (* RST, then prefecture and power letter as one word, sent and
            received (issue 361; JARL logs both reports, and Q1 joins the
            letter). The shared fixture states no MY PREFECTURE or MY POWER
            CLASS, so only the sent RST shows; the filled line is
            Test_TheALLJALineIsJARLsSample's. The received number is the QTH
            text with no resolved DomesticQTH. *)
         Take(aVariant,
              ['599      ',
               '59       ',
               '599      ',
               '599      ',
               '599      ',
               '599      ',
               '599      ',
               '599      '],
              (* The received class is the record's Power field since
                 2026-11-24 (the fixture's '100', '123456'), no longer its
                 Precedence ('B'); Precedence is read only when Power is
                 empty, and variant 1 has neither. *)
              ['579 GA100',
               '58      ',
               '579 ABCDEFGHIJ123456',
               '579 TRC100',
               '579 GA100',
               '579 GA100',
               '579 XY100',
               '579 100 '],
              aSent, aRec);
         end;
      DUMMYCONTEST, ARCI, COUNTYHUNTER, FISTS, GRIDLOC, JALONGPREFECT,
      KIDSDAY, POTA, QCWA, QCWAGOLDEN, TENTEN, UA4WCHAMPIONSHIP, WWL,
      XMAS:
         begin
         Take(aVariant,
              ['ERROR EXCHANGE NOT HANDLED',
               'ERROR EXCHANGE NOT HANDLED',
               'ERROR EXCHANGE NOT HANDLED',
               'ERROR EXCHANGE NOT HANDLED',
               'ERROR EXCHANGE NOT HANDLED',
               'ERROR EXCHANGE NOT HANDLED',
               'ERROR EXCHANGE NOT HANDLED',
               'ERROR EXCHANGE NOT HANDLED'],
              ['ERROR EXCHANGE NOT HANDLED',
               'ERROR EXCHANGE NOT HANDLED',
               'ERROR EXCHANGE NOT HANDLED',
               'ERROR EXCHANGE NOT HANDLED',
               'ERROR EXCHANGE NOT HANDLED',
               'ERROR EXCHANGE NOT HANDLED',
               'ERROR EXCHANGE NOT HANDLED',
               'ERROR EXCHANGE NOT HANDLED'],
              aSent, aRec);
         end;
      SEVENQP, ArizonaQsoParty, NEWENGLANDQSO, SALMONRUN, TEXASQSOPARTY:
         begin
         if aStation in [psUS, psVE, psDX, psPA, psKH6, psJA] then
            begin
            Take(aVariant,
                 ['599 FL     ',
                  '59  DX     ',
                  '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                  '599 TRC    ',
                  '599 FL     ',
                  '599 99     ',
                  '599 DX     ',
                  '599 FL     '],
                 ['579 GA     ',
                  '58  DX     ',
                  '579 ABCDEFGHIJ',
                  '579 TRC    ',
                  '579 GA     ',
                  '579 GA     ',
                  '579        ',
                  '579 DX     '],
                 aSent, aRec);
            end
         else if aContest in [SALMONRUN, TEXASQSOPARTY, ArizonaQsoParty] then
            begin
            (* 2026-11-20: a Washington, Texas or Arizona entrant's DX station
               is its DX QTH, the country it sent, when no domestic QTH is held --
               CabrilloReceivedRSTDomesticQTHOrDXQTH. These records hold no
               DomesticQTH, so every input prints its DX QTH or DX. *)
            Take(aVariant,
                 ['599 FL     ',
                  '59         ',
                  '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                  '599 TRC    ',
                  '599 FL     ',
                  '599 99     ',
                  '599        ',
                  '599 FL     '],
                 ['579 DL     ',
                  '58  DX     ',
                  '579 ABCDE  ',
                  '579 DL     ',
                  '579 DL     ',
                  '579 DL     ',
                  '579 ZZ     ',
                  '579 ZZ     '],
                 aSent, aRec);
            end
         else
            begin
            Take(aVariant,
                 ['599 FL     ',
                  '59         ',
                  '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                  '599 TRC    ',
                  '599 FL     ',
                  '599 99     ',
                  '599        ',
                  '599 FL     '],
                 ['579 GA     ',
                  '58  DX     ',
                  '579 ABCDEFGHIJ',
                  '579 TRC    ',
                  '579 GA     ',
                  '579 GA     ',
                  '579        ',
                  '579 ZZ     '],
                 aSent, aRec);
            end;
         end;
      ALLASIANCW, ALLASIANSSB, YOTA:
         begin
         Take(aVariant,
              ['599 FL     ',
               '59         ',
               '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
               '599 TRC    ',
               '599 FL     ',
               '599 99     ',
               '599        ',
               '599 FL     '],
              ['579 33     ',
               '58  0      ',
               '579 99     ',
               '579 33     ',
               '579 33     ',
               '579 33     ',
               '579 33     ',
               '579 33     '],
              aSent, aRec);
         end;
      APSPRINT, BALTIC, CQM, CQWPXCW, CQWPXSSB, CQWPXRTTY, MARCONIMEMORIAL,
      MINITEST, MINI80, MINI40, OCEANIADXCW, OCEANIADXSSB, REGION1FIELDDAY,
      REGION1FIELDDAY_RCC_CW, REGION1FIELDDAY_RCC_SSB, SACCW, YBDX, SACSSB, UCG,
      DARCWAEDCCW, DARCWAEDCSSB, SASPRINT, MWC:
         begin
         Take(aVariant,
              ['599 007 ',
               '59  123 ',
               '599 4567 ',
               '599 007 ',
               '599 007 ',
               '599 -05 ',
               '599 007 ',
               '599 007 '],
              ['579 012',
               '58  000',
               '579 4567',
               '579 012',
               '579 012',
               '579 4294967295',
               '579 012',
               '579 012'],
              aSent, aRec);
         end;
      ARI_DX, ARRL10, CIS, HADX, YUDX, HELVETIA, OKDX, CANADA_WINTER, RDA,
      RUSSIANDX, SPDX, UKRAINIAN, DARCXMAS, WAG, YODX,
      ARKTIKA_SPRING, UNDX, KINGOFSPAINCW, KINGOFSPAINSSB, REFCW, REFSSB,
      CANADA_DAY, ARRL_RTTY_ROUNDUP, OKOMSSB:
         begin
         Take(aVariant,
              ['599 FL     ',
               '59   0123   ',
               '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
               '599 TRC    ',
               '599 FL     ',
               '599 99     ',
               '599  0007   ',
               '599 FL     '],
              ['579 GA ',
               '58  000',
               '579 ABCDEFGHIJ',
               '579 TRC',
               '579 GA ',
               '579 GA ',
               '579    ',
               '579 012'],
              aSent, aRec);
         end;
      ARRLDIGI:
         begin
         (* WE SEND FOUR CHARACTERS -- rule 4.1, "4-digit Maidenhead grid
            square locator" (docs/ContestRules/ARRL/Digital-Rules.pdf). The
            fixture's six and ten are cut; what he sent is written as logged. *)
         Take(aVariant,
              ['EL88       ',
               '           ',
               'EL88       ',
               'EL88       ',
               'EL88       ',
               'EL88       ',
               'EL88       ',
               'EL88       '],
              ['GA         ',
               '           ',
               'ABCDEFGHIJ ',
               'TRC        ',
               'GA         ',
               'GA         ',
               '           ',
               'GA         '],
              aSent, aRec);
         end;
      MAKROTHEN, BATAVIA_FT8:
         begin
         Take(aVariant,
              ['EL88AA     ',
               '           ',
               'EL88AA55JJ ',
               'EL88AA     ',
               'EL88AA     ',
               'EL88AA     ',
               'EL88AA     ',
               'EL88AA     '],
              ['GA         ',
               '           ',
               'ABCDEFGHIJ ',
               'TRC        ',
               'GA         ',
               'GA         ',
               '           ',
               'GA         '],
              aSent, aRec);
         end;
      ARRL160:
         begin
         (* THE RECEIVED COLUMN MOVED ON PURPOSE -- issue 333, 2026-11-16:
            ARRL 160 decides domestic-or-DX by the record's DomesticQTH, not
            its QTHString (NY4I on #275). These eight QSOs carry a QTHString
            and NO DomesticQTH -- no table resolved them -- so each is now a
            DX record: its DX QTH (DL, ZZ, and ABCDE -- the record's DXQTH
            holds five characters of the input's ABCDEF) for an entrant who counts
            DXCC, DX for the others. The old column printed the QTHString
            through the exporter's HisQTH, and BLANK for variant 6 (a QTH
            typed, none resolved). The sent column is unchanged. *)
         if aStation in [psUS, psVE, psHost, psKH6] then
            begin
            Take(aVariant,
                 ['599 FL     ',
                  '59         ',
                  '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                  '599 TRC    ',
                  '599 FL     ',
                  '599 99     ',
                  '599        ',
                  '599 FL     '],
                 ['579 DL     ',
                  '58  DX     ',
                  '579 ABCDE  ',
                  '579 DL     ',
                  '579 DL     ',
                  '579 DL     ',
                  '579 ZZ     ',
                  '579 ZZ     '],
                 aSent, aRec);
            end
         else
            begin
            Take(aVariant,
                 ['599 FL     ',
                  '59  DX     ',
                  '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                  '599 TRC    ',
                  '599 FL     ',
                  '599 99     ',
                  '599 DX     ',
                  '599 FL     '],
                 ['579 DX     ',
                  '58  DX     ',
                  '579 DX     ',
                  '579 DX     ',
                  '579 DX     ',
                  '579 DX     ',
                  '579 DX     ',
                  '579 DX     '],
                 aSent, aRec);
            end;
         end;
      ARRLDXCW, ARRLDXSSB, OLDNEWYEAR:
         begin
         Take(aVariant,
              ['599 FL     ',
               '59         ',
               '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
               '599 TRC    ',
               '599 FL     ',
               '599 99     ',
               '599        ',
               '599 FL     '],
              ['579 100    ',
               '58         ',
               '579 123456 ',
               '579 100    ',
               '579 100    ',
               '579 100    ',
               '579 100    ',
               '579 100    '],
              aSent, aRec);
         end;
      ARRLSSCW, ARRLSSSSB:
         begin
         Take(aVariant,
              ['7    A 84 WCF ',
               '123        ',
               '4567 A 84 WCF ',
               '7          ',
               '7    A 84 WCF ',
               '-5   A 84 WCF ',
               '7          ',
               '7          '],
              ['12   B 77 GA ',
               '0      00    ',
               '4567 B 77 ABCDEFGHIJ',
               '12   B 77 TRC',
               '12   B 77 GA ',
               '0    B 77 GA ',
               '12   B 77    ',
               '12   B 77 GA '],
              aSent, aRec);
         end;
      ARRLVHFJAN, ARRLVHFJUN, ARRLVHFSEP, CQVHF, STEWPERRY:
         begin
         Take(aVariant,
              ['599 EL88AA ',
               '59         ',
               '599 EL88AA55JJ',
               '599 EL88AA ',
               '599 EL88AA ',
               '599 EL88AA ',
               '599 EL88AA ',
               '599 EL88AA '],
              ['579 GA     ',
               '58         ',
               '579 ABCDEFGHIJ',
               '579 TRC    ',
               '579 GA     ',
               '579 GA     ',
               '579        ',
               '579 GA     '],
              aSent, aRec);
         end;
      RU3AXMEMORIAL:
         begin
         (* Issue 57, rule 4 (2025): RS(T) + the FOUR-character grid sent,
            and the received GRID (QTHString), never the domestic QTH the
            context carries (the oblast, for this contest). *)
         Take(aVariant,
              ['599 EL88   ',
               '59         ',
               '599 EL88   ',
               '599 EL88   ',
               '599 EL88   ',
               '599 EL88   ',
               '599 EL88   ',
               '599 EL88   '],
              ['579 GA     ',
               '58         ',
               '579 ABCDEFGHIJ',
               '579 TRC    ',
               '579 GA     ',
               '579 GA     ',
               '579 XY     ',
               '579        '],
              aSent, aRec);
         end;
      BWQP, GENERALQSO:
         begin
         Take(aVariant,
              ['599 TOM   FL     ',
               '59               ',
               '599 TOMASZ-THE-VERY-LONG-NAME ABCDEFGHIJKLMNOPQRSTUVWXYZ',
               '599 TOM   TRC    ',
               '599 TOM   FL     ',
               '599 TOM   99     ',
               '599 TOM          ',
               '599 TOM   FL     '],
              ['579 BOB   GA     ',
               '58               ',
               '579 TOMASZ-THE ABCDEFGHIJ',
               '579 BOB   TRC    ',
               '579 BOB   GA     ',
               '579 BOB   GA     ',
               '579 BOB          ',
               '579 BOB   GA     '],
              aSent, aRec);
         end;
      CALQSOPARTY:
         begin
         Take(aVariant,
              ['7    FL    ',
               '123  DX    ',
               '4567 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
               '7    TRC   ',
               '7    FL    ',
               '-5   99    ',
               '7    DX    ',
               '7    FL    '],
              ['0012 GA    ',
               '0000 DX    ',
               '4567 ABCDEFGHIJ',
               '0012 TRC   ',
               '0012 GA    ',
               '4294967295 GA    ',
               '0012 DX    ',
               '0012 DX    '],
              aSent, aRec);
         end;
      CROATIAN:
         begin
         (* SENT: THE ITU ZONE, WHATEVER MY STATE SAYS -- NY4I, 2026-12-15
            (sponsor; DXLog 9ADX.txt *9A>EXCHANGE/MYITUZONE). None of the
            roster stations is Croatian, so MY STATE is never sent here;
            Test_CroatianSendsCountyOrITUZone pins the 9A side. Received:
            the shared arm's literals, unchanged. *)
         Take(aVariant,
              ['599 5      ',
               '59  0      ',
               '599 12     ',
               '599 5      ',
               '599 5      ',
               '599 5      ',
               '599 9      ',
               '599 5      '],
              ['579 GA     ',
               '58  0      ',
               '579 ABCDEFGHIJ',
               '579 TRC    ',
               '579 GA     ',
               '579 GA     ',
               '579        ',
               '579 14     '],
              aSent, aRec);
         end;
      CQ160CW, CQ160SSB, GAGARINCUP, IARU, KCJ, LZDX, OZCR_O, OZCR_Z,
      WWPMC, WRTC, BSCI, IRTS, EUDX:
         begin
         Take(aVariant,
              ['599 FL     ',
               '59  0      ',
               '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
               '599 TRC    ',
               '599 FL     ',
               '599 99     ',
               '599 9      ',
               '599 FL     '],
              ['579 GA     ',
               '58  0      ',
               '579 ABCDEFGHIJ',
               '579 TRC    ',
               '579 GA     ',
               '579 GA     ',
               '579        ',
               '579 14     '],
              aSent, aRec);
         end;
      CQWWCW, CQWWSSB, EUROPEANHFC, GACWWWSACW, JTDX, KVP, WWIH:
         begin
         Take(aVariant,
              ['599 05     ',
               '59  00     ',
               '599 12     ',
               '599 05     ',
               '599 05     ',
               '599 05     ',
               '599 09     ',
               '599 05     '],
              ['579 14     ',
               '58  00     ',
               '579 40     ',
               '579 14     ',
               '579 14     ',
               '579 14     ',
               '579 14     ',
               '579 14     '],
              aSent, aRec);
         end;
      CUPRFCW, CUPRFSSB, CUPRFDIG:
         begin
         Take(aVariant,
              ['007 FL     ',
               '123        ',
               '4567 ABCD   ',
               '007 TRC    ',
               '007 FL     ',
               '-05 99     ',
               '007        ',
               '007 FL     '],
              ['0012 GA    ',
               '0000       ',
               '4567 ABCDEFGHIJ',
               '0012 TRC   ',
               '0012 GA    ',
               '4294967295 GA    ',
               '0012       ',
               '0012 GA    '],
              aSent, aRec);
         end;
      CUPURAL, UKRAINECHAMPIONSHIP:
         begin
         Take(aVariant,
              ['FL   0007  ',
               '     0123  ',
               'ABCDEFGHIJKLMNOPQRSTUVWXYZ 4567  ',
               'TRC  0007  ',
               'FL   0007  ',
               '99   -0005 ',
               '     0007  ',
               'FL   0007  '],
              ['GA   0012  ',
               '     0000  ',
               'ABCDEFGHIJ 4567  ',
               'TRC  0012  ',
               'GA   0012  ',
               'GA   4294967295',
               '     0012  ',
               'GA   0012  '],
              aSent, aRec);
         end;
      EUSPRINT_SPRING_CW, CWOPEN, EUSPRINT_SPRING_SSB, EUSPRINT_AUTUMN_CW,
      EUSPRINT_AUTUMN_SSB, MST:
         begin
         Take(aVariant,
              ['7   TOM    ',
               '123        ',
               '4567 TOMASZ-THE-VERY-LONG-NAME',
               '7   TOM    ',
               '7   TOM    ',
               '-5  TOM    ',
               '7   TOM    ',
               '7   TOM    '],
              ['12  BOB    ',
               '0          ',
               '4567 TOMASZ-THE',
               '12  BOB    ',
               '12  BOB    ',
               '4294967295 BOB    ',
               '12  BOB    ',
               '12  BOB    '],
              aSent, aRec);
         end;
      EUROPEANVHF, TESLA, RADIOVHFFD, OZHCRVHF, RTC:
         begin
         Take(aVariant,
              ['599 0007 EL88AA ',
               '59  0123        ',
               '599 4567 EL88AA55JJ',
               '599 0007 EL88AA ',
               '599 0007 EL88AA ',
               '599 -0005 EL88AA ',
               '599 0007 EL88AA ',
               '599 0007 EL88AA '],
              ['579 0012 GA     ',
               '58  0000        ',
               '579 4567 ABCDEFGHIJ',
               '579 0012 TRC    ',
               '579 0012 GA     ',
               '579 4294967295 GA     ',
               '579 0012        ',
               '579 0012 GA     '],
              aSent, aRec);
         end;
      ARRLFIELDDAY, WINTERFIELDDAY:
         begin
         Take(aVariant,
              ['1D  WCF     ',
               '            ',
               '1D  WCF     ',
               '            ',
               '1D  WCF     ',
               '1D  WCF     ',
               '            ',
               '            '],
              ['2A  GA     ',
               '           ',
               '2A  ABCDEFGHIJ',
               '2A  TRC    ',
               '2A  GA     ',
               '2A  GA     ',
               '2A  XY     ',
               '2A         '],
              aSent, aRec);
         end;
      FOCMARATHON:
         begin
         Take(aVariant,
              ['599 1234   ',
               '59         ',
               '599 1234567890',
               '599        ',
               '599 1234   ',
               '599 1234   ',
               '599        ',
               '599        '],
              ['579 100    ',
               '58         ',
               '579 123456 ',
               '579 100    ',
               '579 100    ',
               '579 100    ',
               '579 100    ',
               '579 100    '],
              aSent, aRec);
         end;
      FLORIDAQSOPARTY:
         begin
         Take(aVariant,
              ['599 FL     ',
               '59         ',
               '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
               '599 TRC    ',
               '599 FL     ',
               '599 99     ',
               '599        ',
               '599 FL     '],
              ['579 GA     ',
               '58  DX     ',
               '579 ABCDEFGHIJ',
               '579 TRC    ',
               '579 GA     ',
               '579 GA     ',
               '579 XY     ',   (* what was logged (2026-11-27): these *)
               '579 ZZ     '],  (* two were pinned blank, the defect   *)
              aSent, aRec);
         (* "DX (including KP4, etc.) operators send DXCC prefix" -- the
            sponsor's rule (audit 2026-11-20, by hand): a station that states
            no location (variants 1 and 6) sends its own country. *)
         if aVariant = 1 then
            begin
            aSent := '59  ' + Format('%-7s', [PinStation(aStation, FLORIDAQSOPARTY).MyCountry]);
            end
         else if aVariant = 6 then
            begin
            aSent := '599 ' + Format('%-7s', [PinStation(aStation, FLORIDAQSOPARTY).MyCountry]);
            end;
         end;
      UKEI:
         begin
         Take(aVariant,
              ['599 0007     FL      ',
               '59  0123             ',
               '599 4567 ABCDEFGHIJKLMNOPQRSTUVWXYZ      ',
               '599 7TRC   ',
               '599 007FL     ',
               '599 -0005     99      ',
               '599 0007             ',
               '599 0007     FL      '],
              ['579 0012   GA',
               '58  0000   --',
               '579 4567 ABCDEFGHIJ',
               '579   12TRC     ',
               '579  012GA',
               '579 -0001   GA',
               '579 0012     ',
               '579 0012   --'],
              aSent, aRec);
         end;
      INTERNETSPRINT, NASPRINTCW, SPRINTSSB, NASPRINTRTTY, NCCCSPRINT:
         begin
         Take(aVariant,
              ['7    TOM     FL      ',
               '123          DX      ',
               '4567 TOMASZ-THE-VERY-LONG-NAME ABCDEFGHIJKLMNOPQRSTUVWXYZ',
               '7    TOM     TRC     ',
               '7    TOM     FL      ',
               '-5   TOM     99      ',
               '7    TOM     DX      ',
               '7    TOM     FL      '],
              ['12   BOB   GA  ',
               '0          DX  ',
               '4567 TOMASZ-THE ABCDEFGHIJ',
               '12   BOB   TRC ',
               '12   BOB   GA  ',
               '4294967295 BOB   GA  ',
               '12   BOB       ',
               '12   BOB   DX  '],
              aSent, aRec);
         end;
      IOTA:
         begin
         Take(aVariant,
              ['599 0007     FL      ',
               '59  0123             ',
               '599 4567 ABCDEFGHIJKLMNOPQRSTUVWXYZ      ',
               '599 7TRC   ',
               '599 007FL     ',
               '599 -0005     99      ',
               '599 0007             ',
               '599 0007     FL      '],
              ['579 0012   GA',
               '58  0000 ------',
               '579 4567 ABCDEFGHIJ',
               '579   12TRC     ',
               '579  012GA',
               '579 -0001   GA',
               '579 0012 ------',
               '579 0012   GA'],
              aSent, aRec);
         end;
      JIDXCW, JIDXSSB:
         begin
         if aStation in [psUS, psVE, psDX, psHost, psPA, psKH6] then
            begin
            Take(aVariant,
                 ['599 5      ',
                  '59  0      ',
                  '599 12     ',
                  '599 5      ',
                  '599 5      ',
                  '599 5      ',
                  '599 9      ',
                  '599 5      '],
                 ['579 GA     ',
                  '58         ',
                  '579 ABCDEFGHIJ',
                  '579 TRC    ',
                  '579 GA     ',
                  '579 GA     ',
                  '579        ',
                  '579 GA     '],
                 aSent, aRec);
            end
         else
            begin
            Take(aVariant,
                 ['599 05     ',
                  '59  00     ',
                  '599 12     ',
                  '599 05     ',
                  '599 05     ',
                  '599 05     ',
                  '599 09     ',
                  '599 05     '],
                 ['579 14     ',
                  '58  00     ',
                  '579 40     ',
                  '579 14     ',
                  '579 14     ',
                  '579 14     ',
                  '579 14     ',
                  '579 14     '],
                 aSent, aRec);
            end;
         end;
      (* COLORADO since its 2026 rules (2026-12-20): RST and QTH, no name; the
         real engine's column is pinned by uTestContestColoradoQP. *)
      DELAWAREQSOPARTY, COLORADOQSOPARTY:
         begin
         (* A DX entrant sends DX (2026-11-20 audit); the received column
            of a station with no domestic QTH is DX. *)
         Take(aVariant,
              ['599 FL     ',
               '59  DX     ',
               '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
               '599 TRC    ',
               '599 FL     ',
               '599 99     ',
               '599 DX     ',
               '599 FL     '],
              (* This table hands the writer a hand-set QTHString and no
                 DomesticQTH, so every received column is DX here; the
                 real engine's column is pinned by
                 uTestContestDelawareQP. *)
              ['579 DX     ',
               '58  DX     ',
               '579 DX     ',
               '579 DX     ',
               '579 DX     ',
               '579 DX     ',
               '579 DX     ',
               '579 DX     '],
              aSent, aRec);
         end;
      LABRE, IDAHOQSOPARTY, NEBRASKAQSO:
         begin
         Take(aVariant,
              ['599 FL     ',
               '59         ',
               '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
               '599 TRC    ',
               '599 FL     ',
               '599 99     ',
               '599        ',
               '599 FL     '],
              ['579 GA     ',
               '58  DX     ',
               '579 ABCDEFGHIJ',
               '579 TRC    ',
               '579 GA     ',
               '579 GA     ',
               '579        ',
               '579 ZZ     '],
              aSent, aRec);
         end;
      WISCONSINQSOPARTY:
         begin
         (* THE LOCATION ALONE (#88 round 2, 2026-10-26): the sponsor's
            Cabrillo page, "RST columns are not needed". The RST arm below
            with its four-character RST field taken off, nothing else.
            A Wisconsin entrant (psHost) writes the DOMESTIC QTH, else DX
            (2026-11-20: it accepts a DX station's typed country); these
            records hold no DomesticQTH, so every input is DX. *)
         if aStation = psHost then
            begin
            Take(aVariant,
                 ['FL     ',
                  'DX     ',
                  'ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                  'TRC    ',
                  'FL     ',
                  '99     ',
                  'DX     ',
                  'FL     '],
                 ['DX     ',
                  'DX     ',
                  'DX     ',
                  'DX     ',
                  'DX     ',
                  'DX     ',
                  'DX     ',
                  'DX     '],
                 aSent, aRec);
            end
         else
            begin
            Take(aVariant,
                 ['FL     ',
                  'DX     ',
                  'ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                  'TRC    ',
                  'FL     ',
                  '99     ',
                  'DX     ',
                  'FL     '],
                 ['GA     ',
                  'DX     ',
                  'ABCDEFGHIJ',
                  'TRC    ',
                  'GA     ',
                  'GA     ',
                  '       ',
                  'DX     '],
                 aSent, aRec);
            end;
         end;
      TENNESSEEQSOPARTY:
         begin
         (* A Tennessee entrant (psHost) writes the DOMESTIC QTH, else the DX
            QTH (2026-11-20), as the Washington and Texas entrants do. *)
         if aStation = psHost then
            begin
            Take(aVariant,
                 ['599 FL     ',
                  '59  DX     ',
                  '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                  '599 TRC    ',
                  '599 FL     ',
                  '599 99     ',
                  '599 DX     ',
                  '599 FL     '],
                 ['579 DL     ',
                  '58  DX     ',
                  '579 ABCDE  ',
                  '579 DL     ',
                  '579 DL     ',
                  '579 DL     ',
                  '579 ZZ     ',
                  '579 ZZ     '],
                 aSent, aRec);
            end
         else
            begin
            Take(aVariant,
                 ['599 FL     ',
                  '59  DX     ',
                  '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                  '599 TRC    ',
                  '599 FL     ',
                  '599 99     ',
                  '599 DX     ',
                  '599 FL     '],
                 ['579 GA     ',
                  '58  DX     ',
                  '579 ABCDEFGHIJ',
                  '579 TRC    ',
                  '579 GA     ',
                  '579 GA     ',
                  '579        ',
                  '579 DX     '],
                 aSent, aRec);
            end;
         end;
      MICHQSOPARTY, MOQSOPARTY, NCQSOPARTY, TOEC, NYQP, OHIOQSOPARTY,
      ALRS_UA1DZ_CUP, INQSOPARTY, BCQP, IN7QPNE:
         begin
         Take(aVariant,
              ['599 FL     ',
               '59  DX     ',
               '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
               '599 TRC    ',
               '599 FL     ',
               '599 99     ',
               '599 DX     ',
               '599 FL     '],
              ['579 GA     ',
               '58  DX     ',
               '579 ABCDEFGHIJ',
               '579 TRC    ',
               '579 GA     ',
               '579 GA     ',
               '579        ',
               '579 DX     '],
              aSent, aRec);
         end;
      (* "DX for non-W/VE" (issue 481): no MY STATE sends DX. *)
      MINNQSOPARTY:
         begin
         Take(aVariant,
              ['  TOM        FL  ',
               '             DX  ',
               '  TOMASZ-THE-VERY-LONG-NAME ABCDEFGHIJKLMNOPQRSTUVWXYZ',
               '  TOM        TRC ',
               '  TOM        FL  ',
               '  TOM        99  ',
               '  TOM        DX  ',
               '  TOM        FL  '],
              ['  BOB        GA  ',
               '                 ',
               '  TOMASZ-THE ABCDEFGHIJ',
               '  BOB        TRC ',
               '  BOB        GA  ',
               '  BOB        GA  ',
               '  BOB            ',
               '  BOB        GA  '],
              aSent, aRec);
         end;
      (* A name, and a state, a province or DX (2015 rules; issue 390). *)
      LQP:
         begin
         Take(aVariant,
              ['  TOM        FL  ',
               '             DX  ',
               '  TOMASZ-THE-VERY-LONG-NAME ABCDEFGHIJKLMNOPQRSTUVWXYZ',
               '  TOM        TRC ',
               '  TOM        FL  ',
               '  TOM        99  ',
               '  TOM        DX  ',
               '  TOM        FL  '],
              ['  BOB        GA  ',
               '             DX  ',
               '  TOMASZ-THE ABCDEFGHIJ',
               '  BOB        TRC ',
               '  BOB        GA  ',
               '  BOB        GA  ',
               '  BOB        DX  ',
               '  BOB        GA  '],
              aSent, aRec);
         end;
            NAQSOCW, NAQSOSSB, NAQSORTTY, CWOPS, SST:
         begin
         Take(aVariant,
              ['  TOM        FL  ',
               '                 ',
               '  TOMASZ-THE-VERY-LONG-NAME ABCDEFGHIJKLMNOPQRSTUVWXYZ',
               '  TOM        TRC ',
               '  TOM        FL  ',
               '  TOM        99  ',
               '  TOM            ',
               '  TOM        FL  '],
              ['  BOB        GA  ',
               '                 ',
               '  TOMASZ-THE ABCDEFGHIJ',
               '  BOB        TRC ',
               '  BOB        GA  ',
               '  BOB        GA  ',
               '  BOB            ',
               '  BOB        GA  '],
              aSent, aRec);
         end;
      NRAUBALTICCW, NRAUBALTICSSB, RSGB18, UBACW, UBASSB, CQIR:
         begin
         Take(aVariant,
              ['599 0007     FL      ',
               '59  0123             ',
               '599 4567 ABCDEFGHIJKLMNOPQRSTUVWXYZ      ',
               '599 7TRC   ',
               '599 007FL     ',
               '599 -0005     99      ',
               '599 0007             ',
               '599 0007     FL      '],
              ['579 0012   GA',
               '58  0000     ',
               '579 4567 ABCDEFGHIJ',
               '579   12TRC     ',
               '579  012GA',
               '579 -0001   GA',
               '579 0012     ',
               '579 0012   GA'],
              aSent, aRec);
         end;
      PACC:
         begin
         if aStation in [psUS, psVE, psDX, psHost, psKH6, psJA] then
            begin
            Take(aVariant,
                 ['599 7      ',
                  '59  123    ',
                  '599 4567   ',
                  '599 7      ',
                  '599 7      ',
                  '599 -5     ',
                  '599 7      ',
                  '599 7      '],
                 ['579 GA     ',
                  '58  DX     ',
                  '579 ABCDEFGHIJ',
                  '579 TRC    ',
                  '579 GA     ',
                  '579 GA     ',
                  '579        ',
                  '579 DX     '],
                 aSent, aRec);
            end
         else
            begin
            (* A DUTCH ENTRANT SENDS RST AND ITS PROVINCE, or RST and the
               serial when MY STATE is empty -- Q22 (NY4I, 2026-10-16,
               docs/CONTEST_FACTORY_OPEN_QUESTIONS.md), D7's
               RSTAndQSONumberOrDomesticQTHExchange arm. These eight were the
               serial ('599 7      ' ...) until then: the defect, pinned
               from the program as it stood at S9c. Changed by hand. *)
            Take(aVariant,
                 ['599 FL     ',
                  '59   0123   ',
                  '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                  '599 TRC    ',
                  '599 FL     ',
                  '599 99     ',
                  '599  0007   ',
                  '599 FL     '],
                 ['579 GA ',
                  '58  000',
                  '579 ABCDEFGHIJ',
                  '579 TRC',
                  '579 GA ',
                  '579 GA ',
                  '579    ',
                  '579 012'],
                 aSent, aRec);
            end;
         end;
      RAEM:
         begin
         Take(aVariant,
              ['0007 FL      ',
               '0123         ',
               '4567 ABCDEFGHIJKLMNOPQRSTUVWXYZ ',
               '0007 TRC     ',
               '0007 FL      ',
               '-0005 99      ',
               '0007         ',
               '0007 FL      '],
              ['0012 GA     ',
               '0000        ',
               '4567 ABCDEFGHIJ',
               '0012 TRC    ',
               '0012 GA     ',
               '4294967295 GA     ',
               '0012        ',
               '0012 GA     '],
              aSent, aRec);
         end;
      RFCHAMPIONSHIPCW, RFCHAMPIONSHIPSSB, R9W_UW9WK_MEMORIAL:
         begin
         Take(aVariant,
              ['  FL    0007 ',
               '      0123 ',
               '  ABCDEFGHIJKLMNOPQRSTUVWXYZ    4567 ',
               '  TRC    0007 ',
               '  FL    0007 ',
               '  99    -0005 ',
               '      0007 ',
               '  FL    0007 '],
              ['  14     012',
               '  0      000',
               '  40     4567',
               '  14     012',
               '  14     012',
               '  14     -001',
               '  14     012',
               '  14     012'],
              aSent, aRec);
         end;
      RFASCHAMPIONSHIPCW:
         begin
         Take(aVariant,
              ['FL  0007    ',
               '    0123    ',
               'ABCDEFGHIJKLMNOPQRSTUVWXYZ 4567    ',
               'TRC 0007    ',
               'FL  0007    ',
               '99  -0005    ',
               '    0007    ',
               'FL  0007    '],
              ['GA  0012',
               '    0000',
               'ABCDEFGHIJ 4567',
               'TRC 0012',
               'GA  0012',
               'GA  4294967295',
               '    0012',
               'GA  0012'],
              aSent, aRec);
         end;
      RSGB_ROPOCO_CW, RSGB_ROPOCO_SSB:
         begin
         Take(aVariant,
              ['599 PQ12      ',
               '59            ',
               '599 AB12CD34EF56GH78IJ90KL',
               '599 PQ12      ',
               '599 PQ12      ',
               '599 PQ12      ',
               '599 33701     ',
               '599 PQ12      '],
              ['579 GA        ',
               '58            ',
               '579 ABCDEFGHIJ',
               '579 TRC       ',
               '579 GA        ',
               '579 GA        ',
               '579 XY        ',
               '579           '],
              aSent, aRec);
         end;
      SOUTHAMERICANWW, CQMM:
         begin
         Take(aVariant,
              ['599 FL     ',
               '59         ',
               '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
               '599 TRC    ',
               '599 FL     ',
               '599 99     ',
               '599        ',
               '599 FL     '],
              ['579 GA     ',
               '58         ',
               '579 ABCDEFGHIJ',
               '579 TRC    ',
               '579 GA     ',
               '579 GA     ',
               '579 XY     ',
               '579        '],
              aSent, aRec);
         end;
      YOUTHCHAMPIONSHIPRF:
         begin
         Take(aVariant,
              ['FL 007 ',
               '   123 ',
               'ABCDEFGHIJKLMNOPQRSTUVWXYZ 4567 ',
               'TRC 007 ',
               'FL 007 ',
               '99 -05 ',
               '   007 ',
               'FL 007 '],
              [' 33  0012',
               ' 0   0000',
               ' 99  4567',
               ' 33  0012',
               ' 33  0012',
               ' 33  -001',
               ' 33  0012',
               ' 33  0012'],
              aSent, aRec);
         end;
      PCC:
         begin
         Take(aVariant,
              ['599  0007   ',
               '59   0123   ',
               '599  4567   ',
               '599  0007   ',
               '599  0007   ',
               '599  4294967291/M   ',
               '599  0007   ',
               '599  0007   '],
              ['579 GA ',
               '58  000',
               '579 ABCDEFGHIJ',
               '579 TRC',
               '579 GA ',
               '579 GA ',
               '579    ',
               '579 012'],
              aSent, aRec);
         end;
      RADIOMEMORY:
         begin
         Take(aVariant,
              ['599 FL              ',
               '59                  ',
               '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
               '599 TRC             ',
               '599 FL              ',
               '599 99              ',
               '599                 ',
               '599 FL              '],
              ['579 33 GA',
               '58  0 ',
               '579 99 ABCDEFGHIJ',
               '579 33 TRC',
               '579 33 GA',
               '579 33 GA',
               '579 33 ',
               '579 33 GA'],
              aSent, aRec);
         end;
      DARC10M:
         begin
         Take(aVariant,
              ['599 0007     FL      ',
               '59  0123             ',
               '599 4567 ABCDEFGHIJKLMNOPQRSTUVWXYZ      ',
               '599 7TRC   ',
               '599 007FL     ',
               '599 -0005     99      ',
               '599 0007             ',
               '599 0007     FL      '],
              ['579 0012  GA',
               '58  0000    ',
               '579 4567 ABCDEFGHIJ',
               '579 0012 TRC',
               '579 0012  GA',
               '579 -0001  GA',
               '579 0012    ',
               '579 0012  GA'],
              aSent, aRec);
         end;
      CQWWRTTY:
         begin
         Take(aVariant,
              ['599 05 FL  ',
               '59  00 DX  ',
               '599 12 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
               '599 05 TRC ',
               '599 05 FL  ',
               '599 05 99  ',
               '599 09 DX  ',
               '599 05 FL  '],
              ['579 14 GA ',
               '58  00 DX ',
               '579 40 ABCDEFGHIJ',
               '579 14 TRC',
               '579 14 GA ',
               '579 14 GA ',
               '579 14    ',
               '579 14 DX '],
              aSent, aRec);
         end;
      RADIOYOC:
         begin
         (* Q136 (2026-10-22): the age (MY STATE) + serial exchange, the
            Youth Championship RF's helpers -- its rows. *)
         Take(aVariant,
              ['FL 007 ',
               '   123 ',
               'ABCDEFGHIJKLMNOPQRSTUVWXYZ 4567 ',
               'TRC 007 ',
               'FL 007 ',
               '99 -05 ',
               '   007 ',
               'FL 007 '],
              [' 33  0012',
               ' 0   0000',
               ' 99  4567',
               ' 33  0012',
               ' 33  0012',
               ' 33  -001',
               ' 33  0012',
               ' 33  0012'],
              aSent, aRec);
         end;
      PAQSOPARTY:
         begin
         (* Rule 5.a: a station with no MY STATE sends DX (2026-11-20). *)
         Take(aVariant,
              ['7    FL    ',
               '123  DX    ',
               '4567 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
               '7    TRC   ',
               '7    FL    ',
               '-5   99    ',
               '7    DX    ',
               '7    FL    '],
              ['0012 GA    ',
               '0000       ',
               '4567 ABCDEFGHIJ',
               '0012 TRC   ',
               '0012 GA    ',
               '4294967295 GA    ',
               '0012       ',
               '0012 GA    '],
              aSent, aRec);
         end;
      VAQP:
         begin
         (* A Virginia entrant (psHost) writes the DOMESTIC QTH, else DX
            (2026-11-20); these records hold no DomesticQTH. *)
         if aStation = psHost then
            begin
            Take(aVariant,
                 ['7    FL    ',
                  '123  DX    ',
                  '4567 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                  '7    TRC   ',
                  '7    FL    ',
                  '-5   99    ',
                  '7    DX    ',
                  '7    FL    '],
                 ['0012 DX    ',
                  '0000 DX    ',
                  '4567 DX    ',
                  '0012 DX    ',
                  '0012 DX    ',
                  '4294967295 DX    ',
                  '0012 DX    ',
                  '0012 DX    '],
                 aSent, aRec);
            end
         else
            begin
            Take(aVariant,
                 ['7    FL    ',
                  '123  DX    ',
                  '4567 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                  '7    TRC   ',
                  '7    FL    ',
                  '-5   99    ',
                  '7    DX    ',
                  '7    FL    '],
                 ['0012 GA    ',
                  '0000       ',
                  '4567 ABCDEFGHIJ',
                  '0012 TRC   ',
                  '0012 GA    ',
                  '4294967295 GA    ',
                  '0012       ',
                  '0012 GA    '],
                 aSent, aRec);
            end;
         end;
      WWDIGI:
         begin
         Take(aVariant,
              ['EL88AA     ',
               '           ',
               'EL88AA55JJ ',
               'EL88AA     ',
               'EL88AA     ',
               'EL88AA     ',
               'EL88AA     ',
               'EL88AA     '],
              ['GA         ',
               '           ',
               'ABCDEFGHIJ ',
               'TRC        ',
               'GA         ',
               'GA         ',
               'XY         ',
               '           '],
              aSent, aRec);
         end;
   end;

   (* A DX ENTRANT IN ARIZONA, TENNESSEE, TEXAS OR THE SALMON RUN SENDS ITS
      PREFIX, as those sponsors say; these tables pinned 'DX' (NY4I,
      2026-11-27). *)
   if (aContest in [ArizonaQsoParty, SALMONRUN, TENNESSEEQSOPARTY,
                    TEXASQSOPARTY]) and
      (aVariant in [1, 6]) and (Trim(Copy(aSent, 5, 20)) = 'DX') then
      begin
      aSent := Copy(aSent, 1, 4) +
               Format('%-7s', [PinStation(aStation, aContest).MyCountry]);
      end;

   (* RSGB 160 WRITES '--' FOR NO DISTRICT, sent or received -- the sponsor's
      Cabrillo filler (2026-11-28). These rows pinned a blank. *)
   if aContest = RSGB18 then
      begin
      if (Trim(Copy(aSent, 9, 40)) = '') and
         (Pos('TRC', aSent) = 0)         then
         begin
         aSent := Copy(aSent, 1, 13) + '--      ';
         end;
      if (Trim(Copy(aRec, 9, 40)) = '') and
         (Pos('TRC', aRec) = 0)         then
         begin
         aRec := Copy(aRec, 1, 11) + '--';
         end;
      end;

   (* ARRL DX OUTSIDE THE USA AND CANADA RECEIVES A STATE OR PROVINCE, and
      the column is the one logged. These rows pinned the Power field, which
      that entrant's parse never fills (2026-11-27). *)
   if (aContest in [ARRLDXCW, ARRLDXSSB]) and
      (PinStation(aStation, aContest).MyCountry <> 'K') and
      (PinStation(aStation, aContest).MyCountry <> 'VE') then
      begin
      case aVariant of
         0, 4, 5:
            begin
            aRec := '579 GA     ';
            end;
         2:
            begin
            aRec := '579 ABCDEFGHIJ';
            end;
         3:
            begin
            aRec := '579 TRC    ';
            end;
         6:
            begin
            aRec := '579 XY     ';
            end;
         7:
            begin
            aRec := '579        ';
            end;
         end;
      end;

   (* IDAHO'S AND NEBRASKA'S DX ENTRANT SENDS ITS PREFIX TOO; these were
      pinned with nothing after the report. *)
   if (aContest in [IDAHOQSOPARTY, NEBRASKAQSO]) and
      (aVariant in [1, 6]) and (Trim(Copy(aSent, 5, 20)) = '') then
      begin
      aSent := Copy(aSent, 1, 4) +
               Format('%-7s', [PinStation(aStation, aContest).MyCountry]);
      end;

   (* THEIR IN-STATE ENTRANT WRITES WHAT WAS LOGGED. These rows pinned the
      record's DX QTH written over it. *)
   if (aContest in [ArizonaQsoParty, SALMONRUN, TENNESSEEQSOPARTY,
                    TEXASQSOPARTY]) and (aStation = psHost) then
      begin
      case aVariant of
         0, 4, 5:
            begin
            aRec := '579 GA     ';
            end;
         2:
            begin
            aRec := '579 ABCDEFGHIJ';
            end;
         3:
            begin
            aRec := '579 TRC    ';
            end;
         6:
            begin
            aRec := '579 XY     ';
            end;
         end;
      end;

   (* IDAHO AND NEBRASKA LEFT A LOGGED LOCATION'S COLUMN BLANK. *)
   if (aContest in [IDAHOQSOPARTY, NEBRASKAQSO]) and (aVariant = 6) then
      begin
      aRec := '579 XY     ';
      end;

   (* LZ DX AND DARC CHRISTMAS -- issue 577, 2026-12-27. The rows above gave
      every station MY STATE. No roster station is Bulgarian, so all send the
      ITU zone; only DL1AAA sends a DOK, and 'NM' when it has none. *)
   if aContest = LZDX then
      begin
      case aVariant of
         1: aSent := '59  0      ';
         2: aSent := '599 12     ';
         6: aSent := '599 9      ';
      else
         aSent := '599 5      ';
      end;
      end;
   if aContest = DARCXMAS then
      begin
      if aStation = psDX then
         begin
         if (aVariant = 1) or (aVariant = 6) then
            begin
            aSent := Copy(aSent, 1, 4) + 'NM     ';
            end;
         end
      else
         begin
         case aVariant of
            1: aSent := '59   0123   ';
            2: aSent := '599  4567   ';
            (* A negative serial, which no log has: the shared column. *)
            5: aSent := '599  4294967291   ';
         else
            aSent := '599  0007   ';
         end;
         end;
      end;
end;

procedure TCabrilloColumnsTests.Test_EveryContestWritesItsPinnedColumns;
var
   s: TPinStation;
   c: ContestType;
   v: integer;
   checked: integer;
   wantSent, wantRec, gotSent, gotRec: string;
begin
   BeginTest('Test_EveryContestWritesItsPinnedColumns');
   checked := 0;
   for c := Low(ContestType) to High(ContestType) do
      begin
      for s := Low(TPinStation) to High(TPinStation) do
         begin
         for v := 0 to VARIANTS - 1 do
            begin
            PinnedColumns(c, s, v, wantSent, wantRec);
            ProgramColumns(c, PinStation(s, c), v, gotSent, gotRec);
            CheckEquals(wantSent, gotSent,
                        string(ContestTypeSA[c]) + ' at ' + PinStationCall(s) +
                        ', input ' + IntToStr(v) + ': sent column');
            CheckEquals(wantRec, gotRec,
                        string(ContestTypeSA[c]) + ' at ' + PinStationCall(s) +
                        ', input ' + IntToStr(v) + ': received column');
            Inc(checked);
            end;
         end;
      end;
   CheckEquals((Ord(High(ContestType)) + 1) * (Ord(High(TPinStation)) + 1) * VARIANTS, checked,
               'contest x station x input column pairs pinned');
end;

(* EVERY HELPER, BY NAME -- its column at the eight inputs, against the
   literals of a contest that calls it (taken from the table above, so the
   helper and the pin cannot drift apart). *)
procedure TCabrilloColumnsTests.Test_EachHelperWritesItsColumn;

   procedure CheckHelper(const aName: string; aHelper: TColumnHelper;
                         aContest: ContestType; aStation: TPinStation; aSentColumn: boolean);
   var
      v: integer;
      wantSent, wantRec, want: string;
   begin
      for v := 0 to VARIANTS - 1 do
         begin
         PinnedColumns(aContest, aStation, v, wantSent, wantRec);
         if aSentColumn then
            begin
            want := wantSent;
            end
         else
            begin
            want := wantRec;
            end;
         CheckEquals(want, aHelper(PinMy(v), PinQso(v), PinCtx(v)),
                     aName + ', input ' + IntToStr(v));
         end;
   end;

begin
   BeginTest('Test_EachHelperWritesItsColumn');
   CheckHelper('CabrilloSentGrid', CabrilloSentGrid, MAKROTHEN, psUS, True);
   CheckHelper('CabrilloSentRSTNameState', CabrilloSentRSTNameState, BWQP, psUS, True);
   CheckHelper('CabrilloSentQSONumberName', CabrilloSentQSONumberName, CWOPEN, psUS, True);
   CheckHelper('CabrilloSentRSTPostalCode', CabrilloSentRSTPostalCode, RSGB_ROPOCO_CW, psUS, True);
   CheckHelper('CabrilloSentRSTQSONumberGrid', CabrilloSentRSTQSONumberGrid, EUROPEANVHF, psUS, True);
   CheckHelper('CabrilloSentRSTZoneNumber', CabrilloSentRSTZoneNumber, JIDXCW, psUS, True);
   CheckHelper('CabrilloSentNameState', CabrilloSentNameState, NAQSOCW, psUS, True);
   CheckHelper('CabrilloSentQSONumberNameStateDX', CabrilloSentQSONumberNameStateDX, INTERNETSPRINT, psUS, True);
   CheckHelper('CabrilloSentRSTStateWide', CabrilloSentRSTStateWide, RADIOMEMORY, psUS, True);
   CheckHelper('CabrilloSentRSTState', CabrilloSentRSTState, ALLASIANCW, psUS, True);
   CheckHelper('CabrilloSentRSTStateOrDX', CabrilloSentRSTStateOrDX, MICHQSOPARTY, psUS, True);
   CheckHelper('CabrilloSentRSTGrid', CabrilloSentRSTGrid, ARRLVHFJAN, psUS, True);
   CheckHelper('CabrilloSentStateQSONumber2', CabrilloSentStateQSONumber2, YOUTHCHAMPIONSHIPRF, psUS, True);
   CheckHelper('CabrilloSentQSONumberStateShort', CabrilloSentQSONumberStateShort, CUPRFCW, psUS, True);
   (* No contest prints this one as it stands: each puts DX in for no MY STATE. *)
   CheckEquals('7    FL    ', CabrilloSentQSONumberState(PinMy(0), PinQso(0), PinCtx(0)),
               'CabrilloSentQSONumberState, input 0');
   CheckEquals('123        ', CabrilloSentQSONumberState(PinMy(1), PinQso(1), PinCtx(1)),
               'CabrilloSentQSONumberState, input 1');
   CheckHelper('CabrilloSentStateQSONumber', CabrilloSentStateQSONumber, CUPURAL, psUS, True);
   CheckHelper('CabrilloSentRSTQSONumberState', CabrilloSentRSTQSONumberState, UBACW, psUS, True);
   CheckHelper('CabrilloSentRSTZoneStateDX', CabrilloSentRSTZoneStateDX, CQWWRTTY, psUS, True);
   CheckHelper('CabrilloSentRSTStateOrZone', CabrilloSentRSTStateOrZone, CQ160CW, psUS, True);
   CheckHelper('CabrilloSentStateQSONumberSum', CabrilloSentStateQSONumberSum, RFASCHAMPIONSHIPCW, psUS, True);
   CheckHelper('CabrilloSentQSONumberGeoState', CabrilloSentQSONumberGeoState, RAEM, psUS, True);
   CheckHelper('CabrilloSentRSTQSONumber', CabrilloSentRSTQSONumber, APSPRINT, psUS, True);
   CheckHelper('CabrilloSentStateZoneQSONumber', CabrilloSentStateZoneQSONumber, RFCHAMPIONSHIPCW, psUS, True);
   CheckHelper('CabrilloSentRSTZone', CabrilloSentRSTZone, EUROPEANHFC, psUS, True);
   (* CabrilloSentQSONumberPreviousQSONumber and its received twin have no
      contest since Q136 (2026-10-22): RADIO-YOC, their one user, sends age
      + serial. Not pinned here; the helpers are left for a separate
      deletion. *)
   CheckHelper('CabrilloSentRSTStateOrQSONumber', CabrilloSentRSTStateOrQSONumber, ARI_DX, psUS, True);
   CheckHelper('CabrilloSentRSTQSONumberZone', CabrilloSentRSTQSONumberZone, NZFIELDDAY, psUS, True);
   (* ARCI, not the ALL JA: the ALL JA states its own columns since
      2026-11-23. *)
   CheckHelper('CabrilloSentNotHandled', CabrilloSentNotHandled, ARCI, psUS, True);
   (* No contest's fixture row states a prefecture, so this pins the zone
      fallback; the prefecture branch is uTestCabrilloExchange's. *)
   CheckHelper('CabrilloSentRSTPrefectureOrZone', CabrilloSentRSTPrefectureOrZone,
               EUROPEANHFC, psUS, True);

   CheckHelper('CabrilloReceivedGrid', CabrilloReceivedGrid, ARRLDIGI, psUS, False);
   CheckHelper('CabrilloReceivedRSTNameQTH', CabrilloReceivedRSTNameQTH, BWQP, psUS, False);
   CheckHelper('CabrilloReceivedQSONumberName', CabrilloReceivedQSONumberName, CWOPEN, psUS, False);
   CheckHelper('CabrilloReceivedRSTPostalCode', CabrilloReceivedRSTPostalCode, RSGB_ROPOCO_CW, psUS, False);
   CheckHelper('CabrilloReceivedRSTQSONumberGrid', CabrilloReceivedRSTQSONumberGrid, EUROPEANVHF, psUS, False);
   CheckHelper('CabrilloReceivedRSTQTH', CabrilloReceivedRSTQTH, ARRLVHFJAN, psUS, False);
   CheckHelper('CabrilloReceivedNameQTH', CabrilloReceivedNameQTH, NAQSOCW, psUS, False);
   CheckHelper('CabrilloReceivedQSONumberNameQTHDX', CabrilloReceivedQSONumberNameQTHDX, INTERNETSPRINT, psUS, False);
   CheckHelper('CabrilloReceivedRSTAgeQTH', CabrilloReceivedRSTAgeQTH, RADIOMEMORY, psUS, False);
   CheckHelper('CabrilloReceivedRSTAge', CabrilloReceivedRSTAge, ALLASIANCW, psUS, False);
   CheckHelper('CabrilloReceivedAgeQSONumber', CabrilloReceivedAgeQSONumber, YOUTHCHAMPIONSHIPRF, psUS, False);
   CheckHelper('CabrilloReceivedRSTPower', CabrilloReceivedRSTPower, OLDNEWYEAR, psUS, False);
   CheckHelper('CabrilloReceivedQSONumberQTHShort', CabrilloReceivedQSONumberQTHShort, CUPRFCW, psUS, False);
   CheckHelper('CabrilloReceivedQSONumberQTH', CabrilloReceivedQSONumberQTH, VAQP, psUS, False);
   CheckHelper('CabrilloReceivedQTHQSONumber', CabrilloReceivedQTHQSONumber, CUPURAL, psUS, False);
   CheckHelper('CabrilloReceivedRSTQSONumberQTH', CabrilloReceivedRSTQSONumberQTH, UBACW, psUS, False);
   CheckHelper('CabrilloReceivedRSTZoneQTHDX', CabrilloReceivedRSTZoneQTHDX, CQWWRTTY, psUS, False);
   CheckHelper('CabrilloReceivedRSTQTHOrZone', CabrilloReceivedRSTQTHOrZone, CQ160CW, psUS, False);
   CheckHelper('CabrilloReceivedQTHQSONumberSum', CabrilloReceivedQTHQSONumberSum, RFASCHAMPIONSHIPCW, psUS, False);
   CheckHelper('CabrilloReceivedQSONumberGeoQTH', CabrilloReceivedQSONumberGeoQTH, RAEM, psUS, False);
   CheckHelper('CabrilloReceivedRSTQSONumber', CabrilloReceivedRSTQSONumber, APSPRINT, psUS, False);
   CheckHelper('CabrilloReceivedRSTContinent', CabrilloReceivedRSTContinent, CQMM, psUS, False);
   CheckHelper('CabrilloReceivedRSTQTHDX', CabrilloReceivedRSTQTHDX, MICHQSOPARTY, psUS, False);
   CheckHelper('CabrilloReceivedRSTQTHOrDXQTH', CabrilloReceivedRSTQTHOrDXQTH, LABRE, psUS, False);
   CheckHelper('CabrilloReceivedZoneQSONumber', CabrilloReceivedZoneQSONumber, RFCHAMPIONSHIPCW, psUS, False);
   (* CQ WW, not the European HF Championship: since issue 298 stage 3 EUHFC
      and KVP state CabrilloReceivedRSTYear (the kind is a fourth input, so it
      is not in this table; uTestReceivedYearDisplay pins its widths). *)
   CheckHelper('CabrilloReceivedRSTZone', CabrilloReceivedRSTZone, CQWWCW, psUS, False);
   CheckHelper('CabrilloReceivedRSTQTHOrQSONumber', CabrilloReceivedRSTQTHOrQSONumber, ARI_DX, psUS, False);
   CheckHelper('CabrilloReceivedRSTQSONumberZone', CabrilloReceivedRSTQSONumberZone, NZFIELDDAY, psUS, False);
   CheckHelper('CabrilloReceivedNotHandled', CabrilloReceivedNotHandled, ARCI, psUS, False);
end;

(* A CONTEST THAT STATES NOTHING WRITES THE MARKER IN BOTH COLUMNS -- the base,
   which the classless DUMMYCONTEST runs. *)
procedure TCabrilloColumnsTests.Test_TheBaseWritesTheMarker;
var
   obj: TContestBase;
   v: integer;
begin
   BeginTest('Test_TheBaseWritesTheMarker');
   obj := TContestBase.Create(NoContest);
   try
      for v := 0 to VARIANTS - 1 do
         begin
         CheckEquals(CabrilloExchangeErrorMarker,
                     obj.FormatCabrilloSentExchange(PinMy(v), PinQso(v), PinCtx(v)),
                     'the base, sent, input ' + IntToStr(v));
         CheckEquals(CabrilloExchangeErrorMarker,
                     obj.FormatCabrilloReceivedExchange(PinMy(v), PinQso(v), PinCtx(v)),
                     'the base, received, input ' + IntToStr(v));
         end;
   finally
      obj.Free;
      end;
end;

(* ISSUE 91: THE ZERO-PADDED SERIAL IS AS WIDE AS THE LOG'S HIGHEST. The
   exporter counts once and hands the widths in the context; a class floors
   at its own minimum. Zero in the context is "not counted" and changes
   nothing -- which is what every pin above relies on. *)
procedure TCabrilloColumnsTests.Test_SerialWidthIsTheLogs;
var
   my: TMyStationExchange;
   qso: ContestExchange;
   ctx: TCabrilloQSOContext;
   tail: string;
begin
   BeginTest('Test_SerialWidthIsTheLogs');
   my := PinMy(0);
   qso := PinQso(0);
   ctx := PinCtx(0);
   qso.NumberSent := 42;
   qso.NumberReceived := 42;

   ctx.SerialWidthSent := 0;
   ctx.SerialWidthReceived := 0;
   CheckEquals('599 042 ', CabrilloSentRSTQSONumber(my, qso, ctx), 'not counted keeps 3');
   ctx.SerialWidthSent := 3;
   ctx.SerialWidthReceived := 3;
   CheckEquals('599 042 ', CabrilloSentRSTQSONumber(my, qso, ctx), 'a small log keeps 001');
   CheckEquals('579 042', CabrilloReceivedRSTQSONumber(my, qso, ctx), 'received, small log');

   ctx.SerialWidthSent := 4;
   ctx.SerialWidthReceived := 5;
   CheckEquals('599 0042 ', CabrilloSentRSTQSONumber(my, qso, ctx), 'sent pads to the log''s 4');
   CheckEquals('579 00042', CabrilloReceivedRSTQSONumber(my, qso, ctx),
               'received pads to ITS OWN 5');
   qso.NumberSent := 1234;
   CheckEquals('599 1234 ', CabrilloSentRSTQSONumber(my, qso, ctx), 'the widest is not cut');

   qso.NumberSent := 42;
   tail := CabrilloSentStateQSONumber2(my, qso, ctx);
   CheckEquals('0042 ', Copy(tail, Length(tail) - 4, 5), 'the state-and-serial sent shape');
   tail := CabrilloSentQSONumberStateShort(my, qso, ctx);
   CheckEquals('0042 ', Copy(tail, 1, 5), 'the serial-and-state sent shape');
   tail := CabrilloReceivedZoneQSONumber(my, qso, ctx);
   CheckEquals('00042', Copy(tail, Length(tail) - 4, 5), 'the zone-and-serial received shape');
end;

(* WRITTEN FROM THE SPONSOR'S SAMPLE, NOT FROM THIS PROGRAM'S OUTPUT (issue
   361). JARL's e-log format page, its ALL JA example:
      20**-04-29 22:15 7 CW JE3*** 599 10M 599 25M
   http://www.jarl.org/Japanese/1_Tanoshimo/1-1_Contest/logformat.html
   The pins above were once taken from the output, and agreed for three days
   that the line had no report in it. *)
procedure TCabrilloColumnsTests.Test_TheALLJALineIsJARLsSample;
var
   obj: TContestBase;
   my: TMyStationExchange;
   qso: ContestExchange;
   ctx: TCabrilloQSOContext;
begin
   BeginTest('Test_TheALLJALineIsJARLsSample');
   my := PinMy(1);
   my.MyPrefecture := '10';
   my.MyPowerClass := 'M';
   qso := PinQso(1);
   qso.DomesticQTH := '25';
   qso.Power := 'M';
   ctx := PinCtx(1);
   ctx.RSTSent := '599';
   ctx.RSTReceived := '599';

   obj := Make(ALLJA, PinStation(psUS, ALLJA));
   try
      CheckEquals('599 10M  ', obj.FormatCabrilloSentExchange(my, qso, ctx), 'sent');
      CheckEquals('599 25M ', obj.FormatCabrilloReceivedExchange(my, qso, ctx), 'received');
      (* A Hokkaido region is three digits and fills the column. *)
      my.MyPrefecture := '106';
      CheckEquals('599 106M ', obj.FormatCabrilloSentExchange(my, qso, ctx), 'Hokkaido, sent');
   finally
      obj.Free;
      end;
end;

(* THE CROATIAN DX CONTEST'S SENT EXCHANGE -- NY4I, 2026-12-15 (sponsor,
   docs/ContestRules/9ADX-rules.txt; DXLog 9ADX.txt agrees,
   *9A>EXCHANGE/MYITUZONE). A Croatian entrant sends its county, its MY
   STATE; every other entrant its ITU zone (MY ZONE as the export fills it:
   SessionZoneTextSent, the ITU zone in this ITU contest), even with MY STATE
   set. Both the Cabrillo column and ADIF's STX_STRING. *)
procedure TCabrilloColumnsTests.Test_CroatianSendsCountyOrITUZone;
var
   obj: TContestBase;
   station: TStationContext;
   my: TMyStationExchange;
   qso: ContestExchange;
   ctx: TCabrilloQSOContext;
begin
   BeginTest('Test_CroatianSendsCountyOrITUZone');
   qso := PinQso(0);
   ctx := PinCtx(0);
   my := Default(TMyStationExchange);

   (* A 9A operator in Zagreb: ZG. *)
   station := PinStation(psDX, CROATIAN);
   station.MyCountry := '9A';
   station.MyContinent := Europe;
   my.MyState := 'ZG';
   my.MyZone := '28';
   obj := Make(CROATIAN, station);
   try
      CheckEquals('599 ZG     ', obj.FormatCabrilloSentExchange(my, qso, ctx),
                  'CROATIAN 9A operator, Cabrillo sent: the county');
      CheckEquals('599 ZG', obj.FormatADIFSentExchange(my, qso),
                  'CROATIAN 9A operator, ADIF sent: the county');
   finally
      obj.Free;
      end;

   (* A W operator with MY STATE FL, ITU zone 8: 8, never FL. *)
   station := PinStation(psUS, CROATIAN);
   my.MyState := 'FL';
   my.MyZone := '8';
   obj := Make(CROATIAN, station);
   try
      CheckEquals('599 8      ', obj.FormatCabrilloSentExchange(my, qso, ctx),
                  'CROATIAN W operator, Cabrillo sent: the ITU zone');
      CheckEquals('599 8', obj.FormatADIFSentExchange(my, qso),
                  'CROATIAN W operator, ADIF sent: the ITU zone');
   finally
      obj.Free;
      end;
end;

procedure TCabrilloColumnsTests.RunAllTests;
begin
   Test_SerialWidthIsTheLogs;
   Test_TheALLJALineIsJARLsSample;
   Test_CroatianSendsCountyOrITUZone;
   Test_EveryContestWritesItsPinnedColumns;
   Test_EachHelperWritesItsColumn;
   Test_TheBaseWritesTheMarker;
end;

end.
