unit uLogGrid;

(* THE CONTEST LOG, DRAWN.

  ONE CONTROL, TWO WINDOWS: the log on the main window and the View/Edit Log
  window are the same grid with different bounds. They had been two separate
  list views with two row caches, two column builders and two sets of colour
  rules, and they had already drifted -- the edit window grew a working
  double-click while the main one still counted rows in a widget.

  WHY A GRID AND NOT A LIST VIEW.

  The LCL's TListView on Windows IS the comctl32 list-view control -- a thin
  wrapper over a native window. Everything it does well, it does because the
  native control does it, and everything the native control believes about
  itself is reachable by any code holding its handle. That is not a theory:
  the main log rendered as blank paper for three sessions because one line in
  LOGWIND replaced the control's entire window style with a literal
  ($5000A005), which stripped LVS_OWNERDATA -- so a virtual list had no rows --
  and set LVS_NOSCROLL, which is why there was no scrollbar and why the log
  showed a fixed five QSOs of a contest (NY4I, repeatedly).

  TDrawGrid is drawn by the LCL itself. There is no native control underneath
  to be reconfigured behind its back, the scrollbar is the LCL's, and the
  painting is the code below rather than a message protocol. That is what
  makes this a form written as an LCL form rather than a port of a Win32 one.

  IT HOLDS NO ROWS. The log is a file or a database table of unbounded length;
  this asks for the rows it is about to paint, through OnFetchRow, and caches
  what it gets. Opening is therefore instant whether the log holds ten QSOs or
  ten thousand, and no part of the program has to decide how many rows are
  "enough" to keep in a widget. *)

{$MODE Delphi}
{$MODESWITCH UnicodeStrings}

interface

uses
   Classes, SysUtils, Graphics, Grids, Controls, StdCtrls, Menus,
   LCLIntf, LCLType,   (* GetSystemMetrics / SM_CXVSCROLL -- the LCL's own,
                       not the Windows unit *)
   uQsoRecording,   (* TRecordingKind *)
   VC;   (* LogColumnsType, TLogRowText, ColumnsArray, tr4wColorsArray *)

type
   (* HOW THE GRID GETS A ROW.

     aIndex is a RECORD index into the log, not a screen row -- the grid does
     that arithmetic itself and the caller never sees a scroll position. Return
     False when there is no such record; the grid paints nothing rather than
     guessing.

     aDeleted and aXQSO are the two states a row is drawn in, and they are
     properties of the QSO rather than of the display, which is why they come
     back from the fetch instead of being asked for separately. *)
   (* ONE ROW AS THE GRID HOLDS IT. *)
   TLogGridRow = record
      Text:    TLogRowText;
      Deleted: boolean;
      XQSO:    boolean;
      (* A note: its text starts in the callsign column and runs on across the
        empty cells after it (DrawNotes). *)
      IsNote:  boolean;
      Valid:   boolean;
   end;

   (* HOW THE GRID GETS ITS ROWS -- A RUN OF THEM, NOT ONE.

     aFirstIndex is a RECORD index into the log, not a screen row; the grid
     does that arithmetic itself and the owner never sees a scroll position.
     Fill aRows for as many as exist, leaving Valid False for the rest.

     A RUN RATHER THAN A ROW because the store underneath is a database. Asked
     one row at a time it compiled three statements per row -- a row count, an
     O(n) OFFSET walk and a load -- which is what made a repaint expensive and
     made a cache look compulsory. *)
   TLogRowsFetchEvent = procedure(Sender: TObject;
                                  const aFirstIndex: Int64;
                                  var aRows: array of TLogGridRow) of object;

   TLogGridCacheEntry = record
      Index: Int64;
      Row:   TLogGridRow;
   end;
   PLogGridCacheEntry = ^TLogGridCacheEntry;

   (* HOW THE COLUMNS GET THEIR WIDTHS.

     lgsDeclared -- ColumnsArray[].Width * ws, which is what CreateEditableLog
       did and what the MAIN WINDOW log must keep: its widths are part of a
       layout an operator has been reading for years, and the window is sized
       to them rather than the other way round.

     lgsFitAndFill -- each column as narrow as its contents allow, then the
       leftover shared out so the grid fills the window. For a window the
       operator resizes, where declared widths leave a band of empty grid down
       the right-hand side (NY4I, 2026-09-04: "we do have the resize issue
       where the window does not scale. notice the white space").

     The DX cluster achieves the same END by scaling its FONT, because it is a
     monospace console of fixed column count. A grid has real columns, so it
     distributes those instead. *)
   TLogGridSizing = (lgsDeclared, lgsFitAndFill);

   (* THE LINES OF A CELL THAT HOLDS A LIST (2026-12-21), and how wide a piece
     of text is. The measurement is handed in, so the splitting is a pure
     decision and is tested without a window (uTestLogGridWrap). *)
   TLogListLines = array of string;
   TLogListWidth = function(const aText: string): integer of object;

   (* Play the QSO that is SelectedRecord, as the menu item clicked says. *)
   TLogPlayRecordingEvent = procedure(Sender: TObject; const aKind: TRecordingKind) of object;
   (* Has that QSO a version without the dead air? Asked as the menu opens. *)
   TLogOffersOriginalEvent = function(Sender: TObject): boolean of object;

   TLogGrid = class(TDrawGrid)
   private
      FOnPlayRecording: TLogPlayRecordingEvent;
      FOnOffersOriginalRecording: TLogOffersOriginalEvent;
      FPlayOriginalItem: TMenuItem;
      FRecordCount: Int64;
      FOnFetchRows: TLogRowsFetchEvent;
      FSizing:      TLogGridSizing;

      (* WHAT THE OPERATOR TYPED, SHOWN WHERE IT MATCHED. Empty means no
        highlighting, which is every window except the search. *)
      FMatchText:      string;
      FMatchColumn:    LogColumnsType;
      FMatchColor:     TColor;
      FMatchTextColor: TColor;
      (* UseElementColors was called, and with what. *)
      FHasElement:     boolean;
      FElement:        TMainWindowElement;

      (* Re-entrancy guard. Writing ColWidths repaints, a repaint fetches, and
        a fetch may ask to be re-sized -- which would be unbounded. *)
      FSizingNow:   boolean;

      (* Set when the rows change, so a fit-and-fill grid measures the NEW
        contents once rather than on every paint. *)
      FNeedsFit:    boolean;

      (* WAS THE NEWEST QSO IN VIEW WHEN THE RESIZE STARTED -- see DoSetBounds.
        Captured against the OLD size, because by the time DoOnResize runs the
        question can no longer be asked. *)
      FWasAtEnd:    boolean;
      FColumnOf:    array of LogColumnsType;
      FCache:       array of TLogGridCacheEntry;

      (* THE WIDTHS THE OPERATOR CHOSE FOR THIS GRID, in this grid's pixels; 0
        is "not chosen" (issue 234). Per instance and per column, so the main
        log, the B4 list, View/Edit Log, Search and the server log each keep
        their own. Filled from the 'columns' section of settings\tr4w.json
        under LayoutName, and by a drag. *)
      FUserWidth:   array[LogColumnsType] of integer;
      FLayoutName:  string;
      FSavedWidthsRead: boolean;
      FWidthsPerContest: boolean;

      (* THE QTH COLUMN AS THE OPEN CONTEST STATES IT, copied by ReadListRule
        so that a paint asks no contest anything. FListItems is
        TContestBase.QTHColumnItemsPerLine: 0 is every contest but POTA, and
        testing it is all the extra work such a contest does. *)
      FQTHHeading:  string;
      FListItems:   integer;

      (* THE LIST IN EVERY RECORD, for a contest whose QTH column is one, and
        how many records from the first have been read. Empty otherwise. See
        ReadListTexts for why every record and not the cached ones. *)
      FListText:    array of string;
      FListKnown:   integer;

      procedure ReadListRule;
      procedure ReadListTexts;
      procedure LayOutRowHeights;
      function  IsListColumn(const aColumn: LogColumnsType): boolean;
      function  ListTextWidth(const aText: string): integer;
      function  ListFittedWidth(const aList: string): integer;
      function  GetLineHeight: integer;
      procedure SetLineHeight(const aValue: integer);
      procedure ForgetRows;
      procedure StoreRows(const aFirstIndex: Int64;
                          var aRows: array of TLogGridRow);
      function  Fetch(const aIndex: Int64): PLogGridCacheEntry;
      procedure FillBatch(const aFirstIndex: Int64);
      procedure SizeColumnsAsDeclared;
      procedure SizeColumnsToFit;
      function  AnyRowCached: boolean;
      function  AtEnd: boolean;
      procedure ShowNewestRow;
      procedure SetRecordCount(const aValue: Int64);
      procedure SetMatchText(const aValue: string);
      procedure UseRowColors(const aRow: TLogGridRow; const aSelected: boolean);
      procedure DrawNotes;
      procedure DrawMatchIn(const aRect: TRect; const aText: string;
                            aTextLeft: integer);
      function  GetSelectedRecord: Int64;
      procedure SetSelectedRecord(const aValue: Int64);
      procedure SetOnPlayRecording(const aValue: TLogPlayRecordingEvent);
      procedure AskToPlay(const aKind: TRecordingKind);
      procedure PlayQsoClick(Sender: TObject);
      procedure PlayOriginalRecordingClick(Sender: TObject);
      function  GetShowHeader: boolean;
      procedure SetShowHeader(const aValue: boolean);
      procedure SetLayoutName(const aValue: string);
      procedure ReadSavedWidths;
      function  UserWidth(const aColumn: LogColumnsType): integer;
      function  HeaderTextWidth(const aColumn: LogColumnsType): integer;
      function  HeaderText(const aColumn: LogColumnsType): RawByteString;
      (* LogCellPad for the canvas's current font. The caller has assigned it. *)
      function  CellPad: integer;
      (* The canvas in the font a VALUE of aColumn is painted in: the grid's
        Font, with LogCellFontStyle's weight. Painting and every measurement
        of a value go through it, so a column is never sized in one font and
        drawn in another. Headers stay in the grid's own Font. *)
      procedure ApplyDrawnColors(Sender: TObject);
      procedure AssignCellFont(const aColumn: LogColumnsType);
      (* WHERE THE COLUMN SHOWN AT aIndex PUTS ITS TEXT (LogColumnAlignment). *)
      function  ColumnAlignmentAt(const aIndex: integer): TAlignment;
      (* THE EXTRA ROOM A HEADING TAKES ON EACH SIDE, beyond CellPad: one
        CellPad on a side that faces a neighbour's heading across the shared
        edge (LogHeadingsFace), else 0. The canvas holds the font. *)
      procedure HeadingInsets(const aIndex: integer;
                              out aLeft, aRight: integer);
      (* THE NARROWEST A COLUMN CAN BE AND SHOW ITS WHOLE HEADING: the text in
        the grid's Font, CellPad either side and the facing insets. Every
        heading floor goes through this, so measuring and painting agree.
        Leaves the canvas in the grid's Font. *)
      function  HeadingFloor(const aIndex: integer): integer;
      (* THE WIDEST OF A COLUMN'S HEADING FLOOR AND ITS CACHED VALUES PLUS THE
        PAD EITHER SIDE -- the one measurement fit-and-fill, MinimumWidth and
        the divider double-click share. The heading is in the grid's Font,
        the values in the cell font; the values never take a heading inset.
        Leaves the canvas in the grid's Font. *)
      function  FittedWidth(const aIndex: integer): integer;
   protected
      (* A divider was dragged or double-clicked: the width is this grid's,
        and is marked for the settings file -- see the body. *)
      procedure HeaderSized(IsColumn: boolean; index: integer); override;
      (* Fills the strip below the last row. See the body. *)
      procedure Paint; override;
      (* Tells the widget set the horizontal bar is off, which the LCL
        never does by itself. See the body. *)
      procedure CreateWnd; override;
      procedure DrawCell(aCol, aRow: integer; aRect: TRect;
                         aState: TGridDrawState); override;
      procedure DoOnResize; override;
      (* The name of the park under the mouse, as a hint (issue 515). *)
      procedure MouseMove(Shift: TShiftState; X, Y: integer); override;

      (* The last moment the OLD geometry is still true -- see the body. *)
      procedure DoSetBounds(aLeft, aTop, aWidth, aHeight: integer); override;

      (* The first moment the columns can be measured -- see SizeColumns. *)
      procedure InitializeWnd; override;

      (* A right-click selects the QSO under it. No QSO there, no menu. *)
      procedure DoContextPopup(MousePos: TPoint; var Handled: Boolean); override;

      (* Double-clicking a column divider fits the column to its contents --
        see the body. *)
      procedure AutoAdjustColumn(aCol: integer); override;
   public
      constructor Create(aOwner: TComponent); override;

      (* Take the colors of a main window element, as the log does, instead of
        TR4W's black on white; kept when the program turns dark or light. *)
      procedure UseElementColors(const aElement: TMainWindowElement);

      (* Rebuild the visible columns from ColumnsArray and distribute the
        width. Call after a contest changes which columns are enabled. *)
      procedure BuildColumns;

      (* Share the width out among the visible columns -- see the body. *)
      procedure SizeColumns;

      (* THE NARROWEST THE GRID CAN BE AND STILL SHOW EVERY COLUMN.

        For a form to refuse to be resized below it. Without this an operator
        drags the window narrow and columns simply fall off the right-hand edge
        with nothing to say they exist -- NY4I, 2026-09-04: "i should not be
        able to resize smaller than a form that shows all the columns."

        Measured the same way lgsFitAndFill measures, so the two agree by
        construction rather than by both being kept up to date. *)
      function MinimumWidth: integer;

      (* THE PARK DRAWN AT A POINT of a contest whose QTH column is a list of
        parks: the one item, 'US-4562@US-CA', of the line it stands on. ''
        anywhere else, and in every other contest. *)
      function ParkAtPoint(aX, aY: integer): string;

      (* Forget every cached row and repaint. The log changed under us. *)
      procedure Reload;

      (* Put the newest QSO in view, which is where an operator looks. *)
      procedure ScrollToEnd;

      (* A new row height (a scale step), re-measured columns, and a view
        that was following the newest QSO still showing it whole -- see the
        body. *)
      procedure ApplyRowHeight(const aHeight: integer);

      (* THE HEIGHT OF ONE LINE OF THE LOG -- TCustomGrid's property, with one
        thing added. The LCL's setter puts every row back to one line, so in a
        contest whose QTH column is a list the heights are laid out again
        after it. Hidden here rather than left to each owner: Log Search and
        the B4 list assign it directly. For any other contest it is the
        inherited assignment and nothing else. *)
      property DefaultRowHeight: integer read GetLineHeight write SetLineHeight;

      (* The record index under the current row, or -1 if the grid is on its
        header or empty. This is the only place row->record is computed. *)
      property SelectedRecord: Int64 read GetSelectedRecord write SetSelectedRecord;

      (* The record drawn at this point of the grid, or -1: the header, and the
        empty space below the last row, are no record. *)
      function RecordAtPoint(aX, aY: integer): Int64;

      (* How many log records exist. Setting it is what makes the log appear. *)
      property RecordCount: Int64 read FRecordCount write SetRecordCount;

      (* PLAY QSO AND PLAY FULL RECORDING ON THE RIGHT-CLICK MENU (issue 575), for the QSO that is
        SelectedRecord by then. Assigning it is what gives the grid the menu, so
        a log window has one by naming its handler and in no other way. *)
      property OnPlayRecording: TLogPlayRecordingEvent read FOnPlayRecording write SetOnPlayRecording;
      (* Without a handler, or when it answers no, the menu has Play QSO alone. *)
      property OnOffersOriginalRecording: TLogOffersOriginalEvent read FOnOffersOriginalRecording
                                                               write FOnOffersOriginalRecording;

      (* THE HEADING ROW, ON OR OFF -- NO COLUMN HEADER (issue 352). It is the
        one fixed row, and every row->record sum here is taken against
        FixedRows, so hiding it shifts no record. The setter keeps RowCount
        equal to FixedRows plus the records in the order the LCL accepts, and
        keeps the selection (or the newest QSO in view). Applied from
        uColumnHeaders, at creation and when the setting changes. *)
      property ShowHeader: boolean read GetShowHeader write SetShowHeader;

      property OnFetchRows: TLogRowsFetchEvent read FOnFetchRows write FOnFetchRows;

      (* Declared widths, or fitted to the contents and stretched to the
        window. See TLogGridSizing. *)
      property Sizing: TLogGridSizing read FSizing write FSizing;

      (* THE TYPED TEXT, HIGHLIGHTED WHERE IT MATCHED -- searching for "TV"
        marks the TV in N6TV (NY4I, 2026-09-04).

        Case-insensitive, and only in MatchColumn: a callsign search that lit
        up matching characters in the date or the frequency would be noise.
        Set MatchText to '' to turn it off, which is the default. *)
      property MatchText: string read FMatchText write SetMatchText;
      property MatchColumn: LogColumnsType read FMatchColumn write FMatchColumn;

      (* Definable, because legibility depends on the operator's colours. The
        default is the find-in-page convention -- black on yellow -- which
        reads on the white row background AND on the selection blue, where a
        change of TEXT colour alone would not. *)
      property MatchColor: TColor read FMatchColor write FMatchColor;
      property MatchTextColor: TColor read FMatchTextColor write FMatchTextColor;

      (* THE NAME THIS GRID'S COLUMN WIDTHS ARE KEPT UNDER in the 'columns'
        section of settings\tr4w.json (issue 234). '' keeps nothing: a drag
        still holds for the session, but is not written. Set by the owner
        before the grid is first sized. *)
      property LayoutName: string read FLayoutName write SetLayoutName;

      (* THE MAIN LOG'S RULE: ITS WIDTHS ARE THE OPEN CONTEST'S, NOT THE USER'S
        (NY4I, 2026-11-06 -- the columns it shows depend on the contest).

        True reads and writes uColumnWidthStore.ContestColumnWidths, which
        uLogStore fills from the contest database at the open and writes back
        at the close; the 'columns' section of settings\tr4w.json is neither
        read nor written, and LayoutName is not used. Read at every sizing,
        so a store filled after the grid first sized still reaches it. The
        clamp, the 96-dpi conversion and the column token are the same as the
        per-user path's. Only the main log sets it. *)
      property WidthsPerContest: boolean read FWidthsPerContest write FWidthsPerContest;
   end;

(* THE SPACE EITHER SIDE OF A CELL'S TEXT, FOR A FONT aTextHeight px TALL.

  It was a fixed 3 px. The main log's text follows the window scale, up to
  ws 43, and QsS (right-aligned) sits beside Callsign (left-aligned): the two
  headings were 3 + 3 px and a grid line apart at every size, which at a 40 px
  font reads as one word ("QsS Callsign" touching, NY4I 2026-11-21). The pad
  now grows with the font: a sixth of its height, never less than 3 -- so it
  is still exactly 3 px up to a 23 px text height, which covers every window
  below about ws 21 and the other log windows at the system font. Sizing and
  painting both ask it, so the text never clips against the width it was
  measured for. *)
function LogCellPad(const aTextHeight: integer): integer;

(* HOW A LOG ROW LOOKS -- the UI refresh proposal's "Band strip and log grid"
  (docs/TR4W_UI_REFRESH_PROPOSAL.md, 2026-11-22). Pure, so the decisions are
  unit tested (uTestLogGridStyle); DrawCell resolves every colour through
  ColorToRGB before it asks, because a system colour is an index, not RGB.
  Colours are $00BBGGRR longints, as uRemMultWorkState's are. *)

const
   (* A soft rule must still be SEEN: never closer to its window than this. *)
   LOG_RULE_MIN_CONTRAST = 1.3;

(* THE VERTICAL RULE BETWEEN COLUMNS, DERIVED FROM THE WINDOW'S OWN COLOUR.

  Not a literal and not the LCL's clSilver: the window colour is the
  operator's (TR4WEditableLogApplyColors), so a fixed grey would be a heavy
  line on white and invisible on a dark window. The window colour moved a
  fraction of the way toward the text that reads on it (black on a light
  window, white on a dark one), and further if that is not yet
  LOG_RULE_MIN_CONTRAST away from the window. *)
function LogSoftRuleColor(const aWindowRGB: longint): longint;

(* THE WEIGHT OF A VALUE: bold for the callsign column, the grid's own style
  for every other. A font already bold comes back unchanged -- there is no
  heavier weight in a TFont. *)
function LogCellFontStyle(const aColumn: LogColumnsType;
                          const aBase: TFontStyles): TFontStyles;

(* THE WEIGHT OF A COLUMN HEADING: a label, so uMainLayout.MainTextBold's
  label weight (regular) over the grid's own style (2026-11-30). Drawn only;
  every width is still measured in the grid's Font. *)
function LogHeadingFontStyle(const aBase: TFontStyles): TFontStyles;

(* WHERE A COLUMN'S TEXT SITS. The numbers an operator compares down the log
  -- the serials sent and received, the QSO points and the frequency -- are
  right-aligned, so their digits line up whatever their length; every other
  column keeps the LVCFMT_ flag ColumnsArray declares. Heading and value are
  aligned alike. ColumnsArray itself is not changed. *)
function LogColumnAlignment(const aColumn: LogColumnsType;
                            const aDeclaredAlign: byte): TAlignment;

(* TWO HEADINGS THAT MEET AT THEIR SHARED EDGE (2026-11-30): a right-aligned
  column shown immediately before a left-aligned one ("QsS" then "Callsign",
  "Freq" then "Op"). Both headings sit against the same divider, only the two
  pads apart, and read as one word. Such a pair takes an extra inset on each
  facing side (TLogGrid.HeadingInsets). Decided from alignment, never from a
  column's name. *)
function LogHeadingsFace(const aLeftAlign, aRightAlign: TAlignment): boolean;

(* ONE ROW'S BACKGROUND AND TEXT. A deleted QSO is red and an X-QSO grey,
  whether or not the row is selected; the selection moves only the
  background (the grid's SelectedColor), so those two meanings survive it.
  Deleted wins over X-QSO. *)
procedure LogRowColors(const aDeleted, aXQSO, aSelected: boolean;
                       const aWindowRGB, aTextRGB, aSelectedRGB: longint;
                       out aBackRGB, aForeRGB: longint);

(* A COMMA-SEPARATED LIST IN A CELL, BROKEN ONLY AFTER A COMMA (2026-12-21).

  Every line but the last ends with its comma, so an operator reading one line
  can see the list goes on; an item keeps its own punctuation
  ('US-4562@US-CA'). Always at least one line: an empty list is one empty
  line. Not the canvas's Wordbreak, which breaks at spaces and these have
  none. *)

(* The items one by one, each with the comma that follows it. *)
function LogListItems(const aList: string): TLogListLines;

(* aPerLine items to a line, whatever their width: the lines the column is
  sized to. *)
function LogListByCount(const aList: string; const aPerLine: integer): TLogListLines;

(* As many whole items on each line as fit aRoom pixels, and at least one -- an
  item too wide for the column has a line to itself, where the painting cuts
  it with an ellipsis. *)
function LogListWrapped(const aList: string; const aRoom: integer;
                        const aWidthOf: TLogListWidth): TLogListLines;

implementation

uses
   (* FIRST, so every unit below still wins any name it shares (this tree
      resolves a name to the LAST unit declaring it). *)
   uCrashLog,        (* LogCaughtException -- a list column that could not be read *)
   uAppStrings,      (* SLogColumnITURegion, SLogColumnMemberNumber, the SLogColumnRST* pair
                        and SLogColumnState -- the headings ColumnsArray's tokens are not *)
   uDrawingDark,     (* WatchDrawingDark *)
   uDrawnColors,     (* RoleColor, DrawnElement -- light or dark, issue 408 *)
   uSettingsModel,   (* Settings.Log.ColumnAutoSize -- was the global ColumnAutoSize *)
   uColumnHeaders,   (* ApplyColumnHeaders -- NO COLUMN HEADER, issue 352 *)
   uColumnWidthStore, (* TColumnWidthStore, ClampRestoredWidth -- issue 234 *)
   uParkHint,        (* ParkHintText, ShowParkHint *)
   uLCLFormHelpers,  (* LoadSavedColumnWidths, NoteColumnWidth, the 96-dpi scaling *)
   utils_text,       (* LclText -- a header's text, converted for the LCL once *)
   PostUnit,         (* Contest -- the open contest's handle *)
   uMainLayout,      (* LogRowHeight -- the row height the layout assumes *)
   uRemMultWorkState, (* ContrastRatio, ReadableTextOn -- LogSoftRuleColor *)
   uContestRegistry; (* ContestIdentity -- what the contest says of a column *)

const
   (* A DIRECT-MAPPED CACHE, sized to comfortably exceed a screenful so that
     scrolling never evicts a row it is about to ask for again. Direct-mapped
     rather than an LRU because the access pattern is a contiguous window --
     index mod N collides only between rows N apart, which are never on screen
     together. *)
   (* WHY A CACHE AT ALL, with a number attached -- section 9a asks for exactly
     that and the first version of this file did not have one.

     DrawCell is called PER CELL. A log row is fourteen columns, so painting one
     row asks for it fourteen times; without somewhere to put the answer that is
     fourteen fetches for one row, and it stays fourteen however cheap the fetch
     becomes. That is a property of the control, not a performance guess.

     512 entries, direct-mapped: index mod N collides only between rows N apart,
     which are never on screen together. *)
   CACHE_ROWS = 512;

   (* HOW MANY ROWS ONE FETCH ASKS FOR. A screenful is a handful, but the fetch
     costs an OFFSET walk to reach its first row whatever its size, so a batch
     amortises that over the rows that follow -- and scrolling asks for the next
     ones anyway. *)
   BATCH_ROWS = 64;

   (* HOW MANY ROWS ONE FETCH ASKS FOR WHEN THE WHOLE LOG IS READ for a list
     column (ReadListTexts). No more than CACHE_ROWS, so one fetch never
     evicts its own rows. *)
   LIST_FETCH_ROWS = CACHE_ROWS;

   (* Breathing room after an auto-fit, so the widest value does not sit hard
     against the divider. The Win32 original used 12 for the same reason. *)
   DIVIDER_DBLCLICK_PAD = 12;

   (* Breathing room either side of a cell's text: the floor. See LogCellPad. *)
   CELL_PAD = 3;
   CELL_PAD_DIVISOR = 6;

   (* No column narrower than this, whatever the table says -- a zero-width
     column is invisible and cannot be dragged back. *)
   MIN_COLUMN_WIDTH = 8;

(* THE STRIP BELOW THE LAST ROW IS OURS TO PAINT.

  A grid draws whole rows. When its height is not a multiple of the row height
  the remainder belongs to no row, and the LCL leaves it alone -- so the widget
  set's own background shows through. On Win32 that is close enough to the
  grid's white to pass unnoticed; gtk2 paints a themed, recessed grey, which is
  indistinguishable from a scroll-bar trough.

  NY4I reported it six times across two days, as a horizontal scroll bar with a
  thumb, and I named the wrong control three times before measuring. The bounds
  dump put the grid at T=119 H=125 and the status panels at T=244 -- meeting
  exactly, which left nowhere else for the band to be. The arithmetic finished
  it: 125 is six rows of 19 plus ELEVEN PIXELS.

  WHY NOT ROUND THE HEIGHT INSTEAD. That was tried first and it is the wrong
  layer. This grid is anchored [akLeft, akTop, akRight, akBottom], so the LCL
  stretches it whenever the form is restored to a saved size, without passing
  through any setter -- a height fixed at creation is undone by the first
  resize. And a machine with no saved window position never sees that happen,
  which is precisely how the snap came to look like a fix from here while
  NY4I still had the band.

  CheckEditableWindowHeight had already settled the principle: "The list
  scrolls now, so there is no reason to make a whole number of rows fit." A
  fractional height is fine. An unpainted remainder is not.

  ONLY BELOW THE LAST ROW OF THE LOG, AND THE GRID SAYS WHERE THAT IS NOW:
  CellRect of the last row is its place at the current scroll position. Past
  the bottom of the client, there is nothing to fill.

  IT DOES NOT "DRAW WHOLE ROWS AND STOP", which is what this routine assumed
  until 2026-11-28: it filled everything below the last whole row that fits,
  rows or no rows. With more QSOs below, the LCL draws the next one PARTLY
  there, and the fill wiped it. A scroll then BLITS what is on screen up
  (TCustomGrid.ScrollBy, ScrollWindowEx) and repaints only the strip it
  exposed, so the wiped part travelled up the log: after a few small scrolls
  every row showed only a slice of itself (NY4I during CQ WW, scrollbar thumb;
  reproduced on the test VM with the down arrow). *)
procedure TLogGrid.Paint;
var
   rest:  TRect;
   drawn: integer;
begin
   inherited Paint;
   DrawNotes;

   drawn := CellRect(0, RowCount - 1).Bottom;

   (* 0 is CellRect's answer for "no such cell": fill nothing then, never the
     whole grid. *)
   if (drawn <= 0) or (drawn >= ClientHeight) then
      begin
      Exit;
      end;

   rest := Rect(0, drawn, ClientWidth, ClientHeight);
   Canvas.Brush.Color := Color;
   Canvas.Brush.Style := bsSolid;
   Canvas.FillRect(rest);
end;

(* SAY IT OUT LOUD: THERE IS NO HORIZONTAL SCROLL BAR.

  NY4I, 2026-09-10: "can we fix the implementation in Laz on linux to
  accurately set the horzscrollbar to false (as opposed to your just checking
  it)?" Yes, and this is that -- and his scepticism about my last explanation
  was better founded than my explanation was. A gap between two controls does
  not have a thumb in it.

  THE LCL NEVER TELLS THE WIDGET SET. TCustomGrid.UpdateHorzScrollBar is the
  only thing that would, and it is guarded:

      NeedUpdate := FHSbVisible <> Ord(AVisible);
      if NeedUpdate then ScrollBarShow(SB_HORZ, aVisible);

  FHSbVisible starts at 0, and for ssAutoVertical GetSBVisibility computes
  HsbVisible = False. They agree, so ScrollBarShow is NEVER CALLED, and
  whatever state the widget set created the control in is what the operator
  gets. On Win32 that is nothing; the LCL's own belief and the screen happen to
  match. On gtk2 they need not, and nothing in the LCL ever reconciles them.

  ScrollBarIsVisible does not help either -- it reads the same cache
  (grids.pas:3531), with a comment explaining that asking the widget set
  directly is unsafe on Gtk2. So the LCL cannot even see the disagreement.

  CreateWnd IS THE RIGHT MOMENT: the handle exists, so the call reaches the
  widget set, and it runs again if the handle is ever recreated. ScrollBarShow
  is TCustomGrid's own protected method, so this is the LCL's API rather than a
  raw platform call -- which is what CLAUDE.md asks for.

  IF THIS IS NOT THE BAND, IT IS STILL CORRECT. Stating a property the program
  actually holds, rather than assuming a default, is right whatever it turns
  out to fix.

  AND A VIEW THAT WAS FOLLOWING THE LOG STILL IS ONCE THE WINDOW EXISTS
  (2026-12-19). Before there is a window, TWinControl.GetClientRect answers
  with the control's whole bounds and does not take off the bsSingle border,
  so a ScrollToEnd asked then (MainUnit does, at startup, before the main
  window is shown) aims at a bottom 4 px too low: topRow=10 for 14 QSOs in a
  175 px grid, where 11 is the true bottom, and the newest QSO is cut off.
  Creating the window does not change the bounds, so DoSetBounds never runs;
  InitializeWnd's own Resize does reach DoOnResize, but FWasAtEnd there is
  whatever the LAST bounds change saw -- for a log laid out after it was
  loaded, the top of it, so "not following" (uTestLogGridFollowsEnd builds
  exactly that; laid out before loading, the grid follows and the defect
  does not show).

  So the question "was it following?" is asked HERE, BEFORE inherited: TopRow
  and the grid's cache still describe the same, windowless geometry, as they
  do in DoSetBounds. Asked after, the cache is re-measured (TCustomGrid's
  CreateWnd ends with VisualChange) and a view that was at the end no longer
  reads as at the end -- which is the defect itself. Not in InitializeWnd:
  TWinControl.CreateWnd calls it from inside, BEFORE that VisualChange, so
  the cache there is still the windowless one and the clamp would read the
  old bottom (from the LCL source; not measured). The viewport only
  (ShowNewestRow): the selection stays put.

  THE REAL CLIENT MAY NOT EXIST YET EITHER (macOS CI, 2026-12-20). The scroll
  here is right only where the widget set reports the bordered client by the
  end of inherited CreateWnd -- Windows and gtk2. Cocoa does not: its handle
  is a document view inside a manual scroll view inside a scroll host with a
  bezel border (TCocoaWSCustomControl.CreateHandle), and the document view is
  created at the whole bounds. The client shrinks when Cocoa lays the scroll
  view out, and that reaches the LCL later as an LM_SIZE with unchanged
  bounds (cocoacommoncallback's ClientResized) -> DoAdjustClientRectChange ->
  Resize -> DoOnResize, with no DoSetBounds before it. So the scroll here
  clamps to the windowless bottom (top row 10 against a 173 px client, the
  newest row's bottom at 174), and DoOnResize must still know the view was
  following. The verdict asked above is therefore carried into FWasAtEnd,
  which is what DoOnResize reads. (Read from the Lazarus 4.8 Cocoa source;
  not run on a Mac.) *)
procedure TLogGrid.CreateWnd;
var
   followEnd: boolean;
begin
   followEnd := AtEnd;

   inherited CreateWnd;

   if HandleAllocated then
      begin
      ScrollBarShow(SB_HORZ, False);
      end;

   if followEnd then
      begin
      ShowNewestRow;
      end;

   FWasAtEnd := followEnd;
end;

constructor TLogGrid.Create(aOwner: TComponent);
begin
   inherited Create(aOwner);

   SetLength(FCache, CACHE_ROWS);
   Reload;

   FRecordCount := 0;

   (* goRowSelect: a log row is the unit an operator selects, never a cell.
     goThumbTracking: the rows follow the scrollbar thumb while it is dragged
     rather than jumping when it is released. goColSizing lets the operator
     drag a column edge, which is the feature the old header-tracking code in
     uMainWindowProc existed to provide and no longer has to. *)
   (* goDblClickAutoSize: double-clicking a divider fits the column -- see
     AutoAdjustColumn. *)
   Options := [goRowSelect, goThumbTracking, goColSizing, goDblClickAutoSize,
               goVertLine, goHorzLine];

   FSizing    := lgsDeclared;

   (* A GRID NOBODY HAS SCROLLED YET IS FOLLOWING THE LOG. Left False, the
     first resize after startup would be the one resize that does not keep
     the newest QSO in view. *)
   FWasAtEnd  := True;

   FMatchText      := '';
   FMatchColumn    := logColCallsign;
   FNeedsFit  := True;

   FixedCols     := 0;
   FixedRows     := 1;
   ColCount      := 1;
   RowCount      := 1;
   (* NO COLUMN HEADER from birth, so no host has to remember it. *)
   ApplyColumnHeaders(Self);
   (* ssVertical, NOT ssAutoVertical.

     THE BAND UNDER THE LAST ROW IS A REAL HORIZONTAL SCROLL BAR WITH A THUMB.
     Seen at last by capturing NY4I's actual screen with xwd and cropping the
     window: a grey trough with a lighter thumb at the left, full width,
     immediately below the last QSO. Seven reports, and every earlier answer of
     mine was reasoning rather than looking.

     WHY AN AUTO STYLE DOES NOT SUPPRESS IT. TCustomGrid.GetSBVisibility does
     compute HsbVisible := False for ssAutoVertical -- I checked that, and it
     is true, and it is not enough. UpdateHorzScrollBar only calls
     ScrollBarShow when its cached FHSbVisible DISAGREES with the new value:

         NeedUpdate := FHSbVisible <> Ord(AVisible);
         if NeedUpdate then ScrollBarShow(SB_HORZ, aVisible);

     FHSbVisible starts at 0 and the computed value is also False, so they
     agree, so ScrollBarShow is NEVER CALLED -- and whatever the widget set
     created the control with stays. On Win32 that is nothing. On gtk2 it is a
     visible bar.

     THE CACHE IS THE BUG, AND IT IS NOT OURS TO FIX. Naming the vertical bar
     explicitly takes the horizontal one out of that machinery altogether. A
     log that scrolls always wants its vertical bar, so a permanent one costs
     nothing. *)
   ScrollBars    := ssVertical;
   BorderStyle   := bsSingle;
   (* THE SAME HEIGHT THE REST OF THE WINDOW IS LAID OUT WITH.
     MainUnit.LayOutMainWindow sizes the main log as
     30 + rows * (ws + 2) (uMainLayout.LogHeightForRows), so a row is ws + 2
     (uMainLayout.LogRowHeight) and the arithmetic on both sides of the layout
     agrees. *)
   DefaultRowHeight := LogRowHeight(ws);

   (* A TINT, NOT A SYSTEM COLOUR. It has to say "this row is current" while
     remaining obviously part of the log, and it has to do that against black,
     red (deleted) and grey (X-QSO) text, which is why the row keeps its own
     font colour and only the background moves.

     NOT clHighlight and NOT clBtnFace. The first is a saturated selection
     colour meant for a control with the keyboard, and this one never has it;
     the second is window chrome and produced a bar that read as a scroll-bar
     trough on gtk2. A fixed light blue is neither, on any theme.

     FadeUnfocusedSelection OFF so the LCL leaves the choice alone: its own
     unfocused path substitutes clBtnFace, which is the colour this is
     avoiding. It is crLogSelection, with every other color of this grid. *)
   FadeUnfocusedSelection  := False;
   WatchDrawingDark(Self, ApplyDrawnColors);

   (* THE FONT IS THE MAIN WINDOW'S, applied by the owner through
     MainUnit.ApplyMainFontTo -- the operator chooses it, and a log in a
     different typeface from the rest of the window is exactly what the first
     version of this looked like. *)
end;

(* EVERY COLOR THIS GRID HAS, light or dark: when it is made and when that
  changes. *)
procedure TLogGrid.ApplyDrawnColors(Sender: TObject);
var
   back: TColor;
   fore: TColor;
begin
   if FHasElement then
      begin
      DrawnElement(FElement, back, fore);
      end
   else
      begin
      DrawnPair(trWhite, trBlack, True, True, back, fore);
      end;
   Color           := back;
   Font.Color      := fore;
   FixedColor      := RoleColor(crGridHeader);
   GridLineColor   := RoleColor(crGridLine);
   SelectedColor   := RoleColor(crLogSelection);
   FMatchColor     := RoleColor(crMatch);
   FMatchTextColor := RoleColor(crMatchText);
   Invalidate;
end;

procedure TLogGrid.UseElementColors(const aElement: TMainWindowElement);
begin
   FHasElement := True;
   FElement    := aElement;
   ApplyDrawnColors(Self);
end;

(* WHICH COLUMNS ARE SHOWN, AND IN WHICH ORDER.

  ColumnsArray is the source of truth -- Enable says whether a column applies
  to this contest, and it changes when the contest does. FColumnOf maps a grid
  column back to its LogColumnsType so that painting never has to re-walk the
  enable flags. *)
procedure TLogGrid.BuildColumns;
var
   c: LogColumnsType;
   n: integer;
begin
   ReadListRule;

   n := 0;
   SetLength(FColumnOf, Ord(High(LogColumnsType)) - Ord(Low(LogColumnsType)) + 1);

   for c := Low(LogColumnsType) to High(LogColumnsType) do
      begin
      if not ColumnsArray[c].Enable then
         begin
         Continue;
         end;
      FColumnOf[n] := c;
      Inc(n);
      end;

   SetLength(FColumnOf, n);

   if n = 0 then
      begin
      (* A contest with no enabled columns cannot happen, but a grid with zero
        columns can be constructed and would divide by zero below. *)
      n := 1;
      SetLength(FColumnOf, 1);
      FColumnOf[0] := logColCallsign;
      end;

   ColCount := n;
   SizeColumns;
end;

(* THE WIDTHS, AS THE ORIGINAL SET THEM.

  ColumnsArray[].Width IS A COUNT IN `ws` UNITS, NOT CHARACTERS AND NOT PIXELS.
  CreateEditableLog set each column to Width * ws -- ws being the main window's
  scale unit (WINDOW SIZE + 12 then; the window's width since plan stage e4) -- and that is the whole rule. There was no
  redistribution of leftover width.

  GETTING THIS WRONG IS WHAT MADE THE GRID LOOK NOTHING LIKE THE PROGRAM. The
  first version multiplied by the width of a character instead, which is a
  third of ws, so every column came out cramped; then it handed ALL the
  leftover width to the callsign column, which became about five hundred pixels
  with the callsign at its left edge. That is the empty channel down the middle
  of the window in NY4I's screenshot, and the reason Freq and Op were jammed
  together at the right.

  THREE CASES, and they are the original's, in order:

    1. The operator has dragged this column -- UserWidth, in pixels, never
       narrower than its header. Their width wins over everything.
    2. ColumnAutoSize, for columns from logColNumberReceive rightwards: fit the
       header. LVSCW_AUTOSIZE_USEHEADER fits the wider of header and content,
       and a virtual grid has no content to measure, so it is the header text
       against the declared width.
    3. Otherwise Width * ws. *)
procedure TLogGrid.SizeColumns;
begin
   if Length(FColumnOf) = 0 then
      begin
      Exit;
      end;

   (* NOT BEFORE THERE IS A WINDOW TO MEASURE IN.

     Canvas on a control with no handle allocated raises, and this is reached
     from BuildColumns, which a form calls from its OnCreate -- before the form
     is shown and therefore before either has a handle. That is an access
     violation on opening a window, which is what it did (NY4I, 2026-09-04:
     "I also cannot open the view/edit log window").

     InitializeWnd calls this again the moment the handle exists, so nothing is
     lost by declining now. *)
   if not HandleAllocated then
      begin
      Exit;
      end;

   if FSizingNow then
      begin
      Exit;
      end;

   FSizingNow := True;
   try
      ReadSavedWidths;

      (* Before the widths, which are fitted to the rows it reads. *)
      if FListItems > 0 then
         begin
         ReadListTexts;
         end;

      case FSizing of
         lgsFitAndFill:
            begin
            SizeColumnsToFit;
            end;
         else
            begin
            SizeColumnsAsDeclared;
            end;
         end;

      (* After the widths: how a list wraps depends on its column's. The
        caller scrolls, if it has to, after this. *)
      if FListItems > 0 then
         begin
         LayOutRowHeights;
         end;
   finally
      FSizingNow := False;
   end;
end;

(* THE WIDTHS AS THE ORIGINAL SET THEM.

  ColumnsArray[].Width IS A COUNT IN `ws` UNITS, NOT CHARACTERS AND NOT PIXELS.
  CreateEditableLog set each column to Width * ws -- ws being the main window's
  scale unit (WINDOW SIZE + 12 then; the window's width since plan stage e4) -- and that is the whole rule. There was no
  redistribution of leftover width.

  GETTING THIS WRONG IS WHAT MADE THE GRID LOOK NOTHING LIKE THE PROGRAM. The
  first version multiplied by the width of a character instead, which is a
  third of ws, so every column came out cramped; then it handed ALL the
  leftover width to the callsign column, which became about five hundred pixels
  with the callsign at its left edge -- an empty channel down the middle of the
  window, with Freq and Op jammed together at the right.

  THREE CASES, and they are the original's, in order:

    1. The operator has dragged this column -- UserWidth, in pixels, never
       narrower than its header. Their width wins over everything.
    2. ColumnAutoSize, for columns from logColNumberReceive rightwards: fit the
       header. LVSCW_AUTOSIZE_USEHEADER fits the wider of header and content,
       and a virtual grid has no content to measure, so it is the header text
       against the declared width.
    3. Otherwise Width * ws. *)
procedure TLogGrid.SizeColumnsAsDeclared;
var
   i:      integer;
   c:      LogColumnsType;
   w:      integer;
   header: integer;
begin
   Canvas.Font.Assign(Font);

   for i := 0 to High(FColumnOf) do
      begin
      c := FColumnOf[i];

      if UserWidth(c) > 0 then
         begin
         (* Never narrower than its own header -- see UserWidth. *)
         w := ClampRestoredWidth(UserWidth(c),
                                 HeadingFloor(i),
                                 MIN_COLUMN_WIDTH);
         end
      else
         begin
         w := ColumnsArray[c].Width * ws;

         if (c >= logColNumberReceive) and Settings.Log.ColumnAutoSize then
            begin
            header := HeadingFloor(i);
            if header > w then
               begin
               w := header;
               end;
            end;
         end;

      if w < MIN_COLUMN_WIDTH then
         begin
         w := MIN_COLUMN_WIDTH;
         end;

      ColWidths[i] := w;
      end;
end;

(* AS NARROW AS THE CONTENTS ALLOW, THEN STRETCHED TO FILL THE WINDOW.

  For a window the operator resizes. Declared widths do not grow with it, so a
  wide window showed a band of grid with nothing in it down the right-hand
  side, and the selected row's highlight stopped in the middle of the window.

  MEASURED FROM THE ROWS THE GRID HAS, which for a search is all of them and
  for a long log is the cached window. The first batch is fetched here if the
  cache is empty, because sizing before any row exists would fit every column
  to its heading and never revisit it.

  THE SURPLUS IS SHARED IN PROPORTION to what each column asked for, so the
  callsign grows more than the zone. Handing it all to one column is what the
  main log did wrong.

  A DEFICIT IS LEFT ALONE: if the contents genuinely need more room than the
  window has, the columns keep their widths and the grid scrolls, rather than
  squeezing every column until nothing is readable. *)
procedure TLogGrid.SizeColumnsToFit;
var
   i, k:   integer;
   c:      LogColumnsType;
   w:      integer;
   want:   array of integer;
   fixed:  array of boolean;
   total:  integer;
   share:  integer;
   spare:  integer;
   given:  integer;
   avail:  integer;
   last:   integer;
begin
   if (FRecordCount > 0) and (not AnyRowCached) then
      begin
      FillBatch(0);
      end;

   Canvas.Font.Assign(Font);
   SetLength(want, Length(FColumnOf));
   SetLength(fixed, Length(FColumnOf));
   total := 0;
   share := 0;
   last  := -1;

   for i := 0 to High(FColumnOf) do
      begin
      c := FColumnOf[i];

      (* A WIDTH THE OPERATOR DRAGGED IS NOT A SUGGESTION. It wins, and it is
        excluded from the surplus below -- otherwise the column they sized by
        hand would be stretched away from the width they chose the moment the
        window got wider. ONE EXCEPTION: when every column has a chosen width,
        the last one takes the surplus anyway, with its width as a floor --
        see below the loop. *)
      if UserWidth(c) > 0 then
         begin
         want[i]  := ClampRestoredWidth(UserWidth(c),
                                        HeadingFloor(i),
                                        MIN_COLUMN_WIDTH);
         fixed[i] := True;
         Inc(total, want[i]);
         Continue;
         end;

      (* Measured in the font the values are painted in -- see FittedWidth. *)
      w := FittedWidth(i);
      if w < MIN_COLUMN_WIDTH then
         begin
         w := MIN_COLUMN_WIDTH;
         end;

      want[i]  := w;

      (* A LIST COLUMN TAKES NO SHARE OF THE SURPLUS. It is sized to
        FListItems items on a line and no wider unless the operator drags it
        (NY4I, 2026-12-21: "at most two parks wide by default"); a share of a
        wide window would undo exactly that. *)
      if IsListColumn(c) then
         begin
         fixed[i] := True;
         Inc(total, w);
         Continue;
         end;

      fixed[i] := False;
      Inc(total, w);
      Inc(share, w);
      last := i;
      end;

   (* THE WHOLE CLIENT WIDTH, AND NOTHING SUBTRACTED FROM IT.

     This used to take off one pixel per column "for the grid lines" and two
     more, and that left a band of empty grid at the right of every log grid
     -- 16 px on the fourteen-column main log (NY4I, 2026-11-06), measured as
     869 of 879 px in uTestColumnWidthStore. An LCL cell's width INCLUDES its
     grid line, so the columns' sum is exactly what the grid draws; and the
     vertical bar is permanent (ssVertical), so ClientWidth already excludes
     it. *)
   avail := ClientWidth;
   spare := avail - total;

   if (spare > 0) and (share > 0) then
      begin
      given := 0;
      for i := 0 to High(FColumnOf) do
         begin
         if fixed[i] then
            begin
            Continue;
            end;

         if i = last then
            begin
            (* THE LAST FREE COLUMN TAKES THE REMAINDER, so integer division
              cannot leave a few pixels of blank grid -- which is the whole
              complaint this routine exists to answer. *)
            Inc(want[i], spare - given);
            end
         else
            begin
            k := (spare * want[i]) div share;
            Inc(want[i], k);
            Inc(given, k);
            end;
         end;
      end
   else if spare > 0 then
      begin
      (* EVERY COLUMN HAS A CHOSEN WIDTH, SO NONE IS FREE TO TAKE THE SURPLUS
        -- and the grid ended at 480 of 879 px. The LAST visible column takes
        it, the rule the External logger grid follows (its last column absorbs
        the slack). Its chosen width is a floor: the window narrowing gives the
        slack back, and never squeezes it below what the operator chose. *)
      Inc(want[High(FColumnOf)], spare);
      end;

   for i := 0 to High(FColumnOf) do
      begin
      ColWidths[i] := want[i];
      end;
end;

procedure TLogGrid.UseRowColors(const aRow: TLogGridRow; const aSelected: boolean);
var
   back: longint;
   fore: longint;
begin
   LogRowColors(aRow.Deleted, aRow.XQSO, aSelected,
                longint(ColorToRGB(Color)), longint(ColorToRGB(Font.Color)),
                longint(ColorToRGB(SelectedColor)), back, fore);
   Canvas.Brush.Color := TColor(back);
   Canvas.Font.Color  := DrawnTextOn(TColor(back), TColor(fore));
end;

(* A NOTE'S TEXT, across the callsign cell and the empty cells after it (issue
  21): the callsign column alone shows about ten characters of eighty. After
  the cells, because each cell is painted by itself and would cover it. *)
procedure TLogGrid.DrawNotes;
var
   first: integer;
   last:  integer;
   r:     integer;
   e:     PLogGridCacheEntry;
   area:  TRect;
   style: TTextStyle;
begin
   first := 0;
   while (first <= High(FColumnOf)) and (FColumnOf[first] <> logColCallsign) do
      begin
      Inc(first);
      end;
   if first > High(FColumnOf) then
      begin
      Exit;
      end;

   style := Default(TTextStyle);
   style.SingleLine  := True;
   style.Layout      := tlCenter;
   style.EndEllipsis := True;
   style.Clipping    := True;

   for r := TopRow to RowCount - 1 do
      begin
      area := CellRect(first, r);
      if area.Top >= ClientHeight then
         begin
         Break;
         end;
      e := Fetch(r - FixedRows);
      if (not e^.Row.Valid) or (not e^.Row.IsNote) then
         begin
         Continue;
         end;

      last := first;
      while (last < High(FColumnOf)) and (e^.Row.Text[FColumnOf[last + 1]] = '') do
         begin
         Inc(last);
         end;
      (* Not the last pixel column, which is the vertical rule's. *)
      area.Right := CellRect(last, r).Right - 1;

      Canvas.Font.Assign(Font);
      UseRowColors(e^.Row, r = Row);
      Canvas.Brush.Style := bsSolid;
      Canvas.FillRect(area);

      Canvas.Brush.Style := bsClear;
      Inc(area.Left, CellPad);
      Dec(area.Right, CellPad);
      if area.Bottom - area.Top > DefaultRowHeight then
         begin
         area.Bottom := area.Top + DefaultRowHeight;
         end;
      Canvas.TextRect(area, area.Left, area.Top, e^.Row.Text[logColCallsign], style);
      Canvas.Brush.Style := bsSolid;
      end;
end;

procedure TLogGrid.SetMatchText(const aValue: string);
begin
   if FMatchText = aValue then
      begin
      Exit;
      end;

   FMatchText := aValue;
   Invalidate;
end;

(* THE MATCHED RUN, PAINTED OVER THE TEXT THAT IS ALREADY THERE.

  Drawn as a background swatch rather than a change of text colour, because the
  row underneath may already be red (deleted), grey (X-QSO) or drawn on the
  selection blue -- a fourth text colour would be illegible against at least
  one of them, and invisible against another.

  ONLY WHEN THE WHOLE VALUE FITS. If the text is ellipsised the run may be
  partly or wholly cut, and there is no honest place to put the swatch; leaving
  it off is better than marking the wrong characters.

  LEFT-ALIGNED COLUMNS ONLY, for the same reason -- the prefix width IS the
  offset when text starts at the left edge, and is not when it is centred or
  right-aligned. The callsign, which is what this is for, is left-aligned. *)
procedure TLogGrid.DrawMatchIn(const aRect: TRect; const aText: string;
                               aTextLeft: integer);
var
   at:     integer;
   x0, x1: integer;
   run:    string;
begin
   if (FMatchText = '') or (aText = '') then
      begin
      Exit;
      end;

   (* SysUtils', by name: utils_text (used for LclText) has an ASCII-only
     UpperCase that would otherwise win, and a match must fold every letter. *)
   at := Pos(SysUtils.UpperCase(FMatchText), SysUtils.UpperCase(aText));
   if at <= 0 then
      begin
      Exit;
      end;

   if Canvas.TextWidth(aText) > (aRect.Right - aRect.Left) then
      begin
      Exit;
      end;

   run := Copy(aText, at, Length(FMatchText));
   x0  := aTextLeft + Canvas.TextWidth(Copy(aText, 1, at - 1));
   x1  := x0 + Canvas.TextWidth(run);

   if x1 > aRect.Right then
      begin
      Exit;
      end;

   Canvas.Brush.Color := FMatchColor;
   Canvas.Brush.Style := bsSolid;
   Canvas.FillRect(Rect(x0, aRect.Top + 1, x1, aRect.Bottom - 1));

   Canvas.Brush.Style := bsClear;
   Canvas.Font.Color  := FMatchTextColor;
   Canvas.TextOut(x0, aRect.Top + ((aRect.Bottom - aRect.Top) -
                                   Canvas.TextHeight(run)) div 2, run);
end;

function TLogGrid.MinimumWidth: integer;
var
   i:      integer;
   c:      LogColumnsType;
   w:      integer;
begin
   Result := 0;
   if (Length(FColumnOf) = 0) or (not HandleAllocated) then
      begin
      Exit;
      end;

   Canvas.Font.Assign(Font);

   for i := 0 to High(FColumnOf) do
      begin
      c := FColumnOf[i];

      if FSizing = lgsDeclared then
         begin
         (* The declared width IS the requirement: those columns do not shrink
           to their contents. *)
         w := ColumnsArray[c].Width * ws;
         end
      else
         begin
         w := FittedWidth(i);
         end;

      if w < MIN_COLUMN_WIDTH then
         begin
         w := MIN_COLUMN_WIDTH;
         end;

      Inc(Result, w);
      end;

   (* The grid lines between columns, and room for a vertical scrollbar so the
     narrowest allowed width does not itself provoke a horizontal one. *)
   Inc(Result, Length(FColumnOf) + GetSystemMetrics(SM_CXVSCROLL) + 2);
end;

function TLogGrid.AnyRowCached: boolean;
var
   i: integer;
begin
   Result := False;
   for i := Low(FCache) to High(FCache) do
      begin
      if FCache[i].Row.Valid then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

(* IS THE NEWEST QSO IN VIEW?

  MaxTopLeft.y is the grid's own answer to "as far down as this scrolls" (see
  ScrollToEnd), so being at or past it is what "at the bottom" means. When the
  whole log fits, MaxTopLeft.y is FixedRows and the answer is always yes --
  which is right: a short log is entirely on screen and cannot be behind. *)
function TLogGrid.AtEnd: boolean;
begin
   Result := (FRecordCount <= 0) or (TopRow >= GCache.MaxTopLeft.y);
end;

(* THE NEWEST QSO TO THE BOTTOM OF THE VIEW -- THE VIEWPORT ONLY.

  Unlike ScrollToEnd this leaves the selected row where it is: the callers
  re-establish a view the operator already had, and a row chosen in View/Edit
  Log must not move because a header, a row height or the window changed.
  Asking for the last row lets the grid clamp to the true bottom, as
  ScrollToEnd explains. *)
procedure TLogGrid.ShowNewestRow;
begin
   if FRecordCount > 0 then
      begin
      TopRow := RowCount - 1;
      end;
end;

(* A ROW HEIGHT CHANGE MOVES THE TRUE BOTTOM.

  The scale step (uMainForm.ScaleMainLogGrids) changes DefaultRowHeight on a
  grid already on screen. TopRow is not touched by that, so taller rows pushed
  the newest QSO below the bottom edge and shorter ones left a band of empty
  grid under it. Whether the view was following the log is asked BEFORE the
  height changes -- afterwards the cache is re-measured and a view that was at
  the end no longer reads as at the end, which is the defect itself. The
  columns are re-measured first, as DoOnResize does and for its reason. *)
procedure TLogGrid.ApplyRowHeight(const aHeight: integer);
var
   followEnd: boolean;
begin
   followEnd := AtEnd;

   if FListItems > 0 then
      begin
      (* ONE RE-MEASURE, AT THE END. The LCL's setter puts every row back to
        one line and re-measures, which would clamp a view near the end of
        the log to a bottom that is about to move down again. *)
      BeginUpdate;
      try
         inherited DefaultRowHeight := aHeight;
         SizeColumns;
      finally
         EndUpdate;
      end;
      end
   else
      begin
      inherited DefaultRowHeight := aHeight;
      SizeColumns;
      end;

   if followEnd then
      begin
      ShowNewestRow;
      end;
end;

function TLogGrid.GetLineHeight: integer;
begin
   Result := inherited DefaultRowHeight;
end;

procedure TLogGrid.SetLineHeight(const aValue: integer);
var
   followEnd: boolean;
begin
   if FListItems <= 0 then
      begin
      inherited DefaultRowHeight := aValue;
      Exit;
      end;

   (* As ApplyRowHeight, without re-measuring the columns. *)
   followEnd := AtEnd;
   BeginUpdate;
   try
      inherited DefaultRowHeight := aValue;
      LayOutRowHeights;
   finally
      EndUpdate;
   end;
   if followEnd then
      begin
      ShowNewestRow;
      end;
end;

(* WHAT THE OPEN CONTEST SAYS ABOUT THE QTH COLUMN: its heading, and whether it
  is a list.

  Asked when the columns are built, when the grid gets its window and on a
  reload -- not per paint and not per cell, which is one registry lookup each.
  A contest is one process's for life (File > Open Log restarts the program),
  so in the program the first of those is the only one that can change the
  answer. When it stops being a list the rows go back to one line. *)
procedure TLogGrid.ReadListRule;
var
   wasList: boolean;
   i:       integer;
begin
   wasList     := FListItems > 0;
   FQTHHeading := ContestIdentity(Contest).QTHColumnHeading;
   FListItems  := ContestIdentity(Contest).QTHColumnItemsPerLine;

   if wasList and (FListItems <= 0) then
      begin
      FListKnown := 0;
      SetLength(FListText, 0);
      BeginUpdate;
      try
         for i := 0 to RowCount - 1 do
            begin
            RowHeights[i] := -1;   (* the LCL's "the default height" *)
            end;
      finally
         EndUpdate;
      end;
      end;
end;

(* EVERY RECORD'S LIST, READ BEFORE THE ROWS ARE DRAWN.

  The grid is virtual, and a row not fetched yet has no text to measure. Giving
  such a row one line and correcting it when it is fetched would mean changing
  heights from inside a paint (which re-enters the layout), or queueing the
  change and having the log jump under an operator who is scrolling -- and the
  bottom of the log, which is what ScrollToEnd aims at, would be wrong until
  then. So for a list contest, and only for one, every record is read.

  THE COST. LIST_FETCH_ROWS records to a fetch, so a log of up to 512 QSOs is
  one fetch when it is loaded, and 5,000 are ten. A logged QSO reads only the
  new records and the last one or two batches -- the rows the next paint was
  about to ask for, and which it then finds in the cache. The texts are kept,
  so a drag or a resize re-measures with no fetch at all.

  THE TAIL IS READ AGAIN ON EVERY GROWTH, for that paint and because the
  columns are fitted to the cached rows: one new row alone would refit them all
  to its own contents.

  A LOG THAT CANNOT BE READ JUST NOW does not stop the QSO being logged. This
  runs from SetRecordCount, inside the logging of a contact, where the paint
  used to be the first to ask; the rows keep one line, the failure is
  reported, the paint asks for the same rows again, and the next QSO re-reads
  the last of them. *)
procedure TLogGrid.ReadListTexts;
var
   count: integer;
   first: integer;
   tail:  integer;
   ask:   integer;
   i:     integer;
   rows:  array of TLogGridRow;
begin
   (* The fit that follows is made here and now, never by the first fetch of a
     paint. *)
   FNeedsFit := False;

   count := integer(FRecordCount);
   if FListKnown >= count then
      begin
      Exit;
      end;

   first := FListKnown;
   tail  := ((count - 1) div BATCH_ROWS - 1) * BATCH_ROWS;
   if tail < 0 then
      begin
      tail := 0;
      end;
   if tail < first then
      begin
      first := tail;
      end;
   first := (first div BATCH_ROWS) * BATCH_ROWS;

   SetLength(FListText, count);
   FListKnown := count;

   try
      while first < count do
         begin
         ask := count - first;
         if ask > LIST_FETCH_ROWS then
            begin
            ask := LIST_FETCH_ROWS;
            end;

         (* Emptied first: a dynamic array grown from nothing is all zero, so
           every row starts blank and not Valid. *)
         SetLength(rows, 0);
         SetLength(rows, ask);
         StoreRows(first, rows);

         for i := 0 to ask - 1 do
            begin
            FListText[first + i] := rows[i].Text[logColQTH];
            end;
         Inc(first, ask);
         end;
   except
      on E: Exception do
         begin
         LogCaughtException('TLogGrid.ReadListTexts', E);
         end;
   end;
end;

(* EACH ROW AS TALL AS ITS LIST NEEDS AT THE COLUMN'S PRESENT WIDTH: N lines of
  DefaultRowHeight, and the default itself for one.

  Only in a list contest, only with a window (there is no canvas to measure on
  before that; InitializeWnd comes here through SizeColumns), and never from a
  paint.

  INSIDE BeginUpdate, because each RowHeights write outside it re-measures the
  whole grid. EndUpdate then re-measures once, and only if a height changed;
  that is what moves MaxTopLeft, the bottom a scroll is clamped to. So a caller
  asks AtEnd BEFORE this and scrolls AFTER it. *)
procedure TLogGrid.LayOutRowHeights;
var
   i:       integer;
   rec:     integer;
   column:  integer;
   room:    integer;
   lines:   integer;
   want:    integer;
   changed: boolean;
begin
   if (FListItems <= 0) or (not HandleAllocated) then
      begin
      Exit;
      end;

   ReadListTexts;

   column := -1;
   for i := 0 to High(FColumnOf) do
      begin
      if IsListColumn(FColumnOf[i]) then
         begin
         column := i;
         end;
      end;

   room := 0;
   if column >= 0 then
      begin
      (* The pad in the grid's Font and the text in the cell's, exactly as
        DrawCell has them, or a row would be measured for one wrapping and
        drawn with another. *)
      Canvas.Font.Assign(Font);
      room := ColWidths[column] - CellPad * 2;
      AssignCellFont(logColQTH);
      end;

   changed := False;
   BeginUpdate;
   try
      for i := 0 to RowCount - 1 do
         begin
         lines := 1;
         rec   := i - FixedRows;
         if (column >= 0) and (rec >= 0) and (rec < FListKnown) and
            (Pos(',', FListText[rec]) > 0) then
            begin
            lines := Length(LogListWrapped(FListText[rec], room, ListTextWidth));
            end;

         want := lines * DefaultRowHeight;
         if RowHeights[i] <> want then
            begin
            changed := True;
            if lines = 1 then
               begin
               RowHeights[i] := -1;   (* the LCL's "the default height" *)
               end
            else
               begin
               RowHeights[i] := want;
               end;
            end;
         end;
   finally
      EndUpdate(changed);
   end;
end;

function TLogGrid.IsListColumn(const aColumn: LogColumnsType): boolean;
begin
   Result := (FListItems > 0) and (aColumn = logColQTH);
end;

procedure TLogGrid.SetOnPlayRecording(const aValue: TLogPlayRecordingEvent);

   function AddItem(const aCaption: string; const aOnClick: TNotifyEvent): TMenuItem;
   begin
      Result := TMenuItem.Create(PopupMenu);
      Result.Caption := LclText(aCaption);
      Result.OnClick := aOnClick;
      PopupMenu.Items.Add(Result);
   end;

begin
   FOnPlayRecording := aValue;
   if PopupMenu = nil then
      begin
      PopupMenu := TPopupMenu.Create(Self);
      AddItem(SMenuPlayQso, PlayQsoClick);
      FPlayOriginalItem := AddItem(SMenuPlayOriginalRecording, PlayOriginalRecordingClick);
      end;
end;

procedure TLogGrid.AskToPlay(const aKind: TRecordingKind);
begin
   if Assigned(FOnPlayRecording) then
      begin
      FOnPlayRecording(Self, aKind);
      end;
end;

procedure TLogGrid.PlayQsoClick(Sender: TObject);
begin
   AskToPlay(rckQso);
end;

procedure TLogGrid.PlayOriginalRecordingClick(Sender: TObject);
begin
   AskToPlay(rckOriginal);
end;

procedure TLogGrid.DoContextPopup(MousePos: TPoint; var Handled: Boolean);
var
   rec: Int64;
begin
   inherited DoContextPopup(MousePos, Handled);
   if Handled or (PopupMenu = nil) then
      begin
      Exit;
      end;
   (* (-1, -1) is the keyboard's menu key: the QSO already selected. *)
   if (MousePos.X = -1) and (MousePos.Y = -1) then
      begin
      rec := SelectedRecord;
      end
   else
      begin
      rec := RecordAtPoint(MousePos.X, MousePos.Y);
      end;
   if rec < 0 then
      begin
      Handled := True;
      Exit;
      end;
   SelectedRecord := rec;
   if FPlayOriginalItem <> nil then
      begin
      FPlayOriginalItem.Visible := Assigned(FOnOffersOriginalRecording) and
                                   FOnOffersOriginalRecording(Self);
      end;
end;

function TLogGrid.RecordAtPoint(aX, aY: integer): Int64;
var
   col, row: Longint;
begin
   Result := -1;
   if not HandleAllocated then
      begin
      Exit;
      end;
   MouseToCell(aX, aY, col, row);
   if (row < FixedRows) or (row - FixedRows >= FRecordCount) or
      (not PtInRect(CellRect(col, row), Point(aX, aY))) then
      begin
      (* Beside or below the cells the grid answers with the nearest one. *)
      Exit;
      end;
   Result := row - FixedRows;
end;

function TLogGrid.ParkAtPoint(aX, aY: integer): string;
var
   col, row, rec: Longint;
   cell: TRect;
   lines, items: TLogListLines;
   i, line, left: integer;
   before: string;
begin
   Result := '';
   if (FListItems <= 0) or (not HandleAllocated) or
      (not ContestIdentity(Contest).OffersParkTools) then
      begin
      Exit;
      end;
   MouseToCell(aX, aY, col, row);
   rec := row - FixedRows;
   if (col < 0) or (col > High(FColumnOf)) or
      (rec < 0) or (rec >= FListKnown) or
      (not IsListColumn(FColumnOf[col])) then
      begin
      Exit;
      end;
   cell := CellRect(col, row);
   if not PtInRect(cell, Point(aX, aY)) then
      begin
      (* Below the last row the grid answers with that row. *)
      Exit;
      end;

   (* DrawCell's pad, font and lines. *)
   Canvas.Font.Assign(Font);
   left := cell.Left + CellPad;
   AssignCellFont(logColQTH);
   lines := LogListWrapped(FListText[rec], (cell.Right - CellPad) - left, ListTextWidth);
   line  := (aY - cell.Top) div DefaultRowHeight;
   if line > High(lines) then
      begin
      Exit;
      end;
   items  := LogListItems(lines[line]);
   before := '';
   for i := 0 to High(items) do
      begin
      if (aX >= left + ListTextWidth(before)) and
         (aX < left + ListTextWidth(before + items[i])) then
         begin
         Result := Trim(UnicodeStringReplace(items[i], ',', '', [rfReplaceAll]));
         Exit;
         end;
      before := before + items[i];
      end;
end;

procedure TLogGrid.MouseMove(Shift: TShiftState; X, Y: integer);
begin
   inherited MouseMove(Shift, X, Y);
   if FListItems > 0 then
      begin
      ShowParkHint(Self, ParkHintText(ParkAtPoint(X, Y)), X, Y);
      end;
end;

(* In the canvas's current font, which the caller has assigned. *)
function TLogGrid.ListTextWidth(const aText: string): integer;
begin
   Result := Canvas.TextWidth(LclText(aText));
end;

(* The widest line of FListItems items: what the column is sized to. *)
function TLogGrid.ListFittedWidth(const aList: string): integer;
var
   lines: TLogListLines;
   i:     integer;
   w:     integer;
begin
   Result := 0;
   lines  := LogListByCount(aList, FListItems);
   for i := 0 to High(lines) do
      begin
      w := ListTextWidth(lines[i]);
      if w > Result then
         begin
         Result := w;
         end;
      end;
end;

(* THE LAST MOMENT THE OLD GEOMETRY IS STILL TRUE.

  DoOnResize needs to know whether the operator was looking at the newest QSO
  BEFORE the window changed size, and by then the grid has already been
  re-measured and the question cannot be answered. ChangeBounds calls this
  first and Resize afterwards, so this is where it is asked. *)
procedure TLogGrid.DoSetBounds(aLeft, aTop, aWidth, aHeight: integer);
begin
   FWasAtEnd := AtEnd;
   inherited DoSetBounds(aLeft, aTop, aWidth, aHeight);
end;

(* A RESIZE KEEPS THE NEWEST QSO IN VIEW -- BUT ONLY IF IT ALREADY WAS.

  Growing the window adds room BELOW the rows on screen, so without this the
  operator gets a band of empty grid under the last QSO and has to scroll to
  see what they just worked; shrinking it hides the newest contacts behind the
  bottom edge, which is worse (NY4I, 2026-09-08).

  CONDITIONAL, THOUGH. An operator scrolled back through the log to read an
  earlier contact, who then drags the window edge, must not be thrown to the
  end -- they would lose their place for a reason that has nothing to do with
  what they were doing. Following the log is the behaviour of a view that was
  ALREADY following it.

  AFTER SizeColumns, DELIBERATELY: re-fitting the columns can add or remove the
  horizontal scrollbar, which changes how much height the rows have to sit in.
  Scrolling first would aim at the wrong bottom.

  AND THE GRID'S MEASUREMENTS ARE BROUGHT UP TO DATE BEFORE THE SCROLL
  (2026-12-20). TControl.ChangeBounds calls Resize BEFORE CheckOnChangeBounds,
  and TCustomGrid.DoOnChangeBounds is where the grid re-measures itself, so at
  this point MaxTopLeft -- the bottom ScrollToEnd clamps to -- still describes
  the OLD client. A client-only change (Cocoa's late border, see CreateWnd)
  reaches here with no bounds change at all and no re-measure coming.
  SizeColumns re-measures only when a column width actually changes.
  VisualChange is TCustomGrid's own protected re-measure; it is asked only
  when there is a scroll to aim. *)
procedure TLogGrid.DoOnResize;
begin
   inherited DoOnResize;
   SizeColumns;

   if FWasAtEnd then
      begin
      if FRecordCount > 0 then
         begin
         VisualChange;
         end;
      ScrollToEnd;
      end;
end;

procedure TLogGrid.InitializeWnd;
begin
   inherited InitializeWnd;
   ReadListRule;
   SizeColumns;
end;

procedure TLogGrid.SetLayoutName(const aValue: string);
begin
   if FLayoutName = aValue then
      begin
      Exit;
      end;

   FLayoutName := aValue;
   FSavedWidthsRead := False;
end;

(* THE SAVED WIDTHS, READ ONCE, AT THE FIRST SIZING THAT CAN USE THEM.

  Lazily rather than in SetLayoutName, so the owner may name the grid before
  it has a parent form -- the 96-dpi conversion needs one. Every column is
  read, not only those this contest shows, so a contest that enables another
  column later finds its width too.

  A width dragged in THIS session is kept over the file's: a grid renamed or
  re-read must not throw away what the operator has just done. *)
procedure TLogGrid.ReadSavedWidths;
var
   store: TColumnWidthStore;
   c: LogColumnsType;
   width96: integer;
begin
   if FSavedWidthsRead or (FLayoutName = '') or FWidthsPerContest then
      begin
      Exit;
      end;
   FSavedWidthsRead := True;

   store := TColumnWidthStore.Create;
   try
      LoadSavedColumnWidths(store);
      for c := Low(LogColumnsType) to High(LogColumnsType) do
         begin
         width96 := 0;
         if (FUserWidth[c] <= 0) and
            store.TryGetWidth(FLayoutName, ColumnCanonicalName[c], width96) then
            begin
            FUserWidth[c] := ColumnWidthFrom96(Self, width96);
            end;
         end;
   finally
      store.Free;
   end;
end;

(* A COLUMN'S HEADER TEXT, MEASURED IN THE CANVAS'S CURRENT FONT. One place,
  so the conversion to the LCL's UTF-8 string is explicit and said once
  (LclText) instead of an implicit narrowing at each of the six measurements.
  The caller has assigned the font. *)
function TLogGrid.HeaderTextWidth(const aColumn: LogColumnsType): integer;
begin
   Result := Canvas.TextWidth(HeaderText(aColumn));
end;

procedure AddListLine(var aLines: TLogListLines; const aLine: string);
begin
   SetLength(aLines, Length(aLines) + 1);
   aLines[High(aLines)] := aLine;
end;

function LogListItems(const aList: string): TLogListLines;
var
   i:     integer;
   start: integer;
begin
   SetLength(Result, 0);
   start := 1;
   for i := 1 to Length(aList) do
      begin
      if aList[i] = ',' then
         begin
         AddListLine(Result, Copy(aList, start, i - start + 1));
         start := i + 1;
         end;
      end;

   if (start <= Length(aList)) or (Length(Result) = 0) then
      begin
      AddListLine(Result, Copy(aList, start, Length(aList) - start + 1));
      end;
end;

function LogListByCount(const aList: string; const aPerLine: integer): TLogListLines;
var
   items: TLogListLines;
   i:     integer;
begin
   SetLength(Result, 0);
   items := LogListItems(aList);
   for i := 0 to High(items) do
      begin
      if (i = 0) or (aPerLine <= 1) or (i mod aPerLine = 0) then
         begin
         AddListLine(Result, SysUtils.TrimLeft(items[i]));
         end
      else
         begin
         Result[High(Result)] := Result[High(Result)] + items[i];
         end;
      end;
end;

function LogListWrapped(const aList: string; const aRoom: integer;
                        const aWidthOf: TLogListWidth): TLogListLines;
var
   items: TLogListLines;
   i:     integer;
   both:  string;
begin
   SetLength(Result, 0);
   items := LogListItems(aList);
   AddListLine(Result, SysUtils.TrimLeft(items[0]));

   for i := 1 to High(items) do
      begin
      (* The line as it would be drawn, not a sum of its items' widths. *)
      both := Result[High(Result)] + items[i];
      if aWidthOf(both) <= aRoom then
         begin
         Result[High(Result)] := both;
         end
      else
         begin
         AddListLine(Result, SysUtils.TrimLeft(items[i]));
         end;
      end;
end;

function LogCellPad(const aTextHeight: integer): integer;
begin
   Result := aTextHeight div CELL_PAD_DIVISOR;
   if Result < CELL_PAD then
      begin
      Result := CELL_PAD;
      end;
end;

function TLogGrid.CellPad: integer;
begin
   Result := LogCellPad(Canvas.TextHeight('Ag'));
end;

const
   (* How far a soft rule first moves from its window toward the readable
     text, and how far again while it is still below the floor. *)
   LOG_RULE_BLEND = 0.15;
   LOG_RULE_BLEND_STEP = 0.05;

function BlendChannel(const aFrom, aTo: integer; const aFraction: double): integer;
begin
   Result := Round(aFrom + (aTo - aFrom) * aFraction);
   if Result < 0 then
      begin
      Result := 0;
      end;
   if Result > 255 then
      begin
      Result := 255;
      end;
end;

(* aFromRGB moved aFraction of the way to aToRGB, channel by channel. *)
function BlendRGB(const aFromRGB, aToRGB: longint; const aFraction: double): longint;
var
   r, g, b: integer;
begin
   r := BlendChannel(aFromRGB and $FF, aToRGB and $FF, aFraction);
   g := BlendChannel((aFromRGB shr 8) and $FF, (aToRGB shr 8) and $FF, aFraction);
   b := BlendChannel((aFromRGB shr 16) and $FF, (aToRGB shr 16) and $FF, aFraction);
   Result := r or (g shl 8) or (b shl 16);
end;

function LogSoftRuleColor(const aWindowRGB: longint): longint;
var
   window:   longint;
   toward:   longint;
   fraction: double;
begin
   window   := aWindowRGB and $FFFFFF;
   (* Black or white, whichever reads on the window -- at least 4.5:1 from
     any colour, so the loop below always reaches the floor and ends. *)
   toward   := ReadableTextOn(window);
   fraction := LOG_RULE_BLEND;
   Result   := BlendRGB(window, toward, fraction);

   while (ContrastRatio(Result, window) < LOG_RULE_MIN_CONTRAST) and
         (fraction < 1.0) do
      begin
      fraction := fraction + LOG_RULE_BLEND_STEP;
      if fraction > 1.0 then
         begin
         fraction := 1.0;
         end;
      Result := BlendRGB(window, toward, fraction);
      end;
end;

function LogCellFontStyle(const aColumn: LogColumnsType;
                          const aBase: TFontStyles): TFontStyles;
begin
   Result := aBase;
   if aColumn = logColCallsign then
      begin
      Include(Result, fsBold);
      end;
end;

function LogHeadingFontStyle(const aBase: TFontStyles): TFontStyles;
begin
   Result := aBase;
   if MainTextBold(mtrLabel, fsBold in aBase) then
      begin
      Include(Result, fsBold);
      end
   else
      begin
      Exclude(Result, fsBold);
      end;
end;

function LogHeadingsFace(const aLeftAlign, aRightAlign: TAlignment): boolean;
begin
   Result := (aLeftAlign = taRightJustify) and (aRightAlign = taLeftJustify);
end;

function LogColumnAlignment(const aColumn: LogColumnsType;
                            const aDeclaredAlign: byte): TAlignment;
begin
   if aColumn in [logColNumberSent, logColNumberReceive, logColPoints, logColFreq] then
      begin
      Result := taRightJustify;
      Exit;
      end;

   (* ColumnsArray's Win32 LVCFMT_ numbers, read as the numbers they are --
     the CFG files and the corpus references carry them. *)
   case aDeclaredAlign of
      LVCFMT_RIGHT:
         begin
         Result := taRightJustify;
         end;
      LVCFMT_CENTER:
         begin
         Result := taCenter;
         end;
      else
         begin
         Result := taLeftJustify;
         end;
      end;
end;

procedure LogRowColors(const aDeleted, aXQSO, aSelected: boolean;
                       const aWindowRGB, aTextRGB, aSelectedRGB: longint;
                       out aBackRGB, aForeRGB: longint);
begin
   if aSelected then
      begin
      aBackRGB := aSelectedRGB;
      end
   else
      begin
      aBackRGB := aWindowRGB;
      end;

   if aDeleted then
      begin
      aForeRGB := longint(RoleColor(crDeletedText));
      end
   else if aXQSO then
      begin
      aForeRGB := longint(RoleColor(crXQSOText));
      end
   else
      begin
      aForeRGB := aTextRGB;
      end;
end;

procedure TLogGrid.AssignCellFont(const aColumn: LogColumnsType);
begin
   Canvas.Font.Assign(Font);
   Canvas.Font.Style := LogCellFontStyle(aColumn, Font.Style);
end;

function TLogGrid.ColumnAlignmentAt(const aIndex: integer): TAlignment;
begin
   Result := LogColumnAlignment(FColumnOf[aIndex], ColumnsArray[FColumnOf[aIndex]].Align);
end;

procedure TLogGrid.HeadingInsets(const aIndex: integer;
                                 out aLeft, aRight: integer);
begin
   aLeft  := 0;
   aRight := 0;

   if (aIndex > 0) and
      LogHeadingsFace(ColumnAlignmentAt(aIndex - 1), ColumnAlignmentAt(aIndex)) then
      begin
      aLeft := CellPad;
      end;

   if (aIndex < High(FColumnOf)) and
      LogHeadingsFace(ColumnAlignmentAt(aIndex), ColumnAlignmentAt(aIndex + 1)) then
      begin
      aRight := CellPad;
      end;
end;

function TLogGrid.HeadingFloor(const aIndex: integer): integer;
var
   insetLeft:  integer;
   insetRight: integer;
begin
   Canvas.Font.Assign(Font);
   HeadingInsets(aIndex, insetLeft, insetRight);
   Result := HeaderTextWidth(FColumnOf[aIndex]) + CellPad * 2 + insetLeft + insetRight;
end;

function TLogGrid.FittedWidth(const aIndex: integer): integer;
var
   k:      integer;
   w:      integer;
   pad:    integer;
   widest: integer;
   c:      LogColumnsType;
   isList: boolean;
begin
   c      := FColumnOf[aIndex];
   isList := IsListColumn(c);

   (* The heading is a floor: a column narrower than its own name is
     unreadable however short its values are. *)
   Result := HeadingFloor(aIndex);
   pad    := CellPad;

   (* The values, in their own font, with the plain pad: a heading inset is
     the heading's alone. *)
   widest := 0;
   AssignCellFont(c);
   for k := Low(FCache) to High(FCache) do
      begin
      if not FCache[k].Row.Valid then
         begin
         Continue;
         end;
      if FCache[k].Row.IsNote and (c = logColCallsign) then
         begin
         (* It runs on across the cells after it, and is no callsign to fit. *)
         Continue;
         end;
      if isList then
         begin
         (* No wider than FListItems items; the rest wrap. *)
         w := ListFittedWidth(FCache[k].Row.Text[c]);
         end
      else
         begin
         w := Canvas.TextWidth(FCache[k].Row.Text[c]);
         end;
      if w > widest then
         begin
         widest := w;
         end;
      end;

   if isList then
      begin
      (* AND EVERY LIST IN THE LOG, not only the cached rows: a 4-fer far above
        the view would otherwise be wrapped in a column sized to one park.
        Only a row with a comma can be wider than the rows measured above. *)
      for k := 0 to FListKnown - 1 do
         begin
         if Pos(',', FListText[k]) > 0 then
            begin
            w := ListFittedWidth(FListText[k]);
            if w > widest then
               begin
               widest := w;
               end;
            end;
         end;
      end;

   Canvas.Font.Assign(Font);
   if widest + pad * 2 > Result then
      begin
      Result := widest + pad * 2;
      end;
end;

(* A COLUMN'S HEADING, AS THE OPERATOR READS IT, for the LCL. ColumnsArray's
  text, except over the zone column, whose heading is the open contest's
  (TContestBase.ZoneColumnHeading, 2026-11-11): the European HF Championship
  and KVP keep the year of first license there and say 'Year'. ColumnsArray's
  'Zn' is not changed -- it is also the COLUMN WIDTH token. Asked at every
  measurement and every header paint, so a contest opened later is read; one
  registry lookup for one column. *)
function TLogGrid.HeaderText(const aColumn: LogColumnsType): RawByteString;
begin
   if aColumn = logColZoneMult then
      begin
      Result := LclText(ContestIdentity(Contest).ZoneColumnHeading);
      end
   else if aColumn = logColPrefixMult then
      begin
      Result := LclText(ContestIdentity(Contest).PrefixColumnHeading);
      end
   else if aColumn = logColQTH then
      begin
      (* 'Park' for POTA. ReadListRule's copy; ColumnsArray's 'QTH' is the
         COLUMN WIDTH token and does not change. *)
      Result := LclText(FQTHHeading);
      end
   else if aColumn = logColITURegion then
      begin
      (* The translatable heading; ColumnsArray's 'REG' is the COLUMN WIDTH
         token (2026-12-16). A resourcestring is already the LCL's 8-bit
         text, so it needs no LclText. *)
      Result := SLogColumnITURegion;
      end
   else if aColumn = logColMemberNumber then
      begin
      (* The same: ColumnsArray's 'MEM#' is the COLUMN WIDTH token, and this
         is the heading the operator reads ('Mem #', issue 486). *)
      Result := SLogColumnMemberNumber;
      end
   else if aColumn = logColRSTSent then
      begin
      (* The same for issue 506's three: 'RSTS', 'RSTR' and 'STATE' are the
         COLUMN WIDTH tokens, these the headings the operator reads. *)
      Result := SLogColumnRSTSent;
      end
   else if aColumn = logColRSTReceived then
      begin
      Result := SLogColumnRSTReceived;
      end
   else if aColumn = logColState then
      begin
      Result := SLogColumnState;
      end
   else
      begin
      Result := LclText(ColumnsArray[aColumn].Text);
      end;
end;

(* THE WIDTH THE OPERATOR CHOSE FOR A COLUMN, in this grid's pixels, or 0 for
  none. The caller clamps it to the header (ClampRestoredWidth).

  A per-user grid: its own list, read once from the settings file
  (ReadSavedWidths) and changed by a drag.

  The main log (WidthsPerContest): the open contest's store, asked at every
  sizing rather than copied once, because the store is filled when the
  contest's configuration is applied, which need not be before this grid
  first sizes itself; and emptied when the log closes. A drag writes the
  store, so the store is the one answer. *)
function TLogGrid.UserWidth(const aColumn: LogColumnsType): integer;
var
   width96: integer;
begin
   if not FWidthsPerContest then
      begin
      Result := FUserWidth[aColumn];
      Exit;
      end;

   Result := 0;
   width96 := 0;
   if (ContestColumnWidths <> nil) and
      ContestColumnWidths.TryGetWidth(CONTEST_LOG_COLUMNS_NAME,
                                      ColumnCanonicalName[aColumn], width96) then
      begin
      Result := ColumnWidthFrom96(Self, width96);
      end;
end;

(* A DIVIDER WAS DRAGGED, OR DOUBLE-CLICKED -- TCustomGrid calls this for both
  (grids.pas, the column-sizing mouse-up and DblClick).

  OVERRIDDEN RATHER THAN WIRED TO OnHeaderSized, so all five log grids keep
  their widths without each owner remembering to: the main log, the B4 list,
  View/Edit Log, Search and the server log. inherited still raises
  OnHeaderSized for an owner that wants it.

  THE WIDTH IS THIS GRID'S AT ONCE. A per-user grid only MARKS it for the
  file -- written on the window's close, at exit, or by the 5-second layout
  autosave (uLCLFormHelpers.FlushColumnWidths). The main log
  (WidthsPerContest) puts it in the open contest's store instead, and the
  log's close capture writes it into the contest database; it marks nothing,
  so the settings file never hears of it. Neither depends on what kind of
  file the contest is: the old write path returned early unless the contest
  was a text .cfg, so for every .db contest a drag was never kept. *)
procedure TLogGrid.HeaderSized(IsColumn: boolean; index: integer);
var
   c: LogColumnsType;
   followEnd: boolean;
begin
   (* A list column's new width changes the row heights below, which move the
     bottom of the log. The drag has changed no height yet, so this is the last
     moment the question can be asked. *)
   followEnd := (FListItems > 0) and AtEnd;

   if IsColumn and (index >= 0) and (index <= High(FColumnOf)) then
      begin
      c := FColumnOf[index];
      if FWidthsPerContest then
         begin
         if ContestColumnWidths <> nil then
            begin
            ContestColumnWidths.SetWidth(CONTEST_LOG_COLUMNS_NAME,
                                         ColumnCanonicalName[c],
                                         ColumnWidthTo96(Self, ColWidths[index]));
            end;
         end
      else
         begin
         FUserWidth[c] := ColWidths[index];
         if FLayoutName <> '' then
            begin
            NoteColumnWidth(FLayoutName, ColumnCanonicalName[c],
                            ColumnWidthTo96(Self, ColWidths[index]));
            end;
         end;
      end;

   inherited HeaderSized(IsColumn, index);

   (* AND THE GRID IS RE-FITTED AROUND IT, so the room a narrowing drag gives
     up goes to the other columns at once instead of standing as a band at
     the right until the window is next resized (839 of 879 px after a 30 px
     drag, before this). AFTER the width is recorded and marked, so the re-fit
     keeps the drag rather than the width it had, and the file gets the
     dragged width, not a stretched one. *)
   if IsColumn and (FSizing = lgsFitAndFill) then
      begin
      SizeColumns;
      end
   else if IsColumn and (FListItems > 0) then
      begin
      LayOutRowHeights;
      end;

   if followEnd then
      begin
      ShowNewestRow;
      end;
end;

(* DOUBLE-CLICK ON A COLUMN DIVIDER FITS THE COLUMN TO WHAT IS IN IT.

  goDblClickAutoSize brings the LCL as far as calling this; the base does
  nothing, because a TDrawGrid holds no text to measure. The text is in the row
  cache, so this measures that.

  THE ROWS IT CAN SEE, WHICH IS NOT EVERY ROW, and the distinction is worth
  stating rather than pretending. The grid is virtual: only the cached rows
  exist in memory, so a column is fitted to the widest value among those and
  its own heading. Measuring the whole log would mean reading every record --
  a contest log is tens of thousands -- to answer a double-click.

  That is also what the Win32 original did without saying so:
  LVSCW_AUTOSIZE_USEHEADER measured the items the list view HELD, and it held
  only the tail of the log.

  The width is saved: HeaderSized raises OnHeaderSized, the same path a dragged
  divider takes, so the operator's choice persists either way. *)
procedure TLogGrid.AutoAdjustColumn(aCol: integer);
var
   c:      LogColumnsType;
   widest: integer;
begin
   if (aCol < 0) or (aCol > High(FColumnOf)) then
      begin
      Exit;
      end;

   if not HandleAllocated then
      begin
      Exit;
      end;

   c := FColumnOf[aCol];

   (* The heading, the cached values in their painted font, and the pad --
     the same measurement fit-and-fill makes. *)
   widest := FittedWidth(aCol) + DIVIDER_DBLCLICK_PAD;
   if widest < MIN_COLUMN_WIDTH then
      begin
      widest := MIN_COLUMN_WIDTH;
      end;

   (* PERSISTED, BUT NOT FROM HERE. TCustomGrid.DblClick calls HeaderSized
     itself when this changes a width (grids.pas:7217-7222), so raising it
     again would save the same width twice -- and the second write is the one
     that would look like a defect later, because nothing here would say why.

     The Win32 version had the opposite bug and it is worth not repeating: it
     deferred the save to a follow-up HDN_ENDTRACK, which Windows does not send
     for a double-click, so the column was fitted and the width silently never
     stored. *)
   ColWidths[aCol] := widest;
end;

procedure TLogGrid.Reload;
var
   followEnd: boolean;
begin
   followEnd := AtEnd;
   ReadListRule;
   ForgetRows;

   if FListItems > 0 then
      begin
      (* Any record's list may have changed with the rest of it. *)
      FListKnown := 0;
      LayOutRowHeights;
      if followEnd then
         begin
         ShowNewestRow;
         end;
      end;
end;

(* EVERY CACHED ROW FORGOTTEN, AND A REPAINT ASKED FOR. *)
procedure TLogGrid.ForgetRows;
var
   i: integer;
begin
   for i := Low(FCache) to High(FCache) do
      begin
      FCache[i].Row.Valid := False;
      FCache[i].Index     := -1;
      end;
   Invalidate;
end;

(* THE ROW AT aIndex, FETCHING A BATCH AROUND IT ON A MISS.

  The batch starts on a BATCH_ROWS boundary rather than at aIndex, so scrolling
  through the log asks for each batch once instead of shifting the window by a
  row at a time and re-fetching almost the same rows. *)
function TLogGrid.Fetch(const aIndex: Int64): PLogGridCacheEntry;
begin
   Result := @FCache[aIndex mod CACHE_ROWS];

   if Result^.Row.Valid and (Result^.Index = aIndex) then
      begin
      Exit;
      end;

   FillBatch((aIndex div BATCH_ROWS) * BATCH_ROWS);

   Result := @FCache[aIndex mod CACHE_ROWS];
   if Result^.Index <> aIndex then
      begin
      (* The batch did not reach it -- past the end of the log, or evicted by a
        collision within the batch itself, which cannot happen while
        BATCH_ROWS <= CACHE_ROWS. *)
      Result^.Index      := aIndex;
      Result^.Row.Valid  := False;
      end;
end;

(* ASK THE OWNER FOR A RUN OF ROWS AND KEEP THEM IN THE CACHE. aRows arrives
  blank and is no longer than CACHE_ROWS. *)
procedure TLogGrid.StoreRows(const aFirstIndex: Int64;
                             var aRows: array of TLogGridRow);
var
   i:   integer;
   e:   PLogGridCacheEntry;
   idx: Int64;
begin
   if Assigned(FOnFetchRows) then
      begin
      FOnFetchRows(Self, aFirstIndex, aRows);
      end;

   for i := Low(aRows) to High(aRows) do
      begin
      idx := aFirstIndex + i;
      if idx >= FRecordCount then
         begin
         Break;
         end;

      e := @FCache[idx mod CACHE_ROWS];
      e^.Index := idx;
      e^.Row   := aRows[i];
      end;
end;

procedure TLogGrid.FillBatch(const aFirstIndex: Int64);
var
   rows: array[0 .. BATCH_ROWS - 1] of TLogGridRow;
   i:    integer;
begin
   for i := Low(rows) to High(rows) do
      begin
      rows[i].Valid   := False;
      rows[i].Deleted := False;
      rows[i].XQSO    := False;
      rows[i].IsNote  := False;
      FillChar(rows[i].Text, SizeOf(rows[i].Text), 0);
      end;

   StoreRows(aFirstIndex, rows);

   (* NOW THAT THERE IS SOMETHING TO MEASURE. Once per change of contents, not
     per batch -- and SizeColumns guards its own re-entry, because writing a
     column width repaints and a repaint fetches. *)
   if FNeedsFit and (FSizing = lgsFitAndFill) then
      begin
      FNeedsFit := False;
      SizeColumns;
      end;
end;

procedure TLogGrid.SetRecordCount(const aValue: Int64);
var
   n: Int64;
begin
   n := aValue;
   if n < 0 then
      begin
      n := 0;
      end;

   (* A LOG THAT GREW KEEPS THE LISTS ALREADY READ: records are only ever added
     at the end (the log is read ORDER BY id), and an edit or a deletion
     arrives here with the count unchanged. Anything else is read afresh. *)
   if (FListItems > 0) and (n <= FRecordCount) then
      begin
      FListKnown := 0;
      end;

   FRecordCount := n;
   FNeedsFit    := True;
   ForgetRows;

   (* The header row, if shown, plus the records. RowCount is an integer, and
     a log that exceeded it would be a log of two billion QSOs. *)
   RowCount := FixedRows + integer(n);

   (* A LIST'S COLUMNS AND ROW HEIGHTS, NOW. The caller scrolls to the newest
     QSO next (MainUnit, after every contact) and the bottom it is clamped to
     is made of row heights. Any other contest fits its columns at the first
     fetch of the next paint, as it always has. *)
   if (FListItems > 0) and (n > 0) then
      begin
      SizeColumns;
      end;
end;

function TLogGrid.GetShowHeader: boolean;
begin
   Result := FixedRows > 0;
end;

(* THE ORDER OF THE TWO WRITES IS THE WHOLE ROUTINE. The LCL refuses
  FixedRows > RowCount (CheckFixedCount, EGridException), and an empty log
  with no header has no rows at all -- so turning the header on adds its row
  first, and turning it off drops the fixed row first. *)
procedure TLogGrid.SetShowHeader(const aValue: boolean);
var
   selected:  Int64;
   followEnd: boolean;
begin
   if aValue = ShowHeader then
      begin
      Exit;
      end;

   selected  := SelectedRecord;
   followEnd := AtEnd;

   if aValue then
      begin
      RowCount  := 1 + integer(FRecordCount);
      FixedRows := 1;
      end
   else
      begin
      FixedRows := 0;
      RowCount  := integer(FRecordCount);
      end;

   (* Heights are kept by grid row, and every record has just moved one. *)
   if FListItems > 0 then
      begin
      LayOutRowHeights;
      end;

   (* The operator's selection stays on its QSO, and a log that was showing
     its newest QSO still does -- the viewport only, as ScrollToEnd does it,
     so a row chosen in View/Edit Log is not moved to the end. *)
   if selected >= 0 then
      begin
      SelectedRecord := selected;
      end;

   if followEnd then
      begin
      ShowNewestRow;
      end;
end;

function TLogGrid.GetSelectedRecord: Int64;
begin
   Result := -1;
   if (FRecordCount <= 0) or (Row < FixedRows) then
      begin
      Exit;
      end;

   Result := Row - FixedRows;
   if Result >= FRecordCount then
      begin
      Result := -1;
      end;
end;

procedure TLogGrid.SetSelectedRecord(const aValue: Int64);
begin
   if (aValue < 0) or (aValue >= FRecordCount) then
      begin
      Exit;
      end;
   Row := FixedRows + integer(aValue);
end;

(* THE NEWEST QSO IN VIEW -- WHICH MEANS MOVING THE VIEWPORT, NOT THE
  SELECTION.

  Setting Row moves the SELECTED row. On a grid that does not have focus that
  does not necessarily bring the row into view, so the last line of this used
  to be all there was and the log looked frozen: the count grew, the rows were
  correct, and the operator went on looking at the same eight rows near the top
  while every new contact landed below the bottom edge (NY4I, 2026-09-04).

  IT PASSED A UI TEST ANYWAY, and that is the part worth remembering. The
  harness logged into an EMPTY log, so two records both fitted on screen and
  nothing ever had to scroll. A test that cannot reach the state the defect
  lives in reports PASS with complete confidence. *)
procedure TLogGrid.ScrollToEnd;
var
   last: integer;
begin
   if FRecordCount <= 0 then
      begin
      Exit;
      end;

   last := RowCount - 1;
   Row  := last;

   (* ASK FOR THE LAST ROW AND LET THE GRID CLAMP, WHICH IS THE WHOLE FIX.

     This used to compute the top itself, as `last - VisibleRowCount + 1`, and
     that is off by one ROW every time -- VisibleRowCount INCLUDES the row that
     is only partly on screen (grids.pas, GetVisibleRowCount: it is simply
     VisibleGrid.bottom - VisibleGrid.top). So the arithmetic asked for one row
     more than actually fits, and the newest QSO sat permanently cut in half at
     the bottom edge (NY4I, 2026-09-08).

     TopRow goes through ScrollGrid, which ends with

         Result.y := Max(FixedRows, Min(Result.y, FGCache.MaxTopLeft.y))

     and CalcMaxTopLeft builds MaxTopLeft.y by walking upwards from the last
     row while `H <= ScrollHeight` -- the topmost row from which every
     remaining row fits WHOLE. That is exactly the question this routine is
     asking, already answered, against the real row heights and the real
     client height with whatever scrollbars are up. So asking for the last row
     lands on the true bottom and the LCL owns the arithmetic.

     THE CLAMP HOLDS ONLY BECAUSE goSmoothScroll IS NOT IN Options: with
     smooth scrolling the grid may stop part-way into a row and carry the
     remainder in MaxTLOffset. If that option is ever added here, reread this. *)
   TopRow := last;
end;

(* PAINTING ONE CELL.

  TRUNCATED WITH AN ELLIPSIS, which is what the list view did and what the
  program has always looked like: a date too wide for its column reads
  `03-09-...` and a frequency reads `14070...`. Clipping instead -- the first
  version of this -- ran neighbouring columns together, so `14070` and `NY4I`
  appeared as `14070NY4I` with no way to tell there were two values.

  A DELETED QSO IS RED AND AN X-QSO IS GREY. Those two rules were in a
  custom-draw handler on each of two list views; they are one rule now
  (LogRowColors).

  THE DATA ROWS NEVER REACH THE LCL's DrawCellGrid. It is called only from
  the base DrawCell, which this override does not call below the header, and
  the fill covers the whole cell -- so until 2026-11-22 a data row had NO grid
  lines at all, whatever goVertLine/goHorzLine (SHOW GRIDLINES) said. The
  vertical rule is drawn here now, in LogSoftRuleColor, when goVertLine is
  set. DrawCellGrid is still not called: it would draw the horizontal line as
  well, and in GridLineColor, one colour for both directions. Horizontal
  lines on data rows stay absent, as they were. *)
procedure TLogGrid.DrawCell(aCol, aRow: integer; aRect: TRect;
                            aState: TGridDrawState);
var
   e:     PLogGridCacheEntry;
   s:     string;
   c:     LogColumnsType;
   style: TTextStyle;
   pad:   integer;
   cell:  TRect;
   insetLeft:  integer;
   insetRight: integer;
   slack:      integer;
   lines:      TLogListLines;
   lineRect:   TRect;
   i:          integer;
begin
   if (aCol < 0) or (aCol > High(FColumnOf)) then
      begin
      Exit;
      end;

   c := FColumnOf[aCol];

   (* The pad in the grid's own Font, as FittedWidth measures it, so the text
     never clips against the width it was sized for. *)
   Canvas.Font.Assign(Font);
   pad  := CellPad;
   cell := aRect;

   FillChar(style, SizeOf(style), 0);
   style.SingleLine  := True;
   style.Layout      := tlCenter;
   style.EndEllipsis := True;
   style.Wordbreak   := False;
   style.Clipping    := True;
   style.Opaque      := False;
   (* The heading sits over its values: both ask LogColumnAlignment. *)
   style.Alignment   := LogColumnAlignment(c, ColumnsArray[c].Align);

   if aRow < FixedRows then
      begin
      (* THE HEADER, drawn by the LCL so it looks like every other header in
        the program -- the fixed colour and the frame -- with the caption over
        it. *)
      inherited DrawCell(aCol, aRow, aRect, aState);
      Canvas.Brush.Style := bsClear;
      Canvas.Font.Color  := DrawnTextOn(FixedColor, Font.Color);
      (* A heading is a label: regular (LogHeadingFontStyle). The widths are
        still measured in the grid's Font, which is never narrower, so no
        column moves and no heading clips. *)
      Canvas.Font.Style  := LogHeadingFontStyle(Font.Style);
      (* The facing insets (HeadingInsets), but never more than the cell's
        slack: a column narrower than its HeadingFloor -- a declared width
        with no heading floor -- loses inset before it loses heading text. *)
      HeadingInsets(aCol, insetLeft, insetRight);
      slack := (aRect.Right - aRect.Left) - CellPad * 2 -
               Canvas.TextWidth(HeaderText(c));
      if slack < 0 then
         begin
         slack := 0;
         end;
      if insetLeft + insetRight > slack then
         begin
         if insetLeft > slack div 2 then
            begin
            insetLeft := slack div 2;
            end;
         if insetRight > slack - insetLeft then
            begin
            insetRight := slack - insetLeft;
            end;
         end;
      (* Plain arithmetic, not InflateRect -- that is a Win32 API and this
        unit names no platform. *)
      Inc(aRect.Left, CellPad + insetLeft);
      Dec(aRect.Right, CellPad + insetRight);
      Canvas.TextRect(aRect, aRect.Left, aRect.Top, HeaderText(c), style);
      Canvas.Brush.Style := bsSolid;
      Exit;
      end;

   (* The value's font: the callsign in its heavier weight (LogCellFontStyle),
     the font FittedWidth measured it in. *)
   AssignCellFont(c);
   Canvas.Brush.Color := Color;
   Canvas.Font.Color  := Font.Color;

   e := Fetch(aRow - FixedRows);
   if not e^.Row.Valid then
      begin
      Canvas.FillRect(aRect);
      Exit;
      end;

   s := e^.Row.Text[c];
   if e^.Row.IsNote and (c = logColCallsign) then
      begin
      (* DrawNotes' to draw. *)
      s := '';
      end;

   (* THE SELECTED ROW. clHighlight/clHighlightText rather than a colour from
     tr4wColorsArray, because that palette names COLOURS and has no role for a
     selection -- see docs/COLOR_ROLES_DESIGN.md. They are also the colours an
     operator's high-contrast theme changes.

     ONLY AT FULL STRENGTH WHILE THIS GRID HAS THE KEYBOARD, and in a contest
     it essentially never does -- the operator is typing in the callsign field,
     and this grid is selected only because ScrollToEnd sets Row to keep the
     newest QSO in view. So the newest contact was painted in solid focus blue
     for the whole contest, with the callsign, the exchange and the multiplier
     flags reversed out of it.

     NY4I, Linux Mint 2026-09-09: "it highlights the entire dupe line and it is
     hard to read". He was looking at the newest row, not at a match -- the
     partial-call swatch DrawMatchIn paints was underneath it and unreadable
     for the same reason.

     WHY IT LOOKED FINE ON WINDOWS. Win32 draws an unfocused selection in a
     muted grey by convention, so the same code produced a subtle band there
     and a saturated one on gtk2. This makes the intent explicit rather than
     inheriting whichever answer the platform happens to give -- and it is the
     desktop convention on both.

     THE FONT COLOUR IS LEFT ALONE when unfocused, deliberately: red means
     deleted and grey means X-QSO, and reversing them out would delete two
     meanings to signal one. DrawMatchIn's note makes the same argument.

     THE GRID'S OWN SelectedColor, WHICHEVER WAY THE FOCUS HAPPENS TO BE.

        THIS LINE WAS clBtnFace WHEN UNFOCUSED, AND clBtnFace IS WINDOW CHROME.
        On Windows it is F0F0F0, near enough to white that a muted selection
        reads as a selection. On NY4I's gtk2 theme it is (220,218,213) -- and
        since ScrollToEnd keeps the newest QSO selected, and this grid never
        has the keyboard during a contest, the result was a FULL-WIDTH GREY BAR
        ONE ROW HIGH, permanently, immediately under the last contact.

        THAT IS THE "horizontal scroll bar with a thumb" HE REPORTED SEVEN
        TIMES. Captured with xwd and measured off the pixels: white above,
        white below, 19 grey rows between -- exactly one DefaultRowHeight, at
        the row ScrollToEnd had selected. Nothing was a scroll bar and nothing
        was dead space; a row was being painted the colour of a trough.

        I INTRODUCED IT the same day, replacing a saturated blue he had called
        hard to read. The complaint was right and so was muting it; borrowing
        a system chrome colour to do it was not.

        SelectedColor is a published grid property, so the colour is stated
        once in the constructor instead of being decided per paint, and
        FadeUnfocusedSelection is off so the LCL never swaps in clBtnFace on
        its own account -- which its PrepareCanvas does, with a comment naming
        the same two colours this went wrong on.

        THE DECISION IS LogRowColors (2026-11-22), pure and unit tested; every
        colour is resolved to RGB first, because the operator's may be a
        system colour. *)
   UseRowColors(e^.Row, gdSelected in aState);

   Canvas.FillRect(aRect);

   Canvas.Brush.Style := bsClear;
   Inc(aRect.Left, pad);
   Dec(aRect.Right, pad);

   (* A ROW TALLER THAN ONE LINE, which only a list contest has: every value
     sits on the FIRST line, so a QSO reads straight across whatever its list
     needs below. The fill above and the rule below have the whole cell. *)
   if (FListItems > 0) and (aRect.Bottom - aRect.Top > DefaultRowHeight) then
      begin
      aRect.Bottom := aRect.Top + DefaultRowHeight;
      end;

   if IsListColumn(c) then
      begin
      (* The lines LayOutRowHeights counted: the same font, the same room and
        the same splitting. A line the cell has no height for is left out --
        while a divider is being dragged the heights follow at the release. *)
      lines    := LogListWrapped(s, aRect.Right - aRect.Left, ListTextWidth);
      lineRect := aRect;
      for i := 0 to High(lines) do
         begin
         if lineRect.Top >= cell.Bottom then
            begin
            Break;
            end;
         Canvas.TextRect(lineRect, lineRect.Left, lineRect.Top, LclText(lines[i]), style);
         Inc(lineRect.Top, DefaultRowHeight);
         Inc(lineRect.Bottom, DefaultRowHeight);
         end;
      end
   else
      begin
      Canvas.TextRect(aRect, aRect.Left, aRect.Top, s, style);
      end;

   if (c = FMatchColumn) and (style.Alignment = taLeftJustify) then
      begin
      DrawMatchIn(aRect, s, aRect.Left);
      end;

   (* THE SOFT VERTICAL RULE, on the cell's last pixel column -- where the
     LCL's DrawCellGrid puts it, and inside the cell's width, which already
     includes its grid line (see SizeColumnsToFit). Derived from the window
     colour on every row, selected or not, so it reads as one rule down the
     log. *)
   if goVertLine in Options then
      begin
      Canvas.Pen.Style := psSolid;
      Canvas.Pen.Width := 1;
      Canvas.Pen.Color := TColor(LogSoftRuleColor(longint(ColorToRGB(Color))));
      Canvas.MoveTo(cell.Right - 1, cell.Top);
      Canvas.LineTo(cell.Right - 1, cell.Bottom);
      end;

   Canvas.Brush.Style := bsSolid;
end;

end.
