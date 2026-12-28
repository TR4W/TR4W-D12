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

(* THE BARTG JANUARY SPRINT CONTEST -- added 2026-12-14 (NY4I), registered
  by its id. WA7BNM id 230. The sponsor's rules are
  docs/ContestRules/BARTG/bartg-sprint-rules-2025-v3.txt (the PDF beside
  it is the original). Bands, exchange, points, multipliers and score are the
  series' (uContestBARTGSprintBase, where each is quoted). ITS OWN:

    * mode -- "RTTY only (use Cabrillo mode code RY in your log)".
    * when -- "the fourth full weekend of January from 1200 UTC on the
      Saturday to 1159 UTC on the Sunday": 24 hours.

  CABRILLO CONTEST: BARTG-SPRINT -- WA7BNM's Cabrillo names (ref 230) and
  DXLog.net's (BARTG_S). The Cabrillo specification's CONTEST list has no
  BARTG-SPRINT; ADIF 3.1.8's Contest_ID enumeration does, so it is the ADIF
  id too. The rules name none. *)
unit uContestBARTGSprint;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase, uContestBARTGSprintBase;

const
   (* ITS ID -- stored data from the moment it is registered. *)
   BARTG_SPRINT_CONTEST_ID = 'BARTG-SPRINT';

type
   TContestBARTGSprint = class(TContestBARTGSprintBase)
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

function TContestBARTGSprint.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   Result := (aMode = Digital) and
             DigitalSubmodeIsRTTY(aExtMode);
end;

function TContestBARTGSprint.CabrilloModeString(aMode: ModeType;
                                                aExtMode: ExtendedModeType): string;
begin
   Result := CabrilloModeCreditedRTTYAsRY(aMode, aExtMode);
end;

function TContestBARTGSprint.GetDisplayName: string;
begin
   Result := 'BARTG January Sprint Contest';
end;

(* "the fourth full weekend of January from 1200 UTC on the Saturday to
   1159 UTC on the Sunday". *)
function TContestBARTGSprint.GetSchedule: string;
begin
   Result := '4th full weekend of January at 12:00 UTC for 24h';
end;

function TContestBARTGSprint.GetCabrilloName: string;
begin
   (* WA7BNM's Cabrillo name -- see the header. *)
   Result := 'BARTG-SPRINT';
end;

function TContestBARTGSprint.GetADIFContestId: string;
begin
   (* ADIF 3.1.8's Contest_ID enumeration. *)
   Result := 'BARTG-SPRINT';
end;

function TContestBARTGSprint.GetWA7BNMId: integer;
begin
   Result := 230;
end;

function TContestBARTGSprint.GetFriendlyName: string;
begin
   Result := 'BARTG January Sprint Contest';
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode. RTTY: the sponsor's rules say RTTY only, and UsesMode credits RTTY alone. *)
function TContestBARTGSprint.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmRTTY;
end;

initialization
   RegisterContestById(BARTG_SPRINT_CONTEST_ID, TContestBARTGSprint);

end.
