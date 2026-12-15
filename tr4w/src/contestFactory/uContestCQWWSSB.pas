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

(* CQ World Wide DX - SSB.

  Scoring is TContestCQWWBase's. *)
unit uContestCQWWSSB;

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
   TContestCQWWSSB = class(TContestCQWWBase)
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
      (* THE RUNNING'S MODE -- Q98 S4a (design 8.2v). Phone: SSB, USB, LSB or
         a phone record with no submode. NOT FM, which TR4W keeps as its own
         ModeType: the sponsor and WA7BNM 172 say "SSB", and NY4I ruled
         2026-10-22 (Q120(a)): "FM is not valid in CQ WW SSB. just ssb."
         So an FM QSO is an automatic X-QSO. Every other
         mode -- CW, RTTY, FT8 -- is an automatic X-QSO. The bands are the
         family's (TContestCQWWBase.UsesBand). *)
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

function TContestCQWWSSB.GetDisplayName: string;
begin
   Result := 'CQ Worldwide DX Contest, SSB';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-17).
   CSV row CQ-WW-SSB: status verified. VERIFIED by NY4I or against the sponsor's rules. *)
function TContestCQWWSSB.GetSchedule: string;
begin
   Result := 'last full weekend of October at 00:00 UTC for 48h';
end;

(* STATED, NOT INHERITED -- M9a (2026-10-02): every contest class states its
   identity, and this is the value the row gave it. *)
function TContestCQWWSSB.GetCabrilloName: string;
begin
   Result := 'CQ-WW-SSB';
end;

(* STATED, NOT INHERITED -- M9a (2026-10-02): every contest class states its
   identity, and this is the value the row gave it. *)
function TContestCQWWSSB.GetADIFContestId: string;
begin
   Result := 'CQ-WW-SSB';
end;

(* STATED, NOT INHERITED -- M9a (2026-10-02): every contest class states its
   identity, and this is the value the row gave it. *)
function TContestCQWWSSB.GetFriendlyName: string;
begin
   Result := 'CQ Worldwide DX Contest, SSB';
end;

function TContestCQWWSSB.GetWA7BNMId: integer;
begin
   Result := 172;
end;

function TContestCQWWSSB.GetQRZRUId: integer;
begin
   Result := 4;
end;

function TContestCQWWSSB.GetSubmissionEmail: string;
begin
   Result := 'ssb@cqww.com';
end;

function TContestCQWWSSB.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := ZoneInitialExchange;
end;

function TContestCQWWSSB.GetExchangeKind: ExchangeType;
begin
   Result := RSTZoneExchange;
end;

function TContestCQWWSSB.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTZone;
end;

function TContestCQWWSSB.ParseReceivedExchangeFormat(const aText: string;
                                                     aParsers: TExchangeParsers;
                                                     var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTZone(aText, aExch);
end;

procedure TContestCQWWSSB.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteRSTZone(SendsStateAfterZone);
end;

function TContestCQWWSSB.ExchangeCarriesZone: boolean;
begin
   Result := True;
end;

function TContestCQWWSSB.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   Result := aMode = Phone;
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode. SSB: the phone running, which UsesMode credits alone. *)
function TContestCQWWSSB.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmSSB;
end;

initialization
   RegisterContest(CQWWSSB, TContestCQWWSSB);

end.
