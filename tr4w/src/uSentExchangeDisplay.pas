unit uSentExchangeDisplay;

(* THE EXCHANGE THE OPERATOR IS ABOUT TO SEND, AS THE MAIN WINDOW SHOWS IT --
  issue 355, NY4I 2026-11-21: "it would be very convenient if we could display
  the exchange I am supposed to send. That would have to come from the contest
  class."

  THE TEXT IS THE CONTEST'S. TContestBase.SentExchangeDisplayText states it;
  its default asks the contest's own ADIF STX_STRING getter
  (GetADIFSentExchange) for a probe QSO holding the next serial and the RST
  the program will send, so what the window shows and what the log exports
  are one statement and cannot drift. A contest whose on-air exchange carries
  something its exported string does not (Sweepstakes' own call) overrides.

  THIS UNIT IS THE PURE PART, with no LCL, no settings and no contest:
  - SqueezedExchangeText turns an exported string, whose widths are a column
    contract ('599 05     '), into one readable line;
  - SweepstakesSentDisplayText is the Sweepstakes line, '#123 U K1ABC 99 CT';
  - SentExchangeShown is whether the label shows at all;
  - OnAirCWReportText shows the report as it goes out on CW, 5NN.
  uTestSentExchangeDisplay pins each. *)

{$I tr4w.inc}

interface

(* aText with its leading and trailing blanks removed and every run of spaces
  and tabs inside it made one space (uCanonicalExchange.CollapseWhitespace).
  '' stays ''. *)
function SqueezedExchangeText(const aText: string): string;

(* THE SWEEPSTAKES EXCHANGE AS IT IS SENT: number, precedence, call, check,
  section -- '#123 U K1ABC 99 CT'. The number is written with a '#' so it
  cannot be read as the check. A part the station has not set is left out
  rather than shown as a gap, so an unset precedence reads '#123 K1ABC 99 CT'
  and the operator sees what is missing. A serial of 0 or less is not a
  number the program sends, and is left out too. *)
function SweepstakesSentDisplayText(const aSerial: integer;
                                    const aPrec, aCall, aCheck, aSection: string): string;

(* Whether the sent-exchange label shows: only when there is a text. A contest
  whose sent exchange cannot be stated simply answers '', and the label
  hides rather than show an empty box. *)
function SentExchangeShown(const aText: string): boolean;

(* THE REPORT AS IT GOES OUT ON CW -- NY4I, 2026-12-22: "in a CW contest, we
  simply never send 599. We always send 5NN." The log and the exports keep
  599; only the line on the screen changes.

  aShown is the squeezed sent line; aProbe is the same line built with a
  different report. The word that differs between them, and reads
  aLoggedReport, is the report: it becomes aOnAirReport. Every other word is
  kept, so a serial that happens to equal the report ('599 TOM' at QSO 599
  in a serial-first exchange) is never touched. Lines with a different word
  count are not compared and come back unchanged. *)
function OnAirCWReportText(const aShown, aProbe: string;
                           const aLoggedReport, aOnAirReport: string): string;

implementation

uses
   SysUtils,
   (* CollapseWhitespace -- the squeeze the log's exchange_sent column
      already uses (uExchangeBuilder). One rule, not a second copy. A leaf:
      VC, SysUtils and StrUtils only. *)
   uCanonicalExchange;

type
   TWordList = array of string;

function SqueezedExchangeText(const aText: string): string;
begin
   Result := CollapseWhitespace(aText);
end;

function SweepstakesSentDisplayText(const aSerial: integer;
                                    const aPrec, aCall, aCheck, aSection: string): string;
var
   line: string;
begin
   line := '';
   if aSerial > 0 then
      begin
      line := '#' + IntToStr(aSerial);
      end;
   line := line + ' ' + aPrec + ' ' + aCall + ' ' + aCheck + ' ' + aSection;
   Result := SqueezedExchangeText(line);
end;

function SentExchangeShown(const aText: string): boolean;
begin
   Result := SqueezedExchangeText(aText) <> '';
end;

(* The words of a squeezed line: single blanks between, none at the ends. *)
function LineWords(const aLine: string): TWordList;
var
   rest: string;
   gap: integer;
begin
   Result := nil;
   rest := aLine;
   while rest <> '' do
      begin
      gap := Pos(' ', rest);
      if gap = 0 then
         begin
         gap := Length(rest) + 1;
         end;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(rest, 1, gap - 1);
      Delete(rest, 1, gap);
      end;
end;

function OnAirCWReportText(const aShown, aProbe: string;
                           const aLoggedReport, aOnAirReport: string): string;
var
   shownWords: TWordList;
   probeWords: TWordList;
   i: integer;
begin
   Result := aShown;
   shownWords := LineWords(aShown);
   probeWords := LineWords(aProbe);
   if Length(shownWords) <> Length(probeWords) then
      begin
      Exit;
      end;
   Result := '';
   for i := 0 to High(shownWords) do
      begin
      if (shownWords[i] <> probeWords[i]) and (shownWords[i] = aLoggedReport) then
         begin
         shownWords[i] := aOnAirReport;
         end;
      if i > 0 then
         begin
         Result := Result + ' ';
         end;
      Result := Result + shownWords[i];
      end;
end;

end.
