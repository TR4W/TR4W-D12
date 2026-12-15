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

(* A CONTEST WAS ASKED A FACT IT NEVER STATED -- NY4I, 2026-12-15: "there are
  no defaults in the log grid except callsign and whatever the domestic
  multiplier is. That should be explicitly stated or we get default cases".
  See CLAUDE.md, "Code smells": a silent default in what a contest should
  state.

  TContestBase's answer to a question every contest must state for itself
  (LogColumns, DefaultCategoryMode) is to RAISE this, never to return a
  default. The registry walk in uTestLogColumnsStated is the gate that names
  every contest still stating nothing; the raise only makes a missed override
  loud at run time instead of silent.

  A LEAF UNIT, ON PURPOSE. uContestBase's interface does not use SysUtils, and
  moving SysUtils into it would change which unit wins a shared name for the
  whole of uContestBase. So the class lives here, and uContestBase raises it
  from its implementation -- uADIFExchange.EADIFExchangeNotImplemented is the
  same shape. *)
unit uContestNotStated;

{$I tr4w.inc}

interface

uses
   SysUtils;

type
   EContestNotStated = class(Exception);

(* Raises EContestNotStated naming the class and the fact it did not state:
  '<aClassName> states no <aFact> -- see docs/ADDING_A_CONTEST.md'. *)
procedure RaiseContestNotStated(const aClassName: string; const aFact: string);

implementation

procedure RaiseContestNotStated(const aClassName: string; const aFact: string);
begin
   (* Exception.Create takes an AnsiString in this FPC: the narrowing is made
      explicit here, at the boundary, instead of by the assignment. *)
   raise EContestNotStated.Create(AnsiString(aClassName + ' states no ' + aFact +
                                             ' -- see docs/ADDING_A_CONTEST.md'));
end;

end.
