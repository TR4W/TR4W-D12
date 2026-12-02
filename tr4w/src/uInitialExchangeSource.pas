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

(* INITIAL EXCHANGE SOURCE -- issue 391 (NY4I, 2026-11-28 and 2026-12-02).

  WHAT IT IS. The contest's class chooses how the initial exchange is filled
  in (TContestBase.GetInitialExchangeKind, and DescribeSession for a station
  that runs another -- JIDX at a JA station). This per-contest setting lets
  the operator override that ONE choice. CONTEST DEFAULT, the default, keeps
  the contest's; every other value is one of D7's INITIAL EXCHANGE spellings
  (C:\TR4W LOGWIND.PAS InitialExchangeTypeStringArray) and names the kind.

  WHAT IT IS NOT (NY4I, 2026-12-02): "Initial exchange from call is
  different. The program does not behave differently. We are just allowing the
  user to override the value set in the contest class." So NONE does NOT turn
  off TContestBase.InitialExchangeFromCall (a QSO party's DX prefix), the
  initial exchange file or the memory of an earlier contact. Exchange,
  multiplier and scoring rules stay with the contest.

  NOT `INITIAL EXCHANGE`. That D7 name is retired (uCFG.RETIRED_COMMANDS) and
  older contest logs carry placeholder rows for it; an old NONE must not turn
  off a contest's lookup, so the new setting has a new name.

  A LEAF (VC alone), so uCFG registers the vocabulary from this table, FCONTEST
  resolves from it and the tests pin it, all against one list.

  THE ONE PLACE THE OVERRIDE IS APPLIED is FCONTEST.ApplyInitialExchangeSource,
  which asks ResolveInitialExchangeKind below. *)
unit uInitialExchangeSource;

{$I tr4w.inc}

interface

uses
   VC;

const
   (* The default, and the first spelling of the table below. *)
   INITIAL_EXCHANGE_SOURCE_CONTEST_DEFAULT = 'CONTEST DEFAULT';

   (* EVERY ALLOWED VALUE, IN ORDER: CONTEST DEFAULT, then one spelling per
     InitialExchangeType member at index Ord(kind) + 1. The bound is derived
     from the enum, so a member added to InitialExchangeType fails to compile
     here until it is given a spelling. Registered as the setting's vocabulary
     by uCFG (Preferences' drop-down and the refusal of anything else);
     Lint-SpellingTables checks it for a blank or a repeated spelling. *)
   InitialExchangeSourceSA: array[0..Ord(High(InitialExchangeType)) + 1] of string =
      (
      'CONTEST DEFAULT',
      'NONE',
      'NAME',
      'NAME QTH',
      'CHECK SECTION',
      'SECTION',
      'QTH',
      'FOC NUMBER',
      'GRID',
      'ZONE',
      'USER 1',
      'USER 2',
      'USER 3',
      'USER 4',
      'USER 5',
      'CUSTOM'
      );

(* The kind the session runs: aContestKind -- what the contest chose -- for
  CONTEST DEFAULT, for an empty value and for any text that is not one of the
  spellings above; otherwise the kind the spelling names. Trimmed and
  case-insensitive, as the vocabulary check is. Pure. *)
function ResolveInitialExchangeKind(aContestKind: InitialExchangeType;
                                    const aSource: string): InitialExchangeType;

(* The spelling that names aKind (never CONTEST DEFAULT). For the tests and
  for a log line. *)
function InitialExchangeSourceSpelling(aKind: InitialExchangeType): string;

implementation

uses
   SysUtils;

function ResolveInitialExchangeKind(aContestKind: InitialExchangeType;
                                    const aSource: string): InitialExchangeType;
var
   i: integer;
   token: string;
begin
   Result := aContestKind;
   token := Trim(aSource);
   if token = '' then
      begin
      Exit;
      end;

   (* Index 0 is CONTEST DEFAULT, which keeps the contest's kind. *)
   for i := Low(InitialExchangeSourceSA) + 1 to High(InitialExchangeSourceSA) do
      begin
      if UnicodeSameText(InitialExchangeSourceSA[i], token) then
         begin
         Result := InitialExchangeType(i - 1);
         Exit;
         end;
      end;
end;

function InitialExchangeSourceSpelling(aKind: InitialExchangeType): string;
begin
   Result := InitialExchangeSourceSA[Ord(aKind) + 1];
end;

end.
