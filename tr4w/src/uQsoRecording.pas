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
  (RecordingFileToPlay). With no short one the two are the same, so it is not
  offered then (TShortRecordings).

  THE FILE NAME IS NOT TRUSTED EITHER. It is about to be handed to the operating
  system to open, and whatever program holds that port chose it. So it must end
  in .mp3 and exist, or it is not opened.
*)

interface

uses
   Classes, SysUtils, SyncObjs, Generics.Collections;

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

   (* AskForRecording, or a test's stand-in. Runs on a worker thread. *)
   TAskForRecording = function(const aPort: integer; const aId, aCallsign: string;
                               const aUnixUTC: Int64): TRecordingAnswer;

   TShortRecording = (
      srNotKnown,    (* qsorder has not said yet *)
      srNone,        (* it has none, or there is no qsorder *)
      srExists);

   (* One question. The asking thread and TShortRecordings each hold a
     reference, and the last to let go frees it. *)
   IShortQuestion = interface
      procedure Settle(const aAnswer: TShortRecording);
      function  SettledWithin(const aWaitMs: cardinal): boolean;
      function  Answer: TShortRecording;   (* only once settled *)
   end;

   (* HAS QSORDER A VERSION OF THIS QSO WITHOUT THE DEAD AIR? Asked by a menu
     that is about to open, which cannot wait for a qsorder that takes half a
     minute to find an old QSO (issue 575).

     So the caller waits a moment, the question goes on without it, and what it
     comes to is remembered for the next time. "Not known" is an answer of its
     own: the menu offers the original then, because playing it always works.

     AT MOST ONE QUESTION IS OUT AT A TIME, however often menus are opened. Only
     "it exists" is final: a short version is written some seconds after the QSO,
     so any other answer is asked again. Main thread only. *)
   TShortRecordings = class
   private
      FAsk:         TAskForRecording;
      FKnown:       TDictionary<string, TShortRecording>;
      FQuestion:    IShortQuestion;   (* the one that is out, or nil *)
      FQuestionKey: string;
      procedure TakeAnswer(const aWaitMs: cardinal);
   public
      constructor Create(const aAsk: TAskForRecording);
      destructor Destroy; override;
      function Look(const aPort: integer; const aId, aCallsign: string;
                    const aUnixUTC: Int64; const aWaitMs: cardinal): TShortRecording;
   end;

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

(* The same on a thread of its own: a first question about an old QSO can take
  qsorder many seconds. Returns at once. *)
procedure AskForRecordingAsync(const aPort: integer; const aId, aCallsign: string;
                               const aUnixUTC: Int64;
                               const aOnAnswer: TRecordingAnswerEvent);

implementation

uses
   uJSON, uFileText, uHttpTransport, uHTTPDownload, uAppStrings;

const
   (* The port is on this computer, so a connection is made or refused at once.
     The answer can take long: qsorder looks through a year of recordings when
     none has the QSO's time (21 s measured for the first such question). *)
   RECORDING_CONNECT_MS = 3000;
   RECORDING_IO_MS      = 30000;
   (* What a long session of right-clicks may hold; past it, start over. *)
   MAX_KNOWN_RECORDINGS = 500;
   RECORDING_EXTENSION  = '.mp3';
   MAX_REASON_CHARS     = 120;

type
   TShortQuestion = class(TInterfacedObject, IShortQuestion)
   private
      FSettled: TEvent;
      FAnswer:  TShortRecording;
   public
      constructor Create;
      destructor Destroy; override;
      procedure Settle(const aAnswer: TShortRecording);
      function  SettledWithin(const aWaitMs: cardinal): boolean;
      function  Answer: TShortRecording;
   end;

   TShortThread = class(TThread)
   private
      FAsk:      TAskForRecording;
      FPort:     integer;
      FId:       string;
      FCallsign: string;
      FUnixUTC:  Int64;
      FQuestion: IShortQuestion;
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

function AskForRecording(const aPort: integer; const aId, aCallsign: string;
                         const aUnixUTC: Int64): TRecordingAnswer;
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
      request.ConnectMs     := RECORDING_CONNECT_MS;
      request.IOMs          := RECORDING_IO_MS;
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

constructor TShortQuestion.Create;
begin
   inherited Create;
   FSettled := TEvent.Create(nil, True, False, '');
end;

destructor TShortQuestion.Destroy;
begin
   FSettled.Free;
   inherited Destroy;
end;

procedure TShortQuestion.Settle(const aAnswer: TShortRecording);
begin
   FAnswer := aAnswer;
   FSettled.SetEvent;
end;

function TShortQuestion.SettledWithin(const aWaitMs: cardinal): boolean;
begin
   Result := FSettled.WaitFor(aWaitMs) = wrSignaled;
end;

function TShortQuestion.Answer: TShortRecording;
begin
   Result := FAnswer;
end;

(* Too slow is the one answer that says nothing: qsorder is there, looking. *)
function ShortRecordingOf(const aAnswer: TRecordingAnswer): TShortRecording;
begin
   if (aAnswer.State = rsSaved) and (aAnswer.ShortFileName <> '') then
      begin
      Result := srExists;
      end
   else if aAnswer.State = rsTimedOut then
      begin
      Result := srNotKnown;
      end
   else
      begin
      Result := srNone;
      end;
end;

procedure TShortThread.Execute;
var
   answer: TRecordingAnswer;
   found:  TShortRecording;
begin
   (* Settled whatever happens: a question never settled would be the last. *)
   found := srNotKnown;
   try
      answer := FAsk(FPort, FId, FCallsign, FUnixUTC);
      try
         found := ShortRecordingOf(answer);
      finally
         answer.Free;
      end;
   finally
      FQuestion.Settle(found);
   end;
end;

constructor TShortRecordings.Create(const aAsk: TAskForRecording);
begin
   inherited Create;
   FAsk   := aAsk;
   FKnown := TDictionary<string, TShortRecording>.Create;
end;

destructor TShortRecordings.Destroy;
begin
   FKnown.Free;
   inherited Destroy;
end;

(* The answer to the question that is out, when it comes within aWaitMs. *)
procedure TShortRecordings.TakeAnswer(const aWaitMs: cardinal);
begin
   if (FQuestion <> nil) and FQuestion.SettledWithin(aWaitMs) then
      begin
      if FKnown.Count >= MAX_KNOWN_RECORDINGS then
         begin
         FKnown.Clear;
         end;
      FKnown.AddOrSetValue(FQuestionKey, FQuestion.Answer);
      FQuestion := nil;
      end;
end;

function TShortRecordings.Look(const aPort: integer; const aId, aCallsign: string;
                               const aUnixUTC: Int64;
                               const aWaitMs: cardinal): TShortRecording;
var
   key:    string;
   worker: TShortThread;
begin
   (* All that is asked: an edit of the call or the time is another question. *)
   key := RecordingLookupUrl(aPort, aId, aCallsign, aUnixUTC);
   TakeAnswer(0);
   if FKnown.TryGetValue(key, Result) and (Result = srExists) then
      begin
      Exit;
      end;

   if FQuestion = nil then
      begin
      FQuestion    := TShortQuestion.Create;
      FQuestionKey := key;
      worker := TShortThread.Create(True);
      worker.FAsk            := FAsk;
      worker.FPort           := aPort;
      worker.FId             := aId;
      worker.FCallsign       := aCallsign;
      worker.FUnixUTC        := aUnixUTC;
      worker.FQuestion       := FQuestion;
      worker.FreeOnTerminate := True;
      worker.Start;
      end;
   if FQuestionKey = key then
      begin
      TakeAnswer(aWaitMs);
      end;
   if not FKnown.TryGetValue(key, Result) then
      begin
      Result := srNotKnown;
      end;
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
