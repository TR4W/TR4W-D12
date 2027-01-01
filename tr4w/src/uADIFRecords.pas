unit uADIFRecords;

(* AN ADI FILE'S TEXT, CUT INTO ITS RECORDS. A leaf.

   THE TAGS DECIDE, NEVER THE LINES (ADIF 3.1.8 section IV.A): a header ends at
   <EOH> and a record at <EOR>, in either case, wherever they stand. The import
   read line by line and wanted <EOH> alone on its line, so a file whose header
   ended with it (adifmt writes one) had every record taken for header and
   nothing was imported (2027-01-01). For the same reason a file with no header
   gave nothing, and a record written one field to a line was never read.

   A FIELD'S VALUE IS STEPPED OVER BY ITS LENGTH, so a comment that holds the
   text "<eor>" ends nothing. A length that reaches past the end of the file is
   wrong and is not believed: the damage stays in that one record. So is one
   that reaches past an <EOR> which closes its line, because only a multiline
   field may hold a line break (section III.C). A multiline field may hold that
   very text, so its length is believed when the record reads on after it as one
   record: to an <EOR>, with no field given twice. *)

{$I tr4w.inc}

interface

uses
   Generics.Collections;

type
   TADIFRecordTexts = array of string;

   (* THE FIRST PLACE EACH CONTACT WAS IMPORTED WITH, by call, band and mode: a
      later record of the same contact from another place is a county line. *)
   TFirstPlaces = class
   private
      FPlaces: TDictionary<string, string>;
   public
      constructor Create;
      destructor Destroy; override;
      (* aKey was seen before, with another place. Its first place is kept. *)
      function SeenElsewhere(const aKey, aPlace: string): boolean;
   end;

(* The records of aText, each up to and including its <EOR>, without the header.
   aIncomplete counts what was there and never ended: a record with no <EOR>, at
   the end of the file or with another one begun after it. aFirst is the first
   of those, for a report. *)
function SplitADIFRecords(const aText: string; out aIncomplete: integer;
   out aFirst: string): TADIFRecordTexts;

(* WHY A FILE WITH THIS TEXT GAVE NO RECORD, for the operator: each cause has
   its own words, because each has its own cure. Ask it only then. *)
function WhyNoADIFRecords(const aText: string): string;

(* The start of a record, on one line, as a report quotes it. *)
function ADIFRecordExcerpt(const aRecord: string): string;

implementation

uses
   SysUtils,
   StrUtils,
   Math;       (* IfThen for integers *)

type
   TADIFSplitter = class
   private
      FText: string;
      FUpper: string;
      FRecords: TADIFRecordTexts;
      FCount: integer;
      FIncomplete: integer;
      FUnfinished: integer;   (* not counted yet: the header may claim them *)
      FFirst: string;         (* the first incomplete record *)
      FFirstUnfinished: string;
      FStart: integer;        (* of the record in hand *)
      FLineStart: integer;
      FNames: array of string;
      FNameCount: integer;
      procedure BeginRecord(aAt: integer);
      procedure AddRecord(aEnd: integer);
      procedure NoteUnfinished(aEnd: integer);
      procedure CountUnfinished;
      function  NameKnown(const aName: string; aCount: integer): boolean;
      function  NameSeen(const aName: string): boolean;
      procedure AddName(const aName: string);
      function  ReadTag(aAt: integer; out aClose, aSize: integer;
                        out aName: string; out aMultiline: boolean): boolean;
      function  HoldsAClosingEOR(aFrom, aLength: integer): boolean;
      function  ReadsOnAsOneRecord(aFrom: integer): boolean;
      function  LengthIsWrong(aFrom, aLength: integer; aMultiline: boolean): boolean;
      procedure Run;
   public
      constructor Create(const aText: string);
   end;

constructor TFirstPlaces.Create;
begin
   inherited Create;
   FPlaces := TDictionary<string, string>.Create;
end;

destructor TFirstPlaces.Destroy;
begin
   FreeAndNil(FPlaces);
   inherited Destroy;
end;

function TFirstPlaces.SeenElsewhere(const aKey, aPlace: string): boolean;
var
   key, first: string;
begin
   Result := False;
   key := UnicodeUpperCase(aKey);
   if FPlaces.TryGetValue(key, first) then
      begin
      Result := first <> aPlace;
      end
   else
      begin
      FPlaces.Add(key, aPlace);
      end;
end;

constructor TADIFSplitter.Create(const aText: string);
begin
   inherited Create;
   FText := aText;
   FUpper := UnicodeUpperCase(aText);
   FStart := 1;
   FLineStart := 1;
end;

procedure TADIFSplitter.BeginRecord(aAt: integer);
begin
   FStart := aAt;
   FNameCount := 0;
end;

(* What is in hand, up to aEnd, never ended. *)
procedure TADIFSplitter.NoteUnfinished(aEnd: integer);
begin
   if FUnfinished = 0 then
      begin
      FFirstUnfinished := Trim(Copy(FText, FStart, aEnd - FStart + 1));
      end;
   Inc(FUnfinished);
end;

procedure TADIFSplitter.CountUnfinished;
begin
   if (FIncomplete = 0) and (FUnfinished > 0) then
      begin
      FFirst := FFirstUnfinished;
      end;
   FIncomplete := FIncomplete + FUnfinished;
   FUnfinished := 0;
end;

procedure TADIFSplitter.AddRecord(aEnd: integer);
begin
   if FCount = Length(FRecords) then
      begin
      SetLength(FRecords, 2 * FCount + 64);
      end;
   FRecords[FCount] := Copy(FText, FStart, aEnd - FStart + 1);
   Inc(FCount);
   CountUnfinished;
end;

(* Is aName one of the first aCount names? *)
function TADIFSplitter.NameKnown(const aName: string; aCount: integer): boolean;
var
   i: integer;
begin
   Result := False;
   for i := 0 to aCount - 1 do
      begin
      if FNames[i] = aName then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

(* Was this field already in the record in hand? It is noted if not. *)
function TADIFSplitter.NameSeen(const aName: string): boolean;
begin
   Result := NameKnown(aName, FNameCount);
   if not Result then
      begin
      AddName(aName);
      end;
end;

procedure TADIFSplitter.AddName(const aName: string);
begin
   if FNameCount = Length(FNames) then
      begin
      SetLength(FNames, 2 * FNameCount + 32);
      end;
   FNames[FNameCount] := aName;
   Inc(FNameCount);
end;

(* THE DATA SPECIFIER AT aAt, which is a '<': <NAME:LENGTH> or <NAME:LENGTH:TYPE>.
   False for anything else. aMultiline: may its value hold a line break -- the
   MultilineString fields of section III.B, one that says so by its type (M),
   and an application's own field, which is one unless its type says otherwise. *)
function TADIFSplitter.ReadTag(aAt: integer; out aClose, aSize: integer;
   out aName: string; out aMultiline: boolean): boolean;
var
   colon: integer;
   tag, sizeText, typeText: string;
begin
   Result := False;
   aName := '';
   aSize := 0;
   aMultiline := False;
   aClose := PosEx('>', FText, aAt);
   if aClose = 0 then
      begin
      Exit;
      end;
   tag := Copy(FUpper, aAt + 1, aClose - aAt - 1);
   colon := Pos(':', tag);
   if colon = 0 then
      begin
      Exit;
      end;
   aName := Copy(tag, 1, colon - 1);
   sizeText := Copy(tag, colon + 1, MaxInt);
   typeText := '';
   colon := Pos(':', sizeText);
   if colon > 0 then
      begin
      typeText := Copy(sizeText, colon + 1, MaxInt);
      sizeText := Copy(sizeText, 1, colon - 1);
      end;
   Result := TryStrToInt(sizeText, aSize);
   aMultiline := (typeText = 'M') or
                 (aName = 'ADDRESS') or (aName = 'NOTES') or (aName = 'RIG') or
                 (aName = 'QSLMSG') or (aName = 'QSLMSG_RCVD') or
                 ((Copy(aName, 1, 4) = 'APP_') and (typeText = ''));
end;

(* From aFrom, is there an <EOR> before any field the record in hand, or the
   text read here, already gave? A '>' before a '<' is the middle of a tag. *)
function TADIFSplitter.ReadsOnAsOneRecord(aFrom: integer): boolean;
var
   p, close, size, names: integer;
   name: string;
   multiline: boolean;
begin
   Result := False;
   names := FNameCount;
   try
      p := aFrom;
      while p <= Length(FText) do
         begin
         if FText[p] = '>' then
            begin
            Exit;
            end;
         if FText[p] <> '<' then
            begin
            Inc(p);
            Continue;
            end;
         if Copy(FUpper, p, 5) = '<EOR>' then
            begin
            Result := True;
            Exit;
            end;
         if ReadTag(p, close, size, name, multiline) then
            begin
            if (size < 0) or (size > Length(FText) - close) or
               NameKnown(name, FNameCount) then
               begin
               Exit;
               end;
            AddName(name);
            p := close + 1 + size;
            end
         else
            begin
            Inc(p);
            end;
         end;
   finally
      FNameCount := names;
   end;
end;

function TADIFSplitter.LengthIsWrong(aFrom, aLength: integer; aMultiline: boolean): boolean;
begin
   Result := (aLength < 0) or (aLength > Length(FText) - aFrom + 1);
   if (not Result) and HoldsAClosingEOR(aFrom, aLength) then
      begin
      Result := not (aMultiline and ReadsOnAsOneRecord(aFrom + aLength));
      end;
end;

(* An <EOR> that is the last thing on its line, within these characters. *)
function TADIFSplitter.HoldsAClosingEOR(aFrom, aLength: integer): boolean;
var
   at, after: integer;
begin
   Result := False;
   if aLength < 5 then
      begin
      Exit;
      end;
   at := PosEx('<EOR>', FUpper, aFrom);
   while (at > 0) and (at + 4 < aFrom + aLength) do
      begin
      after := at + 5;
      while (after <= Length(FText)) and ((FText[after] = ' ') or (FText[after] = #9)) do
         begin
         Inc(after);
         end;
      if (after > Length(FText)) or (FText[after] = #13) or (FText[after] = #10) then
         begin
         Result := True;
         Exit;
         end;
      at := PosEx('<EOR>', FUpper, at + 5);
      end;
end;

procedure TADIFSplitter.Run;
var
   p, close, size: integer;
   tag, name: string;
   multiline: boolean;
begin
   p := 1;
   while p <= Length(FText) do
      begin
      if (FText[p] = #10) or (FText[p] = #13) then
         begin
         FLineStart := p + 1;
         end;
      if FText[p] <> '<' then
         begin
         Inc(p);
         Continue;
         end;

      close := PosEx('>', FText, p);
      if close = 0 then
         begin
         Break;
         end;
      tag := Copy(FUpper, p + 1, close - p - 1);

      if tag = 'EOR' then
         begin
         AddRecord(close);
         BeginRecord(close + 1);
         p := close + 1;
         Continue;
         end;
      if tag = 'EOH' then
         begin
         (* All of it since the last record was header. *)
         FUnfinished := 0;
         BeginRecord(close + 1);
         p := close + 1;
         Continue;
         end;

      if not ReadTag(p, close, size, name, multiline) then
         begin
         Inc(p);   (* a '<' in free text *)
         Continue;
         end;

      (* A FIELD A SECOND TIME, ON A LATER LINE: the record before it never
         ended, and this line begins another. Joined, the two would import as
         one contact made of both. *)
      if NameSeen(name) and (FLineStart > FStart) and
         (Trim(Copy(FText, FStart, FLineStart - FStart)) <> '') then
         begin
         NoteUnfinished(FLineStart - 1);
         BeginRecord(FLineStart);
         p := FLineStart;
         Continue;
         end;

      p := close + 1;
      if not LengthIsWrong(p, size, multiline) then
         begin
         p := p + size;
         end;
      end;

   if Trim(Copy(FText, FStart, MaxInt)) <> '' then
      begin
      NoteUnfinished(Length(FText));
      end;
   CountUnfinished;
   SetLength(FRecords, FCount);
end;

function SplitADIFRecords(const aText: string; out aIncomplete: integer;
   out aFirst: string): TADIFRecordTexts;
var
   splitter: TADIFSplitter;
begin
   splitter := TADIFSplitter.Create(aText);
   try
      splitter.Run;
      Result := splitter.FRecords;
      aIncomplete := splitter.FIncomplete;
      aFirst := splitter.FFirst;
   finally
      splitter.Free;
   end;
end;

function WhyNoADIFRecords(const aText: string): string;
var
   upper: string;
   header: integer;
   rest: string;
begin
   upper := UnicodeUpperCase(aText);
   header := Pos('<EOH>', upper);
   rest := Trim(Copy(aText, IfThen(header > 0, header + 5, 1), MaxInt));
   if Trim(aText) = '' then
      begin
      Result := 'the file is empty';
      end
   else if (header > 0) and (rest = '') then
      begin
      Result := 'the file holds an ADIF header and no QSOs';
      end
   else if (Pos('<', rest) > 0) and (Pos(':', rest) > 0) and (Pos('>', rest) > 0) then
      begin
      Result := 'none of its records ends with <EOR>, so no QSO could be read. The first ' +
                'text where a QSO should be is "' + ADIFRecordExcerpt(rest) + '"';
      end
   else
      begin
      Result := 'it does not look like an ADIF file: it holds no ADIF fields, such as <CALL:4>W1AW. ' +
                'It begins with "' + ADIFRecordExcerpt(rest) + '"';
      end;
end;

function ADIFRecordExcerpt(const aRecord: string): string;
const
   LONGEST = 80;
var
   i: integer;
begin
   Result := Trim(Copy(Trim(aRecord), 1, LONGEST));
   for i := 1 to Length(Result) do
      begin
      if Result[i] < ' ' then
         begin
         Result[i] := ' ';
         end;
      end;
   if Length(Trim(aRecord)) > LONGEST then
      begin
      Result := Result + '...';
      end;
end;

end.
