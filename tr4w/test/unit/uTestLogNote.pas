unit uTestLogNote;

(* THE NOTE LAYOUT -- uLogNote.

  A note's text lives in a region that starts at Prefix and runs on across the
  fields after it. .TRW files and multi-op peers carry notes in exactly that
  layout, so the helper that now owns it has to reproduce the bytes the program
  always wrote, not merely something that reads back. That is the test that
  matters most here: TestMatchesTheBytesTheProgramWrote builds one record the
  old way and one through SetNoteText and compares them whole.

  The rest pin the edges a note actually has: the longest one the writer
  allows, one past it, a short note over a long one, and an empty one. *)

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework, uLogGrid;

type
   TLogNoteTests = class(TTestCase)
   protected
      procedure TestTheRegionFitsInTheRecord;
      procedure TestTextRoundTrips;
      procedure TestMatchesTheBytesTheProgramWrote;
      procedure TestLongestNoteIsKeptWhole;
      procedure TestLongerNoteIsTruncated;
      procedure TestShorterNoteLeavesNoTail;
      procedure TestEmptyNote;
      procedure TestContextSurvivesTheText;
      procedure TestContextWithoutARadioOrOperator;
      procedure TestTheLogRowShowsTheNote;
      procedure TestTheGridDrawsTheNoteAcrossTheEmptyCells;
      (* The grid's rows: record 0 is a note, record 1 is empty. *)
      procedure FetchRows(Sender: TObject; const aFirstIndex: Int64;
                          var aRows: array of TLogGridRow);
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils, Types, Forms, Graphics, LCLType, LMessages,
   VC, uLogNote,
   MainUnit,            (* LogRowTextFor -- the log grid's row text *)
   uTestShowOffScreen,  (* ShowOffScreen *)
   utils_text;   (* SetCharBufferBytes, CharBufferBytes -- the operator buffer *)

(* THE ONLY ARITHMETIC ON ADDRESSES ANYWHERE NEAR THIS LAYOUT, AND IT IS IN A
  TEST. It is what proves the Move and FillChar in uLogNote cannot leave the
  record: if ContestExchange ever shrinks behind Prefix, this fails before a
  note is written past the end of one. *)
procedure TLogNoteTests.TestTheRegionFitsInTheRecord;
var
   ce     : ContestExchange;
   offset : integer;
begin
   BeginTest('the note region lies wholly inside ContestExchange');
   offset := integer(PtrUInt(@ce.Prefix) - PtrUInt(@ce));
   Check(offset + NOTE_MAX_LENGTH <= SizeOf(ContestExchange),
         Format('Prefix is at byte %d of a %d-byte record, leaving %d for a note',
                [offset, integer(SizeOf(ContestExchange)),
                 integer(SizeOf(ContestExchange)) - offset]));
end;

procedure TLogNoteTests.TestTextRoundTrips;
var
   ce : ContestExchange;
begin
   BeginTest('a note that is set is the note that is read');
   ce.Clear;
   ce.ceRecordKind := rkNote;
   SetNoteText(ce, 'the rig drifted 200 Hz after the band change');
   CheckEquals('the rig drifted 200 Hz after the band change',
               string(NoteText(ce)), 'the text comes back whole');
end;

(* THE COMPATIBILITY TEST. The record built the way tr4w_add_note_in_log built
  it, before this unit existed, against the one SetNoteText builds. They must
  match to the byte: that record is what a .TRW holds and what a multi-op peer
  receives. CompareMem is right here and nowhere else -- the question IS the
  memory layout. *)
procedure TLogNoteTests.TestMatchesTheBytesTheProgramWrote;
var
   original  : ContestExchange;
   viaHelper : ContestExchange;
   s         : ShortString;
begin
   BeginTest('SetNoteText writes exactly the bytes the note writer always wrote');
   s := 'QSY to 14.025 for the pileup';

   original.Clear;
   original.ceRecordKind := rkNote;
   Move(s[1], original.Prefix, Length(s));

   viaHelper.Clear;
   viaHelper.ceRecordKind := rkNote;
   SetNoteText(viaHelper, s);

   CheckTrue(original.SameBytes(viaHelper),
             'the two records are identical, byte for byte');
end;

procedure TLogNoteTests.TestLongestNoteIsKeptWhole;
var
   ce   : ContestExchange;
   text : AnsiString;
begin
   BeginTest('a note of exactly NOTE_MAX_LENGTH comes back whole');
   text := AnsiString(StringOfChar('x', NOTE_MAX_LENGTH));
   ce.Clear;
   SetNoteText(ce, text);
   CheckEquals(NOTE_MAX_LENGTH, Length(NoteText(ce)),
               'all of it, with no terminator inside the region to stop at');
   CheckEquals(string(text), string(NoteText(ce)), 'and it is the same text');
end;

procedure TLogNoteTests.TestLongerNoteIsTruncated;
var
   ce   : ContestExchange;
   text : AnsiString;
begin
   BeginTest('a note longer than NOTE_MAX_LENGTH keeps its first NOTE_MAX_LENGTH');
   text := AnsiString(StringOfChar('a', NOTE_MAX_LENGTH) + StringOfChar('b', 20));
   ce.Clear;
   SetNoteText(ce, text);
   CheckEquals(string(Copy(text, 1, NOTE_MAX_LENGTH)), string(NoteText(ce)),
               'truncated at the region, as the writer always truncated');
end;

procedure TLogNoteTests.TestShorterNoteLeavesNoTail;
var
   ce : ContestExchange;
begin
   BeginTest('a short note written over a long one leaves none of the long one');
   ce.Clear;
   SetNoteText(ce, AnsiString(StringOfChar('z', 60)));
   SetNoteText(ce, 'short');
   CheckEquals('short', string(NoteText(ce)),
               'the region was cleared, not just overwritten at the front');
end;

procedure TLogNoteTests.TestEmptyNote;
var
   ce : ContestExchange;
begin
   BeginTest('an empty note reads back empty');
   ce.Clear;
   SetNoteText(ce, AnsiString(StringOfChar('q', 30)));
   SetNoteText(ce, '');
   CheckEquals('', string(NoteText(ce)), 'nothing left in the region');
end;

(* THE NOTE'S CONTEXT SURVIVES ITS TEXT (issue 21). tr4w_add_note_in_log now
  stores the frequency, and the band, mode and operator were always stamped;
  the note report prints them. A full-length note must leave all four alone,
  or the report would print the note's own bytes as a band or an operator. *)
procedure TLogNoteTests.TestContextSurvivesTheText;
var
   ce : ContestExchange;
begin
   BeginTest('a full-length note leaves band, mode, frequency and operator alone');
   ce := Default(ContestExchange);
   ce.ceRecordKind := rkNote;
   ce.Band := Band20;
   ce.Mode := CW;
   ce.Frequency := 14025370;
   SetCharBufferBytes(ce.ceOperator, 'NY4I');
   SetNoteText(ce, AnsiString(StringOfChar('x', NOTE_MAX_LENGTH)));
   CheckEquals(Ord(Band20), Ord(ce.Band), 'band');
   CheckEquals(Ord(CW), Ord(ce.Mode), 'mode');
   CheckEquals(14025370, ce.Frequency, 'frequency');
   CheckEquals('NY4I', string(CharBufferBytes(ce.ceOperator)), 'operator');
   CheckEquals('20 CW 14025.3 NY4I', string(NoteContextText(ce)),
               'the report line''s context: band, mode, kHz to 100 Hz, operator');
end;

procedure TLogNoteTests.TestContextWithoutARadioOrOperator;
var
   ce : ContestExchange;
begin
   BeginTest('no radio and no operator: the context is band and mode');
   ce := Default(ContestExchange);
   ce.ceRecordKind := rkNote;
   ce.Band := Band40;
   ce.Mode := Phone;
   SetNoteText(ce, 'no rig connected');
   CheckEquals('40 SSB', string(NoteContextText(ce)),
               'a zero frequency and an empty operator are left out');
end;

type
   TLogColumns = array[LogColumnsType] of TLogColumnsInfo;

(* The columns numbered as CreateMainWindow numbers them. Gives what was there. *)
function NumberTheColumns: TLogColumns;
var
   c    : LogColumnsType;
   next : integer;
begin
   next := 0;
   for c := Low(LogColumnsType) to High(LogColumnsType) do
      begin
      Result[c] := ColumnsArray[c];
      ColumnsArray[c].pos := 255;
      if ColumnsArray[c].Enable then
         begin
         ColumnsArray[c].pos := next;
         Inc(next);
         end;
      end;
end;

procedure RestoreTheColumns(const aSaved: TLogColumns);
var
   c : LogColumnsType;
begin
   for c := Low(LogColumnsType) to High(LogColumnsType) do
      begin
      ColumnsArray[c] := aSaved[c];
      end;
end;

function NoteWithItsPlace: ContestExchange;
begin
   Result := Default(ContestExchange);
   Result.ceRecordKind := rkNote;
   Result.Band := Band20;
   Result.Mode := CW;
   Result.Frequency := 14025370;
   SetCharBufferBytes(Result.ceOperator, 'NY4I');
   SetNoteText(Result, 'this is a test note');
end;

(* THE BAND AND MODE REPLACED THE NOTE (issue 21, NY4I 2026-12-31): the row read
  "20CW" in the callsign column and the note was nowhere. *)
procedure TLogNoteTests.TestTheLogRowShowsTheNote;
var
   ce    : ContestExchange;
   row   : TLogRowText;
   saved : TLogColumns;
begin
   BeginTest('a note''s log row: the note under Callsign, the rest in its own column');
   saved := NumberTheColumns;
   try
   ce := NoteWithItsPlace;
   LogRowTextFor(ce, row);
   CheckEquals('Note: this is a test note', row[logColCallsign], 'callsign column');
   CheckEquals('20CW', StringReplace(row[logColBand], ' ', '', [rfReplaceAll]), 'band column');
   CheckEquals('14025.37', row[logColFreq], 'frequency column');
   CheckEquals('NY4I', row[logColOperator], 'operator column');

   ce.ceQSO_Deleted := True;
   LogRowTextFor(ce, row);
   CheckEquals('Note: this is a test note', row[logColCallsign], 'a deleted note still reads');
   CheckTrue(row[logColBand] <> '20CW', 'and its band column says that it is deleted');
   finally
      RestoreTheColumns(saved);
   end;
end;

procedure TLogNoteTests.FetchRows(Sender: TObject; const aFirstIndex: Int64;
                                  var aRows: array of TLogGridRow);
var
   i : integer;
begin
   for i := Low(aRows) to High(aRows) do
      begin
      aRows[i].Valid := aFirstIndex + i < 3;
      if aFirstIndex + i = 0 then
         begin
         LogRowTextFor(NoteWithItsPlace, aRows[i].Text);
         aRows[i].Text[logColCallsign] := StringOfChar('W', NOTE_MAX_LENGTH);
         aRows[i].IsNote := True;
         end;
      end;
end;

procedure TLogNoteTests.TestTheGridDrawsTheNoteAcrossTheEmptyCells;
var
   form    : TForm;
   grid    : TLogGrid;
   picture : TBitmap;
   call    : integer;
   saved   : TLogColumns;
   c       : LogColumnsType;

   (* Has the cell anything drawn on its background? *)
   function CellHasText(const aCol, aRow: integer): boolean;
   var
      area : TRect;
      x, y : integer;
      back : TColor;
   begin
      Result := False;
      area := grid.CellRect(aCol, aRow);
      back := picture.Canvas.Pixels[area.Left + 1, area.Top + 1];
      for y := area.Top + 1 to area.Bottom - 2 do
         begin
         for x := area.Left + 1 to area.Right - 3 do
            begin
            if picture.Canvas.Pixels[x, y] <> back then
               begin
               Result := True;
               Exit;
               end;
            end;
         end;
   end;

begin
   BeginTest('the log grid draws a note on across the empty cells after the callsign');
   if Application <> nil then
      begin
      Application.Initialize;
      end;
   saved := NumberTheColumns;
   form := TForm.CreateNew(nil);
   picture := nil;
   try
      form.ClientWidth  := 900;
      form.ClientHeight := 200;
      grid := TLogGrid.Create(form);
      grid.Parent := form;
      grid.SetBounds(0, 0, 900, 200);
      grid.Sizing := lgsFitAndFill;
      grid.DefaultRowHeight := 24;
      grid.OnFetchRows := FetchRows;
      grid.BuildColumns;
      grid.RecordCount := 3;
      (* Away from both rows that are looked at: a focus rectangle is ink too. *)
      grid.Row := grid.FixedRows + 2;
      ShowOffScreen(form);

      call := 0;
      for c := Low(LogColumnsType) to High(LogColumnsType) do
         begin
         if ColumnsArray[c].Enable and
            (ColumnsArray[c].pos < ColumnsArray[logColCallsign].pos) then
            begin
            Inc(call);
            end;
         end;

      (* The grid paints into the picture itself. NOT GetFormImage: Windows leaves
        out a window that is not shown, and the build machine runs this as a
        service, which shows none. *)
      picture := TBitmap.Create;
      picture.SetSize(grid.ClientWidth, grid.ClientHeight);
      grid.Perform(LM_PAINT, WPARAM(picture.Canvas.Handle), 0);
      CheckTrue(CellHasText(call, grid.FixedRows), 'the callsign cell');
      CheckTrue(CellHasText(call + 1, grid.FixedRows), 'and the empty cell after it');
      CheckFalse(CellHasText(call + 1, grid.FixedRows + 1),
                 'but not on the row below, which is no note');
   finally
      picture.Free;
      form.Free;
      RestoreTheColumns(saved);
   end;
end;

procedure TLogNoteTests.RunAllTests;
begin
   TestTheRegionFitsInTheRecord;
   TestTextRoundTrips;
   TestMatchesTheBytesTheProgramWrote;
   TestLongestNoteIsKeptWhole;
   TestLongerNoteIsTruncated;
   TestShorterNoteLeavesNoTail;
   TestEmptyNote;
   TestContextSurvivesTheText;
   TestContextWithoutARadioOrOperator;
   TestTheLogRowShowsTheNote;
   TestTheGridDrawsTheNoteAcrossTheEmptyCells;
end;

end.
