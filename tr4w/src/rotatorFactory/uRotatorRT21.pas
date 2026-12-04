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
unit uRotatorRT21;
{$I ..\tr4w.inc}

interface

uses
   SysUtils,
   uRotatorBase;

type
   TRotatorRT21 = class(TRotatorBase)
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

   TRotatorRT21TCP = class(TRotatorRT21)
   public
      class function DisplayName: string; override;
      function Transport: TRotatorTransport; override;
   end;

implementation

uses
   uRT21Protocol,
   uRotatorRegistry;

class function TRotatorRT21.DisplayName: string;
begin
   Result := 'Green Heron RT-21 (Serial)';
end;

function TRotatorRT21.PreferredBaudRate: integer;
begin
   Result := 4800;
end;

function TRotatorRT21.TurnFrame(const aAzimuth: integer): TBytes;
begin
   // The CR immediately before the semicolon executes the move. Without it,
   // the RT-21 stores the target for a later AM1 command. TR4W supplies whole
   // degrees, so write the fractional part literally to keep the decimal dot.
   Result := Ascii(UnicodeFormat('AP1%.3d.0'#13';', [aAzimuth]));
end;

class function TRotatorRT21TCP.DisplayName: string;
begin
   Result := 'Green Heron RT-21 (TCP)';
end;

function TRotatorRT21TCP.Transport: TRotatorTransport;
begin
   Result := rotTCP;
end;

procedure TRotatorRT21.DeclareCapabilities;
begin
   SetCapabilities([rcStop, rcReadAzimuth]);
end;

function TRotatorRT21.StopFrame: TBytes;
begin
   // A bare ';' stops with a short ramp (RT-21 manual 3.05 Appendix F;
   // Hamlib rotorez.c rotorez_rot_stop, which its RT-21 model uses).
   Result := Ascii(';');
end;

function TRotatorRT21.QueryFrame: TBytes;
begin
   Result := Ascii(string(RT21_QUERY_HEADING));
end;

function TRotatorRT21.ParseHeadingReply(var aBuffer: RawByteString;
   out aHeading: integer): boolean;
var
   line: RawByteString;
   heading: integer;
begin
   aHeading := -1;
   Result := False;
   while TakeLine(aBuffer, [';', #13, #10], line) do
      begin
      if RT21ParseHeading(line, heading) then
         begin
         aHeading := heading;
         Result := True;
         end;
      end;
end;

function CreateRT21(const aSend: TRotatorSendProc): TRotatorBase;
begin
   Result := TRotatorRT21.Create(aSend);
end;

function CreateRT21TCP(const aSend: TRotatorSendProc): TRotatorBase;
begin
   Result := TRotatorRT21TCP.Create(aSend);
end;

initialization
   RegisterRotator('RT21', TRotatorRT21.DisplayName, CreateRT21);
   RegisterRotator('RT21 TCP', TRotatorRT21TCP.DisplayName, CreateRT21TCP);

end.
