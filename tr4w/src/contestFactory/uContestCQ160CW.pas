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

(* THE CQ 160-METER CONTEST, CW. The two runnings have one set of rules,
  and those are on TContestCQ160Base. Here is only what differs: the names, the
  ids, the date, the e-mail address and the mode.

  The ContestsArray row, verbatim (a blank CABName and ADIFName resolve to the
  enum's spelling, 'CQ-160-CW'):

   Email: '160CW@kkn.net';  DF: 's48p14dc';  WA7BNM: 232;  QRZRUID: 311;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: ZoneInitialExchange;  DM: DomesticFile;  P: 0;
   AE: RSTZoneOrDomesticQTH;  XM: CQDXCCWithNoUSAOrCanada;  QP: CQ160QSOPointMethod;
   ADIFName: '';  CABName: '';  FriendlyName: 'CQ 160-Meter Contest, CW' *)
unit uContestCQ160CW;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase, uContestCQ160Base;

type
   TContestCQ160CW = class(TContestCQ160Base)
   protected
      function GetDisplayName: string; override;
      function GetSchedule: string; override;
      function GetCabrilloName: string; override;
      function GetADIFContestId: string; override;
      function GetWA7BNMId: integer; override;
      function GetQRZRUId: integer; override;
      function GetSubmissionEmail: string; override;
      function GetFriendlyName: string; override;
   public
      (* THE SITE'S FILE STEM, typed here: it is not the Cabrillo name
         for every contest. See TContestBase.CallHistorySiteName. *)
      function CallHistorySiteName: string; override;
      (* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
         TContestBase.DefaultCategoryMode. *)
      function DefaultCategoryMode: tCategoryMode; override;
   end;

implementation

uses
   uContestRegistry;

function TContestCQ160CW.GetDisplayName: string;
begin
   Result := 'CQ 160-Meter Contest, CW';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row CQ-160-CW: status candidate; rules
   https://cq160.com/rules/rules_cq160_2026.pdf; rules year 2026/2027.
   CANDIDATE: date from a calendar, not yet checked against the sponsor's
   rules. *)
function TContestCQ160CW.GetSchedule: string;
begin
   Result := '4th Friday of January at 22:00 UTC for 48h';
end;

function TContestCQ160CW.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it resolves to. *)
   Result := 'CQ-160-CW';
end;

function TContestCQ160CW.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and import matches it (M1). *)
   Result := 'CQ-160-CW';
end;

function TContestCQ160CW.GetWA7BNMId: integer;
begin
   Result := 232;
end;

function TContestCQ160CW.GetQRZRUId: integer;
begin
   Result := 311;
end;

function TContestCQ160CW.GetSubmissionEmail: string;
begin
   Result := '160CW@kkn.net';
end;

function TContestCQ160CW.GetFriendlyName: string;
begin
   Result := 'CQ 160-Meter Contest, CW';
end;

function TContestCQ160CW.CallHistorySiteName: string;
begin
   Result := 'CQ-160-CW';
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode. CW: the CW running. *)
function TContestCQ160CW.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmCW;
end;

initialization
   RegisterContest(CQ160CW, TContestCQ160CW);

end.
