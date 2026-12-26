unit uBandMapForm;
{$I ..\..\tr4w.inc}

{
  THE BAND MAP, AS A DESIGNED LCL FORM.

  Design: docs/BANDMAP_LCL_DESIGN.md.  Read it before changing this unit.

  IT IS A NEWSPAPER LAYOUT, NOT A TABLE, and getting that wrong is the first
  thing a reader will be tempted to "fix".  The Win32 band map was a MULTI-COLUMN
  list box -- tLB_SETCOLUMNWIDTH(hwnddlg, Settings.BandMap.ItemWidth) -- so spots flow DOWN
  a column and then into the NEXT column, and widening the window shows MORE
  SPOTS rather than wider ones.  On a 1280-pixel window that is fifty-odd spots
  at once across eight columns.  A table of fields -- frequency, flags, call,
  QSX, comment laid across the width -- would show eight.

  So the grid here is a LAYOUT grid: ColCount is how many newspaper columns fit,
  RowCount is how many spots fit down one, and cell (c, r) is spot c*RowCount+r.
  Each cell draws one whole spot inside Settings.BandMap.ItemWidth pixels.

  WHY A TDrawGrid AT ALL.  The old list box was rebuilt from scratch on every
  update -- LB_RESETCONTENT then one LB_ADDSTRING per row, wrapped in
  WM_SETREDRAW off/on, then ValidateRect and a RDW_NOERASE RedrawWindow, on a
  dialog carrying WS_EX_COMPOSITED.  Three flash mitigations stacked on one
  cause: destroying every item to show that one changed.  A grid's cell count IS
  the model size and OnDrawCell is asked only for cells actually on screen, so
  none of the three is needed.

  THE ROWS ARE VALUE COPIES.  FRows holds TSpotRecords, not indexes.  The old
  code stored an FList index as list-box item data and read it back through
  SpotsList.Get -- but an insert shifts the list, so a spot arriving between a
  rebuild and the next paint renumbered every index above it and a cell painted
  a DIFFERENT spot.  Nothing here holds an index across a call; actions resolve
  by identity (IndexOfSpot), so Delete cannot remove the wrong spot either.

  THREE FACTS IN A SEVENTEEN-PIXEL BOX.  The old flag box wrote one letter --
  'M' for multiplier, then 'S' for split, then 'D' for dupe, each overwriting
  the last -- so a spot that was two of those admitted to one, and a split that
  was also a dupe showed no split at all.  Here the BACKGROUND carries dupe and
  multiplier (the colours the operator already reads) and the LETTER is left for
  the split.  Same pixels, nothing lost.

  THE FILTERING IS NOT HERE.  Which spots, in what order, is
  TDXSpotsList.BuildVisibleSpots -- one implementation, shared, because that
  code has already been wrong twice.  This unit decides only how they look.

  FOCUS FREEZES THE VIEW, NEVER THE MODEL.  While the grid has focus the cells
  still refresh, but the selection is held by identity so what is under the
  mouse does not move.  The old window set a global that made AddSpot DISCARD
  arriving spots -- design note 3.1.
}

interface

uses
  Forms, Controls, Grids, ComCtrls, Menus, ExtCtrls, Classes, Graphics,
  LCLType,      { HWND, VK_* -- the LCL's own, so this unit needs no Windows }
  LCLIntf,      { GetDoubleClickTime, as the widget set reports it }
  VC,           { TSpotRecord, CallString }
  StdCtrls,     (* TLabel *)
  uSpots,       (* TSpotsHidden *)
  uTR4WStrings;

type
  (* The displayed spots' frequencies, in row order -- what the uBandMapOrder
    questions are asked over. *)
  TBandMapFrequencies = array of integer;

  TfrmBandMap = class(TForm)
    grdSpots: TDrawGrid;
    sbSpot: TStatusBar;
    (* WHY THE MAP IS EMPTY, over the top of the grid and only while there is
      no spot to draw. It lies on the grid and is not aligned, so showing it
      changes no size and the grid's layout is never asked again for it. *)
    pnlWhyEmpty: TPanel;
    lblWhyEmpty: TLabel;
    tmrRefresh: TTimer;
    pmBandMap: TPopupMenu;
    miAllBands: TMenuItem;
    miAllModes: TMenuItem;
    miDisplayCQ: TMenuItem;
    miDupeDisplay: TMenuItem;
    miMultsOnly: TMenuItem;
    miCenterOnRadio: TMenuItem;
    miSortByBeam: TMenuItem;
    miTextSize: TMenuItem;
    miTextLarger: TMenuItem;
    miTextSmaller: TMenuItem;
    miTextReset: TMenuItem;
    miSep1: TMenuItem;
    miCopySpot: TMenuItem;
    miDeleteSpot: TMenuItem;
    miRemoveAll: TMenuItem;
    miSep2: TMenuItem;
    miQSYInactive: TMenuItem;
    miSO2RDisplay: TMenuItem;
    procedure HandleCreate(Sender: TObject);
    procedure HandleResize(Sender: TObject);
    procedure HandleDestroy(Sender: TObject);
    procedure HandleClose(Sender: TObject; var CloseAction: TCloseAction);
    procedure RefreshTick(Sender: TObject);
    procedure SpotsDrawCell(Sender: TObject; aCol, aRow: integer;
                            aRect: TRect; aState: TGridDrawState);
    procedure SpotsDblClick(Sender: TObject);
    procedure SpotsMouseDown(Sender: TObject; Button: TMouseButton;
                             Shift: TShiftState; X, Y: integer);
    procedure SpotsKeyUp(Sender: TObject; var Key: word; Shift: TShiftState);
    procedure SpotsSelection(Sender: TObject; aCol, aRow: integer);
    procedure SpotsEnter(Sender: TObject);
    procedure SpotsExit(Sender: TObject);
    procedure MenuPopup(Sender: TObject);
    procedure MenuAllBandsClick(Sender: TObject);
    procedure MenuAllModesClick(Sender: TObject);
    procedure MenuDisplayCQClick(Sender: TObject);
    procedure MenuDupeDisplayClick(Sender: TObject);
    procedure MenuMultsOnlyClick(Sender: TObject);
    procedure MenuCenterOnRadioClick(Sender: TObject);
    procedure MenuSortByBeamClick(Sender: TObject);
    procedure MenuTextLargerClick(Sender: TObject);
    procedure MenuTextSmallerClick(Sender: TObject);
    procedure MenuTextResetClick(Sender: TObject);
    procedure MenuCopySpotClick(Sender: TObject);
    procedure MenuDeleteSpotClick(Sender: TObject);
    procedure MenuRemoveAllClick(Sender: TObject);
    procedure MenuQSYInactiveClick(Sender: TObject);
    procedure MenuTuneInactiveClick(Sender: TObject);
    procedure MenuSO2RDisplayClick(Sender: TObject);
    procedure MenuSpecialCallClick(Sender: TObject);
  private
    (* "Tune inactive radio to <call>" (issue 544), built in code like the
      special-call item: its caption names the spot. FTuneSpot is the COPY of
      the spot the menu opened on, so a rebuild or an expiry while the menu is
      open cannot change what the click tunes to. *)
    miTuneInactive: TMenuItem;
    FTuneSpot: TSpotRecord;
    FTuneSpotHeld: boolean;
    (* THE SPECIAL-CALL MENU ITEM is built in code, not in the .lfm: its caption
      is a translated format made per spot ("Add N4AF to special calls"). *)
    miSpecialCall: TMenuItem;
    (* The menu's first line for a special call: "Special call: N4AF (note)".
      It only informs, so it is disabled; hidden, with its separator, for any
      other spot. *)
    miSpecialInfo: TMenuItem;
    miSpecialInfoLine: TMenuItem;
    (* A right-click's answer stays in the status bar until this tick, or until
      another spot is selected. 0 is no message. *)
    FMessageUntil: QWord;
    (* Parallel to FRows, set in RebuildSnapshot: is that spot's call special. *)
    FSpecial: array of boolean;
    { The snapshot the grid paints from -- value copies, rebuilt at most once
      per timer tick.  Never indexes: see the header. }
    FRows: array of TSpotRecord;
    FRowCount: integer;

    { The selection as IDENTITY, not as a cell, so a spot inserted above it does
      not move it.  The old code re-derived a row from a remembered frequency
      and then set it on a list box holding only the scrolled window -- off by
      the scroll offset once past the display limit (design note 3.7). }
    FSelFreq: LONGINT;
    FSelCall: CallString;
    FHasSel: boolean;

    { True while the grid has focus.  Freezes the SELECTION, not the refresh. }
    FFrozen: boolean;

    (* WHERE THE RADIO IS, read ONCE per rebuild (issue 65). The poll thread
      writes BandMapCursorFrequency; painting from a copy taken with the
      snapshot keeps the outline and the guard-band field agreeing with each
      other and with the spots chosen round it. 0 is no radio. *)
    FRadioFreq: integer;

    (* THE ROW OUTLINED AS NEAREST THE RADIO, or -1 (issue 65 (b)). A
      position in FRows, decided by uBandMapOrder.NearestSpotIndex at the
      rebuild. Independent of the selection, which the operator owns. *)
    FNearestRow: integer;

    (* WHAT THE OUTLINE NEEDS BETWEEN REBUILDS (issue 405), so that a new
      rotator reading moves the outline and nothing else. All are taken for the
      rows on screen: the band they were built for (its rotator is the one
      polled and read); the commanded heading they were built with (a copy,
      because NEXTBANDMAP sorts other lists and overwrites
      SpotsList.BeamReference); their headings, worked out once, on first need;
      and the heading FNearestRow was chosen with. *)
    FRotatorBand: string;
    FBeamCommanded: integer;
    FRowHeadings: array of integer;
    FOutlineHeading: integer;

    (* The display limit the last rebuild used: BAND MAP DISPLAY LIMIT as a
      ceiling on what fits (issue 65). A resize that changes it asks for a
      rebuild. *)
    FAppliedLimit: integer;

    (* When the left button last went down on the grid, or 0: while a double
      click may still follow, the map is not rebuilt (issue 403). *)
    FPressedAt: QWord;

    function  HoldingForDoubleClick: boolean;

    function  SpotIndexAt(const aCol, aRow: integer): integer;
    procedure SpotsMouseMove(Sender: TObject; Shift: TShiftState; X, Y: integer);
    procedure ShowMessageInStatus(const aText: string);
    function  FittingLimit: integer;
    function  RowFrequencies: TBandMapFrequencies;
    function  CurrentOutlineHeading: integer;
    function  OutlineRow(const aHeading: integer): integer;
    procedure FollowRotator;
  public
    { Called through the view seam, from places that used to post a message to a
      list box handle: BMFirst (a hot key) and ProcessReturn (Enter). }
    procedure SelectTopSpot;
  private
    procedure LayOutGrid;
    procedure ChangeTextSize(const aNewSize: integer);
    procedure CenterOnRadio;
    procedure RebuildSnapshot;
    procedure RestoreSelection;
    procedure RememberSelection;
    procedure ShowSelectedSpotInfo;
    procedure ShowWhyEmpty;
    function  SelectedSpot(out aSpot: TSpotRecord): boolean;
    procedure DrawSpotCell(const aSpot: TSpotRecord; const aRect: TRect;
                           const aSelected, aNearest, aSpecial: boolean);
    function  AgeColor(const aSpot: TSpotRecord): TColor;
    procedure ApplyDrawnColors(Sender: TObject);
  end;

const
   (* THE SETTINGS THIS WINDOW'S MENU AND HOTKEYS TOGGLE, by the name the
     settings object answers to. In the interface so uTestSpotText can
     prove every one is an owned, station-scoped boolean: a mistyped name
     would otherwise toggle nothing at run time, in silence. *)
   BANDMAP_ALL_BANDS    = 'BAND MAP ALL BANDS';
   BANDMAP_ALL_MODES    = 'BAND MAP ALL MODES';
   BANDMAP_DISPLAY_CQ   = 'BAND MAP DISPLAY CQ';
   BANDMAP_DUPE_DISPLAY = 'BAND MAP DUPE DISPLAY';
   BANDMAP_MULTS_ONLY   = 'BAND MAP MULTS ONLY';
   BANDMAP_SO2R_DISPLAY = 'BAND MAP SO2R DISPLAY';
   BANDMAP_QSY_INACTIVE = 'QSY INACTIVE RADIO';
   BANDMAP_CENTER_ON_RADIO = 'BAND MAP CENTER ON RADIO';
   BANDMAP_SORT_BY_BEAM    = 'BAND MAP SORT BY BEAM HEADING';
   (* The one NUMBER the menu changes (Text size), so it is not in the toggle
     list below: that list is proven to be owned station booleans. *)
   BANDMAP_SIZE            = 'BAND MAP SIZE';

   BANDMAP_TOGGLED_SETTINGS: array[0..8] of string = (
      BANDMAP_ALL_BANDS, BANDMAP_ALL_MODES, BANDMAP_DISPLAY_CQ,
      BANDMAP_DUPE_DISPLAY, BANDMAP_MULTS_ONLY, BANDMAP_SO2R_DISPLAY,
      BANDMAP_QSY_INACTIVE, BANDMAP_CENTER_ON_RADIO, BANDMAP_SORT_BY_BEAM);

   (* THE SETTING BEHIND EACH FILTER, for the notice on an empty map: the names
     Preferences' search finds. uTestSpotText proves each is one the settings
     object owns. *)
   BANDMAP_HIDING_SETTINGS: array[TSpotHiddenBy] of string = (
      BANDMAP_ALL_BANDS, BANDMAP_ALL_MODES, BANDMAP_DUPE_DISPLAY,
      BANDMAP_DISPLAY_CQ, 'WARC BAND ENABLE', BANDMAP_MULTS_ONLY,
      'BAND MAP FILTER OUT DIGITAL', 'VHF BAND ENABLE');
   BANDMAP_DECAY_TIME = 'BAND MAP DECAY TIME';
   (* These hide spots while they are ON; the others while they are off. *)
   BANDMAP_HIDES_WHEN_ON = [shMultsOnly, shDigital];

var
  { The live form, or nil.  MainUnit's OpenTR4WWindow needs its Handle. }
  TR4WBandMapForm: TfrmBandMap = nil;

{ Create the window and return its handle, for OpenTR4WWindow's seam.  The HWND
  in this signature is the last Win32 surface in the band map's path, and it is
  not the band map's own: OpenTR4WWindow and tr4w_WindowsArray deal in handles
  for all twenty tool windows, and both go when the last of them is a form. }
procedure CreateTR4WBandMapWindow;

(* WHY THE MAP HAS NO SPOT TO SHOW, one line for each reason, or '' when no
  spot has been held back. *)
function WhyBandMapIsEmpty(const aHidden: TSpotsHidden;
                           const aTooOld, aTooOldMinutes: integer): string;

(* THE SPOT AS TEXT TO PASTE ELSEWHERE (issue 183): "CALL [entity] freq
  comment", for sharing a spot in a chat. The entity is left out, brackets and
  all, when there is none (a CQ or NEW marker); so is an empty comment. *)
function SpotCopyText(const aCall, aEntity, aFrequency,
                      aComment: string): string;

(* WHAT Copy Spot PUTS ON THE CLIPBOARD for aSpot: SpotCopyText over the spot's
  own fields, with the entity CTY.DAT gives its call -- none for a CQ or NEW
  marker row. The menu item assigns this and nothing else, so a test of this
  is a test of the menu. *)
function SpotCopyTextFor(const aSpot: TSpotRecord): string;

(* THE COUNTRY PANEL'S TEXT, WITH THE BEAM HEADING (issue 186). aHeading is
  GetBeamHeading's answer: -1 means no heading (no station grid, or no grid for
  the spot), and the panel then shows the country alone. *)
function CountryWithHeading(const aCountry: AnsiString;
                            const aHeading: integer): AnsiString;

implementation

{$R *.lfm}

uses
   uRotatorControl,    (* RotatorPoll, RotatorReadHeading -- first, so it shadows nothing *)
   uDrawingDark,       (* WatchDrawingDark *)
   uDrawnColors,       (* RoleColor, DrawnTextOn -- light or dark, issue 408 *)
   uSettingsModel,     // Settings.BandMap -- the eight display filters
  SysUtils,
  uLCLFormHelpers,   // LeaveFormUnowned -- a tool window has no owner form
  uBandMapView,      { the seam this form fills in }
  uBandmap,          { TuneRadioToSpot }
  uConfigValues,     { Settings.So2r.TwoRadioMode, Settings.So2r.QsyInactiveRadio }
  uCTYDAT,
  uDupesheet,        { ClearAltD }
  TF,                { FreqToPChar2 }
  MainUnit,          { CloseTR4WWindow, SetOpMode, tCallWindowSetFocus }
  LogWind,
  LogRadio,
  LogK1EA,           { ActiveRadio / InActiveRadio }
  LogSubs2,          { DupeCheckOnInactiveRadio }
  LogStuff,
  LogGrid,           (* GetBeamHeading -- the country panel's heading *)
  Clipbrd,           (* Clipboard -- Copy spot *)
  uDXSpotParse,      (* SpotNotesText, SpotCommentForDisplay -- Copy spot *)
  uAppStrings,       (* SBandMapCopySpot, SBandMapCountryHeading *)
  utils_text,        (* LclText -- the LCL takes UTF-8 *)
  uSpecialCalls,     (* SpecialCallBase, TSpecialCallProblem *)
  uSpecialCallStatus, (* SpotIsSpecial, PaintSpecialCall, ToggleSpecialCall *)
  uBandMapOrder,     (* the pure arithmetic: centring, the radio's marks, the limit *)
  uRadioConfigApply; (* ToggleAndStoreCommand -- a toggle here is SAVED *)

(* A SPOT HAS A COUNTRY UNLESS ITS ROW IS A CQ OR NEW MARKER (issue 183). The
  markers are stored as 'CQ/ <qso number>' and 'NEW ...', so a comparison with
  the bare words 'CQ' and 'NEW' never matched and a marker was looked up in
  CTY.DAT as if it were a callsign. *)
function SpotHasCountry(const aSpot: TSpotRecord): boolean;
begin
   Result := (not SpotCallIsCQMarker(aSpot.FCall)) and
             (not SpotCallIsNewMarker(aSpot.FCall));
end;

(* A CQ OR NEW MARKER: a row that is not a station, so nothing to tune to. *)
function SpotIsMarker(const aSpot: TSpotRecord): boolean;
begin
   Result := not SpotHasCountry(aSpot);
end;

(* BOTH RADIOS ARE READING A FREQUENCY: the double-click's test for sending a
  spot to the inactive radio, and the right-click item's (issue 544). *)
function BothRadiosHaveFrequency: boolean;
begin
   Result := (Radio1.FilteredStatus.Freq <> 0) and
             (Radio2.FilteredStatus.Freq <> 0);
end;

const
  { The status bar: six panels, fixed position, varying content -- the same six
    the Win32 STATUSCLASSNAME bar had, with one addition.  The split frequency
    finally has somewhere to go: uDXSpotParse has a real tokenizer for the QSX
    grammar and until now the only thing that ever reached the operator was an
    'S' that a dupe overwrote (design note 3.3). }
  SB_CALL    = 0;
  SB_AGE     = 1;
  SB_COUNTRY = 2;
  SB_SOURCE  = 3;
  SB_NOTES   = 4;
  SB_COUNT   = 5;

  { These index a collection declared in the .lfm, and the compiler cannot see
    the .lfm.  Shipping five constants against four declared panels raised
    "List index (5) out of bounds" from inside OnCreate, which aborted the
    form's construction -- so the symptom was not a wrong status bar but an
    empty band map and a context menu that would not open (NY4I, 2026-08-22).
    SB_PANELS is checked once at create, where it names the problem. }
  SB_PANELS  = 6;

  { Inside one cell, left to right.  The frequency field was sized by measuring
    '28888.8' with the actual font; Canvas.TextWidth asks the LCL the same
    question. }
  FLAG_WIDTH = 17;
  CELL_PAD   = 2;
  { D7's `Shift`: every spot is drawn inside a one-pixel border of window
    background, which is what visually separates one from the next. }
  CELL_INSET = 1;

{ -------------------------------------------------------------- lifecycle -- }

procedure TfrmBandMap.HandleCreate(Sender: TObject);
begin
   // The captions that exist as translated strings.  The other
   // items name CFG commands verbatim, so their .lfm captions ARE the
   // identifiers and are left alone.
   miCopySpot.Caption    := SBandMapCopySpot;
   miSpecialCall := TMenuItem.Create(pmBandMap);
   miSpecialCall.Caption := LclText(SSpecialCallMenuNoSpot);
   miSpecialCall.OnClick := MenuSpecialCallClick;
   pmBandMap.Items.Insert(pmBandMap.Items.IndexOf(miCopySpot) + 1, miSpecialCall);
   miSpecialInfo := TMenuItem.Create(pmBandMap);
   miSpecialInfo.Enabled := False;
   pmBandMap.Items.Insert(0, miSpecialInfo);
   miSpecialInfoLine := TMenuItem.Create(pmBandMap);
   miSpecialInfoLine.Caption := '-';
   pmBandMap.Items.Insert(1, miSpecialInfoLine);
   grdSpots.OnMouseMove := SpotsMouseMove;
   miDeleteSpot.Caption  := RC_DELETESELSPOT;
   miRemoveAll.Caption   := RC_REMOVEALLSP;
   (* THE SWITCH (QSY INACTIVE RADIO) says what it does (issue 544); the item
     above it is the action. *)
   miQSYInactive.Caption := LclText(SBandMapDoubleClickInactive);
   miTuneInactive := TMenuItem.Create(pmBandMap);
   miTuneInactive.Caption := LclText(SBandMapTuneInactiveNoSpot);
   miTuneInactive.OnClick := MenuTuneInactiveClick;
   pmBandMap.Items.Insert(pmBandMap.Items.IndexOf(miQSYInactive), miTuneInactive);
   miCenterOnRadio.Caption := SBandMapCenterOnRadio;
   miSortByBeam.Caption    := SBandMapSortByBeam;
   miTextSize.Caption      := SBandMapTextSize;
   miTextLarger.Caption    := SBandMapTextLarger;
   miTextSmaller.Caption   := SBandMapTextSmaller;
   miTextReset.Caption     := SBandMapTextReset;

   if sbSpot.Panels.Count <> SB_PANELS then
      begin
      // Fail with the reason rather than an index number three calls deeper.
      raise Exception.CreateFmt(
         'uBandMapForm.lfm declares %d status panels; the code indexes %d.',
         [sbSpot.Panels.Count, SB_PANELS]);
      end;

   FHasSel   := False;
   FRowCount := 0;
   FNearestRow := -1;
   FRadioFreq  := 0;
   FAppliedLimit := 0;
   FRotatorBand := '';
   FBeamCommanded := NO_HEADING;
   FOutlineHeading := NO_HEADING;
   RebuildSnapshot;
   WatchDrawingDark(Self, ApplyDrawnColors);
end;

(* The window's own colors, light or dark; the spots ask as they are drawn. *)
procedure TfrmBandMap.ApplyDrawnColors(Sender: TObject);
begin
   Color                  := RoleColor(crWindow);
   grdSpots.Color         := RoleColor(crWindow);
   pnlWhyEmpty.Color      := RoleColor(crWindow);
   lblWhyEmpty.Font.Color := RoleColor(crWindowText);
   grdSpots.Invalidate;
end;

(* A RESIZE CAN CHANGE HOW MANY SPOTS SHOW (issue 65): the display limit is a
  ceiling on what fits. When the fitting limit moves, the spots are chosen
  again round the radio -- by the refresh tick, coalesced, never once per
  resize event (a drag raises dozens). *)
procedure TfrmBandMap.HandleResize(Sender: TObject);
begin
   LayOutGrid;
   (* SpotsList is freed (and nilled) in uSpots' finalization, and the form can
     outlive it at shutdown. *)
   if Assigned(SpotsList) and (FittingLimit <> FAppliedLimit) then
      begin
      SpotsList.RequestRepaint;
      end;
end;

procedure TfrmBandMap.HandleDestroy(Sender: TObject);
begin
   BandMapRefresh    := nil;
   BandMapSelected   := nil;
   BandMapSelectTop  := nil;
   BandMapShownLimit := nil;
   TR4WBandMapForm   := nil;
end;

procedure TfrmBandMap.HandleClose(Sender: TObject; var CloseAction: TCloseAction);
begin
   // Route the close through the window manager exactly as WM_CLOSE did, so the
   // saved rectangle, the menu check mark and WndHandle stay in step.  caFree
   // would tear the form down behind CloseTR4WWindow's back.
   // caHIDE, NOT caNone.  caNone leaves the form VISIBLE as far as the LCL is
   // concerned, and CloseTR4WWindow then destroys the handle underneath it --
   // so the widget set recreates it and the window will not go away.  NY4I:
   // "Clicking on the X on the Stations window does not close it. Nor does
   // hitting the accelerator key again" (bench queue, 2026-08).  The six
   // windows converted later all use caHide and close correctly; these five
   // were the early ones.
   CloseAction := caHide;
   CloseTR4WWindow(tw_BANDMAPWINDOW_INDEX);
end;

{ ------------------------------------------------------------- the layout -- }

function TfrmBandMap.SpotIndexAt(const aCol, aRow: integer): integer;
begin
   // DOWN THEN ACROSS.  This one line is the newspaper layout; everything else
   // follows from it.
   Result := (aCol * grdSpots.RowCount) + aRow;
end;

(* BAND MAP DISPLAY LIMIT AS A CEILING (issue 65, NY4I 2026-11-19): the setting
  or what fits -- whole rows down times whole columns across -- whichever is
  smaller. Before the grid has a window its size means nothing, so the rule
  gets no size and answers the setting. *)
function TfrmBandMap.FittingLimit: integer;
var
   rowsDown, visibleCols: integer;
begin
   rowsDown := 0;
   visibleCols := 0;
   if grdSpots.HandleAllocated then
      begin
      rowsDown    := grdSpots.ClientHeight div
                     BandMapRowHeight(Settings.BandMap.ItemHeight,
                                      Settings.BandMap.Size);
      visibleCols := grdSpots.ClientWidth div
                     BandMapColumnWidth(Settings.BandMap.ItemWidth,
                                        Settings.BandMap.Size);
      end;
   Result := EffectiveDisplayLimit(Settings.BandMap.DisplayLimit, rowsDown,
                                   visibleCols);
end;

(* THE HEADING THE OUTLINE FOLLOWS NOW (issue 405): in beam order, the
  rotator's own report, else the commanded heading the rows were built with.
  NO_HEADING in frequency order. RotatorReadHeading answers -1 for a stale
  reading and for a rotator type that cannot be read. *)
function TfrmBandMap.CurrentOutlineHeading: integer;
begin
   if not Settings.BandMap.SortByBeamHeading then
      begin
      Result := NO_HEADING;
      Exit;
      end;
   Result := OutlineHeading(RotatorReadHeading(FRotatorBand), FBeamCommanded);
end;

(* WHICH ROW GETS THE OUTLINE (issues 65 and 405). The choice is
  uBandMapOrder's; this only supplies the displayed rows. Their headings are
  worked out only when there is a beam heading to compare them with. *)
function TfrmBandMap.OutlineRow(const aHeading: integer): integer;
var
   i: integer;
begin
   if (aHeading = NO_HEADING) or (FRowCount < 1) then
      begin
      Result := NearestSpotIndex(RowFrequencies, FRadioFreq);
      Exit;
      end;
   if Length(FRowHeadings) <> FRowCount then
      begin
      SetLength(FRowHeadings, FRowCount);
      for i := 0 to FRowCount - 1 do
         begin
         FRowHeadings[i] := SpotBeamHeading(FRows[i]);
         end;
      end;
   Result := BeamOutlineRow(FRowHeadings, RowFrequencies, aHeading, FRadioFreq);
end;

(* THE ROTATOR HAS MOVED: MOVE THE OUTLINE, AND ONLY THE OUTLINE (issue 405).
  No rebuild, no reorder, no selection, cursor or scroll change, and no
  tuning: NY4I, "We do not want to select the spot unless a user clicks on
  it". Repaints only when the outlined row changes. *)
procedure TfrmBandMap.FollowRotator;
var
   heading, row: integer;
begin
   heading := CurrentOutlineHeading;
   if heading = FOutlineHeading then
      begin
      Exit;
      end;
   FOutlineHeading := heading;
   row := OutlineRow(heading);
   if row <> FNearestRow then
      begin
      FNearestRow := row;
      grdSpots.Invalidate;
      end;
end;

function TfrmBandMap.RowFrequencies: TBandMapFrequencies;
var
   i: integer;
begin
   Result := nil;
   SetLength(Result, FRowCount);
   for i := 0 to FRowCount - 1 do
      begin
      Result[i] := FRows[i].FFrequency;
      end;
end;

procedure TfrmBandMap.LayOutGrid;
var
   rowsDown, colsAcross: integer;
   rowHeight, colWidth: integer;
begin
   (* THE FLOORS THAT USED TO BE HERE ARE GONE, and the compiler is what
     removed them.

     They read "BANDMAP ITEM HEIGHT and BANDMAP ITEM WIDTH are operator
     settings, so they are floored rather than trusted: a zero would divide by
     zero below", and they clamped to 8 and 40 -- both BELOW the config
     minimums of 12 and 100.  That is what you write when the value is a plain
     integer global and anything could have put anything in it.

     The properties are TBandMapItemHeight (12..50) and TBandMapItemWidth
     (100..200) now, so FPC reports the comparison as ALWAYS FALSE.  It is
     right, and a guard the compiler can prove unreachable is worse than none:
     it reads as protection while protecting nothing.

     The hazard was real and is handled where untrusted values actually
     arrive -- TR4WSettings.FromJSON clamps every bounded property to its own
     range, once, for all of them. *)

   (* BAND MAP SIZE is the spot text size. The Win32 list box drew in a font
     built at 12 + BAND MAP SIZE - 2; that font was deleted in the LCL
     conversion and the setting stopped doing anything. The main window's
     face and weight, at the old height, restore it. *)
   ApplyMainFontTo(grdSpots.Font);
   grdSpots.Font.Height := BandMapTextHeight(Settings.BandMap.Size);

   (* THE CELL FOLLOWS THE TEXT (uBandMapOrder): the settings' row height and
     column width are what fit the default size, so a larger size asks for more
     room and the default asks for exactly what it always did. *)
   rowHeight := BandMapRowHeight(Settings.BandMap.ItemHeight,
                                 Settings.BandMap.Size);
   colWidth  := BandMapColumnWidth(Settings.BandMap.ItemWidth,
                                   Settings.BandMap.Size);
   grdSpots.DefaultRowHeight := rowHeight;
   grdSpots.DefaultColWidth  := colWidth;

   // HOW MANY FIT DOWN, then how many columns those need.  The Win32 list box
   // was told only the column WIDTH and worked the rest out itself; the LCL
   // wants the counts, which is the same arithmetic made explicit.
   rowsDown := grdSpots.ClientHeight div rowHeight;
   if rowsDown < 1 then
      begin
      rowsDown := 1;
      end;

   colsAcross := (FRowCount + rowsDown - 1) div rowsDown;
   if colsAcross < 1 then
      begin
      colsAcross := 1;
      end;

   // ROWS BEFORE COLUMNS.  SpotIndexAt multiplies by RowCount, so a column
   // count computed against the old row count maps cells to the wrong spots for
   // one paint.
   if grdSpots.RowCount <> rowsDown then
      begin
      grdSpots.RowCount := rowsDown;
      end;
   if grdSpots.ColCount <> colsAcross then
      begin
      grdSpots.ColCount := colsAcross;
      end;

   (* A MINIMUM SIZE (NY4I, 2026-11-21: the window could be dragged down to a
     sliver): one spot column wide and three rows tall, plus whatever the
     window adds round the grid. Only once the grid has a window, because
     before that its size means nothing. *)
   if grdSpots.HandleAllocated then
      begin
      Constraints.MinWidth  := colWidth + (Width - grdSpots.ClientWidth);
      Constraints.MinHeight := 3 * rowHeight + (Height - grdSpots.ClientHeight);
      end;
end;

(* KEEP THE RADIO'S FREQUENCY IN THE MIDDLE OF THE VIEW (issue 246).

  The newspaper layout means "centred" is a SIDEWAYS scroll: LeftCol is set so
  that the column holding the first displayed spot above the cursor is the
  middle of the columns that fit. BuildVisibleSpots already chooses WHICH spots
  show round the cursor when there are more than the display limit; this moves
  the view over what it chose.

  Three rules, NY4I's (the issue's decisions A, B and C):
    A. It runs from RebuildSnapshot, which the refresh tick calls at most once
       per tick however fast the VFO is turned -- never per frequency poll.
    B. It does nothing while the grid has focus (FFrozen), the same rule that
       freezes the selection: the operator scrolling by hand is not fought.
       It resumes when focus returns to the entry window.
    C. The cursor is BandMapCursorFrequency, the radio the map is showing
       (as FRadioFreq, the copy RebuildSnapshot takes).

  In beam-heading order the rows are not in frequency order, so there is no
  "above the radio": the view goes to the first column, where the best spots
  are. *)
procedure TfrmBandMap.CenterOnRadio;
var
   i, target, visibleCols: integer;
begin
   if FFrozen then
      begin
      Exit;
      end;

   if Settings.BandMap.SortByBeamHeading then
      begin
      if grdSpots.LeftCol <> 0 then
         begin
         grdSpots.LeftCol := 0;
         end;
      Exit;
      end;

   if (not Settings.BandMap.CenterOnRadio) or (FRowCount < 1) or
      (grdSpots.RowCount < 1) then
      begin
      Exit;
      end;

   target := FirstSpotAbove(RowFrequencies, FRadioFreq);

   visibleCols := grdSpots.ClientWidth div
                  BandMapColumnWidth(Settings.BandMap.ItemWidth,
                                     Settings.BandMap.Size);
   if visibleCols < 1 then
      begin
      visibleCols := 1;
      end;

   i := CentreLeftCol(target div grdSpots.RowCount, visibleCols,
                      grdSpots.ColCount);
   if grdSpots.LeftCol <> i then
      begin
      grdSpots.LeftCol := i;
      end;
end;

{ -------------------------------------------------------------- the model -- }

procedure TfrmBandMap.RebuildSnapshot;
var
   idx: array of integer;
   cursorRow: integer;
   n, i: integer;
begin
   (* The radio's frequency, once, for everything this rebuild decides. *)
   FRadioFreq := BandMapCursorFrequency;

   n := SpotsList.Count;
   SetLength(idx, n + 1);
   (* cursorRow is the SELECTED spot's row (see BuildVisibleSpots), not the
     radio's, and nothing here needs it: the selection is restored by
     identity, and the radio's mark is FNearestRow below. *)
   cursorRow := -1;
   FAppliedLimit := FittingLimit;
   n := SpotsList.BuildVisibleSpots(idx, cursorRow, FAppliedLimit);
   (* For the outline, taken now: see the fields. *)
   FRotatorBand := string(BandStringsArrayWithOutSpaces[BandmapBand]);
   FBeamCommanded := SpotsList.BeamReference;
   FRowHeadings := nil;

   SetLength(FRows, n);
   SetLength(FSpecial, n);
   for i := 0 to n - 1 do
      begin
      // THE COPY.  Taken here and nowhere else, so nothing downstream holds an
      // index that an insert could renumber under it.
      FRows[i] := SpotsList.Get(idx[i]);
      (* SPECIAL OR NOT, ONCE PER REBUILD and not per paint: the paint reads
        this array, so the list (and a bonus station's log walk) is asked a
        spot at a time on the refresh tick, never inside the draw. *)
      FSpecial[i] := SpotIsSpecial(FRows[i]);
      end;
   FRowCount := n;

   (* ISSUE 65 (b): the one spot nearest the radio is outlined. -1 with no
     radio or no spots, and then nothing is outlined. *)
   FOutlineHeading := CurrentOutlineHeading;
   FNearestRow := OutlineRow(FOutlineHeading);

   LayOutGrid;
   RestoreSelection;
   CenterOnRadio;

   sbSpot.Panels[SB_COUNT].Text := SysUtils.Format(TC_SPOTS, [n]);
   ShowSelectedSpotInfo;
   ShowWhyEmpty;
   grdSpots.Invalidate;
end;

function WhyBandMapIsEmpty(const aHidden: TSpotsHidden;
                           const aTooOld, aTooOldMinutes: integer): string;
var
   by: TSpotHiddenBy;
   line: string;
begin
   Result := '';
   if aTooOld > 0 then
      begin
      Result := UnicodeFormat(SBandMapTooOld, [aTooOld, aTooOldMinutes, BANDMAP_DECAY_TIME]);
      end;
   for by := Low(TSpotHiddenBy) to High(TSpotHiddenBy) do
      begin
      if aHidden[by] > 0 then
         begin
         if by in BANDMAP_HIDES_WHEN_ON then
            begin
            line := UnicodeFormat(SBandMapHiddenOn, [aHidden[by], BANDMAP_HIDING_SETTINGS[by]]);
            end
         else
            begin
            line := UnicodeFormat(SBandMapHiddenOff, [aHidden[by], BANDMAP_HIDING_SETTINGS[by]]);
            end;
         if Result <> '' then
            begin
            Result := Result + LineEnding;
            end;
         Result := Result + line;
         end;
      end;
end;

procedure TfrmBandMap.ShowWhyEmpty;
var
   why: string;
begin
   why := '';
   if FRowCount = 0 then
      begin
      why := WhyBandMapIsEmpty(SpotsList.Hidden, SpotsList.TooOldCount,
                               SpotsList.TooOldMinutes);
      end;
   lblWhyEmpty.Caption := LclText(why);
   pnlWhyEmpty.Visible := why <> '';
end;

procedure TfrmBandMap.RememberSelection;
var
   i: integer;
begin
   i := SpotIndexAt(grdSpots.Col, grdSpots.Row);
   FHasSel := (i >= 0) and (i < FRowCount);
   if FHasSel then
      begin
      FSelFreq := FRows[i].FFrequency;
      FSelCall := FRows[i].FCall;
      end;
end;

procedure TfrmBandMap.RestoreSelection;
var
   i, c, r: integer;
begin
   if (FRowCount = 0) or (not FHasSel) or (grdSpots.RowCount < 1) then
      begin
      Exit;
      end;
   // BY IDENTITY.  A cell number would be wrong the moment a spot is inserted
   // above the selected one -- most refreshes on a busy cluster -- and wrong
   // again the moment the window is resized and the columns reflow.
   for i := 0 to FRowCount - 1 do
      begin
      if (FRows[i].FFrequency = FSelFreq) and (FRows[i].FCall = FSelCall) then
         begin
         c := i div grdSpots.RowCount;
         r := i mod grdSpots.RowCount;
         if (c < grdSpots.ColCount) and
            ((grdSpots.Col <> c) or (grdSpots.Row <> r)) then
            begin
            grdSpots.Col := c;
            grdSpots.Row := r;
            end;
         Exit;
         end;
      end;
   // The selected spot is gone -- filtered out, decayed or deleted.  Leave the
   // cursor where it is rather than jumping the operator somewhere arbitrary.
end;

function TfrmBandMap.SelectedSpot(out aSpot: TSpotRecord): boolean;
var
   i: integer;
begin
   i := SpotIndexAt(grdSpots.Col, grdSpots.Row);
   Result := (i >= 0) and (i < FRowCount);
   if Result then
      begin
      aSpot := FRows[i];
      end;
end;

(* THE STATUS BAR'S PANELS DO NOT SHOW SimpleText unless SimplePanel is on. It
  was never switched on, so a right-click's answer was written and not seen
  until 2026-12-21. *)
procedure TfrmBandMap.ShowMessageInStatus(const aText: string);
const
   MESSAGE_MS = 5000;
begin
   sbSpot.SimpleText  := LclText(aText);
   sbSpot.SimplePanel := True;
   FMessageUntil := GetTickCount64 + MESSAGE_MS;
end;

procedure TfrmBandMap.ShowSelectedSpotInfo;
var
   spot: TSpotRecord;
   notes: string;
   heading: integer;
begin
   if GetTickCount64 >= FMessageUntil then
      begin
      sbSpot.SimplePanel := False;
      end;
   if not SelectedSpot(spot) then
      begin
      sbSpot.Panels[SB_CALL].Text    := '';
      sbSpot.Panels[SB_AGE].Text     := '';
      sbSpot.Panels[SB_COUNTRY].Text := '';
      sbSpot.Panels[SB_SOURCE].Text  := '';
      sbSpot.Panels[SB_NOTES].Text   := '';
      Exit;
      end;

   sbSpot.Panels[SB_CALL].Text   := string(spot.FCall);
   // MINUTES TO THE OPERATOR, seconds underneath.  TC_MIN is '%u min.'.
   sbSpot.Panels[SB_AGE].Text    := SysUtils.Format(TC_MIN,
                                                    [spot.FAgeSeconds div 60]);
   sbSpot.Panels[SB_SOURCE].Text := SysUtils.Format(TC_SOURCE,
                                                    [string(spot.FSourceCall)]);

   notes := Trim(string(AnsiString(spot.FNotes)));
   if spot.FQSXFrequency <> 0 then
      begin
      // THE SPLIT FREQUENCY ITSELF.  Parsed all along, displayed nowhere.
      notes := Trim('QSX ' + FreqToPChar2(spot.FQSXFrequency) + '  ' + notes);
      end;
   sbSpot.Panels[SB_NOTES].Text := notes;

   // CQ and NEW are placeholders in the callsign field, not callsigns, and have
   // no country.  SpotHasCountry asks the marker predicates, which match what
   // is stored ('CQ/ 17', 'NEW ...'), never the bare words.
   if not SpotHasCountry(spot) then
      begin
      sbSpot.Panels[SB_COUNTRY].Text := '';
      end
   else
      begin
      (* THE BEAM HEADING BESIDE THE COUNTRY (issue 186), from the station's
        grid to the grid CTY.DAT gives the spotted call -- the same pair the
        main window's heading panel uses. Not DisplayBeamHeading: that writes
        the main window's panel and its repeat latch. *)
      heading := SpotBeamHeading(spot);
      sbSpot.Panels[SB_COUNTRY].Text :=
         CountryWithHeading(AnsiString(ctyGetCountryName(ctyGetCountry(spot.FCall))),
                            heading);
      end;
end;

procedure TfrmBandMap.SelectTopSpot;
begin
   if FRowCount < 1 then
      begin
      Exit;
      end;
   grdSpots.Col := 0;
   grdSpots.Row := 0;
   RememberSelection;
   ShowSelectedSpotInfo;
end;

procedure TfrmBandMap.RefreshTick(Sender: TObject);
begin
   // NOT VISIBLE, NOT PAINTED.  The form is an owned popup of the main window,
   // so Windows hides it when TR4W is minimised.  The token is deliberately NOT
   // consumed, so the first tick after a restore draws everything that arrived
   // meanwhile.
   if not Visible then
      begin
      Exit;
      end;
   (* ASK THE ROTATOR WHILE THE MAP IS UP IN BEAM ORDER (issue 405).
     RotatorPoll rate-limits per rotator, so this and the rotator window
     together send no more queries than one of them; it never opens a serial
     port. *)
   if Settings.BandMap.SortByBeamHeading then
      begin
      RotatorPoll;
      end;
   (* The token is not consumed, so a later tick draws what was held back. *)
   if HoldingForDoubleClick then
      begin
      Exit;
      end;
   if not SpotsList.NeedsRepaint then
      begin
      if Settings.BandMap.SortByBeamHeading then
         begin
         FollowRotator;
         end;
      Exit;
      end;
   SpotsList.MarkPainted;
   RebuildSnapshot;
end;

{ --------------------------------------------------------------- painting -- }

{ THE AGE RAMP, CONTINUOUS RATHER THAN FIVE STEPS.

  The owner-draw had steps at 2, 10, 20 and 30 MINUTES, which was all the
  resolution a minute-granular age could support -- and at a short decay time
  meant every spot spent its whole life in the freshest step, so the map showed
  no ageing at all before emptying.

  With a real age in seconds the colour can simply follow it.  The shape is
  kept: blue while the spot is worth chasing, then fading through grey to
  near-invisible.  FRESH_SECONDS matches the old 2-minute step, and is the
  band handled by the caller as a black fill with white text.

  Expressed against the OPERATOR'S decay time rather than fixed minutes, so a
  15-minute map and a 60-minute map both show a spot half-faded halfway
  through its life.  That is the part the fixed thresholds could not do. }
function TfrmBandMap.AgeColor(const aSpot: TSpotRecord): TColor;
const
   FRESH_SECONDS = 120;
var
   life: integer;
   frac: double;
   grey: integer;
   first: integer;
   last: integer;
begin
   life := Settings.BandMap.DecayTime * 60;
   if life <= FRESH_SECONDS then
      begin
      // A decay time inside the fresh band leaves nothing to ramp over.
      Result := RoleColor(crRecentSpot);
      Exit;
      end;

   if aSpot.FAgeSeconds <= FRESH_SECONDS then
      begin
      Result := RoleColor(crFreshSpotText);
      Exit;
      end;

   // 0 at the end of the fresh band, 1 at expiry.
   frac := (aSpot.FAgeSeconds - FRESH_SECONDS) / (life - FRESH_SECONDS);
   if frac < 0 then
      begin
      frac := 0;
      end;
   if frac > 1 then
      begin
      frac := 1;
      end;

   // The first fifth stays blue -- the old <= 10 minute step of a 60 minute
   // map -- and the rest fades $50 -> $C0 grey, the range the steps covered.
   // Drawn dark it fades the other way, toward the dark window.
   if frac <= 0.2 then
      begin
      Result := RoleColor(crRecentSpot);
      Exit;
      end;

   first := RoleColor(crAgedSpot) and $FF;
   last  := RoleColor(crExpiringSpot) and $FF;
   grey := first + Round(((frac - 0.2) / 0.8) * (last - first));
   Result := TColor(grey or (grey shl 8) or (grey shl 16));
end;

procedure TfrmBandMap.DrawSpotCell(const aSpot: TSpotRecord; const aRect: TRect;
                                   const aSelected, aNearest, aSpecial: boolean);
var
   cellRect, freqRect, flagRect, callRect: TRect;
   freqText: string;
   flagText: string;
   bandColor: TColor;
   flagFill: TColor;
   callColor: TColor;
   y: integer;
begin
   { THE ONE-PIXEL INSET, WHICH IS WHAT SEPARATES ONE SPOT FROM THE NEXT.

     D7 fills the whole item with the window background and then insets every
     rect by Shift = 1 on all four sides (uBandmap.pas:142, applied at
     :208-212), so each spot sits inside a hairline of background.  The
     conversion filled edge to edge, so a callsign's black block ran straight
     into the next column's red flag with nothing between them -- NY4I put the
     two band maps side by side and saw it, 2026-08-24. }
   cellRect := aRect;
   Inc(cellRect.Left,   CELL_INSET);
   Inc(cellRect.Top,    CELL_INSET);
   Dec(cellRect.Right,  CELL_INSET);
   Dec(cellRect.Bottom, CELL_INSET);

   grdSpots.Canvas.Brush.Color := grdSpots.Color;
   grdSpots.Canvas.FillRect(aRect);

   freqRect := cellRect;
   freqRect.Right := freqRect.Left +
                     grdSpots.Canvas.TextWidth('28888.8') + CELL_PAD * 3;

   flagRect := cellRect;
   flagRect.Left  := freqRect.Right;
   flagRect.Right := flagRect.Left + FLAG_WIDTH;

   callRect := cellRect;
   callRect.Left := flagRect.Right + CELL_PAD;

   y := cellRect.Top + ((cellRect.Bottom - cellRect.Top -
                      grdSpots.Canvas.TextHeight('X')) div 2);

   // --- the frequency, on a band-coloured field -------------------------
   //
   // THE COLOURS ARE ROLES SINCE ISSUE 59 (uSpots.BandMapRoleColor), each
   // defaulting to the literal it replaced.
   if ((aSpot.FBand = InactiveRadioPtr.BandMemory) and Settings.So2r.TwoRadioMode) or
      ((aSpot.FBand = BandmapBand) and (not Settings.So2r.TwoRadioMode)) then
      begin
      bandColor := BandMapDrawnColor(bmcActiveBand);
      end
   else
      begin
      bandColor := BandMapDrawnColor(bmcOtherBand);
      end;

   (* INSIDE THE GUARD BAND, THE VFO MARKER COLOUR (issue 65 (a), NY4I
     2026-11-19). D7 and the conversion both set this colour BEFORE the band
     test, which overwrote it, so it never showed; it is decided after the
     band colour now, so it wins. Was a literal clRed; the VFO marker role
     defaults to the same red. *)
   if SpotNearRadio(aSpot.FFrequency, FRadioFreq, Settings.BandMap.GuardBand) then
      begin
      bandColor := BandMapDrawnColor(bmcVFOMarker);
      end;

   grdSpots.Canvas.Brush.Color := bandColor;
   grdSpots.Canvas.FillRect(freqRect);

   freqText := FreqToPChar2(aSpot.FFrequency);
   grdSpots.Canvas.Brush.Style := bsClear;
   grdSpots.Canvas.Font.Color  := DrawnTextOn(bandColor, clWhite);
   grdSpots.Canvas.TextOut(freqRect.Right - CELL_PAD -
                           grdSpots.Canvas.TextWidth(freqText), y, freqText);
   grdSpots.Canvas.Brush.Style := bsSolid;

   { --- the flags: A FILL AND A LETTER, and the letter had gone missing ---

     Restored against the D7 source (C:\TR4W uBandmap.pas:284-305) after NY4I
     put the two band maps side by side, 2026-08-24.  The conversion kept the
     FILLS and dropped two of the three LETTERS: a multiplier showed as a red
     block with nothing in it, and a dupe as a yellow block, where D7 writes M
     and D.  Only S survived.

     THE PRECEDENCE IS D7'S AND IT IS NOT A SIMPLE else-if.  D7 assigns the
     letter three times in order, so each stage overrides the last:

       mult -> red-to-white gradient, letter 'M'
       QSX  -> letter becomes 'S'   -- THE FILL IS NOT TOUCHED, so a multiplier
               worked split stays red and shows S
       dupe -> yellow fill, letter 'D'  -- overrides BOTH

     The previous version had `if dupe else if mult` for the fill and an
     unconditional S for the letter, which gave a dupe-and-split spot a yellow
     block with 'S' where D7 shows 'D'.

     The gradient is red-to-WHITE, not flat red.  TCanvas.Handle is the HDC
     uGradient wants, so this is the same call D7 made. }
   grdSpots.Canvas.Brush.Color := grdSpots.Color;
   grdSpots.Canvas.FillRect(flagRect);

   flagText := '';
   flagFill := grdSpots.Color;

   if aSpot.FMult then
      begin
      { THE LCL'S OWN GRADIENT, NOT uGradient's.  That unit declares its own
        `tcolor` (uGradient.pas:25) and an implementation uses clause wins over
        the interface's, so pulling it in here silently redefined TColor for the
        whole unit and AgeColor's header stopped matching its declaration.
        TCanvas.GradientFill is native, needs no HDC, and has no type to clash. }
      flagFill := BandMapDrawnColor(bmcMultiplier);
      grdSpots.Canvas.GradientFill(flagRect, flagFill,
                                   DrawnFadeTo(flagFill, clWhite), gdHorizontal);
      flagText := 'M';
      end
   else if aSpot.FWorkedMult then
      begin
      (* A BACKUP WANTED (issue 12, NY4I 2026-11-07): the multiplier is worked
         fewer than BAND MAP WORKED MULT LIMIT times, the call is not a dupe.
         The SAME letter M, on a flat fill in BAND MAP WORKED MULT COLOR -- the
         orange B of f89121be is gone. Never with the red M, and a dupe still
         overrides it below. *)
      flagFill := WorkedMultDrawnColor;
      grdSpots.Canvas.Brush.Color := flagFill;
      grdSpots.Canvas.FillRect(flagRect);
      flagText := 'M';
      end;

   if aSpot.FQSXFrequency <> 0 then
      begin
      flagText := 'S';
      end;

   if aSpot.FDupe then
      begin
      flagFill := BandMapDrawnColor(bmcDupe);
      grdSpots.Canvas.Brush.Color := flagFill;
      grdSpots.Canvas.FillRect(flagRect);
      flagText := 'D';
      end;

   if flagText <> '' then
      begin
      grdSpots.Canvas.Brush.Style := bsClear;
      grdSpots.Canvas.Font.Color  := DrawnTextOn(flagFill, clBlack);
      grdSpots.Canvas.TextOut(flagRect.Left +
         ((FLAG_WIDTH - grdSpots.Canvas.TextWidth(flagText)) div 2), y, flagText);
      grdSpots.Canvas.Brush.Style := bsSolid;
      end;

   // --- the callsign, ramped by age -------------------------------------
   (* A SPECIAL CALL (not selected): the field is filled with the special
     colour, the text black or white by the fill, and a star follows the call.
     It IGNORES THE AGE RAMP -- a friend should not fade. Selected, the cell
     keeps the selection colours (the operator is looking at the selection) and
     only the star is added. A CQ or NEW marker is never special. *)
   if aSpecial and (not aSelected) then
      begin
      PaintSpecialCall(grdSpots.Canvas, callRect, callRect.Left + CELL_PAD,
                       string(aSpot.FCall));
      end
   else
      begin
      if aSelected then
         begin
         (* THE SELECTION ROLE (issue 59); its text stays the system's
            highlight text, which a light selection colour can make hard to
            read -- there is no text role for it yet. *)
         grdSpots.Canvas.Brush.Color := BandMapDrawnColor(bmcSelection);
         callColor := DrawnTextOn(BandMapDrawnColor(bmcSelection), clHighlightText);
         end
      else if aSpot.FAgeSeconds <= 120 then
         begin
         grdSpots.Canvas.Brush.Color := RoleColor(crFreshSpot);
         callColor := RoleColor(crFreshSpotText);
         end
      else
         begin
         grdSpots.Canvas.Brush.Color := grdSpots.Color;
         callColor := AgeColor(aSpot);
         end;
      grdSpots.Canvas.FillRect(callRect);

      grdSpots.Canvas.Brush.Style := bsClear;
      grdSpots.Canvas.Font.Color  := callColor;
      grdSpots.Canvas.TextOut(callRect.Left + CELL_PAD, y, string(aSpot.FCall));
      if aSpecial then
         begin
         (* SELECTED: the selection colours stay, the star is added. *)
         PaintSpecialStar(grdSpots.Canvas,
            callRect.Left + CELL_PAD + grdSpots.Canvas.TextWidth(AnsiString(aSpot.FCall)) + 2,
            cellRect.Top, cellRect.Bottom - cellRect.Top, callColor);
         end;
      end;

   (* --- THE SPOT NEAREST THE RADIO: an outline (issue 65 (b)) ----------

     In the VFO marker colour, on the one-pixel hairline of window background
     that separates this spot from the next (CELL_INSET) -- so it never sits on
     the red multiplier fill or the red guard-band field, where the same red
     would vanish. Drawn last, over nothing the fields own. Rectangle stops
     one pixel short of Right and Bottom, which is exactly the hairline. *)
   if aNearest then
      begin
      grdSpots.Canvas.Pen.Style := psSolid;
      grdSpots.Canvas.Pen.Width := 1;
      grdSpots.Canvas.Pen.Color := BandMapDrawnColor(bmcVFOMarker);
      (* HOLLOW, SAID HERE: Rectangle fills with the brush it finds, and a
        special call's star leaves a solid one, which blanked the whole row. *)
      grdSpots.Canvas.Brush.Style := bsClear;
      grdSpots.Canvas.Rectangle(aRect);
      end;
   grdSpots.Canvas.Brush.Style := bsSolid;
end;

(* A CELL HANDLER, AND IT STAYS ONE. The native-LCL rule's first choice is the
  control's own drawing plus OnPrepareCanvas; that hook sets ONE brush and font
  for a cell's text, and a band-map cell is three fields -- a band-coloured
  frequency, a flag with a gradient, an age-ramped call -- and now an outline.
  None of that is expressible there (design 4.1 chose the drawn grid for the
  newspaper layout). OnDrawCell is the LCL's own event for a custom cell, and
  this handler paints only from the snapshot (FRows), never from a global. *)
procedure TfrmBandMap.SpotsDrawCell(Sender: TObject; aCol, aRow: integer;
                                    aRect: TRect; aState: TGridDrawState);
var
   i: integer;
begin
   i := SpotIndexAt(aCol, aRow);
   if (i < 0) or (i >= FRowCount) then
      begin
      // The tail of the last column.  Blank, not stale.
      grdSpots.Canvas.Brush.Color := grdSpots.Color;
      grdSpots.Canvas.FillRect(aRect);
      Exit;
      end;
   DrawSpotCell(FRows[i], aRect, gdSelected in aState, i = FNearestRow,
                FSpecial[i]);
end;

{ ------------------------------------------------------------ interaction -- }

(* THE NOTE OF THE SPECIAL CALL UNDER THE MOUSE, as a tooltip. FSpecial is the
  snapshot's own mark, so a spot drawn plain shows nothing. *)
procedure TfrmBandMap.SpotsMouseMove(Sender: TObject; Shift: TShiftState;
                                     X, Y: integer);
var
   mouseCol, mouseRow, i: integer;
   call: string;
begin
   call := '';
   if PtInRect(grdSpots.ClientRect, Point(X, Y)) then
      begin
      grdSpots.MouseToCell(X, Y, mouseCol, mouseRow);
      if (mouseCol >= 0) and (mouseRow >= 0) then
         begin
         i := SpotIndexAt(mouseCol, mouseRow);
         if (i >= 0) and (i < FRowCount) and FSpecial[i] then
            begin
            call := string(FRows[i].FCall);
            end;
         end;
      end;
   ShowSpecialCallNote(grdSpots, call);
end;

procedure TfrmBandMap.SpotsSelection(Sender: TObject; aCol, aRow: integer);
begin
   FMessageUntil := 0;
   RememberSelection;
   ShowSelectedSpotInfo;
end;

procedure TfrmBandMap.SpotsEnter(Sender: TObject);
begin
   FFrozen := True;
   RememberSelection;
   ShowSelectedSpotInfo;
end;

procedure TfrmBandMap.SpotsExit(Sender: TObject);
begin
   FFrozen := False;
end;

function TfrmBandMap.HoldingForDoubleClick: boolean;
begin
   Result := HeldForDoubleClick(GetTickCount64, FPressedAt,
                                integer(GetDoubleClickTime));
end;

(* THE FIRST CLICK STARTS THE HOLD. The second one arrives here too, marked
  ssDouble, before OnDblClick: it must not start another. *)
procedure TfrmBandMap.SpotsMouseDown(Sender: TObject; Button: TMouseButton;
                                     Shift: TShiftState; X, Y: integer);
var
   mouseCol, mouseRow: integer;
begin
   if Button = mbRight then
      begin
      (* A RIGHT-CLICK ACTS ON THE SPOT UNDER THE CURSOR (special calls): the
        menu's items work on the selection, so the cell clicked becomes it.
        This is not a left-click and starts no double-click hold. *)
      grdSpots.MouseToCell(X, Y, mouseCol, mouseRow);
      if (mouseCol >= 0) and (mouseRow >= 0) and
         (SpotIndexAt(mouseCol, mouseRow) >= 0) and
         (SpotIndexAt(mouseCol, mouseRow) < FRowCount) then
         begin
         grdSpots.Col := mouseCol;
         grdSpots.Row := mouseRow;
         end;
      Exit;
      end;
   if (Button <> mbLeft) or (ssDouble in Shift) then
      begin
      Exit;
      end;
   FPressedAt := GetTickCount64;
end;

procedure TfrmBandMap.SpotsDblClick(Sender: TObject);
var
   spot: TSpotRecord;
   callPlaced: boolean;
begin
   (* The double click arrived: draw again at once. *)
   FPressedAt := 0;
   callPlaced := False;
   if not SelectedSpot(spot) then
      begin
      Exit;
      end;

   if BothRadiosHaveFrequency and
      Settings.So2r.QsyInactiveRadio and Settings.So2r.TwoRadioMode then
      begin
      (* The inactive radio: the operator stays in CQ on this one, so the
        cursor stays in the call window whatever the option says -- callPlaced
        is left False. The right-click item runs the same routine (issue 544). *)
      TuneInactiveRadioToSpot(spot, strBySettings);
      end
   else
      begin
      callPlaced := TuneRadioToSpot(spot, ActiveRadio);
      NoteBandMapTune(spot, ActiveRadio, False);
      end;

   (* Focus returns to the callsign window, as it did from LBN_DBLCLK --
     unless BAND MAP CLICK GOES TO EXCHANGE is on and the call went in
     (issue 185). One decision, uBandmap's, so this does not undo it. *)
   FocusEntryAfterSpotTune(callPlaced);
end;

{ ON THE FORM, NOT ONLY ON THE GRID.

  These were wired to grdSpots.OnKeyUp, so they fired only while the GRID
  itself had focus.  The window does not get focus when it opens --
  OpenTR4WWindow ends with FrmSetFocus, which returns the keyboard to the main
  window -- so opening the band map and pressing D sent a 'D' to the callsign
  field instead.  NY4I on the bench, 2026-08-24: "I pressed D, M, etc but it did
  not change those options."

  KeyPreview is already True on this form, so a form-level handler sees the key
  first whichever child has focus.  Still scoped to this window: with the main
  window active these letters type into the entry fields, which is correct. }
procedure TfrmBandMap.SpotsKeyUp(Sender: TObject; var Key: word;
                                 Shift: TShiftState);
begin
   // These arrived here from tr4w.lpr's message loop, where they were dispatched
   // by comparing Msg.HWND against the list box handle -- the last
   // window-specific arm in the loop, and the thing that gated Application.Run.
   // A raw Win32 child raises no LCL key events, which is why they could not
   // move until the control did.
   //
   // The loop also tested wParam 80 and 206.  80 ('P') had no handler at all and
   // 206 is not a virtual key any keyboard produces; both are dropped.  The SO2R
   // toggle they were reaching for is on the context menu.
   case Key of
      VK_DELETE:
         begin
         MenuDeleteSpotClick(nil);
         end;
      VK_B:
         begin
         ToggleAndStoreCommand(BANDMAP_ALL_BANDS);
         end;
      VK_M:
         begin
         ToggleAndStoreCommand(BANDMAP_ALL_MODES);
         end;
      VK_D:
         begin
         ToggleAndStoreCommand(BANDMAP_DUPE_DISPLAY);
         end;
   end;
end;

{ ------------------------------------------------------------------- menu -- }

procedure TfrmBandMap.MenuSpecialCallClick(Sender: TObject);
var
   spot: TSpotRecord;
   nowSpecial, saved: boolean;
   problem: TSpecialCallProblem;
begin
   if not SelectedSpot(spot) then
      begin
      Exit;
      end;
   problem := ToggleSpecialCall(string(spot.FCall), nowSpecial, saved);
   if problem <> scpNone then
      begin
      ShowMessageInStatus(SpecialCallProblemText(problem, string(spot.FCall)));
      Exit;
      end;
   if nowSpecial then
      begin
      ShowMessageInStatus(Format(SSpecialCallAdded,
                                 [SpecialCallBase(string(spot.FCall))]));
      end
   else
      begin
      ShowMessageInStatus(Format(SSpecialCallRemoved,
                                 [SpecialCallBase(string(spot.FCall))]));
      end;
   if not saved then
      begin
      ShowMessageInStatus(SSpecialCallNotSaved);
      end;
   SpotsList.RequestRepaint;
end;

procedure TfrmBandMap.MenuPopup(Sender: TObject);
var
   spot: TSpotRecord;
begin
   miCopySpot.Enabled    := SelectedSpot(spot);
   (* THE CALL ABOUT TO BE DELETED IS IN THE CAPTION (NY4I, 2026-12-17, while
     operating): "Delete selected spot (K0TG)". The spot is the one
     MenuDeleteSpotClick will remove -- the same SelectedSpot. With none
     selected the caption stays as it was. *)
   miDeleteSpot.Caption  := RC_DELETESELSPOT;
   if miCopySpot.Enabled then
      begin
      miDeleteSpot.Caption := TTranslateString(RC_DELETESELSPOT + ' (' + string(spot.FCall) + ')');
      end;
   (* ADD / REMOVE THE SELECTED SPOT'S CALL AS A SPECIAL CALL. A CQ or NEW
     marker is not a station, so it offers nothing. *)
   miSpecialCall.Enabled := miCopySpot.Enabled and
                            (not SpotCallIsCQMarker(spot.FCall)) and
                            (not SpotCallIsNewMarker(spot.FCall));
   miSpecialCall.Caption := LclText(SSpecialCallMenuNoSpot);
   if miSpecialCall.Enabled then
      begin
      if SpecialCallList.Contains(string(spot.FCall)) then
         begin
         miSpecialCall.Caption := LclText(Format(SSpecialCallMenuRemove,
                                         [SpecialCallBase(string(spot.FCall))]));
         end
      else
         begin
         miSpecialCall.Caption := LclText(Format(SSpecialCallMenuAdd,
                                         [SpecialCallBase(string(spot.FCall))]));
         end;
      end;
   (* WHAT THIS SPOT IS, first (NY4I, 2026-12-21): a special call, and the
     operator's own note about it. The same question the drawing asks, so a
     bonus station that is marked says so too. *)
   miSpecialInfo.Visible := miSpecialCall.Enabled and SpotIsSpecial(spot);
   miSpecialInfoLine.Visible := miSpecialInfo.Visible;
   if miSpecialInfo.Visible then
      begin
      miSpecialInfo.Caption := LclText(SpecialCallMenuInfo(string(spot.FCall)));
      end;
   miAllBands.Checked    := Settings.BandMap.AllBands;
   miAllModes.Checked    := Settings.BandMap.AllModes;
   miDisplayCQ.Checked   := Settings.BandMap.DisplayCQ;
   miDupeDisplay.Checked := Settings.BandMap.DupeDisplay;
   miMultsOnly.Checked   := Settings.BandMap.MultsOnly;
   miCenterOnRadio.Checked := Settings.BandMap.CenterOnRadio;
   miSortByBeam.Checked    := Settings.BandMap.SortByBeamHeading;
   // In beam order there is no frequency to centre on.
   miCenterOnRadio.Enabled := not Settings.BandMap.SortByBeamHeading;
   // The ends of BAND MAP SIZE's range, and the default (nothing to reset).
   miTextLarger.Enabled  := Settings.BandMap.Size < High(TBandMapSize);
   miTextSmaller.Enabled := Settings.BandMap.Size > Low(TBandMapSize);
   miTextReset.Enabled   := Settings.BandMap.Size <> BANDMAP_REFERENCE_SIZE;

   // Both SO2R items were only ever meaningful with two radios; the old window
   // expressed that by not ticking them, which is not the same as saying why.
   miQSYInactive.Enabled := Settings.So2r.TwoRadioMode;
   (* THE ITEM THAT TUNES ONCE (issue 544) holds the spot the menu opened on:
     the click may come after the map rebuilt, and must not read a row number. *)
   FTuneSpotHeld := miCopySpot.Enabled;
   if FTuneSpotHeld then
      begin
      FTuneSpot := spot;
      end;
   miTuneInactive.Enabled := InactiveTuneItemEnabled(
      Settings.So2r.TwoRadioMode, BothRadiosHaveFrequency, FTuneSpotHeld,
      FTuneSpotHeld and SpotIsMarker(FTuneSpot));
   miTuneInactive.Caption := LclText(SBandMapTuneInactiveNoSpot);
   if miTuneInactive.Enabled then
      begin
      miTuneInactive.Caption := LclText(Format(SBandMapTuneInactive,
                                               [string(FTuneSpot.FCall)]));
      end;
   miSO2RDisplay.Enabled := Settings.So2r.TwoRadioMode;
   miQSYInactive.Checked := Settings.So2r.QsyInactiveRadio and Settings.So2r.TwoRadioMode;
   miSO2RDisplay.Checked := Settings.BandMap.So2rDisplay and Settings.So2r.TwoRadioMode;
end;

(* EVERY TOGGLE HERE IS SAVED (2026-11-15). Assigning the property applied the
  filter and its setter repainted the map, but nothing wrote settings\tr4w.json,
  and nothing saves the settings section at exit -- so the next start came up
  with the filters as they were before the session. ToggleAndStoreCommand is
  the Preferences door: the same setter runs, then the section is saved. *)
procedure TfrmBandMap.MenuAllBandsClick(Sender: TObject);
begin
   ToggleAndStoreCommand(BANDMAP_ALL_BANDS);
end;

procedure TfrmBandMap.MenuAllModesClick(Sender: TObject);
begin
   ToggleAndStoreCommand(BANDMAP_ALL_MODES);
end;

procedure TfrmBandMap.MenuDisplayCQClick(Sender: TObject);
begin
   ToggleAndStoreCommand(BANDMAP_DISPLAY_CQ);
end;

procedure TfrmBandMap.MenuDupeDisplayClick(Sender: TObject);
begin
   ToggleAndStoreCommand(BANDMAP_DUPE_DISPLAY);
end;

procedure TfrmBandMap.MenuMultsOnlyClick(Sender: TObject);
begin
   ToggleAndStoreCommand(BANDMAP_MULTS_ONLY);
end;

procedure TfrmBandMap.MenuCenterOnRadioClick(Sender: TObject);
begin
   ToggleAndStoreCommand(BANDMAP_CENTER_ON_RADIO);
end;

procedure TfrmBandMap.MenuSortByBeamClick(Sender: TObject);
begin
   ToggleAndStoreCommand(BANDMAP_SORT_BY_BEAM);
end;

(* THE TEXT SIZE MENU. BAND MAP SIZE goes through the same door a toggle does
  (ApplyAndStoreCommand: the range check, the setter, the save), then the grid
  is measured again at once -- the row height and column width follow the text
  (uBandMapOrder), so how many spots fit changes, and when the fitting limit
  moves the spots are chosen again, as a resize does. A value the setting
  refuses leaves everything as it was. *)
procedure TfrmBandMap.ChangeTextSize(const aNewSize: integer);
begin
   if aNewSize = Settings.BandMap.Size then
      begin
      Exit;
      end;
   if not ApplyAndStoreCommand(nil, BANDMAP_SIZE, IntToStr(aNewSize)) then
      begin
      Exit;
      end;

   grdSpots.DisableAutoSizing;
   try
      LayOutGrid;
   finally
      grdSpots.EnableAutoSizing;
   end;
   if Assigned(SpotsList) and (FittingLimit <> FAppliedLimit) then
      begin
      SpotsList.RequestRepaint;
      end;
   grdSpots.Invalidate;
end;

procedure TfrmBandMap.MenuTextLargerClick(Sender: TObject);
begin
   ChangeTextSize(SteppedBandMapSize(Settings.BandMap.Size, 1,
                                     Low(TBandMapSize), High(TBandMapSize)));
end;

procedure TfrmBandMap.MenuTextSmallerClick(Sender: TObject);
begin
   ChangeTextSize(SteppedBandMapSize(Settings.BandMap.Size, -1,
                                     Low(TBandMapSize), High(TBandMapSize)));
end;

procedure TfrmBandMap.MenuTextResetClick(Sender: TObject);
begin
   ChangeTextSize(BANDMAP_REFERENCE_SIZE);
end;

(* COPY THE SELECTED SPOT AS TEXT (issue 183). The entity is CTY.DAT's name for
  the call, as the country panel shows it; a CQ or NEW marker has none. *)
procedure TfrmBandMap.MenuCopySpotClick(Sender: TObject);
var
   spot: TSpotRecord;
begin
   if not SelectedSpot(spot) then
      begin
      Exit;
      end;
   Clipboard.AsText := SpotCopyTextFor(spot);
end;

procedure TfrmBandMap.MenuDeleteSpotClick(Sender: TObject);
var
   spot: TSpotRecord;
   i: integer;
begin
   if not SelectedSpot(spot) then
      begin
      Exit;
      end;
   // BY IDENTITY, not by the cell's index.  The snapshot may be a quarter second
   // old and FList may have been renumbered by an insert since it was taken.
   i := SpotsList.IndexOfSpot(spot);
   if i >= 0 then
      begin
      SpotsList.Delete(i);
      end;
end;

procedure TfrmBandMap.MenuRemoveAllClick(Sender: TObject);
begin
   SpotsList.Clear;
   FHasSel := False;
   tCallWindowSetFocus;
end;

procedure TfrmBandMap.MenuQSYInactiveClick(Sender: TObject);
begin
   if Settings.So2r.TwoRadioMode then
      begin
      (* A SETTING (So2r.QsyInactiveRadio, QSY INACTIVE RADIO), saved like the
        others. Its setter already raises BandMapRefresh (uSettingsEffects);
        the explicit repaint request is kept as it was, not re-examined. *)
      ToggleAndStoreCommand(BANDMAP_QSY_INACTIVE);
      SpotsList.RequestRepaint;
      end;
end;

(* TUNE THE INACTIVE RADIO TO THE SPOT THE MENU WAS OPENED ON (issue 544), once.
  The spot is the copy MenuPopup held, not a row: the map may have rebuilt, or
  the spot expired, while the menu was open, and neither may send the tune
  elsewhere. strNamed: the radio is the inactive one whatever QSY INACTIVE
  RADIO and BAND MAP SO2R DISPLAY say, and neither setting is written. *)
procedure TfrmBandMap.MenuTuneInactiveClick(Sender: TObject);
begin
   if (not FTuneSpotHeld) or
      (not InactiveTuneItemEnabled(Settings.So2r.TwoRadioMode,
                                   BothRadiosHaveFrequency, True,
                                   SpotIsMarker(FTuneSpot))) then
      begin
      Exit;
      end;
   TuneInactiveRadioToSpot(FTuneSpot, strNamed);
   FocusEntryAfterSpotTune(False);
end;

procedure TfrmBandMap.MenuSO2RDisplayClick(Sender: TObject);
begin
   if Settings.So2r.TwoRadioMode then
      begin
      ToggleAndStoreCommand(BANDMAP_SO2R_DISPLAY);
      end;
end;

{ --------------------------------------------------------------- the seam -- }

function SpotCopyText(const aCall, aEntity, aFrequency,
                      aComment: string): string;
begin
   Result := aCall;
   if aEntity <> '' then
      begin
      Result := Result + ' [' + aEntity + ']';
      end;
   Result := Result + ' ' + aFrequency;
   if aComment <> '' then
      begin
      Result := Result + ' ' + aComment;
      end;
end;

function SpotCopyTextFor(const aSpot: TSpotRecord): string;
var
   entity: AnsiString;
begin
   entity := '';
   if SpotHasCountry(aSpot) then
      begin
      entity := AnsiString(ctyGetCountryName(ctyGetCountry(aSpot.FCall)));
      end;
   Result := SpotCopyText(AnsiString(aSpot.FCall),
                          entity,
                          AnsiString(FreqToPChar2(aSpot.FFrequency)),
                          SpotCommentForDisplay(SpotNotesText(aSpot)));
end;

function CountryWithHeading(const aCountry: AnsiString;
                            const aHeading: integer): AnsiString;
begin
   if aHeading < 0 then
      begin
      Result := aCountry;
      end
   else
      begin
      Result := SysUtils.Format(SBandMapCountryHeading, [aCountry, aHeading]);
      end;
end;

procedure BandMapSelectTopImpl;
begin
   if TR4WBandMapForm <> nil then
      begin
      TR4WBandMapForm.SelectTopSpot;
      end;
end;

procedure BandMapRefreshImpl;
begin
   if TR4WBandMapForm = nil then
      begin
      Exit;
      end;
   (* Not now, but not lost: the refresh tick draws it after the hold. *)
   if TR4WBandMapForm.HoldingForDoubleClick then
      begin
      SpotsList.RequestRepaint;
      Exit;
      end;
   TR4WBandMapForm.RebuildSnapshot;
end;

function BandMapShownLimitImpl: integer;
begin
   Result := 0;
   if TR4WBandMapForm <> nil then
      begin
      Result := TR4WBandMapForm.FAppliedLimit;
      end;
end;

function BandMapSelectedImpl: integer;
var
   spot: TSpotRecord;
begin
   Result := -1;
   if TR4WBandMapForm = nil then
      begin
      Exit;
      end;
   if not TR4WBandMapForm.SelectedSpot(spot) then
      begin
      Exit;
      end;
   Result := SpotsList.IndexOfSpot(spot);
end;

procedure CreateTR4WBandMapWindow;
begin
   if TR4WBandMapForm = nil then
      begin
      TR4WBandMapForm := TfrmBandMap.Create(nil);
      end;

   // A TOOL WINDOW HAS NO OWNER FORM, so clicking the main window raises it
   // above this one (issue #1).  See LeaveFormUnowned.
   LeaveFormUnowned(TR4WBandMapForm);

   BandMapRefresh    := @BandMapRefreshImpl;
   BandMapSelected   := @BandMapSelectedImpl;
   BandMapSelectTop  := @BandMapSelectTopImpl;
   BandMapShownLimit := @BandMapShownLimitImpl;

end;

end.
