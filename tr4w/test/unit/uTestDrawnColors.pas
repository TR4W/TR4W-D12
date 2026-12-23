unit uTestDrawnColors;
{$I ..\..\src\tr4w.inc}

(* THE COLORS TR4W DRAWS WITH, LIGHT AND DARK -- issue 408 step 2.

  Light is pinned to the values it had before there was a Dark. Dark is held to
  one rule, that text reads (MIN_TEXT_CONTRAST), over every main window element
  and the pairs of the other windows, with TR4W's own colors.

  SetDrawingDark is what macOS says through uMacAppearance and Linux through
  DrawAsTheDesktop; here the test says it, and says False again before it ends. *)

interface

uses
   uTR4WTestFramework;

type
   TDrawnColorsTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Reads(const aBack, aFore: longint; const aWhat: string);
      procedure Test_LightIsWhatItWas;
      procedure Test_LightElementsAreTheirPaletteEntries;
      procedure Test_DarkEveryElementReads;
      procedure Test_DarkLiveRulesRead;
      procedure Test_DarkOtherWindowsRead;
      procedure Test_DarkMeaningsStayApart;
      procedure Test_AChosenColorIsKept;
      procedure Test_TheMainWindowTurnsAndTurnsBack;
      procedure Test_AWatcherGoesWithItsWindow;
      procedure Test_OnlyAMacTurnsDark;
      procedure Test_TheKeysAsTheyStart;
      procedure Test_AChosenKeyColorIsKept;
      procedure Test_KeyColorsAreStoredWithTheOthers;
      procedure Test_AnOpenKeyWindowTakesASave;
      procedure Test_TheSampleIsWhatTheKeysShow;
      procedure Test_TheSampleIsWhatAnElementShows;
      procedure Test_LightCanBeAskedForInDark;
      procedure Test_LightWhenItBeganDark;
      procedure Test_WhatALookIsCalled;
      procedure Test_OnlyLinuxAsksTheDesktop;
   end;

implementation

uses
   Classes, SysUtils, Graphics, Forms, Controls, ExtCtrls, StdCtrls,
   VC,
   uJSON,              (* TJSONObject *)
   uRadioConfigStore,
   uRadioConfigApply,  (* ApplyElementColors *)
   uFunctionKeyColors,
   uFunctionKeysForm,
   uPrefsForm,         (* ColorsRowLook *)
   uSettingsModel,     (* maDark *)
   uRemMultWorkState,  (* ContrastRatio, RelativeLuminance *)
   uScoreCellStyle,    (* QuietTextRGB *)
   uLogGrid,           (* LogRowColors *)
   uDupesheet,         (* VDColorsArray *)
   uSpots,             (* BAND_MAP_ROLE_DEFAULTS *)
   uMacAppearance,
   uDrawingDark, uDrawnColors,
   uMainForm, uMainGrids, uElementPanel,
   uTestMainFormHarness;

type
   TElementInfo = array[TMainWindowElement] of TMainWindowElementInfo;

(* TWindows as TR4W starts, whatever another suite left in it. *)
function SetTheDefaults: TElementInfo;
var
   e: TMainWindowElement;
begin
   Result := TElementInfo(TWindows);
   for e := Low(TMainWindowElement) to High(TMainWindowElement) do
      begin
      TWindows[e].mweBackG := DefaultElementBack(e);
      TWindows[e].mweColor := DefaultElementFore(e);
      end;
end;

procedure PutBack(const aSaved: TElementInfo);
var
   e: TMainWindowElement;
begin
   for e := Low(TMainWindowElement) to High(TMainWindowElement) do
      begin
      TWindows[e] := aSaved[e];
      end;
end;

function ElementName(const aElement: TMainWindowElement): string;
begin
   Result := TWindows[aElement].mweName;
end;

procedure TDrawnColorsTests.Reads(const aBack, aFore: longint; const aWhat: string);
var
   ratio: double;
begin
   ratio := ContrastRatio(longint(ColorToRGB(TColor(aBack))), longint(ColorToRGB(TColor(aFore))));
   CheckTrue(ratio >= MIN_TEXT_CONTRAST,
             Format('%s: %.2f:1 for $%.6x on $%.6x', [aWhat, ratio, aFore, aBack]));
end;

procedure TDrawnColorsTests.Test_LightIsWhatItWas;
const
   (* The literal each role's place was drawn in before issue 408. *)
   WAS: array[TColorRole] of TColor = (
      {$IFDEF DARWIN}clForm{$ELSE}clBtnFace{$ENDIF},   (* crMainWindow *)
      clWindow, clWindowText, clBtnFace, clDefault, clRed, clMaroon,
      TColor(15066597),                                (* crCardEdge *)
      clBtnFace, clSilver, clRed, clGray,
      TColor($FFDEC5), TColor($80FFFF), clBlack,       (* crLogSelection, crMatch, crMatchText *)
      clRed, clWhite, clWindowText,                    (* crDupeFill, crDupeText, crWorkedMult *)
      clWhite, clYellow, clDefault, clYellow,          (* the keys, crFlagSet *)
      clBlack, clWhite, clBlue,                        (* the band map *)
      TColor($505050), TColor($C0C0C0));
var
   role: TColorRole;
   c: tr4wColors;
   ours: boolean;
begin
   BeginTest('Test_LightIsWhatItWas');
   CheckFalse(DrawingDark, 'light to begin with');
   for role := Low(TColorRole) to High(TColorRole) do
      begin
      CheckEquals(longint(WAS[role]), longint(RoleColor(role)), Format('role %d', [Ord(role)]));
      end;
   for c := Low(tr4wColors) to High(tr4wColors) do
      begin
      for ours := False to True do
         begin
         CheckEquals(longint(tr4wColorsArray[c]), longint(DrawnFill(c, ours)), tr4wColorsSA[c] + ' as a background');
         CheckEquals(longint(tr4wColorsArray[c]), longint(DrawnInk(c, ours)), tr4wColorsSA[c] + ' as text');
         end;
      end;
   CheckEquals(longint(clBlack), longint(DrawnTextOn(clBlack, clBlack)), 'text is left alone, even black on black');
   CheckEquals(longint(clDefault), longint(DrawnTextOn(clRed, clDefault)), 'and so is no color at all');
   CheckEquals(longint(clMaroon), longint(DrawnHueOn(clBlack, clMaroon)), 'and a hue');
   CheckEquals(longint(clWhite), longint(DrawnFadeTo(clRed, clWhite)), 'and a gradient');
end;

procedure TDrawnColorsTests.Test_LightElementsAreTheirPaletteEntries;
var
   e: TMainWindowElement;
   back, fore: TColor;
begin
   BeginTest('Test_LightElementsAreTheirPaletteEntries');
   for e := Low(TMainWindowElement) to High(TMainWindowElement) do
      begin
      DrawnElement(e, back, fore);
      CheckEquals(longint(tr4wColorsArray[TWindows[e].mweBackG]), longint(back), ElementName(e) + ' background');
      CheckEquals(longint(tr4wColorsArray[TWindows[e].mweColor]), longint(fore), ElementName(e) + ' text');
      end;
end;

procedure TDrawnColorsTests.Test_DarkEveryElementReads;
var
   e: TMainWindowElement;
   back, fore: TColor;
   saved: TElementInfo;
begin
   BeginTest('Test_DarkEveryElementReads');
   saved := SetTheDefaults;
   SetDrawingDark(True);
   try
      for e := Low(TMainWindowElement) to High(TMainWindowElement) do
         begin
         DrawnElement(e, back, fore);
         Reads(longint(back), longint(fore), ElementName(e));
         Reads(longint(back), QuietTextRGB(longint(back), longint(fore)), ElementName(e) + ', disabled');
         if TWindows[e].mweBackG in [trWhite, trBtnFace] then
            begin
            CheckTrue(RelativeLuminance(longint(back)) < 0.05,
                      Format('%s says nothing, and is dark: $%.6x', [ElementName(e), longint(back)]));
            end;
         end;
   finally
      SetDrawingDark(False);
      PutBack(saved);
   end;
end;

procedure TDrawnColorsTests.Test_DarkLiveRulesRead;
var
   saved: TElementInfo;

   procedure Rule(const aElement: TMainWindowElement; const aBack, aFore: tr4wColors; const aWhat: string);
   var
      back, fore: TColor;
   begin
      DrawnElement(aElement, aBack, aFore, back, fore);
      Reads(longint(back), longint(fore), aWhat);
   end;

begin
   BeginTest('Test_DarkLiveRulesRead');
   saved := SetTheDefaults;
   SetDrawingDark(True);
   try
      Rule(mweExchange, trGreen, trBlack, 'the exchange field in search and pounce');
      Rule(mwePTTStatus, trRed, trBlack, 'radio one transmits');
      Rule(mwePTTStatus, trYellow, trBlack, 'radio two transmits');
      Rule(mwePTTStatus, AlertColor, trBlack, 'transmit inhibited');
      Rule(mweWSJTX, trRed, trBlack, 'WSJT-X not connected');
      Rule(mweWSJTX, trGreen, trBlack, 'WSJT-X connected');
      Rule(mweDupeInfoCall, trRed, trBlack, 'dupe info, red');
      Rule(mweDupeInfoCall, trYellow, trBlack, 'dupe info, yellow');
      Rule(mweDupeInfoCall, trLightBlue, trBlack, 'dupe info, light blue');
      Rule(mweRadioOne, trBtnFace, AlertColor, 'a radio not connected');
      Reads(longint(DrawnFill(trBlue)), longint(DrawnTextOn(DrawnFill(trBlue), DrawnInk(trWhite))), 'the band in play');
      Reads(longint(DrawnAlertFill), ReadableTextOn(longint(DrawnAlertFill)), 'the alert color');
      Reads(longint(DrawnFill(trOrange)), ReadableTextOn(longint(DrawnFill(trOrange))), 'contest time left, amber');
   finally
      SetDrawingDark(False);
      PutBack(saved);
   end;
end;

procedure TDrawnColorsTests.Test_DarkOtherWindowsRead;
const
   (* What the DX cluster window writes its lines in (TelnetStringColor). *)
   LINES: array[0..4] of tr4wColors = (trBlack, trBlue, trLightGray, trRed, trOrange);
var
   c: tr4wColors;
   role: TBandMapColorRole;
   i: integer;
   back, fore: TColor;
   rowBack, rowFore: longint;
   deleted, xqso, selected: boolean;
begin
   BeginTest('Test_DarkOtherWindowsRead');
   SetDrawingDark(True);
   try
      for c in LINES do
         begin
         DrawnTextPair(RoleColor(crWindow), c, True, back, fore);
         Reads(longint(back), longint(fore), 'DX cluster, a line in ' + tr4wColorsSA[c]);
         CheckEquals(longint(RoleColor(crWindow)), longint(back), 'on the window itself');
         end;
      DrawnTextPair(DrawnFill(trYellow), trBlack, True, back, fore);
      Reads(longint(back), longint(fore), 'DX cluster, an alert');

      for i := Low(VDColorsArray) to High(VDColorsArray) do
         begin
         DrawnPair(VDColorsArray[i], trBlack, True, True, back, fore);
         Reads(longint(back), longint(fore), Format('dupe sheet, district %d', [i - Ord('0')]));
         end;

      for role := Low(TBandMapColorRole) to High(TBandMapColorRole) do
         begin
         back := DrawnFill(BAND_MAP_ROLE_DEFAULTS[role]);
         Reads(longint(back), longint(DrawnTextOn(back, clWhite)), Format('band map role %d, white text', [Ord(role)]));
         Reads(longint(back), longint(DrawnTextOn(back, clBlack)), Format('band map role %d, black text', [Ord(role)]));
         end;
      Reads(longint(RoleColor(crFreshSpot)), longint(RoleColor(crFreshSpotText)), 'band map, a fresh spot');
      Reads(longint(RoleColor(crWindow)), longint(RoleColor(crRecentSpot)), 'band map, a recent spot');
      Reads(longint(RoleColor(crWindow)), longint(RoleColor(crAgedSpot)), 'band map, an aged spot');
      Reads(longint(RoleColor(crWindow)), longint(RoleColor(crExpiringSpot)), 'band map, a spot about to go');

      for deleted := False to True do
         begin
         for xqso := False to True do
            begin
            for selected := False to True do
               begin
               LogRowColors(deleted, xqso, selected, longint(DrawnFill(trWhite)), longint(DrawnInk(trBlack)),
                            longint(RoleColor(crLogSelection)), rowBack, rowFore);
               Reads(rowBack, rowFore, Format('log row: deleted %s, X-QSO %s, selected %s',
                     [BoolToStr(deleted, True), BoolToStr(xqso, True), BoolToStr(selected, True)]));
               end;
            end;
         end;
      Reads(longint(RoleColor(crGridHeader)), longint(DrawnTextOn(RoleColor(crGridHeader), DrawnInk(trBlack))), 'log heading');
      Reads(longint(RoleColor(crMatch)), longint(RoleColor(crMatchText)), 'log, the part that matches');

      Reads(longint(RoleColor(crKey)), longint(RoleColor(crKeyText)), 'a function key');
      Reads(longint(RoleColor(crKeyMiddle)), longint(RoleColor(crKeyText)), 'F5 to F8');
      Reads(longint(RoleColor(crDupeFill)), longint(RoleColor(crDupeText)), 'a possible call that is a dupe');

      for c in [trLightBlue, trBtnFace] do
         begin
         back := DrawnFill(c);
         Reads(longint(back), longint(DrawnTextOn(back, clDefault)), 'radio window on ' + tr4wColorsSA[c]);
         Reads(longint(back), QuietTextRGB(longint(back), longint(DrawnTextOn(back, clDefault))),
               'radio window, the other VFO on ' + tr4wColorsSA[c]);
         fore := DrawnTextOn(back, RoleColor(crErrorText));
         Reads(longint(back), longint(fore), 'radio window, its status on ' + tr4wColorsSA[c]);
         CheckEquals(longint(RoleColor(crErrorText)), longint(fore), 'and the status is still red');
         end;
      Reads(longint(RoleColor(crFlagSet)), longint(DrawnTextOn(RoleColor(crFlagSet), clDefault)), 'radio window, SPLIT on');
      Reads(longint(RoleColor(crWindow)), longint(RoleColor(crWarningText)), 'a warning');
      Reads(longint(RoleColor(crWindow)), longint(DrawnHueOn(RoleColor(crWindow), RGBToColor(150, 0, 100))), 'an external logger''s state');
   finally
      SetDrawingDark(False);
   end;
end;

(* Colors that say different things in Light say them in Dark too. *)
procedure TDrawnColorsTests.Test_DarkMeaningsStayApart;
const
   MEANINGS: array[0..6] of tr4wColors =
      (trRed, trYellow, trOrange, trGreen, trBlue, trLightBlue, trMagenta);
   APART = 60;

   function Distance(const a, b: TColor): double;
   begin
      Result := Sqrt(Sqr(Red(a) - Red(b)) + Sqr(Green(a) - Green(b)) + Sqr(Blue(a) - Blue(b)));
   end;

var
   i, k: integer;
begin
   BeginTest('Test_DarkMeaningsStayApart');
   SetDrawingDark(True);
   try
      for i := Low(MEANINGS) to High(MEANINGS) do
         begin
         for k := i + 1 to High(MEANINGS) do
            begin
            CheckTrue(Distance(DrawnFill(MEANINGS[i]), DrawnFill(MEANINGS[k])) >= APART,
                      tr4wColorsSA[MEANINGS[i]] + ' and ' + tr4wColorsSA[MEANINGS[k]] + ' as backgrounds');
            if MEANINGS[i] <> MEANINGS[k] then
               begin
               CheckTrue(Distance(DrawnInk(MEANINGS[i]), DrawnInk(MEANINGS[k])) >= APART,
                         tr4wColorsSA[MEANINGS[i]] + ' and ' + tr4wColorsSA[MEANINGS[k]] + ' as text');
               end;
            end;
         CheckTrue(Distance(DrawnFill(MEANINGS[i]), DrawnFill(trBtnFace)) >= 50,
                   tr4wColorsSA[MEANINGS[i]] + ' and the window');
         end;
   finally
      SetDrawingDark(False);
   end;
end;

procedure TDrawnColorsTests.Test_AChosenColorIsKept;
var
   saved: TElementInfo;
   savedAlert: tr4wColors;
   back, fore: TColor;
   c: tr4wColors;
begin
   BeginTest('Test_AChosenColorIsKept');
   saved := SetTheDefaults;
   savedAlert := AlertColor;
   SetDrawingDark(True);
   try
      for c := Low(tr4wColors) to High(tr4wColors) do
         begin
         (* mweClock is black on the button face. *)
         if c in [trBtnFace, trHighlight] then
            begin
            Continue;   (* the system's, tested below *)
            end;
         TWindows[mweClock].mweBackG := c;
         TWindows[mweClock].mweColor := trBlack;
         DrawnElement(mweClock, back, fore);
         CheckEquals(longint(tr4wColorsArray[c]), longint(back), tr4wColorsSA[c] + ' background, as chosen');
         Reads(longint(back), longint(fore), 'and its text');

         if c <> trBlack then
            begin
            TWindows[mweClock].mweBackG := trBtnFace;
            TWindows[mweClock].mweColor := c;
            DrawnElement(mweClock, back, fore);
            CheckEquals(longint(tr4wColorsArray[c]), longint(fore), tr4wColorsSA[c] + ' text, as chosen');
            Reads(longint(back), longint(fore), 'and its background');
            end;
         end;

      TWindows[mweClock].mweBackG := trBlack;
      TWindows[mweClock].mweColor := trBlue;
      DrawnElement(mweClock, back, fore);
      CheckEquals(longint(tr4wColorsArray[trBlack]), longint(back), 'both chosen: the background');
      CheckEquals(longint(tr4wColorsArray[trBlue]), longint(fore), 'both chosen: the text');

      TWindows[mweCall].mweBackG := trBtnFace;
      DrawnElement(mweCall, back, fore);
      CheckEquals(longint(DrawnFill(trBtnFace)), longint(back), 'BTNFACE is the window, whoever picks it');

      AlertColor := trBlue;
      DrawnElement(mweRadioOne, trBtnFace, AlertColor, back, fore);
      CheckEquals(longint(tr4wColorsArray[trBlue]), longint(fore), 'an ALERT COLOR of his own');
      Reads(longint(back), longint(fore), 'and what it stands on');
      CheckEquals(longint(tr4wColorsArray[trBlue]), longint(DrawnAlertFill), 'as a background too');
   finally
      AlertColor := savedAlert;
      SetDrawingDark(False);
      PutBack(saved);
   end;
end;

(* The streamed form, with the grids bound: what a change of the setting does to
  an open window. *)
procedure TDrawnColorsTests.Test_TheMainWindowTurnsAndTurnsBack;
var
   saved: TElementInfo;
   form: TColor;
   clock: TColor;
   ink: TColor;

   function Panel(const aName: string): TElementPanel;
   begin
      Result := TR4WMainForm.FindComponent(AnsiString(aName)) as TElementPanel;
   end;

begin
   BeginTest('Test_TheMainWindowTurnsAndTurnsBack');
   saved := SetTheDefaults;
   EnsureTestMainForm;
   TR4WMainForm.HandleNeeded;
   BindMainGrids;
   HighlightTotalsColumn(4);
   try
      SetDrawingDark(True);    (* each panel bound now takes its colors *)
      SetDrawingDark(False);
      form  := TR4WMainForm.Color;
      clock := Panel('pnlTotalCell_0_0').Color;
      ink   := Panel('pnlTotalCell_0_0').Font.Color;
      CheckEquals(longint(RoleColor(crMainWindow)), longint(form), 'light');

      SetDrawingDark(True);
      CheckEquals(longint(RoleColor(crMainWindow)), longint(TR4WMainForm.Color), 'the window turned dark');
      CheckTrue(TR4WMainForm.Color <> form, 'which is another color');
      Reads(longint(Panel('pnlTotalCell_0_0').Color), longint(Panel('pnlTotalCell_0_0').Font.Color), 'a totals cell');
      CheckEquals(longint(DrawnFill(trBlue)), longint(Panel('pnlTotalHead_4').Color), 'the band in play is still marked');
      CheckEquals(longint(DrawnFill(trWhite)), longint(TR4WMainForm.pnlQSONumber.Color), 'an element that was white');
      CheckEquals(longint(TR4WMainForm.Color), longint(TR4WMainForm.pnlTopBand.Color), 'the bands follow the window');

      SetDrawingDark(False);
      CheckEquals(longint(form), longint(TR4WMainForm.Color), 'and light again');
      CheckEquals(longint(clock), longint(Panel('pnlTotalCell_0_0').Color), 'the cell');
      CheckEquals(longint(ink), longint(Panel('pnlTotalCell_0_0').Font.Color), 'its text');
      CheckEquals(longint(clDefault), longint(TR4WMainForm.pnlDate.BevelColor), 'and the groove is the widget set''s');
   finally
      SetDrawingDark(False);
      ReleaseTestMainForm;
      PutBack(saved);
   end;
end;

type
   TCounter = class(TComponent)
   public
      Calls: integer;
      procedure Apply(Sender: TObject);
   end;

procedure TCounter.Apply(Sender: TObject);
begin
   Inc(Calls);
end;

procedure TDrawnColorsTests.Test_AWatcherGoesWithItsWindow;
var
   a, b, c: TCounter;
begin
   BeginTest('Test_AWatcherGoesWithItsWindow');
   a := TCounter.Create(nil);
   b := TCounter.Create(nil);
   c := TCounter.Create(nil);
   try
      WatchDrawingDark(a, a.Apply);
      WatchDrawingDark(b, b.Apply);
      WatchDrawingDark(c, c.Apply);
      CheckEquals(1, a.Calls, 'called as it begins to watch');
      SetDrawingDark(True);
      CheckEquals(2, a.Calls, 'and at the change');
      SetDrawingDark(True);
      CheckEquals(2, a.Calls, 'not when nothing changed');
      FreeAndNil(b);
      SetDrawingDark(False);
      CheckEquals(3, a.Calls, 'the first still hears, the middle one gone');
      CheckEquals(3, c.Calls, 'and the last');
   finally
      SetDrawingDark(False);
      a.Free;
      b.Free;
      c.Free;
   end;
end;

procedure TDrawnColorsTests.Test_OnlyAMacTurnsDark;
begin
   BeginTest('Test_OnlyAMacTurnsDark');
   {$IFDEF DARWIN}
   CheckTrue(MacAppearanceOffered, 'here it may');
   {$ELSE}
   ApplyMacAppearance(maDark);
   CheckFalse(DrawingDark, 'the setting does nothing here');
   FollowMacAppearance;
   CheckFalse(DrawingDark, 'nor does the tick');
   {$ENDIF}
end;

type
   TKeyColors = array[TFunctionKeyGroup] of TFunctionKeyColorPair;

const
   (* What the window drew before the keys had rows of their own. *)
   KEY_ROLE: array[TFunctionKeyGroup] of TColorRole = (crKey, crKeyMiddle);

procedure SetKeys(const aGroup: TFunctionKeyGroup; const aBack, aFore: tr4wColors);
begin
   FunctionKeyColors[aGroup].Back := aBack;
   FunctionKeyColors[aGroup].Fore := aFore;
end;

(* Every group as TR4W starts; the answer is what was in force. *)
function SetTheKeyDefaults: TKeyColors;
var
   g: TFunctionKeyGroup;
begin
   Result := TKeyColors(FunctionKeyColors);
   for g := Low(TFunctionKeyGroup) to High(TFunctionKeyGroup) do
      begin
      FunctionKeyColors[g] := FUNCTION_KEY_DEFAULTS[g];
      end;
end;

procedure PutKeysBack(const aSaved: TKeyColors);
var
   g: TFunctionKeyGroup;
begin
   for g := Low(TFunctionKeyGroup) to High(TFunctionKeyGroup) do
      begin
      FunctionKeyColors[g] := aSaved[g];
      end;
end;

(* The key window, with its labels, and never shown. The answer: made here. *)
function EnsureKeyWindow: boolean;
begin
   Application.Initialize;
   Result := TR4WFunctionKeysForm = nil;
   if Result then
      begin
      CreateTR4WFunctionKeysWindow;
      end;
   TR4WFunctionKeysForm.HandleShow(nil);
end;

(* The key's panel, and the text of the label on it. *)
procedure KeyShows(const aPanel: TPanel; out aBack, aFore: TColor);
var
   i: integer;
begin
   aBack := aPanel.Color;
   aFore := clNone;
   for i := 0 to aPanel.ControlCount - 1 do
      begin
      if aPanel.Controls[i] is TLabel then
         begin
         aFore := TLabel(aPanel.Controls[i]).Font.Color;
         end;
      end;
end;

procedure TDrawnColorsTests.Test_TheKeysAsTheyStart;
var
   saved: TKeyColors;
   g: TFunctionKeyGroup;
   back, fore: TColor;
   k: integer;
begin
   BeginTest('Test_TheKeysAsTheyStart');
   CheckTrue(FUNCTION_KEY_DEFAULTS[fkgOuter].Back = trWhite, 'F1 to F4 and F9 to F12 start WHITE');
   CheckTrue(FUNCTION_KEY_DEFAULTS[fkgMiddle].Back = trYellow, 'F5 to F8 start YELLOW');
   for k := 112 to 123 do
      begin
      CheckTrue((FunctionKeyGroupOf(k) = fkgMiddle) = (k in [116..119]), Format('the group of key %d', [k]));
      end;
   for g := Low(TFunctionKeyGroup) to High(TFunctionKeyGroup) do
      begin
      CheckTrue(FUNCTION_KEY_DEFAULTS[g].Fore = trBlack, FUNCTION_KEY_COLOR_NAMES[g] + ' text starts BLACK');
      (* The palette's WHITE and YELLOW are the literals the window drew. *)
      CheckEquals(longint(RoleColor(KEY_ROLE[g])), longint(tr4wColorsArray[FUNCTION_KEY_DEFAULTS[g].Back]),
                  FUNCTION_KEY_COLOR_NAMES[g] + ', the name of its color');
      end;

   saved := SetTheKeyDefaults;
   try
      for g := Low(TFunctionKeyGroup) to High(TFunctionKeyGroup) do
         begin
         DrawnFunctionKey(g, back, fore);
         CheckEquals(longint(RoleColor(KEY_ROLE[g])), longint(back), FUNCTION_KEY_COLOR_NAMES[g] + ' in Light');
         CheckEquals(longint(clDefault), longint(fore), 'and its text, which is no color said');
         SetDrawingDark(True);
         DrawnFunctionKey(g, back, fore);
         CheckEquals(longint(RoleColor(KEY_ROLE[g])), longint(back), FUNCTION_KEY_COLOR_NAMES[g] + ' in Dark');
         CheckEquals(longint(RoleColor(crKeyText)), longint(fore), 'and its text');
         SetDrawingDark(False);
         end;
   finally
      SetDrawingDark(False);
      PutKeysBack(saved);
   end;
end;

procedure TDrawnColorsTests.Test_AChosenKeyColorIsKept;
var
   saved: TKeyColors;
   g: TFunctionKeyGroup;
   c: tr4wColors;
   back, fore: TColor;
   what: string;
begin
   BeginTest('Test_AChosenKeyColorIsKept');
   saved := SetTheKeyDefaults;
   try
      for g := Low(TFunctionKeyGroup) to High(TFunctionKeyGroup) do
         begin
         for c := Low(tr4wColors) to High(tr4wColors) do
            begin
            what := FUNCTION_KEY_COLOR_NAMES[g] + ', ' + tr4wColorsSA[c];
            if c <> FUNCTION_KEY_DEFAULTS[g].Back then
               begin
               SetKeys(g, c, trBlack);
               DrawnFunctionKey(g, back, fore);
               CheckEquals(longint(tr4wColorsArray[c]), longint(back), what + ' background, Light');
               CheckEquals(longint(tr4wColorsArray[trBlack]), longint(fore), what + ' background, Light, its text');
               SetDrawingDark(True);
               DrawnFunctionKey(g, back, fore);
               if not (c in [trBtnFace, trHighlight]) then
                  begin
                  CheckEquals(longint(tr4wColorsArray[c]), longint(back), what + ' background, Dark');
                  end;
               Reads(longint(back), longint(fore), what + ' background, Dark');
               SetDrawingDark(False);
               end;

            if c <> trBlack then
               begin
               SetKeys(g, FUNCTION_KEY_DEFAULTS[g].Back, c);
               DrawnFunctionKey(g, back, fore);
               CheckEquals(longint(tr4wColorsArray[FUNCTION_KEY_DEFAULTS[g].Back]), longint(back), what + ' text, Light, its background');
               CheckEquals(longint(tr4wColorsArray[c]), longint(fore), what + ' text, Light');
               SetDrawingDark(True);
               DrawnFunctionKey(g, back, fore);
               if not (c in [trBtnFace, trHighlight]) then
                  begin
                  CheckEquals(longint(tr4wColorsArray[c]), longint(fore), what + ' text, Dark');
                  end;
               Reads(longint(back), longint(fore), what + ' text, Dark');
               SetDrawingDark(False);
               end;
            end;

         SetDrawingDark(True);
         SetKeys(g, FUNCTION_KEY_DEFAULTS[g].Back, trWhite);
         DrawnFunctionKey(g, back, fore);
         CheckEquals(longint(RoleColor(KEY_ROLE[g])), longint(back), 'WHITE text leaves the key its own dark color');
         SetKeys(g, trBlue, trBlack);
         SetKeys(g, trGreen, trRed);
         DrawnFunctionKey(g, back, fore);
         CheckEquals(longint(tr4wColorsArray[trGreen]), longint(back), 'both chosen: the background');
         CheckEquals(longint(tr4wColorsArray[trRed]), longint(fore), 'both chosen: the text');
         SetDrawingDark(False);
         end;
   finally
      SetDrawingDark(False);
      PutKeysBack(saved);
   end;
end;

(* Out of one store as JSON and into another, then into the program. *)
procedure TDrawnColorsTests.Test_KeyColorsAreStoredWithTheOthers;
var
   saved: TKeyColors;
   savedElements: TElementInfo;
   first, second: TRadioConfigStore;
   root: TJSONObject;
begin
   BeginTest('Test_KeyColorsAreStoredWithTheOthers');
   saved := SetTheKeyDefaults;
   savedElements := SetTheDefaults;
   first  := TRadioConfigStore.Create;
   second := TRadioConfigStore.Create;
   root   := nil;
   try
      (* As TPrefsForm.SaveColorRows writes every row, by its name. *)
      first.SetElementColors(TWindows[mweClock].mweName, 'BLUE', 'YELLOW');
      first.SetElementColors(FUNCTION_KEY_COLOR_NAMES[fkgMiddle], 'WHITE', 'GREEN');
      root := first.SaveToJSON;
      second.LoadFromJSON(root);
      CheckEquals(2, second.ColorCount, 'both rows came back');

      ApplyElementColors(second);
      CheckTrue(TWindows[mweClock].mweColor = trBlue, 'an element, beside it');
      CheckTrue(FunctionKeyColors[fkgMiddle].Fore = trWhite, 'F5 to F8, the text');
      CheckTrue(FunctionKeyColors[fkgMiddle].Back = trGreen, 'F5 to F8, the background');
      CheckTrue((FunctionKeyColors[fkgOuter].Fore = trBlack) and (FunctionKeyColors[fkgOuter].Back = trWhite),
                'a file that says nothing of the other keys leaves them as they start');

      second.SetElementColors(FUNCTION_KEY_COLOR_NAMES[fkgMiddle], 'RED', 'NO SUCH COLOR');
      ApplyElementColors(second);
      CheckTrue(FunctionKeyColors[fkgMiddle].Fore = trRed, 'the half that is a color is taken');
      CheckTrue(FunctionKeyColors[fkgMiddle].Back = trGreen, 'the half that is not leaves it alone');
   finally
      root.Free;
      first.Free;
      second.Free;
      PutBack(savedElements);
      PutKeysBack(saved);
   end;
end;

procedure TDrawnColorsTests.Test_AnOpenKeyWindowTakesASave;
var
   saved: TKeyColors;
   savedElements: TElementInfo;
   store: TRadioConfigStore;
   made: boolean;
   back, fore: TColor;
begin
   BeginTest('Test_AnOpenKeyWindowTakesASave');
   saved := SetTheKeyDefaults;
   savedElements := SetTheDefaults;
   store := TRadioConfigStore.Create;
   EnsureTestMainForm;
   TR4WMainForm.HandleNeeded;
   BindMainGrids;
   made := EnsureKeyWindow;
   try
      KeyShows(TR4WFunctionKeysForm.pnlF1, back, fore);
      CheckEquals(longint(clWhite), longint(back), 'F1 to begin with');
      CheckEquals(longint(clDefault), longint(fore), 'and its text');

      store.SetElementColors(FUNCTION_KEY_COLOR_NAMES[fkgOuter], 'WHITE', 'BLUE');
      ApplyElementColors(store);   (* what Save calls *)
      KeyShows(TR4WFunctionKeysForm.pnlF1, back, fore);
      CheckEquals(longint(tr4wColorsArray[trBlue]), longint(back), 'F1 after the Save');
      CheckEquals(longint(tr4wColorsArray[trWhite]), longint(fore), 'and its text');
      KeyShows(TR4WFunctionKeysForm.pnlF12, back, fore);
      CheckEquals(longint(tr4wColorsArray[trBlue]), longint(back), 'F12 is in the same group');
      KeyShows(TR4WFunctionKeysForm.pnlF5, back, fore);
      CheckEquals(longint(clYellow), longint(back), 'F5 is not');
      CheckEquals(longint(clDefault), longint(fore), 'nor is its text');

      store.SetElementColors(FUNCTION_KEY_COLOR_NAMES[fkgOuter], 'BLACK', 'WHITE');
      ApplyElementColors(store);
      KeyShows(TR4WFunctionKeysForm.pnlF1, back, fore);
      CheckEquals(longint(clWhite), longint(back), 'and back');
      CheckEquals(longint(clDefault), longint(fore), 'to exactly what it was');
   finally
      store.Free;
      if made then
         begin
         FreeAndNil(TR4WFunctionKeysForm);
         end;
      ReleaseTestMainForm;
      PutBack(savedElements);
      PutKeysBack(saved);
   end;
end;

(* Every pair of colors, both groups, both looks: the sample, asked for while the
  program draws light, against the window drawn in that look. *)
procedure TDrawnColorsTests.Test_TheSampleIsWhatTheKeysShow;
var
   saved: TKeyColors;
   made: boolean;
   g: TFunctionKeyGroup;
   b, f: tr4wColors;
   dark: boolean;
   back, fore, sampleBack, sampleFore: TColor;
   panel: TPanel;
   wrong: string;
   pairs: integer;
begin
   BeginTest('Test_TheSampleIsWhatTheKeysShow');
   saved := SetTheKeyDefaults;
   made  := EnsureKeyWindow;
   wrong := '';
   pairs := 0;
   try
      for g := Low(TFunctionKeyGroup) to High(TFunctionKeyGroup) do
         begin
         panel := TR4WFunctionKeysForm.pnlF1;
         if g = fkgMiddle then
            begin
            panel := TR4WFunctionKeysForm.pnlF5;
            end;
         for b := Low(tr4wColors) to High(tr4wColors) do
            begin
            for f := Low(tr4wColors) to High(tr4wColors) do
               begin
               SetKeys(g, b, f);
               for dark := False to True do
                  begin
                  if not ColorsRowLook(FUNCTION_KEY_COLOR_NAMES[g], tr4wColorsSA[f], tr4wColorsSA[b],
                                       dark, sampleBack, sampleFore) then
                     begin
                     wrong := wrong + ' no sample';
                     end;
                  SetDrawingDark(dark);
                  TR4WFunctionKeysForm.ApplyDrawnColors(nil);
                  KeyShows(panel, back, fore);
                  SetDrawingDark(False);
                  if fore = clDefault then
                     begin
                     fore := clWindowText;
                     end;
                  Inc(pairs);
                  if (ColorToRGB(back) <> ColorToRGB(sampleBack)) or (ColorToRGB(fore) <> ColorToRGB(sampleFore)) then
                     begin
                     wrong := wrong + Format(' %s on %s, dark %s;', [tr4wColorsSA[f], tr4wColorsSA[b], BoolToStr(dark, True)]);
                     end;
                  end;
               end;
            end;
         end;
      CheckTrue(pairs > 1000, 'every pair was drawn');
      CheckEquals('', wrong, 'pairs whose sample is not what the key shows');
      CheckFalse(ColorsRowLook(FUNCTION_KEY_COLOR_NAMES[fkgOuter], 'BLACK', 'WHI', True, back, fore),
                 'half a color name has no sample');
      CheckFalse(ColorsRowLook('NO SUCH ROW', 'BLACK', 'WHITE', True, back, fore), 'nor has an unknown row');
   finally
      SetDrawingDark(False);
      if made then
         begin
         FreeAndNil(TR4WFunctionKeysForm);
         end;
      PutKeysBack(saved);
   end;
end;

(* In Dark, asked for in Light, is what DrawnElement gives once it is dark; and
  asking has not turned anything. *)
procedure TDrawnColorsTests.Test_TheSampleIsWhatAnElementShows;
var
   saved: TElementInfo;
   e: TMainWindowElement;
   c: tr4wColors;
   back, fore, sampleBack, sampleFore: TColor;

   procedure Compare(const aWhat: string);
   var
      dark: boolean;
   begin
      if TWindows[e].mweName = '' then
         begin
         Exit;   (* it has no row *)
         end;
      for dark := False to True do
         begin
         CheckTrue(ColorsRowLook(TWindows[e].mweName, tr4wColorsSA[TWindows[e].mweColor],
                                 tr4wColorsSA[TWindows[e].mweBackG], dark, sampleBack, sampleFore), aWhat);
         CheckFalse(DrawingDark, 'asking turned nothing');
         SetDrawingDark(dark);
         DrawnElement(e, back, fore);
         SetDrawingDark(False);
         CheckEquals(longint(ColorToRGB(back)), longint(ColorToRGB(sampleBack)), aWhat + ', background');
         CheckEquals(longint(ColorToRGB(fore)), longint(ColorToRGB(sampleFore)), aWhat + ', text');
         end;
   end;

begin
   BeginTest('Test_TheSampleIsWhatAnElementShows');
   saved := SetTheDefaults;
   try
      for e := Low(TMainWindowElement) to High(TMainWindowElement) do
         begin
         Compare(ElementName(e));
         end;
      e := mweClock;
      for c := Low(tr4wColors) to High(tr4wColors) do
         begin
         TWindows[e].mweBackG := c;
         Compare('the clock on ' + tr4wColorsSA[c]);
         end;
   finally
      SetDrawingDark(False);
      PutBack(saved);
   end;
end;

(* Sample shows Light in Dark too, a system color included: what the system said
  while the program was light. *)
procedure TDrawnColorsTests.Test_LightCanBeAskedForInDark;
var
   back, fore, darkBack, darkFore: TColor;
   lightText: longint;
begin
   BeginTest('Test_LightCanBeAskedForInDark');
   SetDrawingDark(False);
   lightText := longint(ColorToRGB(clWindowText));
   CheckEquals(longint(clBtnFace), longint(LightSystemColor(clBtnFace)), 'drawing light it is the color itself');
   SetDrawingDark(True);
   try
      CheckEquals(longint(ColorToRGB(clBtnFace)), longint(LightSystemColor(clBtnFace)), 'and in Dark, its light value');
      CheckEquals(longint(clRed), longint(LightSystemColor(clRed)), 'a color of its own stays');
      ColorsRowLook(FUNCTION_KEY_COLOR_NAMES[fkgOuter], 'BLACK', 'WHITE', False, back, fore);
      CheckEquals(longint(clWhite), longint(back), 'the keys in Light, asked for in Dark');
      CheckEquals(lightText, longint(fore), 'and their text');
      ColorsRowLook(FUNCTION_KEY_COLOR_NAMES[fkgOuter], 'BLACK', 'WHITE', True, darkBack, darkFore);
      CheckEquals(longint(RoleColor(crKey)), longint(darkBack), 'and in Dark');
   finally
      SetDrawingDark(False);
   end;
end;

(* A dark Linux desktop: the program never drew light, and Sample still has to
  show a light row. FIRST, because any other test says "light" once. *)
procedure TDrawnColorsTests.Test_LightWhenItBeganDark;
const
   ASKED: array[0..1] of TColor = (clBtnFace, clHighlight);
var
   i: integer;
   back, fore: TColor;
begin
   BeginTest('Test_LightWhenItBeganDark');
   SetDrawingDark(True);
   try
      CheckFalse(IsDarkLook(LightSystemColor(clBtnFace), LightSystemColor(clWindowText)),
                 'the light surface under the light text is a light look');
      for i := Low(ASKED) to High(ASKED) do
         begin
         CheckTrue(LightSystemColor(ASKED[i]) <> ASKED[i], 'a value and not the name of a dark color');
         end;
      ColorsRowLook(ElementName(mweClock), 'BLACK', 'BTNFACE', False, back, fore);
      Reads(longint(back), longint(fore), 'Sample, BLACK on BTNFACE');
      CheckFalse(IsDarkLook(back, fore), 'and it is light');
   finally
      SetDrawingDark(False);
   end;
end;

procedure TDrawnColorsTests.Test_WhatALookIsCalled;
begin
   BeginTest('Test_WhatALookIsCalled');
   CheckFalse(IsDarkLook(clWhite, clBlack), 'black on white');
   CheckTrue(IsDarkLook(clBlack, clWhite), 'white on black');
   CheckTrue(IsDarkLook($3F3F3F, $DADADA), 'light gray on dark gray');
   CheckTrue(IsDarkLook($362B00, $969483), 'a blue-gray theme with muted text');
   CheckFalse(IsDarkLook($E3F6FD, $837B65), 'and its light sister');
   CheckFalse(IsDarkLook($C0C0C0, $000000), 'a gray window with black text');
   CheckTrue(IsDarkLook($000000, $00FFFF), 'high contrast, yellow on black');
   CheckTrue(IsDarkLook($800000, $FFFFFF), 'white on navy');
   CheckFalse(IsDarkLook(clGray, clGray), 'one color for both says nothing: light');
end;

procedure TDrawnColorsTests.Test_OnlyLinuxAsksTheDesktop;
begin
   BeginTest('Test_OnlyLinuxAsksTheDesktop');
   {$IFDEF WINDOWS}
   CheckFalse(CanDrawDark, 'Windows draws light');
   {$ELSE}
   CheckTrue(CanDrawDark, 'macOS and Linux can draw dark');
   {$ENDIF}
   DrawAsTheDesktop;
   try
      {$IFDEF LINUX}
      CheckTrue(DrawingDark = IsDarkLook(clWindow, clWindowText), 'as the desktop does');
      {$ELSE}
      CheckFalse(DrawingDark, 'the desktop is not asked');
      {$ENDIF}
   finally
      SetDrawingDark(False);
   end;
end;

procedure TDrawnColorsTests.RunAllTests;
begin
   Test_LightWhenItBeganDark;
   Test_WhatALookIsCalled;
   Test_OnlyLinuxAsksTheDesktop;
   Test_LightIsWhatItWas;
   Test_LightElementsAreTheirPaletteEntries;
   Test_DarkEveryElementReads;
   Test_DarkLiveRulesRead;
   Test_DarkOtherWindowsRead;
   Test_DarkMeaningsStayApart;
   Test_AChosenColorIsKept;
   Test_TheMainWindowTurnsAndTurnsBack;
   Test_AWatcherGoesWithItsWindow;
   Test_OnlyAMacTurnsDark;
   Test_TheKeysAsTheyStart;
   Test_AChosenKeyColorIsKept;
   Test_KeyColorsAreStoredWithTheOthers;
   Test_AnOpenKeyWindowTakesASave;
   Test_TheSampleIsWhatTheKeysShow;
   Test_TheSampleIsWhatAnElementShows;
   Test_LightCanBeAskedForInDark;
end;

end.
