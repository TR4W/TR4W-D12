(*
 Copyright Thomas M. Schaefer, NY4I (c) 2026.
 This file is part of TR4W  (SRC)
 TR4W is free software: you can redistribute it and/or
 modify it under the terms of the GNU General Public License as
 published by the Free Software Foundation, either version 3 of the
 License, or (at your option) any later version.
 TR4W is distributed in the hope that it will be useful,
 but WITHOUT ANY WARRANTY; without even the implied warranty of
 MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 GNU General Public License for more details.
 You should have received a copy of the GNU General
     Public License along with TR4W in  GPL_License.TXT.
If not, ref:
http://www.gnu.org/licenses/gpl-3.0.txt
 *)
(* RECEIVED AND SENT DIGITAL TEXT AS LINES OF TOKENS (issue 460, stage 1).
  PURE: no UI, no global, no clock.  A view reads it and paints it; the engine
  (MMTTY or fldigi) feeds it chunks.

  FEED.  Feed takes chunks that may split a word.  A byte below 32 other than
  CR and LF becomes a space; CR and LF end the line; a byte of 128 and up is
  kept as it is.  A space or a '.' ends a word (the rule uMMTTY's
  mmttyProcessChar used), and both are kept, as one dtkSpace token.

  TOKENS.  A word still being received is a dtkWord; when its terminator
  arrives it is classified and becomes a dtkCall if it is one.  So a view can
  show the half word at once and sees it change kind later.  A call is 3 to 8
  characters of 0-9, A-Z, a-z and '/' with at least one digit and one letter,
  and not a report word such as 5NN.  Lower case counts (NY4I, 2026-12-13:
  PSK31 operators often type lower case); the token keeps its text as
  received and the click glue upper-cases the call.  Any other byte makes the
  word a plain word.

  LINES.  A line is one direction (RX or TX): a change of direction, CR or LF
  starts a new line, and so does a separator once a line is
  DIGITAL_LINE_WRAP bytes long (the byte cap could never trim one endless
  line).  A blank line is never made.  A word of DIGITAL_WORD_MAX bytes is
  closed as a word whatever comes next.

  RING.  MaxLines (default 200) and MaxBytes (default 32768, the token text)
  drop WHOLE oldest lines.  The newest line is never dropped, so the word being
  received is always in a line that stays: a token never spans a trim.

  CHANGES.  Version goes up on every change.  Each line carries the Version it
  was last changed at (Revision), so a view that remembers the Version it drew
  last repaints the lines whose Revision is greater.  TrimmedCount is the
  total of lines dropped from the front, for a view that keeps its own index.

  DUPES AND NEW MULTIPLIERS.  Not decided here.  OnClassifyCall, when set, is
  asked once, at the moment a word becomes a call; its answer is the token's
  CallClass (Dupe and NewMult read it).  A later QSO does not re-ask.

  NOT THREAD-SAFE.  The caller serialises Feed and the readers.

  EXCHANGE RUNS (issue 460, NY4I).  FindDigitalExchangeRuns marks the words of
  a received line that form the contest's received exchange, as the contest
  states it (uExchangeShape; only the Field Days state one).  A run is the
  shape's word count of consecutive words in ONE line (a dtkSpace token
  between them is skipped; separators are merged, so there is one), in an RX
  line only, never starting at a call token, never including the word still
  being received (OpenWord), and runs never overlap.  A view draws the marks
  and a click takes DigitalRunText.  CouldStartRun (a run still arriving) is
  deliberately not used: a run is shown once its words are whole. *)
unit uDigitalText;

{$I ..\tr4w.inc}

interface

uses
   Classes, Contnrs,
   uExchangeShape;   (* TExchangeShape, TExchangeQTHTest *)

const
   DIGITAL_DEFAULT_MAX_LINES = 200;
   DIGITAL_DEFAULT_MAX_BYTES = 32768;
   DIGITAL_LINE_WRAP         = 240;
   DIGITAL_WORD_MAX          = 64;
   (* A line is ended at a space this many columns before the wrap column, so
      the next ordinary word still fits; a longer word is broken at the wrap. *)
   DIGITAL_WRAP_SLACK        = 6;

type
   TDigitalTokenKind  = (dtkWord, dtkCall, dtkSpace);

   TDigitalClickAction = (dcaNone, dcaSetCall, dcaAppendExchange, dcaReplaceCall);

   (* What a call would be if worked now, as the caller's classifier says. *)
   TDigitalCallClass = (dccNone, dccDupe, dccNewMult);

   (* Per token of a line: a token index, or -1.  See FindDigitalExchangeRuns. *)
   TDigitalRunBounds = array of integer;

   TDigitalToken = class
   private
      FText:  AnsiString;
      FKind:  TDigitalTokenKind;
      FIsTx:  boolean;
      FClass: TDigitalCallClass;
      function GetDupe: boolean;
      function GetNewMult: boolean;
   public
      constructor Create(const aText: AnsiString; aKind: TDigitalTokenKind;
                         aIsTx: boolean);
      property Text: AnsiString        read FText;
      property Kind: TDigitalTokenKind read FKind;
      property IsTx: boolean           read FIsTx;
      property CallClass: TDigitalCallClass read FClass;
      property Dupe: boolean           read GetDupe;
      property NewMult: boolean        read GetNewMult;
   end;

   TDigitalLine = class
   private
      FTokens:   TObjectList;
      FIsTx:     boolean;
      FRevision: integer;
      FBytes:    integer;
      function GetTokenCount: integer;
      function GetToken(aIndex: integer): TDigitalToken;
   public
      constructor Create(aIsTx: boolean);
      destructor Destroy; override;
      function Text: AnsiString;
      property TokenCount: integer read GetTokenCount;
      property Tokens[aIndex: integer]: TDigitalToken read GetToken;
      property IsTx: boolean       read FIsTx;
      property Revision: integer   read FRevision;
      property ByteCount: integer  read FBytes;
   end;

   (* Asked once per call token, when the word becomes a call. *)
   TDigitalClassifyCall = function(const aCall: AnsiString): TDigitalCallClass of object;

   TDigitalTokenizer = class
   private
      FLines:        TObjectList;
      FOpenWord:     TDigitalToken;    // the word being received; in the last line
      FNeedNewLine:  boolean;
      FHaveDir:      boolean;
      FDirIsTx:      boolean;
      FVersion:      integer;
      FTrimmed:      integer;
      FBytes:        integer;
      FMaxLines:     integer;
      FMaxBytes:     integer;
      FLineWrap:     integer;
      FOnClassify:   TDigitalClassifyCall;
      function  GetLineCount: integer;
      function  GetLine(aIndex: integer): TDigitalLine;
      procedure SetMaxLines(aValue: integer);
      procedure SetMaxBytes(aValue: integer);
      procedure SetLineWrap(aValue: integer);
      function  CurrentLine: TDigitalLine;
      procedure Touch(aLine: TDigitalLine);
      procedure Trim;
      procedure CloseWord;
      procedure PutChar(aChar: AnsiChar; aIsTx: boolean);
      procedure PutSeparator(aChar: AnsiChar);
      procedure PutWordChar(aChar: AnsiChar);
   public
      constructor Create;
      destructor Destroy; override;
      procedure Feed(const aChunk: AnsiString; aIsTx: boolean);
      procedure Clear;
      property LineCount: integer read GetLineCount;
      property Line[aIndex: integer]: TDigitalLine read GetLine;
      property Version: integer read FVersion;
      property TrimmedCount: integer read FTrimmed;
      property ByteCount: integer read FBytes;
      property MaxLines: integer read FMaxLines write SetMaxLines;
      property MaxBytes: integer read FMaxBytes write SetMaxBytes;
      (* The column a new line starts at: the form sets what its pane holds, so
         text wraps instead of running off the right edge.  Never below 8. *)
      property LineWrap: integer read FLineWrap write SetLineWrap;
      property OnClassifyCall: TDigitalClassifyCall read FOnClassify write FOnClassify;
      (* The word still being received (the newest line's last token), or nil.
         Not yet classified: a run never includes it. *)
      property OpenWord: TDigitalToken read FOpenWord;
   end;

(* The call rule, on a complete word. *)
function DigitalWordIsCall(const aWord: AnsiString): boolean;

(* What a click on aToken does.  aCallWindowEmpty: the operator's call window
  has no text.  aExtend: the operator asked to add to what is there instead of
  replacing it (a modifier key); it turns a call click on a filled window into
  an append, and changes nothing else. *)
function DigitalClickAction(const aToken: TDigitalToken;
                            aCallWindowEmpty: boolean;
                            aExtend: boolean): TDigitalClickAction;

(* THE CONTEST'S RECEIVED EXCHANGE IN ONE LINE.  For each token i of aLine,
  aFirst[i] and aLast[i] are the token indexes of the first and last word of
  the run token i lies in (the space between two run words included), or -1
  for both.  No runs at all for a TX line, a nil or empty shape.  aKnowsQTH is
  handed to the shape (the domestic table's answer; nil = literals only).
  aOpenWord, when it is in aLine, ends the words looked at. *)
procedure FindDigitalExchangeRuns(aLine: TDigitalLine;
                                  aShape: TExchangeShape;
                                  aKnowsQTH: TExchangeQTHTest;
                                  aOpenWord: TDigitalToken;
                                  out aFirst: TDigitalRunBounds;
                                  out aLast: TDigitalRunBounds);

(* The words of aLine from token aFirst to token aLast, space tokens left out,
  joined by single spaces, as received.  '' for a bad range. *)
function DigitalRunText(aLine: TDigitalLine; aFirst, aLast: integer): AnsiString;

implementation

uses
   SysUtils;

(* Report words that pass the call shape.  Compared in upper case. *)
function DigitalWordIsAReportWord(const aWord: AnsiString): boolean;
var
   upperWord: AnsiString;
begin
   upperWord := AnsiString(UpperCase(string(aWord)));
   Result := (upperWord = '5NN') or (upperWord = '5NN/');
end;

function DigitalWordIsCall(const aWord: AnsiString): boolean;
var
   i:        integer;
   c:        AnsiChar;
   hasDigit: boolean;
   hasAlpha: boolean;
begin
   Result := False;
   if (Length(aWord) < 3) or (Length(aWord) > 8) then
      begin
      Exit;
      end;

   hasDigit := False;
   hasAlpha := False;
   for i := 1 to Length(aWord) do
      begin
      c := aWord[i];
      if c in ['0'..'9'] then
         begin
         hasDigit := True;
         end
      else
         begin
         if c in ['A'..'Z', 'a'..'z'] then
            begin
            hasAlpha := True;
            end
         else
            begin
            if c <> '/' then
               begin
               Exit;
               end;
            end;
         end;
      end;

   Result := hasDigit and hasAlpha and (not DigitalWordIsAReportWord(aWord));
end;

function DigitalClickAction(const aToken: TDigitalToken;
                            aCallWindowEmpty: boolean;
                            aExtend: boolean): TDigitalClickAction;
begin
   Result := dcaNone;
   if aToken = nil then
      begin
      Exit;
      end;

   case aToken.Kind of
      dtkCall:
         begin
         if aCallWindowEmpty then
            begin
            Result := dcaSetCall;
            end
         else
            begin
            if aExtend then
               begin
               Result := dcaAppendExchange;
               end
            else
               begin
               Result := dcaReplaceCall;
               end;
            end;
         end;
      dtkWord:
         begin
         Result := dcaAppendExchange;
         end;
      else
         begin
         Result := dcaNone;
         end;
   end;
end;

procedure FindDigitalExchangeRuns(aLine: TDigitalLine;
                                  aShape: TExchangeShape;
                                  aKnowsQTH: TExchangeQTHTest;
                                  aOpenWord: TDigitalToken;
                                  out aFirst: TDigitalRunBounds;
                                  out aLast: TDigitalRunBounds);
var
   tokenCount: integer;
   wordIndex:  array of integer;    (* token index of each whole word *)
   wordCount:  integer;
   need:       integer;
   words:      array of AnsiString;
   token:      TDigitalToken;
   w:          integer;
   k:          integer;
   i:          integer;
   first:      integer;
   last:       integer;
begin
   aFirst := nil;
   aLast := nil;
   if aLine = nil then
      begin
      Exit;
      end;
   tokenCount := aLine.TokenCount;
   SetLength(aFirst, tokenCount);
   SetLength(aLast, tokenCount);
   for i := 0 to tokenCount - 1 do
      begin
      aFirst[i] := -1;
      aLast[i] := -1;
      end;

   if aLine.IsTx or (aShape = nil) or aShape.IsEmpty then
      begin
      Exit;
      end;
   need := aShape.WordCount;

   SetLength(wordIndex, tokenCount);
   wordCount := 0;
   for i := 0 to tokenCount - 1 do
      begin
      token := aLine.Tokens[i];
      if token = aOpenWord then
         begin
         Break;
         end;
      if token.Kind <> dtkSpace then
         begin
         wordIndex[wordCount] := i;
         Inc(wordCount);
         end;
      end;

   SetLength(words, need);
   w := 0;
   while w + need <= wordCount do
      begin
      if aLine.Tokens[wordIndex[w]].Kind = dtkCall then
         begin
         Inc(w);
         Continue;
         end;
      for k := 0 to need - 1 do
         begin
         words[k] := aLine.Tokens[wordIndex[w + k]].Text;
         end;
      if aShape.MatchingRunLength(words, aKnowsQTH) = need then
         begin
         first := wordIndex[w];
         last := wordIndex[w + need - 1];
         for i := first to last do
            begin
            aFirst[i] := first;
            aLast[i] := last;
            end;
         Inc(w, need);
         end
      else
         begin
         Inc(w);
         end;
      end;
end;

function DigitalRunText(aLine: TDigitalLine; aFirst, aLast: integer): AnsiString;
var
   i:     integer;
   token: TDigitalToken;
begin
   Result := '';
   if (aLine = nil) or (aFirst < 0) or (aLast < aFirst) or (aLast >= aLine.TokenCount) then
      begin
      Exit;
      end;
   for i := aFirst to aLast do
      begin
      token := aLine.Tokens[i];
      if token.Kind = dtkSpace then
         begin
         Continue;
         end;
      if Length(Result) > 0 then
         begin
         Result := Result + ' ';
         end;
      Result := Result + token.Text;
      end;
end;

(* TDigitalToken *)

constructor TDigitalToken.Create(const aText: AnsiString;
                                 aKind: TDigitalTokenKind; aIsTx: boolean);
begin
   inherited Create;
   FText := aText;
   FKind := aKind;
   FIsTx := aIsTx;
   FClass := dccNone;
end;

function TDigitalToken.GetDupe: boolean;
begin
   Result := FClass = dccDupe;
end;

function TDigitalToken.GetNewMult: boolean;
begin
   Result := FClass = dccNewMult;
end;

(* TDigitalLine *)

constructor TDigitalLine.Create(aIsTx: boolean);
begin
   inherited Create;
   FTokens := TObjectList.Create(True);
   FIsTx := aIsTx;
end;

destructor TDigitalLine.Destroy;
begin
   FTokens.Free;
   inherited Destroy;
end;

function TDigitalLine.GetTokenCount: integer;
begin
   Result := FTokens.Count;
end;

function TDigitalLine.GetToken(aIndex: integer): TDigitalToken;
begin
   Result := TDigitalToken(FTokens[aIndex]);
end;

function TDigitalLine.Text: AnsiString;
var
   i: integer;
begin
   Result := '';
   for i := 0 to FTokens.Count - 1 do
      begin
      Result := Result + TDigitalToken(FTokens[i]).Text;
      end;
end;

(* TDigitalTokenizer *)

constructor TDigitalTokenizer.Create;
begin
   inherited Create;
   FLines := TObjectList.Create(True);
   FMaxLines := DIGITAL_DEFAULT_MAX_LINES;
   FMaxBytes := DIGITAL_DEFAULT_MAX_BYTES;
   FLineWrap := DIGITAL_LINE_WRAP;
end;

destructor TDigitalTokenizer.Destroy;
begin
   FLines.Free;
   inherited Destroy;
end;

function TDigitalTokenizer.GetLineCount: integer;
begin
   Result := FLines.Count;
end;

function TDigitalTokenizer.GetLine(aIndex: integer): TDigitalLine;
begin
   Result := TDigitalLine(FLines[aIndex]);
end;

procedure TDigitalTokenizer.SetMaxLines(aValue: integer);
begin
   if aValue < 1 then
      begin
      aValue := 1;
      end;
   FMaxLines := aValue;
   Trim;
end;

procedure TDigitalTokenizer.SetMaxBytes(aValue: integer);
begin
   if aValue < 1 then
      begin
      aValue := 1;
      end;
   FMaxBytes := aValue;
   Trim;
end;

procedure TDigitalTokenizer.SetLineWrap(aValue: integer);
begin
   if aValue < 8 then
      begin
      aValue := 8;
      end;
   if aValue > DIGITAL_LINE_WRAP then
      begin
      aValue := DIGITAL_LINE_WRAP;
      end;
   FLineWrap := aValue;
end;

procedure TDigitalTokenizer.Touch(aLine: TDigitalLine);
begin
   Inc(FVersion);
   aLine.FRevision := FVersion;
end;

(* The line text goes into; a new one when the last was ended or is the other
  direction. *)
function TDigitalTokenizer.CurrentLine: TDigitalLine;
begin
   if (FLines.Count = 0) or FNeedNewLine then
      begin
      FLines.Add(TDigitalLine.Create(FDirIsTx));
      FNeedNewLine := False;
      end;
   Result := TDigitalLine(FLines[FLines.Count - 1]);
end;

(* Whole oldest lines only, and never the newest, which holds the open word. *)
procedure TDigitalTokenizer.Trim;
var
   first: TDigitalLine;
begin
   while (FLines.Count > 1) and
         ((FLines.Count > FMaxLines) or (FBytes > FMaxBytes)) do
      begin
      first := TDigitalLine(FLines[0]);
      Dec(FBytes, first.FBytes);
      Inc(FTrimmed);
      FLines.Delete(0);
      end;
end;

procedure TDigitalTokenizer.CloseWord;
var
   line: TDigitalLine;
begin
   if FOpenWord = nil then
      begin
      Exit;
      end;

   if DigitalWordIsCall(FOpenWord.FText) then
      begin
      FOpenWord.FKind := dtkCall;
      if Assigned(FOnClassify) then
         begin
         FOpenWord.FClass := FOnClassify(FOpenWord.FText);
         end;
      end;
   FOpenWord := nil;

   (* the word is in the newest line *)
   line := TDigitalLine(FLines[FLines.Count - 1]);
   Touch(line);
end;

procedure TDigitalTokenizer.PutWordChar(aChar: AnsiChar);
var
   line: TDigitalLine;
begin
   if (FLines.Count > 0) and
      (TDigitalLine(FLines[FLines.Count - 1]).FBytes >= FLineWrap) then
      begin
      CloseWord;
      FNeedNewLine := True;
      end;
   line := CurrentLine;
   if FOpenWord = nil then
      begin
      FOpenWord := TDigitalToken.Create('', dtkWord, FDirIsTx);
      line.FTokens.Add(FOpenWord);
      end;

   FOpenWord.FText := FOpenWord.FText + aChar;
   Inc(line.FBytes);
   Inc(FBytes);
   Touch(line);

   if Length(FOpenWord.FText) >= DIGITAL_WORD_MAX then
      begin
      CloseWord;
      end;
end;

procedure TDigitalTokenizer.PutSeparator(aChar: AnsiChar);
var
   line: TDigitalLine;
   last: TDigitalToken;
begin
   CloseWord;

   if (FLines.Count > 0) and
      (TDigitalLine(FLines[FLines.Count - 1]).FBytes >= FLineWrap - DIGITAL_WRAP_SLACK) then
      begin
      FNeedNewLine := True;
      end;

   line := CurrentLine;
   last := nil;
   if line.FTokens.Count > 0 then
      begin
      last := TDigitalToken(line.FTokens[line.FTokens.Count - 1]);
      end;

   if (last <> nil) and (last.FKind = dtkSpace) then
      begin
      last.FText := last.FText + aChar;
      end
   else
      begin
      line.FTokens.Add(TDigitalToken.Create(aChar, dtkSpace, FDirIsTx));
      end;
   Inc(line.FBytes);
   Inc(FBytes);
   Touch(line);
end;

procedure TDigitalTokenizer.PutChar(aChar: AnsiChar; aIsTx: boolean);
begin
   if (not FHaveDir) or (aIsTx <> FDirIsTx) then
      begin
      CloseWord;
      FNeedNewLine := True;
      FHaveDir := True;
      FDirIsTx := aIsTx;
      end;

   if (aChar = #13) or (aChar = #10) then
      begin
      CloseWord;
      FNeedNewLine := True;
      Exit;
      end;

   if (aChar = ' ') or (aChar = '.') then
      begin
      PutSeparator(aChar);
      Exit;
      end;

   if aChar < ' ' then
      begin
      PutSeparator(' ');
      Exit;
      end;

   PutWordChar(aChar);
end;

procedure TDigitalTokenizer.Feed(const aChunk: AnsiString; aIsTx: boolean);
var
   i: integer;
begin
   for i := 1 to Length(aChunk) do
      begin
      PutChar(aChunk[i], aIsTx);
      end;
   Trim;
end;

procedure TDigitalTokenizer.Clear;
begin
   FOpenWord := nil;
   FLines.Clear;
   FNeedNewLine := False;
   FHaveDir := False;
   FBytes := 0;
   Inc(FVersion);
end;

end.
