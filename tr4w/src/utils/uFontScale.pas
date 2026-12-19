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
(* THE ONE "FONT FOLLOWS THE WINDOW" ARITHMETIC (2026-12-14).

  The Telnet window, the Stations window and the Digital window grow their
  text when the operator drags the window edge.  Each measures the width a
  design-size font needs for what it must show (aDesignedWidth, in pixels at
  aDesignSize points), is told the width it has (aAvailable), and wants the
  size that fills it, held between a minimum and a maximum so a tiny window
  stays readable and a maximised one does not give 40 point callsigns.

  PURE: integers in, an integer out.  The measuring (a canvas) and the
  assigning (Font.Size) stay with the window. *)
unit uFontScale;

{$I tr4w.inc}

interface

(* aDesignSize * aAvailable / aDesignedWidth, clamped to aMinSize..aMaxSize.
  A designed width below 1 (nothing measurable yet) answers aDesignSize
  clamped the same way, so a caller never divides by zero or goes negative. *)
function ScaledFontSize(aDesignSize, aAvailable, aDesignedWidth,
                        aMinSize, aMaxSize: integer): integer;

implementation

function ScaledFontSize(aDesignSize, aAvailable, aDesignedWidth,
                        aMinSize, aMaxSize: integer): integer;
begin
   if aDesignedWidth < 1 then
      begin
      Result := aDesignSize;
      end
   else
      begin
      Result := (aDesignSize * aAvailable) div aDesignedWidth;
      end;

   if Result < aMinSize then
      begin
      Result := aMinSize;
      end;
   if Result > aMaxSize then
      begin
      Result := aMaxSize;
      end;
end;

end.
