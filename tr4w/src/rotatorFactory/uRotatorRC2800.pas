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
unit uRotatorRC2800;
{$I ..\tr4w.inc}

interface

uses
   SysUtils,
   uRotatorBase;

type
   TRotatorRC2800 = class(TRotatorBase)
   protected
      procedure DeclareCapabilities; override;
      function StopFrame: TBytes; override;
      function QueryFrame: TBytes; override;
      function TurnFrame(const aAzimuth: integer): TBytes; override;
   public
      function ParseHeadingReply(var aBuffer: RawByteString;
                                 out aHeading: integer): boolean; override;
      class function DisplayName: string; override;
      function PreferredBaudRate: integer; override;
   end;

implementation

uses
   uRotatorRegistry;

class function TRotatorRC2800.DisplayName: string;
begin
   Result := 'M2 RC2800';
end;

function TRotatorRC2800.PreferredBaudRate: integer;
begin
   Result := 9600;
end;

function TRotatorRC2800.TurnFrame(const aAzimuth: integer): TBytes;
begin
   // RCF's RC2800 uses the A<degrees><CR> protocol, with unpadded degrees.
   Result := Ascii('A' + IntToStr(aAzimuth) + #13);
end;

procedure TRotatorRC2800.DeclareCapabilities;
begin
   SetCapabilities([rcStop, rcReadAzimuth]);
end;

function TRotatorRC2800.StopFrame: TBytes;
begin
   // 'A' selects the azimuth axis, 'S' stops it (Hamlib m2/rc2800.c
   // rc2800_rot_stop).  Hamlib reads the reply between the two; here they go
   // out back to back, which is untested on a controller.
   Result := Ascii('A'#13'S'#13);
end;

function TRotatorRC2800.QueryFrame: TBytes;
begin
   Result := Ascii('A'#13);
end;

(* 'A P=<ff.f> S=<n> <s>' or 'A=<ff.f> S=<n> <s>' (Hamlib m2/rc2800.c
  rc2800_parse).  Echoed commands match neither. *)
function TRotatorRC2800.ParseHeadingReply(var aBuffer: RawByteString;
   out aHeading: integer): boolean;
var
   line: RawByteString;
   start, i, heading: integer;
begin
   aHeading := -1;
   Result := False;
   while TakeLine(aBuffer, [#13, #10], line) do
      begin
      line := Trim(line);
      start := 0;
      if Copy(line, 1, 4) = 'A P=' then
         begin
         start := 5;
         end
      else if Copy(line, 1, 2) = 'A=' then
         begin
         start := 3;
         end;
      if start = 0 then
         begin
         Continue;
         end;
      i := start;
      while (i <= Length(line)) and (line[i] = ' ') do
         begin
         Inc(i);
         end;
      heading := -1;
      while (i <= Length(line)) and (line[i] in ['0'..'9']) and (heading < 1000) do
         begin
         if heading < 0 then
            begin
            heading := 0;
            end;
         heading := heading * 10 + Ord(line[i]) - Ord('0');
         Inc(i);
         end;
      // Tenths are shown truncated to whole degrees.
      if (heading >= 0) and (heading <= 450) and
         ((i > Length(line)) or (line[i] in ['.', ' '])) then
         begin
         aHeading := heading mod 360;
         Result := True;
         end;
      end;
end;

function CreateRC2800(const aSend: TRotatorSendProc): TRotatorBase;
begin
   Result := TRotatorRC2800.Create(aSend);
end;

initialization
   RegisterRotator('RC2800', TRotatorRC2800.DisplayName, CreateRC2800);

end.
