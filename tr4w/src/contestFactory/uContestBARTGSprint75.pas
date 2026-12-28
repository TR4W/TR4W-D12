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

(* THE BARTG SPRINT75 CONTEST -- added 2026-12-28 (issue 466), registered by
  its id. WA7BNM id 513. The sponsor's rules are
  docs/ContestRules/BARTG/bartg-sprint75-rules-2026-v1.txt (the PDF beside it
  is the original). Bands, exchange, points, multipliers and score are the
  series' (uContestBARTGSprintBase, where each is quoted). ITS OWN:

    * mode -- "75 baud RTTY only (use Cabrillo mode code RY in your log)".
      The log has no baud rate, so an RTTY contact is credited at any speed,
      and TR4W does not set 75 baud in the RTTY engine: the operator does.
    * when -- "the fourth Sunday of April from 1700 UTC until 2059 UTC".

  CABRILLO CONTEST: BARTG-SPRINT, the January Sprint's name -- what WA7BNM and
  DXLog.net (BARTG_S75) both give this contest. The rules name none, and the
  sponsor's robot is told the contest on its own page. *)
unit uContestBARTGSprint75;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase, uContestBARTGSprintBase;

const
   (* ITS ID -- stored data from the moment it is registered. *)
   BARTG_SPRINT75_CONTEST_ID = 'BARTG-SPRINT75';

type
   TContestBARTGSprint75 = class(TContestBARTGSprintBase)
   protected
      function GetDisplayName: string; override;
      function GetSchedule: string; override;
      function GetCabrilloName: string; override;
      function GetADIFContestId: string; override;
      function GetWA7BNMId: integer; override;
      function GetFriendlyName: string; override;
   public
      function UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean; override;
      (* THE CABRILLO MODE COLUMN -- "use Cabrillo mode code RY in your
         log". *)
      function CabrilloModeString(aMode: ModeType;
                                  aExtMode: ExtendedModeType): string; override;
   public
      (* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
         TContestBase.DefaultCategoryMode. *)
      function DefaultCategoryMode: tCategoryMode; override;
   end;

implementation

uses
   uContestRegistry;

function TContestBARTGSprint75.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   Result := (aMode = Digital) and
             DigitalSubmodeIsRTTY(aExtMode);
end;

function TContestBARTGSprint75.CabrilloModeString(aMode: ModeType;
                                                  aExtMode: ExtendedModeType): string;
begin
   Result := CabrilloModeCreditedRTTYAsRY(aMode, aExtMode);
end;

function TContestBARTGSprint75.GetDisplayName: string;
begin
   Result := 'BARTG Sprint75 Contest';
end;

(* "the fourth Sunday of April from 1700 UTC until 2059 UTC". *)
function TContestBARTGSprint75.GetSchedule: string;
begin
   Result := '4th Sunday of April at 17:00 UTC for 4h';
end;

(* The January Sprint's name, on purpose -- see the header. *)
function TContestBARTGSprint75.GetCabrilloName: string;
begin
   Result := 'BARTG-SPRINT';
end;

(* Its own id: ADIF 3.1.8's Contest_ID enumeration has BARTG-RTTY and
   BARTG-SPRINT only, and a log must come back as the contest it was. *)
function TContestBARTGSprint75.GetADIFContestId: string;
begin
   Result := 'BARTG-SPRINT75';
end;

function TContestBARTGSprint75.GetWA7BNMId: integer;
begin
   Result := 513;
end;

function TContestBARTGSprint75.GetFriendlyName: string;
begin
   Result := 'BARTG Sprint75 Contest';
end;

(* RTTY: the sponsor's rules say RTTY only, and UsesMode credits RTTY alone. *)
function TContestBARTGSprint75.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmRTTY;
end;

initialization
   RegisterContestById(BARTG_SPRINT75_CONTEST_ID, TContestBARTGSprint75);

end.
