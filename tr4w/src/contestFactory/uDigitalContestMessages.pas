unit uDigitalContestMessages;
{$I tr4w.inc}

(* THE DIGITAL (RTTY) MESSAGE SET A CONTEST STATES -- issue 464, NY4I
  2026-12-13; SHAPES REWORKED 2026-12-14. One builder, so every contest that
  can be worked in a digital mode states the same actions in the same shape
  and a change to the shape is made once. A contest class calls
  StateDigitalMessages from its DescribeDigitalMessages and hands in only what
  differs: its CQ word, its report (or none) and its exchange elements.

  WHO STATES ONE (NY4I, 2026-12-14): only a contest that can be worked in a
  digital mode. A CW-only or phone-only contest states its own mode's
  messages and nothing here.

  THE SHAPES (NY4I, 2026-12-14: the AA4LR article on N1MM RTTY macros is the
  model, its '!' (his call) written as our '@', its {MYCALL} as '\'). EXCH
  is the exchange elements, EACH SENT TWICE -- serial numbers included -- and
  the report once (599, never 5NN; a contest with no report sends none):
    CQ               CR LF 'CQ <tag> \ \ CQ '
    S&P call         CR LF '\ \ '
    S&P exchange     CR LF '@ 599 EXCH EXCH \ '
    run exchange     ' 599 EXCH EXCH @ '
    QSL              CR LF '@ TU \ CQ '      quick QSL  CR LF 'TU \ CQ '
    repeat requests  'AGN AGN ', 'CALL? CALL? ', 'NAME? NAME? ', 'NR? NR? '
    repeat exchange  CR LF 'EXCH EXCH ' (the elements again, no report)
  NO 'DE' IN ANY TEXT (NY4I, 2026-12-14). The S&P exchange ends with my call
  and the QSL names it after TU; the operator adds DE by editing the message
  if he wants it. DE ENABLE does not change these texts -- a hidden insertion
  would confuse -- it keeps only its old effect, on the hard-coded S&P call
  that is sent when the Digital exchange F1 is empty
  (logsubs1.DigitalSPCallMessage).

  THE RUN EXCHANGE HAS NO LEADING CR LF AND NO LEADING '@' (read from the send
  path, 2026-12-14). Enter in CQ mode (MainUnit's CQ-mode Enter) sends the
  call window as a message of its own (SendCrypticMessage(CallWindowString))
  and then LOGSUBS1.AddOnCQExchange sends this text as a second message. So
  the call is already on the air, and a line break or a second call there
  would split the call from its exchange. The trailing '@' is the article's
  closing call. The CQ bank's F3 is keyed ALONE (no call goes before it), so
  it carries the leading CR LF and the leading '@' as well.

  THE QSL's '@' IS STILL THE CALL WHEN IT IS SENT: MainUnit's Enter sends the
  QSL (LOGSUBS1.Send73Message) before TryLogContact clears the call window.

  FRAMING, FROM THE SEND PATH (checked, not assumed):
    - No engine adds a CR LF. fldigi's engine adds one end-of-message ^r when
      the message ends; MMTTY adds nothing. So a fresh line is in the TEXT.
    - A token (\ my call, # serial, @ call in the window, & the place sent)
      expands with NO padding; every separator here is a literal space.
    - SendCrypticMessage strips '>' only outside Digital and the engines take
      '^' literally, so neither appears in any text (a CW-style 'CQ^NA' keyed
      a '^' on the air).
    - Str160 truncates silently after expansion; every text is short.
    - Upper case ASCII. No <MACRO> tags (WriteLog's % commands are not ours).

  WHERE A LEADING CR LF GOES. It goes on a message that STARTS a transmission
  the other station's text has just ended on its own line: CQ, the S&P call,
  the S&P exchange, the confirmation, the repeat response. It does NOT go on
  the run exchange (above) nor on QSO B4 (sent as call + ' ' + text) nor on a
  repeat request, which joins what the caller just sent. Each text ends with a
  space: the next thing keyed from this program starts on a clean word
  boundary. *)

interface

uses
   VC,
   uContestBase;

(* aTag is the contest's CQ word (RU, WPX, WW, NAQP, NA ...). aReport is the
  report sent once ('599'), or '' for a contest that exchanges none. aPieces
  are the exchange elements in the order sent, each a literal or a token; an
  empty one is left out. aLabels name them, one for one, for the single-field
  keys: the text that answers "NAME?" and the request itself. The report, when
  there is one, takes the first of the three single-field keys. *)
procedure StateDigitalMessages(aSession: TSessionDefaults;
                               const aTag, aReport: string;
                               const aPieces, aLabels: array of string);

const
   (* THE UTC TIME AS AN EXCHANGE PIECE (LogSend): ',' sends the clock's HHMM
     and saves it, '.' sends the saved one. A contest hands in ','; the
     builder writes '.' wherever the time is sent again. *)
   SENT_UTC_TIME_TOKEN = ',';
   SAVED_UTC_TIME_TOKEN = '.';

(* The exchange elements, each twice, separated by single spaces:
  ['TOM', '&'] -> 'TOM TOM & &'. Empty elements are left out. The time
  token is the exception: [','] -> ', .' (see AgainCopyOf). *)
function DoubledExchange(const aPieces: array of string): string;

(* The same for a REPEAT: the time is the saved one both times, ['#', ',']
  -> '# # . .'. Every other piece as in DoubledExchange. *)
function RepeatedExchange(const aPieces: array of string): string;

implementation

uses
   SysUtils;

const
   FRESH_LINE = #13#10;

(* A piece as sent the FIRST time, and as sent again. Every piece is itself
  both times but the UTC time (the BARTG HF RTTY Contest, 2026-12-14): its
  token ',' READS THE CLOCK and saves what it sent (LogSend: STString), so
  its second copy is '.', the saved time -- two ',' could straddle a minute
  and send two different times. A repeat (F6, the single-field key) sends
  the saved time too: it answers for the exchange already sent (and sends
  nothing when no time has been sent yet). *)
function AgainCopyOf(const aPiece: string): string;
begin
   if aPiece = SENT_UTC_TIME_TOKEN then
      begin
      Result := SAVED_UTC_TIME_TOKEN;
      end
   else
      begin
      Result := aPiece;
      end;
end;

function JoinedPieces(const aPieces: array of string; aFirstIsAgain: boolean): string;
var
   i: integer;
   first: string;
begin
   Result := '';
   for i := 0 to High(aPieces) do
      begin
      if aPieces[i] <> '' then
         begin
         if Result <> '' then
            begin
            Result := Result + ' ';
            end;
         if aFirstIsAgain then
            begin
            first := AgainCopyOf(aPieces[i]);
            end
         else
            begin
            first := aPieces[i];
            end;
         Result := Result + first + ' ' + AgainCopyOf(aPieces[i]);
         end;
      end;
end;

function DoubledExchange(const aPieces: array of string): string;
begin
   Result := JoinedPieces(aPieces, False);
end;

function RepeatedExchange(const aPieces: array of string): string;
begin
   Result := JoinedPieces(aPieces, True);
end;

procedure StateDigitalMessages(aSession: TSessionDefaults;
                               const aTag, aReport: string;
                               const aPieces, aLabels: array of string);
const
   PIECE_KEYS: array[0..2] of TSessionMemoryKey = (smkF3, smkF4, smkF5);
   LABEL_KEYS: array[0..2] of TSessionMemoryKey = (smkAltF3, smkAltF4, smkAltF5);
var
   cqLine, cqLine2, exch, body, qsl, repeatExch: string;
   singles, labels: array of string;
   i, n: integer;
begin
   exch := DoubledExchange(aPieces);
   if aReport <> '' then
      begin
      body := Trim(aReport + ' ' + exch);
      end
   else
      begin
      body := exch;
      end;

   cqLine := FRESH_LINE + 'CQ ' + aTag + ' \ \ CQ ';
   cqLine2 := FRESH_LINE + 'CQ ' + aTag + ' CQ ' + aTag + ' \ \ CQ ';
   qsl := FRESH_LINE + '@ TU \ CQ ';
   repeatExch := FRESH_LINE + RepeatedExchange(aPieces) + ' ';

   (* THE EIGHT OTHER MESSAGES -- what Enter sends. *)
   aSession.DigitalCQExchange := ' ' + body + ' @ ';
   aSession.DigitalSPExchange := FRESH_LINE + '@ ' + body + ' \ ';
   aSession.DigitalRepeatSPExchange := repeatExch;
   aSession.DigitalQSL := qsl;
   aSession.DigitalQuickQSL := FRESH_LINE + 'TU \ CQ ';
   aSession.DigitalQSOBefore := 'QSO B4 ';
   aSession.DigitalCallOkNow := '@ ';

   (* THE CQ BANK. *)
   aSession.SetCQMemory(Digital, smkF1, cqLine);
   aSession.SetCQMemory(Digital, smkF2, cqLine2);
   aSession.SetCQMemory(Digital, smkF3, FRESH_LINE + '@ ' + body + ' @ ');
   aSession.SetCQMemory(Digital, smkF4, qsl);
   aSession.SetCQMemory(Digital, smkF5, repeatExch);
   aSession.SetCQMemory(Digital, smkF6, FRESH_LINE + '\ ');
   aSession.SetCQMemory(Digital, smkF7, FRESH_LINE + '@ QSO B4 ');
   aSession.SetCQMemory(Digital, smkF8, ' AGN AGN ');
   aSession.SetCQMemory(Digital, smkAltF1, FRESH_LINE + aTag + ' \ \ ' + aTag + ' ');

   (* THE EXCHANGE (S&P) BANK. F1 is the S&P call: my call, twice, and no DE
     (the guide: send only the call until the run station acknowledges). *)
   aSession.SetExchangeMemory(Digital, smkF1, FRESH_LINE + '\ \ ');
   aSession.SetExchangeMemory(Digital, smkF2, aSession.DigitalSPExchange);
   aSession.SetExchangeMemory(Digital, smkF6, repeatExch);
   aSession.SetExchangeMemory(Digital, smkF7, cqLine);
   aSession.SetExchangeMemory(Digital, smkF8, cqLine2);
   aSession.SetExchangeMemory(Digital, smkAltF1, ' CALL? CALL? ');
   aSession.SetExchangeMemory(Digital, smkAltF2, ' AGN AGN ');

   (* THE SINGLE FIELDS: the report first (when there is one), then each
     element with its label. At most three keys. *)
   SetLength(singles, 0);
   SetLength(labels, 0);
   if aReport <> '' then
      begin
      SetLength(singles, 1);
      SetLength(labels, 1);
      singles[0] := aReport;
      labels[0] := 'RST';
      end;
   for i := 0 to High(aPieces) do
      begin
      if aPieces[i] <> '' then
         begin
         n := Length(singles);
         SetLength(singles, n + 1);
         SetLength(labels, n + 1);
         singles[n] := AgainCopyOf(aPieces[i]);
         if i <= High(aLabels) then
            begin
            labels[n] := aLabels[i];
            end
         else
            begin
            labels[n] := '';
            end;
         end;
      end;
   for i := 0 to High(PIECE_KEYS) do
      begin
      if i <= High(singles) then
         begin
         aSession.SetExchangeMemory(Digital, PIECE_KEYS[i], ' ' + singles[i] + ' ');
         end
      else
         begin
         aSession.SetExchangeMemory(Digital, PIECE_KEYS[i], '');
         end;
      if (i <= High(labels)) and (labels[i] <> '') then
         begin
         aSession.SetExchangeMemory(Digital, LABEL_KEYS[i],
            ' ' + labels[i] + '? ' + labels[i] + '? ');
         end
      else
         begin
         aSession.SetExchangeMemory(Digital, LABEL_KEYS[i], '');
         end;
      end;
end;

end.
