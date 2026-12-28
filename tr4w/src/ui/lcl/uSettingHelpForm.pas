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
unit uSettingHelpForm;
{$I ..\..\tr4w.inc}

(*
  THE WHOLE HELP TEXT OF ONE SETTING, opened with F1 (issue 568).

  A tooltip shows the start of a long text (uCommandHelp.FormatHelpHint); this
  shows all of it, in a window that can be resized, scrolled and copied from.

  THE TEXT IS THE CONTROL'S AccessibleDescription, which
  uSettingsBinding.ApplyCommandHelpHint fills with the whole text for every
  control it gives a tooltip. So whatever has such a tooltip has F1, and no
  window needs code of its own. BOTH are asked: the LCL gives a panel, a tree, a
  splitter and a page control a description of its own, "Panel", and no tooltip.

  F1 NEVER SENDS CW FROM THESE WINDOWS (NY4I, 2026-12-25). uAppInputHooks takes
  the key, help or no help, in every window uEditingKeys.FormClassOwnsTheKeyboard
  names -- this one too, so a held F1 that repeats does nothing.
*)

interface

uses
   Classes,
   Forms,
   Controls,
   StdCtrls;

type
   (* PUBLISHED for streaming; Lint-FormFields checks both directions. *)
   TfrmSettingHelp = class(TForm)
      memHelp: TMemo;
      btnClose: TButton;
   end;

(* The help of the setting under the mouse in aForm, or else of the one that has
  the keyboard. Nothing opens when neither has any, or when it is open. *)
procedure ShowSettingHelp(const aForm: TCustomForm);

implementation

{$R *.lfm}

uses
   uInputCaption,    (* AccessibleNameFromCaption *)
   uAppStrings;      (* SDeliveryClose *)

var
   GHelpIsOpen: boolean = False;

function HasHelp(const aControl: TControl): boolean;
begin
   Result := (aControl.AccessibleDescription <> '') and (aControl.Hint <> '');
end;

(* aControl or the nearest parent that carries a help text, inside aForm. *)
function HelpedControl(const aControl: TControl;
                       const aForm: TCustomForm): TControl;
begin
   Result := aControl;
   if (Result = nil) or (GetParentForm(Result) <> aForm) then
      begin
      Exit(nil);
      end;
   while (Result <> nil) and (Result <> aForm) and
         (not HasHelp(Result)) do
      begin
      Result := Result.Parent;
      end;
   if Result = aForm then
      begin
      Result := nil;
      end;
end;

(* The setting's name as the operator sees it: the control's accessible name,
  its own caption when it is a check box or a label, else the label beside it,
  which was given the same help. The window's title when there is none. *)
function SettingName(const aControl: TControl;
                     const aForm: TCustomForm): TCaption;
var
   i: integer;
   other: TControl;
begin
   Result := aControl.AccessibleName;
   if (Result = '') and
      ((aControl is TCustomCheckBox) or (aControl is TCustomLabel)) then
      begin
      Result := AccessibleNameFromCaption(aControl.Caption);
      end;
   if (Result = '') and (aControl.Parent <> nil) then
      begin
      for i := 0 to aControl.Parent.ControlCount - 1 do
         begin
         other := aControl.Parent.Controls[i];
         if (other is TCustomLabel) and
            (other.AccessibleDescription = aControl.AccessibleDescription) then
            begin
            Result := AccessibleNameFromCaption(other.Caption);
            Break;
            end;
         end;
      end;
   if Result = '' then
      begin
      Result := aForm.Caption;
      end;
end;

procedure ShowSettingHelp(const aForm: TCustomForm);
var
   control: TControl;
   help: TfrmSettingHelp;
begin
   if GHelpIsOpen or (aForm = nil) then
      begin
      Exit;
      end;
   control := HelpedControl(FindControlAtPosition(Mouse.CursorPos, True), aForm);
   if control = nil then
      begin
      control := HelpedControl(Screen.ActiveControl, aForm);
      end;
   if control = nil then
      begin
      Exit;
      end;

   GHelpIsOpen := True;
   try
      Application.CancelHint;
      help := TfrmSettingHelp.Create(nil);
      try
         help.Caption          := SettingName(control, aForm);
         help.btnClose.Caption := SDeliveryClose;
         help.memHelp.Text     := control.AccessibleDescription;
         (* Owned by the window it was opened from, so it cannot fall behind it
           and the keyboard goes back there. *)
         help.PopupMode   := pmExplicit;
         help.PopupParent := aForm;
         help.ShowModal;
      finally
         help.Free;
      end;
   finally
      GHelpIsOpen := False;
   end;
end;

end.
