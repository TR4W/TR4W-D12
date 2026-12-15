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

(* NRAU-BALTIC CONTEST -- SSB.

  The contest is TContestNRAUBalticBase's; this class states only what makes
  it the SSB running: its names and its calendar id (WA7BNM 222, verified
  2026-09-29). The row's ADIFName and CABName are blank, so both are the
  enum's spelling, stated as such -- never ''.

  The Cabrillo name question (calendar NRAU-SSB, TR4W NRAU-BALTIC-SSB) is
  recorded in uContestNRAUBalticCW's header and is NY4I's.

  2026-10-16, Q15 (docs/CONTEST_FACTORY_OPEN_QUESTIONS.md): ANSWERED. NY4I --
  *"it should be NRAU-SSB for the SSB contest"* (WA7BNM's name, ref 222). The
  ADIF Contest_ID stays NRAU-BALTIC-SSB, the ADIF 3.1.6 enumeration's name,
  which ADIF import matches. *)
unit uContestNRAUBalticSSB;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   uContestNRAUBalticBase;

type
   TContestNRAUBalticSSB = class(TContestNRAUBalticBase)
   protected
      function GetDisplayName: string; override;
      function GetSchedule: string; override;
      function GetCabrilloName: string; override;
      function GetADIFContestId: string; override;
      function GetWA7BNMId: integer; override;
      function GetFriendlyName: string; override;
   public
      (* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
         TContestBase.DefaultCategoryMode (2026-12-15). *)
      function DefaultCategoryMode: tCategoryMode; override;
   end;

implementation

uses
   VC, uContestRegistry;

function TContestNRAUBalticSSB.GetDisplayName: string;
begin
   Result := 'NRAU-Baltic Contest, SSB';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row NRAU-BALTIC-SSB: status candidate; rules
   https://www.nraubaltic.eu/rules; rules year 2026/2027. CANDIDATE: date
   from a calendar, not yet checked against the sponsor's rules. *)
function TContestNRAUBalticSSB.GetSchedule: string;
begin
   Result := '2nd Sunday of January at 06:00 UTC for 2h';
end;

function TContestNRAUBalticSSB.GetCabrilloName: string;
begin
   (* The row's CABName was blank (the enum's spelling, NRAU-BALTIC-SSB);
      WA7BNM's name since Q15, 2026-10-16. *)
   Result := 'NRAU-SSB';
end;

function TContestNRAUBalticSSB.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and
      import matches it (M1). *)
   Result := 'NRAU-BALTIC-SSB';
end;

function TContestNRAUBalticSSB.GetWA7BNMId: integer;
begin
   Result := 222;
end;

function TContestNRAUBalticSSB.GetFriendlyName: string;
begin
   Result := 'NRAU-Baltic Contest, SSB';
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- NY4I, 2026-12-15: every contest
   states it; the base has no answer. SSB, the mode this running is named for.
   *)
function TContestNRAUBalticSSB.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmSSB;
end;

initialization
   RegisterContest(NRAUBALTICSSB, TContestNRAUBalticSSB);

end.
