unit uMessageText;

(* THE GRAMMAR OF A PROGRAM MESSAGE -- brace words (NY4I, 2026-11-20).

  A program message (a CQ or exchange function-key memory, or one of the
  "other" message templates) is keyed character by character, and most
  characters are either plain text or one of the CRYPTIC characters the CW
  sender knows ('\' my call, '#' the serial, '@' his call, '{' the worked
  call, '}' the partial call, ...). This unit does not interpret those: they
  are TEXT here and LogSend.SendCrypticCWString keys them exactly as before,
  including '#'s look-ahead ('#+1') and the Ctrl-[ command escape, which is
  why they are not split into parts of their own.

  NY4I's RULE: '{' STANDS FOR <03> AND '}' FOR <04> -- nothing more.

     {BODY}     BODY is any text but a brace, at least one character, and it
                is run exactly as <03>BODY<04> runs: {SPEED+}, {ALT-D},
                {SRS=PB1;}, {OTRSP=RX1}. The command NAME (the body up to
                its first '=') is matched in any case; the rest is kept as
                written.
     {$BODY}    the same command on the INACTIVE radio -- the job of the
                Ctrl-A byte in <03><01>BODY<04>.

  A body is a TOKEN (ROVERCALL, ROVERQTH, MY_DXCC_PREFIX, EXCHANGE and the
  station's own values, MY_STATE and the rest -- keyed in place by the CW sender),
  a COMMAND (a name the command table registers, which is the lookup the old
  bookend used, plus QSY and SPEED followed by digits or by '+'/'-' -- the
  two FoundCommand answers outside its table), or UNKNOWN.

  A '{' WITH NO BODY IS STILL THE CRYPTIC '{' -- the worked call -- exactly
  as before: '{}', a '{' with no closing brace, and the first '{' of '{{X}}'
  (another '{' comes before any '}'; the second starts the body X).

  THE RADIO WORDS (NY4I, 2026-12-23, issue 545): {INACTIVE} is the leading
  Ctrl-A (<01>) and {INACTIVE_SWAP} the leading Ctrl-B (<02>) -- send this
  message on the inactive radio, and for the second switch to it when a call
  is typed. A kind of their own (mwRadio, mpRadioWord): not a token, since
  nothing is keyed, and not a command, since nothing is run and such a
  message flushes the CW going out as its byte form does. Each stands for its
  BYTE and nothing else: FoundCommand puts the byte back and
  LOGSUBS1.SendCrypticMessage's loop, the one place that acts on it, does.

  THEY COUNT ONLY AT THE START, and the start is what is left when the
  commands are taken out, because that is what the loop sees: {SAPMODE}
  {INACTIVE}\ and {INACTIVE}{SAPMODE}\ are one message (TMessagePart.Leading
  answers it, here, once). One after text or a token is refused at save
  (FirstMisplacedRadioWord), and skipped, never keyed, when it is sent.
  '{$X}' is something else: ONE COMMAND on the inactive radio.

  THE OLD FORM, <03>BODY<04> (Ctrl-C ... Ctrl-D), still works: it is a part
  of its own (mpOldCommand), run verbatim. UpgradeMessageBookends rewrites it
  to the brace form, a leading Ctrl-A becoming '$'. A Ctrl-D with no Ctrl-C
  before it is the CHAIN marker (LogSend keys a space while CW is still going
  out) and is never touched.

  A LEAF: SysUtils, Classes and Contnrs only, AnsiString throughout because a
  message is a ShortString of bytes and an index into it must stay a byte
  index. The command names are REGISTERED here by uProcessCommand (which
  cannot be linked into a leaf), so the grammar has one home. *)

{$I tr4w.inc}

interface

uses
   Classes,
   Contnrs;

const
   (* The TOKENS -- keyed in place by the CW sender. *)
   MESSAGE_TOKEN_ROVERCALL = 'ROVERCALL';
   MESSAGE_TOKEN_ROVERQTH = 'ROVERQTH';
   (* The station's own DXCC prefix, as it is sent (FCONTEST.MyDXCCPrefix;
     NY4I, 2026-12-23, issue 481). *)
   MESSAGE_TOKEN_MY_DXCC_PREFIX = 'MY_DXCC_PREFIX';
   (* The network pass tokens, N1MM's spellings (issue 71, NY4I 2026-11-22):
     {PASS NAME} and {PASS 14000} (the argument follows a SPACE, not '=', and
     is kept in aArgument) and {LASTPASSEDFREQ}. Keyed in place, like the
     rover tokens -- uNetPass expands them. *)
   MESSAGE_TOKEN_PASS = 'PASS';
   MESSAGE_TOKEN_LASTPASSEDFREQ = 'LASTPASSEDFREQ';
   (* The exchange this contest sends, as its class states it (issue 577;
     PostUnit.SessionSentExchangeMessageText). *)
   MESSAGE_TOKEN_EXCHANGE = 'EXCHANGE';
   (* One value of our own (issue 577; PostUnit.StationWordText). *)
   MESSAGE_TOKEN_MY_CALL = 'MY_CALL';
   MESSAGE_TOKEN_MY_STATE = 'MY_STATE';
   MESSAGE_TOKEN_MY_CNTY = 'MY_CNTY';
   MESSAGE_TOKEN_MY_SECTION = 'MY_SECTION';
   MESSAGE_TOKEN_MY_CLASS = 'MY_CLASS';
   MESSAGE_TOKEN_MY_NAME = 'MY_NAME';
   MESSAGE_TOKEN_MY_GRID = 'MY_GRID';
   MESSAGE_TOKEN_MY_ZONE = 'MY_ZONE';
   MESSAGE_TOKEN_MY_CHECK = 'MY_CHECK';
   MESSAGE_TOKEN_MY_PRECEDENCE = 'MY_PRECEDENCE';
   MESSAGE_TOKEN_MY_PARK = 'MY_PARK';
   MESSAGE_TOKEN_MY_POWER = 'MY_POWER';

   (* The tokens that take no argument and no '$'. *)
   MESSAGE_PLAIN_TOKENS: array[0..15] of AnsiString = (
      MESSAGE_TOKEN_ROVERCALL, MESSAGE_TOKEN_ROVERQTH, MESSAGE_TOKEN_MY_DXCC_PREFIX,
      MESSAGE_TOKEN_EXCHANGE, MESSAGE_TOKEN_MY_CALL, MESSAGE_TOKEN_MY_STATE,
      MESSAGE_TOKEN_MY_SECTION, MESSAGE_TOKEN_MY_CLASS, MESSAGE_TOKEN_MY_NAME,
      MESSAGE_TOKEN_MY_GRID, MESSAGE_TOKEN_MY_ZONE, MESSAGE_TOKEN_MY_CHECK,
      MESSAGE_TOKEN_MY_PRECEDENCE, MESSAGE_TOKEN_MY_PARK, MESSAGE_TOKEN_MY_CNTY,
      MESSAGE_TOKEN_MY_POWER);

   (* The RADIO WORDS (issue 545) -- see the header. *)
   MESSAGE_WORD_INACTIVE = 'INACTIVE';
   MESSAGE_WORD_INACTIVE_SWAP = 'INACTIVE_SWAP';

   (* The old bookends, and the old inactive-radio byte. *)
   MESSAGE_OLD_COMMAND_START = #3;
   MESSAGE_OLD_COMMAND_END = #4;
   MESSAGE_OLD_INACTIVE_RADIO = #1;
   (* What leads a whole message: Ctrl-A above, Ctrl-B, and Ctrl-E, which
     SendCrypticMessage strips and which does nothing. *)
   MESSAGE_OLD_INACTIVE_SWAP = #2;
   MESSAGE_OLD_STRIPPED_CODE = #5;

   (* A MESSAGE IS SENT AS A Str160: SendCrypticMessage cuts it there. An
     upgrade that would be longer is not made (UpgradeOldMessageCodes). *)
   MESSAGE_SENT_MAX_BYTES = 160;

   (* The brace form's inactive-radio mark, first in the body. *)
   MESSAGE_INACTIVE_RADIO_MARK = '$';

type
   TMessageWordKind = (mwNone, mwToken, mwCommand, mwRadio, mwUnknown);

   TMessagePartKind = (mpText, mpToken, mpCommand, mpRadioWord, mpUnknownWord,
                       mpOldCommand);

   (* What UpgradeOldMessageCodes did with a leading Ctrl-A or Ctrl-B. *)
   TRadioCodeUpgrade = (rcuNone, rcuConverted, rcuNoRoom);

   (* ONE PART OF A PARSED MESSAGE. Text is always the part AS WRITTEN, so the
     parts joined are the message.
     mpText        literal text, cryptic characters included
     mpToken       Name: one of MESSAGE_PLAIN_TOKENS, or a pass word
     mpCommand     Name (upper case, without '$'), Argument (as written,
                   after the first '='), HasArgument, InactiveRadio ('$');
                   CommandLine: what FoundCommand runs
     mpRadioWord   Name: INACTIVE or INACTIVE_SWAP; CommandLine: the one byte
                   it stands for; Leading: at the start of the message, so it
                   does something
     mpUnknownWord Name (upper case, without '$'); Body: as written
     mpOldCommand  CommandLine: the body between Ctrl-C and Ctrl-D, verbatim *)
   TMessagePart = class
   public
      Kind: TMessagePartKind;
      Text: AnsiString;
      Body: AnsiString;
      Name: AnsiString;
      Argument: AnsiString;
      HasArgument: boolean;
      InactiveRadio: boolean;
      Leading: boolean;
      CommandLine: AnsiString;
   end;

(* A COMMAND NAME the command table answers to. Registered once, by
  uProcessCommand's initialization; any row may be registered, since a
  display row (it starts with a space) can never be the name of a body. *)
procedure RegisterMessageCommandWord(const aName: AnsiString);

(* WHAT A BRACE BODY IS. aBody is the text between the braces, as written;
  the out parameters describe it whatever its kind. *)
function MessageBodyKind(const aBody: AnsiString;
                         out aName, aArgument: AnsiString;
                         out aHasArgument, aInactiveRadio: boolean): TMessageWordKind;

(* IS THERE A BRACE WORD AT aText[aIndex]? mwNone when there is not -- the
  '{' is the cryptic worked call, or aIndex is not a '{' at all. Otherwise
  aName (upper case, without '$'), aArgument, aHasArgument and aLength (from
  '{' to '}' inclusive) describe it. *)
function MessageWordAt(const aText: AnsiString; aIndex: integer;
                       out aName, aArgument: AnsiString;
                       out aHasArgument: boolean;
                       out aLength: integer): TMessageWordKind;

(* aText IN PARTS, in order, into aParts (emptied first; it owns them). *)
procedure ParseMessage(const aText: AnsiString; aParts: TObjectList);

(* THE FIRST UNKNOWN BRACE WORD in aText, as written between the braces; ''
  when every word is known. A message that names one is refused at save. *)
function FirstUnknownMessageWord(const aText: AnsiString): AnsiString;

(* THE FIRST {INACTIVE} OR {INACTIVE_SWAP} THAT DOES NOT LEAD aText, as
  written between the braces; '' when there is none. There it would do
  nothing, so a message that holds one is refused at save. *)
function FirstMisplacedRadioWord(const aText: AnsiString): AnsiString;

(* IS aText SENT ON THE INACTIVE RADIO -- a leading radio word, or the leading
  Ctrl-A or Ctrl-B it stands for? *)
function MessageIsForInactiveRadio(const aText: AnsiString): boolean;

(* SHOULD A FUNCTION-KEY MESSAGE LEAVE THE CW THAT IS GOING OUT ALONE? True
  when aText holds a Ctrl-D (a chain marker, or an old command's end -- the
  test LogCW's caller always made) or a brace COMMAND: a command message has
  never flushed the CW in progress. A token, a radio word (its byte never
  did) or an unknown word does not count. *)
function MessageChainsOrCommands(const aText: AnsiString): boolean;

(* THE OLD BOOKENDS REWRITTEN: every Ctrl-C BODY Ctrl-D whose body names a
  known COMMAND becomes {BODY} -- {$BODY} for a leading Ctrl-A -- the body
  as written. Byte for byte, so the length never changes. aLeftAlone counts
  the pairs that stay as they were: a body naming no command (a typo, which
  the old form ran as nothing and still does), or one holding a brace or
  another control character. A Ctrl-C with no Ctrl-D after it, and a lone
  Ctrl-D, are not pairs and are not counted. *)
function UpgradeMessageBookends(const aText: AnsiString;
                                out aConverted, aLeftAlone: integer): AnsiString;

(* EVERYTHING A LOADED MEMORY'S OLD CODES BECOME: UpgradeMessageBookends, and
  then each LEADING Ctrl-A or Ctrl-B as {INACTIVE} or {INACTIVE_SWAP} (issue
  545). THIS ONE MAKES THE MESSAGE LONGER -- the word for the byte -- so when
  the result would pass MESSAGE_SENT_MAX_BYTES the bytes stay as they are,
  and work as they did: aRadioCode is rcuNoRoom, for the caller's log line.
  A Ctrl-A or Ctrl-B further on, and any Ctrl-E, are left as they were. *)
function UpgradeOldMessageCodes(const aText: AnsiString;
                                out aConverted, aLeftAlone: integer;
                                out aRadioCode: TRadioCodeUpgrade): AnsiString;

(* aText WITH EVERY {aName} WRITTEN OUT AS aValue, the rest as written -- for a
  reader of a message that is not the CW sender (the scoreboard's copy of what
  was sent). aName is a token, or a radio word (which is sent as nothing). *)
function ExpandMessageToken(const aText, aName, aValue: AnsiString): AnsiString;

(* WHAT THE COMMAND PICKER INSERTS for aInsertable (the picker row's own
  token): {aInsertable} when it names a registered command, with or without
  an argument, a token (ROVERCALL) or a radio word (INACTIVE); otherwise
  aInsertable itself -- a cryptic character, a display row, a word already in braces. *)
function MessagePickerText(const aInsertable: AnsiString): AnsiString;

(* THE NAME A '$' (salutation and name) OR '%' (name) KEYS -- 2026-12-03.
  aExchangeName is the name typed in the exchange window for the QSO being
  worked (not logged yet); aDatabaseName is the name database's answer for
  the call. The typed name wins; the database is the fallback, as it was the
  only source before. Upper case, trimmed. '' when neither gives a name, or
  when the name is CLUB (the old rule: a club call has no name to greet). *)
function NameToSend(const aExchangeName, aDatabaseName: AnsiString): AnsiString;

(* DOES aText KEY A NAME -- a '$' or a '%' the CW sender reads as the
  salutation-and-name or the name (LogSend.SendCrypticCWString). Only TEXT
  counts: a '$' inside braces is the inactive-radio mark ({$SPEED+}), a '%'
  in a command's argument is the argument, an old Ctrl-C..Ctrl-D body is a
  command, and the character after a Ctrl-[ is a command character, keyed
  as the sender's command mode keys it. *)
function MessageUsesNameToken(const aText: AnsiString): boolean;

implementation

uses
   SysUtils;

var
   GCommandWords: TStringList;

procedure RegisterMessageCommandWord(const aName: AnsiString);
begin
   if aName <> '' then
      begin
      GCommandWords.Add(UpperCase(aName));
      end;
end;

function IsPlainToken(const aName: AnsiString): boolean;
var
   i: integer;
begin
   Result := False;
   for i := Low(MESSAGE_PLAIN_TOKENS) to High(MESSAGE_PLAIN_TOKENS) do
      begin
      if aName = MESSAGE_PLAIN_TOKENS[i] then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

(* SPEED25, SPEED+, SPEED-- : FoundCommand's SPEED arm takes digits, or a
  run of '+' then '-', after the name. *)
function IsSpeedCommand(const aName: AnsiString): boolean;
var
   i: integer;
   digits, steps: boolean;
begin
   Result := (Length(aName) > 5) and (Copy(aName, 1, 5) = 'SPEED');
   if not Result then
      begin
      Exit;
      end;
   digits := True;
   steps := True;
   for i := 6 to Length(aName) do
      begin
      if (aName[i] < '0') or (aName[i] > '9') then
         begin
         digits := False;
         end;
      if (aName[i] <> '+') and (aName[i] <> '-') then
         begin
         steps := False;
         end;
      end;
   Result := digits or steps;
end;

function MessageBodyKind(const aBody: AnsiString;
                         out aName, aArgument: AnsiString;
                         out aHasArgument, aInactiveRadio: boolean): TMessageWordKind;
var
   body: AnsiString;
   eqAt: integer;
begin
   aName := '';
   aArgument := '';
   aHasArgument := False;
   aInactiveRadio := False;
   Result := mwUnknown;

   body := aBody;
   if Copy(body, 1, 1) = MESSAGE_INACTIVE_RADIO_MARK then
      begin
      aInactiveRadio := True;
      Delete(body, 1, 1);
      end;

   (* {PASS NAME}: the word PASS, a space, then what it names. A bare {PASS}
     is not a token (it names nothing) and falls through to unknown. *)
   if (not aInactiveRadio) and (Length(body) > 5) and
      (UpperCase(Copy(body, 1, 5)) = MESSAGE_TOKEN_PASS + ' ') and
      (Trim(Copy(body, 6, Length(body))) <> '') then
      begin
      aName := MESSAGE_TOKEN_PASS;
      aArgument := Trim(Copy(body, 6, Length(body)));
      aHasArgument := True;
      Result := mwToken;
      Exit;
      end;

   if (not aInactiveRadio) and (UpperCase(body) = MESSAGE_TOKEN_LASTPASSEDFREQ) then
      begin
      aName := MESSAGE_TOKEN_LASTPASSEDFREQ;
      Result := mwToken;
      Exit;
      end;

   eqAt := Pos('=', body);
   if eqAt > 0 then
      begin
      aHasArgument := True;
      aArgument := Copy(body, eqAt + 1, Length(body) - eqAt);
      aName := UpperCase(Copy(body, 1, eqAt - 1));
      end
   else
      begin
      aName := UpperCase(body);
      end;

   if aName = '' then
      begin
      Exit;
      end;

   if (aName = MESSAGE_WORD_INACTIVE) or (aName = MESSAGE_WORD_INACTIVE_SWAP) then
      begin
      if (not aHasArgument) and (not aInactiveRadio) then
         begin
         Result := mwRadio;
         end;
      Exit;
      end;

   if IsPlainToken(aName) then
      begin
      if (not aHasArgument) and (not aInactiveRadio) then
         begin
         Result := mwToken;
         end;
      Exit;
      end;

   (* QSY and SPEED: FoundCommand answers them outside its table. *)
   if (GCommandWords.IndexOf(aName) >= 0) or
      (aName = 'QSY')                      or
      ((not aHasArgument) and IsSpeedCommand(aName)) then
      begin
      Result := mwCommand;
      end;
end;

(* THE BODY OF A BRACE WORD at aText[aIndex]: the text up to the FIRST '}',
  which must hold at least one character and no '{'. False when there is
  none -- the '{' is the cryptic worked call. *)
function ScanBraceBody(const aText: AnsiString; aIndex: integer;
                       out aBody: AnsiString; out aLength: integer): boolean;
var
   i: integer;
   closeAt: integer;
begin
   Result := False;
   aBody := '';
   aLength := 0;

   if (aIndex < 1) or (aIndex > Length(aText)) or (aText[aIndex] <> '{') then
      begin
      Exit;
      end;

   closeAt := 0;
   for i := aIndex + 1 to Length(aText) do
      begin
      if aText[i] = '}' then
         begin
         closeAt := i;
         Break;
         end;
      if aText[i] = '{' then
         begin
         Exit;
         end;
      end;
   if closeAt <= aIndex + 1 then
      begin
      Exit;
      end;

   aBody := Copy(aText, aIndex + 1, closeAt - aIndex - 1);
   aLength := closeAt - aIndex + 1;
   Result := True;
end;

function MessageWordAt(const aText: AnsiString; aIndex: integer;
                       out aName, aArgument: AnsiString;
                       out aHasArgument: boolean;
                       out aLength: integer): TMessageWordKind;
var
   body: AnsiString;
   inactiveRadio: boolean;
begin
   Result := mwNone;
   aName := '';
   aArgument := '';
   aHasArgument := False;
   if not ScanBraceBody(aText, aIndex, body, aLength) then
      begin
      Exit;
      end;
   Result := MessageBodyKind(body, aName, aArgument, aHasArgument, inactiveRadio);
end;

(* THE BYTES SendCrypticMessage TAKES OFF THE FRONT OF A MESSAGE. *)
function IsLeadingCode(aChar: AnsiChar): boolean;
begin
   Result := (aChar = MESSAGE_OLD_INACTIVE_RADIO) or
             (aChar = MESSAGE_OLD_INACTIVE_SWAP)  or
             (aChar = MESSAGE_OLD_STRIPPED_CODE);
end;

procedure ParseMessage(const aText: AnsiString; aParts: TObjectList);
var
   (* Nothing so far that is still there when the message is sent, but the
     codes that lead it. Commands and unknown words are taken out first. *)
   atStart: boolean;
   i: integer;
   endAt: integer;
   text: AnsiString;
   body: AnsiString;
   wordLength: integer;
   kind: TMessageWordKind;
   part: TMessagePart;

   procedure FlushText;
   var
      at: integer;
   begin
      if text = '' then
         begin
         Exit;
         end;
      for at := 1 to Length(text) do
         begin
         if not IsLeadingCode(text[at]) then
            begin
            atStart := False;
            end;
         end;
      part := TMessagePart.Create;
      part.Kind := mpText;
      part.Text := text;
      aParts.Add(part);
      text := '';
   end;

begin
   aParts.Clear;
   atStart := True;
   text := '';
   i := 1;
   while i <= Length(aText) do
      begin
      if aText[i] = MESSAGE_OLD_COMMAND_START then
         begin
         endAt := Pos(MESSAGE_OLD_COMMAND_END, Copy(aText, i + 1, Length(aText)));
         if endAt > 0 then
            begin
            FlushText;
            part := TMessagePart.Create;
            part.Kind := mpOldCommand;
            part.Text := Copy(aText, i, endAt + 1);
            part.Body := Copy(aText, i + 1, endAt - 1);
            part.CommandLine := part.Body;
            aParts.Add(part);
            i := i + endAt + 1;
            Continue;
            end;
         end;

      if ScanBraceBody(aText, i, body, wordLength) then
         begin
         FlushText;
         part := TMessagePart.Create;
         kind := MessageBodyKind(body, part.Name, part.Argument,
                                 part.HasArgument, part.InactiveRadio);
         case kind of
            mwToken:
               begin
               part.Kind := mpToken;
               atStart := False;
               end;
            mwRadio:
               begin
               part.Kind := mpRadioWord;
               part.Leading := atStart;
               if part.Name = MESSAGE_WORD_INACTIVE then
                  begin
                  part.CommandLine := MESSAGE_OLD_INACTIVE_RADIO;
                  end
               else
                  begin
                  part.CommandLine := MESSAGE_OLD_INACTIVE_SWAP;
                  end;
               end;
            mwCommand:
               begin
               part.Kind := mpCommand;
               (* As <03>BODY<04> would run: the name upper-cased so any
                 case matches, '$' back to the Ctrl-A it stands for. *)
               part.CommandLine := part.Name;
               if part.HasArgument then
                  begin
                  part.CommandLine := part.CommandLine + '=' + part.Argument;
                  end;
               if part.InactiveRadio then
                  begin
                  part.CommandLine := MESSAGE_OLD_INACTIVE_RADIO + part.CommandLine;
                  end;
               end;
         else
            begin
            part.Kind := mpUnknownWord;
            end;
         end;
         part.Text := Copy(aText, i, wordLength);
         part.Body := body;
         aParts.Add(part);
         i := i + wordLength;
         Continue;
         end;

      text := text + aText[i];
      Inc(i);
      end;
   FlushText;
end;

function FirstUnknownMessageWord(const aText: AnsiString): AnsiString;
var
   parts: TObjectList;
   i: integer;
   part: TMessagePart;
begin
   Result := '';
   parts := TObjectList.Create(True);
   try
      ParseMessage(aText, parts);
      for i := 0 to parts.Count - 1 do
         begin
         part := TMessagePart(parts[i]);
         if part.Kind = mpUnknownWord then
            begin
            Result := part.Body;
            Exit;
            end;
         end;
   finally
      parts.Free;
   end;
end;

(* THE FIRST RADIO WORD THAT DOES, OR DOES NOT, LEAD aText; '' for none. *)
function FirstRadioWord(const aText: AnsiString; aLeading: boolean): AnsiString;
var
   parts: TObjectList;
   i: integer;
   part: TMessagePart;
begin
   Result := '';
   parts := TObjectList.Create(True);
   try
      ParseMessage(aText, parts);
      for i := 0 to parts.Count - 1 do
         begin
         part := TMessagePart(parts[i]);
         if (part.Kind = mpRadioWord) and (part.Leading = aLeading) then
            begin
            Result := part.Body;
            Exit;
            end;
         end;
   finally
      parts.Free;
   end;
end;

function FirstMisplacedRadioWord(const aText: AnsiString): AnsiString;
begin
   Result := FirstRadioWord(aText, False);
end;

(* THE LEADING Ctrl-A AND Ctrl-B AS WORDS, whatever the length. "Leading" is
  ParseMessage's: a command in front of the code does not push it back. *)
function LeadingCodesAsWords(const aText: AnsiString): AnsiString;
const
   (* Typed, so that joining them never goes through UTF-16. *)
   INACTIVE_IN_BRACES: AnsiString = '{' + MESSAGE_WORD_INACTIVE + '}';
   INACTIVE_SWAP_IN_BRACES: AnsiString = '{' + MESSAGE_WORD_INACTIVE_SWAP + '}';
var
   parts: TObjectList;
   part: TMessagePart;
   i, at: integer;
   atStart: boolean;
begin
   Result := '';
   atStart := True;
   parts := TObjectList.Create(True);
   try
      ParseMessage(aText, parts);
      for i := 0 to parts.Count - 1 do
         begin
         part := TMessagePart(parts[i]);
         if (not atStart) or (part.Kind <> mpText) then
            begin
            atStart := atStart and (part.Kind <> mpToken);
            Result := Result + part.Text;
            Continue;
            end;
         for at := 1 to Length(part.Text) do
            begin
            atStart := atStart and IsLeadingCode(part.Text[at]);
            if atStart and (part.Text[at] = MESSAGE_OLD_INACTIVE_RADIO) then
               begin
               Result := Result + INACTIVE_IN_BRACES;
               end
            else
               begin
               if atStart and (part.Text[at] = MESSAGE_OLD_INACTIVE_SWAP) then
                  begin
                  Result := Result + INACTIVE_SWAP_IN_BRACES;
                  end
               else
                  begin
                  Result := Result + part.Text[at];
                  end;
               end;
            end;
         end;
   finally
      parts.Free;
   end;
end;

function MessageIsForInactiveRadio(const aText: AnsiString): boolean;
begin
   Result := FirstRadioWord(LeadingCodesAsWords(aText), True) <> '';
end;

function MessageChainsOrCommands(const aText: AnsiString): boolean;
var
   parts: TObjectList;
   i: integer;
begin
   Result := Pos(MESSAGE_OLD_COMMAND_END, aText) > 0;
   if Result then
      begin
      Exit;
      end;
   parts := TObjectList.Create(True);
   try
      ParseMessage(aText, parts);
      for i := 0 to parts.Count - 1 do
         begin
         if TMessagePart(parts[i]).Kind = mpCommand then
            begin
            Result := True;
            Exit;
            end;
         end;
   finally
      parts.Free;
   end;
end;

(* A BRACE BODY MAY HOLD NEITHER A BRACE NOR A CONTROL CHARACTER, or it
  would not read back as the same command. *)
function BodyFitsInBraces(const aBody: AnsiString): boolean;
var
   i: integer;
begin
   Result := aBody <> '';
   for i := 1 to Length(aBody) do
      begin
      if (aBody[i] < ' ') or (aBody[i] = '{') or (aBody[i] = '}') then
         begin
         Result := False;
         Exit;
         end;
      end;
end;

function UpgradeMessageBookends(const aText: AnsiString;
                                out aConverted, aLeftAlone: integer): AnsiString;
var
   parts: TObjectList;
   i: integer;
   part: TMessagePart;
   body: AnsiString;
   name, argument: AnsiString;
   hasArgument, inactiveRadio: boolean;
begin
   aConverted := 0;
   aLeftAlone := 0;
   Result := '';
   parts := TObjectList.Create(True);
   try
      ParseMessage(aText, parts);
      for i := 0 to parts.Count - 1 do
         begin
         part := TMessagePart(parts[i]);
         if part.Kind <> mpOldCommand then
            begin
            Result := Result + part.Text;
            Continue;
            end;

         body := part.Body;
         if Copy(body, 1, 1) = MESSAGE_OLD_INACTIVE_RADIO then
            begin
            body := MESSAGE_INACTIVE_RADIO_MARK + Copy(body, 2, Length(body) - 1);
            end;

         if BodyFitsInBraces(body) and
            (MessageBodyKind(body, name, argument, hasArgument, inactiveRadio) = mwCommand) then
            begin
            Result := Result + '{' + body + '}';
            Inc(aConverted);
            end
         else
            begin
            Result := Result + part.Text;
            Inc(aLeftAlone);
            end;
         end;
   finally
      parts.Free;
   end;
end;

function UpgradeOldMessageCodes(const aText: AnsiString;
                                out aConverted, aLeftAlone: integer;
                                out aRadioCode: TRadioCodeUpgrade): AnsiString;
var
   withWords: AnsiString;
begin
   aRadioCode := rcuNone;
   Result := UpgradeMessageBookends(aText, aConverted, aLeftAlone);
   withWords := LeadingCodesAsWords(Result);
   if withWords = Result then
      begin
      Exit;
      end;
   if Length(withWords) > MESSAGE_SENT_MAX_BYTES then
      begin
      aRadioCode := rcuNoRoom;
      Exit;
      end;
   aRadioCode := rcuConverted;
   Result := withWords;
end;

function ExpandMessageToken(const aText, aName, aValue: AnsiString): AnsiString;
var
   parts: TObjectList;
   part: TMessagePart;
   i: integer;
begin
   Result := '';
   parts := TObjectList.Create(True);
   try
      ParseMessage(aText, parts);
      for i := 0 to parts.Count - 1 do
         begin
         part := TMessagePart(parts[i]);
         if (part.Kind in [mpToken, mpRadioWord]) and (part.Name = aName) then
            begin
            Result := Result + aValue;
            end
         else
            begin
            Result := Result + part.Text;
            end;
         end;
   finally
      parts.Free;
   end;
end;

function MessagePickerText(const aInsertable: AnsiString): AnsiString;
var
   name, argument: AnsiString;
   hasArgument, inactiveRadio: boolean;
begin
   Result := aInsertable;
   if not BodyFitsInBraces(aInsertable) then
      begin
      Exit;
      end;
   if MessageBodyKind(aInsertable, name, argument, hasArgument, inactiveRadio) in
      [mwCommand, mwToken, mwRadio] then
      begin
      Result := '{' + aInsertable + '}';
      end;
end;

function NameToSend(const aExchangeName, aDatabaseName: AnsiString): AnsiString;
begin
   Result := UpperCase(Trim(aExchangeName));
   if Result = '' then
      begin
      Result := UpperCase(Trim(aDatabaseName));
      end;
   if Result = 'CLUB' then
      begin
      Result := '';
      end;
end;

function MessageUsesNameToken(const aText: AnsiString): boolean;
var
   parts: TObjectList;
   part: TMessagePart;
   i, at: integer;
begin
   Result := False;
   parts := TObjectList.Create(True);
   try
      ParseMessage(aText, parts);
      for i := 0 to parts.Count - 1 do
         begin
         part := TMessagePart(parts[i]);
         if part.Kind <> mpText then
            begin
            Continue;
            end;
         at := 1;
         while at <= Length(part.Text) do
            begin
            (* Ctrl-[ (#27): the next character is a command, not text. *)
            if part.Text[at] = #27 then
               begin
               at := at + 2;
               Continue;
               end;
            if (part.Text[at] = '$') or (part.Text[at] = '%') then
               begin
               Result := True;
               Exit;
               end;
            Inc(at);
            end;
         end;
   finally
      parts.Free;
   end;
end;

initialization
   GCommandWords := TStringList.Create;
   GCommandWords.Sorted := True;
   GCommandWords.Duplicates := dupIgnore;
   GCommandWords.CaseSensitive := True;

finalization
   FreeAndNil(GCommandWords);

end.
