unit uWindowSnap;
{$I tr4w.inc}

(* EDGE SNAPPING, AS ARITHMETIC AND NOTHING ELSE.

  A window being dragged goes flush when it comes within SNAP pixels of an
  edge. That rule used to live inside TTR4WMainForm.WMWindowPosChanging, which
  meant it could only ever be exercised by a Win32 message -- and it now has
  TWO callers that arrive by different routes:

    the CAPTION drag   the system's own move loop, seen as LM_WINDOWPOSCHANGING
                       (Windows only -- no other widget set sends it)

    the BODY drag      TTR4WMainForm's own mouse handlers, which work
                       everywhere and are what a window with no title bar is
                       moved by

  ONE COPY, because two would drift and the drift would be invisible: an
  operator would find that dragging by the title bar snapped and dragging by
  the body did not, or that they snapped to positions eight pixels apart.

  PLAIN INTEGERS FOR THE SNAP. This unit links no LCL and no Windows, so the
  rule is unit-testable without booting a form. The saved-layout decision
  below (RelocatedWindowSaveRect) takes Types.TRect, named in full: in FPC
  that is the same type as Windows.TRect (types.pp declares
  TRect = Windows.TRect on Windows), so MainUnit passes its rects unchanged.

  A NOTE ON WHAT IS *NOT* SYMMETRIC HERE, carried over deliberately rather
  than tidied: the near edges snap to the WORK AREA's left and top, the far
  edges to its right and bottom. The original snapped the near edges to
  literal 0 instead. On a primary monitor with a bottom or right taskbar those
  are the same number, which is why it never showed; with a taskbar docked
  LEFT or TOP, 0 puts the window UNDERNEATH it. Using the work area on all
  four edges is what the far-edge arms already did. *)

interface

uses
   Types;   (* TRect -- the RTL's, no LCL *)

const
   { Pixels. The harness Test-MainWindowEvents.ps1 carries this number too. }
   WINDOW_SNAP_DISTANCE = 20;

(* Adjusts aLeft/aTop in place when they are within aSnap of a work-area edge.

  aWidth/aHeight must be the size in the SAME coordinate space as aLeft/aTop
  and the work area -- see the note at the message-handler call site, where
  they come off the message rather than off the form, because the two differ
  on Windows by the invisible resize border. *)
procedure SnapWindowToEdges(var aLeft: integer; var aTop: integer;
                            const aWidth: integer; const aHeight: integer;
                            const aWorkLeft: integer; const aWorkTop: integer;
                            const aWorkRight: integer; const aWorkBottom: integer;
                            const aSnap: integer = WINDOW_SNAP_DISTANCE);

(* A WINDOW NO BIGGER THAN ITS WORK AREA (issues 465 and 492).

  aWidth/aHeight are the FORM's size as the LCL holds it -- the client, on
  Windows -- and aFrameWidth/aFrameHeight what the window adds around it
  (frame, title bar, menu bar). Each is reduced, in place, only when the
  whole window would not fit the work area. A window that fits is NEVER
  resized: only its position can be wrong, and that is not this routine's
  business -- TCustomForm.MakeFullyVisible slides it inside the work area.

  NEVER A SLIVER (issue 492, the Function keys window cut to 1 px high): the
  result is never below the smaller of the window's own size and the floor
  (aMinWidth/aMinHeight -- the form's Constraints, or a fixed floor). Where the
  work area is smaller than that, the window stays taller than it and the
  slide keeps the top edge, so the title bar stays reachable. *)
procedure CapWindowSizeToWorkArea(var aWidth: integer; var aHeight: integer;
                                  const aFrameWidth: integer;
                                  const aFrameHeight: integer;
                                  const aWorkWidth: integer;
                                  const aWorkHeight: integer;
                                  const aMinWidth: integer = 1;
                                  const aMinHeight: integer = 1);

(* IS A MEASURED WINDOW FRAME BELIEVABLE? aSide is the distance from the
  window's left edge to its client area, aTitleBand from its top edge (title
  bar, menu and top border). A real frame is small: 0 (no frame) up to aMaxSide
  at the side, and a title band at least as thick as the side and at most
  aMaxTitle. A reading taken before the window is really where the LCL says
  it is gives nonsense -- 257 and 662 for the Function keys window on the GUI
  VM, issue 492 -- and is not believed. *)
function FrameReadingIsBelievable(const aSide: integer; const aTitleBand: integer;
                                  const aMaxSide: integer;
                                  const aMaxTitle: integer): boolean;

const
   (* A saved window size smaller than this is not a size anyone chose: it is
     damage (the 1 px high Function keys window a build of issue 492 saved),
     and the window opens at its designed size instead. Client pixels. *)
   PLAUSIBLE_WINDOW_MIN_WIDTH  = 50;
   PLAUSIBLE_WINDOW_MIN_HEIGHT = 20;

function SavedWindowSizeIsPlausible(const aWidth: integer;
                                    const aHeight: integer): boolean;

(* ARE THESE THE SAME WINDOW PLACEMENT -- POSITION AND SIZE?

  Moved here from MainUnit with RelocatedWindowSaveRect, its one decision.
  It compared Left and Top ONLY and was called PositionsMatch, so a window the
  operator had RESIZED but not moved read as untouched; resizing it is
  touching it. The tolerance applies to the size too: a placement that lands
  a pixel or two out is the same placement, not a change worth writing. *)
const
   BOUNDS_MATCH_TOLERANCE = 5;   (* px *)

function BoundsMatch(const A, B: Types.TRect): boolean;

(* WHICH RECT IS SAVED FOR AN OPEN WINDOW, AND IS IT STILL "RELOCATED"?

  A window whose saved monitor was absent at start-up is moved on screen by
  MainUnit.EnsureRectOnScreen, which remembers the operator's ORIGINAL rect
  (aOrig) and the rect TR4W put it at (aPlaced). Until the operator touches
  it, the file keeps aOrig, so the layout comes back when that monitor does.

  THE QUESTION "HAS THE OPERATOR MOVED IT?" IS ASKED AGAINST aPlaced, NEVER
  AGAINST WHAT WAS LAST SAVED. The saved rect becomes aOrig on the first save,
  so comparing the live rect with it made the answer alternate every call
  (orig, live, orig, ...) and the 5-second autosave rewrote tr4w.json every
  tick, keeping an off-screen rect (2026-12-19).

    minimised (aIconic)          the state is unchanged -- a minimised window
                                 is not a moved one: aOrig while relocated,
                                 else aSaved (a minimised rect is a sentinel)
    relocated, live = placed     aOrig; still relocated
    relocated, live <> placed    aLive; no longer relocated (the operator
                                 moved or resized it, so it is his choice)
    not relocated                aLive *)
function RelocatedWindowSaveRect(const aRelocated: boolean;
                                 const aIconic: boolean;
                                 const aPlaced: Types.TRect;
                                 const aOrig: Types.TRect;
                                 const aLive: Types.TRect;
                                 const aSaved: Types.TRect;
                                 out aStillRelocated: boolean): Types.TRect;

implementation

uses
   Math;   (* Min, Max -- the RTL's, no LCL *)

function FrameReadingIsBelievable(const aSide: integer; const aTitleBand: integer;
                                  const aMaxSide: integer;
                                  const aMaxTitle: integer): boolean;
begin
   Result := (aSide >= 0)          and
             (aSide <= aMaxSide)   and
             (aTitleBand >= aSide) and
             (aTitleBand <= aMaxTitle);
end;

function BoundsMatch(const A, B: Types.TRect): boolean;
begin
   Result := (Abs(A.Left   - B.Left)   <= BOUNDS_MATCH_TOLERANCE) and
             (Abs(A.Top    - B.Top)    <= BOUNDS_MATCH_TOLERANCE) and
             (Abs(A.Right  - B.Right)  <= BOUNDS_MATCH_TOLERANCE) and
             (Abs(A.Bottom - B.Bottom) <= BOUNDS_MATCH_TOLERANCE);
end;

function RelocatedWindowSaveRect(const aRelocated: boolean;
                                 const aIconic: boolean;
                                 const aPlaced: Types.TRect;
                                 const aOrig: Types.TRect;
                                 const aLive: Types.TRect;
                                 const aSaved: Types.TRect;
                                 out aStillRelocated: boolean): Types.TRect;
begin
   aStillRelocated := aRelocated;
   if aIconic and aRelocated then
      begin
      Result := aOrig;
      end
   else if aIconic then
      begin
      Result := aSaved;
      end
   else if aRelocated and BoundsMatch(aLive, aPlaced) then
      begin
      Result := aOrig;
      end
   else
      begin
      aStillRelocated := False;
      Result := aLive;
      end;
end;

function SavedWindowSizeIsPlausible(const aWidth: integer;
                                    const aHeight: integer): boolean;
begin
   Result := (aWidth  >= PLAUSIBLE_WINDOW_MIN_WIDTH) and
             (aHeight >= PLAUSIBLE_WINDOW_MIN_HEIGHT);
end;

procedure CapWindowSizeToWorkArea(var aWidth: integer; var aHeight: integer;
                                  const aFrameWidth: integer;
                                  const aFrameHeight: integer;
                                  const aWorkWidth: integer;
                                  const aWorkHeight: integer;
                                  const aMinWidth: integer;
                                  const aMinHeight: integer);
var
   floorW, floorH: integer;
begin
   (* The floor never GROWS a window: a window already smaller than it keeps
     its own size. *)
   floorW := Max(1, Min(aWidth, aMinWidth));
   floorH := Max(1, Min(aHeight, aMinHeight));

   if aWidth + aFrameWidth > aWorkWidth then
      begin
      aWidth := Max(floorW, aWorkWidth - aFrameWidth);
      end;

   if aHeight + aFrameHeight > aWorkHeight then
      begin
      aHeight := Max(floorH, aWorkHeight - aFrameHeight);
      end;
end;

procedure SnapWindowToEdges(var aLeft: integer; var aTop: integer;
                            const aWidth: integer; const aHeight: integer;
                            const aWorkLeft: integer; const aWorkTop: integer;
                            const aWorkRight: integer; const aWorkBottom: integer;
                            const aSnap: integer);
begin
   if Abs(aLeft - aWorkLeft) < aSnap then
      begin
      aLeft := aWorkLeft;
      end;

   if Abs(aTop - aWorkTop) < aSnap then
      begin
      aTop := aWorkTop;
      end;

   (* THE FAR EDGES NEED THE SIZE, and that is why a programmatic move does
     not snap on them. SetWindowPos(..., SWP_NOSIZE) leaves cx and cy at
     whatever the caller happened to pass -- documented as ignored, usually
     zero -- so the distance comes out a screen width wrong. That is the RIGHT
     outcome: a saved window position restored at start-up should land where
     it was saved, not be pulled to an edge. It is only worth knowing before
     treating a programmatic move as a test of these two arms. *)
   if Abs(aWorkBottom - (aTop + aHeight)) < aSnap then
      begin
      aTop := aWorkBottom - aHeight;
      end;

   if Abs(aWorkRight - (aLeft + aWidth)) < aSnap then
      begin
      aLeft := aWorkRight - aWidth;
      end;
end;

end.
