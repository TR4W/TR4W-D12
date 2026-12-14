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

(* THE MY-EXCHANGE AS ADIF SEES IT -- NAMED HELPERS, ONE PER DISTINCT OUTPUT.
  M11 S9b, 2026-10-14 (docs/CONTEST_FACTORY_M11_PLAN.md S9b; NY4I's ruling
  on Q92, option 2).

  WHAT IT REPLACES. FormatADIFExchangeOfKind was a `case` over the session's
  exchange shape (ExchangeType) with one arm per shape -- the third of the
  four exchange-shape machines. It was TContestBase's default, so every
  contest without an override of its own reached it through the base. Now
  each contest class states its STX_STRING (TContestBase.FormatADIFSentExchange,
  through the protected GetADIFSentExchange) by CALLING one of the helpers
  below. No enum selects a helper, and nothing here names a contest or an
  exchange shape (CONTEST_OWNERSHIP_DESIGN.md 1.3).

  ONE HELPER PER OUTPUT, NOT PER SHAPE. The classes that reached the
  machine run 49 shapes; the 26 arms that built a string printed 22 distinct
  layouts for them, because several arms already shared a body ('%-3d %-7s'
  of the RST and the state served five). A helper per shape would have been
  that body written five times. A helper is named for what it prints.

  EACH BODY IS ITS ARM, AS IT STOOD -- INCLUDING THE WIDTH OF WHAT IT READS.
  The machine copied MY STATE, MY NAME, MY GRID, MY PARK and MY ZONE into
  ShortStrings first (twenty characters, a grid seven, a park ten), so a
  longer value was cut before it reached the format. The Clipped... functions
  below do the same cut, so a helper prints exactly what the arm printed for
  every input; the pin (uTestADIFSentExchange) feeds a 26-character state to
  prove it.

  THE ARMS NO REGISTERED CONTEST REACHED went with the machine: the n4af
  RSTQSONumberOrDomesticQTH arm and QSONumberAndAge, and six labels of the
  'not yet implemented' arm. Their enum members stay until the deletion
  stage.

  THREE LAYOUTS WERE NEVER BUILT, AND ARE BUILT NOW (plan F25, fixed
  2026-10-14, NY4I: "F25 was an artifact where the ADIF exchange generation
  had an error ... report an error as the silent error is not good").
  The machine's format for QSONumberAndGridSquare ('%-3s' of a number),
  RSTZoneAndPossibleDomesticQTH ('%02u' of a ShortString) and
  AgeAndQSONumber (three specifiers, two arguments) raised, its own
  try/except swallowed it, and the caller got a placeholder string,
  'Error generating my exchange', as STX_STRING for the Cup RF's three
  runnings, CQ WW RTTY and the Youth Championship RF. Each of those five
  contests now exports what the SAME class prints in its Cabrillo sent column
  (ADIFSentQSONumberStateShort, ADIFSentRSTZoneStateDX and
  ADIFSentStateQSONumber2 below), because that column was never broken.

  THERE IS NO PLACEHOLDER ANSWER ANY MORE. A contest that states no layout
  (the base, and the fourteen registered contests whose exchange was on the
  machine's "not yet implemented" list -- plan F26) calls ADIFSentNotImplemented,
  which RAISES EADIFExchangeNotImplemented. TContestBase.TryFormatADIFSentExchange
  catches it, and anything else a helper raises, logs an Error that names the
  contest and the QSO, and answers failure; PostUnit then omits STX_STRING
  from that record and tells the operator once per export. A field left out
  is honest. 'None' and 'Error generating my exchange' were both a lie a
  robot would read as an exchange. *)
unit uADIFExchange;

{$I tr4w.inc}

interface

uses
  VC,
  SysUtils,
  uContestBase;   // TMyStationExchange and nothing else

type
  (* RAISED BY A CONTEST THAT STATES NO STX_STRING LAYOUT -- see
     ADIFSentNotImplemented. It is a distinct class so a test (and a reader of
     the log) can tell "this contest has no layout" from a format that
     raised. *)
  EADIFExchangeNotImplemented = class(Exception);

(* Each helper is one contest's STX_STRING, built from the worked QSO (the
  RST and serial SENT) and the station's own exchange. The caller has decided
  the QSO is a good one. *)

(* The grid alone: the Grid and Grid2 exchanges. *)
function ADIFSentGrid(const aMy: TMyStationExchange;
                      const aQso: ContestExchange): string;

(* The state alone: a geographic coordinate or a coordinate sum is typed into
   MY STATE. *)
function ADIFSentState(const aMy: TMyStationExchange;
                       const aQso: ContestExchange): string;

(* The park reference alone. *)
function ADIFSentPark(const aMy: TMyStationExchange;
                      const aQso: ContestExchange): string;

(* '%-3d %-7s' of the RST and the state: the Power, Age, Continent and
   Domestic-or-DX exchanges. *)
function ADIFSentRSTState(const aMy: TMyStationExchange;
                          const aQso: ContestExchange): string;

(* ADIFSentRSTState with 'DX' for a station that has no state: '%-3d %-7s'.
   THE STX_STRING IS THE INFORMATION TRANSMITTED (2026-10-27, NY4I), so a DX
   entrant in a party whose rules have it send "DX" exports "599 DX", the
   text its Cabrillo sent column (CabrilloSentRSTStateOrDX) prints. The
   plain helper above writes the empty MY STATE as it is, for the contests
   whose entrant sends nothing in that place. *)
function ADIFSentRSTStateOrDX(const aMy: TMyStationExchange;
                              const aQso: ContestExchange): string;

(* '%-3d %-7s' of the RST and the grid. *)
function ADIFSentRSTGrid(const aMy: TMyStationExchange;
                         const aQso: ContestExchange): string;

(* '%-3d %-5s %-7s' of the RST, the name and the state. *)
function ADIFSentRSTNameQTH(const aMy: TMyStationExchange;
                            const aQso: ContestExchange): string;

(* '%-3d %-16s' of the RST and the age (and a possible SK). *)
function ADIFSentRSTAgeSK(const aMy: TMyStationExchange;
                          const aQso: ContestExchange): string;

(* '%-3d %-4d %-7s' of the RST, the serial and the grid. *)
function ADIFSentRSTQSONumberGrid(const aMy: TMyStationExchange;
                                  const aQso: ContestExchange): string;

(* '%-3d %03d ' of the RST and the serial. *)
function ADIFSentRSTQSONumber(const aMy: TMyStationExchange;
                              const aQso: ContestExchange): string;

(* The serial alone, no report, zero-padded to three digits: '007'
  (2026-12-14, the first exchange of a serial only). *)
function ADIFSentQSONumber(const aMy: TMyStationExchange;
                           const aQso: ContestExchange): string;

(* The RST and the serial and the state: '%-3d %d%-6s' with the serial run
   into a state of TRC, '%-3d %-4d %-6s ' otherwise. *)
function ADIFSentRSTQSONumberState(const aMy: TMyStationExchange;
                                   const aQso: ContestExchange): string;

(* '%-3d %-7d' of the RST and the zone as a plain number. *)
function ADIFSentRSTPrefecture(const aMy: TMyStationExchange;
                               const aQso: ContestExchange): string;

(* '%-3d %-7.2d' of the RST and the zone to two digits. *)
function ADIFSentRSTZone(const aMy: TMyStationExchange;
                         const aQso: ContestExchange): string;

(* '%-3d %-7s' of the RST and MY PREFECTURE when one is stated, else
   ADIFSentRSTZone (log schema 14: the JIDX's Japanese entrant). *)
function ADIFSentRSTPrefectureOrZone(const aMy: TMyStationExchange;
                                     const aQso: ContestExchange): string;

(* The state when there is one, else the zone: '%-3d %-7s' or '%-3d %-7d'. *)
function ADIFSentRSTZoneOrState(const aMy: TMyStationExchange;
                                const aQso: ContestExchange): string;

(* The state when there is one, else the serial: '%-3d %-7s' or
   '%-4d %03u   '. *)
function ADIFSentRSTStateOrQSONumber(const aMy: TMyStationExchange;
                                     const aQso: ContestExchange): string;

(* '%-3d %-10s' of the RST and the previous postal code, which the export
   never had: always blank. *)
function ADIFSentRSTPostalCode(const aMy: TMyStationExchange;
                               const aQso: ContestExchange): string;

(* '%-3d %-7s' of the serial and the name. *)
function ADIFSentQSONumberName(const aMy: TMyStationExchange;
                               const aQso: ContestExchange): string;

(* '%-4d %-7s %-8s' of the serial, the name and the state -- 'DX' when the
   station has none. *)
function ADIFSentQSONumberNameState(const aMy: TMyStationExchange;
                                    const aQso: ContestExchange): string;

(* '  %-10s %-4s' of the name and the state. *)
function ADIFSentNameState(const aMy: TMyStationExchange;
                           const aQso: ContestExchange): string;

(* '%-4d %-6s' of the serial then the state: the sponsor's order, and the
  order the received exchange is written in, for a party that sends "QSO
  number and QTH" (California, Pennsylvania, Virginia). *)
function ADIFSentQSONumberThenState(const aMy: TMyStationExchange;
                                    const aQso: ContestExchange): string;

(* '%-4s %-6d' of the state then the serial. *)
function ADIFSentStateThenQSONumber(const aMy: TMyStationExchange;
                                    const aQso: ContestExchange): string;

(* '%-3s %03d    ' of the state then the serial. *)
function ADIFSentStateAndQSONumberSum(const aMy: TMyStationExchange;
                                      const aQso: ContestExchange): string;

(* '  %s    %03d ' of the state then the serial. *)
function ADIFSentIndentedStateAndQSONumber(const aMy: TMyStationExchange;
                                           const aQso: ContestExchange): string;

(* '%-.3u%-7.3d' of the previous serial received (never carried by the
   export: always 0) and the serial sent. *)
function ADIFSentQSONumberPreviousQSONumber(const aMy: TMyStationExchange;
                                            const aQso: ContestExchange): string;

(* '%.*d %-6.4s ' of the serial (three digits at least) and the state SENT,
   cut to four characters: the Cup RF's three runnings, whose MY STATE is the
   grid they send. The text the same classes print in their Cabrillo sent
   column (CabrilloSentQSONumberStateShort). Plan F25, fixed 2026-10-14 (NY4I). *)
function ADIFSentQSONumberStateShort(const aMy: TMyStationExchange;
                                     const aQso: ContestExchange): string;

(* '%-3d %.2u %-4s' of the RST, the zone to two digits and the state, 'DX'
   when the station has none: CQ WW RTTY. The text the class prints in its
   Cabrillo sent column (CabrilloSentRSTZoneStateDX). Plan F25, fixed
   2026-10-14 (NY4I). *)
function ADIFSentRSTZoneStateDX(const aMy: TMyStationExchange;
                                const aQso: ContestExchange): string;

(* '%-2s %.*d ' of the state and the serial (three digits at least): the
   Youth Championship RF. The text the class prints in its Cabrillo sent
   column (CabrilloSentStateQSONumber2). Plan F25, fixed 2026-10-14 (NY4I). *)
function ADIFSentStateQSONumber2(const aMy: TMyStationExchange;
                                 const aQso: ContestExchange): string;

(* A CONTEST WITH NO STX_STRING LAYOUT: RAISES EADIFExchangeNotImplemented.
   Fourteen registered contests call it (plan F26: their exchange was on the
   machine's "not yet implemented" list, and the layout needs the sponsor's
   rules), and the base calls it for a contest that states nothing. It used
   to answer 'None' and 'Error generating my exchange', a value a robot would
   read as an exchange; the caller reports the failure and leaves the field
   out instead. *)
function ADIFSentNotImplemented(const aMy: TMyStationExchange;
                                const aQso: ContestExchange): string;

implementation

uses
  uCabrilloExchange,   // SerialWidth only: the three F25 layouts print the
                       // same serial the Cabrillo column does.
  uPOTAReference;      // NormalizedPOTAParkList (a park list is not clipped)

(* THE MACHINE'S SHORTSTRINGS. It copied each station field into a ShortString
   of the width VC gives it, once, at the top, and every arm read the copy.
   Str20 for the state, name and zone, GridString (7) for the grid and Str10
   for the park. The cut is reproduced here so a longer value prints as it
   did. *)
function ClippedState(const aMy: TMyStationExchange): string;
begin
  Result := string(Str20(aMy.MyState));
end;

function ClippedName(const aMy: TMyStationExchange): string;
begin
  Result := string(Str20(aMy.MyName));
end;

function ClippedGrid(const aMy: TMyStationExchange): string;
begin
  Result := string(GridString(aMy.MyGrid));
end;

(* A LIST OF PARKS IS NEVER CUT (issue 397). The machine's string[10] held one
   reference (seven or eight characters); an activation from several parks
   (MY PARK 'US-1234,US-9876') lost the second one, or half of it. A text that
   IS a list of parks prints whole, in ADIF's list form (no spaces); anything
   else is cut at ten as before. The only limit is therefore the operator's
   own list: STX_STRING is free text in ADIF, and the panel shows the same
   string. *)
function ClippedPark(const aMy: TMyStationExchange): string;
begin
  Result := NormalizedPOTAParkList(aMy.MyPark);
  if Result = '' then
    begin
    Result := string(Str10(aMy.MyPark));
    end;
end;

function ClippedZone(const aMy: TMyStationExchange): integer;
begin
  Result := StrToIntDef(AnsiString(Str20(aMy.MyZone)), 0);
end;

function ADIFSentGrid(const aMy: TMyStationExchange;
                      const aQso: ContestExchange): string;
begin
  Result := ClippedGrid(aMy);
end;

function ADIFSentState(const aMy: TMyStationExchange;
                       const aQso: ContestExchange): string;
begin
  Result := ClippedState(aMy);
end;

function ADIFSentPark(const aMy: TMyStationExchange;
                      const aQso: ContestExchange): string;
begin
  Result := ClippedPark(aMy);
end;

function ADIFSentRSTState(const aMy: TMyStationExchange;
                          const aQso: ContestExchange): string;
begin
  Result := Format('%-3d %-7s', [aQso.RSTSent, ClippedState(aMy)]);
end;

(* The DX rule is uCabrilloExchange.SentStateOrDX's, substituted for MY STATE
   before the plain helper cuts and prints it (the same twenty characters). *)
function ADIFSentRSTStateOrDX(const aMy: TMyStationExchange;
                              const aQso: ContestExchange): string;
var
  sent: TMyStationExchange;
begin
  sent := aMy;
  sent.MyState := SentStateOrDX(aMy);
  Result := ADIFSentRSTState(sent, aQso);
end;

function ADIFSentRSTGrid(const aMy: TMyStationExchange;
                         const aQso: ContestExchange): string;
begin
  Result := Format('%-3d %-7s', [aQso.RSTSent, ClippedGrid(aMy)]);
end;

function ADIFSentRSTNameQTH(const aMy: TMyStationExchange;
                            const aQso: ContestExchange): string;
begin
  Result := Format('%-3d %-5s %-7s',
     [aQso.RSTSent, ClippedName(aMy), ClippedState(aMy)]);
end;

function ADIFSentRSTAgeSK(const aMy: TMyStationExchange;
                          const aQso: ContestExchange): string;
begin
  Result := Format('%-3d %-16s', [aQso.RSTSent, ClippedState(aMy)]);
end;

function ADIFSentRSTQSONumberGrid(const aMy: TMyStationExchange;
                                  const aQso: ContestExchange): string;
begin
  Result := Format('%-3d %-4d %-7s',
     [aQso.RSTSent, aQso.NumberSent, ClippedGrid(aMy)]);
end;

(* '%03d' is a WIDTH in Pascal's Format, not a zero-pad flag: serial 7 prints
   as '  7'. Issue 177 asked for the C spelling and got this. Pinned as it
   prints. *)
function ADIFSentRSTQSONumber(const aMy: TMyStationExchange;
                              const aQso: ContestExchange): string;
begin
  Result := Format('%-3d %03d ', [aQso.RSTSent, aQso.NumberSent]);
end;

(* '%.3d' -- in Pascal's Format the PRECISION zero-pads an integer, which
   '%03d' above does not. *)
function ADIFSentQSONumber(const aMy: TMyStationExchange;
                           const aQso: ContestExchange): string;
begin
  Result := Format('%.3d', [aQso.NumberSent]);
end;

function ADIFSentRSTQSONumberState(const aMy: TMyStationExchange;
                                   const aQso: ContestExchange): string;
begin
  if ClippedState(aMy) = 'TRC' then
     begin
     Result := Format('%-3d %d%-6s',
        [aQso.RSTSent, aQso.NumberSent, ClippedState(aMy)]);
     end
  else
     begin
     Result := Format('%-3d %-4d %-6s ',
        [aQso.RSTSent, aQso.NumberSent, ClippedState(aMy)]);
     end;
end;

function ADIFSentRSTPrefecture(const aMy: TMyStationExchange;
                               const aQso: ContestExchange): string;
begin
  Result := Format('%-3d %-7d', [aQso.RSTSent, ClippedZone(aMy)]);
end;

function ADIFSentRSTZone(const aMy: TMyStationExchange;
                         const aQso: ContestExchange): string;
begin
  Result := Format('%-3d %-7.2d', [aQso.RSTSent, ClippedZone(aMy)]);
end;

function ADIFSentRSTPrefectureOrZone(const aMy: TMyStationExchange;
                                     const aQso: ContestExchange): string;
begin
  if aMy.MyPrefecture <> '' then
     begin
     Result := Format('%-3d %-7s', [aQso.RSTSent, aMy.MyPrefecture]);
     end
  else
     begin
     Result := ADIFSentRSTZone(aMy, aQso);
     end;
end;

function ADIFSentRSTZoneOrState(const aMy: TMyStationExchange;
                                const aQso: ContestExchange): string;
begin
  if ClippedState(aMy) <> '' then
     begin
     Result := Format('%-3d %-7s', [aQso.RSTSent, ClippedState(aMy)]);
     end
  else
     begin
     Result := Format('%-3d %-7d', [aQso.RSTSent, ClippedZone(aMy)]);
     end;
end;

function ADIFSentRSTStateOrQSONumber(const aMy: TMyStationExchange;
                                     const aQso: ContestExchange): string;
begin
  if ClippedState(aMy) <> '' then
     begin
     Result := Format('%-3d %-7s', [aQso.RSTSent, ClippedState(aMy)]);
     end
  else
     begin
     Result := Format('%-4d %03u   ', [aQso.RSTSent, aQso.NumberSent]);
     end;
end;

(* THE MACHINE'S POSTAL-CODE BRANCH NEVER RAN. It chose between MY POSTAL CODE
   (the first contact) and the previous QSO's, by a count (`contacts`) and a
   previous-QTH string that were variables nothing assigned, so it always
   printed the empty previous code. That is what this prints. The RoPoCo's
   postcode is the Cabrillo export's (it carries the previous QTH). *)
function ADIFSentRSTPostalCode(const aMy: TMyStationExchange;
                               const aQso: ContestExchange): string;
begin
  Result := Format('%-3d %-10s', [aQso.RSTSent, '']);
end;

function ADIFSentQSONumberName(const aMy: TMyStationExchange;
                               const aQso: ContestExchange): string;
begin
  Result := Format('%-3d %-7s', [aQso.NumberSent, ClippedName(aMy)]);
end;

function ADIFSentQSONumberNameState(const aMy: TMyStationExchange;
                                    const aQso: ContestExchange): string;
var
  state: string;
begin
  state := ClippedState(aMy);
  if state = '' then
     begin
     state := 'DX';
     end;
  Result := Format('%-4d %-7s %-8s', [aQso.NumberSent, ClippedName(aMy), state]);
end;

function ADIFSentNameState(const aMy: TMyStationExchange;
                           const aQso: ContestExchange): string;
begin
  Result := Format('  %-10s %-4s', [ClippedName(aMy), ClippedState(aMy)]);
end;

function ADIFSentQSONumberThenState(const aMy: TMyStationExchange;
                                    const aQso: ContestExchange): string;
begin
  Result := Format('%-4d %-6s', [aQso.NumberSent, ClippedState(aMy)]);
end;

function ADIFSentStateThenQSONumber(const aMy: TMyStationExchange;
                                    const aQso: ContestExchange): string;
begin
  Result := Format('%-4s %-6d', [ClippedState(aMy), aQso.NumberSent]);
end;

function ADIFSentStateAndQSONumberSum(const aMy: TMyStationExchange;
                                      const aQso: ContestExchange): string;
begin
  Result := Format('%-3s %03d    ', [ClippedState(aMy), aQso.NumberSent]);
end;

function ADIFSentIndentedStateAndQSONumber(const aMy: TMyStationExchange;
                                           const aQso: ContestExchange): string;
begin
  Result := Format('  %s    %03d ', [ClippedState(aMy), aQso.NumberSent]);
end;

(* The machine's `pnr` (the previous number received) was a variable nothing
   assigned: 0. *)
function ADIFSentQSONumberPreviousQSONumber(const aMy: TMyStationExchange;
                                            const aQso: ContestExchange): string;
begin
  Result := Format('%-.3u%-7.3d', [0, aQso.NumberSent]);
end;

(* The Cabrillo sent column's text for the Cup RF, with the ADIF unit's own
   cut of the state (twenty characters) in front of the column's four. *)
function ADIFSentQSONumberStateShort(const aMy: TMyStationExchange;
                                     const aQso: ContestExchange): string;
begin
  Result := Format('%.*d %-6.4s ',
     [SerialWidth(aQso.NumberSent, 3), aQso.NumberSent, ClippedState(aMy)]);
end;

function ADIFSentRSTZoneStateDX(const aMy: TMyStationExchange;
                                const aQso: ContestExchange): string;
var
  state: string;
begin
  state := ClippedState(aMy);
  if state = '' then
     begin
     state := 'DX';
     end;
  Result := Format('%-3d %.2u %-4s', [aQso.RSTSent, ClippedZone(aMy), state]);
end;

function ADIFSentStateQSONumber2(const aMy: TMyStationExchange;
                                 const aQso: ContestExchange): string;
begin
  Result := Format('%-2s %.*d ',
     [ClippedState(aMy), SerialWidth(aQso.NumberSent, 3), aQso.NumberSent]);
end;

function ADIFSentNotImplemented(const aMy: TMyStationExchange;
                                const aQso: ContestExchange): string;
begin
  Result := '';
  raise EADIFExchangeNotImplemented.Create(
     'this contest states no ADIF STX_STRING layout');
end;

end.
