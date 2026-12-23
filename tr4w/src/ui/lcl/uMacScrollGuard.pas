unit uMacScrollGuard;

(* A LAZARUS 4.8 DEFECT ON macOS, KEPT AWAY FROM TR4W (2026-12-23).

  When a form, frame or scroll box changes its scroll range, the Cocoa widget set
  remembers the control and adjusts it at the next turn of the message loop
  (cocoawsscrollers.pas, TASyncLCLControlAdjustSizer). It holds the bare pointer
  and is never told that the control was freed, so a window that is built and
  closed within one turn leaves a call into freed memory: an access violation in
  whatever happens to be running then. Only where scroll bars are always shown,
  which a mouse on a Mac is enough for.

  It keeps ONE control, the last it was given. So when a form goes, it is given
  one that never does. A scroll box or frame freed while its form lives is not
  covered; nothing tells us of that.

  Off macOS this does nothing. *)

{$MODE OBJFPC}{$H+}

interface

(* MAIN THREAD, once Application is initialized. A second call does nothing. *)
procedure InstallMacScrollGuard;

implementation

{$IFDEF DARWIN}
uses
   Classes, Controls, Forms,
   CocoaWSScrollers;   (* TCocoaWSScrollerUtil.asyncAdjustSize *)

type
   TScrollGuard = class
   private
      FStandIn: TWinControl;
   public
      constructor Create;
      procedure FormGoes(aSender: TObject; aForm: TCustomForm);
   end;

var
   (* Both live as long as the process: the widget set may hold FStandIn. *)
   GGuard: TScrollGuard = nil;

constructor TScrollGuard.Create;
begin
   inherited Create;
   FStandIn := TWinControl.Create(nil);
end;

procedure TScrollGuard.FormGoes(aSender: TObject; aForm: TCustomForm);
begin
   if not Application.Terminated then
      begin
      TCocoaWSScrollerUtil.asyncAdjustSize(FStandIn);
      end;
end;

procedure InstallMacScrollGuard;
begin
   if GGuard = nil then
      begin
      GGuard := TScrollGuard.Create;
      Screen.AddHandlerRemoveForm(@GGuard.FormGoes);
      end;
end;
{$ELSE}
procedure InstallMacScrollGuard;
begin
   (* Nothing to guard against. *)
end;
{$ENDIF}

end.
