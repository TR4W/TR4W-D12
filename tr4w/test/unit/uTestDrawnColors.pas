unit uTestDrawnColors;
{$I ..\..\src\tr4w.inc}

(* THE COLORS TR4W DRAWS WITH, LIGHT AND DARK -- issue 408 step 2.

  Light is pinned to the values it had before there was a Dark. Dark is held to
  one rule, that text reads (MIN_TEXT_CONTRAST), over every main window element
  and the pairs of the other windows, with TR4W's own colors.

  SetDrawingDark is what macOS says through uMacAppearance; here the test says
  it, and says False again before it ends. *)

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
   end;

implementation

uses
   Classes, SysUtils, Graphics, Forms,
   VC,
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

procedure TDrawnColorsTests.RunAllTests;
begin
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
end;

end.
