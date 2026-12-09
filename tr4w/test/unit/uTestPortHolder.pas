unit uTestPortHolder;
{$I ..\..\src\tr4w.inc}

(*
  WHO INSIDE TR4W HOLDS A PORT -- issue #434.

  FirstPortHolder is the decision and is pinned with synthetic claims.
  PortHolderDescription gathers from the live objects; no port is OPENED
  here, so the gatherer is pinned only on the case that matters most: a
  CLOSED object under the asked name -- exactly what a failed keyer open
  leaves in KeyerPortTable -- holds nothing, and must not make a keyer
  failure blame itself.
*)

interface

uses
   SysUtils, uTR4WTestFramework;

type
   TPortHolderTests = class(TTestCase)
   protected
      procedure Test_TheFirstMatchingHolderIsNamed;
      procedure Test_NoMatchAndNoNameAnswerNothing;
      procedure Test_AClosedKeyerPortHoldsNothing;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   uPortHolder,
   uSerialPort,
   uFactoryRadioBase,
   LogRadio,
   LogK1EA;

procedure TPortHolderTests.Test_TheFirstMatchingHolderIsNamed;
begin
   BeginTest('the first claim on the same device names the holder');
   CheckEquals('Radio 1''s CAT port (FT-991)',
               FirstPortHolder('COM7',
                               ['COM3', 'COM7', 'COM7'],
                               ['the WinKeyer port', 'Radio 1''s CAT port (FT-991)',
                                'Radio 2''s CPU keyer port']),
               'COM7: the first claim on it, the CAT port');
   CheckEquals('the WinKeyer port',
               FirstPortHolder('/dev/ttyUSB0',
                               ['/dev/ttyUSB1', '/dev/ttyUSB0'],
                               ['a CPU keyer port', 'the WinKeyer port']),
               'a device node is matched by name');
   {$IFDEF WINDOWS}
   (* Windows names compare without case, as the OS does. *)
   CheckEquals('the WinKeyer port',
               FirstPortHolder('com3', ['COM3'], ['the WinKeyer port']),
               'COM3 and com3 are one port on Windows');
   {$ENDIF}
end;

procedure TPortHolderTests.Test_NoMatchAndNoNameAnswerNothing;
begin
   BeginTest('no claim on the port, or no port, answers nothing');
   CheckEquals('', FirstPortHolder('COM9', ['COM3', 'COM7'], ['a', 'b']),
               'nobody holds COM9');
   CheckEquals('', FirstPortHolder('', ['', 'COM7'], ['a', 'b']),
               'an empty name is no port, and an empty claim is no claim');
   CheckEquals('', FirstPortHolder('COM7', ['COM3', 'COM7'], ['a']),
               'a name with no holder beside it is not searched');
end;

procedure TPortHolderTests.Test_AClosedKeyerPortHoldsNothing;
var
   savedFactory1, savedFactory2: TFactoryRadioBase;
   savedKeyer1, savedKeyer2: TSerialPort;
   port: TSerialPort;
begin
   BeginTest('a closed keyer port under the asked name holds nothing');
   savedFactory1 := Radio1.tFactoryObject;
   savedFactory2 := Radio2.tFactoryObject;
   savedKeyer1 := Radio1.tKeyerSerialPort;
   savedKeyer2 := Radio2.tKeyerSerialPort;
   port := nil;
   try
      Radio1.tFactoryObject := nil;
      Radio2.tFactoryObject := nil;
      (* What a failed OpenKeyerPortFor leaves behind: the table's object for
        the name, created closed, referenced by the radio. Nothing opens it. *)
      port := KeyerPortTable.Acquire('COM97');
      Radio1.tKeyerSerialPort := port;
      CheckFalse(port.IsOpen, 'the synthetic port is closed');
      CheckEquals('', PortHolderDescription('COM97'),
                  'its own closed object is not a holder');
      CheckEquals('', PortHolderDescription(''), 'no name, no holder');
   finally
      Radio1.tKeyerSerialPort := savedKeyer1;
      Radio2.tKeyerSerialPort := savedKeyer2;
      if port <> nil then
         begin
         KeyerPortTable.Release(port);
         end;
      Radio1.tFactoryObject := savedFactory1;
      Radio2.tFactoryObject := savedFactory2;
   end;
end;

procedure TPortHolderTests.RunAllTests;
begin
   Test_TheFirstMatchingHolderIsNamed;
   Test_NoMatchAndNoNameAnswerNothing;
   Test_AClosedKeyerPortHoldsNothing;
end;

end.
