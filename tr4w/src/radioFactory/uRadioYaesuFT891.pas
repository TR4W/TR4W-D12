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
unit uRadioYaesuFT891;
{$I ..\tr4w.inc}

(*
  Yaesu FT-891 -- the other rtYaesu3 radio, migrated from
  uRadioPolling.pFT891_FT991.

  Same 28-byte IF;/OI; and the same field offsets as the FT-991.  ONE difference,
  and it runs through three places:

  THE FT-891 HAS NO FT COMMAND AT ALL.  Split is ST instead:

                       FT-991 (and rtYaesu4)     FT-891
      read split       FT;                       ST;
      split on         FT3;                      ST1;
      split off        FT2;                      ST0;

  That is from the legacy source, not inference: pFT891_FT991 branches on the
  model to send ST; with the comment "891 does not have an FT command", and
  LOGRADIO's PutRadioIntoSplit/OutOfSplit give the FT-891 its own ST1;/ST0; arm
  separate from the FT3;/FT2; one.  This unit is what that branch becomes once the
  radio owns its own behaviour instead of the poller testing which model it is.

  So three overrides for split: PollRadioState (ask ST; not FT;), ProcessMessage (understand
  the ST reply), and Split (send ST).

  MODE MAP: inherits the Type3 meaning of 'E' (C4FM) from the shared table by
  setting FModeCharE, matching the legacy parser, which uses one map for both
  rtYaesu3 radios.  NOTE the doubt: the FT-891 is an HF/6m radio with no System
  Fusion, so it should never emit 'E' at all, and the legacy mapping looks like it
  was inherited from the FT-991 rather than established for this radio.  Kept as
  legacy has it -- changing a code the radio never sends would be churn, and if it
  DOES send 'E' for something else, only the manual or hardware can say what.

  THE CONNECT PRIME IS THE POLL TEXT.  The family primes with IF;OI;FT;TX;,
  which this radio answers '?;' at the FT;.  ConnectPrimeText returns the same
  FT891_POLL_COMMANDS the poll sends, so there is one spelling of it.

  TERMINATOR.  The vendor CAT manual: "To signal the end of a command, it is
  necessary to use a semicolon (;)".  Nothing else follows it -- the family
  sends no CR (TYaesuSerial.Create, FSerialCommandTerminator := '').  Hamlib's
  newcat backend and D7 send the bare ';' too.

  WHY NO CR -- MEASURED (a field test on an FT-891, 2026-12-19, 9600 8N1, menu
  05-07 CAT TOT set by CAT with EX0507<digit>; and read back):
    - The radio answers a lone CR with '?;' within about 3 ms, at every TOT.
    - It then silently DISCARDS THE NEXT COMMAND if that command arrives inside
      the CAT TOT window.  Only that one command is lost: with 'IF;OI;' + CR
      written twice, the second write's IF was eaten and its OI answered.
    - TOT 10 msec: nothing eaten at a 100 ms gap.  TOT 1000 msec: IF, FA and OI
      each eaten at a 100 ms gap; IF answered when sent 2 s after the CR.
      TOT 3000 msec: eaten at 100 ms and at 2 s.
    - Without the CR every command was answered at all three TOT values.
  So any command sent soon after a CR -- sets included (FA/FB, mode, TX0, KS)
  -- can be lost, and TOT 10 msec is no complete cure: a command within 10 ms
  of a CR can still be eaten.  That is the poll-after-poll IF loss and frozen
  VFO A seen in the field log with the CR at TOT 1000 msec.  The same log shows
  ST; answered ST0, the reply shape this driver expects.

  CAT SETTINGS ARE LOGGED ONCE PER LINK.  After the first IF reply on a link
  the driver reads menu 05-06 CAT RATE, 05-07 CAT TOT and 05-08 CAT RTS
  (EX0506; EX0507; EX0508;) and logs each answer at INFO, value only, so a
  support log shows how the radio is set.  The answer form EX0507<digit>; was
  confirmed on the radio in the same field test.  The menu numbers are the FT-891's;
  other models number their menus differently and must not send these.

  ****  NOT BENCH-VALIDATED -- keep on the tester list  ****

  BENCH NOTES:
    - Split in every direction: set at the radio and seen at startup, and toggled
      from TR4W both ways.  ST is the whole reason this unit exists, so it is
      where a mistake would be.
    - Whether 'E' ever appears in an IF response (see above).
    - That the three EX reads are answered and logged (docs/BENCH_QUEUE.md).
*)

interface

uses uFactoryRadioBase, uRadioYaesuASCII, uRadioRegistry, uRadioSendQueue, StrUtils, SysUtils, VC;

type
  TFT891Radio = class(TYaesuSerial)
  private
    // Per link: the CAT menu reads have been queued / a '?' after them logged.
    // Written on the reading thread (ProcessMessage) and on the polling thread
    // (ResetPerLinkState).  The base Connect calls ResetPerLinkState BEFORE
    // its early exit for a serial port that is already open with a reader, so
    // a Connect on a live link re-arms these while the reader runs: the cost
    // is one more 21-byte EX read after the next IF reply.  It cannot loop --
    // only a Connect or a serial reopen re-arms.
    FCATSettingsAsked: boolean;
    FCATRefusalLogged: boolean;
  protected
    function  ConnectPrimeText: string; override;
    procedure ResetPerLinkState; override;
  public
    constructor Create; reintroduce;
    procedure ProcessMessage(sMessage: string); override;
    procedure PollRadioState; override;
    procedure Split(splitOn: boolean); override;
  end;

(* The setting an FT-891 EX menu answer reports, as log text, e.g.
  'EX05072' -> 'radio menu 05-07 CAT TOT = 1000 msec'.  aAnswer is the reply as
  ProcessMessage sees it (the reading thread has stripped the ';').  Only the
  three CAT menus this driver reads (05-06 CAT RATE, 05-07 CAT TOT, 05-08 CAT
  RTS) are named; anything else -- '?', another menu, a malformed answer --
  gives ''.  A known menu with a value the manual does not list says so. *)
function FT891CATSettingText(const aAnswer: string): string;

implementation

const
   // ST; where the rest of the family asks FT;.  The FT-891 has no FT command
   // and answers it '?;' (field log, 2026-12-19).
   FT891_POLL_COMMANDS = 'IF;OI;ST;TX;';
   // Menu 05-06 CAT RATE, 05-07 CAT TOT, 05-08 CAT RTS (FT-891 CAT manual).
   FT891_CAT_MENU_READS = 'EX0506;EX0507;EX0508;';
   FT891_CAT_MENU_COALESCE_KEY = 'FT891.CATMenuReads';

   FT891_CAT_RATE_VALUES: array[0..3] of string = ('4800 bps', '9600 bps', '19200 bps', '38400 bps');
   FT891_CAT_TOT_VALUES:  array[0..3] of string = ('10 msec', '100 msec', '1000 msec', '3000 msec');
   FT891_CAT_RTS_VALUES:  array[0..1] of string = ('DISABLE', 'ENABLE');

(* Does reply aReply start with the two-letter command aCommand, any case?
  Compared character by character so no string conversion is involved. *)
function ReplyIsCommand(const aReply: string; const aCommand: string): boolean;
begin
   Result := (Length(aReply) >= 2) and
             (Length(aCommand) = 2) and
             (UpCase(aReply[1]) = UpCase(aCommand[1])) and
             (UpCase(aReply[2]) = UpCase(aCommand[2]));
end;

(* The menu's value for digit aDigit, or a statement that the manual lists none. *)
function FT891MenuValueText(const aValues: array of string; aDigit: Char): string;
var
   valueIndex: integer;
begin
   valueIndex := Ord(aDigit) - Ord('0');
   if (valueIndex >= Low(aValues)) and
      (valueIndex <= High(aValues)) then
      begin
      Result := aValues[valueIndex];
      end
   else
      begin
      Result := 'unrecognised value ' + aDigit;
      end;
end;

function FT891CATSettingText(const aAnswer: string): string;
var
   menu: string;
   settingName: string;
   valueText: string;
   i: integer;
begin
   Result := '';
   // 'EX' + four-digit menu number + one-digit value.
   if (Length(aAnswer) <> 7) or
      (not ReplyIsCommand(aAnswer, 'EX')) then
      begin
      Exit;
      end;
   for i := 3 to 7 do
      begin
      if (aAnswer[i] < '0') or
         (aAnswer[i] > '9') then
         begin
         Exit;
         end;
      end;

   menu := Copy(aAnswer, 3, 4);
   if menu = '0506' then
      begin
      settingName := 'CAT RATE';
      valueText := FT891MenuValueText(FT891_CAT_RATE_VALUES, aAnswer[7]);
      end
   else if menu = '0507' then
      begin
      settingName := 'CAT TOT';
      valueText := FT891MenuValueText(FT891_CAT_TOT_VALUES, aAnswer[7]);
      end
   else if menu = '0508' then
      begin
      settingName := 'CAT RTS';
      valueText := FT891MenuValueText(FT891_CAT_RTS_VALUES, aAnswer[7]);
      end
   else
      begin
      Exit;
      end;

   Result := Format('radio menu %s-%s %s = %s',
                    [Copy(menu, 1, 2), Copy(menu, 3, 2), settingName, valueText]);
end;

constructor TFT891Radio.Create;
begin
   inherited Create;
   radioModel := 'Yaesu FT-891';
   FCapabilities.Flags := [rcReadVFOB, rcReadRIT, rcReadSplit, rcReadTXStatus];
   FCapabilities.CWSpeedMin := FCWSpeedMin;
   FCapabilities.CWSpeedMax := FCWSpeedMax;
   FModeCharE := rmFM;      // Type3 map, as legacy has it -- see the header
   // Capabilities from LOGRADIO's RadioSupports* lists.  These say what the
   // RADIO can do; the operator's config setting says what they WANT.  Both
   // are required -- a user can enable CW-by-CAT on a radio that cannot do it.
   FCapabilities.Flags := FCapabilities.Flags + [rcCWSpeedSync];
end;

procedure TFT891Radio.PollRadioState;
begin
   // ST; where the rest of the family asks FT;.  Sending FT; here draws '?;'
   // and split would silently never update.
   Self.SendToRadio(FT891_POLL_COMMANDS);
end;

function TFT891Radio.ConnectPrimeText: string;
begin
   // The family's prime asks FT;, which this radio does not have.
   Result := FT891_POLL_COMMANDS;
end;

procedure TFT891Radio.ResetPerLinkState;
begin
   // A new link: read and log the CAT menu settings again once it answers.
   FCATSettingsAsked := False;
   FCATRefusalLogged := False;
   inherited ResetPerLinkState;
end;

procedure TFT891Radio.ProcessMessage(sMessage: string);
var
   settingText: string;
   isIFReply: boolean;
begin
   // Handle ST and EX ourselves, then hand everything else to the shared
   // dispatcher.  Deliberately NOT a copy of the base method: IF/OI/TX/FA/FB
   // stay in one place, so a fix there reaches this radio too.
   if (Length(sMessage) >= 3) and
      SameText(AnsiLeftStr(sMessage, 2), 'ST') then
      begin
      UpdateLastValidResponse;
      Self.SetSplitOn(sMessage[3] <> '0');
      Exit;
      end;

   // An EX menu answer is a diagnostic only: it is logged and changes no radio
   // state.  (The shared dispatcher would only have refreshed liveness and
   // ignored it; handled here so it is logged.)
   if ReplyIsCommand(sMessage, 'EX') then
      begin
      UpdateLastValidResponse;
      settingText := FT891CATSettingText(sMessage);
      if settingText <> '' then
         begin
         logger.Info('[%s] %s', [Self.radioModel, settingText]);
         end
      else
         begin
         logger.Debug('[%s] unrecognised menu answer (%s)', [Self.radioModel, sMessage]);
         end;
      Exit;
      end;

   if (sMessage = '?') and
      FCATSettingsAsked and
      (not FCATRefusalLogged) then
      begin
      FCATRefusalLogged := True;
      logger.Debug('[%s] the radio answered ?; on a link where the CAT menu reads (%s) were sent; a read may have been refused',
                   [Self.radioModel, FT891_CAT_MENU_READS]);
      end;

   isIFReply := ReplyIsCommand(sMessage, 'IF');
   inherited ProcessMessage(sMessage);

   // The first IF reply proves the link answers: ask for the CAT menu settings
   // ONCE per link, through the ordinary send queue.  Never part of the poll.
   //
   // The queue may DROP an ordinary item when it is full (uRadioSendQueue);
   // its only non-droppable roads are "urgent" (jumps ahead of queued tunes)
   // and the CW/PTT kinds, both wrong for a diagnostic.  So the read stays an
   // ordinary item and the flag is set only when the queue TOOK it (ticket
   // <> 0): a dropped read is asked again after the next IF reply.  The
   // coalesce key means a retry can never stack a second copy.
   if isIFReply and
      (not FCATSettingsAsked) then
      begin
      FCATSettingsAsked := Self.QueueToRadio(FT891_CAT_MENU_READS, skOther, False,
                                             FT891_CAT_MENU_COALESCE_KEY) <> 0;
      end;
end;

procedure TFT891Radio.Split(splitOn: boolean);
begin
   if splitOn then
      begin
      Self.SendToRadio('ST1;');
      end
   else
      begin
      Self.SendToRadio('ST0;');
      end;
end;

// NAMED unit-level constructors, not anonymous functions.  None of these
// captured anything, so the anonymous form bought nothing and cost a
// closure-capable compiler; TRadioCtor is a plain procedure pointer now.
function CreateFT891: TFactoryRadioBase;
begin
   Result := TFT891Radio.Create;
end;

initialization
  RegisterRadio(FT891,
     CreateFT891,
     'Yaesu FT-891', [rlSerial], 0, False,
     SerialParams(4800, 8, PARITY_NONE, 2)
     ,
     1036
     );

end.
