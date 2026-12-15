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

(* CQ World Wide DX - CW.

  Scoring is TContestCQWWBase's. The RTTY running uses a DIFFERENT method and is not this class. *)
unit uContestCQWWCW;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   (* VC: the kind enums the transcribed row getters return (M10 S5). *)
   VC,
   (* uContestBase: TExchangeParsers, which the format's signature
      names (M11 S9d). *)
   uContestBase,
   uContestCQWWBase;

type
   TContestCQWWCW = class(TContestCQWWBase)
   protected
      (* THE GETTERS BEHIND TContestBase's PROPERTIES.

         PROTECTED, MATCHING THE BASE. Left public -- which is what the first
         conversion did, because a class body with no section defaults to
         public -- BOTH X.CabrilloName and X.GetCabrilloName are callable on
         this object. Two ways to ask the same question is exactly the
         ambiguity a property removes, so the getter is not part of the
         surface: callers use the property, descendants override the getter. *)
      function GetDisplayName: string; override;
      function GetSchedule: string; override;
      function GetCabrilloName: string; override;
      function GetADIFContestId: string; override;
      function GetFriendlyName: string; override;

      (* STATED AT M10 S5, transcribed from the ContestsArray row the base
         read until then. The flag set is the family's -- see the base. *)
      function GetWA7BNMId: integer; override;
      function GetQRZRUId: integer; override;
      function GetSubmissionEmail: string; override;
      function GetInitialExchangeKind: InitialExchangeType; override;
      function GetExchangeKind: ExchangeType; override;
      function GetReceivedExchangeFields: ExchangeInformationRecord; override;
      function ParseReceivedExchangeFormat(const aText: string;
                                           aParsers: TExchangeParsers;
                                           var aExch: ContestExchange): boolean; override;
      procedure WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters); override;
   public
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesZone: boolean; override;
   public
      (* THE RUNNING'S MODE -- Q98 S4a (design 8.2v): CW, as the sponsor,
         DXLog and WA7BNM 192 say. Every other mode is an automatic X-QSO.
         The bands are the family's (TContestCQWWBase.UsesBand). *)
      function UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean; override;
   public
      (* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
         TContestBase.DefaultCategoryMode. *)
      function DefaultCategoryMode: tCategoryMode; override;
   end;

implementation

uses
   uExchangeFields,
   uContestRegistry;

function TContestCQWWCW.GetDisplayName: string;
begin
   Result := 'CQ Worldwide DX Contest, CW';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row CQ-WW-CW: status candidate; rules none recorded; rules year none
   recorded. CANDIDATE: date from a calendar, not yet checked against the
   sponsor's rules. *)
function TContestCQWWCW.GetSchedule: string;
begin
   Result := 'last full weekend of November at 00:00 UTC for 48h';
end;

(* STATED, NOT INHERITED -- M9a (2026-10-02): every contest class states its
   identity, and this is the value the row gave it. *)
function TContestCQWWCW.GetCabrilloName: string;
begin
   Result := 'CQ-WW-CW';
end;

(* STATED, NOT INHERITED -- M9a (2026-10-02): every contest class states its
   identity, and this is the value the row gave it. *)
function TContestCQWWCW.GetADIFContestId: string;
begin
   Result := 'CQ-WW-CW';
end;

(* STATED, NOT INHERITED -- M9a (2026-10-02): every contest class states its
   identity, and this is the value the row gave it. *)
function TContestCQWWCW.GetFriendlyName: string;
begin
   Result := 'CQ Worldwide DX Contest, CW';
end;

function TContestCQWWCW.GetWA7BNMId: integer;
begin
   Result := 192;
end;

function TContestCQWWCW.GetQRZRUId: integer;
begin
   Result := 5;
end;

function TContestCQWWCW.GetSubmissionEmail: string;
begin
   Result := 'cw@cqww.com';
end;

(* THE ZONE, AS CQ WW SSB AND RTTY FILL IT -- Q96, NY4I 2026-10-14: "both
  should fill zone". This was CustomInitialExchange, carried from D7, which
  with the default empty CUSTOM INITIAL EXCHANGE STRING filled nothing. *)
function TContestCQWWCW.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := ZoneInitialExchange;
end;

function TContestCQWWCW.GetExchangeKind: ExchangeType;
begin
   Result := RSTZoneExchange;
end;

function TContestCQWWCW.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTZone;
end;

function TContestCQWWCW.ParseReceivedExchangeFormat(const aText: string;
                                                    aParsers: TExchangeParsers;
                                                    var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTZone(aText, aExch);
end;

procedure TContestCQWWCW.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteRSTZone(SendsStateAfterZone);
end;

function TContestCQWWCW.ExchangeCarriesZone: boolean;
begin
   Result := True;
end;

function TContestCQWWCW.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   Result := aMode = CW;
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode. CW: the CW running, which UsesMode credits alone. *)
function TContestCQWWCW.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmCW;
end;

initialization
   RegisterContest(CQWWCW, TContestCQWWCW);

end.
