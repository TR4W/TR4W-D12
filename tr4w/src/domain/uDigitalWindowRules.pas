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
(* THE DIGITAL WINDOW'S DECISIONS, PURE (issue 460, NY4I 2026-12-14).

  Everything the window decides that needs no control, no engine and no
  process lives here so a test can pin it: whether to ask "Enable Digital
  mode now?", what a free-form line becomes (or why it is refused), whether
  TR4W closes the program it launched, and the RX / TX button's state.  The
  window only asks and acts. *)
unit uDigitalWindowRules;

{$I tr4w.inc}

interface

(* THE ENABLE PROMPT.  Asked when the operator opens the window with DIGITAL
  MODE ENABLE off: a wav of RTTY played back showed nothing because the mode
  was never selected (logsubs2 picks Digital only when it is on; LogSend
  refuses to send when it is off).  Not asked when it is already on. *)
function DigitalEnablePromptNeeded(aDigitalModeEnabled: boolean): boolean;

type
   TDigitalFreeFormRefusal = (dfrNone, dfrModeOff, dfrNoEngine, dfrEmpty);

(* Why a free-form line cannot be sent, or dfrNone.  Mode first: the operator
  can fix that from the window's own prompt; then the engine; then the text. *)
function DigitalFreeFormRefusal(aDigitalModeEnabled, aEngineLinked: boolean;
                                const aTyped: string): TDigitalFreeFormRefusal;

(* THE FREE-FORM FRAME.  The text AS TYPED, with every control character
  (CR, LF, tab ...) turned into a blank and the ends trimmed, plus ONE
  trailing blank so a second line does not run into the first on the air.  No
  CR LF and no '^': the engines add what they need (fldigi appends its own ^r
  once in EndMessage, MMTTY nothing), and the F-key messages' leading CR LF
  belongs to the contest's macros, not to a line the operator typed.  Empty
  after trimming gives ''. *)
function DigitalFreeFormFrame(const aTyped: string): AnsiString;

(* LAUNCH OWNERSHIP.  TR4W closes the digital program only when TR4W started
  it.  A program found running (fldigi answering when the window opened) is
  the operator's and stays. *)
type
   TDigitalProgramOwner = (dpoNotStarted, dpoStartedByUs, dpoFoundRunning);

function DigitalShouldCloseProgram(aOwner: TDigitalProgramOwner): boolean;

(* The RX / TX button: a toggle.  The button shows the state the program is
  in; pressing it asks for the other one.  The engine's own report wins where
  it has one (aEngineReports), else the state is the last command sent. *)
type
   TDigitalTrxState = (dtsRx, dtsTx);

function DigitalTrxToggled(aState: TDigitalTrxState): TDigitalTrxState;

(* The state to show: aEngineIsTransmitting when aEngineReports, else
  aLastCommanded. *)
function DigitalTrxShown(aEngineReports, aEngineIsTransmitting: boolean;
                         aLastCommanded: TDigitalTrxState): TDigitalTrxState;

implementation

uses
   SysUtils;

function DigitalEnablePromptNeeded(aDigitalModeEnabled: boolean): boolean;
begin
   Result := not aDigitalModeEnabled;
end;

function DigitalFreeFormRefusal(aDigitalModeEnabled, aEngineLinked: boolean;
                                const aTyped: string): TDigitalFreeFormRefusal;
begin
   if not aDigitalModeEnabled then
      begin
      Result := dfrModeOff;
      end
   else if not aEngineLinked then
      begin
      Result := dfrNoEngine;
      end
   else if Length(DigitalFreeFormFrame(aTyped)) = 0 then
      begin
      Result := dfrEmpty;
      end
   else
      begin
      Result := dfrNone;
      end;
end;

function DigitalFreeFormFrame(const aTyped: string): AnsiString;
var
   i: integer;
   text: string;
begin
   text := aTyped;
   for i := 1 to Length(text) do
      begin
      if text[i] < ' ' then
         begin
         text[i] := ' ';
         end;
      end;

   text := Trim(text);
   if text = '' then
      begin
      Result := '';
      end
   else
      begin
      Result := AnsiString(text + ' ');
      end;
end;

function DigitalShouldCloseProgram(aOwner: TDigitalProgramOwner): boolean;
begin
   Result := aOwner = dpoStartedByUs;
end;

function DigitalTrxToggled(aState: TDigitalTrxState): TDigitalTrxState;
begin
   if aState = dtsRx then
      begin
      Result := dtsTx;
      end
   else
      begin
      Result := dtsRx;
      end;
end;

function DigitalTrxShown(aEngineReports, aEngineIsTransmitting: boolean;
                         aLastCommanded: TDigitalTrxState): TDigitalTrxState;
begin
   if not aEngineReports then
      begin
      Result := aLastCommanded;
      end
   else if aEngineIsTransmitting then
      begin
      Result := dtsTx;
      end
   else
      begin
      Result := dtsRx;
      end;
end;

end.
