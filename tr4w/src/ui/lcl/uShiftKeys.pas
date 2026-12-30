unit uShiftKeys;

(* WHICH SHIFT KEY: LEFT OR RIGHT (NY4I, 2026-12-30).

  The two Shift keys are two commands in the entry fields: the left one moves
  the RIT (or the VFO) down and the right one moves it up. An LCL OnKeyDown is
  handed VK_SHIFT for both, on every widget set, so the side has to be asked
  for, and each widget set answers a different question:

     Windows   LCLIntf.GetKeyState(VK_LSHIFT) and (VK_RSHIFT) are both real.
     gtk2      GetKeyState(VK_RSHIFT) is real. VK_LSHIFT is remapped to
               VK_SHIFT (gtk2winapi.inc), so it says "either one".
     Cocoa     GetKeyState(VK_LSHIFT) is "either one" and VK_RSHIFT has no
               arm at all (cocoawinapi.inc), so it is never down.

  Measured on a Mac before this unit: fourteen presses of both keys sent
  fourteen "RIT down" commands and not one "RIT up".

  WHY A RAW CALL ON macOS. The LCL keeps nothing that tells the sides apart.
  AppKit does: a Shift press arrives as a flags-changed event whose keyCode is
  the key that moved. Both are documented NSEvent members. The two key codes
  are Carbon's kVK_Shift and kVK_RightShift (HIToolbox, Events.h); they are
  written out here so that Carbon is not linked for two numbers.

  CALL IT FROM THE KEY-DOWN HANDLER OF THE SHIFT PRESS, on the main thread. On
  macOS the answer is about the event being handled, not about what is held. *)

{$MODE OBJFPC}{$H+}
{$IFDEF DARWIN}
{$modeswitch objectivec1}
{$ENDIF}

interface

(* Which Shift keys this key-down is about. Both can be True on Windows, where
  the question is what is held; elsewhere at most one is. *)
procedure ShiftKeysPressed(out aLeft: boolean; out aRight: boolean);

implementation

{$IFDEF DARWIN}
uses
   CocoaAll;

const
   MAC_KEYCODE_LEFT_SHIFT  = 56;   (* kVK_Shift *)
   MAC_KEYCODE_RIGHT_SHIFT = 60;   (* kVK_RightShift *)

procedure ShiftKeysPressed(out aLeft: boolean; out aRight: boolean);
var
   event: NSEvent;
begin
   aLeft  := False;
   aRight := False;

   event := NSApplication.sharedApplication.currentEvent;
   if event = nil then
      begin
      Exit;
      end;

   (* keyCode raises an exception on an event that is not a key event. *)
   if event.type_ <> NSFlagsChanged then
      begin
      Exit;
      end;

   aLeft  := event.keyCode = MAC_KEYCODE_LEFT_SHIFT;
   aRight := event.keyCode = MAC_KEYCODE_RIGHT_SHIFT;
end;

{$ELSE}
uses
   LCLIntf,   (* GetKeyState *)
   LCLType;   (* VK_SHIFT, VK_LSHIFT, VK_RSHIFT *)

procedure ShiftKeysPressed(out aLeft: boolean; out aRight: boolean);
begin
   aRight := GetKeyState(VK_RSHIFT) < 0;
{$IFDEF WINDOWS}
   aLeft  := GetKeyState(VK_LSHIFT) < 0;
{$ELSE}
   (* gtk2: "a Shift is down and it is not the right one". *)
   aLeft  := (GetKeyState(VK_SHIFT) < 0) and not aRight;
{$ENDIF}
end;

{$ENDIF}

end.
