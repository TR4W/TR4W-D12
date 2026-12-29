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

(* THE RSGB RoLo, SSB RUNNING. The rules are shared: uContestRSGBRoLoBase.
  This unit holds the names, the WA7BNM reference and the mode.

  Both runnings have one ADIF id. The importer asks RunsInMode which of them a
  record belongs to (uContestRegistry.ContestOfADIFRecordMode). *)
unit uContestRSGBRoPoCoSSB;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- FIRST, so VC's names win, as in uContestBase. *)
   uSettingsModel,
   VC, uContestBase, uContestRSGBRoLoBase;

type
   TContestRSGBRoPoCoSSB = class(TContestRSGBRoLoBase)
   protected
      function GetDisplayName: string; override;
      function GetSchedule: string; override;
      function GetCabrilloName: string; override;
      function GetADIFContestId: string; override;
      function GetWA7BNMId: integer; override;
      function GetFriendlyName: string; override;
   public
      function UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean; override;
      function RunsInMode(aMode: ModeType): boolean; override;
      function DefaultCategoryMode: tCategoryMode; override;
   end;

implementation

uses
   uContestRegistry;

function TContestRSGBRoPoCoSSB.GetDisplayName: string;
begin
   Result := 'RSGB RoLo SSB';
end;

(* No dated events: NY4I's intake of 2026-11-17. The sponsor's calendars have
   not listed the contest since 2022. *)
function TContestRSGBRoPoCoSSB.GetSchedule: string;
begin
   Result := 'unscheduled';
end;

function TContestRSGBRoPoCoSSB.GetCabrilloName: string;
begin
   Result := 'RSGB-ROLO';
end;

function TContestRSGBRoPoCoSSB.GetADIFContestId: string;
begin
   Result := 'RSGB-ROLO';
end;

function TContestRSGBRoPoCoSSB.GetWA7BNMId: integer;
begin
   Result := 361;
end;

function TContestRSGBRoPoCoSSB.GetFriendlyName: string;
begin
   Result := 'RSGB RoLo SSB';
end;

(* "SSB: 3600-3650 and 3700-3775 kHz". FM is no SSB. *)
function TContestRSGBRoPoCoSSB.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   Result := (aMode = Phone) and ModeIsCWOrSSB(aMode, aExtMode);
end;

function TContestRSGBRoPoCoSSB.RunsInMode(aMode: ModeType): boolean;
begin
   Result := aMode = Phone;
end;

function TContestRSGBRoPoCoSSB.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmSSB;
end;

initialization
   RegisterContest(RSGB_ROPOCO_SSB, TContestRSGBRoPoCoSSB);

end.
