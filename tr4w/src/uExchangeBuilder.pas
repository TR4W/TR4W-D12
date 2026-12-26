unit uExchangeBuilder;
{$I tr4w.inc}

(*
  Shared exchange string builders for RTC / HamScore / N1MM-style UDP
  ContactInfo broadcasts, and the log's exchange_sent column.

  The TR4W exchange parser is intentionally forgiving about field order --
  for a grid contest you can type either "EL88 1234" or "1234 EL88" and
  parse both correctly into NumberReceived / QTHString.  But scoring
  consumers (HamScore RTC, external loggers) want a canonical form so
  that the same QSO doesn't appear two different ways depending on what
  the operator typed.

  THE CONTEST BUILDS ITS OWN CANONICAL FORM -- M9a, 2026-10-02. This unit
  held a `case RXData.ceContest of` naming fourteen contests' field orders
  and an `if ceContest = RTC` for the sent side; each is that contest's
  TContestBase.CanonicalReceivedExchange / SentExchange now, and the shared
  pieces (whitespace, the default RST) are the leaf uCanonicalExchange.

  THE SENT EXCHANGE IS THE CONTEST'S (issue 577, 2026-12-26). It was rebuilt
  from the CQ EXCHANGE CW message, so a contact made in S&P recorded the CQ
  text, and a log with no CQ message recorded the RECEIVED exchange. What is left here is what a contest may
  not do itself: read the session's settings, and ask the QSO's contest
  (ContestIdentity -- the QSO's own, as the `case` keyed on it).

  "Future: when the contest factory grows an RTC exchange template field per
  contest, these dispatchers move there and the case statement disappears" --
  that is what M9a did. Output is plain text; XML escaping is the caller's
  job.
*)

interface

uses
  VC,
  uQsoMyFacts;   // TQsoMyFacts -- a stored QSO's own station

// Plain-text builders (no XML escaping).
function BuildSentExchangeText(const RXData: ContestExchange): string;
function BuildRxExchangeText  (const RXData: ContestExchange): string;

(* WHAT A STORED QSO SENT, as HamScore's one-QSO line says it (issue 95, Q13).

  THE RECORD WINS, as it does for the final Cabrillo/ADIF (NY4I, 2026-10-23:
  "HamScore should follow the edited serial"). The sent exchange is rebuilt
  from the QSO's own fields -- its serial above all -- and from where the
  station was for that QSO: the grid is the row's (uContestBase.
  MyStationExchangeOfQSO, the overlay PostUnit applies), never today's for a
  row that recorded its station. The text is the same canonical spelling
  BuildSentExchangeText makes, so a QSO whose station did not change reads
  exactly as it did when logged.

  exchange_sent is NOT the source for a row logged here: it is captured once,
  at log time, and is insert-only, so after an edit of the sent serial it is
  stale. It is the source only where the text cannot be rebuilt -- a row
  imported (or stamped) from a file, whose STX_STRING is what the file says was
  sent (uQsoMyFacts.RecordedSentExchange, the rule the ADIF writer uses).

  A row that never captured its station (NotCapturedMyFacts) is built from the
  session, as before (NY4I, ruling A); so is the just-logged QSO, where the
  session IS what is being recorded.

  aWithCall False leaves our call out, for a Cabrillo line, which has a column
  for it (Sweepstakes sends the call inside the exchange). *)
function BuildSentExchangeTextOf(const RXData: ContestExchange;
                                 const aFacts: TQsoMyFacts;
                                 const aRecordedSent: AnsiString;
                                 aWithCall: boolean = True): string;

implementation

uses
  uContestRegistry,    // ContestIdentity -- the QSO's contest
  PostUnit,            // SentExchangeOfQSO
  uCanonicalExchange;  // CollapseWhitespace

function BuildSentExchangeText(const RXData: ContestExchange): string;
begin
   Result := BuildSentExchangeTextOf(RXData, NotCapturedMyFacts, '');
end;

function BuildSentExchangeTextOf(const RXData: ContestExchange;
                                 const aFacts: TQsoMyFacts;
                                 const aRecordedSent: AnsiString;
                                 aWithCall: boolean = True): string;
begin
   (* AN IMPORTED ROW SENT WHAT ITS FILE SAYS -- the rule the ADIF writer
      applies; a logged row returns '' and is rebuilt. *)
   if Length(RecordedSentExchange(aFacts, aRecordedSent)) > 0 then
      begin
      Result := string(RecordedSentExchange(aFacts, aRecordedSent));
      Exit;
      end;

   Result := SentExchangeOfQSO(RXData, aFacts, aWithCall);
end;

function BuildRxExchangeText(const RXData: ContestExchange): string;
begin
   (* COLLAPSED HERE, FOR EVERY CONTEST, as the `case` collapsed every arm
      and its `else`. *)
   Result := CollapseWhitespace(
                ContestIdentity(RXData.ceContest).CanonicalReceivedExchange(RXData));
end;

end.
