unit uTestSearchBox;
{$I ..\..\src\tr4w.inc}

(* The searchable drop-down -- issue 519. What a typed text keeps, and what the
  keys, a row chosen and leaving do to the value. *)

interface

uses
   uTR4WTestFramework, uSearchBox;

(* What the operator does in a box, for the tests of the forms that have one:
  type a text, press a key (True when the box took it), leave. *)
procedure TypeInSearchBox(const aBox: TSearchBox; const aText: string);
function  PressInSearchBox(const aBox: TSearchBox; aKey: Word): boolean;
procedure LeaveSearchBox(const aBox: TSearchBox);

type
   TSearchBoxTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      FChanges: integer;
      procedure CountChange(Sender: TObject);
      procedure Test_WhatATextKeeps;
      procedure Test_AValueFromTheList;
      procedure Test_FilledAsACombo;
      procedure Test_FreeText;
      procedure Test_TheListStandsUnderTheBox;
   end;

implementation

uses
   SysUtils, Classes, Forms, Controls, StdCtrls, LCLType,
   uAppStrings,
   uSearchMatch,
   uTestShowOffScreen;

type
   (* The box's own key and leaving, as its edit raises them. *)
   TBoxAccess = class(TSearchBox);

function RowsText(const aEntries: TStrings; const aTyped: string): string;
var
   rows: TSearchRows;
   i: integer;
begin
   Result := '';
   rows := MatchingRows(aEntries, aTyped);
   for i := 0 to High(rows) do
      begin
      Result := Result + IntToStr(rows[i]) + ' ';
      end;
   Result := Trim(Result);
end;

procedure TSearchBoxTests.CountChange(Sender: TObject);
begin
   Inc(FChanges);
end;

procedure FillRadios(const aBox: TSearchBox);
begin
   aBox.AddItem('Elecraft K4', 'K4');
   aBox.AddItem('Icom IC-7300', 'IC7300');
   aBox.AddItem('Kenwood TS-890S', 'TS890');
   aBox.AddItem('Kenwood TS-990S', 'TS990');
end;

function PressInSearchBox(const aBox: TSearchBox; aKey: Word): boolean;
begin
   TBoxAccess(aBox).EditKeyDown(aKey, []);
   Result := aKey = 0;
end;

procedure TypeInSearchBox(const aBox: TSearchBox; const aText: string);
begin
   TBoxAccess(aBox).BaseEditor.Text := UTF8Encode(aText);
end;

procedure LeaveSearchBox(const aBox: TSearchBox);
begin
   TBoxAccess(aBox).EditExit;
end;

procedure Press(const aBox: TSearchBox; aKey: Word);
begin
   TBoxAccess(aBox).EditKeyDown(aKey, []);
end;

(* True when the box took the key. *)
function Takes(const aBox: TSearchBox; aKey: Word): boolean;
begin
   TBoxAccess(aBox).EditKeyDown(aKey, []);
   Result := aKey = 0;
end;

(* What typing does: the edit's text changes, and it says so. *)
procedure TypeIn(const aBox: TSearchBox; const aText: string);
begin
   TBoxAccess(aBox).BaseEditor.Text := UTF8Encode(aText);
end;

procedure TSearchBoxTests.Test_WhatATextKeeps;
var
   entries: TStringList;
begin
   BeginTest('Test_WhatATextKeeps');
   entries := TStringList.Create;
   try
      entries.Add('Elecraft K4');
      entries.Add('Kenwood TS-890S');
      entries.Add('Icom IC-7300');
      entries.Add('NG7M  dxc.example.com:7300');
      CheckEquals('1', RowsText(entries, '890'), 'a part');
      CheckEquals('1', RowsText(entries, 'ts890'), 'the dash ignored');
      CheckEquals('1', RowsText(entries, 'TS 890'), 'a space for it');
      CheckEquals('1', RowsText(entries, 'Kenwood-ts'), 'and the other way');
      CheckEquals('3', RowsText(entries, 'ng7m'), 'case ignored');
      CheckEquals('2 3', RowsText(entries, '7300'), 'in the order of the list');
      CheckEquals('', RowsText(entries, 'yaesu'), 'none');
      CheckEquals('0 1 2 3', RowsText(entries, ''), 'nothing typed keeps all');
      CheckEquals('0 1 2 3', RowsText(entries, ' - '), 'and so does nothing to compare');
   finally
      entries.Free;
   end;
end;

procedure TSearchBoxTests.Test_AValueFromTheList;
var
   form: TForm;
   box: TSearchBox;
begin
   BeginTest('Test_AValueFromTheList');
   Application.Initialize;
   FChanges := 0;
   form := TForm.CreateNew(nil);
   try
      box := TSearchBox.Create(form);
      box.Parent := form;
      FillRadios(box);
      box.OnChange := CountChange;
      box.SelectValue('K4');
      CheckEquals('Elecraft K4', string(box.Text), 'a value shows its text');
      CheckEquals(0, FChanges, 'and is no choice of the operator');

      TypeIn(box, '890');
      CheckTrue(box.Popup.IsOpen, 'typing opens the list');
      CheckEquals(1, Length(box.Shown), 'with what matches');
      CheckEquals('K4', box.Value, 'the value stands');
      CheckEquals('890', string(box.Typed), 'and the typed text is there');
      CheckEquals('Elecraft K4', string(box.Text), 'but is never read as the value');
      CheckEquals(0, box.ItemIndex, 'nor is the choice gone');
      CheckEquals(0, FChanges, 'and nothing is told');
      CheckTrue(Takes(box, VK_ESCAPE), 'Escape is the list''s');
      CheckEquals('Elecraft K4', string(box.Typed), 'the old value is back');
      CheckFalse(Takes(box, VK_ESCAPE), 'the next one is the window''s');

      TypeIn(box, 'kenwood');
      Press(box, VK_DOWN);
      CheckTrue(Takes(box, VK_RETURN), 'Enter chooses');
      CheckEquals('TS990', box.Value, 'the row moved to');
      CheckEquals(1, FChanges, 'told once');
      CheckFalse(box.Popup.IsOpen, 'and the list is closed');
      CheckFalse(Takes(box, VK_RETURN), 'the next Enter is the window''s');

      TypeIn(box, 'kenwood');
      Press(box, VK_TAB);
      TBoxAccess(box).EditExit;
      CheckEquals('TS990', box.Value, 'two match: Tab chooses neither');
      CheckEquals('Kenwood TS-990S', string(box.Typed), 'and the old text is back');
      TypeIn(box, '7300');
      Press(box, VK_TAB);
      TBoxAccess(box).EditExit;
      CheckEquals('IC7300', box.Value, 'the only match is taken by Tab');

      TypeIn(box, 'yaesu');
      CheckTrue(box.Popup.IsOpen, 'no match is said');
      CheckTrue(Takes(box, VK_RETURN), 'Enter does not press OK');
      TBoxAccess(box).EditExit;
      CheckEquals('IC7300', box.Value, 'and leaving keeps the value');
      CheckEquals('Icom IC-7300', string(box.Typed), 'and its text');

      FChanges := 0;
      TypeIn(box, '7300');
      Press(box, VK_RETURN);
      CheckEquals(0, FChanges, 'the same one chosen again is no change');
      TypeIn(box, 'ken');
      box.Enabled := False;
      CheckFalse(box.Popup.IsOpen, 'disabled, the list closes');
      CheckEquals('Icom IC-7300', string(box.Typed), 'with the value shown');
      box.Enabled := True;

      box.SelectValue('no such radio');
      CheckEquals(-1, box.ItemIndex, 'an unknown value selects nothing');
      CheckEquals('', string(box.Text), 'and shows nothing');
   finally
      form.Free;
   end;
end;

(* It stands where a TComboBox stood: filled, refilled and written by the same
  code (issue 519, second stage). *)
procedure TSearchBoxTests.Test_FilledAsACombo;
var
   form: TForm;
   box: TSearchBox;
   source: TStringList;
begin
   BeginTest('Test_FilledAsACombo');
   Application.Initialize;
   FChanges := 0;
   form := TForm.CreateNew(nil);
   source := TStringList.Create;
   try
      box := TSearchBox.Create(form);
      box.Parent := form;
      box.OnChange := CountChange;
      box.OnSelect := CountChange;
      box.Items.Add('ALL');
      box.Items.Add('40m');
      box.Items.Add('');
      box.ItemIndex := 1;
      CheckEquals('40m', string(box.Text), 'by its index');
      box.Text := 'ALL';
      CheckEquals(0, box.ItemIndex, 'by its text');
      box.Text := 'no such row';
      CheckEquals(-1, box.ItemIndex, 'a text of no row chooses none');
      CheckEquals('', string(box.Typed), 'and is not shown');
      box.ItemIndex := 2;
      CheckEquals(2, box.ItemIndex, 'a blank row is a row');

      box.ItemIndex := 1;
      TypeIn(box, 'al');
      source.Add('20m');
      source.Add('15m');
      box.Items.Assign(source);
      CheckFalse(box.Popup.IsOpen, 'a refill closes the list');
      CheckEquals(-1, box.ItemIndex, 'the old row is not kept by its number');
      CheckEquals('', string(box.Typed), 'nor the search');
      CheckEquals(0, FChanges, 'none of it is the operator''s');

      TypeIn(box, '15');
      Press(box, VK_RETURN);
      CheckEquals(2, FChanges, 'a choice tells OnChange and OnSelect');
      box.Clear;
      CheckEquals(0, box.Items.Count, 'emptied');
      CheckEquals('', string(box.Text), 'with its text');
   finally
      source.Free;
      form.Free;
   end;
end;

procedure TSearchBoxTests.Test_FreeText;
var
   form: TForm;
   box: TSearchBox;
begin
   BeginTest('Test_FreeText');
   Application.Initialize;
   FChanges := 0;
   form := TForm.CreateNew(nil);
   try
      box := TSearchBox.Create(form);
      box.Parent := form;
      box.FreeText := True;
      box.Items.Add('a.example.com:7300');
      box.Items.Add('b.example.com:7300');
      box.OnChange := CountChange;
      box.Text := 'mine.example.com';
      CheckEquals(0, FChanges, 'written by the program');
      TypeIn(box, 'club.example.org');
      CheckEquals(1, FChanges, 'typed');
      CheckTrue(box.Popup.IsOpen, 'no match is said');
      CheckTrue(Takes(box, VK_RETURN), 'Enter closes the list');
      TBoxAccess(box).EditExit;
      CheckEquals('club.example.org', string(box.Text), 'and the text is a value');

      TypeIn(box, 'example');
      CheckEquals(-1, box.Popup.Row, 'no row is chosen by itself');
      Press(box, VK_DOWN);
      Press(box, VK_DOWN);
      Press(box, VK_RETURN);
      CheckEquals('b.example.com:7300', string(box.Text), 'one chosen with the keys');
      CheckEquals(3, FChanges, 'is told');
      CheckEquals(1, box.ItemIndex, 'and is that row');

      box.Items.Clear;
      CheckEquals('b.example.com:7300', string(box.Text), 'the text outlives the rows');
      TypeIn(box, 'anything');
      CheckFalse(box.Popup.IsOpen, 'with nothing to offer it is a plain box');
   finally
      form.Free;
   end;
end;

procedure TSearchBoxTests.Test_TheListStandsUnderTheBox;
var
   form: TForm;
   page: TScrollBox;
   box: TSearchBox;
   i: integer;
   clean: integer;
begin
   BeginTest('Test_TheListStandsUnderTheBox');
   Application.Initialize;
   form := TForm.CreateNew(nil);
   try
      form.SetBounds(0, 0, 500, 400);
      page := TScrollBox.Create(form);
      page.Parent := form;
      page.SetBounds(20, 30, 400, 340);
      box := TSearchBox.Create(form);
      box.Parent := page;
      box.SetBounds(10, 40, 200, 24);
      for i := 1 to 100 do
         begin
         box.AddItem(Format('entry %d', [i]), IntToStr(i));
         end;
      clean := form.ControlCount;
      ShowOffScreen(form);
      box.OpenList(True);
      Application.ProcessMessages;
      CheckEquals(clean + 1, form.ControlCount, 'the list is the form''s child');
      with box.Popup do
         begin
         CheckEquals(0, Panel.ControlOrigin.X - box.ControlOrigin.X, 'its left is the box''s');
         CheckEquals(box.Height, Panel.ControlOrigin.Y - box.ControlOrigin.Y, 'right under it');
         CheckTrue(Grid.ClientHeight >= 8 * Grid.DefaultRowHeight, 'eight rows');
         CheckTrue(Grid.ClientHeight < 9 * Grid.DefaultRowHeight, 'and no more');
         CheckTrue(Grid.ColWidths[0] <= Grid.ClientWidth,
                   Format('no sideways scrolling (%d of %d)',
                          [Grid.ColWidths[0], Grid.ClientWidth]));
         end;
      Press(box, VK_NEXT);
      CheckTrue(box.Popup.Row > 5, 'Page Down moves a page');
      box.SelectValue('50');
      box.OpenList(True);
      CheckTrue((box.Popup.Grid.TopRow <= 49) and (box.Popup.Grid.TopRow > 40),
                'it opens at the value');
      box.Popup.Close;

      (* No room below: over the box. *)
      box.Top := 300;
      Application.ProcessMessages;
      box.OpenList(True);
      CheckEquals(0, box.Popup.Panel.ControlOrigin.Y + box.Popup.Panel.Height
                     - box.ControlOrigin.Y, 'above it, where there is more room');
   finally
      form.Free;
   end;
end;

procedure TSearchBoxTests.RunAllTests;
begin
   Test_WhatATextKeeps;
   Test_AValueFromTheList;
   Test_FilledAsACombo;
   Test_FreeText;
   Test_TheListStandsUnderTheBox;
end;

end.
