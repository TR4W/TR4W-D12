unit uDrawnColors;

(* THE COLORS TR4W DRAWS WITH, LIGHT OR DARK (issue 408 step 2). The one place
  that knows a dark color.

  NY4I on the first preview: "Dark mode on the mac looks quite bad". Black text
  stood on a background that had turned dark by itself, and white boxes stayed
  white, because one half of a pair was a fixed color and the other the
  system's. So a pair is asked for as a pair, here.

  LIGHT IS WHAT IT WAS. Drawing light, every function gives back the palette
  entry, the literal or the system color its caller used before. uTestDrawnColors
  pins them.

  A COLOR THE OPERATOR CHOSE IS KEPT in Dark, and only the other half of its
  pair moves, until the text reads (4.5:1). Only TR4W's own colors have a dark
  counterpart. "Chose" means: not what TR4W starts with. BTNFACE and HIGHLIGHT
  are names of system colors, so they follow Dark whoever picked them.

  WHAT HAS A SAMPLE IN PREFERENCES > COLORS CAN BE ASKED FOR IN EITHER LOOK: the
  ...As routines take the colors and the look, and the windows draw through the
  same ones. So a sample cannot differ from its window. *)

{$I ..\..\tr4w.inc}

interface

uses
   Graphics,
   uFunctionKeyColors,   (* TFunctionKeyGroup *)
   VC;                   (* tr4wColors, TMainWindowElement, TWindows *)

type
   (* A color that is TR4W's own and not a palette entry: what was a literal at
     the place that drew it. *)
   TColorRole = (
      crMainWindow,        (* the main window itself *)
      crWindow,            (* a tool window and its lists *)
      crWindowText,
      crControl,           (* a window of panels: the radio window *)
      crPlainText,         (* a control that leaves its text color to the system *)
      crErrorText,
      crWarningText,
      crCardEdge,          (* Preferences: the line round the recorder's card *)
      crGridHeader,
      crGridLine,
      crDeletedText,       (* the log: a deleted QSO *)
      crXQSOText,          (* the log: an X-QSO *)
      crLogSelection,
      crMatch,             (* the log: the part of a call that matches *)
      crMatchText,
      crDupeFill,          (* a possible call that is a dupe *)
      crDupeText,
      crWorkedMult,        (* the fill of a worked remaining multiplier *)
      crKey,               (* function keys F1 to F4 and F9 to F12 *)
      crKeyMiddle,         (* F5 to F8 *)
      crKeyText,
      crFlagSet,           (* the radio window: RIT, XIT or SPLIT is on *)
      crFreshSpot,         (* the band map: a spot of the last two minutes *)
      crFreshSpotText,
      crRecentSpot,        (* the band map: the next step of its age *)
      crAgedSpot,          (* the band map: the gray it fades from *)
      crExpiringSpot       (* the band map: the gray it fades to *)
      );

(* A role's color. *)
function RoleColor(const aRole: TColorRole): TColor;

(* A palette entry as a background and as text. aOurs: TR4W chose it, not the
  operator. *)
function DrawnFill(const aColor: tr4wColors; const aOurs: boolean = True): TColor;
function DrawnInk(const aColor: tr4wColors; const aOurs: boolean = True): TColor;

(* Text of the color aWanted on aBack, or in Dark black or white where that
  would not read. *)
function DrawnTextOn(const aBack, aWanted: TColor): TColor;

(* A palette entry as text on a window of the color aWindow. Text the operator
  chose keeps its color; aBack is then the background it reads on. *)
procedure DrawnTextPair(const aWindow: TColor; const aFore: tr4wColors;
                        const aForeOurs: boolean; out aBack, aInk: TColor);

(* A literal color as text on aBack: in Dark the same hue, lighter, as far as it
  takes to read. For text whose colors tell states apart. *)
function DrawnHueOn(const aBack, aInk: TColor): TColor;

(* The color a gradient from aFrom fades to: aLightTo, and in Dark no fade, so
  that the letter on it reads all the way across. *)
function DrawnFadeTo(const aFrom, aLightTo: TColor): TColor;

(* Both halves of a pair of palette entries. *)
procedure DrawnPair(const aBack, aFore: tr4wColors;
                    const aBackOurs, aForeOurs: boolean;
                    out aDrawnBack, aDrawnFore: TColor);

(* A main window element with the colors aBack and aFore, chosen for it or its
  own, in the look asked for. *)
procedure ElementPairAs(const aDark: boolean; const aElement: TMainWindowElement;
                        const aBack, aFore: tr4wColors;
                        out aDrawnBack, aDrawnFore: TColor);

(* A main window element's own colors. *)
procedure DrawnElement(const aElement: TMainWindowElement;
                       out aBack, aFore: TColor); overload;

(* ...and with the entries one of the live rules put in their place (PTT, a
  dupe, a radio not connected). A rule's color is TR4W's, except an ALERT COLOR
  the operator chose. *)
procedure DrawnElement(const aElement: TMainWindowElement;
                       const aBackNow, aForeNow: tr4wColors;
                       out aBack, aFore: TColor); overload;

(* What an element had before anybody chose anything. *)
function DefaultElementBack(const aElement: TMainWindowElement): tr4wColors;
function DefaultElementFore(const aElement: TMainWindowElement): tr4wColors;

(* THE FUNCTION KEYS (issue 408). A group of keys with the colors aBack and
  aFore, chosen for it or its own, in the look asked for; and as it is now.

  Light, with both colors as TR4W starts: exactly what the keys always were,
  crKey or crKeyMiddle under crKeyText. crKeyText is clDefault there, no color
  said, so BLACK as the default is the window's own text color and not a black
  that a dark Linux theme never had. Once either is chosen, both are what their
  names say. *)
procedure FunctionKeyPairAs(const aDark: boolean; const aGroup: TFunctionKeyGroup;
                            const aBack, aFore: tr4wColors;
                            out aDrawnBack, aDrawnFore: TColor);
procedure DrawnFunctionKey(const aGroup: TFunctionKeyGroup; out aBack, aFore: TColor);

(* ALERT COLOR as a background. *)
function DrawnAlertFill: TColor;

implementation

uses
   uRemMultWorkState,   (* ContrastRatio, ReadableTextOn, MIN_TEXT_CONTRAST *)
   uScoreCellStyle,     (* BlendRGB *)
   uDrawingDark;         (* DrawingDark, LightSystemColor *)

type
   TLightAndDark = record
      Light: TColor;
      Dark:  TColor;
   end;

const
   (* TColor is $00BBGGRR. *)
   DARK_WINDOW  = $1E1E1E;
   DARK_SURFACE = $2D2D2D;
   DARK_TEXT    = $E6E6E6;
   DARK_RED     = $1010D4;   (* a fill: white reads on it *)
   DARK_RED_INK = $8C8CFF;   (* text *)
   DARK_AMBER   = $00B0D6;   (* YELLOW as a fill: black reads on it *)

   ROLES: array[TColorRole] of TLightAndDark = (
      (* crMainWindow. macOS: the designed clBtnFace is white there, and the
        window's own surface is clForm (TElementPanel.SetColor). *)
      (Light: {$IFDEF DARWIN}clForm{$ELSE}clBtnFace{$ENDIF};
                                Dark: DARK_SURFACE),
      (Light: clWindow;         Dark: DARK_WINDOW),    (* crWindow *)
      (Light: clWindowText;     Dark: DARK_TEXT),      (* crWindowText *)
      (Light: clBtnFace;        Dark: DARK_SURFACE),   (* crControl *)
      (Light: clDefault;        Dark: DARK_TEXT),      (* crPlainText *)
      (Light: clRed;            Dark: DARK_RED_INK),   (* crErrorText *)
      (Light: clMaroon;         Dark: $6EAAFF),        (* crWarningText *)
      (Light: $E5E5E5;          Dark: $505050),        (* crCardEdge *)
      (Light: clBtnFace;        Dark: $3A3A3A),        (* crGridHeader *)
      (Light: clSilver;         Dark: $505050),        (* crGridLine *)
      (Light: clRed;            Dark: DARK_RED_INK),   (* crDeletedText *)
      (Light: clGray;           Dark: $B0B0B0),        (* crXQSOText *)
      (Light: $FFDEC5;          Dark: $684226),        (* crLogSelection *)
      (Light: $80FFFF;          Dark: DARK_AMBER),     (* crMatch *)
      (Light: clBlack;          Dark: clBlack),        (* crMatchText *)
      (Light: clRed;            Dark: DARK_RED),       (* crDupeFill *)
      (Light: clWhite;          Dark: clWhite),        (* crDupeText *)
      (Light: clWindowText;     Dark: $5A5A5A),        (* crWorkedMult *)
      (Light: clWhite;          Dark: $3A3A3A),        (* crKey *)
      (Light: clYellow;         Dark: $00586E),        (* crKeyMiddle *)
      (Light: clDefault;        Dark: $F0F0F0),        (* crKeyText *)
      (Light: clYellow;         Dark: DARK_AMBER),     (* crFlagSet *)
      (Light: clBlack;          Dark: $5C4840),        (* crFreshSpot *)
      (Light: clWhite;          Dark: clWhite),        (* crFreshSpotText *)
      (Light: clBlue;           Dark: $FFB080),        (* crRecentSpot *)
      (Light: $505050;          Dark: $C8C8C8),        (* crAgedSpot *)
      (Light: $C0C0C0;          Dark: $868686)         (* crExpiringSpot *)
      );

   (* THE PALETTE IN DARK, AS A BACKGROUND. A color that MEANS something keeps
     its hue, darkened until white reads on it; YELLOW and ORANGE stay bright
     under black text, as they were. WHITE and BTNFACE mean "nothing said" and
     become the two grays everything stands on. *)
   DARK_FILL: array[tr4wColors] of TColor = (
      $584800,       (* LIGHT BLUE: the active radio's tint *)
      $000000,       (* BLACK *)
      $D84E1D,       (* BLUE *)
      DARK_RED,      (* RED *)
      $283870,       (* BROWN *)
      $1C6400,       (* GREEN *)
      $584800,       (* CYAN: the same value as LIGHT BLUE in Light too *)
      $960096,       (* MAGENTA *)
      $505050,       (* LIGHT GRAY *)
      $404040,       (* DARK GRAY *)
      $407040,       (* LIGHT GREEN *)
      $544C24,       (* LIGHT CYAN *)
      $34348C,       (* LIGHT RED *)
      $701870,       (* LIGHT MAGENTA *)
      DARK_AMBER,    (* YELLOW *)
      DARK_WINDOW,   (* WHITE *)
      DARK_SURFACE,  (* BTNFACE *)
      DARK_RED,      (* ALERT *)
      $0068D8,       (* ORANGE *)
      $484848,       (* SILVER *)
      $B45400        (* HIGHLIGHT *)
      );

   (* ...AND AS TEXT, on DARK_WINDOW or DARK_SURFACE. *)
   DARK_INK: array[tr4wColors] of TColor = (
      $F0E450,       (* LIGHT BLUE *)
      DARK_TEXT,     (* BLACK *)
      $FFB080,       (* BLUE *)
      DARK_RED_INK,  (* RED *)
      $8CAAE0,       (* BROWN *)
      $78DC60,       (* GREEN *)
      $F0E450,       (* CYAN *)
      $FF96FF,       (* MAGENTA *)
      $D3D3D3,       (* LIGHT GRAY *)
      $B0B0B0,       (* DARK GRAY *)
      $90EE90,       (* LIGHT GREEN *)
      $FFFFE0,       (* LIGHT CYAN *)
      $AAAAFF,       (* LIGHT RED *)
      $E0A0E0,       (* LIGHT MAGENTA *)
      $40D4F4,       (* YELLOW *)
      $FFFFFF,       (* WHITE *)
      $C8C8C8,       (* BTNFACE *)
      DARK_RED_INK,  (* ALERT *)
      $4090FF,       (* ORANGE *)
      $C0C0C0,       (* SILVER *)
      $FFB080        (* HIGHLIGHT *)
      );

   (* How far a color moves at a time toward black or white. *)
   STEP_PERCENT = 5;

type
   TElementDefault = record
      Back: tr4wColors;
      Fore: tr4wColors;
   end;

var
   (* TWindows before any setting is read: taken as this unit starts. *)
   GDefaults: array[TMainWindowElement] of TElementDefault;

function Reads(const aBack, aFore: TColor): boolean;
begin
   Result := ContrastRatio(longint(ColorToRGB(aBack)), longint(ColorToRGB(aFore)))
             >= MIN_TEXT_CONTRAST;
end;

(* A system color goes to its dark counterpart whoever picked it. *)
function KeepsItsValue(const aColor: tr4wColors; const aOurs: boolean): boolean;
begin
   Result := (not aOurs) and (not (aColor in [trBtnFace, trHighlight]));
end;

function RoleColorAs(const aDark: boolean; const aRole: TColorRole): TColor;
begin
   if aDark then
      begin
      Result := ROLES[aRole].Dark;
      end
   else
      begin
      Result := ROLES[aRole].Light;
      end;
end;

function RoleColor(const aRole: TColorRole): TColor;
begin
   Result := RoleColorAs(DrawingDark, aRole);
end;

(* A palette entry, light, or in Dark its counterpart unless it is kept. *)
function PaletteColorAs(const aDark: boolean; const aColor: tr4wColors;
                        const aOurs: boolean; const aInDark: TColor): TColor;
begin
   Result := aInDark;
   if (not aDark) or KeepsItsValue(aColor, aOurs) then
      begin
      Result := tr4wColorsArray[aColor];
      if not aDark then
         begin
         Result := LightSystemColor(Result);
         end;
      end;
end;

function DrawnFill(const aColor: tr4wColors; const aOurs: boolean): TColor;
begin
   Result := PaletteColorAs(DrawingDark, aColor, aOurs, DARK_FILL[aColor]);
end;

function DrawnInk(const aColor: tr4wColors; const aOurs: boolean): TColor;
begin
   Result := PaletteColorAs(DrawingDark, aColor, aOurs, DARK_INK[aColor]);
end;

(* aWanted where it reads on aBack, or else black or white. *)
function TextThatReads(const aBack, aWanted: TColor): TColor;
begin
   Result := aWanted;
   if not Reads(aBack, Result) then
      begin
      Result := TColor(ReadableTextOn(longint(ColorToRGB(aBack))));
      end;
end;

function DrawnTextOn(const aBack, aWanted: TColor): TColor;
begin
   Result := aWanted;
   if not DrawingDark then
      begin
      Exit;
      end;
   if Result = clDefault then
      begin
      Result := RoleColor(crPlainText);
      end;
   Result := TextThatReads(aBack, Result);
end;

(* aMoving, moved toward black or white until it reads against aFixed. *)
function MovedToRead(const aMoving, aFixed: TColor): TColor;
var
   from:    longint;
   fixed:   longint;
   away:    longint;
   percent: integer;
begin
   from    := longint(ColorToRGB(aMoving));
   fixed   := longint(ColorToRGB(aFixed));
   away    := ReadableTextOn(fixed);
   percent := 0;
   Result  := aMoving;
   while (not Reads(aFixed, Result)) and (percent < 100) do
      begin
      percent := percent + STEP_PERCENT;
      Result  := TColor(BlendRGB(from, away, percent));
      end;
end;

procedure DrawnTextPair(const aWindow: TColor; const aFore: tr4wColors;
                        const aForeOurs: boolean; out aBack, aInk: TColor);
begin
   aBack := aWindow;
   aInk  := DrawnInk(aFore, aForeOurs);
   if not DrawingDark then
      begin
      Exit;
      end;
   if KeepsItsValue(aFore, aForeOurs) then
      begin
      aBack := MovedToRead(aBack, aInk);
      end
   else
      begin
      aInk := DrawnTextOn(aBack, aInk);
      end;
end;

function DrawnHueOn(const aBack, aInk: TColor): TColor;
begin
   Result := aInk;
   if DrawingDark then
      begin
      Result := MovedToRead(aInk, aBack);
      end;
end;

function DrawnFadeTo(const aFrom, aLightTo: TColor): TColor;
begin
   Result := aLightTo;
   if DrawingDark then
      begin
      Result := aFrom;
      end;
end;

(* THE RULE FOR A PAIR. aBackInDark and aForeInDark are the dark counterparts of
  the two entries, which a color of TR4W's own takes in Dark. *)
procedure PairAs(const aDark: boolean; const aBack, aFore: tr4wColors;
                 const aBackOurs, aForeOurs: boolean;
                 const aBackInDark, aForeInDark: TColor;
                 out aDrawnBack, aDrawnFore: TColor);
var
   backKept: boolean;
   foreKept: boolean;
begin
   aDrawnBack := PaletteColorAs(aDark, aBack, aBackOurs, aBackInDark);
   aDrawnFore := PaletteColorAs(aDark, aFore, aForeOurs, aForeInDark);
   if not aDark then
      begin
      Exit;
      end;

   backKept := KeepsItsValue(aBack, aBackOurs);
   foreKept := KeepsItsValue(aFore, aForeOurs);
   if backKept and foreKept then
      begin
      Exit;   (* both are his *)
      end;

   if foreKept then
      begin
      aDrawnBack := MovedToRead(aDrawnBack, aDrawnFore);
      Exit;
      end;

   if backKept and Reads(aDrawnBack, tr4wColorsArray[aFore]) then
      begin
      (* His background is as light as it was, and so the text is what it was. *)
      aDrawnFore := tr4wColorsArray[aFore];
      Exit;
      end;
   aDrawnFore := TextThatReads(aDrawnBack, aDrawnFore);
end;

procedure DrawnPair(const aBack, aFore: tr4wColors;
                    const aBackOurs, aForeOurs: boolean;
                    out aDrawnBack, aDrawnFore: TColor);
begin
   PairAs(DrawingDark, aBack, aFore, aBackOurs, aForeOurs,
          DARK_FILL[aBack], DARK_INK[aFore], aDrawnBack, aDrawnFore);
end;

function DefaultElementBack(const aElement: TMainWindowElement): tr4wColors;
begin
   Result := GDefaults[aElement].Back;
end;

function DefaultElementFore(const aElement: TMainWindowElement): tr4wColors;
begin
   Result := GDefaults[aElement].Fore;
end;

procedure DrawnElement(const aElement: TMainWindowElement;
                       const aBackNow, aForeNow: tr4wColors;
                       out aBack, aFore: TColor);

   (* aNow is a live rule's when it is not the element's own. *)
   function Ours(const aNow, aSet, aDefault: tr4wColors): boolean;
   begin
      if aNow = aSet then
         begin
         Result := aSet = aDefault;
         end
      else
         begin
         Result := (aNow <> AlertColor) or (AlertColor = trAlert);
         end;
   end;

begin
   DrawnPair(aBackNow, aForeNow,
             Ours(aBackNow, TWindows[aElement].mweBackG, GDefaults[aElement].Back),
             Ours(aForeNow, TWindows[aElement].mweColor, GDefaults[aElement].Fore),
             aBack, aFore);
end;

procedure ElementPairAs(const aDark: boolean; const aElement: TMainWindowElement;
                        const aBack, aFore: tr4wColors;
                        out aDrawnBack, aDrawnFore: TColor);
begin
   PairAs(aDark, aBack, aFore,
          aBack = GDefaults[aElement].Back, aFore = GDefaults[aElement].Fore,
          DARK_FILL[aBack], DARK_INK[aFore], aDrawnBack, aDrawnFore);
end;

procedure DrawnElement(const aElement: TMainWindowElement;
                       out aBack, aFore: TColor);
begin
   ElementPairAs(DrawingDark, aElement, TWindows[aElement].mweBackG,
                 TWindows[aElement].mweColor, aBack, aFore);
end;

procedure FunctionKeyPairAs(const aDark: boolean; const aGroup: TFunctionKeyGroup;
                            const aBack, aFore: tr4wColors;
                            out aDrawnBack, aDrawnFore: TColor);
const
   KEY_ROLES: array[TFunctionKeyGroup] of TColorRole = (crKey, crKeyMiddle);
var
   backOurs:   boolean;
   foreOurs:   boolean;
   backInDark: TColor;
   foreInDark: TColor;
begin
   backOurs := aBack = FUNCTION_KEY_DEFAULTS[aGroup].Back;
   foreOurs := aFore = FUNCTION_KEY_DEFAULTS[aGroup].Fore;
   if backOurs and foreOurs then
      begin
      aDrawnBack := RoleColorAs(aDark, KEY_ROLES[aGroup]);
      aDrawnFore := RoleColorAs(aDark, crKeyText);
      Exit;
      end;

   (* A key's own dark colors are not the palette's: F5 to F8 are a dark gold
     where YELLOW is amber. The one not chosen keeps its own. *)
   backInDark := DARK_FILL[aBack];
   if backOurs then
      begin
      backInDark := RoleColorAs(True, KEY_ROLES[aGroup]);
      end;
   foreInDark := DARK_INK[aFore];
   if foreOurs then
      begin
      foreInDark := RoleColorAs(True, crKeyText);
      end;
   PairAs(aDark, aBack, aFore, backOurs, foreOurs, backInDark, foreInDark,
          aDrawnBack, aDrawnFore);
end;

procedure DrawnFunctionKey(const aGroup: TFunctionKeyGroup; out aBack, aFore: TColor);
begin
   FunctionKeyPairAs(DrawingDark, aGroup, FunctionKeyColors[aGroup].Back,
                     FunctionKeyColors[aGroup].Fore, aBack, aFore);
end;

function DrawnAlertFill: TColor;
begin
   Result := DrawnFill(AlertColor, AlertColor = trAlert);
end;

procedure KeepTheDefaults;
var
   e: TMainWindowElement;
begin
   for e := Low(TMainWindowElement) to High(TMainWindowElement) do
      begin
      GDefaults[e].Back := TWindows[e].mweBackG;
      GDefaults[e].Fore := TWindows[e].mweColor;
      end;
end;

initialization
   KeepTheDefaults;

end.
