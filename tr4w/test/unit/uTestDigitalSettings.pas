(*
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
 *)
(* ISSUE 460, STAGE 3: the digital options in the expander, and the engine
  selector.

  THE SERIAL NUMBER: in Digital mode Settings.Digital decides cut numbers and
  the pad character; in CW (and Phone) Settings.Cw does, unchanged.  The
  Digital defaults EQUAL the CW defaults (cut numbers off, '0'), so a test at
  defaults would pass whether or not the mode is consulted.  Each case below
  therefore sets the two groups DIFFERENTLY and asks both modes.

  THE SELECTOR: FLDIGI answers the engine the selector makes and owns (here a
  stub, through FldigiEngineMaker), anything else the MMTTY engine. *)
unit uTestDigitalSettings;
{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TDigitalSettingsTests = class(TTestCase)
   protected
      procedure Test_DigitalUsesTheDigitalOptions;
      procedure Test_CWIsUnchangedByTheDigitalOptions;
      procedure Test_TheSelectorPicksTheEngineByName;
      procedure Test_AChangedHostOrPortIsAnnounced;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils,
   VC,                    (* ModeType: CW, Digital, Phone *)
   uSettingsModel,
   uDigitalEngine,
   uDigitalEngineSelect,
   LogSend;               (* SerialNumberText *)

type
   TStubEngine = class(TDigitalEngine)
   public
      Sent: string;
      procedure SendText(const aText: AnsiString); override;
      procedure Abort; override;
      function IsBusy: boolean; override;
      function Name: string; override;
   end;

procedure TStubEngine.SendText(const aText: AnsiString);
begin
   Sent := Sent + string(aText);
end;

procedure TStubEngine.Abort;
begin
end;

function TStubEngine.IsBusy: boolean;
begin
   Result := False;
end;

function TStubEngine.Name: string;
begin
   Result := 'stub';
end;

function StubMaker(const aHost: string; aPort: integer): TDigitalEngine;
begin
   Result := TStubEngine.Create;
end;

(* CW: cut numbers ON with 'T' for 0, 'N' for 9, pad 'T'.  Digital: left at
  its defaults (off, '0').  Width 3 for both. *)
procedure ConfigureCwCut(s: TR4WSettings);
begin
   s.Cw.LeadingZeros := 3;
   s.Cw.LeadingZeroCharacter := 'T';
   s.Cw.ShortIntegers := True;
   s.Cw.Short0 := 'T';
   s.Cw.Short9 := 'N';
end;

procedure TDigitalSettingsTests.Test_DigitalUsesTheDigitalOptions;
var
   s: TR4WSettings;
begin
   BeginTest('Digital mode pads and cuts by Settings.Digital, not Settings.Cw');
   s := TR4WSettings.Create;
   try
      CheckFalse(s.Digital.CutNumbers, 'digital cut numbers default OFF');
      CheckEquals('0', string(s.Digital.LeadingZeroCharacter),
                  'digital leading zero default 0');

      ConfigureCwCut(s);
      CheckEquals('009', string(SerialNumberText(9, Digital, s)),
                  'digital at defaults: plain zeros, no cut, though CW cuts');

      (* And the reverse: digital ON with its own pad, CW off. *)
      s.Cw.ShortIntegers := False;
      s.Cw.LeadingZeroCharacter := '0';
      s.Digital.CutNumbers := True;
      s.Digital.LeadingZeroCharacter := 'O';
      CheckEquals('OON', string(SerialNumberText(9, Digital, s)),
                  'digital on: its pad character, the shared digit map');
   finally
      s.Free;
   end;
end;

procedure TDigitalSettingsTests.Test_CWIsUnchangedByTheDigitalOptions;
var
   s: TR4WSettings;
begin
   BeginTest('CW and Phone keep the CW options whatever Digital says');
   s := TR4WSettings.Create;
   try
      ConfigureCwCut(s);
      s.Digital.CutNumbers := False;
      s.Digital.LeadingZeroCharacter := '0';
      CheckEquals('TTN', string(SerialNumberText(9, CW, s)),
                  'CW: the CW pad, and the cut 9');
      CheckEquals('TTN', string(SerialNumberText(9, Phone, s)),
                  'Phone: the same as before (no mode test existed)');
      CheckEquals('T1T', string(SerialNumberText(10, CW, s)),
                  'CW: the pad, 1 left alone (Short1 is 1), the 0 cut to T');

      s.Cw.ShortIntegers := False;
      s.Digital.CutNumbers := True;
      s.Digital.LeadingZeroCharacter := 'O';
      CheckEquals('TT9', string(SerialNumberText(9, CW, s)),
                  'CW: cut off, digital on -- CW does not cut');
      CheckEquals('1234', string(SerialNumberText(1234, CW, s)),
                  'CW: wider than the pad, untouched');
   finally
      s.Free;
   end;
end;

procedure TDigitalSettingsTests.Test_TheSelectorPicksTheEngineByName;
var
   mmtty: TStubEngine;
   chosen, previous: TDigitalEngine;
   savedMaker: TFldigiEngineMaker;
begin
   BeginTest('DIGITAL ENGINE: MMTTY is the MMTTY engine, FLDIGI the engine the selector owns');
   mmtty := TStubEngine.Create;
   savedMaker := FldigiEngineMaker;
   FldigiEngineMaker := StubMaker;
   try
      CheckTrue(DigitalEngineFor('MMTTY', mmtty) = mmtty, 'MMTTY');
      CheckTrue(DigitalEngineFor('', mmtty) = mmtty, 'empty is MMTTY');
      CheckTrue(DigitalEngineFor('NONSENSE', mmtty) = mmtty,
                'an unknown value (hand-edited file) is MMTTY');

      (* The maker is replaced, so no worker thread dials a port. *)
      chosen := DigitalEngineFor(' fldigi ', mmtty);
      CheckTrue(chosen <> mmtty, 'FLDIGI is not the MMTTY engine');
      CheckTrue(chosen is TStubEngine, 'FLDIGI is what the maker built');
      CheckTrue(DigitalEngineFor('FLDIGI', mmtty) = chosen, 'made once, then reused');

      (* WHO FREES: the selector owns the engine it made.  Retire takes it
        out of the slot, then frees it; the slot never frees. *)
      previous := InstallDigitalEngine(chosen);
      RetireFldigiEngine;
      CheckTrue(ActiveDigitalEngine = nil, 'retired: out of the slot');
      InstallDigitalEngine(previous);
      CheckTrue(DigitalEngineFor('FLDIGI', mmtty) <> nil, 'asked again, a new one is made');
   finally
      RetireFldigiEngine;
      FldigiEngineMaker := savedMaker;
      mmtty.Free;
   end;
end;

var
   SeenPaths: string;

procedure RecordPath(const aPath: string);
begin
   SeenPaths := SeenPaths + '[' + aPath + ']';
end;

procedure TDigitalSettingsTests.Test_AChangedHostOrPortIsAnnounced;
var
   s: TR4WSettings;
begin
   BeginTest('DIGITAL FLDIGI HOST/PORT announce a change, so the engine is rebuilt (found by the stand-in)');
   s := TR4WSettings.Create;
   try
      SeenPaths := '';
      s.OnChanged := RecordPath;
      s.Digital.FldigiPort := 17362;
      CheckEquals('[Digital.FldigiPort]', SeenPaths, 'a new port is announced');
      SeenPaths := '';
      s.Digital.FldigiPort := 17362;
      CheckEquals('', SeenPaths, 'the same port is not');
      s.Digital.FldigiHost := '10.0.0.5';
      CheckEquals('[Digital.FldigiHost]', SeenPaths, 'a new host is announced');
      SeenPaths := '';
      s.Digital.FldigiHost := '10.0.0.5';
      CheckEquals('', SeenPaths, 'the same host is not');
      CheckEquals(17362, s.Digital.FldigiPort, 'the value is kept');
   finally
      s.Free;
   end;
end;

procedure TDigitalSettingsTests.RunAllTests;
begin
   Test_AChangedHostOrPortIsAnnounced;
   Test_DigitalUsesTheDigitalOptions;
   Test_CWIsUnchangedByTheDigitalOptions;
   Test_TheSelectorPicksTheEngineByName;
end;

end.
