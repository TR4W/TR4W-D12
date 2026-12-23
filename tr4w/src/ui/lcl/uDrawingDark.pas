unit uDrawingDark;

(* IS THE PROGRAM DRAWING DARK, AND WHO MUST DRAW AGAIN WHEN THAT CHANGES
  (issue 408 step 2).

  uMacAppearance says so on macOS, after it has told AppKit. Nothing says so on
  Windows or Linux, which therefore always draw as they did. A test may say so
  on any platform; it must put False back.

  The colors are uDrawnColors'. This is a unit of its own, with only the LCL and
  leaves under it, so that uElementPanel and uSearchBox can ask and
  build/lintlfm still links them.

  MAIN THREAD ONLY: an answer to a change is a repaint. *)

{$I ..\..\tr4w.inc}

interface

uses
   Classes, Graphics;

function DrawingDark: boolean;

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

(* CALLED NOW, AND AT EVERY CHANGE, for as long as aOwner lives. A window that
  gives its controls colors does that in aApply and calls this once, when it is
  created; there is nothing to take off again. *)
procedure WatchDrawingDark(const aOwner: TComponent; const aApply: TNotifyEvent);

implementation

uses
   uScoreCellStyle;   (* QuietTextRGB *)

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
   (* KEPT_COLORS as they were when the program last said "light"; clNone until
     it has. macOS says it as it starts, before a setting is read. *)
   GLightValues: array[0..2] of TColor = (clNone, clNone, clNone);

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
      if (KEPT_COLORS[i] = aColor) and (GLightValues[i] <> clNone) then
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
