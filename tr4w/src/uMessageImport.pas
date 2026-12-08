unit uMessageImport;

(* IMPORT THE FUNCTION-KEY MEMORIES FROM A HISTORICAL TR4W .cfg (issue 429,
  item 3; NY4I approved the design 2026-12-07).

  Tools -> Program message -> "Import messages from a TR4W (D7) CFG file...". An
  operator moving from D7 (4.x) has his Ctrl-F1..F9 messages -- the keypad
  memories -- in an old contest .cfg, and nothing in 5.x reads them: the
  memory arm left CheckCommand on 2026-09-14 (see uCFG), and a .cfg is only
  ever read as an import.

  ONLY THE MESSAGE LINES ARE TAKEN. A line whose name is a function-key
  memory -- 'CQ CW MEMORY F1', 'EX SSB MEMORY ALTF4 CAPTION', 'CQ MEMORY F2',
  'CQ DIG MEMORY CONTROLF1' -- is a memory; EVERY OTHER LINE IS IGNORED, so
  an old .cfg cannot change the callsign, a port or any other setting. The
  one gate is LogCW.ParseMessageMemoryCommand: nothing it refuses is applied,
  and that matters, because the apply route (ApplyAcceptedMessageEdit) hands
  a name that is not a memory to CheckCommand as a TRUSTED setting write.

  TWO PASSES. CollectMessageImport reads the whole file and applies nothing:
  it answers the memories the file defines and the message lines it cannot
  take, each with its reason. The operator sees a preview and checks what
  to take; ApplyMessageImport writes only then. A malformed line is reported and skipped; it
  never leaves half a file loaded, because nothing is loaded until the whole
  file has been read.

  THE LINE IS READ THE WAY THE .cfg LOADER READS IT (logcfg.EnmuCFGFile,
  and D7's LogCfg.pas): a line whose COLUMN 1 is ';', '#', '[' or '_' is not
  a statement; the name is what precedes the FIRST '=' (a value such as
  '<03>SRS=PB1;<04>' holds another) and the value what follows it, each
  trimmed of spaces and tabs; and THE WHOLE LINE IS UPPER-CASED, a..z only,
  as both loaders do (EnumerateLinesInFile / EnumerateTextLinesInFile with
  True). So an imported memory is the bytes D7 had in memory after reading
  the same file. A later definition of the same memory replaces an earlier
  one, as it did there. Not copied: the MY CALL-must-be-first check and the
  SPACE/FM value fix-ups, which are facts about a contest file.

  BYTES, NEVER UTF-16. The file is read as bytes (TF.ReadLinesFile) and each
  line is an AnsiString of those bytes, so '<84>' and a raw byte #132 both
  reach the memory as #132 (SniffOutControlCharacters, inside the setters,
  turns the escape into the byte -- the same call the loader made). No
  ShortString holds a value; the NAME becomes one only after its length is
  checked, because the parser takes one.

  THE LIMIT IS THE EDITOR'S: uEditMessageForm.MessageEditFits, 255 bytes of
  the value AS THE FILE SPELLS IT (each '<03>' four bytes) -- the stored
  spelling the Alt-P editor measures. A longer value is skipped and named,
  never cut; ApplyAcceptedMessageEdit refuses it again on the same measure.

  THE OPERATOR'S STATEMENT, AND SAVED AT ONCE. Each memory is applied through
  ApplyAcceptedMessageEdit, which is what OK in the Alt-P editor runs: the
  text and the caption go through LogCW.TryApplyMessageCommand (applied, and
  latched as operator-stated, so a contest default never overwrites it), and
  the key's row -- text, caption, edited = 1 -- is written to the contest
  log's message table and committed (uLogStore.LogStoreRecordContestStatement).
  So an imported memory survives a crash and a restart exactly as an edited
  one does, a byte of #128 and up included (the log keeps it since
  f8d714f97, issue 432). The file itself is remembered nowhere.

  THE OTHER MESSAGES TOO, BY WHITELIST (NY4I, 2026-12-07) -- the O list:
  QSL CW MESSAGE, REPEAT S&P CW EXCHANGE and the rest, the properties of
  uSettingsModel.TMessageTemplateSettings. A name is one of them when
  Settings.PathForCommand resolves it into the 'Messages.' group, which is
  the alias table itself (every spelling, CQ EXCHANGE as well as CQ CW
  EXCHANGE), so there is no second list here to drift; a test fails when a
  property of the group has no command name. ANY OTHER SETTING IS STILL
  IGNORED. They go through the O list's own save (ApplyAcceptedMessageEdit
  with no caption -> CheckCommand trusted -> TrySetByCommand, which marks
  the setting STATED, and LogStoreRecordContestStatement, which writes the
  contest's config row), so they persist and a contest default does not
  replace them. Those settings are UTF-16 strings, not bytes: a value
  holding a byte of #128 and up is SKIPPED and reported rather than run
  through a code page, and the same 255-byte limit applies.

  THE PARSER IS LENIENT, AND THIS UNIT DOES NOT SECOND-GUESS IT: it reads
  one key digit and a second only if it is 0..2, so 'F13'..'F19' name F1,
  and text after the key is ignored. A file D7 wrote holds only names it
  wrote; a hand-edited one could hold such a typo, and the later line wins.

  THE OPERATOR SEES IT AND CHOOSES (NY4I, 2026-12-07). The plan is one item
  per memory or other message the file defines, plus one per message line
  it cannot take; each item carries what is STORED NOW beside what the file
  would put there, and its status (new / replaces / same / not imported).
  uImportMessagesForm shows them with a check box each, all checked but the
  ones that cannot be taken; ApplyMessageImport applies the CHECKED items
  only. An unchecked item is not touched and not marked edited. *)

{$I tr4w.inc}

interface

uses
  Classes,    (* TStringList *)
  SysUtils,
  Contnrs,    (* TObjectList *)
  VC;         (* ModeType -- a memory's row *)

type
  TImportItemStatus = (isNew, isReplaces, isSame, isNotImported);

  (* WHY A MESSAGE LINE CANNOT BE TAKEN. *)
  TImportSkipReason = (srNone, srNoEquals, srNotAMemory, srTooLong,
                       srHighByte, srNoRow);

  (* ONE ROW OF THE PREVIEW: a memory, an other message, or a message line
    that cannot be taken. Selected is the operator's check box; an item that
    cannot be imported is never selected. *)
  TImportItem = class
  public
    LineNo: integer;
    Selected: boolean;
    function Status: TImportItemStatus; virtual; abstract;
    function CanImport: boolean; virtual;
  end;

  (* ONE MEMORY THE FILE DEFINES: its text, its caption, or both. Name is
    LogCW.MessageMemoryCommand's spelling of it ('CQ CW MEMORY F1',
    'EX SSB MEMORY AltF4'), so a CW line and a DIG line naming the same key
    are the same memory, as they are the same row. CurrentText and
    CurrentCaption are what the memory holds now, as bytes. *)
  TImportedMemory = class(TImportItem)
  public
    Name: AnsiString;
    CQBank: boolean;
    Mode: ModeType;
    Key: AnsiChar;
    HasText: boolean;
    Text: AnsiString;
    HasCaption: boolean;
    Caption: AnsiString;
    CurrentText: AnsiString;
    CurrentCaption: AnsiString;
    function Status: TImportItemStatus; override;
  end;

  (* ONE "OTHER" MESSAGE THE FILE DEFINES (the O list): Name is the command
    as the file spelt it (upper-cased), Path the setting it resolves to
    ('Messages.QslCw') -- two spellings of one setting are one message.
    Current is the setting's value now. *)
  TImportedOtherMessage = class(TImportItem)
  public
    Name: AnsiString;
    Path: string;
    Value: AnsiString;
    Current: string;
    function Status: TImportItemStatus; override;
  end;

  (* A MESSAGE LINE THAT CANNOT BE TAKEN, and why. Name is the line's name
    (at most 40 bytes of it); ValueLength the value's length, for srTooLong. *)
  TImportSkippedLine = class(TImportItem)
  public
    Name: AnsiString;
    Reason: TImportSkipReason;
    ValueLength: integer;
    function Status: TImportItemStatus; override;
    function CanImport: boolean; override;
  end;

  (* WHAT THE FILE DEFINES, AND WHAT IT COULD NOT -- the first pass's answer.
    Owns its items. Skipped holds one line per message line that is not
    imported, 'line N: NAME: reason', for the log; it names no value. Item(i)
    walks every row the preview shows: the memories, then the other
    messages, then the lines that cannot be taken. *)
  TMessageImportPlan = class
  private
    FMemories: TObjectList;
    FOthers: TObjectList;
    FSkippedLines: TObjectList;
    FSkipped: TStringList;
    function FindMemory(const aName: AnsiString): TImportedMemory;
    function FindOther(const aPath: string): TImportedOtherMessage;
  public
    constructor Create;
    destructor Destroy; override;
    function MemoryCount: integer;
    function Memory(aIndex: integer): TImportedMemory;
    function OtherCount: integer;
    function Other(aIndex: integer): TImportedOtherMessage;
    (* Memories and other messages together. *)
    function MessageCount: integer;
    function SkippedCount: integer;
    function ItemCount: integer;
    function Item(aIndex: integer): TImportItem;
    (* How many importable items are checked, and how many are not. *)
    function SelectedCount: integer;
    function NotSelectedCount: integer;
    (* Check (or clear) every importable item. *)
    procedure SelectAll(aSelected: boolean);
    property Skipped: TStringList read FSkipped;
  end;

(* IS THIS COMMAND NAME AN "OTHER" MESSAGE -- one of the O list's settings,
  under any of its spellings? '' when not, else the setting's path. Asked of
  the settings' own alias table (Settings.PathForCommand), never of a list
  here. aName is upper case, as a .cfg line is after reading. *)
function OtherMessagePath(const aName: AnsiString): string;

(* THE FIRST PASS: the file's bytes in, the plan out -- every item checked
  that can be imported. Reads what is stored now; applies nothing, writes
  nothing, shows nothing. The caller owns the result. *)
function CollectMessageImport(const aRaw: TBytes): TMessageImportPlan;

(* THE FIRST PASS OVER A FILE: False, with aPlan nil, when the file cannot be
  read or is empty. *)
function ReadMessageImportFile(const aFileName: string;
                               out aPlan: TMessageImportPlan): boolean;

(* THE SECOND PASS -- after the operator has pressed Import selected. Applies
  every CHECKED item through ApplyAcceptedMessageEdit (the Alt-P editor's
  OK for a memory, the O list's save for an other message) and answers how
  many were applied; an unchecked item is not touched. One whose log row
  could not be committed is still in force for this session and is counted;
  the log says it was not saved. Logs each item at Info (its group and key,
  and the length of its text, never the text). Main thread only. *)
function ApplyMessageImport(aPlan: TMessageImportPlan): integer;

(* WHAT THE PREVIEW SHOWS for an item -- pure, so the test program reads the
  same words the operator does. Text columns are the escaped spelling the
  Alt-P editor uses ('<03>' for a control byte, and '<84>' for a byte of
  #128 and up), so a grid cell never holds a byte that is not text. *)
function ImportItemGroupText(aItem: TImportItem): string;
function ImportItemKeyText(aItem: TImportItem): string;
function ImportItemNewText(aItem: TImportItem): AnsiString;
function ImportItemNewCaption(aItem: TImportItem): AnsiString;
function ImportItemCurrentText(aItem: TImportItem): AnsiString;
function ImportItemStatusText(aItem: TImportItem): string;
(* The reason an item cannot be imported, for the LOG (English). *)
function ImportSkipReasonForLog(aItem: TImportSkippedLine): string;

implementation

uses
  TypInfo,           (* GetUnicodeStrProp -- an other message's value now *)
  TF,                (* ReadLinesFile / NextLineSpan -- the loader's own reader *)
  utils_text,        (* AnsiStringFromBytes *)
  CfgCmd,            (* SniffOutControlCharacters -- what the setters do *)
  uMessageText,      (* UpgradeMessageBookends -- likewise *)
  LogCW,             (* ParseMessageMemoryCommand / MessageMemoryCommand, the memories *)
  uEditMessageForm,  (* MessageEditFits / ApplyAcceptedMessageEdit -- what OK runs *)
  uFunctionKeys,     (* FunctionKeyDisplayName -- 'Ctrl-F5' *)
  MainUnit,          (* logger *)
  uSettingsModel,    (* Settings.PathForCommand -- the other messages' whitelist *)
  uAppStrings,       (* the preview's words *)
  Log4D;

const
  (* The name's tail that makes a line the CAPTION of a memory. *)
  CAPTION_SUFFIX: AnsiString = ' CAPTION';   (* typed: it is joined to an AnsiString name *)
  (* The settings group whose properties are the O list's messages
    (TR4WSettings.Messages, a TMessageTemplateSettings). The test that pins
    the whitelist asks this group's RTTI. *)
  OTHER_MESSAGES_GROUP = 'Messages.';
  (* The log's words for a reason; the preview's are in uAppStrings. *)
  SKIP_REASON_LOG: array[TImportSkipReason] of string = (
     '',
     'no ''='' after the name',
     'not a function-key memory (CQ or EX; CW, SSB or DIG; F1..F12, CONTROLF1..F12, ALTF1..F12)',
     'bytes, and a message holds 255 -- not cut',
     'holds a byte of 128 or more, which this message setting cannot keep as a byte',
     'names no memory row');

(* ------------------------------------------------------------- helpers *)

(* WHAT THE SETTER WILL STORE for a memory text as the file spells it: the
  '<hh>' escapes as bytes, and an old bookend in braces -- the two steps
  SetCQMemoryString / SetEXMemoryString take, so "same" means same. *)
function StoredSpelling(const aText: AnsiString): AnsiString;
var
   converted, leftAlone: integer;
begin
   Result := aText;
   SniffOutControlCharacters(Result);
   if Pos(MESSAGE_OLD_COMMAND_START, Result) > 0 then
      begin
      Result := UpgradeMessageBookends(Result, converted, leftAlone);
      end;
end;

(* A memory's bytes as the Alt-P editor spells them: a byte below 32 or of
  128 and up as '<hh>'. *)
function EscapedSpelling(const aText: AnsiString): AnsiString;
const
   HexChars: array[0..$F] of AnsiChar = '0123456789ABCDEF';
var
   i: integer;
   b: byte;
   chunk: AnsiString;
begin
   Result := '';
   for i := 1 to Length(aText) do
      begin
      b := Ord(aText[i]);
      if (b < 32) or (b >= 128) then
         begin
         (* BUILT BY INDEX, so no concatenation of characters is widened. *)
         SetLength(chunk, 4);
         chunk[1] := '<';
         chunk[2] := HexChars[b shr 4];
         chunk[3] := HexChars[b and $F];
         chunk[4] := '>';
         Result := Result + chunk;
         end
      else
         begin
         Result := Result + aText[i];
         end;
      end;
end;

(* ------------------------------------------------------------------ items *)

function TImportItem.CanImport: boolean;
begin
   Result := True;
end;

function TImportedMemory.Status: TImportItemStatus;
var
   textSame, captionSame: boolean;
   currentEmpty: boolean;
begin
   textSame := (not HasText) or (StoredSpelling(Text) = CurrentText);
   captionSame := (not HasCaption) or (Caption = CurrentCaption);
   currentEmpty := ((not HasText) or (CurrentText = '')) and
                   ((not HasCaption) or (CurrentCaption = ''));
   if textSame and captionSame then
      begin
      Result := isSame;
      end
   else if currentEmpty then
      begin
      Result := isNew;
      end
   else
      begin
      Result := isReplaces;
      end;
end;

function TImportedOtherMessage.Status: TImportItemStatus;
begin
   if string(Value) = Current then
      begin
      Result := isSame;
      end
   else if Current = '' then
      begin
      Result := isNew;
      end
   else
      begin
      Result := isReplaces;
      end;
end;

function TImportSkippedLine.Status: TImportItemStatus;
begin
   Result := isNotImported;
end;

function TImportSkippedLine.CanImport: boolean;
begin
   Result := False;
end;

(* ------------------------------------------------------------------ plan *)

constructor TMessageImportPlan.Create;
begin
   inherited Create;
   FMemories := TObjectList.Create(True);
   FOthers := TObjectList.Create(True);
   FSkippedLines := TObjectList.Create(True);
   FSkipped := TStringList.Create;
end;

destructor TMessageImportPlan.Destroy;
begin
   FSkipped.Free;
   FSkippedLines.Free;
   FOthers.Free;
   FMemories.Free;
   inherited Destroy;
end;

function TMessageImportPlan.MemoryCount: integer;
begin
   Result := FMemories.Count;
end;

function TMessageImportPlan.Memory(aIndex: integer): TImportedMemory;
begin
   Result := TImportedMemory(FMemories[aIndex]);
end;

function TMessageImportPlan.OtherCount: integer;
begin
   Result := FOthers.Count;
end;

function TMessageImportPlan.Other(aIndex: integer): TImportedOtherMessage;
begin
   Result := TImportedOtherMessage(FOthers[aIndex]);
end;

function TMessageImportPlan.MessageCount: integer;
begin
   Result := FMemories.Count + FOthers.Count;
end;

function TMessageImportPlan.SkippedCount: integer;
begin
   Result := FSkippedLines.Count;
end;

function TMessageImportPlan.ItemCount: integer;
begin
   Result := FMemories.Count + FOthers.Count + FSkippedLines.Count;
end;

function TMessageImportPlan.Item(aIndex: integer): TImportItem;
var
   i: integer;
begin
   i := aIndex;
   if i < FMemories.Count then
      begin
      Result := TImportItem(FMemories[i]);
      Exit;
      end;
   Dec(i, FMemories.Count);
   if i < FOthers.Count then
      begin
      Result := TImportItem(FOthers[i]);
      Exit;
      end;
   Dec(i, FOthers.Count);
   Result := TImportItem(FSkippedLines[i]);
end;

function TMessageImportPlan.SelectedCount: integer;
var
   i: integer;
begin
   Result := 0;
   for i := 0 to ItemCount - 1 do
      begin
      if Item(i).CanImport and Item(i).Selected then
         begin
         Inc(Result);
         end;
      end;
end;

function TMessageImportPlan.NotSelectedCount: integer;
begin
   Result := MessageCount - SelectedCount;
end;

procedure TMessageImportPlan.SelectAll(aSelected: boolean);
var
   i: integer;
begin
   for i := 0 to ItemCount - 1 do
      begin
      Item(i).Selected := aSelected and Item(i).CanImport;
      end;
end;

function TMessageImportPlan.FindMemory(const aName: AnsiString): TImportedMemory;
var
   i: integer;
begin
   Result := nil;
   for i := 0 to FMemories.Count - 1 do
      begin
      if TImportedMemory(FMemories[i]).Name = aName then
         begin
         Result := TImportedMemory(FMemories[i]);
         Exit;
         end;
      end;
end;

function TMessageImportPlan.FindOther(const aPath: string): TImportedOtherMessage;
var
   i: integer;
begin
   Result := nil;
   for i := 0 to FOthers.Count - 1 do
      begin
      if TImportedOtherMessage(FOthers[i]).Path = aPath then
         begin
         Result := TImportedOtherMessage(FOthers[i]);
         Exit;
         end;
      end;
end;

(* --------------------------------------------------------- line helpers *)

(* a..z to A..Z, byte by byte; every other byte as it is -- the loader's
  upper-casing, with no code page anywhere near the bytes. *)
function UpperAsciiBytes(const aText: AnsiString): AnsiString;
var
   i: integer;
begin
   Result := aText;
   UniqueString(Result);
   for i := 1 to Length(Result) do
      begin
      if Result[i] in ['a'..'z'] then
         begin
         Result[i] := AnsiChar(Ord(Result[i]) - 32);
         end;
      end;
end;

(* Spaces and tabs off both ends, and nothing else -- TrimSpacesAndTabs's
  rule, on bytes (that one is UTF-16). A control byte is the message's. *)
function TrimBlankBytes(const aText: AnsiString): AnsiString;
var
   first, last: integer;
begin
   first := 1;
   last := Length(aText);
   while (first <= last) and (aText[first] in [' ', #9]) do
      begin
      Inc(first);
      end;
   while (last >= first) and (aText[last] in [' ', #9]) do
      begin
      Dec(last);
      end;
   Result := Copy(aText, first, last - first + 1);
end;

(* DOES THIS NAME LOOK LIKE A MESSAGE LINE -- the test that decides whether a
  line the parser refuses is REPORTED (a mistyped memory) or IGNORED (any
  other setting). A memory name starts with its bank and holds MEMORY. *)
function LooksLikeMessageMemory(const aName: AnsiString): boolean;
begin
   Result := ((Copy(aName, 1, 3) = 'CQ ') or (Copy(aName, 1, 3) = 'EX ')) and
             (Pos(AnsiString('MEMORY'), aName) > 0);
end;

function OtherMessagePath(const aName: AnsiString): string;
begin
   Result := '';
   if aName = '' then
      begin
      Exit;
      end;
   (* EXPLICIT AT THE CROSSING: a command name is ASCII in the table. *)
   Result := Settings.PathForCommand(string(aName));
   if Copy(Result, 1, Length(OTHER_MESSAGES_GROUP)) <> OTHER_MESSAGES_GROUP then
      begin
      Result := '';
      end;
end;

(* A VALUE AN "OTHER" MESSAGE CAN HOLD AS THE FILE SPELLS IT: those settings
  are UTF-16 strings, so a byte of #128 and up has no one meaning there. *)
function IsAsciiBytes(const aText: AnsiString): boolean;
var
   i: integer;
begin
   Result := False;
   for i := 1 to Length(aText) do
      begin
      if Ord(aText[i]) >= 128 then
         begin
         Exit;
         end;
      end;
   Result := True;
end;

function ImportSkipReasonForLog(aItem: TImportSkippedLine): string;
begin
   Result := SKIP_REASON_LOG[aItem.Reason];
   if aItem.Reason = srTooLong then
      begin
      Result := IntToStr(aItem.ValueLength) + ' ' + Result;
      end;
end;

procedure NoteSkipped(aPlan: TMessageImportPlan; aLine: integer;
                      const aName: AnsiString; aReason: TImportSkipReason;
                      aLength: integer);
var
   s: TImportSkippedLine;
begin
   s := TImportSkippedLine.Create;
   s.LineNo := aLine;
   s.Name := Copy(aName, 1, 40);
   s.Reason := aReason;
   s.ValueLength := aLength;
   s.Selected := False;
   aPlan.FSkippedLines.Add(s);
   (* TStringList holds AnsiStrings in this tree; the cast is the stated
     boundary (UTF-8 under the process code page), for the log line. *)
   aPlan.Skipped.Add(AnsiString(UnicodeFormat('line %d: %s: %s',
                                     [aLine, string(s.Name), ImportSkipReasonForLog(s)])));
end;

(* WHAT A MEMORY HOLDS NOW, text and caption, as bytes. *)
procedure ReadCurrentMemory(aMemory: TImportedMemory);
begin
   if aMemory.CQBank then
      begin
      aMemory.CurrentText := GetCQMemoryString(aMemory.Mode, aMemory.Key);
      aMemory.CurrentCaption := CQCaptionMemory[aMemory.Mode, aMemory.Key];
      end
   else
      begin
      aMemory.CurrentText := GetEXMemoryString(aMemory.Mode, aMemory.Key);
      aMemory.CurrentCaption := EXCaptionMemory[aMemory.Mode, aMemory.Key];
      end;
end;

(* WHAT AN OTHER MESSAGE HOLDS NOW: the group's property, by the name the
  path ends in. *)
function CurrentOtherValue(const aPath: string): string;
begin
   (* The property name is ASCII (a published identifier); the cast is the
     stated boundary to GetUnicodeStrProp's AnsiString name. *)
   Result := GetUnicodeStrProp(Settings.Messages,
                        AnsiString(Copy(aPath, Length(OTHER_MESSAGES_GROUP) + 1, MaxInt)));
end;

(* ------------------------------------------------------------ first pass *)

function CollectMessageImport(const aRaw: TBytes): TMessageImportPlan;
var
   at, start, len: integer;
   lineNo: integer;
   line: AnsiString;
   name: AnsiString;
   value: AnsiString;
   eq: integer;
   cqBank: boolean;
   mode: ModeType;
   key: AnsiChar;
   isCaption: boolean;
   memoryName: AnsiString;
   memory: TImportedMemory;
   otherPath: string;
   other: TImportedOtherMessage;
begin
   Result := TMessageImportPlan.Create;
   at := 0;
   lineNo := 0;
   (* THE LINE NUMBER COUNTS DELIVERED LINES, and NextLineSpan never delivers
     an empty one -- so in a file with blank lines it is the statement's
     position, not the editor's line number. Good enough to find it; the
     name beside it is what identifies it. *)
   while NextLineSpan(aRaw, at, start, len) do
      begin
      Inc(lineNo);
      line := AnsiStringFromBytes(aRaw, start, len);

      (* COLUMN 1, BEFORE ANY TRIM -- the loader's comment and section test. *)
      if line[1] in [';', '#', '[', '_'] then
         begin
         Continue;
         end;

      line := TrimBlankBytes(UpperAsciiBytes(line));
      eq := Pos(AnsiString('='), line);
      if eq < 2 then
         begin
         (* NO NAME: ignored, as the loader ignores it -- unless the line is a
           memory name with its '=' missing, which is a message line that
           cannot be read and is said so. *)
         if (eq = 0) and LooksLikeMessageMemory(line) then
            begin
            NoteSkipped(Result, lineNo, line, srNoEquals, 0);
            end;
         Continue;
         end;

      name := TrimBlankBytes(Copy(line, 1, eq - 1));
      value := TrimBlankBytes(Copy(line, eq + 1, MaxInt));

      otherPath := OtherMessagePath(name);
      if otherPath <> '' then
         begin
         (* AN "OTHER" MESSAGE (the O list), by the settings' own alias table. *)
         if not MessageEditFits(value) then
            begin
            NoteSkipped(Result, lineNo, name, srTooLong, Length(value));
            Continue;
            end;
         if not IsAsciiBytes(value) then
            begin
            NoteSkipped(Result, lineNo, name, srHighByte, Length(value));
            Continue;
            end;
         other := Result.FindOther(otherPath);
         if other = nil then
            begin
            other := TImportedOtherMessage.Create;
            other.Path := otherPath;
            other.LineNo := lineNo;
            other.Selected := True;
            other.Current := CurrentOtherValue(otherPath);
            Result.FOthers.Add(other);
            end;
         (* THE LATER LINE WINS, under whichever spelling it uses. *)
         other.Name := name;
         other.Value := value;
         Continue;
         end;

      if not LooksLikeMessageMemory(name) then
         begin
         (* ANY OTHER SETTING: not this import's business, and never applied. *)
         Continue;
         end;

      (* THE PARSER TAKES A ShortString, so the length is asked first: a name
        longer than 255 bytes is no memory name, and a cast would cut it into
        one that might be. *)
      if (Length(name) > 255) or
         (not ParseMessageMemoryCommand(ShortString(name), cqBank, mode, key, isCaption)) then
         begin
         NoteSkipped(Result, lineNo, name, srNotAMemory, 0);
         Continue;
         end;

      if not MessageEditFits(value) then
         begin
         NoteSkipped(Result, lineNo, name, srTooLong, Length(value));
         Continue;
         end;

      memoryName := AnsiString(MessageMemoryCommand(cqBank, mode, key));
      if memoryName = '' then
         begin
         NoteSkipped(Result, lineNo, name, srNoRow, 0);
         Continue;
         end;

      memory := Result.FindMemory(memoryName);
      if memory = nil then
         begin
         memory := TImportedMemory.Create;
         memory.Name := memoryName;
         memory.LineNo := lineNo;
         memory.Selected := True;
         memory.CQBank := cqBank;
         memory.Mode := mode;
         memory.Key := key;
         ReadCurrentMemory(memory);
         Result.FMemories.Add(memory);
         end;

      (* THE LATER LINE WINS, as it did when the loader applied each in turn. *)
      if isCaption then
         begin
         memory.HasCaption := True;
         memory.Caption := value;
         end
      else
         begin
         memory.HasText := True;
         memory.Text := value;
         end;
      end;
end;

function ReadMessageImportFile(const aFileName: string;
                               out aPlan: TMessageImportPlan): boolean;
var
   raw: TBytes;
begin
   aPlan := nil;
   Result := ReadLinesFile(aFileName, raw);
   if not Result then
      begin
      Exit;
      end;
   aPlan := CollectMessageImport(raw);
end;

(* ------------------------------------------------------- what is shown *)

function ImportItemGroupText(aItem: TImportItem): string;
var
   m: TImportedMemory;
begin
   Result := '';
   if aItem is TImportedMemory then
      begin
      m := TImportedMemory(aItem);
      if m.CQBank and (m.Mode = CW) then
         begin
         Result := SImportGroupCQCW;
         end
      else if m.CQBank then
         begin
         Result := SImportGroupCQPhone;
         end
      else if m.Mode = CW then
         begin
         Result := SImportGroupEXCW;
         end
      else
         begin
         Result := SImportGroupEXPhone;
         end;
      end
   else if aItem is TImportedOtherMessage then
      begin
      Result := SImportGroupOther;
      end;
end;

function ImportItemKeyText(aItem: TImportItem): string;
begin
   Result := '';
   if aItem is TImportedMemory then
      begin
      Result := FunctionKeyDisplayName(TImportedMemory(aItem).Key);
      end
   else if aItem is TImportedOtherMessage then
      begin
      Result := string(TImportedOtherMessage(aItem).Name);
      end
   else if aItem is TImportSkippedLine then
      begin
      Result := string(TImportSkippedLine(aItem).Name);
      end;
end;

function ImportItemNewText(aItem: TImportItem): AnsiString;
begin
   Result := '';
   if (aItem is TImportedMemory) and TImportedMemory(aItem).HasText then
      begin
      Result := EscapedSpelling(TImportedMemory(aItem).Text);
      end
   else if aItem is TImportedOtherMessage then
      begin
      Result := TImportedOtherMessage(aItem).Value;
      end;
end;

function ImportItemNewCaption(aItem: TImportItem): AnsiString;
begin
   Result := '';
   if (aItem is TImportedMemory) and TImportedMemory(aItem).HasCaption then
      begin
      Result := EscapedSpelling(TImportedMemory(aItem).Caption);
      end;
end;

function ImportItemCurrentText(aItem: TImportItem): AnsiString;
var
   m: TImportedMemory;
begin
   Result := '';
   if aItem is TImportedMemory then
      begin
      m := TImportedMemory(aItem);
      if m.HasText then
         begin
         Result := EscapedSpelling(m.CurrentText);
         end
      else
         begin
         (* A caption-only line replaces the caption: that is what is shown. *)
         Result := EscapedSpelling(m.CurrentCaption);
         end;
      end
   else if aItem is TImportedOtherMessage then
      begin
      Result := UTF8Encode(TImportedOtherMessage(aItem).Current);
      end;
end;

function ImportItemStatusText(aItem: TImportItem): string;
var
   s: TImportSkippedLine;
   reason: string;
begin
   case aItem.Status of
      isNew:      Result := SImportStatusNew;
      isReplaces: Result := SImportStatusReplaces;
      isSame:     Result := SImportStatusSame;
   else
      begin
      s := TImportSkippedLine(aItem);
      case s.Reason of
         srNoEquals:   reason := SImportReasonNoEquals;
         srNotAMemory: reason := SImportReasonNotAMemory;
         srTooLong:    reason := UnicodeFormat(SImportReasonTooLong,
                                               [s.ValueLength, MESSAGE_EDIT_MAX_BYTES]);
         srHighByte:   reason := SImportReasonHighByte;
      else
         reason := SImportReasonNoRow;
      end;
      Result := UnicodeFormat(SImportStatusNotImported, [reason]);
      end;
   end;
end;

(* ----------------------------------------------------------- second pass *)

function ApplyMessageImport(aPlan: TMessageImportPlan): integer;
var
   i: integer;
   m: TImportedMemory;
   o: TImportedOtherMessage;
   recorded: boolean;
begin
   Result := 0;
   if aPlan = nil then
      begin
      Exit;
      end;

   for i := 0 to aPlan.MemoryCount - 1 do
      begin
      m := aPlan.Memory(i);
      if not m.Selected then
         begin
         logger.Info('[MessageImport] not selected: %s %s',
                     [ImportItemGroupText(m), ImportItemKeyText(m)]);
         Continue;
         end;
      (* ONE CALL PER MEMORY, so its text and caption are one row and one
        commit. A memory the file gives only a caption is applied as its
        CAPTION name: its text is left as it is. *)
      if m.HasText then
         begin
         recorded := ApplyAcceptedMessageEdit(m.Name, m.Text, m.HasCaption, m.Caption);
         end
      else
         begin
         recorded := ApplyAcceptedMessageEdit(m.Name + CAPTION_SUFFIX, m.Caption, False, '');
         end;
      Inc(Result);
      logger.Info('[MessageImport] imported %s %s: text %d bytes, caption %d bytes',
                  [ImportItemGroupText(m), ImportItemKeyText(m),
                   Length(m.Text), Length(m.Caption)]);

      if not recorded then
         begin
         logger.Warn('[MessageImport] %s is in force for this session but was ' +
                     'not saved in the contest log', [string(m.Name)]);
         end;
      end;

   for i := 0 to aPlan.OtherCount - 1 do
      begin
      o := aPlan.Other(i);
      if not o.Selected then
         begin
         logger.Info('[MessageImport] not selected: %s', [string(o.Name)]);
         Continue;
         end;
      (* THE WHITELIST ASKED AGAIN, HERE, because this call is a TRUSTED
        settings write for any name that is not a memory: nothing reaches it
        that does not resolve into the message group. *)
      if OtherMessagePath(o.Name) = '' then
         begin
         logger.Error('[MessageImport] %s is not an other-message name -- not applied',
                      [string(o.Name)]);
         Continue;
         end;
      (* THE O LIST'S OWN SAVE: no caption, so the value goes to CheckCommand
        as the operator's statement and the contest's row is committed. *)
      recorded := ApplyAcceptedMessageEdit(o.Name, o.Value, False, '');
      Inc(Result);
      logger.Info('[MessageImport] imported %s: %d bytes',
                  [string(o.Name), Length(o.Value)]);

      if not recorded then
         begin
         logger.Warn('[MessageImport] %s is in force for this session but was ' +
                     'not saved in the contest log', [string(o.Name)]);
         end;
      end;
end;

end.
