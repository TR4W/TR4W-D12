(*
 Copyright Thomas M. Schaefer, NY4I (c) 2026.
 This file is part of TR4W  (SRC)
 TR4W is free software: you can redistribute it and/or
 modify it under the terms of the GNU General Public License as
 published by the Free Software Foundation, either version 3 of the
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
(* THE STATE OF THE FLDIGI LINK (issue 460, stage 5).  PURE: no socket, no
  thread, no sleep.  uFldigiEngine feeds it what happened and acts on what it
  answers; uTestFldigiLink pins it with a clock the test advances by hand.

  TWO THINGS ARE TRACKED.

  THE LINK.  Up or Down.  Every call the engine makes to fldigi is reported
  with NoteCall; FLDIGI_LINK_MISS_LIMIT failed calls IN A ROW take the link
  Down, and one good call brings it back Up.  A fault or a bad reply is a
  failed call as well as an unreachable port: a fldigi that answers nonsense
  is not one TR4W can drive.  The change (went Down, recovered) is the answer
  to the call that caused it, so the caller logs each change exactly once.

  THE TRANSMISSION.  Idle -> Starting (main.tx accepted, fldigi has not yet
  said TX: main.tx is queued on fldigi's UI thread, xmlrpc.cxx:1703 REQ) ->
  Transmitting (main.get_trx_state said TX) -> Finishing (said RX: the
  message is over) -> Idle (EndTx).  An RX answer while Starting is NOT an
  end: it is fldigi not having switched yet, and only FLDIGI_TX_START_TIMEOUT_MS
  of it means the transmission never began.  An OTHER or unknown answer
  changes nothing.

  NOT THREAD-SAFE.  The engine holds one lock around every use. *)
unit uFldigiLink;

{$I ..\tr4w.inc}

interface

uses
   uFldigiXmlRpc;   (* TFldigiTrxState *)

const
   FLDIGI_LINK_MISS_LIMIT     = 3;
   FLDIGI_PROBE_INTERVAL_MS   = 2000;
   (* A GUESS (nothing in fldigi's source states how long main.tx takes to show
     as TX): generous, because the cost of waiting is a few seconds before a
     failed message is reported, and the cost of too little is a good message
     reported as failed. *)
   FLDIGI_TX_START_TIMEOUT_MS = 5000;
   (* The FIRST main.tx of a message gets this long to show TX.  Found on the
     bench 2026-12-15 (tr4w.log, every call-then-exchange pair): a main.tx sent
     3 ms after the previous message ended is ignored, fldigi stays in RX, and
     the retry always works, so waiting the full 5 s before the retry was a
     5 s dead gap before every exchange.  The retry keeps the long wait: it
     decides whether the message is abandoned. *)
   FLDIGI_TX_FIRST_TRY_MS     = 1000;

type
   TFldigiLinkState  = (flsUp, flsDown);
   TFldigiLinkChange = (flcNone, flcWentDown, flcRecovered);
   TFldigiTxPhase    = (ftpIdle, ftpStarting, ftpTransmitting, ftpFinishing);
   TFldigiTxEvent    = (fteNone, fteBegan, fteEnded, fteNeverStarted);

   (* Milliseconds from any steady origin.  A plain function so a test can
     assign one that reads a variable. *)
   TFldigiClock = function: Int64;

   TFldigiLink = class
   private
      FClock:       TFldigiClock;
      FMissLimit:   integer;
      FState:       TFldigiLinkState;
      FMisses:      integer;
      FPhase:       TFldigiTxPhase;
      FStartedAt:   Int64;
      FStartWaitMs: integer;
      FLastProbeAt: Int64;
   public
      (* aClock nil: the system tick count. *)
      constructor Create(aClock: TFldigiClock; aMissLimit: integer);
      (* One finished call to fldigi, of any kind.  Answers the change it
        caused. *)
      function NoteCall(aOk: boolean): TFldigiLinkChange;
      (* The answer to main.get_trx_state.  Answers what it meant for the
        transmission in hand. *)
      function NoteTrxState(aState: TFldigiTrxState): TFldigiTxEvent;
      (* main.tx was accepted; aStartWaitMs is how long fldigi has to show TX. *)
      procedure BeginTx(aStartWaitMs: integer = FLDIGI_TX_START_TIMEOUT_MS);
      (* The transmission is over, or was abandoned (abort, failure). *)
      procedure EndTx;
      (* True when an idle probe is due; NoteProbe says one was made. *)
      function ProbeDue: boolean;
      procedure NoteProbe;

      property State: TFldigiLinkState read FState;
      property Misses: integer read FMisses;
      property TxPhase: TFldigiTxPhase read FPhase;
   end;

implementation

uses
   SysUtils;

function SystemClockMs: Int64;
begin
   Result := Int64(GetTickCount64);
end;

constructor TFldigiLink.Create(aClock: TFldigiClock; aMissLimit: integer);
begin
   inherited Create;
   FClock := aClock;
   if not Assigned(FClock) then
      begin
      FClock := SystemClockMs;
      end;
   FMissLimit := aMissLimit;
   if FMissLimit < 1 then
      begin
      FMissLimit := 1;
      end;
   (* UP until proved otherwise: a first message sent a moment after start is
     not refused for want of a probe, and a fldigi that is not there is
     noticed after FLDIGI_LINK_MISS_LIMIT probes. *)
   FState := flsUp;
   FMisses := 0;
   FPhase := ftpIdle;
   FStartedAt := 0;
   FLastProbeAt := FClock() - FLDIGI_PROBE_INTERVAL_MS;
end;

function TFldigiLink.NoteCall(aOk: boolean): TFldigiLinkChange;
begin
   Result := flcNone;
   if aOk then
      begin
      FMisses := 0;
      if FState = flsDown then
         begin
         FState := flsUp;
         Result := flcRecovered;
         end;
      Exit;
      end;

   Inc(FMisses);
   if (FState = flsUp) and (FMisses >= FMissLimit) then
      begin
      FState := flsDown;
      Result := flcWentDown;
      end;
end;

function TFldigiLink.NoteTrxState(aState: TFldigiTrxState): TFldigiTxEvent;
begin
   Result := fteNone;
   case FPhase of
      ftpStarting:
         begin
         if aState = ftsTX then
            begin
            FPhase := ftpTransmitting;
            Result := fteBegan;
            end
         else
            begin
            if FClock() - FStartedAt >= FStartWaitMs then
               begin
               FPhase := ftpIdle;
               Result := fteNeverStarted;
               end;
            end;
         end;
      ftpTransmitting:
         begin
         if aState = ftsRX then
            begin
            FPhase := ftpFinishing;
            Result := fteEnded;
            end;
         end;
   end;
end;

procedure TFldigiLink.BeginTx(aStartWaitMs: integer);
begin
   FStartWaitMs := aStartWaitMs;
   FPhase := ftpStarting;
   FStartedAt := FClock();
end;

procedure TFldigiLink.EndTx;
begin
   FPhase := ftpIdle;
end;

function TFldigiLink.ProbeDue: boolean;
begin
   Result := FClock() - FLastProbeAt >= FLDIGI_PROBE_INTERVAL_MS;
end;

procedure TFldigiLink.NoteProbe;
begin
   FLastProbeAt := FClock();
end;

end.
