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

(* THE NOTE AT THE TOP OF A WINDOW THAT CHOOSES PARKS -- issues 301, 516 and
  517; lifted out of uNewContestForm by issue 524, when "Parks of this log"
  became its second user.

  A tip in the hint colors; a CAUTION, the same with a warning sign, for what is
  still to be given; or a PROBLEM in the operator's Alert Color, which keeps OK
  disabled and frames the box it is about. The window owns the controls and
  places them; this says how they look and how tall the text is. *)
unit uAlertNote;

{$I ..\..\tr4w.inc}

interface

uses
   Controls, ExtCtrls, StdCtrls;

type
   TNoteKind = (nkTip, nkCaution, nkProblem);

const
   (* The frame around the box a problem is about, 96 DPI. *)
   ALERT_FRAME_96 = 3;

(* aSign stands at the left of aText in aPanel and is shown for a caution and a
  problem. *)
procedure ShowNote(aPanel: TPanel; aSign, aText: TLabel; const aCaption: string;
                   aKind: TNoteKind);

(* AROUND aBox, on whatever aBox stands on; hidden for no box, or a hidden one.
  A frame, because a drop-down's own color is the widget set's to ignore. *)
procedure FrameTheBox(aFrame: TShape; aBox: TControl);

(* AS TALL AS THE TEXT WRAPS at its present width, and never under aLeast
  (issue 301). The widget set's own wrapping: it exists once the label's window
  does, and aLeast stands until then. *)
function NoteTextHeight(aText: TLabel; aLeast: integer): integer;

implementation

uses
   Graphics, Math,
   uLCLFormHelpers,    (* TextHeightInFont, ControlPreferredSize *)
   uDrawnColors,       (* DrawnAlertFill -- light or dark, issue 408 *)
   uRemMultWorkState;  (* ContrastRatio *)

const
   ALERT_SIGN = #$26A0;

(* THE COLOR IS READ EACH TIME, from the operator's settings as they are now:
  the first New Contest of a start runs before they are loaded, and shows the
  default. The text is WHITE where white reads at all on it, else black: on the
  default red black measures the higher contrast and NY4I could not read it. *)
procedure ShowNote(aPanel: TPanel; aSign, aText: TLabel; const aCaption: string;
                   aKind: TNoteKind);
const
   (* WCAG's least contrast for bold or large text. *)
   MIN_BOLD_CONTRAST = 3.0;
begin
   aText.Caption := UTF8Encode(aCaption);
   if aKind = nkProblem then
      begin
      aPanel.Color     := DrawnAlertFill;
      aText.Font.Color := clWhite;
      if ContrastRatio(ColorToRGB(aPanel.Color), RGB_WHITE) < MIN_BOLD_CONTRAST then
         begin
         aText.Font.Color := clBlack;
         end;
      aText.Font.Style := [fsBold];
      end
   else
      begin
      aPanel.Color     := clInfoBk;
      aText.Font.Color := clDefault;
      aText.Font.Style := [];
      end;
   aSign.Caption     := UTF8Encode(ALERT_SIGN);
   aSign.Font.Color  := aText.Font.Color;
   aSign.Font.Height := -2 * TextHeightInFont(aText.Font, 'W');
   (* The sign takes its room at the left, the text has the rest. *)
   aSign.Visible := aKind <> nkTip;
end;

procedure FrameTheBox(aFrame: TShape; aBox: TControl);
var
   room: integer;
begin
   if (aBox = nil) or (not aBox.Visible) then
      begin
      aFrame.Visible := False;
      Exit;
      end;

   room := aFrame.Scale96ToForm(ALERT_FRAME_96);
   aFrame.Parent := aBox.Parent;
   aFrame.SetBounds(aBox.Left - room, aBox.Top - room,
                    aBox.Width + (2 * room), aBox.Height + (2 * room));
   aFrame.Pen.Color   := DrawnAlertFill;
   aFrame.Pen.Width   := room;
   aFrame.Brush.Style := bsClear;
   aFrame.Visible := True;
end;

function NoteTextHeight(aText: TLabel; aLeast: integer): integer;
var
   w, h: integer;
begin
   Result := aLeast;
   if aText.Caption <> '' then
      begin
      (* A measurement taken before the handle existed answered 0 and may be
        cached; ask afresh. *)
      aText.InvalidatePreferredSize;
      ControlPreferredSize(aText, w, h);
      Result := Max(aLeast, h);
      end;
end;

end.
