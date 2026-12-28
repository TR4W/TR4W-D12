{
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
}
unit uCWKeyerCPU;
{$I tr4w.inc}

{
  CPU keyer adapter -- the software dit/dah engine toggling DTR/RTS/LPT
  (K1EAKeyer object in LOGK1EA, timing thread CWThreadProc).  THIN delegation;
  SendString is a verbatim move of LogCW.AddStringToBuffer's CPU arm including
  its quirks (docs/CW_Keyer_Factory_Plan.md):
  - Q8: still clears wkBusy when spawning the CW thread (4.90.5).
  - The Issue #997 TIME_CRITICAL priority call is preserved as-is.
  In the factory's end state this adapter ABSORBS the engine from LOGK1EA;
  today all state stays in the existing globals.
}

interface

uses
   VC, LogRadio, uCWKeyerBase;

type
   TCWKeyerCPU = class(TCWKeyer)
   public
      constructor Create;
      procedure SendString(const Msg: Str160; Tone: integer); override;
      procedure SendChar(ch: Char); override;
      function StillBeingSent: boolean; override;
      function DeleteLastChar: boolean; override;
      procedure Flush; override;
      (* SetSpeed: inherited no-op (2026-12-15). The CPU keyer reads
        Tree.CodeSpeed itself, each element (LOGK1EA.CWRunElementLength), so
        there is no copy to set -- and a speed set by CW SPEED SYNC, which
        calls no SetSpeed, is keyed on the next element, not the next message. *)
      // No tune: Settings.Cw.TuneWithDits is functionally dead -- out of scope.
      (* LogCW.KeyerOutputRadioPtr, as for CW-by-CAT and the WinKeyer (issue
        546): the inactive radio while the keyers are swapped, on that radio's
        own keyer port. nil when that radio cannot be keyed, because SendString
        then keys nothing. Until then this was the ACTIVE radio whatever the
        swap said, as in D7, so a message for the inactive radio keyed the
        active one. *)
      function KeyedRadio: RadioPtr; override;
      (* THE LINE THAT CARRIES CW for the radio being keyed -- the active one
        when no message is being sent -- 'DTR' or 'RTS', by
        LogRadio.CWKeyingLine, the rule DriveCWLine keys by -- or
        uAppStrings.SCWMethodNone when nothing is configured (no radio, no
        keyer port, no line set to CW). A port that will not open still names
        its line; CanKeyNow is what greys it. DTR/RTS are signal names, not
        translated. *)
      function MethodLabel: string; override;
      (* CPUKeyerCannotKeyReason = '', for the radio MethodLabel names. *)
      function CanKeyNow: boolean; override;
   end;

(* THE CPU KEYER'S METHOD LABEL FOR aRadio. Pure -- reads only the radio
  record; TCWKeyerCPU.MethodLabel is this for the radio it names. *)
function CPUKeyerMethodLabel(const aRadio: RadioPtr): string;

(* WHY THE CPU KEYER CANNOT KEY THIS RADIO, or '' when it can: an open keyer
  port with DTR or RTS set to CW. Pure -- reads only the radio record.
  LOGK1EA.DriveCWLine exits in silence on each of these, so this is what puts
  them into words. Log text, not operator text: no resourcestring. *)
function CPUKeyerCannotKeyReason(const aRadio: RadioPtr): string;

(* ONE WARN PER RADIO when CW goes to the CPU keyer and the reason above is not
  '', until LOGK1EA.InitializeKeyer clears CPUKeyerCannotKeyReported. MAIN
  THREAD ONLY, and never from the element timing path. *)
procedure WarnIfCPUKeyerCannotKey(const aRadio: RadioPtr);

(* WHY A MESSAGE FOR A RADIO THAT IS NOT ACTIVE IS REFUSED, or ''.
  CPUKeyerCannotKeyReason, and a keyer port that is there but closed (a CAT port
  it borrows, whose radio is not connected). *)
function CPUKeyerRefusalReason(const aRadio: RadioPtr): string;

implementation

uses
   uAppTimers,   (* StartAppTimer / StopAppTimer -- LCL TTimers, not SetTimer *)
   (* ThreadSetPriority is the RTL's, on every platform, and takes -15..+15
     where Win32 took its own constants. See the call in StartKeyerThread. *)
   Log4D,
   TF,         // tCreateThread
   MainUnit, uAppLogger,   // PTTOn, logger
   uConfigValues, // Config.PTTEnable and the paddle settings
   LogK1EA,    // CPUKeyer, CWThreadProc, CPUKeyerCannotKeyReported
   LogCW,      // KeyerOutputRadioPtr
   uKeyerState, // NoteKeyingMayHaveChanged
   uWinKey,    // wkBusy (Q8)
   uAppStrings, // SCWMethodNone -- the CW method cell's "nothing to key"
   uPortAddress; // pkSerial, EffectiveDeviceName -- the one port-name rule

function CPUKeyerCannotKeyReason(const aRadio: RadioPtr): string;
var
   portName: string;
begin
   Result := '';
   if aRadio = nil then
      begin
      Result := 'no radio is selected';
      Exit;
      end;

   if aRadio^.KeyerPortKind <> pkSerial then
      begin
      Result := 'no keyer port is configured (Radio settings: keyer output port, ' +
                'and the profile''s CW output)';
      Exit;
      end;

   portName := EffectiveDeviceName(aRadio^.tKeyerPortName, aRadio^.tKeyerPort);
   if aRadio^.tKeyerSerialPort = nil then
      begin
      Result := 'keyer port ' + portName + ' is configured but not open ' +
                '(see the [Keyer] line logged when the keyer was initialised)';
      Exit;
      end;

   if CWKeyingLine(aRadio^.tr4w_keyer_DTR_state, aRadio^.tr4w_keyer_rts_state) = cklNone then
      begin
      Result := 'keyer port ' + portName + ' is open but neither DTR nor RTS is set to CW';
      end;
end;

function CPUKeyerMethodLabel(const aRadio: RadioPtr): string;
begin
   (* THE CONFIGURED LINE IS NAMED EVEN WHEN THE PORT WILL NOT OPEN (NY4I,
     2026-12-17): the cell then shows it greyed, because CanKeyNow is still
     false. "none" is for nothing configured: no radio, no keyer port, or no
     line set to CW. *)
   if (aRadio = nil) or (aRadio^.KeyerPortKind <> pkSerial) then
      begin
      Result := SCWMethodNone;
      Exit;
      end;
   case CWKeyingLine(aRadio^.tr4w_keyer_DTR_state, aRadio^.tr4w_keyer_rts_state) of
      cklRTS:
         begin
         Result := 'RTS';
         end;
      cklDTR:
         begin
         Result := 'DTR';
         end;
   else
      begin
      (* No line is set to CW. *)
      Result := SCWMethodNone;
      end;
   end;
end;

function CPUKeyerRefusalReason(const aRadio: RadioPtr): string;
begin
   Result := CPUKeyerCannotKeyReason(aRadio);
   if (Result = '') and (not aRadio^.tKeyerSerialPort.IsOpen) then
      begin
      Result := 'keyer port ' +
                EffectiveDeviceName(aRadio^.tKeyerPortName, aRadio^.tKeyerPort) +
                ' is not open';
      end;
end;

(* THE RADIO THE CW METHOD CELL SPEAKS OF: the one a message is on while it is
  being sent, else the active one. *)
function CPUKeyerCellRadio: RadioPtr;
begin
   Result := ActiveRadioPtr;
   if (CPUKeyerRadio <> nil) and ThreadStarted(CWThreadID) then
      begin
      Result := CPUKeyerRadio;
      end;
end;

(* A WINKEYER THAT IS SET UP AND NOT CONNECTED IS NAMED, and CanKeyNow greys it,
  as a keyer port that will not open is (NY4I, 2026-12-24: "CW: none" gave no
  clue). The CPU keyer answers because it is what is left when the WinKeyer did
  not open. *)
function TCWKeyerCPU.MethodLabel: string;
begin
   Result := CPUKeyerMethodLabel(CPUKeyerCellRadio);
   if (Result = SCWMethodNone)          and
      WinKeySettings.wksWinKey2Enable   and
      wkKeysRadio(CPUKeyerCellRadio)    then
      begin
      Result := 'WK';
      if wkIsYCCC then
         begin
         Result := 'YCCC';
         end;
      end;
end;

function TCWKeyerCPU.CanKeyNow: boolean;
begin
   Result := CPUKeyerCannotKeyReason(CPUKeyerCellRadio) = '';
end;

procedure WarnIfCPUKeyerCannotKey(const aRadio: RadioPtr);
var
   slot: integer;
   reason: string;
begin
   if aRadio = @Radio2 then
      begin
      slot := 2;
      end
   else
      begin
      slot := 1;
      end;
   if CPUKeyerCannotKeyReported[slot] then
      begin
      Exit;
      end;

   reason := CPUKeyerCannotKeyReason(aRadio);
   if reason = '' then
      begin
      Exit;
      end;

   CPUKeyerCannotKeyReported[slot] := True;
   if aRadio = nil then
      begin
      logger.Warn('[Keyer] CPU keyer: CW will not key -- ' + reason);
      end
   else
      begin
      logger.Warn('[Keyer] CPU keyer: CW will not key ' + aRadio^.RadioName + ' -- ' + reason +
                  ' (' + KeyerLinesText(aRadio^.tr4w_keyer_DTR_state,
                                        aRadio^.tr4w_keyer_rts_state) + ')');
      end;
end;

function TCWKeyerCPU.KeyedRadio: RadioPtr;
begin
   Result := KeyerOutputRadioPtr;
   if (Result <> ActiveRadioPtr) and (CPUKeyerRefusalReason(Result) <> '') then
      begin
      Result := nil;
      end;
end;

constructor TCWKeyerCPU.Create;
begin
   inherited Create;
   FName := 'CPU keyer';
   FCapabilities := [ckDeleteLastChar];
end;

procedure TCWKeyerCPU.SendString(const Msg: Str160; Tone: integer);
var
   radio: RadioPtr;
   reason: string;
   slot: integer;
begin
   (* THE RADIO OF THIS TEXT (issue 546), asked once. The active one unless the
     message is for the inactive radio. *)
   radio := KeyerOutputRadioPtr;

   if radio <> ActiveRadioPtr then
      begin
      if Msg = '' then
         begin
         (* The sidetone toggle: the tone, and nothing is keyed for it. *)
         CPUKeyer.AddStringToCWBuffer(Msg, Tone);
         Exit;
         end;

      (* NOTHING IS KEYED ANYWHERE when that radio cannot be, and least of all
        the active one. *)
      reason := CPUKeyerRefusalReason(radio);
      if reason <> '' then
         begin
         WarnIfCPUKeyerCannotKey(radio);
         RefuseCWForRadio(radio, reason);
         Exit;
         end;
      end;

   (* SAID BEFORE ANYTHING IS QUEUED, once per radio per keyer initialisation:
     a CPU keyer with no line to drive used to run its thread and key nothing,
     in silence (a network K4 with its keyer port never applied, 2026-11-26).
     Not for '' -- the sidetone toggle sends one. *)
   if Msg <> '' then
      begin
      WarnIfCPUKeyerCannotKey(radio);

      (* WHICH PORT OBJECT KEYS THIS MESSAGE (issue #438): the radio's own CAT
        port (#427) or a separate keyer port. Here, on the main thread, and not
        on the CW thread: it asks each radio's factory object. The CW thread
        writes its own run summary when the run ends. *)
      if logger.IsTraceEnabled and (radio <> nil) then
         begin
         logger.Trace('[Keyer] CPU keyer message for %s keys on %s (%s)',
                      [string(radio^.RadioName),
                       KeyerPortObjectText(radio),
                       KeyerLinesText(radio^.tr4w_keyer_DTR_state,
                                      radio^.tr4w_keyer_rts_state)]);
         end;
      end;

   (* ONE MESSAGE, ONE RADIO. While the CW thread runs, text for the same radio
     joins the message being sent. Text for the other radio, or text that finds
     a message already told to end, waits for that thread to have gone, with its
     key and PTT down; if it will not go, nothing is sent. *)
   if ThreadStarted(CWThreadID) and
      ((CWRunSuperseded) or ((CPUKeyerRadio <> nil) and (CPUKeyerRadio <> radio))) then
      begin
      if not EndCPUKeyerRun('the next one is for ' + string(radio^.RadioName)) then
         begin
         RefuseCWForRadio(radio, 'the message before it is still being keyed');
         Exit;
         end;
      end;
   if not ThreadStarted(CWThreadID) then
      begin
      slot := 1;
      if radio = @Radio2 then
         begin
         slot := 2;
         end;
      HoldCPUKeyerRadio(slot);
      end;

   // Verbatim move of LogCW.AddStringToBuffer's CPU arm.
   if radio^.tPTTStatus = PTT_OFF then
      begin
      PTTOnFor(radio);
      end;
   CPUKeyer.AddStringToCWBuffer(Msg, Tone);

   if not ThreadStarted(CWThreadID) then
      begin
      wkBusy := False;            //  4.90.5 (Q8)
      logger.Info('Calling tCreateThread from TCWKeyerCPU.SendString');
      CWThreadHandle := tCreateThread(CWThreadProc, CWThreadID);
      logger.Info('Created CW thread with threadid of %u', [PtrUInt(CWThreadID)]);
      // Issue #997: priority set on the REAL handle; the old asm pushed a
      // stale EAX and never applied it.  The CW thread runs TIME_CRITICAL.
      (* ThreadSetPriority(h, 15), not SetThreadPriority(h,
        THREAD_PRIORITY_TIME_CRITICAL). The RTL's scale is -15..+15 and 15 is
        its top, which is what the Win32 backend maps to TIME_CRITICAL; the
        handle is a TThreadID from tCreateThread's BeginThread, which is what
        this function takes.

        OFF WINDOWS THIS IS ADVISORY. A pthread priority change usually needs
        a real-time scheduling policy and privileges, so it can fail silently
        -- and CW element timing is the thing that suffers. That is already
        recorded against the clock work (docs\PLATFORM_CLOCK_ABSTRACTION.md);
        the Windows behaviour is unchanged. *)
      ThreadSetPriority(CWThreadHandle, 15);
{$IF OZCR2008}
      if tMessagesExhangeEnable then
         begin
         (* SendMessageStatus is a plain procedure and this passed it as a
           Win32 TIMERPROC -- the same stack mismatch LOGWIND had. See
           uAppTimers. *)
         StartAppTimer(atNetCWStatus, 250, @SendMessageStatus);
         end;
{$IFEND}
      if radio <> ActiveRadioPtr then
         begin
         NoteKeyingMayHaveChanged;      (* the cell names this radio's line *)
         end;
      end;
end;

procedure TCWKeyerCPU.SendChar(ch: Char);
begin
   // Verbatim from MainUnit's autosend CPU arm: buffer the raw character --
   // no PTTOn, no thread spawn (the running thread picks it up).
   CPUKeyer.AddCharacterToCWBuffer(ch);
end;

function TCWKeyerCPU.StillBeingSent: boolean;
begin
   Result := CPUKeyer.CWStillBeingSent;
end;

function TCWKeyerCPU.DeleteLastChar: boolean;
begin
   Result := CPUKeyer.DeleteLastCharacter;
end;

procedure TCWKeyerCPU.Flush;
begin
   CPUKeyer.FlushCWBuffer;
end;

initialization
   KeyerCPU := TCWKeyerCPU.Create;

finalization
   KeyerCPU.Free;
   KeyerCPU := nil;

end.
