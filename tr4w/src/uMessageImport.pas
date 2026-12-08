unit uMessageImport;

(* IMPORT THE FUNCTION-KEY MEMORIES FROM A HISTORICAL TR4W .cfg (issue 429,
  item 3; NY4I approved the design 2026-12-07).

  Tools -> Program message -> "Import messages from a .cfg file...". An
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
  take, each with its reason. The caller asks the operator, and
  ApplyMessageImport writes only after a yes. A malformed line is reported and skipped; it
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
  one does -- WITH ONE EXCEPTION, OPEN, AND NOT THIS UNIT'S: a byte of #128
  and up (an accented letter, '<84>') reaches the memory as itself, but the
  log's message row does not keep it. Measured 2026-12-07
  (uTestOperatorCQMemory): 'TU <84>X' came back from the log as
  'TU ' + EF BF BD + 'X', U+FFFD. An Alt-P edit loses it the same way. The
  file itself is remembered nowhere.

  THE PARSER IS LENIENT, AND THIS UNIT DOES NOT SECOND-GUESS IT: it reads
  one key digit and a second only if it is 0..2, so 'F13'..'F19' name F1,
  and text after the key is ignored. A file D7 wrote holds only names it
  wrote; a hand-edited one could hold such a typo, and the later line wins. *)

{$I tr4w.inc}

interface

uses
  Classes,    (* TStringList *)
  SysUtils,
  Contnrs;    (* TObjectList *)

type
  (* ONE MEMORY THE FILE DEFINES: its text, its caption, or both. Name is
    LogCW.MessageMemoryCommand's spelling of it ('CQ CW MEMORY F1',
    'EX SSB MEMORY ALTF4'), so a CW line and a DIG line naming the same key
    are the same memory, as they are the same row. *)
  TImportedMemory = class
  public
    Name: AnsiString;
    HasText: boolean;
    Text: AnsiString;
    HasCaption: boolean;
    Caption: AnsiString;
  end;

  (* WHAT THE FILE DEFINES, AND WHAT IT COULD NOT -- the first pass's answer.
    Owns its memories. Skipped holds one line per message line that is not
    imported, 'line N: NAME: reason', for the log; it names no value. *)
  TMessageImportPlan = class
  private
    FMemories: TObjectList;
    FSkipped: TStringList;
    function FindMemory(const aName: AnsiString): TImportedMemory;
  public
    constructor Create;
    destructor Destroy; override;
    function MemoryCount: integer;
    function Memory(aIndex: integer): TImportedMemory;
    function SkippedCount: integer;
    property Skipped: TStringList read FSkipped;
  end;

(* THE FIRST PASS: the file's bytes in, the memories it defines and the
  message lines it cannot take out. Applies nothing, writes nothing, shows
  nothing. The caller owns the result. *)
function CollectMessageImport(const aRaw: TBytes): TMessageImportPlan;

(* THE FIRST PASS OVER A FILE: False, with aPlan nil, when the file cannot be
  read or is empty. *)
function ReadMessageImportFile(const aFileName: string;
                               out aPlan: TMessageImportPlan): boolean;

(* THE SECOND PASS -- call it only after the operator has said yes. Applies
  every memory in aPlan through ApplyAcceptedMessageEdit and answers how many
  were applied. A memory the file does not define is not touched. One whose
  log row could not be committed is still in force for this session and is
  counted; the log says it was not saved (the store has already told the
  operator once, when it stopped writing). Main thread only, as every memory
  write is. *)
function ApplyMessageImport(aPlan: TMessageImportPlan): integer;

implementation

uses
  VC,                (* ModeType -- ParseMessageMemoryCommand's out *)
  TF,                (* ReadLinesFile / NextLineSpan -- the loader's own reader *)
  utils_text,        (* AnsiStringFromBytes *)
  LogCW,             (* ParseMessageMemoryCommand / MessageMemoryCommand *)
  uEditMessageForm,  (* MessageEditFits / ApplyAcceptedMessageEdit -- what OK runs *)
  MainUnit,          (* logger *)
  Log4D;

const
  (* The name's tail that makes a line the CAPTION of a memory. *)
  CAPTION_SUFFIX: AnsiString = ' CAPTION';   (* typed: it is joined to an AnsiString name *)

(* ------------------------------------------------------------------ plan *)

constructor TMessageImportPlan.Create;
begin
   inherited Create;
   FMemories := TObjectList.Create(True);
   FSkipped := TStringList.Create;
end;

destructor TMessageImportPlan.Destroy;
begin
   FSkipped.Free;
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

function TMessageImportPlan.SkippedCount: integer;
begin
   Result := FSkipped.Count;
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
  other setting). A memory name starts with its bank and holds MEMORY; a
  message template such as 'CQ EXCHANGE' does not, and is not imported. *)
function LooksLikeMessageMemory(const aName: AnsiString): boolean;
begin
   Result := ((Copy(aName, 1, 3) = 'CQ ') or (Copy(aName, 1, 3) = 'EX ')) and
             (Pos(AnsiString('MEMORY'), aName) > 0);
end;

procedure NoteSkipped(aPlan: TMessageImportPlan; aLine: integer;
                      const aName: AnsiString; const aReason: string);
begin
   (* TStringList holds AnsiStrings in this tree; the cast is the stated
     boundary (UTF-8 under the process code page), for the log line. *)
   aPlan.Skipped.Add(AnsiString(UnicodeFormat('line %d: %s: %s',
                                     [aLine, string(aName), aReason])));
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
            NoteSkipped(Result, lineNo, Copy(line, 1, 40), 'no ''='' after the name');
            end;
         Continue;
         end;

      name := TrimBlankBytes(Copy(line, 1, eq - 1));
      value := TrimBlankBytes(Copy(line, eq + 1, MaxInt));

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
         NoteSkipped(Result, lineNo, Copy(name, 1, 40),
                     'not a function-key memory (CQ or EX; CW, SSB or DIG; ' +
                     'F1..F12, CONTROLF1..F12, ALTF1..F12)');
         Continue;
         end;

      if not MessageEditFits(value) then
         begin
         NoteSkipped(Result, lineNo, name,
                     UnicodeFormat('%d bytes, and a message holds %d -- not cut',
                                     [Length(value), MESSAGE_EDIT_MAX_BYTES]));
         Continue;
         end;

      memoryName := AnsiString(MessageMemoryCommand(cqBank, mode, key));
      if memoryName = '' then
         begin
         NoteSkipped(Result, lineNo, name, 'names no memory row');
         Continue;
         end;

      memory := Result.FindMemory(memoryName);
      if memory = nil then
         begin
         memory := TImportedMemory.Create;
         memory.Name := memoryName;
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

(* ----------------------------------------------------------- second pass *)

function ApplyMessageImport(aPlan: TMessageImportPlan): integer;
var
   i: integer;
   m: TImportedMemory;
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

      if not recorded then
         begin
         logger.Warn('[MessageImport] %s is in force for this session but was ' +
                     'not saved in the contest log', [string(m.Name)]);
         end;
      end;
end;

end.
