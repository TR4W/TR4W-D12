unit uTestComPortEnumerator;
{$I ..\..\src\tr4w.inc}
(*
  The serial-port enumerator.

  WHAT FINDS A PORT IS I/O -- SetupAPI on Windows, sysfs on Linux -- and its
  answer is a property of the machine, not of the code.  A test asserting "one
  FTDI adapter" would pass on the bench PC and fail everywhere else, which is
  worse than no test.

  So these pin the portable half: the name parse, how an entry describes
  itself, and the ordering.  Plus two invariants that hold on any machine with
  any hardware, which is what makes them worth asserting at all.
*)

interface

uses
   SysUtils, uTR4WTestFramework, ComPortEnumerator, uPortAddress;

type
   TComPortEnumeratorTests = class(TTestCase)
   protected
      procedure Test_ComPortNumberParsing;
      procedure Test_DescribeDoesNotRepeatThePortName;
      procedure Test_OrderingIsNumericNotAlphabetic;
      procedure Test_LiveListIsSelfConsistent;
      procedure Test_AddressableIsOneRulePerPlatform;
      procedure Test_WhatThePortIsSavedAs;
   public
      procedure RunAllTests; override;
   end;

implementation

function MakePort(const aName, aFriendly, aDesc: string): TComPortInfo;
begin
   Result := Default(TComPortInfo);
   Result.PortName     := aName;
   Result.PortNumber   := ComPortNumber(aName);
   Result.FriendlyName := aFriendly;
   Result.DeviceDesc   := aDesc;
end;

procedure TComPortEnumeratorTests.Test_ComPortNumberParsing;
begin
   (* 0 IS THE IMPORTANT ANSWER, not the parse.  A name that does not yield a
     number is what marks a port unaddressable, so a spelling that parsed by
     accident would make an unstorable port look selectable. *)
   BeginTest('a COM number is parsed, and nothing else is');
   CheckEquals(14, ComPortNumber('COM14'), 'COM14');
   CheckEquals(3,  ComPortNumber('com3'),  'lower case is the same port');
   CheckEquals(7,  ComPortNumber('  COM7  '), 'surrounding blanks');
   CheckEquals(0,  ComPortNumber(''), 'an empty name is not a port');
   CheckEquals(0,  ComPortNumber('COM'), 'no number at all');
   CheckEquals(0,  ComPortNumber('COM3 (Silicon Labs)'), 'a decorated name');
   CheckEquals(0,  ComPortNumber('LPT1'), 'a parallel port is not a COM port');
   (* THE LINUX CASE: a device node carries no COM number.  That no longer
     makes it unaddressable (issue 423) -- see PortNameIsAddressable. *)
   CheckEquals(0,  ComPortNumber('/dev/ttyUSB0'), 'a Linux device node');
   CheckEquals(0,  ComPortNumber('/dev/cu.usbserial-A50285BI'), 'a macOS node');
end;

procedure TComPortEnumeratorTests.Test_DescribeDoesNotRepeatThePortName;
var
   info: TComPortInfo;
begin
   (* Windows folds the port into the friendly name; Linux does not.  One rule
     covers both -- prefix unless the text already says which port it is. *)
   BeginTest('an entry names its port exactly once');

   info := MakePort('COM14', 'Silicon Labs CP210x USB to UART Bridge (COM14)', '');
   CheckEquals('COM14 - Silicon Labs CP210x USB to UART Bridge', info.Describe,
               'the Windows friendly name already contains the port');

   info := MakePort('/dev/ttyUSB0', 'FTDI FT232R USB UART', '');
   CheckEquals('/dev/ttyUSB0 - FTDI FT232R USB UART', info.Describe,
               'a Linux description names the adapter, so the node is prefixed');

   (* macOS has only the node name; Refresh reports its end as the text. *)
   info := MakePort('/dev/cu.usbserial-51100', 'usbserial-51100', '');
   CheckEquals('/dev/cu.usbserial-51100', info.Describe,
               'a description the name already contains is not added');

   info := MakePort('COM3', '', 'USB Serial Port');
   CheckEquals('COM3 - USB Serial Port', info.Describe,
               'no friendly name falls back to the device description');

   info := MakePort('COM3', '', '');
   CheckEquals('COM3', info.Describe, 'with neither, the port name stands alone');
end;

procedure TComPortEnumeratorTests.Test_OrderingIsNumericNotAlphabetic;
var
   ports: TComPortInfoArray;
begin
   (* THIS IS THE WHOLE REASON THE SORT EXISTS.  Plain string order puts COM10
     before COM2 and /dev/ttyUSB10 before /dev/ttyUSB2, and an operator hunting
     for their adapter reads the list top to bottom. *)
   BeginTest('ports order by number, not by spelling');

   SetLength(ports, 4);
   ports[0] := MakePort('COM10', '', '');
   ports[1] := MakePort('COM2',  '', '');
   ports[2] := MakePort('COM1',  '', '');
   ports[3] := MakePort('COM21', '', '');
   SortPorts(ports);
   CheckEquals('COM1',  ports[0].PortName, 'first');
   CheckEquals('COM2',  ports[1].PortName, 'second');
   CheckEquals('COM10', ports[2].PortName, 'COM10 comes after COM2');
   CheckEquals('COM21', ports[3].PortName, 'last');

   SetLength(ports, 3);
   ports[0] := MakePort('/dev/ttyUSB10', '', '');
   ports[1] := MakePort('/dev/ttyUSB2',  '', '');
   ports[2] := MakePort('/dev/ttyACM0',  '', '');
   SortPorts(ports);
   CheckEquals('/dev/ttyACM0',  ports[0].PortName, 'a different stem sorts by name');
   CheckEquals('/dev/ttyUSB2',  ports[1].PortName, 'ttyUSB2 before ttyUSB10');
   CheckEquals('/dev/ttyUSB10', ports[2].PortName, 'ttyUSB10 last');
end;

procedure TComPortEnumeratorTests.Test_LiveListIsSelfConsistent;
var
   enumerator: TComPortEnumerator;
   names: TArray<string>;
   info: TComPortInfo;
   i: integer;
begin
   (* Environment-independent: whatever this machine has -- including nothing --
     the two entry points must agree, and Addressable must mean exactly what it
     says.  A machine with no serial port satisfies all of it. *)
   BeginTest('the enumerated list agrees with itself');
   enumerator := TComPortEnumerator.Create;
   try
      enumerator.Refresh;

      if not ComPortEnumerationSupported then
         begin
         (* macOS reaches here.  An empty list is the CORRECT answer, and the
           constant is how a caller tells it apart from "no ports fitted". *)
         CheckEquals(0, enumerator.Count,
                     'an unimplemented platform must report nothing, not guess');
         Exit;
         end;

      names := enumerator.PortNames;
      CheckEquals(enumerator.Count, Length(names),
                  'PortNames must name every port Count claims');

      for i := 0 to High(names) do
         begin
         CheckTrue(enumerator.PortByName(names[i], info),
                   Format('PortByName cannot find its own entry "%s"', [names[i]]));
         CheckEquals(names[i], info.PortName, 'the entry found is the one asked for');
         CheckEquals(ComPortNumber(names[i]), info.PortNumber,
                     Format('the recorded number disagrees with the name "%s"',
                            [names[i]]));
         (* Addressable is a statement about TR4W's config vocabulary, not
           about the port, and ONE function states it for every arm and every
           platform.  A live entry that disagrees with it is an arm that
           grew its own rule. *)
         CheckTrue(PortNameIsAddressable(info.PortName) = info.Addressable,
                     Format('"%s": Addressable disagrees with PortNameIsAddressable',
                            [names[i]]));
         end;
   finally
      enumerator.Free;
   end;
end;

procedure TComPortEnumeratorTests.Test_AddressableIsOneRulePerPlatform;
var
   n: Integer;
begin
   BeginTest('a port is addressable by the platform''s own rule');
   CheckFalse(PortNameIsAddressable(''),    'an empty name is no port');
   CheckFalse(PortNameIsAddressable('   '), 'nor are blanks');
   {$IFDEF WINDOWS}
   (* UNCHANGED ON WINDOWS: a COM number the PortType enum can shadow, every
     one of them, and nothing either side. *)
   for n := 1 to MAX_ADDRESSABLE_COM_PORT do
      begin
      CheckTrue(PortNameIsAddressable('COM' + IntToStr(n)),
                Format('COM%d is addressable', [n]));
      end;
   CheckFalse(PortNameIsAddressable('COM0'), 'COM0 is not a port');
   CheckFalse(PortNameIsAddressable('COM' + IntToStr(MAX_ADDRESSABLE_COM_PORT + 1)),
              'one past the enum is not addressable on Windows');
   CheckFalse(PortNameIsAddressable('/dev/ttyUSB0'),
              'a device node is not a Windows port');
   {$ELSE}
   (* OFF WINDOWS ANY DEVICE NAME IS -- issue 423.  The number range does not
     matter: there is no ordinal behind the name. *)
   n := 0;
   CheckTrue(PortNameIsAddressable('/dev/ttyUSB0'), 'a Linux device node');
   CheckTrue(PortNameIsAddressable('/dev/cu.usbserial-A50285BI'), 'a macOS node');
   CheckTrue(PortNameIsAddressable('/dev/ttyACM12'), 'a CDC-ACM node');
   CheckEquals(0, n, 'n is only used on Windows');
   {$ENDIF}
end;

procedure TComPortEnumeratorTests.Test_WhatThePortIsSavedAs;
const
   WINKEYER = SERIAL_BY_ID + 'usb-FTDI_FT232R_USB_UART_A700eLU8-if00-port0';
   K4_CAT   = SERIAL_BY_ID + 'usb-FTDI_Dual_RS232-if00-port0';
   K4_KEYER = SERIAL_BY_ID + 'usb-FTDI_Dual_RS232-if01-port0';
   CP2102   = SERIAL_BY_ID + 'usb-Silicon_Labs_CP2102_0001-if00-port0';

   function OnUsb(const aNode, aFriendly, aSerial, aLink: string): TComPortInfo;
   begin
      Result := MakePort(aNode, aFriendly, 'ftdi_sio');
      Result.InstanceID    := aSerial;
      Result.PermanentName := aLink;
   end;

var
   ports: TComPortInfoArray;
begin
   BeginTest('a port is saved by its permanent name, unless two adapters share it');

   ports := nil;
   SetLength(ports, 5);
   ports[0] := OnUsb('/dev/ttyUSB0', 'FTDI FT232R USB UART', 'A700eLU8', WINKEYER);
   ports[1] := OnUsb('/dev/ttyUSB1', 'FTDI Dual RS232', '', K4_CAT);
   ports[2] := OnUsb('/dev/ttyUSB2', 'FTDI Dual RS232', '', K4_KEYER);
   ports[3] := OnUsb('/dev/ttyS0', '8250', '', '');
   ports[4] := OnUsb('/dev/ttyUSB3', 'FTDI FT232R USB UART', 'B1234567',
                     SERIAL_BY_ID + 'usb-FTDI_FT232R_USB_UART_B1234567-if00-port0');
   DropSharedPermanentNames(ports);
   CheckEquals(WINKEYER, ports[0].SavedAs, 'the same model twice, each with its own serial number');
   CheckEquals(K4_CAT, ports[1].SavedAs, 'one adapter without a serial number, its first port');
   CheckEquals(K4_KEYER, ports[2].SavedAs, 'and its second');
   CheckEquals('/dev/ttyS0', ports[3].SavedAs, 'a port that is not on USB');

   CheckEquals(WINKEYER, SavedNameFor(ports, '/dev/ttyUSB0'), 'a saved node becomes its name');
   CheckEquals(WINKEYER, SavedNameFor(ports, WINKEYER), 'a permanent name stays');
   CheckEquals('/dev/ttyUSB9', SavedNameFor(ports, '/dev/ttyUSB9'), 'a port not connected stays');
   CheckEquals('NONE', SavedNameFor(ports, 'NONE'), 'no port stays no port');

   (* A second K4: udev has one pair of links for the two of them. *)
   SetLength(ports, 7);
   ports[5] := OnUsb('/dev/ttyUSB4', 'FTDI Dual RS232', '', '');
   ports[6] := OnUsb('/dev/ttyUSB5', 'FTDI Dual RS232', '', '');
   DropSharedPermanentNames(ports);
   CheckEquals('/dev/ttyUSB1', ports[1].SavedAs, 'two that look alike keep the node');
   CheckEquals('/dev/ttyUSB2', ports[2].SavedAs, 'both ports of it');
   CheckEquals(WINKEYER, ports[0].SavedAs, 'the others keep their names');

   SetLength(ports, 2);
   ports[0] := OnUsb('/dev/ttyUSB0', 'Silicon Labs CP2102', '0001', CP2102);
   ports[1] := OnUsb('/dev/ttyUSB1', 'Silicon Labs CP2102', '0001', '');
   DropSharedPermanentNames(ports);
   CheckEquals('/dev/ttyUSB0', ports[0].SavedAs, 'one serial number on two adapters');
end;

procedure TComPortEnumeratorTests.RunAllTests;
begin
   Test_ComPortNumberParsing;
   Test_DescribeDoesNotRepeatThePortName;
   Test_OrderingIsNumericNotAlphabetic;
   Test_LiveListIsSelfConsistent;
   Test_AddressableIsOneRulePerPlatform;
   Test_WhatThePortIsSavedAs;
end;

end.
