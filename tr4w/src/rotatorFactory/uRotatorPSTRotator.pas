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
unit uRotatorPSTRotator;
{$I ..\tr4w.inc}

{
  PstRotator, over its native UDP interface.

  THE ONE WITH NO SERIAL PORT, which is why the legacy code left the function
  before it ever reached the `case`:

      // Issue #732 -- PSTRotator is a UDP-only rotator type: send its native
      // command and stop (it has no serial port, so the serial path below is N/A).
      if ActiveRotatorType = PSTRotator then
      begin
        SendPSTRotorCommand(Heading);
        Exit;
      end;

  An early return for one type, above a `case` covering the others, is the
  clearest statement available that the function had outgrown its shape: a
  rotator that does not use the transport the whole routine is built around.

  Here it is simply a driver whose bytes go to a different Send.  The base class
  never learns that anything is unusual, because TRotatorSendProc does not care
  what is on the other end -- which is the same reason the drivers are testable
  with no hardware.

  IT IS THE TRANSPORT THAT DIFFERS, NOT THE FORMAT: PstRotator's UDP listener
  takes the azimuth as plain text.
}

interface

uses
   SysUtils,
   uRotatorBase;

type
   TRotatorPSTRotator = class(TRotatorBase)
   protected
      function TurnFrame(const aAzimuth: integer): TBytes; override;
      procedure DeclareCapabilities; override;
      function QueryFrame: TBytes; override;
      (* <PST><STOP>1</STOP></PST>: stop the rotor and switch to manual.  The
        bytes are what the driver STATES; the UDP road sends the stop itself
        (uRotatorControl.RotatorStop), because the one send path for a UDP
        rotator carries a heading and would turn the antenna again. *)
      function StopFrame: TBytes; override;
   public
      (* PSTROTATOR ANSWERS A QUERY, measured 2026-12-06: send <PST>AZ?</PST> to
        its UDP port and the reply comes to that port + 1 as 'AZ:47' and a
        carriage return.  Only a line that begins AZ: is a reading; anything
        else (an EL: line, noise) is dropped.  The azimuth may carry decimals
        ('AZ:47.5'); it is rounded to whole degrees and 360 reads as 0. *)
      function ParseHeadingReply(var aBuffer: RawByteString;
                                 out aHeading: integer): boolean; override;
      class function DisplayName: string; override;

      { UDP, not a COM port.  The port-opening path asks this instead of
        checking which rotator it has -- the early return above, made into a
        property of the driver. }
      function Transport: TRotatorTransport; override;
   end;

implementation

uses
   uRotatorRegistry;

class function TRotatorPSTRotator.DisplayName: string;
begin
   Result := 'PstRotator (UDP)';
end;

function TRotatorPSTRotator.Transport: TRotatorTransport;
begin
   Result := rotUDP;
end;

function TRotatorPSTRotator.TurnFrame(const aAzimuth: integer): TBytes;
begin
   Result := Ascii(Format('%.3d', [aAzimuth]));
end;

procedure TRotatorPSTRotator.DeclareCapabilities;
begin
   SetCapabilities([rcStop, rcReadAzimuth]);
end;

function TRotatorPSTRotator.StopFrame: TBytes;
begin
   Result := Ascii('<PST><STOP>1</STOP></PST>');
end;

function TRotatorPSTRotator.QueryFrame: TBytes;
begin
   Result := Ascii('<PST>AZ?</PST>');
end;

(* The number after 'AZ:' as whole degrees, or -1.  By hand and not Val: this
  tree's rule is that a text-to-number conversion with a code goes through
  ValChecked, and a reading needs no more than digits and one optional point. *)
function PstAzimuthDegrees(const aText: RawByteString): integer;
var
   i, whole, tenths: integer;
   sawDigit, sawPoint: boolean;
begin
   Result := -1;
   whole := 0;
   tenths := 0;
   sawDigit := False;
   sawPoint := False;
   for i := 1 to Length(aText) do
      begin
      if aText[i] in ['0'..'9'] then
         begin
         sawDigit := True;
         if not sawPoint then
            begin
            whole := whole * 10 + (Ord(aText[i]) - Ord('0'));
            if whole > 999 then
               begin
               Exit;
               end;
            end
         else if tenths = 0 then
            begin
            // only the first decimal matters for rounding
            tenths := Ord(aText[i]) - Ord('0') + 1;
            end;
         end
      else if (aText[i] = '.') and (not sawPoint) and sawDigit then
         begin
         sawPoint := True;
         end
      else
         begin
         Exit;
         end;
      end;
   if not sawDigit then
      begin
      Exit;
      end;
   if tenths - 1 >= 5 then
      begin
      Inc(whole);
      end;
   if whole > 360 then
      begin
      Exit;
      end;
   Result := whole mod 360;
end;

function TRotatorPSTRotator.ParseHeadingReply(var aBuffer: RawByteString;
   out aHeading: integer): boolean;
var
   line: RawByteString;
   heading: integer;
begin
   aHeading := -1;
   Result := False;
   while TakeLine(aBuffer, [#13, #10], line) do
      begin
      line := Trim(line);
      if Copy(line, 1, 3) <> 'AZ:' then
         begin
         Continue;
         end;
      heading := PstAzimuthDegrees(Trim(Copy(line, 4, Length(line))));
      if heading >= 0 then
         begin
         aHeading := heading;
         Result := True;
         end;
      end;
end;

// A NAMED unit-level function, not an anonymous one.  The registry's factory type is a
// plain procedure pointer so that this unit compiles under a Pascal without closures;
// nothing was captured here anyway, so the anonymous form bought nothing.
function CreatePSTRotator(const aSend: TRotatorSendProc): TRotatorBase;
begin
   Result := TRotatorPSTRotator.Create(aSend);
end;

initialization
   RegisterRotator('PSTROTATOR', 'PstRotator (UDP)', CreatePSTRotator);

end.
