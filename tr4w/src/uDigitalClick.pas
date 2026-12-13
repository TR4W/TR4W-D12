(*
 Copyright Thomas M. Schaefer, NY4I (c) 2026.

 This file is part of TR4W  (SRC)

 TR4W is free software: you can redistribute it and/or
 modify it under the terms of the GNU General Public License as
 published by the Free Software Foundation, either version 2 of the
 License, or (at your option) any later version.

 TR4W is distributed in the hope that it will be useful, but WITHOUT
 ANY WARRANTY; without even the implied warranty of MERCHANTABILITY
 or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU General
     Public License for more details.

 You should have received a copy of the GNU General
     Public License along with TR4W in  GPL_License.TXT.
If not, see <http://www.gnu.org/licenses/>.
 *)
(* A CLICK ON A WORD IN THE DIGITAL WINDOW (issue 460, stage 3).

  The DECISION is uDigitalText.DigitalClickAction (NY4I's rules: a call into
  an empty call window; a plain click on a call replaces the call there; the
  extend modifier, and any non-call word, appends to the exchange; a space
  does nothing).  This unit carries that decision out, through the routines
  every other path already uses:

    a call      MainUnit.PutCallToCallWindow -- which refuses MY call, logs,
                and defers its field write when called off the main thread;
    a word      uMainForm.SetEntryText(TR4WExchangeEdit, ...), the write the
                WSJT-X exchange path makes; the edit's own change handler
                (ExchangeWindowChange) updates ExchangeWindowString, and Enter
                parses it with ProcessExchange as if it had been typed.

  CALLS ARE DETECTED CASE-INSENSITIVELY and the token keeps the text as it was
  received, so DigitalCallForCallWindow upper-cases it here, BEFORE
  PutCallToCallWindow compares it with MY call.  A call longer than the call
  window's CallString holds is REFUSED rather than cut (a CallString
  assignment truncates silently).

  THE EXCHANGE FIELD MAY HOLD ' ' AS A KEYING STATE (search and pounce reads
  a single space as "the exchange has been offered", lcl-ui notes, issue 296).
  DigitalExchangeWithWord treats a field that is blank after trimming as empty
  and otherwise joins with one space.  Writing the word therefore ends that
  state, exactly as typing into the field would.

  A PLAIN CLICK ON A WORD OF THE CONTEST'S RECEIVED EXCHANGE (a run the
  Digital window highlights, issue 460) takes the whole run, joined by single
  spaces, in one SetEntryText: DigitalClickTakesRun decides.

  The three pure functions are unit tested (uTestDigitalClick);
  ApplyDigitalClick is the thin glue and is main thread only (the Digital
  window calls it from a mouse event). *)
unit uDigitalClick;

{$I tr4w.inc}

interface

uses
   uDigitalText;

(* The text a call token puts in the call window: aTokenText upper-cased and
  trimmed.  False (and aCall '') for an empty text or one longer than the
  call window's CallString. *)
function DigitalCallForCallWindow(const aTokenText: AnsiString;
                                  out aCall: AnsiString): boolean;

(* The exchange field's text after aWord is appended to aCurrent: aWord alone
  when aCurrent is blank after trimming (the ' ' keying state included),
  otherwise aCurrent with its trailing blanks removed, one space and aWord.
  An empty aWord leaves aCurrent as it is. *)
function DigitalExchangeWithWord(const aCurrent, aWord: string): string;

(* DOES A CLICK ON aToken TAKE THE WHOLE EXCHANGE RUN aRunText (issue 460)?
  Only a plain click on a plain word that lies in a run (aRunText is the
  run's words, uDigitalText.DigitalRunText; '' when it lies in none).  A call
  click is unchanged, and the extend modifier keeps its meaning: it takes the
  one word, so the operator can still pick a single word out of a run. *)
function DigitalClickTakesRun(const aToken: TDigitalToken;
                              const aRunText: AnsiString;
                              aExtend: boolean): boolean;

(* Carry out a click on aToken.  aExtend is the operator's extend modifier
  (Ctrl).  aRunText is the exchange run aToken lies in, '' for none; when
  DigitalClickTakesRun, the run goes into the exchange field in one write,
  by the same append rule as a word.  Returns what was decided; dcaNone when
  nothing was written (a space, a nil token, a call refused by
  DigitalCallForCallWindow). *)
function ApplyDigitalClick(const aToken: TDigitalToken;
                           aExtend: boolean;
                           const aRunText: AnsiString): TDigitalClickAction;

implementation

uses
   SysUtils,
   VC,          (* CallString, CallstringLength *)
   MainUnit,    (* PutCallToCallWindow, logger *)
   uMainForm;   (* TR4WCallEdit, TR4WExchangeEdit, EntryText, SetEntryText *)

function DigitalCallForCallWindow(const aTokenText: AnsiString;
                                  out aCall: AnsiString): boolean;
var
   call: AnsiString;
begin
   aCall := '';
   call := AnsiString(UpperCase(Trim(string(aTokenText))));
   if (call = '') or (Length(call) > CallstringLength) then
      begin
      Result := False;
      Exit;
      end;
   aCall := call;
   Result := True;
end;

function DigitalExchangeWithWord(const aCurrent, aWord: string): string;
begin
   if aWord = '' then
      begin
      Result := aCurrent;
      Exit;
      end;
   if Trim(aCurrent) = '' then
      begin
      Result := aWord;
      end
   else
      begin
      Result := TrimRight(aCurrent) + ' ' + aWord;
      end;
end;

function DigitalClickTakesRun(const aToken: TDigitalToken;
                              const aRunText: AnsiString;
                              aExtend: boolean): boolean;
begin
   Result := (aToken <> nil)          and
             (aToken.Kind = dtkWord)  and
             (aRunText <> '')         and
             (not aExtend);
end;

function ApplyDigitalClick(const aToken: TDigitalToken;
                           aExtend: boolean;
                           const aRunText: AnsiString): TDigitalClickAction;
var
   call: AnsiString;
   callWindowEmpty: boolean;
   taken: AnsiString;
begin
   Result := dcaNone;
   if aToken = nil then
      begin
      Exit;
      end;

   callWindowEmpty := Trim(EntryText(TR4WCallEdit)) = '';
   Result := DigitalClickAction(aToken, callWindowEmpty, aExtend);
   case Result of
      dcaSetCall, dcaReplaceCall:
         begin
         if not DigitalCallForCallWindow(aToken.Text, call) then
            begin
            logger.debug('[uDigitalClick] %s is not put in the call window (empty or too long)',
                         [string(aToken.Text)]);
            Result := dcaNone;
            Exit;
            end;
         PutCallToCallWindow(CallString(call));
         end;
      dcaAppendExchange:
         begin
         taken := aToken.Text;
         if DigitalClickTakesRun(aToken, aRunText, aExtend) then
            begin
            taken := aRunText;
            end;
         SetEntryText(TR4WExchangeEdit,
                      DigitalExchangeWithWord(EntryText(TR4WExchangeEdit),
                                              string(taken)));
         SetEntrySel(TR4WExchangeEdit, Length(EntryText(TR4WExchangeEdit)), 0);
         end;
      dcaNone:
         begin
         end;
   end;
end;

end.
