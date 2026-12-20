{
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
}
unit uConfigValues;
{$I tr4w.inc}

{
  THE LIVE CONFIGURATION VALUES -- the "cfg object" (NY4I).

  Step 3 of retiring the ini is that a migrated setting's controlling variable
  stops being a global and is reached through the configuration object instead.
  This is that object: one record variable, one field per migrated setting,
  replacing one scattered global each.

  WHY A RECORD VARIABLE AND NOT A CLASS.  Not a stylistic choice -- CFGCA and
  ArrayRecordArray are const arrays holding the ADDRESS of each setting's
  storage, and CheckCommand writes through that address.  A compile-time
  initialiser can take @SomeVar.Field, whose offset is known when the program is
  linked; it cannot take the address of a field of an object that will not exist
  until run time.  So as long as CheckCommand is the applier, the storage must be
  statically addressable.

  The existing @CD.CountryString row is the same construction and has always
  compiled, which is what established this works before anything was moved.

  WHAT THIS BUYS, given that `Config` is itself one global.  The thirty settings
  in question are today thirty unrelated variables scattered across LOGWIND,
  VC and half the TRDOS core -- writable from anywhere, with nothing naming them
  as configuration and no way to enumerate them.  Gathering them here makes them
  one named thing, gives every call site a reason to say Config.X out loud, and
  leaves exactly one place to change when the applier stops being CheckCommand.
  That last step is what finally removes the address-taking, and it cannot
  happen until the rows have moved.

  WHAT DOES NOT BELONG HERE.  Per-QSO or per-contest state.  This record is for
  values an operator SETS, and it should stay small enough to read at a glance.
}

interface

uses
   { FOR FileNameType ONLY, and it must be THAT type and not a lookalike.
     It is array[0..MAX_PATH-1] of AnsiChar (VC.pas:188) -- a character
     buffer, not a string. CheckCommand writes through @Config.<field>
     with no idea what is on the other side, so re-declaring the array
     here with a hardcoded 260 would work until the day MAX_PATH moved,
     and then write past the end of the field in silence.

     This unit was deliberately dependency-free. VC does not reference it
     back, so there is no cycle, and the test executable already links VC. }
   VC;

(* ISSUE 487 (2026-12-20): EMPTY. The record TR4WConfig and the variable
  Config held two fields at the end, CWEnable and CWTone, both copies of
  Settings.Cw made once at startup, so a change saved in Preferences never
  reached them. They are gone: CW ENABLE is the session gate
  LogWind.CWEnabled (pushed by a saved change), CW TONE is read through
  LogCW.CWToneNow. Every other field left earlier for Settings. The unit is
  kept only because 46 files still name it in their uses clauses; deleting
  it and those names is a separate, mechanical change. *)

implementation

end.
