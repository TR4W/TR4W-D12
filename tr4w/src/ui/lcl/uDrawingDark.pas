unit uDrawingDark;

(* IS THE PROGRAM DRAWING DARK, AND WHO MUST DRAW AGAIN WHEN THAT CHANGES
  (issue 408 step 2).

  uMacAppearance says so on macOS, after it has told AppKit. On Linux the
  desktop decides, once, as the program starts (DrawAsTheDesktop). Nothing says
  so on Windows, which therefore always draws as it did. A test may say so on any
  platform; it must put False back.

  The colors are uDrawnColors'. This is a unit of its own, with only the LCL and
  leaves under it, so that uElementPanel and uSearchBox can ask and
  build/lintlfm still links them.

  MAIN THREAD ONLY: an answer to a change is a repaint. *)

{$I ..\..\tr4w.inc}

interface

uses
   Classes, Graphics;

function DrawingDark: boolean;

(* Can this program draw dark here at all? Preferences shows how Dark looks only
  then. *)
function CanDrawDark: boolean;

(* THE COLOR OF A HINT OR OF A ROW THAT DOES NOT COUNT: the system's gray, which
  on the Mac's dark windows is 2.3:1 and does not read. There it is the
  window's text moved toward aBack as far as it still reads. *)
function QuietText(const aBack: TColor = clWindow): TColor;

(* A system color as it is while the program draws light. Turned dark, the
  system answers with its dark ones, and what shows how Light looks (Preferences
  > Colors) must not. Drawing light, aColor itself. *)
function LightSystemColor(const aColor: TColor): TColor;

(* Says it, and tells every watcher when it changed. *)
procedure SetDrawingDark(const aDark: boolean);

(* A window whose text is lighter than what it stands on is a dark one. Asked of
  the colors and not of the theme's name: there are hundreds of names. *)
function IsDarkLook(const aBack, aText: TColor): boolean;

(* LINUX: DARK WHERE THE DESKTOP IS DARK (issue 408). gtk draws the standard
  controls in the desktop's theme whatever TR4W does, so TR4W's own colors go
  with it and there is no setting. Elsewhere this does nothing.

  ONCE, after Application.Initialize, and not again when the desktop is switched
  while TR4W runs: the LCL's gtk2 widget set reads the theme's colors as it
  starts and never again (Lazarus 3.0 and 4.8, UpdateSysColorMap in
  gtk2proc.inc), and has no event for a change. TR4W asking again would get the
  same answer. A switch takes a restart. *)
procedure DrawAsTheDesktop;

(* CALLED NOW, AND AT EVERY CHANGE, for as long as aOwner lives. A window that
  gives its controls colors does that in aApply and calls this once, when it is
  created; there is nothing to take off again. *)
procedure WatchDrawingDark(const aOwner: TComponent; const aApply: TNotifyEvent);

implementation

uses
   uRemMultWorkState,   (* RelativeLuminance *)
   uScoreCellStyle;     (* QuietTextRGB *)

type
   (* Owned by the window it watches for, so it goes with the window. The
     watchers are a chain through themselves: no list outlives them, whatever
     the order the units are finalized in. *)
   TDarkWatch = class(TComponent)
   private
      FApply: TNotifyEvent;
      FNext:  TDarkWatch;
   public
      constructor CreateWatch(const aOwner: TComponent; const aApply: TNotifyEvent);
      destructor Destroy; override;
   end;

const
   (* The system colors that LightSystemColor is asked for. *)
   KEPT_COLORS: array[0..2] of TColor = (clBtnFace, clHighlight, clWindowText);

var
   (* KEPT_COLORS as they were when the program last said "light". macOS says it
     as it starts, before a setting is read. On a dark Linux desktop nobody ever
     does, and what its light theme would be is not known: these stand for it. *)
   GLightValues: array[0..2] of TColor = ($F0F0F0, $D77800, $000000);

   GDark:    boolean = False;
   GWatches: TDarkWatch = nil;

constructor TDarkWatch.CreateWatch(const aOwner: TComponent; const aApply: TNotifyEvent);
begin
   inherited Create(aOwner);
   FApply   := aApply;
   FNext    := GWatches;
   GWatches := Self;
end;

destructor TDarkWatch.Destroy;
var
   w: TDarkWatch;
begin
   if GWatches = Self then
      begin
      GWatches := FNext;
      end
   else
      begin
      w := GWatches;
      while w <> nil do
         begin
         if w.FNext = Self then
            begin
            w.FNext := FNext;
            Break;
            end;
         w := w.FNext;
         end;
      end;
   inherited Destroy;
end;

function DrawingDark: boolean;
begin
   Result := GDark;
end;

function CanDrawDark: boolean;
begin
   {$IF DEFINED(DARWIN) OR DEFINED(LINUX)}
   Result := True;
   {$ELSE}
   Result := False;
   {$ENDIF}
end;

function IsDarkLook(const aBack, aText: TColor): boolean;
begin
   Result := RelativeLuminance(longint(ColorToRGB(aBack))) <
             RelativeLuminance(longint(ColorToRGB(aText)));
end;

procedure DrawAsTheDesktop;
begin
   {$IFDEF LINUX}
   SetDrawingDark(IsDarkLook(clWindow, clWindowText));
   {$ENDIF}
end;

function QuietText(const aBack: TColor): TColor;
begin
   Result := clGrayText;
   if GDark then
      begin
      Result := TColor(QuietTextRGB(ColorToRGB(aBack), ColorToRGB(clWindowText)));
      end;
end;

function LightSystemColor(const aColor: TColor): TColor;
var
   i: integer;
begin
   Result := aColor;
   if not GDark then
      begin
      Exit;
      end;
   for i := Low(KEPT_COLORS) to High(KEPT_COLORS) do
      begin
      if KEPT_COLORS[i] = aColor then
         begin
         Result := GLightValues[i];
         end;
      end;
end;

procedure KeepTheLightValues;
var
   i: integer;
begin
   for i := Low(KEPT_COLORS) to High(KEPT_COLORS) do
      begin
      GLightValues[i] := TColor(ColorToRGB(KEPT_COLORS[i]));
      end;
end;

procedure SetDrawingDark(const aDark: boolean);
var
   w:    TDarkWatch;
   next: TDarkWatch;
begin
   if not aDark then
      begin
      KeepTheLightValues;
      end;
   if GDark = aDark then
      begin
      Exit;
      end;
   GDark := aDark;

   w := GWatches;
   while w <> nil do
      begin
      next := w.FNext;
      w.FApply(w.Owner);
      w := next;
      end;
end;

procedure WatchDrawingDark(const aOwner: TComponent; const aApply: TNotifyEvent);
begin
   TDarkWatch.CreateWatch(aOwner, aApply);
   aApply(aOwner);
end;

end.
