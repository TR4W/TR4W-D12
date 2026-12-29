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

(* THE ADIF STX_STRING EVERY CONTEST SENDS, AT EVERY ROSTER STATION -- M11
  S9b, 2026-10-14; since issue 577 (2026-12-27) the text is the exchange the
  contest states, TContestBase.DescribeSentExchange, and not a second string.

  HOW THE LITERALS WERE MADE. The old formatter, run for every ContestType at
  the seven roster stations (uTestExchangeFields.TPinStation) with four
  inputs, grouped by output: from the program as it stood before S9b. They
  keep the old column padding; PostUnit writes the field with its spaces
  collapsed, so that is how they are compared.

  WHAT ISSUE 577 CHANGED, AND NOTHING ELSE (NY4I approved each):
    - the contests that had no text now state what they send;
    - LZ DX and DARC Christmas send the zone and the serial their sponsors
      ask of a foreign station; RAEM sends its serial with its coordinates;
    - an ARRL 160 DX station sends its report alone, POTA the report and the
      state (the park has its own tags), RTC no report;
    - a zone that is not set is left out, not written as 0;
    - a value is written whole: it was cut to 20, 7 and 10 characters.

  THE FOUR INPUTS:
    0  a full exchange, serial 7        (FL, EL88AA, TOM, zone 5, park K-1234)
    1  an empty one, RST 59, serial 123 (a station with no state: the 'DX'
                                         arms, no zone, the serial arms)
    2  LONG values                      (a 26-character state, a 10-character
                                         grid, a 13-character park)
    3  a state of TRC

  A CONTEST THAT STATES NOTHING IS REPORTED, NEVER GIVEN A PLACEHOLDER
  (2026-10-14, NY4I: "we should report an error as the silent error is not
  good"): Test_TheBaseStatesNoLayoutAndSaysSo and
  Test_AFailureIsReportedNotSwallowed.

  NEVER REGENERATE IT TO CLEAR A FAILURE -- the uTestContestKindPin rule. A
  failure means a contest's STX_STRING changed. *)
unit uTestADIFSentExchange;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TADIFSentExchangeTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_EveryContestSendsItsPinnedSTXString;
      procedure Test_TheBaseStatesNoLayoutAndSaysSo;
      procedure Test_AFailureIsReportedNotSwallowed;
   end;

implementation

uses
   uContestRegistry,   (* ContestHandleOf -- a legacy contest's handle, Q108 S2 *)
   Classes,
   SysUtils,
   Log4D,
   VC,
   uContestBase,
   PostUnit,   (* DeleteRepeatedSpaces, as it writes the field *)
   uTestContestObjects,
   uTestExchangeFields,
   (* TCaptureAppender -- lifted there 2026-10-17 (Q35, its second caller). *)
   uTestLogCapture;

type
   (* A CONTEST WHOSE getter RAISES -- the failure the machine's own
      try/except used to swallow into a placeholder. *)
   TFailingContest = class(TContestBase)
   protected
      function GetADIFSentExchange(const aMy: TMyStationExchange;
                                   const aQso: ContestExchange): string; override;
   end;

function TFailingContest.GetADIFSentExchange(const aMy: TMyStationExchange;
                                             const aQso: ContestExchange): string;
begin
   Result := '';
   raise EConvertError.Create('injected failure');
end;

(* The four inputs -- see the header. *)
function PinMy(aVariant: integer): TMyStationExchange;
begin
   Result := Default(TMyStationExchange);
   case aVariant of
      0:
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
         Result.MyFOCNumber := '1234';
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
   end;
end;

function PinQso(aVariant: integer): ContestExchange;
begin
   Result.Clear;
   Result.RSTSent := 599;
   Result.NumberSent := 7;
   if aVariant = 1 then
      begin
      Result.RSTSent := 59;
      Result.NumberSent := 123;
      end;
   if aVariant = 2 then
      begin
      Result.NumberSent := 4567;
      end;
end;

(* WHAT THE PROGRAM ANSWERS -- PostUnit asks the contest's identity for the
   string. BEFORE THE MOVE the call carried the session's exchange as a third
   argument, resolved the way start-up resolves it: the trait, and the
   contest's DescribeSession over it (uTestContestKindPin.Kinds) -- the run
   that made the literals. *)
function ProgramSent(aContest: ContestType; const aStation: TStationContext;
                     aVariant: integer): string;
var
   obj: TContestBase;
begin
   obj := Make(aContest, aStation);
   try
      Result := obj.FormatADIFSentExchange(PinMy(aVariant), PinQso(aVariant));
   finally
      obj.Free;
      end;
end;

(* One of the four literals, by variant. *)
function Pick(aVariant: integer; const a0, a1, a2, a3: string): string;
begin
   case aVariant of
      0: Result := a0;
      1: Result := a1;
      2: Result := a2;
   else
      Result := a3;
   end;
end;

(* THE PINNED STX_STRING, laid out from the old machine's output. *)
function PinnedSent(aContest: ContestType; aStation: TPinStation;
                    aVariant: integer): string;
var
   rows: string;
   at: integer;
begin
   (* THE JIDX: a Japanese entrant receives a zone, anyone else a
      prefecture -- the one pair whose STX_STRING moves with the station.
      PACC moves with it too since Q22 (2026-10-16); its rows are below. *)
   if aContest in [JIDXCW, JIDXSSB] then
      begin
      if aStation = psJA then
         begin
         Result := Pick(aVariant, '599 5', '59', '599 12', '599 5');
         end
      else
         begin
         Result := Pick(aVariant, '599 5      ', '59', '599 12     ', '599 5      ');
         end;
      Exit;
      end;

   (* THE WISCONSIN QSO PARTY SENDS NO REPORT ON THE AIR, so its string is the
      location alone, at every station (2026-11-27). *)
   if aContest = WISCONSINQSOPARTY then
      begin
      Result := Pick(aVariant, 'FL', 'DX', 'ABCDEFGHIJKLMNOPQRSTUVWXYZ', 'TRC');
      Exit;
      end;

   (* A DX ENTRANT'S STX_STRING SAYS WHAT WAS SENT: "DX" (2026-10-27, NY4I).
      The ADIF STX_STRING is the information transmitted, and these contests'
      Cabrillo sent column (CabrilloSentRSTStateOrDX, uTestCabrilloColumns)
      writes DX for a station with no state; ADIFSentRSTState wrote nothing.
      Only input 1 (no state) differs from the plain RST-and-state rows below.
      The stations that send DX are the Cabrillo pin's own: the five parties
      that send their state in the host area and DX elsewhere (the host
      station sends nothing), and the rest at every station. *)
   if (aVariant = 1) and
      ((aContest in [ALRS_UA1DZ_CUP, BCQP, COLORADOQSOPARTY, IN7QPNE, INQSOPARTY, MICHQSOPARTY, MOQSOPARTY,
                     NCQSOPARTY, NYQP, OHIOQSOPARTY, TENNESSEEQSOPARTY, TOEC, WISCONSINQSOPARTY]) or
       ((aContest in [SEVENQP, ArizonaQsoParty, NEWENGLANDQSO, SALMONRUN, TEXASQSOPARTY]) and
        (aStation in [psUS, psVE, psDX, psPA, psKH6, psJA]))) then
      begin
      Result := '59  DX     ';
      (* Arizona, Tennessee, Texas and the Salmon Run have a DX entrant send
         its PREFIX, as those sponsors say (NY4I, 2026-11-27). *)
      if aContest in [ArizonaQsoParty, SALMONRUN, TENNESSEEQSOPARTY,
                      TEXASQSOPARTY] then
         begin
         Result := '59  ' + Format('%-7s', [PinStation(aStation, aContest).MyCountry]);
         end;
      Exit;
      end;

   (* AN ARRL 160 DX STATION SENDS ITS REPORT ALONE (issue 577). *)
   if (aContest = ARRL160) and (aStation in [psDX, psPA, psJA]) then
      begin
      Result := Pick(aVariant, '599', '59', '599', '599');
      Exit;
      end;

   (* DARC CHRISTMAS: a station outside Germany sends a serial; a German one
      its DOK, or NM when it has none (issue 577). *)
   if aContest = DARCXMAS then
      begin
      if aStation = psDX then
         begin
         Result := Pick(aVariant, '599 FL', '59 NM', '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ', '599 TRC');
         end
      else
         begin
         Result := Pick(aVariant, '599 7', '59 123', '599 4567', '599 7');
         end;
      Exit;
      end;

   case aContest of
      (* F25, FIXED 2026-10-14 (NY4I: "F25 was an artifact ... we should
         report an error as the silent error is not good"). These five WERE
         pinned to the placeholder 'Error generating my exchange'. Each now
         pins the text its own Cabrillo sent column prints. *)
      CUPRFCW, CUPRFSSB, CUPRFDIG:
         begin
         (* '%.*d %-6.4s ' of the serial and MY STATE, the grid the Cup RF
            sends (cut to four). *)
         Result := Pick(aVariant, '7 FL', '123', '4567 ABCD', '7 TRC');
         end;
      CQWWRTTY:
         begin
         (* '%-3d %.2u %-4s' of the RST, the zone and the state or 'DX'. *)
         Result := Pick(aVariant, '599 05 FL  ',
                     '59 DX',
                     '599 12 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                     '599 05 TRC ');
         end;
      YOUTHCHAMPIONSHIPRF:
         begin
         (* '%-2s %.*d ' of the state and the serial. *)
         Result := Pick(aVariant, 'FL 7',
                     '   123 ',
                     'ABCDEFGHIJKLMNOPQRSTUVWXYZ 4567 ',
                     'TRC 7');
         end;
      (* 2026-10-14: NO PLACEHOLDER. The classless DUMMYCONTEST states no
         exchange, so the field is LEFT OUT ('') and the failure is reported. *)
      DUMMYCONTEST:
         begin
         Result := '';
         end;
      SEVENQP, ALLASIANCW, ALLASIANSSB, ARRL160, ArizonaQsoParty, LABRE, MICHQSOPARTY,
      MOQSOPARTY, NEWENGLANDQSO, NCQSOPARTY, OLDNEWYEAR, SALMONRUN, SOUTHAMERICANWW,
      TEXASQSOPARTY, TOEC, WISCONSINQSOPARTY, NYQP, TENNESSEEQSOPARTY, CQMM, ALRS_UA1DZ_CUP,
      INQSOPARTY, BCQP, YOTA, IN7QPNE, IDAHOQSOPARTY, NEBRASKAQSO,
      (* COLORADO since its 2026 rules (2026-12-20): RST and QTH, no name. *)
      OHIOQSOPARTY, COLORADOQSOPARTY:
         begin
         Result := Pick(aVariant, '599 FL     ',
                     '59         ',
                     '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                     '599 TRC    ');
         end;
      (* THE FOURTEEN THAT HAD NO TEXT ('None', then '' and a reported failure,
         plan F26): what each states it sends, issue 577. The member number of
         ARCI, FISTS and Ten-Ten is not among these inputs. *)
      ALLJA:
         begin
         (* No roster station has stated a prefecture. *)
         Result := Pick(aVariant, '599', '59', '599', '599');
         end;
      ARCI, JALONGPREFECT:
         begin
         Result := Pick(aVariant, '599 FL', '59', '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ', '599 TRC');
         end;
      COUNTYHUNTER:
         begin
         Result := Pick(aVariant, '599 FL', '59 DX', '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ', '599 TRC');
         end;
      FISTS:
         begin
         Result := Pick(aVariant, '599 FL TOM', '59',
                     '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ TOMASZ-THE-VERY-LONG-NAME',
                     '599 TRC TOM');
         end;
      GRIDLOC:
         begin
         Result := Pick(aVariant, 'TOM EL88', '', 'TOMASZ-THE-VERY-LONG-NAME EL88', 'TOM EL88');
         end;
      KIDSDAY, TENTEN:
         begin
         Result := Pick(aVariant, 'TOM FL', '',
                     'TOMASZ-THE-VERY-LONG-NAME ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                     'TOM TRC');
         end;
      NZFIELDDAY:
         begin
         Result := Pick(aVariant, '599 7 5', '59 123', '599 4567 12', '599 7 5');
         end;
      QCWA, QCWAGOLDEN:
         begin
         Result := Pick(aVariant, '84 TOM FL', '',
                     '84 TOMASZ-THE-VERY-LONG-NAME ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                     'TOM TRC');
         end;
      UA4WCHAMPIONSHIP:
         begin
         Result := Pick(aVariant, '7 EL88', '123', '4567 EL88', '7 EL88');
         end;
      WWL:
         begin
         Result := Pick(aVariant, '599 EL88', '59', '599 EL88', '599 EL88');
         end;
      XMAS:
         begin
         Result := Pick(aVariant, '599 7', '59 123', '599 4567', '599 7');
         end;
      LZDX:
         begin
         (* "Non-LZ: RS(T) and ITU zone"; no roster station is Bulgarian. *)
         Result := Pick(aVariant, '599 5', '59', '599 12', '599 5');
         end;
      APSPRINT, BALTIC, CQM, CQWPXCW, CQWPXSSB, CQWPXRTTY, MARCONIMEMORIAL, MINITEST, MINI80,
      MINI40, OCEANIADXCW, OCEANIADXSSB, REGION1FIELDDAY, REGION1FIELDDAY_RCC_CW,
      REGION1FIELDDAY_RCC_SSB, SACCW, YBDX, SACSSB, UCG, DARCWAEDCCW, DARCWAEDCSSB, SASPRINT,
      MWC:
         begin
         Result := Pick(aVariant, '599   7 ',
                     '59  123 ',
                     '599 4567 ',
                     '599   7 ');
         end;
      ARI_DX, ARRL10, CIS, HADX, YUDX, HELVETIA, OKDX, CANADA_WINTER, RDA, RUSSIANDX, SPDX,
      UKRAINIAN, WAG, YODX, ARKTIKA_SPRING, UNDX, KINGOFSPAINCW,
      KINGOFSPAINSSB, REFCW, REFSSB, CANADA_DAY, ARRL_RTTY_ROUNDUP, OKOMSSB:
         begin
         Result := Pick(aVariant, '599 FL     ',
                     '59   123   ',
                     '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                     '599 TRC    ');
         end;
      ARRLDIGI:
         begin
         (* Four characters: rule 4.1, as the Cabrillo column. *)
         Result := Pick(aVariant, 'EL88',
                     '',
                     'EL88',
                     'EL88');
         end;
      MAKROTHEN, BATAVIA_FT8, WWDIGI:
         begin
         Result := Pick(aVariant, 'EL88AA',
                     '',
                     'EL88AA55JJ',
                     'EL88AA');
         end;
      ARRLDXCW, ARRLDXSSB:
         begin
         Result := Pick(aVariant, '599 FL     ',
                     '59         ',
                     '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                     '599 TRC    ');
         end;
      FLORIDAQSOPARTY:
         begin
         (* "DX (including KP4, etc.) operators send DXCC prefix" -- the
            sponsor's rule (audit 2026-11-20, by hand): a station that states
            no location (variant 1) sends its own country. *)
         Result := Pick(aVariant, '599 FL     ',
                     '59  ' + Format('%-7s', [PinStation(aStation, FLORIDAQSOPARTY).MyCountry]),
                     '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                     '599 TRC    ');
         end;
      ARRLSSCW, ARRLSSSSB:
         begin
         Result := Pick(aVariant, '7    A 84 WCF ',
                     '123        ',
                     '4567 A 84 WCF ',
                     '7          ');
         end;
      ARRLVHFJAN, ARRLVHFJUN, ARRLVHFSEP, CQVHF, STEWPERRY:
         begin
         Result := Pick(aVariant, '599 EL88AA ',
                     '59         ',
                     '599 EL88AA55JJ',
                     '599 EL88AA ');
         end;
      RU3AXMEMORIAL:
         begin
         (* Issue 57, rule 4 (2025): RS(T) + the FOUR-character grid,
            whatever length MY GRID is stated at. *)
         Result := Pick(aVariant, '599 EL88   ',
                     '59         ',
                     '599 EL88   ',
                     '599 EL88   ');
         end;
      BWQP:
         begin
         Result := Pick(aVariant, '599 TOM   FL     ',
                     '59               ',
                     '599 TOMASZ-THE-VERY-LONG-NAME ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                     '599 TOM   TRC    ');
         end;
      PAQSOPARTY, CALQSOPARTY, VAQP:
         begin
         (* Rule 5.a (Pennsylvania), California's and Virginia's: a station with no MY STATE
            sends DX (2026-11-20). *)
         Result := Pick(aVariant, 'FL   7     ',
                     'DX   123   ',
                     'ABCDEFGHIJKLMNOPQRSTUVWXYZ 4567  ',
                     'TRC  7     ');
         end;
      DELAWAREQSOPARTY:
         begin
         (* A DX entrant sends DX (2026-11-20 audit). *)
         Result := Pick(aVariant, '599 FL     ',
                     '59  DX     ',
                     '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                     '599 TRC    ');
         end;
      CUPURAL, UKRAINECHAMPIONSHIP:
         begin
         Result := Pick(aVariant, 'FL   7     ',
                     '     123   ',
                     'ABCDEFGHIJKLMNOPQRSTUVWXYZ 4567  ',
                     'TRC  7     ');
         end;
      CROATIAN:
         begin
         (* THE ITU ZONE, WHATEVER MY STATE SAYS, at every roster station
            (none is Croatian) -- NY4I, 2026-12-15; the 9A side is pinned by
            uTestCabrilloColumns.Test_CroatianSendsCountyOrITUZone. *)
         Result := Pick(aVariant, '599 5      ',
                     '59',
                     '599 12     ',
                     '599 5      ');
         end;
      CQ160CW, CQ160SSB, GAGARINCUP, KCJ, OZCR_O, OZCR_Z, WWPMC, WRTC, BSCI,
      IRTS, EUDX:
         begin
         Result := Pick(aVariant, '599 FL     ',
                     '59',
                     '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                     '599 TRC    ');
         end;
      CQWWCW, CQWWSSB, EUROPEANHFC, GACWWWSACW, JTDX, KVP, WWIH:
         begin
         Result := Pick(aVariant, '599 05     ',
                     '59',
                     '599 12     ',
                     '599 05     ');
         end;
      EUSPRINT_SPRING_CW, CWOPEN, EUSPRINT_SPRING_SSB, EUSPRINT_AUTUMN_CW, EUSPRINT_AUTUMN_SSB,
      MST:
         begin
         Result := Pick(aVariant, '7   TOM    ',
                     '123        ',
                     '4567 TOMASZ-THE-VERY-LONG-NAME',
                     '7   TOM    ');
         end;
      EUROPEANVHF, TESLA, RADIOVHFFD, OZHCRVHF:
         begin
         Result := Pick(aVariant, '599 7    EL88AA ',
                     '59  123         ',
                     '599 4567 EL88AA55JJ',
                     '599 7    EL88AA ');
         end;
      RTC:
         begin
         (* A serial and a grid: no report is sent. *)
         Result := Pick(aVariant, '7 EL88AA', '123', '4567 EL88AA55JJ', '7 EL88AA');
         end;
      ARRLFIELDDAY, WINTERFIELDDAY:
         begin
         Result := Pick(aVariant, '1D  WCF     ',
                     '            ',
                     '1D  WCF     ',
                     '            ');
         end;
      FOCMARATHON:
         begin
         Result := Pick(aVariant, '599 1234   ',
                     '59         ',
                     '599 1234   ',
                     '599        ');
         end;
      GENERALQSO:
         begin
         Result := Pick(aVariant, '599 TOM   FL     ',
                     '59               ',
                     '599 TOMASZ-THE-VERY-LONG-NAME ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                     '599 TOM   TRC    ');
         end;
      UKEI, IOTA, NRAUBALTICCW, NRAUBALTICSSB, RSGB18, UBACW, UBASSB, DARC10M,
      CQIR:
         begin
         Result := Pick(aVariant, '599 7    FL     ',
                     '59  123         ',
                     '599 4567 ABCDEFGHIJKLMNOPQRSTUVWXYZ ',
                     '599 7 TRC');
         end;
      IARU:
         begin
         Result := Pick(aVariant, '599 FL     ',
                     '59',
                     '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                     '599 TRC    ');
         end;
      INTERNETSPRINT, SPRINTSSB, NASPRINTRTTY, NCCCSPRINT:
         begin
         Result := Pick(aVariant, '7    TOM     FL      ',
                     '123          DX      ',
                     '4567 TOMASZ-THE-VERY-LONG-NAME ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                     '7    TOM     TRC     ');
         end;
      (* A name, and a state, a province or DX (2015 rules; issue 390). *)
      LQP:
         begin
         Result := Pick(aVariant, '  TOM        FL  ',
                     '             DX  ',
                     '  TOMASZ-THE-VERY-LONG-NAME ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                     '  TOM        TRC ');
         end;
      MINNQSOPARTY, NAQSOCW, NAQSOSSB, NAQSORTTY, CWOPS, SST:
         begin
         Result := Pick(aVariant, '  TOM        FL  ',
                     '                 ',
                     '  TOMASZ-THE-VERY-LONG-NAME ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                     '  TOM        TRC ');
         end;
      NASPRINTCW:
         begin
         Result := Pick(aVariant, '7    TOM     FL      ',
                     '123          DX      ',
                     '4567 TOMASZ-THE-VERY-LONG-NAME ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                     '7    TOM     TRC     ');
         end;
      PACC:
         begin
         if aStation = psPA then
            begin
            (* A DUTCH ENTRANT SENDS RST AND ITS PROVINCE, or RST and the
               serial when MY STATE is empty -- Q22 (NY4I, 2026-10-16,
               docs/CONTEST_FACTORY_OPEN_QUESTIONS.md), D7's
               RSTAndQSONumberOrDomesticQTHExchange arm. It was the serial
               below at every station until then: the defect. Changed by
               hand. *)
            Result := Pick(aVariant, '599 FL     ',
                        '59   123   ',
                        '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                        '599 TRC    ');
            end
         else
            begin
            Result := Pick(aVariant, '599 7      ',
                        '59  123    ',
                        '599 4567   ',
                        '599 7      ');
            end;
         end;
      POTA:
         begin
         Result := Pick(aVariant, '599 FL', '59', '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ', '599 TRC');
         end;
      RAEM:
         begin
         Result := Pick(aVariant, '7 FL', '123', '4567 ABCDEFGHIJKLMNOPQRSTUVWXYZ', '7 TRC');
         end;
      RFCHAMPIONSHIPCW, RFCHAMPIONSHIPSSB, R9W_UW9WK_MEMORIAL:
         begin
         Result := Pick(aVariant, '  FL      7 ',
                     '      123 ',
                     '  ABCDEFGHIJKLMNOPQRSTUVWXYZ    4567 ',
                     '  TRC      7 ');
         end;
      RFASCHAMPIONSHIPCW:
         begin
         Result := Pick(aVariant, 'FL    7    ',
                     '    123    ',
                     'ABCDEFGHIJKLMNOPQRSTUVWXYZ 4567    ',
                     'TRC   7    ');
         end;
      RSGB_ROPOCO_CW, RSGB_ROPOCO_SSB:
         begin
         (* Issue 35: a first contact, so our own six characters. *)
         Result := Pick(aVariant, '599 EL88AA ',
                     '59         ',
                     '599 EL88AA ',
                     '599 EL88AA ');
         end;
      PCC:
         begin
         Result := Pick(aVariant, '599    7   ',
                     '59   123   ',
                     '599  4567   ',
                     '599    7   ');
         end;
      RADIOMEMORY:
         begin
         Result := Pick(aVariant, '599 FL              ',
                     '59                  ',
                     '599 ABCDEFGHIJKLMNOPQRSTUVWXYZ',
                     '599 TRC             ');
         end;
      RADIOYOC:
         begin
         (* Q136 (2026-10-22): the age (MY STATE) and the serial -- the
            Youth Championship RF's helper and rows. *)
         Result := Pick(aVariant, 'FL 7',
                     '   123 ',
                     'ABCDEFGHIJKLMNOPQRSTUVWXYZ 4567 ',
                     'TRC 7');
         end;
   else
      begin
      Result := '<not pinned>';
      end;
   end;

   (* Idaho's and Nebraska's DX entrant sends its prefix (2026-11-27). *)
   if (aContest in [IDAHOQSOPARTY, NEBRASKAQSO]) and
      (aVariant = 1) and (Trim(Result) = '59') then
      begin
      Result := '59  ' + Format('%-7s', [PinStation(aStation, aContest).MyCountry]);
      end;

   (* CALIFORNIA, PENNSYLVANIA AND VIRGINIA WRITE THE SERIAL BEFORE THE
     QTH, the sponsors' order (2026-11-28). These rows pinned the QTH
     first: its last word is the serial. *)
   if aContest in [CALQSOPARTY, PAQSOPARTY, VAQP] then
      begin
      rows := Trim(Result);
      at := Length(rows);
      while (at > 0) and (rows[at] <> ' ') do
         begin
         Dec(at);
         end;
      Result := Format('%-4s %-6s',
                       [Copy(rows, at + 1, Length(rows)), Trim(Copy(rows, 1, at))]);
      end;
end;

procedure TADIFSentExchangeTests.Test_EveryContestSendsItsPinnedSTXString;
var
   s: TPinStation;
   c: ContestType;
   v: integer;
   checked: integer;
begin
   BeginTest('Test_EveryContestSendsItsPinnedSTXString');
   checked := 0;
   for c := Low(ContestType) to High(ContestType) do
      begin
      for s := Low(TPinStation) to High(TPinStation) do
         begin
         for v := 0 to 3 do
            begin
            CheckEquals(Trim(DeleteRepeatedSpaces(PinnedSent(c, s, v))),
                        ProgramSent(c, PinStation(s, c), v),
                        string(ContestTypeSA[c]) + ' at ' + PinStationCall(s) +
                        ', input ' + IntToStr(v) + ': STX_STRING');
            Inc(checked);
            end;
         end;
      end;
   CheckEquals((Ord(High(ContestType)) + 1) * (Ord(High(TPinStation)) + 1) * 4, checked,
               'contest x station x input STX_STRINGs pinned');
end;

(* A CONTEST THAT STATES NO LAYOUT -- the base, which the classless
   DUMMYCONTEST runs, and the helper the fourteen call by name. It used to
   answer 'Error generating my exchange' (the base) and 'None' (the
   fourteen). Both are gone: the helper RAISES, the caller reports it, and
   the field is left out (F25/F26, NY4I 2026-10-14). *)
procedure TADIFSentExchangeTests.Test_TheBaseStatesNoLayoutAndSaysSo;
var
   obj: TContestBase;
   sent, failure: string;
   v: integer;
begin
   BeginTest('Test_TheBaseStatesNoLayoutAndSaysSo');
   obj := TContestBase.Create(NoContest);
   try
      for v := 0 to 3 do
         begin
         CheckFalse(obj.TryFormatADIFSentExchange(PinMy(v), PinQso(v), sent, failure),
                    'the base reports a failure, input ' + IntToStr(v));
         CheckEquals('', sent, 'and answers no text, input ' + IntToStr(v));
         CheckTrue(Pos('EContestNotStated', failure) > 0,
                   'and names why: ' + failure);
         CheckEquals('', obj.FormatADIFSentExchange(PinMy(v), PinQso(v)),
                     'FormatADIFSentExchange answers the same, input ' + IntToStr(v));
         end;
   finally
      obj.Free;
      end;
end;

(* THE REPORTING ITSELF (NY4I 2026-10-14: "we should report an error as the
   silent error is not good"). A getter that raises is not swallowed into a
   made-up value: Try answers False with the reason, the text is '', and an
   Error is WRITTEN that names the contest and the QSO (call, band, mode,
   time). A getter that works answers True and writes nothing. *)
procedure TADIFSentExchangeTests.Test_AFailureIsReportedNotSwallowed;
var
   failing, good: TContestBase;
   capture: TCaptureAppender;
   keep: ILogAppender;
   lg: TLogLogger;
   savedLevel: TLogLevel;
   sent, failure, line: string;
   qso: ContestExchange;
begin
   BeginTest('Test_AFailureIsReportedNotSwallowed');
   qso := PinQso(0);
   qso.Callsign := 'W1AW';
   qso.Band := Band20;
   qso.Mode := CW;
   qso.tSysTime.qtYear := 26;
   qso.tSysTime.qtMonth := 1;
   qso.tSysTime.qtDay := 15;
   qso.tSysTime.qtHour := 12;
   qso.tSysTime.qtMinute := 1;

   capture := TCaptureAppender.Create('capture');
   keep := capture;
   lg := TLogLogger.GetLogger('uContestBase');
   savedLevel := lg.Level;
   lg.Level := Log4D.Error;
   lg.AddAppender(keep);
   failing := TFailingContest.Create(ContestHandleOf(CQWWRTTY));
   good := Make(CUPRFCW, PinStation(psUS, CUPRFCW));
   try
      CheckFalse(failing.TryFormatADIFSentExchange(PinMy(0), qso, sent, failure),
                 'a getter that raises is a reported failure');
      CheckEquals('', sent, 'and no text stands in for the exchange');
      CheckTrue(Pos('EConvertError', failure) > 0, 'the class is named: ' + failure);
      CheckTrue(Pos('injected failure', failure) > 0, 'the message is named: ' + failure);
      CheckEquals('', failing.FormatADIFSentExchange(PinMy(0), qso),
                  'FormatADIFSentExchange answers no text either');

      CheckTrue(capture.Lines.Count >= 1, 'an Error was written, not swallowed');
      line := capture.Lines.Text;
      CheckTrue(Pos('CQ-WW-RTTY', line) > 0, 'it names the contest: ' + line);
      CheckTrue(Pos('W1AW', line) > 0, 'it names the call: ' + line);
      CheckTrue(Pos('20m', line) > 0, 'it names the band: ' + line);
      CheckTrue(Pos('CW', line) > 0, 'it names the mode: ' + line);
      CheckTrue(Pos('2026-01-15 1201', line) > 0, 'it names the time: ' + line);
      CheckTrue(Pos('injected failure', line) > 0, 'it carries the reason: ' + line);

      capture.Lines.Clear;
      CheckTrue(good.TryFormatADIFSentExchange(PinMy(0), qso, sent, failure),
                'a contest that builds its string is not a failure');
      CheckEquals('7 FL', sent, 'and its text is the text');
      CheckEquals('', failure, 'with no reason');
      CheckEquals(0, capture.Lines.Count, 'and nothing is written');
   finally
      lg.RemoveAppender(keep);
      lg.Level := savedLevel;
      keep := nil;
      failing.Free;
      good.Free;
      end;
end;

procedure TADIFSentExchangeTests.RunAllTests;
begin
   Test_EveryContestSendsItsPinnedSTXString;
   Test_TheBaseStatesNoLayoutAndSaysSo;
   Test_AFailureIsReportedNotSwallowed;
end;

end.
