unit uServerWireFrames;

{$I tr4w.inc}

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

(*
  WHAT THE SERVER DECIDES ABOUT ONE WIRE QSO MESSAGE -- protocols 5 and 7,
  design 13.7 and 13.8 (issues 300, 341 and 407). A LEAF: no sockets, no window,
  no server state, so a unit test drives it against a scratch TServerWireStore.
  tr4wserverUnit does the sending (relay, reply) from the outcome it returns.

  THE RULES (13.7, "Server behaviour", and 13.8, "The reply"):
   REPLY   every QSO, EDIT and OFFLINE message whose guid can be read gets
           EXACTLY ONE reply to its sender, naming the guid, which kind of
           message it answers, and an outcome: stored, already held, or not
           stored (refused, or the disk). A payload that is not one JSON object
           has no guid to name and gets none.
   NEW     a bad row (checksum, JSON, number) is refused: logged, not stored,
           not relayed, and the link is NOT dropped. A stored row is relayed; a
           guid the log already holds is neither stored nor relayed ("already
           held"). A row the disk refused is STILL RELAYED -- the issue-314
           ruling -- and answered "not stored", so its sender sends it again;
           stations ignore a guid they hold.
   EDIT    last writer wins by guid. Relayed, and answered "stored" when the
           write succeeded, even for a guid the log never held (it stores
           nothing, as before; the station's restock sends such a row, and it
           could not do so while the row stayed owed). "Not stored" when the
           write failed.
   OFFLINE stored (inside a held run) and NEVER relayed. A reply for a row that
           is stored or held is DEFERRED (TWireReplyRun): it goes only after the
           store's Release returned True (13.6 rule 11), and says "not stored"
           if it did not. RunFailed means the disk refused a row and the whole
           held run was rolled back: everything pending is "not stored".
*)

interface

uses
   SysUtils,
   uWireQso,
   uNetFraming,
   uServerWireStore;

type
   TWireFrameLevel = (wlDebug, wlInfo, wlWarn, wlError);

   (* WHEN the reply goes. *)
   TWireReplyTiming = (
      wrNone,            (* no guid could be read: nothing to name *)
      wrNow,
      wrAfterRelease);   (* hand it to the run's TWireReplyRun *)

   TWireReply = record
      KindId: Word;      (* the wire id of the message answered *)
      Guid: string;
      Outcome: TNetReplyOutcome;
   end;

   TWireReplies = array of TWireReply;

   (* THE REPLIES A HELD RUN OF OFFLINE ROWS STILL OWES. *)
   TWireReplyRun = class(TObject)
   private
      FPending: TWireReplies;
   public
      procedure Defer(const aReply: TWireReply);
      (* Everything owed, in order, and the run is empty again. aCommitted
        False (the commit failed, or the run was rolled back) makes every one
        of them "not stored". *)
      function Take(const aCommitted: boolean): TWireReplies;
      function Count: integer;
   end;

   TWireFrameOutcome = record
      Take: TWireTake;           (* wtOk, or why the row was refused *)
      Reason: string;
      Call: string;
      Guid: string;
      Stored: TWireInsert;       (* NEW and OFFLINE: what the store did *)
      Relay: boolean;
      ReplyTiming: TWireReplyTiming;
      Reply: TWireReply;
      RunFailed: boolean;
      Level: TWireFrameLevel;
      Detail: string;            (* the line for the server's log *)
   end;

   (* One frame of the sync stream, ready to write. *)
   TSyncFrameWriter = procedure(const aFrame: TBytes) of object;

(* aKindId: NET_WIRE_QSO_ID, NET_WIRE_EDIT_ID or NET_WIRE_OFFLINE_ID. aPayload:
  the bytes after the six header bytes (sender byte, then the JSON). *)
function ProcessWireFrame(aStore: TServerWireStore; aColumns: TWireColumns;
                          const aKindId: word; const aPayload: TBytes): TWireFrameOutcome;

(* THE SYNC STREAM (13.7): ONE ReadAll snapshot, then the header frame
  {"contest","rows","schema"} and one frame per row, in arrival order, each
  handed to aWriter. aRows is the row count of the header. False when the log
  could not be read (nothing written). *)
function SendSyncStream(aStore: TServerWireStore; aColumns: TWireColumns;
                        aWriter: TSyncFrameWriter; out aRows: integer): boolean;

implementation

uses
   VC;

procedure TWireReplyRun.Defer(const aReply: TWireReply);
begin
   SetLength(FPending, Length(FPending) + 1);
   FPending[High(FPending)] := aReply;
end;

function TWireReplyRun.Take(const aCommitted: boolean): TWireReplies;
var
   i: integer;
begin
   Result := FPending;
   FPending := nil;
   if not aCommitted then
      begin
      for i := 0 to High(Result) do
         begin
         Result[i].Outcome := nroNotStored;
         end;
      end;
end;

function TWireReplyRun.Count: integer;
begin
   Result := Length(FPending);
end;

(* Fills in the reply, when there is a guid a reply can name. *)
procedure SetReply(var aOutcome: TWireFrameOutcome; const aKindId: Word;
                   const aTiming: TWireReplyTiming; const aSays: TNetReplyOutcome);
var
   bytes: integer;
begin
   bytes := Length(UTF8Encode(aOutcome.Guid));
   if (bytes < 1) or (bytes > NET_REPLY_MAX_GUID_BYTES) then
      begin
      Exit;
      end;
   aOutcome.ReplyTiming := aTiming;
   aOutcome.Reply.KindId := aKindId;
   aOutcome.Reply.Guid := aOutcome.Guid;
   aOutcome.Reply.Outcome := aSays;
end;

function KindName(const aKindId: word): string;
begin
   case aKindId of
      NET_WIRE_QSO_ID: Result := 'NEW';
      NET_WIRE_EDIT_ID: Result := 'EDIT';
      NET_WIRE_OFFLINE_ID: Result := 'OFFLINE';
   else
      Result := 'id ' + IntToStr(aKindId);
   end;
end;

function ValueOf(aColumns: TWireColumns; const aValues: TWireValues;
                 const aName: string): string;
var
   i: integer;
begin
   Result := '';
   i := aColumns.IndexOfName(aName);
   if (i >= 0) and (i < Length(aValues)) then
      begin
      Result := aValues[i];
      end;
end;

function ProcessWireFrame(aStore: TServerWireStore; aColumns: TWireColumns;
                          const aKindId: word; const aPayload: TBytes): TWireFrameOutcome;
var
   sender: Byte;
   values: TWireValues;
   who: string;
begin
   Result := Default(TWireFrameOutcome);
   Result.Level := wlDebug;
   Result.Take := TakeWireMessage(aColumns, aPayload, sender, values, Result.Reason);
   if Result.Take <> wtOk then
      begin
      (* A row refused for its checksum or a number still decoded, so it can be
        named and answered "not stored": silence would look like a dead link. *)
      if Length(values) > 0 then
         begin
         Result.Guid := ValueOf(aColumns, values, 'guid');
         SetReply(Result, aKindId, wrNow, nroNotStored);
         end;
      Result.Level := wlWarn;
      Result.Detail := Format('[Net] a %s row was refused (%s): not stored, not relayed',
                              [KindName(aKindId), Result.Reason]);
      Exit;
      end;

   Result.Call := ValueOf(aColumns, values, 'callsign');
   Result.Guid := ValueOf(aColumns, values, 'guid');
   who := Format('%s: call=%s band=%s mode=%s guid=%s',
                 [KindName(aKindId), Result.Call, ValueOf(aColumns, values, 'band'),
                  ValueOf(aColumns, values, 'mode'), Result.Guid]);

   case aKindId of
      NET_WIRE_QSO_ID:
         begin
         Result.Stored := aStore.Insert(values);
         case Result.Stored of
            wiStored:
               begin
               Result.Relay := True;
               Result.Detail := who;
               SetReply(Result, aKindId, wrNow, nroStored);
               end;
            wiDuplicate:
               begin
               SetReply(Result, aKindId, wrNow, nroAlreadyHeld);
               Result.Level := wlInfo;
               Result.Detail := '[Net] ' + who + ' is already in the server log: not stored, not relayed';
               end;
            wiRejected:
               begin
               SetReply(Result, aKindId, wrNow, nroNotStored);
               Result.Level := wlWarn;
               Result.Detail := '[Net] ' + who + ' is not a row of the server log''s schema: refused';
               end;
         else
            begin
            (* The disk refused it. STILL RELAYED (issue 314). *)
            SetReply(Result, aKindId, wrNow, nroNotStored);
            Result.Relay := True;
            Result.Level := wlError;
            Result.Detail := '[Net] ' + who + ' could not be stored; relayed anyway';
            end;
         end;
         end;

      NET_WIRE_EDIT_ID:
         begin
         Result.Relay := True;
         if aStore.UpdateNewest(values) then
            begin
            SetReply(Result, aKindId, wrNow, nroStored);
            Result.Detail := who;
            end
         else
            begin
            SetReply(Result, aKindId, wrNow, nroNotStored);
            Result.Level := wlError;
            Result.Detail := '[Net] ' + who + ' could not be stored; relayed anyway';
            end;
         end;

      NET_WIRE_OFFLINE_ID:
         begin
         aStore.Hold;
         Result.Stored := aStore.Insert(values);
         case Result.Stored of
            wiStored:
               begin
               SetReply(Result, aKindId, wrAfterRelease, nroStored);
               Result.Detail := who;
               end;
            wiDuplicate:
               begin
               (* Already held: answered so -- after the commit, because it may
                 be held only by an earlier row of this same run. *)
               SetReply(Result, aKindId, wrAfterRelease, nroAlreadyHeld);
               Result.Level := wlInfo;
               Result.Detail := '[Net] ' + who + ' is already in the server log: not stored again';
               end;
            wiRejected:
               begin
               SetReply(Result, aKindId, wrNow, nroNotStored);
               Result.Level := wlWarn;
               Result.Detail := '[Net] ' + who + ' is not a row of the server log''s schema: refused';
               end;
         else
            begin
            SetReply(Result, aKindId, wrNow, nroNotStored);
            Result.RunFailed := True;
            Result.Level := wlError;
            Result.Detail := '[Net] ' + who + ' could not be stored: the whole run is rolled back, ' +
                             'every row of it is answered "not stored"';
            end;
         end;
         end;
   end;
end;

function SendSyncStream(aStore: TServerWireStore; aColumns: TWireColumns;
                        aWriter: TSyncFrameWriter; out aRows: integer): boolean;
var
   rows: TWireRows;
   contest: string;
   i: integer;
begin
   aRows := 0;
   Result := aStore.ReadAll(rows, contest);
   if not Result then
      begin
      Exit;
      end;
   aRows := Length(rows);
   aWriter(BuildSyncHeaderFrame(contest, aRows));
   for i := 0 to High(rows) do
      begin
      aWriter(BuildSyncRowFrame(aColumns, rows[i]));
      end;
end;

end.
