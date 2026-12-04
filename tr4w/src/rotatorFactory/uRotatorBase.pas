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
unit uRotatorBase;
{$I ..\tr4w.inc}

{
  THE ROTATOR FACTORY -- base class.

  WHAT IT REPLACES.  LOGSTUFF.RotorControl carries a `case ActiveRotatorType of`
  that picks a printf format per rotator, plus two special cases bolted around
  it: PSTRotator returns early because it is UDP and has no serial port, and
  AlfaSpid rewrites the buffer afterwards because its frame is binary and
  fixed-length rather than a formatted string.  That is the same shape the radio
  factory deleted -- one function that knows every model.

  THE RULE, unchanged from the radio factory and worth restating because it is
  the thing that decays first: A BASE CLASS MUST NEVER ASK WHICH ROTATOR IT IS.
  The subclass declares a trait or overrides a method; the base guards on the
  trait.  If a `if RotatorKind = ...` ever appears below this line, the design
  has been lost.

  TRANSPORT IS ABSTRACT ON PURPOSE.  A driver builds a frame and hands it to
  SendBytes; what SendBytes does -- a serial handle, a UDP socket, a test's
  capture buffer -- is the caller's business.  That is what makes every driver
  unit-testable with no hardware and no port, which is how the frames below are
  pinned byte-for-byte against the legacy formats they replace.

  HEADINGS ARE DEGREES 0..359 at this boundary.  A rotator that wants something
  else -- and AlfaSpid wants heading+360 -- converts inside its own driver,
  because that offset is a fact about the SPID protocol and not about TR4W.
}

interface

uses
   SysUtils;

type
   TRotatorTransport = (rotSerial, rotUDP, rotTCP);

   { What a rotator can do.  Declared per driver, never asked of a type. }
   TRotatorCapability = (
      rcTurn,        // point at an azimuth -- every rotator has this
      rcStop,        // halt mid-turn
      rcReadAzimuth  // report where it actually is
   );
   TRotatorCapabilities = set of TRotatorCapability;

   { Bytes out.  A driver never touches a port itself. }
   { HOW A DRIVER'S BYTES REACH A PORT.
     A METHOD POINTER, not a closure. It was `reference to procedure` -- an
     anonymous method -- which reads well but costs two things. It requires a
     compiler with closures (FPC 3.2.2 stable has none: `Identifier not found
     "reference"`), and it hides WHO owns the state being captured. `of object`
     says the sender is an object, which is what it always was: the one live
     rotator whose port these bytes belong on. }
   TRotatorSendProc = procedure (const aBytes: TBytes) of object;

   TRotatorBase = class abstract
   private
      FSend: TRotatorSendProc;
      FCapabilities: TRotatorCapabilities;
   protected
      { Frame for "turn to this azimuth".  The ONE thing every driver must
        answer, and the only place a protocol difference is allowed to live. }
      function TurnFrame(const aAzimuth: integer): TBytes; virtual; abstract;

      { Frame for "stop".  Empty means the rotator has no stop command, which is
        why rcStop is a declared capability rather than an assumption. }
      function StopFrame: TBytes; virtual;

      (* Called by the constructor.  A driver that can stop, or report where it
        is, declares it here AND overrides the matching frame. *)
      procedure DeclareCapabilities; virtual;

      (* One complete line off the front of aBuffer, ended by any of aEnds.
        False, and the partial line kept, until a terminator arrives. *)
      class function TakeLine(var aBuffer: RawByteString; const aEnds: TSysCharSet;
                              out aLine: RawByteString): boolean; static;

      procedure SetCapabilities(const aCaps: TRotatorCapabilities);
      procedure Send(const aBytes: TBytes);

      { Helper: an ASCII frame as bytes.  Most of these protocols are printable
        commands with a CR, so this keeps the drivers to one line each. }
      function Ascii(const aText: string): TBytes;
   public
      constructor Create(const aSend: TRotatorSendProc);

      { Point the rotator.  Azimuth is normalised to 0..359 HERE so no driver
        has to, and so a caller passing 360 or -10 cannot produce a frame the
        rotator will reject. }
      procedure TurnTo(const aAzimuth: integer);
      procedure Stop;

      (* The bytes of a stop and of a heading query; nil when unsupported.
        For a transport that has to send them itself. *)
      function StopBytes: TBytes;
      function HeadingQuery: TBytes;

      (* Consume what has arrived from the controller.  True when aBuffer held
        at least one complete, valid reading; aHeading is the last of them,
        0..359.  A partial reply stays in aBuffer; anything else is dropped.
        Only a controller's REPORT may be accepted here -- never the echo of a
        command, which would show the commanded heading as a reading. *)
      function ParseHeadingReply(var aBuffer: RawByteString;
                                 out aHeading: integer): boolean; virtual;

      function Supports(const aCapability: TRotatorCapability): boolean;

      { For the UI and the log. }
      class function DisplayName: string; virtual; abstract;

      { PORT FACTS THE DRIVER OWNS, so the code that opens the port stops asking
        what kind of rotator it has.  Both replace a branch that used to live
        outside: LogCfg's `if DCU1 then BaudRate := 4800`, and RotorControl's
        early return for the UDP-only PstRotator. }
      function PreferredBaudRate: integer; virtual; // 0 requires an explicit rate for serial
      function SerialDataBits: byte; virtual;
      function Transport: TRotatorTransport; virtual;
      function UsesSerialPort: boolean;
   protected
      function QueryFrame: TBytes; virtual;
   end;

(* Three decimal digits at aStart, or -1.  For the drivers' reply parsers. *)
function RotatorThreeDigits(const aText: RawByteString; aStart: integer): integer;

implementation

function RotatorThreeDigits(const aText: RawByteString; aStart: integer): integer;
var
   i: integer;
begin
   Result := -1;
   if aStart + 2 > Length(aText) then
      begin
      Exit;
      end;
   for i := aStart to aStart + 2 do
      begin
      if not (aText[i] in ['0'..'9']) then
         begin
         Exit;
         end;
      end;
   Result := (Ord(aText[aStart]) - Ord('0')) * 100 +
             (Ord(aText[aStart + 1]) - Ord('0')) * 10 +
             Ord(aText[aStart + 2]) - Ord('0');
end;

constructor TRotatorBase.Create(const aSend: TRotatorSendProc);
begin
   inherited Create;
   FSend := aSend;
   // Every rotator turns.  A driver adds to this; none has to remember to
   // declare the one capability they all share.
   FCapabilities := [rcTurn];
   DeclareCapabilities;
end;

procedure TRotatorBase.DeclareCapabilities;
begin
end;

function TRotatorBase.QueryFrame: TBytes;
begin
   Result := nil;
end;

function TRotatorBase.StopBytes: TBytes;
begin
   Result := nil;
   if Supports(rcStop) then
      begin
      Result := StopFrame;
      end;
end;

function TRotatorBase.HeadingQuery: TBytes;
begin
   Result := nil;
   if Supports(rcReadAzimuth) then
      begin
      Result := QueryFrame;
      end;
end;

function TRotatorBase.ParseHeadingReply(var aBuffer: RawByteString;
                                        out aHeading: integer): boolean;
begin
   aBuffer := '';
   aHeading := -1;
   Result := False;
end;

class function TRotatorBase.TakeLine(var aBuffer: RawByteString; const aEnds: TSysCharSet;
                                     out aLine: RawByteString): boolean;
const
   LINE_LIMIT = 128;
var
   i: integer;
begin
   aLine := '';
   for i := 1 to Length(aBuffer) do
      begin
      if aBuffer[i] in aEnds then
         begin
         aLine := Copy(aBuffer, 1, i - 1);
         Delete(aBuffer, 1, i);
         Exit(True);
         end;
      end;
   (* Noise with no terminator must not grow without bound. *)
   if Length(aBuffer) > LINE_LIMIT then
      begin
      aBuffer := '';
      end;
   Result := False;
end;

procedure TRotatorBase.SetCapabilities(const aCaps: TRotatorCapabilities);
begin
   FCapabilities := FCapabilities + aCaps;
end;

function TRotatorBase.Supports(const aCapability: TRotatorCapability): boolean;
begin
   Result := aCapability in FCapabilities;
end;

function TRotatorBase.Ascii(const aText: string): TBytes;
var
   a: AnsiString;
   i: integer;
begin
   // AnsiString deliberately: these are byte protocols, and a UnicodeString
   // would put a zero between every character.  The same trap the radio factory
   // documents for CI-V and Yaesu binary frames.
   a := AnsiString(aText);
   SetLength(Result, Length(a));
   for i := 1 to Length(a) do
      begin
      Result[i - 1] := Byte(a[i]);
      end;
end;

function TRotatorBase.StopFrame: TBytes;
begin
   // No stop command by default.  A driver that has one overrides this AND
   // declares rcStop; the two go together, and Stop below is what enforces it.
   Result := nil;
end;

procedure TRotatorBase.Send(const aBytes: TBytes);
begin
   if (Length(aBytes) > 0) and Assigned(FSend) then
      begin
      FSend(aBytes);
      end;
end;

procedure TRotatorBase.TurnTo(const aAzimuth: integer);
var
   az: integer;
begin
   // NORMALISED ONCE, HERE.  A caller computing a bearing can easily arrive at
   // 360 (due north the long way) or a negative number; every driver formatting
   // that into three digits would produce a frame its rotator rejects, and each
   // would have to remember the same guard.
   az := aAzimuth mod 360;
   if az < 0 then
      begin
      az := az + 360;
      end;

   Send(TurnFrame(az));
end;

function TRotatorBase.PreferredBaudRate: integer;
begin
   // 1200, NOT 9600. This said 9600 and cited LogCfg for it; LogCfg opens the
   // rotator port at 1200 for every type but the DCU-1, and so does the D7
   // heritage it was ported from (C:\TR4W LogCfg.pas:268). Checked rather than
   // trusted, because nothing consumed this function yet -- so the wrong value
   // cost nothing until the moment the port-opening path started asking, which
   // is what this commit makes it do. Every non-DCU-1 rotator would have jumped
   // from 1200 to 9600 baud and stopped turning.
   Result := 1200;
end;

function TRotatorBase.SerialDataBits: byte;
begin
   Result := 8;
end;

function TRotatorBase.Transport: TRotatorTransport;
begin
   Result := rotSerial;
end;

function TRotatorBase.UsesSerialPort: boolean;
begin
   Result := Transport = rotSerial;
end;

procedure TRotatorBase.Stop;
begin
   if not Supports(rcStop) then
      begin
      Exit;
      end;
   Send(StopFrame);
end;

end.
