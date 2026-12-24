{
 Copyright Dmitriy Gulyaev UA4WLI 2015.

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
unit uRadioPolling;
{$I tr4w.inc}
{$IMPORTEDDATA OFF}
interface

uses
  uConfigValues,
   uUDPBroadcastConfig, (* TUDPStream / usRadio *)
   uUDPBroadcaster,     (* the one place that knows where a stream goes *)
   uQsoDispatcher,      (* the thread that sends it *)
   //FmtBcd,
   LogDupe,
   VC,
   TF,
   uSpots,
   uNet,
   Tree,
   LogRadio,
   LogEdit,
   uDupesheet, // 4.53.7
   uFunctionKeys,
   utils_file,
   uHostName,   (* LocalComputerName -- the <StationName> element *)
   MainUnit,
   SysUtils,
   LogWind,
   uBandMapOrder,   (* BandMapFollowsRadio *)
   LogStuff,
   LogK1EA,
   IdUDPClient, // ny4i 4.44.9
   IdGlobal, // ny4i 4.44.9
   LCLType,
   StrUtils,
   Math,
   DateUtils,
   uFactoryRadioBase,
   uRadioLinkRetry,     (* TRadioLinkRetry -- the reconnect/auth back-off policy *)
   uAppStrings,         (* SRadioLinkClosedByServer -- a server's refusal, issue 539 *)
   uRadioElecraftK4,
   uRadioHamLibDirect,
  uTR4WStrings;

type
   DebugFileMessagetype = (dfmTX, dfmRX, dfmError);

procedure SetSerialRadioAlertState(rig: RadioPtr; alertOn: boolean);
procedure MarkSerialRead(rig: RadioPtr; success: boolean);
procedure pFactoryRadio(rig: RadioPtr);

procedure UpdateStatus(rig: RadioPtr);
procedure ClearRadioPanel(rig: RadioPtr);
procedure ClearRadioStatus(rig: RadioPtr);

function BeginPolling(aParameter: Pointer): DWORD; stdcall;   (* a RadioPtr; see the body *)
procedure DisplayCurrentStatus(rig: RadioPtr);
procedure ProcessFilteredStatus(rig: RadioPtr);
procedure PTTStatusChanged;
(* The main window's PTT box: the ACTIVE radio's state, also after a swap. *)
procedure PublishActivePTT;
procedure SendRadioInfoToUDP(rig: RadioPtr);

type
   // What UpdateStatus decided on one poll cycle.  These are the only three
   // outcomes it has, and they are what the consumers downstream actually see.
   TRadioStatusEvent = (
      rseChanged,      // CurrentStatus differs from PreviousStatus -> display repainted
      rsePeriodic,     // unchanged, but the 10s UDP heartbeat forced a publish
      rseFiltered      // the settle cycle after a change -> FilteredStatus adopted it
      );

   // Observer for the status pipeline.  nil in the running program; assigned by
   // test/integration/tr4w_status_trace.lpr, which records the sequence of
   // events and dumps it as JSONL so two builds can be diffed.
   //
   // WHY A HOOK AND NOT A COPY OF UpdateStatus IN THE HARNESS.  The whole point
   // is to pin the behaviour of THIS routine across a refactor.  A harness that
   // reimplemented the byte-compare and the one-cycle debounce would pin its own
   // copy and pass even if this one changed -- which is the failure it exists to
   // prevent.  The cost in the shipping program is one nil test per poll cycle.
   TRadioStatusTraceProc = procedure(rig: RadioPtr; aEvent: TRadioStatusEvent);

   // Observer for "a coherent status has just been published".  nil in a
   // program with no state-broadcast consumer; assigned by the TCI server,
   // which diffs against what it last told its clients and broadcasts only
   // what changed.
   //
   // WHY A HOOK RATHER THAN THE CONSUMER POLLING.  A consumer that sampled on
   // its own timer would either lag the radio or re-read it needlessly, and it
   // would have no way to know whether two reads spanned a poll cycle.  The
   // poll loop already knows exactly when a coherent state exists; saying so
   // costs one nil test per cycle, the same price RadioStatusTrace pays.
   //
   // CONTRACT.  Called on the POLLING THREAD, and deliberately AFTER
   // EndStatusPublish -- see the batch boundary in pFactoryRadio.  An observer
   // must therefore (a) take its copy with ReadRadioStatus rather than reading
   // fields directly, and (b) never block: a slow observer delays the next
   // poll of that radio.  The TCI server satisfies (b) by only enqueueing.
   TRadioStatusPublishedProc = procedure(rig: RadioPtr);

var
   RadioStatusTrace: TRadioStatusTraceProc = nil;
   RadioStatusPublished: TRadioStatusPublishedProc = nil;

var
   saveVFOAFreq: integer;
   dtLastUDPRadio: TDateTime;
const
   POLLINGDEBUG = False;
   ICOM_DEBUG = False;

(* THE RADIO LINK-STATUS PAIR.

  IN THE INTERFACE so the split between the two channels can be asserted: the
  terse CONDITION goes to this radio's status panel and HOLDS; the REMEDY goes
  ONCE to the notice channel, which beeps and expires.  That is the whole
  contract, it is what NY4I's overrun report turned on, and it is not observable
  from outside this unit otherwise.  See the notes on the bodies. *)
procedure ShowRadioLinkFailure(rig: RadioPtr; const aCondition: string;
                               const aRemedy: string);
function  ClearRadioLinkFailure(rig: RadioPtr): boolean;
(* The notice a server's refusal puts up (issue 539): "<radio>: the server closed
  the connection: <the server's text>". Pure, so a test can assert it. *)
function  RadioLinkRefusalNotice(const aRadioName, aReason: string): string;

implementation

uses
   uN1MMMode,       // N1MMModeName -- the mode name RadioInfo sends
   (* SetCharBuffer / CharBufferText -- a fixed AnsiChar buffer written
     and read through its OWN bounds, replacing StrPCopy and
     PAnsiChar(@buf[0]). *)
   utils_text,
  uRadioRegistry,   // RadioTypeToken -- the model name, from the factory
   uPanelUpdate,    // cross-thread panel writes -- the seam and why, in that unit
   uRadioState,     // PTT as STATE. This unit runs on the polling thread and
                    // must not name a control -- see the note in PTTStatusChanged
   uMainThreadWork, // the UI work below runs on the MAIN thread -- see MarshalledJobs
   uRadioConfigStore, // ClampFrequencyPollRate -- the one guard on a radio's poll rate
   uWSJTXState,     // WSJTXState.Driving -- WSJT-X moves the dial for its own TX
   uSettingsModel;  // Settings.AutoSap -- the tuning threshold that means S&P

{ ===========================================================================
  THE UI WORK THAT USED TO RUN ON THIS THREAD.

  ProcessFilteredStatus runs on a radio's reading thread.  Two of the things it
  did from there are UI, and both are now requested rather than performed: the
  bodies below execute on the main thread, coalesced, via uMainThreadWork.

  A THIRD ONE IS DELIBERATELY NOT HERE.  The bandmap cursor block further down
  already does this correctly -- it sets a repaint token that the bandmap's own
  250 ms timer drains -- and it is the precedent both of these follow rather
  than something left undone.

  WHAT IS STILL WRONG, SO THAT NOBODY READS THIS AS FINISHED: this thread still
  writes ActiveBand, ActiveMode, BandMapCursorFrequency and rig.tPTTStatus
  directly and unsynchronised, and the main thread reads them.  Marshalling the
  DISPLAY calls does not address that, it is a separate defect, and it predates
  this change.
  =========================================================================== }

{ AUTO S&P -- the operator tuned the dial far enough to leave CQ mode.  One job
  rather than four requests because the steps are a sequence: the focus move at
  the end is only correct after the QSO has been reinitialised. }
procedure RunSwitchToSearchAndPounce;
begin
   logger.debug('[AutoSAP] leaving CQ: the dial was tuned away; the call and exchange are cleared');
   SetOpMode(SearchAndPounceOpMode);
   tClearDupeInfoCall;
   ClearAltD; // 4.53.7
   initializeQSO; // 4.53.5
   Second := False;
      // n4af 4.46.7  first esc d/n clear call
   switchnext := False; // n4af issue  230
   tCallWindowSetFocus;  // 4.139.1
end;

{ The active radio changed band or mode.  Pure display refresh: ActiveBand and
  ActiveMode are already set by the time this runs, deliberately -- they are
  model state and moving them here would change WHEN the rest of the program
  sees a band change, which is not what this is for. }
procedure RunBandModeDisplay;
begin
   DisplayBandMode(ActiveBand, ActiveMode, False);

   DisplayCodeSpeed;
   DisplayAutoSendCharacterCount;
   VisibleLog.ShowRemainingMultipliers; //wli

   if Settings.Contest.QsoNumberByBand then
      begin
      DisplayNextQSONumber;
      end;

   ShowFMessages(0);
end;

(* ISSUE #108: WHAT THE POLLING THREAD HANDS THE MAIN THREAD, BESIDE THE JOB.

  A job takes no argument, so a value it needs is published here first --
  InterlockedExchange, then RequestMainThreadJob.  The frequencies are LATEST
  WINS by design (only the frequency the VFO is on now is worth acting on);
  the two flags are EVENTS, taken with InterlockedExchange so one recorded
  twice before the job runs acts once, and one recorded while it runs queues
  another pass (the job's bit is cleared before it runs). *)
var
   gCallOnFrequencyHz: LongInt = 0;
   gTuneDupeFrequencyHz: LongInt = 0;
   gCWByCATReturnToCQ: LongInt = 0;      (* auto-call-terminate: ReturnInCQOpMode *)
   gCWByCATResumeAfterTX: LongInt = 0;   (* back to the inactive radio, auto-CQ *)

(* THE ACTIVE RADIO'S VFO MOVED: the band map's call for that frequency. *)
procedure RunBandMapCallOnFrequency;
begin
   SpotsList.DisplayCallsignOnThisFreq(gCallOnFrequencyHz);
end;

(* THE INACTIVE RADIO WAS TUNED with TUNE ALT-D on. *)
procedure RunTuneDupeCheck;
begin
   SpotsList.TuneDupeCheck(gTuneDupeFrequencyHz);
end;

(* A RADIO THAT IS NO LONGER SENDING HAS NO BUSY WINDOW TO TIME.  Asked of the
  radio's own state rather than remembered for it: if a new message started
  between the request and this run, CWByCAT_Sending is True again and its
  freshly armed timer is left alone. *)
procedure StopIdleCWByCATTimer(const aRig: RadioPtr);
begin
   if (aRig <> nil) and (aRig^.tmrCWByCAT <> nil) and (not aRig^.CWByCAT_Sending) then
      begin
      aRig^.tmrCWByCAT.Enabled := False;
      end;
end;

(* A CW-BY-CAT MESSAGE ENDED.  The order is the one the polling thread used:
  ProcessFilteredStatus's return to CQ came before PTTStatusChanged's
  resume, in the same pass. *)
procedure RunCWByCATMessageEnded;
begin
   StopIdleCWByCATTimer(ActiveRadioPtr);
   StopIdleCWByCATTimer(InActiveRadioPtr);

   if InterlockedExchange(gCWByCATReturnToCQ, 0) <> 0 then
      begin
      ReturnInCQOpMode;
      end;

   if InterlockedExchange(gCWByCATResumeAfterTX, 0) <> 0 then
      begin
      BackToInactiveRadioAfterQSO;
      tStartAutoCQ;
      end;
end;

(* THE FAILURE MESSAGE A RADIO PUTS ON SCREEN, SET AND CLEARED IN ONE PLACE.

  There are TWO surfaces -- this radio's own panel on the main window's status
  strip, and the radio panel form's status label -- and on 2026-09-26 NY4I had a
  stale "IC7760: Auth failed - check credentials" on BOTH while VFO A tracked
  7034.00 live inches away.  Neither was a second copy of the RULE (only this
  unit has ever written either of them), but they were poked from a failure path
  and cleared from nowhere, which is the shape that produces a message outliving
  what it describes.  A third surface added later is added HERE, once, and
  cannot reintroduce it.

  THE FIRST SURFACE WAS THE SHARED QUICK-COMMAND BANNER UNTIL THIS CHANGE.
  ONE PANEL PER OWNER IS WHAT IT BOUGHT: a condition and this radio's name are
  the only things that can appear there.  THE COST, SAID OUT LOUD: Radio N has
  ONE panel, so the split warning further down shares it with this message, and
  the split warning is edge-triggered on a Split TRANSITION -- so a link failure
  that lands while it is showing replaces it until the operator next toggles
  split.  Still strictly better than the banner, which any of ~120 notices wiped
  within 30 s, but it is a contention that did not exist before and it is not
  imaginary.

  THE MESSAGE IS A STATUS, NOT A NOTICE, AND IT HAS ITS OWN PANEL NOW.  A radio
  that cannot be reached is a CONDITION -- NY4I, 2026-09-26: "that's a status
  that should stay until that condition is cleared" -- so it goes to this
  radio's panel on the main window's status strip, and nothing else can write
  there.  It used to share pnlQuickCommand's single caption with every event
  announcement in the program, which is what made a stale message possible at
  all: any of ~120 notices could wipe it, and it could wipe any of them.

  rig^.LinkFailureShown IS GONE WITH THE SHARED CAPTION.  "Is a message on
  screen for this radio" is now answered by PostStatusText's own coalescing
  cache -- the thing that knows, under its own lock -- instead of by a boolean
  beside the control.  The flag existed because the surfaces were shared and
  the state could not be read back off them; a per-owner panel can be.

  EVERYTHING IS WRITTEN THROUGH A MARSHALLED SEAM, because this runs on the
  polling thread: LOGRADIO.SetRadioStatus for the strip and the radio panel,
  QuickDisplay for the notice.  The one direct call left is DoABeep -- an
  operator who cannot work the radio has to NOTICE, and the flash that used to
  do that was a disable-to-grey that never worked.

  TWO STRINGS NOW, AND THE SPLIT IS THE POINT.  It took one and posted it to
  both surfaces, so the STATUS read "IC7760: Auth failed - check credentials"
  and clipped mid-word in a 200 px panel (NY4I, bench, 2026-09-26: "we overran
  the border for radio 2 just a bit").  Making the panel wider would not have
  fixed it, because the sentence is two different things:

    aCondition  WHAT IS TRUE.  "Auth failed".  Goes to the status panel, holds
                until the condition ends, and is bounded by construction.
    aRemedy     WHAT TO DO.  "check credentials".  An instruction is an EVENT,
                so it goes ONCE to the notice channel, which beeps and expires.

  ONCE, NOT PER RETRY, AND IT IS THE SAME GATE THAT ALREADY GUARDED THE BEEP:
  SetRadioStatus returns False when the condition has not changed, so a radio
  retrying every 60 s beeps once and raises one notice.  That property arrived
  in 62e6781b and both the beep and the notice sit inside it. *)
procedure ShowRadioLinkFailure(rig: RadioPtr; const aCondition: string;
                               const aRemedy: string);
begin
   if SetRadioStatus(rig, aCondition) then
      begin
      DoABeep(Warning);
      (* The fuller sentence, once.  QuickDisplay is safe from this thread --
        ShowQuickCommandNotice defers the caption and the wipe. *)
      QuickDisplay(string(rig^.RadioName) + ': ' + aCondition + ' - ' + aRemedy);
      end;
end;

(* TRUE IF THERE WAS SOMETHING TO CLEAR, so the caller can say so in the log
  without keeping a flag to remember it by.  An owner whose panel is already
  empty coalesces away and returns False. *)
function ClearRadioLinkFailure(rig: RadioPtr): boolean;
begin
   (* Blank, because that is what every other radio state change shows when it
     recovers -- the disconnect path blanks the frequency and the panel rather
     than announcing anything, and a radio that is simply working says nothing.

     AND IT CAN NO LONGER WIPE ANYBODY ELSE'S MESSAGE.  The note that stood here
     accepted that risk -- "this can in principle wipe an unrelated banner
     posted in the same instant" -- and the per-owner panel removes it: Radio 1
     clears Radio 1. *)
   (* BOTH SURFACES FROM ONE CALL -- see LOGRADIO.SetRadioStatus.  The panel's
     label used to be blanked by a second PostPanelText here, which meant the
     status and the label could be cleared by different code. *)
   Result := SetRadioStatus(rig, '');
end;

(* A SERVER THAT ACCEPTED THE CONNECTION AND CLOSED IT WITH A REASON (issue 539),
  shown the way the authentication refusal is: the radio's own status panel
  holds the bounded CONDITION until the link works (ClearRadioLinkFailure), and
  the server's own text, which has no length this panel can promise, goes once
  to the notice channel as "<radio>: the server closed the connection: <text>".
  Called once per DISTINCT reason, so a refusal every 15 s beeps once. *)
function RadioLinkRefusalNotice(const aRadioName, aReason: string): string;
begin
   Result := aRadioName + ': ' + Format(SRadioLinkClosedByServerWhy, [aReason]);
end;

procedure ShowRadioLinkRefusal(rig: RadioPtr; const aReason: string);
begin
   SetRadioStatus(rig, SRadioLinkClosedByServer);
   DoABeep(Warning);
   QuickDisplay(RadioLinkRefusalNotice(string(rig^.RadioName), aReason));
end;

procedure pFactoryRadio(rig: RadioPtr); // Network classes (K4 network, Flex 6000 series network, etc)
var
   ro: TFactoryRadioBase;
   (* "THE LINK IS UP" MEANS ro.IsOperational, NEVER ro.IsConnected.

     IsConnected is the loose "the transport is doing something" check and is
     True from the first handshake packet -- for a network Icom that is before
     the login packet has even been SENT.  This flag used to be called
     wasConnected and was raised on it, so every retry with a bad password
     announced a successful connection, reset the back-off and cleared the
     failure report a fraction of a second before the radio rejected the
     password again (NY4I, IC-7760 over LAN, 2026-09-26).

     IsOperational is each radio's own answer to "am I ready for business",
     and it needs no knowledge of models here: an Icom requires a completed
     login plus fresh CI-V, a Flex requires slice 0, TCI requires the server's
     ready burst, and the base class -- every serial radio -- is operational as
     soon as it is connected, so nothing changes for them. *)
   linkWasUp: Boolean;
   loggedNoConnInfo: Boolean;   // Issue #968 -- log the "no IP/port" skip once, not every cycle
   (* The whole back-off policy, including the rule that an authentication
     rejection's interval survives the disconnect that rejection causes. *)
   retry: TRadioLinkRetry;
   sleepRemaining: Integer;
   reasonGiven: string;   // what ro.TakeLinkRefusal returned this pass
   (* QWord, with GetTickCount64. See the note on the 49.7-day wrap in
     logradio.pas: a truncated 64-bit tick is worse than a 32-bit one,
     because the subtraction no longer survives the wrap. *)
   lastPollTick: QWord;
   lastHeartbeatTick: QWord;
   lastRITXITTick: QWord;
   handshakeStuckSinceTick: QWord;  // GetTickCount64 when we first noticed IsConnected but not IsOperational; 0 = not tracking
   actVFO: TVFO;                       // active (RX) VFO for the aggregate main-window status (ro.GetActiveVFO)
const
   RECONNECT_INITIAL_DELAY = 1000;    // 1 second initial delay
   RECONNECT_MAX_DELAY = 30000;       // 30 seconds max delay

   (* THE BACK-OFF AN AUTHENTICATION FAILURE GETS, and it is deliberately
     longer than the one a dropped link gets.

     A dropped link usually fixes itself -- the rig finishes booting, the cable
     is pushed back in -- so retrying briskly costs nothing and wins seconds.
     BAD CREDENTIALS DO NOT FIX THEMSELVES: nothing changes until an operator
     types something, so a fast retry buys no recovery and only hammers the
     radio.  Some network rigs and the servers in front of them rate-limit or
     lock an account under repeated failed logins, which is the real risk.

     60 s, because the recovery path does not depend on this timer at all:
     saving the edited radio in Preferences re-applies the profile, which tears
     the radio down and builds a new one with a new polling thread, so the
     corrected password is tried within about a second.  This interval is only
     the floor under "keep trying anyway" for the cases nobody is watching --
     a radio whose server was down, an account unlocked from elsewhere. *)
   AUTH_RETRY_DELAY = 60000;          // 60 seconds between retries after an auth rejection
   (* THE CEILING A SERVER'S REFUSAL GROWS THE WAIT TO (issue 539). A server with
     no session closes every try with a reason, and a session may start at any
     time, so this stays short: an operator who starts one waits at most this
     long for the radio to appear. The wait doubles 1, 2, 4, 8 s up to it. *)
   REFUSED_RETRY_MAX_DELAY = 15000;
   HANDSHAKE_STUCK_MS = 8000;         // Force a Disconnect+Connect cycle if the transport has been mid-handshake (IsConnected but not IsOperational) for this long.  Covers the "radio was off when Connect() fired, the initial AYH packet was lost, no further AYH retries are sent" failure mode -- without this the polling thread spins forever in the connected branch sending CI-V commands that fail with "stream not open".

   // SetRadioAlertState � set or clear RadioDisconnected flag and repaint freq/name
   // windows only on a state transition (guarded by current flag value).
   procedure SetRadioAlertState(alertOn: boolean);
   begin
      if alertOn = rig^.RadioDisconnected then
         begin
         Exit;   // No change � do not call InvalidateRect unnecessarily
         end;
      rig^.RadioDisconnected := alertOn;
      if alertOn then
         begin
         logger.Info('[pFactoryRadio] %s � alert color ON', [rig^.RadioName])
         end
      else
         begin
         logger.Info('[pFactoryRadio] %s � alert color OFF', [rig^.RadioName]);
         end;
      RequestMainThreadJob(mtMainWindowElementColors);
      (* The link came or went: a TX-inhibited alert is not believed across a
        dropped link (issue #97), so it is reviewed now. *)
      RequestMainThreadJob(mtTXInhibitAlert);
   end;

   (* ONE REPORT PER RUN OF FAILURES.

     The radio now retries after an authentication rejection instead of giving
     up, and a retry every AUTH_RETRY_DELAY must NOT mean an error dialog and a
     log line every AUTH_RETRY_DELAY -- that is how a log becomes unreadable
     and a message becomes wallpaper.  So the operator is told clearly the
     first time, the retries say so quietly at Info level, and the flag is
     cleared only when a connection actually comes up, which is also when the
     panel stops saying AUTH FAILED. *)
   procedure ReportAuthFailure;
   begin
      retry.NoteAuthRejected;
      if not retry.TakeAuthReportDue then
         begin
         Exit;
         end;
      (* retry.DelayMs, not AUTH_RETRY_DELAY: the announced interval is now the
        one that will actually be waited out, by construction.  They disagreed
        -- "will retry every 60000 ms" followed a second later by "retrying
        after authentication failure (waited 1000 ms)" -- and that was the
        defect, not the wording. *)
      logger.Warn('[pFactoryRadio] Auth failed for %s - check credentials; will retry every %d ms',
                  [rig^.RadioName, retry.DelayMs]);
      ShowRadioLinkFailure(rig, 'Auth failed', 'check credentials');
   end;

   (* ONE REPORT PER DISTINCT REASON, with the count of tries it refused when it
     changes (here) or ends (the link-up block). *)
   procedure ReportLinkRefusal(const aReason: string);
   var
      endedReason: string;
      endedTries:  integer;
   begin
      if not retry.NoteRefused(aReason, endedReason, endedTries) then
         begin
         Exit;
         end;
      if endedTries > 0 then
         begin
         logger.Info('[pFactoryRadio] %s: the server''s reason "%s" ended after %d refused tries; a different one follows',
                     [rig^.RadioName, endedReason, endedTries]);
         end;
      logger.Warn('[pFactoryRadio] %s: the server closed the connection: "%s"; trying again, with up to %d ms between tries',
                  [rig^.RadioName, aReason, REFUSED_RETRY_MAX_DELAY]);
      ShowRadioLinkRefusal(rig, aReason);
   end;

begin

   { Unlike the other polling procedures, all we have to do here is grab the
     radio parameters we need from network classes. We do not need to send any
     commands as the network class keeps up to date when anything on the radio
     changes. This is at least the way the K4 works. If other future network
     interfaces do not work that way, then the network class should poll on a
     timer so the net effect it appears that the network class just "has" the info.
     NY4I 27-Nov-2021
   }
   logger.Trace('[pFactoryRadio] Entering polling procedure');
   ro := rig^.tFactoryObject;
   linkWasUp := False;
   lastPollTick := 0;
   lastHeartbeatTick := 0;
   lastRITXITTick := 0;
   retry := TRadioLinkRetry.Create(RECONNECT_INITIAL_DELAY, RECONNECT_MAX_DELAY,
                                  AUTH_RETRY_DELAY, REFUSED_RETRY_MAX_DELAY);
   handshakeStuckSinceTick := 0;
   loggedNoConnInfo := False;

   // Keep polling thread alive until stop is requested (e.g. on Reset Radio Ports)
   (* ...OR UNTIL THE SLOT NO LONGER HOLDS THIS RADIO.  ShutDownRadioInterface
     leaks a radio whose poller did not stop in time rather than free it under
     the thread (issue #104), clears the slot, and only then withdraws the stop
     request -- so when this thread's blocked call finally returns, it must
     not carry on polling a radio the slot has let go of, beside the new
     radio's own thread.  The slot's pointer is read without a lock; the worst
     a stale read costs is one more pass on a radio that is still alive. *)
   while (not rig^.PollingStopRequested) and (rig^.tFactoryObject = ro) do
      begin
      try
         if ro.IsConnected then
            begin
            // Stuck-handshake detector: IsConnected is the loose "transport is doing
            // something" check that stays True throughout the multi-step Icom
            // handshake (WaitingForHere/WaitingForReady/WaitingForLogin/etc.).
            // If we sit in that limbo too long -- e.g. the radio was off when our
            // initial AYH packet was sent, and the transport doesn't auto-retry --
            // force a Disconnect so the else-branch fires Connect() again with
            // a fresh handshake.  Without this, the polling thread spins forever
            // in the connected branch sending CI-V commands that fail with
            // "stream not open" until the operator manually intervenes.
            //
            // Gated on CanRecycleOnStuckHandshake so we only force-recycle for
            // radios where it actually fixes things.  Flex returns False because
            // its IsOperational drops when SmartSDR closes (TCP is fine, slice
            // is gone) -- recycling TCP wouldn't help and would just churn.
            if (not ro.IsOperational) and ro.CanRecycleOnStuckHandshake then
               begin
               if handshakeStuckSinceTick = 0 then
                  begin
                  handshakeStuckSinceTick := GetTickCount64
                  end
               else if (GetTickCount64 - handshakeStuckSinceTick) > HANDSHAKE_STUCK_MS then
                  begin
                  logger.Warn('[pFactoryRadio] %s handshake stuck (IsConnected but not IsOperational) for >%d ms; forcing Disconnect for retry',
                     [rig^.RadioName, HANDSHAKE_STUCK_MS]);
                  handshakeStuckSinceTick := 0;
                  try
                     ro.Disconnect;
                  except
                     on E: Exception do
                        begin
                        logger.Debug('[pFactoryRadio] Forced Disconnect raised: %s - %s', [E.ClassName, E.Message]);
                        end;
                  end;
                  // Brief sleep so the next iteration sees the new state cleanly,
                  // then loop -- the else-branch will reset linkWasUp and
                  // schedule the reconnect via the existing backoff path.
                  Sleep(100);
                  Continue;
                  end;
               end
            else
               begin
               handshakeStuckSinceTick := 0;  // operational, or this radio doesn't recycle on stuck
               end;

            (* KEEP-ALIVE AND SILENCE (issue 6).  Every radio is asked; only a
              radio that declares a keep-alive interval or a silence limit does
              anything (uTestRadioKeepAlive lists which), and the policy is the radio's (MaintainKeepAlive).
              True means the radio found its link silent and dropped it: loop,
              exactly as the stuck-handshake drop above does, so the
              disconnected branch reconnects through the existing back-off. *)
            if ro.MaintainKeepAlive then
               begin
               Sleep(100);
               Continue;
               end;

            (* THE LINK IS UP -- and for this radio's own definition of up, which
              is what makes the credentials provably accepted.  Gated on
              IsOperational: see the note on linkWasUp. *)
            if ro.IsOperational and (not linkWasUp) then
               begin
               logger.trace('[pFactoryRadio] Radio connected � querying initial freq/mode/state');
               linkWasUp := True;

               (* TWO PIECES OF STATE, EACH ASKED OF ITS OWNER, AND THE
                 DIFFERENCE MATTERS.

                 The POLICY object is per-attempt and per-thread: NoteLinkUp
                 clears its auth latch and puts the back-off back to the
                 initial interval.  It cannot be asked whether anything is on
                 SCREEN, because the failure may have been displayed by the
                 polling thread this one REPLACED -- which is the usual case,
                 since fixing a password rebuilds the radio.

                 SO THE SCREEN IS ASKED OF THE PANEL, which outlives both --
                 through ClearRadioLinkFailure's return value.  It used to be
                 asked of a flag on the slot (rig^.LinkFailureShown), which was
                 a boolean kept beside a control to say what the control could
                 not be asked; a per-owner panel can be asked. *)
               if retry.RefusalTries > 0 then
                  begin
                  logger.Info('[pFactoryRadio] %s: the server now accepts the connection; it had refused %d tries with "%s"',
                              [rig^.RadioName, retry.RefusalTries, retry.RefusalReason]);
                  end;
               retry.NoteLinkUp;

               (* ASK THE PANEL, DO NOT REMEMBER FOR IT.  This was
                 `if rig^.LinkFailureShown then ... Clear`, and the clear is
                 unconditional now: it is this radio's own panel, so clearing
                 one that is already empty costs a comparison and can affect
                 nothing else.  What the return value buys is the LOG LINE --
                 only a clear that actually changed something is a recovery
                 worth reporting. *)
               if ClearRadioLinkFailure(rig) then
                  begin
                  logger.Info('[pFactoryRadio] %s connected after an earlier link failure -- clearing the message',
                              [rig^.RadioName]);
                  end;
               (* Clears the alert colour, and it is the STRICT gate that says so:
                 this block is now reached only when ro.IsOperational, so there is
                 no longer any way to clear the alert mid-handshake.  The warning
                 that stood here -- "do not clear unconditionally, IsConnected
                 stays True throughout the Icom handshake" -- is what moving this
                 whole block onto IsOperational settled.  SetRadioAlertState is a
                 no-op when the state has not changed, and the per-iteration check
                 further down is what covers a link that goes bad later. *)
               SetRadioAlertState(not ro.IsOperational);

               // For serial radios that poll frequency directly (K4/K3-style), honour the
               // radio's own FREQUENCY POLL RATE (its definition's frequencyPollRate,
               // default 10ms, range 10-1000ms; per radio since issue 235 step 3). NOT for
               // the Icom (honorsFreqPollRate=False): its PollRadioState
               // is a heavy multi-command CI-V state query (RIT/XIT/split/TX) and frequency
               // arrives via CI-V transceive, so a 10ms cadence enqueues ~500 CI-V cmds/sec
               // and permanently floods the rate-limited send queue (25ms/command) -- keep
               // the Icom's own 1s pollingInterval.
               if ro.requiresPolling and ro.UsesSerialLink and ro.honorsFreqPollRate then
                  begin
                  ro.pollingInterval := ClampFrequencyPollRate(rig^.FrequencyPollRate);
                  logger.Debug('[pFactoryRadio] Serial polling interval set to %dms (FREQUENCY POLL RATE)',
                               [ro.pollingInterval]);
                  end;

               // Query freq and mode directly from the polling thread.
               // The OnInitialPollSeeding timer window is created on this thread, which has
               // no Win32 message pump (it only calls Sleep), so WM_TIMER is never dispatched
               // and the timer callback never fires. Querying here guarantees the display
               // updates on every connect/reconnect without the user needing to touch the VFO.
               if Assigned(ro) then
                  begin
                  logger.Debug('[pFactoryRadio] Querying initial freq/mode');
                  ro.QueryActiveVFO;      // $07 $D2 � must be first so FActiveVFO is set before mode routing
                  ro.QueryVFOAFrequency;
                  ro.QueryVFOBFrequency;
                  ro.QueryMode;           // $04 � active VFO mode ? routed to FActiveVFO slot
                  ro.QueryVFOAMode;       // $26 $00 � inactive VFO A mode (when VFO B is active)
                  ro.QueryVFOBMode;       // $26 $01 � VFO B mode + data mode
                  end;

               // Poll the remaining states that transceive does not push
               if Assigned(ro) and ro.requiresPolling then
                  begin
                  logger.Debug('[pFactoryRadio] Querying initial RIT/XIT/split/TX');
                  ro.PollRadioState;
                  end;

               // CW speed on initial connection:
               // - CWSpeedSync OFF: program is master � push CodeSpeed to radio so they agree.
               // - CWSpeedSync ON:  radio is master � do NOT push; leave the radio's speed alone.
               //   The $14 $0C query sent during connect will return ro.CWSpeed, and the
               //   polling loop below (ro.CWSpeed -> CodeSpeed sync) will apply it on the
               //   first cycle that sees a valid response.
               if not rig^.CWSpeedSync and (CodeSpeed >= 6) and Assigned(ro) then
                  begin
                  logger.Debug('[pFactoryRadio] CWSpeedSync off � pushing program speed %d WPM to radio', [CodeSpeed]);
                  ro.SetCWSpeed(CodeSpeed);
                  end;

               // StartupCommand: configured per-radio in the .cfg file, handed to
               // the radio object at construction and sent ONCE, here, because
               // this is where a network radio is first known to be connected --
               // its Connect returns before the link is up.  The once-only guard
               // now lives on the RADIO (TFactoryRadioBase.FStartupCommandSent),
               // not on the legacy RadioObject, so both transports share one
               // implementation and Reset Radio Ports still re-arms it by
               // rebuilding the radio.  Issue #436.
               end;

            // Deliberately OUTSIDE the link-came-up block above.  The radio
            // holds the command for STARTUP_COMMAND_SETTLE_MS after the link comes
            // up, because a just-powered-on rig answers CAT before it is ready to
            // act on anything (bench-proven on a K3, 2026-08-01: sent at the first
            // good response and silently dropped, accepted on a Reset Radio Ports
            // seconds later).  That settle can only elapse if we keep asking, so
            // this runs every poll cycle.  SendStartupCommand self-guards, so it
            // is one boolean test once the command has gone out.
            if Assigned(ro) then
               begin
               ro.SendStartupCommand;
               end;

            // HamLib Direct: short sleep so FNeedsPoll is checked promptly when
            // an async callback fires. Every other radio ticks at its own
            // FREQUENCY POLL RATE -- the cadence at which what the driver knows
            // (polled or pushed) is published to the program. It was the one
            // station-wide rate until issue 235 step 3; each definition was
            // seeded from it, so the tick is unchanged until the operator edits
            // a radio's rate.
            if Assigned(ro) and (ro is THamLibDirect) then
               begin
               Sleep(50)
               end
            else
               begin
               Sleep(ClampFrequencyPollRate(rig^.FrequencyPollRate));
               end;

            // Auth failure may happen asynchronously during handshake.
            // IsConnected can still be True if Disconnect couldn't complete
            // (Indy self-deadlock), so check AuthFailed explicitly.
            (* DO NOT Break.  This used to leave the polling thread, which meant
              the radio was condemned until the operator restarted TR4W or ran
              Reset Radio Ports -- NY4I, IC-9700 over LAN, 2026-09-24: he fixed
              the password, saved, and nothing ever tried again.

              Drop the link and fall into the disconnected branch instead; the
              auth arm there backs off and retries.  linkWasUp is left for
              that branch to notice: a radio that HAD been operational gets the
              normal disconnect housekeeping (blank the frequency, re-arm the
              startup command), and one rejected before it ever came up has
              nothing to blank and no startup command to re-arm. *)
            if Assigned(ro) and ro.AuthFailed then
               begin
               ReportAuthFailure;
               try
                  ro.Disconnect;
               except
                  on E: Exception do
                     begin
                     logger.Debug('[pFactoryRadio] Disconnect after auth failure raised: %s - %s',
                                  [E.ClassName, E.Message]);
                     end;
               end;
               Continue;
               end;

            // HamLib Direct: drain user commands first on every cycle (max 50ms latency),
            // then poll when an async callback fired or the heartbeat interval elapsed.
            // Set HAMLIB ASYNC ONLY = TRUE in cfg to disable the heartbeat and only
            // poll on async callbacks � useful for testing whether transceive is working.
            (* Every radio is asked; only a driver that queues operator commands
              for this thread does anything (issue 215). *)
            if Assigned(ro) then
               begin
               ro.DrainUrgentQueue;
               end;

            if Assigned(ro) and (ro is THamLibDirect) then
               begin
               if InterlockedExchange(THamLibDirect(ro).FNeedsPoll, 0) <> 0 then
                  begin
                  if TR4W_HAMLIB_DEBUG then
                     begin
                     logger.Info('[pFactoryRadio] HamLib poll triggered by ASYNC callback');
                     end;
                  THamLibDirect(ro).SendPollRequests;
                  lastHeartbeatTick := GetTickCount64;
                  end
               else if not TR4W_HAMLIB_ASYNC_ONLY and
                       (GetTickCount64 - lastHeartbeatTick >= LongWord(ro.pollingInterval)) then
                  begin
                  if TR4W_HAMLIB_DEBUG then
                     begin
                     logger.Info('[pFactoryRadio] HamLib poll triggered by HEARTBEAT (%dms)',
                                 [ro.pollingInterval]);
                     end;
                  THamLibDirect(ro).SendPollRequests;
                  lastHeartbeatTick := GetTickCount64;
                  end;

               // RIT/XIT slow poll � every 5000ms independently of the main heartbeat.
               // rig_get_rit/xit trigger $07 D0 side-effects in HamLib's Icom driver
               // which dismiss front-panel menus; polling infrequently keeps them usable.
               if GetTickCount64 - lastRITXITTick >= 5000 then
                  begin
                  THamLibDirect(ro).SendRITXITPoll;
                  lastRITXITTick := GetTickCount64;
                  end;
               end
            // For radios that require active polling (Icom, etc.), call PollRadioState
            // Throttled by pollingInterval (e.g. 500ms for network Icom)
            else if Assigned(ro) and ro.requiresPolling then
               begin
               if (GetTickCount64 - lastPollTick >= LongWord(ro.pollingInterval)) then
                  begin
                  // MEASURED, K3S over serial at 38400, 2026-08-09, with a
                  // standalone harness (tools/k3watch.py) so TR4W was not in
                  // the path.  Command -> the radio REPORTING the new state:
                  //
                  //   poll during TX          TX; ->tx    RX; ->rx
                  //   IF; only, paced         125-146 ms   88-124 ms
                  //   4 commands, paced*      406 ms       672 ms
                  //   4 commands, waiting
                  //     for EVERY reply       282 ms       609 ms
                  //   (*released on the first reply -- what the gate below does)
                  //
                  // Read the last two rows together: waiting for every reply
                  // instead of the first buys 63 ms.  The 500 ms between row 1
                  // and row 3 is the radio's own CAT processing, and the only
                  // variable is how many commands it was asked for -- roughly
                  // 125 ms per command WHILE TRANSMITTING.  An unkey waits
                  // behind whatever is already in the radio's buffer, and no
                  // amount of pacing changes what is already there.
                  //
                  // So this gate is worth having and worth NOT extending: it
                  // stops backlog growing without bound, which is what turned a
                  // 100 ms unkey into 1200 ms.  Making it wait for the last
                  // reply of a multi-command poll was measured and rejected --
                  // 63 ms, in exchange for every driver having to declare how
                  // many replies its poll expects, which Icom CI-V and the
                  // binary Yaesus cannot cleanly answer.
                  //
                  // The lever that DOES work is asking for less while
                  // transmitting, and that is a question about what the
                  // operator can change mid-transmission, not a tuning knob.
                  // Reducing the Elecraft poll to 'IF;' was tried and reverted:
                  // the operator can move VFO B while the radio is transmitting
                  // (NY4I), so a poll that cannot see it shows a frequency the
                  // radio is not on.
                  //
                  // ONE OUTSTANDING POLL AT A TIME.  This loop used to fire every
                  // pollingInterval regardless of whether the radio had answered
                  // the last one, so a radio slower than the interval piled up
                  // backlog in its OWN CAT input buffer -- and a radio gets
                  // slower exactly when it is transmitting.  A K3S measured on
                  // the bench unkeyed in 99 ms when paced and 820 ms when flooded
                  // at this loop's rate: the RX; was queued behind poll commands
                  // we had already sent.  See TFactoryRadioBase.PollOutstanding.
                  if ro.PollOutstanding then
                     begin
                     // Skip this cycle.  Deliberately WITHOUT touching
                     // lastPollTick, so the next poll goes the instant the radio
                     // answers rather than waiting out another whole interval.
                     end
                  else
                     begin
                     ro.MarkPollSent;
                     ro.PollRadioState;
                     lastPollTick := GetTickCount64;
                     end;
                  end;
               end;

            // Aggregate "main window" status follows the active (RX/operating) VFO.
            // Swap-model radios (K4) return nrVFOA from GetActiveVFO -- unchanged
            // from before. Selectable-model radios (Kenwood FR, Flex) return the
            // receiving VFO, so the main window tracks A/B selection on the radio.
            actVFO := ro.GetActiveVFO;

            // THE BATCH BOUNDARY.  Everything from here to EndStatusPublish below
            // -- the whole CurrentStatus fill and the FilteredStatus copy inside
            // UpdateStatus -- is one coherent update as far as a reader is
            // concerned.  Bracketing only the fill would publish a CurrentStatus
            // that FilteredStatus had not caught up with yet, which is precisely
            // the mismatch a snapshot is supposed to make impossible.
            // try/finally is load-bearing, not defensive habit.  Everything below
            // reads properties off a live radio object and calls the logger; if any
            // of that raised, the version would be left ODD permanently and every
            // reader would spin its full retry budget on every call, for the rest
            // of the session.  An unbalanced seqlock does not fail loudly -- it
            // quietly degrades to "always contended".
            BeginStatusPublish(rig);
            try
            rig^.CurrentStatus.Freq := ro.frequency[actVFO];
            rig^.CurrentStatus.Band := GetTR4WBandFromNetworkBand(ro.band[actVFO]);
            GetTRModeAndExtendedModeFromNetworkMode(ro.mode[actVFO],rig^.CurrentStatus.Mode,rig^.CurrentStatus.ExtendedMode);
            rig^.CurrentStatus.RITFreq :=  ro.RITOffset[actVFO];
            rig^.CurrentStatus.Split := ro.IsSplitEnabled;
            rig^.CurrentStatus.RIT := ro.IsRITOn[actVFO];
            rig^.CurrentStatus.XIT := ro.IsXITOn[actVFO];
            rig^.CurrentStatus.TXOn := ro.IsTransmitting;
            // Issue #97: the radio's TX-inhibited condition rides with TXOn.
            CaptureTXInhibit(rig^.CurrentStatus, ro);
            if actVFO = nrVFOB then
               begin
               rig^.CurrentStatus.VFOStatus := VFOB
               end
            else
               begin
               rig^.CurrentStatus.VFOStatus := VFOA;
               end;

            // VFO A
            rig.CurrentStatus.VFO[VFOA].Frequency := ro.frequency[nrVFOA];
            GetTRModeAndExtendedModeFromNetworkMode(ro.mode[nrVFOA],rig.CurrentStatus.VFO[VFOA].Mode,rig.CurrentStatus.VFO[VFOA].ExtendedMode);
            rig.CurrentStatus.VFO[VFOA].RIT := ro.IsRITOn[nrVFOA];
            rig.CurrentStatus.VFO[VFOA].XIT := ro.IsXITOn[nrVFOA];
            rig.CurrentStatus.VFO[VFOA].RITFreq := ro.RITOffset[nrVFOA];
            rig.CurrentStatus.VFO[VFOA].Band := GetTR4WBandFromNetworkBand(ro.band[nrVFOA]);
            rig.CurrentStatus.Band := GetTR4WBandFromNetworkBand(ro.band[actVFO]);  // aggregate band follows active VFO

            // VFO B
            rig.CurrentStatus.VFO[VFOB].Frequency := ro.frequency[nrVFOB];
            GetTRModeAndExtendedModeFromNetworkMode(ro.mode[nrVFOB],rig.CurrentStatus.VFO[VFOB].Mode,rig.CurrentStatus.VFO[VFOB].ExtendedMode);
            rig.CurrentStatus.VFO[VFOB].RIT := ro.IsRITOn[nrVFOB];
            rig.CurrentStatus.VFO[VFOB].XIT := ro.IsXITOn[nrVFOB];
            rig.CurrentStatus.VFO[VFOB].RITFreq := ro.RITOffset[nrVFOB];
            rig.CurrentStatus.VFO[VFOB].Band := GetTR4WBandFromNetworkBand(ro.band[nrVFOB]);

            // Sync CW speed from radio ? program (active radio only, when CWSpeedSync enabled)
            // Only the active radio should update CodeSpeed � in SO2R, the inactive radio
            // may have a different speed and would otherwise fight the active radio.
            (* CwCodeSpeedIsUsable (issue 487): 1..High(TCwCodeSpeed). A speed
              the radio reports outside CODE SPEED's own range -- a corrupt CAT
              read -- is not taken as the session's speed. *)
            if rig^.CWSpeedSync and CwCodeSpeedIsUsable(ro.CWSpeed) and (ro.CWSpeed <> CodeSpeed)
               and (rig = ActiveRadioPtr) then
               begin
               logger.Info('[pFactoryRadio] CWSpeedSync: radio speed %d WPM -> CodeSpeed', [ro.CWSpeed]);
               (* THE LIVE VALUE IS SET HERE; THE READOUT IS DRAWN ON THE MAIN
                 THREAD (issue #108).  CodeSpeed is the speed every keyer reads,
                 so it changes at once.  DisplayCodeSpeed assigns
                 pnlCodeSpeed.Caption (and stores SpeedMemory), which this thread
                 must not do -- on Windows that write was a cross-thread
                 SendMessage, the reason the shutdown wait has to pump. *)
               CodeSpeed := ro.CWSpeed;
               RequestMainThreadJob(mtCodeSpeedDisplay);
               end;

            // HamLib Direct skips this � SendPollRequests already logs individual values.
            if TR4W_HAMLIB_DEBUG and not (ro is THamLibDirect) then
               begin
               logger.Info('[pFactoryRadio:%s] pre-UpdateStatus: VFOA=%d VFOB=%d split=%s VFOStatus=%d',
                  [rig^.RadioName,
                   rig.CurrentStatus.VFO[VFOA].Frequency,
                   rig.CurrentStatus.VFO[VFOB].Frequency,
                   BoolToStr(rig.CurrentStatus.Split, True),
                   Ord(rig.CurrentStatus.VFOStatus)]);
               end;

            // Check operational state (e.g. Flex slice 0 validity).
            // TCP may be up while slices are gone (SmartSDR closed); alert in that case too.
            SetRadioAlertState(not ro.IsOperational);

            UpdateStatus(rig);
            finally
            EndStatusPublish(rig);
            end;

            // Announce the freshly-published state to any state-broadcast
            // consumer.  OUTSIDE the seqlock on purpose: an observer calls
            // ReadRadioStatus, and inside the window the version is odd, so it
            // would spin its whole retry budget and then hand back a copy it
            // knows may be torn.
            if Assigned(RadioStatusPublished) then
               begin
               RadioStatusPublished(rig);
               end;
            end
      else
         begin
         // Radio disconnected - attempt reconnection
         SetRadioAlertState(True);  // TCP disconnected
         if linkWasUp then
            begin
            logger.Info('[pFactoryRadio] Radio disconnected, will attempt reconnection');
            linkWasUp := False;
            // Re-arm the startup command.  The reconnect below comes back
            // through the link-came-up transition, which calls
            // SendStartupCommand -- and that self-guards, so without this the
            // command would never be re-sent for the life of the radio object.
            //
            // Re-armed HERE, at the drop, rather than at the reconnect: this is
            // the one place both transports agree the link went away, and doing
            // it here cannot double-send at startup, where there is no prior
            // drop to react to.
            if Assigned(ro) then
               begin
               ro.RearmStartupCommand;
               end;
            // Zero freq in both Current and Previous status.
            // Current: so the display shows blank, not a stale reading.
            // Previous: so UpdateStatus detects a real change when reconnect brings the
            //           actual frequency back (if only Current were zeroed, a reconnect
            //           at the same frequency would produce no StatusChanged event).
            rig.CurrentStatus.Freq := 0;
            rig.CurrentStatus.VFO[VFOA].Frequency := 0;
            rig.CurrentStatus.VFO[VFOB].Frequency := 0;
            rig.PreviousStatus.Freq := 0;
            rig.PreviousStatus.VFO[VFOA].Frequency := 0;
            rig.PreviousStatus.VFO[VFOB].Frequency := 0;
            // Blank the frequency display immediately. FreqToPChar(0) shows "0.000"
            // which is as misleading as the stale value, so write '' directly.
            PostElementText(rig^.FreqElement, '');
            if rig^.tRadioPanelSlot <> 0 then
               begin
               PostPanelText(rig^.tRadioPanelSlot, 102, '');
               PostPanelText(rig^.tRadioPanelSlot, 104, '');
               end;
            (* Resets the back-off -- but NOT one an authentication rejection has
              set, because that rejection is what dropped the link.  This line used
              to be an unconditional assignment and it silently undid the 60 s
              interval the auth arm below had just chosen. *)
            retry.NoteLinkDropped;
            end;

         // Serial radio recovery.  A serial radio "disconnects" because it stopped
         // answering (powered off, cable bump).  Keep the keep-alive poll running
         // -- it lives in the connected branch above, so without this the radio
         // window would stay "lost" forever -- and when the radio replies the
         // reading thread re-stamps liveness and the next iteration clears the
         // alert.  This restores what the legacy serial path had (MarkSerialRead).
         //
         // BUT polling alone is not enough, and the original comment here claimed
         // it was: "the COM port is still open, so there is nothing to reconnect".
         // Bench-disproven on the FT-1000MP (2026-07-27) -- power-cycle the radio
         // and the port stays perfectly healthy (no read exception, every write
         // accepted, polls going out) while the radio answers NOTHING, because a
         // CAT interface that lost power with the radio is only re-initialised
         // when the port is OPENED.  So after a spell of silence, reopen it.
         // Throttled with a backoff: a radio that is simply switched off must not
         // cause the port to be hammered open and closed.
         // Network and HamLib radios (not UsesSerialLink) fall through to the
         // reconnect path.  The name decides, so /dev/ttyUSB0 is serial here too.
         if Assigned(ro) and ro.UsesSerialLink then
            begin
            if ro.requiresPolling and
               (GetTickCount64 - lastPollTick >= LongWord(ro.pollingInterval)) then
               begin
               ro.PollRadioState;
               lastPollTick := GetTickCount64;
               end;

            // The RADIO owns its link recovery -- throttle, backoff and the
            // decision to reopen all live in TFactoryRadioBase.MaintainSerialLink.
            // This loop only ticks it, so no recovery state leaks into the legacy
            // polling unit.
            ro.MaintainSerialLink;

            Sleep(100);   // cadence + CPU-friendly; recovery seen on next IsConnected check
            Continue;
            end;

         (* AN AUTH REJECTION BACKS OFF; IT NO LONGER GIVES UP.

           This arm used to Break, which ended the polling thread -- so the
           radio could not recover from a wrong password without a restart or
           Reset Radio Ports, and neither the transport nor the thread was ever
           coming back on its own.  Keeping the STOP was tempting (hammering a
           radio with bad credentials can lock an account), and what is kept is
           the long interval: a rejection waits AUTH_RETRY_DELAY rather than
           the link back-off, and is reported once rather than once a minute. *)
         (* ro.AuthFailed is MOMENTARY and for some radios already gone: reacting
           to an Icom rejection frees the transport that owns the flag, so this
           read returned False and the 60 s interval was never applied at all.
           The interval now lives on the policy object, which latches the
           rejection -- so this arm only has to report a rejection it can still
           see, and one seen in the connected branch is no longer lost. *)
         if Assigned(ro) and ro.AuthFailed then
            begin
            ReportAuthFailure;
            end;

         (* A SERVER'S REFUSAL WITH A REASON (issue 539). Asked here, in the
           branch that only runs once the link is down, so the reader thread
           has already stored it; the wait below is then the grown one. *)
         if Assigned(ro) then
            begin
            reasonGiven := ro.TakeLinkRefusal;
            if reasonGiven <> '' then
               begin
               ReportLinkRefusal(reasonGiven);
               end;
            end;

         // Attempt to reconnect with exponential backoff.
         // Sleep in short intervals so PollingStopRequested is checked promptly
         // during shutdown (otherwise a 30s sleep blocks ExitProgram).
         //
         // THAT SLICED SLEEP IS ALSO THE INTERRUPT.  Every path that means "the
         // operator changed something about this radio" -- ApplyProfile and
         // Tools/Reset Radio Ports alike -- goes through
         // ShutDownRadioInterface, which sets PollingStopRequested and waits for
         // this thread; the replacement radio object then gets a brand-new
         // polling thread that connects at once.  So a credential change is
         // noticed within 250 ms of the request, whatever the back-off had
         // reached, and no separate wake object is needed for it.
         sleepRemaining := retry.DelayMs;
         while (sleepRemaining > 0) and (not rig^.PollingStopRequested) do
            begin
            if sleepRemaining > 250 then
               begin
               Sleep(250);
               end
            else
               begin
               Sleep(sleepRemaining);
               end;
            Dec(sleepRemaining, 250);
            end;
         if rig^.PollingStopRequested then
            begin
            (* THE TWO WAYS OUT OF THE WAIT SAY WHICH ONE HAPPENED.  An
              operator cannot otherwise tell "my change woke it" from "the
              timer happened to expire", and after an auth failure those are a
              minute apart.  This is the WOKEN one: something asked the radio
              to stop, which in this program always means it is being rebuilt
              with new settings. *)
            logger.Info('[pFactoryRadio] %s reconnect wait INTERRUPTED after %d of %d ms -- the radio is being reconfigured',
                        [rig^.RadioName, retry.DelayMs - sleepRemaining, retry.DelayMs]);
            Break;
            end;

         if retry.AuthRejected then
            begin
            (* And this is the TIMED-OUT one. *)
            logger.Info('[pFactoryRadio] %s retrying after authentication failure (waited %d ms)',
                        [rig^.RadioName, retry.DelayMs]);
            end;

         // Issue #968 -- a network radio with no IP address or a 0 TCP port has
         // nothing to connect to.  ro.Connect would just return -1 every cycle
         // (the port=0 / address=0 guards in TFactoryRadioBase.Connect) and flood the
         // log once per second.  Idle quietly until the operator supplies the
         // connection info; log the reason once so it is still discoverable.
         if (rig^.RadioTCPPort = 0) or (Length(rig^.IPAddress) = 0) then
            begin
            if not loggedNoConnInfo then
               begin
               logger.Warn('[pFactoryRadio] %s has no IP address/TCP port configured -- not attempting to connect until set',
                  [rig^.RadioName]);
               loggedNoConnInfo := True;
               end;
            Continue;
            end;
         loggedNoConnInfo := False;

         try
            logger.Info('[pFactoryRadio] Reconnection attempt (delay: %dms)', [retry.DelayMs]);
            ro.Connect;

            // Connect only initiates the handshake (sends AYH for Icom, opens TCP for K4).
            // IsConnected will be True on the next loop iteration once the handshake completes.
            // The connected branch (above) handles initial polling and CW speed sync at that point.
         except
            on E: Exception do
               begin
               logger.Debug('[pFactoryRadio] Reconnection failed: %s - %s', [E.ClassName, E.Message]);
               retry.NoteAttemptFailed;
               end;
         end;
         end;
      except
         on E: EAbstractError do
            begin
            logger.Error('[pFactoryRadio] ABSTRACT ERROR: %s at address %p', [E.Message, ExceptAddr]);
            logger.Error('[pFactoryRadio] This indicates a missing method implementation in the radio class');
            (* The re-raise ends this thread, so this is the one exit that is not
              the bottom of the procedure. *)
            FreeAndNil(retry);
            raise;  // Re-raise so user sees the dialog
            end;
         on E: Exception do
            begin
            logger.Error('[pFactoryRadio] Exception in polling loop: %s - %s', [E.ClassName, E.Message]);
            Sleep(1000);  // Avoid tight loop on repeated errors
            end;
      end;  // end of try-except
      end;  // end of while True loop iteration

   FreeAndNil(retry);
end;

(* THE LEGACY SERIAL READ PATH IS DELETED (2026-09-07).

  ReadFromCOMPort, ReadFromCOMPortRaw and ReadFromSerialPort lived here,
  and NOTHING CALLED ReadFromCOMPort -- the only textual mentions left were
  inside log messages. The other two were reachable only from it, and the
  fourth arm, ReadFromCOMPortOnEvent, is DEFINED NOWHERE AT ALL: its one
  call sits inside {$IF MASKEVENT}, and MASKEVENT is False, which is how a
  call to a function that does not exist never broke the build.

  They were the last of the per-model serial path Track E removed in
  August; the factory reads through TSerialPort now. They were also every
  raw serial API left in this unit -- ReadFile, ClearCommError, PurgeComm --
  and there was never a serial WRITE here at all. *)

procedure ClearRadioPanel(rig: RadioPtr);
begin
   { The handle is read from the radio each time rather than held in an HWND
     local. Lint-Win32Dialogs counts the TYPE, and this routine adds no Win32
     surface -- the same PostPanelText the painter already uses. A baseline
     raised for a variable is a baseline raised for nothing. }
   if rig.tRadioPanelSlot <> 0 then
      begin
      PostPanelText(rig.tRadioPanelSlot, 102, '');   // VFO A
      PostPanelText(rig.tRadioPanelSlot, 104, '');   // VFO B
      PostPanelText(rig.tRadioPanelSlot, 105, '');
      PostPanelText(rig.tRadioPanelSlot, 106, '');
      PostPanelText(rig.tRadioPanelSlot, 120, '');   // RIT
      end;

   { The main window's frequency row -- HANDED OVER, not written, because this
     is reachable from the polling thread. See uPanelUpdate. }
   PostElementText(rig^.FreqElement, '');
end;

procedure ClearRadioStatus(rig: RadioPtr);
begin
   logger.debug('Entered ClearRadioStatus');
   {
     if rig.FilteredStatus.TXOn then
     begin
       tPTTStatus := PTT_OFF;
       PTTStatusChanged;
     end;
   }
   FillChar(rig^.CurrentStatus, SizeOf(rig^.CurrentStatus), 0);
   FillChar(rig^.FilteredStatus, SizeOf(rig^.FilteredStatus), 0);
   rig.CurrentStatus.Mode := NoMode;
   rig.FilteredStatus.Mode := NoMode;
   rig.LastDisplayedFreq := 0;
end;

procedure UpdateStatus(rig: RadioPtr);
var
   StatusChanged: boolean;
begin
  //  logger.Trace('UpdateStatus called for %s', [rig.RadioName]);
   // Was a byte scan over SizeOf(RadioStatusRecord), which also compared the
   // record's alignment padding -- memory no field owns.  It happened to work,
   // and it is one managed field away from reporting a change on every poll
   // forever.  LogRadio.RadioStatusDiffers compares named fields; the reasoning
   // is on its declaration and test/unit/uTestRadioStatus.pas pins it.
   //
   // Equivalence was not assumed: test/integration/run-status-trace.ps1 records
   // every decision this routine makes, and the trace is byte-identical across
   // the swap.
   StatusChanged := RadioStatusDiffers(rig.CurrentStatus, rig.PreviousStatus);

   //if StatusChanged = True then
   if (StatusChanged) or
      ((UDPBroadcaster.Enabled(usRadio)) and
       (SecondsBetween(Now, dtLastUDPRadio) > 10) ) then
      begin
      if Assigned(RadioStatusTrace) then
         begin
         // Distinguish the two reasons for taking this branch: a real state
         // change, versus the 10-second UDP heartbeat republishing an
         // unchanged status.  A trace that conflated them would look
         // different every run purely because of wall-clock timing.
         if StatusChanged then
            begin
            RadioStatusTrace(rig, rseChanged);
            end
         else
            begin
            RadioStatusTrace(rig, rsePeriodic);
            end;
         end;
      DisplayCurrentStatus(rig); // Update the Radio Window only
      rig.FilteredStatusChanged := True;
      end
   else
      begin
      if rig.FilteredStatusChanged then
         begin
         rig.FilteredStatus := rig.CurrentStatus;
         if Assigned(RadioStatusTrace) then
            begin
            RadioStatusTrace(rig, rseFiltered);
            end;
         ProcessFilteredStatus(rig);
         rig.FilteredStatusChanged := False;
         (* ISSUE #97, TRIGGER 2: the SETTLED status moved -- TX on or off, or
           the radio's TX-inhibit condition -- so the alert is reviewed on the
           main thread, from this same snapshot.  This thread touches no
           control (issue #108). *)
         RequestMainThreadJob(mtTXInhibitAlert);
         end;
      end;
   rig.PreviousStatus := rig.CurrentStatus;
end;

procedure ProcessFilteredStatus(rig: RadioPtr);
var
   dif: integer;
begin
   if rig.CurrentStatus.Mode = CW then
      if IsCWByCATActive(rig) then
         begin
         // Latch that the radio really is transmitting.  Without this, the
         // TX-off test below races the rig: the keyer abort TR4W sends before
         // a message is 'KY <abort>;RX;', which puts the radio in RECEIVE, and
         // the message follows within milliseconds -- so a poll arriving
         // before the rig keys up reports TX off and the message is declared
         // finished before it began.  Bench, NY4I 2026-08-01: an F4 armed a
         // 4622 ms window at 38.298 and the poll thread cleared it at 38.466,
         // 168 ms later, firing tStartAutoCQ and resuming polling straight
         // into the keying.  The operator heard no CW.
         if rig.FilteredStatus.TXOn then
            begin
            rig.CWByCAT_SawTX := True;
            end;
         // Only believe "TX off means done" once we have SEEN it transmit.
         // A radio that cannot report TX status never sets the latch and is
         // ended by tmrCWByCAT instead -- which is what it already relied on.
         if (not rig.FilteredStatus.TXOn) and rig.CWByCAT_SawTX then
            begin
            if rig.CWByCAT_Sending then
               // ny4i Moved under this If to only perform when we are sending
               begin
               logger.trace('rig.CWByCAT_Sending set to FALSE - %s (%s)',
                        [rig.RadioName, RadioTypeToken(rig.RadioModel)]);
               rig.CWByCAT_Sending := false;
               (* THE STATE IS SET HERE; THE TIMER AND THE RETURN TO CQ RUN ON
                 THE MAIN THREAD (issue #108).  rig.tmrCWByCAT is an LCL TTimer
                 (ny4i Issue 153: stop it so it does not fire for a message
                 already over) and ReturnInCQOpMode drives the call window and
                 sends a message -- neither is this thread's to touch.  The job
                 stops the timer of any radio no longer sending, then returns
                 to CQ if that was decided here. *)
               if rig.CheckAutoCallTerminate then
                  begin
                  DebugMsg('rig.CheckAutoCallTerminate is true - Enter ReturnInCQMode');
                  InterlockedExchange(gCWByCATReturnToCQ, 1);
                  end;
               RequestMainThreadJob(mtCWByCATMessageEnded);
               end;
            end;
         end;
   // move location of variable dif assignment so it is used for both active and inactive radios K0TI 12/19/2020
   dif := Abs(rig.FilteredStatus.Freq - rig.LastDisplayedFreq);
   if rig = ActiveRadioPtr then
      begin
      if rig.LastDisplayedFreq <> 0 then
         if dif > Settings.AutoSap.Sensitivity then
            if dif <= 10000 then
               if Settings.AutoSap.Enable and
                  // Issue #795 vs bandmap: #795 made a MANUAL dial QSY clear
                  // the call/exchange in S&P.  But a COMMANDED QSY (bandmap
                  // double-click, spot click, typed freq) also moves the VFO
                  // and may have just placed a call -- don't clobber it.
                  // SetRadioFreq records the commanded VFO-A freq; treat this
                  // as a manual tune (and clear) only if we landed FAR from
                  // the last commanded freq.
                  (Abs(rig.FilteredStatus.Freq - rig.tCommandedQSYFreq) > Settings.AutoSap.Sensitivity) then // n4af 4.44.10
                 // if OpMode = CQOpMode then    // 4.139.3
                  begin
                  // Was seven statements inline on THIS thread.  See
                  // RunSwitchToSearchAndPounce at the top of the
                  // implementation for what they are and why they moved.
                  (* WSJT-X MOVES THE DIAL ITSELF to make room for its
                    transmission (Fake It / split) and back afterwards: a move of
                    a few hundred Hz at the start and end of every TX of a QSO,
                    which cleared the call WSJT-X had just put in the window
                    (NY4I, 2026-11-25).  While WSJT-X is running a QSO, a move of
                    this size is not the operator tuning away. *)
                  if WSJTXState.Driving(WSJTX_DRIVING_WINDOW_MS) then
                     begin
                     logger.debug('[AutoSAP] dial moved %d Hz while WSJT-X is ' +
                                  'running a QSO: not leaving CQ, call kept',
                                  [dif]);
                     end
                  else
                     begin
                     RequestMainThreadJob(mtSwitchToSearchAndPounce);
                     end;
                  end;
      if rig.CurrentStatus.TxOn then
         begin
         rig.tPTTStatus := PTT_ON;
         end
      else
         begin
         rig.tPTTStatus := PTT_OFF;
         end;
      pTTStatusChanged;
      if rig.FilteredStatus.Freq = 0 then
         begin
         Exit;
         end;
      if rig.FilteredStatus.Band = NoBand then
         begin
         logger.debug('ProcessFilteredStatus:Radio %s] rig.FilteredStatus.Band = NoBand', [rig.RadioName]);
         logger.debug('ProcessFilteredStatus:Radio %s] rig.FilteredStatus.freq = %d', [rig.RadioName,rig.FilteredStatus.Freq]);
         end;
      logger.Trace('[ProcessFilteredStatus] rig=%s, ' +
                   'BandMemory=%d, FS.Band=%d, ' +
                   'ModeMemory=%d, FS.Mode=%d, ' +
                   'FS.Freq=%d, ActiveBand(before)=%d, ActiveMode(before)=%d',
                   [rig.RadioName, Ord(rig.BandMemory), Ord(rig.FilteredStatus.Band),
                    Ord(rig.ModeMemory), Ord(rig.FilteredStatus.Mode),
                    rig.FilteredStatus.Freq, Ord(ActiveBand), Ord(ActiveMode)]);
      // Guard: NoBand/NoMode are sentinels meaning "not yet reported by radio".
      // Never propagate them into ActiveBand/ActiveMode; they would corrupt the
      // bandmap, dupe sheet, and multiplier displays until the next valid poll.
      if (rig.FilteredStatus.Band <> NoBand) and
         (rig.FilteredStatus.Mode <> NoMode) and
         ((rig.BandMemory <> rig.FilteredStatus.Band) or
          (rig.ModeMemory <> rig.FilteredStatus.Mode)) then
         begin
         // INFO, not trace: this is the ONE place the main window's band
         // and mode change, and when the display jumps the first question
         // is always "which radio said so, and off what frequency".  A
         // trace-level line does not answer it, because nobody is running
         // at trace when the glitch happens (NY4I, 2026-08-08: a corrupt
         // CI-V frame moved the band mid-QSO and only the raw hex dump
         // could explain it afterwards).
         logger.Info('[Band/Mode] %s -> band %d->%d, mode %d->%d, at %d Hz',
                     [rig.RadioName,
                      Ord(ActiveBand), Ord(rig.FilteredStatus.Band),
                      Ord(ActiveMode), Ord(rig.FilteredStatus.Mode),
                      rig.FilteredStatus.Freq]);
         ActiveBand := rig.FilteredStatus.Band;
         ActiveMode := rig.FilteredStatus.Mode;
         VisibleDupeSheetChanged := True;

         // The six display calls that were here run on the main thread now --
         // see RunBandModeDisplay.  The two assignments above stay put: they
         // are model state, not display, and deferring them would change when
         // the rest of the program sees the band change.
         RequestMainThreadJob(mtBandModeDisplay);
         end;

      (* A mode change at an unchanged frequency follows too -- see
        uBandMapOrder.BandMapFollowsRadio (NY4I, 2026-11-22). *)
      if BandMapFollowsRadio(dif, rig.FilteredStatus.Freq,
                             BandMapCursorFrequency,
                             BandMapMode <> ActiveMode) then
         // Gav 4.47.4 #015
         begin
         (* The call window is the main thread's (issue #108): publish the
           frequency and ask; the job reads the latest one. *)
         InterlockedExchange(gCallOnFrequencyHz, rig.FilteredStatus.Freq);
         RequestMainThreadJob(mtBandMapCallOnFrequency);
         BandMapCursorFrequency := rig.FilteredStatus.Freq;
         SetBandMapBandMode(ActiveBand, ActiveMode, 'active radio poll');
         SpotsList.RequestRepaint; // the VFO moved -- a VIEW change, not a list change; coalesced via the 250ms timer � avoids flash on every VFO poll
         end;
      end
   else
      begin // Inactive Radio Processing

      if Settings.Operating.TuneAltDEnable then
         begin
         (* TuneDupeCheck writes the call window and takes the focus -- the
           main thread's (issue #108).  Latest frequency only. *)
         InterlockedExchange(gTuneDupeFrequencyHz, rig.FilteredStatus.Freq);
         RequestMainThreadJob(mtTuneDupeCheck);
         end;

      if (rig.BandMemory <> rig.FilteredStatus.Band) or (rig.ModeMemory <>
         rig.FilteredStatus.Mode) then
         begin
         InActiveRadioPtr.UpdateBandOutputInfo(rig.FilteredStatus.Band,
            rig.FilteredStatus.Mode);
         end;

      //GAV added this section. Changes BandmapBand & Bandmap Mode to follow inactive radio when inactive radio is tuned

      // Issue #908: gate the "follow inactive radio" feature on Settings.So2r.TwoRadioMode.
      // The legacy logwind.pas path checked TwoRadioState <> TwoRadiosDisabled;
      // this Gav-added polling path forgot the SO2R gate, so an inactive radio
      // could mutate the bandmap even with TWO RADIO MODE=FALSE.
      //
      // Guard: also skip if the inactive radio has not yet reported real
      // band/mode (NoBand/NoMode are uninitialized sentinels), which would
      // otherwise blank the active radio's bandmap on first poll.
      if Settings.So2r.TwoRadioMode and
         (rig.FilteredStatus.Band <> NoBand) and
         (rig.FilteredStatus.Mode <> NoMode) and
         (dif > 0) and
         ((rig.FilteredStatus.Freq <> BandMapCursorFrequency) or
          (BandMapMode <> ActiveMode)) and
         (rig.FilteredStatus.Freq <> 0) then
         // Gav 4.47.4 #015
         begin
         SetBandMapBandMode(rig.FilteredStatus.Band, rig.FilteredStatus.Mode,
                            'inactive radio poll');
         VisibleDupeSheetChanged := True;
         BandMapCursorFrequency := rig.FilteredStatus.Freq;
         SpotsList.RequestRepaint; // the VFO moved -- a VIEW change, not a list change; coalesced via the 250ms timer � avoids flash on every VFO poll
         end;

      //GAV End of added

      end;
{$IF tDebugMode}
   {
     if boolean(tPTTStatus) <> rig.FilteredStatus.TXOn then
     begin
       tPTTStatus := PTTStatusType(rig.FilteredStatus.TXOn);
       PTTStatusChanged;
     end;
   }
{$IFEND}
   rig.BandMemory := rig.FilteredStatus.Band;
   rig.ModeMemory := rig.FilteredStatus.Mode;
   rig.LastDisplayedFreq := rig.FilteredStatus.Freq;

end;

procedure DisplayCurrentStatus(rig: RadioPtr);
var
   (* THE PANEL SLOT, and it is an ordinary integer -- TRadioRecord declares
     tRadioPanelSlot: integer and PostPanelText takes one. It was typed HWND,
     which it has not been since the radio panels became designed forms. *)
   h: integer;
   //fa: integer;
begin
   //logger.Debug('Entering DisplayCurrentStatus');
   if rig = ActiveRadioPtr then
      begin
      SendStationStatus(sstBandModeFreq);
      end;
   (* ASKED OF THE BROADCASTER, NOT OF A GLOBAL. Enabled() is emergent --
     it is true when a destination subscribes to the radio stream and the
     master switch is on -- so the operator's Preferences edit reaches
     this the moment it is saved. The global it replaces was written only
     by a config-array row, which is why this path went on broadcasting
     to 127.0.0.1 no matter what the UDP panel said. *)
   if UDPBroadcaster.Enabled(usRadio) then
      begin
      SendRadioInfoToUDP(rig); // ny4i 4.44.9 // Broadcast Radio Info if set
      end;
   //Windows.SetWindowTextA(rig^.FreqWindowHandle, FreqToPChar(rig.CurrentStatus.Freq));
   h := rig.tRadioPanelSlot;   { the PANEL SLOT -- see TRadioRecord }
   //if h = 0 then Exit;
   //tSetWindowRedraw(h,false);
   if rig.CurrentStatus.VFO[VFOA].Frequency <>
      rig.CurrentStatus.previousVFO[VFOA].Frequency then
      begin
      if TR4W_HAMLIB_DEBUG then
         begin
         logger.Info('[DisplayCurrentStatus:%s] VFOA display update: %d ? %d',
            [rig^.RadioName,
             rig.CurrentStatus.previousVFO[VFOA].Frequency,
             rig.CurrentStatus.VFO[VFOA].Frequency]);
         end;
      if h <> 0 then
         begin
         PostPanelText(h, 102,
            string(FreqToPChar(rig.CurrentStatus.VFO[VFOA].Frequency)));
         end;
      // HANDED OVER, NOT WRITTEN.  This runs on the polling thread and the
      // frequency row is an LCL control; see uPanelUpdate.puElement.
      PostElementText(rig^.FreqElement, string(FreqToPChar(rig.CurrentStatus.Freq)));
      end
   else
      begin
      rig.CurrentStatus.previousVFO[VFOA].Frequency :=
         rig.CurrentStatus.VFO[VFOA].Frequency;
      end;
   (*fa := rig.CurrentStatus.VFO[VFOA].Frequency;    // This is so pointless updates do not flicker.
   if fa <> saveVFOAFreq then                      // We need a changed flag so we can check them all.
      begin
      if h <> 0 then
         begin
         SetDlgItemTextA(h, 102, FreqToPChar(fa));
         end;
      PostElementText(rig^.FreqElement, string(FreqToPChar(rig.CurrentStatus.Freq)));
      end
   else
      begin
      saveVFOAFreq := fa;
      end;
      *)
   if rig.CurrentStatus.VFO[VFOB].Frequency <>
      rig.CurrentStatus.previousVFO[VFOB].Frequency then
      begin
      if TR4W_HAMLIB_DEBUG then
         begin
         logger.Info('[DisplayCurrentStatus:%s] VFOB display update: %d ? %d',
            [rig^.RadioName,
             rig.CurrentStatus.previousVFO[VFOB].Frequency,
             rig.CurrentStatus.VFO[VFOB].Frequency]);
         end;
      if h <> 0 then
         begin
         PostPanelText(h, 104,
            string(FreqToPChar(rig.CurrentStatus.VFO[VFOB].Frequency)));
         end;
      //Windows.SetWindowTextA(rig^.FreqWindowHandle, FreqToPChar(rig.CurrentStatus.Freq));
      end
   else
      begin
      rig.CurrentStatus.previousVFO[VFOB].Frequency :=
         rig.CurrentStatus.VFO[VFOB].Frequency;
      end;
   //tSetWindowRedraw(h,true);
   //UpdateWindow(h);
   (* THE RADIO THAT REPORTED IT. This wrote to the ACTIVE radio whichever one
     was polled, so the other radio's TX showed as the active one's, and a CW
     message for the active radio could go out with its PTT not raised. *)
   if rig.CurrentStatus.TXOn then
      begin
      rig.tPTTStatus := PTT_ON;
      end
   else
      begin
      rig.tPTTStatus := PTT_OFF;
      end;

   if rig.CurrentStatus.PrevRITFreq <> rig.CurrentStatus.RITFreq then
      begin
      { $ R A NGECHECKS OFF}
      if h <> 0 then
         begin
         PostPanelText(h, 120, string(RITFreqToPchar(rig.CurrentStatus.RITFreq)));
         end;
      { $ R A NGECHECKS ON}
      rig.CurrentStatus.PrevRITFreq := rig.CurrentStatus.RITFreq;
      end;

   if rig.CurrentStatus.PrevVFOStatus <> rig.CurrentStatus.VFOStatus then
      begin
      if TR4W_HAMLIB_DEBUG then
         begin
         logger.Info('[DisplayCurrentStatus:%s] VFOStatus change: %d ? %d',
            [rig^.RadioName,
             Ord(rig.CurrentStatus.PrevVFOStatus),
             Ord(rig.CurrentStatus.VFOStatus)]);
         end;
      if rig.CurrentStatus.VFOStatus = VFOA then
         begin
         PostPanelEnable(h, 102, True);
         PostPanelEnable(h, 104, False);
         end;
      if rig.CurrentStatus.VFOStatus = VFOB then
         begin
         PostPanelEnable(h, 104, True);
         PostPanelEnable(h, 102, False);
         end;
      if rig.CurrentStatus.VFOStatus = vfoUnknown then
         begin
         PostPanelEnable(h, 104, True);
         PostPanelEnable(h, 102, True);
         end;
      rig.CurrentStatus.PrevVFOStatus := rig.CurrentStatus.VFOStatus;
      end;

   // THESE RUN ON EVERY POLL -- rates go down to 10 ms -- and they were three
   // unconditional cross-thread EnableWindow calls, each of which blocked this
   // radio thread until the UI serviced it. PostPanelEnable coalesces: a value
   // equal to the last one posted is dropped, so a steady state costs nothing
   // and only a real RIT/XIT/SPLIT change reaches the main thread.
   //
   // BY CONTROL ID (121/122/123), not by the handles in rig.RITWndHandle and
   // friends: the panel is an LCL form and its labels have no window handle to
   // pass.  Same three controls, addressed the way the text updates already
   // were.
   if h <> 0 then
      begin
      PostPanelEnable(h, 121, rig.CurrentStatus.RIT);
      PostPanelEnable(h, 122, rig.CurrentStatus.XIT);
      PostPanelEnable(h, 123, rig.CurrentStatus.Split);
      end;

   // Drive the split warning from confirmed radio state, not from CallWindowChange.
   // CallWindowChange fires before CurrentStatus.Split is updated, causing the
   // warning to flicker or appear/disappear at the wrong time in both directions.
   if (rig = ActiveRadioPtr) and
      (rig.PreviousStatus.Split <> rig.CurrentStatus.Split) then
      begin
      (* A STATUS, AND IT IS THE CLEAREST CASE IN THE PROGRAM: a paired
        set-and-clear driven by confirmed radio state, on the polling thread.
        As a notice it was doubly wrong -- it wrote pnlQuickCommand's caption
        directly from a worker thread, and its CLEAR could be beaten by any
        other notice, leaving a split warning up on a radio that is no longer
        split. *)
      (* NOT SetRadioStatus, AND NOT "<name>: " PREFIXED, on purpose: this one
        does NOT go to the radio's own panel.  That panel already shows split as
        an INDICATOR -- its SPLIT flag, control 123, set four statements up --
        so the sentence would be a second spelling of a signal already there,
        in a 100 px label it does not fit.  RadioPanelStatusText returns empty
        for an unprefixed status for exactly this reason, so a panel opened
        while the warning is up shows what an open one shows: the flag.

        THE ONE STRING ON THIS STRIP AT ITS WIDTH LIMIT.  TC_SPLIT_WARN is 34
        characters against roughly 32 that fit, so the trailing "!!!" may clip.
        It is a TRANSLATED constant and is not re-typed here; shortening it
        needs a new one, which is NY4I's call and not worth a held release. *)
      if rig.CurrentStatus.Split then
         begin
         PostStatusText(RadioStatusOwner(rig), TC_SPLIT_WARN)
         end
      else
         begin
         PostStatusText(RadioStatusOwner(rig), '');
         end;
      end;

   // Update VFO A mode label when mode changes (Issue #566)
   { Was rig.ModeVFOAWndHandle <> 0 -- an alias holding the panel's handle,
     assigned on the same line as the panel's own. It only ever meant this. }
   if (rig.tRadioPanelSlot <> 0) and
      (rig.CurrentStatus.VFO[VFOA].ExtendedMode <>
       rig.CurrentStatus.previousVFO[VFOA].ExtendedMode) then
      begin
      // BY CONTROL ID, NOT BY HANDLE.  ModeVFOAWndHandle is GetDlgItem(h, 105)
      // (MainUnit), so naming the id says the same thing and goes through the
      // one seam.  The ANSI-versus-wide note this replaces is moot now: the
      // text is a string and uPanelUpdate owns how it reaches the control.
      PostPanelText(h, 105,
         string(ExtendedModeStringArray[rig.CurrentStatus.VFO[VFOA].ExtendedMode]));
      rig.CurrentStatus.previousVFO[VFOA].ExtendedMode :=
         rig.CurrentStatus.VFO[VFOA].ExtendedMode;
      end;

   // Update VFO B mode label when mode changes (Issue #566)
   { See the VFO A guard above. }
   if (rig.tRadioPanelSlot <> 0) and
      (rig.CurrentStatus.VFO[VFOB].ExtendedMode <>
       rig.CurrentStatus.previousVFO[VFOB].ExtendedMode) then
      begin
      // See the VFO A label above -- GetDlgItem(h, 106) here.
      PostPanelText(h, 106,
         string(ExtendedModeStringArray[rig.CurrentStatus.VFO[VFOB].ExtendedMode]));
      rig.CurrentStatus.previousVFO[VFOB].ExtendedMode :=
         rig.CurrentStatus.VFO[VFOB].ExtendedMode;
      end;

end;

// Serial liveness indicator: set/clear RadioDisconnected for a serial radio and
// repaint the freq/name windows, only on a state transition.  Deliberately
// mirrors the network-side SetRadioAlertState nested in pFactoryRadio -- kept
// separate so this change does not touch the (battle-tested) network polling
// path; unifying the two is a post-Field-Day cleanup.
procedure SetSerialRadioAlertState(rig: RadioPtr; alertOn: boolean);
begin
   if alertOn = rig^.RadioDisconnected then Exit;   // no change -> do not repaint unnecessarily
   rig^.RadioDisconnected := alertOn;
   if alertOn then
      begin
      logger.Info('[SerialLiveness] %s -> alert color ON', [rig^.RadioName]);
      end
   else
      begin
      logger.Info('[SerialLiveness] %s -> alert color OFF', [rig^.RadioName]);
      end;
   RequestMainThreadJob(mtMainWindowElementColors);
   RequestMainThreadJob(mtTXInhibitAlert);    (* as SetRadioAlertState, issue #97 *)
end;

// Update the serial liveness indicator from one read attempt.  Shared by the
// ReadFromCOMPort wrapper and pKenwood2's inline read loop so the logic lives
// in one place.  A good read re-stamps the last-good time and clears the alert;
// a sustained silence (no good read within the timeout) raises it.
procedure MarkSerialRead(rig: RadioPtr; success: boolean);
const
   SERIAL_LIVENESS_TIMEOUT_MS = 3000;   // declare the serial radio "lost" after this much silence
begin
   if success then
      begin
      rig^.tLastValidResponse := GetTickCount64;
      SetSerialRadioAlertState(rig, False);
      end
   else if (GetTickCount64 - rig^.tLastValidResponse) > SERIAL_LIVENESS_TIMEOUT_MS then
      begin
      SetSerialRadioAlertState(rig, True);
      end;
end;

const
   // Local, verbatim copy of the retired global KenwoodRadios taxonomy set
   // (LOGRADIO.InitRadios, deleted 2026-07-30).  This legacy polling path is
   // slated for deletion with the rest of the pre-factory driver code, so it
   // keeps its exact historical membership rather than a registry-derived
   // approximation: the ';' frame-resync check below deliberately covered the
   // Kenwood-CAT TS models plus the FLEX and NOT the Elecrafts, and a protocol
   // (rt = rtKenwood) test would silently add K2/K3/KX3/K4 to it.
   KenwoodRadios: InterfacedRadioTypeSet =
      [TS140, TS440, TS450, TS480, TS570, TS590, TS690, TS850,
       TS870, TS890, TS940, TS950, TS990, TS2000, FLEX];

function BeginPolling(aParameter: Pointer): DWORD; stdcall;
var
   rig: RadioPtr;
begin
   (* A WORKER-THREAD BODY, SO IT HAS TF.TTR4WThreadStart's SHAPE (pointer
     audit P1, 2026-10-16). The parameter is the RadioObject that
     SetUpRadioInterface passed as tCreateThread's aParameter; it was typed
     RadioPtr here, which the untyped thread start never checked. The stack
     was right (stdcall, one argument) but the exit code was whatever EAX
     held. *)
   Result := 0;
   rig := RadioPtr(aParameter);
   (* THE FLAG A SHUTDOWN WAIT CAN SEE.  Set True by SetUpRadioInterface before
     this thread existed; cleared HERE, in a finally, because this routine has
     three exits and a fourth is one edit away.  See RadioObject in LOGRADIO. *)
   try
      logger.debug('Entered BeginPolling');
      ClearRadioStatus(rig);
      rig^.tLastValidResponse := GetTickCount64;   // baseline so the liveness timer can't fire before the first poll
      Sleep(100);  // The polling thread did not start after reset?

      { If the radio is a network interface, we do not care what type of radio as
        the same class gets all the information from the derived radio class type.
        This BeginPolling procedure is fired up as a thread so it may cause some
        strange issues since we have a thread in the network class. TBD
      }
      if rig.tFactoryObject <> nil then
         begin
         pFactoryRadio(rig);
         Exit;   // Nothing else is done here so exit
         end;

      (* REACHING HERE IS A DEFECT, AND IT NOW SAYS SO.

        Every radio that connects has a factory object and left through the Exit
        above. The per-model legacy dispatch that used to follow is long gone, and
        what remained was a PurgeComm on rig^.tCATPortHandle -- the LAST raw
        serial call in this unit, on a handle the factory has not owned since
        Track E, in a branch the comment itself said could no longer be reached.

        Purging a handle nobody opened is not a recovery; it is a silent no-op
        that made the branch look handled. A radio with no factory object cannot
        be polled at all, so the honest response is to report it and stop. *)
      logger.Error('[BeginPolling] radio has no factory object -- it cannot be ' +
                   'polled. This is a defect: every connected radio has one.');
   finally
      rig^.PollingThreadRunning := False;
   end;
end;

procedure PTTStatusChanged;
begin
   if ActiveRadioPtr.tPTTStatus = PTT_ON then
      begin
      tr4w_PTTStartTime := GetTickCount64;
      // PTT ON is a genuine transmit sighting -- latch it, so the PTT-OFF
      // arm below can tell "the message finished" from "the radio has not
      // keyed up yet".  Same latch ProcessFilteredStatus uses; both doors
      // into "CW is over" must agree or the race just moves to the other one
      // (it did: 08d6eb2 fixed only ProcessFilteredStatus and the failure
      // reappeared here -- NY4I, 2026-08-01 16:54).
      ActiveRadioPtr.CWByCAT_SawTX := True;
      end
   else //n4af 04.30.3
      begin
      if ActiveRadioPtr.CurrentStatus.Mode = CW then
         // Only believe PTT-OFF means "done" once the radio has actually been
         // SEEN transmitting this message.  The keyer abort TR4W sends ahead
         // of every interrupting message is 'KY <abort>;RX;' -- the RX drops
         // the rig out of transmit -- and the message follows within
         // milliseconds.  A PTT-off observed in that window ended a message
         // that had not started: an F9 armed an 800 ms window at 15.876 and
         // this cleared it 272 ms later, firing tStartAutoCQ.  The operator
         // heard no CW.
         if IsCWByCATActive and ActiveRadioPtr.CWByCAT_SawTX then
            begin
            ActiveRadioPtr.CWByCAT_Sending := false;
               // If we were sending but the PTT goes off, now reset this.
            logger.trace('[Active] CWByCAT_Sending set to FALSE - %s (%s)',
               [ActiveRadioPtr.RadioName, RadioTypeToken(ActiveRadioPtr.RadioModel)]);
            (* ny4i Issue 153: back to the inactive radio, then tStartAutoCQ
              ("the way autocqresume works is you call this and it checks").
              BOTH ON THE MAIN THREAD (issue #108): the first swaps radios and
              sets the op mode, the second arms an LCL TTimer, and on Windows a
              TTimer enabled from this thread is a SetTimer owned by a thread
              with no message loop (uAppTimers records the same trap for the
              retired atQuickDisplayClear). *)
            InterlockedExchange(gCWByCATResumeAfterTX, 1);
            RequestMainThreadJob(mtCWByCATMessageEnded);
            end;
      if tr4w_PTTStartTime <> 0 then
         begin
         tRestartInfo.riPTTOnTotalTime := tRestartInfo.riPTTOnTotalTime +
            GetTickCount64 - tr4w_PTTStartTime;
         end;
      end;

   (* THE MAIN THREAD DRAWS IT, not this one. tDispalyOnAirTime writes a
     main-window element, and this is the radio polling thread -- see
     mtOnAirTime. *)
   RequestMainThreadJob(mtOnAirTime);

   // STATE, NOT A WIDGET. This ran
   //
   //
   // and it is reached from ProcessFilteredStatus, on the RADIO POLLING THREAD
   // -- a serial reader assigning a control's caption. Now it records the fact
   // and src\ui\lcl\uStateBridge.pas decides what the main window shows, on the
   // main thread. See docs\DISPLAY_STATE_MODEL_PLAN.md.
   //
   // Setting it to what it already is notifies nobody, so the poller re-reading
   // status on every pass costs nothing.
   PublishActivePTT;

   SendStationStatus(sstPTT);
end;

procedure PublishActivePTT;
begin
   if RadioState <> nil then
      begin
      RadioState.PTTOn := ActiveRadioPtr.tPTTStatus = PTT_ON;
      end;
end;

procedure SendRadioInfoToUDP(rig: RadioPtr);
var
   sBuf: AnsiString;
   sMode: AnsiString;
   // msg   : TIdBytes;
   freq: integer;
   txFreq: integer;
begin

   { Example of message from N1MM
   <RadioInfo>
           <RadioNr>1</RadioNr>
           <Freq>1809738</Freq>
           <TXFreq>1809738</TXFreq>
           <Mode>USB</Mode>
           <OpCall>NY4I</OpCall>
           <IsRunning>False</IsRunning>
           <FocusEntry>1389988</FocusEntry>
           <Antenna>-1</Antenna>
           <Rotors>-1</Rotors>
           <FocusRadioNr>1</FocusRadioNr>
   </RadioInfo>
   }
   if rig.CurrentStatus.Split then
      begin
      txFreq := rig.CurrentStatus.VFO[VFOB].Frequency;
      freq := rig.CurrentStatus.Freq;
      end
   else
      begin
      txFreq := rig.CurrentStatus.Freq;
      freq := rig.CurrentStatus.Freq;
      end;

   sMode := N1MMModeName(rig.CurrentStatus.Mode, rig.CurrentStatus.ExtendedMode, freq);
   sBuf := '<?xml version="1.0" encoding="utf-8"?>' + sLineBreak +
      '<RadioInfo>' + sLineBreak +
      #9 + '<app>TR4W</app>' + sLineBreak +
      #9 + '<StationName>' +  LocalComputerName + '</StationName>' + sLineBreak +
      // Per N1MM RadioInfo spec: RadioNr identifies the packet's subject
      // radio (1 or 2), not whichever radio is currently active.  In SO2R,
      // each radio emits its own packet with its own number.
      #9 + '<RadioNr>' + Format('%d',[Math.IfThen(rig = @Radio1,1,2)]) + '</RadioNr>' + sLineBreak +
      #9 + '<Freq>' + Format('%d', [freq div 10]) + '</Freq>' + sLineBreak +
      #9 + '<TXFreq>' + Format('%d', [txFreq div 10]) + '</TXFreq>' + sLineBreak +
      #9 + '<Mode>' + sMode + '</Mode>' +  sLineBreak +
      #9 + '<OpCall>' + CurrentOperator + '</OpCall>' +  sLineBreak +
      #9 + '<IsRunning>' + StrUtils.IfThen(OpMode = SearchAndPounceOpMode,'False','True') + '</IsRunning>' + sLineBreak +
      #9 + '<FocusEntry>0</FocusEntry>' + sLineBreak +
      #9 + '<EntryWindowHwnd>' + '0' + '</EntryWindowHwnd>' + sLineBreak +
      #9 + '<Antenna>-1</Antenna>' + sLineBreak +
      #9 + '<Rotors>-1</Rotors>' + sLineBreak +
      // FocusRadioNr / ActiveRadioNr: which radio has operator focus right now.
      // TR4W tracks this as the global ActiveRadio; both fields reflect it.
      #9 + '<FocusRadioNr>' + Format('%d',[Math.IfThen(ActiveRadio = RadioOne,1,2)]) + '</FocusRadioNr>' + sLineBreak +
      #9 + '<IsStereo>' + 'False' + '</IsStereo>' + sLineBreak +
      #9 + '<IsSplit>' + StrUtils.IfThen(rig.CurrentStatus.Split,'True','False') + '</IsSplit>' + sLineBreak +
      #9 + '<ActiveRadioNr>' + Format('%d',[Math.IfThen(ActiveRadio = RadioOne,1,2)]) + '</ActiveRadioNr>' + sLineBreak +
      #9 + '<IsTransmitting>' + StrUtils.IfThen(rig.CurrentStatus.TXOn,'True','False') + '</IsTransmitting>' + sLineBreak +
      #9 + '<FunctionKeyCaption>' + '' + '</FunctionKeyCaption>' + sLineBreak +
      #9 + '<RadioName>' + rig.RadioName + '</RadioName>' + sLineBreak +
      // N1MM RadioInfo IsConnected (Issue #917).  Source: rig.RadioDisconnected,
      // which is maintained by pFactoryRadio's SetRadioAlertState for network
      // radios (Icom CI-V/IP, K4 TCP, FlexRadio, HamLib Direct, TS-890 LAN).
      // The legacy serial polling threads (pYaesu/pIcom/pKenwood/pK3/etc.)
      // do not currently update RadioDisconnected, so this reports True for
      // serial-attached radios whenever one is configured -- real serial
      // CAT-port liveness detection is a separate follow-up.
      #9 + '<IsConnected>' + StrUtils.IfThen(rig.RadioDisconnected,'False','True') + '</IsConnected>' + sLineBreak +
      '</RadioInfo>';

   //SetLength(msg,Length(sBuf));
   //msg := RawToBytes(sBuf[1], Length(sBuf));
   try
      (* EVERY DESTINATION SUBSCRIBED TO THE RADIO STREAM, not one address
        and port read out of two globals. A station that sends RadioInfo to
        N1MM on 12060 and to a second listener elsewhere could not be
        expressed at all before, and the address the globals held was the
        one a config file last set rather than the one Preferences shows. *)
      (* QUEUED, NOT SENT: this runs on the radio's polling thread, and a
        destination that is slow to resolve must not stall the poll. The QSO
        dispatcher delivers it, dropping the oldest radio packet first if a
        destination falls behind. *)
      QsoDispatcher.PostUDP(usRadio, sBuf, 'radio');
      logger.trace('[SendRadioInfoToUDP] %s', [sBuf]);
      dtLastUDPRadio := Now;
   except
      on E: Exception do
         // ShowMessage(PChar('Exception in SendRadioInfoToUDP. Message = '));
   end;
end; // SendRadioInfoToUDP;

initialization
   { The two pieces of UI work this unit used to do on a radio thread. }
   RegisterMainThreadJob(mtSwitchToSearchAndPounce, @RunSwitchToSearchAndPounce);
   RegisterMainThreadJob(mtBandModeDisplay, @RunBandModeDisplay);
   RegisterMainThreadJob(mtMainWindowElementColors, @RefreshMainWindowElementColors);
   RegisterMainThreadJob(mtOnAirTime, @tDispalyOnAirTime);
   (* Issue #108 -- the rest of what this thread used to do to the UI. *)
   RegisterMainThreadJob(mtCWByCATMessageEnded, @RunCWByCATMessageEnded);
   RegisterMainThreadJob(mtBandMapCallOnFrequency, @RunBandMapCallOnFrequency);
   RegisterMainThreadJob(mtTuneDupeCheck, @RunTuneDupeCheck);

end.
