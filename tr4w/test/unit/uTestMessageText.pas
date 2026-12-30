unit uTestMessageText;
{$I ..\..\src\tr4w.inc}

(*
  THE BRACE WORDS OF A PROGRAM MESSAGE (NY4I, 2026-11-20) -- uMessageText,
  the one grammar, and the two places that act on it: uProcessCommand's
  FoundCommand (commands run and taken out, unknown words skipped) and the
  old-bookend upgrade.

  NY4I's rule: '{' stands for <03> and '}' for <04>; a body is any text but a
  brace, run as <03>BODY<04> runs; a leading '$' is the inactive radio (the
  old Ctrl-A).

  uProcessCommand is linked, so the command table's names are registered;
  the commands used with FoundCommand here match no table row, so no handler
  runs.
*)

interface

uses
   Classes, SysUtils, Contnrs,
   uTR4WTestFramework, VC, uMessageText, uProcessCommand,
   uMessagesList,      // GetInsertableCommand -- what the list hands the picker
   uMessagesListForm,  // TfrmMessagesList
   uEditMessageForm,   // MessageEditNameNeedsSayHiText -- the save warning
   uAppStrings;        // SMessageEditNameNeedsSayHi

type
   TMessageTextTests = class(TTestCase)
   protected
      procedure Test_CrypticCharactersAreText;
      procedure Test_TokensAndCommands;
      procedure Test_TheInactiveRadioMark;
      procedure Test_LoneAndOddBraces;
      procedure Test_UnknownWords;
      procedure Test_OldBookendsAndTheirUpgrade;
      procedure Test_ChainPredicate;
      procedure Test_PickerText;
      procedure Test_FoundCommandTakesOutCommandsAndUnknownWords;
      procedure Test_NameToSendPrefersTheExchangeWindow;
      procedure Test_MessageUsesNameToken;
      procedure Test_SaveWarnsOnlyWithSayHiOff;
      procedure Test_545_TheRadioWords;
      procedure Test_545_TheLeadingCodesBecomeWords;
      procedure Test_545_TheListOffersTheWords;
      procedure Test_561_ARowIsACommandOrACode;
      procedure Test_TheListFoldsItsGroups;
      procedure Test_545_FoundCommandPutsTheByteBack;
   public
      procedure RunAllTests; override;
   end;

implementation

(* T[text] K[token] C[command line, Ctrl-A shown as ^A] U[body] O[old body] *)
function PartsOf(const aText: AnsiString): string;
var
   parts: TObjectList;
   i: integer;
   p: TMessagePart;
   line: string;
begin
   Result := '';
   parts := TObjectList.Create(True);
   try
      ParseMessage(aText, parts);
      for i := 0 to parts.Count - 1 do
         begin
         p := TMessagePart(parts[i]);
         line := StringReplace(string(p.CommandLine), #1, '^A', []);
         case p.Kind of
            mpText:
               begin
               Result := Result + 'T[' + string(p.Text) + ']';
               end;
            mpToken:
               begin
               Result := Result + 'K[' + string(p.Name) + ']';
               end;
            mpCommand:
               begin
               Result := Result + 'C[' + line + ']';
               end;
            mpRadioWord:
               begin
               line := StringReplace(line, #2, '^B', []);
               if p.Leading then
                  begin
                  Result := Result + 'R[' + line + ']';
                  end
               else
                  begin
                  Result := Result + 'misplaced[' + string(p.Name) + ']';
                  end;
               end;
            mpUnknownWord:
               begin
               Result := Result + 'U[' + string(p.Body) + ']';
               end;
            mpOldCommand:
               begin
               Result := Result + 'O[' + line + ']';
               end;
         end;
         end;
   finally
      parts.Free;
   end;
end;

procedure TMessageTextTests.Test_CrypticCharactersAreText;
begin
   BeginTest('Test_CrypticCharactersAreText');
   CheckEquals('T[CQ TEST \ \ TEST]', PartsOf('CQ TEST \ \ TEST'), 'my call, as text');
   CheckEquals('T[@ DE \ 5NN #+1 ]}]', PartsOf('@ DE \ 5NN #+1 ]}'),
               'every cryptic character stays text, for the CW sender');
   CheckEquals('T[~ $ % ]', PartsOf('~ $ % '), 'a $ outside braces is the salutation, as ever');
   CheckEquals('', PartsOf(''), 'empty');
end;

procedure TMessageTextTests.Test_TokensAndCommands;
begin
   BeginTest('Test_TokensAndCommands');
   CheckEquals('T[599 ]K[ROVERQTH]', PartsOf('599 {ROVERQTH}'), 'ROVERQTH');
   CheckEquals('T[DE ]K[ROVERCALL]T[ K]', PartsOf('DE {ROVERCALL} K'), 'ROVERCALL');
   CheckEquals('K[ROVERCALL]', PartsOf('{rovercall}'), 'any case');
   CheckEquals('T[5NN ]K[MY_DXCC_PREFIX]', PartsOf('5NN {MY_DXCC_PREFIX}'), 'MY_DXCC_PREFIX (issue 481)');
   CheckEquals(' 5NN DL \ {ROVERQTH}', string(ExpandMessageToken(' 5NN {my_dxcc_prefix} \ {ROVERQTH}',
               MESSAGE_TOKEN_MY_DXCC_PREFIX, 'DL')), 'ExpandMessageToken writes out that word alone');
   CheckEquals('C[MM_GRABLASTCALL]', PartsOf('{MM_GRABLASTCALL}'), 'a table command');
   CheckEquals('C[BANDUP]C[BANDDOWN]', PartsOf('{bandup}{BandDown}'), 'BANDUP / BANDDOWN exist');
   CheckEquals('C[SPOTME]', PartsOf('{SPOTME}'), 'SPOTME');
   CheckEquals('C[QSY]C[SPEED25]', PartsOf('{QSY}{SPEED25}'), 'QSY and SPEEDnn');
   CheckEquals('C[SPEED+]C[SPEED--]', PartsOf('{SPEED+}{speed--}'), 'SPEED+ and SPEED-');
   CheckEquals('C[ALT-D]', PartsOf('{ALT-D}'), 'ALT-D, a dash and all');
   CheckEquals('C[SRS=PB1;]', PartsOf('{SRS=PB1;}'), 'an argument, as written');
   CheckEquals('C[OTRSP=RX1]', PartsOf('{otrsp=RX1}'), 'the name in any case');
   CheckEquals('C[SENDTOCLUSTER=hi There]', PartsOf('{sendtocluster=hi There}'),
               'the argument keeps its case and spaces');
   CheckEquals('U[ROVERCALL=X]', PartsOf('{ROVERCALL=X}'), 'a token takes no argument');
end;

procedure TMessageTextTests.Test_TheInactiveRadioMark;
begin
   BeginTest('Test_TheInactiveRadioMark');
   CheckEquals('C[^ASPEED+]', PartsOf('{$SPEED+}'), '$ is the Ctrl-A the old form carried');
   CheckEquals('C[^ASRS=PB1;]', PartsOf('{$srs=PB1;}'), 'with an argument');
   CheckEquals('U[$ROVERCALL]', PartsOf('{$ROVERCALL}'), 'a token has no inactive radio');
   CheckEquals('U[$]', PartsOf('{$}'), 'a mark alone names nothing');
end;

procedure TMessageTextTests.Test_LoneAndOddBraces;
begin
   BeginTest('Test_LoneAndOddBraces');
   CheckEquals('T[{ TU]', PartsOf('{ TU'), 'a { with no closing brace is the worked call');
   CheckEquals('T[{}]', PartsOf('{}'), 'empty braces: worked call, partial call');
   CheckEquals('T[{]U[X]T[}]', PartsOf('{{X}}'), '{{X}}: {, the word X, }');
   CheckEquals('T[TU {ROVERQT]', PartsOf('TU {ROVERQT'), 'no closing brace');
   CheckEquals('T[A{B]', PartsOf('A{B'), 'inside a word, unclosed');
   CheckEquals('U[A B]', PartsOf('{A B}'), 'any text but a brace is a body');
end;

procedure TMessageTextTests.Test_UnknownWords;
begin
   BeginTest('Test_UnknownWords');
   CheckEquals('U[NoSuchWord]', PartsOf('{NoSuchWord}'), 'unknown, as written');
   CheckEquals('NoSuchWord', string(FirstUnknownMessageWord('CQ {NoSuchWord} {BANDUP}')),
               'named as written');
   CheckEquals('', string(FirstUnknownMessageWord('CQ {ROVERCALL} {BANDUP} {$SPEED+} { \')),
               'nothing unknown');
   (* Issue 406: three names that begin alike. Each is its own word. *)
   CheckEquals('', string(FirstUnknownMessageWord(
      '{NEXTBANDMAP} {NEXTBANDMAP_ACTIVE} {NEXTBANDMAP_INACTIVE}')),
      'all three next-entry commands are known');
   CheckEquals('NEXTBANDMAP_OTHER',
      string(FirstUnknownMessageWord('{NEXTBANDMAP_OTHER}')),
      'and a longer name is not taken for NEXTBANDMAP');
end;

procedure TMessageTextTests.Test_OldBookendsAndTheirUpgrade;
var
   s, up: AnsiString;
   converted, leftAlone: integer;
begin
   BeginTest('Test_OldBookendsAndTheirUpgrade');
   CheckEquals('O[MM_GRABLASTCALL]', PartsOf(#3'MM_GRABLASTCALL'#4), 'the old form parses');
   CheckEquals('O[^ASRS=X]', PartsOf(#3#1'SRS=X'#4), 'and runs verbatim, Ctrl-A and all');

   up := UpgradeMessageBookends(#3'MM_GRABLASTCALL'#4, converted, leftAlone);
   CheckEquals('{MM_GRABLASTCALL}', string(up), 'converted');
   CheckEquals(1, converted, 'one converted');
   CheckEquals(0, leftAlone, 'none left');

   up := UpgradeMessageBookends('CQ '#3'SRS=PB1;'#4' {BANDUP} '#3#1'SRS=X'#4' '#3'SPEED+'#4 +
                                ' '#3'ALT-D'#4, converted, leftAlone);
   CheckEquals('CQ {SRS=PB1;} {BANDUP} {$SRS=X} {SPEED+} {ALT-D}', string(up),
               'both forms; Ctrl-A becomes $, SPEED+ and ALT-D convert too');
   CheckEquals(4, converted, 'four converted');
   CheckEquals(0, leftAlone, 'none left');

   up := UpgradeMessageBookends(#3'NOSUCHCOMMAND'#4, converted, leftAlone);
   CheckEquals(#3'NOSUCHCOMMAND'#4, string(up), 'an unknown name stays in the old form');
   CheckEquals(1, leftAlone, 'and is counted');

   up := UpgradeMessageBookends(#3'SENDTOCLUSTER=a}b'#4, converted, leftAlone);
   CheckEquals(#3'SENDTOCLUSTER=a}b'#4, string(up), 'a brace in the body cannot be braced');

   up := UpgradeMessageBookends('TU'#4' '#3'BANDUP', converted, leftAlone);
   CheckEquals('TU'#4' '#3'BANDUP', string(up), 'a lone Ctrl-D and an unclosed Ctrl-C untouched');
   CheckEquals(0, converted + leftAlone, 'not pairs');

   (* 255 bytes: byte for byte, the Ctrl-A included. *)
   s := StringOfChar(AnsiChar('A'), 255 - 19) + #3'BANDDOWN'#4 + #3#1'BANDUP'#4;
   CheckEquals(255, Length(s), 'a full memory');
   up := UpgradeMessageBookends(s, converted, leftAlone);
   CheckEquals(255, Length(up), 'still 255 after the conversion');
   CheckEquals('{BANDDOWN}{$BANDUP}', string(Copy(up, 237, 19)), 'and it is the brace form');
end;

procedure TMessageTextTests.Test_ChainPredicate;
begin
   BeginTest('Test_ChainPredicate');
   CheckTrue(MessageChainsOrCommands(#3'BANDUP'#4), 'an old command never flushed');
   CheckTrue(MessageChainsOrCommands('{MM_GRABLASTCALL}'), 'nor does its brace form');
   CheckTrue(MessageChainsOrCommands('{$SPEED+}'), 'nor an inactive-radio one');
   CheckTrue(MessageChainsOrCommands('TU'#4), 'the chain Ctrl-D');
   CheckFalse(MessageChainsOrCommands('CQ {ROVERCALL}'), 'a token flushes');
   CheckFalse(MessageChainsOrCommands('CQ {NOSUCH}'), 'an unknown word flushes');
   CheckFalse(MessageChainsOrCommands('CQ TEST \'), 'plain text flushes');
end;

procedure TMessageTextTests.Test_PickerText;
begin
   BeginTest('Test_PickerText');
   CheckEquals('{MM_GRABLASTCALL}', string(MessagePickerText('MM_GRABLASTCALL')), 'a command');
   CheckEquals('{OTRSP=RX1}', string(MessagePickerText('OTRSP=RX1')), 'with its argument');
   CheckEquals('{ALT-D}', string(MessagePickerText('ALT-D')), 'ALT-D');
   CheckEquals('#', string(MessagePickerText('#')), 'a cryptic character');
   CheckEquals('CTRL-P CTRL-F', string(MessagePickerText('CTRL-P CTRL-F')), 'a display row');
   (* The list shows the two rover words bare, as it shows a command, and
     the picker adds the braces (NY4I, 2026-11-27). *)
   CheckEquals('{ROVERCALL}', string(MessagePickerText('ROVERCALL')), 'a rover token');
   CheckEquals('{ROVERQTH}', string(MessagePickerText('ROVERQTH')), 'the other one');
   CheckEquals('{MY_DXCC_PREFIX}', string(MessagePickerText('MY_DXCC_PREFIX')), 'the station''s prefix');
   CheckEquals('{ROVERCALL}', string(MessagePickerText('{ROVERCALL}')),
               'a word already braced is not braced twice');
end;

procedure TMessageTextTests.Test_FoundCommandTakesOutCommandsAndUnknownWords;
var
   s: Str160;
begin
   BeginTest('Test_FoundCommandTakesOutCommandsAndUnknownWords');
   s := '5NN {ROVERQTH} {ZZNOSUCHWORDFORTEST} TU';
   CheckTrue(FoundCommand(s), 'an unknown word was taken out');
   CheckEquals('5NN {ROVERQTH}  TU', string(s), 'the token stays; the word is never keyed');

   s := 'CQ \ \';
   CheckFalse(FoundCommand(s), 'plain text');
   CheckEquals('CQ \ \', string(s), 'untouched');

   s := 'TU'#4' QRZ';
   CheckFalse(FoundCommand(s), 'a lone chain Ctrl-D is no command');
   CheckEquals('TU'#4' QRZ', string(s), 'and it stays for the sender');

   s := 'TU'#4' '#3'ZZNOSUCHCOMMANDFORTEST'#4'X';
   CheckTrue(FoundCommand(s), 'a chain Ctrl-D before a bookend no longer loops');
   CheckEquals('TU'#4' X', string(s), 'the bookend is taken out');
end;

(* '$' AND '%' (2026-12-03): the name typed in the exchange window wins,
  the name database is the fallback, CLUB is no name. *)
procedure TMessageTextTests.Test_NameToSendPrefersTheExchangeWindow;
begin
   BeginTest('Test_NameToSendPrefersTheExchangeWindow');
   CheckEquals('TOM', string(NameToSend('TOM', 'BOB')), 'the typed name wins');
   CheckEquals('TOM', string(NameToSend(' tom ', '')), 'upper case, trimmed');
   CheckEquals('BOB', string(NameToSend('', 'Bob')), 'the database when nothing is typed');
   CheckEquals('BOB', string(NameToSend('   ', 'BOB')), 'blanks are nothing typed');
   CheckEquals('', string(NameToSend('', '')), 'no name anywhere');
   CheckEquals('', string(NameToSend('', 'CLUB')), 'a club has no name to greet');
   CheckEquals('', string(NameToSend('club', 'BOB')), 'nor when CLUB is typed');
end;

procedure TMessageTextTests.Test_MessageUsesNameToken;
begin
   BeginTest('Test_MessageUsesNameToken');
   CheckTrue(MessageUsesNameToken('$ 5NN #'), 'the salutation and name');
   CheckTrue(MessageUsesNameToken('TU % 73'), 'the name');
   CheckTrue(MessageUsesNameToken('{SPEED+}$'), 'after a command');
   CheckFalse(MessageUsesNameToken('CQ TEST \ \'), 'plain text');
   CheckFalse(MessageUsesNameToken('{$SPEED+} TU'), 'the inactive-radio mark is not a name');
   CheckFalse(MessageUsesNameToken('{SENDTOCLUSTER=50%} TU'), 'nor a % in an argument');
   CheckFalse(MessageUsesNameToken(#3#1'SPEED+'#4' TU'), 'nor an old command');
   CheckFalse(MessageUsesNameToken('TU '#27'$'), 'nor the character after Ctrl-[');
   CheckFalse(MessageUsesNameToken(''), 'empty');
end;

procedure TMessageTextTests.Test_SaveWarnsOnlyWithSayHiOff;
begin
   BeginTest('Test_SaveWarnsOnlyWithSayHiOff');
   CheckEquals(string(SMessageEditNameNeedsSayHi),
               MessageEditNameNeedsSayHiText('$ 5NN', False), 'Say Hi off: warned');
   CheckEquals('', MessageEditNameNeedsSayHiText('$ 5NN', True), 'Say Hi on: nothing');
   CheckEquals('', MessageEditNameNeedsSayHiText('5NN #', False), 'no name token: nothing');
end;

(* {INACTIVE} AND {INACTIVE_SWAP} (issue 545): what they are, and where they
  count. "The start" is what is left when the commands are taken out. *)
procedure TMessageTextTests.Test_545_TheRadioWords;
begin
   BeginTest('Test_545_TheRadioWords');
   CheckEquals('R[^A]T[CQ \]', PartsOf('{INACTIVE}CQ \'), 'the Ctrl-A it stands for');
   CheckEquals('R[^B]T[CQ \]', PartsOf('{inactive_swap}CQ \'), 'the Ctrl-B, in any case');
   CheckEquals('C[SAPMODE]R[^A]T[\]', PartsOf('{SAPMODE}{INACTIVE}\'), 'behind a command');
   CheckEquals('R[^A]C[SAPMODE]T[\]', PartsOf('{INACTIVE}{SAPMODE}\'), 'in front of one');
   CheckEquals('O[SAPMODE]R[^A]T[\]', PartsOf(#3'SAPMODE'#4'{INACTIVE}\'), 'behind an old one');
   CheckEquals('R[^A]R[^B]T[CQ]', PartsOf('{INACTIVE}{INACTIVE_SWAP}CQ'), 'both, as both bytes');
   CheckEquals('T['#1']R[^A]T[CQ]', PartsOf(#1'{INACTIVE}CQ'), 'behind the byte itself');
   CheckEquals('T[TU ]misplaced[INACTIVE]T[CQ]', PartsOf('TU {INACTIVE}CQ'), 'after text');
   CheckEquals('T[ ]misplaced[INACTIVE]T[CQ]', PartsOf(' {INACTIVE}CQ'),
               'a space is text: the byte does nothing after one either');
   CheckEquals('K[ROVERCALL]misplaced[INACTIVE_SWAP]', PartsOf('{ROVERCALL}{INACTIVE_SWAP}'),
               'after a token');
   CheckEquals('U[$INACTIVE]U[INACTIVE=1]', PartsOf('{$INACTIVE}{INACTIVE=1}'),
               'no mark and no argument');
   CheckEquals('C[^ASPEED+]', PartsOf('{$SPEED+}'), 'a command on the inactive radio is another thing');

   CheckEquals('', string(FirstUnknownMessageWord('{INACTIVE}CQ \')), 'a known word');
   CheckEquals('', string(FirstMisplacedRadioWord('{SAPMODE}{INACTIVE}\')), 'in its place');
   CheckEquals('inactive', string(FirstMisplacedRadioWord('TU {inactive}CQ')), 'named as written');
   CheckEquals('', MessageEditRadioWordText('{INACTIVE}CQ \'), 'saved');
   CheckEquals('{INACTIVE} chooses the radio for the whole message, so it must be at the start, before any text.',
               MessageEditRadioWordText('TU {INACTIVE}CQ'), 'refused, and why');

   CheckTrue(MessageIsForInactiveRadio('{INACTIVE}CQ'), 'the word');
   CheckTrue(MessageIsForInactiveRadio(#1'CQ'), 'the byte');
   CheckTrue(MessageIsForInactiveRadio(#2'CQ'), 'the other byte');
   CheckTrue(MessageIsForInactiveRadio('{SAPMODE}{INACTIVE_SWAP}\'), 'behind a command');
   CheckTrue(MessageIsForInactiveRadio(#3'SAPMODE'#4#1'\'), 'the byte behind one');
   CheckTrue(MessageIsForInactiveRadio(#5#1'CQ'), 'behind a Ctrl-E, which is stripped');
   CheckFalse(MessageIsForInactiveRadio('TU {INACTIVE}CQ'), 'not one after text');
   CheckFalse(MessageIsForInactiveRadio('TU '#1'CQ'), 'nor its byte');
   CheckFalse(MessageIsForInactiveRadio('{$SPEED+}CQ'), 'nor a command on the inactive radio');
   CheckFalse(MessageIsForInactiveRadio(#5'CQ'), 'nor Ctrl-E');
   CheckFalse(MessageIsForInactiveRadio(''), 'nor nothing');

   (* The CW going out is left alone, or not, as for the byte form. *)
   CheckFalse(MessageChainsOrCommands(#1'CQ'), 'the byte flushes');
   CheckFalse(MessageChainsOrCommands('{INACTIVE}CQ'), 'and so does the word');
   CheckTrue(MessageChainsOrCommands(#1#3'SAPMODE'#4'\'), 'the byte with a command does not');
   CheckTrue(MessageChainsOrCommands('{INACTIVE}{SAPMODE}\'), 'nor the word with one');

   CheckEquals(' 5NN #', string(ExpandMessageToken('{INACTIVE} 5NN #', MESSAGE_WORD_INACTIVE, '')),
               'taken out of the scoreboard''s copy');
end;

(* ON LOAD: the leading byte becomes the word, when there is room for it. *)
procedure TMessageTextTests.Test_545_TheLeadingCodesBecomeWords;

   function Up(const aText: AnsiString; aWant: TRadioCodeUpgrade; const aWhat: string): string;
   var
      converted, leftAlone: integer;
      code: TRadioCodeUpgrade;
   begin
      Result := string(UpgradeOldMessageCodes(aText, converted, leftAlone, code));
      CheckEquals(Ord(aWant), Ord(code), aWhat + ': the outcome');
   end;

var
   longOne: AnsiString;
begin
   BeginTest('Test_545_TheLeadingCodesBecomeWords');
   CheckEquals('{INACTIVE}CQ \', Up(#1'CQ \', rcuConverted, 'A'), 'Ctrl-A');
   CheckEquals('{INACTIVE_SWAP}CQ \', Up(#2'CQ \', rcuConverted, 'B'), 'Ctrl-B');
   CheckEquals('{INACTIVE}{SAPMODE}\', Up(#1#3'SAPMODE'#4'\', rcuConverted, 'A cmd'),
               'with the old command behind it');
   CheckEquals('{SAPMODE}{INACTIVE}\', Up(#3'SAPMODE'#4#1'\', rcuConverted, 'cmd A'),
               'and in front of it');
   CheckEquals('{$SRS=X}CQ', Up(#3#1'SRS=X'#4'CQ', rcuNone, 'cmd'),
               'the Ctrl-A inside a command is the $, as ever');
   CheckEquals('TU '#1'CQ', Up('TU '#1'CQ', rcuNone, 'middle'), 'one after text is left');
   CheckEquals('{ROVERCALL}'#1, Up('{ROVERCALL}'#1, rcuNone, 'token'), 'and one after a token');
   CheckEquals(#5'CQ', Up(#5'CQ', rcuNone, 'E'), 'Ctrl-E is left, to be stripped');
   CheckEquals(#5'{INACTIVE}CQ', Up(#5#1'CQ', rcuConverted, 'E A'), 'and does not hide a Ctrl-A');
   CheckEquals('{INACTIVE}CQ', Up('{INACTIVE}CQ', rcuNone, 'done'), 'a second load changes nothing');
   CheckEquals('', Up('', rcuNone, 'empty'), 'empty');

   (* {INACTIVE} is ten bytes for one: 151 bytes with the code just fit. *)
   longOne := #1 + StringOfChar(AnsiChar('A'), 150);
   CheckEquals('{INACTIVE}' + StringOfChar('A', 150), Up(longOne, rcuConverted, 'room'),
               '160 bytes after it');
   longOne := #1 + StringOfChar(AnsiChar('A'), 151);
   CheckTrue(Up(longOne, rcuNoRoom, 'no room') = string(longOne), '161 would be cut: left as it was');
   CheckEquals(MESSAGE_SENT_MAX_BYTES, High(Str160), 'the limit is the type a message is sent as');
   (* The equal-length upgrade is still made when the word has no room. *)
   longOne := #1 + StringOfChar(AnsiChar('A'), 151) + #3'BANDUP'#4;
   CheckTrue(Up(longOne, rcuNoRoom, 'no room, command') =
             #1 + StringOfChar('A', 151) + '{BANDUP}', 'its command is written in braces');
end;

(* THE LIST OF COMMANDS: the two words as rows, chosen in braces; no row for a
  control code any more. *)
procedure TMessageTextTests.Test_545_TheListOffersTheWords;
var
   i, words: integer;
   token: AnsiString;
   rows: TStringList;
begin
   BeginTest('Test_545_TheListOffersTheWords');
   words := 0;
   rows := TStringList.Create;
   try
      AddMessagePickerRows(rows);
      for i := 0 to rows.Count - 1 do
         begin
         CheckEquals(0, Pos('<0', string(rows[i])), 'no code: ' + string(rows[i]));
         token := AnsiString(GetInsertableCommand(string(rows[i])));
         if (token = MESSAGE_WORD_INACTIVE) or (token = MESSAGE_WORD_INACTIVE_SWAP) then
            begin
            Inc(words);
            CheckEquals('{' + string(token) + '}', string(MessagePickerText(token)), 'inserted in braces');
            end;
         end;
   finally
      rows.Free;
   end;
   CheckEquals(2, words, 'both words are listed');
   CheckEquals('{', string(MessagePickerText(AnsiString(GetInsertableCommand(' { = Begins a word')))),
               'a brace is put in as it is');
   CheckEquals('}', string(MessagePickerText(AnsiString(GetInsertableCommand(' } = Ends it')))),
               'and so is the other');
end;

(* ISSUE 561: a row of the picker is a command with a routine, or a code with its
  meaning, and never both. *)
procedure TMessageTextTests.Test_561_ARowIsACommandOrACode;
var
   i, k: integer;
   rows: TStringList;
begin
   BeginTest('Test_561_ARowIsACommandOrACode');
   for i := 0 to High(sCommandsArray) do
      begin
      CheckTrue(Assigned(sCommandsArray[i].caAddress), sCommandsArray[i].caCommand + ' runs something');
      CheckEquals(sCommandsArray[i].caCommand, GetInsertableCommand(sCommandsArray[i].caCommand),
                  'and is only its name');
      CheckEquals(0, Pos('=', sCommandsArray[i].caCommand), 'with no meaning beside it');
      (* Issue 380: every command says what it does, and only its name goes in. *)
      CheckTrue(sCommandsArray[i].caMeaning <> '', sCommandsArray[i].caCommand + ' says what it does');
      CheckEquals(sCommandsArray[i].caCommand,
                  GetInsertableCommand(sCommandsArray[i].caCommand + ' = ' + sCommandsArray[i].caMeaning),
                  'and its name alone goes in');
      end;
   for i := 0 to High(MESSAGE_CODES) do
      begin
      CheckTrue(Pos(' = ', MESSAGE_CODES[i]) > 0, MESSAGE_CODES[i] + ' says what it means');
      CheckTrue(GetInsertableCommand(MESSAGE_CODES[i]) <> '', 'and has something to put in');
      for k := 0 to High(sCommandsArray) do
         begin
         CheckTrue(sCommandsArray[k].caCommand <> MESSAGE_CODES[i], 'and is no command');
         end;
      end;
   rows := TStringList.Create;
   try
      AddMessagePickerRows(rows);
      CheckEquals(Length(sCommandsArray) + Length(MESSAGE_CODES), rows.Count, 'the picker has them all');
   finally
      rows.Free;
   end;
end;

procedure TMessageTextTests.Test_545_FoundCommandPutsTheByteBack;
var
   s: Str160;
begin
   BeginTest('Test_545_FoundCommandPutsTheByteBack');
   s := '{INACTIVE}CQ \';
   CheckFalse(FoundCommand(s), 'it is no command: nothing is taken out');
   CheckEquals(#1'CQ \', string(s), 'the byte, for the loop that acts on it');
   s := '{INACTIVE_SWAP}CQ';
   CheckFalse(FoundCommand(s), 'nor is this one');
   CheckEquals(#2'CQ', string(s), 'the other byte');
   s := 'TU {INACTIVE}CQ';
   CheckTrue(FoundCommand(s), 'one after text is taken out');
   CheckEquals('TU CQ', string(s), 'and never keyed');
end;

(* The OTRSP, SPAN and MY_ commands are in the menu of their one row, and every other row
  is in the list. The bare OTRSP and SPAN are not offered. *)
procedure TMessageTextTests.Test_TheListFoldsItsGroups;
const
   IN_GROUP: array[0..3] of integer = (12, 3, 13, 18);
var
   form: TfrmMessagesList;
   g, i: integer;
   offered: string;
begin
   BeginTest('Test_TheListFoldsItsGroups');
   CheckEquals(-1, MessagePickerGroup('SPACEBAR'), 'SPACEBAR is not SPAN');
   form := TfrmMessagesList.Create(nil);
   try
      form.FillList;
      CheckEquals(Length(sCommandsArray) + Length(MESSAGE_CODES) - 4 - 46 + Length(MESSAGE_ROW_GROUPS),
                  form.lstCommands.Items.Count, 'the list');
      for g := 0 to High(MESSAGE_ROW_GROUPS) do
         begin
         form.FillGroupMenu(g);
         CheckEquals(IN_GROUP[g], form.mnuGroup.Items.Count, MESSAGE_ROW_GROUPS[g]);
         for i := 0 to form.mnuGroup.Items.Count - 1 do
            begin
            offered := GetInsertableCommand(string(form.mnuGroup.Items[i].Caption));
            CheckEquals('{' + offered + '}', string(MessagePickerText(AnsiString(offered))),
                        'goes in with its braces');
            end;
         end;
   finally
      form.Free;
   end;
end;

procedure TMessageTextTests.RunAllTests;
begin
   Test_545_TheRadioWords;
   Test_545_TheLeadingCodesBecomeWords;
   Test_545_TheListOffersTheWords;
   Test_561_ARowIsACommandOrACode;
   Test_TheListFoldsItsGroups;
   Test_545_FoundCommandPutsTheByteBack;
   Test_CrypticCharactersAreText;
   Test_TokensAndCommands;
   Test_TheInactiveRadioMark;
   Test_LoneAndOddBraces;
   Test_UnknownWords;
   Test_OldBookendsAndTheirUpgrade;
   Test_ChainPredicate;
   Test_PickerText;
   Test_FoundCommandTakesOutCommandsAndUnknownWords;
   Test_NameToSendPrefersTheExchangeWindow;
   Test_MessageUsesNameToken;
   Test_SaveWarnsOnlyWithSayHiOff;
end;

end.
