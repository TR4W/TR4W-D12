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
unit uPlayRecording;
{$I ..\..\tr4w.inc}

(*
  PLAY RECORDING, on the main log's right-click menu -- issue 575.

  uQsoRecording asks qsorder where the file is; this unit decides whether it may
  be played and says what happened on the status line, never in a box: it may be
  used between two QSOs of a contest.

  NEVER WHILE ON THE AIR. TR4W cannot know which sound device the computer's
  player uses, and it may be the one that feeds the radio. So it is asked twice:
  before the question, and again when the answer comes, which can be half a
  minute later.
*)

interface

type
   (* Shows a line in the window that asked. *)
   TRecordingSay = procedure(const aText: UnicodeString) of object;

(* Play the recording of the QSO at aRecord, a 0-based index into the log.

  EVERYTHING IS SAID ON THE MAIN WINDOW'S STATUS LINE, and through aSay as well
  when it is not nil: View / Edit Log and Edit QSO are modal and can cover that
  line. The answer can take half a minute, so aSay must belong to a form that is
  hidden and not freed when it closes, as every log window here is. *)
procedure PlayRecordingOfRecord(const aRecord: Int64; const aSay: TRecordingSay);

implementation

uses
   SysUtils,
   LCLIntf,             (* OpenDocument *)
   VC, Log4D,
   MainUnit,            (* logger, AnyRadioTransmitting *)
   LogCW,               (* CWStillBeingSent *)
   LogWind,             (* QuickDisplay, QuickDisplayError *)
   uLogSource,
   uLogBinaryFile,      (* QSOTimeToUnixUTC *)
   uSettingsModel,
   uQsoRecording,
   uAppStrings,
   utils_text;          (* LclText *)

var
   (* One question at a time. Main thread only. *)
   GAsking: boolean = False;
   (* Who asked it; nil for the main window. *)
   GSay: TRecordingSay = nil;

procedure Say(const aSay: TRecordingSay; const aText: string);
begin
   QuickDisplay(aText);
   if Assigned(aSay) then
      begin
      aSay(aText);
      end;
end;

procedure SayProblem(const aSay: TRecordingSay; const aText: string);
begin
   QuickDisplayError(aText);
   if Assigned(aSay) then
      begin
      aSay(aText);
      end;
end;

(* False, and says so, while anything is on the air. *)
function PlayingIsAllowed(const aSay: TRecordingSay): boolean;
begin
   Result := not (AnyRadioTransmitting or CWStillBeingSent);
   if not Result then
      begin
      logger.Info('[Recording] not played: a radio is transmitting or CW is being sent');
      SayProblem(aSay, SRecordingOnTheAir);
      end;
end;

procedure RecordingAnswered(const aAnswer: TRecordingAnswer);
var
   text: string;
begin
   GAsking := False;
   text    := RecordingAnswerText(aAnswer);
   logger.Info('[Recording] %s: state %d, file "%s", reason "%s"',
               [aAnswer.Callsign, Ord(aAnswer.State), aAnswer.FileName, aAnswer.Reason]);

   if aAnswer.State <> rsSaved then
      begin
      SayProblem(GSay, text);
      Exit;
      end;

   if not PlayingIsAllowed(GSay) then
      begin
      Exit;
      end;

   if not OpenDocument(LclText(aAnswer.FileName)) then
      begin
      SayProblem(GSay, UnicodeFormat(SRecordingNoPlayer, [aAnswer.Callsign]));
      Exit;
      end;

   if text = '' then
      begin
      text := UnicodeFormat(SRecordingPlaying, [aAnswer.Callsign]);
      end;
   Say(GSay, text);
end;

procedure PlayRecordingOfRecord(const aRecord: Int64; const aSay: TRecordingSay);
var
   qso:  ContestExchange;
   read: boolean;
   held: boolean;
   call: string;
begin
   if GAsking then
      begin
      Say(aSay, SRecordingStillAsking);
      Exit;
      end;

   if not PlayingIsAllowed(aSay) then
      begin
      Exit;
      end;

   (* A log window holds the source open for its grid: leave it as it was. *)
   held := LogSourceIsOpen;
   if (not held) and (not LogSourceOpen) then
      begin
      SayProblem(aSay, SEditQSOLogUnreadable);
      Exit;
      end;
   read := LogSourceReadAtIndex(aRecord, qso);
   if not held then
      begin
      LogSourceClose;
      end;

   call := string(qso.Callsign);
   if (not read) or (call = '') then
      begin
      SayProblem(aSay, SEditQSONoSuchQSO);
      Exit;
      end;

   GAsking := True;
   GSay    := aSay;
   Say(aSay, UnicodeFormat(SRecordingAsking, [call]));
   AskForRecordingAsync(Settings.Qsorder.Port, string(qso.id), call,
                        QSOTimeToUnixUTC(qso.tSysTime), RecordingAnswered);
end;

end.
