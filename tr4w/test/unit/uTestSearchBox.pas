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
      procedure Test_TheListIsFilledAgainAsItOpens;
      procedure RefillWithABoxPluggedIn(Sender: TObject);
      procedure Test_EnteredOnAHiddenPage;
      procedure Test_FreeText;
      procedure Test_TheListStandsUnderTheBox;
      procedure Test_EveryBoxOfEveryFormIsNamed;
   end;

implementation

uses
   SysUtils, Classes, Forms, Controls, StdCtrls, LCLType, LMessages,
   uAppStrings,
   uSearchMatch,
   {$IFDEF WINDOWS}Windows,{$ENDIF}
   ExtCtrls,
   uInputCaption,
   uCommonValuesForm, uEditQSOForm, uExternalLoggersForm, uKeyerEditForm,
   uLogSearchForm, uNewContestForm, uPrefsForm, uRadioEditForm, uSetupWizardForm,
   uUnknownSubmodesForm,
   uExternalLoggerConfig,
   uSettingsLegacy, uTR4WConfigFile, uFileText, utils_text, VC,
   uTestShowOffScreen;

type
   (* The box's own key and leaving, as its edit raises them. *)
   TBoxAccess = class(TSearchBox);

(* By code point: TStringList.Sort is the locale's. *)
function CompareNames(aList: TStringList; aIndex1, aIndex2: integer): integer;
begin
   Result := CompareStr(aList[aIndex1], aList[aIndex2]);
end;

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

procedure TSearchBoxTests.RefillWithABoxPluggedIn(Sender: TObject);
var
   box: TSearchBox;
   chosen: string;
begin
   box := Sender as TSearchBox;
   chosen := box.Value;
   box.ClearItems;
   FillRadios(box);
   box.AddItem('YCCC SO2R box', 'YCCC');
   box.SelectValue(chosen);
end;

procedure TSearchBoxTests.Test_TheListIsFilledAgainAsItOpens;
var
   form: TForm;
   box: TSearchBox;
begin
   BeginTest('Test_TheListIsFilledAgainAsItOpens');
   Application.Initialize;
   FChanges := 0;
   form := TForm.CreateNew(nil);
   try
      box := TSearchBox.Create(form);
      box.Parent := form;
      FillRadios(box);
      box.SelectValue('TS890');
      box.OnChange := CountChange;
      box.OnOpening := RefillWithABoxPluggedIn;

      TypeIn(box, 'yccc');
      CheckEquals(0, Length(box.Shown), 'typing does not fill it');
      Press(box, VK_ESCAPE);
      Press(box, VK_F4);
      CheckEquals(5, Length(box.Shown), 'opening it does');
      CheckEquals('TS890', box.Value, 'the value stands');
      CheckEquals(0, FChanges, 'and nothing is told');
      Press(box, VK_ESCAPE);
      CheckEquals('Kenwood TS-890S', string(box.Text), 'left as it was');
   finally
      form.Free;
   end;
end;

procedure TSearchBoxTests.Test_EnteredOnAHiddenPage;
var
   form: TForm;
   page: TPanel;
   box: TSearchBox;
   raised: string;
begin
   BeginTest('a box told that it was entered while its page is hidden');
   Application.Initialize;
   raised := '';
   form := TForm.CreateNew(nil);
   try
      page := TPanel.Create(form);
      page.Parent := form;
      box := TSearchBox.Create(form);
      box.Parent := page;
      ShowOffScreen(form);
      page.Visible := False;
      try
         box.Perform(CM_ENTER, 0, 0);
      except
         on E: Exception do
            begin
            raised := string(E.Message);
            end;
      end;
      CheckEquals('', raised, 'takes no focus and raises nothing');
   finally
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
      (* A click on what takes no focus closes it; one on its own rows or on
        the box does not. *)
      Application.NotifyUserInputHandler(box.Popup.Grid, LM_LBUTTONDOWN);
      CheckTrue(box.Popup.IsOpen, 'a click in the list leaves it open');
      Application.NotifyUserInputHandler(box, LM_LBUTTONDOWN);
      CheckTrue(box.Popup.IsOpen, 'and so does one on the box');
      Application.NotifyUserInputHandler(page, LM_MOUSEMOVE);
      CheckTrue(box.Popup.IsOpen, 'and a mouse that only moves');
      Application.NotifyUserInputHandler(page, LM_LBUTTONDOWN);
      CheckFalse(box.Popup.IsOpen, 'a click on the page behind it closes it');
      CheckEquals('50', box.Value, 'and the value stays');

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

(* The forms' resources that hold a drop-down: every .lfm linked into this
  program, which is every one the unit tests reach. *)
function CollectBoxForms(hModule: TFPResourceHMODULE; lpType, lpName: PAnsiChar;
                         lParam: PtrInt): LongBool; stdcall;
var
   data: TResourceStream;
   bytes: AnsiString;
begin
   Result := True;
   if Is_IntResource(lpName) then
      begin
      Exit;
      end;
   data := TResourceStream.Create(hModule, string(AnsiString(lpName)), RT_RCDATA);
   try
      SetLength(bytes, data.Size);
      if data.Size > 0 then
         begin
         data.ReadBuffer(bytes[1], data.Size);
         end;
   finally
      data.Free;
   end;
   if (Copy(bytes, 1, 4) = 'TPF0') and (Pos(AnsiString('TSearchBox'), bytes) > 0) then
      begin
      TStringList(lParam).Add(UpperCase(string(AnsiString(lpName))));
      end;
end;

(* A SCREEN READER IS TOLD WHAT EVERY DROP-DOWN IS (issue 519). What has the
  focus is the edit INSIDE the box, so that is what must be named:

  - AccessibleName, which the LCL's win32, gtk2 and cocoa widget sets pass to
    nobody today;
  - on Windows, the window immediately above that edit, inside the box: a
    TInputCaption with the name, which is what UI Automation reads. Measured
    2026-12-23 on a window of its own: without it the edit's name is empty.

  Over the real forms, and a form with a drop-down that is not in the list
  below fails the first check. *)
procedure TSearchBoxTests.Test_EveryBoxOfEveryFormIsNamed;
var
   oldIni, dir: string;
   oldProvider: TActiveStoreProvider;
   wanted, seen: TStringList;
   boxes: integer;

   procedure CheckBox(const aForm: TCustomForm; const aBox: TSearchBox);
   var
      name, where: string;
      i: integer;
      sibling: TControl;
{$IFDEF WINDOWS}
      above: TWinControl;
{$ENDIF}
   begin
      Inc(boxes);
      where := aForm.ClassName + '.' + aBox.Name;
      if aForm is TfrmNewContest then
         begin
         (* A row's caption is the contest's, given when it asks. *)
         for i := 0 to aBox.Parent.ControlCount - 1 do
            begin
            sibling := aBox.Parent.Controls[i];
            if (sibling is TLabel) and (TLabel(sibling).FocusControl = aBox) then
               begin
               TLabel(sibling).Caption := 'State:';
               end;
            end;
         end;
      aBox.HandleNeeded;
      TBoxAccess(aBox).EditEnter;
      name := string(TBoxAccess(aBox).BaseEditor.AccessibleName);
      CheckTrue(name <> '', where + ': the edit has a name');
      CheckTrue((name = Trim(name)) and (Pos(':', name) = 0) and (Pos('&', name) = 0),
                where + ': as it is read, "' + name + '"');
{$IFDEF WINDOWS}
      TBoxAccess(aBox).BaseEditor.HandleNeeded;
      above := FindControl(GetWindow(TBoxAccess(aBox).BaseEditor.Handle, GW_HWNDPREV));
      CheckTrue(above is TInputCaption, where + ': a caption is the window above the edit');
      if above is TInputCaption then
         begin
         CheckEquals(name, string(above.Caption), where + ': with the name');
         CheckTrue(above.Visible and (above.Width = 0) and (above.Height = 0) and
                   (not above.TabStop), where + ': nothing to see, no Tab stop');
         end;
{$ENDIF}
   end;

   procedure Walk(const aForm: TCustomForm; const aParent: TWinControl);
   var
      i: integer;
   begin
      for i := 0 to aParent.ControlCount - 1 do
         begin
         if aParent.Controls[i] is TSearchBox then
            begin
            CheckBox(aForm, TSearchBox(aParent.Controls[i]));
            end
         else if aParent.Controls[i] is TWinControl then
            begin
            Walk(aForm, TWinControl(aParent.Controls[i]));
            end;
         end;
   end;

   procedure CheckForm(const aClass: TFormClass);
   var
      form: TForm;
      d: TExternalLoggerDefinition;
      before: integer;
   begin
      seen.Add(UpperCase(string(aClass.ClassName)));
      form := aClass.Create(nil);
      try
         form.OnClose := nil;
         form.OnCloseQuery := nil;
         if form is TExternalLoggersForm then
            begin
            (* World Radio League: its Logbook row is a drop-down made in code. *)
            TExternalLoggersForm(form).AutoLoadChoices := False;
            d := TExternalLoggerDefinition.Create;
            d.Name := 'WRL';
            d.ProviderId := 'WRL';
            TExternalLoggersForm(form).Config.Definitions.Add(d);
            TExternalLoggersForm(form).BeginEdit(d);
            end;
         before := boxes;
         Walk(form, form);
         CheckTrue(boxes > before, aClass.ClassName + ': its drop-downs were found');
      finally
         form.Free;
      end;
   end;

begin
   BeginTest('Test_EveryBoxOfEveryFormIsNamed');
   Application.Initialize;
   boxes := 0;
   oldIni      := CharBufferText(TR4W_INI_FILENAME);
   oldProvider := uSettingsLegacy.ActiveStoreProvider;
   dir := CombinePath(TempDirectory, 'tr4wboxnames_' + TGUID.NewGuid.ToString);
   wanted := TStringList.Create;
   seen   := TStringList.Create;
   try
      SetCharBuffer(TR4W_INI_FILENAME, CombinePath(dir, 'tr4w.ini'));
      if Pos(dir, TR4WConfigFileName) <> 1 then
         begin
         CheckTrue(False, 'the settings file was not redirected -- no form is built');
         Exit;
         end;
      CheckForm(TfrmCommonValues);
      CheckForm(TfrmEditQSO);
      CheckForm(TExternalLoggersForm);
      CheckForm(TfrmKeyerEdit);
      CheckForm(TfrmLogSearch);
      CheckForm(TPrefsForm);
      CheckForm(TRadioEditForm);
      CheckForm(TfrmSetupWizard);
      CheckForm(TfrmUnknownSubmodes);

      EnumResourceNames(HInstance, RT_RCDATA, @CollectBoxForms, PtrInt(wanted));
      wanted.CustomSort(CompareNames);
      seen.CustomSort(CompareNames);
      CheckEquals(string(wanted.CommaText), string(seen.CommaText),
                  'every form with a designed drop-down was judged');

      (* No drop-down in its .lfm: three made in code. *)
      CheckForm(TfrmNewContest);
   finally
      seen.Free;
      wanted.Free;
      uSettingsLegacy.ActiveStoreProvider := oldProvider;
      SetCharBuffer(TR4W_INI_FILENAME, oldIni);
      if DirectoryExists(dir) then
         begin
         DeleteFileIfExists(CombinePath(dir, 'tr4w.json'));
         RemoveDir(dir);
         end;
   end;
end;

procedure TSearchBoxTests.RunAllTests;
begin
   Test_EveryBoxOfEveryFormIsNamed;
   Test_WhatATextKeeps;
   Test_AValueFromTheList;
   Test_FilledAsACombo;
   Test_TheListIsFilledAgainAsItOpens;
   Test_EnteredOnAHiddenPage;
   Test_FreeText;
   Test_TheListStandsUnderTheBox;
end;

end.
