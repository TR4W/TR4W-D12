{
 Copyright Thomas M. Schaefer, NY4I (c) 2020.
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
unit uWSJTX;
{$I tr4w.inc}

interface

uses
  // Graphics, Controls, Forms, Dialogs and StdCtrls were listed here and
  // never referenced -- five VCL units linked by a UDP listener.
  (* LCLIntf, not Windows: it declares GetRValue/GetGValue/GetBValue -- the
    colour macros this unit uses to build the WSJT-X colorization hints -- for
    every platform the LCL targets. *)
  LCLIntf,
  SysUtils, Variants, Classes,
  IdComponent, IdUDPBase, IdUDPServer, IdTCPServer, IdUDPClient,
    IdContext,
  IdBaseComponent, IdSocketHandle, IdGlobal, IdStackConsts,
  NetworkMessageUtils, DateUtils, StrUtils, LOGRADIO, IdThreadSafe, IdThread
  ,
  uTR4WStrings,
  uWSJTXExchangeText, // TWSJTXReceivedParts -- a decode as exchange text
  VC,                 // ContestExchange
  uContestBase;       // TContestBase

type
  TColorRec = record
    R: byte;
    G: byte;
    B: byte;
  end;
type
  (* A TEST SEAM. When assigned, EvaluateLoggedADIF hands the record to this
    instead of parsing and logging it -- everything around that (the main-thread
    guard, the evaluation count, the drain in Stop) stays real. Nil in the
    program. *)
  TWSJTXLoggedADIFHook = procedure(const aAdif: string) of object;

  TWSJTXServer = class(TObject)
  private
    udpServ: TIdUDPServer;
    tcpServ: TIdTCPServer;
    started: boolean;
    peerPort: word;
    FUDPPort: integer;
    FListenAddress: AnsiString;   (* Indy's own string type *)
    FMulticastGroup: string;   (* what the open socket was opened with *)
    FTCPPort: integer;
    SNR: LongInt;
    frequency: Int64;
    firstTime: boolean;
    isConnected: boolean;
    colorsMultFore: TColorRec;
    colorsDupeFore: TColorRec;
    colorsMultBack: TColorRec;
    colorsDupeBack: TColorRec;
    buffer: TIdBytes;
    sBuffer: string;
    TXKludge: boolean;
    txKludgeStart: TDateTime;
    RXKludge: boolean;
    FSendColorization: boolean;
    rxKludgeStart: TDateTime;
    processingCmdSplit: boolean;
    processingCmdSetTXFreq: boolean;
    processingCmdQSXSplit: boolean;
    processingCmdSetFreq: boolean;
    requestedTXFreq: extended;
    processingCmdSetFreqMode: boolean;
    slCQMessage: TStringList;
    sCallSentToWindow: string;
    FMessagesEvaluated: integer;
    FLoggedADIFHook: TWSJTXLoggedADIFHook;
    (* The DX call of the last STATUS: written and read by the listener only. *)
    FLastStatusDXCall: string;
    (* MAIN THREAD ONLY, as sCallSentToWindow: what the station WSJT-X is
      working has sent so far, the DX call it belongs to, and the text this
      server last wrote into the exchange window (so the operator's own typing
      is never overwritten). *)
    FRxParts: TWSJTXReceivedParts;
    FRxCall: string;
    FWrittenExchange: string;
    (* The call of the last QSO WSJT-X logged: it is not put back while
      WSJT-X's STATUS still names it as the DX call (cleared when that call
      changes, on a WSJT-X Clear, or when it opens a new QSO with us).
      FLoggedTick is when, for the log only. *)
    FLoggedCall: string;
    FLoggedTick: Int64;   (* not QWord: NetworkMessageUtils declares its own *)
    procedure ForgetReceivedExchange;
    procedure OpenUDP;
    procedure CloseUDP;
    procedure SetTCPPort(nPort: integer);
    function GetNextADIFField(var sBuffer: string; var fieldName: string; var
      fieldValue: string): boolean;
    procedure HandleMessage_Clear;
    { The "ready for the next QSO" gesture, which existed as TWO IDENTICAL
      COPIES -- here and in the QSO-logged arm of the message loop. Both run on
      the UDP listener thread. }
    procedure ReadyForNextQSO;
  protected
    procedure OnServerRead(ASender: TIdUDPListenerThread; const AData: TIdBytes;
      ABinding: TIdSocketHandle);
    procedure IdTCPServer1Execute(AContext: TIdContext);
    procedure IdTCPServer1Connect(AContext: TIdContext);
    procedure IdTCPServer1Disconnect(AContext: TIdContext);
  public
    constructor Create; overload;
    constructor Create(nUDPPort: integer; nTCPPort: integer); overload;
    //constructor Create(radio: radioObject); overload;
    { Is the UDP server actually listening?  `started` is private and callers
      outside had no way to ask -- see F_UpdateWSJTXMulticastGroup. }
    function  Running: boolean;
    procedure Start;
      // May want to add the port number to a constructor - for now use default
    procedure Stop;
    (* THE SAVED WSJT-X SETTINGS, TAKEN BY THE RUNNING SERVER (issue 487): on or
      off, the port, the multicast group, the highlighting. Called once per Save.
      The UDP socket is closed and opened again only when its port or group
      changed, or when it is not open -- so an unrelated Save disturbs nothing,
      and there is never more than one. A port that cannot be opened is
      reported, and nothing listens until a Save gives one that can. RADIO
      CONTROL still waits for a restart: its TCP server is made by Create. Main
      thread only. *)
    procedure ApplySettings;
    procedure JoinMulticastGroup(const AGroupIP: string);
    (* override: without it this destructor HIDES TObject.Destroy and Free never
      reaches it -- FPC says so only as a warning. *)
    destructor Destroy; override;
    (* The UDP listener's hand-off for a CQ decode: copies the VALUES and queues
      them for the main thread. Called on the main thread it evaluates at once. *)
    procedure PostCQDecode(const aCall, aGrid, aId: string; aFrequency: Int64);
    (* The dupe / multiplier evaluation and the HighlightCall reply. MAIN THREAD
      ONLY: it reads the sheet and ActiveContest. Refuses, and says so in the
      log, when called anywhere else. *)
    procedure EvaluateCQDecode(const aCall, aGrid, aId: string;
      aFrequency: Int64);
    (* The same hand-off for the other three messages the listener forwards.
      Each copies VALUES and queues one job in the SAME FIFO as PostCQDecode, so
      a QSO's LOGGED message and the STATUS / decode messages around it are
      evaluated in the order they arrived. *)
    procedure PostStatus(aFrequency: Int64; const aDXCall, aDXGrid: string;
      aTransmitting: boolean);
    procedure PostClear;
    procedure PostLoggedADIF(const aAdif: string);
    (* A decode addressed to the operator from the station WSJT-X is working:
      its text goes to the main thread, which fills the exchange window. *)
    procedure PostDecode(const aDXCall, aMessage: string);
    procedure EvaluateDecode(const aDXCall, aMessage: string);
    (* Main thread only, like EvaluateCQDecode: each refuses and logs anywhere
      else. EvaluateLoggedADIF is the one that LOGS A QSO. *)
    procedure EvaluateStatus(aFrequency: Int64; const aDXCall, aDXGrid: string;
      aTransmitting: boolean);
    procedure EvaluateClear;
    procedure EvaluateLoggedADIF(const adif: string);
    (* How many messages (of any kind) have reached an evaluation -- what a test
      reads to prove the listener thread did not evaluate. *)
    property MessagesEvaluated: integer read FMessagesEvaluated;
    property LoggedADIFHook: TWSJTXLoggedADIFHook read FLoggedADIFHook
      write FLoggedADIFHook;
    procedure HighlightCall(sCall: string; color: integer; sId: string);
    procedure ClearColors(sId: string);
    property connected: boolean read isConnected;

    //procedure SetDupeBackgroundColor(bRed: byte; bGreen: byte; bBlue: byte);
    procedure SetDupeBackgroundColor(rgb: cardinal);
    //procedure SetMultBackgroundColor(bRed: byte; bGreen: byte; bBlue: byte);
    procedure SetMultBackgroundColor(rgb: cardinal);

    //procedure SetDupeForegroundColor(bRed: byte; bGreen: byte; bBlue: byte);
    procedure SetDupeForegroundColor(rgb: cardinal);

    //procedure SetMultForegroundColor(bRed: byte; bGreen: byte; bBlue: byte);
    procedure SetMultForegroundColor(rgb: cardinal);

    function ConvertSNRToRST(snr: integer): integer;
    procedure Display(p_sender: string; p_message: string);

    (* The port ApplySettings last took from WSJT-X BROADCAST PORT. *)
    property UDPPort: integer read FUDPPort;

    (* The interface the UDP socket is opened on; '' is all of them, which is
      what the program uses. The tests set the loopback. *)
    property ListenAddress: AnsiString read FListenAddress write FListenAddress;

    property TCPPort: integer read FTCPPort write SetTCPPort;

    property SendColorization: boolean read FSendColorization write
      FSendColorization;

  end;

(* Messages handed off by the listener and not yet evaluated. *)
function PendingMessageCount: integer;
(* One letter per pending message, oldest first: C CQ decode, S status, X clear,
  L logged ADIF, D addressed decode. What a test reads to show the kinds share ONE queue and keep
  arrival order. *)
function PendingMessageOrder: string;

(* The state of a logged QSO's grid, when it can be only one (issue 52). See the
  bodies. Here for the unit test. *)
function WSJTXContestTakesAStateFromGrid(aContest: TContestBase): boolean;
procedure DeriveStateFromWSJTXGrid(const aAdif: string;
                                   var aExch: ContestExchange;
                                   out aComment: string);

const
  KLUDGESECONDSV = 2;
  (* A call WSJT-X logged is not put back into an emptied call window for this
    long. *)
  WSJTX_RESTORE_GUARD_MS = 90000;

var
   (* THE PROGRAM'S ONE SERVER, or nil when WSJT-X is off. *)
   wsjtx: TWSJTXServer;

implementation

uses
   uSettingsModel,     // Settings -- the settings that have left CFGCA
  uWSJTXReport, // WSJTXSnrToRST -- one table, shared with the Cabrillo export
  uWSJTXState, { the link state -- uStateBridge decides what it looks like }
  MainUnit // For ParseADIFRecord
  , uAppLogger
  , LogDupe // For ClearContestExchange - Stuff is all over the place in this code! de NY4I
  , uCTYDAT // For ctyLocateCall
  , utils_file // For tWriteFile
  , LOGSUBS2 // For LogContact
  , LogStuff // For CalculateQSOPoints
  , uCallSignRoutines   // IsAGoodCall -- was LogStuff's IsValidCallsign regex
  , LogEdit // For ShowStationInformation and DetermineIfNewMult and DetermineIfNewDomesticMult
  , LOGWIND // for GetBandMapBandModeFromFrequency
  , uStateBridge // RefreshWSJTXIndicator
  , uMainForm // QueueClearCallAndFocus -- this unit runs on a UDP thread
  , Forms     // Application.QueueAsyncCall -- the display batch below
  , uCrashLog // OnMainThread
  , TF // for SetMainWindowText
  , Tree // for LooksLikeAGrid
  , utils_text
  , LogK1EA // for Settings.Ptt.ViaCommands
  , PostUnit
  , uInboundQso     // ParseInboundADIF / LogParsedInboundQso -- shared (issue 45)
  , uADIF           // ParseADIFFieldsList -- the record's GRIDSQUARE (issue 52)
  , uGridLookup     // StateOfGrid (issue 52)
  , uContestFactory // ActiveContest
  , uCabrilloFormat // for tCabrilloFreqString (moved here from PostUnit,
                    // see uCabrilloFormat.pas)
  , IdStack // for GStack.AddMulticastMembership
  , uConfigValues // for Settings.Ptt.ViaCommands
  ;

(* WHICH THREAD RUNS WHAT -- read this before adding to OnServerRead.

  ThreadedEvent is True, so OnServerRead runs on Indy's UDP LISTENER THREAD, not
  the main thread. Everything the listener does is therefore one of two things:

    * PARSING AND COPYING, which stays on the listener: unpacking the datagram,
      finding the call and grid in a CQ message, the heartbeat / clear colour
      reply (ClearColors reads nothing of the program's).
    * A HAND-OFF to the main thread through Application.QueueAsyncCall, which is
      FIFO: the display batch below, the clear-and-focus (uMainForm), and the
      FOUR MESSAGES that touch program state -- CQ decode, status, clear and
      logged ADIF (PostCQDecode / PostStatus / PostClear / PostLoggedADIF, each
      evaluated by the matching Evaluate* method).

  THE CQ DECODE USED TO BE EVALUATED ON THE LISTENER. VisibleLog.CallIsADupe,
  DetermineIfNewMult and DetermineIfNewDomesticMult read the dupe sheet and the
  multiplier structures the main thread rewrites on every logged QSO, and
  LOGEDIT.DoingAnyMults reaches ActiveContest, which can free and rebuild the
  active contest object and rewrite its station on EVERY call. A data race, found
  2026-10-14. uContestSession's THREADS contract said this unit read on the main
  thread; for the decode it did not.

  THE JOB CARRIES VALUES (call, grid, id, frequency) and a back-reference to the
  server, never a pointer into the sheet or the contest. Stop and Destroy detach
  every queued job from the server, so a job that outlives it is popped and
  dropped. QueueAsyncCall rather than TThread.Queue, which purges a thread's
  entries when the thread is destroyed.

  THE REPLY (HighlightCall -> udpServ.SendBuffer) IS THREAD-NEUTRAL: SendBuffer
  uses the binding TIdUDPServer fixed when it went Active (FCurrentBinding,
  IdUDPServer.pas GetBinding) -- not the one the listener is reading with -- and
  sendto on a UDP socket is safe from any thread. Moving it to the main thread
  only makes the colour fields it reads single-threaded (the setters run there).

  ONE QUEUE, ONE ORDER. All four kinds ride the same list (GMessageJobs) and the
  same Application queue, so a QSO's LOGGED message, the STATUS messages around
  it and the decodes are evaluated in the order they ARRIVED -- and, being on
  the main thread, in a well-defined order against the operator's own typed
  QSOs. The entry-field work those evaluations start (PutCalltoCallWindow,
  QueueClearCallAndFocus) is queued behind the job that asked for it, so a
  clear raised by one QSO cannot land after the next QSO's call.

  A LOGGED QSO IS NEVER DROPPED.  Stop runs on the main thread and, once the
  listener is down, EVALUATES every pending LOGGED job for the server in FIFO
  order before it detaches anything -- so disabling WSJT-X, or quitting, right
  after a QSO still logs it.  The pending STATUS, CLEAR and CQ jobs are DROPPED
  instead, including ones that arrived before a LOGGED: they only paint
  transient state (a call into the call window that the LOGGED's own
  ReadyForNextQSO clears a moment later; a highlight sent through a socket that
  has just been closed), so applying them buys nothing and a drop is harmless.
  tr4w_ShutDown calls wsjtx.Stop BEFORE LogStoreClose and before the radios are
  freed, so the log is still open.  The ERROR-with-the-ADIF line is the last
  resort only: a LOGGED job that survives to finalization, is popped after its
  server is gone, fails while being logged, or meets a Stop off the main thread.

  STILL OFF THE MAIN THREAD, KNOWINGLY: the TCP command handler
  (IdTCPServer1Execute). It is request/response -- WSJT-X expects the reply on
  the same connection within about a second -- so it cannot simply be queued; see
  the assessment at that procedure. The heartbeat and close arms set
  WSJTXState, which is the one thing a network thread is meant to do. *)

{ THE DISPLAY REFRESH THAT FOLLOWS A WSJT-X QSO, MOVED OFF THE SOCKET THREAD.

  MEASURED, NOT ASSUMED. A full session on 2026-08-30 (974 spots, 820 WSJT-X
  messages, 5 clears) named eleven call sites writing main-window elements off
  the main thread, and TEN of them were this one thread running this one batch:

    UpdateWindows -> DisplayTotalScore, DisplayNextQSONumber,
                     DisplayQSOsByOpMode, DisplayGridMap,
                     ShowRemainingMultipliers, both dupe sheets
    ShowQSOStatus
    ShowDomesticMultiplierStatus -> DispalayNewMult
    DisplayBeamHeading -> DispalyGrid
    CleanUpDisplay

  (The eleventh is tDispalyOnAirTime on the radio polling thread -- a clock
  tick, unrelated, and left for its own change.)

  WHY MARSHAL THE BATCH RATHER THAN CONVERT ELEVEN ROUTINES TO STATE OBJECTS.
  DISPLAY_STATE_MODEL_PLAN.md's endgame is a model per fact, and that is still
  right -- but it was written before anyone knew the list was ten routines
  behind ONE call. Converting them individually is a large job whose result is
  identical to this, and several of them (DisplayTotalScore,
  DisplayNextQSONumber, DisplayQSOsByOpMode) read contest state that the SQLite
  work is about to redesign. Building state objects around a model due to change
  is work done twice. NY4I chose this, 2026-08-30.

  THE STATE HALF STAYS ON THIS THREAD, deliberately: ClearContestExchange and
  the CallAlreadySent/ExchangeHasBeenSent flags are model, not view, and they
  already ran here. Only the drawing moves.

  ORDER IS PRESERVED. QueueAsyncCall is FIFO, so the batch, the entry-field
  clear and the cleanup land in the order they were asked for. }
type
   TWSJTXUIJob = (wjPostQSO, wjStation, wjCleanUp);

   TWSJTXUIWork = class(TObject)
   public
      procedure Run(Data: PtrInt);
      procedure RunMessage(Data: PtrInt);
   end;

   TWSJTXMessageKind = (wmCQDecode, wmStatus, wmClear, wmLoggedADIF,
                        wmAddressedDecode);

   (* One forwarded message, by value. Server is nil once the server has stopped
     or been freed: the job is then popped and dropped (a LOGGED one reports
     that it is dropping a QSO). Call, Grid and Frequency serve the decode and
     the status; Id the decode; Adif the logged record. *)
   TWSJTXMessageJob = class(TObject)
   public
      Kind: TWSJTXMessageKind;
      Server: TWSJTXServer;
      Call: string;
      Grid: string;
      Id: string;
      Adif: string;
      Text: string;      (* the decoded message of wmAddressedDecode *)
      Frequency: Int64;
      Transmitting: boolean;
   end;

var
   GWSJTXUI: TWSJTXUIWork = nil;
   GWSJTXUILock: TRTLCriticalSection;
   GStationCall: string = '';
   GStationGrid: string = '';
   (* Pending decodes, oldest first. Guarded by GWSJTXUILock. *)
   GMessageJobs: TList = nil;

procedure TWSJTXUIWork.Run(Data: PtrInt);
var
   call, grid: string;
begin
   case TWSJTXUIJob(Data) of
     wjPostQSO:
        begin
        UpdateWindows;
        end;

     wjStation:
        begin
        { Copied under the lock: the listener thread can queue a NEWER station
          while this one is still pending, and reading the globals directly
          would pair one station's call with the next one's grid. }
        EnterCriticalSection(GWSJTXUILock);
        try
           call := GStationCall;
           grid := GStationGrid;
        finally
           LeaveCriticalSection(GWSJTXUILock);
        end;

        VisibleLog.ShowQSOStatus(call);
        (* THE GRID FIELD, where that is the contest's multiplier -- it says
          so (TContestBase.HasGridFieldMultiplier, M11 S6 part 1); this asked
          `ContestSession.DomesticMult = GridFields`. On the main thread: a
          display job. *)
        if ContestHasGridFieldMultiplier(ActiveContest(Contest)) then
           begin
           VisibleLog.ShowDomesticMultiplierStatus(AnsiLeftStr(grid, 2));
           end
        else
           begin
           VisibleLog.ShowDomesticMultiplierStatus(grid);
           end;
        DisplayBeamHeading(call, grid);
        end;

     wjCleanUp:
        begin
        CleanUpDisplay;
        end;
   end;
end;

(* The work object, created under the lock: the listener and the main thread
  can both be the first to ask. *)
function WSJTXUIWork: TWSJTXUIWork;
begin
   EnterCriticalSection(GWSJTXUILock);
   try
      if GWSJTXUI = nil then
         begin
         GWSJTXUI := TWSJTXUIWork.Create;
         end;
      Result := GWSJTXUI;
   finally
      LeaveCriticalSection(GWSJTXUILock);
   end;
end;

(* Says so, and returns True, when it is NOT the main thread. Every Evaluate*
  starts with this: they read the sheet, ActiveContest, the entry fields and the
  log store, none of which tolerate a second thread. *)
function OffMainThread(const aWhat: string): boolean;
begin
   Result := not OnMainThread;
   if Result then
      begin
      logger.Error('[uWSJTX] ' + aWhat + ' called off the main thread; ' +
        'refused -- it reads main-thread state');
      end;
end;

(* Run one job against its server. Main thread. *)
procedure EvaluateMessageJob(aJob: TWSJTXMessageJob);
begin
   if aJob.Server = nil then
      begin
      if aJob.Kind = wmLoggedADIF then
         begin
         (* LAST RESORT -- Stop drains LOGGED jobs, so reaching this means
           something queued one behind it.  Loud, to the operator as well as
           the log: this is a lost contact. *)
         logger.Error('[uWSJTX] LOST QSO: a WSJT-X logged record was popped ' +
           'after its server was gone and was NOT logged: ' + aJob.Adif);
         QuickDisplayError('WSJT-X QSO NOT LOGGED -- see tr4w.log');
         end;
      Exit;
      end;

   case aJob.Kind of
     wmCQDecode:
        begin
        aJob.Server.EvaluateCQDecode(aJob.Call, aJob.Grid, aJob.Id,
                                     aJob.Frequency);
        end;

     wmStatus:
        begin
        aJob.Server.EvaluateStatus(aJob.Frequency, aJob.Call, aJob.Grid,
                                   aJob.Transmitting);
        end;

     wmClear:
        begin
        aJob.Server.EvaluateClear;
        end;

     wmLoggedADIF:
        begin
        aJob.Server.EvaluateLoggedADIF(aJob.Adif);
        end;

     wmAddressedDecode:
        begin
        aJob.Server.EvaluateDecode(aJob.Call, aJob.Text);
        end;
   end;
end;

(* One queued call pops one job, so the FIFO order of the queue is the order of
  the messages. Main thread. *)
procedure TWSJTXUIWork.RunMessage(Data: PtrInt);
var
   job: TWSJTXMessageJob;
begin
   job := nil;
   EnterCriticalSection(GWSJTXUILock);
   try
      if (GMessageJobs <> nil) and (GMessageJobs.Count > 0) then
         begin
         job := TWSJTXMessageJob(GMessageJobs[0]);
         GMessageJobs.Delete(0);
         end;
   finally
      LeaveCriticalSection(GWSJTXUILock);
   end;

   if job = nil then
      begin
      Exit;
      end;

   try
      EvaluateMessageJob(job);
   finally
      job.Free;
   end;
end;

(* The listener's side of every Post*: takes ownership of aJob. On the main
  thread it evaluates at once; anywhere else it joins the one FIFO. *)
procedure HandOffMessage(aJob: TWSJTXMessageJob);
var
   idx: integer;
begin
   if OnMainThread then
      begin
      try
         EvaluateMessageJob(aJob);
      finally
         aJob.Free;
      end;
      Exit;
      end;

   (* QueueAsyncCall RAISES on a shut-down queue rather than returning False. *)
   if (Application = nil) or Application.Terminated then
      begin
      aJob.Free;
      Exit;
      end;

   EnterCriticalSection(GWSJTXUILock);
   try
      GMessageJobs.Add(aJob);
   finally
      LeaveCriticalSection(GWSJTXUILock);
   end;

   try
      Application.QueueAsyncCall(WSJTXUIWork.RunMessage, 0);
   except
      on E: Exception do
         begin
         (* Not queued, so take it back out rather than leave a job that no
           call will pop. *)
         EnterCriticalSection(GWSJTXUILock);
         try
            idx := GMessageJobs.IndexOf(aJob);
            if idx >= 0 then
               begin
               GMessageJobs.Delete(idx);
               aJob.Free;
               end;
         finally
            LeaveCriticalSection(GWSJTXUILock);
         end;
         logger.Error('[uWSJTX] could not queue a WSJT-X message: ' + E.Message);
         end;
   end;
end;

(* STOP'S DRAIN: log every LOGGED job still queued for aServer, oldest first.
  The jobs are taken out of the list under the lock and evaluated outside it,
  because logging a QSO can queue more work. Called once the listener is down,
  so nothing can be added behind it.  Each failure is reported with the ADIF
  text and does not stop the rest. *)
procedure FlushLoggedMessages(aServer: TWSJTXServer);
var
   taken: TList;
   job: TWSJTXMessageJob;
   i: integer;
begin
   taken := TList.Create;
   try
      EnterCriticalSection(GWSJTXUILock);
      try
         i := 0;
         while (GMessageJobs <> nil) and (i < GMessageJobs.Count) do
            begin
            job := TWSJTXMessageJob(GMessageJobs[i]);
            if (job.Server = aServer) and (job.Kind = wmLoggedADIF) then
               begin
               taken.Add(job);
               GMessageJobs.Delete(i);
               end
            else
               begin
               Inc(i);
               end;
            end;
      finally
         LeaveCriticalSection(GWSJTXUILock);
      end;

      for i := 0 to taken.Count - 1 do
         begin
         job := TWSJTXMessageJob(taken[i]);
         try
            if OnMainThread then
               begin
               try
                  aServer.EvaluateLoggedADIF(job.Adif);
               except
                  on E: Exception do
                     begin
                     logger.Error('[uWSJTX] LOST QSO: logging a WSJT-X record ' +
                       'at Stop failed (' + E.Message + '): ' + job.Adif);
                     end;
                  end;
               end
            else
               begin
               logger.Error('[uWSJTX] LOST QSO: Stop was called off the main ' +
                 'thread, so a pending WSJT-X record could not be logged: ' +
                 job.Adif);
               end;
         finally
            job.Free;
         end;
         end;
   finally
      taken.Free;
   end;
end;

(* Cut every queued decode loose from aServer. Called once the server's listener
  is down, so nothing can be added behind it. *)
procedure DetachMessages(aServer: TWSJTXServer);
var
   i: integer;
begin
   EnterCriticalSection(GWSJTXUILock);
   try
      if GMessageJobs <> nil then
         begin
         for i := 0 to GMessageJobs.Count - 1 do
            begin
            if TWSJTXMessageJob(GMessageJobs[i]).Server = aServer then
               begin
               TWSJTXMessageJob(GMessageJobs[i]).Server := nil;
               end;
            end;
         end;
   finally
      LeaveCriticalSection(GWSJTXUILock);
   end;
end;

function PendingMessageOrder: string;
const
   KIND_LETTER: array[TWSJTXMessageKind] of char = ('C', 'S', 'X', 'L', 'D');
var
   i: integer;
begin
   Result := '';
   EnterCriticalSection(GWSJTXUILock);
   try
      if GMessageJobs <> nil then
         begin
         for i := 0 to GMessageJobs.Count - 1 do
            begin
            Result := Result + KIND_LETTER[TWSJTXMessageJob(GMessageJobs[i]).Kind];
            end;
         end;
   finally
      LeaveCriticalSection(GWSJTXUILock);
   end;
end;

function PendingMessageCount: integer;
begin
   EnterCriticalSection(GWSJTXUILock);
   try
      Result := 0;
      if GMessageJobs <> nil then
         begin
         Result := GMessageJobs.Count;
         end;
   finally
      LeaveCriticalSection(GWSJTXUILock);
   end;
end;

procedure QueueWSJTXUI(const aJob: TWSJTXUIJob);
begin
   WSJTXUIWork;

   { Already there: do it now rather than at the next idle, so a main-thread
     caller keeps the synchronous behaviour it has always had. }
   if OnMainThread then
      begin
      GWSJTXUI.Run(PtrInt(aJob));
      Exit;
      end;

   // QueueAsyncCall RAISES on a shut-down queue rather than returning False.
   if (Application = nil) or Application.Terminated then
      begin
      Exit;
      end;
   Application.QueueAsyncCall(GWSJTXUI.Run, PtrInt(aJob));
end;

{ The station WSJT-X is working, as a request to redraw rather than as six
  display calls made from a socket. }
procedure QueueStationDisplay(const aCall, aGrid: string);
begin
   EnterCriticalSection(GWSJTXUILock);
   try
      GStationCall := aCall;
      GStationGrid := aGrid;
   finally
      LeaveCriticalSection(GWSJTXUILock);
   end;
   QueueWSJTXUI(wjStation);
end;

// {$R *.dfm}

// Warn (non-modally) when the operator in a WSJT-X-logged ADIF record
// differs from TR4W's current operator -- the user may have changed the
// operator in one program but not the other.  The QSO is still logged
// as-is (with WSJT-X's operator); this only flags the mismatch so the
// user can reconcile it.  Banner + beep, never a modal dialog: FT4/FT8
// auto-sequences QSOs and the mismatch persists across all of them, so a
// per-QSO dialog would be unusable.
procedure WarnIfWSJTXOperatorMismatch(const adifOp, tr4wOp: OperatorType);
var
   msg, adifStr, tr4wStr : string;
begin
   // Trim so a blank or whitespace-only operator (e.g. a stray space
   // left in WSJT-X's Operator field, which arrives as <operator:1> )
   // is treated as "no operator" and never flags a mismatch.
   adifStr := Trim(CharBufferText(adifOp));
   tr4wStr := Trim(CharBufferText(tr4wOp));
   logger.Debug('[uWSJTX] op-mismatch check: ADIF=[%s] TR4W=[%s]',
                [adifStr, tr4wStr]);
   if (adifStr = '') or (tr4wStr = '') then
      begin
      Exit;
      end;
   if AnsiCompareText(adifStr, tr4wStr) = 0 then
      begin
      Exit;
      end;
   msg := 'OP MISMATCH: WSJT-X=' + adifStr + '  TR4W=' + tr4wStr;
   // QuickDisplayError = flashing QuickCommand banner + DoABeep, and it
   // auto-clears after ~30s.  (The bare SetTextInQuickCommandWindow used
   // before had no persistence, so the next status write overwrote it
   // before it could be seen.)
   QuickDisplayError(msg);
   logger.Warn('[uWSJTX] ' + msg);
end;

constructor TWSJTXServer.Create;
begin
  started := false;
  slCQMessage := TStringList.Create;
  FRxParts := TWSJTXReceivedParts.Create;
  FSendColorization := true;
  firstTime := true;
  udpServ := TIdUDPServer.Create(nil);
  udpServ.ThreadedEvent := true;
  // rsTrue causes TIdSocketHandle.Bind to call SetSockOpt(SO_REUSEADDR, True),
  // allowing JT-Alert (and other tools) to bind the same port simultaneously.
  udpServ.ReuseSocket := rsTrue;
  (* The port is the WSJT-X BROADCAST PORT setting (default 2237). It was
     hard-coded, so the setting saved and nothing read it. *)
  if FUDPPort = 0 then
     begin
     FUDPPort := Settings.Wsjtx.BroadcastPort;
     end;

  if FTCPPort = 0 then
     begin
     FTCPPort := 52002;
     end;

  (* One binding for the server's life; OpenUDP gives it its address and port. *)
  udpServ.Bindings.Add;
  udpServ.OnUDPRead := Self.OnServerRead;
  colorsDupeBack.R := $FF;
  colorsDupeBack.G := $00;
  colorsDupeBack.B := $00;

  colorsMultBack.R := $FF;
  colorsMultBack.G := $FF;
  colorsMultBack.B := $00;

  colorsDupeFore.R := $00;
  colorsDupeFore.G := $00;
  colorsDupeFore.B := $00;

  colorsMultFore.R := $00;
  colorsMultFore.G := $00;
  colorsMultFore.B := $00;


  if Settings.Wsjtx.RadioControlEnabled then
     begin
     logger.Debug('[WSJT-X]Creating tcpServ on port %d',[FTCPPort]);
     tcpServ := TIdTCPServer.Create(nil);
     logger.Debug('[WSJT-X] Created tcpServ on port %d',[FTCPPort]);
     tcpServ.OnExecute := Self.IdTCPServer1Execute;
     tcpServ.OnConnect := Self.IdTCPServer1Connect;
     tcpServ.OnDisconnect := Self.IdTCPServer1Disconnect;
     end;
end;

constructor TWSJTXServer.Create(nUDPPort: integer; nTCPPort: integer);
begin
  FUDPPort := nUDPPort;
  FTCPPort := nTCPPort;
  inherited Create;
end;

{constructor TWSJTXServer.Create(radio: radioObject);
begin
   inherited Create;
   Self.radio := radio;
end;
}
procedure TWSJTXServer.JoinMulticastGroup(const AGroupIP: string);
var
   i: Integer;
begin
   // Join the multicast group on every bound socket handle so the OS delivers
   // multicast datagrams to this socket.  SO_REUSEADDR (set via udpServ.ReuseSocket)
   // allows JT-Alert and other tools to bind the same port simultaneously.
   if not udpServ.Active then
      begin
      logger.Warn('[WSJT-X] JoinMulticastGroup called but UDP server not active');
      exit;
      end;
   if logger.IsInfoEnabled then
      begin
      logger.Info('[WSJT-X] Joining multicast group ' + AGroupIP);
      end;
   for i := 0 to udpServ.Bindings.Count - 1 do
      begin
      try
         GStack.AddMulticastMembership(udpServ.Bindings[i].Handle, AGroupIP, '0.0.0.0');
         if logger.IsInfoEnabled then
            begin
            logger.Info('[WSJT-X] Joined multicast group ' + AGroupIP +
                        ' on binding ' + IntToStr(i));
            end;
      except
         on E: Exception do
            if logger.IsWarnEnabled then
               begin
               logger.Warn('[WSJT-X] Failed to join multicast group ' + AGroupIP +
                           ' on binding ' + IntToStr(i) + ': ' + E.Message);
               end;
      end;
      end;
end;

function TWSJTXServer.Running: boolean;
begin
   Result := started;
end;

(* THE PORT GOES ON THE BINDING, NOT ON DefaultPort: Indy copies DefaultPort
  into a binding when the binding is ADDED and never again, so a server given a
  new DefaultPort opened the old port (read in IdSocketHandle.pas). *)
procedure TWSJTXServer.OpenUDP;
begin
   udpServ.Bindings[0].IP   := FListenAddress;
   udpServ.Bindings[0].Port := FUDPPort;
   FMulticastGroup := Settings.Wsjtx.MulticastGroup;
   try
      udpServ.Active := true;
      started := true;
      logger.Info('[WSJT-X] Listening on UDP port %d', [FUDPPort]);
      // Join multicast group if configured (e.g. '224.0.0.1' to match WSJT-X
      // default).  This allows JT-Alert and TR4W to both receive from WSJT-X
      // simultaneously.  Leave empty for legacy unicast/loopback operation.
      if FMulticastGroup <> '' then
         begin
         JoinMulticastGroup(FMulticastGroup);
         end;
   except
      on E: Exception do
         begin
         logger.Error('[WSJT-X] Exception binding UDP port ' + IntToStr(FUDPPort) + ': ' + E.Message);
         QuickDisplay('WSJT-X bind error port ' + IntToStr(FUDPPort) + ': ' + E.Message);
         end;
   end;
end;

(* Closing waits for the listener thread to end, so nothing is read from the old
  port after this. The messages it queued stay queued: they are this server's,
  and a logged QSO among them must still be logged. *)
procedure TWSJTXServer.CloseUDP;
begin
   started := false;
   udpServ.Active := false;
   (* The link was to the old port. WSJT-X's next heartbeat says it is back. *)
   WSJTXState.Connected := False;
end;

procedure TWSJTXServer.ApplySettings;
begin
   if OffMainThread('ApplySettings') then
      begin
      Exit;
      end;

   FSendColorization := Settings.Wsjtx.SendHighlights;

   if started and
      ((not Settings.Wsjtx.Enabled)                    or
       (FUDPPort <> Settings.Wsjtx.BroadcastPort)      or
       (FMulticastGroup <> Settings.Wsjtx.MulticastGroup)) then
      begin
      CloseUDP;
      end;
   FUDPPort := Settings.Wsjtx.BroadcastPort;

   if Settings.Wsjtx.Enabled then
      begin
      Start;
      end
   else
      begin
      Stop;
      end;

   (* The main window's box follows the SETTING as well as the link: turned
     off it goes, and no state change comes to say so. *)
   RefreshWSJTXIndicator;
end;

procedure TWSJTXServer.Start;
begin
   { DELIBERATELY NOT SETTING WSJTXState.Connected HERE.  Binding a socket is
     not a link -- only a heartbeat from WSJT-X proves one, and that is where it
     is set.  A green indicator the moment the server starts would be the same
     lie in the other direction. }
   if not started then
      begin
      OpenUDP;

   (* Not when it is up already: it stays up while the UDP port changes, and
     Indy refuses to change the bindings of a running server. *)
   if (tcpServ <> nil) and (not tcpServ.Active) then
      begin
      tcpServ.Bindings.Clear;
      tcpServ.MaxConnections := 1; // Just allow the single client
      tcpServ.Bindings.Add.Port := FTCPPort;
         try
            tcpServ.Active := true;
         except
            on E: Exception do
               begin
               logger.Error('Exception when making TCP server active - Is DX Commander running?: exception=%s', [E.Message]);
               QuickDisplay(TC_ERROROFFERINGCOMMANDERPROXYTCPPORT);
               end;
          end;
      end;
      end;
end;

procedure TWSJTXServer.Stop;
begin
  { THE LINK IS GONE BECAUSE WE STOPPED LISTENING, AND THAT COUNTS.

    WSJTXState was only ever cleared by WSJT-X's own disconnect path, so turning
    the server off left Connected True -- and the indicator on the main window
    stayed GREEN with nothing behind it.  NY4I found that on the bench,
    2026-08-24: "I disabled WSJT-X in the program but the WSJT-X box is still
    green."

    Set BEFORE the sockets close, not after, so the state is already right if
    closing raises.  Outside the `started` guard for the same reason: a Stop
    that finds nothing to stop must still leave the indicator correct. }
  WSJTXState.Connected := False;

  try
     (* EACH ON ITS OWN: the TCP server can be up with no UDP socket, when the
       UDP port could not be opened. *)
     if started then
        begin
        CloseUDP;
        end;
     if (tcpServ <> nil) and tcpServ.Active then
        begin
        tcpServ.IOHandler.Shutdown;
        tcpServ.Active := false;
        end;
  finally
     (* AFTER the listener is down, so nothing can queue behind this. A decode
       already queued is then popped and dropped rather than evaluated against a
       server that has stopped -- or been freed. *)
     FlushLoggedMessages(Self);
     DetachMessages(Self);
  end;
end;

destructor TWSJTXServer.Destroy;
begin
  Stop;
  FreeAndNil(udpServ);

  if tcpServ <> nil then
     begin
     (* Stop has deactivated it; freeing it needs no Shutdown, and IOHandler is
       nil on a server that never went active. *)
     FreeAndNil(tcpServ);
     end;

  FreeAndNil(slCQMessage);
  FreeAndNil(FRxParts);
  inherited Destroy;
end;

procedure TWSJTXServer.SetTCPPort(nPort: integer);
begin
  Self.FTCPPort := nPort;
end;

procedure TWSJTXServer.OnServerRead(ASender: TIdUDPListenerThread; const AData:
  TIdBytes; ABinding: TIdSocketHandle);
var
  index: Integer;
  magic, schema, messageType: LongInt;
  id, mode, DXCall, report, TXMode, message, DXGrid, DEGrid, DECall,
    reportReceived: string;
  call: CallString;
  TXPower, comments, DXName, adif: string;
  i: integer;
  foundCall: boolean;
  foundGrid: boolean;

  isNew, TXEnabled, transmitting, Decoding: Boolean;
  tm: Longword;
  //ztime: TDateTime;
  DT: Double;
  DF: Cardinal;
  date: TDateTime;
  RXDF, TXDF: integer;
  grid: string;
  shortStr: shortString;
  //len: integer;
  newMessage: string;
  //n: integer;
  //callIndex: integer;
  //gridIndex: integer;

begin
  //FUDP.IdUDPServer1.Bindings := '127.0.0.1:2237,[::]:2237';
  index := 0;
  peerPort := ABinding.PeerPort;
  newMessage := '';
  //  peerPort := 2237;

  while index < Length(AData) do
     begin
     Unpack(AData, index, magic);
     //DEBUGMSG('WSJTX >>> index:' + IntToStr(index) + ' magic:$' + IntToHex(magic,8));
     if (magic = LongInt($ADBCCBDA)) and (index < Length(AData)) then
        begin
        Unpack(AData, index, schema);
        if (schema = 2) and (index < Length(AData)) then
           begin
           Unpack(AData, index, messageType);
           Unpack(AData, index, id);
           if logger.IsTraceEnabled then
              begin
              logger.trace('[uWSJTX] Message type:' + IntToStr(messageType) +
                ' from:[' + id + ']');
              end;

           case messageType of
             WSJTX_MESSAGETYPE_HEARTBEATV:
               begin
                 logger.trace('[uWSJTX] WSJTX >>> Heartbeat!');
                 if logger.IsTraceEnabled then
                    begin
                    logger.trace('[uWSJTX] In UDP Heartbeat, Radio frequency = ' +
                      IntToStr(radio1.CurrentStatus.VFO[VFOA].Frequency));
                    end;
                 // A NETWORK THREAD SETS STATE, NOT A WIDGET.  This used to
                 // name the element, choose its caption and choose whether it
                 // was visible -- three appearance decisions taken on an Indy
                 // UDP listener thread.  They are in uStateBridge now.
                 WSJTXState.Connected := True;
                 isConnected := true;
                 if firstTime then
                    begin
                    ClearColors(id);
                    firstTime := false;
                    end;
               end;
             WSJTX_MESSAGETYPE_STATUSV:
               begin
                 logger.trace('[uWSJTX] WSJTX_MESSAGETYPE_STATUSV message received');
                 Unpack(AData, index, frequency);
                 Unpack(AData, index, mode);
                 Unpack(AData, index, DXCall);
                 Unpack(AData, index, report);
                 Unpack(AData, index, TXMode);
                 Unpack(AData, index, TXEnabled);
                 Unpack(AData, index, transmitting);

                 Unpack(AData, index, Decoding);
                 Unpack(AData, index, RXDF);
                 Unpack(AData, index, TXDF);
                 Unpack(AData, index, DECall);
                 Unpack(AData, index, DEGrid);
                 Unpack(AData, index, DXGrid);

                 if logger.IsTraceEnabled then
                    begin
                    logger.trace('[uWSJTX] WSJTX Status>>> Frequency: ' +
                      IntToStr(frequency) + ' Mode: ' + mode + ' DX Call: ' + DXCall
                      + ' Report: ' + report + ' TX Mode: ' + TXMode +
                        ' TX Enabled: ' + BooleanToStr(TXEnabled)
                      + ' Transmitting: ' + BooleanToStr(transmitting) +
                        ' Decoding: ' + BooleanToStr(Decoding)
                      + ' RXDF: ' + intToStr(RXDF) + ' TXDF: ' + intToStr(TXDF) +
                        ' DECall: ' + DECall + ' DEGrid: ' + DEGrid
                      + ' DXGrid: ' + DXGrid);
                    end;
                 (* WSJT-X IS RUNNING A QSO: stamped here, on the listener, because
                   the radio polling thread asks it (a dial moved for the
                   transmission is not the operator tuning away). Atomic. *)
                 if TXEnabled or transmitting then
                    begin
                    WSJTXState.NoteDriving;
                    end;
                 FLastStatusDXCall := DXCall;
                 (* THE REST OF THIS ARM -- following the dial frequency to a band,
                   putting the station in the call window, the display batch --
                   reads and writes main-thread state.  Hand it over. *)
                 PostStatus(frequency, DXCall, DXGrid, transmitting);
                 end;

             WSJTX_MESSAGETYPE_DECODEV:
               begin {............................................................Decode}
                 logger.trace('[uWSJTX] WSJTX_MESSAGETYPE_DECODEDVV message received');
                 // This is where we need to look for CQ decodes and highlight the call by sending back
                 // a message to the UDP receiver in WSJT-X.
                 Unpack(AData, index, isNew);
                 Unpack(AData, index, tm);
                 //ztime := IncMilliSecond(0, tm);
                 Unpack(AData, index, SNR);
                 Unpack(AData, index, DT);
                 Unpack(AData, index, DF);
                 Unpack(AData, index, mode);
                 Unpack(AData, index, message);

                 //logger.debug('[uWSJTX] Decode: IsNew=%s %s %d %s %d %s %s %s %s %d',
                 //               [BoolToStr(isNew),FormatDateTime('hhmm',ztime),tm,FloatToStrF(DT, ffGeneral,4,1),
                 //                DF,mode, message,timeToStr(ztime), FloatToStr(DT), tm]);

                 (* A message from the station WSJT-X is working to somebody:
                   the second word is its call. The listener only compares;
                   whether it is addressed to US is the main thread's. *)
                 if (MidStr(message, 1, 2) <> 'CQ') and
                    (FLastStatusDXCall <> '') then
                    begin
                    PostDecode(FLastStatusDXCall, message);
                    end;

                 if MidStr(message, 1, 2) = 'CQ' then
                    begin
                    slCQMessage.Clear;
                    slCQMessage.Delimiter := ' ';
                    // cq ny4i el87     a1   OR cq fd ny4i el87  a1
                    slCQMessage.DelimitedText := message;
                    logger.debug('[uWSJTX] Processing message %s', [message]);

                    { INITIALISED HERE, AND THEY NEVER WERE.

                      foundCall and foundGrid are plain local booleans of
                      OnServerRead, and Pascal does not zero locals.  Every
                      other local in that block is a STRING -- a managed type
                      the compiler DOES initialise -- which is exactly why this
                      survived: the variables either side of them are safe.

                      Entered with stack garbage, a True foundCall skips the
                      callsign search entirely, DXCall stays '', and the
                      `if call <> ''` guard below drops the decode. NO
                      HIGHLIGHT IS SENT AND NOTHING IS LOGGED -- the
                      "not present in CQ message" warning cannot fire either,
                      because it needs one of the flags to be False.

                      MEASURED, tr4w.log 2026-08-30: 65 CQ messages processed,
                      9 callsigns found, 5 grids found, and the warning fired
                      ZERO times. That zero is the proof -- 56 decodes went
                      through the search and reported neither success nor
                      failure. NY4I saw it as a worked dupe (HK3YL) that
                      WSJT-X never coloured.

                      The `if call <> ''` guard is what keeps this from being
                      worse than a no-op: without it a stale or empty call
                      would have been sent to WSJT-X as a highlight. }
                    foundCall := False;
                    foundGrid := False;
                    (* And the two strings they guard: both are locals of this
                      handler, and a datagram that carried another message
                      first would otherwise hand THAT message's call or grid
                      to this decode. *)
                    DXCall := '';
                    grid := '';

                    if slCQMessage[0] = 'CQ' then
                       begin
                       for i := 1 to slCQMessage.Count - 1 do
                          // We start at one to skip the CQ
                          begin
                          if not foundCall then
                             begin
                             if IsAGoodCall(slCQMessage[i]) then
                                begin
                                foundCall := true;
                               // CallIndex := i;
                                DXCall := slCQMessage[i];
                                logger.debug('Found callsign %s', [DXCall]);
                                end;
                             end
                          else if not foundGrid then
                             begin
                             shortStr := slCQMessage[i];
                             if LooksLikeAGridIgnoreAE(shortStr) then
                                begin
                                foundGrid := true;
                                //gridIndex := i;
                                grid := slCQMessage[i];
                                logger.debug('Found grid %s', [grid]);
                                end;
                             end;

                       
                          if (foundCall) and (foundGrid) then
                             begin
                             Break;
                             end;
                          end;
                    if (not foundCall) or (not foundGrid) then
                       begin
                       logger.Warn('Either DXCall (%s) or grid (%s) was not present in CQ message: %s', [DXCall, grid, message]);
                       end;
                    call := DXCall;
                    if call <> '' then
                       begin
                       (* HAND-OFF, NOT EVALUATION.  This handler runs on the
                         UDP listener thread; the dupe and multiplier tests read
                         main-thread state.  See WHICH THREAD RUNS WHAT. *)
                       PostCQDecode(call, grid, id, frequency);
                       end
                    else
                       begin
                       logger.warn('[uWSJTX] Call is blank for message = ' +
                         message);
                       end;
                       end;
                    end;
               end;

             WSJTX_MESSAGETYPE_CLEARV:
                begin
                logger.trace('[uWSJTX] WSJTX_MESSAGETYPE_CLEARV message received');
                PostClear;
                end;

             WSJTX_MESSAGETYPE_QSOV:
               begin {..........I may grab this from the ADIF record so this would not be needed   QSO logged}
                 logger.trace('[uWSJTX] WSJTX_MESSAGETYPE_QSOV message received');
                 if logger.IsTraceEnabled then
                    begin
                    Unpack(AData, index, date);
                    Unpack(AData, index, DXCall);
                    Unpack(AData, index, DXGrid);
                    Unpack(AData, index, frequency);
                    Unpack(AData, index, mode);
                    Unpack(AData, index, report);
                    Unpack(AData, index, reportReceived);
                    Unpack(AData, index, TXPower);
                    Unpack(AData, index, comments);
                    Unpack(AData, index, DXName);
                    end;

                 if logger.IsTraceEnabled then
                    begin
                    logger.Trace('[uWSJTX::WSJTX_MESSAGETYPE_QSOV] QSO logged: Date:' +
                      FormatDateTime('dd-mmm-yyyy hh:mm:ss', date)
                      + ' DX Call:' + DXCall + ' DX Grid:' + DXGrid
                      + ' Frequency:' + IntToStr(frequency) + ' Mode:' + mode +
                        ' Report sent: ' + report
                      + ' Report received:' + reportReceived + ' TX Power:' + TXPower
                      + ' Comments:' + comments + ' Name:' + DXName);
                    end;
               end;
             WSJTX_MESSAGETYPE_CLOSEV:
               begin
                 logger.Info('[uWSJTX] WSJT-X close message received');
                   // We may want to indicate it somehow on main screen
                 WSJTXState.Connected := False;
                 isConnected := false;
               end;
             WSJTX_MESSAGETYPE_WSPRDECODEV:
               begin
                 logger.Trace('[uWSJTX] Received message WSJTX_MESSAGETYPE_WSPRDECODEV');
               end;
             WSJTX_MESSAGETYPE_LOGGEDADIFV:
               begin // Note that ParseADIFRecord has some logic to determine where to put the gridsquare
                 logger.Trace('[uWSJTX] Received message WSJTX_MESSAGETYPE_LOGGEDADIFV');
                 if logger.IsDebugEnabled then
                    begin
                    logger.debug('[uWSJTX] TotalContacts at start of uWSJTX ADIF UDP message = ' + IntToStr(TotalContacts));
                    end;
                 Unpack(AData, index, adif);
                 logger.Trace('[uWSJTX] >>> ADIF Record to log: ' + adif);
                 (* HAND-OFF: parse, locate, ParametersOkay and LogContact all run on
                   the main thread, in arrival order -- see EvaluateLoggedADIF. *)
                 PostLoggedADIF(adif);
               end;
           else
             begin
               logger.Error('[uWSJTX]  >>> Unrecognized message type: %d',
                 [messageType]);
             end;
           end;
           end;
        end;
     end;
end;

procedure TWSJTXServer.PostCQDecode(const aCall, aGrid, aId: string;
  aFrequency: Int64);
var
   job: TWSJTXMessageJob;
begin
   job := TWSJTXMessageJob.Create;
   job.Kind := wmCQDecode;
   job.Server := Self;
   job.Call := aCall;
   job.Grid := aGrid;
   job.Id := aId;
   job.Frequency := aFrequency;
   HandOffMessage(job);
end;

procedure TWSJTXServer.PostStatus(aFrequency: Int64; const aDXCall,
  aDXGrid: string; aTransmitting: boolean);
var
   job: TWSJTXMessageJob;
begin
   job := TWSJTXMessageJob.Create;
   job.Kind := wmStatus;
   job.Server := Self;
   job.Call := aDXCall;
   job.Grid := aDXGrid;
   job.Frequency := aFrequency;
   job.Transmitting := aTransmitting;
   HandOffMessage(job);
end;

procedure TWSJTXServer.PostClear;
var
   job: TWSJTXMessageJob;
begin
   job := TWSJTXMessageJob.Create;
   job.Kind := wmClear;
   job.Server := Self;
   HandOffMessage(job);
end;

procedure TWSJTXServer.PostLoggedADIF(const aAdif: string);
var
   job: TWSJTXMessageJob;
begin
   job := TWSJTXMessageJob.Create;
   job.Kind := wmLoggedADIF;
   job.Server := Self;
   job.Adif := aAdif;
   HandOffMessage(job);
end;

(* A decode whose SECOND word is the station WSJT-X is working (aDXCall, the
  last STATUS's): only those are handed over, so the queue sees one message in
  a cycle, not every decode. The first word is checked on the main thread,
  where the operator's call is read. Joins the ONE FIFO, so it lands in order
  with the STATUS and LOGGED messages around it. *)
procedure TWSJTXServer.PostDecode(const aDXCall, aMessage: string);
var
   job: TWSJTXMessageJob;
   rest: string;
   second: string;
   gap: integer;
begin
   rest := TrimLeft(aMessage);
   gap := Pos(' ', rest);
   if gap = 0 then
      begin
      Exit;
      end;
   rest := TrimLeft(Copy(rest, gap + 1, Length(rest)));
   gap := Pos(' ', rest);
   if gap = 0 then
      begin
      second := rest;
      end
   else
      begin
      second := Copy(rest, 1, gap - 1);
      end;
   if WSJTXBaseCall(second) <> WSJTXBaseCall(aDXCall) then
      begin
      Exit;
      end;

   job := TWSJTXMessageJob.Create;
   job.Kind := wmAddressedDecode;
   job.Server := Self;
   job.Call := aDXCall;
   job.Text := aMessage;
   HandOffMessage(job);
end;

(* The station's exchange is forgotten with its QSO: the call changed, the QSO
  was logged, WSJT-X said Clear. *)
procedure TWSJTXServer.ForgetReceivedExchange;
begin
   FRxParts.Clear;
   FRxCall := '';
   FWrittenExchange := '';
end;

(* A MESSAGE FROM THE STATION WSJT-X IS WORKING, as the exchange window's text.
  Main thread: it reads and writes the entry fields.

  WHAT IS WRITTEN, AND WHEN. The text is composed from everything that station
  has sent in this QSO (the grid in its first reply, the report in the next)
  in the contest's own fields (uWSJTXExchangeText). It goes into the exchange
  window only when that window is EMPTY or still holds the text written here
  earlier for this QSO, so the operator's own typing is never overwritten, and
  never when it is already there, so a repeated decode does not flicker. The
  call window must hold the DX call. The logged QSO still comes from the
  LOGGED message; this is for the operator to see and fix beforehand. *)
procedure TWSJTXServer.EvaluateDecode(const aDXCall, aMessage: string);
var
   text: string;
   current: string;
   fields: ExchangeInformationRecord;
begin
   if OffMainThread('EvaluateDecode') then
      begin
      Exit;
      end;
   Inc(FMessagesEvaluated);

   (* THE ESCAPE FROM "LOGGED, NOT PUT BACK": the station WSJT-X logged opens a
     new QSO with us (a grid, or a plain report -- not an R-report, which it
     repeats when it missed our RR73). The next STATUS may then put its call.
     Cheap and safe in both directions: a deliberate re-work of the same call
     always starts with such a message. *)
   if WSJTXIsTheLoggedCall(aDXCall, FLoggedCall) and
      WSJTXOpensANewQso(aMessage, string(Settings.My.Call), aDXCall) then
      begin
      logger.debug('[uWSJTX] %s opens a new QSO (%s): the logged call may be put again',
                   [aDXCall, Trim(aMessage)]);
      FLoggedCall := '';
      end;

   if WSJTXBaseCall(EntryText(TR4WCallEdit)) <> WSJTXBaseCall(aDXCall) then
      begin
      Exit;
      end;

   if WSJTXBaseCall(FRxCall) <> WSJTXBaseCall(aDXCall) then
      begin
      ForgetReceivedExchange;
      FRxCall := aDXCall;
      end;

   if not WSJTXParseAddressedMessage(aMessage, string(Settings.My.Call),
                                     aDXCall, FRxParts) then
      begin
      Exit;
      end;

   fields := ContestReceivedExchangeFields(ActiveContest(Contest));
   if not WSJTXExchangeForMode(fields, FRxParts, ActiveMode = Digital, text) then
      begin
      Exit;
      end;

   current := EntryText(TR4WExchangeEdit);
   if current = text then
      begin
      FWrittenExchange := text;
      Exit;
      end;
   if (current <> '') and (current <> FWrittenExchange) then
      begin
      logger.debug('[uWSJTX] exchange window holds the operator''s text; %s not written',
                   [text]);
      Exit;
      end;

   logger.debug('[uWSJTX] exchange for %s from "%s": %s',
                [aDXCall, Trim(aMessage), text]);
   SetEntryText(TR4WExchangeEdit, text);
   FWrittenExchange := text;
end;

(* The STATUS message's effects: follow the dial to a band when no radio is
  defined, and put the station WSJT-X is calling in the call window. Main
  thread. sCallSentToWindow is therefore main-thread-only, with
  ReadyForNextQSO's reset. *)
procedure TWSJTXServer.EvaluateStatus(aFrequency: Int64; const aDXCall,
  aDXGrid: string; aTransmitting: boolean);
var
   TempBand: BandType;
   TempMode: ModeType;
begin
   if OffMainThread('EvaluateStatus') then
      begin
      Exit;
      end;
   Inc(FMessagesEvaluated);

   // Issue #978: with no radio defined, follow the WSJT-X dial
   // frequency to set the active band (band only, and only on an
   // actual change).  GoToBand applies the same multi-band gate
   // and display refresh as an Alt-B band change.
   if (ActiveRadioPtr.RadioModel = NoInterfacedRadio) and
      (ActiveRadioPtr.tFactoryObject = nil) then
      begin
      GetBandMapBandModeFromFrequency(aFrequency, TempBand, TempMode);
      if (TempBand <> NoBand) and (TempBand <> ActiveBand) then
         begin
         logger.debug('[uWSJTX] No radio defined; following WSJT-X to band '
           + string(BandStringsArray[TempBand]) + ' (' + IntToStr(aFrequency)
           + ' Hz)');
         GoToBand(TempBand);
         end;
      end;

   (* THE SUPPRESSION AFTER A LOGGED QSO ENDS WHEN WSJT-X'S DX CALL CHANGES
     (another call, or none) -- not by a timer: tr4w.log 2026-11-25 07:47 shows
     the logged call stay WSJT-X's DX call for minutes while it sent CQ. *)
   if (FLoggedCall <> '') and (not WSJTXIsTheLoggedCall(aDXCall, FLoggedCall)) then
      begin
      logger.debug('[uWSJTX] WSJT-X DX call is now "%s": %s may be put again',
                   [aDXCall, FLoggedCall]);
      FLoggedCall := '';
      end;

   if aTransmitting then
      begin
      logger.debug('[uWSJTX] Calling station %s, TotalContacts = %d',
        [aDXCall, TotalContacts]);
      if aDXCall <> sCallSentToWindow then
         begin
         sCallSentToWindow := aDXCall;
         ForgetReceivedExchange;
         if WSJTXIsTheLoggedCall(aDXCall, FLoggedCall) then
            begin
            (* The call WSJT-X has just logged and still names: not put back
              (it came back flagged a dupe, every 30 seconds). *)
            logger.debug('[uWSJTX] %s was logged by WSJT-X and is still its DX call: not put in the window',
                         [aDXCall]);
            end
         else
            begin
            //ShowStationInformation(@DXCall);
            PutCalltoCallWindow(aDXCall);
            (* Was six display calls made straight from the UDP listener; the
              grid-vs-2-character choice moved with them because it belongs
              beside the drawing it qualifies. *)
            QueueStationDisplay(aDXCall, aDXGrid);
            end;
         end
      else
         begin
         (* THE SAME CALL, STILL BEING TRANSMITTED TO. It was said "was not
           equal" here, and it IS equal -- the line was wrong. *)
         logger.debug('[uWSJTX] DXCall (%s) is already the call put in the window', [aDXCall]);
         (* PUT BACK A CALL SOMETHING ELSE CLEARED (NY4I, 2026-11-25: the dial
           WSJT-X moved for its transmission cleared it, and nothing put it
           back). The rule: the call window is EMPTY and this call is the one
           WSJT-X is transmitting to, AND the operator did not clear it
           (Escape and the logging paths leave the call in
           EscapeDeletedCallEntry), AND this call is not the one WSJT-X
           logged and still names (FLoggedCall, until its DX call changes). *)
         if WSJTXShouldRestoreCall(aDXCall, string(EscapeDeletedCallEntry),
                                   FLoggedCall,
                                   EntryText(TR4WCallEdit) = '') then
            begin
            logger.debug('[uWSJTX] call window was empty while WSJT-X transmits to %s: put back', [aDXCall]);
            PutCalltoCallWindow(CallString(aDXCall));
            end;
         end;
      end
   else
      begin
      logger.debug('[uWSJTX]Status message received for %s, but Transmitting is false in WSJT-X UDP Message', [aDXCall]);
      end;
end;

procedure TWSJTXServer.EvaluateClear;
begin
   if OffMainThread('EvaluateClear') then
      begin
      Exit;
      end;
   Inc(FMessagesEvaluated);
   HandleMessage_Clear;
end;

(* MAY A STATE BE TAKEN FROM A WSJT-X GRID FOR THIS CONTEST? (issue 52.) No
  contest declares "my QTH is a state", so this is the smallest answer built
  from what each contest does declare: it has a domestic multiplier looked up
  in a domestic file, that file is not the ARRL section list, and its exchange
  is not itself a grid. The caller then asks the contest's own table whether
  the state is one of its QTHs (DomesticQTHAndKeyOf), so a contest whose keys
  are counties or provinces simply declines. *)
function WSJTXContestTakesAStateFromGrid(aContest: TContestBase): boolean;
begin
   Result := ContestHasDomesticMultiplier(aContest)       and
             ContestUsesDomesticFile(aContest)            and
             (not ContestQTHIsAnARRLSection(aContest))    and
             (not ContestReceivesGridSquareExchange(aContest)) and
             (not ContestHasGridSquareMultiplier(aContest))    and
             (not ContestHasGridFieldMultiplier(aContest));
end;

(* THE GRIDSQUARE OF A LOGGED-ADIF RECORD, '' when it has none. The tag name
  is read case-insensitively: WSJT-X writes it in lower case. *)
function WSJTXGridOfADIF(const aAdif: string): string;
var
   fields: TADIFFieldList;
   i: integer;
begin
   Result := '';
   ParseADIFFieldsList(aAdif, fields);
   for i := 0 to High(fields) do
      begin
      if SameText(fields[i].Name, 'GRIDSQUARE') then
         begin
         Result := fields[i].Value;
         Exit;
         end;
      end;
end;

(* A STATE FROM THE GRID, ONLY WHEN IT IS CERTAIN (issue 52, NY4I): a grid in
  exactly one state, in a contest that takes a state, and nothing was already
  received. An ambiguous grid fills NOTHING; aComment says which states are
  possible. Main thread: it asks the contest. *)
procedure DeriveStateFromWSJTXGrid(const aAdif: string;
                                   var aExch: ContestExchange;
                                   out aComment: string);
var
   grid: string;
   state: string;
   domesticQTH: string;
   key: string;
begin
   aComment := '';
   if aExch.QTHString <> '' then
      begin
      Exit;
      end;
   if not WSJTXContestTakesAStateFromGrid(ActiveContest(Contest)) then
      begin
      Exit;
      end;
   grid := WSJTXGridOfADIF(aAdif);
   case StateOfGrid(grid, state) of
      gskUnique:
         begin
         if DomesticQTHAndKeyOf(state, domesticQTH, key) then
            begin
            (* THE STATE AS THE TABLE RESOLVES IT, not the text alone: the
               inbound path no longer parses the QTH as typed text
               (2026-11-25), so the domestic QTH and its multiplier key
               are written here, from the lookup this already made --
               what typed entry's FoundDomesticQTH writes. *)
            aExch.QTHString := ShortString(state);
            aExch.DomesticQTH := ShortString(domesticQTH);
            aExch.DomMultQTH := ShortString(key);
            logger.Debug('[uWSJTX] grid %s is only in %s: state taken from the grid',
                         [grid, state]);
            end;
         end;
      gskAmbiguous:
         begin
         aComment := PossibleStatesComment(grid);
         end;
   end;
end;

(* A QSO WSJT-X logged: parse it, locate the call, check it and LOG IT.  Main
  thread, as typed entry is -- LogContact writes the log store and the sheet,
  ParametersOkay reads the entry state, and the flags below are the entry
  fields' own. *)
procedure TWSJTXServer.EvaluateLoggedADIF(const adif: string);
var
   TempRXData: ContestExchange;
   gridComment: string;
   loggedCall: string;
begin
   gridComment := '';
   if OffMainThread('EvaluateLoggedADIF') then
      begin
      Exit;
      end;
   Inc(FMessagesEvaluated);

   if Assigned(FLoggedADIFHook) then
      begin
      FLoggedADIFHook(adif);
      Exit;
      end;

   (* THE OPEN CONTEST'S RECORD: WSJT-X's CONTEST_ID is its overlay's, not
      this log's (the Delaware QSO Party's FT8 arrives as ARRL-FIELD-DAY), so
      it is not read -- see MainUnit.ParseSessionADIFRecord.  The parse, the
      check and the log write are uInboundQso's, shared with the N1MM listener
      and any other sender (issue 45); what is WSJT-X's own is between them. *)
   if ParseInboundADIF(adif, TempRXData) then
     // processed a record if true
      begin
      logger.Debug('[uWSJTX] QTHString is %s',[TempRXData.QTHString]);
      // Flag a WSJT-X/TR4W operator mismatch (non-modal).  Done
      // here, before the ParametersOkay gate, so it runs for
      // every parsed record regardless of whether the QSO logs.
      WarnIfWSJTXOperatorMismatch(TempRXData.ceOperator,
        CurrentOperator);

      logger.debug('[uWSJTX] TotalContacts right before update of NumberSent in uWSJTX ADIF UDP message = %d', [TotalContacts]);

      (* Issue 52: a state from the grid, only when the grid is in one state
         and the contest takes a state; an ambiguous grid is shown, not filled. *)
      DeriveStateFromWSJTXGrid(adif, TempRXData, gridComment);

      (* Taken before the log write: LogParsedInboundQso clears the record. *)
      loggedCall := string(TempRXData.Callsign);
      if LogParsedInboundQso(TempRXData, 'WSJT-X') = iqLogged then
         begin
         sCallSentToWindow := '';
         FLoggedCall := loggedCall;
         FLoggedTick := Int64(GetTickCount64);
         ForgetReceivedExchange;
         (* The QSO log has no comment field, so the candidates of an
            ambiguous grid go to the status line (non-modal) and the log. *)
         if gridComment <> '' then
            begin
            logger.Info('[uWSJTX] %s', [gridComment]);
            QuickDisplay(gridComment);
            end;
         end;
      end;
end;

procedure TWSJTXServer.EvaluateCQDecode(const aCall, aGrid, aId: string;
  aFrequency: Int64);
var
   TempMode: ModeType;
   TempBand: BandType;
   call: CallString;
begin
   if OffMainThread('EvaluateCQDecode') then
      begin
      Exit;
      end;

   (* Stopped between the hand-off and now. HighlightCall would send through a
     socket that is no longer bound. *)
   if not started then
      begin
      Exit;
      end;

   Inc(FMessagesEvaluated);
   call := CallString(aCall);

   // Here we cheat a little bit on Frequency. The idea is that the status command is sent enough that it gives
   // us the frequency. So turn the frequency into the band.
   // We could also use the radio object to check
   GetBandMapBandModeFromFrequency(aFrequency, TempBand, TempMode);
   TempMode := Digital;
    // override TempMode since we know it is digital. Until a contest differentiates between FT8 and FT4 that is ok
   (* THE CLASSIFICATION IS LOGEDIT.ClassifyWorkingCall, shared with the
     Digital window (issue 460) so the two cannot disagree: a dupe wins, a
     dupe is marked only where the contest marks dupes, and multipliers are
     asked only where the contest counts any (ARRL-DIGI / CQ-WPX-DIGI count
     none).  WSJT-X message 13 matches on the CALLSIGN, so a multiplier
     found from the GRID still colours the call (NY4I spotted "Highlighting
     call GK03 as a MULT" when the grid was passed). *)
   (* eFT8 stands for every WSJT-X mode: no contest tells them apart for a
     dupe, and Vermont tells them from RTTY (issue 268). *)
   case ClassifyWorkingCall(call, TempBand, TempMode, aGrid, eFT8) of
      cwcDupe:
         begin
         logger.debug('[uWSJTX] %s is a DUPE', [aCall]);
         HighLightCall(aCall, 1, aId);
         end;
      cwcNewMult:
         begin
         logger.debug('[uWSJTX] %s is a MULT (from callsign)', [aCall]);
         HighlightCall(aCall, 2, aId);
         end;
      cwcNewDomesticMult:
         begin
         logger.debug('[uWSJTX] %s is a domestic MULT', [AnsiLeftStr(aGrid, 2)]);
         HighLightCall(aCall, 2, aId);
         end;
      else
         begin
         (* Neither: no highlight.  The operator works everyone by default;
           only the exceptions need a colour hint. *)
         end;
   end;
end;

{

Highlight Callsign In   13                     quint32    Integer

                           Id (unique key)        utf8
                           Callsign               utf8
                           Background Color       QColor
                           Foreground Color       QColor
                           Highlight last         bool

}

procedure TWSJTXServer.HighlightCall(sCall: string; color: integer; sId:
  string);
var
  AData: TIdBytes;
  messageType, magic, schema: LongInt;
  id: string;
  colorType: byte;
begin

  if not FSendColorization then
     begin
     logger.debug('[uWSJTX] FSendColorization is false so not highlighting %s',
       [sCall]);
     Exit;
     end;
  // Build a header for a message

     // Send colors for Dupes (QSOB4)

  magic := $ADBCCBDA;

  schema := 2;
  messageType := 13;
  id := sID;

  colorType := 1; // RGB

  pack(AData, magic); {.............................................Magic number}

  pack(AData, schema); {..............................................Schema}
  Pack(AData, messageType);
    {............................................MessageType}
  pack(AData, id); {..........................................ID}
  Pack(AData, Trim(sCall));

  if color = 1 then
    // DUPE  defaults to red - Add code to pull from config if there

     begin
     logger.debug('[uWSJTX] Highlighting call %s as a dupe with RGB colors %3d:%3d:%3d', [sCall, colorsDupeBack.R, colorsDupeBack.G, colorsDupeBack.B]);
     // Background QColor first

     Pack(AData, colorType); // RGB
     PackFF00(AData); // Alpha
     Pack(AData, Byte(colorsDupeBack.R));
     Pack(AData, Byte(0)); // Red
     Pack(AData, Byte(colorsDupeBack.G));
     Pack(AData, Byte(0)); // Green
     Pack(AData, Byte(colorsDupeBack.B));
     Pack(AData, Byte(0)); // Blue
     PackFF00(AData); //Pack(AData,Word(65280));   // R
     Pack(AData, Word(0)); // Padding

     // foreground
     Pack(AData, colorType); // RGB
     PackFF00(AData); // Alpha
     Pack(AData, Byte(colorsDupeFore.R));
     Pack(AData, Byte(0)); // Red
     Pack(AData, Byte(colorsDupeFore.G));
     Pack(AData, Byte(0)); // Green
     Pack(AData, Byte(colorsDupeFore.B));
     Pack(AData, Byte(0)); // Blue
     PackFF00(AData); //Pack(AData,Word(65280));   // R
     Pack(AData, Word(0)); // Padding
     end
  else if color = 2 then // multiplier
     begin // Background QColor first
     logger.debug('[uWSJTX] Highlighting call %s as a MULT with RGB colors %3d:%3d:%3d', [sCall, colorsMultBack.R, colorsMultBack.G, colorsMultBack.B]);
     Pack(AData, colorType);
     PackFF00(AData); //Pack(AData,Word(65280));     // Alpha
     Pack(AData, Byte(colorsMultBack.R));
     Pack(AData, Byte(0)); // Red
     Pack(AData, Byte(colorsMultBack.G));
     Pack(AData, Byte(0)); // Green
     Pack(AData, Byte(colorsMultBack.B));
     Pack(AData, Byte(0)); // Blue
     Pack(AData, Word(0)); // Padding
     Pack(AData, colorType);
     PackFF00(AData); //Pack(AData,Word(65280));     // Alpha
     Pack(AData, Byte(colorsMultFore.R));
     Pack(AData, Byte(0)); // Red
     Pack(AData, Byte(colorsMultFore.G));
     Pack(AData, Byte(0)); // Green
     Pack(AData, Byte(colorsMultFore.B));
     Pack(AData, Byte(0)); // Blue
     Pack(AData, Word(0)); // Padding
     end;

  Pack(AData, true); // Highlight last only
  logger.trace('[uWSJTX] Sending command to highlight ' + Trim(sCall));
  udpServ.SendBuffer('127.0.0.1', PeerPort, AData);

end;

procedure TWSJTXServer.ClearColors(sId: string);

var
  AData: TIdBytes;
  messageType, magic, schema: LongInt;
  id: string;
  //colorType: byte;

begin

  // Build a header for a message

  magic := $ADBCCBDA;

  schema := 2;
  messageType := 13;
  id := sID;

 // colorType := 0; // RGB

  pack(AData, magic); {.............................................Magic number}

  pack(AData, schema); {..............................................Schema}
  Pack(AData, messageType);
    {............................................MessageType}
  pack(AData, id); {..........................................ID}
  Pack(AData, ' '); // blank call?

  // Background QColor first

  //

  Pack(AData, Byte(0));
  Pack(AData, Word(0));
  Pack(AData, Word(0));
  Pack(AData, Word(0));
  Pack(AData, Word(0));
  Pack(AData, Byte(0));
  Pack(AData, Word(0));
  Pack(AData, Word(0));
  Pack(AData, Word(0));
  Pack(AData, Word(0));

  Pack(AData, true); // Highlight last only
  logger.debug('[uWSJTX] Sending Reset Colors');

  udpServ.SendBuffer('127.0.0.1', PeerPort, AData);

end;

(*procedure TWSJTXServer.SetDupeBackgroundColor(bRed: byte; bGreen: byte; bBlue: byte);
begin
   Self.colorsDupeBack.R := bRed;
   Self.colorsDupeBack.G := bGreen;
   Self.colorsDupeBack.B := bBlue;
end;
*)
procedure TWSJTXServer.SetDupeBackgroundColor(rgb: cardinal);
//var rgb: cardinal;
begin
  //rgb := ColorToRGB(tc);
  logger.Debug('[uWSJTX] Setting DupeBackgroundColor to %d:%d:%d',
    [GetRValue(rgb), GetGValue(rgb), GetBValue(rgb)]);
  Self.colorsDupeBack.R := GetRValue(rgb);
  Self.colorsDupeBack.G := GetGValue(rgb);
  Self.colorsDupeBack.B := GetBValue(rgb);
end;

{
procedure TWSJTXServer.SetMultBackgroundColor(bRed: byte; bGreen: byte; bBlue: byte);
begin
   Self.colorsMultBack.R := bRed;
   Self.colorsMultBack.G := bGreen;
   Self.colorsMultBack.B := bBlue;
end;
}
procedure TWSJTXServer.SetMultBackgroundColor(rgb: cardinal);
//var rgb: cardinal;
begin
  //rgb := ColorToRGB(tc);
  logger.Debug('[uWSJTX] Setting MultBackgroundColor to %d:%d:%d',
    [GetRValue(rgb), GetGValue(rgb), GetBValue(rgb)]);
  Self.colorsMultBack.R := GetRValue(rgb);
  Self.colorsMultBack.G := GetGValue(rgb);
  Self.colorsMultBack.B := GetBValue(rgb);
end;

{
procedure TWSJTXServer.SetDupeForegroundColor(bRed: byte; bGreen: byte; bBlue: byte);
begin
   Self.colorsDupeFore.R := bRed;
   Self.colorsDupeFore.G := bGreen;
   Self.colorsDupeFore.B := bBlue;
end;
}
procedure TWSJTXServer.SetDupeForegroundColor(rgb: cardinal);
//var rgb: cardinal;
begin
  //rgb := ColorToRGB(tc);
  logger.Debug('[uWSJTX] Setting DupeForegroundColor to %d:%d:%d',
    [GetRValue(rgb), GetGValue(rgb), GetBValue(rgb)]);
  Self.colorsDupeFore.R := GetRValue(rgb);
  Self.colorsDupeFore.G := GetGValue(rgb);
  Self.colorsDupeFore.B := GetBValue(rgb);
end;

{
procedure TWSJTXServer.SetMultForegroundColor(bRed: byte; bGreen: byte; bBlue: byte);
begin
   Self.colorsMultFore.R := bRed;
   Self.colorsMultFore.G := bGreen;
   Self.colorsMultFore.B := bBlue;
end;
}
procedure TWSJTXServer.SetMultForegroundColor(rgb: cardinal);
//var rgb: cardinal;
begin
  //rgb := ColorToRGB(tc);
  logger.Debug('[uWSJTX] Setting MultForegroundColor to %d:%d:%d',
    [GetRValue(rgb), GetGValue(rgb), GetBValue(rgb)]);
  Self.colorsMultFore.R := GetRValue(rgb);
  Self.colorsMultFore.G := GetGValue(rgb);
  Self.colorsMultFore.B := GetBValue(rgb);
end;

(* THREAD ASSESSMENT, 2026-10-14 -- this runs on Indy's TCP connection thread
  and is deliberately NOT handed to the main thread like the UDP messages.

  WHAT IT TOUCHES: radio1 / ActiveRadioPtr .CurrentStatus (VFO frequencies,
  Split, TXOn, ExtendedMode) -- records the radio polling thread rewrites;
  SetRadioFreq, PutRadioIntoSplit, PutRadioOutOfSplit and tPTTVIACAT, which
  command the radio; Settings.Ptt.ViaCommands, READ AND WRITTEN; and QuickDisplay
  (its panel write defers off the main thread by itself).

  WHY THE UDP PATTERN DOES NOT APPLY:
    * It is REQUEST / RESPONSE. CmdGetFreq, CmdGetTXFreq, CmdSendMode,
      CmdSendTx and CmdSendSplit answer on this connection, and WSJT-X gives up
      on a connection that does not answer within about a second (the TX / RX
      kludge below exists for exactly that). A queued job cannot answer; the
      thread would have to WAIT for the main thread, which adds latency
      whenever the UI is busy and can deadlock with Stop -- the main thread
      sits in tcpServ.Active := False waiting for this thread to finish.
    * CmdTX / CmdRX are PTT. Adding main-thread latency to keying is a worse
      defect than the one it would fix.
  WHAT IS WRONG TODAY: the status reads are unsynchronised snapshots of a record
  another thread is writing (the RadioStatusDiffers / seqlock observation in
  CLAUDE.md, Threading), and Settings.Ptt.ViaCommands is written from here.
  Both belong to the radio-status snapshot work and to a settings setter that
  marshals itself, not to this unit. Left as is, and recorded in
  docs/BENCH_QUEUE.md. *)
procedure TWSJTXServer.IdTCPServer1Execute(AContext: TIdContext);
var

  PeerPort: Integer;
  PeerIP: string;

  sFreq: string;
  sDebug: string;
  s: string;
  sReply: string;
  freq: extended;
  fieldName, fieldValue: string;
  saveDecimalSeparator: char;
  saveThousandSeparator: char;
  // Radio frequencies read ONCE per command branch.  See CmdGetFreq and
  // CmdGetTXFreq: both used to test the live field for zero and then read it
  // again to build the reply, so the value WSJT-X received was never the value
  // that passed the guard.
  vfoAFreq: longint;
  vfoBFreq: longint;

begin
  // ... get message from client
  saveDecimalSeparator := FormatSettings.DecimalSeparator;
  saveThousandSeparator := FormatSettings.ThousandSeparator;
  try
    AContext.Connection.IOHandler.ReadBytes(buffer, -1, true);
    sBuffer := BytesToString(buffer);
    RemoveBytes(buffer, length(sBuffer));

    // ... getting IP address, Port and PeerPort from Client that connected
    peerIP := AContext.Binding.PeerIP;
    peerPort := AContext.Binding.PeerPort;

    // ... message log
    Display('CLIENT', '[uWSJTX] (Peer=' + PeerIP + ':' + IntToStr(PeerPort) +
      ') ' + sBuffer);
    // ...

    { The TX and RX Kludge business is just that...a kludge. The problem is that WSJT-X wants to see the effected state change
      (TX on in response to a CmdTX or RX on in response to a CmdRX) in one second. Due to the polling interval of the attached radio
      we may not have a reply that fast. If WSJT-X does not get that, it aborts the connection. So we fool it. When the TX status
      change is requested, we force it to be what WSJT-X wants for 5 seconds to give us plenty of time to get the status from the radio.
      Not a great system but short of a much faster indication if we are transmitting, this seems to work.
      Work should be done to speed up the actual state change notification so this can be a truer indication or at least the
      timer lowered from 5 seconds.   // NY4I wrote this and the kludge--lest anyone else get blamed for this nastiness...
    }
    while Self.GetNextADIFField(sBuffer, fieldName, fieldValue) do
       begin
       if TXKludge then
          begin
          if SecondsBetween(txKludgeStart, Now) > KLUDGESECONDSV then
             begin
             TXKludge := false;
             end
          else
             begin
             logger.trace('[uWSJTX] TXKludge is true');
             end;
          end;

       if RXKludge then
          begin
          if SecondsBetween(rxKludgeStart, Now) > KLUDGESECONDSV then
             begin
             RXKludge := false;
             end
          else
             begin
             logger.trace('[uWSJTX] RXKludge is true');
             end;
          end;

       if fieldValue = 'CmdGetFreq' then
          begin
          // Guard and reply must use the SAME reading -- see the note in the var
          // block.  WSJT-X tunes itself from what it gets back here.
          vfoAFreq := radio1.CurrentStatus.VFO[VFOA].Frequency;
          if (ActiveRadioPtr.RadioModel = NoInterfacedRadio) or
            (vfoAFreq = 0) then
             begin
             logger.error('[uWSJTX] **** radio1.CurrentStatus.VFO[VFOA].Frequency = 0');
             logger.trace('[uWSJTX] Sending VFOA frequency as .000');
             AContext.Connection.IOHandler.Write('<CmdFreq:4>.000');
             end
          else
             begin
             // Commander interface forces . as decimal for Get
             saveDecimalSeparator := FormatSettings.DecimalSeparator;
             saveThousandSeparator := FormatSettings.ThousandSeparator;
             try
                FormatSettings.DecimalSeparator := '.';
                FormatSettings.ThousandSeparator := ',';
                sFreq := SysUtils.FormatFloat(',0.000', vfoAFreq / 1000);
                logger.Trace('[uWSJTX] Sending VFOA frequency: ' +
                             SysUtils.Format('<CmdFreq:%u>%s', [length(sFreq), sFreq]));
                AContext.Connection.IOHandler.Write(SysUtils.Format('<CmdFreq:%u>%s',
                                                    [length(sFreq), sFreq]));
             finally
                FormatSettings.DecimalSeparator := SaveDecimalSeparator;
                FormatSettings.ThousandSeparator := saveThousandSeparator;
             end;
             end;
          end
       else if fieldValue = 'CmdSetFreq' then
          begin
          processingCmdSetFreq := true;
          logger.Trace('[uWSJTX] Setting processingCmdSetFreq');
          end
       else if fieldValue = 'CmdSetFreqMode' then
          begin
          processingCmdSetFreqMode := true;
          logger.Trace('[uWSJTX] Setting processingCmdSetFreqMode');
          end
       else if fieldName = 'xcvrfreq' then
          begin
          freq := SafeFloat(fieldValue);
          logger.trace('[uWSJTX] freq fieldValue = %n', [freq]);
          if processingCmdSetFreq then // Set Main VFO
             begin
             logger.Trace('[uWSJTX] Setting VFOA to frequency ' +
               IntToStr(Trunc(freq)));
             ActiveRadioPtr.SetRadioFreq(Trunc(freq * 1000), Digital, 'A');
               // A is for VFO A
             processingCmdSetFreq := false;
             logger.Trace('[uWSJTX] Resetting processingCmdSetFreq');
             end
          else if processingCmdSetFreqMode then
             begin
             logger.Trace('[uWSJTX] Setting VFOA to frequency ' +
               IntToStr(Trunc(freq)));
             ActiveRadioPtr.SetRadioFreq(Trunc(freq * 1000), Digital, 'A',eData);
               // A is for VFO A
             end
          else if processingCmdSetTXFreq then
             begin
             logger.Trace('[uWSJTX] [processingCmdSetTXFreq] Setting VFOB to frequency ' + IntToStr(Trunc(freq)));
             Self.requestedTXFreq := Trunc(freq * 1000);
             ActiveRadioPtr.SetRadioFreq(Trunc(freq * 1000), Digital, 'B');
               // B is for VFO B
             processingCmdSetTXFreq := false;
             logger.Trace('[uWSJTX] Resetting processingCmdSetTXFreq');
             end
          else if processingCmdQSXSplit then
             begin
             logger.Trace('[uWSJTX] [processingCmdQSXSplit] Setting VFOB to frequency ' + IntToStr(Trunc(freq)));
             Self.requestedTXFreq := Trunc(freq * 1000);
             radio1.SetRadioFreq(Trunc(freq * 1000), Digital, 'B');
               // B is for VFO B
             ActiveRadioPtr.PutRadioIntoSplit;
             processingCmdQSXSplit := false;
             logger.Trace('[uWSJTX] Resetting processingCmdQSXSplit');
             end
          else
             begin
             logger.Debug('[uWSJTX] <***** ERROR ******> Received xcvrfreq to ' +
               IntToStr(Trunc(freq)) + ' without state variable');
             end;

          end
       else if fieldValue = 'CmdSetTXFreq' then
          begin
          processingCmdSetTXFreq := true;
          logger.Trace('[uWSJTX] Setting processingCmdSetTXFreq');
          end
       else if fieldName = 'SuppressDual' then
          begin
          end
       else if fieldValue = 'CmdSetMode' then
          begin
          logger.Trace('[uWSJTX] CmdSetMode received ' + sBuffer);
          end
       else if fieldValue = 'CmdSendSplit' then
          begin
          if ActiveRadioPtr.CurrentStatus.Split then
             begin
             AContext.Connection.IOHandler.Write('<CmdSplit:2>ON');
             logger.trace('[uWSJTX] Sending ' + '<CmdSplit:2>ON');
             end
          else
             begin
             AContext.Connection.IOHandler.Write('<CmdSplit:3>OFF');
             logger.trace('[uWSJTX] Sending ' + '<CmdSplit:3>OFF');
             end;
          end
       else if fieldValue = 'CmdRX' then // No reply
          begin
          if not Settings.Ptt.ViaCommands then
             begin
             QuickDisplay(TC_PTTVIACOMMANDSCTRLJOPTIONMUSTTRUEW);
             Settings.Ptt.ViaCommands := true;
             end;
          logger.Debug('[uWSJTX] <<<<<<<<<<<<<<<<<<<<< PTT OFF *********************');
          tPTTVIACAT(false);
          TXKludge := false;
          RXKludge := true;
          rxKludgeStart := Now;
          end
       else if fieldValue = 'CmdTX' then
          begin
          if not Settings.Ptt.ViaCommands then
             begin
             QuickDisplay(TC_PTTVIACOMMANDSCTRLJOPTIONMUSTTRUEW);
             logger.Info('[uWSJTX] Set tPTTViaCommand for user');
             Settings.Ptt.ViaCommands := true;
             end;
          logger.debug('>>>>>>>>>>>>>>>>>>> PTT ON *********************');
          tPTTVIACAT(true);
          txKludgeStart := Now;
          TXKludge := true;
          RXKludge := false;
          end
       else if fieldValue = 'CmdSendMode' then
          begin
          case ActiveRadioPtr.CurrentStatus.ExtendedMode of
            eAM: s := 'AM';
            eCW: s := 'CW';
            eCW_R: s := 'CW-R';
            eDATA_R: s := 'DATA-L';
            eDATA: s := 'DATA-U';
            eFM: s := 'FM';
            eLSB: s := 'LSB';
            eUSB: s := 'USB';
            eRTTY: s := 'RTTY';
            eRTTY_R: s := 'RTTY-R';
            ePSK31: s := 'DATA-U';
          else
            begin
              logger.Error('[uWSJTX] <***** ERROR ******> Mode not handled in SENDMODE ' + IntToStr(Ord(ActiveRadioPtr.CurrentStatus.ExtendedMode)));
              s := 'DATA-U';
            end;
          end;
          AContext.Connection.IOHandler.Write(SysUtils.Format('<CmdMode:%u>%s',
            [length(s), s]));
          logger.Trace('[uWSJTX] Sending ' + SysUtils.Format('<CmdMode:%u>%s',
            [length(s), s]));
          end
       else if fieldValue = 'CmdSendTx' then
          begin
          if TXKludge then
             begin
             sReply := '<CmdTX:2>ON';
             end
          else if RXKludge then
             begin
             sReply := '<CmdTX:3>OFF';
             end
          else
             begin
             if ActiveRadioPtr.CurrentStatus.TXOn then
                begin
                sReply := '<CmdTX:2>ON';
                end
             else
                begin
                sReply := '<CmdTX:3>OFF';
                end;
             end;
          sDebug := '';
          if TXKludge then
             begin
             sDebug := ' TXKludge ';
             end;
          if RXKludge then
             begin
             sDebug := sDebug + ' RXKludge ';
             end;
          if Length(sDebug) > 0 then
             begin
             sDebug := '[' + sDebug + '] ';
             end;
          sDebug := sDebug + 'Sending ' + sReply;
          logger.Trace('[uWSJTX] %s', [sDebug]);
          AContext.Connection.IOHandler.Write(sReply);
          end
       else if fieldValue = 'CmdGetTXFreq' then
          begin // Return VFO B
          // Guard, diagnostic and reply all from one reading -- see the note in
          // the var block.  This is the TX frequency WSJT-X transmits on.
          vfoBFreq := ActiveRadioPtr.CurrentStatus.VFO[VFOB].Frequency;
          if (ActiveRadioPtr.RadioModel = NoInterfacedRadio) or
            (vfoBFreq = 0) then
             begin
             //DEBUGMSG('**** radio1.CurrentStatus.VFO[VFOB].Frequency = 0');
             logger.error('[uWSJTX]        ActiveRadioPtr.CurrentStatus.VFO[VFOB] = ' +
               SysUtils.FormatFloat(',0.000', vfoBFreq / 1000));
             logger.trace('[uWSJTX] Sending VFOB frequency as requestedTXFreq since we do not have frequency [' + SysUtils.Format('<CmdFreq:%u>%s', [length(sFreq), sFreq]) + ']');
             sFreq := SysUtils.FormatFloat(',0.000', Self.requestedTXFreq / 1000);
             AContext.Connection.IOHandler.Write(SysUtils.Format('<CmdTXFreq:%u>%s',
               [length(sFreq), sFreq]));
             end
          else
             begin
             sFreq := SysUtils.FormatFloat(',0.000', vfoBFreq / 1000);
             logger.Trace('[uWSJTX] Sending VFOB frequency as ' +
               SysUtils.Format('<CmdFreq:%u>%s', [length(sFreq), sFreq]));
             AContext.Connection.IOHandler.Write(SysUtils.Format('<CmdTXFreq:%u>%s',
               [length(sFreq), sFreq]));
             end;
          end
       else if fieldValue = 'xcvrmode' then
          begin
          if processingCmdSetFreqMode then
             begin
             processingCmdSetFreqMode := false;
             logger.Trace('[uWSJTX] Resetting processingCmdSetFreqMode');
             end
          else
             begin
             logger.debug('[uWSJTX] Received unexpected xcvrmode');
             end;
          end
       else if fieldValue = 'CmdQSXSplit' then
          begin
          processingCmdQSXSplit := true;
          logger.Trace('[uWSJTX] Setting processingCmdQSXSplit');
          end
       else if fieldValue = 'CmdSplit' then
          begin
          processingCmdSplit := true;
          logger.Trace('[uWSJTX] Setting processingCmdSplit');
          end
       else if fieldValue = 'off' then
          begin
          if processingCmdSplit then
             begin
             processingCmdSplit := false;
             logger.Trace('[uWSJTX] Resetting processingCmdSplit');
             ActiveRadioPtr.PutRadioOutOfSplit;
             end
          else
             begin
             logger.Error('[uWSJTX] <***** ERROR ******> off command received for unknown reason');
             end;
          end
       else if fieldValue = 'on' then
          begin
          if processingCmdSplit then
             begin
             processingCmdSplit := false;
             logger.Trace('[uWSJTX] Resetting processingCmdSplit');
             ActiveRadioPtr.PutRadioIntoSplit;
             end
          else
             begin
             logger.Error('[uWSJTX] <***** ERROR ******> on command received for unknown reason');
             end;
          end;

       end;

    logger.Trace('length(sBuffer) = ' + IntToStr(length(sBuffer)));
  except
    on E: Exception do
      if E.message <> 'Connection Closed Gracefully.' then
         begin
         logger.error('[uWSJTX]  Error processing TCP message %s', [E.message]);
         end;
  end;
end;

procedure TWSJTXServer.IdTCPServer1Connect(AContext: TIdContext);
begin
  logger.debug('[uWSJTX] TCP client Connected');
end;

procedure TWSJTXServer.IdTCPServer1Disconnect(AContext: TIdContext);

begin

  logger.debug('[uWSJTX] TCP Client disconnected');

end;

function TWSJTXServer.GetNextADIFField(var sBuffer: string; var fieldName:
  string; var fieldValue: string): boolean;

var

  i, z, x, dataLen: integer;

  aaa, sLen: string;

begin

  Result := false;

  // Assumes we are pointing at the < in the next field

  z := AnsiPos('<', sBuffer);

  if z = 0 then
     begin
     if length(sBuffer) > 0 then
        begin
        logger.Trace('[uWSJTX] sBuffer does not start with < ' + sBuffer);
        sBuffer := '';
        end;
     exit; //  there is no other record - disappearing.
     end;

  aaa := copy(sBuffer, z + 1, length(sBuffer));

  z := AnsiPos(':', aaa);
  x := AnsiPos('>', aaa);
  if x = 0 then

     begin

     exit; //  the record was not terminated ... disappearing

     end;

  for i := z + 1 to x do

     begin
     if aaa[i] in ['0'..'9'] then
        begin
        slen := slen + aaa[i];
        end;
     end;

  if slen = '' then
     begin
     DataLen := 0;
     end
  else
     begin
     DataLen := StrToIntDef(slen, 0);
     end;
  //logger.Trace('[uWSJTX] Got length:' + IntToStr(DataLen));

  if z <> 0 then
     begin
     fieldName := trim(copy(aaa, 1, z - 1));
     end
  else
     begin
     fieldName := trim(copy(aaa, 1, x - 1));
     end;

  aaa := copy(aaa, x + 1, length(aaa));

  z := AnsiPos('<', aaa);
  //i := AnsiPos('_INTL', AnsiUppercase(fieldName));
  //if dmData.DebugLevel >=1 then Write(' pos INTL:',i);
  if z = 0 then
     begin
     fieldValue := copy(aaa, 1, DataLen);
     //logger.Trace('1-Trimming sBuffer to [' + copy(aaa,z,length(aaa)) + ']');
     sBuffer := copy(aaa, z, length(aaa)); // Was vstup:=''
     end
  else
     begin
     fieldValue := copy(aaa, 1, DataLen);
     //logger.Trace('2-Trimming sBuffer to [' + copy(aaa,z,length(aaa)) + ']');
     sBuffer := copy(aaa, z, length(aaa))
     end;
  fieldValue := Trim(fieldValue);

  Result := true;

  logger.Trace('[uWSJTX] %s = %s', [fieldName, fieldValue]);

end;

(*--------------------------------------------------------------------------------------------------------------------------------*)
procedure TWSJTXServer.HandleMessage_Clear;
begin

  logger.Trace('[uWSJTX] WSJTX >>> Clear');
  ReadyForNextQSO;
end;

procedure TWSJTXServer.ReadyForNextQSO;
begin
  { WAS THREE SEPARATE CALLS, ON THE UDP LISTENER THREAD.

    tCleareCallWindow, tCleareExchangeWindow and tCallWindowSetFocus each
    reached the LCL directly -- and tr4w.log for 2026-08-29 23:05 has thread
    23196 (the Indy UDP reader) in SETENTRYTEXT and then FOCUSENTRY by this
    exact path, on a WSJT-X Clear. The entry-field guard reported it and carried
    on, because ControlUsable logs without deferring.

    FOCUSENTRY IS THE SHARP END, not the text writes. It walks to the parent
    form and touches ActiveControl/SetFocus, and the note above FocusEntry
    records eighteen EInvalidOperation faults from that call in one CW session.
    Doing it from a socket thread is the version of that with no window
    procedure to catch it.

    ONE ACTION, NOT THREE, and the ordering is the reason: focus must land after
    both fields are clear. Three separate hops could interleave with whatever
    the operator did in between.

    CleanUpDisplay and sCallSentToWindow stay here. The first goes through the
    ELEMENT accessors, which genuinely do defer, and the second is a plain
    field of this object -- neither touches a control from here. }
  QueueClearCallAndFocus;
  QueueWSJTXUI(wjCleanUp);
  sCallSentToWindow := '';
  FLoggedCall := '';
  ForgetReceivedExchange;
end;

procedure TWSJTXServer.Display(p_sender: string; p_message: string);

begin
  try
    logger.trace('[uWSJTX] %s', [p_message]);
  except
  end;

end;

function TWSJTXServer.ConvertSNRToRST(snr: integer): integer;
begin
  Result := WSJTXSnrToRST(snr);
end;

initialization
   InitCriticalSection(GWSJTXUILock);
   GMessageJobs := TList.Create;

finalization
   (* Nothing queued may run against the work object freed below. *)
   if (Application <> nil) and (GWSJTXUI <> nil) then
      begin
      Application.RemoveAsyncCalls(GWSJTXUI);
      end;
   while GMessageJobs.Count > 0 do
      begin
      if (TWSJTXMessageJob(GMessageJobs[GMessageJobs.Count - 1]).Kind = wmLoggedADIF) and
         Assigned(logger) then
         begin
         logger.Error('[uWSJTX] LOST QSO: a WSJT-X logged record survived to ' +
           'finalization and was NOT logged: ' +
           TWSJTXMessageJob(GMessageJobs[GMessageJobs.Count - 1]).Adif);
         end;
      TWSJTXMessageJob(GMessageJobs[GMessageJobs.Count - 1]).Free;
      GMessageJobs.Delete(GMessageJobs.Count - 1);
      end;
   FreeAndNil(GMessageJobs);
   GWSJTXUI.Free;
   GWSJTXUI := nil;
   DoneCriticalSection(GWSJTXUILock);

end.
