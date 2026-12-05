unit uClusterTokens;

// EXPANDING THE BRACED TOKENS IN A CLUSTER COMMAND.
//
// A LEAF, deliberately.  This lived in uTelnet, which pulls in the socket, the
// spot model and the dialog procedure, so none of it could be linked by the
// unit tests -- and the expander is a small parser with real edge cases
// (doubled braces, an unterminated brace, an unknown token) that ought to be
// pinned rather than eyeballed against a live cluster.
//
// THE VOCABULARY DOES NOT LIVE HERE.  Naming a token is one job; knowing that
// MY_CALL means the MyCall global is another, and that second job needs the
// application's state.  So the caller supplies a lookup function and this unit
// stays linkable on its own.  That split is not just for the tests: it is what
// lets the same parser serve the send path and the Commands menu captions.
//
// WHY SEGMENTS RATHER THAN A STRING.  The result records each run of text with a
// flag, so a caller can distinguish WHICH text was substituted (italics, colour,
// or not at all).  Callers that only want the finished text ask SegmentsToText.
// What a command line would send is asked of ComposeClusterCommand.

{$I tr4w.inc}

interface

const
   (* The longest command sent.  SendViaTelnetSocket appends CRLF inside a
     256-byte buffer, and expansion can GROW a line.  Counted in BYTES. *)
   CLUSTER_COMMAND_MAX_LENGTH = 250;

type
   (* Returns True when Token is one this application knows, and sets Value;
     a known token that has no value right now returns True with ''.  Token
     arrives already normalized.  An unknown token must return False -- the
     parser leaves unknown tokens verbatim so a typo is visible to the operator
     instead of silently deleting itself.  A known token with a blank value is
     also left as typed, and it BLOCKS the command (ComposeClusterCommand). *)
   TClusterTokenLookup = function(const Token: string; out Value: string): boolean;

   TClusterSegment = record
      Text: string;
      // True when this run REPLACED a braced token.  Literal text, an unknown
      // token left verbatim, and an escaped brace are all False.
      Substituted: boolean;
   end;

   TClusterSegments = array of TClusterSegment;

// Trims surrounding spaces and upper-cases A..Z, so token matching tolerates
// spacing and case.
function NormalizeClusterToken(const S: string): string;

// Expands every braced token in Src.  Pure -- no global state is read or
// written here -- so it is safe on the send path and the menu captions alike.
function ExpandClusterSegments(const Src: string;
                               Lookup: TClusterTokenLookup): TClusterSegments;

// The finished command text, segments concatenated.
function SegmentsToText(const Segments: TClusterSegments): string;

(* WHAT A COMMAND LINE WOULD SEND NOW -- the one answer for both the Commands
  menu caption and the send.  aWire is the expanded template, cut to
  CLUSTER_COMMAND_MAX_LENGTH.  Returns False when it must NOT be sent: a known
  token has no value.  aBlockingToken then names the first such token, and every
  such token is still in braces in aWire. *)
function ComposeClusterCommand(const aTemplate: string;
                               aLookup: TClusterTokenLookup;
                               out aWire: AnsiString;
                               out aBlockingToken: string): boolean;

(* THE TWO TOKENS WHOSE VALUE MAY NOT BE KNOWN (issue 404): {MY_CTY} and
  {MY_CONT}.  Both go into a live cluster FILTER, where an empty value is not
  "nothing" -- 'spottercty=' either errors or, worse, filters every spot away
  -- so each answers False, with an empty value, when the station's value is not
  usable.  uTelnet hands that empty value to the parser, which blocks the
  command as it does for any known token with no value.

  aPrefix is Settings.My.Country, the cty.dat entity prefix ('K', 'DL', 'G').
  It is empty when MY CALL cannot be placed.  The prefix is returned as it is
  held; the command text is upper-cased by the file loader anyway. *)
function ClusterCountryTokenValue(const aPrefix: string;
                                  out aValue: string): boolean;

(* aCode is the two-letter code ContinentTypeSA holds for MyContinent: NA SA EU
  AF AS OC AN.  'NONE' is what an unplaced station holds, and it is not a
  continent, so it is refused -- as is anything else that is not one of the
  seven.  NOT the translatable display name (tContinentArray). *)
function ClusterContinentTokenValue(const aCode: string;
                                    out aValue: string): boolean;

implementation

function NormalizeClusterToken(const S: string): string;
var
   i, First, Last: integer;
   c: Char;
begin
   First := 1;
   Last := Length(S);

   while (First <= Last) and (S[First] = ' ') do
      begin
      Inc(First);
      end;

   while (Last >= First) and (S[Last] = ' ') do
      begin
      Dec(Last);
      end;

   Result := '';

   for i := First to Last do
      begin
      c := S[i];

      if (c >= 'a') and (c <= 'z') then
         begin
         c := Char(Ord(c) - 32);
         end;

      Result := Result + c;
      end;
end;

// Appends to the LAST segment when the flag matches, so literal text never
// fragments into one segment per character.
procedure AppendSegment(var Segments: TClusterSegments;
                        const Text: string;
                        const Substituted: boolean);
var
   Last: integer;
begin
   if Text = '' then
      begin
      Exit;
      end;

   Last := Length(Segments) - 1;

   if (Last >= 0) and (Segments[Last].Substituted = Substituted) then
      begin
      Segments[Last].Text := Segments[Last].Text + Text;
      Exit;
      end;

   SetLength(Segments, Last + 2);
   Segments[Last + 1].Text := Text;
   Segments[Last + 1].Substituted := Substituted;
end;

(* THE ONE PARSER.  aEmptyToken is the first known token that had no value,
  '' when there was none. *)
function ParseClusterTemplate(const Src: string;
                              Lookup: TClusterTokenLookup;
                              out aEmptyToken: string): TClusterSegments;
var
   Token, Value: string;
   i, Len, j: integer;
   Found: boolean;
begin
   Result := nil;
   aEmptyToken := '';
   Len := Length(Src);
   i := 1;

   while i <= Len do
      begin
      if (Src[i] = '{') and (i < Len) and (Src[i + 1] = '{') then
         begin
         // An escaped brace is literal text, not a substitution.
         AppendSegment(Result, '{', False);
         Inc(i, 2);
         end
      else if (Src[i] = '}') and (i < Len) and (Src[i + 1] = '}') then
         begin
         AppendSegment(Result, '}', False);
         Inc(i, 2);
         end
      else if Src[i] = '{' then
         begin
         j := i + 1;

         while (j <= Len) and (Src[j] <> '}') do
            begin
            Inc(j);
            end;

         if j > Len then
            begin
            // Unterminated brace -- emit the remainder literally.
            AppendSegment(Result, Copy(Src, i, Len - i + 1), False);
            i := Len + 1;
            end
         else
            begin
            Token := NormalizeClusterToken(Copy(Src, i + 1, j - i - 1));
            Found := False;
            Value := '';

            if Assigned(Lookup) then
               begin
               Found := Lookup(Token, Value);
               end;

            if Found and (NormalizeClusterToken(Value) <> '') then
               begin
               AppendSegment(Result, Value, True);
               end
            else
               begin
               if Found and (aEmptyToken = '') then
                  begin
                  aEmptyToken := Token;
                  end;
               // Leave the token verbatim, braces included.
               AppendSegment(Result, Copy(Src, i, j - i + 1), False);
               end;

            i := j + 1;
            end;
         end
      else
         begin
         AppendSegment(Result, Src[i], False);
         Inc(i);
         end;
      end;
end;

function ExpandClusterSegments(const Src: string;
                               Lookup: TClusterTokenLookup): TClusterSegments;
var
   emptyToken: string;
begin
   Result := ParseClusterTemplate(Src, Lookup, emptyToken);
end;

function ComposeClusterCommand(const aTemplate: string;
                               aLookup: TClusterTokenLookup;
                               out aWire: AnsiString;
                               out aBlockingToken: string): boolean;
begin
   aWire := AnsiString(SegmentsToText(
               ParseClusterTemplate(aTemplate, aLookup, aBlockingToken)));
   if Length(aWire) > CLUSTER_COMMAND_MAX_LENGTH then
      begin
      SetLength(aWire, CLUSTER_COMMAND_MAX_LENGTH);
      end;
   Result := aBlockingToken = '';
end;

function SegmentsToText(const Segments: TClusterSegments): string;
var
   i: integer;
begin
   Result := '';

   for i := 0 to Length(Segments) - 1 do
      begin
      Result := Result + Segments[i].Text;
      end;
end;

function ClusterCountryTokenValue(const aPrefix: string;
                                  out aValue: string): boolean;
begin
   aValue := NormalizeClusterToken(aPrefix);
   Result := aValue <> '';
end;

function ClusterContinentTokenValue(const aCode: string;
                                    out aValue: string): boolean;
begin
   aValue := NormalizeClusterToken(aCode);
   Result := (aValue = 'NA') or (aValue = 'SA') or (aValue = 'EU') or
             (aValue = 'AF') or (aValue = 'AS') or (aValue = 'OC') or
             (aValue = 'AN');
   if not Result then
      begin
      aValue := '';
      end;
end;

end.
