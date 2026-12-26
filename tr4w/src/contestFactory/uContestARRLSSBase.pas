(*
 Copyright Thomas M. Schaefer, NY4I (c) 2026.

 This file is part of TR4W  (SRC)

 TR4W is free software: you can redistribute it and/or
 modify it under the terms of the GNU General Public License as
 published by the Free Software Foundation, either version 2 of the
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

(* ARRL SWEEPSTAKES -- what CW and Phone share.

  TWO POINTS A QSO, EITHER MODE. Sweepstakes puts all of its difficulty in the
  exchange -- serial, precedence, check, section, in one string -- and none of
  it in the scoring.

  A BASE FOR TWO NUMBERS LOOKS LIKE CEREMONY AND IS NOT. TR4QT has ARRLSSBase
  for the same pair, and the reason shows the moment anything beyond scoring
  moves in: the exchange parser, the section list, the "you may work a station
  once per contest regardless of band" rule. Those belong to Sweepstakes, not to
  the CW running of it, and they will land here. Writing the two points twice
  in two unrelated classes would leave nowhere for them to go.

  ON TContestBase SINCE M3 (2026-10-01). It descended from TContestFixedPoints,
  a mechanism base that retired then (CONTEST_OWNERSHIP_DESIGN.md 1.5): the
  rule is stated here, as the family's, with FixedModePoints as the helper.
  The legacy arm is TwoPointsPerQSO -- 2 on every mode, digital included. *)
unit uContestARRLSSBase;

{$I tr4w.inc}

interface

uses
   VC, uContestBase,
   (* TCallHistoryFields, chfExch1, chfSect, chfCK -- CallHistoryFields. *)
   uCallHistory;

type
   TContestARRLSSBase = class(TContestBase)
   protected
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;

      (* THE FLAG SET IS THE FAMILY'S RULE -- both modes run under one set
         of rules, so it is stated once, here (M10 S5). See
         TContestBase.GetFlags. *)
      function GetFlags: TContestFlags; override;

   public
      function GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                       const aQso: ContestExchange;
                                       const aCtx: TCabrilloQSOContext): string; override;
      function GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                           const aQso: ContestExchange;
                                           const aCtx: TCabrilloQSOContext): string; override;
      function GetADIFSentExchange(const aMy: TMyStationExchange;
                                   const aQso: ContestExchange): string; override;
      (* WHAT WE SEND, IN ORDER -- see TSentExchange. *)
      procedure DescribeSentExchange(aSent: TSentExchange); override;

      (* THE SWEEPSTAKES EXCHANGE AS IT GOES ON THE AIR -- issue 355:
         number, precedence, call, check, section ('#123 U K1ABC 99 CT').
         The exported string above has no call (Cabrillo carries it in its
         own column), so the display states the on-air order itself, from
         the SAME inputs the export reads: aQso.NumberSent and aMy's
         precedence, check and section. *)
      function SentExchangeDisplayText(const aMyCall: string;
                                       const aMy: TMyStationExchange;
                                       const aQso: ContestExchange): string; override;
      function EmitADIFContestFields(const aQso: ContestExchange): string; override;
      (* SRX_STRING IS WRITTEN FROM THE FIELDS, so '43M 31 CT' as typed is
         written '43 M 31 CT' -- see the body. *)
      function FormatADIFReceivedExchange(const aQso: ContestExchange;
                                          aExchangeCarriesRST: boolean): string; override;
      procedure ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                const aSession: TADIFImportSession;
                                var aExch: ContestExchange); override;

      (* AN EXCHANGE WITH NO PRECEDENCE IS REFUSED, AND SAYS SO -- M5b.

         NY4I, 2026-10-02 (design 7.10, Q19): "A sweepstakes entry should
         not have been logged without a precedence." The shape parser
         already refused such an exchange -- it accepts only when serial,
         precedence, check and section are all present -- but SILENTLY, so
         the operator saw a QSO that did not log and no reason. The
         precedence now names itself, the way an improper section does. *)
      function ParseReceivedExchange(const aText: string;
                                     const aSession: TReceivedExchangeSession;
                                     var aExch: ContestExchange;
                                     out aErrorMessage: string): boolean; override;

      (* AN EXCHANGE WORD THE CALL CORRECTION WOULD TAKE -- see
         TContestBase.RefusesCallFromExchangeWord. *)
      function RefusesCallFromExchangeWord(const aWord: string;
                                           aIsDomesticQTH: TDomesticQTHTest;
                                           out aMessage: string): boolean; override;
   public
      (* SET-UP -- see TContestBase.DescribeSession. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
   public
      (* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's, moved here at
         M9a. See TContestBase.DescribeNewContestPrompts. *)
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
   public
      (* THE DOMESTIC FILE -- see TContestBase.UsesDomesticFile (M11 S6). *)
      function UsesDomesticFile: boolean; override;

      (* MY SECTION IS SENT -- see TContestBase.SendsSectionNotState. *)
      function SendsSectionNotState: boolean; override;

      (* SELF-SPOTTING, issue 188 -- see TContestBase.AllowsSelfSpotting. *)
      function AllowsSelfSpotting: boolean; override;
      function SelfSpotMinimumMinutes: integer; override;

      (* THE NEED-MULTIPLIER HINT IS THE SECTION, AND ONLY THE SECTION --
         see TContestBase.DomesticMultiplierHint. The text it is handed is
         the exchange the log remembers for a call, which for Sweepstakes is
         the precedence, the section and the check ('A WCF 92',
         RememberedExchange) -- the right text to prefill when the station is
         worked again, and the wrong one to name a multiplier: the base
         answered it whole, so the "Mult needs for" header read '18 UT' (the
         text then) after every logged QSO (NY4I bench, 2026-11-04).
         The section is the multiplier; the check never is. *)
      function DomesticMultiplierHint(const aText: Str14): string; override;

      (* PRECEDENCE, SECTION, CHECK -- NY4I, 2026-12-22 (issue 518): the
         exchange a known station is offered is 'A WCF 92', with the cursor
         right before the A, so that typing 28 gives '28A WCF 92'. The check
         always has two digits. 'WCF 92' with no precedence known. *)
      function RememberedExchange(const aQso: ContestExchange;
                                  out aText: string): boolean; override;
      function PrefillJoinsTypedText(const aPrefill: string): boolean; override;

      (* THE CALL HISTORY FILE GIVES THE SAME TEXT -- NY4I, 2026-11-07 for the
         check and the section, 2026-12-22 for the precedence, which both
         published layouts carry in Exch1. In the order of RememberedExchange,
         so the prefill, the hint and the parse read a history entry exactly
         as they read a logged one. The file's State column is not the section
         and is not asked. See TContestBase.CallHistoryFields. *)
      function CallHistoryFields: TCallHistoryFields; override;

      (* THE SITE'S FILE FOR THIS RUNNING: supercheckhistory.com names it by the
         Cabrillo contest name -- ARRL-SS-CW, ARRL-SS-SSB. Derived, not typed
         twice, so the two cannot drift. See TContestBase.CallHistorySiteName. *)
      function CallHistorySiteName: string; override;
   protected
      (* THE SPONSOR'S LOG PORTAL -- see TContestBase.SubmitsLogToARRL. *)
      function GetSubmitsLogToARRL: boolean; override;
   public
      (* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns. *)
      function LogColumns: TLogColumnSet; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
   end;

implementation

uses
   uCabrilloExchange,
   SysUtils, uContestFixedPoints,
   (* EmitADIFField -- the tag spellings are ADIF's. *)
   uADIF,
   (* ScanSweepstakesExchange -- the engine's own reading of the words. *)
   uExchangeTokens,
   uAppStrings,
   uTR4WStrings;

(* THE ENGINE'S PARSE FIRST, then the refusal's reason.

   ONLY WHEN THE PARSE REFUSED -- under Sweepstakes' shape, the one that
   carries a precedence and the only one either running parses. The
   precedence is looked for with uExchangeTokens.ScanSweepstakesExchange --
   the same word reading the shape parser applies -- so this says "no
   precedence" exactly when the parser found none. Then, in order: a
   mal-sent check, no check, no section (issue #174, 2026-11-04), no serial,
   and -- all four being there -- a section the file does not hold (issue 509).
   So every refusal has its reason.

   ONE REFUSAL COMES FIRST, WHATEVER THE PARSE SAID: an ambiguous serial
   (2026-11-04, below). *)
function TContestARRLSSBase.ParseReceivedExchange(const aText: string;
                                                  const aSession: TReceivedExchangeSession;
                                                  var aExch: ContestExchange;
                                                  out aErrorMessage: string): boolean;
var
   fields: TSweepstakesFields;
   firstNumber, secondNumber: string;
   precedence: AnsiChar;
begin
   Result := inherited ParseReceivedExchange(aText, aSession, aExch, aErrorMessage);

   (* AN AMBIGUOUS SERIAL IS REFUSED EVEN WHEN THE PARSE TOOK IT -- NY4I,
      2026-11-04 (#174 follow-up). '43 M W1AW 31 CT' parses (by position:
      serial 43, check 31) and must not: "in our free-form parsing, you
      cannot tell". The rule is uExchangeTokens.SweepstakesSerialIsAmbiguous.

      AFTER the parse, not instead of it, on purpose: aExch is filled exactly
      as before, so a caller that logs without asking the result
      (ParametersOkay under QSL MODE = QSL AND LOG) records what it always
      did. Only the answer changes. *)
   if SweepstakesSerialIsAmbiguous(aText, firstNumber, secondNumber, precedence) then
      begin
      Result := False;
      aErrorMessage := UnicodeFormat(SExchangeAmbiguousSerial,
                                     [firstNumber + string(precedence),
                                      secondNumber + string(precedence)]);
      Exit;
      end;

   if Result then
      begin
      Exit;
      end;

   (* NO SHAPE TEST -- BOTH SWEEPSTAKES SESSIONS ALWAYS PARSE
      QSONumberPrecedenceCheckDomesticQTHExchange, the trait of each, and no
      DescribeSession states another, so the test that stood here was always
      true. Deleted at M11 S2 (plan F11). *)

   ScanSweepstakesExchange(aText, fields);
   if fields.Prec = Chr(0) then
      begin
      aErrorMessage := SExchangeNoPrecedence;
      end
   else if fields.BadCheck <> '' then
      begin
      (* A MAL-SENT CHECK SAYS SO (NY4I, 2026-11-04: "check will always be
         two digits"). Only when no two-digit check was found: the engine
         refuses for the check exactly then. *)
      aErrorMessage := UnicodeFormat(SExchangeCheckNotTwoDigits, [string(fields.BadCheck)]);
      end
   else if fields.Check = '' then
      begin
      (* NO CHECK AT ALL -- 'A99CT', '123 A CT' (issue #174, 2026-11-04
         bench: refused with no message). *)
      aErrorMessage := SExchangeNoCheck;
      end
   else if fields.Section = '' then
      begin
      (* NO SECTION -- 'A99 32'. A section that is present but unknown is
         not empty here: the last branch. *)
      aErrorMessage := SExchangeNoSection;
      end
   else if fields.Number = '' then
      begin
      aErrorMessage := SExchangeNoSerial;
      end
   else if Assigned(aSession.RefuseDomesticQTH) then
      begin
      (* ALL FOUR FIELDS ARE THERE, so the parse refused for the section: the
         engine's parser asks nothing else of a whole exchange. The refusal is
         the engine's own, in Field Day's words, and it writes the message, so
         aErrorMessage stays empty. *)
      aSession.RefuseDomesticQTH(TC_INVALIDARRLSECTION, string(fields.Section), aText);
      if Assigned(aSession.MarkRefusedWord) then
         begin
         aSession.MarkRefusedWord(string(fields.Section));
         end;
      end;
end;

(* A99CT IS AN EXCHANGE WORD AND MAY BE A CALL -- ask, do not choose (NY4I,
   2026-11-04: "if ambiguous since a99ct is an edge case, we can ask"). Only
   the shape precedence-digits-letters, and only when the letters ARE a
   section of this contest's file: 'A9XYZ' has the shape and stays a call. *)
function TContestARRLSSBase.RefusesCallFromExchangeWord(const aWord: string;
                                                        aIsDomesticQTH: TDomesticQTHTest;
                                                        out aMessage: string): boolean;
var
   section, spelling: string;
begin
   aMessage := '';
   Result := SweepstakesWordReadsAsExchange(aWord, section, spelling) and
             Assigned(aIsDomesticQTH) and
             aIsDomesticQTH(section);
   if Result then
      begin
      aMessage := UnicodeFormat(SExchangeCallOrExchange, [aWord, spelling]);
      end;
end;

procedure TContestARRLSSBase.CalculateQSOPoints(var aQso: ContestExchange);
begin
   aQso.QSOPoints := FixedModePoints(aQso.Mode, 2, 2, 2);
end;

function TContestARRLSSBase.GetFlags: TContestFlags;
begin
   Result := [];
end;

(* THE SWEEPSTAKES EXCHANGE: SERIAL, PRECEDENCE, CHECK, SECTION.

   FOUR FIELDS AND NONE OF THEM RST -- Sweepstakes is the contest that does not
   send a signal report at all, which is why aCtx.RSTSent and aCtx.RSTReceived are
   accepted and deliberately unused here. The base passes them to every contest;
   this one has nowhere to put them.

   `%.2u` ON THE RECEIVED CHECK IS LOAD-BEARING. A check is the last two digits
   of the year first licensed, so 1959 sends "59" and 2007 sends "07" -- and
   `%u` would print that as "7". The sent side is a string and carries its own
   zero.

   nrReceived = -1 BECOMES 0, reproduced from the legacy arm. -1 is the
   "no serial" sentinel and `%-4d` would print it as "-1", four columns of
   nonsense in a field a scorer parses as a number.

   THE SHARED ARM IS GONE (M4, 2026-10-01; inventory D4). Only Sweepstakes
   runs QSONumberPrecedenceCheckDomesticQTHExchange, and it formats its own;
   QSONumberAndNameExchange, which an older note here said fell into that arm,
   has helpers of its own in both exporters. *)
function TContestARRLSSBase.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                    const aQso: ContestExchange;
                                                    const aCtx: TCabrilloQSOContext): string;
begin
   Result := Format('%-4d %s %s %-3s ',
                    [aQso.NumberSent, aMy.MyPrec, aMy.MyCheck, aMy.MySection]);
end;

(* THE RECEIVED PRECEDENCE COLUMN -- AND NEVER A NUL. Defect #4 of the M0
   matrix (design 8.2a), FIXED AT M4, 2026-10-01.

   The precedence is one AnsiChar, and a QSO that has none holds #0 there --
   the parser never filled it. string(#0) is not an empty string, it is a
   one-character string holding a NUL, and the Cabrillo line carried that
   byte straight into a file a robot scorer reads. A NUL in a text file is
   at best a stray character and at worst the end of the line, depending on
   the reader.

   WHAT TO WRITE INSTEAD IS A BLANK, ONE COLUMN WIDE. The Cabrillo
   Sweepstakes template has no "absent" spelling for a precedence -- a log
   without one is a broken QSO, not a different format -- so this writes the
   least that is still a well-formed line: the column stays one character
   wide, and every later column lands where it would have. Whether a QSO
   with no precedence should be exported at all, or marked X-QSO, is a
   sponsor question recorded for NY4I (design 8.2e); it is not answered by
   inventing a letter. *)
function PrecedenceColumn(aPrecedence: AnsiChar): string;
begin
   if aPrecedence = #0 then
      begin
      Result := ' ';
      end
   else
      begin
      Result := string(aPrecedence);
      end;
end;

function TContestARRLSSBase.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                        const aQso: ContestExchange;
                                                        const aCtx: TCabrilloQSOContext): string;
begin
   (* THE SECTION COMES FROM aCtx.HisQTH, which is what the exporter resolved for
      this QSO -- the legacy arm formats csQTHString here, not rx.QTHString. *)
   if aQso.NumberReceived = -1 then
      begin
      Result := Format('%-4d %s %.2u %-3s',
                       [0, PrecedenceColumn(aQso.Precedence), aQso.Check, aCtx.HisQTH]);
      end
   else
      begin
      Result := Format('%-4d %s %.2u %-3s',
                       [aQso.NumberReceived, PrecedenceColumn(aQso.Precedence), aQso.Check,
                        aCtx.HisQTH]);
      end;
end;

function TContestARRLSSBase.GetADIFSentExchange(const aMy: TMyStationExchange;
                                                const aQso: ContestExchange): string;
begin
   Result := Format('%-4d %s %s %-3s ',
                    [aQso.NumberSent, aMy.MyPrec, aMy.MyCheck, aMy.MySection]);
end;

procedure TContestARRLSSBase.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.Serial;
   aSent.Precedence;
   aSent.Call;
   aSent.Check;
   aSent.Section;
end;

(* THE RECEIVED EXCHANGE IN THE SPONSOR'S ORDER: SERIAL, PRECEDENCE, CHECK,
   SECTION -- NY4I, 2026-11-27: "Sweepstakes add the space in ADIF". The
   parser needs a precedence joined to its serial when two numbers could each
   be the serial ('43M 31 CT'), and takes the words in any order, so the text
   as typed is not the exchange as it was sent.

   A record missing a serial, a precedence or a section keeps what the base
   writes: the typed text is then the only complete record of it. So does a
   record with NO typed text (an imported one): it gains no SRX_STRING. *)
function TContestARRLSSBase.FormatADIFReceivedExchange(const aQso: ContestExchange;
                                                       aExchangeCarriesRST: boolean): string;
begin
   if (aQso.ExchString <> '')    and
      (aQso.NumberReceived > 0) and
      (aQso.Precedence <> #0)   and
      (aQso.QTHString <> '')    then
      begin
      Result := UnicodeFormat('%d %s %.2d %s',
                              [aQso.NumberReceived, string(aQso.Precedence), aQso.Check,
                               string(aQso.QTHString)]);
      end
   else
      begin
      Result := inherited FormatADIFReceivedExchange(aQso, aExchangeCarriesRST);
      end;
end;

function TContestARRLSSBase.SentExchangeDisplayText(const aMyCall: string;
                                                    const aMy: TMyStationExchange;
                                                    const aQso: ContestExchange): string;
begin
   (* '#123', so the number cannot be read as the check. *)
   Result := inherited SentExchangeDisplayText(aMyCall, aMy, aQso);
   if aQso.NumberSent > 0 then
      begin
      Result := '#' + Result;
      end;
end;

(* THE WORKED STATION'S SECTION GOES TO ADIF ARRL_SECT -- M4, 2026-10-01,
   the Sweepstakes arm of postunit's EmitContestSpecificTailForExport, moved
   here. A DX station's 'DX' is not a section and writes nothing, as the arm
   had it. *)
function TContestARRLSSBase.EmitADIFContestFields(const aQso: ContestExchange): string;
begin
   Result := '';
   if aQso.QTHString <> 'DX' then
      begin
      (* Only a section ADIF's enumeration has (ADIFSectionOf). *)
      Result := EmitADIFField('ARRL_SECT', ADIFSectionOf(aQso));
      end;
end;

(* THE SECTION, FROM ARRL_SECT -- BUT AN ABSENT TAG IS NOT AN EMPTY SECTION.
   D7 writes ARRL_SECT for Sweepstakes and does not write it for Winter Field
   Day -- that log carries the section in <QTH> alone. Assigning it
   unconditionally ERASED a section the generic import had already read
   correctly, on 1310 of the 1316 QSOs in the corpus's winter_fd set. So
   ARRL_SECT wins when it is present, because it is the unambiguous field;
   otherwise whatever <QTH> supplied stands, and the domestic multiplier is
   taken from it.

   THE SECTION IS RESOLVED, NOT COPIED (issue 265, 2026-11-10): D7 wrote
   <ARRL_SECT:2>EM for a typed EM, and copying it made a multiplier 'EM'
   beside 'EMA'. ImportDomesticQTH stores what typed entry stores --
   DomesticQTH and DomMultQTH the file's section, QTHString as written. *)
procedure TContestARRLSSBase.ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                             const aSession: TADIFImportSession;
                                             var aExch: ContestExchange);
begin
   if aTemps.ARRL_Sect <> '' then
      begin
      aExch.QTHString := ShortString(aTemps.ARRL_Sect);
      ImportDomesticQTH(aSession, aTemps.ARRL_Sect, aExch);
      end
   else if aExch.QTHString <> '' then
      begin
      ImportDomesticQTH(aSession, string(aExch.QTHString), aExch);
      end;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7a, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation.
   The arm named ARRLSSCW, ARRLSSSSB, one contest in two
   modes, so the family base holds it once. *)
procedure TContestARRLSSBase.DescribeSession(const aStation: TStationContext;
                                             aSession: TSessionDefaults);
begin
   aSession.AddDomesticCountries(DomesticCountriesARRLSections);

   (* The serial is typed in front of the prefill -- RememberedExchange. *)
   aSession.InitialExchangeCursorAtStart := True;

   aSession.CQExchangeCW := '_# ' + aStation.MyPrec + '  ' + aStation.MyCall
                            + '  ' + aStation.MyCheck + ' ' + aStation.MySection;
   aSession.SPExchangeCW := 'NR # ' + aStation.MyPrec + ' ' + aStation.MyCall
                            + ' ' + aStation.MyCheck + ' ' + aStation.MySection;
   aSession.RepeatSPExchangeCW := aSession.SPExchangeCW;
   aSession.QSLCW := '73 ' + aStation.MyCall + ' SS>';
   aSession.QSOBeforeCW := 'SRI QSO ' + aStation.MyCall + ' SS';
   aSession.QuickQSLCW1 := 'TU>';
   aSession.CallOkNowCW := '} R';

   aSession.SetCQMemory(CW, smkF1, 'SS ' + aStation.MyCall + ' SS>');
   aSession.SetCQMemory(CW, smkF2, 'CQ^SS ' + aStation.MyCall + ' ' + aStation.MyCall + ' SS>');
   aSession.SetCQMemory(CW, smkF3, 'CQ^SS CQ^SS ' + aStation.MyCall + ' ' + aStation.MyCall + ' SS>');
   aSession.SetCQMemory(CW, smkF7, '  CQ^SS ' + aStation.MyCall + ' SS');
   aSession.SetCQMemory(CW, smkF8, '  CQ^SS CQ^SS ' + aStation.MyCall + ' ' + aStation.MyCall + ' SS');

   (* The arm set Alt-F1 to 'CQ^SS \ SS' first and overwrote it with this. *)
   aSession.SetCQMemory(CW, smkAltF1, 'SS ' + aStation.MyCall + ' SS');
   aSession.SetCQMemory(CW, smkAltF2, 'CQ^SS cq^ss ' + aStation.MyCall + ' ' + aStation.MyCall + ' SS');
   aSession.SetCQMemory(CW, smkAltF3, 'CQ^SS cq^ss ' + aStation.MyCall + ' ' + aStation.MyCall + ' SS');

   aSession.SetExchangeMemory(CW, smkF3, 'NR #');
   aSession.SetExchangeMemory(CW, smkF4, aStation.MyPrec);
   aSession.SetExchangeMemory(CW, smkF5, aStation.MyCheck);
   aSession.SetExchangeMemory(CW, smkF6, aStation.MySection);
   aSession.SetExchangeMemory(CW, smkF7, '  CQ^SS ' + aStation.MyCall + ' SS');
   aSession.SetExchangeMemory(CW, smkF8, '  CQ^SS CQ^SS ' + aStation.MyCall + ' SS');

   aSession.SetExchangeMemory(CW, smkAltF3, 'NR?');
   aSession.SetExchangeMemory(CW, smkAltF4, 'PREC?');
   aSession.SetExchangeMemory(CW, smkAltF5, 'CK?');
   aSession.SetExchangeMemory(CW, smkAltF6, 'SEC?');
   (* The arm set Alt-F7 twice, to this value both times. *)
   aSession.SetExchangeMemory(CW, smkAltF7, ' CQ^SS CQ^SS ' + aStation.MyCall + ' ' + aStation.MyCall + ' SS');
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   ARRLSSCW and ARRLSSSSB ran the same arms; they are
   one family under one rule, so the prompts are the family's. *)
procedure TContestARRLSSBase.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.AskFieldWithComment(TC_ENTERYOURPRECEDENCECHECKSECTION, ncfMyPrec);
   aPrompts.AskField(ncfMyCheck);
   aPrompts.AskField(ncfMySection);
end;


(* SWEEPSTAKES LOOKS ITS SECTION UP IN ITS DOMESTIC FILE, in both modes -- M11
   S6 part 1b, 2026-10-14. Once, on the family base, as both runnings'
   traits said DomesticFile. See TContestBase.UsesDomesticFile. *)
function TContestARRLSSBase.UsesDomesticFile: boolean;
begin
   Result := True;
end;

function TContestARRLSSBase.SendsSectionNotState: boolean;
begin
   Result := True;
end;

(* SWEEPSTAKES, BOTH MODES, IS THE FIRST CONTEST TO ALLOW SELF-SPOTTING
  (NY4I's ruling on issue 188, 2026-11-19 -- the sponsor text alone does not
  decide it, and this comment says so rather than dress a ruling as a rule).

  WHAT THE SPONSOR TEXT SAYS (docs/ContestRules/ARRL/ARRL-SS-Rules.txt, the
  Definitions, "Spotting/QSO Finding Assistance"): "Generating spotting
  information for use by other stations is not considered to be spotting
  assistance." That is the only sentence about spotting someone else; it does
  not name self-spotting and it states NO INTERVAL. PROH.3 forbids arranging or
  soliciting contacts by NON-amateur means; a spot on a DX cluster is a
  non-radio channel, and the rules do not say whether it falls under PROH.3.
  The ten minutes is therefore NOT in the sponsor text: it is the established
  community minimum, the figure NY4I gave. Review the rules before lowering
  it. *)
function TContestARRLSSBase.AllowsSelfSpotting: boolean;
begin
   Result := True;
end;

function TContestARRLSSBase.SelfSpotMinimumMinutes: integer;
begin
   Result := 10;
end;

(* THE SECTION AS THE ENGINE'S OWN WORD READING FINDS IT -- ScanSweepstakesExchange,
   the scan the parse and the refusals use, so there is no second Sweepstakes
   word grammar here. A text with no section (a lone '18') hints nothing, as a
   DOK text with no letter does (WAG); ShowNeedsForCall shows no header for an
   empty hint. Like every hint, this reads the SHAPE and not the domestic file. *)
function TContestARRLSSBase.DomesticMultiplierHint(const aText: Str14): string;
var
   fields: TSweepstakesFields;
begin
   ScanSweepstakesExchange(string(aText), fields);
   Result := string(fields.Section);
end;

(* A QSO with no precedence, section or check (a record another program wrote,
   an entry logged unread) is remembered as nothing. *)
function TContestARRLSSBase.RememberedExchange(const aQso: ContestExchange;
                                               out aText: string): boolean;
begin
   Result := True;
   aText := '';
   if aQso.Precedence in SweepstakesPrecedences then
      begin
      aText := string(aQso.Precedence) + ' ';
      end;
   if aQso.QTHString <> '' then
      begin
      aText := aText + string(aQso.QTHString) + ' ';
      end;
   if (aText <> '') or (aQso.Check <> 0) then
      begin
      aText := aText + Format('%.2d', [aQso.Check]);
      end;
end;

(* Only a precedence takes the serial in front of it: '28' before 'WCF 92'
   must stay a word of its own. *)
function TContestARRLSSBase.PrefillJoinsTypedText(const aPrefill: string): boolean;
begin
   Result := (aPrefill <> '')                                       and
             (Pos(' ', aPrefill + ' ') = 2)                         and
             (AnsiChar(aPrefill[1]) in SweepstakesPrecedences);
end;

function TContestARRLSSBase.CallHistoryFields: TCallHistoryFields;
begin
   Result := CallHistoryFieldList([chfExch1, chfSect, chfCK]);
end;

function TContestARRLSSBase.CallHistorySiteName: string;
begin
   Result := CabrilloName;
end;

(* THE SPONSOR'S LOG PORTAL -- an ARRL contest, whose log goes to the
   ARRL's submission site (TContestBase.SubmitsLogToARRL, 2026-11-11). *)
function TContestARRLSSBase.GetSubmitsLogToARRL: boolean;
begin
   Result := True;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never a default): the serial, the precedence, the check and the
   section. Stated once for the family: both runnings show the same
   columns. The mode is each leaf's. *)
function TContestARRLSSBase.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColPrecedence, logColCheck, logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestARRLSSBase.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

end.
