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
unit uRotatorBG030;
{$I ..\tr4w.inc}

interface

uses
   SysUtils,
   uRotatorBase;

type
   TRotatorBG030 = class(TRotatorBase)
   protected
      function TurnFrame(const aAzimuth: integer): TBytes; override;
   public
      class function DisplayName: string; override;
      function PreferredBaudRate: integer; override;
      function SerialDataBits: byte; override;
   end;

implementation

uses
   uRotatorRegistry;

class function TRotatorBG030.DisplayName: string;
begin
   Result := 'Rohde & Schwarz BG030 (address 11)';
end;

function TRotatorBG030.PreferredBaudRate: integer;
begin
   // RCF takes the rate from station configuration. Match the controller.
   Result := 0;
end;

function TRotatorBG030.SerialDataBits: byte;
begin
   Result := 7;
end;

function TRotatorBG030.TurnFrame(const aAzimuth: integer): TBytes;
begin
   Result := Ascii(#10 + Format('A11W%.3d', [aAzimuth]) + #13);
end;

function CreateBG030(const aSend: TRotatorSendProc): TRotatorBase;
begin
   Result := TRotatorBG030.Create(aSend);
end;

initialization
   RegisterRotator('BG030', TRotatorBG030.DisplayName, CreateBG030);

end.
