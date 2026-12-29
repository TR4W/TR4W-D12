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

(* THE CQ 160-METER CONTEST, SSB. The two runnings have one set of rules,
  and those are on TContestCQ160Base. Here is only what differs: the names, the
  ids, the date, the e-mail address and the mode.

  The ContestsArray row, verbatim (a blank CABName and ADIFName resolve to the
  enum's spelling, 'CQ-160-SSB'):

   Email: '160SSB@kkn.net';  DF: 's48p14dc';  WA7BNM: 259;  QRZRUID: 312;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: ZoneInitialExchange;  DM: DomesticFile;  P: 0;
   AE: RSTZoneOrDomesticQTH;  XM: CQDXCCWithNoUSAOrCanada;  QP: CQ160QSOPointMethod;
   ADIFName: '';  CABName: '';  FriendlyName: 'CQ 160-Meter Contest, SSB' *)
unit uContestCQ160SSB;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase, uContestCQ160Base;

type
   TContestCQ160SSB = class(TContestCQ160Base)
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

function TContestCQ160SSB.GetDisplayName: string;
begin
   Result := 'CQ 160-Meter Contest, SSB';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row CQ-160-SSB: status candidate; rules
   https://cq160.com/rules/rules_cq160_2026.pdf; rules year 2026/2027.
   CANDIDATE: date from a calendar, not yet checked against the sponsor's
   rules. *)
function TContestCQ160SSB.GetSchedule: string;
begin
   Result := '4th Friday of February at 22:00 UTC for 48h';
end;

function TContestCQ160SSB.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it resolves to. *)
   Result := 'CQ-160-SSB';
end;

function TContestCQ160SSB.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and import matches it (M1). *)
   Result := 'CQ-160-SSB';
end;

function TContestCQ160SSB.GetWA7BNMId: integer;
begin
   Result := 259;
end;

function TContestCQ160SSB.GetQRZRUId: integer;
begin
   Result := 312;
end;

function TContestCQ160SSB.GetSubmissionEmail: string;
begin
   Result := '160SSB@kkn.net';
end;

function TContestCQ160SSB.GetFriendlyName: string;
begin
   Result := 'CQ 160-Meter Contest, SSB';
end;

function TContestCQ160SSB.CallHistorySiteName: string;
begin
   Result := 'CQ-160-SSB';
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode. SSB: the phone running. *)
function TContestCQ160SSB.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmSSB;
end;

initialization
   RegisterContest(CQ160SSB, TContestCQ160SSB);

end.
