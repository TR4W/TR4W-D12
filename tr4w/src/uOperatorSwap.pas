unit uOperatorSwap;

(* PASSING THE MIC: WHO THE "SWAP OPERATOR" COMMAND SWITCHES TO (issue 508).

  Two operators trading the mic all session (a POTA activation, a two-op
  station) used to type the other call into the login prompt every time. The
  swap command switches back to the operator logged in BEFORE the current
  one, so after the first change passing the mic is one keystroke each way.

  THIS UNIT HOLDS NO STATE AND CHECKS NO CALL. MainUnit keeps the one
  previous-operator value and changes it only inside ApplyOperatorLogin, after
  the call has passed its check and before CurrentOperator is overwritten; the
  swap goes through ApplyOperatorLogin too, so the check, the restart file and
  the network notice stay in one place. What is here is the two decisions,
  pure, so a test can drive them (uTestOperatorSwap).

  - A login that CHANGES the call makes the old one the previous operator.
  - A login of the call already in (any case) changes nothing, so logging the
    same operator in twice does not lose the previous one.
  - An empty old call is never kept: there is nobody to swap back to.
  - The swap's target is the previous operator; '' when there is none, or
    when it is the current one, and then the caller opens the login prompt. *)

{$I tr4w.inc}

interface

(* The previous operator after a login of aNew while aOld was logged in;
  aPrevious is the value before the login. *)
function PreviousOperatorAfterLogin(const aPrevious, aOld, aNew: string): string;

(* Whom the swap command logs in: aPrevious, or '' for "open the prompt". *)
function SwapOperatorTarget(const aPrevious, aCurrent: string): string;

implementation

uses
   SysUtils;

function PreviousOperatorAfterLogin(const aPrevious, aOld, aNew: string): string;
var
   oldCall: string;
begin
   Result := aPrevious;
   oldCall := Trim(aOld);
   if oldCall = '' then
      begin
      Exit;
      end;
   (* UnicodeSameText, not SameText: SameText takes AnsiString and would
     narrow both calls (this unit's string is UnicodeString). *)
   if UnicodeSameText(oldCall, Trim(aNew)) then
      begin
      Exit;
      end;
   Result := UpperCase(oldCall);
end;

function SwapOperatorTarget(const aPrevious, aCurrent: string): string;
begin
   Result := Trim(aPrevious);
   if UnicodeSameText(Result, Trim(aCurrent)) then
      begin
      Result := '';
      end;
end;

end.
