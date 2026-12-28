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
unit uMissingSubmode;
{$I tr4w.inc}

(*
  A CONTACT WHOSE SUBMODE NOBODY STATED -- issue 582.

  A record holds a mode (CW, Phone, Digital, FM) and a submode (eUSB, eRTTY,
  eFT8 ...). The radio or WSJT-X states the submode. When neither did, NY4I
  (2026-12-28): "we take the mode of the program as it was set manually (or
  the last time the radio was connected)."

  CW, Phone and FM have one plain answer. Digital does not: it is the one
  digital mode the contest takes where it takes only one (RTTY, or PSK63 in the
  BARTG Sprint PSK63), and otherwise the submode STAYS EMPTY, for the operator
  to state before an export (uUnknownSubmodes). It is never stored as eData: an
  RTTY contest refuses that one (NY4I, 2026-12-16: "eData is for items like
  FT8"), so such a contact would score 0.

  Pure rules: no log, no screen, no globals.
*)

interface

uses
   VC,
   uContestBase;

const
   (* WHAT AN OPERATOR MAY SAY A DIGITAL CONTACT WAS, in the order offered.
     Every digital submode with a name of its own; never "Data", which is the
     question and not an answer, nor the reversed-sideband twins. *)
   OFFERED_SUBMODES: array[0..11] of ExtendedModeType =
      (eRTTY, eFT8, eFT4, eFT2, ePSK31, ePSK63, eJS8, eMFSK, eJT65, eFST4,
       eFST4W, eJTTY);

(* THE ONE DIGITAL SUBMODE aContest TAKES; eNoMode when it takes several, or
  none. RTTY and reversed RTTY are one mode. Asked of its UsesMode. *)
function OnlyDigitalSubmode(aContest: TContestBase): ExtendedModeType;

(* WHAT THE RADIO'S SUBMODE SAYS ABOUT A CONTACT IN aContest. No radio has a
  word for PSK63: it says PSK (which TR4W reads as PSK31) or DATA. In a contest
  that takes only PSK63 both are PSK63. Every other word is kept, DATA in an
  RTTY contest included (NY4I, 2026-12-16: "eData is for items like FT8"): a
  radio does have a word for RTTY. *)
function SubmodeFromRadio(aContest: TContestBase;
                          aRadioSubmode: ExtendedModeType): ExtendedModeType;

(* The submode a contact in aMode has when nothing stated one; eNoMode when
  that cannot be known. *)
function SubmodeForMode(aContest: TContestBase; aMode: ModeType): ExtendedModeType;

(* Fills aQso.ExtMode from its mode; a submode already there is kept. *)
procedure FillMissingSubmode(aContest: TContestBase; var aQso: ContestExchange);

(* Must the operator be asked what this contact was? A logged contact, not
  deleted, that is digital and has no submode in a contest that takes more than
  one, or that the radio called only DATA, in any contest. Asked again when the
  answer is written: the log can change while the question is on the screen. *)
function SubmodeIsUnknown(aContest: TContestBase; const aQso: ContestExchange): boolean;

implementation

uses
   uADIF;   (* IsGenericDataMode *)

function OnlyDigitalSubmode(aContest: TContestBase): ExtendedModeType;
var
   m: ExtendedModeType;
   found: ExtendedModeType;
begin
   Result := eNoMode;
   for m := Low(ExtendedModeType) to High(ExtendedModeType) do
      begin
      if (m <> eNoMode) and
         aContest.UsesMode(Digital, m) then
         begin
         found := m;
         if m in RTTY_SUBMODES then
            begin
            found := eRTTY;
            end;
         if (Result <> eNoMode) and
            (Result <> found) then
            begin
            Result := eNoMode;
            Exit;
            end;
         Result := found;
         end;
      end;
end;

function SubmodeFromRadio(aContest: TContestBase;
                          aRadioSubmode: ExtendedModeType): ExtendedModeType;
begin
   Result := aRadioSubmode;
   if (aRadioSubmode in [eData, eData_R, ePSK31, ePSK_R]) and
      (OnlyDigitalSubmode(aContest) = ePSK63) then
      begin
      Result := ePSK63;
      end;
end;

function SubmodeForMode(aContest: TContestBase; aMode: ModeType): ExtendedModeType;
begin
   Result := eNoMode;
   case aMode of
      CW:
         begin
         Result := eCW;
         end;
      Phone:
         begin
         (* Not eUSB or eLSB: which one is not known. *)
         Result := eSSB;
         end;
      FM:
         begin
         Result := eFM;
         end;
      Digital:
         begin
         Result := OnlyDigitalSubmode(aContest);
         end;
   end;
end;

procedure FillMissingSubmode(aContest: TContestBase; var aQso: ContestExchange);
begin
   if aQso.ExtMode = eNoMode then
      begin
      aQso.ExtMode := SubmodeForMode(aContest, aQso.Mode);
      end;
end;

function SubmodeIsUnknown(aContest: TContestBase; const aQso: ContestExchange): boolean;
begin
   Result := (aQso.ceRecordKind = rkQSO) and
             (not aQso.ceQSO_Deleted)    and
             (aQso.Mode = Digital)       and
             (IsGenericDataMode(aQso.ExtMode) or
              ((aQso.ExtMode = eNoMode) and (OnlyDigitalSubmode(aContest) = eNoMode)));
end;

end.
