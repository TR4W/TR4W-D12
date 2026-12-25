unit uWinKeyerPorts;
{$I tr4w.inc}

(* WHAT A WINKEYER IS CONNECTED BY: THE ONE PLACE THAT DECIDES.

  uWinKey asks for the port object of the name in the keyer's settings and speaks
  WinKeyer to it, whatever it is:

     a serial port        TSerialPort
     a YCCC SO2R box      TYCCCKeyerPort, which translates (issue 547)
     the emulator         TWinKeyerTestPort, for --winkeyer-test-port only

  A NEW KIND OF CONNECTION IS A LINE HERE, and nothing in uWinKey: NY4I expects an
  SO2R box with a WinKeyer on a network socket in January 2027. *)

interface

uses
   uSerialPort;

(* The port object, not opened. nil, with aReason, when aArgs asks for the emulator
  and names no port: the real one is not opened instead. *)
function NewWinKeyerPort(const aPortName: string;
                         const aArgs: array of string;
                         out aReason: string): TSerialPort;

implementation

uses
   uPortAddress,
   uStartupArgs,
   uYCCCKeyerPort,
   uWinKeyerTestPort;

function NewWinKeyerPort(const aPortName: string;
                         const aArgs: array of string;
                         out aReason: string): TSerialPort;
var
   value: string;
begin
   aReason := '';
   if WinKeyerTestPortOf(aArgs, value) then
      begin
      Result := NewWinKeyerTestPort(aPortName, value, aReason);
      end
   else if SameDeviceName(aPortName, PORT_YCCC_BOX) then
      begin
      Result := TYCCCKeyerPort.Create(aPortName);
      end
   else
      begin
      Result := TSerialPort.Create(aPortName);
      end;
end;

end.
