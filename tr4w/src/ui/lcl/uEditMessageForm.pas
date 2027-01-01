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
unit uEditMessageForm;
{$I ..\..\tr4w.inc}

{
  THE PROGRAM MESSAGE EDITOR, AS AN LCL FORM.  Phase 4b.

  Reached from Alt-P: pick a function-key memory in the list, press Edit. The
  three fields come straight out of that list's row -- key name, message text,
  button caption -- and are applied on OK. ~~go back to the CONTEST .cfg~~: a
  contest is its SQLite file, and an edited memory is kept there (Q113, see
  SaveToConfig).

  THE FEATURE THIS DIALOG EXISTS FOR is not the text boxes, it is inserting CW
  CONTROL CHARACTERS into a message. Ctrl+P arms the escape, and the NEXT
  Ctrl+letter inserts that letter's control code -- Ctrl+P then Ctrl+A puts a #1
  in the text. Ctrl+P twice inserts #16, because the second press is already
  armed and falls through to the insert. That two-step latch is preserved
  exactly; it is the kind of thing an operator has in their fingers.

  WHAT THE CONTROL CHARACTERS ARE FOR, from the manual (NY4I, 2026-08-19),
  because the code nowhere says and it explains why this exists at all:

    <03> and <04> -- Ctrl+C and Ctrl+D -- BRACKET AN EMBEDDED COMMAND inside a
    CW message. Everything between them is run as a command sequence rather than
    keyed. The sample configuration has

        CQ CW MEMORY CONTROLF5=<03>SRS=PB1;<04>

    A command sequence therefore CANNOT CONTAIN A 4: the first one ends it.

  So Ctrl+P/Ctrl+C and Ctrl+P/Ctrl+D are the two combinations that actually
  matter here, and both work out of the arithmetic above -- Ord('C') - 64 = 3,
  Ord('D') - 64 = 4.

  NY4I: "I always edited the CFG file to add the <03> at the start and the <04>
  at the end", which is a fair verdict on how discoverable this is.

  REPLACED 2026-11-20: a command is written in curly braces as ordinary text
  (MM_GRABLASTCALL or SRS=PB1; between an open and a close brace -- not shown
  here, because this header is itself a brace comment), and the "List of
  commands" picker inserts it so (uMessageText). The bookends still work and are converted to braces
  when a memory is loaded; Ctrl+P stays for the other control characters. A
  brace word TR4W does not know is refused on OK.

  It used to need a whole subclassed window procedure (NewMsgEditProc) to see
  those keystrokes, and hand-spliced the character into a raw buffer with a
  reverse copy loop before calling SetWindowTextA. It is OnKeyDown and SelStart
  here.

  ~~THE .cfg WRITE STAYS A .cfg WRITE~~ -- there is no .cfg write any more:
  TR4W_CFG_FILENAME names the contest's SQLite file, and an accepted edit is
  committed to its message table on OK (ApplyAcceptedMessageEdit, R2,
  2026-10-23).
}

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls, LCLType,
  uTR4WStrings,
  utils_text;

type
  TfrmEditMessage = class(TForm)
    lblKeyName: TLabel;
    lblMessage: TLabel;
    lblCaption: TLabel;
    edtMessage: TEdit;
    edtCaption: TEdit;
    lblSends: TLabel;
    btnExchange: TButton;
    btnEditWav: TButton;
    btnOK: TButton;
    btnCancel: TButton;
    btnList: TButton;
    procedure HandleShow(Sender: TObject);
    procedure HandleClose(Sender: TObject; var Action: TCloseAction);
    procedure edtMessageChange(Sender: TObject);
    procedure edtMessageEnter(Sender: TObject);
    procedure edtMessageExit(Sender: TObject);
    procedure edtCaptionEnter(Sender: TObject);
    procedure edtCaptionExit(Sender: TObject);
    procedure edtMessageKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
    procedure btnExchangeClick(Sender: TObject);
    procedure btnListClick(Sender: TObject);
    procedure btnEditWavClick(Sender: TObject);
    procedure btnOKClick(Sender: TObject);
    procedure btnCancelClick(Sender: TObject);
    procedure HandleCloseQuery(Sender: TObject; var CanClose: boolean);
  private
    FRow: integer;              // the Alt-P list row being edited
    (* The message and caption as loaded, or as last saved: Escape, Cancel
      and the X ask only when they differ from it. *)
    FCleanSignature: AnsiString;
    FMessageSel: integer;       // caret position, remembered across focus loss
    FCaptionSel: integer;
    FAllowEscapes: boolean;     // armed by Ctrl+P -- see the unit header
    function SaveToConfig: boolean;
    function SaveForClose: boolean;
  end;

// the single-message editor.  Parent and message index both come from the
// caller (uAltP passes its own window and the selected message).
//
// THE SEAM established in Phase 1: the caller does not know what this is, only
// that the window opens. aRow is the Alt-P list row (FRow) -- an integer, not
// the Win32 dialog's lParam it once rode in (pointer audit 5.5, 2026-11-05).
procedure ShowEditMessage(const aRow: integer);

(* WHAT OK DOES, WITHOUT THE FORM -- R2, 2026-10-23. aKeyName is the Alt-P
  row's name ('CQ CW MEMORY F3', or a message template such as 'CQ
  EXCHANGE'); aText is the message with its escape characters already
  resolved. A function-key memory takes aCaption as well when aHasCaption
  (a template has no button, so no caption).

  Both fields are APPLIED first, and then the edit is RECORDED in the
  contest log and committed, once (uLogStore.LogStoreRecordContestStatement)
  -- so an accepted edit survives a crash, as D7's .cfg write did, and the
  text and caption are one row. Returns what the record returned: False when
  nothing was committed (no log being written, a template the operator has
  not stated, a batch run). Never raises. A plain procedure, so the test
  program drives the production path without a form. *)
function ApplyAcceptedMessageEdit(const aKeyName: AnsiString;
                                  const aText: AnsiString;
                                  aHasCaption: boolean;
                                  const aCaption: AnsiString): boolean;

(* DOES THIS EDIT FIT WHERE IT IS KEPT -- issue 302, 2026-11-12.

  A message and its caption hold 255 BYTES by a limit STATED IN CODE
  (MessageEditFits, and again in ApplyAcceptedMessageEdit), not by the width
  of a type; the keying path still cuts at 160 (SendCrypticMessage). It is
  255 bytes of the control's text
  -- fewer characters than that when the text is not ASCII. OK used to cut
  a longer one in silence; it is refused instead, and the dialog stays open.
  aText is the text AS IT WILL BE STORED, in bytes as the LCL holds them: for
  the caption that is the control's own text; for the message it is
  DeleteEscapeChars of it, where each control character is four bytes
  ('<03>'). A plain function so the test program can ask it. *)
const
   MESSAGE_EDIT_MAX_BYTES = 255;

function MessageEditFits(const aText: AnsiString): boolean;

(* WHAT THE OPERATOR IS TOLD when aText does not fit: '' when it does, else
  the translated message (the caption's wording when aIsCaption). Apart from
  the dialog so a test can read it without a modal. *)
function MessageEditRefusalText(const aText: AnsiString; aIsCaption: boolean): string;

(* WHAT THE OPERATOR IS TOLD when aText names a brace word TR4W does not know
  (uMessageText.FirstUnknownMessageWord): '' when every word is known. Apart
  from the dialog, like the length refusal, so a test can read it. *)
function MessageEditUnknownWordText(const aText: AnsiString): string;

(* WHAT THE OPERATOR IS TOLD when aText has {INACTIVE} or {INACTIVE_SWAP}
  after some text, where it does nothing (issue 545): '' otherwise. *)
function MessageEditRadioWordText(const aText: AnsiString): string;

(* WHAT THE OPERATOR IS TOLD when a SAVED message keys a name ('$' or '%',
  uMessageText.MessageUsesNameToken) and SAY HI is off, so the name will not
  be sent (2026-12-03): '' otherwise. The save is NOT refused. A pure
  function, so the test program can ask it without a dialog. *)
function MessageEditNameNeedsSayHiText(const aText: AnsiString;
                                       aSayHiEnabled: boolean): string;

(* THE ONE ROUTINE EVERY MESSAGE SAVE CALLS after the message is applied:
  shows MessageEditNameNeedsSayHiText for Settings.SayHi.Enable in a box,
  when it has anything to say. Never refuses and never undoes the save.
  aIsVoiceMessage: a Phone/FM message is a list of recordings
  (LogSend.SendCrypticDVPString), where '$' and '%' key nothing, so it is
  never warned about. *)
procedure WarnIfSavedMessageNameNeedsSayHi(const aText: AnsiString;
                                           aIsVoiceMessage: boolean);

implementation

{$R *.lfm}

uses
   uPlatformProcess,   // RunProgram / RunWindowsUtility -- the only launchers
  (* Windows is gone (2026-09-08): lParam on ShowEditMessage's signature was
    the only type wanted from it, and the CloseHandle was on a FILE handle.
    The lParam went too (pointer audit 5.5, 2026-11-05): the parameter is the
    row number it always carried. LCLType stays in the interface clause; see
    btnEditWavClick on what its THandle does to a bare THandle here. *)
  VC,             // RC_*, TC_*, MesWindow / OtherMsgWin, TR4W_CFG_FILENAME
  TF,             // Format, YesOrNo
  uCFG,           // CheckCommand -- the named message templates
  LogCW,          // TryApplyMessageCommand -- the function-key memories
  uLogStore,      // LogStoreRecordContestStatement -- an accepted edit, committed
  Tree,           // GetRealPath
  utils_file,     // tOpenFileForWrite, sWriteFile, GetRealPath, waveheader
  uSettingsModel, // Settings.Dvk.Recorder, Settings.Dvk.Path
  uMessagesList,  // ShowMessagesList, LastSelectedCommand
  uEditMessage,   // DeleteEscapeChars -- still this unit's own routine
  uAltP,          // DisplaymessagesList -- refresh after an edit
  uAltPForm,      // AltPRowText -- the row being edited
  LogWind,
  MainUnit, uAppLogger,       // ActiveMode, SetCommand, logger
  uLCLFormHelpers,
  Dialogs,        // MessageDlg -- the too-long refusal (issue 302)
  uAppStrings,    // SMessageEditTextTooLong / SMessageEditCaptionTooLong
  uMessageText,   // FirstUnknownMessageWord -- the brace words (2026-11-20)
  uMessagePreview, // MessagePreviewText -- what the message sends (issue 594)
  uSentExchangeForm, // OpenSentExchangeWindow -- where {EXCHANGE} is changed
  Log4D;

const
  MESSAGES_SECTION = 'Messages';

var
  frmEditMessage: TfrmEditMessage = nil;

procedure TfrmEditMessage.HandleShow(Sender: TObject);

  { THE VIEW IS ASKED, rather than its HWND read.  This was
    ListView_GetItemText into a fixed 512-byte stack buffer against the
    Alt-P list's raw handle -- which also silently truncated at 511 and
    could not tell an absent row from an empty cell. }

  function ColumnText(const aCol: integer): AnsiString;
  begin
     Result := AltPRowText(FRow, aCol);
  end;

begin

   Caption            := UTF8Encode(MessageWindowTitle(RC_PROGRMESS, MesWindow,
                                                       ActiveMode));
   lblMessage.Caption := string(RC_MESSAGE);
   lblCaption.Caption := string(RC_CAPTION);
   btnList.Caption    := string(TC_LIST_OF_COMMAND);
   btnEditWav.Caption := string(RC_EDIT_WORD);
   btnExchange.Caption := LclText(SSentExchangeChange);

   // Columns 0, 1 and 2 of the Alt-P row: key name, message, caption. The
   // Win32 version read them into controls 101, 102 and 103 with one loop over
   // `101 + i`, which is why they had to be consecutive ids.
   lblKeyName.Caption := ColumnText(0);
   edtMessage.Text    := ColumnText(1);
   (* Not left to the change: the same text again is none, and what it sends may
     have changed since. *)
   edtMessageChange(edtMessage);
   edtCaption.Text    := ColumnText(2);

   // The "other messages" bank has no function-key button, so it has no caption
   // to set.
   edtCaption.Enabled := MesWindow <> OtherMsgWin;

   // The WAV editor is a Phone-mode tool: it launches the DVK recorder on the
   // file named in the message.
   btnEditWav.Enabled := ActiveMode = Phone;

   FMessageSel   := 0;
   FCaptionSel   := 0;
   FAllowEscapes := False;
   FCleanSignature := ControlValuesSignature(Self);

   edtMessage.SetFocus;
end;

procedure TfrmEditMessage.HandleClose(Sender: TObject; var Action: TCloseAction);
begin
   Action := caHide;
end;

procedure TfrmEditMessage.edtMessageChange(Sender: TObject);
begin
   lblSends.Caption := UTF8Encode(MessagePreviewText(edtMessage.Text, ActiveMode));
   btnExchange.Visible := MessageSendsExchange(edtMessage.Text, ActiveMode);
end;

{ The caret position is remembered per field across focus loss, because the
  "List of commands" button STEALS FOCUS before it can be used -- the inserted
  command has to land where the caret was, not where it ended up. The Win32
  version did this with EN_SETFOCUS / EN_KILLFOCUS and an EM_GETSEL into a
  SelPos array indexed by control id. }
procedure TfrmEditMessage.edtMessageEnter(Sender: TObject);
begin
   edtMessage.SelStart := FMessageSel;
end;

procedure TfrmEditMessage.edtMessageExit(Sender: TObject);
begin
   FMessageSel := edtMessage.SelStart;
end;

procedure TfrmEditMessage.edtCaptionEnter(Sender: TObject);
begin
   edtCaption.SelStart := FCaptionSel;
end;

procedure TfrmEditMessage.edtCaptionExit(Sender: TObject);
begin
   FCaptionSel := edtCaption.SelStart;
end;

procedure TfrmEditMessage.edtMessageKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
var
  at: integer;
  s: string;
begin
   if not (ssCtrl in Shift) then
      begin
      Exit;
      end;

   if Key = VK_CONTROL then
      begin
      Exit;      // the modifier itself, not a combination
      end;

   // Ctrl+P ARMS the escape rather than inserting one -- unless it is already
   // armed, in which case it falls through and inserts #16 like any other
   // letter. Two-step, and preserved exactly; see the unit header.
   if (Key = Ord('P')) and (not FAllowEscapes) then
      begin
      FAllowEscapes := True;
      Key := 0;
      Exit;
      end;

   if not FAllowEscapes then
      begin
      // UNARMED Ctrl+V is a paste, and the original blocked it: a pasted
      // control character would defeat the escape mechanism.  ARMED Ctrl+V is
      // an escape like any other and inserts #22, which is why this test is
      // here and not before the arming check -- putting it first (as the first
      // draft did) silently removed one of the 26 escapes.
      if Key = Ord('V') then
         begin
         Key := 0;
         end;
      Exit;
      end;

   if (Key < Ord('A')) or (Key > Ord('Z')) then
      begin
      Exit;
      end;

   // Insert the control code at the caret. The original spliced it into a raw
   // buffer with a reverse copy loop and then SetWindowTextA'd the whole field;
   // a string and SelStart say the same thing.
   at := edtMessage.SelStart;
   s  := edtMessage.Text;
   Insert(Char(Key - 64), s, at + 1);
   edtMessage.Text     := s;
   edtMessage.SelStart := at + 1;

   FAllowEscapes := False;
   Key := 0;
end;

procedure TfrmEditMessage.btnExchangeClick(Sender: TObject);
begin
   OpenSentExchangeWindow;
   edtMessageChange(edtMessage);
   edtMessage.SetFocus;
end;

procedure TfrmEditMessage.btnListClick(Sender: TObject);
begin
   // FMessageSel was saved by OnExit when this button took the focus, so it
   // still holds the caret position in the message field.
   if ShowMessagesList <> 1 then
      begin
      Exit;
      end;

   edtMessage.SelStart  := FMessageSel;
   edtMessage.SelLength := 0;
   edtMessage.SelText   := string(LastSelectedCommand);
   edtMessage.SetFocus;
end;

procedure TfrmEditMessage.btnEditWavClick(Sender: TObject);
var
  msg: string;
  path: AnsiString;
  (* System.THandle, QUALIFIED, and it has to be (2026-09-08).

    This unit names LCLType, which REDECLARES `THandle = type PtrUInt` -- with
    Lazarus's own deprecation note, "Use TLCLHandle instead of this redefined
    THandle". LCLType sits after SysUtils in the clause above, so a bare
    THandle here is the LCL's, while utils_file.tOpenFileForWrite takes the
    RTL's. Same spelling, different type, and on 32-bit Windows the same width,
    so nothing said a word until an x86_64 target did.

    This one IS a file handle -- tOpenFileForWrite / sWriteFile / FileClose --
    so the RTL's is the type that is actually wanted. *)
  h: TFileHandle;
  cmd: array[0..511] of AnsiChar;
begin
   msg := edtMessage.Text;

   // The message must NAME a .WAV file. The original tested the last four bytes
   // against the integer 1447122734, which is '.WAV' read little-endian --
   // correct, and unreadable. A suffix comparison says the same thing.
   if (Length(msg) < 5) or (not SameText(Copy(msg, Length(msg) - 3, 4), '.WAV')) then
      begin
      Exit;
      end;

   if Settings.Dvk.Recorder = '' then
      begin
      SetCommand('DVP RECORDER');
      Exit;
      end;

   (* tree.GetRealPath joins our own bytes to our own path; nothing here is
     a Win32 boundary, so there is no ANSI code page in the question. *)
   path := AnsiString(GetRealPath(msg));

   if not SysUtils.FileExists(path) then
      begin
      if YesOrNo(TC_THIS_FILE_DOES_NOT_EXIST) = IDNO then
         begin
         Exit;
         end;
      // An empty but VALID wav: the recorder is handed a file with a header
      // rather than a missing one.
      if tOpenFileForWrite(h, string(path)) then
         begin
         sWriteFile(h, waveheader, Length(waveheader));
         FileClose(h);   { a FILE handle -- tOpenFileForWrite above }
         end;
      end;

   RunProgram(Settings.Dvk.Recorder, [path]);
end;

(* ONE FIELD OF AN ACCEPTED EDIT, APPLIED. Nothing is written here; see
  ApplyAcceptedMessageEdit. *)
procedure ApplyMessageField(const aKey: AnsiString; const aCheckValue: AnsiString);
var
   k: ShortString;
begin
   // TWO SPELLINGS OF THE SAME KEY, DELIBERATELY, AND THIS IS WHERE IT BIT.
   //
   // WritePrivateProfileStringA wanted a NULL-TERMINATED PAnsiChar (that write
   // is gone -- see below).  CheckCommand takes the ShortString itself: until
   // 2026-09-15 it was handed @k, the address of the length byte, typed as
   // PAnsiChar -- so passing it the other layout was silent corruption. It
   // is a type error now.
   //
   // NY4I found exactly that: `id := ShortString(caption)` sets the length
   // byte and leaves NO terminator, so @id[1] ran past the text into stale
   // stack bytes and the .cfg got
   //     CQ CW MEMORY F5<A4><AE>6w=<01>
   // -- a brand new key rather than an edit of the real one, which is why the
   // memory "showed up differently". Same defect class as the radio-name
   // overrun (56a8ae97); the Win32 original avoided it only by accident,
   // because GetDlgItemTextA null-terminates what it writes.
   k := ShortString(aKey);

   (* APPLIED HERE, PERSISTED BY THE LOG.

     An INI write to TR4W_CFG_FILENAME stood here, and that name is a .db
     now -- so it asked Windows to parse a SQLite database as an INI and
     rewrite it. Slow enough to freeze the program and no business being
     attempted at all.

     WHERE AN EDIT IS KEPT NOW, AND THIS COMMENT ONCE GOT IT WRONG. It said
     the log's `message` table was "where they come back from". Nothing read
     that table back (Q113, found 2026-10-17), so an edited memory was lost
     at every restart -- which D7 never did: its dialog wrote the edit to the
     contest .cfg's [Messages] section and the next start applied it.

     FIXED 2026-10-23 (Q113), IN THE LOG. TryApplyMessageCommand below
     applies the edit and LATCHES it as the operator's statement (LogCW,
     the Q9 latch, both banks and the caption). ApplyAcceptedMessageEdit
     then writes that key's row -- text, caption, edited -- to the log's
     `message` table and COMMITS it, the moment OK is pressed, as D7 wrote
     its .cfg (R2; it had waited for the capture at close, so a crash lost
     it). At the next open uLogStore.RestoreEditedMessageMemories puts back
     ONLY the edited rows, after the contest has built its defaults. An
     unedited memory is not restored -- the contest builds it afresh, from
     today's MY STATE.

     So the memory is applied now and kept by the log, and the file that
     used to hold it is not a file this program writes. *)
   (* TRUSTED, so aApplyJSONOwned IS TRUE -- and it has to be as of
     2026-09-12, when the eight "other message" templates left CFGCA
     for Settings.Messages.

     CheckCommand's migrated arm ACCEPTS AND IGNORES a value from an
     untrusted caller, which is the guard that stops a stale tr4w.ini
     overriding settings/tr4w.json. This dialog is not a stale file --
     it is the operator typing the message -- so without the flag an
     Alt-P edit of the CQ exchange would be silently discarded, exactly
     as Preferences would be without ApplyAndStoreCommand's own True.

     IT ALSO FIXES THE FIVE THAT WERE ALREADY BROKEN: QUICK QSL CW
     MESSAGE and its four siblings were csJSON rows, and csJSON has
     carried the same guard for longer -- so editing a quick QSL here
     has been doing nothing at all. *)
   (* THE FUNCTION-KEY MEMORIES GO STRAIGHT TO THE PARSER -- 2026-09-14.

     This dialog edits two different things and the key tells them apart: a
     MEMORY ('CQ CW MEMORY CONTROLF5') and a named message template ('CQ
     EXCHANGE', which is a property on Settings.Messages).

     The memory used to reach LogCW by being dressed up as a config line and
     pushed through CheckCommand's pattern arm -- an operator's keystroke
     taking the shape of a file. LogCW.TryApplyMessageCommand IS that parser,
     moved to sit beside the setters it calls, so the dialog asks it
     directly and the arm could be deleted.

     IT ANSWERS FALSE for a name that is not a memory, and the template path
     below is unchanged: CheckCommand resolves it against the settings
     object, with aApplyJSONOwned TRUE because this is the operator typing,
     not a stale file. *)
   if not TryApplyMessageCommand(k, aCheckValue) then
      begin
      CheckCommand(k, aCheckValue, True);
      end;
end;

function ApplyAcceptedMessageEdit(const aKeyName: AnsiString;
                                  const aText: AnsiString;
                                  aHasCaption: boolean;
                                  const aCaption: AnsiString): boolean;
begin
   (* THE 255-BYTE LIMIT IS STATED HERE, NOT LEFT TO THE TYPE (NY4I,
     2026-12-07). These were ShortStrings, which cut at 255 silently and
     only because of what a ShortString is; a caller that skipped
     MessageEditFits would have been truncated without a word. The dialog
     refuses an over-long edit before it gets here, so this is the second
     line: refuse, say so, apply nothing. *)
   if (not MessageEditFits(aText)) or
      (aHasCaption and (not MessageEditFits(aCaption))) then
      begin
      logger.Error('[EditMessage] %s: text %d bytes, caption %d bytes; a message ' +
                   'holds %d -- not applied',
                   [string(aKeyName), Length(aText), Length(aCaption),
                    MESSAGE_EDIT_MAX_BYTES]);
      Result := False;
      Exit;
      end;

   ApplyMessageField(aKeyName, aText);

   (* AN EMPTY CAPTION IS PASSED ON AS AN EMPTY VALUE. A nil stood here once,
     and told the INI write to DELETE the key rather than write a blank one.
     That write is gone. *)
   if aHasCaption then
      begin
      ApplyMessageField(aKeyName + AnsiString(' CAPTION'), aCaption);
      end;

   (* THE USER-ACTION BOUNDARY: both fields are in force, so the key is
     recorded once -- one row, one commit. NOT in ApplyMessageField and NOT
     in TryApplyMessageCommand, which apply one field each: recording there
     would commit the text without its caption. A template ('CQ EXCHANGE')
     goes down the same call and is recorded by the contest-statement rule,
     as the close capture would record it. *)
   Result := LogStoreRecordContestStatement(string(aKeyName));
end;

function MessageEditFits(const aText: AnsiString): boolean;
begin
   Result := Length(aText) <= MESSAGE_EDIT_MAX_BYTES;
end;

function MessageEditRefusalText(const aText: AnsiString; aIsCaption: boolean): string;
begin
   Result := '';
   if MessageEditFits(aText) then
      begin
      Exit;
      end;
   (* UnicodeFormat, not TF's or SysUtils' Format: both take AnsiStrings. *)
   if aIsCaption then
      begin
      Result := UnicodeFormat(SMessageEditCaptionTooLong,
                             [Length(aText), MESSAGE_EDIT_MAX_BYTES]);
      end
   else
      begin
      Result := UnicodeFormat(SMessageEditTextTooLong,
                             [Length(aText), MESSAGE_EDIT_MAX_BYTES]);
      end;
end;

function MessageEditUnknownWordText(const aText: AnsiString): string;
var
   word: AnsiString;
begin
   Result := '';
   word := FirstUnknownMessageWord(aText);
   if word = '' then
      begin
      Exit;
      end;
   Result := UnicodeFormat(SMessageEditUnknownWord, [string(word)]);
end;

function MessageEditRadioWordText(const aText: AnsiString): string;
var
   word: AnsiString;
begin
   Result := '';
   word := FirstMisplacedRadioWord(aText);
   if word = '' then
      begin
      Exit;
      end;
   Result := UnicodeFormat(SMessageRadioWordNotFirst, [string(word)]);
end;

function MessageEditNameNeedsSayHiText(const aText: AnsiString;
                                       aSayHiEnabled: boolean): string;
begin
   Result := '';
   if aSayHiEnabled then
      begin
      Exit;
      end;
   if not MessageUsesNameToken(aText) then
      begin
      Exit;
      end;
   Result := SMessageEditNameNeedsSayHi;
end;

procedure WarnIfSavedMessageNameNeedsSayHi(const aText: AnsiString;
                                           aIsVoiceMessage: boolean);
var
   warning: string;
begin
   if aIsVoiceMessage then
      begin
      Exit;
      end;
   warning := MessageEditNameNeedsSayHiText(aText, Settings.SayHi.Enable);
   if warning = '' then
      begin
      Exit;
      end;
   logger.Info('[EditMessage] saved a message that keys a name ' +
               'while Say Hi is off -- the name will not be sent');
   MessageDlg(LclText(warning), mtInformation, [mbOK], 0);
end;

function TfrmEditMessage.SaveToConfig: boolean;
var
  stored: AnsiString;
  refusal: string;
begin
   (* REFUSED, NOT CUT (issue 302). The conversion below keeps 255 bytes and
     drops the rest without a word. The operator is told why in a warning
     box; then the field that is too long gets the focus, and the dialog
     stays open, so nothing typed is lost. The log line stays too.

     WHAT MUST FIT IS THE STORED SPELLING, not what was typed: each control
     character is stored as four bytes ('<03>'), so the message is expanded
     FIRST and the expansion is what is checked and saved. Checked on the
     typed text, 250 letters and two control characters passed at 252 and
     expanded to 258. *)
   Result := False;
   stored := DeleteEscapeChars(edtMessage.Text);

   (* A WORD IN BRACES TR4W DOES NOT KNOW IS REFUSED, and named (NY4I,
     2026-11-20) -- at send it would be skipped, so saving it would only
     store a message that does not do what it says. Same shape as the
     too-long refusal below: a warning, the focus back, the dialog open. *)
   refusal := MessageEditUnknownWordText(stored);
   if refusal <> '' then
      begin
      logger.Warn('[EditMessage] %s: the message names {%s}, which is no command ' +
                  'or token -- not saved, the dialog stays open',
                  [lblKeyName.Caption, FirstUnknownMessageWord(stored)]);
      MessageDlg(LclText(refusal), mtWarning, [mbOK], 0);
      edtMessage.SetFocus;
      Exit;
      end;

   (* THE SAME for a word that chooses the radio and is not first. *)
   refusal := MessageEditRadioWordText(stored);
   if refusal <> '' then
      begin
      logger.Warn('[EditMessage] %s: {%s} is not at the start of the message ' +
                  '-- not saved, the dialog stays open',
                  [lblKeyName.Caption, FirstMisplacedRadioWord(stored)]);
      MessageDlg(LclText(refusal), mtWarning, [mbOK], 0);
      edtMessage.SetFocus;
      Exit;
      end;

   refusal := MessageEditRefusalText(stored, False);
   if refusal <> '' then
      begin
      logger.Warn('[EditMessage] %s: the message is %d bytes and a message ' +
                  'holds %d -- not saved, the dialog stays open',
                  [lblKeyName.Caption, Length(stored),
                   MESSAGE_EDIT_MAX_BYTES]);
      MessageDlg(LclText(refusal), mtWarning, [mbOK], 0);
      edtMessage.SetFocus;
      Exit;
      end;
   refusal := MessageEditRefusalText(edtCaption.Text, True);
   if refusal <> '' then
      begin
      logger.Warn('[EditMessage] %s: the caption is %d bytes and a caption ' +
                  'holds %d -- not saved, the dialog stays open',
                  [lblKeyName.Caption, Length(edtCaption.Text),
                   MESSAGE_EDIT_MAX_BYTES]);
      MessageDlg(LclText(refusal), mtWarning, [mbOK], 0);
      edtCaption.SetFocus;
      Exit;
      end;
   Result := True;

   (* NO FILE IS WRITTEN HERE -- neither the contest .cfg nor tr4w.ini. The
     edit is applied, and committed to the contest log
     (ApplyAcceptedMessageEdit), which states the 255-byte limit itself. *)

   (* NO CAPTION FOR AN "OTHER" MESSAGE: it has no function-key button.

     THE RESULT IS NOT SHOWN AGAIN HERE, AND THAT IS A CHOICE (2026-10-23).
     False means the edit is in force for this session and NOT saved in the
     log, which is not the same thing as saved -- and the store already says
     so: a failed commit disables the store and puts "THE CONTEST LOG IS NOT
     BEING SAVED" in front of the operator once (uLogStore.Disable), and an
     already-disabled store logs that the edit holds for this session only. A
     second dialog here would repeat the first on every later edit. False is
     also the ordinary answer for a message template the operator has not
     stated, which is no failure at all. *)
   ApplyAcceptedMessageEdit(AnsiString(lblKeyName.Caption), stored,
                            MesWindow <> OtherMsgWin,
                            AnsiString(edtCaption.Text));

   (* SAVED, AND THEN TOLD (2026-12-03): a message keying a name while SAY
     HI is off is kept, and the operator learns the name will not go out.
     The Alt-P bank follows ActiveMode (see HandleShow's title). *)
   WarnIfSavedMessageNameNeedsSayHi(stored, ActiveMode in [Phone, FM]);
end;

procedure TfrmEditMessage.btnOKClick(Sender: TObject);
begin
   (* A REFUSED EDIT KEEPS THE DIALOG OPEN (issue 302) -- see SaveToConfig. *)
   if not SaveToConfig then
      begin
      Exit;
      end;
   DisplaymessagesList(MesWindow, ActiveMode);
   (* Saved, so clean: the Close below must not ask. *)
   FCleanSignature := ControlValuesSignature(Self);
   Close;
end;

procedure TfrmEditMessage.btnCancelClick(Sender: TObject);
begin
   Close;
end;

(* ESCAPE, CANCEL AND THE X ASK when the message or its caption was edited
  (NY4I, 2026-12-04). Save is OK's: a refused message keeps the dialog. *)
procedure TfrmEditMessage.HandleCloseQuery(Sender: TObject; var CanClose: boolean);
begin
   CanClose := MayCloseWithChanges(ControlValuesSignature(Self) <> FCleanSignature,
                                   Caption, SaveForClose, nil);
end;

function TfrmEditMessage.SaveForClose: boolean;
begin
   Result := SaveToConfig;
   if Result then
      begin
      DisplaymessagesList(MesWindow, ActiveMode);
      end;
end;

procedure ShowEditMessage(const aRow: integer);
begin
   // The try/except is permanent and deliberate: under FPC an exception that
   // escapes into the main loop is a bare RTE with no class, and it takes the
   // contest log down with it.
   try
      if frmEditMessage = nil then
         begin
         frmEditMessage := TfrmEditMessage.Create(Application);
         end;

      frmEditMessage.FRow := aRow;

      ShowModalOverWin32Parent(frmEditMessage);
   except
      on E: Exception do
         begin
         if logger <> nil then
            begin
            logger.Error('ShowEditMessage failed: ' + E.ClassName + ': ' + E.Message);
            end;
         end;
   end;
end;

end.
