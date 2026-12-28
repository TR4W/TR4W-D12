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
  PLAY QSO AND PLAY ORIGINAL RECORDING, on a log's right-click menu and in Edit
  QSO -- issue 575.

  uQsoRecording asks qsorder where the file is; this unit decides whether it may
  be played and says what happened on the status line, never in a box: it may be
  used between two QSOs of a contest.

  NEVER WHILE ON THE AIR. TR4W cannot know which sound device the computer's
  player uses, and it may be the one that feeds the radio. So it is asked twice:
  before the question, and again when the answer comes, which can be half a
  minute later.
*)

interface

uses
   uQsoRecording;       (* TRecordingKind *)

type
   (* Shows a line in the window that asked. *)
   TRecordingSay = procedure(const aText: UnicodeString) of object;

(* Play the recording of the QSO at aRecord, a 0-based index into the log: all
  of it, or without the dead air when qsorder has that.

  EVERYTHING IS SAID ON THE MAIN WINDOW'S STATUS LINE, and through aSay as well
  when it is not nil: View / Edit Log and Edit QSO are modal and can cover that
  line. The answer can take half a minute, so aSay must belong to a form that is
  hidden and not freed when it closes, as every log window here is. *)
procedure PlayRecordingOfRecord(const aRecord: Int64; const aKind: TRecordingKind;
                                const aSay: TRecordingSay);

(* Offer Play original recording for this QSO? Asked as a menu or Edit QSO
  opens. False only when it would play what Play QSO plays: qsorder has said it
  has no version without the dead air, or there is no qsorder. Waits a tenth of
  a second at most, and a qsorder that is slower gets the original offered. *)
function OffersOriginalRecording(const aRecord: Int64): boolean;

implementation

uses
   SysUtils,
   LCLIntf,             (* OpenDocument *)
   VC, Log4D,
   MainUnit, uAppLogger,            (* logger, AnyRadioTransmitting *)
   LogCW,               (* CWStillBeingSent *)
   LogWind,             (* QuickDisplay, QuickDisplayError *)
   uLogSource,
   uLogBinaryFile,      (* QSOTimeToUnixUTC *)
   uSettingsModel,
   uAppStrings,
   utils_text;          (* LclText *)

var
   (* One question at a time. Main thread only. *)
   GAsking: boolean = False;
   (* Who asked it; nil for the main window. *)
   GSay: TRecordingSay = nil;
   (* What was asked for. *)
   GKind: TRecordingKind = rckQso;
   (* What qsorder has said of short versions, this session. *)
   GShortRecordings: TShortRecordings = nil;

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
   text:     string;
   fileName: string;
begin
   GAsking  := False;
   text     := RecordingAnswerText(aAnswer);
   fileName := RecordingFileToPlay(aAnswer, GKind);
   logger.Info('[Recording] %s: state %d, file "%s", reason "%s"',
               [aAnswer.Callsign, Ord(aAnswer.State), fileName, aAnswer.Reason]);

   if aAnswer.State <> rsSaved then
      begin
      SayProblem(GSay, text);
      Exit;
      end;

   if not PlayingIsAllowed(GSay) then
      begin
      Exit;
      end;

   if not OpenDocument(LclText(fileName)) then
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

(* The QSO at aRecord. False with aProblem, what the operator is told. *)
function ReadRecordedQSO(const aRecord: Int64; out aQso: ContestExchange;
                         out aProblem: string): boolean;
var
   held: boolean;
begin
   Result   := False;
   aProblem := '';
   (* A log window holds the source open for its grid: leave it as it was. *)
   held := LogSourceIsOpen;
   if (not held) and (not LogSourceOpen) then
      begin
      aProblem := SEditQSOLogUnreadable;
      Exit;
      end;
   Result := LogSourceReadAtIndex(aRecord, aQso) and (string(aQso.Callsign) <> '');
   if not held then
      begin
      LogSourceClose;
      end;
   if not Result then
      begin
      aProblem := SEditQSONoSuchQSO;
      end;
end;

function OffersOriginalRecording(const aRecord: Int64): boolean;
const
   (* qsorder answered in 1 to 24 ms, measured 2026-12-26. *)
   MENU_WAIT_MS = 100;
var
   qso:     ContestExchange;
   problem: string;
begin
   Result := ReadRecordedQSO(aRecord, qso, problem) and
             (GShortRecordings.Look(Settings.Qsorder.Port, string(qso.id),
                                    string(qso.Callsign), QSOTimeToUnixUTC(qso.tSysTime),
                                    MENU_WAIT_MS) <> srNone);
end;

procedure PlayRecordingOfRecord(const aRecord: Int64; const aKind: TRecordingKind;
                                const aSay: TRecordingSay);
var
   qso:     ContestExchange;
   problem: string;
   call:    string;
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

   if not ReadRecordedQSO(aRecord, qso, problem) then
      begin
      SayProblem(aSay, problem);
      Exit;
      end;
   call := string(qso.Callsign);

   GAsking := True;
   GSay    := aSay;
   GKind   := aKind;
   Say(aSay, UnicodeFormat(SRecordingAsking, [call]));
   AskForRecordingAsync(Settings.Qsorder.Port, string(qso.id), call,
                        QSOTimeToUnixUTC(qso.tSysTime), RecordingAnswered);
end;

initialization
   GShortRecordings := TShortRecordings.Create(AskForRecording);

finalization
   GShortRecordings.Free;

end.
