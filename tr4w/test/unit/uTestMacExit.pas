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

(* macOS ONLY: WHAT THE TEST PROGRAM MUST DO BEFORE IT ENDS.

  LCL 4.8 Cocoa, with scroll bars that are always shown, queues an AdjustSize
  after a scrolling control changes. It keeps ONE raw pointer, to the last
  control that asked, and nothing cancels it when that control is freed
  (cocoawsscrollers, TASyncLCLControlAdjustSizer). The queue runs when events
  are processed. The app processes them all the time; this program often does
  not between freeing a form and ending, so the call ran at exit against a
  freed control: exit 217 after every test had finished. A hand-written program
  of a scroll box, freed and not pumped, failed the same way at exit.

  The sizer is private, so the call cannot be cancelled. Its public entry
  REPLACES the pointer on every call, so one last call naming a control that is
  never freed makes the queued call harmless. TApplication.Destroy runs the
  queue before it frees anything. With auto-hiding scroll bars the entry does
  nothing, and nothing was queued. *)
unit uTestMacExit;

{$MODE DELPHI}
{$MODESWITCH ObjectiveC1}

interface

procedure SettleCocoaBeforeExit;

implementation

uses
   SysUtils, Forms, CocoaAll, CocoaWSScrollers;

procedure SettleCocoaBeforeExit;
var
   keeper: TForm;
begin
   (* SAID, because the grid tests' widths depend on it, and asking osascript
     from another process gave an answer the test runs did not bear out. *)
   WriteLn('macOS preferred scroller style in this process: ',
           Int64(NSScroller.preferredScrollerStyle),
           ' (0 = always shown, 1 = auto-hiding)');

   (* NEVER FREED, ON PURPOSE: the queued call must find it alive. *)
   keeper := TForm.CreateNew(nil);
   keeper.HandleNeeded;
   TCocoaWSScrollerUtil.asyncAdjustSize(keeper);
end;

end.
