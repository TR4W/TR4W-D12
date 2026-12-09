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

(* A .cfg'S FUNCTION-KEY MEMORY LINES ARE SKIPPED, COUNTED AND SAID ONCE --
  issue 444, 2026-12-08.

  Opening a D7 contest .cfg showed one modal "Invalid statement in config
  file" box for EVERY function-key memory line: the memories live in the
  contest log now and CheckCommand no longer knows their names. The loader
  (logcfg.EnmuCFGFile) now asks the import's own recogniser
  (LogCW.IsMessageMemoryName), counts such a line and skips it; a line it
  does not understand is collected, and ReadInConfigFile shows ONE box for
  the file.

  WHAT IS PINNED HERE:
    - the recogniser: every spelling of a memory and its caption, and that a
      name which only LOOKS like one, or is too long to be one, is not;
    - a synthetic .cfg with the full F1..F12 set, plain, CONTROL and ALT,
      text and caption, CQ and EX, CW and SSB (288 lines), plus two lines not
      understood and one ordinary setting, read through the real loader: 288
      counted, no memory changed, no memory name recorded as the contest's,
      the setting applied, and the two unknown lines in ONE report;
    - the report and the notice texts, pure.

  NOT DRIVEN HERE: the box itself (showwarning shows nothing in the test
  program) and the notice on the main window (startup must show
  TakeConfigLoadNotice once the window exists). *)
unit uTestCfgMemoryLines;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TCfgMemoryLinesTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_TheRecogniserKnowsAMemoryAndNothingElse;
      procedure Test_AFullFunctionKeySetIsCountedAndSkipped;
      procedure Test_TheReportShowsTheFirstLinesAndCountsTheRest;
      procedure Test_TheNoticeNamesTheCountAndTheFile;
   end;

implementation

uses
   Classes,
   SysUtils,
   VC,
   TF,
   LogCfg,
   LogCW,                (* IsMessageMemoryName, Get...MemoryString *)
   Tree,                 (* F1, AltF12 *)
   uCFG,                 (* CommandCameFromContestCFG, ClearContestCFGCommands *)
   uSettingsModel,
   uAppStrings;

const
   CALL_HISTORY = 'CALL HISTORY FILENAME';
   UNKNOWN_ONE  = 'NO SUCH COMMAND ONE = 1';
   (* LOOKS like a memory (bank, MEMORY) but names no key: not understood. *)
   UNKNOWN_TWO  = 'CQ CW MEMORY X1 = SYNTHETIC';

function CurrentValue(const aCommand: string): string;
begin
   if not Settings.TryGetByCommand(aCommand, Result) then
      begin
      Result := '';
      end;
end;

function TempPath(const aLeaf: string): string;
begin
   Result := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'tr4w_444_' +
             IntToStr(GetProcessID) + '_' + aLeaf;
end;

(* Writes aBytes exactly -- no line-ending translation, no encoding. *)
procedure WriteBytesFile(const aPath: string; const aBytes: RawByteString);
var
   fs: TFileStream;
begin
   fs := TFileStream.Create(AnsiString(aPath), fmCreate);
   try
      if Length(aBytes) > 0 then
         begin
         fs.WriteBuffer(aBytes[1], Length(aBytes));
         end;
   finally
      fs.Free;
   end;
end;

(* THE FULL SET: CQ and EX, CW and SSB, F / CONTROLF / ALTF 1..12, each with
  its caption -- 2 x 2 x 3 x 12 x 2 = 288 lines, spelt as D7 wrote them. *)
function FullFunctionKeySet: string;
const
   BANKS: array[0..1] of string = ('CQ', 'EX');
   MODES: array[0..1] of string = ('CW', 'SSB');
   PREFIXES: array[0..2] of string = ('F', 'CONTROLF', 'ALTF');
var
   b, m, p, k: integer;
   name: string;
begin
   Result := '';
   for b := 0 to 1 do
      begin
      for m := 0 to 1 do
         begin
         for p := 0 to 2 do
            begin
            for k := 1 to 12 do
               begin
               name := BANKS[b] + ' ' + MODES[m] + ' MEMORY ' + PREFIXES[p] + IntToStr(k);
               Result := Result + name + ' = synthetic text ' + IntToStr(k) + #13#10;
               Result := Result + name + ' CAPTION = cap' + IntToStr(k) + #13#10;
               end;
            end;
         end;
      end;
end;

procedure TCfgMemoryLinesTests.Test_TheRecogniserKnowsAMemoryAndNothingElse;
begin
   BeginTest('the recogniser knows every memory spelling and nothing else');
   CheckTrue(IsMessageMemoryName('CQ CW MEMORY F1'), 'CQ CW F1');
   CheckTrue(IsMessageMemoryName('CQ CW MEMORY F12 CAPTION'), 'a caption');
   CheckTrue(IsMessageMemoryName('EX CW MEMORY CONTROLF5'), 'a Ctrl key');
   CheckTrue(IsMessageMemoryName('EX SSB MEMORY ALTF12 CAPTION'), 'an Alt key''s caption, phone');
   CheckTrue(IsMessageMemoryName('CQ DIG MEMORY F3'), 'the digital spelling');
   CheckTrue(IsMessageMemoryName('CQ MEMORY F2'), 'the short CW spelling');

   CheckFalse(IsMessageMemoryName('CQ CW MEMORY X1'), 'a memory-shaped name with no key');
   CheckFalse(IsMessageMemoryName('CQ EXCHANGE'), 'a message template is not a memory');
   CheckFalse(IsMessageMemoryName('MY CALL'), 'a setting');
   CheckFalse(IsMessageMemoryName(''), 'nothing');
   CheckFalse(IsMessageMemoryName('CQ CW MEMORY F1' + StringOfChar('X', 300)),
              'a name too long to be a memory is not cut into one');
   CheckFalse(IsMessageMemoryName('CQ CW MEMORY F' + WideChar($0661)),
              'a non-ASCII name is no memory name');
end;

procedure TCfgMemoryLinesTests.Test_AFullFunctionKeySetIsCountedAndSkipped;
var
   path, savedCall, savedHistory, report, call: string;
   wasStated: boolean;
   savedFile: TCFGType;
   savedLine: integer;
   cqCwF1Before, exPhoneAltF12Before: AnsiString;
   lines: array of string;
   i: integer;
begin
   BeginTest('a .cfg with a full function-key set: 288 counted and skipped, two unknown lines in one report');
   savedCall := Settings.My.Call;
   savedHistory := CurrentValue(CALL_HISTORY);
   wasStated := Settings.CommandIsStated(CALL_HISTORY);
   savedFile := CurrentConfigFile;
   savedLine := LineNumberInConfigFile;
   cqCwF1Before := GetCQMemoryString(CW, F1);
   exPhoneAltF12Before := GetEXMemoryString(Phone, AltF12);
   path := TempPath('contest.cfg');
   (* THE STATION'S OWN CALL when it has one, as uTestSettingValueWidth does,
     so the suites after this one see the call they expect. *)
   call := savedCall;
   if call = '' then
      begin
      call := 'N0CALL';
      end;
   try
      (* MY CALL FIRST: the reader halts on a .cfg whose first line is not. *)
      WriteBytesFile(path, UTF8Encode('MY CALL = ' + call + #13#10 +
                                      FullFunctionKeySet +
                                      CALL_HISTORY + ' = SYNTHHIST.TXT' + #13#10 +
                                      UNKNOWN_ONE + #13#10 +
                                      UNKNOWN_TWO + #13#10));
      CurrentConfigFile := cfgCFG;
      LineNumberInConfigFile := 0;
      BeginConfigLoadReport;
      CheckTrue(EnumerateTextLinesInFile(path, EnmuCFGFile, True), 'the .cfg is read');

      CheckEquals(288, ConfigLoadMemoryLineCount, 'every memory line and caption is counted');
      CheckEquals(string(cqCwF1Before), string(GetCQMemoryString(CW, F1)),
                  'CQ CW F1 is not loaded from the file');
      CheckEquals(string(exPhoneAltF12Before), string(GetEXMemoryString(Phone, AltF12)),
                  'EX SSB Alt-F12 is not loaded from the file');
      CheckFalse(CommandCameFromContestCFG('CQ CW MEMORY F1'),
                 'a memory name is not recorded as the contest''s command');
      CheckFalse(CommandCameFromContestCFG('EX SSB MEMORY ALTF12 CAPTION'),
                 'nor a caption''s');

      CheckEquals('SYNTHHIST.TXT', CurrentValue(CALL_HISTORY), 'an ordinary setting is still applied');

      CheckEquals(2, ConfigLoadUnknownLineCount, 'the two lines not understood are collected');
      (* Line numbers count every statement: MY CALL is 1, the memories 2..289,
        the setting 290. *)
      CheckEquals(UnicodeFormat(SCfgInvalidStatementLine, [291, UNKNOWN_ONE]),
                  ConfigLoadUnknownLine(0), 'the first, with its line number');
      CheckEquals(UnicodeFormat(SCfgInvalidStatementLine, [292, UNKNOWN_TWO]),
                  ConfigLoadUnknownLine(1), 'the second, the memory-shaped one');

      SetLength(lines, ConfigLoadUnknownLineCount);
      for i := 0 to High(lines) do
         begin
         lines[i] := ConfigLoadUnknownLine(i);
         end;
      report := ConfigUnknownLinesReportText(path, lines);
      CheckEquals(UnicodeFormat(SCfgInvalidStatements, [path, 2]) + #13 +
                  lines[0] + #13 + lines[1],
                  report, 'ONE report holds both lines');
   finally
      CurrentConfigFile := savedFile;
      LineNumberInConfigFile := savedLine;
      BeginConfigLoadReport;
      ClearContestCFGCommands;
      Settings.My.Call := savedCall;
      Settings.TrySetByCommand(CALL_HISTORY, savedHistory);
      Settings.SetCommandStated(CALL_HISTORY, wasStated);
      DeleteFile(path);
   end;
end;

procedure TCfgMemoryLinesTests.Test_TheReportShowsTheFirstLinesAndCountsTheRest;
var
   lines: array of string;
   i: integer;
   expected: string;
begin
   BeginTest('the box shows the first lines and says how many more');
   SetLength(lines, 0);
   CheckEquals('', ConfigUnknownLinesReportText('SYNTH.CFG', lines), 'no lines, no box');

   SetLength(lines, CONFIG_UNKNOWN_LINES_SHOWN + 2);
   for i := 0 to High(lines) do
      begin
      lines[i] := 'Line ' + IntToStr(i + 1) + ': SYNTHETIC ' + IntToStr(i + 1);
      end;
   expected := UnicodeFormat(SCfgInvalidStatements, ['SYNTH.CFG', Length(lines)]);
   for i := 0 to CONFIG_UNKNOWN_LINES_SHOWN - 1 do
      begin
      expected := expected + #13 + lines[i];
      end;
   expected := expected + #13 + UnicodeFormat(SCfgInvalidStatementsMore, [2]);
   CheckEquals(expected, ConfigUnknownLinesReportText('SYNTH.CFG', lines),
               'the first five, then two more');
end;

procedure TCfgMemoryLinesTests.Test_TheNoticeNamesTheCountAndTheFile;
var
   notice, path: string;
begin
   BeginTest('the memory-line notice names the count and the file, and is empty for none');
   path := 'SYNTH' + PathDelim + 'CONTEST.CFG';
   CheckEquals('', ConfigMemoryLinesNoticeText(path, 0), 'none, no notice');
   notice := ConfigMemoryLinesNoticeText(path, 288);
   CheckEquals(UnicodeFormat(SCfgMemoryLinesNotLoaded, [288, 'CONTEST.CFG']), notice,
               'the count and the file''s name, no folder');
end;

procedure TCfgMemoryLinesTests.RunAllTests;
begin
   Test_TheRecogniserKnowsAMemoryAndNothingElse;
   Test_AFullFunctionKeySetIsCountedAndSkipped;
   Test_TheReportShowsTheFirstLinesAndCountsTheRest;
   Test_TheNoticeNamesTheCountAndTheFile;
end;

end.
