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
unit uQsoRecording;
{$I tr4w.inc}

(*
  WHERE IS THE RECORDING OF THIS QSO? -- issue 575.

  qsorder records the audio of each QSO that TR4W broadcasts. It is a separate
  program on the same computer, and it answers one question over HTTP:

     GET http://127.0.0.1:<port>/api/qso?id=<ID>&time=<unix UTC>&call=<call>
     {"call":"W1AW","state":"saved","file":"C:\\...\\W1AW...mp3","silent":false}

  This unit asks it and words the answer. It has no window, no log and no radio:
  uPlayRecording owns what the operator sees and whether playing is allowed.

  THE FILE NAME IS NEVER KEPT. qsorder may rename or move a recording (a
  corrected call does), so it is asked each time.

  A CW QSO MAY HAVE TWO: "file" is all of it, and "short", written some seconds
  later, is the QSO without the dead air. Play QSO opens the short one when
  there is one, else "file"; Play original recording always opens "file"
  (RecordingFileToPlay), and is offered only when there is a short one
  (ShortRecordingExists), as the two would otherwise be the same.

  THE FILE NAME IS NOT TRUSTED EITHER. It is about to be handed to the operating
  system to open, and whatever program holds that port chose it. So it must end
  in .mp3 and exist, or it is not opened.
*)

interface

uses
   Classes, SysUtils;

type
   TRecordingState = (
      rsSaved,       (* FileName is a recording that exists *)
      rsWaiting,     (* the recording is still being made *)
      rsMissing,     (* it was saved, and the file is gone *)
      rsNotSaved,    (* qsorder ignored the QSO or could not save it: Reason *)
      rsUnknown,     (* qsorder knows of no recording of this QSO *)
      rsUnusable,    (* qsorder named a file this will not open *)
      rsNoAnswer,    (* nothing answered on the port *)
      rsTimedOut,    (* something is there, and it took too long *)
      rsBadAnswer);  (* an answer that is not this question's *)

   TRecordingKind = (
      rckQso,         (* without the dead air when qsorder has that, else all *)
      rckOriginal);   (* all of it, as it was recorded *)

   (* What asking came to. Owned by the thread that carries it. *)
   TRecordingAnswer = class
   public
      Callsign: string;
      Port:     integer;
      State:    TRecordingState;
      FileName: string;    (* rsSaved, and rsUnusable for the log *)
      ShortFileName: string; (* rsSaved: the one without dead air, or '' *)
      Silent:   boolean;   (* rsSaved: qsorder heard nothing in it *)
      Reason:   string;    (* rsNotSaved: qsorder's own words *)
   end;

   (* On the main thread. aAnswer belongs to the caller. *)
   TRecordingAnswerEvent = procedure(const aAnswer: TRecordingAnswer);

(* The question, as a URL. aId is the <ID> sent in contactinfo. *)
function RecordingLookupUrl(const aPort: integer; const aId, aCallsign: string;
                            const aUnixUTC: Int64): string;

(* The body of a 200 answer, read into aAnswer. *)
procedure ReadRecordingAnswer(const aBody: string; const aAnswer: TRecordingAnswer);

(* The file of a rsSaved answer to open for what was asked. *)
function RecordingFileToPlay(const aAnswer: TRecordingAnswer;
                             const aKind: TRecordingKind): string;

(* What the operator is told, or '' when there is nothing to say but play it. *)
function RecordingAnswerText(const aAnswer: TRecordingAnswer): string;

(* The question asked and answered, on the calling thread. Never raises. The
  caller owns the result. *)
function AskForRecording(const aPort: integer; const aId, aCallsign: string;
                         const aUnixUTC: Int64): TRecordingAnswer;

(* Has qsorder a version of this QSO without the dead air? For a menu about to
  open: it waits aWaitMs at most, and "no" is also the answer when qsorder has
  not said by then or is not running. *)
function ShortRecordingExists(const aPort: integer; const aId, aCallsign: string;
                              const aUnixUTC: Int64; const aWaitMs: cardinal): boolean;

(* The same on a thread of its own: a first question about an old QSO can take
  qsorder many seconds. Returns at once. *)
procedure AskForRecordingAsync(const aPort: integer; const aId, aCallsign: string;
                               const aUnixUTC: Int64;
                               const aOnAnswer: TRecordingAnswerEvent);

implementation

uses
   SyncObjs,   (* TEvent *)
   uJSON, uFileText, uHttpTransport, uHTTPDownload, uAppStrings;

const
   (* The port is on this computer, so a connection is made or refused at once.
     The answer can take long: qsorder looks through a year of recordings when
     none has the QSO's time (21 s measured for the first such question). *)
   RECORDING_CONNECT_MS = 3000;
   RECORDING_IO_MS      = 30000;
   (* A menu that is opening has stopped waiting long before this; it bounds the
     request left behind, so opening menus cannot pile them up (issue 575). *)
   SHORT_QUESTION_MS    = 1000;
   RECORDING_EXTENSION  = '.mp3';
   MAX_REASON_CHARS     = 120;

type
   (* THE ANSWER SOMEONE MAY HAVE STOPPED WAITING FOR: the asking thread and the
     waiting one each hold a reference, and the last to let go frees it. *)
   IShortAnswer = interface
      procedure Settle(const aExists: boolean);
      function  ExistsWithin(const aWaitMs: cardinal): boolean;
   end;

   TShortAnswer = class(TInterfacedObject, IShortAnswer)
   private
      FSettled: TEvent;
      FExists:  boolean;
   public
      constructor Create;
      destructor Destroy; override;
      procedure Settle(const aExists: boolean);
      function  ExistsWithin(const aWaitMs: cardinal): boolean;
   end;

   TShortThread = class(TThread)
   private
      FPort:     integer;
      FId:       string;
      FCallsign: string;
      FUnixUTC:  Int64;
      FAnswer:   IShortAnswer;
   protected
      procedure Execute; override;
   end;

   TRecordingThread = class(TThread)
   private
      FPort:     integer;
      FId:       string;
      FCallsign: string;
      FUnixUTC:  Int64;
      FAnswer:   TRecordingAnswer;
      FOnAnswer: TRecordingAnswerEvent;
      procedure Report(Sender: TObject);
   protected
      procedure Execute; override;
   public
      constructor Create(const aPort: integer; const aId, aCallsign: string;
                         const aUnixUTC: Int64; const aOnAnswer: TRecordingAnswerEvent);
      destructor Destroy; override;
   end;

function RecordingLookupUrl(const aPort: integer; const aId, aCallsign: string;
                            const aUnixUTC: Int64): string;
begin
   Result := UnicodeFormat('http://127.0.0.1:%d/api/qso?id=%s&time=%d&call=%s',
                           [aPort, EncodeUrlSegment(aId), aUnixUTC,
                            EncodeUrlSegment(aCallsign)]);
end;

(* The one rule for a file qsorder names: rsSaved only for an MP3 that exists. *)
function StateOfNamedFile(const aFileName: string): TRecordingState;
begin
   if not UnicodeSameText(ExtractFileExt(aFileName), RECORDING_EXTENSION) then
      begin
      Result := rsUnusable;
      end
   else if not FileTextExists(aFileName) then
      begin
      Result := rsMissing;
      end
   else
      begin
      Result := rsSaved;
      end;
end;

function RecordingFileToPlay(const aAnswer: TRecordingAnswer;
                             const aKind: TRecordingKind): string;
begin
   Result := aAnswer.FileName;
   if (aKind = rckQso) and (aAnswer.ShortFileName <> '') then
      begin
      Result := aAnswer.ShortFileName;
      end;
end;

procedure ReadRecordingAnswer(const aBody: string; const aAnswer: TRecordingAnswer);
var
   doc:    TJSONValue;
   obj:    TJSONObject;
   silent: TJSONValue;
   state:  string;
begin
   aAnswer.State := rsBadAnswer;
   doc := TJSONObject.ParseJSONValue(aBody);
   try
      if not (doc is TJSONObject) then
         begin
         Exit;
         end;
      obj   := TJSONObject(doc);
      state := JSONGetStr(obj, 'state', '');
      if state = 'saved' then
         begin
         aAnswer.FileName := JSONGetStr(obj, 'file', '');
         silent := obj.FindValue('silent');
         aAnswer.Silent := (silent is TJSONBool) and TJSONBool(silent).AsBoolean;
         aAnswer.State  := StateOfNamedFile(aAnswer.FileName);
         aAnswer.ShortFileName := JSONGetStr(obj, 'short', '');
         if StateOfNamedFile(aAnswer.ShortFileName) <> rsSaved then
            begin
            aAnswer.ShortFileName := '';
            end;
         end
      else if state = 'waiting' then
         begin
         aAnswer.State := rsWaiting;
         end
      else if state = 'missing' then
         begin
         aAnswer.State := rsMissing;
         end
      else if (state = 'failed') or (state = 'ignored') then
         begin
         aAnswer.State  := rsNotSaved;
         aAnswer.Reason := Copy(Trim(JSONGetStr(obj, 'reason', '')), 1, MAX_REASON_CHARS);
         end
      else if state = 'unknown' then
         begin
         aAnswer.State := rsUnknown;
         end;
   finally
      doc.Free;
   end;
end;

function RecordingAnswerText(const aAnswer: TRecordingAnswer): string;
begin
   Result := '';
   case aAnswer.State of
      rsSaved:
         begin
         if aAnswer.Silent then
            begin
            Result := UnicodeFormat(SRecordingSilent, [aAnswer.Callsign]);
            end;
         end;
      rsWaiting:
         begin
         Result := UnicodeFormat(SRecordingWaiting, [aAnswer.Callsign]);
         end;
      rsMissing:
         begin
         Result := UnicodeFormat(SRecordingMissing, [aAnswer.Callsign]);
         end;
      rsNotSaved:
         begin
         if aAnswer.Reason = '' then
            begin
            Result := UnicodeFormat(SRecordingNotSaved, [aAnswer.Callsign]);
            end
         else
            begin
            Result := UnicodeFormat(SRecordingNotSavedWhy,
                                    [aAnswer.Callsign, aAnswer.Reason]);
            end;
         end;
      rsUnknown:
         begin
         Result := UnicodeFormat(SRecordingUnknown, [aAnswer.Callsign]);
         end;
      rsUnusable:
         begin
         Result := UnicodeFormat(SRecordingUnusable, [aAnswer.Callsign]);
         end;
      rsNoAnswer:
         begin
         Result := UnicodeFormat(SRecordingNoAnswer, [aAnswer.Port]);
         end;
      rsTimedOut:
         begin
         Result := UnicodeFormat(SRecordingTimedOut, [aAnswer.Callsign]);
         end;
      rsBadAnswer:
         begin
         Result := UnicodeFormat(SRecordingBadAnswer, [aAnswer.Port]);
         end;
   end;
end;

function AskQsorder(const aPort: integer; const aId, aCallsign: string;
                    const aUnixUTC: Int64;
                    const aConnectMs, aIOMs: integer): TRecordingAnswer;
var
   request: THttpRequest;
begin
   Result          := TRecordingAnswer.Create;
   Result.Callsign := aCallsign;
   Result.Port     := aPort;
   Result.State    := rsNoAnswer;

   request := THttpRequest.Create(RecordingLookupUrl(aPort, aId, aCallsign, aUnixUTC));
   try
      request.Method        := 'GET';
      request.ContentType   := '';
      request.AllowInsecure := True;   (* this computer, nothing leaves it *)
      request.ConnectMs     := aConnectMs;
      request.IOMs          := aIOMs;
      request.Send;

      if request.Failure = hfNone then
         begin
         if request.StatusCode = 200 then
            begin
            ReadRecordingAnswer(request.Response, Result);
            end
         else
            begin
            Result.State := rsBadAnswer;
            end;
         end
      else if request.Failure = hfIOTimedOut then
         begin
         Result.State := rsTimedOut;
         end;
   finally
      request.Free;
   end;
end;

function AskForRecording(const aPort: integer; const aId, aCallsign: string;
                         const aUnixUTC: Int64): TRecordingAnswer;
begin
   Result := AskQsorder(aPort, aId, aCallsign, aUnixUTC,
                        RECORDING_CONNECT_MS, RECORDING_IO_MS);
end;

constructor TShortAnswer.Create;
begin
   inherited Create;
   FSettled := TEvent.Create(nil, True, False, '');
end;

destructor TShortAnswer.Destroy;
begin
   FSettled.Free;
   inherited Destroy;
end;

procedure TShortAnswer.Settle(const aExists: boolean);
begin
   FExists := aExists;
   FSettled.SetEvent;
end;

function TShortAnswer.ExistsWithin(const aWaitMs: cardinal): boolean;
begin
   Result := (FSettled.WaitFor(aWaitMs) = wrSignaled) and FExists;
end;

procedure TShortThread.Execute;
var
   answer: TRecordingAnswer;
begin
   answer := AskQsorder(FPort, FId, FCallsign, FUnixUTC,
                        SHORT_QUESTION_MS, SHORT_QUESTION_MS);
   try
      FAnswer.Settle((answer.State = rsSaved) and (answer.ShortFileName <> ''));
   finally
      answer.Free;
   end;
end;

function ShortRecordingExists(const aPort: integer; const aId, aCallsign: string;
                              const aUnixUTC: Int64; const aWaitMs: cardinal): boolean;
var
   answer: IShortAnswer;
   worker: TShortThread;
begin
   answer := TShortAnswer.Create;
   worker := TShortThread.Create(True);
   worker.FPort           := aPort;
   worker.FId             := aId;
   worker.FCallsign       := aCallsign;
   worker.FUnixUTC        := aUnixUTC;
   worker.FAnswer         := answer;
   worker.FreeOnTerminate := True;
   worker.Start;
   Result := answer.ExistsWithin(aWaitMs);
end;

constructor TRecordingThread.Create(const aPort: integer; const aId, aCallsign: string;
                                    const aUnixUTC: Int64;
                                    const aOnAnswer: TRecordingAnswerEvent);
begin
   inherited Create(True);
   FPort           := aPort;
   FId             := aId;
   FCallsign       := aCallsign;
   FUnixUTC        := aUnixUTC;
   FOnAnswer       := aOnAnswer;
   OnTerminate     := Report;
   FreeOnTerminate := True;
end;

destructor TRecordingThread.Destroy;
begin
   FAnswer.Free;
   inherited Destroy;
end;

procedure TRecordingThread.Execute;
begin
   FAnswer := AskForRecording(FPort, FId, FCallsign, FUnixUTC);
end;

(* On the main thread: the RTL raises OnTerminate through Synchronize. Always
  with an answer, so whoever asked is never left waiting. *)
procedure TRecordingThread.Report(Sender: TObject);
begin
   if FAnswer = nil then
      begin
      FAnswer          := TRecordingAnswer.Create;
      FAnswer.Callsign := FCallsign;
      FAnswer.Port     := FPort;
      FAnswer.State    := rsNoAnswer;
      end;
   if Assigned(FOnAnswer) then
      begin
      FOnAnswer(FAnswer);
      end;
end;

procedure AskForRecordingAsync(const aPort: integer; const aId, aCallsign: string;
                               const aUnixUTC: Int64;
                               const aOnAnswer: TRecordingAnswerEvent);
var
   worker: TRecordingThread;
begin
   worker := TRecordingThread.Create(aPort, aId, aCallsign, aUnixUTC, aOnAnswer);
   worker.Start;
end;

end.
