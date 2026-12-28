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
unit uProgramMessageForm;
{$I ..\..\tr4w.inc}

{
  THE MEMORY PROGRAM FUNCTION BOX (Tools -> Program message), AS AN LCL FORM.
  Phase 4a, the second modal converted.

  Three buttons that choose WHICH message bank the list editor then opens.  It
  was a DialogBoxIndirectParam template with a CreateButton loop and a WM_COMMAND
  arm that switched on the control id; all of it is deleted, and each button has
  its own named handler.  NEVER BRANCH ON Sender -- that is the house rule, and
  a three-way id switch is exactly what it exists to prevent.

  A FOURTH BUTTON IMPORTS (issue #429, 2026-12-07): the CQ and exchange
  messages of an old .cfg file, and nothing else in it -- see
  uMessageImport. It is chosen and run after the box has gone, the same
  way as a bank's list.

  ORDERING IS PRESERVED AND IT MATTERS.  The original called EndDialog and THEN
  OpenListOfMessages, so the chooser was gone before the list appeared.  A
  handler here cannot call OpenListOfMessages directly without opening the list
  underneath a dialog that is still up, so the choice is recorded and
  ShowProgramMessage opens the list after ShowModal returns.

  ONE DELIBERATE COSMETIC CHANGE: the Win32 buttons carried BS_LEFT, so their
  captions were left-aligned.  An LCL TButton centres its caption and has no
  alignment property.  The captions are long sentences in wide buttons, so they
  are still perfectly readable, but they LOOK different -- flagged rather than
  hidden, because it is the kind of difference a bench tester should be told
  about rather than left to wonder at.  If it matters, the answer is a TBitBtn
  or an owner-drawn button, not a reversion.
}

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls,
  ExtCtrls,  // TBevel -- the line above the import button
  LCLType,   // VK_ESCAPE
  VC,   // MesWindowType -- named in the class declaration below, so it belongs
  uMessageImport,    // TMessageImportSource -- which import was chosen
  uTR4WStrings;
        // in the INTERFACE uses, not the implementation one

type
  TfrmProgramMessage = class(TForm)
    btnCQ: TButton;
    btnExchange: TButton;
    btnOther: TButton;
    (* A thin line, and more space, between the three D7 buttons and the
      import: it reads as a separate, newer thing (NY4I, 2026-12-07). *)
    bvlImportSeparator: TBevel;
    btnImport: TButton;
    (* The second source (issue #461): an earlier contest log. *)
    btnImportFromLog: TButton;
    procedure HandleShow(Sender: TObject);
    procedure HandleClose(Sender: TObject; var Action: TCloseAction);
    procedure HandleKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
    procedure btnCQClick(Sender: TObject);
    procedure btnExchangeClick(Sender: TObject);
    procedure btnOtherClick(Sender: TObject);
    procedure btnImportClick(Sender: TObject);
    procedure btnImportFromLogClick(Sender: TObject);
  private
    FChosen: boolean;
    (* Which import was chosen, if any: ShowProgramMessage runs it once this
      box has gone, as it opens the list for a bank. *)
    FImportChosen: TMessageImportSource;
    FAnyImportChosen: boolean;
    procedure ChooseBank(const aWindow: MesWindowType);
    procedure FitWidthToButtons;
  end;

// the program-message box (Tools -> Program message).
//
// THE SEAM established in Phase 1: the caller does not know what this is, only
// that the window opens.  This body changed when the dialog became an LCL form
// and nothing at any call site did.
procedure ShowProgramMessage;

implementation

{$R *.lfm}

uses
  Math,              // Max
  uLCLFormHelpers,   // ShowModalOverWin32Parent, ControlPreferredSize
  MainUnit, uAppLogger,    // MesWindow, OpenListOfMessages, logger
  uDialogs,          // OpenFileDlg -- the LCL TOpenDialog, one place
  uImportMessagesForm, // ShowImportMessagesPreview -- the operator chooses
  uPriorLogChooserForm, // ChoosePriorMessageLog -- the earlier log (issue #461)
  uAppStrings,       // SImportMessages*
  uFunctionKeys,     // ShowFMessages -- redraw after an import
  uAltP,             // DisplaymessagesList -- likewise
  LogWind,           // QuickDisplay -- the status line
  utils_text,        // LclText
  Log4D;

var
  frmProgramMessage: TfrmProgramMessage = nil;

procedure TfrmProgramMessage.HandleShow(Sender: TObject);
begin

   FChosen := False;
   FAnyImportChosen := False;
   FImportChosen := misCfgFile;

   // Captions come from the language constants rather than the designer, so the
   // existing translation mechanism still reaches them.  The ampersands are
   // accelerators in both worlds -- BS_LEFT buttons and LCL buttons read '&C'
   // the same way -- so C, E and O keep working as shortcuts.
   Caption            := RC_MEMPROGFUNC;
   btnCQ.Caption       := RC_PRESS_C;
   btnExchange.Caption := RC_PRESS_E;
   btnOther.Caption    := RC_PRESS_O;
   btnImport.Caption   := SImportMessagesButton;
   btnImportFromLog.Caption := SImportFromLogButton;

   FitWidthToButtons;
end;

(* THE BUTTONS ARE AutoSize, AND A TRANSLATION CAN OUTGROW THE WINDOW. Each
  caption is a sentence in a button that starts 30 px in; the window is made
  as wide as the widest button plus the same margin on the right. Asked of the
  widget set (GetPreferredSize), because the captions were assigned a moment
  ago and an AutoSize button may not have re-measured yet. On Windows English
  fits the designed 410 px, so nothing moves there. Never narrower than designed. *)
procedure TfrmProgramMessage.FitWidthToButtons;
var
   buttons: array[0..4] of TButton;
   need:    integer;
   pw, ph:  integer;
   i:       integer;
begin
   buttons[0] := btnCQ;
   buttons[1] := btnExchange;
   buttons[2] := btnOther;
   buttons[3] := btnImport;
   buttons[4] := btnImportFromLog;
   need := ClientWidth;
   for i := Low(buttons) to High(buttons) do
      begin
      ControlPreferredSize(buttons[i], pw, ph);
      need := Max(need, 2 * buttons[i].Left + Max(pw, buttons[i].Constraints.MinWidth));
      end;
   if need > ClientWidth then
      begin
      ClientWidth := need;
      end;
   (* The separator spans the same margins as the buttons, whatever width the
     window ended up. *)
   bvlImportSeparator.Width := ClientWidth - 2 * bvlImportSeparator.Left;
end;

procedure TfrmProgramMessage.HandleClose(Sender: TObject; var Action: TCloseAction);
begin
   Action := caHide;
end;

{ ESCAPE HAS TO BE ASKED FOR.  A Win32 DialogBox synthesises IDCANCEL from the
  Escape key -- which is how the original closed, via its `wParam = 2` arm -- and
  an LCL form does no such thing: Escape activates the button whose Cancel is
  True, and does nothing at all when there isn't one.
  
  This form is three choice buttons with no Cancel, so the path is KeyPreview
  plus this handler. Forms that DO have a Cancel button use that instead; see
  Lint-FormDefaults, which now refuses a designed form with no way out. }
procedure TfrmProgramMessage.HandleKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
begin
   if Key = VK_ESCAPE then
      begin
      Key := 0;
      Close;      // FChosen stays False, so no list opens -- as before
      end;
end;

procedure TfrmProgramMessage.ChooseBank(const aWindow: MesWindowType);
begin
   MesWindow := aWindow;
   FChosen := True;
   Close;
end;

procedure TfrmProgramMessage.btnCQClick(Sender: TObject);
begin
   ChooseBank(CQMsgWin);
end;

procedure TfrmProgramMessage.btnExchangeClick(Sender: TObject);
begin
   ChooseBank(ExMsgWin);
end;

procedure TfrmProgramMessage.btnOtherClick(Sender: TObject);
begin
   ChooseBank(OtherMsgWin);
end;

procedure TfrmProgramMessage.btnImportClick(Sender: TObject);
begin
   FAnyImportChosen := True;
   FImportChosen := misCfgFile;
   Close;
end;

procedure TfrmProgramMessage.btnImportFromLogClick(Sender: TObject);
begin
   FAnyImportChosen := True;
   FImportChosen := misContestLog;
   Close;
end;

(* THE OPERATOR'S HALF OF EITHER IMPORT, once a plan is read (issues #429 and
  #461): log what could not be taken, show the preview -- Cancel the default,
  and Cancel changes nothing -- and apply only the ticked messages. The status
  line says how many of each. Frees aPlan. *)
procedure PreviewAndApplyMessageImport(aPlan: TMessageImportPlan;
                                       const aFileName: string);
var
   applied: integer;
   i: integer;
begin
   try
      for i := 0 to aPlan.SkippedCount - 1 do
         begin
         logger.Info('[MessageImport] skipped %s', [aPlan.Skipped[i]]);
         end;

      if aPlan.ItemCount = 0 then
         begin
         logger.Info('[MessageImport] %s defines no messages', [aFileName]);
         QuickDisplay(UnicodeFormat(SImportMessagesDone, [0, 0, 0]));
         Exit;
         end;

      (* THE PREVIEW, AND THE OPERATOR'S CHOICE (NY4I, 2026-12-07). It
        replaces the OK/Cancel QuestionDlg, whose 'IsDefault' on Cancel was
        read (a literal in that array is a vtAnsiString -- measured with a
        probe program) and handed to the win32 task dialog as nDefaultButton
        = IDCANCEL, yet NY4I's screenshot showed OK as the default; why was
        not measured. The preview is a designed form: Cancel is its Default
        and Cancel button and holds the focus, so Enter and Esc cancel. *)
      if not ShowImportMessagesPreview(aPlan, aFileName) then
         begin
         logger.Info('[MessageImport] %s: cancelled, nothing changed', [aFileName]);
         Exit;
         end;

      applied := ApplyMessageImport(aPlan);
      logger.Info('[MessageImport] %s: %d message(s) imported (%d function-key, %d other ' +
                  'in the source), %d %s(s) skipped, %d not selected',
                  [aFileName, applied, aPlan.MemoryCount, aPlan.OtherCount,
                   aPlan.SkippedCount, ImportSourcePlaceWord(aPlan.Source),
                   aPlan.NotSelectedCount]);
      QuickDisplay(UnicodeFormat(SImportMessagesDone,
                                 [applied, aPlan.SkippedCount, aPlan.NotSelectedCount]));

      (* WHAT SHOWS THE MEMORIES, redrawn as the Alt-P editor's OK redraws
        them: the list of messages (its bank, MesWindow, in the active mode)
        and the function-key window's captions. Each does nothing when its
        window is not open. *)
      DisplaymessagesList(MesWindow, ActiveMode);
      ShowFMessages(0);
   finally
      aPlan.Free;
   end;
end;

(* IMPORT THE MESSAGES OF AN OLD .cfg (issue #429) -- uMessageImport does the
  work; this is the operator's half. Choose the file, read it whole (nothing
  applied), then the shared preview and apply. *)
procedure ImportMessagesFromCfgFile;
var
   fileName: string;
   plan: TMessageImportPlan;
begin
   if not OpenFileDlg(SImportMessagesDialogTitle,
                      TC_CONFIGURATION_FILE + ' (*.cfg)|*.cfg|' +
                      SImportMessagesAllFiles + ' (*)|*',
                      '', fileName, True) then
      begin
      Exit;
      end;

   if not ReadMessageImportFile(fileName, plan) then
      begin
      logger.Warn('[MessageImport] %s could not be read, or is empty -- nothing imported',
                  [fileName]);
      QuickDisplay(UnicodeFormat(SImportMessagesUnreadable, [ExtractFileName(fileName)]));
      Exit;
      end;

   PreviewAndApplyMessageImport(plan, fileName);
end;

(* IMPORT THE MESSAGES AN EARLIER CONTEST LOG RECORDS AS CHANGED (issue #461).
  The chooser lists the logs and reads the chosen one (a read that fails is
  shown there, and the operator chooses again); then the same preview and
  apply as a .cfg. Cancel in the chooser changes nothing. *)
procedure ImportMessagesFromContestLog;
var
   fileName: string;
   plan: TMessageImportPlan;
begin
   if not ChoosePriorMessageLog(plan, fileName) then
      begin
      logger.Info('[MessageImport] earlier log: cancelled, nothing changed');
      Exit;
      end;
   PreviewAndApplyMessageImport(plan, fileName);
end;

procedure ShowProgramMessage;
begin
   // The try/except is permanent and deliberate: under FPC an exception that
   // escapes into the main loop is a bare RTE with no class, and it takes the
   // contest log down with it.
   try
      if frmProgramMessage = nil then
         begin
         frmProgramMessage := TfrmProgramMessage.Create(Application);
         end;

      // THROUGH THE ONE DOOR, parent 0.  There is no raw Win32 parent to
      // disable here, but ShowModalOverWin32Parent is also where the main
      // window is made the owner and the form is centred over it -- see
      // OwnFormByMainWindow.  A bare ShowModal skips both.
      ShowModalOverWin32Parent(frmProgramMessage);

      // AFTER the chooser has gone, exactly as EndDialog-then-OpenListOfMessages
      // did.  Closing with the window button or Escape chooses nothing, and then
      // no list opens -- also as before.
      if frmProgramMessage.FChosen then
         begin
         OpenListOfMessages;
         end;
      if frmProgramMessage.FAnyImportChosen then
         begin
         if frmProgramMessage.FImportChosen = misContestLog then
            begin
            ImportMessagesFromContestLog;
            end
         else
            begin
            ImportMessagesFromCfgFile;
            end;
         end;
   except
      on E: Exception do
         begin
         if logger <> nil then
            begin
            logger.Error('ShowProgramMessage failed: ' + E.ClassName + ': ' + E.Message);
            end;
         end;
   end;
end;

end.
