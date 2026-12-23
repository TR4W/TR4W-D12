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

(* A CAPTION THAT NAMES ITS INPUT TO WINDOWS UI AUTOMATION (issue 278).

  A TLabel has no window, so a screen reader sees nothing beside an edit and
  reports it unnamed. A TStaticText is a window, and Windows names an edit
  from the window immediately before it in z-order -- but ONLY when that
  window says it is a static, by answering WM_GETDLGCODE with DLGC_STATIC.

  THE LCL WIN32 WIDGET SET ANSWERS DLGC_WANTALLKEYS (4) FOR EVERY WINDOW it
  owns, a TStaticText's STATIC included, and answers it ITSELF: the message
  never reaches the control (win32callback.inc, WM_GETDLGCODE). Measured
  2026-11-13 by the gui-test probe (docs/gui-test/bench-20261113-uia278/):
  the Station page's statics answered 4 and every box was unnamed; a static
  answering $104 named its edit.

  SO THE DIFFERENCE IS A WIDGET-SET CLASS, the LCL's own way to make a control
  behave differently on one platform: TInputCaption registers
  TWin32WSInputCaption (uInputCaptionWin32, which says what it does and why)
  from WSRegisterClass, the pattern components/opengl uses for
  TCustomOpenGLControl. This unit holds no handle and sends no message.

  OFF WINDOWS THIS IS A PLAIN TStaticText: nothing is registered and the
  inherited widget-set class serves it. How the gtk2 and cocoa accessibility
  layers name a field is unmeasured.

  USE IT FOR A CAPTION THAT NAMES AN INPUT: FocusControl set, and streamed
  AFTER its input in the .lfm (the LCL's child list is the reverse of window
  z-order -- see uPrefsForm's Station block). CaptionFocusControl
  pairs it with its input because it IS a TStaticText.

  WHICH CAPTION NAMES WHICH INPUT, and how it is read, is below too: a form, the
  Preferences search and TSearchBox all ask these three routines.

  NEAR-LEAF ON PURPOSE: build/lintlfm and build/lfmload link this unit to
  resolve the class, and they link the LCL and nothing else. Its two other
  dependencies, uInputCaptionWin32 and uCaptionText, use only the LCL. *)
unit uInputCaption;

{$MODE Delphi}
{$MODESWITCH UnicodeStrings}

interface

uses
   Classes, Controls, StdCtrls;

type
   TInputCaption = class(TStaticText)
{$IFDEF WINDOWS}
   protected
      class procedure WSRegisterClass; override;
{$ENDIF}
   end;

(* THE INPUT A CAPTION NAMES: the FocusControl of a TLabel or a TStaticText,
  nil for any other control (or a caption that names nothing).

  TWO CLASSES, because they are two kinds of caption (issue 278). A TLabel is
  painted by its parent and has no window, so Windows UI Automation cannot see
  it and the input beside it reads as unnamed. A TStaticText IS a window (a
  Win32 STATIC), and UIA names an input from the static immediately before it
  in z-order. A form that wants its inputs named on Windows uses TStaticText;
  everything that pairs a caption with its input asks this, so it does not
  care which. *)
function CaptionFocusControl(const aCaption: TControl): TWinControl;

(* THE CAPTION OF THE LABEL THAT NAMES aControl: the sibling TLabel or
  TStaticText whose FocusControl is aControl (CaptionFocusControl)
  -- the LCL's own label-to-input link, the same one
  TPrefsForm.HighlightSearchedRow follows. '' when there is none. *)
function CaptionOfLabelFor(const aControl: TControl): TCaption;

(* A CAPTION AS A NAME: the text as it is drawn (uCaptionText.DisplayedText,
  so '&' markup is gone), with leading spaces and a trailing ':' or space
  dropped -- 'Log level:' becomes 'Log level'. The accessible names and the
  Preferences search rows (TPrefsForm.AddStoreBackedToSearchIndex) are
  both this, so the name a screen reader says and the row search lists
  cannot differ. *)
function AccessibleNameFromCaption(const aCaption: TCaption): TCaption;

implementation

uses
{$IFDEF WINDOWS}
   WSLCLClasses,
   uInputCaptionWin32,
{$ENDIF}
   uCaptionText;   (* DisplayedText -- the caption as it is drawn *)

{$IFDEF WINDOWS}
var
   GRegistered: boolean = False;   (* main thread only, as all form creation is *)

(* CALLED BY THE LCL before the first TInputCaption gets its widget-set class
  (TLCLComponent.NewInstance -> GetWSComponentClass), so the registration is
  in place before any node for this class exists. inherited first: it
  registers TCustomStaticText's own Win32 class, the parent this one's
  run-time class is built against (wslclclasses.pp, CreateVClass). *)
class procedure TInputCaption.WSRegisterClass;
begin
   if GRegistered then
      begin
      Exit;
      end;
   inherited WSRegisterClass;
   RegisterWSComponent(TInputCaption, TWin32WSInputCaption);
   GRegistered := True;
end;
{$ENDIF}

function CaptionFocusControl(const aCaption: TControl): TWinControl;
begin
   Result := nil;
   if aCaption is TLabel then
      begin
      Result := TLabel(aCaption).FocusControl;
      end
   else if aCaption is TStaticText then
      begin
      Result := TStaticText(aCaption).FocusControl;
      end;
end;

(* The caption as an accessible name. Byte-wise on the UTF-8 text, which is
  safe: ' ' and ':' are ASCII and never occur inside a multi-byte sequence. *)
function AccessibleNameFromCaption(const aCaption: TCaption): TCaption;
var
   first, last: integer;
   shown: TCaption;
begin
   shown := DisplayedText(aCaption);
   first := 1;
   last  := Length(shown);
   while (first <= last) and (shown[first] = ' ') do
      begin
      Inc(first);
      end;
   while (last >= first) and ((shown[last] = ' ') or (shown[last] = ':')) do
      begin
      Dec(last);
      end;
   Result := Copy(shown, first, last - first + 1);
end;

function CaptionOfLabelFor(const aControl: TControl): TCaption;
var
   i: integer;
   sibling: TControl;
begin
   Result := '';
   if (aControl = nil) or (aControl.Parent = nil) then
      begin
      Exit;
      end;
   for i := 0 to aControl.Parent.ControlCount - 1 do
      begin
      sibling := aControl.Parent.Controls[i];
      (* A TLabel or a TStaticText -- the Station page's captions are the
        windowed kind, so Windows UI Automation can read them (issue 278). *)
      if CaptionFocusControl(sibling) = aControl then
         begin
         Result := sibling.Caption;
         Exit;
         end;
      end;
end;

initialization
   (* THE STREAMING LOADER RESOLVES A CLASS BY NAME. uPrefsForm's fields give
     it the class today, but a form that adds one without a published field
     would otherwise fail to load at the first of them. *)
   RegisterClass(TInputCaption);

end.
