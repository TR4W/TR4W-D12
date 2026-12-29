unit uTestYCCCKeyerPort;
{$I ..\..\src\tr4w.inc}

(* THE YCCC KEYER'S TRANSLATION (uYCCCKeyerPort, issue 547): WinKeyer bytes in, the
  box's commands out, and back. NO BOX IS OPENED: the port's own seam is overridden, and
  the stand-in answers as NY4I's box, firmware 1.6, answered on 2026-12-25. *)

interface

uses
   SysUtils,
   uTR4WTestFramework,
   uSerialPort,
   VC,                 (* WindowNames, menu_windows_ycccbox *)
   uYCCCSO2R,          (* TYCCCStatus *)
   Graphics, uYCCCBoxForm, uHeadphoneLatch,
   uYCCCKeyerPort;

type
   (* Keeps what it is told, and answers the questions of an open. *)
   TStandInBox = class(TYCCCKeyerPort)
   public
      Told:      string;        (* '1119 1354 ' *)
      Config:    Byte;
      Switches:  Byte;
      Pot:       Byte;
      Radio:     integer;
      RefusedBy: integer;
      Present:   Boolean;
      function  TakeTold: string;
      function  Answers: string;      (* everything to be read, in hex *)
      procedure Says(const aCommand, aValue: Byte);
      procedure Write(const aBytes: array of Byte);
      procedure Text(const aText: AnsiString);
      function  IsPresent: Boolean; override;
   protected
      function  OpenTheBox(out aReason: string): Boolean; override;
      procedure CloseTheBox; override;
      procedure Tell(const aCommand, aValue: Byte); override;
      procedure TransmitOn(const aRadio: integer); override;
      function  TransmitsOn: integer; override;
      procedure PTT(const aOn: Boolean); override;
      procedure Refused(const aSwitchedTo: integer); override;
   end;

   TYCCCKeyerPortTests = class(TTestCase)
   private
      function OpenBox: TStandInBox;
   protected
      procedure Test_OpenAsksAndLeavesTheBoxAsItWas;
      procedure Test_HandshakeAsAWinKeyer;
      procedure Test_SettingsAreTranslatedAndWrittenOnlyWhenDifferent;
      procedure Test_TextGoesOneCharacterAheadAndIsEchoed;
      procedure Test_ASpeedInTheTextWaitsItsTurn;
      procedure Test_ClearStopsAndTheNextMessageIsWhole;
      procedure Test_ThePaddleCutsAMessageShort;
      procedure Test_ThePotReportsAndRulesOnlyWhenAsked;
      procedure Test_KeyPortChoosesTheRadio;
      procedure Test_TheTransmitSwitchRefusesAloud;
      procedure Test_ACharacterItDoesNotKnowIsPassedOver;
      procedure Test_BackspaceAndTune;
      procedure Test_TheStatusIsWhatTheBoxDoes;
      procedure Test_TheWindowSlot;
      procedure Test_TheHeadphonesAlone;
      procedure Test_TheWindowShowsBlend;
      procedure Test_LatchAndSplitStereo;
   public
      procedure RunAllTests; override;
   end;

implementation

{ TStandInBox }

function TStandInBox.OpenTheBox(out aReason: string): Boolean;
begin
   aReason := 'not plugged in';
   Result := Present;
end;

procedure TStandInBox.CloseTheBox;
begin
   Told := Told + 'closed ';
end;

procedure TStandInBox.Tell(const aCommand, aValue: Byte);
begin
   Told := Told + string(IntToHex(aCommand, 2)) + string(IntToHex(aValue, 2)) + ' ';
   if aCommand <> $00 then
      begin
      Exit;
      end;
   case aValue of
      $12: Heard($12, Config);
      $54: Heard($54, 0);
      $1B: Heard($1B, 128);
      $1C: Heard($1C, Pot);
      $1E: Heard($1E, 5);
      $1F: Heard($1F, 49);
      $32: Heard($32, Switches);
      $10: Heard($10, $10);
   end;
end;

procedure TStandInBox.TransmitOn(const aRadio: integer);
begin
   Radio := aRadio;
   Told := Told + 'TX' + string(IntToStr(aRadio)) + ' ';
end;

function TStandInBox.TransmitsOn: integer;
begin
   Result := Radio;
end;

procedure TStandInBox.PTT(const aOn: Boolean);
begin
   if aOn then
      begin
      Told := Told + 'PTT+ ';
      end
   else
      begin
      Told := Told + 'PTT- ';
      end;
end;

procedure TStandInBox.Refused(const aSwitchedTo: integer);
begin
   RefusedBy := aSwitchedTo;
end;

function TStandInBox.IsPresent: Boolean;
begin
   Result := IsOpen and Present;
end;

function TStandInBox.TakeTold: string;
begin
   Result := Trim(Told);
   Told := '';
end;

function TStandInBox.Answers: string;
var
   part: TBytes;
   one: Byte;
begin
   Result := '';
   ReadTimeoutMs := 1;
   repeat
      part := ReadBytes(16);
      for one in part do
         begin
         Result := Result + string(IntToHex(one, 2)) + ' ';
         end;
   until Length(part) = 0;
   Result := Trim(Result);
end;

procedure TStandInBox.Says(const aCommand, aValue: Byte);
begin
   Heard(aCommand, aValue);
end;

procedure TStandInBox.Write(const aBytes: array of Byte);
var
   bytes: TBytes;
   i: integer;
begin
   bytes := nil;
   SetLength(bytes, Length(aBytes));
   for i := 0 to High(aBytes) do
      begin
      bytes[i] := aBytes[i];
      end;
   WriteBytes(bytes);
end;

procedure TStandInBox.Text(const aText: AnsiString);
var
   i: integer;
begin
   for i := 1 to Length(aText) do
      begin
      Write([Ord(aText[i])]);
      end;
end;

{ TYCCCKeyerPortTests }

(* Open, on radio 1, at 20 WPM, with nothing left to read. *)
function TYCCCKeyerPortTests.OpenBox: TStandInBox;
begin
   Result := TStandInBox.Create('YCCC SO2R BOX');
   Result.Present := True;
   Result.Config := $80;
   Result.Pot := 25;
   Result.Radio := 1;
   Result.OpenRaw(1200, 8, 1, 0, False, True);
   Result.Write([$02, 20]);
   Result.Answers;
   Result.TakeTold;
end;

procedure TYCCCKeyerPortTests.Test_OpenAsksAndLeavesTheBoxAsItWas;
var
   box: TStandInBox;
   said: string;
begin
   BeginTest('Test_OpenAsksAndLeavesTheBoxAsItWas');
   box := TStandInBox.Create('YCCC SO2R BOX');
   try
      said := '';
      try
         box.OpenRaw(1200, 8, 1, 0);
      except
         on E: ESerialError do
            begin
            said := string(E.Message);
            end;
      end;
      CheckEquals('not plugged in', said, 'no box: the reason is said');
      CheckFalse(box.IsOpen, 'and nothing is open');

      box.Present := True;
      box.OpenRaw(1200, 8, 1, 0);
      CheckTrue(box.IsOpen and box.IsPresent, 'open');
      CheckEquals('0012 0054 001B 001C 001E 001F 0032 0010 1604', box.TakeTold,
                  'only questions, then the pot is made to report and not to rule');
      box.Close;
      CheckEquals('1E05 1F31 1608 closed', box.TakeTold, 'its own pot range, and its pot rules again');
      CheckFalse(box.IsOpen, 'closed');
   finally
      box.Free;
   end;
end;

procedure TYCCCKeyerPortTests.Test_HandshakeAsAWinKeyer;
var
   box: TStandInBox;
begin
   BeginTest('Test_HandshakeAsAWinKeyer');
   box := OpenBox;
   try
      box.Write([$13, $13, $13, $00, $04, $55]);
      CheckEquals('55', box.Answers, 'the echo test');
      box.Write([$00, $02]);
      CheckEquals('17', box.Answers, 'host open: version 23, so that no memory is asked for');
      box.Write([$00, $0A, $15]);
      CheckEquals('C0', box.Answers, 'WK1 mode says nothing; the status is idle');
      CheckEquals('', box.TakeTold, 'and the box heard nothing of it');
   finally
      box.Free;
   end;
end;

procedure TYCCCKeyerPortTests.Test_SettingsAreTranslatedAndWrittenOnlyWhenDifferent;
var
   box: TStandInBox;
   told: string;
begin
   BeginTest('Test_SettingsAreTranslatedAndWrittenOnlyWhenDifferent');
   box := OpenBox;
   try
      (* As wkOpen writes it: iambic B, no CT spacing, the pot rules, port 1 and PTT. *)
      box.Write([$0F, $84, 0, 7, $32, 0, 0, 10, 40, 0, 0, $12, $32, $32, $06, $FF]);
      told := box.TakeTold;
      CheckTrue(Pos('1290', told) = 1, 'seven dits between words; its PTT bit is kept: ' + told);
      CheckEquals(0, Pos('1B', told), 'weight 50 percent is 128, which it has: ' + told);
      CheckEquals(0, Pos('54', told), 'no autospace, as it has: ' + told);
      CheckTrue(Pos('1900 1A00 1E0A 1F32', told) > 0, 'PTT times, and the pot from 10 to 50: ' + told);
      CheckTrue(Pos('1119 1800', told) > 0, 'the speed is the pot''s: ' + told);
      CheckTrue(Pos('TX1', told) > 0, 'port 1: ' + told);

      box.Write([$0F, $84, 0, 7, $32, 0, 0, 10, 40, 0, 0, $12, $32, $32, $06, $FF]);
      told := box.TakeTold;
      CheckEquals(0, Pos('1290', told), 'the same again: its memory is not worn: ' + told);

      (* CT spacing, autospace, echo, swap, iambic A; weight 60; 20 and 30 ms; 15 ms
        compensation; 28 WPM; port 2. *)
      box.Write([$0F, $9F, 28, 7, 60, 2, 3, 10, 40, 0, 15, $12, $32, $32, $0A, $FF]);
      told := box.TakeTold;
      CheckTrue(Pos('12A8', told) = 1, 'iambic A, reversed, six dits, PTT kept: ' + told);
      CheckTrue(Pos('5401', told) > 0, 'autospace: ' + told);
      CheckTrue(Pos('1B99', told) > 0, 'weight 60 percent is 153: ' + told);
      CheckTrue(Pos('1914 1A1E', told) > 0, 'tens of milliseconds: ' + told);
      CheckTrue(Pos('500F 510F', told) > 0, 'compensation, both radios: ' + told);
      CheckTrue(Pos('111C 1800', told) > 0, '28 WPM: ' + told);
      CheckTrue(Pos('TX2', told) > 0, 'port 2: ' + told);
   finally
      box.Free;
   end;
end;

procedure TYCCCKeyerPortTests.Test_TextGoesOneCharacterAheadAndIsEchoed;
var
   box: TStandInBox;
begin
   BeginTest('Test_TextGoesOneCharacterAheadAndIsEchoed');
   box := OpenBox;
   try
      box.Text('TEST');
      CheckEquals('1354', box.TakeTold, 'one character, and the rest waits');
      CheckEquals('C4', box.Answers, 'busy');
      box.Says($13, $00);
      box.Says($1D, $54);
      CheckEquals('1345', box.TakeTold, 'it started the first: the next');
      CheckEquals('54', box.Answers, 'which is echoed');
      box.Says($13, $00);
      box.Says($17, $01);
      box.Says($1D, $45);
      box.Says($17, $01);
      box.Says($1D, $53);
      box.Says($17, $01);
      CheckEquals('1353 1354', box.TakeTold, 'and so on');
      box.Says($1D, $54);
      box.Says($17, $01);
      CheckEquals('45 53 54', box.Answers, 'busy until it says idle');
      box.Says($17, $02);
      CheckEquals('C0', box.Answers, 'idle');
      box.Says($17, $02);
      CheckEquals('', box.Answers, 'once');
   finally
      box.Free;
   end;
end;

procedure TYCCCKeyerPortTests.Test_ASpeedInTheTextWaitsItsTurn;
var
   box: TStandInBox;
begin
   BeginTest('Test_ASpeedInTheTextWaitsItsTurn');
   box := OpenBox;
   try
      box.Write([Ord('A'), $1C, 26, Ord('B'), $1C, 18, Ord('|'), Ord('C'), $18, 0]);
      CheckEquals('1341', box.TakeTold, 'the first character alone');
      box.Says($1D, $41);
      CheckEquals('1806 1342', box.TakeTold, 'six faster, then B');
      box.Says($1D, $42);
      CheckEquals('18FE 1343', box.TakeTold, 'two slower than 20, then C');
      box.Says($1D, $43);
      CheckEquals('PTT-', box.TakeTold, 'and the PTT after it');
      box.Write([$02, 30]);
      CheckEquals('111E 1800', box.TakeTold, 'a new speed ends the difference');
   finally
      box.Free;
   end;
end;

procedure TYCCCKeyerPortTests.Test_ClearStopsAndTheNextMessageIsWhole;
var
   box: TStandInBox;
begin
   BeginTest('Test_ClearStopsAndTheNextMessageIsWhole');
   box := OpenBox;
   try
      box.Write([$0A, $13, $13, $13, $0A]);
      CheckEquals('', box.TakeTold, 'nothing is sent: nothing to clear');
      box.Text('CQ CQ');
      box.Says($1D, $43);
      box.Answers;
      box.TakeTold;
      box.Write([$0A, $13, $13, $13, $0A]);
      CheckEquals('1500', box.TakeTold, 'one abort, and nothing more of the text');
      CheckEquals('C0', box.Answers, 'idle at once');

      box.Text('TU');
      CheckEquals('1354', box.TakeTold, 'the next message starts');
      (* The answers to the abort come only now, as the box sent them. *)
      box.Says($15, $01);
      box.Says($17, $02);
      CheckEquals('C4', box.Answers, 'its idle is not the end of the new message');
      box.Says($1D, $54);
      CheckEquals('1355', box.TakeTold, 'which goes on');
   finally
      box.Free;
   end;
end;

procedure TYCCCKeyerPortTests.Test_ThePaddleCutsAMessageShort;
var
   box: TStandInBox;
begin
   BeginTest('Test_ThePaddleCutsAMessageShort');
   box := OpenBox;
   try
      box.Text('CQ CQ');
      box.Says($1D, $43);
      box.Answers;
      box.TakeTold;
      box.Says($17, $04);
      CheckEquals('C6 C0', box.Answers, 'interrupted, and idle');
      CheckEquals('1500', box.TakeTold, 'the box is stopped at once, and the rest is forgotten');
      box.Says($15, $01);
      box.Says($17, $02);
      box.Says($17, $04);
      CheckEquals('', box.Answers, 'said once');
      CheckEquals('', box.TakeTold, 'and what the paddle sends is left alone');

      box.Text('CQ');
      box.Says($1D, $43);
      box.Answers;
      box.TakeTold;
      box.Says($15, $04);
      CheckEquals('C6 C0', box.Answers, 'the same when its transmitter was changed');
      CheckEquals('', box.TakeTold, 'where it stopped by itself');
   finally
      box.Free;
   end;
end;

procedure TYCCCKeyerPortTests.Test_ThePotReportsAndRulesOnlyWhenAsked;
var
   box: TStandInBox;
begin
   BeginTest('Test_ThePotReportsAndRulesOnlyWhenAsked');
   box := OpenBox;
   try
      box.Says($1C, 28);
      CheckEquals('92', box.Answers, '28 WPM is 18 above the minimum of 10');
      CheckEquals('', box.TakeTold, 'a fixed speed stays: uWinKey decides what a turned pot means');
      box.Write([$02, 0]);
      CheckEquals('111C 1800', box.TakeTold, 'the pot rules: the speed it stands at');
      box.Says($1C, 29);
      CheckEquals('111D 1800', box.TakeTold, 'and each one it is turned to');
      CheckEquals('93', box.Answers, 'which is reported too');
      box.Says($1C, 5);
      CheckEquals('80', box.Answers, 'below the minimum: the lowest step, never a status byte');
      box.Says($1C, 99);
      CheckEquals('BF', box.Answers, 'and the highest');
      box.Write([$07]);
      CheckEquals('BF', box.Answers, 'asked for');
   finally
      box.Free;
   end;
end;

procedure TYCCCKeyerPortTests.Test_KeyPortChoosesTheRadio;
var
   box: TStandInBox;
begin
   BeginTest('Test_KeyPortChoosesTheRadio');
   box := OpenBox;
   try
      box.Write([$09, $0B]);
      CheckEquals('TX2', box.TakeTold, 'port 2, and it has PTT with CW already');
      box.Write([$09, $06]);
      CheckEquals('TX1', box.TakeTold, 'port 1');
      box.Write([$09, $05]);
      CheckEquals('TX1', box.TakeTold, 'PTT again changes nothing');
   finally
      box.Free;
   end;

   box := TStandInBox.Create('YCCC SO2R BOX');
   try
      box.Present := True;
      box.Radio := 1;
      box.OpenRaw(1200, 8, 1, 0);
      box.TakeTold;
      box.Write([$09, $05]);
      CheckEquals('TX1 1280', box.TakeTold, 'a box without it is given PTT with CW');
      box.Write([$09, $04, $09, $05]);
      CheckEquals('TX1 TX1', box.TakeTold, 'and phone does not take it away and give it back');
   finally
      box.Free;
   end;
end;

procedure TYCCCKeyerPortTests.Test_TheTransmitSwitchRefusesAloud;
var
   box: TStandInBox;
begin
   BeginTest('Test_TheTransmitSwitchRefusesAloud');
   box := OpenBox;
   try
      box.Says($32, $02);
      box.Text('T');
      CheckEquals('', box.TakeTold, 'the switch says radio 2: nothing is sent');
      CheckEquals(2, box.RefusedBy, 'and it is said');
      CheckEquals('C4 C0', box.Answers, 'the message is over, and nothing waits for it');
      box.Says($32, $01);
      box.Text('T');
      CheckEquals('1354', box.TakeTold, 'the switch says the same radio: it goes');
      box.Says($1D, $54);
      box.Says($17, $01);
      box.Says($17, $02);
      box.Says($32, $00);
      box.Text('T');
      CheckEquals('1354', box.TakeTold, 'on AUTO it goes');
   finally
      box.Free;
   end;
end;

procedure TYCCCKeyerPortTests.Test_ACharacterItDoesNotKnowIsPassedOver;
var
   box: TStandInBox;
begin
   BeginTest('Test_ACharacterItDoesNotKnowIsPassedOver');
   box := OpenBox;
   try
      box.Text('~A');
      box.TakeTold;
      box.Says($13, $01);
      CheckEquals('1341', box.TakeTold, 'the next one');
      box.Says($13, $02);
      box.Says($1D, $20);
      CheckEquals('1341', box.TakeTold, 'not taken, and given again when it has room');
      box.Says($1D, $41);
      box.Says($17, $01);
      box.Says($17, $02);
      CheckEquals('C4 20 41 C0', box.Answers, 'and it ends');
   finally
      box.Free;
   end;
end;

procedure TYCCCKeyerPortTests.Test_BackspaceAndTune;
var
   box: TStandInBox;
begin
   BeginTest('Test_BackspaceAndTune');
   box := OpenBox;
   try
      box.Text('ABC');
      box.TakeTold;
      box.Write([$08]);
      CheckEquals('', box.TakeTold, 'C had not gone to the box');
      box.Write([$08]);
      box.Write([$08]);
      CheckEquals('1400', box.TakeTold, 'A had: taken back from it');
      box.Says($14, $00);
      CheckEquals('C4 C0', box.Answers, 'nothing is left of the message');

      box.Write([$0B, $01]);
      CheckEquals('1606', box.TakeTold, 'key down');
      box.Says($16, $06);
      CheckEquals('C4', box.Answers, 'busy');
      box.Says($16, $05);
      CheckEquals('C0', box.Answers, 'the box ended it after 30 seconds');
      box.Write([$0B, $01, $0B, $00]);
      CheckEquals('1606 1605', box.TakeTold, 'key down and up');
   finally
      box.Free;
   end;
end;

(* The bytes are the ones the box sent on 2026-12-28 as its switches were turned. *)
procedure TYCCCKeyerPortTests.Test_TheStatusIsWhatTheBoxDoes;
var
   status: TYCCCStatus;

   procedure Check(const aState, aSwitches: Byte; const aExpected: string);
   var
      got: string;
   begin
      status.ReadBytes(aState, aSwitches, 0, 0);
      got := UnicodeFormat('T%d R%d', [status.TxRadio, status.RxRadio]);
      if status.Stereo then
         begin
         got := got + ' both';
         end;
      CheckEquals(aExpected, got, UnicodeFormat('state %d, switches %d',
                                                [Integer(aState), Integer(aSwitches)]));
   end;

begin
   BeginTest('Test_TheStatusIsWhatTheBoxDoes');
   status := TYCCCStatus.Create;
   try
      Check($00, $00, 'T1 R1');
      Check($03, $00, 'T2 R2');
      Check($02, $00, 'T1 R2');
      Check($04, $00, 'T1 R1 both');
      Check($00, $02, 'T2 R1');
      Check($00, $0A, 'T2 R2');
      Check($03, $05, 'T1 R1');
      Check($04, $08, 'T1 R2');      (* a switch off AUTO ends the stereo *)
   finally
      status.Free;
   end;
end;

(* The menu id is the Windows-menu rule, and the name the saved-position key. *)
procedure TYCCCKeyerPortTests.Test_TheWindowSlot;
begin
   BeginTest('Test_TheWindowSlot');
   CheckEquals(10199 + Ord(tw_YCCCBOXWINDOW_INDEX), menu_windows_ycccbox, 'menu id');
   CheckEquals('YCCCBox', WindowNames[tw_YCCCBOXWINDOW_INDEX], 'saved-position key');
   CheckTrue(tw_YCCCBOXWINDOW_INDEX <= LastManagedWindow, 'restored and saved');
end;

(* The configuration byte also says how the PTT switch and the microphone relays work,
  which TR4W leaves alone. *)
procedure TYCCCKeyerPortTests.Test_TheHeadphonesAlone;
var
   status: TYCCCStatus;
begin
   BeginTest('Test_TheHeadphonesAlone');
   CheckEquals($72, YCCCConfigWith($78, yhSpatial, False), 'spatial, blend off');
   CheckEquals($78, YCCCConfigWith($71, yhNormal, True), 'normal, blend on');
   CheckEquals($01, YCCCConfigWith($00, yhSymmetric, False), 'symmetric');
   status := TYCCCStatus.Create;
   try
      status.ReadBytes($04, $00, $0A, 128);
      CheckTrue(status.Headphones = yhSpatial, 'the mode');
      CheckTrue(status.Blend, 'the blend');
      CheckEquals(128, status.BlendAmount, 'and how much');
      CheckTrue(status.Stereo, 'stereo');
      status.ReadBytes($04, $00, $01, 0);
      CheckFalse(status.Stereo, 'symmetric has no stereo');
   finally
      status.Free;
   end;
end;

(* Striped only while blend does something, and solid again after. *)
procedure TYCCCKeyerPortTests.Test_TheWindowShowsBlend;
var
   form: TfrmYCCCBox;
   status: TYCCCStatus;
begin
   BeginTest('Test_TheWindowShowsBlend');
   form := TfrmYCCCBox.Create(nil);
   status := TYCCCStatus.Create;
   try
      status.Link := ylConnected;
      status.HeadphonesKnown := True;
      status.ReadBytes($00, $00, $08, 128);
      form.ShowStatus(status);
      CheckTrue(form.shpRx1.Brush.Bitmap = nil, 'one radio: solid');
      CheckEquals('Headphones: Normal, blend 128 (only with Both)', string(form.lblHeadphones.Caption), 'one radio');
      status.ReadBytes($04, $00, $08, 128);
      form.ShowStatus(status);
      form.ShowStatus(status);
      CheckTrue(form.shpRx1.Brush.Bitmap <> nil, 'both: striped, and still at the next refresh');
      CheckEquals('Headphones: Normal, blend 128', string(form.lblHeadphones.Caption), 'both');
      status.ReadBytes($04, $00, $01, 128);
      form.ShowStatus(status);
      CheckTrue(form.shpRx1.Brush.Bitmap = nil, 'blend off: solid again');
      CheckTrue(form.shpRx1.Brush.Color = clLime, 'and green');
      CheckEquals('Headphones: Symmetric', string(form.lblHeadphones.Caption), 'symmetric');
      CheckFalse(form.btnBoth.Enabled, 'which has no stereo');
      status.Latch := True;
      status.SplitStereo := True;
      form.ShowStatus(status);
      CheckEquals('Headphones: Symmetric' + LineEnding + 'On: Latch', string(form.lblHeadphones.Caption), 'latch');
      status.ReadBytes($00, $00, $00, 128);
      form.ShowStatus(status);
      CheckEquals('Headphones: Normal' + LineEnding + 'On: Latch, Split Stereo', string(form.lblHeadphones.Caption), 'both rules');

      CheckEquals('TX: radio 1', string(form.lblTxRadio.Caption), 'TX on AUTO');
      CheckEquals('RX: radio 1', string(form.lblRxRadio.Caption), 'RX on AUTO');
      CheckFalse(form.lblInhibit.Visible, 'nothing in the way');
      status.ReadBytes($00, $0A, $00, 128);
      status.Inhibited := YCCCSwitchRefuses(status.TxSwitch, 1);
      form.ShowStatus(status);
      CheckEquals('TX: radio 2 * (switch on the box)', string(form.lblTxRadio.Caption), 'TX switch on 2');
      CheckEquals('RX: radio 2 * (switch on the box)', string(form.lblRxRadio.Caption), 'RX switch on 2');
      CheckTrue(form.lblInhibit.Visible, 'and TR4W is on 1');
      CheckFalse(YCCCSwitchRefuses(2, 2), 'the same radio');
      CheckFalse(YCCCSwitchRefuses(0, 2), 'AUTO');
   finally
      status.Free;
      form.Free;
   end;
end;

(* The bits: $01 transmit on 2, $02 hear 2, $04 hear both, $08 PTT. *)
procedure TYCCCKeyerPortTests.Test_LatchAndSplitStereo;
begin
   BeginTest('Test_LatchAndSplitStereo');
   CheckEquals($08, YCCCStateToSend($08, 1, False, False), 'neither: as asked for');
   CheckEquals($0A, YCCCStateToSend($08, 1, True, False),  'latch: sends on 1, hears 2, PTT as it was');
   CheckEquals($01, YCCCStateToSend($03, 2, True, False),  'latch: sends on 2, hears 1');
   CheckEquals($02, YCCCStateToSend($04, 1, True, False),  'latch: from both to one');
   CheckEquals($04, YCCCStateToSend($04, 0, True, False),  'latch: not sending');
   CheckEquals($00, YCCCStateToSend($00, 2, True, False),  'latch: a message on the inactive radio');
   CheckEquals($00, YCCCStateToSend($00, 0, False, True),  'split: the same radio');
   CheckEquals($06, YCCCStateToSend($02, 0, False, True),  'split: transmit 1, hear 2');
   CheckEquals($05, YCCCStateToSend($01, 0, False, True),  'split: transmit 2, hear 1');
   CheckEquals($04, YCCCStateToSend($00, 2, False, True),  'split: a message on the inactive radio');
   CheckEquals($06, YCCCStateToSend($00, 1, True, True),   'both: hears both while it sends');
   CheckEquals($00, YCCCStateToSend($00, 0, True, True),   'both: and one when it does not');

   CheckFalse(MessageIsOver(False, 10), 'not begun yet');
   CheckTrue(MessageIsOver(False, 1000), 'never begun');
   CheckTrue(MessageIsOver(True, 50), 'a keyer says when it is done');
end;

procedure TYCCCKeyerPortTests.RunAllTests;
begin
   Test_OpenAsksAndLeavesTheBoxAsItWas;
   Test_HandshakeAsAWinKeyer;
   Test_SettingsAreTranslatedAndWrittenOnlyWhenDifferent;
   Test_TextGoesOneCharacterAheadAndIsEchoed;
   Test_ASpeedInTheTextWaitsItsTurn;
   Test_ClearStopsAndTheNextMessageIsWhole;
   Test_ThePaddleCutsAMessageShort;
   Test_ThePotReportsAndRulesOnlyWhenAsked;
   Test_KeyPortChoosesTheRadio;
   Test_TheTransmitSwitchRefusesAloud;
   Test_ACharacterItDoesNotKnowIsPassedOver;
   Test_BackspaceAndTune;
   Test_TheStatusIsWhatTheBoxDoes;
   Test_TheWindowSlot;
   Test_TheHeadphonesAlone;
   Test_TheWindowShowsBlend;
   Test_LatchAndSplitStereo;
end;

end.
