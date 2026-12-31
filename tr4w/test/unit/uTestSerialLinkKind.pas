unit uTestSerialLinkKind;
{$I ..\..\src\tr4w.inc}
(*
  ISSUE 423: A SERIAL PORT IS NAMED, NOT NUMBERED.

  Three things a device node such as /dev/ttyUSB0 must get through, each pinned
  here because none of them produces a compiler diagnostic when it is wrong:

  1. TFactoryRadioBase.UsesSerialLink -- the one "is this radio on serial"
     question on the factory path.  Exhaustive over PortType x a set of names,
     because a mis-mapped arm reads as a legal answer.  THamLibDirect must
     answer False for every one of them: HamLib owns its own port, and on
     Windows its object is handed 'COM7' today.

  2. uPortAddress.SameDeviceName and FirstPortClash -- a Unix open has no
     exclusivity, so a clash has to be found from the configuration.

  3. uSerialPort.TSerialPortTable -- the CPU keyer's ports, keyed by name.
     NOTHING HERE OPENS A PORT: real hardware may be attached to this machine.
*)

interface

uses
   SysUtils, uTR4WTestFramework, VC, uPortAddress, uSerialPort,
   uFactoryRadioBase, uRadioHamLibDirect;

type
   TSerialLinkKindTests = class(TTestCase)
   private
      procedure HandleMessage(sMessage: string);
   protected
      procedure Test_UsesSerialLinkIsPortKindOfExhaustively;
      procedure Test_HamLibNeverUsesTheBaseSerialLink;
      procedure Test_SameDeviceName;
      procedure Test_FirstPortClash;
      procedure Test_PortTableIsKeyedByName;
   public
      procedure RunAllTests; override;
   end;

implementation

type
   (* The base with nothing overridden: UsesSerialLink as the base answers it. *)
   TSerialLinkProbe = class(TFactoryRadioBase)
   end;

const
   (* The names every PortType is crossed with.  '' and blanks mean "no name";
     the rest are each a different platform's spelling. *)
   PROBE_NAMES: array[0..4] of string =
      ('', '   ', 'COM7', '/dev/ttyUSB0', '/dev/cu.usbserial-A50285BI');

procedure TSerialLinkKindTests.HandleMessage(sMessage: string);
begin
   (* Nothing connects, so nothing arrives. *)
end;

procedure TSerialLinkKindTests.Test_UsesSerialLinkIsPortKindOfExhaustively;
var
   handler: TProcessMsgRef;
   r: TFactoryRadioBase;
   p: PortType;
   i: Integer;
begin
   BeginTest('UsesSerialLink answers PortKindOf = pkSerial for every port and name');
   handler := HandleMessage;
   r := TSerialLinkProbe.Create(handler);
   try
      for p := Low(PortType) to High(PortType) do
         begin
         for i := Low(PROBE_NAMES) to High(PROBE_NAMES) do
            begin
            r.serialPort     := p;
            r.serialPortName := PROBE_NAMES[i];
            CheckTrue((PortKindOf(PROBE_NAMES[i], p) = pkSerial) = r.UsesSerialLink,
                        Format('port ordinal %d, name "%s"', [Ord(p), PROBE_NAMES[i]]));
            end;
         end;

      (* The cases issue 423 is about, written out. *)
      r.serialPort := NoPort;
      r.serialPortName := '/dev/ttyUSB0';
      CheckTrue(r.UsesSerialLink, 'a device node with no ordinal is serial');
      CheckEquals('/dev/ttyUSB0', r.SerialLinkName, 'and opens by its name');

      r.serialPort := VC.Network;
      r.serialPortName := '';
      CheckFalse(r.UsesSerialLink, 'a network radio is not serial');
      CheckEquals('', r.SerialLinkName, 'and has no serial name');

      (* WINDOWS UNCHANGED: an ordinal with no name is what it always was. *)
      r.serialPort := Serial7;
      r.serialPortName := '';
      CheckTrue(r.UsesSerialLink, 'Serial7 alone is serial');
      CheckEquals('COM7', r.SerialLinkName, 'and opens COM7');

      r.serialPort := NoPort;
      r.serialPortName := '';
      CheckFalse(r.UsesSerialLink, 'no port and no name is not serial');
   finally
      r.Free;
   end;
end;

procedure TSerialLinkKindTests.Test_HamLibNeverUsesTheBaseSerialLink;
var
   r: TFactoryRadioBase;
   p: PortType;
   i: Integer;
begin
   (* THE TRAP: AdoptFactoryObject hands every factory object the CAT name, and
     a bare name test would put HamLib into MaintainSerialLink. *)
   BeginTest('a HamLib radio never takes the base''s serial link');
   r := THamLibDirect.Create;
   try
      for p := Low(PortType) to High(PortType) do
         begin
         for i := Low(PROBE_NAMES) to High(PROBE_NAMES) do
            begin
            r.serialPort     := p;
            r.serialPortName := PROBE_NAMES[i];
            CheckFalse(r.UsesSerialLink,
                       Format('HamLib, port ordinal %d, name "%s"', [Ord(p), PROBE_NAMES[i]]));
            end;
         end;
   finally
      r.Free;
   end;
end;

procedure TSerialLinkKindTests.Test_SameDeviceName;
begin
   BeginTest('two names are one port: case counts in a path only');
   CheckTrue(SameDeviceName('COM7', 'COM7'), 'identical');
   CheckTrue(SameDeviceName(' COM7 ', 'COM7'), 'trimmed');
   CheckTrue(SameDeviceName('/dev/ttyUSB0', '/dev/ttyUSB0'), 'a node');
   CheckFalse(SameDeviceName('/dev/ttyUSB0', '/dev/ttyUSB1'), 'two nodes');
   CheckFalse(SameDeviceName('', ''), 'no port is not one port');
   CheckFalse(SameDeviceName('  ', 'COM7'), 'blanks are no port');
   (* On every platform, so that a Windows run checks the Unix rule too. *)
   CheckTrue(SameDeviceName('com7', 'COM7'), 'a Windows name in any case');
   CheckTrue(SameDeviceName('serial 5', 'SERIAL 5'), 'TR4W''s own name in any case');
   CheckFalse(SameDeviceName('/dev/ttyusb0', '/dev/ttyUSB0'),
              'a Unix path is case-sensitive');
end;

procedure TSerialLinkKindTests.Test_FirstPortClash;
var
   a, b: Integer;
begin
   BeginTest('a port claimed twice is found, unless the claims may share');
   CheckFalse(FirstPortClash(['/dev/ttyUSB0', '/dev/ttyUSB1', ''],
                             ['', '', ''], a, b), 'distinct ports');
   CheckEquals(-1, a, 'no first');
   CheckEquals(-1, b, 'no second');

   CheckTrue(FirstPortClash(['/dev/ttyUSB0', '/dev/ttyUSB1', '/dev/ttyUSB0'],
                            ['', '', ''], a, b), 'CAT and WinKeyer on one node');
   CheckEquals(0, a, 'the first claim');
   CheckEquals(2, b, 'the second claim');

   (* THE KEYER CASE: both radios may nominate one keyer port. *)
   CheckFalse(FirstPortClash(['/dev/ttyUSB2', '/dev/ttyUSB2'],
                             ['keyer', 'keyer'], a, b), 'one keyer port, two radios');
   CheckTrue(FirstPortClash(['/dev/ttyUSB2', '/dev/ttyUSB2'],
                            ['keyer', ''], a, b), 'a keyer port and a CAT port');

   CheckFalse(FirstPortClash(['', ''], ['', ''], a, b), 'two unset ports');
   CheckFalse(FirstPortClash(['COM1'], ['', ''], a, b), 'mismatched arrays answer False');
end;

procedure TSerialLinkKindTests.Test_PortTableIsKeyedByName;
var
   table: TSerialPortTable;
   p1, p2, p3: TSerialPort;
begin
   BeginTest('the keyer port table is keyed by device name and owns its ports');
   table := TSerialPortTable.Create;
   try
      CheckTrue(table.Acquire('') = nil, 'no name, no port');
      CheckEquals(0, table.Count, 'and nothing added');

      p1 := table.Acquire('/dev/ttyUSB0');
      CheckTrue(p1 <> nil, 'a device node gets a port');
      CheckFalse(p1.IsOpen, 'Acquire does not open');
      p2 := table.Acquire('/dev/ttyUSB0');
      CheckTrue(p1 = p2, 'one name, one object -- two radios share it');
      CheckEquals(1, table.Count, 'one entry');

      p3 := table.Acquire('COM21');
      CheckTrue(p3 <> p1, 'a second name, a second object');
      CheckTrue(table.Find('COM21') = p3, 'found by name');
      CheckEquals(2, table.Count, 'two entries');

      table.Release(p1);
      CheckTrue(table.Find('/dev/ttyUSB0') = nil, 'released');
      CheckEquals(1, table.Count, 'one left');
      table.Release(p1);
      CheckEquals(1, table.Count, 'releasing what is not held does nothing');

      table.FreeAll;
      CheckEquals(0, table.Count, 'FreeAll frees every port, COM21 included');
   finally
      table.Free;
   end;
end;

procedure TSerialLinkKindTests.RunAllTests;
begin
   Test_UsesSerialLinkIsPortKindOfExhaustively;
   Test_HamLibNeverUsesTheBaseSerialLink;
   Test_SameDeviceName;
   Test_FirstPortClash;
   Test_PortTableIsKeyedByName;
end;

end.
