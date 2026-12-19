unit uTestWindowSnap;
{$I ..\..\src\tr4w.inc}

(* THE EDGE-SNAP RULE, PINNED.

  It is pure arithmetic on six integers, so it is testable without a form, a
  widget set or a message -- which it was NOT while it lived inside
  WMWindowPosChanging. The only check it ever had was Test-MainWindowEvents
  driving a real window with SetWindowPos, and that harness needs a built
  binary, a staged contest and a visible desktop.

  Two callers share this now (the caption drag via LM_WINDOWPOSCHANGING, the
  body drag via the form's own mouse handlers), which is the reason the rule
  had to come out of the message handler at all -- and the reason it is worth
  pinning: a change made for one path silently applies to the other. *)

interface

uses
   Types,
   uTR4WTestFramework;

type
   TTestWindowSnap = class(TTestCase)
   protected
      procedure TestNearLeftSnapsFlush;
      procedure TestNearTopSnapsFlush;
      procedure TestMidScreenIsLeftAlone;
      procedure TestJustOutsideRangeIsLeftAlone;
      procedure TestFarEdgesSnapUsingTheSize;
      procedure TestSnapsToWorkAreaNotToZero;
      procedure TestOvershootSnapsBack;
      procedure TestZeroSizeCannotReachFarEdges;
      (* CapWindowSizeToWorkArea -- issues 465 and 492. *)
      procedure TestAWindowThatFitsIsNotResized;
      procedure TestATallWindowIsCappedWithItsFrame;
      procedure TestAWideWindowIsCappedWithItsFrame;
      procedure TestAnExactFitIsNotResized;
      procedure TestTheCapNeverGoesBelowOnePixel;
      (* The regression the GUI VM found in the first fix (issue 492). *)
      procedure TestANonsenseFrameReadingIsNotBelieved;
      procedure TestTheFunctionKeysWindowIsNeverShrunk;
      procedure TestTheCapNeverGoesBelowTheFloor;
      procedure TestTheFloorNeverGrowsASmallWindow;
      procedure TestAOnePixelSavedSizeIsNotPlausible;
      (* RelocatedWindowSaveRect -- the layout flip-flop, 2026-12-19. *)
      procedure CheckRect(const aExpected, aActual: Types.TRect;
                          const aWhat: string);
      procedure TestTheSameLiveRectGivesTheSameAnswerTwice;
      procedure TestAnUntouchedRelocatedWindowSavesItsOriginal;
      procedure TestAMovedRelocatedWindowAdoptsWhereItIs;
      procedure TestANotRelocatedWindowSavesWhereItIs;
      procedure TestAMinimisedWindowChangesNothing;
      procedure TestBoundsMatchTolerance;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   uWindowSnap;

const
   { A 1920x1080 screen with a 40px taskbar along the bottom. }
   WL = 0;
   WT = 0;
   WR = 1920;
   WB = 1040;

   { A window the size the main form actually is. }
   FW = 1028;
   FH = 700;

procedure TTestWindowSnap.TestNearLeftSnapsFlush;
var
   l, t: integer;
begin
   l := 15;          // inside SNAP (20) of the left edge
   t := 400;
   SnapWindowToEdges(l, t, FW, FH, WL, WT, WR, WB);
   CheckEquals(WL,  l, 'left snapped flush');
   CheckEquals(400, t, 'top untouched');
end;

procedure TTestWindowSnap.TestNearTopSnapsFlush;
var
   l, t: integer;
begin
   l := 400;
   t := 19;
   SnapWindowToEdges(l, t, FW, FH, WL, WT, WR, WB);
   CheckEquals(400, l, 'left untouched');
   CheckEquals(WT,  t, 'top snapped flush');
end;

procedure TTestWindowSnap.TestMidScreenIsLeftAlone;
var
   l, t: integer;
begin
   (* THE CONTROL CASE. A rule that snaps everything looks identical to a
     rule that works, until a window will not sit where it is put. *)
   l := 500;
   t := 300;
   SnapWindowToEdges(l, t, FW, FH, WL, WT, WR, WB);
   CheckEquals(500, l, 'left untouched mid-screen');
   CheckEquals(300, t, 'top untouched mid-screen');
end;

procedure TTestWindowSnap.TestJustOutsideRangeIsLeftAlone;
var
   l, t: integer;
begin
   (* THE BOUNDARY IS EXCLUSIVE: < SNAP, not <=. Pinned because an off-by-one
     here is invisible on screen and would only ever show as "it snaps from
     one pixel further away than it used to". *)
   l := WINDOW_SNAP_DISTANCE;
   t := WINDOW_SNAP_DISTANCE;
   SnapWindowToEdges(l, t, FW, FH, WL, WT, WR, WB);
   CheckEquals(WINDOW_SNAP_DISTANCE, l, 'exactly SNAP away does not snap');
   CheckEquals(WINDOW_SNAP_DISTANCE, t, 'exactly SNAP away does not snap');
end;

procedure TTestWindowSnap.TestFarEdgesSnapUsingTheSize;
var
   l, t: integer;
begin
   (* The far arms are the ones that need aWidth/aHeight, and they are why a
     programmatic SetWindowPos with SWP_NOSIZE does not snap. *)
   l := WR - FW - 5;
   t := WB - FH - 5;
   SnapWindowToEdges(l, t, FW, FH, WL, WT, WR, WB);
   CheckEquals(WR - FW, l, 'right edge flush with the work area');
   CheckEquals(WB - FH, t, 'bottom edge flush with the work area');
end;

procedure TTestWindowSnap.TestSnapsToWorkAreaNotToZero;
var
   l, t: integer;
begin
   (* THE ORIGINAL SNAPPED THE NEAR EDGES TO LITERAL 0.

     With a taskbar docked LEFT or TOP the work area does not start at 0, and
     0 puts the window UNDERNEATH the taskbar. It never showed because the
     usual taskbar is along the bottom, where work.Left is 0 and the two
     answers agree. This is the case that tells them apart: a 120px taskbar
     on the left. *)
   l := 130;         // 10 px inside the work area's left edge
   t := 500;
   SnapWindowToEdges(l, t, FW, FH, 120, WT, WR, WB);
   CheckEquals(120, l, 'snaps to the work area, not under the taskbar');
end;

procedure TTestWindowSnap.TestOvershootSnapsBack;
var
   l, t: integer;
begin
   (* Dragged slightly PAST the edge -- negative, or beyond the far side. The
     rule is a distance, so it pulls back as well as forward. *)
   l := -8;
   t := WB - FH + 9;
   SnapWindowToEdges(l, t, FW, FH, WL, WT, WR, WB);
   CheckEquals(WL,      l, 'pulled back from off-screen left');
   CheckEquals(WB - FH, t, 'pulled back from below the work area');
end;

procedure TTestWindowSnap.TestZeroSizeCannotReachFarEdges;
var
   l, t: integer;
begin
   (* A NOSIZE message leaves cx and cy at zero, and this pins that such a
     move is NOT snapped to the far edges -- the behaviour the harness
     header and the unit both describe. A window restored to a saved
     position must land where it was saved. *)
   l := 500;
   t := 300;
   SnapWindowToEdges(l, t, 0, 0, WL, WT, WR, WB);
   CheckEquals(500, l, 'a sizeless move is not pulled to the right edge');
   CheckEquals(300, t, 'a sizeless move is not pulled to the bottom edge');
end;

(* THE GUI VM'S SCREEN (issue 492): 1280x800, a 48 px taskbar, so a work area
  1280x752. Edit QSO measured 661x710 outside (its frame about 16x39), which
  FITS: the cap must leave it alone and only the position was wrong. *)
procedure TTestWindowSnap.TestAWindowThatFitsIsNotResized;
var
   w, h: integer;
begin
   w := 645;
   h := 671;
   CapWindowSizeToWorkArea(w, h, 16, 39, 1280, 752);
   CheckEquals(645, w, 'a window that fits keeps its width');
   CheckEquals(671, h, 'a window that fits keeps its height');
end;

procedure TTestWindowSnap.TestATallWindowIsCappedWithItsFrame;
var
   w, h: integer;
begin
   (* 900 of client plus 39 of frame cannot fit 752: the client gets what the
     work area leaves after the frame, so the title bar AND the bottom edge
     can both be on screen. *)
   w := 552;
   h := 900;
   CapWindowSizeToWorkArea(w, h, 16, 39, 1280, 752);
   CheckEquals(552, w, 'width untouched');
   CheckEquals(752 - 39, h, 'height capped to the work area less the frame');
end;

procedure TTestWindowSnap.TestAWideWindowIsCappedWithItsFrame;
var
   w, h: integer;
begin
   w := 1400;
   h := 300;
   CapWindowSizeToWorkArea(w, h, 16, 39, 1280, 752);
   CheckEquals(1280 - 16, w, 'width capped to the work area less the frame');
   CheckEquals(300, h, 'height untouched');
end;

procedure TTestWindowSnap.TestAnExactFitIsNotResized;
var
   w, h: integer;
begin
   (* The boundary: a window exactly as tall as the work area fits. *)
   w := 1280 - 16;
   h := 752 - 39;
   CapWindowSizeToWorkArea(w, h, 16, 39, 1280, 752);
   CheckEquals(1280 - 16, w, 'an exact width fit is kept');
   CheckEquals(752 - 39, h, 'an exact height fit is kept');
end;

procedure TTestWindowSnap.TestTheCapNeverGoesBelowOnePixel;
var
   w, h: integer;
begin
   (* A frame wider than a (broken or not yet known) work area must not
     produce a zero or negative size. *)
   w := 200;
   h := 200;
   CapWindowSizeToWorkArea(w, h, 16, 39, 10, 20);
   CheckEquals(1, w, 'width floored at 1');
   CheckEquals(1, h, 'height floored at 1');
end;

procedure TTestWindowSnap.TestANonsenseFrameReadingIsNotBelieved;
begin
   (* What ClientOrigin gave for the Function keys window before it was
     shown: a 257 px side and a 662 px title band. *)
   CheckFalse(FrameReadingIsBelievable(257, 662, 32, 160), 'the VM reading is nonsense');
   CheckTrue(FrameReadingIsBelievable(8, 31, 32, 160), 'a Windows 11 frame');
   CheckTrue(FrameReadingIsBelievable(3, 26, 32, 160), 'a dialog frame (Edit QSO, measured)');
   CheckTrue(FrameReadingIsBelievable(0, 0, 32, 160), 'no frame at all (NO CAPTION)');
   CheckFalse(FrameReadingIsBelievable(-1, 30, 32, 160), 'a negative side');
   CheckFalse(FrameReadingIsBelievable(8, 4, 32, 160), 'a title band thinner than the side');
end;

procedure TTestWindowSnap.TestTheFunctionKeysWindowIsNeverShrunk;
var
   w, h, side, titleBand: integer;
begin
   (* 782x70 under the main window, 1280x752 work area. The bad reading is
     not believed, so the typical frame (8 a side, 31 title) is used, and the
     window fits: it is not resized at all. *)
   side := 257;
   titleBand := 662;
   if not FrameReadingIsBelievable(side, titleBand, 32, 160) then
      begin
      side := 8;
      titleBand := 31;
      end;
   w := 782;
   h := 70;
   CapWindowSizeToWorkArea(w, h, 2 * side, titleBand + side, 1280, 752, 100, 40);
   CheckEquals(782, w, 'Function keys keeps its width');
   CheckEquals(70, h, 'Function keys keeps its height');
end;

procedure TTestWindowSnap.TestTheCapNeverGoesBelowTheFloor;
var
   w, h: integer;
begin
   (* Even handed a frame larger than the work area, a window is never cut
     below its floor -- here the Rotator's Constraints, 552x376. *)
   w := 552;
   h := 376;
   CapWindowSizeToWorkArea(w, h, 514, 919, 1280, 752, 552, 376);
   CheckEquals(552, w, 'width held at the floor');
   CheckEquals(376, h, 'height held at the floor');

   (* A work area smaller than the floor: the window stays at the floor (the
     slide then keeps its top edge on screen). *)
   w := 900;
   h := 900;
   CapWindowSizeToWorkArea(w, h, 16, 39, 500, 300, 552, 376);
   CheckEquals(552, w, 'a tiny work area caps the width at the floor');
   CheckEquals(376, h, 'a tiny work area caps the height at the floor');
end;

procedure TTestWindowSnap.TestTheFloorNeverGrowsASmallWindow;
var
   w, h: integer;
begin
   (* The floor is a limit on shrinking, not a minimum size: a window
     already smaller than it keeps its own size. *)
   w := 60;
   h := 30;
   CapWindowSizeToWorkArea(w, h, 2000, 2000, 1280, 752, 100, 40);
   CheckEquals(60, w, 'a narrow window is not widened');
   CheckEquals(30, h, 'a short window is not heightened');
end;

procedure TTestWindowSnap.TestAOnePixelSavedSizeIsNotPlausible;
begin
   CheckFalse(SavedWindowSizeIsPlausible(766, 1), 'the 1 px high Function keys save');
   CheckFalse(SavedWindowSizeIsPlausible(1, 300), 'a 1 px wide save');
   CheckTrue(SavedWindowSizeIsPlausible(782, 70), 'the Function keys window as it should be');
   CheckTrue(SavedWindowSizeIsPlausible(600, 40), 'the Function keys designed size');
   CheckTrue(SavedWindowSizeIsPlausible(PLAUSIBLE_WINDOW_MIN_WIDTH,
                                        PLAUSIBLE_WINDOW_MIN_HEIGHT), 'the boundary is plausible');
end;

(* NY4I's tr4w.json on 2026-12-19: the SCP window saved at (2300,852), on a
  monitor that was not there, rescued to (40,40). *)
function OrigR: Types.TRect;
begin
   Result := Types.Rect(2300, 852, 2700, 1152);
end;

function PlacedR: Types.TRect;
begin
   Result := Types.Rect(40, 40, 440, 340);
end;

function MovedR: Types.TRect;
begin
   Result := Types.Rect(300, 200, 700, 500);
end;

procedure TTestWindowSnap.CheckRect(const aExpected, aActual: Types.TRect;
                                    const aWhat: string);
begin
   CheckEquals(aExpected.Left,   aActual.Left,   aWhat + ' (left)');
   CheckEquals(aExpected.Top,    aActual.Top,    aWhat + ' (top)');
   CheckEquals(aExpected.Right,  aActual.Right,  aWhat + ' (right)');
   CheckEquals(aExpected.Bottom, aActual.Bottom, aWhat + ' (bottom)');
end;

procedure TTestWindowSnap.TestTheSameLiveRectGivesTheSameAnswerTwice;
var
   saved: Types.TRect;
   first: Types.TRect;
   second: Types.TRect;
   still: boolean;
begin
   (* THE FLIP-FLOP. The window has not moved, so two saves in a row -- the
     autosave tick calls the save twice -- must agree. Each call is handed the
     previous call's answer as the saved rect, exactly as MainUnit does. *)
   saved := PlacedR;
   first := RelocatedWindowSaveRect(True, False, PlacedR, OrigR, PlacedR,
                                    saved, still);
   CheckTrue(still, 'first save: still relocated');
   second := RelocatedWindowSaveRect(still, False, PlacedR, OrigR, PlacedR,
                                     first, still);
   CheckTrue(still, 'second save: still relocated');
   CheckRect(first, second, 'the same live rect gives the same saved rect');
end;

procedure TTestWindowSnap.TestAnUntouchedRelocatedWindowSavesItsOriginal;
var
   saved: Types.TRect;
   still: boolean;
   i: integer;
begin
   saved := PlacedR;
   for i := 1 to 4 do
      begin
      saved := RelocatedWindowSaveRect(True, False, PlacedR, OrigR, PlacedR,
                                       saved, still);
      CheckRect(OrigR, saved, 'an untouched relocated window saves its original');
      CheckTrue(still, 'and stays relocated');
      end;
   (* Within the 5 px tolerance is still untouched. *)
   saved := RelocatedWindowSaveRect(True, False, PlacedR, OrigR,
                                    Types.Rect(43, 42, 443, 342), saved, still);
   CheckRect(OrigR, saved, 'a 3 px landing difference is not a move');
   CheckTrue(still, 'and is still relocated');
end;

procedure TTestWindowSnap.TestAMovedRelocatedWindowAdoptsWhereItIs;
var
   saved: Types.TRect;
   still: boolean;
begin
   saved := RelocatedWindowSaveRect(True, False, PlacedR, OrigR, MovedR,
                                    OrigR, still);
   CheckRect(MovedR, saved, 'a moved window saves where the operator put it');
   CheckFalse(still, 'and is no longer relocated');
   (* A resize in place is a touch too. *)
   saved := RelocatedWindowSaveRect(True, False, PlacedR, OrigR,
                                    Types.Rect(40, 40, 600, 340), OrigR, still);
   CheckEquals(600, saved.Right, 'a resized window saves its new size');
   CheckFalse(still, 'a resize clears relocated');
end;

procedure TTestWindowSnap.TestANotRelocatedWindowSavesWhereItIs;
var
   saved: Types.TRect;
   still: boolean;
begin
   saved := RelocatedWindowSaveRect(False, False, PlacedR, OrigR, MovedR,
                                    PlacedR, still);
   CheckRect(MovedR, saved, 'a window never relocated saves where it is');
   CheckFalse(still, 'and is not relocated');
   (* Negative coordinates: a monitor left of the primary (issue #739). *)
   saved := RelocatedWindowSaveRect(False, False, PlacedR, OrigR,
                                    Types.Rect(-1500, 100, -1100, 400), PlacedR,
                                    still);
   CheckEquals(-1500, saved.Left, 'a negative X is saved');
end;

procedure TTestWindowSnap.TestAMinimisedWindowChangesNothing;
var
   saved: Types.TRect;
   sentinel: Types.TRect;
   still: boolean;
begin
   sentinel := Types.Rect(-32000, -32000, -31840, -31972);
   saved := RelocatedWindowSaveRect(False, True, PlacedR, OrigR, sentinel,
                                    MovedR, still);
   CheckRect(MovedR, saved, 'a minimised window keeps its saved rect');
   CheckFalse(still, 'not relocated stays not relocated');

   saved := RelocatedWindowSaveRect(True, True, PlacedR, OrigR, sentinel,
                                    PlacedR, still);
   CheckRect(OrigR, saved, 'a minimised relocated window saves its original');
   CheckTrue(still, 'and a minimise is not a move');
end;

procedure TTestWindowSnap.TestBoundsMatchTolerance;
begin
   CheckTrue(BoundsMatch(PlacedR, Types.Rect(45, 45, 445, 345)),
             '5 px on every side is the same placement');
   CheckFalse(BoundsMatch(PlacedR, Types.Rect(46, 40, 440, 340)),
              '6 px is a different placement');
   CheckFalse(BoundsMatch(PlacedR, Types.Rect(40, 40, 440, 346)),
              'a 6 px taller window is a different placement');
end;

procedure TTestWindowSnap.RunAllTests;
begin
   TestTheSameLiveRectGivesTheSameAnswerTwice;
   TestAnUntouchedRelocatedWindowSavesItsOriginal;
   TestAMovedRelocatedWindowAdoptsWhereItIs;
   TestANotRelocatedWindowSavesWhereItIs;
   TestAMinimisedWindowChangesNothing;
   TestBoundsMatchTolerance;
   TestANonsenseFrameReadingIsNotBelieved;
   TestTheFunctionKeysWindowIsNeverShrunk;
   TestTheCapNeverGoesBelowTheFloor;
   TestTheFloorNeverGrowsASmallWindow;
   TestAOnePixelSavedSizeIsNotPlausible;
   TestAWindowThatFitsIsNotResized;
   TestATallWindowIsCappedWithItsFrame;
   TestAWideWindowIsCappedWithItsFrame;
   TestAnExactFitIsNotResized;
   TestTheCapNeverGoesBelowOnePixel;
   TestNearLeftSnapsFlush;
   TestNearTopSnapsFlush;
   TestMidScreenIsLeftAlone;
   TestJustOutsideRangeIsLeftAlone;
   TestFarEdgesSnapUsingTheSize;
   TestSnapsToWorkAreaNotToZero;
   TestOvershootSnapsBack;
   TestZeroSizeCannotReachFarEdges;
end;

end.
