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
      function TurnFrame(const aAzimuth: integer): TBytes; override;
   public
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

function CreateRC2800(const aSend: TRotatorSendProc): TRotatorBase;
begin
   Result := TRotatorRC2800.Create(aSend);
end;

initialization
   RegisterRotator('RC2800', TRotatorRC2800.DisplayName, CreateRC2800);

end.
