unit uAppLogger;
{$I tr4w.inc}

(* THE PROGRAM'S LOGGER, in a unit that names nothing but Log4D, so that writing a
  line to the log does not take MainUnit (issue 585). uProgramMain assigns it;
  any other program that links application units must assign it too, or the
  first line logged is an access violation. *)

interface

uses
   Log4D;

var
   logger: TLogLogger;

implementation

end.
