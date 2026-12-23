unit uMacAppearance;

(* LIGHT OR DARK WINDOWS ON macOS (issue 408 step 1, NY4I 2026-12-23).

  Without a statement from the program AppKit draws every window as the Mac is
  set, and TR4W's own colors were chosen for light windows. Settings.Display.
  MacAppearance is the statement: Light (the default), Dark, or System, which
  is what TR4W did before.

  WHY A RAW CALL. The LCL can say whether the Mac is dark
  (TCocoaThemeServices.isDark) and has no way to choose. The call is
  NSApplication.setAppearance, which needs macOS 10.14; TR4W's oldest Mac is
  11.0 (MAC_MIN_OS in build-unix.sh), so it is not asked for first.

  AppKit names its two looks Aqua and DarkAqua. No appearance (nil) follows
  the Mac.

  Off macOS these routines do nothing: Windows and Linux draw as they did. *)

{$MODE OBJFPC}{$H+}
{$IFDEF DARWIN}
{$modeswitch objectivec1}
{$ENDIF}

interface

uses
   uSettingsModel;   (* TMacAppearance *)

(* Does the choice do anything here? Preferences shows the row only then. *)
function MacAppearanceOffered: boolean;

(* MAIN THREAD, and after Application.Initialize, which makes the NSApplication.
  Windows already open change at once; one opened later follows. *)
procedure ApplyMacAppearance(const aAppearance: TMacAppearance);

(* ONCE A SECOND (MainUnit.OneSecondTick): with System chosen, the Mac may have
  turned dark or light since. Lazarus 4.8 does not say so -- see below -- and
  TR4W's own colors would then stand on the other look's background. One
  question and nothing more while the answer is what it was. *)
procedure FollowMacAppearance;

implementation

{$IFDEF DARWIN}
uses
   CocoaAll,
   Cocoa_Extra,     (* NSApplication's appearance methods *)
   CocoaThemes,     (* TCocoaThemeServices -- the LCL's own redraw *)
   uDrawingDark;    (* SetDrawingDark -- TR4W's own colors follow *)

function MacAppearanceOffered: boolean;
begin
   Result := True;
end;

(* WHAT THE LCL DOES FOR A CHANGE OF APPEARANCE
  (TCocoaApplication.observeValueForKeyPath, cocoaapplication.pas). Nothing in
  Lazarus 4.8 registers that observer, so it is said here: the colors the LCL
  reads are the new look's, and its controls draw again. Then TR4W's own. *)
procedure TakeTheLook;
begin
   NSAppearance.setCurrentAppearance(NSApplication.sharedApplication.effectiveAppearance);
   TCocoaThemeServices.darwinThemeChangedNotify;
   SetDrawingDark(TCocoaThemeServices.isDark);
end;

procedure FollowMacAppearance;
begin
   if TCocoaThemeServices.isDark <> DrawingDark then
      begin
      TakeTheLook;
      end;
end;

procedure ApplyMacAppearance(const aAppearance: TMacAppearance);
var
   look: NSAppearance;
begin
   look := nil;
   case aAppearance of
      maLight:
         begin
         look := NSAppearance.appearanceNamed(NSSTR('NSAppearanceNameAqua'));
         end;
      maDark:
         begin
         look := NSAppearance.appearanceNamed(NSSTR('NSAppearanceNameDarkAqua'));
         end;
   end;

   NSApplication.sharedApplication.setAppearance(look);
   TakeTheLook;
end;
{$ELSE}
function MacAppearanceOffered: boolean;
begin
   Result := False;
end;

procedure ApplyMacAppearance(const aAppearance: TMacAppearance);
begin
   (* Nothing to choose here. *)
end;

procedure FollowMacAppearance;
begin
   (* Nothing to follow here. *)
end;
{$ENDIF}

end.
