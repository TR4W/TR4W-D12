unit uNewContestForm;
{$I ..\..\tr4w.inc}

{
  THE OPEN-CONFIGURATION / NEW-CONTEST DIALOG, AS A DESIGNED LCL FORM.

  WHAT IT REPLACES. uNewContest builds this dialog by hand: CreateModalDialog
  with a template measured in dialog units, then ~30 controls created in
  WM_INITDIALOG with literal pixel coordinates, addressed afterwards by numeric
  id through GetDlgItem. It is the last Win32 dialog the operator meets before
  logging, and it is the FIRST thing they see at start-up.

  WHY IT IS BEING CONVERTED FIRST, of the 26 units still running a dialog proc.
  Three reasons, and only the third is cosmetic:

  1. It is the dialog NY4I found rendering 'Ultimo archivo de configuracion'
     with every accented letter doubled. That is a Win32 ...A entry point being
     handed UTF-8; utils_text.WinAnsi patches it, but an LCL control needs no
     patch because no conversion happens at all.
  2. docs/NEW_CONTEST_DIALOG_DESIGN_BRIEF.md specifies a Tier 1 redesign --
     database-backed grid, sortable columns, type-ahead, resizable, DPI aware.
     None of that can be built against a hand-laid dialog template. This is the
     prerequisite, not the redesign.
  3. XP-era flat grey at 150% DPI, which is section 3.7 of the brief.

  WHAT THIS UNIT DELIBERATELY DOES NOT OWN. The contest knowledge stays in
  uNewContest: the ~200-line `case SelectedContest of` that decides which
  prompt and which field a contest needs is proven, contest-by-contest logic
  that no conversion should be retyping. It reaches the screen through the
  presentation methods below, so it can move across verbatim.

  THE COMMENT PANEL IS STILL A PANEL. The brief (3.5) calls it "an inert
  recessed gray panel, easily mistaken for decoration" and wants inline
  per-field guidance instead. That is a Tier 2 change and needs the contest
  factory to declare the fields; keeping the panel here means this step changes
  presentation only, which is what makes it reviewable against the old dialog.
}

interface

uses
  Classes, Controls, Forms, StdCtrls, ExtCtrls, Dialogs, Graphics,
  Grids,          (* TStringGrid -- the existing-log grid *)
  uTR4WStrings,
  LCLStrConsts,   // RC_/TC_ captions -- see the note on SetRowLabels
  VC,             (* TContestHandle -- the identity each contest line holds (M9b; a handle since Q108 S2) *)
  uContestChoices, (* TContestChoices -- the list, its order and its search (Q103) *)
  uLatestContest,  (* TLatestContest -- what the Last Contest button says, and its fitting *)
  uSearchBox,      (* TSearchBox -- a row's list of places *)
  uParkListFrame;  (* TfraParkList -- an activator's parks (issue 398) *)

type
  { The nine dynamic rows: three free-text fields then six CATEGORY-* choices.
    Built in code rather than in the designer because their labels and their
    enabled state are decided per contest, and because the count follows
    InitialCommandsSA2 in uNewContest -- duplicating it in the .lfm would give
    two places to keep in step. }
  TNewContestRow = record
     Caption: TLabel;
     Field:   TEdit;        // rows 1..3
     Choice:  TComboBox;    // rows 4..9
     (* ROWS 1..3: A LIST IN PLACE OF THE BOX -- issue 217. Hidden until a
        contest offers its places for the row (ShowRowPick); then it is
        shown and Field is hidden, never both. *)
     Pick:    TSearchBox;
  end;

  (* THE VALUE BEHIND EACH ITEM OF A ROW'S PICK LIST, index for index -- what
     RowText answers, which is not the item's text when that is 'KEY - Name'. *)
  TNewContestRowValues = array of string;

  { THE FORM IS PRESENTATION ONLY. uNewContest owns the contest knowledge and
    hangs these off the form's events, so the ~260 lines of
    `case SelectedContest of` move across VERBATIM rather than being retyped
    into a form unit that has no business knowing what a REF department is.
    Same shape as PossibleCallDrawProc in uMainForm, and for the same
    reason: a procedure variable, assigned by the unit that owns the rule. }
  TNewContestNotify = procedure;

  { WHAT THE OPERATOR ASKED FOR. Three different intentions all closed this
    dialog with the same Win32 result, and were told apart by WHICH control
    sent the notification -- OK meant create, a list double-click meant open
    that file, and the Latest button meant reopen the last one. A modal
    result cannot carry that, so it is named instead of inferred. }
  TNewContestChoice = (nccNone, nccCreate, nccOpenSelected, nccLatest);

  (* WHO IS ASKING (issue 228). ncmStartup is the first window an operator
     meets, before any contest is open; ncmSwitchContest is File > Open Log
     in a running program, which restarts on what is chosen. The FORM only
     titles itself by it: what Cancel means is the caller's
     (uNewContest.ShowNewContest ends the start-up; Open Log does nothing). *)
  TNewContestDialogMode = (ncmStartup, ncmSwitchContest);

  TfrmNewContest = class(TForm)
    gbExisting: TGroupBox;
    gbNew: TGroupBox;
    grdFiles: TStringGrid;
    btnBrowse: TButton;
    dlgOpen: TOpenDialog;
    btnLatest: TButton;
    lblMyCall: TLabel;
    edtMyCall: TEdit;
    pnlContestPick: TPanel;
    lblContest: TLabel;
    edtContestFilter: TEdit;
    lstContests: TListBox;
    chkSoonestFirst: TCheckBox;
    chkShowInactive: TCheckBox;
    pnlDetails: TPanel;
    chkIAmIn: TCheckBox;
    pnlComment: TPanel;
    lblComment: TLabel;
    (* The warning sign beside a message that keeps OK disabled (issue 517). *)
    lblAlert: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure HandleCreate(Sender: TObject);
    procedure HandleShow(Sender: TObject);
    procedure grdFilesDblClick(Sender: TObject);
    procedure grdFilesKeyDown(Sender: TObject; var Key: Word;
                              Shift: TShiftState);
    (* AnsiString, not string: the grid's event is declared in an ObjFPC unit,
       where String is AnsiString, and this unit's string is UnicodeString. *)
    procedure grdFilesGetCellHint(Sender: TObject; ACol, ARow: Integer;
                                  var HintText: AnsiString);
    procedure grdFilesPrepareCanvas(Sender: TObject; aCol, aRow: Integer;
                                    aState: TGridDrawState);
    procedure btnLatestClick(Sender: TObject);
    procedure btnBrowseClick(Sender: TObject);
    procedure btnOKClick(Sender: TObject);
    procedure edtContestFilterChange(Sender: TObject);
    procedure edtContestFilterKeyDown(Sender: TObject; var Key: Word;
                                      Shift: TShiftState);
    procedure lstContestsSelectionChange(Sender: TObject; User: boolean);
    procedure chkShowInactiveChange(Sender: TObject);
    procedure chkSoonestFirstChange(Sender: TObject);
    procedure chkIAmInChange(Sender: TObject);
    procedure FieldChanged(Sender: TObject);
  private
    FRows: array[1..9] of TNewContestRow;
    (* WHICH ROWS SHOW THEIR PICK LIST, and the value of each item -- issue
       217. Typed fields the view owns: the row's identity is never read
       back from the control's text. *)
    FPicking: array[1..9] of boolean;
    FKeepFocus: boolean;
    FPickValues: array[1..9] of TNewContestRowValues;
    (* EVERY CONTEST THE DIALOG OFFERS, in order, with its caption -- built
       once (FillContests) and owned here. The search narrows what is SHOWN;
       it never rebuilds this. *)
    FChoices: TContestChoices;
    (* WHICH CONTEST EACH ROW OF lstContests IS -- Q103. Filled in the same
       pass as the list's Items (ShowMatchingContests), so row i is
       FShown[i]. A typed field the view owns, never the caption read back
       and never an Objects[] cast: the caption is the display name, and the
       contest is the identity. *)
    FShown: array of TContestHandle;
    (* The contest OnContestChanged was last told about. The one place that
       decides "the choice changed" (NotifyContestIfChanged) compares against
       it, so a selection event the widget set raises twice, or raises for a
       refill that kept the same contest, does not clear what the operator
       has typed into the rows. *)
    FNotified: TContestHandle;
    (* True while ShowMatchingContests replaces the Items: a selection event
       raised in the middle describes a half-built list. *)
    FFilling: boolean;
    FChoice: TNewContestChoice;
    FMode: TNewContestDialogMode;   (* ncmStartup unless the caller says *)
    (* THE FULL PATH OF EACH LOG IN grdFiles -- data row i (grid row
       FixedRows + i, under the header) is FFiles[i]. Filled in the same pass
       as the cells, so the two cannot disagree; a typed field the view owns,
       never Objects[] and never the File cell joined back to a directory. *)
    FFiles: array of string;
    (* How much SizeFileGrid has widened gbExisting and the form beyond their
       designed widths, so a second fill adjusts by the difference rather
       than growing again. *)
    FFileGridGrow: integer;
    (* The grid's designed width, read once at creation -- what the growth
       is measured from. Read here because the grid is alClient (.lfm) and
       the LCL does not align the children of a form that is not yet visible,
       so until the form shows its Width is still the designed one -- and
       after, it is the group's. *)
    FFileGridDesigned: integer;
    FBrowsedFile: string;    (* set only when Browse... was used *)
    (* The button's designed height, captured once and used as a floor:
       LayoutLatestButton writes Height, so reading it again would measure
       its own output. Everything else about the bottom of gbExisting is the
       .lfm's Align and BorderSpacing. *)
    FLatestHeight: integer;
    FGeometry:     boolean;      (* FLatestHeight has been captured *)
    (* The notice's designed heights, captured with FLatestHeight: the floor
       FitComment never sizes below (issue 301). *)
    FCommentPanelHeight: integer;
    FCommentLabelHeight: integer;
    (* THE MESSAGE KEEPS OK DISABLED, and the row it is about (0 for none):
       issue 517. shpAlertRow is the frame around that row's box, drawn on
       what the box stands on, because a drop-down's own colour is the widget
       set's to ignore. *)
    FAlert: boolean;
    FAlertRow: integer;
    shpAlertRow: TShape;

    (* THE PARK LIST, AND THE ROW IT STANDS IN FOR -- issue 398. Hidden, and
       FParksRow 0, until a contest asks for one (ShowRowParks). The row's
       box and label are hidden while it is up, never both shown. *)
    fraParks: TfraParkList;
    FParksRow: integer;
    (* THE ROW STANDING IN THE LIST, under the chosen parks (issue 501), 0
       for none. Its label and boxes are the slot's children while it is
       there (PutRowUnderParks), and go back to pnlDetails with the list. *)
    FSlotRow: integer;
    (* How much taller the form is for it -- a difference, like
       FFileGridGrow, so hiding the list gives the height back. *)
    FParksGrow: integer;
    (* The form's client height less pnlDetails', captured with the designed
       heights. pnlDetails is alClient, and is not laid out until the form
       is on screen, so its own height cannot be asked before that. *)
    FDetailsChrome: integer;
    (* THE LAST CONTEST, as its log describes it -- owned here, nil when there
       is none. The button's caption is COMPOSED from it on every layout, never
       read back from the button, so a second layout starts from the whole
       text rather than from the first one's shortened copy. *)
    FLatest:       TLatestContest;
    FLatestLabel:  string;
    (* The room LatestCaptionFits measures against, set by LayoutLatestButton. *)
    FFitAvail:     integer;
    FFitInner:     integer;
    function  LatestCaptionFits(const aCaption: string): boolean;
    procedure BuildRows;
    procedure CaptureGeometry;
    procedure ShowComment(const aText: string; aAlert: boolean; aRow: integer;
                          aCaution: boolean = False);
    procedure PlaceAlertFrame;
    procedure FitComment;
    procedure FitFormToParks(aLastRowBottom: integer);
    procedure ParksChanged(Sender: TObject);
    procedure SyncRowSlot;
    procedure ReleaseSlotRow;

    procedure ApplyMinimumSize;
    function  LatestRoomWidth: integer;
    function  LatestRoomHeight(aMinList: integer): integer;
    procedure LayoutLatestButton;
    procedure ReassertLatestCaption;
    function  WrappedTextHeight(const aText: TCaption; const aWidth: integer): integer;
    function  WidestLine(const aText: TCaption): integer;
    function  GetRowCount: integer;
    procedure ShowMatchingContests;
    procedure NotifyContestIfChanged;
    procedure SizeContestList;
    procedure SetFileGridHeaders;
    procedure FillFileGrid(aNames: TStrings);
    procedure SizeFileGrid;
    function  OpenSelectedRow: boolean;
  public
    destructor Destroy; override;
    procedure AfterConstruction; override;
    { Population -- what WM_INITDIALOG used to do with CreateWindow calls. }
    (* The logs in aDirs, in one list. Browse starts in the first folder that
      has any. *)
    procedure PopulateFiles(const aDirs: array of string); overload;
    procedure PopulateFiles(const aDir: string); overload;
    procedure FillContests;
    procedure FillCategories;
    (* aLabel over what aLatest describes; nil hides the button. The form
       takes ownership of aLatest. *)
    procedure ShowLatest(const aLabel: string; aLatest: TLatestContest);

    { What the caller reads back -- GetDlgItemTextA, named. }
    function  SelectedFile: string;
    (* The full path of grid row aRow; '' for the header or a row out of
       range. *)
    function  FileOnRow(aRow: integer): string;
    function  MyCall: string;
    function  ContestName: string;
    function  SelectedContest: TContestHandle;
    function  ContestChosen: boolean;
    function  IAmIn: boolean;
    function  RowCaption(aRow: integer): string;
    (* Where row aRow stands in its column -- its caption's top. *)
    function  RowTop(aRow: integer): integer;
    procedure EnableOK(const aEnabled: boolean);
    procedure SetMyCall(const aCall: string);
    procedure SetRowLabel(aRow: integer; const aCaption: string);
    property  Choice: TNewContestChoice read FChoice;
    (* Set before ShowModal; HandleShow titles the window by it. *)
    property  Mode: TNewContestDialogMode read FMode write FMode;
    procedure ResetIAmIn;

    { The presentation surface uNewContest drives. Each one is the LCL
      equivalent of a SetDlgItemText / EnableWindow / ShowWindow pair, so the
      contest case statement calls the same shapes it always did. }
    procedure SetComment(const aText: string);
    (* WHY OK IS DISABLED (issue 517), in the operator's Alert Color, with the
       box of row aRow framed in it; 0 for no row. SetComment ends it. *)
    procedure SetProblem(const aText: string; aRow: integer);
    (* SOMETHING STILL TO BE GIVEN, not a mistake (NY4I, 2026-12-23: "the red
       is too much until I make an error"): the tip's own color and text, with
       the sign, and no frame. *)
    procedure SetCaution(const aText: string);
    (* The row framed now, 0 for none. *)
    function  ProblemRow: integer;
    (* TRUE WHILE ROWS ARE ASKED AGAIN AS THE OPERATOR TYPES MY CALL: a row
       shown then must not take the keyboard from the call box.  A row shown
       because a contest was chosen, or a box ticked, still takes it. *)
    property KeepFocus: boolean read FKeepFocus write FKeepFocus;
    procedure ClearRows;
    procedure EnableRow(aRow: integer; const aCaption: string);
    procedure ShowIAmIn(const aText: string);
    (* ROW aRow AS A LIST -- issue 217: labelled aCaption, showing aDisplays,
       answering aValues[i] for item i (RowText), nothing chosen. *)
    procedure ShowRowPick(aRow: integer; const aCaption: string;
                          aDisplays, aValues: TStrings);
    (* ROW aRow AS FREE ENTRY again, empty, labelled aCaption. *)
    procedure ShowRowEntry(aRow: integer; const aCaption: string);
    (* ROW aRow EMPTY AND OUT OF SIGHT, label and all -- the state row of
       parks that say their own state (issue 400). *)
    procedure HideRow(aRow: integer);
    (* Chooses the item of row aRow's list whose value is aValue, as the
       operator choosing it does; False when the list has no such value. *)
    function  PickRowValue(aRow: integer; const aValue: string): boolean;
    (* Whether row aRow is showing its list. *)
    function  RowIsPick(aRow: integer): boolean;
    (* Types aText into free row aRow, as the operator does -- its OnChange
       runs. Nothing for a row showing its list, or a CATEGORY row. *)
    procedure SetRowText(aRow: integer; const aText: string);
    (* ROW aRow AS A PARK LIST -- issue 398 -- holding the parks of aParks
       ('US-1234,US-5678'; '' for none). RowText answers the comma separated
       value. The rows after it stand directly under it. *)
    procedure ShowRowParks(aRow: integer);
    (* ROW aRow STANDS IN THE PARK LIST, directly under the chosen parks
       (issue 501): the State you are in row, beside the note that asks for
       it, rather than below the search and its matches. It takes room there
       only while it is shown. Nothing without a park list. *)
    procedure PutRowUnderParks(aRow: integer);
    (* The list while a row is showing one, else nil: the parks chosen
       (ChosenParks) for what depends on them. *)
    function  ParkListShown: TfraParkList;
    function  RowText(aRow: integer): string;
    (* THE CATEGORY-MODE ROW SHOWS aSpelling (a tCategoryModeSA value) --
       set from the chosen contest, NY4I 2026-12-14. *)
    procedure ChooseCategoryMode(const aSpelling: string);
    property  Rows: integer read GetRowCount;
  end;

var
  frmNewContest: TfrmNewContest;

  { Assigned by uNewContest before the form is shown; nil is legal and means
    the form simply does nothing on that event. }
  OnContestChanged: TNewContestNotify = nil;
  OnIAmInChanged:   TNewContestNotify = nil;
  OnFieldsChanged:  TNewContestNotify = nil;

(* THE DIALOG'S TITLE: the program name and version, then what it is for.
   TC_OPENCONFIGURATIONFILE begins with ' - ' because it was written to FOLLOW
   the version (D7 did exactly this), so it must never be assigned bare -- that
   showed NY4I " - Open configuration file or start a new contest" with no way
   to tell which build he was running. HandleShow is the only writer.

   FROM FILE > OPEN LOG the title says the contest is being SWITCHED and that
   TR4W restarts to do it (issue 228), after the same version prefix. *)
function NewContestFormCaption(aMode: TNewContestDialogMode = ncmStartup): string;

(* HOW MUCH A COLUMN OF THIS DIALOG MAY GROW is uLCLFormHelpers.GrowWithinRoom:
   SizeContestList and SizeFileGrid both ask it, so the cap is one rule, and
   with no room the control scrolls sideways instead. *)

implementation

{$R *.lfm}

uses
  (* FIRST, so every unit below still wins any name it shares (this tree
     resolves a name to the LAST unit declaring it). *)
  uLCLFormHelpers,  (* WidestText -- the measurement the list and grid use *)
  SysUtils,
  Math,             (* Max -- how AlignControls combines facing spacings *)
  Types,            (* TPoint -- the grid cell under the mouse *)
  LCLType,          (* VK_DOWN, SM_CXVSCROLL *)
  LCLIntf,          (* GetSystemMetrics -- the LCL's, on every widget set *)
  uDrawnColors,     (* DrawnAlertFill -- issue 408 *)
  uSettingsModel,   // the Cabrillo category settings and their spellings
  MainUnit,   // logger
  Log4D,
  Version,    (* TR4W_CURRENTVERSION -- the title names the build *)
  uAppStrings,      (* SNewContestContestLabel, SNewContestSearchHint,
                       SNewContestShowInactive *)
  uRemMultWorkState, (* ContrastRatio -- the text color on the Alert Color *)
  uContestRegistry; (* ContestId -- the chosen contest's token, Q108 S2 *)

var
  (* "UPCOMING CONTESTS FIRST", REMEMBERED ACROSS OPENINGS FOR THE SESSION --
    as uSendSpotForm's GLocationInComment is. Not a setting: this dialog runs
    BEFORE LoadSettingsForStartup (uNewContest, the MY CALL pre-fill), when the
    settings object holds its constructor defaults and SaveSettings refuses
    to write, so a setting would need its own read-from-the-file and
    write-before-the-load path. Within a run it carries from the start-up
    dialog to File > Open Log; a restart starts unticked. *)
  GSoonestFirst: boolean = False;

function NewContestFormCaption(aMode: TNewContestDialogMode = ncmStartup): string;
begin
   if aMode = ncmSwitchContest then
      begin
      Result := TR4W_CURRENTVERSION + ' - ' + SOpenLogSwitchTitle;
      end
   else
      begin
      Result := TR4W_CURRENTVERSION + TC_OPENCONFIGURATIONFILE;
      end;
end;

const

  (* The sign of a message that keeps OK disabled, and the frame around the box
     it is about, 96 DPI (issue 517). *)
  ALERT_SIGN       = #$26A0;
  ALERT_FRAME_96   = 3;

  (* A title bar and its frame -- what Height leaves out. *)
  TITLE_BAR_96     = 40;
  (* Client coordinates of pnlDetails, not of the form -- the rows are its
     children, so the panel resizes them with it. pnlDetails is the right-hand
     column of gbNew since Q103: the contest search took the left one, and the
     CONTEST row that stood under MY CALL went with it, which is why the rows
     start 36 higher than they did. *)
  ROW_TOP    = 138;   // first dynamic row, below the comment panel
  ROW_HEIGHT = 30;
  (* How far the row in the park list's slot sits below the chosen parks
     (issue 501), 96 DPI. The slot stays ROW_HEIGHT high. *)
  SLOT_ROW_INSET = 5;
  { THE LABEL COLUMN IS SIZED BY ITS LONGEST MEMBER, which is
    CATEGORY-TRANSMITTER. At 140 it fitted that label EXACTLY, so the text ran
    up against the left edge with nothing to spare and read as though it were
    clipped (NY4I, 2026-08-31). Widened by 20 and the column started 4 further
    left, which buys room for a longer translation of the same word rather than
    just un-crowding the English.

    The three move together: the field column starts one gap right of where the
    label column ends, and ROW_FIELD_WIDTH is only the DESIGN width -- the
    fields are akRight-anchored and stretch with the form. }
  (* The label column's right edge stays at 168. It starts 6 px further left
    than lblMyCall since 2026-11-28: gtk2's Ubuntu font draws
    CATEGORY-TRANSMITTER a little wider than 160. *)
  ROW_LABEL_LEFT  = 2;
  ROW_LABEL_WIDTH = 166;
  ROW_FIELD_LEFT  = 176;
  ROW_FIELD_WIDTH = 180;
  FIRST_CHOICE_ROW = 4;   // rows 1..3 are free text, 4..9 are CATEGORY-* lists
  CATEGORY_MODE_ROW = 6;  // FillCategories fills it from tCategoryModeSA

  (* grdFiles' columns, in the order the .lfm's ColCount and the headers
     (SetFileGridHeaders) give them. *)
  COL_CONTEST = 0;
  COL_YEAR    = 1;
  COL_CALL    = 2;
  COL_LASTQSO = 3;
  COL_QSOS    = 4;
  COL_FILE    = 5;

function TfrmNewContest.GetRowCount: integer;
begin
   Result := High(FRows);
end;

procedure TfrmNewContest.BuildRows;
var
   i: integer;
begin
   for i := Low(FRows) to High(FRows) do
      begin
      FRows[i].Caption := TLabel.Create(Self);
      with FRows[i].Caption do
         begin
         Parent    := pnlDetails;
         AutoSize  := False;
         Alignment := taRightJustify;
         Left      := ROW_LABEL_LEFT;
         Top       := ROW_TOP + (i - 1) * ROW_HEIGHT + 3;
         Width     := ROW_LABEL_WIDTH;
         Height    := 18;
         Caption   := '';
         end;

      if i < FIRST_CHOICE_ROW then
         begin
         { VISIBLE, not Enabled. The Win32 rows 1..3 were created without
           WS_VISIBLE and ShowWindow'd by DisplayInitialCommand as each contest
           asked for them -- a disabled-but-present row is a different thing,
           and would show three empty boxes on every contest that wants none. }
         FRows[i].Caption.Visible := False;
         FRows[i].Field := TEdit.Create(Self);
         with FRows[i].Field do
            begin
            Parent   := pnlDetails;
            Left     := ROW_FIELD_LEFT;
            Top      := ROW_TOP + (i - 1) * ROW_HEIGHT;
            Width    := ROW_FIELD_WIDTH;
            Anchors  := [akTop, akLeft, akRight];
            CharCase := ecUpperCase;
            Visible  := False;
            OnChange := FieldChanged;
            end;

         (* THE SAME PLACE AS THE BOX, hidden: a row is one or the other
            (issue 217). A drop-down LIST, so nothing can be typed that the
            contest did not offer. *)
         FRows[i].Pick := TSearchBox.Create(Self);
         with FRows[i].Pick do
            begin
            Parent   := pnlDetails;
            Left     := ROW_FIELD_LEFT;
            Top      := ROW_TOP + (i - 1) * ROW_HEIGHT;
            Width    := ROW_FIELD_WIDTH;
            Anchors  := [akTop, akLeft, akRight];
            Visible  := False;
            OnChange := FieldChanged;
            end;
         FRows[i].Caption.FocusControl := FRows[i].Pick;   (* what names it *)
         end
      else
         begin
         FRows[i].Choice := TComboBox.Create(Self);
         with FRows[i].Choice do
            begin
            Parent := pnlDetails;
            Left   := ROW_FIELD_LEFT;
            Top    := ROW_TOP + (i - 1) * ROW_HEIGHT;
            Width   := ROW_FIELD_WIDTH;
            Anchors := [akTop, akLeft, akRight];
            Style   := csDropDownList;
            end;
         end;
      end;

   (* THE WIDTH OF THE COLUMN, not of a row's box: a park's name needs it.
      Made here so the form scales it with everything else. *)
   fraParks := TfraParkList.Create(Self);
   fraParks.Visible := False;
   fraParks.SetBounds(pnlComment.Left, ROW_TOP, pnlComment.Width, fraParks.Height);
   fraParks.Anchors := [akTop, akLeft, akRight];
   fraParks.Parent  := pnlDetails;
   (* Between the free rows and the CATEGORY rows, where it stands. *)
   fraParks.TabOrder := FRows[FIRST_CHOICE_ROW].Choice.TabOrder;
   fraParks.OnParksChanged := ParksChanged;

   shpAlertRow := TShape.Create(Self);
   shpAlertRow.Visible := False;
   shpAlertRow.Parent  := pnlDetails;
   shpAlertRow.Anchors := [akTop, akLeft, akRight];
   lblAlert.Caption := UTF8Encode(ALERT_SIGN);
end;

procedure TfrmNewContest.HandleCreate(Sender: TObject);
begin
   BuildRows;
   SetFileGridHeaders;
   edtMyCall.OnChange := FieldChanged;
   FNotified := NoContest;
   (* Before the fill, so the first list is already in the remembered order;
      its OnChange finds no list yet and only records the value. *)
   chkSoonestFirst.Checked := GSoonestFirst;
   FillContests;
   FillCategories;
end;

(* THE SIZES THAT DEPEND ON THE SCREEN'S SCALE. The LCL scales the form at the
  end of the inherited call, after OnCreate (uLCLCoexist.InitLCLApplication).
  Measured in OnCreate, the contest list's width was added in screen pixels and
  then scaled again: 3764 px wide on a 2160 px screen. *)
procedure TfrmNewContest.AfterConstruction;
begin
   inherited AfterConstruction;
   FFileGridDesigned := grdFiles.Width;
   SizeContestList;
end;

destructor TfrmNewContest.Destroy;
begin
   FreeAndNil(FChoices);
   FreeAndNil(FLatest);
   inherited Destroy;
end;

procedure TfrmNewContest.HandleShow(Sender: TObject);
begin
   // Captions come from the resourcestrings rather than the .lfm, because a
   // caption typed into a .lfm ships as English in every language -- 469 of
   // them do today (CLAUDE.md). The designer shows the English default; the
   // run time shows the operator's language.
   Caption          := NewContestFormCaption(FMode);
   lblMyCall.Caption := RC_CALLSIGN;
   lblContest.Caption := SNewContestContestLabel;
   edtContestFilter.TextHint := SNewContestSearchHint;
   chkShowInactive.Caption := SNewContestShowInactive;
   chkSoonestFirst.Caption := SNewContestSoonestFirst;
   btnOK.Caption    := rsMbOK;
   btnCancel.Caption := rsMbCancel;

   { THIS IS THE CALL THAT SIZES THE BUTTON. The one in ShowLatest cannot.

     A LABEL CANNOT MEASURE ITSELF UNTIL ITS FORM IS SHOWN, and PrepareForm
     captions the button beforehand. Measured on 2026-08-31, the same caption
     on the same probe at the same width:

         from PrepareForm, form not yet shown   33 px   (one line)
         from here, form shown                  61 px   (three lines)

     So the earlier pass computes a single line however long the text is,
     clamps to the designed height and changes nothing. It is left in place
     because deleting it would leave the dialog unsized for anything that
     captions the button while it is already open. (Showing or hiding the
     button is ShowLatest's; a hidden alBottom control takes no room, so the
     file list gets the space back from the LCL, not from code.)

     WHERE THE BUTTON SITS IS NOT THIS CALL'S BUSINESS. The grid, Browse and
     the button are aligned (.lfm: alClient, alBottom, alBottom), so the LCL
     places them and stretches them across the group however wide SizeFileGrid
     made it. Until 2026-11-01 they were anchored and this routine wrote their
     Top and Height -- and with no Last Contest that write re-based the
     akRight anchors against a group that had already grown, leaving the grid
     and Browse at their designed 276 px inside a ~640 px group. Do not put
     position arithmetic back.

     Calling it twice is safe: the height it writes derives from the height
     captured once from the .lfm and from the current caption, never from the
     button's present Height. }
   ReassertLatestCaption;
   LayoutLatestButton;
   (* The notice measures itself only once the form has a handle, so a notice
     captioned before the show (PrepareForm) is fitted here -- before the
     minimum size, which reads the last row's bottom. *)
   FitComment;
   ApplyMinimumSize;

   if logger.IsDebugEnabled then
      begin
      logger.Debug('[NewContest] minimum height: pnlDetails client=%d, last row bottom=%d, ' +
                   'form Height=%d -> MinHeight=%d',
                   [pnlDetails.ClientHeight,
                    FRows[High(FRows)].Choice.Top + FRows[High(FRows)].Choice.Height,
                    Height, Constraints.MinHeight]);
      end;
end;

(* THE LOGS WHERE TR4W KEEPS THEM -- the one-click common case.

  A GRID SINCE 2026-10-19 (NY4I): Contest, Year, Call, Last QSO, QSOs
  (2026-10-24) and File, all but the last read from inside each log by uLatestContest -- the very description
  the Last Contest button shows, so the two cannot disagree. FillFileGrid.

  This list is deliberately NOT a file browser. Two were tried first and both
  were wrong for different reasons.

  The Win32 dialog browsed with DlgDirListA / DlgDirSelectExA, a subclassed
  list box to catch Enter, and SelectParentDir for [..] -- four dialog APIs and
  a subclass, hand-rolling a file picker.  Replacing that with LCL ShellCtrls
  (a TShellTreeView driving a TShellListView) worked, but it was still a file
  picker we owned, maintained and had to lay out.

  NY4I, 2026-08-28: "is there a reason you opted to not use Lazarus'
  TOpenDialog?"  There was not.  TOpenDialog is the platform's own picker and
  arrives with traversal, type-ahead, sorting, recent places, network paths and
  keyboard conventions that would each be code here.  The one thing it cannot
  do -- show columns read from INSIDE each log, which is the brief's Tier 1 --
  no filesystem browser can do either, because that needs the contest database.
  So the browser bought nothing, and that one thing is this grid.

  What is left: the files in one known directory, described. *)
procedure TfrmNewContest.PopulateFiles(const aDir: string);
begin
   PopulateFiles([aDir]);
end;

procedure TfrmNewContest.PopulateFiles(const aDirs: array of string);
var
   found: TSearchRec;
   names: TStringList;     (* full paths *)
   i: integer;

   (* The .db a lone .cfg would become, in any of the folders: a log may have
     been moved and its .cfg left. *)
   function HasDatabase(const aConfigName: string): boolean;
   var
      j: integer;
   begin
      Result := False;
      for j := Low(aDirs) to High(aDirs) do
         begin
         if FileExists(IncludeTrailingPathDelimiter(aDirs[j]) +
                       ChangeFileExt(aConfigName, '.db')) then
            begin
            Result := True;
            Exit;
            end;
         end;
   end;

var
   (* FindFirst takes a RawByteString, so a pattern built inline narrows
      implicitly -- and there are two call sites now, not one. Built as a
      string and converted EXPLICITLY at the call: a directory path is
      filesystem bytes either way, and saying so beats the compiler doing it
      silently. *)
   base: string;
   pat: string;
   ext: string;
begin
   FBrowsedFile := '';
   dlgOpen.InitialDir := '';
   names := TStringList.Create;
   try
      names.Sorted := True;
      (* THE LOGS ARE .db FILES NOW, one per contest, flat in one directory.

         A .CFG IS STILL LISTED WHEN IT HAS NO .db BESIDE IT, and that is the
         migration path rather than an oversight: an operator upgrading has
         contests that exist only as a .cfg and a .TRW, and refusing to show
         them would strand every log they already have. Opening one migrates it
         -- uLogStore builds the database from the binary log on first open --
         after which the .db exists and the .cfg stops being listed, because the
         same contest must not appear twice.

         names is Sorted, so the two passes interleave by name rather than
         showing every .db and then every .cfg. *)
      (* ONE PASS OVER EVERY FILE, THE EXTENSION JUDGED HERE, NOT BY THE
         PATTERN (issue #141). FindFirst's mask is case-sensitive off Windows,
         so '*.CFG' listed no 'old.cfg' on Linux and the migration path above
         was invisible there -- the grid showed one row fewer than the directory
         held. Lower-casing the extension is the case-blind answer on every
         platform. *)
      for i := Low(aDirs) to High(aDirs) do
         begin
         base := IncludeTrailingPathDelimiter(aDirs[i]);
         pat := base + '*';
         if FindFirst(RawByteString(pat), faAnyFile, found) = 0 then
            begin
            repeat
               if (found.Attr and faDirectory) = 0 then
                  begin
                  ext := LowerCase(ExtractFileExt(found.Name));
                  if (ext = '.db') or
                     ((ext = '.cfg') and (not HasDatabase(string(found.Name)))) then
                     begin
                     names.Add(UTF8Encode(base + string(found.Name)));
                     end;
                  end;
            until FindNext(found) <> 0;
            FindClose(found);
            end;
         if (dlgOpen.InitialDir = '') and (names.Count > 0) then
            begin
            dlgOpen.InitialDir := aDirs[i];
            end;
         end;
      if (dlgOpen.InitialDir = '') and (Length(aDirs) > 0) then
         begin
         dlgOpen.InitialDir := aDirs[0];
         end;
      FillFileGrid(names);
   finally
      names.Free;
   end;
end;

(* THE GRID'S SIX HEADERS, from the resourcestrings -- a header typed into
  the .lfm would ship as English in every language. Set at creation, not on
  show, because SizeFileGrid measures them and PopulateFiles runs before the
  form is shown. *)
procedure TfrmNewContest.SetFileGridHeaders;
begin
   grdFiles.Cells[COL_CONTEST, 0] := UTF8Encode(SNewContestFilesContest);
   grdFiles.Cells[COL_YEAR, 0]    := UTF8Encode(SNewContestFilesYear);
   grdFiles.Cells[COL_CALL, 0]    := UTF8Encode(SNewContestFilesCall);
   grdFiles.Cells[COL_LASTQSO, 0] := UTF8Encode(SNewContestFilesLastQSO);
   grdFiles.Cells[COL_QSOS, 0]    := UTF8Encode(SNewContestFilesQSOs);
   grdFiles.Cells[COL_FILE, 0]    := UTF8Encode(SNewContestFilesFile);
end;

(* ONE ROW PER FILE, DESCRIBED BY THE LOG ITSELF.

  Each file is described ONCE, here, by uLatestContest -- the same reader and
  the same name and year rule as the Last Contest button. That read opens the
  log immutable and read-only and closes it before returning, so filling the
  grid upgrades no schema, leaves no sidecar and holds no lock.

  A FILE THAT CANNOT DESCRIBE ITSELF IS STILL LISTED -- an old .cfg waiting
  to be migrated, a damaged or foreign database. Its File cell is filled and
  the others are blank; why goes to the debug log, because nothing is
  wrong that the operator must act on, and opening it is what tells them.

  THE ORDER IS uLatestContest.SortContestFiles' (NY4I, 2026-10-19, and
  2026-10-24): the newest last QSO first; logs with no QSOs after, newest
  year, then contest, then file name; the files that cannot describe
  themselves last -- see CompareContestFiles for why, unit tested there
  without a form. The grid does not sort itself: its rows are FFiles' order,
  and a header-click sort of the Cells would reorder them behind FFiles.

  aNames holds full paths. *)
procedure TfrmNewContest.FillFileGrid(aNames: TStrings);
var
   i, row: integer;
   files: TContestFileList;
   described: TLatestContest;
begin
   files := TContestFileList.Create(True);
   try
      for i := 0 to aNames.Count - 1 do
         begin
         (* string(): a file name from FindFirst, widened -- stated, as
           SelectedFile's join always did implicitly. *)
         files.Add(TLatestContest.Create(UTF8Decode(aNames[i])));
         end;
      SortContestFiles(files);

      SetLength(FFiles, files.Count);
      grdFiles.BeginUpdate;
      try
         grdFiles.RowCount := grdFiles.FixedRows + files.Count;
         for i := 0 to files.Count - 1 do
            begin
            described := files[i];
            FFiles[i] := described.FileName;
            row := grdFiles.FixedRows + i;

            if described.Described then
               begin
               grdFiles.Cells[COL_CONTEST, row] := UTF8Encode(described.ContestName);
               if described.Year > 0 then
                  begin
                  grdFiles.Cells[COL_YEAR, row] := IntToStr(described.Year);
                  end
               else
                  begin
                  grdFiles.Cells[COL_YEAR, row] := '';
                  end;
               grdFiles.Cells[COL_CALL, row] := UTF8Encode(described.Call);
               grdFiles.Cells[COL_LASTQSO, row] :=
                  UTF8Encode(LatestContestLastQSOText(described.LastQSOTime));
               (* A described empty log says 0: it IS a log, with none in it. *)
               grdFiles.Cells[COL_QSOS, row] := IntToStr(described.QSOCount);
               end
            else
               begin
               grdFiles.Cells[COL_CONTEST, row] := '';
               grdFiles.Cells[COL_YEAR, row]    := '';
               grdFiles.Cells[COL_CALL, row]    := '';
               grdFiles.Cells[COL_LASTQSO, row] := '';
               grdFiles.Cells[COL_QSOS, row]    := '';
               if logger.IsDebugEnabled then
                  begin
                  logger.Debug('[NewContest] %s does not describe itself (%s); ' +
                               'listed by its file name only',
                               [FFiles[i], described.Why]);
                  end;
               end;
            grdFiles.Cells[COL_FILE, row] := UTF8Encode(ExtractFileName(described.FileName));
            end;
      finally
         grdFiles.EndUpdate;
      end;
   finally
      files.Free;
   end;

   SizeFileGrid;
end;

(* EVERY COLUMN AS WIDE AS ITS WIDEST CELL, AND THE GROUP AS WIDE AS THE GRID.

  MEASURED, NOT TYPED -- the cells in the grid's font, the header in its
  title font, plus the grid's own cell padding on both sides. Measured with
  WidestText's bitmap canvas, which needs no window handle, because this runs
  before the form is shown.

  THE GROUP BOX ONLY GROWS, from its designed width, and the form with it.
  gbNew's left side is anchored to gbExisting's right (.lfm), so the right
  half moves over intact rather than being squeezed. Never past the screen's
  work area: there the grid keeps its width and scrolls sideways.

  IDEMPOTENT: the growth is held in FFileGridGrow and applied as a
  difference, so a second fill neither grows the form again nor needs the
  aligned grid to have been laid out (it is not, until the form shows). *)
procedure TfrmNewContest.SizeFileGrid;
const
   (* The grid's frame, both sides together; generous, as LIST_CHROME is. *)
   GRID_CHROME = 8;
var
   texts: TStringList;
   col, row, w, header, need, grow, room: integer;
begin
   need := 0;
   texts := TStringList.Create;
   try
      for col := 0 to grdFiles.ColCount - 1 do
         begin
         texts.Clear;
         for row := grdFiles.FixedRows to grdFiles.RowCount - 1 do
            begin
            texts.Add(grdFiles.Cells[col, row]);
            end;
         w := WidestText(grdFiles.Font, texts);

         texts.Clear;
         texts.Add(grdFiles.Cells[col, 0]);
         header := WidestText(grdFiles.TitleFont, texts);
         if header > w then
            begin
            w := header;
            end;

         w := w + 2 * grdFiles.Scale96ToFont(constCellPadding) + GRID_CHROME;
         grdFiles.ColWidths[col] := w;
         need := need + w;
         end;
   finally
      texts.Free;
   end;
   need := need + GRID_CHROME + GetSystemMetrics(SM_CXVSCROLL);

   (* The room is measured from the form WITHOUT this grid's growth, so a
      second fill asks the same question as the first. *)
   room := Screen.WorkAreaWidth - (Width - FFileGridGrow);
   grow := GrowWithinRoom(need - FFileGridDesigned, room);

   if grow <> FFileGridGrow then
      begin
      (* THE MINIMUM FIRST: giving room back lowers Width, and a Width below
        the old minimum would be clamped back up to it. *)
      Constraints.MinWidth := Constraints.MinWidth + (grow - FFileGridGrow);
      gbExisting.Width     := gbExisting.Width + (grow - FFileGridGrow);
      Width                := Width + (grow - FFileGridGrow);
      FFileGridGrow        := grow;
      end;

   if logger.IsDebugEnabled then
      begin
      logger.Debug('[NewContest] file grid: %d rows, columns need %d px, ' +
                   'grew %d -> group %d, form %d',
                   [grdFiles.RowCount - grdFiles.FixedRows, need, grow,
                    gbExisting.Width, Width]);
      end;
end;

{ ANYWHERE ELSE. The picker answers with a full path, which is why
  FBrowsedFile exists rather than trying to select something in a list that
  only holds one directory. }
procedure TfrmNewContest.btnBrowseClick(Sender: TObject);
begin
   if dlgOpen.Execute then
      begin
      FBrowsedFile := dlgOpen.FileName;
      FChoice      := nccOpenSelected;
      ModalResult  := mrOk;
      end;
end;

(* THE CONTESTS, BY THEIR DISPLAY NAMES, ACTIVE FIRST -- M9b, 2026-10-02;
  A SEARCH OVER A PLAIN LIST SINCE Q103, 2026-10-19.

  NY4I: "i would like the display name in the drop down", and then, of
  DXLog's and N1MM's grouped lists, "search". The ORDER, the inactive mark and
  the search rule are uContestChoices' (unit tested there); this builds that
  list once and shows the rows the search keeps.

  A PLAIN TListBox UNDER A TEdit, NOT A SELF-FILTERING DROP-DOWN. A combo that
  narrows its own Items while the operator types fights the control -- its
  drop-down, its autocomplete and its ItemIndex all assume the Items hold
  still. Two native controls, each doing what it was built for, need no
  owner-draw and no help.

  THE LIST IS NOT Sorted (.lfm), and must not be: a sorted list reorders its
  Items behind FShown's back, and row i would stop being FShown[i]. *)
procedure TfrmNewContest.FillContests;
var
   i: integer;
begin
   FreeAndNil(FChoices);
   (* ONE "now" for the whole list: TContestChoices reads UTCNow once. *)
   FChoices := TContestChoices.Create;

   (* A SCHEDULE THAT DOES NOT PARSE IS LISTED UNDATED, and said here once
      per build of the list -- a contest class's data error, not the
      operator's, so the log and never a dialog. *)
   for i := 0 to FChoices.Count - 1 do
      begin
      if FChoices.ScheduleError[i] <> '' then
         begin
         logger.Warn('[NewContest] %s: its schedule does not parse, so it is ' +
                     'listed undated: %s',
                     [ContestId(FChoices.Contest[i]), FChoices.ScheduleError[i]]);
         end;
      end;

   ShowMatchingContests;
end;

(* THE ROWS THE SEARCH KEEPS, and the selection carried across the refill.

  A CONTEST THAT IS STILL SHOWN STAYS CHOSEN. Narrowing "QSO" to "QSO P" must
  not clear the rows the operator has already filled in for the party they
  picked, so the contest is found again by its identity in the new rows --
  never by its old row number, which the refill has just changed.

  A CONTEST THE SEARCH HIDES IS UN-CHOSEN, and OnContestChanged hears it: OK
  disables (ContestChosen is False) and the previous contest's prompts are
  cleared. OK can never act on a contest the operator can no longer see.

  ONE MATCH IS NOT CHOSEN FOR THE OPERATOR. Choosing a contest puts up its
  prompts and clears the rows, and doing that because a search happened to
  narrow to one line -- possibly while the operator is still typing -- would
  be a choice they did not make. Down arrow or a click chooses it.

  ONE Assign, not one Add per row: Items proxies the widget. FFilling keeps a
  selection event raised mid-refill from reading a half-built list; the one
  notification goes out afterwards, and only if the contest changed. *)
procedure TfrmNewContest.ShowMatchingContests;
var
   was: TContestHandle;
   rows: TContestChoiceIndexes;
   captions: TStringList;
   keep, i: integer;
begin
   if FChoices = nil then
      begin
      Exit;
      end;

   was  := SelectedContest;
   rows := FChoices.Matching(UTF8Decode(edtContestFilter.Text),
                             chkShowInactive.Checked,
                             chkSoonestFirst.Checked);
   keep := -1;

   captions := TStringList.Create;
   try
      SetLength(FShown, Length(rows));
      for i := 0 to High(rows) do
         begin
         FShown[i] := FChoices.Contest[rows[i]];
         (* UTF-8, stated: the LCL's strings are UTF-8 AnsiStrings and a
            display name is the sponsor's, not necessarily ASCII. The date
            hint rides on every row, sorted by date or not (NY4I,
            2026-11-17); the identity is FShown, never this text. *)
         captions.Add(UTF8Encode(FChoices.DisplayText(rows[i], True)));
         if FShown[i] = was then
            begin
            keep := i;
            end;
         end;

      FFilling := True;
      try
         lstContests.Items.Assign(captions);
         lstContests.ItemIndex := keep;
      finally
         FFilling := False;
      end;
   finally
      captions.Free;
   end;

   NotifyContestIfChanged;
end;

(* THE ONE PLACE THAT DECIDES THE CHOICE CHANGED. Every route -- a click, an
  arrow key in the list, Down from the search box, a search that hides the
  chosen contest -- ends here, and OnContestChanged runs only when the contest
  is a different one. uNewContest's handler clears the rows, so running it for
  an unchanged contest would throw away what the operator typed. *)
procedure TfrmNewContest.NotifyContestIfChanged;
var
   current: TContestHandle;
begin
   current := SelectedContest;
   if current = FNotified then
      begin
      Exit;
      end;
   FNotified := current;
   if Assigned(OnContestChanged) then
      begin
      OnContestChanged;
      end;
end;

(* EVERY NAME IN FULL -- Q52, NY4I 2026-10-16: the friendly name in full,
  sized at run time.

  MEASURED, NOT TYPED. The widest caption the list can ever hold, in the
  list's own font, plus the list's frame, its text inset and a vertical
  scroll bar (GetSystemMetrics -- the LCL's, which answers on every widget
  set). A typed width is right for one font at one DPI in one language; this
  is right for the one in use.

  THE COLUMN ONLY GROWS. Its designed width in the .lfm is the floor; when a
  name needs more, the column and the form widen by the same amount, so the
  right-hand column keeps its width and nothing else moves. The minimum width
  grows with it, or a resize could squeeze the names out again.

  NO WIDER THAN THE SCREEN'S WORK AREA. Past that the column stops growing
  and the list scrolls sideways (ScrollWidth) rather than clipping a name.

  Measured from FChoices, ALL the captions, not the rows on show: the column
  is sized once, and a search must not make the dialog jump. *)
procedure TfrmNewContest.SizeContestList;
const
   (* The list's frame and the inset of its text from the frame, both sides
      together. Not measurable without a shown handle; generous rather than
      tight, because a pixel short clips the last letter. *)
   LIST_CHROME = 16;
var
   captions: TStringList;
   widest, need, grow, room, i: integer;
begin
   if FChoices = nil then
      begin
      Exit;
      end;

   captions := TStringList.Create;
   try
      (* WITH ITS DATE HINT, the longer of the two texts a row can show, so
         ticking "Upcoming contests first" never clips a name. *)
      for i := 0 to FChoices.Count - 1 do
         begin
         captions.Add(UTF8Encode(FChoices.DisplayText(i, True)));
         end;
      widest := WidestText(lstContests.Font, captions);
   finally
      captions.Free;
   end;

   lstContests.ScrollWidth := widest + LIST_CHROME;

   (* What the panel must be: the list's text, its chrome and scroll bar,
      plus whatever the panel keeps around the list (its BorderSpacing). *)
   need := widest + LIST_CHROME + GetSystemMetrics(SM_CXVSCROLL) +
           (pnlContestPick.Width - lstContests.Width);
   room := Screen.WorkAreaWidth - Width;
   grow := GrowWithinRoom(need - pnlContestPick.Width, room);

   if grow > 0 then
      begin
      pnlContestPick.Width  := pnlContestPick.Width + grow;
      Width                 := Width + grow;
      Constraints.MinWidth  := Constraints.MinWidth + grow;
      end;

   if logger.IsDebugEnabled then
      begin
      logger.Debug('[NewContest] contest list: widest name %d px, column needs %d, ' +
                   'grew %d -> column %d, form %d',
                   [widest, need, grow, pnlContestPick.Width, Width]);
      end;
end;

(* The six CATEGORY-* choices. Each list is the contest-INDEPENDENT set of legal
  values for that Cabrillo header, so it is filled once and never rebuilt.

  EACH ENDS IN A BLANK "no category" ITEM -- the enum's UNSET member, whose
  spelling is '' (NY4I, 2026-10-29: none of the CATEGORY-* fields is
  required). It comes from the loop below with no code of its own; LAST, so
  item 0 is still each contest's default. *)
procedure TfrmNewContest.FillCategories;
var
   a:  tCategoryAssisted;
   bd: tCategoryBand;
   m:  tCategoryMode;
   o:  tCategoryOperator;
   pw: tCategoryPower;
   tx: tCategoryTransmitter;
   i:  integer;
begin
   for a := Low(tCategoryAssisted) to High(tCategoryAssisted) do
      begin
      FRows[4].Choice.Items.Add(tCategoryAssistedSA[a]);
      end;
   for bd := Low(tCategoryBand) to High(tCategoryBand) do
      begin
      FRows[5].Choice.Items.Add(tCategoryBandSA[bd]);
      end;
   for m := Low(tCategoryMode) to High(tCategoryMode) do
      begin
      FRows[6].Choice.Items.Add(tCategoryModeSA[m]);
      end;
   for o := Low(tCategoryOperator) to High(tCategoryOperator) do
      begin
      FRows[7].Choice.Items.Add(tCategoryOperatorSA[o]);
      end;
   for pw := Low(tCategoryPower) to High(tCategoryPower) do
      begin
      FRows[8].Choice.Items.Add(tCategoryPowerSA[pw]);
      end;
   for tx := Low(tCategoryTransmitter) to High(tCategoryTransmitter) do
      begin
      FRows[9].Choice.Items.Add(tCategoryTransmitterSA[tx]);
      end;

   (* CB_SETCURSEL 0 on each: the first value is the default. This said a
     CATEGORY- header with no value is not legal; it is (NY4I, 2026-10-29),
     and the blank item at the END of each list offers it. The default is
     unchanged -- BUT FOR CATEGORY-MODE, which starts blank: no contest is
     chosen yet, and choosing one sets it from the contest
     (ChooseCategoryMode; NY4I, 2026-12-14). *)
   for i := FIRST_CHOICE_ROW to High(FRows) do
      begin
      if FRows[i].Choice.Items.Count > 0 then
         begin
         FRows[i].Choice.ItemIndex := 0;
         end;
      end;
   ChooseCategoryMode(tCategoryModeSA[cmUNSET]);
end;

(* THE CATEGORY-MODE ROW SHOWS aSpelling -- one of tCategoryModeSA, the
  list's own items. Called when a contest is chosen, with what the contest
  answers (TContestBase.DefaultCategoryMode); the operator may still pick
  any value. A spelling the list does not hold leaves nothing chosen, which
  reads as the blank item. Setting ItemIndex raises no OnChange. *)
procedure TfrmNewContest.ChooseCategoryMode(const aSpelling: string);
begin
   FRows[CATEGORY_MODE_ROW].Choice.ItemIndex :=
      FRows[CATEGORY_MODE_ROW].Choice.Items.IndexOf(aSpelling);
end;

{ HOW TALL THIS TEXT IS once wrapped into aWidth, in the button's own font.

  MEASURED WITH A TLabel RATHER THAN TEXT METRICS. The LCL already knows how it
  breaks a caption into lines; a hand-rolled word-wrap here would be a SECOND
  opinion, free to disagree with the one that actually paints -- and the failure
  mode of disagreeing is the clipped text this routine exists to prevent.
  Constraints.MaxWidth with AutoSize and WordWrap is the LCL's own idiom for
  "how tall is this, wrapped". The probe is never shown and never parented into
  the visible layout beyond the measurement.

  ShowAccelChar is left at its default because the caption carries one: the
  '&' in 'Alt+&A' is drawn as an underline, not as a character, and measuring
  it as a character would over-estimate by one glyph.

  THE PROBE MUST BE VISIBLE, and that is the whole trick. The LCL does not
  auto-size a control that is not visible -- AutoSize is skipped, Height keeps
  the default, and the measurement comes back as a SINGLE LINE no matter what
  the caption says. Measured on 2026-08-31: an invisible probe reported 17px
  for a caption that renders three lines, so the button never grew and the fix
  looked like it had done nothing at all.

  Nothing flashes on screen. The probe is created, measured and freed without
  the message loop turning, so it never gets the chance to paint.

  ORDER MATTERS TOO: WordWrap and the width constraint go on BEFORE AutoSize
  and the caption, so the first size it computes is already the wrapped one. }
function TfrmNewContest.WrappedTextHeight(const aText: TCaption;
                                          const aWidth: integer): integer;
var
   probe: TLabel;
begin
   probe := TLabel.Create(nil);
   try
      probe.Parent               := Self;
      probe.Font                 := btnLatest.Font;
      probe.WordWrap             := True;
      probe.Constraints.MaxWidth := aWidth;
      probe.Width                := aWidth;
      probe.AutoSize             := True;
      probe.Caption              := aText;
      probe.AdjustSize;
      Result                     := probe.Height;
   finally
      probe.Free;
   end;
end;

{ THE WIDEST LINE IN A CAPTION, IN PIXELS.

  A COMPANION TO WrappedTextHeight, AND THE HALF THAT WAS MISSING. That routine
  answers "how tall would this be IF IT WRAPPED", and the eliding loop below
  used its answer alone -- so a caption was shortened only when it was too TALL
  for the space, never when a single line was too WIDE for the button.

  ON WINDOWS THAT WAS ENOUGH, BECAUSE THE BUTTON REALLY DOES WRAP.
  TWin32WSButton adds BS_MULTILINE (win32wsstdctrls.pp:2152), so a long line
  becomes two and the height check catches it. GTK has no counterpart: a
  GtkButton's label does not wrap, so the line simply runs out of the button.
  NY4I, Linux Mint 2026-09-09, with a screenshot: "Notice how we overran the
  button with the text instead of wrapping."

  So the width is measured directly and the loop below tests both. A TBitmap
  canvas rather than the form's: it needs no handle and no parent, and it
  cannot be affected by whatever the form last painted with.

  LINE BY LINE, because the caption is deliberately two lines -- a label and a
  path -- and the width of the whole string is not a number that means
  anything. }
function TfrmNewContest.WidestLine(const aText: TCaption): integer;
var
   lines: TStringList;
begin
   lines := TStringList.Create;
   try
      lines.Text := aText;
      Result := WidestText(btnLatest.Font, lines);
   finally
      lines.Free;
   end;
end;

(* WidestText -- the widest of several strings in a font -- lived here until
  the Edit QSO layout became its third caller (2026-11-06); it is
  uLCLFormHelpers.WidestText now, one copy for every form. *)

{ THE FORM MAY NOT SHRINK PAST ITS LAST CATEGORY ROW.

  The nine rows are built in code, akTop-anchored, so they do NOT move when the
  form is resized -- gbNew simply clips them. Constraints.MinHeight in the .lfm
  was 460 against a designed 524, and the difference is almost exactly two rows:
  at the minimum size CATEGORY-POWER and CATEGORY-TRANSMITTER were both cut off
  with nothing to say so (NY4I, 2026-08-31).

  DERIVED, NOT TYPED, and that is the point. The obvious fix is to type a bigger
  number into the .lfm, which requires knowing whether a form's Height includes
  its caption and borders -- and being wrong there is off by exactly one row,
  which looks like a rounding error rather than a mistake. This asks the form
  what it currently has instead: SLACK is the unused space left inside
  pnlDetails (gbNew's right-hand column) below the last row, and the form may give up precisely that much and no more.

  Both terms are read at the same moment, so the frame size cancels and never
  has to be known. It is also self-maintaining: add a tenth row and the minimum
  grows on its own. }
procedure TfrmNewContest.ApplyMinimumSize;
var
   last : TControl;
   slack: integer;
begin
   last := FRows[High(FRows)].Choice;
   if last = nil then
      begin
      Exit;
      end;

   slack := pnlDetails.ClientHeight - (last.Top + last.Height);
   if slack > 0 then
      begin
      Constraints.MinHeight := Height - slack;
      end;
end;

(* The button's designed height, read ONCE from the .lfm -- the floor
  LayoutLatestButton never sizes below. Once, because that routine rewrites
  Height, and reading it again would measure its own output. *)
procedure TfrmNewContest.CaptureGeometry;
begin
   if FGeometry then
      begin
      Exit;
      end;
   FLatestHeight       := btnLatest.Height;
   FCommentPanelHeight := pnlComment.Height;
   FCommentLabelHeight := lblComment.Height;
   FDetailsChrome      := ClientHeight - pnlDetails.ClientHeight;
   FGeometry           := True;
end;

(* THE NOTICE IS AS TALL AS ITS TEXT WRAPS (issue 301).

  The .lfm gives the label 40 px, two lines at the default font, and centres
  the text in it. A longer notice -- Ontario's county, province and DX
  instruction is four lines in the 330 px column -- was centred over the
  label's edges, so its first line sat above the yellow box and was cut off.

  THE LABEL MEASURES ITSELF. It is WordWrap and anchored left and right, so
  its preferred height is its text wrapped at its own width
  (TCustomLabel.CalculatePreferredSize) -- the widget set's own wrapping, at
  the running font. That answer exists only once the panel has a handle; with
  none, or with no text, the designed height stands. The designed heights are
  the floor, so a short notice looks exactly as it did.

  THE ROWS BELOW MOVE WITH IT, by the same amount, from ROW_TOP: they are
  placed at fixed offsets under the panel (BuildRows), so a taller panel
  would otherwise cover the first of them. Computed from the designed values
  every time, so it is idempotent and a shorter notice moves them back.

  AND THE ROWS AFTER A PARK LIST (issue 398), which is several rows tall:
  the next row goes directly under it. One free row is kept there for the
  "My state" row issue 400 adds; any other free row nobody asked for is
  closed up, because the form grows for the list and has no height to waste.
  This stays the one routine that places the rows. *)
procedure TfrmNewContest.FitComment;
var
   w, h:   integer;
   labelH: integer;
   shift:  integer;
   rowTop: integer;
   i:      integer;
   gap:    integer;
begin
   CaptureGeometry;

   labelH := FCommentLabelHeight;
   if lblComment.Caption <> '' then
      begin
      (* A measurement taken before the handle existed answered 0 and may be
        cached; ask afresh. *)
      lblComment.InvalidatePreferredSize;
      ControlPreferredSize(lblComment, w, h);
      labelH := Max(FCommentLabelHeight, h);
      end;

   shift := labelH - FCommentLabelHeight;
   pnlComment.Height := FCommentPanelHeight + shift;

   (* The park list starts where the rows start, shown or not: hidden, it
     must not be left under a notice that has grown. The loop puts it on its
     own row when a contest asks for it. *)
   fraParks.Top := Scale96ToForm(ROW_TOP) + shift;

   for i := Low(FRows) to High(FRows) do
      begin
      (* ROW_TOP and ROW_HEIGHT are 96 DPI numbers; shift is measured. *)
      rowTop := Scale96ToForm(ROW_TOP + (i - 1) * ROW_HEIGHT) + shift;
      if Assigned(FRows[i].Caption) then
         begin
         FRows[i].Caption.Top := rowTop + Scale96ToForm(3);
         end;
      if Assigned(FRows[i].Field) then
         begin
         FRows[i].Field.Top := rowTop;
         end;
      if Assigned(FRows[i].Pick) then
         begin
         FRows[i].Pick.Top := rowTop;
         end;
      if Assigned(FRows[i].Choice) then
         begin
         FRows[i].Choice.Top := rowTop;
         end;

      if i = FSlotRow then
         begin
         (* In the list's slot: its own tops, and no row of the form's. Set
           down from the list by SLOT_ROW_INSET, about the room left under
           the box before "Add a park" (seen 2026-12-22: at 0 it sat 1-2 px
           under the list and 15 px above the search). *)
         FRows[i].Caption.Top := Scale96ToForm(SLOT_ROW_INSET + 3);
         FRows[i].Field.Top := Scale96ToForm(SLOT_ROW_INSET);
         FRows[i].Pick.Top := Scale96ToForm(SLOT_ROW_INSET);
         shift := shift - Scale96ToForm(ROW_HEIGHT);
         end
      else if i = FParksRow then
         begin
         gap := Scale96ToForm(4);
         fraParks.Top := rowTop;
         fraParks.Height := fraParks.HeightNeeded;
         shift := shift + fraParks.Height + gap - Scale96ToForm(ROW_HEIGHT);
         end
      else if (FParksRow > 0) and (i > FParksRow + 1) and
              (i < FIRST_CHOICE_ROW) and
              (not FRows[i].Caption.Visible) then
         begin
         shift := shift - Scale96ToForm(ROW_HEIGHT);
         end;
      end;

   i := High(FRows);
   FitFormToParks(FRows[i].Choice.Top + FRows[i].Choice.Height);
   PlaceAlertFrame;
end;

(* AROUND THE BOX OF THE ROW THE PROBLEM IS ABOUT, on whatever that box stands
  on: the form, or the park list's slot. *)
procedure TfrmNewContest.PlaceAlertFrame;
var
   box: TControl;
   room: integer;
begin
   box := nil;
   if FAlert and (FAlertRow >= Low(FRows)) and (FAlertRow < FIRST_CHOICE_ROW) then
      begin
      if FAlertRow = FParksRow then
         begin
         box := fraParks;
         end
      else if FPicking[FAlertRow] then
         begin
         box := FRows[FAlertRow].Pick;
         end
      else
         begin
         box := FRows[FAlertRow].Field;
         end;
      end;
   if (box = nil) or (not box.Visible) then
      begin
      shpAlertRow.Visible := False;
      Exit;
      end;

   room := Scale96ToForm(ALERT_FRAME_96);
   shpAlertRow.Parent := box.Parent;
   shpAlertRow.SetBounds(box.Left - room, box.Top - room,
                         box.Width + (2 * room), box.Height + (2 * room));
   shpAlertRow.Pen.Color   := DrawnAlertFill;
   shpAlertRow.Pen.Width   := room;
   shpAlertRow.Brush.Style := bsClear;
   shpAlertRow.Visible := True;
end;

(* THE FORM AS TALL AS THE ROWS UNDER A PARK LIST NEED, and its own height
  again without one. On a screen too short for that, the form's bottom is the
  screen's.

  aLastRowBottom is where the last row ends now, in pnlDetails. *)
procedure TfrmNewContest.FitFormToParks(aLastRowBottom: integer);
var
   grow, wanted, room: integer;
begin
   grow := 0;
   if FParksRow > 0 then
      begin
      wanted := aLastRowBottom + Scale96ToForm(8)
                - (ClientHeight - FParksGrow - FDetailsChrome);
      room   := Screen.WorkAreaHeight - (Height - FParksGrow)
                - Scale96ToForm(TITLE_BAR_96);
      (* Never less than it already is while the list is up: an operator who
        made the window taller keeps the height when the next park is added. *)
      grow   := Max(FParksGrow, GrowWithinRoom(wanted, room));

      end;

   if grow = FParksGrow then
      begin
      Exit;
      end;

   (* The minimum first when giving height back, as SizeFileGrid does. *)
   Constraints.MinHeight := Constraints.MinHeight + (grow - FParksGrow);
   Height     := Height + (grow - FParksGrow);
   FParksGrow := grow;
   if Showing then
      begin
      FitFormToWorkArea(Self);
      end;
end;

(* A park was added or removed: OK may have become legal, or stopped being. *)
procedure TfrmNewContest.ParksChanged(Sender: TObject);
begin
   if FParksRow > 0 then
      begin
      FieldChanged(Sender);
      end;
end;

function TfrmNewContest.ParkListShown: TfraParkList;
begin
   Result := nil;
   if FParksRow > 0 then
      begin
      Result := fraParks;
      end;
end;

procedure TfrmNewContest.ShowRowParks(aRow: integer);
begin
   if (aRow < Low(FRows)) or (aRow >= FIRST_CHOICE_ROW) then
      begin
      Exit;
      end;

   (* The list has its own heading, so the row's label goes with its box. *)
   FRows[aRow].Field.Visible   := False;
   FRows[aRow].Pick.Visible    := False;
   FRows[aRow].Caption.Visible := False;

   FParksRow := aRow;
   fraParks.Visible := True;
   FitComment;
   fraParks.SetParkList('');
   if Showing and (not FKeepFocus) then
      begin
      fraParks.FocusSearch;
      end;
end;

procedure TfrmNewContest.PutRowUnderParks(aRow: integer);
var
   slot: TPanel;
   model: TNewContestRow;
begin
   if (FParksRow = 0) or (FSlotRow <> 0) or
      (aRow < Low(FRows)) or (aRow >= FIRST_CHOICE_ROW) or (aRow = FParksRow) then
      begin
      Exit;
      end;

   (* THE COLUMNS OF A CATEGORY ROW, which never moves: the label's right
     edge and the box's left and right, measured from the list's left. *)
   slot  := fraParks.pnlRowSlot;
   model := FRows[FIRST_CHOICE_ROW];
   FSlotRow := aRow;

   FRows[aRow].Caption.Parent := slot;
   FRows[aRow].Caption.SetBounds(0, Scale96ToForm(SLOT_ROW_INSET + 3),
                                 Max(0, model.Caption.Left + model.Caption.Width - fraParks.Left),
                                 FRows[aRow].Caption.Height);
   FRows[aRow].Field.Parent := slot;
   FRows[aRow].Field.SetBounds(model.Choice.Left - fraParks.Left, Scale96ToForm(SLOT_ROW_INSET),
                               Min(model.Choice.Width,
                                   (* room for PlaceAlertFrame's right side *)
                                   fraParks.ClientWidth - (model.Choice.Left - fraParks.Left)
                                   - Scale96ToForm(ALERT_FRAME_96)),
                               FRows[aRow].Field.Height);
   FRows[aRow].Pick.Parent := slot;
   FRows[aRow].Pick.SetBounds(FRows[aRow].Field.Left, Scale96ToForm(SLOT_ROW_INSET),
                              FRows[aRow].Field.Width,
                              FRows[aRow].Pick.Height);
   SyncRowSlot;
end;

(* THE SLOT SHOWN, AS HIGH AS ITS ROW, WHILE THE ROW IS SHOWN, and hidden
  while it is not, so a park in one state leaves no gap under the list.
  Hidden, not 0 high: gtk2 gives a shown widget at least 1 pixel, and that
  pixel made the dialog one taller each time the list came back. Lays the
  dialog out again only when that changes. *)
procedure TfrmNewContest.SyncRowSlot;
var
   slot: TPanel;
   shown: boolean;
begin
   if FSlotRow = 0 then
      begin
      Exit;
      end;
   slot  := fraParks.pnlRowSlot;
   shown := FRows[FSlotRow].Caption.Visible;
   if slot.Visible <> shown then
      begin
      if shown then
         begin
         (* alTop places by Top: a hidden slot kept the Top it last had, which
           can be below "Add a park" once the list has changed height. *)
         slot.Top    := fraParks.pnlParks.Top + fraParks.pnlParks.Height;
         slot.Height := Scale96ToForm(ROW_HEIGHT);
         end;
      slot.Visible := shown;
      FitComment;
      end;
end;

(* THE ROW GOES BACK TO THE FORM, in a CATEGORY row's columns, when the list
  goes; FitComment gives it its top. *)
procedure TfrmNewContest.ReleaseSlotRow;
var
   model: TNewContestRow;
   row: integer;
begin
   if FSlotRow = 0 then
      begin
      Exit;
      end;
   row := FSlotRow;
   FSlotRow := 0;
   model := FRows[FIRST_CHOICE_ROW];
   FRows[row].Caption.Parent := pnlDetails;
   FRows[row].Caption.SetBounds(model.Caption.Left, model.Caption.Top,
                                model.Caption.Width, FRows[row].Caption.Height);
   FRows[row].Field.Parent := pnlDetails;
   FRows[row].Field.SetBounds(model.Choice.Left, model.Choice.Top,
                              model.Choice.Width, FRows[row].Field.Height);
   FRows[row].Pick.Parent := pnlDetails;
   FRows[row].Pick.SetBounds(model.Choice.Left, model.Choice.Top,
                             model.Choice.Width, FRows[row].Pick.Height);
   fraParks.pnlRowSlot.Visible := False;
end;

(* A button insets its text from its own edges; measure against the inside. *)
const
   LATEST_TEXT_INSET = 16;

(* DOES THIS CAPTION FIT THE ROOM LayoutLatestButton MEASURED? Too TALL or too
  WIDE are both a no: a Win32 button wraps, so a long line grows the height,
  but nothing wraps on GTK and the line runs out of the button instead. *)
function TfrmNewContest.LatestCaptionFits(const aCaption: string): boolean;
var
   (* UTF8Encode, the exact conversion: a caption is UTF-8, and assigning the
     UnicodeString straight in is a narrowing the build counts. *)
   caption: TCaption;
begin
   caption := UTF8Encode(aCaption);
   Result := (WrappedTextHeight(caption, FFitInner) + LATEST_TEXT_INSET <= FFitAvail) and
             (WidestLine(caption) <= FFitInner);
end;

(* THE WIDTH AND HEIGHT THE LATEST BUTTON MAY HAVE, from the GROUP it is
  aligned in and the .lfm's spacing -- never from the button's own bounds.
  The LCL aligns the children of a form that is not yet visible later, so
  before the first layout btnLatest.Width is still the designed 276 px however
  wide the group has grown; measuring the caption against that would cut it
  down to fit a button a third of its real width.

  The side space is the larger of the group's ChildSizing.LeftRightSpacing and
  the button's own BorderSpacing, and the gap between two aligned neighbours
  the larger of their facing spacings: that is how TWinControl.AlignControls
  combines them (AdjustBorderSpace takes the maximum). *)
function TfrmNewContest.LatestRoomWidth: integer;
begin
   Result := gbExisting.ClientWidth
             - Max(gbExisting.ChildSizing.LeftRightSpacing,
                   btnLatest.BorderSpacing.GetSideSpace(akLeft))
             - Max(gbExisting.ChildSizing.LeftRightSpacing,
                   btnLatest.BorderSpacing.GetSideSpace(akRight));
end;

(* The tallest the button may grow and still leave the file list aMinList
  pixels: the group's client height less every other thing stacked in it. *)
function TfrmNewContest.LatestRoomHeight(aMinList: integer): integer;
begin
   Result := gbExisting.ClientHeight
             - btnLatest.BorderSpacing.GetSideSpace(akBottom)
             - Max(btnLatest.BorderSpacing.GetSideSpace(akTop),
                   btnBrowse.BorderSpacing.GetSideSpace(akBottom))
             - btnBrowse.Height
             - Max(btnBrowse.BorderSpacing.GetSideSpace(akTop),
                   grdFiles.BorderSpacing.GetSideSpace(akBottom))
             - grdFiles.BorderSpacing.GetSideSpace(akTop)
             - aMinList;
end;

(* SIZE THE BUTTON TO ITS TEXT; the file list gives up the difference.

  The caption is up to three lines -- the label, the contest and its year, and
  the call and file name (uLatestContest) -- or, when the log cannot describe
  itself, the label and the full path as it always was. It was a fixed 44px in
  the .lfm, which fits exactly two rendered lines, so a path that wrapped to a
  third was silently clipped (NY4I, 2026-08-31: a path ending in
  \2026 wwdigi ny4i\wwdigi.cfg lost its last line).

  GROWS UPWARD, because the button is aligned to the bottom of the group box
  (alBottom) and the operator's eye is on it there. Only its Height is
  written: the LCL moves Browse (alBottom) up by the same amount and the list
  (alClient) absorbs it.

  THE LIST HAS A FLOOR. Growth is capped so the file list keeps MIN_LIST pixels
  -- an unbounded caption would otherwise consume the very list this dialog
  exists to show. When the cap bites, uLatestContest.FitLatestCaption decides
  what to give up: the file line first (from its middle), then the file line
  altogether, and only then the end of the contest name -- never its year, and
  never the label.

  IDEMPOTENT: every value is derived from the captured design height, the
  group's size and the caption composed afresh from FLatest, never from the
  button's present Height or caption. With no latest file there is nothing to
  do: the button is hidden (ShowLatest), and a hidden alBottom control takes
  no room. *)
procedure TfrmNewContest.LayoutLatestButton;
const
   MIN_LIST   = 120;
var
   (* TCaption, NOT string. In this unit `string` is UnicodeString while an LCL
     caption is TCaption, so a plain string local converts on every read and
     every write. Hold the caption in the type the control uses. *)
   text: TCaption;
   avail, needed, capHeight: integer;
   inner, widest: integer;
begin
   (* INITIALISED, because the debug line at the bottom reads both whatever
     branch ran, and the "no latest file" branch sets neither. NY4I's log
     carried `needed=1587725264` -- a stack value formatted as a measurement,
     which is worse than no figure at all: it looks like an answer. *)
   needed := 0;
   avail  := 0;
   widest := 0;
   inner  := 0;

   CaptureGeometry;

   if btnLatest.Visible and
      (FLatest <> nil) then
      begin
      avail := LatestRoomHeight(MIN_LIST);
      inner := LatestRoomWidth - LATEST_TEXT_INSET;

      (* COMPOSED AND CUT DOWN TO FIT in one place -- see uLatestContest for
        the order things are given up in. *)
      FFitAvail := avail;
      FFitInner := inner;
      text      := UTF8Encode(FitLatestCaption(FLatestLabel, FLatest, LatestCaptionFits));
      needed    := WrappedTextHeight(text, inner) + LATEST_TEXT_INSET;
      widest    := WidestLine(text);
      if logger.IsDebugEnabled then
         begin
         logger.Debug('[NewContest] measured "%s" at width %d: %d px',
                      [StringReplace(text, #13#10, ' | ', [rfReplaceAll]),
                       inner, needed]);
         end;

      if text <> btnLatest.Caption then
         begin
         btnLatest.Caption := text;
         end;

      capHeight := needed;
      if capHeight < FLatestHeight then
         begin
         capHeight := FLatestHeight;
         end;
      if capHeight > avail then
         begin
         capHeight := avail;
         end;

      btnLatest.Height := capHeight;
      end;

   if logger.IsDebugEnabled then
      begin
      logger.Debug('[NewContest] latest button: client=%dx%d visible=%d needed=%d ' +
                   'avail=%d widest=%d inner=%d -> Height=%d',
                   [gbExisting.ClientWidth, gbExisting.ClientHeight,
                    Ord(btnLatest.Visible), needed, avail,
                    widest, inner, btnLatest.Height]);
      end;
end;

(* COCOA ONLY LEARNS A CAPTION IS MULTI-LINE WHEN IT ARRIVES THROUGH SetText.

  TCocoaWSButton.SetText switches an NSButton to NSRegularSquareBezelStyle when
  the text contains a line ending; TCocoaWSButtonUtil.allocButton, which is the
  path a caption takes when it was assigned BEFORE the handle existed, does not.
  A rounded NSButton is a fixed-height single-line control, so a second line --
  which here is the whole point, it is the file name -- is simply not drawn.

  And ShowLatest runs from PrepareForm, which is before ShowModal, so this form
  has no handle yet and every caption it sets takes exactly that path.  Nor can
  it be fixed by assigning the same text again later: TControl.RealSetText exits
  when the value has not changed, so the widget set would never hear about it.

  Hence the empty assignment.  It runs from HandleShow, before the first paint,
  and on Win32 and GTK it is two cheap SetText calls that change nothing. *)
procedure TfrmNewContest.ReassertLatestCaption;
var
   want: TCaption;
begin
   if not btnLatest.HandleAllocated then
      begin
      Exit;
      end;

   want := btnLatest.Caption;
   if want = '' then
      begin
      Exit;
      end;

   btnLatest.Caption := '';
   btnLatest.Caption := want;
end;

procedure TfrmNewContest.ShowLatest(const aLabel: string; aLatest: TLatestContest);
begin
   if aLatest <> FLatest then
      begin
      FreeAndNil(FLatest);
      FLatest := aLatest;
      end;
   FLatestLabel := aLabel;

   (* THE FULL PATH IS ALWAYS THE HINT -- whatever the caption had to give up,
     and whether or not it gave anything up. *)
   if FLatest <> nil then
      begin
      btnLatest.Hint     := UTF8Encode(FLatest.FileName);
      btnLatest.ShowHint := True;
      (* The caption is LayoutLatestButton's to write: it alone has measured
        the room.

        BELOW BROWSE BEFORE IT IS SHOWN. Two alBottom controls are stacked by
        their CURRENT bottoms (TWinControl.CreateControlAlignList: the lower
        one goes nearest the edge), and a hidden button is not aligned, so it
        keeps the Top it had while Browse moved down into its place. Shown
        again from there, it would sort ABOVE Browse. The .lfm order is
        right the first time; this keeps it right after a hide. *)
      if not btnLatest.Visible then
         begin
         btnLatest.Top := btnBrowse.Top + btnBrowse.Height;
         end;
      btnLatest.Visible  := True;
      end
   else
      begin
      btnLatest.Hint     := '';
      btnLatest.ShowHint := False;
      btnLatest.Caption  := '';
      btnLatest.Visible  := False;
      end;
   LayoutLatestButton;
end;

(* THE FULL PATH, whichever way it was chosen: Browse answers with one already,
  and a grid row's path is the one FillFileGrid recorded for it. The caller
  has nothing to prepend, which is what StartContestFromListbox got wrong when it
  expanded a name with GetFullPathNameA against the process's current directory. *)
function TfrmNewContest.SelectedFile: string;
begin
   Result := FBrowsedFile;
   if Result <> '' then
      begin
      Exit;
      end;
   Result := FileOnRow(grdFiles.Row);
end;

function TfrmNewContest.FileOnRow(aRow: integer): string;
var
   i: integer;
begin
   Result := '';
   i := aRow - grdFiles.FixedRows;
   if (i >= 0) and
      (i <= High(FFiles)) then
      begin
      Result := FFiles[i];
      end;
end;

function TfrmNewContest.MyCall: string;
begin
   Result := Trim(edtMyCall.Text);
end;

(* THE CHOSEN CONTEST, from the row's typed identity -- M9b, a list row since
  Q103. NoContest when none is chosen, which no row holds.

  AN INACTIVE ROW IS NOT A CHOICE -- Q59, NY4I 2026-10-19. Listed when "Show
  inactive contests" is ticked, it can still be selected like any row (a
  TListBox has no per-row enable, and fighting the selection from inside its
  own change event is not the native way), but it is not a contest a NEW
  contest can be: SelectedContest answers NoContest for it, so ContestChosen
  is False, OK stays disabled and no prompts are shown. Every route that asks
  "which contest" -- uNewContest, ContestName, NotifyContestIfChanged, the
  refill that keeps a choice -- comes through here, so this is the one place
  the rule needs to live. *)
function TfrmNewContest.SelectedContest: TContestHandle;
var
   i: integer;
begin
   Result := NoContest;
   i := lstContests.ItemIndex;
   if (i >= 0) and (i <= High(FShown)) then
      begin
      if ContestCanStartNew(FShown[i]) then
         begin
         Result := FShown[i];
         end;
      end;
end;

(* THE CONTEST'S TOKEN -- the spelling the CONTEST command and the log's file
  name have always carried, NOT the caption: the line shows the display name
  since M9b, and what is written must not move with it. '' when none is
  chosen, as the empty combo text was. *)
function TfrmNewContest.ContestName: string;
begin
   Result := '';
   if ContestChosen then
      begin
      Result := ContestId(SelectedContest);
      end;
end;

(* A ROW IS SELECTED, asked through the identity it carries -- so a search
  that hides the chosen contest (ShowMatchingContests clears the row) is "no
  contest" here too, and OK cannot go ahead with one the operator cannot see. *)
function TfrmNewContest.ContestChosen: boolean;
begin
   Result := SelectedContest <> NoContest;
end;

function TfrmNewContest.IAmIn: boolean;
begin
   Result := chkIAmIn.Checked;
end;

procedure TfrmNewContest.ResetIAmIn;
begin
   chkIAmIn.Checked := False;
   chkIAmIn.Visible := False;
end;

{ The label beside a row IS the .cfg command name SaveNewContest writes, which
  is why it is read back here rather than kept in a parallel array. }
function TfrmNewContest.RowTop(aRow: integer): integer;
begin
   Result := 0;
   if (aRow >= Low(FRows)) and (aRow <= High(FRows)) then
      begin
      Result := FRows[aRow].Caption.Top;
      (* In pnlDetails' terms, wherever the row stands. *)
      if aRow = FSlotRow then
         begin
         Result := Result + fraParks.Top + fraParks.pnlRowSlot.Top;
         end;
      end;
end;

function TfrmNewContest.RowCaption(aRow: integer): string;
begin
   Result := '';
   if (aRow >= Low(FRows)) and (aRow <= High(FRows)) then
      begin
      Result := FRows[aRow].Caption.Caption;
      end;
end;

{ THE CAPTION ONLY, without showing the row.

  The six CATEGORY-* rows are permanent and permanently labelled; rows 1..3
  are labelled as a contest asks for them, by EnableRow. Built empty and
  never labelled, the categories shipped as six unexplained drop-downs --
  visible in NY4I's screenshot, 2026-08-28. }
procedure TfrmNewContest.SetRowLabel(aRow: integer; const aCaption: string);
begin
   if (aRow >= Low(FRows)) and (aRow <= High(FRows)) then
      begin
      FRows[aRow].Caption.Caption := aCaption;
      FRows[aRow].Caption.Visible := True;
      end;
end;

procedure TfrmNewContest.SetMyCall(const aCall: string);
begin
   edtMyCall.Text := aCall;
end;

procedure TfrmNewContest.EnableOK(const aEnabled: boolean);
begin
   btnOK.Enabled := aEnabled;
end;

procedure TfrmNewContest.SetComment(const aText: string);
begin
   ShowComment(aText, False, 0);
end;

procedure TfrmNewContest.SetCaution(const aText: string);
begin
   ShowComment(aText, False, 0, True);
end;

procedure TfrmNewContest.SetProblem(const aText: string; aRow: integer);
begin
   ShowComment(aText, True, aRow);
end;

function TfrmNewContest.ProblemRow: integer;
begin
   Result := 0;
   if FAlert then
      begin
      Result := FAlertRow;
      end;
end;

(* THE COLOR IS READ EACH TIME, from the operator's settings as they are now:
  the first New Contest of a start runs before they are loaded, and shows the
  default. The text is WHITE where white reads at all on it, else black: on the
  default red black measures the higher contrast and NY4I could not read it. *)
procedure TfrmNewContest.ShowComment(const aText: string; aAlert: boolean; aRow: integer;
                                     aCaution: boolean);
const
   (* WCAG's least contrast for bold or large text. *)
   MIN_BOLD_CONTRAST = 3.0;
begin
   FAlert    := aAlert;
   FAlertRow := aRow;
   lblComment.Caption := aText;

   if FAlert then
      begin
      pnlComment.Color      := DrawnAlertFill;
      lblComment.Font.Color := clWhite;
      if ContrastRatio(ColorToRGB(pnlComment.Color), RGB_WHITE) < MIN_BOLD_CONTRAST then
         begin
         lblComment.Font.Color := clBlack;
         end;
      lblComment.Font.Style := [fsBold];
      end
   else
      begin
      pnlComment.Color      := clInfoBk;
      lblComment.Font.Color := clDefault;
      lblComment.Font.Style := [];
      end;
   lblAlert.Font.Color  := lblComment.Font.Color;
   lblAlert.Font.Height := -2 * TextHeightInFont(lblComment.Font, 'W');
   (* The sign takes its room at the left, the text has the rest. *)
   lblAlert.Visible := FAlert or aCaution;
   FitComment;
end;

{ Forget what the PREVIOUS contest asked for.

  ROWS 1..3 ONLY.  This used to blank `FRows[i].Caption.Caption` for every row,
  including the six CATEGORY-* rows -- which are labelled exactly ONCE, by
  uNewContest's setup loop, and are supposed to stay labelled.  Selecting a
  contest calls ClearFields, so the moment an operator picked a contest that
  asks a question the six drop-downs lost their captions and stood there
  unexplained (NY4I, screenshot, 2026-09-01).

  THAT IS THE SECOND TIME THIS EXACT SYMPTOM HAS SHIPPED.  The first was the
  categories never being labelled at all (NY4I, 2026-08-28), fixed by adding
  SetRowLabel -- whose own comment says "the six CATEGORY-* rows are permanent
  and permanently labelled".  ClearRows was three lines away and quietly
  contradicted it.  A permanent label and a routine that clears everything are
  a contradiction that no compiler and no lint can see; the loop now says which
  rows it owns. }
procedure TfrmNewContest.ClearRows;
var
   i: integer;
begin
   for i := Low(FRows) to FIRST_CHOICE_ROW - 1 do
      begin
      if Assigned(FRows[i].Field) then
         begin
         FRows[i].Field.Text      := '';
         FRows[i].Field.Visible   := False;
         end;
      if Assigned(FRows[i].Pick) then
         begin
         FRows[i].Pick.Items.Clear;
         FRows[i].Pick.Visible := False;
         end;
      FPicking[i] := False;
      FPickValues[i] := nil;
      FRows[i].Caption.Caption := '';
      FRows[i].Caption.Visible := False;
      end;
   ReleaseSlotRow;
   if FParksRow > 0 then
      begin
      FParksRow := 0;            (* first: Clear must raise nothing for it *)
      fraParks.Visible := False;
      fraParks.Clear;
      end;
   SetComment('');
end;

procedure TfrmNewContest.EnableRow(aRow: integer; const aCaption: string);
begin
   if (aRow < Low(FRows)) or (aRow > High(FRows)) then
      begin
      Exit;
      end;
   FRows[aRow].Caption.Caption := aCaption;
   FRows[aRow].Caption.Visible := True;
   if aRow = FSlotRow then
      begin
      SyncRowSlot;
      end;
   if Assigned(FRows[aRow].Field) then
      begin
      FRows[aRow].Field.Visible := True;
      (* Showing first -- see ShowRowPick. *)
      if Showing and (not FKeepFocus) and FRows[aRow].Field.CanFocus then
         begin
         FRows[aRow].Field.SetFocus;
         end;
      end;
end;

function TfrmNewContest.RowText(aRow: integer): string;
begin
   Result := '';
   if (aRow >= Low(FRows)) and (aRow <= High(FRows)) then
      begin
      (* A ROW SHOWING ITS LIST ANSWERS THE CHOSEN ITEM'S VALUE, never the
         item's text -- that may be 'KEY - Name'. Nothing chosen is ''. *)
      if aRow = FParksRow then
         begin
         Result := fraParks.ParkList;
         end
      else if FPicking[aRow] then
         begin
         if (FRows[aRow].Pick.ItemIndex >= 0) and
            (FRows[aRow].Pick.ItemIndex <= High(FPickValues[aRow])) then
            begin
            Result := FPickValues[aRow][FRows[aRow].Pick.ItemIndex];
            end;
         end
      else if Assigned(FRows[aRow].Field) then
         begin
         Result := FRows[aRow].Field.Text;
         end
      else if Assigned(FRows[aRow].Choice) then
         begin
         Result := FRows[aRow].Choice.Text;
         end;
      end;
end;

procedure TfrmNewContest.ShowIAmIn(const aText: string);
begin
   chkIAmIn.Caption := aText;
   chkIAmIn.Visible := aText <> '';
end;

(* A FREE ROW AS A LIST, OR BACK AS A BOX -- issue 217. Only rows 1..3 have
   both; a CATEGORY row is always its own list and is left alone. Each
   switch starts empty, so a county chosen inside is never sent as an
   outside entry, nor an outside entry as a county. *)
function TfrmNewContest.RowIsPick(aRow: integer): boolean;
begin
   Result := (aRow >= Low(FRows)) and (aRow <= High(FRows)) and FPicking[aRow];
end;

procedure TfrmNewContest.ShowRowPick(aRow: integer; const aCaption: string;
                                     aDisplays, aValues: TStrings);
var
   i: integer;
begin
   if (aRow < Low(FRows)) or (aRow >= FIRST_CHOICE_ROW) then
      begin
      Exit;
      end;

   SetLength(FPickValues[aRow], aValues.Count);
   for i := 0 to aValues.Count - 1 do
      begin
      FPickValues[aRow][i] := aValues[i];
      end;
   FPicking[aRow] := True;

   FRows[aRow].Field.Text := '';
   FRows[aRow].Field.Visible := False;
   FRows[aRow].Pick.Items.Assign(aDisplays);
   FRows[aRow].Pick.ItemIndex := -1;
   FRows[aRow].Pick.Visible := True;
   (* UTF8Encode: the LCL's strings are UTF-8, and the label is translated. *)
   FRows[aRow].Caption.Caption := UTF8Encode(aCaption);
   FRows[aRow].Caption.Visible := True;
   if aRow = FSlotRow then
      begin
      SyncRowSlot;
      end;
   (* SHOWING FIRST: a form that is not on screen cannot take focus, and
      the LCL raises rather than ignoring it. *)
   if Showing and (not FKeepFocus) and FRows[aRow].Pick.CanFocus then
      begin
      FRows[aRow].Pick.SetFocus;
      end;
end;

procedure TfrmNewContest.ShowRowEntry(aRow: integer; const aCaption: string);
begin
   if (aRow < Low(FRows)) or (aRow >= FIRST_CHOICE_ROW) then
      begin
      Exit;
      end;

   FPicking[aRow] := False;
   FPickValues[aRow] := nil;
   FRows[aRow].Pick.Items.Clear;
   FRows[aRow].Pick.Visible := False;
   FRows[aRow].Field.Text := '';
   FRows[aRow].Field.Visible := True;
   FRows[aRow].Caption.Caption := UTF8Encode(aCaption);
   FRows[aRow].Caption.Visible := True;
   if aRow = FSlotRow then
      begin
      SyncRowSlot;
      end;
   if Showing and (not FKeepFocus) and FRows[aRow].Field.CanFocus then
      begin
      FRows[aRow].Field.SetFocus;
      end;
end;

procedure TfrmNewContest.HideRow(aRow: integer);
begin
   if (aRow < Low(FRows)) or (aRow >= FIRST_CHOICE_ROW) then
      begin
      Exit;
      end;
   ShowRowEntry(aRow, '');
   FRows[aRow].Field.Visible := False;
   FRows[aRow].Caption.Visible := False;
   if aRow = FSlotRow then
      begin
      SyncRowSlot;
      end;
end;

procedure TfrmNewContest.SetRowText(aRow: integer; const aText: string);
begin
   if (aRow < Low(FRows)) or (aRow >= FIRST_CHOICE_ROW) or FPicking[aRow] then
      begin
      Exit;
      end;
   if aRow = FParksRow then
      begin
      fraParks.SetParkList(aText);
      Exit;
      end;
   FRows[aRow].Field.Text := UTF8Encode(aText);
   (* Through the box's OWN event -- see PickRowValue. *)
   if Assigned(FRows[aRow].Field.OnChange) then
      begin
      FRows[aRow].Field.OnChange(FRows[aRow].Field);
      end;
end;

function TfrmNewContest.PickRowValue(aRow: integer; const aValue: string): boolean;
var
   i: integer;
begin
   Result := False;
   if not RowIsPick(aRow) then
      begin
      Exit;
      end;

   for i := 0 to High(FPickValues[aRow]) do
      begin
      if FPickValues[aRow][i] = aValue then
         begin
         FRows[aRow].Pick.ItemIndex := i;
         (* Through the list's OWN event, as a click raises it, so a list
            that lost its OnChange wiring fails here too. *)
         if Assigned(FRows[aRow].Pick.OnChange) then
            begin
            FRows[aRow].Pick.OnChange(FRows[aRow].Pick);
            end;
         Result := True;
         Exit;
         end;
      end;
end;

(* A DOUBLE-CLICK ON A LOG'S ROW OPENS IT.

  ONLY ON THE SELECTED ROW. The grid raises OnDblClick wherever the mouse is
  -- on the header, or below the last row -- and its selection does not move
  there, so a double-click on a column header would otherwise open whichever
  log happened to be selected. The first click of a double-click on a row has
  already selected it, so "the row under the mouse is the selected row" is
  exactly "the operator double-clicked a log". *)
procedure TfrmNewContest.grdFilesDblClick(Sender: TObject);
var
   cell: TPoint;
begin
   cell := grdFiles.MouseToCell(grdFiles.ScreenToClient(Mouse.CursorPos));
   if cell.Y <> grdFiles.Row then
      begin
      Exit;
      end;
   OpenSelectedRow;
end;

(* ENTER IN THE GRID OPENS THE SELECTED LOG -- NY4I, 2026-10-19. Before this,
  Enter in the file list pressed OK, the form's Default button, which CREATES
  a new contest: the opposite of what the operator was pointing at.

  CONSUMING THE KEY IS WHAT KEEPS OK FROM FIRING TOO. The LCL presses the
  Default button from the key UP (TApplication.ControlKeyUp -> DoReturnKey),
  and only for a key whose DOWN reached TApplication.ControlKeyDown unhandled
  -- that is what records it. OnKeyDown runs before that; Key := 0 stops it
  there (TWinControl.DoKeyDownBeforeInterface), so nothing is recorded and the
  key up does nothing.

  Only a plain Enter on a real row. With no log listed -- the grid holds only
  its header -- the key is left alone and Enter presses OK as it does
  everywhere else in the dialog. *)
procedure TfrmNewContest.grdFilesKeyDown(Sender: TObject; var Key: Word;
                                         Shift: TShiftState);
begin
   if (Key <> VK_RETURN) or
      (Shift <> []) then
      begin
      Exit;
      end;
   if OpenSelectedRow then
      begin
      Key := 0;
      end;
end;

(* THE ONE WAY A GRID ROW IS OPENED, by double-click or by Enter. False, and
  nothing chosen, when the selected row is no file -- the header, or a grid
  with no logs in it. *)
function TfrmNewContest.OpenSelectedRow: boolean;
begin
   Result := FileOnRow(grdFiles.Row) <> '';
   if Result then
      begin
      FBrowsedFile := '';
      FChoice      := nccOpenSelected;
      ModalResult  := mrOk;
      end;
end;

(* THE FULL PATH IS THE HINT of every row's cells -- the File column shows the
  name only. The header has none. *)
procedure TfrmNewContest.grdFilesGetCellHint(Sender: TObject; ACol, ARow: Integer;
                                             var HintText: AnsiString);
begin
   HintText := UTF8Encode(FileOnRow(ARow));
end;

(* THE QSO COUNT RIGHT-ALIGNED, header and all, as a column of numbers reads.
  The grid's own drawing, told the alignment through its colour-and-style
  hook; nothing else about the cell changes. *)
procedure TfrmNewContest.grdFilesPrepareCanvas(Sender: TObject; aCol, aRow: Integer;
                                               aState: TGridDrawState);
var
   style: TTextStyle;
begin
   if aCol <> COL_QSOS then
      begin
      Exit;
      end;
   style := grdFiles.Canvas.TextStyle;
   style.Alignment := taRightJustify;
   grdFiles.Canvas.TextStyle := style;
end;

{ Every edit that can invalidate the OK button routes here; uNewContest owns
  the rule (BeginNewContest) because it knows what a good callsign is. }
procedure TfrmNewContest.FieldChanged(Sender: TObject);
begin
   if Assigned(OnFieldsChanged) then
      begin
      OnFieldsChanged;
      end;
end;

procedure TfrmNewContest.btnLatestClick(Sender: TObject);
begin
   FChoice := nccLatest;
   ModalResult := mrOk;
end;

procedure TfrmNewContest.btnOKClick(Sender: TObject);
begin
   (* A PARK TYPED AND NOT ADDED is added now, so it is not dropped without a
     word. When it cannot be, the list says why and the dialog stays. *)
   if (FParksRow > 0) and (not fraParks.CommitTyped) then
      begin
      Exit;
      end;
   (* That park may be in several states, and which one is now asked. *)
   if not btnOK.Enabled then
      begin
      Exit;
      end;
   FChoice := nccCreate;
   ModalResult := mrOk;
end;

(* The search text changed: show the rows it keeps. *)
procedure TfrmNewContest.edtContestFilterChange(Sender: TObject);
begin
   ShowMatchingContests;
end;

(* DOWN ARROW LEAVES THE SEARCH BOX FOR THE LIST, as it does in every
  search-over-a-list the operator has used. With no row chosen it chooses the
  first, so one key both moves and selects; with one chosen it only moves
  focus, and the next Down is the list's own.

  ENTER NEEDS NOTHING HERE: OK is the form's Default button, so Enter in the
  search box or in the list presses OK whenever OK is enabled -- exactly what
  Enter did in the drop-down this replaces. *)
procedure TfrmNewContest.edtContestFilterKeyDown(Sender: TObject; var Key: Word;
                                                 Shift: TShiftState);
begin
   if (Key <> VK_DOWN) or (lstContests.Items.Count = 0) then
      begin
      Exit;
      end;

   if lstContests.ItemIndex < 0 then
      begin
      lstContests.ItemIndex := 0;
      NotifyContestIfChanged;
      end;
   (* CanSetFocus, NOT CanFocus: CanFocus answers for the control alone and
      is True inside a form that is not showing, where SetFocus then raises.
      CanSetFocus walks up to the form. *)
   if lstContests.CanSetFocus then
      begin
      lstContests.SetFocus;
      end;
   Key := 0;
end;

(* A ROW WAS CHOSEN -- by click or by key. What cboContestChange drove before
  Q103, through the same OnContestChanged, now via the one rule that decides
  whether the contest really changed. *)
procedure TfrmNewContest.lstContestsSelectionChange(Sender: TObject; User: boolean);
begin
   if FFilling then
      begin
      Exit;
      end;
   NotifyContestIfChanged;
end;

(* "SHOW INACTIVE CONTESTS" CHANGED -- Q59: list them, or stop listing them,
  under the same search. The refill does the rest: un-ticking while an
  inactive row is selected drops that row, so the selection clears with it;
  an active contest that was chosen stays chosen, found by its identity. *)
procedure TfrmNewContest.chkShowInactiveChange(Sender: TObject);
begin
   ShowMatchingContests;
end;

(* "UPCOMING CONTESTS FIRST" CHANGED -- NY4I 2026-11-16. The same refill in
  the other order, so the chosen contest stays chosen, found again by its
  identity, wherever it now sits; and the choice is remembered for the next
  opening (GSoonestFirst). *)
procedure TfrmNewContest.chkSoonestFirstChange(Sender: TObject);
begin
   GSoonestFirst := chkSoonestFirst.Checked;
   ShowMatchingContests;
end;

procedure TfrmNewContest.chkIAmInChange(Sender: TObject);
begin
   if Assigned(OnIAmInChanged) then
      begin
      OnIAmInChanged;
      end;
end;

end.
