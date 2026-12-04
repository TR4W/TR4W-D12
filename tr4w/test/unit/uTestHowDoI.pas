unit uTestHowDoI;
{$I ..\..\src\tr4w.inc}

(*
  THE HOW DO I SEARCH (issue 396, stage 4): keys and menu commands.

  Run over the REAL tables -- uMenu.T_MENU_ARRAY with its English captions and
  uAccelerators.ACCELERATORS -- because "the CW speed question finds PgUp"
  means nothing against three constants. The path is checked against the
  BUILT menu, so uHowDoI's walk of the table cannot drift from
  BuildTR4WMainMenu's.
*)

interface

uses
   SysUtils, Classes, uTR4WTestFramework;

type
   THowDoITests = class(TTestCase)
   protected
      procedure Test_TheIndexHoldsTheMenuWithItsKeys;
      procedure Test_EveryPathIsTheBuiltMenus;
      procedure Test_CwSpeedQuestionFindsTheKeys;
      procedure Test_TheMenuPathIsSearched;
      procedure Test_AKeyAsTypedFindsItsCommand;
      procedure Test_NonsenseFindsNothing;
      procedure Test_TheWindowHoldsTheAnswerInItsCells;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   Forms,          (* Application -- a streamed form needs it initialised *)
   Menus,          (* TMenuItem -- the built menu, for the path check *)
   uAppStrings,    (* SHowDoIHint, SHowDoINoMatch *)
   uHowDoIForm,    (* TfrmHowDoI -- the designed window *)
   Controls,       (* TCaption *)
   VC,             (* menu_ ids *)
   uMenu,
   uCaptionText,
   uHowDoI;

const
   (* The keys How do I shows for CW Speed Up / Down. On macOS
     Control+arrow is a second binding (uAccelerators),
     joined by uHowDoI.HOWDOI_KEY_SEPARATOR. *)
{$IFDEF DARWIN}
   CW_UP_KEYS   = 'PgUp' + HOWDOI_KEY_SEPARATOR + 'Ctrl+Up';
   CW_DOWN_KEYS = 'PgDn' + HOWDOI_KEY_SEPARATOR + 'Ctrl+Down';
{$ELSE}
   CW_UP_KEYS   = 'PgUp';
   CW_DOWN_KEYS = 'PgDn';
{$ENDIF}

var
   (* THE REAL MENU, built once per process and freed at the end -- the reason
     uTestMenuShortcuts and uTestNetLink give: uMenu publishes the items and
     cannot unpublish them. A menu another suite already built is USED. *)
   GHowDoIMenuOwner: TComponent = nil;

function BuiltItem(const aId: word): TMenuItem;
begin
   Result := MenuItemById(aId);
   if (Result = nil) and (GHowDoIMenuOwner = nil) then
      begin
      GHowDoIMenuOwner := TComponent.Create(nil);
      InitializeMenuText;
      BuildTR4WMainMenu(GHowDoIMenuOwner, nil);
      Result := MenuItemById(aId);
      end;
end;

function NewIndex: THowDoIIndex;
begin
   InitializeMenuText;
   Result := THowDoIIndex.CreateFromMenu;
end;

function RowFor(const aIndex: THowDoIIndex; const aId: word): THowDoIRow;
var
   i: integer;
begin
   Result := nil;
   for i := 0 to aIndex.Count - 1 do
      begin
      if aIndex.Row(i).MenuId = aId then
         begin
         Result := aIndex.Row(i);
         Exit;
         end;
      end;
end;

(* How many rows carry this id -- a path is compared only where it is one. *)
function RowsWithId(const aIndex: THowDoIIndex; const aId: word): integer;
var
   i: integer;
begin
   Result := 0;
   for i := 0 to aIndex.Count - 1 do
      begin
      if aIndex.Row(i).MenuId = aId then
         begin
         Inc(Result);
         end;
      end;
end;

(* Is a result with these keys among the first aTop? *)
function KeysInTop(const aRows: THowDoIRowArray; const aKeys: string;
                   const aTop: integer): boolean;
var
   i: integer;
begin
   Result := False;
   for i := 0 to High(aRows) do
      begin
      if i >= aTop then
         begin
         Exit;
         end;
      if aRows[i].Keys = aKeys then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

procedure THowDoITests.Test_TheIndexHoldsTheMenuWithItsKeys;
var
   index: THowDoIIndex;
   r: THowDoIRow;
   i: integer;
begin
   BeginTest('Test_TheIndexHoldsTheMenuWithItsKeys');
   index := NewIndex;
   try
      CheckTrue(index.Count > 100,
                'the index holds the menu, ' + IntToStr(index.Count) + ' rows');
      for i := 0 to index.Count - 1 do
         begin
         CheckTrue(index.Row(i).Caption <> '',
                   'row ' + IntToStr(i) + ' has a caption');
         CheckTrue(index.Row(i).MenuPath <> '',
                   index.Row(i).Caption + ' has a menu path');
         end;

      r := RowFor(index, menu_cwspeedup);
      CheckTrue(r <> nil, 'CW Speed Up is a row');
      if r <> nil then
         begin
         CheckEquals(CW_UP_KEYS, r.Keys, 'CW Speed Up is PgUp');
         end;

      r := RowFor(index, menu_alt_cwspeed);
      CheckTrue(r <> nil, 'CW speed (Alt+S) is a row');
      if r <> nil then
         begin
         CheckEquals('Alt+S', r.Keys, 'CW speed is Alt+S');
         end;

      (* Two keys for one command, both named. *)
      r := RowFor(index, menu_alt_p);
      CheckTrue(r <> nil, 'Alt-P is a row');
      if r <> nil then
         begin
         CheckEquals('Alt+P, Ctrl+Alt+W', r.Keys, 'both of 10317''s keys');
         end;

      (* The hotkey mark is not part of what is shown or searched. *)
      r := RowFor(index, menu_exit);
      CheckTrue(r <> nil, 'Exit is a row');
      if r <> nil then
         begin
         CheckEquals('Exit', r.Caption, 'E&xit is shown as Exit');
         CheckEquals('File', r.MenuPath, 'Exit is on the File menu');
         end;
   finally
      index.Free;
   end;
end;

procedure THowDoITests.Test_EveryPathIsTheBuiltMenus;
var
   index: THowDoIIndex;
   item, up: TMenuItem;
   built: string;
   i, compared: integer;
begin
   BeginTest('Test_EveryPathIsTheBuiltMenus');
   index := NewIndex;
   try
      compared := 0;
      for i := 0 to index.Count - 1 do
         begin
         if RowsWithId(index, index.Row(i).MenuId) <> 1 then
            begin
            Continue;
            end;
         item := BuiltItem(index.Row(i).MenuId);
         CheckTrue(item <> nil,
                   index.Row(i).Caption + ' is on the built menu');
         if item = nil then
            begin
            Continue;
            end;

         CheckEquals(string(DisplayedText(item.Caption)), index.Row(i).Caption,
                     'the caption of ' + IntToStr(index.Row(i).MenuId));

         (* The parent chain up to (not including) the menu bar's root item. *)
         built := '';
         up := item.Parent;
         while (up <> nil) and (up.Parent <> nil) do
            begin
            if built = '' then
               begin
               built := Trim(string(DisplayedText(up.Caption)));
               end
            else
               begin
               built := Trim(string(DisplayedText(up.Caption))) +
                        HOWDOI_PATH_SEPARATOR + built;
               end;
            up := up.Parent;
            end;
         CheckEquals(built, index.Row(i).MenuPath,
                     'the path of ' + index.Row(i).Caption);
         Inc(compared);
         end;
      CheckTrue(compared > 100, IntToStr(compared) + ' paths compared');
   finally
      index.Free;
   end;
end;

procedure THowDoITests.Test_CwSpeedQuestionFindsTheKeys;
var
   index: THowDoIIndex;
   rows: THowDoIRowArray;
begin
   BeginTest('Test_CwSpeedQuestionFindsTheKeys');
   index := NewIndex;
   try
      (* The issue's own question. The CW speed rows are six (Alt+S, PgUp,
        PgDn, the inactive radio's two, Ctrl+3's CW Speed); the three that
        change the speed must all be among them. No word list of a
        translation is passed: English only. *)
      rows := index.Search('how do I change my CW speed', '', '');
      CheckTrue(Length(rows) >= 3,
                IntToStr(Length(rows)) + ' rows for the CW speed question');
      CheckTrue(KeysInTop(rows, CW_UP_KEYS, 6), 'PgUp is among the first six');
      CheckTrue(KeysInTop(rows, CW_DOWN_KEYS, 6), 'PgDn is among the first six');
      CheckTrue(KeysInTop(rows, 'Alt+S', 6), 'Alt+S is among the first six');
      if Length(rows) > 0 then
         begin
         CheckTrue(Pos('SPEED', UpperCase(rows[0].Caption)) > 0,
                   'the first answer is a speed command: ' + rows[0].Caption);
         end;

      (* "faster" is related to SPEED; CW is in the caption. *)
      rows := index.Search('make the CW faster', '', '');
      CheckTrue(KeysInTop(rows, CW_UP_KEYS, 6), 'make the CW faster finds PgUp');
   finally
      index.Free;
   end;
end;

procedure THowDoITests.Test_TheMenuPathIsSearched;
var
   index: THowDoIIndex;
   rows: THowDoIRowArray;
   r: THowDoIRow;
begin
   BeginTest('Test_TheMenuPathIsSearched');
   index := NewIndex;
   try
      (* For File > Export > Cabrillo, EXPORT is only in the path and
        CABRILLO only in the caption. Tools > Commands > "CAB - export the
        log as Cabrillo" names both words, so it ranks first -- a name match
        outranks a path match, by design -- and both are true answers. *)
      rows := index.Search('how do I export cabrillo', '', '');
      CheckTrue(Length(rows) >= 2, 'export cabrillo finds both answers');
      if Length(rows) > 0 then
         begin
         CheckEquals(menu_cmd_cab, rows[0].MenuId,
                     'the command naming both words is first');
         end;
      CheckTrue(KeysInTop(rows, 'Ctrl+Alt+B', 3),
                'File > Export > Cabrillo (Ctrl+Alt+B), found by its path, is in the first three');
      r := RowFor(index, menu_cabrillo);
      CheckTrue(r <> nil, 'Cabrillo export is a row');
      if r <> nil then
         begin
         CheckEquals('File' + HOWDOI_PATH_SEPARATOR + 'Export', r.MenuPath,
                     'and it is under File > Export');
         end;
   finally
      index.Free;
   end;
end;

procedure THowDoITests.Test_AKeyAsTypedFindsItsCommand;
var
   index: THowDoIIndex;
   rows: THowDoIRowArray;
begin
   BeginTest('Test_AKeyAsTypedFindsItsCommand');
   index := NewIndex;
   try
      (* The first (all-words) pass reads the key where Preferences reads a
        command name, so "what does PgUp do" is a search too. *)
      rows := index.Search('pgup', '', '');
      CheckTrue(Length(rows) > 0, 'pgup finds something');
      if Length(rows) > 0 then
         begin
         CheckEquals(menu_cwspeedup, rows[0].MenuId, 'pgup is CW Speed Up');
         end;
   finally
      index.Free;
   end;
end;

procedure THowDoITests.Test_NonsenseFindsNothing;
var
   index: THowDoIIndex;
begin
   BeginTest('Test_NonsenseFindsNothing');
   index := NewIndex;
   try
      CheckEquals(0, Length(index.Search('how do I frobnicate the zorblax', '', '')),
                  'a nonsense question finds nothing');
      CheckEquals(0, Length(index.Search('', '', '')),
                  'an empty question finds nothing');
   finally
      index.Free;
   end;
end;

(* THE DESIGNED WINDOW, streamed from its .lfm and driven through its edit
  box: the answer is in the grid's own Cells, and an empty or nonsense
  question leaves no rows. Never shown -- geometry is a bench question. *)
procedure THowDoITests.Test_TheWindowHoldsTheAnswerInItsCells;
var
   index: THowDoIIndex;
   f: TfrmHowDoI;
   first: integer;
begin
   BeginTest('Test_TheWindowHoldsTheAnswerInItsCells');
   Application.Initialize;
   index := NewIndex;
   try
      f := TfrmHowDoI.Create(nil);
      try
         f.Prepare(index);
         first := f.grdResults.FixedRows;
         CheckEquals(3, f.grdResults.Columns.Count, 'command, key and menu');
         CheckEquals(first, f.grdResults.RowCount, 'an empty box answers nothing');
         CheckEquals(string(SHowDoIHint), string(f.lblStatus.Caption),
                     'an empty box says what the window is for');

         f.edtQuestion.Text := 'pgup';
         CheckTrue(f.grdResults.RowCount > first, 'pgup puts rows in the grid');
         if f.grdResults.RowCount > first then
            begin
            CheckEquals('CW Speed Up', string(f.grdResults.Cells[0, first]),
                        'the command');
            CheckEquals(CW_UP_KEYS, string(f.grdResults.Cells[1, first]), 'its key');
            CheckTrue(string(f.grdResults.Cells[2, first]) <> '', 'and its menu');
            end;

         f.edtQuestion.Text := 'how do I frobnicate the zorblax';
         CheckEquals(first, f.grdResults.RowCount, 'nonsense empties the grid');
         CheckEquals(string(SHowDoINoMatch), string(f.lblStatus.Caption),
                     'and says what the window cannot see');
      finally
         f.Free;
      end;
   finally
      index.Free;
   end;
end;

procedure THowDoITests.RunAllTests;
begin
   Test_TheIndexHoldsTheMenuWithItsKeys;
   Test_EveryPathIsTheBuiltMenus;
   Test_CwSpeedQuestionFindsTheKeys;
   Test_TheMenuPathIsSearched;
   Test_AKeyAsTypedFindsItsCommand;
   Test_NonsenseFindsNothing;
   Test_TheWindowHoldsTheAnswerInItsCells;
end;

initialization

finalization
   (* See GHowDoIMenuOwner. Freed when the run ends, never earlier. *)
   FreeAndNil(GHowDoIMenuOwner);

end.
