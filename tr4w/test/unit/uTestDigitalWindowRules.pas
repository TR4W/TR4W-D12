(*
 Copyright Thomas M. Schaefer, NY4I (c) 2026.
 This file is part of TR4W  (SRC)
 TR4W is free software: you can redistribute it and/or
 modify it under the terms of the GNU General Public License as
 published by the Free Software Foundation, either version 3 of the
 License, or (at your option) any later version.
 TR4W is distributed in the hope that it will be useful,
 but WITHOUT ANY WARRANTY; without even the implied warranty of
 MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 GNU General Public License for more details.
 You should have received a copy of the GNU General Public License
 along with TR4W in the file COPYING.  If not, see
 http://www.gnu.org/licenses/gpl-3.0.txt
 *)
(* THE DIGITAL WINDOW'S PURE DECISIONS (NY4I, 2026-12-14): the enable-Digital-mode
  question, what a free-form line becomes (or why it is refused), whether the
  program TR4W launched is closed, the RX / TX toggle, and the font size for a
  pane width.  Written by inspection with the source edits; not yet run. *)
unit uTestDigitalWindowRules;
{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TDigitalWindowRulesTests = class(TTestCase)
   protected
      procedure Test_TheEnableQuestionIsAskedOnlyWhenDigitalModeIsOff;
      procedure Test_AFreeFormLineIsSentAsTyped;
      procedure Test_AFreeFormLineIsRefusedWithItsReason;
      procedure Test_OnlyAProgramWeStartedIsClosed;
      procedure Test_TheTrxButtonToggles;
      procedure Test_TheTrxButtonShowsTheEngineWhenItReports;
      procedure Test_TheFontFollowsThePaneWidthWithinLimits;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils,
   uDigitalWindowRules,
   uFontScale;

procedure TDigitalWindowRulesTests.Test_TheEnableQuestionIsAskedOnlyWhenDigitalModeIsOff;
begin
   CheckTrue(DigitalEnablePromptNeeded(False), 'off: ask');
   CheckFalse(DigitalEnablePromptNeeded(True), 'on: do not ask');
end;

procedure TDigitalWindowRulesTests.Test_AFreeFormLineIsSentAsTyped;
begin
   (* As typed, with one trailing space so a second line does not run into it;
     no CR LF (the engines add none), no ^ and no DE. *)
   CheckEquals('CQ TEST DE NY4I ', string(DigitalFreeFormFrame('CQ TEST DE NY4I')), 'a line');
   CheckEquals('CQ TEST ', string(DigitalFreeFormFrame('  CQ TEST  ')), 'trimmed');
   CheckEquals('A B ', string(DigitalFreeFormFrame('A' + #9 + 'B')), 'a tab is a space');
   CheckEquals('', string(DigitalFreeFormFrame('   ')), 'blank is nothing');
end;

procedure TDigitalWindowRulesTests.Test_AFreeFormLineIsRefusedWithItsReason;
begin
   CheckTrue(DigitalFreeFormRefusal(False, True, 'CQ') = dfrModeOff, 'mode off first');
   CheckTrue(DigitalFreeFormRefusal(False, False, 'CQ') = dfrModeOff, 'mode off before engine');
   CheckTrue(DigitalFreeFormRefusal(True, False, 'CQ') = dfrNoEngine, 'no engine');
   CheckTrue(DigitalFreeFormRefusal(True, True, '  ') = dfrEmpty, 'empty');
   CheckTrue(DigitalFreeFormRefusal(True, True, 'CQ') = dfrNone, 'sendable');
end;

procedure TDigitalWindowRulesTests.Test_OnlyAProgramWeStartedIsClosed;
begin
   CheckTrue(DigitalShouldCloseProgram(dpoStartedByUs), 'started by TR4W: close');
   CheckFalse(DigitalShouldCloseProgram(dpoFoundRunning), 'found running: leave');
   CheckFalse(DigitalShouldCloseProgram(dpoNotStarted), 'nothing started: nothing to close');
end;

procedure TDigitalWindowRulesTests.Test_TheTrxButtonToggles;
begin
   CheckTrue(DigitalTrxToggled(dtsRx) = dtsTx, 'RX -> TX');
   CheckTrue(DigitalTrxToggled(dtsTx) = dtsRx, 'TX -> RX');
   CheckTrue(DigitalTrxToggled(DigitalTrxToggled(dtsRx)) = dtsRx, 'twice is back');
end;

procedure TDigitalWindowRulesTests.Test_TheTrxButtonShowsTheEngineWhenItReports;
begin
   CheckTrue(DigitalTrxShown(True, True, dtsRx) = dtsTx, 'the engine says TX');
   CheckTrue(DigitalTrxShown(True, False, dtsTx) = dtsRx, 'the engine says RX');
   CheckTrue(DigitalTrxShown(False, True, dtsRx) = dtsRx, 'no report: the last command');
   CheckTrue(DigitalTrxShown(False, False, dtsTx) = dtsTx, 'no report: the last command');
end;

procedure TDigitalWindowRulesTests.Test_TheFontFollowsThePaneWidthWithinLimits;
begin
   (* design 10 pt gives 640 px for 64 columns *)
   CheckEquals(10, ScaledFontSize(10, 640, 640, 8, 28), 'the design width');
   CheckEquals(20, ScaledFontSize(10, 1280, 640, 8, 28), 'twice the width');
   CheckEquals(8, ScaledFontSize(10, 100, 640, 8, 28), 'clamped low');
   CheckEquals(28, ScaledFontSize(10, 6400, 640, 8, 28), 'clamped high');
   CheckEquals(10, ScaledFontSize(10, 640, 0, 8, 28), 'nothing measurable yet');
end;

procedure TDigitalWindowRulesTests.RunAllTests;
begin
   Test_TheEnableQuestionIsAskedOnlyWhenDigitalModeIsOff;
   Test_AFreeFormLineIsSentAsTyped;
   Test_AFreeFormLineIsRefusedWithItsReason;
   Test_OnlyAProgramWeStartedIsClosed;
   Test_TheTrxButtonToggles;
   Test_TheTrxButtonShowsTheEngineWhenItReports;
   Test_TheFontFollowsThePaneWidthWithinLimits;
end;

end.
