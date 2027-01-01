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
 Public License along with TR4W in GPL_License.TXT.
 If not, ref: http://www.gnu.org/licenses/gpl-3.0.txt
}
unit uMessagesListForm;
{$I ..\..\tr4w.inc}

{
  THE LIST OF COMMANDS PICKER, AS AN LCL FORM.  Phase 4b.

  Opened from the Program message editor's "List of commands" button: pick an
  embedded command, and the editor pastes it at the caret.

  THIS IS THE INNER HALF OF A NESTED PAIR, and converting it closes a gap the
  plan's recipe warns about. The recipe says convert inner before outer;
  d036b949 did the outer first, which left an LCL modal owning a Win32 one. That
  direction happens to be the SAFE one -- a Win32 DialogBox disables its owner,
  and the owner was the LCL form -- but it was untested nesting, and now there
  is none.

  THE RETURN VALUE IS THE CONTRACT. ShowMessagesList returns 1 when a command
  was chosen and the editor tests for exactly that before pasting. A form that
  returned mrOk would work only because LCL happens to define mrOk = 1; this
  returns 1 and 0 explicitly rather than relying on that.

  SORTED, and it matters: the list is displayed in alphabetical order, not the
  order the rows are added. The Win32 version created its listbox with
  LBS_SORT (TF.pas:1179) and therefore could not index the array by the
  selection -- it read the item's TEXT back and re-parsed it. This keeps that
  approach for the same reason.

  THE OTRSP, SPAN, MY_ AND PLAYMESSAGE COMMANDS ARE EACH ONE ROW WITH AN ARROW, which opens a menu of
  them beside it (NY4I, 2026-12-29; uProcessCommand.MESSAGE_ROW_GROUPS). That row is not
  a command itself.
}

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls, Menus, LCLType,
  uTR4WStrings;

type
  TfrmMessagesList = class(TForm)
    lstCommands: TListBox;
    lblBraces: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    mnuGroup: TPopupMenu;
    procedure HandleShow(Sender: TObject);
    procedure HandleClose(Sender: TObject; var Action: TCloseAction);
    procedure lstCommandsDblClick(Sender: TObject);
    procedure lstCommandsMouseUp(Sender: TObject; Button: TMouseButton;
                                 Shift: TShiftState; X, Y: integer);
    procedure lstCommandsKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
    procedure lstCommandsShowHint(Sender: TObject; HintInfo: PHintInfo);
    procedure btnOKClick(Sender: TObject);
    procedure btnCancelClick(Sender: TObject);
  private
    FPicked: boolean;
    procedure GroupItemClick(Sender: TObject);
    (* The group whose row is selected, or -1. *)
    function SelectedGroup: integer;
    procedure OpenSelectedGroup;
    procedure Capture(const aRow: string);
    function TryCapture: boolean;
  public
    procedure FillList;
    procedure FillGroupMenu(const aGroup: integer);
  end;

// the list of program messages, as a picker.
//
// THE SEAM established in Phase 1: the caller does not know what this is, only
// that the window opens.  Returns 1 when a command was chosen.
function ShowMessagesList: integer;

implementation

{$R *.lfm}

uses
  VC,               // TC_LIST_OF_COMMAND
  uProcessCommand,  // AddMessagePickerRows
  uMessagesList,    // GetInsertableCommand, LastSelectedCommand
  uMessageText,     // MessagePickerText -- a command goes in as {NAME}
  uMessagePreview,  // PickerRowHint, MessageWordValue -- issue 594
  LogWind,          // ActiveMode
  uAppStrings,      // SMessagesListBracesHint
  MainUnit, uAppLogger,         // logger
  uLCLFormHelpers,
  Log4D;

var
  frmMessagesList: TfrmMessagesList = nil;

procedure TfrmMessagesList.HandleShow(Sender: TObject);
begin

   Caption := string(TC_LIST_OF_COMMAND);
   (* UTF8Encode: the LCL's strings are UTF-8, and the hint is translated. *)
   lblBraces.Caption := UTF8Encode(SMessagesListBracesHint);

   FillList;
   FPicked := False;
   lstCommands.SetFocus;
end;

(* The row of a group: 'OTRSP = SO2R box ...' and the arrow of a menu that opens. *)
function GroupRow(const aGroup: integer): AnsiString;
begin
   Result := UTF8Encode(MESSAGE_ROW_GROUPS[aGroup] + '  ' + WideChar($25BA));
end;

procedure TfrmMessagesList.FillList;
var
   rows: TStringList;
   i: integer;
begin
   rows := TStringList.Create;
   lstCommands.Items.BeginUpdate;
   try
      lstCommands.Items.Clear;
      AddMessagePickerRows(rows);
      for i := 0 to rows.Count - 1 do
         begin
         if MessagePickerGroup(string(rows[i])) < 0 then
            begin
            lstCommands.Items.Add(rows[i]);
            end;
         end;
      for i := 0 to High(MESSAGE_ROW_GROUPS) do
         begin
         lstCommands.Items.Add(GroupRow(i));
         end;
   finally
      lstCommands.Items.EndUpdate;
      rows.Free;
   end;
end;

(* A menu shows no tooltip, so the value stands in the row: '   [TOM]'. *)
function ValueNow(const aWord: string): string;
var
   value: string;
begin
   Result := '';
   if MessageWordValue(aWord, ActiveMode, value) then
      begin
      if value = '' then
         begin
         value := '-';
         end;
      Result := '   [' + value + ']';
      end;
end;

(* THE ROW UNDER THE MOUSE, its value and where that is changed. CursorRect holds
  the tooltip to the row, so the next row asks again. *)
procedure TfrmMessagesList.lstCommandsShowHint(Sender: TObject; HintInfo: PHintInfo);
var
   at: integer;
begin
   at := lstCommands.ItemAtPos(HintInfo^.CursorPos, True);
   if at < 0 then
      begin
      HintInfo^.HintStr := '';
      Exit;
      end;
   HintInfo^.CursorRect := lstCommands.ItemRect(at);
   HintInfo^.HintStr := UTF8Encode(PickerRowHint(
      GetInsertableCommand(UTF8Decode(lstCommands.Items[at])), ActiveMode));
end;

procedure TfrmMessagesList.FillGroupMenu(const aGroup: integer);
var
   i: integer;
   item: TMenuItem;
begin
   mnuGroup.Items.Clear;
   for i := 0 to High(MESSAGE_CODES) do
      begin
      if MessagePickerGroup(MESSAGE_CODES[i]) = aGroup then
         begin
         item := TMenuItem.Create(mnuGroup);
         item.Caption := UTF8Encode(Trim(MESSAGE_CODES[i]) +
                                    ValueNow(GetInsertableCommand(MESSAGE_CODES[i])));
         item.OnClick := GroupItemClick;
         mnuGroup.Items.Add(item);
         end;
      end;
end;

function TfrmMessagesList.SelectedGroup: integer;
var
   i: integer;
begin
   Result := -1;
   if lstCommands.ItemIndex < 0 then
      begin
      Exit;
      end;
   for i := 0 to High(MESSAGE_ROW_GROUPS) do
      begin
      if lstCommands.Items[lstCommands.ItemIndex] = GroupRow(i) then
         begin
         Result := i;
         end;
      end;
end;

(* Beside the arrow at the end of the row. *)
procedure TfrmMessagesList.OpenSelectedGroup;
var
   row: TRect;
   at: TPoint;
begin
   if SelectedGroup < 0 then
      begin
      Exit;
      end;
   FillGroupMenu(SelectedGroup);
   row := lstCommands.ItemRect(lstCommands.ItemIndex);
   lstCommands.Canvas.Font := lstCommands.Font;
   at.X := row.Left + 8 + lstCommands.Canvas.TextWidth(lstCommands.Items[lstCommands.ItemIndex]);
   at.Y := row.Top;
   at := lstCommands.ClientToScreen(at);
   mnuGroup.PopUp(at.X, at.Y);
end;

procedure TfrmMessagesList.GroupItemClick(Sender: TObject);
begin
   Capture(string(TMenuItem(Sender).Caption));
   Close;
end;

procedure TfrmMessagesList.lstCommandsMouseUp(Sender: TObject; Button: TMouseButton;
   Shift: TShiftState; X, Y: integer);
begin
   if (Button = mbLeft) and (lstCommands.ItemAtPos(Point(X, Y), True) >= 0) then
      begin
      OpenSelectedGroup;
      end;
end;

(* As in a menu: the right arrow opens. *)
procedure TfrmMessagesList.lstCommandsKeyDown(Sender: TObject; var Key: word;
   Shift: TShiftState);
begin
   if (Key = VK_RIGHT) and (SelectedGroup >= 0) then
      begin
      Key := 0;
      OpenSelectedGroup;
      end;
end;

procedure TfrmMessagesList.HandleClose(Sender: TObject; var Action: TCloseAction);
begin
   Action := caHide;
end;

procedure TfrmMessagesList.Capture(const aRow: string);
begin
   (* A COMMAND IS INSERTED IN BRACES -- {MM_GRABLASTCALL} (2026-11-20), not
     as a bare name the operator then had to bracket with Ctrl+P Ctrl+C ...
     Ctrl+P Ctrl+D. A cryptic character or display row goes in as before. *)
   LastSelectedCommand := string(MessagePickerText(AnsiString(GetInsertableCommand(aRow))));
   FPicked := True;
end;

function TfrmMessagesList.TryCapture: boolean;
begin
   Result := (lstCommands.ItemIndex >= 0) and (SelectedGroup < 0);
   if not Result then
      begin
      Exit;
      end;

   // The ITEM'S TEXT, re-parsed: the list is sorted, so its index is no index
   // into the rows as they were added.
   Capture(string(lstCommands.Items[lstCommands.ItemIndex]));
end;

{ OK AND DOUBLE-CLICK ARE NOT THE SAME, and the difference is only visible with
  nothing selected.  In the Win32 original:

    OK           TryCapture, else `goto 1` -- which is EndDialog(hwnddlg, 0).
                 It CLOSED either way.
    double-click TryCapture, and nothing at all otherwise.  It stayed open.

  The first version of this form shared one Accept for both and returned early
  when nothing was selected, so OK stopped closing.  NY4I found it immediately:
  "ok with nothing selected does not close the form but cancel does".  The
  comment I wrote there -- "OK does nothing, exactly as before" -- asserted the
  behaviour instead of reading it; the original says otherwise three lines from
  where I was already looking. }
procedure TfrmMessagesList.lstCommandsDblClick(Sender: TObject);
begin
   if TryCapture then
      begin
      Close;
      end;
   // No selection, or a group: stays open.
end;

procedure TfrmMessagesList.btnOKClick(Sender: TObject);
begin
   if SelectedGroup >= 0 then
      begin
      OpenSelectedGroup;
      Exit;
      end;
   TryCapture;   // sets FPicked when there was a selection
   Close;        // closes either way
end;

procedure TfrmMessagesList.btnCancelClick(Sender: TObject);
begin
   Close;
end;

function ShowMessagesList: integer;
begin
   Result := 0;

   // The try/except is permanent and deliberate: under FPC an exception that
   // escapes into the main loop is a bare RTE with no class, and it takes the
   // contest log down with it.
   try
      if frmMessagesList = nil then
         begin
         frmMessagesList := TfrmMessagesList.Create(Application);
         end;

      // aParent is the Program message editor, which IS an LCL form now, so
      // Screen.DisableForms already covers it.  Going through the helper anyway
      // costs nothing (it no-ops on an already-disabled window) and keeps the
      // call correct if this picker is ever opened from somewhere still Win32.
      ShowModalOverWin32Parent(frmMessagesList);

      if frmMessagesList.FPicked then
         begin
         Result := 1;
         end;
   except
      on E: Exception do
         begin
         if logger <> nil then
            begin
            logger.Error('ShowMessagesList failed: ' + E.ClassName + ': ' + E.Message);
            end;
         end;
   end;
end;

end.
