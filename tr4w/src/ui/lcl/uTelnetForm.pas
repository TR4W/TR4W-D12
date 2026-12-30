{
 Copyright Thomas M. Schaefer, NY4I (c) 2026.

 This file is part of TR4W  (SRC)

 TR4W is free software: you can redistribute it and/or
 modify it under the terms of the GNU General Public License as
 published by the Free Software Foundation, either version 2 of the
 License, or (at your option) any later version.

 TR4W is distributed in the hope that it will be useful,
 but WITHOUT ANY WARRANTY; without even the implied warranty of
 MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 GNU General Public License for more details.

 You should have received a copy of the GNU General
     Public License along with TR4W in  GPL_License.TXT.
If not, ref:
http://www.gnu.org/licenses/gpl-3.0.txt
 }

{ THE DX CLUSTER (TELNET) WINDOW, as an LCL form.

  The LAST BUT ONE tw_ window to convert; only MMTTY is still a Win32 dialog.

  WHY IT WENT LAST, and it was not arbitrary.  This window used to be part of
  the TRANSPORT: the cluster reader thread PostMessage'd WM_TELNET_MSG to its
  HWND, so "a line arrived" could not happen without a window to receive it.
  That was untangled first (cluster events go through Application.QueueAsyncCall
  now), and only then could the window become a form.  The same knot held up the
  Network window until uNet moved to Indy.

  THIS UNIT OWNS THE VIEW AND NOTHING ELSE.  What a line MEANS -- whether it is
  a spot, a dupe, a multiplier, an alert -- is uTelnet's business, and arrives
  here as a TelnetStringType that this unit only ever turns into a colour.
  Nothing here parses, connects or sends; the buttons call back out.

  THE CALLBACKS ARE ASSIGNED, NOT CALLED DIRECTLY, for the usual reason: this
  form is referenced from uTelnet's implementation, so a direct call back into
  uTelnet from here would need uTelnet in this unit's INTERFACE and that is the
  cycle Pascal will not have.  uTelnet fills them in at initialization.  Same
  shape as uStationsForm/uBandMapView.

  ONE REAL DEPENDENCY IS KEPT: TelnetStringType itself, from uTelnet's
  interface.  That is a plain enum with no code behind it, and passing an
  integer instead would only move the type check out of the compiler and into a
  comment. }
unit uTelnetForm;

{$I ..\..\tr4w.inc}

interface

uses
   Classes, SysUtils, LCLType, Forms, Controls, StdCtrls, ExtCtrls, Menus,
   Buttons, ImgList, Graphics,
   LResources,   { LazarusResources -- the toolbar glyphs, compiled in by lazres }
   uTelnet;   { TelnetStringType -- see the unit header }

type
   (* WHAT KIND OF LINE A CONSOLE ROW IS -- sent, received, a dupe, a mult, an
     error, an alert -- which is what colours it.

     The kind rode in Items.Objects[] as TObject(PtrUInt(Ord(kind))), an
     integer dressed as an object (pointer audit P9, item 5.3). Objects[] now
     holds a real object of this class. There are only seven kinds and a kind
     never changes, so the form makes ONE of each (FLineKinds) and every line
     of that kind points at it: no object per line, nothing to free when a
     line is trimmed or cleared, and nothing beside the list box to keep in
     step with it. *)
   TConsoleLineKind = class
   private
      FKind: TelnetStringType;
      FSpecial: boolean;
   public
      constructor Create(const aKind: TelnetStringType;
                         const aSpecial: boolean);
      property Kind: TelnetStringType read FKind;
      (* THE LINE'S CALL IS A SPECIAL CALL (special calls, 2026-12-20): decided
        when the line arrived and kept with it, so the shared per-kind objects
        become one per kind AND special-or-not -- still no object per line,
        nothing to free when a line is trimmed. *)
      property Special: boolean read FSpecial;
   end;

   (* A command in the Commands popup.  Template is the line from the commands
     file; the Caption shows it expanded and is never sent. *)
   TClusterCommandMenuItem = class(TMenuItem)
   public
      Template: string;
   end;

   TfrmTelnet = class(TForm)
      pnlToolbar: TPanel;
      btnConnect: TBitBtn;
      btnDisconnect: TBitBtn;
      btnFreeze: TBitBtn;
      btnClear: TBitBtn;
      btnCommands: TBitBtn;
      btnShow50: TBitBtn;
      btnConfigure: TBitBtn;
      pnlHint: TPanel;
      lblNoClusters: TLabel;
      pnlEntry: TPanel;
      cboHost: TComboBox;
      cboCommand: TComboBox;
      btnSend: TButton;
      lstConsole: TListBox;
      popCommands: TPopupMenu;
      tmrResize: TTimer;
      procedure HandleCreate(Sender: TObject);
      procedure HandleClose(Sender: TObject; var CloseAction: TCloseAction);
      procedure HandleShow(Sender: TObject);
      procedure HandleResize(Sender: TObject);
      procedure ResizeSettled(Sender: TObject);
      procedure ApplyConsoleScale;
      procedure HandleKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
      procedure ConsoleDrawItem(Control: TWinControl; Index: Integer;
                                ARect: TRect; State: TOwnerDrawState);
      procedure ConnectClick(Sender: TObject);
      procedure DisconnectClick(Sender: TObject);
      procedure FreezeClick(Sender: TObject);
      procedure ClearClick(Sender: TObject);
      procedure CommandsClick(Sender: TObject);
      procedure Show50Click(Sender: TObject);
      procedure ConfigureClick(Sender: TObject);
      procedure SendClick(Sender: TObject);
      procedure CommandKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
      procedure ConsoleDblClick(Sender: TObject);
      procedure MenuItemClick(Sender: TObject);
      procedure AttachCommandHandler(const aItem: TMenuItem);
      procedure ActionItemClick(Sender: TObject);
      procedure AttachActionHandler(const aItem: TMenuItem);
   private
      { BUILT IN CODE, NOT DESIGNED.  It carries no designed content -- the
        glyphs are added from the compiled-in resource at create -- so putting
        it in the .lfm would only add a component the designer cannot show and
        the lfm lint cannot check.  Private, so it is not a published field
        without a component. }
      FToolbarImages: TImageList;

      { The console's row height, in pixels. THE ONLY COPY: it is what
        ApplyConsoleScale measured, and it is read back by ConsoleMeasureItem
        on the widget sets that ask per row. See ApplyRowHeight. }
      FRowHeight: integer;

      (* One per kind, made in HandleCreate and freed in Destroy AFTER the
        list box that points at them -- see TConsoleLineKind. *)
      FLineKinds: array[TelnetStringType, boolean] of TConsoleLineKind;

      (* THE CONSOLE'S RIGHT-CLICK MENU (special calls): one item, built in
        code with the form because its caption is a translated string made per
        row ("Add N4AF to special calls"). FMenuRow is the row it was opened
        on. *)
      FConsoleMenu: TPopupMenu;
      FSpecialCallItem: TMenuItem;
      (* "Special call: N4AF (note)", over the item above; shown only for a
        listed call, and disabled because it only informs. *)
      FSpecialInfoItem: TMenuItem;
      FMenuRow: integer;

      (* The kind of console row aIndex, or tstTR4W for a row that is not
        there or carries no kind. The one reader of Objects[]. *)
      function  KindOfRow(const aIndex: integer): TelnetStringType;
      function  RowIsSpecial(const aIndex: integer): boolean;
      procedure ConsolePopup(Sender: TObject);
      procedure SpecialCallClick(Sender: TObject);
      procedure ConsoleMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);

      procedure ApplyMinimumSize;
      procedure ApplyRowHeight(const aHeight: integer);
      procedure ConsoleMeasureItem(Control: TWinControl; Index: Integer;
                                   var AHeight: Integer);
      procedure ApplyDrawnColors(Sender: TObject);
   public
      destructor Destroy; override;
   end;

{ The toolbar command ids.  DELIBERATELY the same numbers the Win32 toolbar
  used, so uTelnet's dispatch is unchanged by the conversion and the two can be
  compared line for line while this settles.  They are an artifact and should go
  with the menu work -- see [[decision_menu_ids_are_win32_artifact]]. }
const
   TELNET_CMD_CONNECT    = 200;
   TELNET_CMD_DISCONNECT = 201;
   TELNET_CMD_COMMANDS   = 202;
   TELNET_CMD_FREEZE     = 203;
   TELNET_CMD_CLEAR      = 204;
   TELNET_CMD_SHOW50     = 206;
   TELNET_CMD_CONFIGURE  = 207;

var
   TR4WTelnetForm: TfrmTelnet = nil;

   { WHAT WM_INITDIALOG USED TO DO.  A dialog was built every time it opened; a
     form is created once and reshown, so OnShow is the equivalent moment. }
   TelnetFormOnShow: procedure = nil;

   { A toolbar button was pressed.  Carries the same id the Win32 WM_COMMAND
     did. }
   TelnetFormOnCommand: procedure(const aId: integer) = nil;

   { The operator pressed Enter in the command box, or clicked Send. }
   TelnetFormOnSend: procedure = nil;

   { A console line was double-clicked.  Carries the row, because the caller
     re-decodes the text -- the view does not know a spot from a banner. }
   TelnetFormOnConsoleDblClick: procedure(const aIndex: integer) = nil;

   (* THE CONSOLE'S RIGHT-CLICK, for special calls. The view does not know a
     spot from a banner (uTelnet decodes the row, as it does for a double
     click): the first asks which call the row carries and whether it is
     listed now (False when the row is no spot), the second adds or removes
     it. *)
   TelnetFormSpecialCallOfRow: function(const aIndex: integer;
                                        out aCall: string;
                                        out aListed: boolean): boolean = nil;
   TelnetFormOnSpecialCall: procedure(const aIndex: integer) = nil;

   { A cluster command was chosen from the popup.  Carries the item's Tag,
     which is the same 1000-based id the Win32 menu used. }
   TelnetFormOnMenu: procedure(const aId: integer) = nil;

   (* A menu ACTION was chosen -- Edit commands file, Show commands file in
     folder.  A separate event from the one above on purpose: that one sends
     the item's CAPTION to the cluster, and these captions are never commands. *)
   TelnetFormOnMenuAction: procedure(const aId: integer) = nil;

procedure CreateTR4WTelnetWindow;

{ ---- the console -------------------------------------------------------- }
{ Every one of these is a no-op when the window is not open: the headless
  /EXPORT path never builds a form, and the cluster can be connected with the
  window closed. }
{ aLimit is HOW MANY LINES THE CONSOLE KEEPS -- see TelnetConsoleTrim.  It is
  a parameter rather than state this unit holds because it is a SETTING, and a
  copy of a setting is a copy that drifts: passing it on every line means the
  view is never stale and nothing has to remember to tell it. }
(* aSpecial: the line's call is a special call -- the console draws it in the
  special colour with a star (uSpecialCallStatus decides, when the line
  arrives). *)
procedure TelnetConsoleAdd(const aText: string; const aKind: TelnetStringType;
                           const aLimit: integer; const aSpecial: boolean = False);
procedure TelnetConsoleClear;
(* Draw the lines again: a colour they are painted with has changed. *)
procedure TelnetConsoleRepaint;
procedure TelnetConsoleScrollToEnd;
function  TelnetConsoleLine(const aIndex: integer): string;
function  TelnetConsoleKind(const aIndex: integer): TelnetStringType;
function  TelnetConsoleSelected: integer;

{ CTRL-CURSOR INTO THE TELNET WINDOW, which MainUnit drives.  It used to do
  this with SetFocus and four LB_ messages against a raw handle; these say
  what it was asking for. }
function  TelnetConsoleHasFocus: boolean;
function  TelnetCommandHasFocus: boolean;
procedure TelnetFocusConsole;
{ Puts the selection somewhere sensible when focus arrives: the last line,
  unless a visible one is already selected.  Returns False when there is
  nothing to select. }
function  TelnetConsoleSelectForEntry: boolean;

{ ---- the toolbar and the entry row --------------------------------------- }
procedure TelnetSetConnected(const aConnected: boolean);
procedure TelnetSetFreezePressed(const aPressed: boolean);

function  TelnetHostText: string;
{ THE HOST LIST IS FILLED AS A BATCH, and it has to be.

  TRCLUSTER.DAT is 726 lines.  Adding them one at a time cost 1741 ms of
  BLOCKED MAIN THREAD at start-up (measured 2026-08-26) -- and because
  OpenOtherWindows runs before Application.Run, that time is the main window
  sitting unpainted.

  Two multipliers, both invisible in the source: on the Win32 widget set a
  TComboBox's Items PROXY THE NATIVE CONTROL, so every IndexOf is a sweep of
  CB_GETLBTEXT round trips and every Add relays the control out; and the
  duplicate check made it O(n^2).  Roughly a quarter of a million messages to
  fill one drop-down.

  So the de-duplication happens in MEMORY, against a sorted list, and the
  control is written ONCE.  Begin/Add*/End -- End is what actually fills it. }
procedure TelnetBeginHostList;
procedure TelnetAddHostItem(const aHost: string);
procedure TelnetEndHostList;
procedure TelnetSelectHostItem(const aHost: string);

{ Show or hide the "no clusters defined" prompt above the drop-down, and set its
  words.  Shown ONLY when the library is empty.

  A LABEL, NOT A GREYED ITEM IN THE DROP-DOWN, and the reason is worth keeping.
  A greyed combo item is still SELECTABLE -- the widget set greys the paint, not
  the behaviour -- so it would have needed a sentinel and an enforcement arm to
  stop TR4W dialling the hint text as a hostname.  It is also invisible until
  the operator opens the drop-down, which a first-time user has no reason to do
  if they believe it is empty.  A label has neither problem. }
procedure TelnetSetNoClustersHint(const aVisible: boolean);

function  TelnetCommandText: string;
procedure TelnetSetCommandText(const aText: string);
procedure TelnetRememberCommand(const aText: string);

{ ---- the commands popup -------------------------------------------------- }
procedure TelnetMenuClear;
(* A separator ('-') or a submenu title.  It carries no command. *)
function  TelnetMenuAddItem(const aParent: TMenuItem;
                            const aCaption: string): TMenuItem;
(* A command item.  aTemplate is the file's line, kept on the item; aCaption is
  only what is shown ('&' is doubled here, so it is not an accelerator). *)
function  TelnetMenuAddCommand(const aParent: TMenuItem;
                               const aTemplate, aCaption: string;
                               const aId: integer;
                               const aEnabled: boolean): TMenuItem;
(* A MENU ITEM THAT DOES SOMETHING RATHER THAN SENDS SOMETHING.  Always top
  level, and wired to TelnetFormOnMenuAction, never to the handler that sends a
  command.  aId is the item's Tag and must not be one a command can carry (those
  are 1000 and up). *)
function  TelnetMenuAddAction(const aCaption: string; const aId: integer): TMenuItem;
procedure TelnetShowCommandMenu;
(* The template of the command item carrying this id, '' if there is none.  The
  template is the cluster command before expansion; the caption is only a view
  of it. *)
function  TelnetMenuTemplate(const aId: integer): string;

implementation

{$R *.lfm}

uses
   VC,                { tw_TELNETWINDOW_INDEX, tr4wColorsArray }
   uTR4WStrings,      { TC_CONFIGURE_ELLIPSIS, TC_NODXCLUSTERSDEFINED }
   uSpots,            { WorkedMultTextOn -- the band map's colour for a backup }
   uDrawingDark,      (* WatchDrawingDark *)
   uDrawnColors,      (* RoleColor, DrawnTextPair -- light or dark, issue 408 *)
   uAppStrings,       { SSpecialCallMenuAdd and its siblings }
   uDXSpotParse,      { SpotLineCallSpan }
   uSpecialCallStatus, { PaintSpecialCall }
   utils_text,        { LclText -- the canvas takes UTF-8 }
   MainUnit, uAppLogger,         { CloseTR4WWindow }
   uPlatformFonts,    { MonospaceFontName -- see HandleShow }
   uFontScale,        { ScaledFontSize -- shared with Stations and Digital }
   uLCLFormHelpers;   (* LeaveFormUnowned -- a tool window has no owner
                        form, issue #1; ApplyContentMinimumSize -- see
                        ApplyMinimumSize *)

var
   { Staging for the batched host list -- see TelnetBeginHostList.  Nil
     except between Begin and End. }
   GHostStaging: TStringList = nil;
   GHostSeen: TStringList = nil;

   { FREEZE, HELD AS STATE RATHER THAN READ BACK OFF THE BUTTON.  The only other
     record of it in this unit is btnFreeze's caption, and inferring a mode from
     a caption breaks the moment that caption is translated -- which is coming.
     uTelnet owns the mode; this is the view's copy of what it was last told. }
   GFreezePressed: boolean = False;

   { THE LAST LIMIT TelnetConsoleAdd WAS GIVEN, and the only thing it is used
     for is the trim deferred while frozen -- unfreezing has no setting to hand
     and must not invent one.  Zero means "no line has arrived yet", in which
     case there is nothing to trim either. }
   GConsoleLimit: integer = 0;

{ THE COLOUR OF A CONSOLE LINE.

  This was a const INSIDE TelnetWndDlgProc, which is why it moves here rather
  than staying in uTelnet: it would have been deleted with the procedure.  It is
  a view fact and this is the view.

  tstTR4W (status messages) is BLACK, not green -- Issue #23 changed it on the
  grounds that a status line is not an event.  Errors stay red. }
const
   TelnetStringColor: array[TelnetStringType] of tr4wColors =
      (trBlack, trBlue, trBlack, trLightGray, trRed, trRed, trBlack,
       (* tstReceivedWorkedMult: the entry is the default only -- the colour is
          BAND MAP WORKED MULT COLOR, read at draw time (ConsoleDrawItem). *)
       trOrange);

{ One guard for every routine below, and it has to be BOTH tests.  The form is
  nil on the headless export path, and a control exists from the moment it is
  constructed while its window does not -- the LCL creates that lazily.  The
  Win32 SendMessage calls these replace were silent no-ops on handle 0; direct
  property access is not. }
function ConsoleUsable: boolean;
begin
   Result := (TR4WTelnetForm <> nil) and
             (TR4WTelnetForm.lstConsole <> nil) and
             TR4WTelnetForm.lstConsole.HandleAllocated;
end;

function FormUsable: boolean;
begin
   Result := (TR4WTelnetForm <> nil) and TR4WTelnetForm.HandleAllocated;
end;

constructor TConsoleLineKind.Create(const aKind: TelnetStringType;
                                    const aSpecial: boolean);
begin
   inherited Create;
   FKind := aKind;
   FSpecial := aSpecial;
end;

(* THE KINDS ARE FREED LAST. The console's rows point at them, so they must
  outlive the list box -- and the list box is a child of this form, destroyed
  inside inherited Destroy. Freeing them in an OnDestroy handler would leave
  every row pointing at freed objects for the rest of the teardown; after
  inherited, nothing that could read them is left. *)
destructor TfrmTelnet.Destroy;
var
   kind: TelnetStringType;
   special: boolean;
begin
   inherited Destroy;
   for kind := Low(TelnetStringType) to High(TelnetStringType) do
      begin
      for special := False to True do
         begin
         FreeAndNil(FLineKinds[kind, special]);
         end;
      end;
end;

function TfrmTelnet.RowIsSpecial(const aIndex: integer): boolean;
var
   item: TObject;
begin
   Result := False;
   if (aIndex < 0) or (aIndex >= lstConsole.Items.Count) then
      begin
      Exit;
      end;
   item := lstConsole.Items.Objects[aIndex];
   if item is TConsoleLineKind then
      begin
      Result := TConsoleLineKind(item).Special;
      end;
end;

function TfrmTelnet.KindOfRow(const aIndex: integer): TelnetStringType;
var
   item: TObject;
begin
   Result := tstTR4W;
   if (aIndex < 0) or (aIndex >= lstConsole.Items.Count) then
      begin
      Exit;
      end;
   item := lstConsole.Items.Objects[aIndex];
   if item is TConsoleLineKind then
      begin
      Result := TConsoleLineKind(item).Kind;
      end;
end;

procedure CreateTR4WTelnetWindow;
begin
   if TR4WTelnetForm = nil then
      begin
      TR4WTelnetForm := TfrmTelnet.Create(Application);
      end;

   LeaveFormUnowned(TR4WTelnetForm);
end;

{ THE TOOLBAR GLYPHS.

  NY4I drew these; they arrive as 24x24 PNGs with alpha, compiled into the
  binary by lazres (tr4w/res/telnet -> telneticons.lrs, included below).  NO
  RUNTIME FILES: a missing glyph would be a silently blank button on somebody
  else's machine.

  24 PIXELS AND THE FRAMES CROPPED OFF, both deliberate.  At 16 px Connect and
  Disconnect are the same grey blob -- the whole difference between them is a
  green arrow pointing right versus a red one pointing left, which is about
  three pixels at that size, and "am I connected" is exactly what the icon has
  to answer at a glance.  The source art also drew its own rounded-rect button
  face, which inside a real button reads as a button drawn in a button.

  TImageList AND NOT Glyph, because Glyph is a TBitmap and assigning a PNG to
  one loses the alpha.  TBitBtn.Images/ImageIndex composites it properly.

  SH/50 HAS NO GLYPH -- only five were drawn.  It keeps its caption alone, which
  is legitimate: the label IS the whole meaning of that button, unlike a plug or
  a snowflake.  Add a sixth to res	elnet and one line here if that changes. }
procedure TfrmTelnet.HandleCreate(Sender: TObject);

   procedure AddGlyph(const aName: string; const aButton: TBitBtn);
   var
      png: TPortableNetworkGraphic;
   begin
      png := TPortableNetworkGraphic.Create;
      try
         png.LoadFromLazarusResource(aName);
         aButton.Images := FToolbarImages;
         (* Our own icon, not a system one: shown whatever InitLCLApplication asks. *)
         aButton.GlyphShowMode := gsmAlways;
         aButton.ImageIndex := FToolbarImages.Add(png, nil);
      finally
         png.Free;
      end;
   end;

var
   kind: TelnetStringType;
begin
   (* Before any line can arrive: TelnetConsoleAdd hands these to Objects[]. *)
   for kind := Low(TelnetStringType) to High(TelnetStringType) do
      begin
      FLineKinds[kind, False] := TConsoleLineKind.Create(kind, False);
      FLineKinds[kind, True]  := TConsoleLineKind.Create(kind, True);
      end;

   (* THE RIGHT-CLICK MENU, special calls: built here, in code, because its one
     caption is a format made per row. *)
   FConsoleMenu := TPopupMenu.Create(Self);
   FConsoleMenu.OnPopup := ConsolePopup;
   FSpecialCallItem := TMenuItem.Create(FConsoleMenu);
   FSpecialCallItem.OnClick := SpecialCallClick;
   FSpecialInfoItem := TMenuItem.Create(FConsoleMenu);
   FSpecialInfoItem.Enabled := False;
   FConsoleMenu.Items.Add(FSpecialInfoItem);
   FConsoleMenu.Items.Add(FSpecialCallItem);
   lstConsole.OnMouseMove := ConsoleMouseMove;
   lstConsole.PopupMenu := FConsoleMenu;
   FMenuRow := -1;

   { The .lfm's design value, until the first rescale measures one. }
   FRowHeight := lstConsole.ItemHeight;
   lstConsole.OnMeasureItem := ConsoleMeasureItem;

   {$IFDEF DARWIN}
   (* macOS ONLY, AND IT IS A CRASH FIX -- the whole argument is in
     ApplyRowHeight. In one line: assigning ItemHeight recreates the list box's
     handle, and the Cocoa widget set leaves a dangling reference to the
     strings object when it does. Under this style the row height is ASKED FOR
     instead, so it is never assigned.

     HERE, BEFORE THE HANDLE EXISTS. Setting Style on a control that has one
     recreates it too (customlistbox.inc), which is the very thing being
     avoided; at OnCreate the form has not been shown and there is nothing to
     recreate.

     NOT DONE ON THE OTHER TWO WIDGET SETS, because a Win32 list box measures
     an item when it is inserted and never again -- measured, and the rows
     simply stopped following the font. *)
   lstConsole.Style := lbOwnerDrawVariable;
   {$ENDIF}

   FToolbarImages := TImageList.Create(Self);
   FToolbarImages.Width := 24;
   FToolbarImages.Height := 24;

   AddGlyph('connect',    btnConnect);
   AddGlyph('disconnect', btnDisconnect);
   AddGlyph('freeze',     btnFreeze);
   AddGlyph('clear',      btnClear);
   AddGlyph('commands',   btnCommands);

   WatchDrawingDark(Self, ApplyDrawnColors);
end;

(* The console's window color and the hint, light or dark; a line's own color is
  asked for as it is drawn. *)
procedure TfrmTelnet.ApplyDrawnColors(Sender: TObject);
begin
   lstConsole.Color         := RoleColor(crWindow);
   lblNoClusters.Font.Color := RoleColor(crErrorText);
   lstConsole.Invalidate;
end;

procedure TfrmTelnet.HandleClose(Sender: TObject; var CloseAction: TCloseAction);
begin
   { caHIDE, NOT caNone -- caNone leaves the form visible as far as the LCL is
     concerned while CloseTR4WWindow destroys the handle underneath it, and the
     widget set then recreates it.  Five windows shipped with that defect and
     could not be closed at all (ec3448a6). }
   CloseAction := caHide;
   CloseTR4WWindow(tw_TELNETWINDOW_INDEX);
end;

(* THE WINDOW MAY NOT BE DRAGGED NARROWER THAN ITS OWN TOOLBAR.

  NY4I dragged this window to roughly 470 px on macOS and Commands, SH/50 and
  Configure went off the right edge where nothing could reach them, with the
  console below still working normally (screenshot, 2026-09-21). There was
  nothing to stop it: the form carried no Constraints of any kind.

  DERIVED, NEVER TYPED. Where the button strip ENDS is not knowable from here
  and cannot be written into the .lfm: the buttons autosize to their own
  captions, btnConfigure's caption is assigned at run time from
  TC_CONFIGURE_ELLIPSIS, and that string is a different length in every
  language. A number correct in English on one machine would be wrong on the
  next. So the panel is measured after it has been laid out with the captions
  and glyphs it will actually show.

  THE STATEMENT GOES ON THE PANEL, AND THE FORM'S MINIMUM FOLLOWS FROM IT.
  ApplyContentMinimumSize reads a stretching child's own Constraints.MinWidth
  and adds the margins around it -- the same shape uQTCSendForm uses for its
  measured command strip. Putting the number straight onto the form would have
  to know how wide its frame is; putting it on the panel never asks.

  NOTHING HERE IS PART OF THE CONSOLE RESCALE, and the two must not be mixed
  up. Constraints are a geometry property the widget set enforces during the
  drag itself -- no timer, no OnResize, nothing to debounce. tmrResize and
  ApplyConsoleScale below are a separate mechanism answering a separate
  question.

  CALLED ONLY FROM OnShow, which is what makes that true. Applying a minimum
  can resize the form, which raises OnResize, which re-arms tmrResize; OnShow
  is not re-entered by a resize, so that chain runs once and stops. Calling
  this from OnResize or from ResizeSettled would be a window that resizes
  itself because it was resized. *)
procedure TfrmTelnet.ApplyMinimumSize;
var
   i, edge, right: integer;
   c: TControl;
begin
   if pnlToolbar = nil then
      begin
      Exit;
      end;

   { THE LAYOUT ON SCREEN CAN PREDATE THE CONTENT. The glyphs are attached at
     create and btnConfigure's caption a few lines above, both after the form
     was streamed. Each of those invalidates the button's preferred size on its
     own; asking again costs nothing and makes the measurement below independent
     of that. }
   for i := 0 to pnlToolbar.ControlCount - 1 do
      begin
      pnlToolbar.Controls[i].InvalidatePreferredSize;
      end;
   pnlToolbar.ReAlign;

   edge := 0;
   for i := 0 to pnlToolbar.ControlCount - 1 do
      begin
      c := pnlToolbar.Controls[i];
      if not c.Visible then
         begin
         Continue;      { a hidden control is not content }
         end;

      { GetSideSpace is the LCL's own answer for the room a control keeps
        beyond its bounds on one side -- BorderSpacing.Around plus that side's
        own value -- so the trailing gap is read rather than assumed to be the
        2 the .lfm happens to say today. }
      right := c.Left + c.Width + c.BorderSpacing.GetSideSpace(akRight);
      if right > edge then
         begin
         edge := right;
         end;
      end;

   if edge <= 0 then
      begin
      Exit;      { nothing laid out -- say nothing rather than guess }
      end;

   pnlToolbar.Constraints.MinWidth := edge;

   { AND THE FORM'S, WHICH ALSO ANSWERS THE HEIGHT: the three alTop panels are
     fixed, so what is left is a floor for the console. }
   ApplyContentMinimumSize(Self);

   { REPORTED, because this cannot be tested from the build machine -- the
     defect arrived as a screenshot from a Mac. The numbers say whether a
     clipped button was a wrong measurement or a minimum that was not applied,
     which is the difference between reading the next screenshot and guessing
     at it. }
   if logger <> nil then
      begin
      logger.Debug('[Telnet] toolbar content %dpx over %d control(s) -> ' +
                   'min %dx%d, window now %dx%d',
                   [edge, pnlToolbar.ControlCount,
                    Constraints.MinWidth, Constraints.MinHeight,
                    Width, Height]);
      end;
end;

procedure TfrmTelnet.HandleShow(Sender: TObject);
begin
   { CAPTIONS FROM THE CONSTANTS, NOT FROM THE .lfm -- the uServerLogForm
     pattern. The .lfm text is a designer placeholder; assigning here is what
     makes these two strings translatable at all, because the generator emits
     every TC_ a source file NAMES.

     Only these two. The six toolbar buttons beside them still carry their
     English from the .lfm and are part of the 469 captions
     docs/CAPTION_REVIEW.md counts -- not made worse here, and not fixed here
     either. }
   btnConfigure.Caption  := TC_CONFIGURE_ELLIPSIS;
   lblNoClusters.Caption := TC_NODXCLUSTERSDEFINED;

   (* A FIXED-PITCH FAMILY THAT EXISTS ON THIS MACHINE.

     The .lfm asks for 'Lucida Console', which ships with Windows and exists
     on no Linux box. fontconfig substituted Noto Sans -- PROPORTIONAL -- so a
     window whose whole purpose is column-aligned text was drawn in a
     variable-pitch face with taller line metrics. NY4I read the result as a
     data fault: "The dx cluster seems to be adding an extra CR or LF at the
     end of each line" (2026-09-09). The wire was clean; telnet debug showed
     one spot per line, length 75, with no blank lines between them.

     Font.Pitch = fpFixed is already set in the .lfm and did not help. It is a
     hint the widget set may ignore, and gtk2 does.

     HERE RATHER THAN IN THE .lfm, because the right name is a property of the
     MACHINE and a designer file can hold only one string. Assigned before the
     fit below, which measures the font to choose a row height -- measuring
     the wrong face would set the wrong height. *)
   lstConsole.Font.Name := MonospaceFontName;

   if Assigned(TelnetFormOnShow) then
      begin
      TelnetFormOnShow;
      end;

   { AFTER TelnetFormOnShow, which is what decides whether the 'no clusters'
     hint is showing. That panel is content, so its visibility changes the
     minimum height, and measuring before it was decided would measure the
     wrong window.

     BEFORE the console fit below, because this can GROW the window -- a
     rectangle restored from a previous session may be smaller than the
     toolbar -- and the fit has to measure the width the console ends up
     with. }
   ApplyMinimumSize;

   // The console had no items and possibly no handle when the form was last
   // resized, so the fit has to run again now that it does.
   // DIRECTLY, not through the debounce: a window being shown is not a drag,
   // and waiting 80 ms to size its text would be visible.
   ApplyConsoleScale;
end;

{ THE CONSOLE SCALES WITH THE WINDOW -- FONT AND ROW HEIGHT TOGETHER.

  Same rule as the stations grid, and for the same reason NY4I gave there: a
  window made bigger should show BIGGER TEXT, not the same text with more empty
  space to the right of it.  What differs is what "designed width" means.  A
  grid has columns; a cluster console has a LINE -- every DX spot is the same
  fixed-width record, so the target is simply that one line filling the width.

  MEASURED, NOT ASSUMED.  The pixel width of eighty characters depends on the
  font, so it is asked for at the design size rather than computed from a
  hard-coded character width that would be wrong the moment anyone changes the
  face.

  ITEMHEIGHT DOES NOT FOLLOW THE FONT, and that is the trap here.  A report-view
  TListView takes its row height from the font for free; an OWNER-DRAWN list box
  does not -- lbOwnerDrawFixed means the height is whatever ItemHeight says, so
  growing the font alone would draw larger text clipped inside 15-pixel rows.
  Nothing warns about this; it just looks wrong.

  AND ON macOS, ASSIGNING IT CRASHED THE PROGRAM -- see ApplyRowHeight, which
  is where the row height is now put and why it is not put there the same way
  on every widget set. }
const
   { A DX spot line.  DXSpotLength in uTelnet is 76; the few extra characters
     are the margin the format actually uses in practice -- see any line in the
     console. }
   CONSOLE_COLUMNS = 80;
   DESIGN_FONT     = 9;
   MIN_FONT        = 7;
   MAX_FONT        = 20;

{ THE RESIZE ITSELF DOES NOTHING BUT RESTART A TIMER.

  A drag fires OnResize continuously, and NY4I asked for it to look smoother.
  Rescaling per tick means recomputing the font and then repainting every line
  in the console -- fifty times during one drag, and only the last one is the
  answer.

  So the work is DEBOUNCED: each resize restarts an 80 ms timer and the scale is
  applied once, when the drag settles.  During the drag the list simply stretches
  at its current font, which is what "freeze the display while resizing" looks
  like from the operator's side.

  80 ms is below the threshold where a deliberate release feels laggy and well
  above a drag's tick rate, so a continuous drag never triggers it and a pause
  does.

  A TIMER RATHER THAN WM_EXITSIZEMOVE, which is the Win32 answer to exactly this
  question.  That message would work and would be smaller -- but it is new Win32
  surface in a window that just shed all of it, and it would not survive the
  platform this port is heading for. }
procedure TfrmTelnet.HandleResize(Sender: TObject);
begin
   if tmrResize = nil then
      begin
      Exit;
      end;

   // Restart, not merely enable: an already-running timer must measure from the
   // LAST movement, not the first.
   tmrResize.Enabled := False;
   tmrResize.Enabled := True;
end;

procedure TfrmTelnet.ResizeSettled(Sender: TObject);
begin
   tmrResize.Enabled := False;
   ApplyConsoleScale;

   { AND THEN BACK TO THE BOTTOM.  Rescaling changes the font and the row height,
     so the same TopIndex leaves a different set of lines showing -- usually
     stranded mid-list with blank space under them.  It corrected itself on the
     next spot, which is exactly what made it look like a glitch rather than a
     state: on a quiet band nothing arrives to correct it (NY4I, 2026-08-31).

     Gated on freeze for the same reason an arriving line is: freeze means the
     operator has deliberately pinned the view to read something, and a resize
     must not throw that away. This is the same rule TelnetConsoleAdd applies. }

   if not GFreezePressed then
      begin
      TelnetConsoleScrollToEnd;
      end;
end;

procedure TfrmTelnet.ApplyConsoleScale;
var
   avail, designed, fontSize, rowHeight: integer;
begin
   if (lstConsole = nil) or (not lstConsole.HandleAllocated) then
      begin
      Exit;
      end;

   // Less the 5px text inset the owner draw uses, and a little for a vertical
   // scrollbar, so a full-width line does not provoke a horizontal one.
   avail := lstConsole.ClientWidth - 10;
   if avail < 1 then
      begin
      Exit;      // mid-layout, or minimised
      end;

   lstConsole.Canvas.Font.Assign(lstConsole.Font);
   lstConsole.Canvas.Font.Size := DESIGN_FONT;
   designed := lstConsole.Canvas.TextWidth(StringOfChar('0', CONSOLE_COLUMNS));
   if designed < 1 then
      begin
      Exit;
      end;

   fontSize := ScaledFontSize(DESIGN_FONT, avail, designed, MIN_FONT, MAX_FONT);

   // NOTHING TO DO is the common case once the drag settles at a size the
   // clamp already covers, and repainting the console anyway is the flicker
   // this is here to avoid.
   if lstConsole.Font.Size <> fontSize then
      begin
      // Assigning Size also clears ParentFont, which is what we want: this
      // control's font is computed, not inherited.
      lstConsole.Items.BeginUpdate;
      try
         lstConsole.Font.Size := fontSize;
      finally
         lstConsole.Items.EndUpdate;
      end;
      end;

   // FROM THE FONT THAT WAS ACTUALLY APPLIED, not from the window -- when the
   // font is clamped the rows must stop growing with it too.
   lstConsole.Canvas.Font.Assign(lstConsole.Font);
   rowHeight := lstConsole.Canvas.TextHeight('Wg') + 2;
   if rowHeight > 0 then
      begin
      ApplyRowHeight(rowHeight);
      end;
end;

(* THE ROW HEIGHT, AND WHY IT DOES NOT REACH THE CONTROL THE SAME WAY EVERYWHERE.

  NY4I resized this window on macOS and got two recovered EAccessViolations,
  the first with a program counter of $00730074006F0070 -- not an address, the
  UTF-16 for 's' 't' 'o' 'p'. Text executed as code is a call through a pointer
  read out of memory that now holds something else. The build before it logged
  EBusError from the same window, which on aarch64 is a misaligned pointer.
  Both are the signature of a message to a FREED object.

  THE ONE STATEMENT THAT CAUSED IT WAS `lstConsole.ItemHeight := n`, and the
  chain is in the LCL rather than here:

    1  TCustomListBox.SetItemHeight calls RecreateWnd -- unconditionally, on a
       control with a handle (customlistbox.inc:484-492, carrying the LCL's own
       "TODO: remove RecreateWnd").
    2  FinalizeWnd then calls FreeStrings(FItems), and the COCOA list box does
       not override FreeStrings, so the base runs: AStrings.Free
       (wsstdctrls.pp:352-356).
    3  TLCLListBoxCallback.strings STILL POINTS AT THAT FREED OBJECT
       (cocoawslistbox.pas:29 and :161; its destructor even says "strings are
       released with FreeStrings call"), and the callback is still installed on
       the NSTableView, which is destroyed only afterwards.
    4  Anything Cocoa asks in that window dereferences it --
       ItemsCount -> strings.Count (:173), GetItemTextAt -> strings[ARow]
       (:185), or `Assigned(lclcb.strings) and lclcb.strings.isClearing` in the
       selection handler (:329), where Assigned is TRUE of a dangling pointer.
       Freed memory on macOS comes back as NSString text, in UTF-16.

  MEASURED, on tr4w/test/tools/listboxprobe: sixty rescales of a 7,000-line
  owner-drawn list. Assigning ItemHeight replaced the handle EVERY time on
  gtk2 and on Win32; changing the FONT replaced nothing on either -- so the
  Begin/EndUpdate pair above does not straddle a recreate, which was the other
  suspect. Neither of those two widget sets crashes, because neither keeps a
  second reference to the strings object. This is a Cocoa-only fault.

  SO THE ROW HEIGHT IS STATED, NOT ASSIGNED, WHERE THE WIDGET SET WILL ASK FOR
  IT. lbOwnerDrawVariable makes the control ask per row -- Cocoa sets
  isDynamicRowHeight from exactly that style (cocoawslistbox.pas:143) and calls
  MeasureItem from tableView_heightOfRow (cocoatables.pas:808) -- so no
  ItemHeight is ever assigned there and step 1 never happens.

  AND IT IS NOT DONE THAT WAY EVERYWHERE, BECAUSE WIN32 DOES NOT RE-MEASURE.
  The same probe with lbOwnerDrawVariable: gtk2's rows followed the font
  (asked 31/25/20/16, on screen 33/27/22/18 -- gtk2 adds two pixels of its
  own), and Win32's sat at 30 for all sixty cycles whatever was asked, because
  a Win32 list box measures an item when it is INSERTED and never again.
  Switching everybody would have traded a macOS crash for clipped text on the
  platform most operators are on.

  THE BRANCH BELOW READS THE CONTROL, NOT THE PLATFORM. Which mechanism is in
  force is a property of the style the control was given; only HandleCreate
  needs to know which platform it is on. *)
procedure TfrmTelnet.ApplyRowHeight(const aHeight: integer);
begin
   { CACHED, and that is not a micro-optimisation: on Cocoa MeasureItem is
     called ONCE PER ROW on every reload, and this console is unbounded. A
     field read costs nothing; measuring the canvas there would put a text
     measurement on every row of a 10,000-line list. }
   FRowHeight := aHeight;

   if lstConsole.Style = lbOwnerDrawVariable then
      begin
      { The control asks us. A font change repaints but does not invite it to
        re-measure, so one empty update cycle says the list changed -- which
        is what makes the rows follow, verified on gtk2 in the probe. }
      lstConsole.Items.BeginUpdate;
      lstConsole.Items.EndUpdate;
      end
   else if lstConsole.ItemHeight <> FRowHeight then
      begin
      lstConsole.ItemHeight := FRowHeight;
      end;
end;

{ Only reached under lbOwnerDrawVariable -- see ApplyRowHeight. }
procedure TfrmTelnet.ConsoleMeasureItem(Control: TWinControl; Index: Integer;
                                        var AHeight: Integer);
begin
   if FRowHeight > 0 then
      begin
      AHeight := FRowHeight;
      end;
end;

procedure TfrmTelnet.HandleKeyDown(Sender: TObject; var Key: Word;
                                   Shift: TShiftState);
begin
   if Key = VK_ESCAPE then
      begin
      Key := 0;
      Close;
      end;
end;

{ THE OWNER DRAW, and it is the same three steps the Win32 handler did:
  an alert gets a yellow band, the text takes its colour from the line's kind,
  and it is drawn transparently five pixels in.

  Index is checked because a draw can arrive for a row the model no longer has;
  in a Win32 window procedure that was a silent no-op, here it would be a range
  error inside the widget set. }
procedure TfrmTelnet.ConsoleDrawItem(Control: TWinControl; Index: Integer;
                                     ARect: TRect; State: TOwnerDrawState);
var
   kind: TelnetStringType;
   cv: TCanvas;
   line, callText, rest: string;
   before: RawByteString;
   x, spanStart, spanLength, blanks, height, callRight: integer;
   savedInk: TColor;
   back, ink: TColor;
begin
   if (Index < 0) or (Index >= lstConsole.Items.Count) then
      begin
      Exit;
      end;

   cv := lstConsole.Canvas;
   kind := KindOfRow(Index);

   if kind = tstReceivedWorkedMult then
      begin
      WorkedMultTextOn(lstConsole.Color, back, ink);
      end
   else if kind = tstAlert then
      begin
      DrawnTextPair(DrawnFill(trYellow), TelnetStringColor[kind], True, back, ink);
      end
   else
      begin
      DrawnTextPair(lstConsole.Color, TelnetStringColor[kind], True, back, ink);
      end;
   cv.Brush.Color := back;
   cv.FillRect(ARect);
   cv.Font.Color := ink;
   cv.Brush.Style := bsClear;
   x := ARect.Left + 5;
   line := '';
   if RowIsSpecial(Index) then
      begin
      (* Only a special row is read as text here; every other row is drawn
        from the item itself, exactly as before. *)
      line := lstConsole.Items[Index];
      end;

   (* A SPECIAL CALL: the line in three pieces, so the star has room and
     overwrites no character -- what comes before the call, the call painted
     in the special colour with its star, then the rest. THE REST KEEPS ITS
     COLUMNS (NY4I, 2026-12-21): the star stands in the blanks a cluster pads
     the call with, so what follows is drawn where it would be without a star,
     and is pushed right only when a long call leaves no room. A row whose call
     cannot be found is drawn whole, as any other. *)
   if (line <> '') and SpotLineCallSpan(line, spanStart, spanLength) then
      begin
      before := LclText(Copy(line, 1, spanStart - 1));
      callText := Copy(line, spanStart, spanLength);
      cv.TextOut(x, ARect.Top, before);
      x := x + cv.TextWidth(before);
      savedInk := cv.Font.Color;
      height := ARect.Bottom - ARect.Top;
      callRight := x + SpecialCallWidth(cv, height, callText);
      PaintSpecialCall(cv, Rect(x, ARect.Top, callRight, ARect.Bottom), x, callText);
      cv.Font.Color := savedInk;
      cv.Brush.Style := bsClear;
      rest := Copy(line, spanStart + spanLength, MaxInt);
      blanks := Length(rest) - Length(TrimLeft(rest));
      x := x + cv.TextWidth(LclText(callText + Copy(rest, 1, blanks)));
      if x < callRight + cv.TextWidth(' ') then
         begin
         x := callRight + cv.TextWidth(' ');
         end;
      cv.TextOut(x, ARect.Top, LclText(TrimLeft(rest)));
      end
   else
      begin
      cv.TextOut(x, ARect.Top, lstConsole.Items[Index]);
      end;
   cv.Brush.Style := bsSolid;
end;

(* THE NOTE OF THE SPECIAL CALL UNDER THE MOUSE, as a tooltip. The row is
  marked special or not already, so any other row costs one lookup. *)
procedure TfrmTelnet.ConsoleMouseMove(Sender: TObject; Shift: TShiftState;
                                      X, Y: Integer);
var
   row, spanStart, spanLength: integer;
   line, call: string;
begin
   call := '';
   row := lstConsole.ItemAtPos(Point(X, Y), True);
   if (row >= 0) and RowIsSpecial(row) then
      begin
      line := lstConsole.Items[row];
      if SpotLineCallSpan(line, spanStart, spanLength) then
         begin
         call := Copy(line, spanStart, spanLength);
         end;
      end;
   ShowSpecialCallNote(lstConsole, call);
end;

(* THE RIGHT-CLICK: the menu is opened on the row UNDER THE CURSOR, not on the
  list's selection, which a right-click does not move. *)
procedure TfrmTelnet.ConsolePopup(Sender: TObject);
var
   cursor: TPoint;
   call: string;
   listed: boolean;
begin
   cursor := lstConsole.ScreenToClient(Mouse.CursorPos);
   FMenuRow := lstConsole.ItemAtPos(cursor, True);
   FSpecialCallItem.Visible := True;
   FSpecialInfoItem.Visible := False;
   FSpecialCallItem.Enabled := False;
   FSpecialCallItem.Caption := LclText(SSpecialCallMenuNoSpot);
   if (FMenuRow >= 0) and Assigned(TelnetFormSpecialCallOfRow) and
      TelnetFormSpecialCallOfRow(FMenuRow, call, listed) then
      begin
      if listed then
         begin
         FSpecialCallItem.Caption := LclText(Format(SSpecialCallMenuRemove, [call]));
         FSpecialInfoItem.Caption := LclText(SpecialCallMenuInfo(call));
         FSpecialInfoItem.Visible := True;
         end
      else
         begin
         FSpecialCallItem.Caption := LclText(Format(SSpecialCallMenuAdd, [call]));
         end;
      FSpecialCallItem.Enabled := True;
      end;
end;

procedure TfrmTelnet.SpecialCallClick(Sender: TObject);
begin
   if (FMenuRow >= 0) and Assigned(TelnetFormOnSpecialCall) then
      begin
      TelnetFormOnSpecialCall(FMenuRow);
      lstConsole.Invalidate;
      end;
end;

{ Every button hands the SAME id the Win32 toolbar sent, so uTelnet's dispatch
  did not have to change shape when this window converted. }
procedure TfrmTelnet.ConnectClick(Sender: TObject);
begin
   if Assigned(TelnetFormOnCommand) then TelnetFormOnCommand(TELNET_CMD_CONNECT);
end;

procedure TfrmTelnet.DisconnectClick(Sender: TObject);
begin
   if Assigned(TelnetFormOnCommand) then TelnetFormOnCommand(TELNET_CMD_DISCONNECT);
end;

procedure TfrmTelnet.FreezeClick(Sender: TObject);
begin
   if Assigned(TelnetFormOnCommand) then TelnetFormOnCommand(TELNET_CMD_FREEZE);
end;

procedure TfrmTelnet.ClearClick(Sender: TObject);
begin
   if Assigned(TelnetFormOnCommand) then TelnetFormOnCommand(TELNET_CMD_CLEAR);
end;

procedure TfrmTelnet.CommandsClick(Sender: TObject);
begin
   if Assigned(TelnetFormOnCommand) then TelnetFormOnCommand(TELNET_CMD_COMMANDS);
end;

procedure TfrmTelnet.Show50Click(Sender: TObject);
begin
   if Assigned(TelnetFormOnCommand) then TelnetFormOnCommand(TELNET_CMD_SHOW50);
end;

{ Straight to the DX Cluster page of Preferences.

  DELEGATED LIKE EVERY OTHER BUTTON rather than calling Preferences here. This
  unit is the VIEW; it does not know that a settings form exists, and giving it
  a uses on uPrefsForm to open one page would tie the cluster window to the
  whole settings tree. uTelnet answers the command. }
procedure TelnetSetNoClustersHint(const aVisible: boolean);
begin
   if not FormUsable then
      begin
      Exit;
      end;
   TR4WTelnetForm.pnlHint.Visible := aVisible;
end;

procedure TfrmTelnet.ConfigureClick(Sender: TObject);
begin
   if Assigned(TelnetFormOnCommand) then TelnetFormOnCommand(TELNET_CMD_CONFIGURE);
end;

{ ONE handler for every command in the popup, and the item's Tag says which.
  The Win32 version could not do this -- a menu id is an integer in a
  WM_COMMAND and had to be decoded by range test. }
procedure TfrmTelnet.MenuItemClick(Sender: TObject);
begin
   if Assigned(TelnetFormOnMenu) and (Sender is TMenuItem) then
      begin
      TelnetFormOnMenu(TMenuItem(Sender).Tag);
      end;
end;

{ THE FORM WIRES ITS OWN EVENT.  TelnetMenuAddCommand is a plain function and
  would have to say TR4WTelnetForm.MenuItemClick, which reads as a dotted
  name -- and Lint-FormEvents deliberately ignores those, because that is how
  it recognises an implementation header (Lint-FormEvents.ps1:151).  So a
  correctly wired handler would have looked unwired.  Doing it inside a
  method is the better shape anyway: a form owning the wiring of its own
  events, rather than a free function reaching in to do it. }
procedure TfrmTelnet.AttachCommandHandler(const aItem: TMenuItem);
begin
   aItem.OnClick := MenuItemClick;
end;

procedure TfrmTelnet.ActionItemClick(Sender: TObject);
begin
   if Assigned(TelnetFormOnMenuAction) and (Sender is TMenuItem) then
      begin
      TelnetFormOnMenuAction(TMenuItem(Sender).Tag);
      end;
end;

procedure TfrmTelnet.AttachActionHandler(const aItem: TMenuItem);
begin
   aItem.OnClick := ActionItemClick;
end;

procedure TfrmTelnet.ConsoleDblClick(Sender: TObject);
begin
   if (lstConsole.ItemIndex >= 0) and Assigned(TelnetFormOnConsoleDblClick) then
      begin
      TelnetFormOnConsoleDblClick(lstConsole.ItemIndex);
      end;
end;

procedure TfrmTelnet.SendClick(Sender: TObject);
begin
   if Assigned(TelnetFormOnSend) then TelnetFormOnSend;
end;

{ ENTER SENDS.  The Win32 version got this from the Send button being
  BS_DEFPUSHBUTTON and the dialog manager routing Enter to it; a form has no
  dialog manager, so the combo says so itself.  Key is cleared to stop the
  combo's own handling adding a beep. }
procedure TfrmTelnet.CommandKeyDown(Sender: TObject; var Key: Word;
                                    Shift: TShiftState);
begin
   if (Key = VK_RETURN) and (Shift = []) then
      begin
      Key := 0;
      if Assigned(TelnetFormOnSend) then TelnetFormOnSend;
      end;
end;

{ ------------------------------------------------------------- console ---- }

(* THE SCROLLBACK CAP, AND IT IS THE DISPLAY'S CAP AND NOTHING ELSE.

  The console was unbounded: nothing here trimmed it and the only emptier was
  the Clear button.  That is O(rows) of main-thread work on every settled
  resize, because lbOwnerDrawVariable makes the widget set ask MeasureItem once
  per row on each reload -- which is what a long session's resize felt like on
  Cocoa.

  WHAT MAKES THIS SAFE TO DO AT ALL is that the session file no longer comes
  from here: uTelnet writes each line to DXCluster as it arrives, so trimming
  the window shortens nothing but the window.  Before 2026-09-24 the dump
  serialised these very Items and a cap would have truncated the record too.

  IN CHUNKS, NOT ONE PER LINE.  Deleting a single row per arriving line means a
  widget-level removal on every line for the whole rest of the session; taking
  a tenth of the buffer at a time makes that cost amortised and leaves the
  count oscillating between 90% and 100% of the limit.

  ONE TRIM SITE.  Every line enters through TelnetConsoleAdd -- uTelnet's
  AddStringToTelnetConsole is its only caller -- so this is the only place that
  removes a row, and a second one would be free to disagree with it.  It is
  deliberately NOT called from a paint or measure callback: those run while the
  widget set is iterating the very list this mutates. *)
procedure TelnetConsoleTrim(const aLimit: integer);
var
   lb: TListBox;
   keep, drop, removed, sel: integer;
begin
   if (not ConsoleUsable) or (aLimit <= 0) then
      begin
      Exit;
      end;

   (* FROZEN MEANS FROZEN.  The operator pressed Freeze to read something, and
     rows leave from the TOP -- so trimming now would slide the content out
     from under a view that was deliberately pinned, and could discard the very
     line they froze to read.  The buffer is allowed to overshoot instead; the
     deferred trim runs when TelnetSetFreezePressed is told the mode is off,
     which is the same rule the arriving line and the resize already follow. *)
   if GFreezePressed then
      begin
      Exit;
      end;

   lb := TR4WTelnetForm.lstConsole;
   if lb.Items.Count <= aLimit then
      begin
      Exit;
      end;

   keep    := aLimit - (aLimit div 10);
   removed := lb.Items.Count - keep;

   (* READ BEFORE THE DELETE.  Deleting from the top moves the selection under
     the widget set, and some widget sets clear it outright, so the answer has
     to be taken while the rows it refers to are still there. *)
   sel := lb.ItemIndex;

   lb.Items.BeginUpdate;
   try
      (* Delete(0) `removed` times rather than a range delete, because TStrings
        has no range delete; the Begin/EndUpdate pair is what keeps it to one
        widget refresh. *)
      drop := removed;
      while drop > 0 do
         begin
         lb.Items.Delete(0);
         Dec(drop);
         end;
   finally
      lb.Items.EndUpdate;
   end;

   (* THE SELECTION MOVED WITH THE ROWS.  Every surviving index shifted down by
     the number removed, so leaving ItemIndex alone would silently reselect a
     different line -- and TelnetConsoleSelectForEntry hands that line to the
     entry field.  A selection that was inside the removed block no longer
     exists and becomes no selection at all. *)
   if sel >= 0 then
      begin
      if sel < removed then
         begin
         lb.ItemIndex := -1;
         end
      else
         begin
         lb.ItemIndex := sel - removed;
         end;
      end;

   (* THE VIEW IS NOT REPOSITIONED HERE.  Not frozen means the caller scrolls
     to the end after every line, so there is no scroll position to preserve;
     doing it here as well would fight that. *)
end;

procedure TelnetConsoleAdd(const aText: string; const aKind: TelnetStringType;
                           const aLimit: integer; const aSpecial: boolean);
begin
   if not ConsoleUsable then
      begin
      Exit;
      end;

   (* The kind travels WITH the line, as the form's object for that kind --
     see TConsoleLineKind.  No 1023-character cap any more: that existed
     because the owner-draw handler read the item back into a fixed stack
     buffer, and it does not do that now. *)
   TR4WTelnetForm.lstConsole.Items.AddObject(aText, TR4WTelnetForm.FLineKinds[aKind, aSpecial]);

   GConsoleLimit := aLimit;
   TelnetConsoleTrim(aLimit);
end;

procedure TelnetConsoleClear;
begin
   if not ConsoleUsable then
      begin
      Exit;
      end;
   TR4WTelnetForm.lstConsole.Items.Clear;
end;

procedure TelnetConsoleRepaint;
begin
   if not ConsoleUsable then
      begin
      Exit;
      end;
   TR4WTelnetForm.lstConsole.Invalidate;
end;

procedure TelnetConsoleScrollToEnd;
begin
   if not ConsoleUsable then
      begin
      Exit;
      end;
   if TR4WTelnetForm.lstConsole.Items.Count > 0 then
      begin
      TR4WTelnetForm.lstConsole.TopIndex :=
         TR4WTelnetForm.lstConsole.Items.Count - 1;
      end;
end;

function TelnetConsoleLine(const aIndex: integer): string;
begin
   Result := '';
   if (not ConsoleUsable) or (aIndex < 0) or
      (aIndex >= TR4WTelnetForm.lstConsole.Items.Count) then
      begin
      Exit;
      end;
   Result := TR4WTelnetForm.lstConsole.Items[aIndex];
end;

function TelnetConsoleKind(const aIndex: integer): TelnetStringType;
begin
   Result := tstTR4W;
   if not ConsoleUsable then
      begin
      Exit;
      end;
   Result := TR4WTelnetForm.KindOfRow(aIndex);
end;

function TelnetConsoleSelected: integer;
begin
   Result := -1;
   if not ConsoleUsable then
      begin
      Exit;
      end;
   Result := TR4WTelnetForm.lstConsole.ItemIndex;
end;

function TelnetConsoleHasFocus: boolean;
begin
   Result := ConsoleUsable and TR4WTelnetForm.lstConsole.Focused;
end;

function TelnetCommandHasFocus: boolean;
begin
   Result := FormUsable and
             (TR4WTelnetForm.cboCommand <> nil) and
             TR4WTelnetForm.cboCommand.HandleAllocated and
             TR4WTelnetForm.cboCommand.Focused;
end;

procedure TelnetFocusConsole;
begin
   if ConsoleUsable and TR4WTelnetForm.lstConsole.CanFocus then
      begin
      TR4WTelnetForm.lstConsole.SetFocus;
      end;
end;

function TelnetConsoleSelectForEntry: boolean;
var
   lb: TListBox;
begin
   Result := False;
   if not ConsoleUsable then
      begin
      Exit;
      end;

   lb := TR4WTelnetForm.lstConsole;
   if lb.Items.Count = 0 then
      begin
      Exit;
      end;

   { Scrolled away from the selection, or nothing selected -- start at the end,
     which is where the live traffic is. }
   if (lb.ItemIndex < 0) or (lb.ItemIndex < lb.TopIndex) then
      begin
      lb.ItemIndex := lb.Items.Count - 1;
      end;
   Result := True;
end;

{ ------------------------------------------------- toolbar and entry row --- }

{ CONNECTED IS ONE FACT AND IT DRIVES FOUR CONTROLS.  The Win32 version reached
  into the toolbar with TB_SETSTATE per button and separately EnableWindow'd the
  send box, which is how the two got out of step whenever a teardown path missed
  one. }
procedure TelnetSetConnected(const aConnected: boolean);
begin
   if not FormUsable then
      begin
      Exit;
      end;

   TR4WTelnetForm.btnConnect.Enabled    := not aConnected;
   TR4WTelnetForm.btnDisconnect.Enabled := aConnected;
   TR4WTelnetForm.cboCommand.Enabled    := aConnected;
   TR4WTelnetForm.btnSend.Enabled       := aConnected;
end;

procedure TelnetSetFreezePressed(const aPressed: boolean);
begin
   { Recorded BEFORE the usability guard: the mode is true whether or not there
     is a window to show it on, and a resize later must not consult a stale copy
     because the form happened to be down when it changed. }
   GFreezePressed := aPressed;

   if not FormUsable then
      begin
      Exit;
      end;

   { The Win32 button was TBSTYLE_CHECK and showed its state by staying pushed
     in.  A plain TButton has no such state, so the CAPTION carries it -- and
     says what pressing it will do next, which the pushed-in look never did. }
   if aPressed then
      begin
      TR4WTelnetForm.btnFreeze.Caption := 'Unfreeze';
      end
   else
      begin
      TR4WTelnetForm.btnFreeze.Caption := 'Freeze';
      { THE DEFERRED TRIM.  Trimming is suppressed while frozen, so the buffer
        has been allowed to overshoot; this is the moment it is allowed to
        catch up.  Both routes through unfreeze come here -- the toolbar button
        and the reset at the start of a new session. }
      TelnetConsoleTrim(GConsoleLimit);
      end;
end;

function TelnetHostText: string;
begin
   Result := '';
   if not FormUsable then
      begin
      Exit;
      end;
   Result := Trim(TR4WTelnetForm.cboHost.Text);
end;

procedure TelnetBeginHostList;
begin
   { Recreated per pass: this runs on every show, and a stale staging list
     would accumulate. }
   FreeAndNil(GHostStaging);
   FreeAndNil(GHostSeen);

   GHostStaging := TStringList.Create;      { file order, which is what shows }
   GHostSeen := TStringList.Create;         { the SET -- sorted, so IndexOf
                                              binary-searches }
   GHostSeen.Sorted := True;
   GHostSeen.CaseSensitive := False;
   GHostSeen.Duplicates := dupIgnore;
end;

procedure TelnetAddHostItem(const aHost: string);
var
   host: string;
begin
   host := Trim(aHost);
   if host = '' then
      begin
      Exit;
      end;

   { Called outside a Begin/End pair -- one host added on its own.  Still goes
     through the control directly, because there is nothing to batch. }
   if GHostStaging = nil then
      begin
      if FormUsable and (TR4WTelnetForm.cboHost.Items.IndexOf(host) < 0) then
         begin
         TR4WTelnetForm.cboHost.Items.Add(host);
         end;
      Exit;
      end;

   if GHostSeen.IndexOf(host) >= 0 then
      begin
      Exit;
      end;

   GHostSeen.Add(host);
   GHostStaging.Add(host);
end;

procedure TelnetEndHostList;
begin
   if GHostStaging = nil then
      begin
      Exit;
      end;

   try
      if not FormUsable then
         begin
         Exit;
         end;

      { ONE write to the control.  BeginUpdate/EndUpdate so the widget set
        relays out once rather than per item. }
      TR4WTelnetForm.cboHost.Items.BeginUpdate;
      try
         TR4WTelnetForm.cboHost.Items.Assign(GHostStaging);
      finally
         TR4WTelnetForm.cboHost.Items.EndUpdate;
      end;
   finally
      FreeAndNil(GHostStaging);
      FreeAndNil(GHostSeen);
   end;
end;

procedure TelnetSelectHostItem(const aHost: string);
var
   i: integer;
begin
   if not FormUsable then
      begin
      Exit;
      end;
   i := TR4WTelnetForm.cboHost.Items.IndexOf(aHost);
   if i >= 0 then
      begin
      TR4WTelnetForm.cboHost.ItemIndex := i;
      end
   else
      begin
      TR4WTelnetForm.cboHost.Text := aHost;
      end;
end;

function TelnetCommandText: string;
begin
   Result := '';
   if not FormUsable then
      begin
      Exit;
      end;
   Result := TR4WTelnetForm.cboCommand.Text;
end;

procedure TelnetSetCommandText(const aText: string);
begin
   if not FormUsable then
      begin
      Exit;
      end;
   TR4WTelnetForm.cboCommand.Text := aText;
   TR4WTelnetForm.cboCommand.SelStart := Length(aText);
end;

{ The command box keeps a history, most recent first, which the Win32 combo did
  not do -- it was an edit box with a dropdown that nothing ever filled. }
procedure TelnetRememberCommand(const aText: string);
var
   i: integer;
begin
   if (not FormUsable) or (Trim(aText) = '') then
      begin
      Exit;
      end;

   i := TR4WTelnetForm.cboCommand.Items.IndexOf(aText);
   if i >= 0 then
      begin
      TR4WTelnetForm.cboCommand.Items.Delete(i);
      end;
   TR4WTelnetForm.cboCommand.Items.Insert(0, aText);

   while TR4WTelnetForm.cboCommand.Items.Count > 50 do
      begin
      TR4WTelnetForm.cboCommand.Items.Delete(TR4WTelnetForm.cboCommand.Items.Count - 1);
      end;
end;

{ ------------------------------------------------------- commands popup ---- }

procedure TelnetMenuClear;
begin
   if not FormUsable then
      begin
      Exit;
      end;
   TR4WTelnetForm.popCommands.Items.Clear;
end;

(* aParent nil means top level. *)
procedure PlaceMenuItem(const aParent, aItem: TMenuItem);
begin
   if aParent = nil then
      begin
      TR4WTelnetForm.popCommands.Items.Add(aItem);
      end
   else
      begin
      aParent.Add(aItem);
      end;
end;

(* Returns the item so the caller can use it as the parent of a submenu -- which
  is how the Win32 version's TelLastPopMemu worked, except that this cannot get
  out of step with itself.  No handler: clicking a submenu title must open it,
  not send it. *)
function TelnetMenuAddItem(const aParent: TMenuItem;
                           const aCaption: string): TMenuItem;
begin
   Result := nil;
   if not FormUsable then
      begin
      Exit;
      end;

   Result := TMenuItem.Create(TR4WTelnetForm.popCommands);
   Result.Caption := aCaption;
   Result.Tag := -1;
   PlaceMenuItem(aParent, Result);
end;

function TelnetMenuAddCommand(const aParent: TMenuItem;
                              const aTemplate, aCaption: string;
                              const aId: integer;
                              const aEnabled: boolean): TMenuItem;
var
   item: TClusterCommandMenuItem;
begin
   Result := nil;
   if not FormUsable then
      begin
      Exit;
      end;

   item := TClusterCommandMenuItem.Create(TR4WTelnetForm.popCommands);
   item.Template := aTemplate;
   item.Caption := AnsiString(UnicodeStringReplace(aCaption, '&', '&&',
                                                   [rfReplaceAll]));
   item.Tag := aId;
   item.Enabled := aEnabled;
   // A line that is just '-' draws as a separator and sends nothing.
   if aTemplate <> '-' then
      begin
      TR4WTelnetForm.AttachCommandHandler(item);
      end;
   PlaceMenuItem(aParent, item);
   Result := item;
end;

function TelnetMenuAddAction(const aCaption: string; const aId: integer): TMenuItem;
begin
   Result := nil;
   if not FormUsable then
      begin
      Exit;
      end;

   Result := TMenuItem.Create(TR4WTelnetForm.popCommands);
   Result.Caption := aCaption;
   Result.Tag := aId;
   TR4WTelnetForm.AttachActionHandler(Result);
   TR4WTelnetForm.popCommands.Items.Add(Result);
end;

(* Depth-first, because commands live in submenus.  Recursive rather than a
  parallel id->text list: a second list is the thing that drifts. *)
function FindTemplate(const aItem: TMenuItem; const aId: integer): string;
var
   i: integer;
begin
   Result := '';
   for i := 0 to aItem.Count - 1 do
      begin
      if (aItem[i] is TClusterCommandMenuItem) and (aItem[i].Tag = aId) then
         begin
         Result := TClusterCommandMenuItem(aItem[i]).Template;
         Exit;
         end;
      Result := FindTemplate(aItem[i], aId);
      if Result <> '' then
         begin
         Exit;
         end;
      end;
end;

function TelnetMenuTemplate(const aId: integer): string;
begin
   Result := '';
   if not FormUsable then
      begin
      Exit;
      end;
   Result := FindTemplate(TR4WTelnetForm.popCommands.Items, aId);
end;

procedure TelnetShowCommandMenu;
var
   pt: TPoint;
begin
   if not FormUsable then
      begin
      Exit;
      end;

   { Under the Commands button, which is where TrackPopupMenu put it -- the
     Win32 code computed the button's rectangle by hand. }
   pt := TR4WTelnetForm.btnCommands.ClientToScreen(
            Point(0, TR4WTelnetForm.btnCommands.Height));
   TR4WTelnetForm.popCommands.PopUp(pt.X, pt.Y);
end;

initialization

{$I telneticons.lrs}

end.
