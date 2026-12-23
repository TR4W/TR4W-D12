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

{ THE ONE PLACE THE DOMAIN CROSSES INTO THE UI, AND THE ONE PLACE THAT
  MARSHALS.

  A domain state object notifies on whatever thread changed it and knows nothing
  about a main thread -- that is the point of it.  This unit subscribes, hops to
  the main thread once, and then decides what the state LOOKS like.

  WHY THAT SPLIT IS THE WHOLE EXERCISE.  Before this, a UDP listener thread
  called SetMainWindowText(mweWSJTX, 'WSJTX') and ShowElement(mweWSJTX, True):
  a network thread naming a widget, choosing a caption, and choosing whether it
  was visible.  The caption and the visibility are decisions about APPEARANCE
  and they live here.  uWSJTX now sets a boolean.

  MARSHALLING IS Application.QueueAsyncCall, AND THAT IS AN INTERIM, NOT A
  CONCLUSION.  It was first written here as "measured, do not modernise it
  back", which cements a workaround and hides the defect underneath it.  NY4I
  called that, 2026-08-24: "this sounds like a capitulation we would not do if
  this was started from scratch."

  THE FROM-SCRATCH ANSWER IS TThread.Queue.  Two things stand in the way and
  only the first is about the RTL:

    * TThread.Queue stamps each entry with the CALLING thread's id
      (classes.inc:556 -- unconditionally, so passing nil as the thread does NOT
      dodge it) and TThread.Destroy purges by the object AND by that id.  A
      thread that queues and then exits deletes its own pending callback.
      THAT SEMANTIC IS CORRECT: when a thread dies, an update about its work
      refers to something that no longer exists.  What is WRONG is that
      TReadingThread (uFactoryRadioBase:211) is DESTROYED AND RECREATED ON EVERY
      RECONNECT.  A radio connection is a long-lived resource and reconnecting is
      a state transition inside one thread's life; with a persistent thread the
      purge fires only at shutdown, which is exactly when it should.

    * QueueAsyncCall lives in Forms, so it binds marshalling to the LCL.
      TThread.Queue is RTL -- it works in a console tool, in the unit tests and
      on any widget set.  For a program meant to reach macOS and Linux that is
      the wrong default for a core mechanism, purge or no purge.

  So: fix the thread lifetime, then move to TThread.Queue.  Scheduled in
  docs\DOMAIN_LAYER_SEQUENCE.md rather than left as a comment nobody acts on.

  WHAT THIS UNIT WILL GROW INTO: one Apply per state object.  When radio state,
  keyer state and contest state follow, they subscribe here and nothing else in
  the program learns that mwe* identifiers exist. }
unit uStateBridge;

{$I ..\..\tr4w.inc}

interface

{ Call once, after the main form exists.  Idempotent. }
procedure InstallStateBridge;

{ Repaint the WSJT-X indicator NOW.

  The bridge is driven by WSJTXState, but the box also tracks the SETTING --
  enabled shows it, disabled hides it -- and turning the setting off is not a
  state change the bridge would otherwise hear about.  Called from uCFG's
  WSJT-X ENABLED hook so the box answers the operator immediately rather
  than at the next heartbeat, which for a setting just turned off would
  never come. }
procedure RefreshWSJTXIndicator;

implementation

uses
   SysUtils, StrUtils, Forms,
   VC,             // TMainWindowElement, TWindows -- the APPEARANCE side
   Graphics,       (* TColor *)
   uDrawnColors,   (* DrawnElement *)
   TF,             // SetMainWindowText
   uCrashLog,      // OnMainThread, LogCaughtException
   MainUnit,       // WSJTXIndicatorBack -- the one colour rule
   uSettingsModel, (* Settings.Wsjtx.Enabled -- the box tracks the SETTING,
                     not the link *)
   uMainForm,      // ShowElement, SetElementColors
   uWSJTXState,
   uRadioState,    // PTT as state, set from the radio polling thread
   uKeyerState,    (* the CW method's doorbell: WinKeyer state, and
                     KeyingMayHaveChanged *)
   uCWKeyerBase,   // ActiveCWKeyer -- which method will actually key
   uAppStrings,    // STXInhibitedIndicator -- issue #97
   Tree,           // PTTStatusString -- the ONE rendering of PTT_ON/PTT_OFF
   LogWind;        (* ActiveMode -- the CW method cell is grey outside CW *)

type
   { QueueAsyncCall wants a method, so one object owns the hop. }
   TStateBridge = class(TObject)
   public
      procedure WSJTXChanged;             // subscriber -- ANY thread
      procedure ApplyWSJTX(Data: PtrInt); // main thread only
      procedure PTTChanged;               // subscriber -- ANY thread
      procedure ApplyPTT(Data: PtrInt);   // main thread only
      procedure KeyerChanged;             // subscriber -- ANY thread
      procedure ApplyKeyer(Data: PtrInt); // main thread only
   end;

var
   GBridge: TStateBridge = nil;
   (* The method last reported by '[CW] method is now' -- the log line only;
     the cell itself is compared against the control. Main thread. *)
   LastLoggedCWMethod: string = '';

{ ------------------------------------------------------------- WSJT-X ------ }

procedure TStateBridge.ApplyWSJTX(Data: PtrInt);
var
   back: TColor;
   fore: TColor;
begin
   // THE APPEARANCE DECISIONS -- ALL FOUR OF THEM -- in the layer that owns
   // them: a live link is captioned and GREEN, a dead one is blank and hidden.
   //
   // THE COLOUR USED TO BE LEFT TO RefreshMainWindowElementColors, and that was
   // wrong.  Nothing calls it when the WSJT-X state changes: its callers are a
   // band/mode change in LOGWIND and a job on the RADIO POLLING thread.  So the
   // indicator kept whatever colour it was last painted -- red, from before the
   // link came up -- and only went green if a radio happened to repaint it.
   //
   // With the radios switched off it never went green at all.  NY4I,
   // 2026-08-26: "wsjtx is up but the box remains red."  An indicator whose
   // colour depends on an unrelated subsystem being busy is not an indicator.
   //
   // The view paints from the state it was handed. That is the whole point of
   // the bridge.
   { WHAT THE BOX MEANS: "you asked for WSJT-X", and its COLOUR says whether
     you are getting it.  Enabled and not connected is RED AND VISIBLE, not
     hidden.

     NY4I settled this, 2026-08-26: "the normal user is not in development mode
     -- wouldn't the red indicator show that. We should put WSJTX in that box
     regardless if it is red or green (again if WSJT-X ENABLED is true)."

     It is the right rule and it is worth more than it looks.  A wrong
     multicast group in WSJT-X presents to TR4W as complete silence: the join
     succeeds and nothing ever arrives.  Under the old behaviour the box simply
     was not there, which is indistinguishable from "the feature is off" -- so
     the one visible sign that something was misconfigured was a box the
     operator had to know was MISSING.  Red says it.

     It also answers the older bench-queue item, "it does not go to red, it
     just goes away entirely when I quit WSJT-X with the enabled option still
     true".  Same defect, and this is the fix -- so the open question there
     (how long does red show before it hides) is moot: while it is enabled, it
     does not hide. }
   { THIS INDICATOR HAS NOW HAD FIVE DEFECTS, every one of them silent: the
     colour never repainted; the box hidden instead of red; a raw
     ShowWindow fighting the framework; the install-time pass writing into
     controls with no handle yet; and the sweep and the bridge each
     deciding the colour for themselves.  None produced a diagnostic, and
     the last one cost six rounds because 'it ran' and 'it took effect'
     are different claims and only one of them was being checked.

     `handle` is in the line for exactly that reason: an element accessor
     guards on ControlUsable, so a write before the message loop has
     realised the form is a silent no-op. }
   if logger.IsTraceEnabled then
      begin
      logger.Trace('[WSJTX view] enabled=%s connected=%s panel=%s handle=%s -> %s',
                   [BoolToStr(Settings.Wsjtx.Enabled, True),
                    BoolToStr((WSJTXState <> nil) and WSJTXState.Connected, True),
                    BoolToStr(MainElement(mweWSJTX) <> nil, True),
                    BoolToStr((MainElement(mweWSJTX) <> nil) and
                              MainElement(mweWSJTX).HandleAllocated, True),
                    IfThen(Settings.Wsjtx.Enabled, 'show', 'hide')]);
      end;

   if TR4WMainForm = nil then    (* see ApplyPTT *)
      begin
      Exit;
      end;

   if not Settings.Wsjtx.Enabled then
      begin
      TR4WMainForm.pnlWSJTX.Caption := '';
      ShowElement(mweWSJTX, False);
      Exit;
      end;

   TR4WMainForm.pnlWSJTX.Caption := 'WSJTX';

   { THE SAME RULE THE SWEEP USES -- MainUnit.WSJTXIndicatorBack.  Not a second
     copy of "green means connected": two writers for one property is how they
     come to disagree. }
   DrawnElement(mweWSJTX, WSJTXIndicatorBack, TWindows[mweWSJTX].mweColor, back, fore);
   SetElementColors(mweWSJTX, back, fore);
   ShowElement(mweWSJTX, True);
end;

procedure TStateBridge.WSJTXChanged;
begin
   // Called from the UDP listener thread.  One hop, and only when we are not
   // already where we need to be.
   if OnMainThread then
      begin
      ApplyWSJTX(0);
      Exit;
      end;

   if (Application = nil) or Application.Terminated then
      begin
      Exit;
      end;
   Application.QueueAsyncCall(GBridge.ApplyWSJTX, 0);
end;

{ ------------------------------------------------------------- PTT --------- }

procedure TStateBridge.ApplyPTT(Data: PtrInt);
var
   caption: string;
   back: TColor;
   fore: TColor;
begin
   { THE RENDERING LIVES HERE, and it reuses PTTStatusString rather than
     restating it. Two spellings of "PTT_ON looks like this" is how they come to
     disagree -- the same reason ApplyWSJTX defers its colour to the one rule in
     MainUnit instead of keeping a second copy.

     Note 'ON ' carries a trailing space in that table. Preserved deliberately:
     this is a behaviour-preserving move of WHERE the decision is made, not a
     change to what the operator sees. }
   (* NO FORM, NOTHING TO PAINT -- a queued apply can outlive the form (at
     shutdown, and in a test that frees it), and this writes a field of it. *)
   if (RadioState = nil) or (TR4WMainForm = nil) then
      begin
      Exit;
      end;

   { ONE call, not one per arm. Two writes to a control is two places for its
     value to be decided, and the Win32 ratchet counts them -- it went 65 to 66
     on the first draft of this, which was the right complaint about the wrong
     thing: the surface had not grown, the same write had been spelt twice. }
   (* ISSUE #97 FIRST: a key-up the radio says will not radiate.  The box is
     three cells wide, so it says INH; the keyed radio's status panel carries
     "TX INHIBITED: <reason>" (uTXInhibitView).  The caption change is also
     what repaints the colour -- TElementPanel reports it and the sweep runs
     MainUnit.PTTIndicatorBack, the one rule for this box. *)
   if RadioState.TXInhibitAlert or RadioState.TXInhibited then
      begin
      caption := STXInhibitedIndicator;
      end
   else if RadioState.PTTOn then
      begin
      caption := PTTStatusString[PTT_ON];
      end
   else
      begin
      caption := PTTStatusString[PTT_OFF];
      end;

   TR4WMainForm.pnlPTTStatus.Caption := caption;

   (* THE COLOUR HERE TOO.  INH is shown both idle and keyed, so a key-up can
     change the colour without changing the caption, and the caption was what
     used to bring the colour sweep. *)
   DrawnElement(mwePTTStatus, PTTIndicatorBack, TWindows[mwePTTStatus].mweColor, back, fore);
   SetElementColors(mwePTTStatus, back, fore);
end;

procedure TStateBridge.PTTChanged;
begin
   // Called from the RADIO POLLING thread, and from the main thread when a
   // keyboard or footswitch action toggles PTT. One hop, and only when we are
   // not already where we need to be.
   if OnMainThread then
      begin
      ApplyPTT(0);
      Exit;
      end;

   if (Application = nil) or Application.Terminated then
      begin
      Exit;
      end;
   Application.QueueAsyncCall(GBridge.ApplyPTT, 0);
end;

{ ------------------------------------------------------------- keyer ------- }

(* THE CW METHOD CELL: WHICH METHOD WILL ACTUALLY KEY. Element mweWinKey /
  control pnlWinKey -- the names are older than the meaning; a rename is a
  later change. It used to show the WinKeyer only ('WK', designed caption in
  VC.TWindows[mweWinKey]), dimmed while the WinKeyer was not answering, which
  said nothing about a station keying DTR on a radio's port.

  THE ANSWER IS uCWKeyerBase.ActiveCWKeyer'S, NOT KeyerState's: that is the one
  place that knows which method keys, and each adapter names itself
  (MethodLabel) and says whether it can key (CanKeyNow) -- this view never
  branches on keyer type. KeyerState is only the doorbell: the WinKeyer's
  open, close and identity, and KeyingMayHaveChanged from every other input
  (keyer ports, a radio rebuilt, the SO2R swap, the YCCC box).

  COMPARED AGAINST THE CONTROL, NOT A SHADOW: a write before the form has a
  handle is a silent no-op (see InstallStateBridge), and a remembered "last
  applied" value would record the dropped write and never retry it. The log
  line alone keeps a remembered value -- it reports a change of method, not
  of paint.

  GREY OUTSIDE CW (NY4I, 2026-12-14): in Phone or Digital no CW is sent, so
  the method is shown greyed, its caption kept. Display only -- nothing that
  decides whether CW keys reads this cell. The mode change rings the
  doorbell from LogWind.DisplayBandMode. *)
procedure TStateBridge.ApplyKeyer(Data: PtrInt);
var
   keyer: TCWKeyer;
   caption: string;
   canKey: boolean;
   live: boolean;
begin
   if TR4WMainForm = nil then    (* see ApplyPTT *)
      begin
      Exit;
      end;

   keyer := ActiveCWKeyer;
   if keyer = nil then           (* adapters not installed -- a test, or exit *)
      begin
      Exit;
      end;
   caption := keyer.MethodLabel;
   canKey := keyer.CanKeyNow;

   if caption <> LastLoggedCWMethod then
      begin
      LastLoggedCWMethod := caption;
      logger.Info('[CW] method is now %s', [caption]);
      end;

   if TR4WMainForm.pnlWinKey.Caption <> caption then
      begin
      TR4WMainForm.pnlWinKey.Caption := caption;
      end;
   live := canKey and (LogWind.ActiveMode = VC.CW);
   if TR4WMainForm.pnlWinKey.Enabled <> live then
      begin
      EnableElement(mweWinKey, live);
      end;
end;

procedure TStateBridge.KeyerChanged;
begin
   (* Called from wkOpen and the WinKey read thread, and through
     KeyerState.KeyingMayHaveChanged from the keyer ports, a radio rebuild, the
     SO2R swap, the YCCC box and a mode change (LogWind.DisplayBandMode). *)
   if OnMainThread then
      begin
      ApplyKeyer(0);
      Exit;
      end;

   if (Application = nil) or Application.Terminated then
      begin
      Exit;
      end;
   Application.QueueAsyncCall(GBridge.ApplyKeyer, 0);
end;

{ ------------------------------------------------------------- install ----- }

procedure RefreshWSJTXIndicator;
begin
   { Through the same hop as a state change -- it must run on the main thread,
     and a config hook can be reached from either. }
   if GBridge <> nil then
      begin
      GBridge.WSJTXChanged;
      end;
end;

procedure InstallStateBridge;
begin
   if GBridge <> nil then
      begin
      Exit;
      end;
   GBridge := TStateBridge.Create;

   WSJTXState.Subscribe(GBridge.WSJTXChanged);
   RadioState.Subscribe(GBridge.PTTChanged);
   KeyerState.Subscribe(GBridge.KeyerChanged);

   { BRING THE VIEW INTO LINE ONCE -- BUT QUEUED, NOT NOW.

     The state may already be set: WSJT-X can heartbeat before the main form
     is up. But a direct call here writes into controls that CANNOT TAKE A
     VALUE YET. Every element accessor guards on ControlUsable, which
     requires HandleAllocated, and an LCL control has no handle until the
     message loop has realised its form -- setting Form.Visible before
     Application.Run is not enough.

     So the install-time pass had NEVER done anything, in any of its
     positions. Invisible until the WSJT-X indicator had to appear at
     start-up rather than on the first state change: then it showed as an
     empty red box -- visible and coloured by the sweep, with a caption
     nothing had been able to write (NY4I, 2026-08-26: "the letters WSJT-X
     are not in the red box"). The trace line in ApplyWSJTX said
     `enabled=True connected=False -> show` while the panel's caption stayed
     empty, which is what finally separated "did not run" from "ran and was
     ignored".

     QueueAsyncCall runs it at the first idle inside Application.Run, by
     which time the handles exist. Same rule as the tool-window restore in
     MainUnit: work that touches controls belongs on the loop. }
   Application.QueueAsyncCall(GBridge.ApplyWSJTX, 0);
   Application.QueueAsyncCall(GBridge.ApplyPTT, 0);
   Application.QueueAsyncCall(GBridge.ApplyKeyer, 0);
end;

finalization
   (* UNQUEUED, THEN FREED.  InstallStateBridge and every off-thread state
     change queue calls against GBridge, and the LCL drains its async queue
     after unit finalization -- a call still queued would run on freed memory.
     FreeAndNil alone stood here; uMainForm.FreeDeferralTarget is the one
     statement of the safe order. *)
   FreeDeferralTarget(TObject(GBridge));

end.
