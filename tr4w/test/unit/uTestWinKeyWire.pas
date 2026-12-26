unit uTestWinKeyWire;
{$I ..\..\src\tr4w.inc}

(*
  THE BYTES TR4W PUTS ON A WINKEYER'S SERIAL LINE, PINNED WITHOUT A KEYER.

  Written for P12 (docs/POINTER_AUDIT.md, 2026-10-18) BEFORE wkWriteRaw and
  wkSendAdminCommand lost their untyped buffers, and green against them:

    the LOAD DEFAULTS value list   wkOpen sends it as one 16-byte write. It
                                   used to go out as the record's memory image
                                   -- so its order WAS its field order, and a
                                   reordered or widened field would have keyed
                                   the wrong speed, weight or pin set with
                                   nothing to say so
    the admin commands             two raw bytes each, $00 + sub-command.
                                   These went out as 00 00 (CALIBRATE) under
                                   Delphi 12 when they were character literals;
                                   see the note on the constants in uWinKey

  Nothing here opens a port. What reaches the device past these bytes is the
  serial transport's job, and the bench's.
*)

interface

uses
   SysUtils, uTR4WTestFramework;

type
   TWinKeyWireTests = class(TTestCase)
   protected
      procedure Test_ValueListIsSixteenBytesInFieldOrder;
      procedure Test_AdminCommandsAreTheirTwoBytes;
      procedure Test_PinConfigurationNamesTheKeyPort;
      procedure Test_ThePotRangeFitsItsByte;
      procedure Test_TheKeyersOwnSidetoneIsReadFromItsMemory;
      procedure Test_TheKeyersOwnNumbersAreReadFromItsMemory;
      procedure Test_AnAnswerIsFoundBehindThePotAndTheStatus;
      procedure Test_AnUnchosenSidetoneIsNotStated;
      procedure Test_AReadSidetoneBelongsToItsPort;
      procedure Test_TheKeyedRadioIsMarkedNotTheActiveOne;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   VC,           (* PTT_ON *)
   uSerialPort,
   LogRadio,
   uKeyerConfigStore,    (* TKeyerDefinition *)
   uKeyerConfigApply,
   uWinKey;

(* WHAT wkOpen WRITES FOR A VALUE LIST. Before P12 this read the record's
  memory image, which is what wkOpen sent then; it now asks the encoder wkOpen
  sends from. The expected bytes below did not change. *)
function ValueListWireBytes(const aList: TwkValueList): TBytes;
var
   wire: TwkValueListWire;
   i: integer;
begin
   wire := wkValueListBytes(aList);
   SetLength(Result, Length(wire));
   for i := 0 to High(wire) do
      begin
      Result[i] := wire[i];
      end;
end;

procedure TWinKeyWireTests.Test_ValueListIsSixteenBytesInFieldOrder;
var
   list: TwkValueList;
   wire: TBytes;
   i: integer;
begin
   BeginTest('Test_ValueListIsSixteenBytesInFieldOrder');
   (* Every field a different value, so a swapped pair cannot pass. The order
     is the WinKeyer 2 datasheet's LOAD DEFAULTS order, which is the record's. *)
   list.vlCommandCode       := 1;
   list.vlModeRegister      := 2;
   list.vlSpeedinWPM        := 3;
   list.vlSidetoneFrequency := TWKSidetoneFrequency(4);
   list.vlWeight            := 5;
   list.vlLeadInTime        := 6;
   list.vlTailTime          := 7;
   list.vlMinWPM            := 8;
   list.vlWPMRange          := 9;
   list.vl1stExtension      := 10;
   list.vlKeyCompensation   := 11;
   list.vlFarnsworthWPM     := 12;
   list.vlPaddleSWPoint     := 13;
   list.vlDitDahRatio       := 14;
   list.vlPinConfiguration  := 15;
   list.vlDontcare          := 16;

   wire := ValueListWireBytes(list);
   CheckEquals(16, Length(wire), 'the value list is sixteen bytes on the wire');
   for i := 0 to 15 do
      begin
      CheckEquals(i + 1, wire[i], Format('byte %d', [i]));
      end;
end;

procedure TWinKeyWireTests.Test_AdminCommandsAreTheirTwoBytes;
   procedure CheckCommand(const aCommand: array of Byte; const aSub: Byte;
                          const aName: string);
   begin
      CheckEquals(2, Length(aCommand), aName + ' is two bytes');
      CheckEquals(0, aCommand[0], aName + ' starts with the admin prefix $00');
      CheckEquals(aSub, aCommand[1], aName + ' sub-command');
   end;
begin
   BeginTest('Test_AdminCommandsAreTheirTwoBytes');
   CheckCommand(wkCALIBRATE,  $00, 'CALIBRATE');
   CheckCommand(wkRESET,      $01, 'RESET');
   CheckCommand(wkHOSTOPEN,   $02, 'HOST OPEN');
   CheckCommand(wkHOSTCLOSE,  $03, 'HOST CLOSE');
   CheckCommand(wkECHOTEST,   $04, 'ECHO TEST');
   CheckCommand(wkGETVALUES,  $07, 'GET VALUES');
   CheckCommand(wkSETWK1MODE, $0A, 'SET WK1 MODE');
   CheckCommand(wkSETWK2MODE, $0B, 'SET WK2 MODE');
end;

procedure TWinKeyWireTests.Test_PinConfigurationNamesTheKeyPort;
begin
   BeginTest('Test_PinConfigurationNamesTheKeyPort');
   CheckEquals($04, wkPinConfigurationByte(1, False, False), 'port 1');
   CheckEquals($08, wkPinConfigurationByte(2, False, False), 'port 2');
   CheckEquals($05, wkPinConfigurationByte(1, True, False), 'port 1 with PTT');
   CheckEquals($0B, wkPinConfigurationByte(2, True, True), 'port 2, PTT and sidetone');
   CheckEquals(1, WinKeySettings.wksRadio1KeyPort, 'before any profile, radio 1 is port 1');
   CheckEquals(2, WinKeySettings.wksRadio2KeyPort, 'and radio 2 port 2');
end;

(* Byte 2 is 62500 / Hz, the second user's 16 bytes on, chosen by bit 7 of byte
  14 (see uWinKey.wkSidetoneFromMemory). *)
procedure TWinKeyWireTests.Test_TheKeyersOwnSidetoneIsReadFromItsMemory;
const
   WRONG_SIZES: array[0..7] of integer = (287, 289, 257, 255, 128, 33, 32, 31);
var
   memory: TBytes;
   f: TWKSidetoneFrequency;
   cut: integer;

   function Read(const aFirst, aSecond: Byte; const aSecondInUse: boolean): string;
   begin
      memory[2] := aFirst;
      memory[16 + 2] := aSecond;
      memory[14] := $05;
      if aSecondInUse then
         begin
         memory[14] := $85;
         end;
      Result := '';
      if wkSidetoneFromMemory(memory, f) then
         begin
         Result := SidetoneFrequencySA[f];
         end;
   end;

begin
   BeginTest('Test_TheKeyersOwnSidetoneIsReadFromItsMemory');
   memory := nil;
   SetLength(memory, 288);
   CheckEquals('800', Read(78, 125, False), '801 Hz');
   CheckEquals('500', Read(78, 125, True), 'the second user is in use');
   CheckEquals('4000', Read(15, 0, False), 'the highest');
   CheckEquals('400', Read(165, 0, False), '378 Hz, the lowest');
   CheckEquals('571', Read(104, 0, False), '600 Hz: the nearest');
   CheckEquals('666', Read(94, 0, False), '664 Hz');
   CheckEquals('', Read(0, 78, False), 'no sidetone there');
   CheckEquals('', Read($FF, 78, False), 'an empty memory');
   CheckEquals('', Read(5, 78, False), 'a WinKeyer 2 number is not one of these');
   (* A DUMP CUT SHORT IS NO DUMP, however good its first bytes look: a wrong
     value would be sent to the keyer. 256 is K1EL's datasheet, 288 what a keyer
     of firmware 31 sends. *)
   CheckEquals('800', Read(78, 78, False), 'whole');
   for cut in WRONG_SIZES do
      begin
      SetLength(memory, cut);
      CheckFalse(wkSidetoneFromMemory(memory, f), Format('%d bytes', [cut]));
      end;
   SetLength(memory, 256);
   CheckTrue(wkSidetoneFromMemory(memory, f), 'the datasheet''s 256');
   CheckFalse(wkSidetoneFromMemory([], f), 'none');
   CheckFalse(wkOwnSidetone('COM20', f), 'no keyer was read here');
   CheckFalse(wkOwnSidetone('', f), 'nor one with no port');
end;

(* NY4I, 2026-12-25: a blank number is the keyer's own. *)
procedure TWinKeyWireTests.Test_TheKeyersOwnNumbersAreReadFromItsMemory;
const
   USER: array[0..15] of Byte = (0, 0, 78, 55, 2, 3, 10, 40, 4, 5, 18, 45, 52, 6, 0, 0);
var
   memory: TBytes;
   t: TwkTimings;
   i: integer;
begin
   BeginTest('Test_TheKeyersOwnNumbersAreReadFromItsMemory');
   memory := nil;
   SetLength(memory, 288);
   for i := 0 to High(USER) do
      begin
      memory[i] := USER[i];
      memory[16 + i] := USER[i];
      end;
   CheckTrue(wkTimingsFromMemory(memory, t), 'read');
   CheckEquals('55 2 3 4 5 45 52', Format('%d %d %d %d %d %d %d',
      [Integer(t[wtWeight]), Integer(t[wtLeadIn]), Integer(t[wtTail]), Integer(t[wtFirstExtension]),
       Integer(t[wtCompensation]), Integer(t[wtSwitchpoint]), Integer(t[wtRatio])]), 'each from its place');

   memory[16 + 3] := 60;
   memory[14] := $80;
   CheckTrue(wkTimingsFromMemory(memory, t) and (t[wtWeight] = 60), 'the second user is in use');

   memory[16 + 12] := 0;
   CheckFalse(wkTimingsFromMemory(memory, t), 'a ratio no keyer can have: none is believed');
   CheckEquals(50, t[wtWeight], 'and the standard ones are given');
   SetLength(memory, 100);
   CheckFalse(wkTimingsFromMemory(memory, t), 'a dump cut short');

   try
      wkRememberOwn('COM20', stf666, False, WK_STANDARD_TIMINGS);
      CheckFalse(wkOwnTimings('COM20', t), 'a sidetone alone');
      t[wtLeadIn] := 9;
      wkRememberOwn('COM20', stf666, True, t);
      CheckTrue(wkOwnTimings('COM20', t) and (t[wtLeadIn] = 9), 'of the port that was read');
      CheckFalse(wkOwnTimings('COM21', t), 'and no other');
      CheckEquals(0, t[wtLeadIn], 'which gets the standard ones');
   finally
      wkForgetOwn;
   end;
end;

(* What was read is one value with its port, and a read that failed is no answer:
  the next open asks again. *)
procedure TWinKeyWireTests.Test_AReadSidetoneBelongsToItsPort;
var
   f: TWKSidetoneFrequency;
begin
   BeginTest('Test_AReadSidetoneBelongsToItsPort');
   try
      wkForgetOwn;
      CheckFalse(wkOwnSidetone('COM20', f), 'not read: the next open reads it');
      wkRememberOwn('COM20', stf666, False, WK_STANDARD_TIMINGS);
      CheckTrue(wkOwnSidetone('COM20', f), 'read');
      CheckEquals(Ord(stf666), Ord(f), 'its value');
      CheckFalse(wkOwnSidetone('COM21', f), 'another keyer is another matter');
      (* The editor's test may read one keyer while TR4W opens another. *)
      wkRememberOwn('COM21', stf500, False, WK_STANDARD_TIMINGS);
      CheckTrue(wkOwnSidetone('COM20', f) and (f = stf666), 'which takes nothing from the first');
      CheckTrue(wkOwnSidetone('COM21', f), 'is known');
      CheckEquals(Ord(stf500), Ord(f), 'with its own value');
      CheckEquals('500', OwnSidetoneSpelling('COM21'), 'as Preferences shows it');
   finally
      wkForgetOwn;
   end;
end;

type
   (* What a keyer sends, one byte at a time, and then nothing. Never opened. *)
   TFedPort = class(TSerialPort)
   public
      Bytes: TBytes;
      function ReadBytes(MaxLen: Integer): TBytes; override;
   end;

function TFedPort.ReadBytes(MaxLen: Integer): TBytes;
begin
   Result := Copy(Bytes, 0, 1);
   Delete(Bytes, 0, 1);
end;

(* NY4I's bench, 2026-12-24: the keyer was opened again as its settings were
  saved and activated, its pot byte $94 came before the echo, and a good keyer
  was refused. *)
procedure TWinKeyWireTests.Test_AnAnswerIsFoundBehindThePotAndTheStatus;
var
   answer: Byte;
   port: TSerialPort;

   function Fed(const aBytes: array of Byte): boolean;
   var
      keyer: TFedPort;
      i: integer;
   begin
      keyer := TFedPort.Create('COM249');
      try
         SetLength(keyer.Bytes, Length(aBytes));
         for i := 0 to High(aBytes) do
            begin
            keyer.Bytes[i] := aBytes[i];
            end;
         Result := wkReadAnswer(keyer, answer);
      finally
         keyer.Free;
      end;
   end;

begin
   BeginTest('Test_AnAnswerIsFoundBehindThePotAndTheStatus');
   CheckTrue(Fed([$55]), 'the echo alone');
   CheckEquals($55, answer, 'is the echo');
   CheckTrue(Fed([$94, $55]), 'behind the pot byte');
   CheckEquals($55, answer, 'the echo, not the pot');
   CheckTrue(Fed([$C0, $94, $BF, $FF, 31]), 'the version behind status and pot');
   CheckEquals(31, answer, 'is the version');
   CheckTrue(Fed([$12]), 'another device answers something else');
   CheckEquals($12, answer, 'and that is still what the open is given');
   CheckFalse(Fed([$94]), 'only the pot: no answer');
   CheckFalse(Fed([]), 'nothing: no answer');

   port := TSerialPort.Create('COM249');
   try
      CheckFalse(port.IsPresent, 'a port that is not open is not there');
   finally
      port.Free;
   end;
end;

procedure TWinKeyWireTests.Test_AnUnchosenSidetoneIsNotStated;
var
   saved: TWinKeySettings;
   keyer: TKeyerDefinition;
   err: string;
begin
   BeginTest('Test_AnUnchosenSidetoneIsNotStated');
   saved := WinKeySettings;
   keyer := TKeyerDefinition.Create;
   try
      CheckEquals('', keyer.WKSidetoneFrequency, 'a new keyer has none');
      CheckTrue(ApplyKeyerToWinKey(keyer, err), err);
      CheckFalse(WinKeySettings.wksSidetoneStated, 'so the keyer''s own is asked for');
      keyer.WKSidetoneFrequency := '571';
      CheckTrue(ApplyKeyerToWinKey(keyer, err), err);
      CheckTrue(WinKeySettings.wksSidetoneStated, 'chosen');
      CheckEquals(Ord(stf571), Ord(WinKeySettings.wksValueList.vlSidetoneFrequency), 'and used');
      CheckEquals('', OwnSidetoneSpelling('COM20'), 'not read from any keyer');
   finally
      keyer.Free;
      WinKeySettings := saved;
   end;
end;

(* A message on the inactive radio marked the active one as transmitting. *)
procedure TWinKeyWireTests.Test_TheKeyedRadioIsMarkedNotTheActiveOne;
var
   other: RadioPtr;
   saved: array[1..2] of PTTStatusType;
begin
   BeginTest('Test_TheKeyedRadioIsMarkedNotTheActiveOne');
   other := @Radio2;
   if ActiveRadioPtr = @Radio2 then
      begin
      other := @Radio1;
      end;
   saved[1] := ActiveRadioPtr^.tPTTStatus;
   saved[2] := other^.tPTTStatus;
   try
      ActiveRadioPtr^.tPTTStatus := PTT_OFF;
      other^.tPTTStatus := PTT_OFF;
      wkMarkBusyRadio(True, other);
      CheckTrue(other^.tPTTStatus = PTT_ON, 'the radio being keyed');
      CheckTrue(ActiveRadioPtr^.tPTTStatus = PTT_OFF, 'and not the active one');

      wkMarkBusyRadio(True, ActiveRadioPtr);
      CheckTrue(ActiveRadioPtr^.tPTTStatus = PTT_OFF, 'still busy: nothing moves');
      wkMarkBusyRadio(False, ActiveRadioPtr);
      CheckTrue(other^.tPTTStatus = PTT_OFF, 'the same radio is unmarked at the end');

      ActiveRadioPtr^.tPTTStatus := PTT_ON;
      wkMarkBusyRadio(False, ActiveRadioPtr);
      CheckTrue(ActiveRadioPtr^.tPTTStatus = PTT_ON,
                'an idle WinKeyer leaves another keyer''s transmission alone');
   finally
      ActiveRadioPtr^.tPTTStatus := saved[1];
      other^.tPTTStatus := saved[2];
   end;
end;

(* Six bits carry the pot, and the keyer must be told the range TR4W reads it by. *)
procedure TWinKeyWireTests.Test_ThePotRangeFitsItsByte;
begin
   BeginTest('Test_ThePotRangeFitsItsByte');
   CheckEquals(wkMINWPM, WinKeySettings.wksValueList.vlMinWPM, 'the minimum');
   CheckEquals(wkWPMRANGE, WinKeySettings.wksValueList.vlWPMRange, 'the range');
   CheckTrue(WinKeySettings.wksValueList.vlWPMRange <= 63, 'and it fits');
end;

procedure TWinKeyWireTests.RunAllTests;
begin
   Test_ThePotRangeFitsItsByte;
   Test_TheKeyersOwnSidetoneIsReadFromItsMemory;
   Test_TheKeyersOwnNumbersAreReadFromItsMemory;
   Test_AnAnswerIsFoundBehindThePotAndTheStatus;
   Test_AnUnchosenSidetoneIsNotStated;
   Test_AReadSidetoneBelongsToItsPort;
   Test_TheKeyedRadioIsMarkedNotTheActiveOne;
   Test_PinConfigurationNamesTheKeyPort;
   Test_ValueListIsSixteenBytesInFieldOrder;
   Test_AdminCommandsAreTheirTwoBytes;
end;

end.
