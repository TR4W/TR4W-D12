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
unit uVerificationChecks;
{$I tr4w.inc}

(*
  "IS EVERYTHING ALL RIGHT?" -- ASKED ON PURPOSE.

  NY4I, 2026-09-11: *"it would be handy to have something on the tools menu to
  essentially say run verification checks or something like that. And one of
  the things that we do right now is just do an integrity verification on the
  database."*

  ------------------------------------------------------------------------
  A FRAMEWORK WITH ONE CHECK IN IT, NOT A MENU ITEM WIRED TO ONE ROUTINE
  ------------------------------------------------------------------------

  It was built with one check in it -- the contest log's integrity check --
  and building it as a list anyway was deliberate rather than speculative; the
  second, QSOs with no exchange id, arrived on 2026-10-14. The
  questions an operator wants answered before a contest are all the same SHAPE:
  a name, a verdict, and a sentence explaining it. The CTY.DAT vintage, whether
  the settings file is writable, whether the configured serial ports still
  exist, whether the log's own counts agree with what the program holds in
  memory -- each is a function returning that triple, and each would otherwise
  arrive as a second menu item with its own dialog.

  ------------------------------------------------------------------------
  THE RULES A CHECK FOLLOWS
  ------------------------------------------------------------------------

  IT IS READ-ONLY. A check observes and reports; it never repairs, disables or
  reconfigures anything. That is what makes running them all, at any moment, a
  safe thing for an operator to do mid-contest.

  IT NEVER RAISES. RunAllChecks catches whatever escapes and turns it into a
  failed result carrying the exception's own text, because a diagnostic that
  crashes the program is worse than no diagnostic.

  IT KNOWS NOTHING ABOUT THE SCREEN. This unit has no LCL reference and returns
  data; uVerificationForm renders it. That is what lets the checks be called
  from a test, and it is why the results are a plain array rather than rows
  poked into a grid.
*)

interface

type
   (* One check's verdict.  Passed is the headline; Detail is the sentence the
     operator reads, and it is set whether the check passed or failed -- "the
     log is sound" is the answer that was asked for just as much as the
     failure is. *)
   TVerificationResult = record
      Name: string;
      Passed: boolean;
      Detail: string;
   end;

   TVerificationResults = array of TVerificationResult;

   (* A check: its own name is not its business, so the registration carries
     the name and this returns only the verdict. *)
   TVerificationCheckFunc = function(out aDetail: string): boolean;

   (* A check's NAME, asked for each time the checks run -- never a string
     copied at registration.  Registration happens in an initialization
     section, BEFORE uEmbeddedTranslations loads the catalogue, so a name
     copied then was the English resourcestring for the whole run, in every
     language (IK2JUB, 2026-12-20).  Return a resourcestring from
     uAppStrings. *)
   TVerificationCheckNameFunc = function: string;

(* Add a check.  Called from an initialization section, so the list is built by
  the units that own the checks rather than by a table here that would have to
  name them all. *)
procedure RegisterVerificationCheck(const aName: TVerificationCheckNameFunc;
                                    const aCheck: TVerificationCheckFunc);

(* Every registered check, in registration order, each having been run.  Never
  raises: a check that throws comes back as a failure whose Detail is the
  exception text. *)
function RunAllVerificationChecks: TVerificationResults;

(* How many checks are registered.  For the form, which says what it is about
  to do before it does it. *)
function VerificationCheckCount: integer;

implementation

uses
   SysUtils,
   uAppStrings, // SVerifyCheck* -- the names and the could-not-complete text
   uUnknownSubmodes, // CheckSubmodesKnown
   uLogStore;   // LogStoreCheckIntegrity, LogStoreCheckExchangeIds, LogStoreCheckOperators, LogStoreCheckLockState

type
   TRegisteredCheck = record
      Name: TVerificationCheckNameFunc;
      Check: TVerificationCheckFunc;
   end;

var
   GChecks: array of TRegisteredCheck;


procedure RegisterVerificationCheck(const aName: TVerificationCheckNameFunc;
                                    const aCheck: TVerificationCheckFunc);
var
   n: integer;
begin
   if (not Assigned(aName)) or (not Assigned(aCheck)) then
      begin
      Exit;
      end;

   n := Length(GChecks);
   SetLength(GChecks, n + 1);
   GChecks[n].Name := aName;
   GChecks[n].Check := aCheck;
end;


function VerificationCheckCount: integer;
begin
   Result := Length(GChecks);
end;


function RunAllVerificationChecks: TVerificationResults;
var
   i: integer;
   detail: string;
begin
   SetLength(Result, Length(GChecks));
   for i := 0 to High(GChecks) do
      begin
      (* Asked NOW, when the operator runs the checks: the catalogue is in
        force by then, so the name is in the operator's language. *)
      Result[i].Name := GChecks[i].Name();
      detail := '';
      try
         Result[i].Passed := GChecks[i].Check(detail);
         Result[i].Detail := detail;
      except
         (* THE CHECK ITSELF BROKE, which is a finding and not a reason to take
           the program down with it. *)
         on E: Exception do
            begin
            Result[i].Passed := False;
            Result[i].Detail := UnicodeFormat(SVerifyCheckNotCompleted,
                                              [E.ClassName + ': ' + E.Message]);
            end;
      end;
      end;
end;


(* THE FIRST CHECK.

  A one-line adapter rather than registering LogStoreCheckIntegrity directly,
  because the log store's signature is its own and this unit should not be the
  reason it can never change. *)
function CheckContestLogIntegrity(out aDetail: string): boolean;
begin
   Result := LogStoreCheckIntegrity(aDetail);
end;


(* THE SECOND CHECK: QSOs WITH NO EXCHANGE ID (NY4I, 2026-10-14).

  A rescore used to mint one for every QSO that lacked it, so the first rescore
  of an imported log rewrote every row. It no longer does; a missing id is
  reported here instead, and nothing repairs it. *)
function CheckContestLogExchangeIds(out aDetail: string): boolean;
begin
   Result := LogStoreCheckExchangeIds(aDetail);
end;


(* QSOs WITH NO OPERATOR (NY4I, 2026-12-30, issue 184: every contact has one).
  A new QSO is given one as it is written; this finds the older ones. *)
function CheckContestLogOperators(out aDetail: string): boolean;
begin
   Result := LogStoreCheckOperators(aDetail);
end;


(* IS THE LOG LOCKED? (NY4I, 2026-10-31: the lock checks
  belong here as well as at startup.) A transaction left open by a TR4W
  connection, a write lock held by another program, the -wal/-shm beside the
  log (reported, never removed) and the watchdog's interventions this session.
  The same lock-state questions the startup dialog and the watchdog ask --
  uLogStore.LogStoreCheckLockState composes them; nothing is computed here. *)
function CheckContestLogLockState(out aDetail: string): boolean;
begin
   Result := LogStoreCheckLockState(aDetail);
end;


(* THE NAMES, one function each, so the resourcestring is read when the checks
  run and not when this unit initializes (see TVerificationCheckNameFunc). *)
function NameContestLogIntegrity: string;
begin
   Result := SVerifyCheckLogIntegrity;
end;


function NameContestLogExchangeIds: string;
begin
   Result := SVerifyCheckExchangeIds;
end;


function NameContestLogOperators: string;
begin
   Result := SVerifyCheckOperators;
end;


(* Issue 582: the export asks the operator about the ones this finds. *)
function NameSubmodesKnown: string;
begin
   Result := SVerifyCheckSubmodesKnown;
end;


function NameContestLogLockState: string;
begin
   Result := SVerifyCheckLogNotLocked;
end;


initialization
   RegisterVerificationCheck(@NameContestLogIntegrity,
                             @CheckContestLogIntegrity);
   RegisterVerificationCheck(@NameContestLogExchangeIds,
                             @CheckContestLogExchangeIds);
   RegisterVerificationCheck(@NameContestLogOperators,
                             @CheckContestLogOperators);
   RegisterVerificationCheck(@NameSubmodesKnown,
                             @CheckSubmodesKnown);
   RegisterVerificationCheck(@NameContestLogLockState,
                             @CheckContestLogLockState);

end.
