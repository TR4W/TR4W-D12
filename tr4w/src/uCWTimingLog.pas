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
 Public License along with TR4W in GPL_License.TXT.
 If not, ref: http://www.gnu.org/licenses/gpl-3.0.txt
*)
unit uCWTimingLog;

(* THE CPU KEYER'S CW TIMING LOG (setting CW TIMING LOG, off by default).

  WHY: a tester reported CPU-keyed (DTR/RTS) CW as "a bit uneven", and
  nothing in the program recorded when an element actually started or how
  long it actually lasted. This unit holds one CW thread run's element times
  and turns them into a CSV file and one summary line.

  WHO WRITES WHAT
    TCWTimingRun.Add / NoteIdle   the CW thread only, on the element path.
                                  Add stores into PREALLOCATED fixed arrays --
                                  no allocation, no log call, no string. On
                                  overflow it stops recording and remembers it.
    everything else               after the run, once PTT has dropped and
                                  nothing is being timed (LOGK1EA.CWThreadProc).

  THE TIMES ARE RAW uHPTimer TICKS while recording; the builders convert them
  through the function they are given (HPTicksToMicroseconds in the program,
  an identity in the tests), so the element path does a counter read and
  nothing else.

  WHAT IT MEASURES, AND WHAT IT CANNOT
  - Each time is when a CALL RETURNED, not when a pin changed. call_ms is how
    long SetDTR/SetRTS (EscapeCommFunction on Windows) took to return.
  - A USB-serial adapter adds its own latency (USB frame scheduling, the
    adapter's firmware) AFTER that call returns. This log cannot see it, so a
    perfect CSV does not prove the radio saw perfect CW.
  - actual_ms is from this element's line call returning to the NEXT
    element's line call returning -- the closest the software can get to what
    the radio saw. When the next element follows an idle wait (auto-send
    waiting for the next typed character) or there is no next element, it is
    the time from the line call returning to the sleep returning instead,
    because the gap to the next element is the operator, not the keyer.
  - An element cut short by Escape shows a large negative error.
  - Speed-bump and command entries in the ring key nothing and are not
    recorded.

  A LEAF: SysUtils only, so the unit tests can drive the builders
  with synthetic ticks. *)

{$I tr4w.inc}

interface

uses
   Classes,
   SysUtils;

const
   (* THE RECORDING CAPACITY, in elements (a key-down and a key-up are two).
     The CPU keyer's ring is CWBufferSize (2048) elements, so one full ring is
     2048 records; a run can go on longer than one ring under auto-send, so
     this is eight rings. About 740 KB (two boolean, three integer, one
     double and three Int64 arrays), allocated once with the recorder, never on the element
     path. *)
   CW_TIMING_CAPACITY = 16384;

   CW_TIMING_CSV_HEADER =
      'index,kind,wpm,requested_ms,actual_ms,error_ms,call_ms,sleep_ms,weight,farnsworth_wpm,ct_spacing,dit_dah_ratio';

type
   (* Ticks (a DIFFERENCE) to microseconds. *)
   TCWTimingTicksToMicroseconds = function(const aTicks: Int64): Int64;

   (* ONE CW THREAD RUN'S ELEMENTS. Parallel fixed arrays, one slot per
     element, so recording is a handful of stores and an increment. *)
   TCWTimingRun = class
   private
      FCount: integer;
      FOverflowed: boolean;
      FIdlePending: boolean;
      FKeyDown: array[0..CW_TIMING_CAPACITY - 1] of boolean;
      FAfterIdle: array[0..CW_TIMING_CAPACITY - 1] of boolean;
      FWpm: array[0..CW_TIMING_CAPACITY - 1] of integer;
      FRequestedMs: array[0..CW_TIMING_CAPACITY - 1] of integer;
      FWeight: array[0..CW_TIMING_CAPACITY - 1] of double;
      FFarnsworth: array[0..CW_TIMING_CAPACITY - 1] of integer;
      FCtSpacing: array[0..CW_TIMING_CAPACITY - 1] of boolean;
      FDitDahRatio: array[0..CW_TIMING_CAPACITY - 1] of integer;
      FBeforeTicks: array[0..CW_TIMING_CAPACITY - 1] of Int64;
      FAfterTicks: array[0..CW_TIMING_CAPACITY - 1] of Int64;
      FSleptTicks: array[0..CW_TIMING_CAPACITY - 1] of Int64;
   public
      (* Start of a run: no elements, no overflow, no idle. *)
      procedure Clear;
      (* The thread waited for more text (auto-send) before the next element. *)
      procedure NoteIdle;
      (* One element. aBefore: just before the line call; aAfter: just after it
        returned; aSlept: just after the element's sleep returned. *)
      procedure Add(aKeyDown: boolean; aWpm, aRequestedMs: integer;
                    aWeight: double; aFarnsworthWpm: integer; aCtSpacing: boolean;
                    aDitDahRatio: integer;
                    const aBefore, aAfter, aSlept: Int64);
      (* aWeight is Settings.Cw.Weight when the element was keyed, and
        aFarnsworthWpm the Farnsworth speed, or 0 when Farnsworth is off: with
        requested_ms they let a reader tell a weight or a Farnsworth gap from
        a timing error (NY4I, 2026-12-17). aCtSpacing is CW CT SPACING as it
        stood when the element was keyed: a word space is 6 dits with it on and
        7 with it off. The keyer reads that setting when a space is BUFFERED,
        so a change in the middle of one message can label a row wrongly.
        aDitDahRatio is Settings.Cw.DitDahRatio (3..6): a dah is that many
        dits, so a dah's requested_ms cannot be read without it. *)
      function Count: integer;
      function Overflowed: boolean;
      function KeyDown(aIndex: integer): boolean;
      function Wpm(aIndex: integer): integer;
      function RequestedMs(aIndex: integer): integer;
      function Weight(aIndex: integer): double;
      function FarnsworthWpm(aIndex: integer): integer;
      function CtSpacing(aIndex: integer): boolean;
      function DitDahRatio(aIndex: integer): integer;
   end;

   (* One element's derived durations, in microseconds. *)
   TCWTimingElementMicros = class
   public
      ActualUs: Int64;
      ErrorUs: Int64;
      CallUs: Int64;
      SleepUs: Int64;
   end;

(* The derived durations of element aIndex -- the one definition of actual,
  error, call and sleep that the CSV and the summary both use. *)
procedure CWTimingElementMicros(const aRun: TCWTimingRun; aIndex: integer;
                                aToMicro: TCWTimingTicksToMicroseconds;
                                aOut: TCWTimingElementMicros);

(* Microseconds as milliseconds with three decimals, '.' always -- a CSV must
  not follow the tester's locale. *)
function CWTimingMsText(const aMicroseconds: Int64): string;

(* The whole CSV, header first, CRLF after every row. '' for an empty run:
  an empty run writes no file. *)
function CWTimingCsv(const aRun: TCWTimingRun;
                     aToMicro: TCWTimingTicksToMicroseconds): string;

(* The run's one summary line for tr4w.log: element counts, and min / mean /
  max / population standard deviation of error_ms and of call_ms, separately
  for key-down and key-up. aFileText names where the CSV went. '' for an
  empty run. *)
function CWTimingSummaryText(const aRun: TCWTimingRun;
                             aToMicro: TCWTimingTicksToMicroseconds;
                             const aRadioName, aLinesText, aFileText: string): string;

(* cwtiming-yyyymmdd-hhnnss.csv for a UTC time, with -<n> before the
  extension when aSuffix > 1 (two runs in one second). *)
function CWTimingFileName(const aUtc: TDateTime; aSuffix: integer): string;

(* The file itself is written by uFileText.WriteAllTextUTF8 (the program's one
  text-file writer; the CSV is ASCII, so UTF-8 with no BOM is plain ASCII). *)

(* THE FILES THIS RUN OF THE PROGRAM WROTE (NY4I, 2026-12-15).

  The support zip bundles these and only these. It does not glob the log
  directory by name or by time: something else can be put in that directory
  (another program's file, an older run's, a file a person renamed), and a
  zip an operator emails away should hold what TR4W itself made, no more.

  NoteCWTimingFileWritten is called by the CW thread right after it wrote a
  file; CWTimingFilesThisRun is read by the main thread (the zip dialog), so
  both go through one critical section. It returns a COPY, in the order the
  files were written, and the CALLER FREES IT. A path is held once. *)
procedure NoteCWTimingFileWritten(const aPath: string);
function CWTimingFilesThisRun: TStringList;

(* For the unit tests: forget the list. The program never calls it. *)
procedure ForgetCWTimingFiles;

implementation

uses
   SyncObjs;

var
   WrittenFiles: TStringList;
   WrittenFilesLock: TCriticalSection;

procedure NoteCWTimingFileWritten(const aPath: string);
begin
   WrittenFilesLock.Enter;
   try
      (* AnsiString(...) is the tree's explicit conversion at the TStringList
        boundary (uAppPaths, uCommandHelp and the others do the same for a
        file name); the implicit one is a counted narrowing warning. *)
      if (aPath <> '') and (WrittenFiles.IndexOf(AnsiString(aPath)) < 0) then
         begin
         WrittenFiles.Add(AnsiString(aPath));
         end;
   finally
      WrittenFilesLock.Leave;
   end;
end;

function CWTimingFilesThisRun: TStringList;
begin
   Result := TStringList.Create;
   WrittenFilesLock.Enter;
   try
      Result.AddStrings(WrittenFiles);
   finally
      WrittenFilesLock.Leave;
   end;
end;

procedure ForgetCWTimingFiles;
begin
   WrittenFilesLock.Enter;
   try
      WrittenFiles.Clear;
   finally
      WrittenFilesLock.Leave;
   end;
end;

procedure TCWTimingRun.Clear;
begin
   FCount := 0;
   FOverflowed := False;
   FIdlePending := False;
end;

procedure TCWTimingRun.NoteIdle;
begin
   FIdlePending := True;
end;

procedure TCWTimingRun.Add(aKeyDown: boolean; aWpm, aRequestedMs: integer;
                           aWeight: double; aFarnsworthWpm: integer; aCtSpacing: boolean;
                           aDitDahRatio: integer;
                           const aBefore, aAfter, aSlept: Int64);
begin
   if FCount >= CW_TIMING_CAPACITY then
      begin
      FOverflowed := True;
      Exit;
      end;
   FKeyDown[FCount] := aKeyDown;
   FAfterIdle[FCount] := FIdlePending;
   FWpm[FCount] := aWpm;
   FRequestedMs[FCount] := aRequestedMs;
   FWeight[FCount] := aWeight;
   FFarnsworth[FCount] := aFarnsworthWpm;
   FCtSpacing[FCount] := aCtSpacing;
   FDitDahRatio[FCount] := aDitDahRatio;
   FBeforeTicks[FCount] := aBefore;
   FAfterTicks[FCount] := aAfter;
   FSleptTicks[FCount] := aSlept;
   FIdlePending := False;
   inc(FCount);
end;

function TCWTimingRun.Count: integer;
begin
   Result := FCount;
end;

function TCWTimingRun.Overflowed: boolean;
begin
   Result := FOverflowed;
end;

function TCWTimingRun.KeyDown(aIndex: integer): boolean;
begin
   Result := FKeyDown[aIndex];
end;

function TCWTimingRun.Wpm(aIndex: integer): integer;
begin
   Result := FWpm[aIndex];
end;

function TCWTimingRun.RequestedMs(aIndex: integer): integer;
begin
   Result := FRequestedMs[aIndex];
end;

function TCWTimingRun.Weight(aIndex: integer): double;
begin
   Result := FWeight[aIndex];
end;

function TCWTimingRun.FarnsworthWpm(aIndex: integer): integer;
begin
   Result := FFarnsworth[aIndex];
end;

function TCWTimingRun.CtSpacing(aIndex: integer): boolean;
begin
   Result := FCtSpacing[aIndex];
end;

function TCWTimingRun.DitDahRatio(aIndex: integer): integer;
begin
   Result := FDitDahRatio[aIndex];
end;

procedure CWTimingElementMicros(const aRun: TCWTimingRun; aIndex: integer;
                                aToMicro: TCWTimingTicksToMicroseconds;
                                aOut: TCWTimingElementMicros);
var
   next: integer;
begin
   next := aIndex + 1;
   if (next < aRun.FCount) and (not aRun.FAfterIdle[next]) then
      begin
      aOut.ActualUs := aToMicro(aRun.FAfterTicks[next] - aRun.FAfterTicks[aIndex]);
      end
   else
      begin
      (* The last element, or the next one came after an idle wait: the gap
        to it is the operator's, not the keyer's. See the unit note. *)
      aOut.ActualUs := aToMicro(aRun.FSleptTicks[aIndex] - aRun.FAfterTicks[aIndex]);
      end;
   aOut.ErrorUs := aOut.ActualUs - Int64(aRun.FRequestedMs[aIndex]) * 1000;
   aOut.CallUs := aToMicro(aRun.FAfterTicks[aIndex] - aRun.FBeforeTicks[aIndex]);
   aOut.SleepUs := aToMicro(aRun.FSleptTicks[aIndex] - aRun.FAfterTicks[aIndex]);
end;

function CWTimingMsText(const aMicroseconds: Int64): string;
var
   magnitude: Int64;
   fraction: string;
begin
   magnitude := Abs(aMicroseconds);
   fraction := IntToStr(magnitude mod 1000);
   while Length(fraction) < 3 do
      begin
      fraction := '0' + fraction;
      end;
   Result := IntToStr(magnitude div 1000) + '.' + fraction;
   if aMicroseconds < 0 then
      begin
      Result := '-' + Result;
      end;
end;

function KindText(aKeyDown: boolean): string;
begin
   if aKeyDown then
      begin
      Result := 'down';
      end
   else
      begin
      Result := 'up';
      end;
end;

function CtSpacingText(aOn: boolean): string;
begin
   if aOn then
      begin
      Result := '1';
      end
   else
      begin
      Result := '0';
      end;
end;

function CWTimingCsv(const aRun: TCWTimingRun;
                     aToMicro: TCWTimingTicksToMicroseconds): string;
const
   (* CRLF on every platform: one line ending, pinned by the tests. *)
   CSV_LINE_END = #13#10;
var
   i: integer;
   micros: TCWTimingElementMicros;
begin
   Result := '';
   if (aRun = nil) or (aRun.Count = 0) then
      begin
      Exit;
      end;

   (* Rows are appended to the program's string directly: a TStringList is
     AnsiString-based in FPC 3.2.2, and adding to it would be a narrowing
     conversion per row. *)
   micros := TCWTimingElementMicros.Create;
   try
      Result := CW_TIMING_CSV_HEADER + CSV_LINE_END;
      for i := 0 to aRun.Count - 1 do
         begin
         CWTimingElementMicros(aRun, i, aToMicro, micros);
         Result := Result +
                   IntToStr(i) + ',' +
                   KindText(aRun.KeyDown(i)) + ',' +
                   IntToStr(aRun.Wpm(i)) + ',' +
                   IntToStr(aRun.RequestedMs(i)) + ',' +
                   CWTimingMsText(micros.ActualUs) + ',' +
                   CWTimingMsText(micros.ErrorUs) + ',' +
                   CWTimingMsText(micros.CallUs) + ',' +
                   CWTimingMsText(micros.SleepUs) + ',' +
                   CWTimingMsText(Round(aRun.Weight(i) * 1000)) + ',' +
                   IntToStr(aRun.FarnsworthWpm(i)) + ',' +
                   CtSpacingText(aRun.CtSpacing(i)) + ',' +
                   IntToStr(aRun.DitDahRatio(i)) + CSV_LINE_END;
         end;
   finally
      micros.Free;
   end;
end;

(* min/mean/max/sd of one column for one kind, as text. Population standard
  deviation (the run IS the population). *)
function StatsText(const aValues: array of Int64; aCount: integer): string;
var
   i: integer;
   lowest: Int64;
   highest: Int64;
   total: Int64;
   mean: double;
   squares: double;
begin
   if aCount = 0 then
      begin
      Result := 'none';
      Exit;
      end;

   lowest := aValues[0];
   highest := aValues[0];
   total := 0;
   for i := 0 to aCount - 1 do
      begin
      if aValues[i] < lowest then
         begin
         lowest := aValues[i];
         end;
      if aValues[i] > highest then
         begin
         highest := aValues[i];
         end;
      total := total + aValues[i];
      end;
   mean := total / aCount;

   squares := 0.0;
   for i := 0 to aCount - 1 do
      begin
      squares := squares + Sqr(aValues[i] - mean);
      end;

   Result := 'min ' + CWTimingMsText(lowest) +
             ' mean ' + CWTimingMsText(Round(mean)) +
             ' max ' + CWTimingMsText(highest) +
             ' sd ' + CWTimingMsText(Round(Sqrt(squares / aCount)));
end;

function CWTimingSummaryText(const aRun: TCWTimingRun;
                             aToMicro: TCWTimingTicksToMicroseconds;
                             const aRadioName, aLinesText, aFileText: string): string;
var
   i: integer;
   micros: TCWTimingElementMicros;
   downError, downCall, upError, upCall: array of Int64;
   downs, ups: integer;
   overflowText: string;
begin
   Result := '';
   if (aRun = nil) or (aRun.Count = 0) then
      begin
      Exit;
      end;

   (* Allocated here, after the run -- never on the element path. *)
   SetLength(downError, aRun.Count);
   SetLength(downCall, aRun.Count);
   SetLength(upError, aRun.Count);
   SetLength(upCall, aRun.Count);
   downs := 0;
   ups := 0;

   micros := TCWTimingElementMicros.Create;
   try
      for i := 0 to aRun.Count - 1 do
         begin
         CWTimingElementMicros(aRun, i, aToMicro, micros);
         if aRun.KeyDown(i) then
            begin
            downError[downs] := micros.ErrorUs;
            downCall[downs] := micros.CallUs;
            inc(downs);
            end
         else
            begin
            upError[ups] := micros.ErrorUs;
            upCall[ups] := micros.CallUs;
            inc(ups);
            end;
         end;
   finally
      micros.Free;
   end;

   if aRun.Overflowed then
      begin
      overflowText := '; RECORDING STOPPED at ' + IntToStr(CW_TIMING_CAPACITY) +
                      ' elements, the rest of the run is not in the file';
      end
   else
      begin
      overflowText := '';
      end;

   Result := '[Keyer] CW timing on ' + aRadioName + ' (' + aLinesText + '): ' +
             IntToStr(downs) + ' key-down, ' + IntToStr(ups) + ' key-up elements; ' +
             'key-down error ms ' + StatsText(downError, downs) +
             ', call ms ' + StatsText(downCall, downs) + '; ' +
             'key-up error ms ' + StatsText(upError, ups) +
             ', call ms ' + StatsText(upCall, ups) +
             overflowText + '; ' + aFileText;
end;

function TwoDigits(aValue: Word): string;
begin
   Result := IntToStr(aValue);
   if Length(Result) < 2 then
      begin
      Result := '0' + Result;
      end;
end;

function CWTimingFileName(const aUtc: TDateTime; aSuffix: integer): string;
var
   year, month, day: Word;
   hour, minute, second, millisecond: Word;
begin
   (* DecodeDate/DecodeTime, not FormatDateTime: the time comes from
     uLogTime.LogUtcNow, and Lint-LogTime keeps every log time there. *)
   DecodeDate(aUtc, year, month, day);
   DecodeTime(aUtc, hour, minute, second, millisecond);
   Result := 'cwtiming-' + IntToStr(year) + TwoDigits(month) + TwoDigits(day) +
             '-' + TwoDigits(hour) + TwoDigits(minute) + TwoDigits(second);
   if aSuffix > 1 then
      begin
      Result := Result + '-' + IntToStr(aSuffix);
      end;
   Result := Result + '.csv';
end;

initialization
   WrittenFiles := TStringList.Create;
   WrittenFilesLock := TCriticalSection.Create;

finalization
   WrittenFilesLock.Free;
   WrittenFiles.Free;

end.
