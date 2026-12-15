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

(* ARRL Sweepstakes - Phone.

  The scoring is TContestARRLSSBase's. This says which running it is. *)
unit uContestARRLSSSSB;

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
   uContestARRLSSBase;

type
   TContestARRLSSSSB = class(TContestARRLSSBase)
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
      function GetSubmissionEmail: string; override;
      function GetDomesticFileName: string; override;
      function GetInitialExchangeKind: InitialExchangeType; override;
      function GetExchangeKind: ExchangeType; override;
      function GetReceivedExchangeFields: ExchangeInformationRecord; override;
      function ParseReceivedExchangeFormat(const aText: string;
                                           aParsers: TExchangeParsers;
                                           var aExch: ContestExchange): boolean; override;
   public
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      (* THE FILE THIS RUNNING HAD BEFORE THE DOWNLOAD -- N1MM's library name
         (N1MM calls the contest SSSSB) (NY4I, 2026-11-07). The default is now
         the site's name (TContestBase.CallHistorySiteName); this is its
         fallback. *)
      function CallHistoryLegacyFileName: string; override;
      function ExchangeCarriesDomesticQTH: boolean; override;
   public
      (* THE RUNNING'S MODE -- Q98 (design 8.2v), 2026-11-18. Phone only: the
         sponsor's rule 2.4, "Use only CW during the CW weekend and Phone
         during the Phone weekend" (ARRL November Sweepstakes Rules v2.2,
         saved as docs/ContestRules/ARRL/ARRL-SS-Rules.txt). Phone is SSB,
         USB, LSB, AM or a phone record with no submode (eNoMode is "some
         submode"). The rules do not define Phone, so FM -- TR4W's own
         ModeType -- is NOT credited until NY4I rules (the conservative
         reading, as CQ WW SSB's Q120(a)). CW, FM and every digital mode are
         automatic X-QSOs: logged, 0 points, no multiplier. The bands are not
         stated yet (BANDS_NOT_YET_STATED). *)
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

function TContestARRLSSSSB.GetDisplayName: string;
begin
   Result := 'ARRL Sweepstakes Contest, SSB';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row ARRL-SS-SSB: status candidate; rules none recorded; rules year none
   recorded. CANDIDATE: date from a calendar, not yet checked against the
   sponsor's rules. *)
function TContestARRLSSSSB.GetSchedule: string;
begin
   Result := '3rd full weekend of November at 21:00 UTC for 30h';
end;

(* STATED, NOT INHERITED -- M9a (2026-10-02): every contest class states its
   identity, and this is the value the row gave it. *)
function TContestARRLSSSSB.GetCabrilloName: string;
begin
   Result := 'ARRL-SS-SSB';
end;

(* STATED, NOT INHERITED -- M9a (2026-10-02): every contest class states its
   identity, and this is the value the row gave it. *)
function TContestARRLSSSSB.GetADIFContestId: string;
begin
   Result := 'ARRL-SS-SSB';
end;

(* STATED, NOT INHERITED -- M9a (2026-10-02): every contest class states its
   identity, and this is the value the row gave it. *)
function TContestARRLSSSSB.GetFriendlyName: string;
begin
   Result := 'ARRL Sweepstakes Contest, SSB';
end;

function TContestARRLSSSSB.GetWA7BNMId: integer;
begin
   Result := 178;
end;

function TContestARRLSSSSB.GetSubmissionEmail: string;
begin
   Result := 'SSPhone@arrl.org';
end;

function TContestARRLSSSSB.GetDomesticFileName: string;
begin
   Result := 'arrlsect';
end;

(* N1MM'S NAME, kept as the fallback (NY4I, 2026-11-07): the default file is
   now the site's ARRL-SS-SSB.txt, which the download writes. *)
function TContestARRLSSSSB.CallHistoryLegacyFileName: string;
begin
   Result := 'SSSSB.txt';
end;

function TContestARRLSSSSB.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := CheckSectionInitialExchange;
end;

function TContestARRLSSSSB.GetExchangeKind: ExchangeType;
begin
   Result := QSONumberPrecedenceCheckDomesticQTHExchange;
end;

function TContestARRLSSSSB.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsQSONumberPrecedenceCheckQTH;
end;

function TContestARRLSSSSB.ParseReceivedExchangeFormat(const aText: string;
                                                       aParsers: TExchangeParsers;
                                                       var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseQSONumberPrecedenceCheckDomesticQTH(aText, aExch);
end;

function TContestARRLSSSSB.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestARRLSSSSB.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   Result := aMode = Phone;
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode. SSB: the phone running, which UsesMode credits alone. *)
function TContestARRLSSSSB.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmSSB;
end;

initialization
   RegisterContest(ARRLSSSSB, TContestARRLSSSSB);

end.
