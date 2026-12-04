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
 You should have received a copy of the GNU General Public
     Public License along with TR4W in  GPL_License.TXT.
If not, ref:
http://www.gnu.org/licenses/gpl-3.0.txt
}
unit uRT21Protocol;
{$I ..\tr4w.inc}

interface

const
   RT21_QUERY_HEADING: RawByteString = 'BI1;';
   RT21_QUERY_VERSION: RawByteString = 'R11;';
   RT21_QUERY_STATUS: RawByteString = 'R21;';

// Check complete response bodies with their stream delimiters already removed.
function RT21IsHeading(const aFrame: RawByteString): boolean;
// The same check, with the heading rounded to whole degrees, 0..359.
function RT21ParseHeading(const aFrame: RawByteString; out aDegrees: integer): boolean;
function RT21IsStatus(const aFrame: RawByteString): boolean;
function RT21Firmware(const aFrame: RawByteString): string;

implementation

uses
   SysUtils;

function HasStatusPrefix(const aFrame: RawByteString): boolean;
begin
   // The flag can be an ASCII digit or a raw byte, including NUL for stopped.
   Result := (Length(aFrame) > 4) and (aFrame[1] = #1) and (aFrame[2] = '0') and
             (aFrame[3] in [#0..#5, '0'..'9']) and (aFrame[4] = '>');
end;

function RT21IsHeading(const aFrame: RawByteString): boolean;
var
   degrees: integer;
begin
   Result := RT21ParseHeading(aFrame, degrees);
end;

function RT21ParseHeading(const aFrame: RawByteString; out aDegrees: integer): boolean;
var
   body: RawByteString;
   cursor: integer;
   heading: double;
   pointFormat: TFormatSettings;
begin
   aDegrees := -1;
   body := aFrame;

   // <echo><SOH><value>, firmware 4.14 (Meridian Rt21Protocol.cpp stripNoise).
   if (Length(body) > 2) and (body[2] = #1) and (body[1] in ['A'..'Z', '0'..'9']) then
      begin
      Delete(body, 1, 2);
      end;

   if HasStatusPrefix(body) then
      begin
      Delete(body, 1, 4);
      end
   else if (Length(body) > 3) and (UpCase(body[2]) = 'I') and
           (UpCase(body[1]) in ['A', 'B']) and (body[3] in ['0'..'9']) then
      begin
      // Some replies include the query and unit address before the value.
      Delete(body, 1, 3);
      end;
   body := Trim(body);

   for cursor := 1 to Length(body) do
      begin
      if not (body[cursor] in ['0'..'9', '.', '+', '-']) then
         begin
         Exit(False);
         end;
      end;

   pointFormat := DefaultFormatSettings;
   pointFormat.DecimalSeparator := '.';
   if not TryStrToFloat(body, heading, pointFormat) then
      begin
      Exit(False);
      end;

   Result := ((heading >= 0) and (heading <= 359.9)) or (heading = 360);
   if Result then
      begin
      aDegrees := Round(heading) mod 360;
      end;
end;

function RT21IsStatus(const aFrame: RawByteString): boolean;
begin
   Result := HasStatusPrefix(aFrame) and RT21IsHeading(aFrame);
end;

function RT21Firmware(const aFrame: RawByteString): string;
var
   body: RawByteString;
begin
   // The manual shows SOH before the version. A captured 4.14.g1 reply
   // also echoes the register address before SOH.
   body := Trim(aFrame);
   if (Length(body) > 1) and (body[1] = '1') and (body[2] = #1) then
      begin
      Delete(body, 1, 2);
      end;
   body := Trim(body);

   Result := '';
   if Pos('RT-21', body) > 0 then
      begin
      Result := string(body);
      end;
end;

end.
