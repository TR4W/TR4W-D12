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

(* THE BARTG SPRINT PSK63 CONTEST -- added 2026-12-28 (issue 466), registered
  by its id. WA7BNM id 703. The sponsor's rules are
  docs/ContestRules/BARTG/bartg-psk63-rules-2025-v3.txt (the PDF beside it is
  the original). Bands, exchange, points, multipliers and score are the
  series' (uContestBARTGSprintBase, where each is quoted). ITS OWN:

    * mode -- "PSK63 only (use Cabrillo mode code PS in your log)". A digital
      contact whose submode nobody stated is PSK63 here, as it is RTTY in an
      RTTY contest: the contest takes nothing else (uMissingSubmode). A radio
      cannot say PSK63 -- it says PSK or DATA -- so a typed contact made in
      either is PSK63 (uMissingSubmode.SubmodeFromRadio). TR4W does not set
      the modem in fldigi: the operator does.
    * when -- "the third Sunday of September from 1700 UTC until 2059 UTC".

  CABRILLO CONTEST: BARTG-PSK63 -- DXLog.net's CABRILLO_CONTEST_NAME
  (BARTG_PSK63), the source NY4I named for a contest whose rules name none
  (issue 131). WA7BNM gives BARTG-SPRINT, the January Sprint's name. *)
unit uContestBARTGPSK63;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase, uContestBARTGSprintBase;

const
   (* ITS ID -- stored data from the moment it is registered. *)
   BARTG_PSK63_CONTEST_ID = 'BARTG-PSK63';

type
   TContestBARTGPSK63 = class(TContestBARTGSprintBase)
   protected
      function GetDisplayName: string; override;
      function GetSchedule: string; override;
      function GetCabrilloName: string; override;
      function GetADIFContestId: string; override;
      function GetWA7BNMId: integer; override;
      function GetFriendlyName: string; override;
   public
      function UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean; override;
      (* THE CABRILLO MODE COLUMN -- "use Cabrillo mode code PS in your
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

function TContestBARTGPSK63.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   (* eNoMode: a digital contact nobody stated a submode for -- see the
      header. *)
   Result := (aMode = Digital) and
             (aExtMode in [ePSK63, eNoMode]);
end;

function TContestBARTGPSK63.CabrilloModeString(aMode: ModeType;
                                               aExtMode: ExtendedModeType): string;
begin
   if UsesMode(aMode, aExtMode) then
      begin
      Result := 'PS';
      end
   else
      begin
      Result := inherited CabrilloModeString(aMode, aExtMode);
      end;
end;

function TContestBARTGPSK63.GetDisplayName: string;
begin
   Result := 'BARTG Sprint PSK63 Contest';
end;

(* "the third Sunday of September from 1700 UTC until 2059 UTC". *)
function TContestBARTGPSK63.GetSchedule: string;
begin
   Result := '3rd Sunday of September at 17:00 UTC for 4h';
end;

(* DXLog.net's name -- see the header. *)
function TContestBARTGPSK63.GetCabrilloName: string;
begin
   Result := 'BARTG-PSK63';
end;

(* Its own id: ADIF 3.1.8's Contest_ID enumeration has BARTG-RTTY and
   BARTG-SPRINT only, and a log must come back as the contest it was. *)
function TContestBARTGPSK63.GetADIFContestId: string;
begin
   Result := 'BARTG-PSK63';
end;

function TContestBARTGPSK63.GetWA7BNMId: integer;
begin
   Result := 703;
end;

function TContestBARTGPSK63.GetFriendlyName: string;
begin
   Result := 'BARTG Sprint PSK63 Contest';
end;

(* DIGITAL: the dialog's list has no PSK63. *)
function TContestBARTGPSK63.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmDIGITAL;
end;

initialization
   RegisterContestById(BARTG_PSK63_CONTEST_ID, TContestBARTGPSK63);

end.
