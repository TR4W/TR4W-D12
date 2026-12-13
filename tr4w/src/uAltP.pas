{
 Copyright Dmitriy Gulyaev UA4WLI 2015.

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
 unit uAltP;
{$I tr4w.inc}

interface

uses
  SysUtils,   { Format -- replaced TF.Format/wsprintfA }
  TypInfo,    { GetEnumName -- log enums by NAME, never by ordinal }
  Tree,
  LogCW,
  TF,
  VC,
  uEditMessage,
  LCLType,
  LogWind,
  uTR4WStrings;

(* TWO TABLES OF POINTERS DELETED, 2026-09-12.

  NY4I: "do not keep any table of pointers" and "move to strings" -- and, of
  the arrangement that was here: "that was an artifact of prior
  implementation."

  WHAT WAS HERE. OthermessagesArray held nine rows of
  (command format, ^ShortString, ^ShortString) -- the address of a message
  global, dereferenced as omCWMessage^ to read it. OtherShortMessagesArray
  held four rows of (command, PAnsiChar) into the single-character short
  memories. Both are CFGCA's shape in miniature: a hand-typed table whose
  entries the compiler cannot check against what they point at.

  IT HAD ALREADY DRIFTED, which is the argument rather than tidiness. The
  table listed TAIL END %s MESSAGE, and that command's CFGCA row was
  COMMENTED OUT -- so the editor offered a message the config vocabulary no
  longer had. Two tables naming the same nine things, and they disagreed.
  Naming the globals directly means the compiler checks every one. (The
  tail-end row itself was removed 2026-11-22, issue 60.)

  AND IT IS WHAT BLOCKS Str40 FROM BECOMING string. MessagePointer is
  ^ShortString; changing the globals' type with this table in place would
  either not compile or, worse, still compile. *)

procedure DisplaymessagesList(mt: MesWindowType; MessageMode: ModeType);
procedure EditMessage;

(* THE TITLE OF THE MESSAGE LIST AND OF THE MESSAGE EDITOR (issue 394):
  aBase, then which set of messages and which mode, as
  'List of messages: CQ (CW)'. The mode is the one whose memories
  DisplaymessagesList shows: CW, DIG for digital's own CQ/EX banks (issue
  #460; its OTHER messages are still the CW ones), anything else SSB. *)
function MessageWindowTitle(const aBase: string; aWindow: MesWindowType;
                            aMode: ModeType): string;

const
  (* Eight since 2026-11-22: the ninth row, TAIL END %s MESSAGE, went with
    the tail-end feature (issue 60; the names are in uCFG.RETIRED_COMMANDS). *)
  NumberOfOtherMessages      = 8;
  NumberOfOtherShortMessages = 4;

(* The command NAME is still a table -- it is data, and a format string with
  one %s in it. What is gone is the table of ADDRESSES beside it. *)
function OtherMessageCommandFormat(aIndex: integer): AnsiString;

(* The message ITSELF, by index and mode, naming each global directly so the
  compiler checks the pairing. AnsiString and not string: every one of these
  globals is a ShortString, so widening here is free where a UTF-16 return
  would narrow again at the caller. *)
function OtherMessageText(aIndex: integer; aMode: ModeType): AnsiString;

function ShortMessageCommand(aIndex: integer): AnsiString;
function ShortMessageText(aIndex: integer): AnsiString;

var

  flashreminder                         : boolean;
  LastSelectedMessage                   : integer;
  // Row to pre-select when the dialog next opens (0 = F1, the historical
  // default). A caller -- e.g. right-click on a function-key button -- sets
  // this just before OpenListOfMessages to jump straight to that key; the
  // dialog consumes and resets it on WM_INITDIALOG. Issue #1001.
  InitialAltPSelection                  : integer;


// the Alt-P programmable-message window.
//
// THE SEAM for the Win32-to-LCL migration (Phase 1, 2026-08-17): the caller
// no longer knows this is a Win32 modal dialog, only that the window opens.
// When the dialog becomes an LCL form, this body changes and nothing else
// does. Deliberately here, in the unit that owns the DlgProc, rather than at
// the call site.
procedure ShowAltP;

implementation


uses MainUnit,
  uSettingsModel,   { Settings.Messages, Settings.Cw -- the message templates }
  uAltPForm;   { the view -- see ShowAltP }

function MessageWindowTitle(const aBase: string; aWindow: MesWindowType;
                            aMode: ModeType): string;
var
   setName: string;
   modeName: string;
begin
   case aWindow of
      CQMsgWin:
         begin
         setName := 'CQ';   (* the same word in every language TR4W ships *)
         end;
      ExMsgWin:
         begin
         setName := TC_MESSAGESETEXCHANGE;
         end;
   else
      begin
      setName := TC_MESSAGESETOTHER;
      end;
   end;
   (* DIGITAL HAS ITS OWN CQ AND EX BANKS SINCE ISSUE #460, named by the
     .cfg spelling 'DIG' (not translated, like 'CW' and 'SSB'). The OTHER
     messages have no digital set: digital still shows the CW ones. *)
   if (aMode = Digital) and (aWindow <> OtherMsgWin) then
      begin
      modeName := 'DIG';
      end
   else if aMode in [CW, Digital] then
      begin
      modeName := 'CW';
      end
   else
      begin
      modeName := 'SSB';
      end;
   Result := aBase + ': ' + setName + ' (' + modeName + ')';
end;

function OtherMessageCommandFormat(aIndex: integer): AnsiString;
begin
   case aIndex of
      0: Result := 'CALL OK NOW %s MESSAGE';
      1: Result := 'CQ %s EXCHANGE';
      2: Result := 'CQ %s EXCHANGE NAME KNOWN';
      3: Result := 'QSL %s MESSAGE';
      4: Result := 'QSO BEFORE %s MESSAGE';
      5: Result := 'QUICK QSL %s MESSAGE';
      6: Result := 'REPEAT S&P %s EXCHANGE';
      7: Result := 'S&P %s EXCHANGE';
   else
      Result := '';
   end;
end;

function OtherMessageText(aIndex: integer; aMode: ModeType): AnsiString;
begin
   Result := '';
   if aMode = Phone then
      begin
      case aIndex of
         0: Result := UTF8Encode(Settings.Messages.CallOkNowSsb);
         1: Result := UTF8Encode(Settings.Messages.CqExchangeSsb);
         2: Result := UTF8Encode(Settings.Messages.CqExchangeSsbNameKnown);
         3: Result := UTF8Encode(Settings.Messages.QslSsb);
         4: Result := UTF8Encode(Settings.Messages.QsoBeforeSsb);
         5: Result := UTF8Encode(Settings.Messages.QuickQslSsb);
         6: Result := UTF8Encode(Settings.Messages.RepeatSpExchangeSsb);
         7: Result := UTF8Encode(Settings.Messages.SpExchangeSsb);
         end;
      end
   else
      begin
      case aIndex of
         0: Result := UTF8Encode(Settings.Messages.CallOkNowCw);
         1: Result := UTF8Encode(Settings.Messages.CqExchangeCw);
         2: Result := UTF8Encode(Settings.Messages.CqExchangeCwNameKnown);
         3: Result := UTF8Encode(Settings.Messages.QslCw);
         4: Result := UTF8Encode(Settings.Messages.QsoBeforeCw);
         5: Result := UTF8Encode(Settings.Messages.QuickQslCw1);
         6: Result := UTF8Encode(Settings.Messages.RepeatSpExchangeCw);
         7: Result := UTF8Encode(Settings.Messages.SpExchangeCw);
         end;
      end;
end;

function ShortMessageCommand(aIndex: integer): AnsiString;
begin
   case aIndex of
      0: Result := 'SHORT 0';
      1: Result := 'SHORT 1';
      2: Result := 'SHORT 2';
      3: Result := 'SHORT 9';
   else
      Result := '';
   end;
end;

(* ONE CHARACTER, AND IT IS A CHARACTER. The table this replaces held a
  PAnsiChar and read osmMessage[0], with a comment explaining it as a
  ShortString length byte. It was neither: the cut numbers are AnsiChar, so
  index zero WAS the character and the comment described a mechanism that
  was not there. Naming the variable says what is meant. *)
function ShortMessageText(aIndex: integer): AnsiString;
begin
   case aIndex of
      0: Result := Settings.Cw.Short0;
      1: Result := Settings.Cw.Short1;
      2: Result := Settings.Cw.Short2;
      3: Result := Settings.Cw.Short9;
   else
      Result := '';
   end;
end;

const
  CQCWMEMORYF                           = 'CQ CW MEMORY F %u';
  CQCWMEMORYALTF                        = 'CQ CW MEMORY ALTF%u';
  CQCWMEMORYCONTROLF                    = 'CQ CW MEMORY CONTROLF%u';

procedure DisplaymessagesList(mt: MesWindowType; MessageMode: ModeType);
label
  1;
var
  { AnsiChar, for the reason documented in uFunctionKeys.ShowFMessages: Char
    is WideChar here, the memory arrays are indexed by the AnsiChar
    constants F1..AltF12, and a WideChar holding CHR(139) actually holds
    U+2039 -- ordinal 8249 -- so `for Key := F1 to AltF12` walked straight
    off the end of the array as soon as it passed 127. This is the same
    fault as the Ctrl-P crash, reached through Alt-P instead. }
  Key                                   : AnsiChar;
  { The bank's first and last key.  AnsiChar for the reason above -- these
    index the same memory arrays. }
  BankFirst                             : AnsiChar;
  BankLast                              : AnsiChar;
  TempString                            : ShortString;
  { The row being built.  The Win32 path had no equivalent: it wrote each
    column straight into a TLVItem and null-terminated the source
    ShortString IN PLACE to do it. }
  RowCommand                            : AnsiString;
  RowMessage                            : AnsiString;
  RowCaption                            : AnsiString;
  TempInt                               : integer;
  ModeString                            : string;
  OpModeString                          : string;
  ButtonString                          : string;
  TempMode                              : ModeType;
begin
  AltPBeginUpdate;
  AltPClear;
  AltPSetTitle(UTF8Encode(MessageWindowTitle(RC_LISTOFMESS, mt, MessageMode)));
//  if Mode in [CW, Digital] then ModeString := 'CW' else ModeString := 'SSB';

  (* DIGITAL IS ITS OWN CQ/EX BANK SINCE ISSUE #460: the rows read the
    Digital memories and are named 'CQ DIG MEMORY ..', which the editor's OK
    hands to TryApplyMessageCommand, so an edit lands in the Digital bank.
    The OTHER messages have no digital set, so that window keeps the CW ones
    (OtherMessageText's mode and the 'CQ CW EXCHANGE' names). *)
  TempMode := MessageMode;
  if (TempMode = Digital) and (mt = OtherMsgWin) then
     begin
     TempMode := CW;
     end;

  case TempMode of
    CW: ModeString := 'CW';
    Digital: ModeString := 'DIG';
  else
    ModeString := 'SSB';
  end;

//  if mt = OtherMsgWin then ModeString := 'CW';

  if mt = CQMsgWin then
    OpModeString := 'CQ' else
    if mt = ExMsgWin then
       begin
       OpModeString := 'EX'
       end
    else
       begin

       for TempInt := 0 to NumberOfOtherMessages - 1 do
          begin
          { The format string is DATA -- omCommand is e.g. 'CQ %s EXCHANGE' --
            and carries only %s, which means the same in wsprintf and in
            SysUtils.Format.  See docs and the TF.Format tranches. }

          RowCommand := SysUtils.Format(OtherMessageCommandFormat(TempInt),
                                               [ModeString]);

          { The message memories are ShortStrings.  The Win32 path wrote a #0
            one byte PAST the length into the live memory to make a PAnsiChar
            of them; assigning the ShortString needs none of that. }

          RowMessage := OtherMessageText(TempInt, TempMode);

          AltPAddRow(RowCommand, RowMessage, '', -1);
          end;

       if TempMode = CW then
          begin
          for TempInt := 0 to NumberOfOtherShortMessages - 1 do
             begin

             { A SHORT message is ONE character -- osmMessage points at a
               ShortString whose [0] is its length byte, and the Win32 code
               copied that byte as the text.  Preserved exactly. }

             RowCommand := ShortMessageCommand(TempInt);
             RowMessage := ShortMessageText(TempInt);

             AltPAddRow(RowCommand, RowMessage, '', -1);
             end;
          end;

       AltPShowBankFilter(False);
       goto 1;
       end;

  { ONE BANK AT A TIME.  F1-F12 fit without scrolling; the Control and Alt
    banks are rarely programmed and pushed the list to 36 rows, most of them
    empty (NY4I, 2026-08-31).  The filter is the view's radio group; which
    keys are in a bank is this unit's business. }

  AltPShowBankFilter(True);
  BankFirst := AnsiChar(Ord(F1) + AltPBank * 12);
  BankLast  := AnsiChar(Ord(BankFirst) + 11);

  for Key := BankFirst to BankLast do
     begin
     RowMessage := '';
     RowCaption := '';

     if Key in [F1..F12] then
        begin
        ButtonString := '';
        TempInt := Ord(Key) - Ord(F1) + 1;
        end;

     if Key in [ControlF1..ControlF12] then
        begin
        ButtonString := 'CONTROL';
        TempInt := Ord(Key) - Ord(F1) + 1 - 12;
        end;

     if Key in [AltF1..AltF12] then
        begin
        ButtonString := 'ALT';
        TempInt := Ord(Key) - Ord(F1) + 1 - 24;
        end;

     { '%s' and '%u' mean the same in wsprintf and SysUtils.Format. }

     RowCommand := SysUtils.Format('%s %s MEMORY %sF%u',
                                   [OpModeString,
                                    ModeString,
                                    ButtonString,
                                    TempInt]);
     if mt = CQMsgWin then
        begin
        TempString := GetCQMemoryString(TempMode, Key);
        end;
     if mt = ExMsgWin then
        begin
        TempString := GetEXMemoryString(TempMode, Key);
        if Key = F1 then
           begin
           TempString := 'Set by the MY CALL';
           end;
        if Key = F2 then
           begin
           TempString := 'Set by S&P EXCHANGE';
           end;

  //  TC_F1SETBYTHEMYCALLSTATEMENTINCONFIG  = 'F1 - Set by the MY CALL statement in config file';
  //  TC_F2SETBYSPEXCHANGEANDREPEATSP       = 'F2 - Set by S&P EXCHANGE and REPEAT S&P EXCHANGE';
        end;
     RowMessage := TempString;
     (* No pointer and no nil test: an unset caption is an empty string,
       which is what the nil meant. *)
     (* THROUGH THE GUARDED GETTERS (issue #445): TempMode does not fold FM,
       so in FM a raw index read row 5 of a three-row array. *)
     if mt = CQMsgWin then
        begin
        RowCaption := GetCQCaptionMemoryString(TempMode, Key);
        end;
     if mt = ExMsgWin then
        begin
        RowCaption := GetEXCaptionMemoryString(TempMode, Key);
        end;

     AltPAddRow(RowCommand, RowMessage, RowCaption, Ord(Key) - Ord(F1));
     end;
  1:
  AltPEndUpdate;

  { OBSERVABLE, and it exists because of how this conversion failed: the
    window opened with correct columns, a correct title and NOT ONE ROW,
    because removing the dialog proc removed the WM_INITDIALOG call that
    filled it.  Everything visible was right, so it read as missing data.
    A row count says which it is, and lets the UI harness assert it. }

  if logger.IsDebugEnabled then
     begin
     { BY NAME, NOT BY ORDINAL.  This line logged Ord(MessageMode) and read
       'mode=1', which took a trip to VC.pas to learn means Digital and not
       Phone -- ModeType is (CW, Digital, Phone, ...) and the obvious reading
       is wrong (NY4I, 2026-08-31).  Worse, an ordinal is not stable: insert a
       mode and every historical log line silently means something else.

       GetEnumName is the same answer the radio registry reached, and for the
       same reason -- see RadioTypeToken, where a hand-maintained parallel
       table drifted from the enum and silently pointed four Kenwoods at the
       wrong driver. }

     logger.Debug('[AltP] filled %d row(s), window=%s mode=%s, selecting %d',
                  [AltPRowCount,
                   GetEnumName(TypeInfo(MesWindowType), Ord(mt)),
                   GetEnumName(TypeInfo(ModeType), Ord(MessageMode)),
                   LastSelectedMessage]);
     end;

  { BY KEY, not by row.  LastSelectedMessage is a key ordinal (0..35) and
    always was -- ResolveFunctionKeyRow computes (aKey - 112) + 0/12/24,
    which is Ord(Key) - Ord(F1).  It merely happened to equal the row index
    while the list showed all thirty-six in order.  With a bank filter it
    does not, and selecting by row would land on a different message. }

  if not AltPSelectByKey(LastSelectedMessage) then
     begin
     { Not in this bank -- the other-messages window, or a stale key.
       Fall back to the first row rather than leaving nothing selected. }
     AltPSelect(0);
     end;
end;

procedure EditMessage;
var
  Row        : integer;
  SelectedKey: AnsiChar;
begin
  Row := AltPSelectedIndex;
  if Row = -1 then
     begin
     Exit;
     end;

  { REMEMBERED BY KEY so the next open lands on the same message whichever
    bank is showing then. }
  LastSelectedMessage := AltPSelectedKey;

  { F1 and F2 of the EXCHANGE window are derived -- 'Set by the MY CALL' and
    'Set by S&P EXCHANGE' -- and are not editable.  ASKED OF THE KEY, not of
    the row: with a bank filter, rows 0 and 1 are CONTROLF1/CONTROLF2 or
    ALTF1/ALTF2 depending on what is showing, and the old row test would have
    silently refused to edit those while letting the real F1/F2 through. }

  { THE KEYS, NOT THEIR NUMBERS.  This read `in [0, 1]`, and 0 and 1 are F1
    and F2 only because of where they sit in the AnsiChar key constants --
    the same class of thing as logging Ord(mode) and having to look up what
    1 means (NY4I, 2026-08-31).  Naming the keys says the rule out loud:
    the EXCHANGE window's F1 and F2 are derived, not stored. }

  SelectedKey := AnsiChar(Ord(F1) + LastSelectedMessage);

  if (MesWindow = ExMsgWin) and
     (SelectedKey in [F1, F2]) then
     begin
     Exit;
     end;

  ShowEditMessage(Row);
end;


{ What WM_INITDIALOG used to do.  The window shows the CURRENT message
  window and mode, so it is read at open time, not captured earlier. }
procedure FillAltPList;
begin
   DisplaymessagesList(MesWindow, ActiveMode);
end;

procedure ShowAltP;
begin
   { The seam this procedure was written for.  Everything the dialog proc
     used to do on WM_INITDIALOG -- title, columns, font, fill, initial
     selection -- is either the form's (uAltPForm) or happens here. }

   LastSelectedMessage := InitialAltPSelection;
   InitialAltPSelection := 0;

   uAltPForm.ShowAltPWindow;
end;

initialization
   { The view raises Edit; this unit decides what it means.  Assigned here
     rather than in the form so uAltPForm depends on nothing. }
   AltPFormOnEdit := @EditMessage;
   AltPFormOnFill := @FillAltPList;
end.

