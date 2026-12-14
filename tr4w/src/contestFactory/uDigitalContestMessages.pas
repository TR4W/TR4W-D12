unit uDigitalContestMessages;
{$I tr4w.inc}

(* THE DIGITAL (RTTY) MESSAGE SET A CONTEST STATES -- issue 464, NY4I
  2026-12-13. One builder, so the four RTTY contests (and any that follows)
  state the same seven actions in the same shape and a change to the shape is
  made once. A contest class calls StateDigitalMessages from its
  DescribeDigitalMessages and hands in only what differs: the exchange.

  THE SEVEN ACTIONS (RTTY Contest Messages guide, rttycontesting.com): CQ,
  S&P call, run exchange, S&P exchange, run confirmation, repeat request,
  repeat response.

  FRAMING, FROM THE SEND PATH (checked, not assumed):
    - No engine adds a CR LF. fldigi's engine adds one end-of-message ^r when
      the message ends; MMTTY adds nothing. So a fresh line is in the TEXT.
    - A token (\ call, # serial, @ call in the window) expands with NO padding;
      every separator here is a literal space.
    - SendCrypticMessage strips '>' only outside Digital and the engines take
      '^' literally, so neither appears in any text (a CW-style 'CQ^NA' keyed
      a '^' on the air).
    - Str160 truncates silently after expansion; every text is short.
    - Upper case ASCII. No <MACRO> tags (WriteLog's % commands are not ours).

  WHERE A LEADING CR LF GOES. It goes on a message that STARTS a transmission
  the other station's text has just ended on its own line: CQ, the S&P call,
  the S&P exchange, the confirmation, the repeat response. It does NOT go on
  the run exchange (Enter in CQ mode sends the call as a message of its own
  and then the exchange: a line break there would split the call from its
  exchange) nor on QSO B4 (sent as call + ' ' + text) nor on a repeat request,
  which joins what the caller just sent. Each text ends with a space: the next
  thing keyed from this program starts on a clean word boundary. *)

interface

uses
   VC,
   uContestBase;

(* aTag is the contest's CQ word (RU, WPX, NAQP, NA). aRun is the exchange a
  run station sends after the caller's call, aSp the exchange an S&P station
  sends, aRepeat the exchange sent again for a station that missed it (the
  variable part repeated, the RST once). aPieces and aLabels name up to three
  single fields: the text that answers "NAME?" and the request itself. *)
procedure StateDigitalMessages(aSession: TSessionDefaults;
                               const aTag, aRun, aSp, aRepeat: string;
                               const aPieces, aLabels: array of string);

implementation

uses
   SysUtils;

const
   FRESH_LINE = #13#10;

procedure StateDigitalMessages(aSession: TSessionDefaults;
                               const aTag, aRun, aSp, aRepeat: string;
                               const aPieces, aLabels: array of string);
const
   PIECE_KEYS: array[0..2] of TSessionMemoryKey = (smkF3, smkF4, smkF5);
   LABEL_KEYS: array[0..2] of TSessionMemoryKey = (smkAltF3, smkAltF4, smkAltF5);
var
   cqLine, cqLine2: string;
   i: integer;
begin
   cqLine := FRESH_LINE + 'CQ ' + aTag + ' \ \ ' + aTag + ' ';
   cqLine2 := FRESH_LINE + 'CQ ' + aTag + ' CQ ' + aTag + ' \ \ ' + aTag + ' ';

   (* THE EIGHT OTHER MESSAGES -- what Enter sends. *)
   aSession.DigitalCQExchange := ' ' + aRun + ' ';
   aSession.DigitalSPExchange := FRESH_LINE + aSp + ' ';
   aSession.DigitalRepeatSPExchange := FRESH_LINE + aRepeat + ' ';
   aSession.DigitalQSL := FRESH_LINE + 'TU \ ' + aTag + ' ';
   aSession.DigitalQuickQSL := FRESH_LINE + 'TU ';
   aSession.DigitalQSOBefore := 'QSO B4 ';
   aSession.DigitalCallOkNow := '@ ';

   (* THE CQ BANK. *)
   aSession.SetCQMemory(Digital, smkF1, cqLine);
   aSession.SetCQMemory(Digital, smkF2, cqLine2);
   aSession.SetCQMemory(Digital, smkF3, ' ' + aRun + ' ');
   aSession.SetCQMemory(Digital, smkF4, FRESH_LINE + 'TU \ ' + aTag + ' ');
   aSession.SetCQMemory(Digital, smkF5, FRESH_LINE + aRepeat + ' ');
   aSession.SetCQMemory(Digital, smkF6, FRESH_LINE + '\ ');
   aSession.SetCQMemory(Digital, smkF7, FRESH_LINE + '@ QSO B4 ');
   aSession.SetCQMemory(Digital, smkF8, ' AGN? ');
   aSession.SetCQMemory(Digital, smkAltF1, FRESH_LINE + aTag + ' \ \ ' + aTag + ' ');

   (* THE EXCHANGE (S&P) BANK. F1 is the S&P call: my call, twice, and no DE
     (the guide: send only the call until the run station acknowledges). *)
   aSession.SetExchangeMemory(Digital, smkF1, FRESH_LINE + '\ \ ');
   aSession.SetExchangeMemory(Digital, smkF2, FRESH_LINE + aSp + ' ');
   aSession.SetExchangeMemory(Digital, smkF6, FRESH_LINE + aRepeat + ' ');
   aSession.SetExchangeMemory(Digital, smkF7, cqLine);
   aSession.SetExchangeMemory(Digital, smkF8, cqLine2);
   aSession.SetExchangeMemory(Digital, smkAltF1, ' CALL? ');
   aSession.SetExchangeMemory(Digital, smkAltF2, ' AGN? ');
   for i := 0 to High(PIECE_KEYS) do
      begin
      if i <= High(aPieces) then
         begin
         aSession.SetExchangeMemory(Digital, PIECE_KEYS[i], ' ' + aPieces[i] + ' ');
         end
      else
         begin
         aSession.SetExchangeMemory(Digital, PIECE_KEYS[i], '');
         end;
      if i <= High(aLabels) then
         begin
         aSession.SetExchangeMemory(Digital, LABEL_KEYS[i], ' ' + aLabels[i] + '? ');
         end
      else
         begin
         aSession.SetExchangeMemory(Digital, LABEL_KEYS[i], '');
         end;
      end;
end;

end.
