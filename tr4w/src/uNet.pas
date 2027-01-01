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
unit uNet;
{$I tr4w.inc}

{$IMPORTEDDATA OFF}

interface

uses
  SysUtils,
  Classes,       { TBytes }
  SyncObjs,      { the reader/main-thread handover }
  Forms,         { Application.QueueAsyncCall -- the transport }
  IdGlobal,      { TIdBytes }
  uNetClient,    { the multi-op link, over Indy }

  VC,
  TF, uWarningBox,
  uNetFraming,   { NetMessageSize -- one table, no per-arm advances }
  uNetHello,     { THelloMessage, TNetPeers -- the first message on a link }
  uNetLink,      { TNetLinkState -- what the link is doing, and who is told }
  uNetResend,    { TNetDelivery -- what became of each QSO packet }
  uNetCatchUp,   { TPushPlan -- the QSOs the server lacks, RestockServer }
  uGuidSet,      { the guids the resend posted on this link }
  utils_file,
  uTotal,
  uSpots,
  uIntercom,
  CfgCmd,
  //Country9,
  LogSCP,
  LogPack,
  LogK1EA,
  LogEdit,
  LogRadio,
  LogStuff,
  LogDupe,
  LogWind,
  PostUnit,
  uGradient,
  Tree

  ,
  uTR4WStrings,
  utils_text;

type
  TNetWindowColumnsInfo = record
    Width: integer;
    Text: string;
    fmt: integer;
  end;

const
{$IF OZCR2008}
  NetColumns                            = 12;
{$ELSE}
  NetColumns                            = 10;
{$IFEND}

var
  { A var, and the four translatable titles are BLANK until
    InitializeNetworkColumnTitles fills them.

    They used to be PAnsiChar initialised from RC_/TC_ constants, which is a
    compile-time fold and therefore untranslatable however good the catalogue
    is. Filling them cannot happen in this unit's initialization either: unit
    initialization runs BEFORE the translation is loaded, so it would capture
    English just as surely. uProgramMain calls it at the right moment. }
  NetColumnsArray                       : array[0..NetColumns - 1] of TNetWindowColumnsInfo =
    (
    (Width: 62; Text: ''; fmt: LVCFMT_CENTER),
    (Width: 25; Text: 'Id'; fmt: LVCFMT_CENTER),
    (Width: 60; Text: ''; fmt: LVCFMT_CENTER),
//    (Width: 47; Text: 'Mode'; fmt: LVCFMT_CENTER),
    (Width: 60; Text: ''; fmt: LVCFMT_CENTER),
    (Width: 30; Text: 'St.'; fmt: LVCFMT_CENTER),
    (Width: 37; Text: 'PTT'; fmt: LVCFMT_CENTER),
    (Width: 40; Text: 'Qs'; fmt: LVCFMT_CENTER),
    (Width: 70; Text: ''; fmt: LVCFMT_LEFT),
    (Width: 25; Text: 'D'; fmt: LVCFMT_CENTER),
    (Width: 70; Text: 'Op'; fmt: LVCFMT_LEFT)
//,    (Width: 50; Text: 'LN'; fmt: LVCFMT_LEFT)
{$IF OZCR2008}
    ,
    (Width: 85; Text: 'Length'; fmt: LVCFMT_LEFT),
    (Width: 150; Text: 'CW Message'; fmt: LVCFMT_CENTER)
{$IFEND}
    );

{ Fill the translatable station-list column titles. Call AFTER the translation
  is loaded and BEFORE the network window is built. }
procedure InitializeNetworkColumnTitles;
procedure SetComputerName;
procedure ShowServerMessage(ServMess: TServerMessage);
{ ONE CELL of the station list -- see the implementation.  Exported because
  DisplayMessageStatus writes two of the OZCR2008 columns. }
procedure SetClientCell(const aRow, aCol: integer; const aText: string);
procedure ShowConnectionStatus(Operation: string);
procedure AddNewClient(ClientID: integer);
function ConnectThread(aParameter: Pointer): DWORD; stdcall;
procedure DisplayClientStatus(Index: integer);
procedure DisplayMessageStatus(Index: integer; Msg: TMessageState);
procedure NetDisconnect;
procedure ProcessServerLogInfo(s: PLogFileInformation);
procedure SetStatusByte;
procedure SendStationStatus(ssType: StationStatusType);
procedure SendMessageStatus;
procedure TryConnectToNetwork;
(* aTag is a QSO packet's identity (uNetResend.NetQsoTag), handed back when the
  packet's write finishes. 0 for everything else. *)
function SendToNet(var buf; Len: integer; aTag: Int64 = 0): integer;

(* TELL THE OTHER POSITIONS A SETTING CHANGED.

  RESTORED 2026-09-10.  IT WAS LOST IN THE LCL CONVERSION, silently, and this
  is a port regression rather than a feature that never existed -- checked
  against the D7 tree at C:\TR4W before saying so:

      JCTRL2.PAS:1817  procedure SendParameterToNetwork(Line: MenuEntryType)
      uOption.pas:919  the Options dialog, reading the value back out of its
                       Win32 list view with ListView_GetItemText
      uNet.pas:217     ParameterToNetwork.pnID := NET_PARAMETER_ID, set while
                       the network WINDOW was being created

  All three went with the windows that held them.  What survived is the
  RECEIVE side, which still applies an inbound change -- so this build has
  been obeying its peers while telling them nothing.

  THE CONSEQUENCE IS SILENT AND REMOTE, which is why it lasted: an operator
  changes a setting at one position, sees it take effect, and the second
  position quietly keeps running the old value.  Nobody finds out until two
  operators disagree mid-contest.

  pnID IS SET HERE, not once at startup as D7 did it.  The D7 assignment lived
  in the network window's WM_INITDIALOG, so a build without that window never
  set it -- and a message with the wrong id is discarded by the server without
  a word.  Setting it at the point of sending cannot be skipped by a window
  that did not open. *)
procedure SendParameterToNetwork(const aCommand, aValue: string);

(* DOES THIS PARAMETER FIT THE PACKET -- issue 302, 2026-11-12.

  TParameterToNetwork carries the command and the value as two ShortStrings,
  255 BYTES each as AnsiString renders them. That is the deployed encoding
  older positions and the server read, so it does not change here; a
  setting that does not fit is NOT SENT -- a Warn in the log -- where it used
  to be cut and sent as a value the operator never chose. The OPERATOR is
  told by uCFG.ShareWithPeers, at entry and whatever the link state (issue
  315); this send no longer shows the notice itself, so it is not shown
  twice. *)
function ParameterFitsTheWire(const aCommand, aValue: string): boolean;

(* THE STATUS-LINE NOTICE when a parameter does not fit: '' when it does,
  else the translated text naming the setting, its length in bytes and the
  limit. Apart from the send so a test can read it. *)
function ParameterNotSentText(const aCommand, aValue: string): string;

(* THE FOUR RECORDS WHOSE ID WAS LOST (2026-10-27).

  Each procedure owns one record and sets its id word on EVERY send, as
  SendParameterToNetwork does, so an id cannot be forgotten by a caller or lost
  with a window. A caller never holds the record. All four do nothing when the
  link is down. The packets are posted like any other (SendToNet), so the guard
  there still judges them.

    SendDXSpotToNet            a spot, to the other positions (uSpots)
    SendIntercomToNet          one line of text to the other positions
    SendSpotViaNetworkToNet    "send this spot text to your cluster" -- the
                               spot form's path when no cluster is connected here *)
procedure SendDXSpotToNet(const aSpot: TSpotRecord);
procedure SendIntercomToNet(const aText: string);
procedure SendSpotViaNetworkToNet(const aSpotText: string);

(* How many distinct refused (id, length) pairs SendToNet has reported on this
  link. A test reads it; nothing else does. *)
function NetSendRefusalsReported: integer;

{ IS THE MULTI-OP LINK UP?  Replaces `NetSocket <> 0`, which three other units
  were reading directly. }
function NetIsConnected: boolean;

(* THE LINK BELONGS TO THE PROGRAM, NOT TO THE NETWORK WINDOW (2026-10-27).

  NY4I: "I never liked the idea that we only connected when the Network window
  was up." Until today TryConnectToNetwork had two callers, both in
  uNetworkForm, and closing that window dropped the link. Now:

    WHO WANTS A LINK    GLinkWanted, the operator's wish for this session. It is
                        set by NetLinkConnect / NetLinkReconnect (the Net menu)
                        and at startup by NetLinkStartup (Network.AutoConnect),
                        and cleared by NetLinkDisconnect.
    WHO RETRIES         the atNetReconnect timer, on the main thread, runs only
                        while a link is wanted. It is NetLinkTick. Opening,
                        closing or hiding the Network window starts and stops
                        nothing.
    WHO IS TOLD         uNetLink.NetLinkObservers. The window subscribes in its
                        constructor and unsubscribes in its destructor; this unit
                        never names it for notification. NetLinkChanged may be
                        called from any thread: it hops to the main thread.
    THE REFUSAL LATCH   (a server refused for its protocol, or an id refused) is
                        re-armed by NetLinkConnect and NetLinkReconnect, which
                        used to be done by opening the window. *)

(* What the link is doing now, from live facts. Main thread. *)
function NetLinkState: TNetLinkState;

(* Does the operator want a link this session? *)
function NetLinkWanted: boolean;

(* A refusal is standing: the operator has been told and nothing is retried. *)
function NetLinkRefused: boolean;

procedure NetLinkConnect;
procedure NetLinkDisconnect;
procedure NetLinkReconnect;

(* LEAVE THE NETWORK AT EXIT. Stops the retry timer and closes a live link, so
  the server sees a clean departure and the other stations clear this one's row
  at once instead of when the socket times out. Packets already posted get the
  client's bounded drain (a QSO logged a moment ago still goes). A connect that
  is still being built is left alone - the client is that thread's until it
  returns, and the process is ending. Main thread, from ExitProgram. *)
procedure NetLinkShutdown;

(* The one place startup decides: connects when Network.AutoConnect says so and
  this station has a legal computer id (uNetLink.ShouldConnectAtStartup). Always
  brings the Net menu into line with the state. Call once, after the menu is
  built. *)
procedure NetLinkStartup;

(* The retry timer's tick. Public so a test can drive it. *)
procedure NetLinkTick;

(* The state changed (or a status line did): tell the Net menu and everyone on
  NetLinkObservers. Any thread; the work runs on the main thread. *)
procedure NetLinkChanged;

(* The link is down for good reasons of its own (dropped, refused): close it,
  forget the other stations, say so in the status panel. Main thread. *)
procedure NetLinkWentDown;

(* Enable the Net menu's rows from the link's state: Connect, Disconnect and
  Reconnect by their own rules, the rows that send to other stations only on a
  live link. The top-level Net menu itself is always available. *)
procedure ApplyNetworkMenuState;

(* The same, for a state the caller names: what ApplyNetworkMenuState does with
  the live one, and how a test shows every state on the real menu. *)
procedure ApplyNetworkMenuStateFor(const aState: TNetLinkState);

(* The Network window's title, from the last status line the link reported.
  Safe to call from any thread. *)
function NetWindowCaption: string;

(* Write every station the link knows into the Network window's list. This is
  what a window opened MID-SESSION needs: it was not there to see the status
  messages go by, so it asks for the state instead of waiting for the next
  message. A no-op while there is no window. *)
procedure DisplayAllClients;

(* THE PASS WORDS OF A MESSAGE ({PASS B}, {PASS 14000}, {LASTPASSEDFREQ} --
  issue 71), filled in from the stations this link holds in StatusArray.
  True: aMessage is ready to key (a message with no pass word is not touched).
  False: a word could not be filled in; the operator has been told why, the
  missing station is marked red in the Network window, and the caller must
  send NOTHING. Main thread, like every sender of a message. *)
function ExpandNetPassWords(var aMessage: Str160): boolean;

(* The station the last refused pass word named, shown red in the Network
  window until that station is heard again; #0 when none. *)
function PassMissingStation: AnsiChar;

(* The station id (1..26) shown on row aRow (0-based) of the Network window,
  or 0. The rows are in the order the stations were first heard, which is NOT
  the id order. *)
function NetClientIdAtRow(aRow: integer): integer;

(* EVERY CONTEST TRAVELS THIS LINK -- network protocol 2, 2026-10-27 (NY4I: "ALL
  contests must work on the network, including those registered by id").

  The V1 packet named a contest with one byte that only a legacy contest has;
  Q108 S4 therefore guarded six doors against a contest registered by its id,
  whose byte is assigned when the registry seals and differs between builds.
  THE BYTE IS NO LONGER READ. Stations agree on the contest by its ID STRING,
  announced in the HELLO message (uNetHello) right after the password and again
  whenever the operator changes contest; a received QSO is judged by what its
  SENDER announced, and an accepted record is stamped with THIS station's own
  contest handle before it is logged. So every guard is gone, and with them
  ContestCanUseMultiOp, MultiOpRefusalText and SContestNotOnMultiOp. *)

(* THE CONTEST HAS CHANGED: TELL THE OTHER STATIONS. Sends a new HELLO when a
  link is up; nothing happens otherwise. *)
procedure NetContestChanged;

(* THIS STATION'S HELLO -- protocol, program version, computer id and the ID of
  the contest it is on. The first thing sent on every link. False when it
  cannot be built whole (an id longer than the field): nothing is sent. *)
function SendHello: boolean;

(* WHAT EVERY STATION HAS ANNOUNCED, for this link. Read by the unit tests. *)
function NetPeers: TNetPeers;

(* THE SERVER OR ITS PROTOCOL HAS BEEN REFUSED FOR THIS ADDRESS AND PORT, and the
  operator has been told. The connect timer then stops retrying (every five
  seconds for ever would be the same message again); Connect and Reconnect on
  the Net menu call this, so trying again after the server has been updated is
  the operator's act. It also forgets a refused computer id: whoever asks to
  connect again wants the attempt made. *)
procedure ForgetServerRefusal;

(* PEERS HAVE TO BE ON THE SAME CONTEST -- Q110, NY4I 2026-10-18: "Peers have to
  be on the same contest and that is a flagged error to be reported."

  A record from another station on a different contest is never logged, scored
  or applied: the NET_QSOINFO arm (QSO, note, QTC) and the NET_EDITEDQSO arm
  both ask here first. There is no other receive path -- the server's log sync
  reads no QSO packet in this client.

  THE JUDGEMENT (protocol 2, kept in protocol 5): the message's sender (aSender,
  the sender byte of the wire message, its ordinal 1..26) announced a contest id
  in its HELLO; the row is accepted when that id is the id of THIS station's
  contest. A wire row carries no contest at all (design 13.1), so nothing is
  restamped. A sender that has announced nothing is refused too: nothing says
  what it is running. aCall is the row's callsign, for the log.

  False means REFUSED, and the refusal is REPORTED, not silent:
    the log     one Error line per record (peer, its contest, ours, the call);
                the lines ARE the audit trail of what was dropped, so they are
                not rate-limited
    the screen  one QuickDisplay notice per (peer, peer's contest) per link
                session, so a busy peer cannot flood the operator; the latch is
                forgotten when the link comes up (ForgetPeerContestNotices).
                A sender that never said HELLO is a log line only.

  aDoor names the arm for the log. *)
function PeerSenderInOurContest(const aSender: integer; const aCall, aDoor: string): boolean;

(* How many operator notices PeerSenderInOurContest has raised since the last
  ForgetPeerContestNotices -- the test's way to read "raised once". *)
function PeerContestNoticeCount: integer;
procedure ForgetPeerContestNotices;

type
  TPeerNoticeProc = procedure(const aText: string);

(* Where the operator notice goes; nil means QuickDisplay. A unit test points it
  at a recorder, because QuickDisplay needs a main window and a notice armer
  that live for the whole process. *)
var
  PeerContestNoticeSink: TPeerNoticeProc = nil;
  (* The same for the catch-up notice ("Resent to the server ..."), said once per
    link by ResendOfflineWork. *)
  ResendNoticeSink: TPeerNoticeProc = nil;
  (* The same for the refused-peer-QSO notice (PeerQsosRefusedOnThisLink). *)
  PeerQsoRefusedNoticeSink: TPeerNoticeProc = nil;
  (* The same for the "server still holds your computer ID, retrying" line. *)
  IdRetryNoticeSink: TPeerNoticeProc = nil;

(* TEST HOOK: make the computer-id refusal episode aMs milliseconds older, so a
  test can reach the end of the quiet-retry window without waiting for it. *)
procedure NetAgeIdRefusalEpisode(const aMs: QWord);

(* The walk over NetBuffer, one arm per message id. In the interface so the
  unit tests can put a packet in NetBuffer and hand it to the real arms. *)
function ConsumeNetBuffer(const i: integer; out aDesync: boolean): integer;

(* THE QSOS AND EDITS MADE WHILE THE LINK WAS DOWN MUST REACH THE SERVER WHEN IT
  COMES BACK -- Phase 1, C5 (2026-10-27). NY4I: a station that reboots or loses
  the link mid-contest must catch up.

  WHAT IT REPLACES. CommitChangesInLocalLog read the binary .TRW with
  OpenLogFile / ReadLogFile, which this build no longer keeps, so it returned at
  once; and its only caller was the log-sync thread, which nothing started. A QSO
  logged offline was never sent and nothing said so. It is gone.

  THE ROWS ARE THE LOG'S. sent_to_server = 0 marks a QSO the server has not been
  given and server_dirty = 1 one it holds an older version of; the repository
  answers which rows (uLogStore.LogStoreReadUnsentKeys). A row owing a QSO
  goes as NET_WIRE_QSO_ID -- NOT NET_WIRE_OFFLINE_ID, which both servers store and
  never relay, so the other stations would not get it. A row owing an edit goes
  as NET_WIRE_EDIT_ID. Both are posted from the MAIN thread to the send queue,
  in slices when there are many (NetServiceOutbox), with no wait for an answer
  per record (the old loop waited a second for each).

  WHEN. Once per link, after the SERVER'S OWN HELLO has arrived (it proves the
  server speaks this protocol; a link that is merely connected proves nothing),
  at the end of the drain that handled it, so a refusal sent in the same breath
  has already been acted on. NetServiceResend is that step; ResendOfflineWork is
  the work and may be called directly.

  WHEN A QSO COUNTS AS SENT is uNetResend's header: when the SERVER'S REPLY
  names its guid (protocol 7), not when it was posted or written. A flag changes
  only then, on the main thread (SettleServerProgress). A row that is never
  confirmed stays owing, and the next link sends it again.

  WHAT A SECOND SEND DOES. Nothing: both servers and this client ignore a QSO
  whose (ceQSOID1, ceQSOID2) they already hold (ReceivedQsoIsKnown). *)
type
   TResendResult = record
      (* QSO packets and edit packets queued to go: all of them are posted
        before the function returns unless there are many (NetOutboxPending). *)
      Qsos: integer;
      Edits: integer;
   end;

function ResendOfflineWork: TResendResult;
procedure NetServiceResend;

(* A LARGE RESEND OR RESTOCK IS POSTED IN SLICES (issue 381), so the operator
  can type and log while it goes. ResendOfflineWork and RestockServer queue the
  rows and post the first slice at once; the atNetOutbox timer posts the rest.
  NetServiceOutbox is one slice (the timer's procedure); NetOutboxPending is
  how many rows are still to be posted, 0 when idle. Main thread. A new link
  drops what the last one had not posted: owed rows are resent, and a restock
  is planned again from the server's log. NetForgetOutbox drops it now (the log
  was cleared, or the program is leaving). *)
procedure NetServiceOutbox;
function NetOutboxPending: integer;
procedure NetForgetOutbox;
(* Ends a backlog part way and SAYS so (the link went down, or the contest
  changed); NetForgetOutbox says nothing. *)
procedure NetCutOutbox;

(* Tells every station and the server to clear their logs, after dropping what
  this station had not posted yet. *)
procedure NetSendClearAllLogs;

(* HOW MANY QSOs the resend posted on THIS link, set when its last row has gone
  (0 until then, and again 0 when a new link comes up), so the restock notice can
  state the whole count. *)
function NetResentQsoCount: integer;

(* THE OTHER HALF OF CATCHING UP: WHAT THE OTHER STATIONS LOGGED WHILE THIS ONE
  WAS AWAY (Phase 1, C6). Once per link, at the same moment as the resend (the
  server's HELLO, at the end of the drain that handled it), the server's log is
  fetched on its second port and the QSOs this log lacks are added, insert only
  -- automatically with SERVER AUTO SYNCHRONIZE LOG ON CONNECT, otherwise after
  asking. The rules, and why D7's CRC compare and replace could not be kept, are
  uNetCatchUp's header; the fetch and the write are uGetServerLog's. A no-op
  unless the HELLO made it due and the link is still up. *)
procedure NetServiceCatchUp;

(* THE THIRD HALF: RESTOCKING A SERVER THAT LOST ITS LOG (2026-10-28). The fetch
  that catches this station up also shows which of THIS log's QSOs the server
  lacks (uNetCatchUp.TPushPlan); this posts them. Each goes as NET_WIRE_OFFLINE_ID,
  which both servers store, answer and do NOT relay, so the stations that are
  connected are not flooded. NO TAG: the rows are already sent_to_server = 1, so
  no flag is written when the packets go (SettleServerProgress sees nothing to
  settle). A link that drops half way needs no repair: the plan is made again
  from the server's log on the next link.

  The same guards as ResendOfflineWork, checked NOW because the fetch is
  asynchronous and the link may have changed since it was asked for. The plan's
  rows are copied into the outbox (the caller may free the plan) and posted in
  slices (issue 381); the notice is shown when the last has gone, or says how
  many were not sent if it is cut short. Rows of an earlier plan still waiting
  on this link stay, and this plan's others are appended. aQueued is this
  plan's row count. False when a guard refused, or when the first slice failed
  with nothing sent. *)
function RestockServer(aPlan: TPushPlan; out aQueued: integer): boolean;

(* CAN A RESTOCK GO DOWN THE LINK RIGHT NOW? The link is up, the server has said
  HELLO (it speaks this protocol) and has not refused this station's computer id
  -- the guards ResendOfflineWork uses. The window enables its Send button by
  it, the on-connect question is only asked when it holds, and RestockServer
  checks it again at send time. *)
function NetCanRestock: boolean;

(* THE PAIRS THE RESEND POSTED ON THIS LINK, owed rows the server may not have
  read yet. TPushPlan counts them as owed. Cleared when a link comes up. *)
function NetResentThisLink: TGuidSet;

(* Take in what the writer thread has finished with (a write starts the reply
  clock) and what the server has confirmed, record the confirmed rows in the log
  and bring tUSQ / tUSQE into line with it. Main thread. The writer schedules it,
  the drain calls it after the replies; a test calls it. *)
procedure SettleServerProgress;

(* THE LINK THAT ACCEPTS WRITES AND DELIVERS NOTHING (protocol 7). When a QSO or
  edit has been written and no reply has come for NET_CONFIRM_TIMEOUT_MS, the
  link is dropped so the retry timer reconnects and the resend sends what is
  unconfirmed. NetLinkTick calls it; a test passes its own aNow. True when it
  dropped the link. *)
function NetCheckConfirmStall(const aNow: QWord): boolean;

(* QSOs and edits the server has not confirmed: the rows the LOG says are owed,
  whether they are on their way, were logged offline or could not be stored.
  What the Network window shows. *)
function NetUnconfirmedCount: Cardinal;

(* Do we already hold this QSO? A QSO arriving twice -- a resend of one the
  server had, an overlap of a live send and a resend -- must be logged once. It is
  judged by the row's GUID (protocol 5). The empty guid is never "known": it
  identifies nothing. *)
function ReceivedGuidIsKnown(const aGuid: string; const aCall: string = ''): boolean;

(* How many received QSOs ReceivedGuidIsKnown has turned away since start. *)
function NetDuplicateQsosIgnored: integer;

(* A PEER'S QSO THIS STATION COULD NOT STORE (issue 347, plan commit 6, NY4I
  ruling 3, 2026-11-21): the NET_QSOINFO arm honours LogContact's answer. A
  False is REFUSED and REPORTED -- an Error line every time, and ONE operator
  notice per link (SPeerQsoNotSaved) -- and nothing is retried: the server holds
  the QSO and the next catch-up, or Net > Synchronize, adds it. How many have
  been refused on this link; reset by NetBeginLinkSession. *)
function PeerQsosRefusedOnThisLink: integer;

(* A NEW LINK IS A NEW SESSION (Q110, protocol 2, and C5): nobody has announced
  anything yet, the server has not answered, and nothing has been caught up.
  The connect thread calls it before the HELLO goes out; a test calls it to
  start a link from nothing. *)
procedure NetBeginLinkSession;

(* What the writer thread has reported and the main thread has not yet settled
  -- the test's way to wait for a write to finish. *)
function NetDeliveryLedger: TNetDelivery;

(* Hang the handlers on a client: bytes, drops, and what became of each QSO
  packet. ConnectToTR4WServer does it for the real client; a test does it for a
  TNetClient.CreateWithWriter so the real posting, writing and settling run
  without a server. *)
procedure AttachNetClient(aClient: TNetClient);

(* POSTS A COMMITTED ROW TO THE SERVER as a wire message (protocol 5).

  RecordType is NET_WIRE_QSO_ID (a new QSO), NET_WIRE_EDIT_ID (an edit, the whole
  row) or NET_WIRE_OFFLINE_ID (stored by the server, not relayed). The message is
  built from the ROW (ReadWireValues -> BuildWireMessage), never from a
  ContestExchange, so it carries the stored station facts, the guid and every
  wire column. The sender byte is this station's computer id.

  SendRowToServer takes the row id; SendRecordToServer finds the row from the
  record's local network pair (ceQSOID1, ceQSOID2), which is the row's
  session_id / session_seq -- the pair every row has: a QSO logged here, and a
  row received or caught up (which is given a fresh local pair when stored). A
  record with no pair, or whose row is not in the log (a refused QSO), posts
  nothing and answers False.

  True means POSTED, not delivered. aTag is what the writer hands back when the
  bytes are written (uNetResend.NetQsoTag of the row's pair; 0 = nothing to
  settle). *)
function SendRowToServer(RecordType: Word; aRowId: Int64; aTag: Int64): boolean;
function SendRecordToServer(RecordType: Word; const rec: ContestExchange): boolean;
(* THIS STATION'S COMPUTER ID AS THE WIRE SPELLS IT: the ordinal 1..26 (the
  sender byte, the HELLO's id), #0 when it has none. *)
function WireComputerID: AnsiChar;
procedure SendFullStationStatus;
(* WHAT THIS STATION TELLS THE SERVER WHEN THE LINK COMES UP (issue 150): every
  status, the cluster state and the request for the others' statuses. MAIN
  THREAD ONLY -- the callsign status reads the entry field. ConnectThread does
  not call it; it schedules it (TNetDrainer.AnnounceStation). *)
procedure NetAnnounceStation;
procedure SendSerialNumberChange(Status: TSerialNumberType);

type
  TParameterToNetworkPtr = ^TParameterToNetwork;
  TIntercomMessagePtr = ^TIntercomMessage;

var
  PreviousSerialNumberType              : TSerialNumberType = sntUnknown {sntFree};

  ServerSerialNumber                    : integer;
  CurrentDisplayedRow                   : integer = 1;

  MF                                    : MultsFrequencies;
  tUSQ                                  : Cardinal;
  tUSQE                                 : Cardinal;

  (* tShowTypedCallsign, tAllowAutoUpdate and tNetStatusUpdateInterval are
    gone (2026-09-12) -- Settings.Network owns all three. *)
  tMessagesExhangeEnable                : boolean = True;
  StationStatusStringBuffer             : array[0..31] of Char;
  STARTTIMEOFTHETR4W                    : Cardinal;
  ACK                                   : integer;
  NetProcThreadID                       : Cardinal;

{(*}
  MyStationState                        : TStationState        ;// = (ssID: NET_STATIONSTATUS_ID);
  (* NetDXSpot, NetIntercomMessage and SendSpotViaNetwork are no
    longer global (2026-10-27). Their id initialisers were commented out when
    the Network window stopped assigning them, and nothing else did, so every
    one of those packets left with id 0 and the server dropped the link. Each
    now lives in the implementation behind a Send...ToNet procedure that sets
    its id on every send. *)
  ParameterToNetwork                    : TParameterToNetwork  ;// = (pnID: NET_PARAMETER_ID; );//514
  ServerMessage                        : TServerMessage        = (smID: NET_SERVERMESSAGE_ID);//8
{*)}
  NetThreadID                           : TThreadID;
  StatusArray                           : array[1..26] of TStationState;
  PosInClientsList                      : array[1..26] of integer;
  (* ServerPassword is gone (2026-09-12) -- Settings.Server.Password, a
    TSecretText, so it lives in the keychain and is never taken from a
    peer. *)
  (* ServerAddress, ServerPort and ServerAutoSynchronizeLogOnConnect are
    gone (2026-09-12) -- Settings.Server owns all three. Issue #912. *)
  { THE LINK, over Indy.  Was `NetSocket: Cardinal` -- a raw Winsock handle
    that three other units tested for zero; ask NetIsConnected instead. }
  NetClient                             : TNetClient = nil;
  ConnectedwithServer                   : boolean;
//  NetworkListViewhandle                 : HWND;
  TotalClients                          : integer;
//  LastStatus                       : StationStatusType;
const

  STATUS_BYTE_BIT_PTT                   = 1;
  STATUS_BYTE_BIT_OPMODE                = 2;
  STATUS_BYTE_BIT_DUPE                  = 4;
  STATUS_BYTE_BIT_PTT_LOCKOUT           = 8;
//  STATUS_BYTE_BIT_MULT                  = 8;

implementation
uses
   uSettingsModel,     // Settings -- the settings that have left CFGCA
   uQTCSeries,         (* a peer's QTC record: QTCRecordCounts, the series *)
   uAppTimers,   (* StartAppTimer / StopAppTimer -- LCL TTimers, not SetTimer *)
  Menus,          { TMenuItem -- the Network menu row }
  uMenu,          { TopLevelMenuItem }
   { The SQLite shadow -- an IMPLEMENTATION-section use, so no interface
     cycle. uLogStore never raises and never blocks logging. }
   uLogStore,
  uLogRepository, { the TWireSave constants (wsInserted ...) -- re-exported type only }
  uWireQso,       { TWireValues -- a QSO is a wire row (protocol 5) }
  uQsoColumns,    { QsoWireColumns -- the one list of on-wire columns }
  uQsoMyFacts,    { TQsoMyFacts -- the station a stored peer row recorded }
  (* Which store a log read comes from. *)
  uLogSource,
  uMainForm,   { the call field, named -- wh[] round 3 }
  uPanelUpdate,   { PostStatusText -- the Network status panel, from any thread }
  uNetworkForm,   { the station list is a TListView on a form now }
  Controls,       { TCaption -- see ShowConnectionStatus }
  uCFG,
  LOGSUBS2,
  uRadioPolling,
  uRadioConfigApply,   // ApplyPeerCommand -- a peer's config change
  uContestRegistry,    // ContestId, ContestIdentity -- the ID a HELLO carries
  Version,             // TR4W_CURRENTVERSION_NUMBER -- the HELLO's program version
  uTelnet,
  uGetServerLog,
  MainUnit, uAppLogger,
  uAppStrings,   { SNetComputerIDInUse -- new UI text does not go in uTR4WStrings }
  uComputerID,   { the station-id rule and its two wire encodings }
   uConfigValues,
   uHostResolve,   { TryResolveHost -- a .local name through the C library, issue 148 }
   uTailcatForwarder,   { TTailcatLogLevel -- the tunnel's log lines, issue 293 }
   uNetTunnel,     { the Tailcat tunnel SERVER USE TAILCAT asks for, issue 293 }
   uNetPass;       { the pass words of a message, issue 71 }

var
  (* The station the last refused pass word named (red in the Network window)
    and the frequency the last {PASS} produced ({LASTPASSEDFREQ}). Main
    thread only. *)
  GPassMissingId                        : AnsiChar = #0;
  GLastPassedFreqHz                     : Int64 = 0;

{ THE ID THE SERVER REFUSED, in the ordinal form the wire uses, or #0.

  WITHOUT THIS THE CLIENT RETRIES THE REFUSAL EVERY FIVE SECONDS FOREVER.  The
  retry timer (NetLinkTick) calls TryConnectToNetwork whenever the link is down, so
  a station kicked for a duplicate id would reconnect, be refused, drop and come
  straight back -- flooding both logs and telling the operator nothing he had not
  already dismissed once.

  IT CLEARS ITSELF.  Rather than a flag someone has to remember to reset, the
  refused id is REMEMBERED and compared: the moment COMPUTER ID is changed to
  anything else the comparison stops matching and retrying resumes on its own.
  That is exactly the action the message asks for, so recovery needs no second
  step and no restart.

  UNIT SCOPE, deliberately.  It is written by the message arm inside
  ConsumeNetBuffer and read by TryConnectToNetwork seven hundred lines later;
  the first version of this declared it among ConsumeNetBuffer's LOCALS, where
  it compiled at the write and vanished at the read. }
var
  FRefusedComputerID : AnsiChar = #0;
  (* THE QUIET-RETRY EPISODE for a refused computer id (uNetLink.JudgeIdRefusal):
    when the first and the latest refusal came (GetTickCount64, 0 = none).
    Main thread; cleared by ForgetServerRefusal. *)
  FIdRefusalFirstTick: QWord = 0;
  FIdRefusalLastTick : QWord = 0;

(* NETWORK PROTOCOL 2 -- WHAT THIS STATION KNOWS ABOUT THE OTHER ENDS.

  GPeers: what each station announced in its HELLO (uNetHello). Created with the
  unit, emptied when a link comes up, read and written on the MAIN thread by the
  message arms.

  THE SERVER'S ANSWER. FHelloSentTick is when this station's HELLO went out and
  FServerHelloSeen whether the server has said anything back. A server that
  does not know HELLO (every server before protocol 2) drops the link the moment
  it reads one, so "the link dropped within a few seconds of the HELLO and the
  server never answered" is how that case is told from an ordinary drop.

  FServerRefusedFor: the server address and port the operator was last told this
  build cannot talk to -- the same refusal-without-nagging shape as
  FRefusedComputerID, and re-armed by ForgetServerRefusal. *)
var
  GPeers:            TNetPeers = nil;
  FHelloSentTick:    QWord = 0;
  FServerHelloSeen:  boolean = False;
  FServerRefusedFor: string = '';
  (* THE OPERATOR'S WISH FOR A LINK THIS SESSION, and the last status line the
    link reported (the Network window's title, read under GNetLock because the
    connect thread writes it). See NetLinkConnect. *)
  GLinkWanted:       boolean = False;
  GLinkOperation:    string = '';
  (* CATCHING UP (Phase 1, C5). GResendDue: the server's own HELLO has arrived on
    this link and the work it unlocks has not been done. GResentThisLink: it has,
    so a second server HELLO on the same link does not do it again. Both are
    cleared when a link comes up. Main thread. *)
  GResendDue:        boolean = False;
  GResentThisLink:   boolean = False;
  (* How many QSOs that resend posted (NetResentQsoCount), for the restock notice. *)
  GResentQsoCount:   integer = 0;
  (* CATCHING UP FROM THE SERVER'S LOG (Phase 1, C6): due once the server's HELLO
    has come on this link, started by NetServiceCatchUp at the end of the same
    drain as the resend. Cleared when a link comes up. Main thread. *)
  GCatchUpDue:       boolean = False;
  (* What became of the QSO packets: the writer thread reports, the main thread
    settles (uNetResend). *)
  GNetDelivery:      TNetDelivery = nil;
  (* The guids ResendOfflineWork posted on this link. Main thread. *)
  GResentKeys:       TGuidSet = nil;
  (* What is still to be posted: the resend's rows first, then the restock's.
    Main thread. GLinkSession numbers the links (NetBeginLinkSession, which the
    connect thread calls, only counts it up); an outbox filled for another
    number is dropped by the next slice. *)
  GResendBox:        TNetOutbox = nil;
  GRestockBox:       TNetOutbox = nil;
  (* FinishRestock: it was cut short before one row had gone. *)
  GRestockNothingSent: boolean = False;
  GLinkSession:      integer = 0;
  GDuplicateQsos:    integer = 0;
  (* Which refused outbound packets (SendToNet's guard) have been reported on
    this link. Thread-safe; reset when a link comes up. *)
  GSendRefusals:     TNetSendRefusals = nil;
  (* A spot from the network was ignored on this link because Network.ShareSpots
    is off: the Debug line is written once per link. Main thread (the drain);
    reset when a link comes up. *)
  GSpotShareNoted:   boolean = False;
  (* An older station's time-sync packet was skipped on this link: the Debug line
    is written once per link. Main thread (the drain); reset when a link comes
    up. *)
  GTimeSyncNoted:    boolean = False;
  (* Peer QSOs LogContact refused on this link. Main thread (the drain); reset
    when a link comes up. The notice is given when it goes from 0 to 1. *)
  GPeerQsosRefused:  integer = 0;

const
  (* An older server drops the link within a read or two of the HELLO; an
    ordinary failure at any other time is not blamed on the protocol. *)
  HELLO_ANSWER_WINDOW_MS = 5000;

(* WHAT THE SERVER IS CALLED IN A LOG LINE AND ON THE STATUS LINE. Through a
  Tailcat tunnel (issue 293) there is no host name to show -- SERVER ADDRESS is
  not used -- and the tunnel's address is a secret, so the word stands for it. *)
function ServerNameForLog: string;
begin
   if Settings.Server.UseTailcat then
      begin
      Result := 'Tailcat';
      end
   else
      begin
      Result := Settings.Server.Address;
      end;
end;

function ServerKey: string;
begin
   Result := ServerNameForLog + ':' + IntToStr(Settings.Server.Port);
end;

(* THE SERVER CANNOT BE USED: TELL THE OPERATOR ONCE AND LET GO.

  Latches the address and port so the connect timer stops retrying, then closes
  the link. Runs on the main thread (a message arm, or the drop report). *)
procedure RefuseServer(const aWhy: string);
begin
   FServerRefusedFor := ServerKey;
   NetLinkWentDown;
   showwarning(aWhy);
end;

(* THE SERVER SPEAKS ANOTHER PROTOCOL: SAY WHICH END IS BEHIND, in words. *)
procedure RefuseServerProtocol(const aServerProtocol: Word);
begin
   logger.Warn('[Net] the server speaks network protocol %d and this TR4W speaks %d',
               [aServerProtocol, NET_PROTOCOL_VERSION]);
   if JudgeProtocol(NET_PROTOCOL_VERSION, aServerProtocol) = pvTheirsNewer then
      begin
      RefuseServer(SysUtils.Format(SNetServerProtocolNewer,
                                   [aServerProtocol, NET_PROTOCOL_VERSION]));
      end
   else
      begin
      RefuseServer(SysUtils.Format(SNetServerProtocolOlder,
                                   [aServerProtocol, NET_PROTOCOL_VERSION]));
      end;
end;

procedure NetAgeIdRefusalEpisode(const aMs: QWord);
begin
   if FIdRefusalFirstTick > aMs then
      begin
      FIdRefusalFirstTick := FIdRefusalFirstTick - aMs;
      end;
end;

(* THE SERVER WILL NOT HAVE THIS STATION'S COMPUTER ID (SM_COMPUTERID_IN_USE).

  A station restarted within minutes of its last run usually meets ITS OWN old
  session: the server learns a connection is dead only when it reads or writes
  on it, and a server older than the takeover rule never lets the id go.
  So the first minute of refusals is retried QUIETLY (NY4I 2026-11-24): the link
  is closed, NOT latched, and the link's own retry timer (NetLinkTick, the
  Network.StatusUpdateInterval, 5 s by default) reconnects and announces again;
  the operator gets one line on the main window and no modal box. That timer
  runs only while a link is wanted, so Disconnect and exit stop the retries with
  no state here. Only a refusal that persists for ID_RETRY_WINDOW_MS is shown
  and latched as it always was (a genuine second station using the letter).
  Main thread (the message arm). *)
procedure HandleComputerIdRefused(const aRefusedId: AnsiChar);
var
   verdict: TIdRetryVerdict;
   notice: string;
begin
   verdict := JudgeIdRefusal(FIdRefusalFirstTick, FIdRefusalLastTick, GetTickCount64);

   case verdict of
      irvRetryFirst, irvRetry:
         begin
         if verdict = irvRetryFirst then
            begin
            logger.Warn('[Net] server refused computer ID %s -- it may still hold ' +
                        'the last session of this station; retrying for %d s',
                        [string(Settings.Computer.Id), ID_RETRY_WINDOW_MS div 1000]);
            notice := SysUtils.Format(SNetComputerIDHeldByOldSession,
                                      [string(Settings.Computer.Id)]);
            if Assigned(IdRetryNoticeSink) then
               begin
               IdRetryNoticeSink(notice);
               end
            else
               begin
               QuickDisplay(notice);
               end;
            end
         else
            begin
            logger.Debug('[Net] server still refuses computer ID %s; retrying',
                         [string(Settings.Computer.Id)]);
            end;
         NetLinkWentDown;
         end;

      irvGiveUp:
         begin
         FRefusedComputerID := aRefusedId;
         logger.Warn('[Net] server refused computer ID %s -- ' +
                     'another station is already using it',
                     [string(Settings.Computer.Id)]);
         NetLinkWentDown;
         showwarning(SysUtils.Format(SNetComputerIDInUse,
                                     [string(Settings.Computer.Id)]));
         end;
   end;
end;

function PeerQsosRefusedOnThisLink: integer;
begin
   Result := GPeerQsosRefused;
end;

(* A PEER'S QSO THAT THIS STATION'S LOG REFUSED (issue 347, ruling 3). The Error
  line names the call, band, mode and network key every time, so tr4w.log has
  the full list. The OPERATOR is told ONCE per link: a full disk refuses every
  QSO the other stations make, and a notice each would bury the screen. The
  text says only what is true: the QSO is not in this log, the server was not
  told otherwise (no packet acknowledges a QSO), so it holds the QSO and a
  catch-up or Net > Synchronize adds it once this log can be written. Nothing
  is queued here. *)
procedure ReportPeerQsoRefused(const aValues: TWireValues);
var
   notice: string;
   cols: TWireColumns;
begin
   inc(GPeerQsosRefused);
   cols := QsoWireColumns;
   logger.Error('[Net] a QSO from the network did NOT commit to the contest '
                + 'log and was refused: %s on %s %s (guid %s); it is '
                + 'left to catch-up / Synchronize',
                [aValues[cols.IndexOfName('callsign')],
                 aValues[cols.IndexOfName('band')],
                 aValues[cols.IndexOfName('mode')],
                 aValues[cols.IndexOfName('guid')]]);
   if GPeerQsosRefused > 1 then
      begin
      Exit;
      end;
   notice := SPeerQsoNotSaved;
   if Assigned(PeerQsoRefusedNoticeSink) then
      begin
      PeerQsoRefusedNoticeSink(notice);
      end
   else
      begin
      QuickDisplay(notice);
      end;
end;

(* A PEER'S ROW, STORED AND THEN DRIVEN THROUGH THE SHEETS (protocol 5).

  The row is already in the log, committed, VERBATIM -- the sender's guid and
  every wire column, my_* and my_source included (NY4I ruling 2). This reads it
  back and does what LogContact does for a peer's QSO except the write
  (LogStoredPeerQSO): dupe and multiplier sheets, totals, display, UDP and
  HamScore. A note is only stored; a QTC record also updates the QTC books, as
  the old arm did. *)
procedure ProcessStoredPeerRow(aRowId: Int64);
var
   rec: ContestExchange;
   facts: TQsoMyFacts;
   sentExchange: AnsiString;
begin
   if LogStoreRepository = nil then
      begin
      Exit;
      end;
   if not LogStoreRepository.LoadQSO(aRowId, rec) then
      begin
      logger.Error('[Net] row %d was stored but could not be read back; the sheets ' +
                   'catch up at the next rescore', [aRowId]);
      Exit;
      end;
   if not LogStoreRepository.LoadQSOMyFacts(aRowId, facts, sentExchange) then
      begin
      facts := NotCapturedMyFacts;
      end;

   case rec.ceRecordKind of
      rkQSO:
         begin
         if LogStoredPeerQSO(rec, facts) then
            begin
            UpdateWindows;
            end;
         end;
      rkQTCR, rkQTCS:
         begin
         (* The loader's rules (uQTCSeries): the series number only rises, and
           a deleted QTC record counts nowhere. *)
         NumberQTCBooksSent := QTCSeriesHighWater(NumberQTCBooksSent, rec);
         if QTCRecordCounts(rec) then
            begin
            IncrementQTCCount(rec.Callsign);
            end;
         DisplayTotalScore;
         UpdateTotals2;
         end;
   end;
end;

(* A NEW ROW FROM A PEER: not one this log holds, stored whole under the sender's
  guid, then driven through the sheets. A log that refuses it is REPORTED
  (ReportPeerQsoRefused), not retried: the server holds the row and the next
  catch-up adds it. aCheckKnown False when the caller already knows the guid is
  not held (an edit for a row this log never had). *)
(* A LIVE QSO OR EDIT WHOSE BAND OR MODE TR4W DOES NOT KNOW (issue 586): said,
  and dropped. The catch-up does not add it either, so SPeerQsoNotSaved's
  promise would be wrong here. *)
function PeerRowIsUnusable(const aValues: TWireValues): boolean;
var
   fault: string;
begin
   fault := WireRowFault(aValues);
   Result := fault <> '';
   if Result then
      begin
      logger.Error('[Net] a QSO from the network with %s (guid %s) is not saved: %s',
                   [aValues[QsoWireColumns.IndexOfName('callsign')],
                    aValues[QsoWireColumns.IndexOfName('guid')], fault]);
      QuickDisplay(SysUtils.Format(SNetRowsUnusable, [1]));
      end;
end;

procedure AcceptPeerQso(const aValues: TWireValues; aCheckKnown: boolean);
var
   cols: TWireColumns;
   guid: string;
   rowId: Int64;
   save: TWireSave;
begin
   if PeerRowIsUnusable(aValues) then
      begin
      Exit;
      end;
   cols := QsoWireColumns;
   guid := aValues[cols.IndexOfName('guid')];
   if aCheckKnown and ReceivedGuidIsKnown(guid, aValues[cols.IndexOfName('callsign')]) then
      begin
      Exit;
      end;

   (* A fresh LOCAL pair, so an edit this station later makes to the row can be
     sent and settled (the delivery ledger is keyed by it); the guid is the
     identity every station shares. *)
   if not LogStoreSaveWireRow(aValues, STARTTIMEOFTHETR4W,
                              NextQsoSequence(Cardinal(GetTickCount64)),
                              rowId, save) then
      begin
      ReportPeerQsoRefused(aValues);
      Exit;
      end;
   case save of
      wsAlreadyHeld:
         begin
         inc(GDuplicateQsos);
         Exit;
         end;
      wsNoIdentity:
         begin
         logger.Error('[Net] a QSO from the network carries no guid and was not ' +
                      'stored (call %s)', [aValues[cols.IndexOfName('callsign')]]);
         Exit;
         end;
   end;
   (* The log on the screen has one more row, as after a contact of this station. *)
   ShowRecordsAppendedToLog(1);
   ProcessStoredPeerRow(rowId);
end;

(* AN EDIT FROM A PEER REPLACES THE ROW'S WIRE COLUMNS (an edit is a complete
  snapshot). DECISION where the contract was silent: an edit for a guid this log
  does NOT hold is STORED AS A NEW ROW (and driven through the sheets) -- a
  station that was offline when the QSO was made receives the QSO's latest form,
  and the insert is idempotent by guid, so nothing can be duplicated. *)
procedure AcceptPeerEdit(const aValues: TWireValues);
var
   rowId: Int64;
   found: boolean;
begin
   if PeerRowIsUnusable(aValues) then
      begin
      Exit;
      end;
   if not LogStoreUpdateWireRow(aValues, rowId, found) then
      begin
      logger.Error('[Net] an edit from the network did NOT commit to the contest log');
      Exit;
      end;
   if not found then
      begin
      logger.Info('[Net] an edit arrived for a QSO this log does not hold; it is ' +
                  'stored as a new QSO');
      AcceptPeerQso(aValues, False);
      Exit;
      end;
   if Settings.Network.AllowAutoUpdate then
      begin
      RescoreLog;
      end;
end;

(* ONE WIRE MESSAGE'S PAYLOAD (sender byte + JSON), judged and applied. A row that
  fails its checksum, does not parse or holds a non-number is REPORTED and
  DROPPED and the link is KEPT. The sender byte is the own-echo test and the
  contest judge's key; the server re-stamps it on relay. *)
procedure HandleWireMessage(const aMsgId: Word; const aPayload: TBytes);
var
   sender: Byte;
   values: TWireValues;
   reason, call: string;
   take: TWireTake;
begin
   take := TakeWireMessage(QsoWireColumns, aPayload, sender, values, reason);
   if take <> wtOk then
      begin
      logger.Error('[Net] a QSO message from the network was REFUSED (%d): %s; the ' +
                   'row is dropped and the link is kept', [Ord(take), reason]);
      Exit;
      end;

   if sender = Ord(WireComputerID) then
      begin
      logger.Debug('[Net] a QSO message carrying this station''s own id was ignored');
      Exit;
      end;

   call := values[QsoWireColumns.IndexOfName('callsign')];
   case aMsgId of
      NET_WIRE_QSO_ID:
         begin
         if PeerSenderInOurContest(sender, call, 'NET_QSO') then
            begin
            AcceptPeerQso(values, True);
            end;
         end;
      NET_WIRE_EDIT_ID:
         begin
         if PeerSenderInOurContest(sender, call, 'NET_EDIT') then
            begin
            AcceptPeerEdit(values);
            end;
         end;
   else
      begin
      logger.Warn('[Net] a stored-only QSO message (id %d) reached this station and ' +
                  'was ignored: the server does not relay it', [aMsgId]);
      end;
   end;
end;

(* THE SERVER'S REPLY TO ONE OF THIS STATION'S QSO MESSAGES (protocol 7). It only
  goes into the ledger here; the log is written once, after the whole read
  (SettleServerProgress), so a large resend is not one transaction per row. *)
procedure HandleWireReply(const aPayload: TBytes);
var
   kindId: Word;
   outcome: TNetReplyOutcome;
   guid: string;
begin
   if not TakeWireReply(aPayload, kindId, outcome, guid) then
      begin
      logger.Warn('[Net] a reply from the server could not be read and was ignored');
      Exit;
      end;
   GNetDelivery.Confirm(kindId, guid, outcome, GetTickCount64);
   if outcome = nroNotStored then
      begin
      logger.Warn('[Net] the server did NOT store QSO guid %s (message %d); it ' +
                  'stays owed and goes again on a later link', [guid, kindId]);
      end
   else
      begin
      logger.Debug('[Net] the server holds QSO guid %s (message %d, outcome %d)',
                   [guid, kindId, Ord(outcome)]);
      end;
end;

(* A STATION ON ANOTHER BUILD IS REPORTED, NEVER REFUSED (issue 120 item 4).
  One Error line and one operator notice per (station, version) per link,
  through the notice latch the contest report uses. The server's own version
  is not compared: it has a number series of its own (1.41), not the
  program's. *)
procedure ReportPeerVersion(const aHello: THelloMessage);
var
   theirs, peer, notice: string;
begin
   theirs := HelloAppVersion(aHello);
   if JudgeAppVersion(TR4W_CURRENTVERSION_NUMBER, theirs) <> avDiffers then
      begin
      Exit;
      end;
   peer := string(ComputerIDLetter(AnsiChar(aHello.hmComputerID)));
   if not GPeers.FirstNotice(aHello.hmComputerID, VersionNoticeKey(theirs)) then
      begin
      Exit;
      end;
   logger.Error('[Net] station %s runs TR4W %s and this station runs %s: all ' +
                'stations should run the same version',
                [peer, theirs, TR4W_CURRENTVERSION_NUMBER]);
   notice := SysUtils.Format(SPeerOnAnotherVersion,
                             [peer, theirs, TR4W_CURRENTVERSION_NUMBER]);
   if Assigned(PeerContestNoticeSink) then
      begin
      PeerContestNoticeSink(notice);
      end
   else
      begin
      QuickDisplay(notice);
      end;
end;

(* A HELLO: THE SERVER'S OWN (computer id 0) OR A STATION'S, relayed. *)
procedure HandleHelloReceived(const aHello: THelloMessage);
begin
   if aHello.hmComputerID = 0 then
      begin
      FServerHelloSeen := True;
      logger.Info('[Net] server hello: network protocol %d, server version %s',
                  [aHello.hmProtocol, HelloAppVersion(aHello)]);
      if JudgeProtocol(NET_PROTOCOL_VERSION, aHello.hmProtocol) <> pvSame then
         begin
         RefuseServerProtocol(aHello.hmProtocol);
         end
      else
         begin
         (* THE SERVER SPEAKS THIS PROTOCOL: what was logged while the link was
           down can go. Not here -- the server answers a HELLO before it judges
           the computer id, so a refusal may be in the same buffer -- but when
           the drain that is handling this buffer has finished with it
           (NetServiceResend). *)
         GResendDue := True;
         GCatchUpDue := True;
         end;
      Exit;
      end;

   if GPeers.Announce(aHello) then
      begin
      logger.Info('[Net] station %s announced contest "%s" (TR4W %s, protocol %d)',
                  [ComputerIDLetter(AnsiChar(aHello.hmComputerID)),
                   HelloContestId(aHello), HelloAppVersion(aHello),
                   aHello.hmProtocol]);
      ReportPeerVersion(aHello);
      end
   else
      begin
      logger.Warn('[Net] a hello with computer id %d was ignored',
                  [aHello.hmComputerID]);
      end;
end;

procedure InitializeNetworkColumnTitles;
{ Indices, not names: the array is positional and the four translatable
  titles sit at 0, 2, 3 and 7. Kept next to the declaration deliberately --
  inserting a column without updating these would silently retitle the wrong
  ones, and nothing would fail. }
begin
   NetColumnsArray[0].Text := RC_NAME;
   NetColumnsArray[2].Text := RC_BAND;
   NetColumnsArray[3].Text := TC_FREQ;
   NetColumnsArray[7].Text := RC_CALLSIGN;
end;

{ CONSUME WHOLE MESSAGES FROM NetBuffer AND SAY HOW MANY BYTES WENT.

  THIS IS THE WM_SOCK_NET ARM, MOVED AND OTHERWISE UNTOUCHED.  It used to run
  inside the network window's dialog procedure, because WSAAsyncSelect posted
  WM_SOCK_NET there whenever the socket became readable -- which is what tied
  the multi-op transport to a window.  The bytes arrive over Indy now and this
  runs on the MAIN THREAD, which is where it always ran, so every arm still
  touches the log, the mult sheet and the display exactly as before.

  THE NESTED Walk IS WHY THE BODY COULD BE MOVED VERBATIM.  Its arms leave
  through `Exit` when the buffer is spent; wrapping them means Exit ends the
  walk rather than the whole routine, and Bufindex is still standing afterwards
  to say how far it got.

  RETURNS BYTES CONSUMED, so the caller can keep a short tail.  That is new and
  it matters: recv() and Indy both hand over whatever has arrived, which may cut
  a record in half, and uNetFraming's nwPartial arm used to log the remainder
  and drop it.  A caller that carries the tail forward turns that into nothing
  at all -- the same class of defect as the DX cluster's lost lines. }
function ConsumeNetBuffer(const i: integer; out aDesync: boolean): integer;
var
  { AN UNRECOGNISED ID IS NOT THE SAME AS A SHORT TAIL, and telling them apart
    is what stops the link WEDGING.

    Both used to leave the same way, because the whole recv buffer was thrown
    away afterwards either way.  Now that the caller keeps what was not
    consumed, a short tail must be kept -- the next read completes it -- while
    an unrecognised id must NOT be, or the same bytes are re-examined forever
    and no message ever gets through again, in silence. }
  Desync: boolean;
  { COPIED FROM NetDlgProc's OWN var BLOCK, which is where the walk used to
    live.  Nothing added and nothing renamed; `i` became the parameter. }
  Bufindex                              : integer;
  ClientID                              : integer;
  DisconnectedClient                    : integer;
  MsgId                                 : word;
  MsgSize                               : integer;
  StationStPtr                          : TStationStatePtr;
  ServerMessagePtr                      : TServerMessagePtr;
  NetDXSpotPtr                          : TNetDXSpotPtr;
  ParameterToNetworkPtr                 : TParameterToNetworkPtr;
  IntercomMessagePtr                    : TIntercomMessagePtr;
  (* THE VARIABLE-LENGTH QSO MESSAGES (protocol 5): their size is in their own
    header, so they are framed before the fixed-size table is asked. *)
  WireDeclared                          : Cardinal;
  WireTotal, WireK                      : integer;
  WirePayload                           : TBytes;

   { The label lives HERE: a goto may not cross a procedure boundary. }
   procedure Walk;
   label
     CheckBuffer;
   begin
        Bufindex := 1;

        //        i-���-�� �� ����������� ����
        //        Bufindex- � ����� ������� �������� ������

        CheckBuffer:

        { WHERE THIS MESSAGE ENDS IS ASKED ONCE, BEFORE ANY ARM RUNS.

          Each arm used to carry its own `Bufindex := Bufindex + SizeOf(...)`,
          and one of them named the wrong record: NET_SPOTVIANETWORK_ID cast the
          buffer to TSendSpotViaNetworkPtr and advanced by 264 bytes for a
          48-byte message.  While the size lives beside the arm, the arm can
          disagree with the cast on the line above it.  uNetFraming holds one
          table now and the arms hold none. }
        (* LESS THAN AN ID IS A SHORT TAIL: kept, the next read completes it. *)
        if (i - Bufindex + 1) < SizeOf(word) then
           begin
           Exit;
           end;
        MsgId := PWORD(@NetBuffer[Bufindex])^;

        (* A WIRE QSO MESSAGE: id, 4-byte LE payload length, payload (sender byte
          + JSON). Framed here by its OWN length, never from the table. An
          impossible length is a protocol error -- the stream cannot be framed
          past it, so it is a desync (the buffer is dropped, the link is kept
          and the server, which judges the same way, has dropped the sender). A
          frame that is not all here yet is a short tail. *)
        if NetIsLengthFramedId(MsgId) then
           begin
           if (i - Bufindex + 1) < NET_WIRE_HEADER_SIZE then
              begin
              Exit;
              end;
           WireDeclared := Cardinal(Byte(NetBuffer[Bufindex + 2])) or
                           (Cardinal(Byte(NetBuffer[Bufindex + 3])) shl 8) or
                           (Cardinal(Byte(NetBuffer[Bufindex + 4])) shl 16) or
                           (Cardinal(Byte(NetBuffer[Bufindex + 5])) shl 24);
           if (WireDeclared < 1) or (WireDeclared > NET_WIRE_MAX_PAYLOAD) then
              begin
              Desync := True;
              logger.Error('[Net] a QSO message (id %d) declares a payload of %d bytes ' +
                           '(1..%d allowed) -- the rest of this buffer is discarded',
                           [MsgId, WireDeclared, NET_WIRE_MAX_PAYLOAD]);
              Exit;
              end;
           WireTotal := NET_WIRE_HEADER_SIZE + Integer(WireDeclared);
           if (i - Bufindex + 1) < WireTotal then
              begin
              Exit;
              end;
           SetLength(WirePayload, WireDeclared);
           WireK := 0;
           while WireK < Integer(WireDeclared) do
              begin
              WirePayload[WireK] := Byte(NetBuffer[Bufindex + NET_WIRE_HEADER_SIZE + WireK]);
              inc(WireK);
              end;
           if MsgId = NET_WIRE_REPLY_ID then
              begin
              HandleWireReply(WirePayload);
              end
           else
              begin
              HandleWireMessage(MsgId, WirePayload);
              end;
           inc(Bufindex, WireTotal);
           if Bufindex - 1 >= i then
              begin
              Exit;
              end;
           goto CheckBuffer;
           end;

        MsgSize := NetMessageSize(MsgId);

        { AN ID NOTHING KNOWS USED TO BE A SILENT WHOLE-BUFFER LOSS.  No arm
          matched, so nothing advanced, control span a counter to 30 and
          returned -- the network window just stopped updating for a station
          while the connection still said "connected". }
        if MsgSize = 0 then
           begin
           Desync := True;
           logger.Warn('[Net] Unrecognised message id %d at offset %d of %d ' +
                       'bytes -- the rest of this buffer is discarded',
                       [MsgId, Bufindex, i]);
           Exit;
           end;

        { THE LENGTH CHECK THE LOOP NEVER HAD.  Every arm below casts a whole
          record out of the buffer.  If 100 bytes of a 264-byte QSO had arrived,
          the other 164 were STALE BYTES FROM AN EARLIER recv and the QSO was
          logged from them -- a duplicate of an earlier contact with a plausible
          call and a wrong band, unmarked anywhere in the UI.

          This does not make a split message WORK; that needs a carry-over
          buffer the receive path does not have yet (bench queue 40).  It makes
          it fail loudly instead of silently logging a wrong QSO. }
        if (i - Bufindex + 1) < MsgSize then
           begin
           logger.Warn('[Net] Message id %d at offset %d needs %d bytes but ' +
                       'only %d arrived -- discarded, not guessed',
                       [MsgId, Bufindex, MsgSize, i - Bufindex + 1]);
           Exit;
           end;

        case MsgId of
          NET_STATIONSTATUS_ID:
            begin
              StationStPtr := @NetBuffer[Bufindex];
              if StationStPtr^.ssComputerID in ['A'..'Z'] then
                 begin
                 ClientID := Ord(StationStPtr^.ssComputerID) - Ord('A') + 1;
                 if PosInClientsList[ClientID] = 0 then
                    begin
                    AddNewClient(ClientID);
                    end;
                 StatusArray[ClientID] := StationStPtr^;
                 DisplayClientStatus(ClientID);
                 (* HEARD AGAIN: a station a pass word found missing is back,
                   so its red mark goes (issue 71). *)
                 if GPassMissingId = StationStPtr^.ssComputerID then
                    begin
                    GPassMissingId := #0;
                    if TR4WNetworkForm <> nil then
                       begin
                       TR4WNetworkForm.lvClients.Invalidate;
                       end;
                    end;

                 end;
            end;

          NET_INTERCOMMESSAGE_ID:
            begin
              IntercomMessagePtr := @NetBuffer[Bufindex];
              (* THE SHORTSTRING ITSELF, not the address of its first byte.
                It carries its own length; the pointer form had to guess one by
                looking for a NUL that a Str80 does not have, and imMessage is
                the last field of a packed record sitting on the receive
                buffer. *)
              AddMessageToIntercomWindow(IntercomMessagePtr^.imMessage, IntercomMessagePtr^.imSender);
            end;

          NET_LOGCOMPARE_ID:
            begin
              ProcessServerLogInfo(@NetBuffer[Bufindex + 2 - 2]);
            end;
{
          NET_MULTSFREQUENCIES_ID:
            begin
              Move(NetBuffer[Bufindex + 2], MF, SizeOf(MultsFrequencies));
              DisplayMultsFrequencies;
              Bufindex := Bufindex + SizeOf(NetMultsFrequencies);
              if Bufindex - 1 >= I then Exit;
            end;
}
          NET_PARAMETER_ID:
            begin
              ParameterToNetworkPtr := @NetBuffer[Bufindex];
              // ApplyPeerCommand, not CheckCommand + an ini write.  A row that
              // has moved to settings\tr4w.json is INERT to CheckCommand, so
              // this returned False for seventeen rows -- the UDP broadcast
              // block among them -- and the operator was told nothing while the
              // station that made the change saw it take effect.  The routine
              // routes on the row's own state and persists to whichever file is
              // that row's system of record.
              //
              // A peer's CONTEST command is followed whatever the contest (it
              // used to be refused for a contest with no legacy number): the
              // setting's effect re-announces THIS station's contest in a new
              // HELLO (NetContestChanged), which is how the others learn it.
              (* A POSITION'S OWN SETTING IS NEVER TAKEN FROM A PEER (issue 315,
                NY4I 2026-11-19): BAND, MODE and the CW keying are this
                operator's, and an older build still sends them. The packet is
                consumed by the common advance below and not applied. *)
              if CommandIsOnePositionsOwn(string(ParameterToNetworkPtr^.pnCommand)) then
                 begin
                 logger.Info('[Net] %s from another station ignored: it is one position''s own setting',
                             [string(ParameterToNetworkPtr^.pnCommand)]);
                 end
              else if ApplyPeerCommand(string(ParameterToNetworkPtr^.pnCommand),
                                  string(ParameterToNetworkPtr^.pnValue)) then
                 begin
 //                ShowTrayTips();
                 QuickDisplay(string(ParameterToNetworkPtr^.pnCommand) + ' was changed by other station in network');
                 end;
            end;

          NET_TIMESYN_ID:
            begin
              (* REMOVED 2026-11-03. "Synchronize time on all computers" let a
                station set the others' system clocks, a permissions question
                (NY4I). An older station can still send this packet: it is
                consumed by its frame size (the common advance below) and NOT
                acted on -- no clock is touched. One Debug line per link. *)
              if not GTimeSyncNoted then
                 begin
                 GTimeSyncNoted := True;
                 logger.Debug('[Net] time-sync packet from an older station ignored');
                 end;
            end;

          NET_NETWORKDXSPOT_ID:
            begin
              (* SHARING OFF: this station does not take the network's spots.
                The packet is still CONSUMED -- the common advance at the foot
                of the loop moves past it -- and is not an error. Read at the
                moment of the spot, so a change needs no restart. AddSpot is
                called with SendToNetwork False, so a received spot is never
                posted back. *)
              if Settings.Network.ShareSpots then
                 begin
                 NetDXSpotPtr := @NetBuffer[Bufindex];
                 (* THE SENDER'S LOG, NOT OURS (issue 12): FWorkedMult sits in
                   what was padding, so an older station sends whatever was there. *)
                 NetDXSpotPtr^.dsSpot.FWorkedMult := False;
                 SpotsList.AddSpot(NetDXSpotPtr^.dsSpot, False);
                 DisplayBandMap;
                 end
              else
                 begin
                 if not GSpotShareNoted then
                    begin
                    GSpotShareNoted := True;
                    logger.Debug('[Net] spot from the network ignored: sharing is off');
                    end;
                 end;
            end;

          (* THE RETIRED FIXED-SIZE QSO IDS (1040, 1050, 1055)
            ARE RETIRED (protocol 5): a QSO is a variable-length wire message, framed
            and applied above the table (HandleWireMessage). *)

          NET_SPOTVIANETWORK_ID:
            begin
              // A SPOT ANOTHER OPERATOR ANNOUNCED ON THE MULTI-OP NETWORK,
              // forwarded out to the DX cluster.  This is the ONLY place the
              // two subsystems touch, and it is a feature, not shared
              // transport: tr4wserver carries QSOs, radio and operator state;
              // the cluster carries spot text.
              SendViaTelnetSocket(TSendSpotViaNetworkPtr(@NetBuffer[Bufindex])^.vnMessage);

              // WAS SizeOf(NetQSOInfoToSend) -- 264 bytes for a 48-byte
              // message, an overshoot of 216.  The line above casts this to
              // TSendSpotViaNetworkPtr, which is what it is; the advance
              // disagreed with the cast.  One network spot desynchronised the
              // rest of the buffer, and the desync is silent (see the
              // no-advance guard at the foot of this loop).
            end;

          NET_HELLO_ID:
            begin
              HandleHelloReceived(THelloMessagePtr(@NetBuffer[Bufindex])^);
            end;

          NET_SERVERMESSAGE_ID:
            begin

              ServerMessagePtr := @NetBuffer[Bufindex];
              case ServerMessagePtr.smMessage of

                SM_CLEARALLLOGS_MESSAGE:
                  begin
                  (* The server's log is already empty: nothing waiting here may
                    follow, whether or not this station's clear succeeds. *)
                  NetForgetOutbox;
                  ClearLog;
                  end;

                SM_CLEAR_DUPESHEET_MESSAGE: tClearDupesheet;

                SM_CLEAR_MULTSHEET_MESSAGE: tClearMultSheet;

//                SM_SERVERLOG_CHANGED_MESSAGE: ShowTrayTips(TC_SERVER_LOG_CHANGED);

                SM_DISCONECT_CLIENT_MESSAGE:
                  begin
                    // `i` IS THE RECV BYTE COUNT, not scratch.  This arm used
                    // to assign smParam (a client index, 1..26) straight into
                    // it, after which the loop's `Bufindex - 1 >= i` test
                    // compared against a small integer and exited -- dropping
                    // every message that had arrived behind the disconnect
                    // notice in the same segment.
                    DisconnectedClient := ServerMessagePtr^.smParam;

                    // RANGE-CHECKED, because 0 IS REACHABLE.  The server sends
                    // ClientsSoocketsArray[b].clID, which is #0 for any client
                    // that connected and never announced an id -- including,
                    // now, one the server refused.  StatusArray is [1..26] and
                    // range checking is off in this tree, so index 0 would not
                    // raise: it would zero the sixteen bytes in front of the
                    // array and carry on.
                    if DisconnectedClient in [1..26] then
                       begin
                       FillChar(StatusArray[DisconnectedClient], SizeOf(TStationState), 0);
                       DisplayClientStatus(DisconnectedClient);
                       (* A STATION THAT HAS GONE ANNOUNCED NOTHING NOW: its
                         HELLO would otherwise vouch for a contest that no
                         longer has anyone on it. *)
                       GPeers.Forget(DisconnectedClient);
                       end;
                  end;

                { THE SERVER WILL NOT SPEAK THIS STATION'S PROTOCOL: smParam is
                  the one it speaks. Said once; the link goes. }
                SM_PROTOCOL_MISMATCH_MESSAGE:
                  begin
                    FServerHelloSeen := True;
                    RefuseServerProtocol(Word(ServerMessagePtr^.smParam));
                  end;

                { THE SERVER WILL NOT HAVE THIS ID.  Latch, say so once, and go
                  away -- see FRefusedComputerID for why the retry has to stop
                  and how it starts again. }
                SM_COMPUTERID_IN_USE_MESSAGE:
                  begin
                    HandleComputerIdRefused(AnsiChar(ServerMessagePtr^.smParam));
                  end;

                SM_GETSTATUS_MESSAGE: SendFullStationStatus;

                SM_SERIAL_NUMBER_CHANGED:
                  begin
                    ServerSerialNumber := ServerMessagePtr^.smParam;
                    DisplayNextQSONumber;
                  end;
              end;

              ShowServerMessage(ServerMessagePtr^);

            end;
        end;
{
        IntPtr := @NetBuffer[Bufindex];

        if IntPtr^ = Ord('D') + Ord('I') * $100 + Ord('S') * $10000 + Ord('C') * $1000000 then
        begin
          I := integer(NetBuffer[Bufindex + 4]);
          FillChar(StatusArray[I], SizeOf(TStationState), 0);
          DisplayClientStatus(I);
          Bufindex := Bufindex + SizeOf(sDISMESSAGE);
          if Bufindex - 1 >= I then Exit;
        end;
}
{
        if PDWORD(@NetBuffer[Bufindex])^ = NET_CLEARLOG_MESSAGE then
        begin
          ClearLog;
          Bufindex := Bufindex + SizeOf(NET_CLEARLOG_MESSAGE);
          if Bufindex - 1 >= I then Exit;
        end;
}
{$IF OZCR2008}

        WordPtr := @NetBuffer[Bufindex];
        if WordPtr^ = NET_MESSAGESTATE_ID then
           begin
           MessageStatePtr := @NetBuffer[Bufindex];
           if MessageStatePtr^.msComputerId in ['A'..'Z'] then
              begin
              ClientID := Ord(MessageStatePtr^.msComputerId) - Ord('A') + 1;
              DisplayMessageStatus(ClientID, MessageStatePtr^);
              end;
           Bufindex := Bufindex + SizeOf(TMessageState);
           if Bufindex - 1 >= i then Exit;
           end;
{$IFEND}
        { ONE ADVANCE, FROM THE TABLE, AND IT CANNOT BE FORGOTTEN.

          The 30-iteration spin that used to be here was a guard against an arm
          that advanced nothing.  Nothing can now: the size was resolved before
          the case ran, and every path through it arrives here.  A cap that
          exists because the loop might not terminate is worse than a loop that
          terminates. }
        inc(Bufindex, MsgSize);
        if Bufindex - 1 >= i then
           begin
           Exit;
           end;

        goto CheckBuffer;
   end;

begin
   Desync := False;
   Walk;
   aDesync := Desync;
   Result := Bufindex - 1;
   if Result < 0 then
      begin
      Result := 0;
      end;
end;

{ ---------------------------------------------- bytes off the reader thread -- }

{ WHAT ARRIVES, AND WHERE IT IS ALLOWED TO BE HANDLED.

  TNetClient's reader is a THREAD.  Every arm of ConsumeNetBuffer writes the
  log, the mult sheet, the status list and the display -- all main-thread
  things -- so nothing here parses on the reader.  The bytes are appended to a
  buffer under a lock and the main thread is asked to drain it.

  Application.QueueAsyncCall, for the reason uPanelUpdate documents at length:
  TThread.Queue purges by the calling thread's id when that thread dies, and a
  network reader dies exactly when a disconnect needs reporting.

  THE TAIL IS KEPT.  A read can end mid-record -- that is ordinary TCP, and it
  is the same defect class that lost DX cluster lines at segment boundaries.
  ConsumeNetBuffer says how many bytes it used and whatever is left waits for
  the rest to arrive. }

type
   TNetDrainer = class(TObject)
   private
      procedure DrainBuffer;
   public
      procedure Drain(Data: PtrInt);
      procedure ReportDropped(Data: PtrInt);
      procedure LinkChanged(Data: PtrInt);
      (* The connect thread asks the main thread to announce this station. *)
      procedure AnnounceStation(Data: PtrInt);
      (* The writer thread has finished with QSO packets: record what became of
        them. See SettleServerProgress. *)
      procedure Settle(Data: PtrInt);
   end;

var
   { SyncObjs-QUALIFIED.  uPanelUpdate declares this exact line unqualified
     and compiles, because its uses clause is five units long.  uNet's is
     forty, and something in it redeclares TCriticalSection as a RECORD --
     FPC then reads `= nil` as a record initialiser and asks for a '('. }
   GNetLock: SyncObjs.TCriticalSection = nil;
   (* MyStationState IS WRITTEN FROM FOUR THREADS -- the main thread, the
     WinKeyer reader (its busy bit), the CPU keyer's CW thread and the paddle
     thread (PTTOn / PTTOff -> PTTStatusChanged).  SendStationStatus fills
     part of the record and sends all of it, so two at once could send a torn
     one.  Held across the fill and the send; nothing inside takes it again. *)
   GStationStateLock: SyncObjs.TCriticalSection = nil;
   GNetDrainer: TNetDrainer = nil;
   GNetPending: TBytes;   { nil to begin with -- a dynamic array is }
   (* Counts the times GNetPending was thrown away with its link: bytes that come
     after that belong to another link. Under GNetLock. *)
   GNetPendingDropped: integer = 0;
   (* DrainBuffer is at work. A message box opened by a message runs the event
     loop, and so the next Drain, before that message is off the buffer. *)
   GNetDraining: boolean = False;
   (* Bytes have arrived that the main thread has not parsed yet. A reply may be
     among them, so silence is not judged while this is set. Under GNetLock. *)
   GNetUnparsed: boolean = False;

procedure TNetDrainer.Drain(Data: PtrInt);
begin
   (* The Drain already running takes what has come since: it goes on until the
     buffer holds nothing whole. *)
   if GNetDraining then
      begin
      Exit;
      end;
   GNetDraining := True;
   try
      DrainBuffer;
   finally
      GNetDraining := False;
   end;
   (* THE ROWS THE REPLIES IN THAT READ CONFIRMED, written down in one go and
     before the resend asks the log what is still owed. *)
   SettleServerProgress;
   (* AFTER everything that arrived has been handled, whatever it was: a server
     HELLO and the refusal that may follow it in one read are both acted on
     before any QSO is posted. *)
   NetServiceResend;
   (* THEN what the others logged meanwhile is fetched. The order matters only
     for the log: what this station sends is posted before it asks. *)
   NetServiceCatchUp;
end;

procedure TNetDrainer.Settle(Data: PtrInt);
begin
   SettleServerProgress;
end;

procedure TNetDrainer.DrainBuffer;
var
   take, used, dropped: integer;
   desync, linkWent: boolean;
begin
   while True do
      begin
      GNetLock.Acquire;
      try
         GNetUnparsed := False;
         dropped := GNetPendingDropped;
         take := Length(GNetPending);
         if take > SizeOf(NetBuffer) then
            begin
            take := SizeOf(NetBuffer);
            end;
         if take <= 0 then
            begin
            Exit;
            end;
         Move(GNetPending[0], NetBuffer, take);
      finally
         GNetLock.Release;
      end;

      used := ConsumeNetBuffer(take, desync);

      GNetLock.Acquire;
      try
         linkWent := dropped <> GNetPendingDropped;
      finally
         GNetLock.Release;
      end;
      if linkWent then
         begin
         (* What was handled went with its link; what is there now is new. *)
         Continue;
         end;

      if desync then
         begin
         // THE STREAM IS NO LONGER ON A MESSAGE BOUNDARY and there is no way to
         // find the next one: the protocol has no framing marker to hunt for,
         // only a table of sizes by id.  Throwing the buffer away is what the
         // old code did implicitly on every unrecognised id, and it is still
         // the only recovery -- but it says so now instead of looking like an
         // ordinary read.
         GNetLock.Acquire;
         try
            GNetPending := nil;
         finally
            GNetLock.Release;
         end;
         logger.Error('[Net] stream desynchronised -- %d byte(s) discarded to resynchronise',
                      [take - used]);
         Exit;
         end;

      if used <= 0 then
         begin
         // A short tail: nothing whole yet.  Wait for the rest rather than
         // spinning, and do NOT drop it -- dropping it is what lost DX cluster
         // lines at segment boundaries.
         Exit;
         end;

      GNetLock.Acquire;
      try
         if used >= Length(GNetPending) then
            begin
            GNetPending := nil;
            end
         else
            begin
            Move(GNetPending[used], GNetPending[0], Length(GNetPending) - used);
            SetLength(GNetPending, Length(GNetPending) - used);
            end;
      finally
         GNetLock.Release;
      end;
      end;
end;

{ THE OLD `i <= 0` ARM OF WM_SOCK_NET, unchanged except that it now runs
  because the reader said the link dropped rather than because recv returned
  nothing.  Auto-reconnect still comes from the WM_TIMER path, which retries
  while the link is down. }
procedure TNetDrainer.ReportDropped(Data: PtrInt);
begin
   (* THE LOST-LINK MESSAGE IS THE STATUS NOW, AND THE QuickDisplay THAT STOOD
     HERE IS DELETED RATHER THAN MOVED.  ShowConnectionStatus (inside
     NetLinkWentDown) says the same thing and writes the Network panel, which
     HOLDS it until the link comes back -- whereas the notice it replaced was
     wiped after 30 s, or sooner by any of the ~120 other things that write that
     caption.  Two spellings of one fact, and the shorter-lived one was the one
     an operator saw. *)
   NetLinkWentDown;

   (* THE LINK WENT WITHIN SECONDS OF OUR HELLO AND THE SERVER NEVER ANSWERED IT.
     A server that does not know HELLO closes the link on reading one, and says
     nothing a station could read -- so this is how "your server is older than
     this TR4W" is told from an ordinary drop. Said once per address and port;
     the connect timer then stops retrying (ForgetServerRefusal re-arms it). *)
   if (not FServerHelloSeen) and (FHelloSentTick <> 0) and
      (FServerRefusedFor = '') and
      (GetTickCount64 - FHelloSentTick < HELLO_ANSWER_WINDOW_MS) then
      begin
      logger.Warn('[Net] the server closed the link without answering HELLO ' +
                  '(network protocol %d); it is probably older than this TR4W',
                  [NET_PROTOCOL_VERSION]);
      FServerRefusedFor := ServerKey;
      NetLinkChanged;
      showwarning(SysUtils.Format(SNetNoHelloAnswer, [NET_PROTOCOL_VERSION]));
      end;
end;

(* THE STATE CHANGED, from any thread. The Net menu and the observers are
  touched on the main thread only: the connect thread reports through here, and
  so does the status line it writes. *)
procedure TNetDrainer.LinkChanged(Data: PtrInt);
begin
   ApplyNetworkMenuState;
   NetLinkObservers.Notify(nil);
end;

procedure TNetDrainer.AnnounceStation(Data: PtrInt);
begin
   NetAnnounceStation;
end;

procedure NetLinkChanged;
begin
   if GetCurrentThreadId = MainThreadID then
      begin
      GNetDrainer.LinkChanged(0);
      Exit;
      end;

   if (Application = nil) or Application.Terminated then
      begin
      Exit;
      end;
   Application.QueueAsyncCall(GNetDrainer.LinkChanged, 0);
end;

{ ON THE READER THREAD. }
procedure NetDataArrived(const aData: TIdBytes);
var
   have: integer;
begin
   if Length(aData) = 0 then
      begin
      Exit;
      end;

   GNetLock.Acquire;
   try
      have := Length(GNetPending);
      SetLength(GNetPending, have + Length(aData));
      Move(aData[0], GNetPending[have], Length(aData));
      GNetUnparsed := True;
   finally
      GNetLock.Release;
   end;

   if (Application = nil) or Application.Terminated then
      begin
      Exit;
      end;
   Application.QueueAsyncCall(GNetDrainer.Drain, 0);
end;

{ ON THE READER THREAD.  Reports the drop the way the old `i <= 0` arm of
  WM_SOCK_NET did -- it is the same event, arriving as an event instead of as a
  zero-length read. }
procedure NetLinkDropped(const aText: string);
begin
   logger.Warn('[Net] link to TR4WServer lost: %s', [aText]);
   Application.QueueAsyncCall(GNetDrainer.ReportDropped, 0);
end;

const
   (* The packet kind the writer reports for a new QSO; also the name
     NetPacketKind gives NET_WIRE_QSO_ID. *)
   KIND_QSOINFO = NET_KIND_QSOINFO;

(* ON THE WRITER THREAD.  A QSO or edit packet's write FINISHED -- written, or
  failed -- and this is how the main thread learns it. Only the three kinds that
  carry a QSO are of interest; the rest (a status, a spot) are not in the log.

  Nothing is written to the log HERE: the repository is the main thread's. The
  outcome is queued (TNetDelivery) and the main thread is asked to settle it,
  once for however many arrive before it gets there. Until it does, the row
  stays as it was: owing. *)
procedure ReportPacketOutcome(const aKind: string; aTag: Int64; aWritten: boolean);
begin
   if (aKind <> NET_KIND_QSOINFO) and (aKind <> NET_KIND_EDITEDQSO) and
      (aKind <> NET_KIND_OFFLINEQSO) then
      begin
      Exit;
      end;
   if GNetDelivery = nil then
      begin
      Exit;
      end;

   (* A QSO packet that was WRITTEN and carries no tag has no row to mark: the
     restock's OFFLINEQSO (rows already sent) and a QSO with no network key. It
     is not reported, so a push of thousands does not queue thousands of
     outcomes for the main thread to read and discard. A failure is still
     reported, so it is counted and logged. *)
   if aWritten and (aTag = 0) then
      begin
      Exit;
      end;

   if GNetDelivery.Report(aKind, aTag, aWritten) then
      begin
      if (Application <> nil) and (not Application.Terminated) then
         begin
         Application.QueueAsyncCall(GNetDrainer.Settle, 0);
         end;
      end;
end;

(* ON THE WRITER THREAD. The bytes of a packet went to the socket. *)
procedure NetPacketWritten(const aKind: string; const aTag: Int64);
begin
   ReportPacketOutcome(aKind, aTag, True);
end;

(* ON THE WRITER THREAD. A packet's write failed, or the link was already down:
  the packet is gone and its row still owes it. It used to add one to tUSQ right
  here, from the wrong thread; SettleServerProgress counts the rows instead. *)
procedure NetPacketLost(const aKind: string; const aTag: Int64);
begin
   ReportPacketOutcome(aKind, aTag, False);
end;

procedure NetBeginLinkSession;
begin
   GPeers.Clear;
   ForgetPeerContestNotices;
   GSendRefusals.Forget;
   GSpotShareNoted := False;
   GTimeSyncNoted := False;
   GPeerQsosRefused := 0;
   FServerHelloSeen := False;
   (* AND NOTHING HAS BEEN CAUGHT UP YET: the QSOs logged while the last link
     was down go once the server's HELLO has come on THIS one. These are the
     main thread's variables, written by the connect thread before the HELLO is
     sent. Their readers are the drain, which needs the server's answer, and
     the outbox slices and the push plan (GResentKeys): NetLinkWentDown emptied
     the outbox when the last link went, and a plan is made only from a fetch
     that the server's HELLO started. *)
   GResendDue := False;
   GResentThisLink := False;
   GResentQsoCount := 0;
   GCatchUpDue := False;
   GResentKeys.Clear;
   Inc(GLinkSession);
   (* NOTHING POSTED ON THE LAST LINK WILL BE ANSWERED ON THIS ONE. Without this
     one lost edit would leave its row dirty for ever. *)
   GNetDelivery.ForgetInFlight;
end;

function NetDeliveryLedger: TNetDelivery;
begin
   Result := GNetDelivery;
end;

procedure AttachNetClient(aClient: TNetClient);
begin
   aClient.OnData := @NetDataArrived;
   aClient.OnDisconnected := @NetLinkDropped;
   aClient.OnPacketLost := @NetPacketLost;
   aClient.OnPacketWritten := @NetPacketWritten;
end;

procedure NetDisconnect;
begin
  // The WSAAsyncSelect(..., 0, 0) that stood here was cancelling the socket's
  // window notifications before closing it.  There are none to cancel now.
  if NetClient <> nil then
     begin
     NetClient.Disconnect;
     end;
  GNetLock.Acquire;
  try
     GNetPending := nil;
     GNetUnparsed := False;
     inc(GNetPendingDropped);
  finally
     GNetLock.Release;
  end;
  ServerSerialNumber := 0;
  FillChar(MF, SizeOf(MultsFrequencies), 0);
  NetLinkChanged;
//  DisplayMultsFrequencies;
end;

(* THE BODY OF SendStationStatus, which holds GStationStateLock around it. *)
procedure FillAndSendStationStatus(ssType: StationStatusType);
var
  callAnsi: AnsiString;   { sstCallsign -- see the byte-exact note below }
  callLen: integer;
  nameAnsi: AnsiString;   { sstComputerNameAndID -- the same boundary }
  nameLen: integer;
begin
//  Exit;
  if not NetIsConnected then Exit;

  MyStationState.ssID := NET_STATIONSTATUS_ID;

  case ssType of
    sstComputerNameAndID:
      begin
        (* A LOCAL ANSI COPY, AND THE LENGTH CLAMPED TO THE FIELD.

          The name is a property now, so there is no length byte to Move
          from -- but the clamp is the half worth keeping. ssName is NINE
          bytes and the old global was a Str10 whose row set no enforced
          maximum, so a ten-character name moved ten bytes over the top of
          ssType, the field that says what this packet IS. *)
        nameAnsi := UTF8Encode(Settings.Computer.Name);
        nameLen := Length(nameAnsi);
        if nameLen > SizeOf(MyStationState.ssName) then
           begin
           nameLen := SizeOf(MyStationState.ssName);
           end;

        FillChar(MyStationState.ssName, SizeOf(MyStationState.ssName), 0);
        if nameLen > 0 then
           begin
           Move(nameAnsi[1], MyStationState.ssName, nameLen);
           end;
        MyStationState.ssComputerID := Settings.Computer.Id;
      end;

    sstBandModeFreq:
      begin
        MyStationState.ssCurrentBand := ActiveBand;
        MyStationState.ssCurrentMode := ActiveMode;
        MyStationState.ssFreq := ActiveRadioPtr^.CurrentStatus.Freq {div 1000};
      end;

    sstPTT, sstOpMode: SetStatusByte;
    {
    sstPTT:
      MyStationState.ssPTTState := tPTTStatus;
      //MyStationState.ssStatusByte := MyStationState.ssStatusByte or (1 shl N);

    sstOpMode:
      MyStationState.ssOpMode := OpMode;
}
    sstQSOs:
      MyStationState.ssQSOTotals := Word(QSOTotals[AllBands, Both] {TotalContacts});

    sstCallsign:
      begin
        SetStatusByte;
        // BYTE-EXACT ON PURPOSE.  ssCallsign is a fixed AnsiChar array in a
        // record sent over the wire to tr4wserver, and this reproduces
        // GetWindowTextA's contract exactly: copy what fits, NUL-terminate,
        // leave the rest of the buffer alone.  Assigning a string here would
        // change a serialised field.
        callAnsi := AnsiString(EntryText(TR4WCallEdit));
        callLen := Length(callAnsi);
        if callLen > SizeOf(MyStationState.ssCallsign) - 1 then
           begin
           callLen := SizeOf(MyStationState.ssCallsign) - 1;
           end;
        if callLen > 0 then
           begin
           Move(callAnsi[1], MyStationState.ssCallsign[0], callLen);
           end;
        MyStationState.ssCallsign[callLen] := #0;
      end;

    sstOperator:
      Move(CurrentOperator, MyStationState.ssOperator, SizeOf(OperatorType));
  end;

  MyStationState.ssType := ssType;

  SendToNet(MyStationState, SizeOf(MyStationState));
end;

procedure SendStationStatus(ssType: StationStatusType);
begin
  (* nil only after finalization, when nothing is sending. *)
  if GStationStateLock = nil then
     begin
     Exit;
     end;
  GStationStateLock.Acquire;
  try
     FillAndSendStationStatus(ssType);
  finally
     GStationStateLock.Release;
  end;
end;

procedure SetStatusByte;
begin
  MyStationState.ssStatusByte :=
    STATUS_BYTE_BIT_PTT * Byte(ActiveRadioPtr.tPTTStatus) +
    STATUS_BYTE_BIT_OPMODE * Byte(OpMode) +
    STATUS_BYTE_BIT_DUPE * Byte(tCallWindowStringIsDupe) +
    STATUS_BYTE_BIT_PTT_LOCKOUT * Byte(Settings.Ptt.Lockout);
//    + STATUS_BYTE_BIT_MULT * Byte(tNewMultIndicatorPrevState)
  ;
end;

procedure SendMessageStatus;
var
  MyMessageState                        : TMessageState;
  i                                     : integer;
begin
  if not NetIsConnected then Exit;
  MyMessageState.msComputerId := Settings.Computer.Id;
  MyMessageState.msID := NET_MESSAGESTATE_ID;
  if CWMessageToNetwork <> '' then
     begin
     (* Move, not Windows.MoveMemory -- AND THE FIRST TWO ARGUMENTS SWAP.

       MoveMemory(Destination, Source, Length) is the Win32 order.
       Move(Source, Destination, Count) is Pascal's, and it is the reverse.
       A transliteration that kept the order would compile, run, and copy the
       message BACKWARDS into the wire record -- silently, on the network
       path, where the symptom is a garbled CW message at the other station
       and nothing at all locally.

       They also differ on overlap: MoveMemory handles it (it is RtlMoveMemory)
       and so does Move, so nothing is lost there. *)
     Move(CWMessageToNetwork[1], MyMessageState.msCWMessage[0],
          length(CWMessageToNetwork));
     end;

  MyMessageState.msCWMessage[length(CWMessageToNetwork)] := #0;

  i := CWBufferEnd - CWBufferStart;
  if CWBufferEnd < CWBufferStart then
     begin
     i := i + CWBufferSize;
     end;
  if i < 0 then
     begin
     i := 0;
     end;
  MyMessageState.msCWElements := i;

  SendToNet(MyMessageState, SizeOf(TMessageState));
  if MyMessageState.msCWElements < 1 then
     begin
     StopAppTimer(atNetCWStatus);
     end;
end;

type
  TConnectToTR4WServerLogState = (nclsInitial, nclsTrying, nclsConnected, nclsFailed);

const
  FConnectLogStateLabel : array[TConnectToTR4WServerLogState] of string =
    ('initial', 'trying', 'connected', 'failed');

var
  // Last logged connect-attempt outcome.  TR4W retries every ~5s while the
  // multi-op server is unreachable; without this gate the log would fill
  // with four debug lines per retry (TryConnectToNetwork enter, tCreateThread
  // create, Network thread create, ConnectThread exit) drowning out anything
  // else.  We log only on transitions: first attempt, recover, fail.
  FConnectLogState : TConnectToTR4WServerLogState = nclsInitial;

  // Issue #1041: was THIS connect attempt an announced one (first / after a
  // recovery) rather than a silent retry?  ConnectThread reads it at exit to
  // log its destruction at the same volume as its creation.  No lock needed:
  // NetThreadID gates a single connect thread at a time, so the value set when
  // the thread is created stays put for that thread's whole life.
  FConnectThreadAnnounced : boolean = False;

{ THIS STATION'S ID AS THE WIRE CARRIES IT.

  AN ORDINAL, 1..26 -- NOT THE LETTER, whatever TClientEntry.clID's AnsiChar and
  the server's comments suggest.  NET_STATIONSTATUS_ID carries the same identity
  as the LETTER and converts it back on receipt (uNet.pas:331), so the protocol
  has two encodings of one identity and they must not be confused.

  THROUGH uComputerID, not by repeating the arithmetic.  This conversion now
  happens in three places -- announcing the id, deciding whether the server's
  refusal still applies, and the server judging it -- and the shared one also
  answers #0 for anything that is not 'A'..'Z', which JudgeComputerID then
  refuses as out of range rather than aliasing onto some other station. }
function WireComputerID: AnsiChar;
begin
   Result := ComputerIDOrdinal(Settings.Computer.Id);
end;

procedure TryConnectToNetwork;
var
  announce: boolean;
begin
  (* NOT OVER A LIVE LINK.

    Connect's first act is Disconnect, so calling this while connected does not
    "reconnect" -- it silently kills a working link and builds a new one. The
    network window's timer checks NetIsConnected before calling, but the
    invariant belongs with the routine that owns it rather than with one of its
    callers, and this is the exact failure that was chased on 2026-09-06.
    (The caller is the retry timer, NetLinkTick, since 2026-10-27.) *)
  if NetIsConnected then
     begin
     Exit;
     end;

  { REFUSED, AND NOTHING HAS CHANGED SINCE.  Silent on purpose: the operator has
    already been told once, and repeating it every five seconds would be the
    same defect in a different costume. }
  if (FRefusedComputerID <> #0) and (FRefusedComputerID = WireComputerID) then
     begin
     Exit;
     end;
  FRefusedComputerID := #0;

  { THE SERVER WAS REFUSED (its protocol, or no answer to HELLO) and the
    operator has been told. The same silence as above. }
  if FServerRefusedFor = ServerKey then
     begin
     Exit;
     end;

  // Issue #1041: log the "trying" line only on a GENUINE new attempt -- the
  // first one (nclsInitial) or after we'd been connected and dropped
  // (nclsConnected).  The old condition (<> nclsTrying) re-fired here every
  // retry because after a failure the state is nclsFailed; that, paired with
  // the fail handler flipping it back to nclsFailed, made the "trying" debug
  // and the "failed" warn ping-pong every 5s instead of going silent.  While
  // we are in the silent retry phase (nclsFailed) we must NOT relabel the
  // state, so neither line repeats until something actually changes.
  announce := FConnectLogState in [nclsInitial, nclsConnected];
  if announce then
     begin
     logger.Debug('TryConnectToNetwork -> %s:%d  (will retry every 5s while server is unreachable; further attempts logged only on state change)', [ServerNameForLog, Settings.Server.Port]);
     FConnectLogState := nclsTrying;
     end;
  if not ThreadStarted(NetThreadID) then
     begin
     FConnectThreadAnnounced := announce;
     tCreateThread(ConnectThread, NetThreadID, not announce {Quiet on silent retries});
     NetLinkChanged;
     end;
end;

{ CONNECT AND SHAKE HANDS, reporting the password case the way the dialog did.

  Returns False for every failure; the caller shows TC_FAILEDTOCONNECTTO, which
  is what it did before. }
var
   (* THE SERVER NAME THAT COULD NOT BE RESOLVED, as the Error line has already
     named it, under GNetLock (the connect thread sets it, ForgetServerRefusal
     on the main thread clears it). The retry timer comes back every few
     seconds: the first failure of a name is an Error, the rest are Debug. *)
   FResolveFailedFor: string = '';

(* RESOLVE THE SERVER'S NAME through the platform (uHostResolve; Windows is
  unchanged). Runs on the CONNECT THREAD, never the main thread: the C library
  can block for seconds. False names the host in the log and leaves the link
  down, so the status line says "failed", never "connected". *)
function ResolveServerAddress(out aAddress: string): boolean;
var
   why:   string;
   first: boolean;
begin
   Result := TryResolveHost(Settings.Server.Address, aAddress, why);

   GNetLock.Acquire;
   try
      if Result then
         begin
         FResolveFailedFor := '';
         first := False;
         end
      else
         begin
         first := FResolveFailedFor <> Settings.Server.Address;
         FResolveFailedFor := Settings.Server.Address;
         end;
   finally
      GNetLock.Release;
   end;

   if not Result then
      begin
      if first then
         begin
         logger.Error('[Net] %s', [why]);
         end
      else
         begin
         logger.Debug('[Net] %s', [why]);
         end;
      end;
end;

var
   (* THE REASON THE TAILCAT TUNNEL LAST FAILED TO OPEN, as the operator has
     already been told it, under GNetLock (the connect thread sets it,
     ForgetServerRefusal on the main thread clears it). The retry timer comes
     back every few seconds: the first failure for a reason is shown and is an
     Error, the rest are Debug. *)
   FTunnelFailedFor: string = '';
   (* The "server not available" notice has been shown since the last
     deliberate connect -- startup's, or the operator's Net > Connect or
     Reconnect (ForgetServerRefusal clears it). Under GNetLock. *)
   GUnavailableNoticeShown: boolean = False;

(* THE ONE SHORT "SERVER NOT AVAILABLE" NOTICE (issue 316). The detail goes to
  the log; the screen gets one line on the main window, never a modal box, and
  only for the first failure after a deliberate connect: the startup attempt,
  or the operator's own Connect or Reconnect -- a deliberate retry that fails
  must not be silent. The retry timer's attempts after that say nothing. Any
  failure to reach the server counts (the Tailcat tunnel, a name that does not
  resolve, a refused connection); a wrong password has its own message.
  Connect thread; QuickDisplay defers an off-thread write to the main thread. *)
procedure AnnounceServerNotAvailable;
var
   showNotice: boolean;
begin
   GNetLock.Acquire;
   try
      showNotice := TakeUnavailableNotice(GUnavailableNoticeShown);
   finally
      GNetLock.Release;
   end;
   if showNotice then
      begin
      QuickDisplay(SNetServerNotAvailable);
      end;
end;

(* The tunnel's own lines, in the link's log. Any thread. *)
procedure TunnelLogLine(const aLevel: TTailcatLogLevel; const aText: string);
begin
   case aLevel of
      tllWarn:
         begin
         logger.Warn('[Net] Tailcat: %s', [aText]);
         end;
      tllInfo:
         begin
         logger.Info('[Net] Tailcat: %s', [aText]);
         end;
   else
      logger.Debug('[Net] Tailcat: %s', [aText]);
   end;
end;

(* OPEN THE TAILCAT TUNNEL AND ANSWER WHERE THE LINK CONNECTS (issue 293).
  Runs on the CONNECT THREAD: it can wait many seconds for the relays and the
  server. False has told the operator why, once for each reason, and leaves
  the link down -- never a quiet fall back to SERVER ADDRESS, which is some
  other machine when the operator asked for the tunnel. *)
function OpenServerTunnel(out aAddress: string; out aPort: word): boolean;
var
   why:   string;
   first: boolean;
begin
   aAddress := NET_TUNNEL_HOST;
   Result := NetTunnelOpen(string(Settings.Server.TailcatAddress),
                           Settings.Server.Port, aPort, why);

   GNetLock.Acquire;
   try
      if Result then
         begin
         FTunnelFailedFor := '';
         first := False;
         end
      else
         begin
         first := FTunnelFailedFor <> why;
         FTunnelFailedFor := why;
         end;
   finally
      GNetLock.Release;
   end;

   if not Result then
      begin
      if first then
         begin
         (* THE DETAIL GOES TO THE LOG; THE SCREEN GETS THE ONE SHORT LINE. *)
         logger.Warn('[Net] Tailcat: %s', [why]);
         AnnounceServerNotAvailable;
         end
      else
         begin
         logger.Debug('[Net] Tailcat: %s', [why]);
         end;
      end;
end;

function ConnectToTR4WServer: boolean;
var
   err: string;
   wrongPassword: boolean;
   serverAddress: string;
   serverPort: word;
   tunnelled: boolean;
begin
   if NetClient = nil then
      begin
      NetClient := TNetClient.Create;
      AttachNetClient(NetClient);
      end;

   (* WHERE THE SERVER IS: a local door into the Tailcat tunnel, or the name the
     operator typed. Read once, so one attempt cannot be half of each. *)
   tunnelled := Settings.Server.UseTailcat;
   if tunnelled then
      begin
      if not OpenServerTunnel(serverAddress, serverPort) then
         begin
         Result := False;
         Exit;
         end;
      end
   else
      begin
      (* A tunnel left from before the box was unticked. *)
      NetTunnelClose;
      serverPort := Settings.Server.Port;
      (* A name the platform cannot resolve is a failed attempt, and the Error
        line above has named it. Indy is handed the ADDRESS this returns; the
        log lines that follow still print the name as typed. *)
      if not ResolveServerAddress(serverAddress) then
         begin
         AnnounceServerNotAvailable;
         Result := False;
         Exit;
         end;
      end;

   Result := NetClient.Connect(serverAddress, serverPort,
                               AnsiString(Settings.Server.Password),
                               err, wrongPassword);
   if Result then
      begin
      Exit;
      end;

   (* A CONNECT THROUGH THE TUNNEL THAT FAILED TAKES THE TUNNEL WITH IT. The
     next attempt builds a new one and pings the server again, which is the
     only step that can say whether the tunnel or the server is at fault. *)
   if tunnelled then
      begin
      NetTunnelClose;
      end;

   if wrongPassword then
      begin
      showwarning(TC_CONNECTTOTR4WSERVERFAILED);
      end
   else
      begin
      logger.Debug('[Net] connect to %s:%d failed: %s',
                   [ServerNameForLog, Settings.Server.Port, err]);
      AnnounceServerNotAvailable;
      end;
end;

function ConnectThread(aParameter: Pointer): DWORD; stdcall;
label
  1, 2;
var
  i                                     : integer;
begin
  Result := 0;   (* the thread exit code -- see TF.TTR4WThreadStart *)
  DifferentContests := False;
  ShowConnectionStatus(TC_CONNECTINGTO);

  if ConnectToTR4WServer then
{
  TempSocket := GetSocket; // socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
  tr4w_saddr.sin_addr.S_addr := inet_addr(tgethostbyname(PAnsiChar(AnsiString(Settings.Server.Address))));
  tr4w_saddr.sin_port := htons(Settings.Server.Port);

  if TempSocket = INVALID_SOCKET then goto 2;
  i := tConnect(TempSocket, @tr4w_saddr);
  //I := WinSock2.WSAConnect(TempSocket, @tr4w_saddr, SizeOf(sockaddr_in), @<the password>, nil, nil, nil);
  if i = 0 then
}
     begin
     // The socket, the ten-byte password, the four-byte acknowledgement, the
     // Sleep(200) waiting for it, TCP_NODELAY and the WSAAsyncSelect that made
     // the network WINDOW the socket's event sink -- all of that is TNetClient's
     // now, and the handshake happens inside Connect because a link the server
     // has not acknowledged is not a link.
     FillChar(StatusArray, SizeOf(StatusArray), 0);
     (* A NEW LINK IS A NEW SESSION (Q110, protocol 2): nobody has announced
       anything yet, and the server has not answered. Before the HELLO goes
       out, so nothing it provokes can arrive into the old state. *)
     NetBeginLinkSession;

     (* HELLO FIRST. It carries the computer id that COMPUTERID used to (the
       server judges it the same way) and the server refuses a link whose first
       message is anything else. An id that cannot be sent whole ends the
       attempt rather than going out truncated. *)
     if not SendHello then
        begin
        NetDisconnect;
        ShowConnectionStatus(TC_FAILEDTOCONNECTTO);
        end
     else
        begin
        (* NOT HERE: the callsign status reads the entry field, an LCL control,
          and this is a worker thread (issue 150). The main thread announces
          the station; the status senders ignore a link that has dropped by
          then. Queued before the status line below, so it runs in order. *)
        if (Application <> nil) and (not Application.Terminated) then
           begin
           Application.QueueAsyncCall(GNetDrainer.AnnounceStation, 0);
           end;
        ShowConnectionStatus(TC_CONNECTEDTO);
        if FConnectLogState <> nclsConnected then
           begin
           logger.Info('Connected to TR4WServer at %s:%d', [ServerNameForLog, Settings.Server.Port]);
           FConnectLogState := nclsConnected;
           end;
        end;
     end
  else
     begin
     1:
     ShowConnectionStatus(TC_FAILEDTOCONNECTTO);
     NetDisconnect;
     if FConnectLogState <> nclsFailed then
        begin
        logger.Warn('Failed to connect to TR4WServer at %s:%d (will keep retrying silently)', [ServerNameForLog, Settings.Server.Port]);
        FConnectLogState := nclsFailed;
        end;
     end;
  2:
  (* THE OPERATOR ASKED FOR DISCONNECT WHILE THIS ATTEMPT WAS IN FLIGHT.
    NetLinkDisconnect cannot close a link whose thread is still building it, so
    it clears the wish and leaves this to notice. A link that came up anyway is
    dropped here, and the retry timer is already stopped. *)
  if (not NetLinkWanted) and NetIsConnected then
     begin
     NetDisconnect;
     ShowConnectionStatus(TC_DISCONNECTEDFROM);
     end;
  (* And the tunnel this attempt may have opened for a link nobody wants. *)
  if not NetLinkWanted then
     begin
     NetTunnelClose;
     end;
  // Issue #1041: log destruction at the same volume as creation -- debug on a
  // genuine (announced) attempt so create/destroy pair up in the log, trace
  // during the silent retry loop so it stays quiet.
  if FConnectThreadAnnounced then
     begin
     logger.Debug('[ConnectThread] Thread %u destroyed, NetThreadID cleared', [PtrUInt(GetCurrentThreadId)])
     end
  else
     begin
     logger.Trace('[ConnectThread] Thread %u exiting, NetThreadID cleared', [PtrUInt(GetCurrentThreadId)]);
     end;
  ClearThread(NetThreadID);
  (* AFTER the thread id is cleared: the state is "connecting" while it is set,
    so the change that ends an attempt must be announced once it is not. *)
  NetLinkChanged;
end;

{ ONE CELL OF THE STATION LIST.

  Was tLVSetText(h, row, col, text) against the Win32 list view's handle, with
  `h := wh[mweNetwork]` fetched at the top of DisplayClientStatus.  The list is
  a TListView on uNetworkForm now; the row and column arithmetic above is
  untouched.

  Silently does nothing when the window is closed, which is exactly what
  tLVSetText did against a zero handle. }
procedure SetClientCell(const aRow, aCol: integer; const aText: string);
begin
  if TR4WNetworkForm <> nil then
     begin
     TR4WNetworkForm.SetCell(aRow, aCol, aText);
     end;
end;

(* ONE FIELD OF ONE STATION'S ROW, chosen by the status type it came from.

  This was the body of DisplayClientStatus, which always drew the field named by
  the LAST message's own type. Drawing a whole row (a window opened mid-session)
  needs every type, so the type is a parameter and the two callers differ only in
  which they pass. *)
procedure DisplayClientField(Index: integer; aType: StationStatusType);
var
  i, i2                                 : integer;
//  p                                     : PChar;
  TempBuffer                            : array[0..31] of AnsiChar;
const
  da                                    : array[boolean] of string = ('', 'D');
begin
  i := PosInClientsList[Index] - 1;
  CurrentDisplayedRow := Index;

  if StatusArray[Index].ssComputerID = #0 then
     begin
     (* EVERY COLUMN, not the first eight: the D flag and the operator sit in
       columns 8 and 9 and a station that left kept them. *)
     for i2 := 0 to NetColumns - 1 do
        begin
        SetClientCell(i, i2, '');
        end;
     Exit;
     end;

  //LastStatus := StatusArray[Index].ssType;
  case aType of

    sstComputerNameAndID:
      begin
        SetClientCell(i, 0, string(StatusArray[Index].ssName));
        SetClientCell(i, 1, CharBufferText([StatusArray[Index].ssComputerID]));
      end;
    sstBandModeFreq:
      begin

//        p := FreqToPCharWithoutHZ(StatusArray[Index].ssFreq);
//        asm push p end;
//        I2 := StatusArray[Index].ssFreq div 1000;
//        asm push i2 end;
{
        p := ModeString[StatusArray[Index].ssCurrentMode];
        asm push p end;

        p := BandStringsArrayWithOutSpaces[StatusArray[Index].ssCurrentBand];
        asm push p end;
}
        (* CONCATENATION, not TF.Format into a buffer and a cast back out.
          Both tables are string arrays now, and this was two PChar arguments
          to a wsprintfA shim whose result was read back through
          PAnsiChar(@TempBuffer). *)
        SetClientCell(i, 2,
           BandStringsArrayWithOutSpaces[StatusArray[Index].ssCurrentBand]
           + ModeStringArray[StatusArray[Index].ssCurrentMode]);

        // D12: FreqToPChar returns native string; flows straight through tLVSetText
        // (this replaced an earlier PAnsiChar(WinAnsi(...)) LV_ITEMA hack).
        SetClientCell(i, 3, FreqToPChar{WithoutHZ}(StatusArray[Index].ssFreq));        // 4.61.7
{
        ListView_SetItemText(h, i, 2, BandStringsArray[StatusArray[Index].ssCurrentBand]);
        ListView_SetItemText(h, i, 3, ModeString[StatusArray[Index].ssCurrentMode]);
        ListView_SetItemText(h, i, 4, FreqToPCharWithoutHZ(StatusArray[Index].ssFreq));
}
      end;

    sstPTT:
      begin
        SetClientCell(i, 6 - 1, PTTStatusString[PTTStatusType((StatusArray[Index].ssStatusByte and (1 shl 0)) <> 0)]);
        (* A TListView repaints an item when its text changes; this forced
          a repaint on a Win32 handle that is always 0. *)
      end;

    sstOpMode:
      SetClientCell(i, 5 - 1, OpModeString[OpModeType((StatusArray[Index].ssStatusByte and (1 shl 1)) <> 0)]);

    sstQSOs:
      SetClientCell(i, 7 - 1, IntToStr(StatusArray[Index].ssQSOTotals));

    sstCallsign:
      begin
        SetClientCell(i, 8 - 1, string(StatusArray[Index].ssCallsign));
        SetClientCell(i, 9 - 1, da[(StatusArray[Index].ssStatusByte and (1 shl 2)) <> 0]);
      end;

    sstOperator:
      SetClientCell(i, 9, string(StatusArray[Index].ssOperator));
  end;

end;

procedure DisplayClientStatus(Index: integer);
begin
  DisplayClientField(Index, StatusArray[Index].ssType);
end;

procedure DisplayAllClients;
var
   id: integer;
   kind: StationStatusType;
begin
   for id := Low(StatusArray) to High(StatusArray) do
      begin
      (* A STATION THAT HAS A ROW. PosInClientsList is set the first time a
        station is heard and never cleared, so a row that has been blanked
        (the station left) is blanked again rather than skipped. *)
      if PosInClientsList[id] > 0 then
         begin
         for kind := Low(StationStatusType) to High(StationStatusType) do
            begin
            DisplayClientField(id, kind);
            end;
         end;
      end;
end;

function PassMissingStation: AnsiChar;
begin
   Result := GPassMissingId;
end;

function NetClientIdAtRow(aRow: integer): integer;
var
   id: integer;
begin
   Result := 0;
   for id := Low(PosInClientsList) to High(PosInClientsList) do
      begin
      if (PosInClientsList[id] > 0) and (PosInClientsList[id] - 1 = aRow) then
         begin
         Result := id;
         Exit;
         end;
      end;
end;

(* A PASS WORD'S STATION IS MISSING: remember it so the Network window paints
  its row red (a refusal must not be a silent drop, NY4I), and say so in the
  row itself when the station has one -- a station that left keeps its blanked
  row. A station never heard has no row; the notice names it. *)
procedure MarkPassStationMissing(aId: AnsiChar);
var
   id: integer;
   row: integer;
begin
   GPassMissingId := aId;
   if aId in ['A'..'Z'] then
      begin
      id := Ord(aId) - Ord('A') + 1;
      row := PosInClientsList[id] - 1;
      if row >= 0 then
         begin
         SetClientCell(row, 0, SNetStationMissing);
         SetClientCell(row, 1, string(aId));
         end;
      end;
   if TR4WNetworkForm <> nil then
      begin
      TR4WNetworkForm.lvClients.Invalidate;
      end;
end;

function PassRefusalText(aFailure: TPassFailure; aMissingId: AnsiChar;
                         const aWord: AnsiString): string;
var
   who: string;
begin
   who := string(aWord);
   if aMissingId <> #0 then
      begin
      who := string(aMissingId);
      end;
   case aFailure of
      pfNeedsName:    Result := SPassNeedsName;
      pfNotAPassBand: Result := UnicodeFormat(SPassNotABand, [string(aWord)]);
      pfBandEmpty:    Result := UnicodeFormat(SPassBandEmpty, [string(aWord)]);
      pfStationAbsent: Result := UnicodeFormat(SPassStationAbsent, [who]);
      pfStationIsUs:  Result := UnicodeFormat(SPassStationIsUs, [string(aWord)]);
      pfNoFrequency:  Result := UnicodeFormat(SPassNoFrequency, [who]);
      pfNothingPassed: Result := SPassNothingPassed;
   else
      Result := '';
   end;
end;

function ExpandNetPassWords(var aMessage: Str160): boolean;
var
   peers: TPassPeers;
   i, n: integer;
   expanded, theWord: AnsiString;
   failure: TPassFailure;
   missingId: AnsiChar;
   k: integer;
begin
   Result := True;
   if not MayHavePassWord(AnsiString(aMessage)) then
      begin
      Exit;
      end;

   SetLength(peers, High(StatusArray) - Low(StatusArray) + 1);
   n := 0;
   for i := Low(StatusArray) to High(StatusArray) do
      begin
      peers[n].Id := StatusArray[i].ssComputerID;
      peers[n].FreqHz := StatusArray[i].ssFreq;
      peers[n].Name := '';
      for k := Low(StatusArray[i].ssName) to High(StatusArray[i].ssName) do
         begin
         if StatusArray[i].ssName[k] = #0 then
            begin
            Break;
            end;
         peers[n].Name := peers[n].Name + StatusArray[i].ssName[k];
         end;
      Inc(n);
      end;

   if ExpandPassTokens(AnsiString(aMessage), peers, Settings.Computer.Id,
                       GLastPassedFreqHz, expanded, failure, missingId, theWord) then
      begin
      aMessage := ShortString(expanded);
      Exit;
      end;

   Result := False;
   logger.Warn('[Net] pass word refused (%d), station %s: the message was not sent',
               [Ord(failure), string(missingId)]);
   if missingId <> #0 then
      begin
      MarkPassStationMissing(missingId);
      end;
   QuickDisplayError(PassRefusalText(failure, missingId, theWord));
end;

(* EnableNetworkMenuItem IS GONE (2026-10-27). It greyed the WHOLE Net menu, by
  position, whenever there was no link - which would now hide the very commands
  that make one. The Net menu is always available; ApplyNetworkMenuState enables
  each row by the link's state. *)

procedure ProcessServerLogInfo(s: PLogFileInformation);
var
  Records                               : Int64;
begin
  (* THE SERVER'S LOG-COMPARE PACKET IS READ FOR ONE NUMBER AND ACTED ON FOR
     NONE (Phase 1, C6, 2026-10-27).

     HOW IT WORKED IN D7: both ends CRC32'd THE RAW BYTES OF THEIR OWN .TRW and
     compared the two numbers; a difference meant "ask the operator" or, with
     SERVER AUTO SYNCHRONIZE LOG ON CONNECT, "replace the log by the server's".
     This station keeps no .TRW (the log is SQLite), the server still does, and
     a REPLACE would destroy every QSO only this station holds. Neither half
     survives.

     WHAT REPLACED IT is not a better comparison but no comparison: the station
     fetches the server's log whenever the link comes up (NetServiceCatchUp) and
     adds the QSOs it lacks, insert only (uNetCatchUp, uGetServerLog). The fetch
     IS the comparison, and the answer is a count of missing QSOs, which no CRC
     could give.

     So this arm only notes what the server says it holds, once per link, in the
     log: that makes a catch-up that found nothing readable against a log the
     server called empty (or the reverse) something a person can see. The size
     counts the server's header record. The fields of the packet this station
     used to fill in are not read by anything and are not written. *)
  (* PROTOCOL 5: liServerLogSize IS THE SERVER'S ROW COUNT (the server's log is
     a database, with no file size or byte image). *)
  Records := s^.liServerLogSize;
  logger.Info('[Net] the server says its log holds %d row(s)', [Records]);
end;

(* THE ROW IS CREATED WHEN IT IS FIRST WRITTEN, not here.

  This inserted an item into wh[mweNetwork] -- a handle that is never assigned,
  because the station list is a TListView on uNetworkForm now. The insert has
  therefore been doing nothing, and nothing was lost by it: SetCell adds rows on
  demand, precisely because a status can arrive for a station before anything
  has drawn it. *)
procedure AddNewClient(ClientID: integer);
begin
  inc(TotalClients);
  PosInClientsList[ClientID] := TotalClients;
end;

(* THE NETWORK WINDOW'S TITLE, AS A CAPTION AND AN RTL FORMAT.

  Two Win32 habits in two lines. The window is TR4WNetworkForm now, so its
  title is a property -- writing it through tr4w_WindowsArray[].WndHandle only
  worked while that cached handle stayed valid, which is how the MAIN window's
  title came to go blank when its form was recreated.

  And TF.Format is a wsprintf shim: it took the resourcestring as a PAnsiChar,
  every argument as a PAnsiChar, and wrote into a fixed buffer. SysUtils.Format
  takes the string and an array of const, so TC_NETWORK ('Network : %s %s:%d')
  is passed as itself, the server address converts from its ShortString on
  the way in, and the port goes as an integer rather than being pushed as
  bytes. No
  buffer, no WinAnsi round trip, no pointer into a ShortString's first byte. *)
procedure ShowConnectionStatus(Operation: string);
begin
  (* THE LAST STATUS LINE IS KEPT, and the Network window is TOLD rather than
    written to. This used to set TR4WNetworkForm.Caption here, and ConnectThread
    calls this from a WORKER: an LCL control written off the main thread. The
    window follows the link through NetLinkObservers instead, asks
    NetWindowCaption for the title, and gets the right one when it opens
    mid-session as well. *)
  GNetLock.Acquire;
  try
     GLinkOperation := Operation;
  finally
     GNetLock.Release;
  end;
  NetLinkChanged;

  (* AND THE MAIN WINDOW'S NETWORK STATUS PANEL, FROM THE SAME ONE PLACE.

    THE POINT OF PUTTING IT HERE IS THAT THERE IS NOTHING TO KEEP IN STEP.  All
    four transitions -- connecting, connected, failed, disconnected -- already
    come through this routine, so the panel cannot be left holding a state the
    network window has moved on from.  The network window's CAPTION is only
    visible while that window is open, which is why the same fact is worth a
    panel: a multi-op operator works with it closed.

    Posted rather than assigned: ConnectThread runs this off the main thread.

    AND THE PANEL DOES NOT GET THE WINDOW'S TITLE.  TC_NETWORK is 'Network : %s %s:%d' and
    the %s is the server address, which has no bounded length -- the caption of
    a window the operator sized can carry that; a panel a quarter of the main
    window wide cannot.  NY4I, 2026-09-26: state it generically and let the
    operator open the network window for the particulars.

    SO THE PANEL NAMES THE SUBSYSTEM, NOT A GENERIC NOUN.  It said "server" for
    a day and NY4I reported the cost, 2026-09-27: "'Connected to host' is not
    specific enough. What host? Do you mean connected to DX Cluster? Connected
    to radio host (via IP)?"  The panels carry no labels, so a word that names
    no subsystem names nothing.

    THE NAME COMES FROM uPanelUpdate.StatusSubsystemName, WHICH THE CLUSTER
    PANEL ALSO ASKS -- one statement of the rule rather than two that can
    drift.  For this owner it answers RC_NETWORK, AND THAT IS NOT TC_NETWORK:
    TC_NETWORK is the FORMAT two statements above and cannot be concatenated;
    RC_NETWORK is the plain 'Network' the Windows menu already labels this
    window with, translated in every catalogue.  Same Operation prefix as that
    caption, so the two surfaces still cannot word the transition differently
    -- and the caption still carries the address, which is the detail view this
    panel points at. *)
  PostStatusText(stoNetwork, Operation + StatusSubsystemName(stoNetwork));
end;

function NetWindowCaption: string;
var
   operation: string;
begin
   GNetLock.Acquire;
   try
      operation := GLinkOperation;
   finally
      GNetLock.Release;
   end;

   (* NOTHING HAS BEEN REPORTED YET: no attempt has been made this session, so
     the honest title is the one for a link that is not there. *)
   if operation = '' then
      begin
      operation := TC_DISCONNECTEDFROM;
      end;

   Result := Format(TC_NETWORK,
                    [operation, ServerNameForLog, Settings.Server.Port]);
end;

(* ------------------------------------------------------- THE LINK'S OWNER *)

function NetLinkWanted: boolean;
begin
   Result := GLinkWanted;
end;

function NetLinkRefused: boolean;
begin
   Result := (FServerRefusedFor = ServerKey) or
             ((FRefusedComputerID <> #0) and (FRefusedComputerID = WireComputerID));
end;

function NetLinkState: TNetLinkState;
begin
   Result := ResolveLinkState(GLinkWanted, NetIsConnected,
                              ThreadStarted(NetThreadID), NetLinkRefused);
end;

procedure ApplyNetworkMenuState;
begin
   ApplyNetworkMenuStateFor(NetLinkState);
end;

procedure ApplyNetworkMenuStateFor(const aState: TNetLinkState);
const
   (* THE ROWS THAT SEND SOMETHING TO THE OTHER STATIONS. *)
   NEEDS_A_LIVE_LINK: array[0..4] of word = (
      menu_send_message, menu_getserverlog,
      menu_clearserverlog, menu_clear_dupesheet_in_network,
      menu_clear_multsheet_in_network);
var
   i: integer;

   procedure SetRow(const aId: word; const aEnabled: boolean);
   var
      item: TMenuItem;
   begin
      item := MenuItemById(aId);
      if item <> nil then
         begin
         item.Enabled := aEnabled;
         end;
   end;

begin
   SetRow(menu_net_connect,    LinkCommandEnabled(aState, nlcConnect));
   SetRow(menu_net_disconnect, LinkCommandEnabled(aState, nlcDisconnect));
   SetRow(menu_net_reconnect,  LinkCommandEnabled(aState, nlcReconnect));
   SetRow(menu_net_showwindow, LinkCommandEnabled(aState, nlcShowWindow));
   for i := Low(NEEDS_A_LIVE_LINK) to High(NEEDS_A_LIVE_LINK) do
      begin
      SetRow(NEEDS_A_LIVE_LINK[i], LinkNeedsLiveLink(aState));
      end;
end;

procedure NetLinkWentDown;
var
   i: integer;
begin
   NetDisconnect;
   (* NOW, ON THE MAIN THREAD: no slice may run against the next link while it
     is half made, with this link's HELLO flag and session number still up. *)
   NetCutOutbox;
   FillChar(StatusArray, SizeOf(StatusArray), 0);
   for i := 1 to 26 do
      begin
      DisplayClientStatus(i);
      end;
   ShowConnectionStatus(TC_DISCONNECTEDFROM);
end;

function NetUnconfirmedCount: Cardinal;
begin
   Result := tUSQ + tUSQE;
end;

(* Recount the owed rows, and tell the watchers when the number changed. *)
procedure RefreshUnconfirmedCount;
var
   unsent, dirty: integer;
begin
   if not LogStoreCountUnsentToServer(unsent, dirty) then
      begin
      Exit;
      end;
   if (Cardinal(unsent) = tUSQ) and (Cardinal(dirty) = tUSQE) then
      begin
      Exit;
      end;
   tUSQ := unsent;
   tUSQE := dirty;
   (* THE LOG LINE for these two numbers; the Network window shows their sum. *)
   logger.Debug('[Net] still owed to the server: %d QSO(s), %d edit(s)',
                [unsent, dirty]);
   NetLinkObservers.Notify(nil);
end;

function NetCheckConfirmStall(const aNow: QWord): boolean;
var
   silent: integer;
   givenUp: string;
   unparsed: boolean;
begin
   Result := False;
   if not NetIsConnected then
      begin
      Exit;
      end;
   SettleServerProgress;

   GNetLock.Acquire;
   try
      unparsed := GNetUnparsed;
   finally
      GNetLock.Release;
   end;
   if unparsed then
      begin
      Exit;
      end;

   if not GNetDelivery.CheckStall(aNow, NET_CONFIRM_TIMEOUT_MS, silent, givenUp) then
      begin
      Exit;
      end;
   Result := True;
   logger.Warn('[Net] no reply from the server for %d s while %d QSO message(s) ' +
               'awaited one; dropping the link so that what is unconfirmed is ' +
               'sent again', [NET_CONFIRM_TIMEOUT_MS div 1000, silent]);
   if givenUp <> '' then
      begin
      logger.Error('[Net] NEVER ANSWERED after %d dropped links (message id and ' +
                   'guid): %s. These stay owed and are still sent, but no longer ' +
                   'drop the link. Check the server log.',
                   [NET_CONFIRM_MAX_STALL_DROPS, givenUp]);
      end;
   NetLinkWentDown;
end;

procedure NetLinkTick;
begin
   (* A QSO LOGGED WHILE THE LINK IS DOWN IS POSTED NOWHERE, so only a recount
     shows it. *)
   RefreshUnconfirmedCount;

   (* A LINK THAT LOOKS UP AND ANSWERS NOTHING IS DROPPED; the next tick
     reconnects it. *)
   if GLinkWanted and NetIsConnected and (not ThreadStarted(NetThreadID)) then
      begin
      NetCheckConfirmStall(GetTickCount64);
      Exit;
      end;

   (* THE RETRY, FOR AS LONG AS A LINK IS WANTED. TryConnectToNetwork refuses on
     its own while connected, while a refusal stands, and while an attempt is
     already running, so this needs no state of its own. *)
   if GLinkWanted and (not NetIsConnected) then
      begin
      TryConnectToNetwork;
      end;
end;

procedure NetLinkConnect;
begin
   (* NO LEGAL COMPUTER ID, NO LINK. The whole protocol indexes stations by that
     letter and the server refuses a link without one, so asking would only
     produce a refusal. Say what to change instead - the route the Network
     window's old open-gate took. *)
   if not (Settings.Computer.Id in ['A'..'Z']) then
      begin
      SetCommand('COMPUTER ID');
      Exit;
      end;

   GLinkWanted := True;
   ForgetServerRefusal;
   StartAppTimer(atNetReconnect, Settings.Network.StatusUpdateInterval, @NetLinkTick);
   if not NetIsConnected then
      begin
      TryConnectToNetwork;
      end;
   NetLinkChanged;
end;

procedure NetLinkDisconnect;
begin
   GLinkWanted := False;
   StopAppTimer(atNetReconnect);

   (* A CONNECT THAT IS STILL BEING BUILT IS NOT CLOSED FROM HERE: the client is
     the connect thread's until it returns. Clearing the wish is enough, because
     the thread looks at it before it ends and drops a link nobody wants. *)
   if ThreadStarted(NetThreadID) then
      begin
      NetLinkChanged;
      Exit;
      end;

   NetLinkWentDown;
   (* THE OPERATOR LEFT THE NETWORK, so the Tailcat tunnel goes too. A link
     that merely DROPPED keeps it (NetLinkWentDown alone): the retry is a new
     stream through a tunnel that is already up. *)
   NetTunnelClose;
end;

procedure NetLinkReconnect;
begin
   if ThreadStarted(NetThreadID) then
      begin
      Exit;
      end;

   NetLinkWentDown;
   NetLinkConnect;
end;

procedure NetLinkShutdown;
begin
   GLinkWanted := False;
   StopAppTimer(atNetReconnect);
   (* A resend or restock still going stops here: the log closes next, and the
     rows are found again on the next link. *)
   NetForgetOutbox;
   if ThreadStarted(NetThreadID) then
      begin
      logger.Info('[Net] exiting while a connect is in flight; the link is left to the process end');
      Exit;
      end;

   if NetIsConnected then
      begin
      logger.Info('[Net] leaving the network');
      end;
   NetDisconnect;
   (* RECORD WHAT THE SERVER HAS ALREADY CONFIRMED, while the log is still open:
     the main thread's queued settle would never run. Whatever is unconfirmed is
     sent again next time and ignored by whoever already has it. *)
   SettleServerProgress;
   NetTunnelClose;
end;

procedure NetLinkStartup;
begin
   if ShouldConnectAtStartup(Settings.Network.AutoConnect, Settings.Computer.Id) then
      begin
      logger.Info('[Net] connecting to %s:%d at startup (NETWORK AUTO CONNECT)',
                  [ServerNameForLog, Settings.Server.Port]);
      NetLinkConnect;
      Exit;
      end;

   logger.Info('[Net] not connecting at startup (NETWORK AUTO CONNECT is %s, ' +
               'COMPUTER ID is "%s"); Connect on the Net menu does it',
               [BoolToStr(Settings.Network.AutoConnect, 'on', 'off'),
                string(Settings.Computer.Id)]);
   ApplyNetworkMenuState;
end;

procedure DisplayMessageStatus(Index: integer; Msg: TMessageState);
const
  PROGRESS_BAR_MAX_CHARS                = 25;
var
  i                                     : integer;
  ProgressBarPos                        : integer;
begin
  (* THE CW PROGRESS, AS TEXT: one '|' for every six CW elements sent, capped
    at 25. This was a 26-byte buffer filled with '|', cut short by writing a
    NUL at the position, and read back through a PAnsiChar. StringOfChar is
    that string, with no buffer and no pointer.

    NOTE FOR THE LARGER JOB (ROADMAP §5): this is not a control. It is
    characters of '|' written into a station-list CELL, so the "progress
    bar" an operator sees in the multi-op list is TEXT. That is one of the three
    unrelated things called a progress bar here, and the reason NY4I wants them
    unified on one component. *)
  ProgressBarPos := Msg.msCWElements div 6;
  if ProgressBarPos > PROGRESS_BAR_MAX_CHARS then
     begin
     ProgressBarPos := PROGRESS_BAR_MAX_CHARS;
     end;
  i := PosInClientsList[Index] - 1;
  SetClientCell(i, 10, StringOfChar('|', ProgressBarPos));
  SetClientCell(i, 11, string(Msg.msCWMessage));
end;

function ParameterFitsTheWire(const aCommand, aValue: string): boolean;
begin
   (* The bytes the assignment below would keep -- AnsiString's rendering,
     which is UTF-8 in this program, so a name outside ASCII counts two or
     three bytes a character. *)
   Result := (Length(AnsiString(aCommand)) <= 255) and
             (Length(AnsiString(aValue)) <= 255);
end;

function ParameterNotSentText(const aCommand, aValue: string): string;
begin
   Result := '';
   if ParameterFitsTheWire(aCommand, aValue) then
      begin
      Exit;
      end;
   Result := UnicodeFormat(SNetParameterTooLong,
                           [aCommand, Length(AnsiString(aValue)), 255]);
end;

procedure SendParameterToNetwork(const aCommand, aValue: string);
begin
   if not NetIsConnected then
      begin
      Exit;
      end;

   if not ParameterFitsTheWire(aCommand, aValue) then
      begin
      if logger <> nil then
         begin
         logger.Warn('[Net] "%s" is %d bytes and a parameter packet holds 255 ' +
                     '-- NOT sent; the other positions keep their value',
                     [aCommand, Length(AnsiString(aValue))]);
         end;
      (* THE OPERATOR IS NOT TOLD HERE (issue 315): uCFG.ShareWithPeers told
        them when the value was entered, link up or down. A notice here as
        well would say the same thing twice on a connected station. *)
      Exit;
      end;

   (* ZEROED, because both fields are ShortStrings inside a record that goes
     out as BYTES: a shorter value written over a longer one would otherwise
     leave the previous tail on the wire.  D7 zeroed them for the same
     reason. *)
   FillChar(ParameterToNetwork.pnCommand, SizeOf(ParameterToNetwork.pnCommand), 0);
   FillChar(ParameterToNetwork.pnValue, SizeOf(ParameterToNetwork.pnValue), 0);

   ParameterToNetwork.pnID      := NET_PARAMETER_ID;
   ParameterToNetwork.pnCommand := ShortString(AnsiString(aCommand));
   ParameterToNetwork.pnValue   := ShortString(AnsiString(aValue));

   SendToNet(ParameterToNetwork, SizeOf(ParameterToNetwork));

   if logger <> nil then
      begin
      logger.Debug('[Net] sent "%s" = "%s" to the other positions',
                   [aCommand, aValue]);
      end;
end;

procedure SendDXSpotToNet(const aSpot: TSpotRecord);
var
   packet: TNetDXSpot;
begin
   if not NetIsConnected then
      begin
      Exit;
      end;

   (* A LOCAL, built whole: there is no earlier value for a tail to survive in,
     and no global whose id someone has to remember to set. *)
   packet := Default(TNetDXSpot);
   packet.dsID := NET_NETWORKDXSPOT_ID;
   packet.dsSpot := aSpot;
   SendToNet(packet, SizeOf(packet));
end;

procedure SendIntercomToNet(const aText: string);
var
   packet: TIntercomMessage;
begin
   if (aText = '') or (not NetIsConnected) then
      begin
      Exit;
      end;

   (* imMessage is a ShortString inside a record sent as bytes: a fresh record
     leaves no tail of an earlier, longer message behind, and the assignment
     truncates at 80. *)
   packet := Default(TIntercomMessage);
   if Length(AnsiString(aText)) > SizeOf(packet.imMessage) - 1 then
      begin
      (* NEVER CUT SILENTLY, possibly in the middle of a UTF-8 character
        (issue 315): say so and send nothing. *)
      QuickDisplayError(UnicodeFormat(SNetTextTooLong,
                        [Length(AnsiString(aText)), SizeOf(packet.imMessage) - 1]));
      Exit;
      end;
   packet.imID := NET_INTERCOMMESSAGE_ID;
   packet.imSender := Settings.Computer.Id;
   packet.imMessage := ShortString(AnsiString(aText));
   SendToNet(packet, SizeOf(packet));
end;

procedure SendSpotViaNetworkToNet(const aSpotText: string);
var
   packet: TSendSpotViaNetwork;
   text: AnsiString;
   i: integer;
begin
   if (aSpotText = '') or (not NetIsConnected) then
      begin
      Exit;
      end;

   (* vnMessage is a FIXED 46-byte array: the record starts zeroed, and the copy
     stops one short of the end so the terminator survives. *)
   packet := Default(TSendSpotViaNetwork);
   packet.vnID := NET_SPOTVIANETWORK_ID;
   text := AnsiString(aSpotText);
   if Length(text) > SizeOf(packet.vnMessage) - 1 then
      begin
      (* NEVER CUT SILENTLY (issue 315): say so and send nothing. *)
      QuickDisplayError(UnicodeFormat(SNetTextTooLong,
                        [Length(text), SizeOf(packet.vnMessage) - 1]));
      Exit;
      end;
   for i := 1 to Length(text) do
      begin
      packet.vnMessage[i - 1] := text[i];
      end;
   SendToNet(packet, SizeOf(packet));
end;

function NetSendRefusalsReported: integer;
begin
   Result := GSendRefusals.Count;
end;

(* WHAT A PACKET IS CALLED IN THE LOG.  Every record of this protocol opens
  with a Word id (VC: NET_*_ID); the one exception, NET_LOGINFO_MESSAGE, is a
  DWORD whose low word is not an id and falls through to the hex form. *)
function NetPacketKind(var buf; Len: integer): string;
var
   id: Word;
begin
   Result := 'packet';
   if Len < SizeOf(Word) then
      begin
      Exit;
      end;
   id := Word(buf);
   case id of
      NET_MESSAGESTATE_ID:       Result := 'MESSAGESTATE';
      NET_LOGCOMPARE_ID:         Result := 'LOGCOMPARE';
      NET_INTERCOMMESSAGE_ID:    Result := 'INTERCOM';
      NET_NETWORKDXSPOT_ID:      Result := 'DXSPOT';
      NET_WIRE_QSO_ID:           Result := KIND_QSOINFO;
      NET_WIRE_EDIT_ID:          Result := NET_KIND_EDITEDQSO;
      NET_WIRE_OFFLINE_ID:       Result := NET_KIND_OFFLINEQSO;
      NET_THIS_QTC_WAS__SEND_ID: Result := 'QTCSENT';
      NET_TAKESERVERQSO_ID:      Result := 'TAKESERVERQSO';
      NET_TIMESYN_ID:            Result := 'TIMESYNC';
      NET_PARAMETER_ID:          Result := 'PARAMETER';
      NET_STATIONSTATUS_ID:      Result := 'STATIONSTATUS';
      NET_CLIENTSTATUS_ID:       Result := 'CLIENTSTATUS';
      NET_SPOTVIANETWORK_ID:     Result := 'SPOTVIANETWORK';
      NET_COMPUTERID_ID:         Result := 'COMPUTERID';
      NET_SERVERMESSAGE_ID:      Result := 'SERVERMESSAGE';
   else
      Result := SysUtils.Format('packet $%.4x', [id]);
   end;
end;

(* POSTS, DOES NOT WRITE.  The packet bytes are copied here, on the caller's
  thread, and a single writer thread sends them in order (uNetSendQueue). The
  result is the count POSTED -- 0 when there is no link -- so a caller that
  compared it with the record size still reads "accepted"; a write that fails
  later is reported through NetPacketLost (and a good one through
  NetPacketWritten, with aTag). *)
function SendToNet(var buf; Len: integer; aTag: Int64 = 0): integer;
var
   id: Word;
begin
   Result := 0;
   if not NetIsConnected then
      begin
      Exit;
      end;

   (* THE GUARD (2026-10-27). This is the only caller of NetClient.Send, so it is
     the one place every packet passes. A packet whose first Word is not an id
     the framing table knows, or whose length is not that message's size, is
     REFUSED: nothing is posted, the result is 0, and the first time each
     distinct (id, length) is seen on a link an Error names it.

     Why a refusal and not a pass-through: such a packet makes the server lose
     the stream and drop the connection, and the reconnect then resends and
     catches up, so one bad packet becomes a link that flaps once per send. That
     is how every DX spot, time sync and intercom line behaved from 2026-08-25
     (id 0, the right size). No caller sends a raw non-protocol buffer; the only
     one that existed, LogNet.SendMultiMessage (K1EA network text), has no live
     caller. There is deliberately no bypass. *)
   id := 0;
   if Len >= SizeOf(Word) then
      begin
      id := Word(buf);
      end;

   if not OutboundPacketIsWellFormed(id, Len) then
      begin
      if GSendRefusals.FirstSighting(id, Len) and (logger <> nil) then
         begin
         logger.Error('[Net] REFUSED to send a malformed packet: id %d ($%.4x), ' +
                      '%d bytes (that id''s record is %d bytes; 0 = not a known ' +
                      'id). Nothing was sent. A record sent with its id word ' +
                      'unassigned looks exactly like this.',
                      [id, id, Len, NetMessageSize(id)]);
         end;
      Exit;
      end;

   Result := NetClient.Send(NetPacketKind(buf, Len), buf, Len, aTag);
end;

function NetIsConnected: boolean;
begin
  Result := (NetClient <> nil) and NetClient.IsConnected;
end;

procedure NetContestChanged;
begin
   if not NetIsConnected then
      begin
      Exit;
      end;

   (* NOTHING IS REFUSED ANY MORE (protocol 2): every contest travels this
     link. The others only need to be told which one this station is on now,
     because they judge each QSO by what its sender last announced. *)
   (* WHAT IS STILL WAITING DOES NOT FOLLOW THE NEW HELLO: it was queued under
     the old contest. Owed rows stay owed, a restock is planned again. *)
   NetCutOutbox;
   SendHello;
end;

function SendHello: boolean;
var
   hello: THelloMessage;
begin
   Result := BuildHello(NET_PROTOCOL_VERSION, Ord(WireComputerID),
                        TR4W_CURRENTVERSION_NUMBER, ContestId(Contest), hello);
   if not Result then
      begin
      (* AN ID THAT DOES NOT FIT IS NOT TRUNCATED: a truncated id names another
        contest. Nothing is sent, and the link is not used. *)
      logger.Error('[Net] cannot announce contest "%s": it does not fit the ' +
                   'HELLO message (%d characters of printable ASCII at most)',
                   [ContestId(Contest), HELLO_CONTEST_CHARS]);
      Exit;
      end;

   FHelloSentTick := GetTickCount64;
   SendToNet(hello, SizeOf(hello));
   logger.Debug('[Net] sent hello: protocol %d, contest "%s", computer id %d',
                [hello.hmProtocol, ContestId(Contest), hello.hmComputerID]);
end;

function NetPeers: TNetPeers;
begin
   Result := GPeers;
end;

procedure ForgetServerRefusal;
begin
   GNetLock.Acquire;
   try
      FTunnelFailedFor := '';
      (* A DELIBERATE CONNECT: its failure is told on screen again (issue 316). *)
      GUnavailableNoticeShown := False;
   finally
      GNetLock.Release;
   end;
   FServerRefusedFor := '';
   FRefusedComputerID := #0;
   FIdRefusalFirstTick := 0;
   FIdRefusalLastTick := 0;
   GNetLock.Acquire;
   try
      FResolveFailedFor := '';   (* the operator asked again: name it again *)
   finally
      GNetLock.Release;
   end;
end;

var
   FPeerContestNotices: integer;

function PeerSenderInOurContest(const aSender: integer; const aCall, aDoor: string): boolean;
var
   peer, ours, theirs, theirsName, notice: string;
   theirHandle: TContestHandle;
   verdict: TPeerContestVerdict;
begin
   Result := False;

   if (aSender >= FIRST_COMPUTER_ID) and (aSender <= LAST_COMPUTER_ID) then
      begin
      peer := string(ComputerIDLetter(AnsiChar(aSender)));
      end
   else
      begin
      peer := '?';
      end;

   ours := ContestId(Contest);
   verdict := JudgePeerContest(GPeers, aSender, ours);

   if verdict = pcSame then
      begin
      (* A WIRE ROW CARRIES NO CONTEST (design 13.1): nothing is restamped; the
        row is stored under THIS log's contest. *)
      Result := True;
      Exit;
      end;

   if verdict = pcNoHello then
      begin
      if logger <> nil then
         begin
         logger.Error('[Net] %s from station %s REFUSED: that station has ' +
                      'not announced a contest (no HELLO from it), so there ' +
                      'is nothing to say it is on "%s" (call %s).',
                      [aDoor, peer, ours, aCall]);
         end;
      Exit;
      end;

   (* EVERY RECORD IS LOGGED, ONCE PER LINK IS SHOWN. The log line is the only
     record of which QSOs were dropped, so it is not rate-limited; the screen
     is, because a peer logging a QSO a minute would otherwise bury every other
     notice for the length of the contest. *)
   theirs := GPeers.ContestIdOf(aSender);
   if logger <> nil then
      begin
      logger.Error('[Net] %s from station %s REFUSED: it is on contest "%s" and ' +
                   'this station is on "%s" (call %s). Peers must run the same ' +
                   'contest (Q110).',
                   [aDoor, peer, theirs, ours, aCall]);
      end;

   if GPeers.FirstNotice(aSender, theirs) then
      begin
      inc(FPeerContestNotices);
      (* A contest this build does not know (a peer on a newer one) is named by
        its id, which is all there is. *)
      theirsName := theirs;
      if FindContestById(theirs, theirHandle) then
         begin
         theirsName := ContestIdentity(theirHandle).DisplayName;
         end;
      notice := SysUtils.Format(SPeerOnAnotherContest,
                          [peer, theirsName, ContestIdentity(Contest).DisplayName]);
      if Assigned(PeerContestNoticeSink) then
         begin
         PeerContestNoticeSink(notice);
         end
      else
         begin
         QuickDisplay(notice);
         end;
      end;
end;

function PeerContestNoticeCount: integer;
begin
   Result := FPeerContestNotices;
end;

procedure ForgetPeerContestNotices;
begin
   FPeerContestNotices := 0;
   GPeers.ForgetNotices;
end;

(* WHAT THE SERVER STILL HAS TO HEAR ABOUT, AND WHAT IT LACKS, POSTED. See the
  declarations for the design; this is the work.

  THE GUARDS ARE THE POINT. Posting to a link that is not up posts nothing; one
  whose server has not yet said HELLO may be a server that will close it; and a
  station refused for its computer id must not push its QSOs through a link the
  server has disowned. The resend is once per link, because the server's HELLO
  comes once and a second would otherwise send everything twice.

  KEYS ARE QUEUED, ROWS ARE READ WHEN THEY ARE POSTED (issue 381). Nothing is
  written to the log here -- a row's flags change when the server CONFIRMS it
  (SettleServerProgress). *)
function PostWireValues(aRecordType: Word; aRowId: Int64;
                        const aValues: TWireValues; aTag: Int64;
                        out aGuid: string): boolean; forward;

const
   (* HOW LONG ONE SLICE MAY HOLD THE MAIN THREAD, checked after each batch.
     The tick count moves in steps of about 16 ms on Windows, so a slice is
     nearer 30 ms than 25. *)
   NET_OUTBOX_SLICE_MS = 25;
   (* Rows read by one statement. A statement costs about 6 ms to open and a
     row about 35 us to read and build (bench_restock), so a small batch would
     spend the slice opening statements. *)
   NET_OUTBOX_BATCH = 128;
   (* THE PAUSE AFTER EACH SLICE, at least as long as the slice: on gtk2 a timer
     outranks a repaint, so a short one could starve the screen. The timer is
     re-armed when a slice ends, so the pause is measured from there. A TIMER
     and not a queued call, so keystrokes waiting are served first. *)
   NET_OUTBOX_PAUSE_MS = 30;

function NetOutboxPending: integer;
begin
   Result := GResendBox.Pending + GRestockBox.Pending;
end;

procedure NetForgetOutbox;
begin
   GResendBox.Clear;
   GRestockBox.Clear;
   StopAppTimer(atNetOutbox);
end;

(* POSTS FROM aBox UNTIL IT IS EMPTY OR THE SLICE IS USED UP. False when it
  cannot go on: the log could not be read, or a row could not be posted. *)
function PostFromOutbox(aBox: TNetOutbox; aStarted: QWord): boolean;
var
   ids: array of Int64;
   values: TWireValuesList;
   item: TNetOutboxItem;
   guidTag, n, i: integer;
   guid: string;
begin
   Result := True;
   guidTag := QsoWireColumns.IndexOfName('guid');
   while aBox.Pending > 0 do
      begin
      n := aBox.Pending;
      if n > NET_OUTBOX_BATCH then
         begin
         n := NET_OUTBOX_BATCH;
         end;
      SetLength(ids, n);
      for i := 0 to n - 1 do
         begin
         ids[i] := aBox.Item(i).RowId;
         end;

      (* READ NOW, NOT WHEN THE ROW WAS QUEUED: what goes is what is stored. *)
      if not LogStoreReadWireValuesBatch(ids, values) then
         begin
         Result := False;
         Exit;
         end;

      for i := 0 to n - 1 do
         begin
         item := aBox.Item(0);
         if (Length(values[i]) = 0) or
            ((item.Guid <> '') and (values[i][guidTag] <> item.Guid)) then
            begin
            (* The log no longer has this row under this number. *)
            logger.Warn('[Net] row %d left the log before it was sent', [item.RowId]);
            aBox.Advance(False);
            end
         else
            begin
            if not PostWireValues(item.RecordType, item.RowId, values[i],
                                  item.Tag, guid) then
               begin
               Result := False;
               Exit;
               end;
            if aBox = GResendBox then
               begin
               GResentKeys.Add(guid);
               end;
            aBox.Advance(True);
            end;
         end;

      if GetTickCount64 - aStarted >= NET_OUTBOX_SLICE_MS then
         begin
         Exit;
         end;
      end;
end;

procedure ShowNetNotice(const aNotice: string);
begin
   if Assigned(ResendNoticeSink) then
      begin
      ResendNoticeSink(aNotice);
      end
   else
      begin
      QuickDisplay(aNotice);
      end;
end;

(* The resend's last row has gone, or it cannot go on (aComplete False). *)
procedure FinishResend(aComplete: boolean);
var
   qsos, edits: integer;
begin
   qsos := GResendBox.PostedCount(NET_WIRE_QSO_ID);
   edits := GResendBox.PostedCount(NET_WIRE_EDIT_ID);
   GResendBox.Clear;

   if not aComplete then
      begin
      logger.Warn('[Net] sending what was logged while disconnected stopped ' +
                  '(the link went down, or a row could not be read or sent): ' +
                  '%d QSO(s) and %d edit(s) were posted, the rest stay unsent',
                  [qsos, edits]);
      end;

   if (qsos = 0) and (edits = 0) then
      begin
      Exit;
      end;

   logger.Info('[Net] resending what was logged while disconnected: %d QSO(s), ' +
               '%d edit(s)', [qsos, edits]);

   (* THE OTHER STATIONS ARE TOLD A BATCH ARRIVED, as the D7 resend did: the
     server relays this message and each station shows the count. *)
   if qsos > 0 then
      begin
      ServerMessage.smMessage := SM_SERVERLOG_CHANGED_MESSAGE;
      ServerMessage.smParam := qsos;
      SendToNet(ServerMessage, SizeOf(ServerMessage));
      end;

   GResentQsoCount := qsos;
   ShowNetNotice(SysUtils.Format(SNetResent, [qsos, edits]));
end;

procedure FinishRestock(aComplete: boolean);
var
   sent, notSent: integer;
begin
   sent := GRestockBox.PostedCount(NET_WIRE_OFFLINE_ID);
   notSent := GRestockBox.Pending;
   GRestockBox.Clear;

   if not aComplete then
      begin
      logger.Warn('[Net] restock stopped (the link went down, the contest changed, ' +
                  'or a row could not be read or sent) after %d QSO(s), %d not ' +
                  'sent; the rest are planned again from the server''s log on the ' +
                  'next link', [sent, notSent]);
      GRestockNothingSent := sent = 0;
      ShowNetNotice(SysUtils.Format(SNetRestockCutShort, [sent, notSent]));
      Exit;
      end;

   if sent = 0 then
      begin
      Exit;
      end;

   logger.Info('[Net] restock: %d QSO(s) the server did not have were posted ' +
               '(OFFLINE: stored, acknowledged, not relayed)', [sent]);

   (* THE WHOLE COUNT (NY4I, 2026-11-22): the QSOs logged while disconnected
     went out by the resend on this link, the rest by this push; saying only the
     push said 5 when 25 had gone. *)
   if GResentQsoCount > 0 then
      begin
      ShowNetNotice(SysUtils.Format(SNetPushedToServerTotal,
                                    [GResentQsoCount + sent, GResentQsoCount, sent]));
      end
   else
      begin
      ShowNetNotice(SysUtils.Format(SNetPushedToServer, [sent]));
      end;
end;

procedure NetCutOutbox;
begin
   if GResendBox.Pending > 0 then
      begin
      FinishResend(False);
      end;
   if GRestockBox.Pending > 0 then
      begin
      FinishRestock(False);
      end;
   StopAppTimer(atNetOutbox);
end;

procedure NetSendClearAllLogs;
begin
   (* BEFORE THE MESSAGE: it would overtake a backlog not yet posted, and those
     rows would land in the cleared server log and come back to everyone. *)
   NetForgetOutbox;
   ServerMessage.smMessage := SM_CLEARALLLOGS_MESSAGE;
   SendToNet(ServerMessage, SizeOf(ServerMessage));
end;

procedure NetServiceOutbox;
var
   started: QWord;
   usable: boolean;
begin
   started := GetTickCount64;

   (* AN OUTBOX OF AN EARLIER LINK IS DROPPED, not sent: this link plans its
     own. One whose link has gone is finished off as cut short. *)
   if (GResendBox.Pending > 0) and (GResendBox.Session <> GLinkSession) then
      begin
      GResendBox.Clear;
      end;
   if (GRestockBox.Pending > 0) and (GRestockBox.Session <> GLinkSession) then
      begin
      GRestockBox.Clear;
      end;

   usable := NetCanRestock;

   if GResendBox.Pending > 0 then
      begin
      if (not usable) or (not PostFromOutbox(GResendBox, started)) then
         begin
         FinishResend(False);
         end
      else if GResendBox.Pending = 0 then
         begin
         FinishResend(True);
         end;
      end;

   (* THE RESTOCK AFTER THE RESEND, so its notice can count both. *)
   if (GResendBox.Pending = 0) and (GRestockBox.Pending > 0) and
      (GetTickCount64 - started < NET_OUTBOX_SLICE_MS) then
      begin
      if (not usable) or (not PostFromOutbox(GRestockBox, started)) then
         begin
         FinishRestock(False);
         end
      else if GRestockBox.Pending = 0 then
         begin
         FinishRestock(True);
         end;
      end;

   (* Re-armed, not left running: the pause starts when the slice ends. *)
   StopAppTimer(atNetOutbox);
   if NetOutboxPending > 0 then
      begin
      StartAppTimer(atNetOutbox, NET_OUTBOX_PAUSE_MS, @NetServiceOutbox);
      end;
end;

function ResendOfflineWork: TResendResult;
var
   owed: TUnsentKeys;
   i: integer;
   tag: Int64;
begin
   Result.Qsos := 0;
   Result.Edits := 0;

   if GResentThisLink then
      begin
      Exit;
      end;
   if not NetIsConnected then
      begin
      Exit;
      end;
   if not FServerHelloSeen then
      begin
      Exit;
      end;
   if FRefusedComputerID <> #0 then
      begin
      Exit;
      end;
   GResentThisLink := True;

   GResendBox.Start(GLinkSession);
   if not LogStoreReadUnsentKeys(owed) then
      begin
      logger.Error('[Net] could not read the log to find the QSOs logged ' +
                   'while the link was down; nothing was resent. They stay ' +
                   'unsent and go on the next link.');
      Exit;
      end;

   for i := 0 to High(owed) do
      begin
      tag := NetQsoTag(Cardinal(owed[i].SessionId), Cardinal(owed[i].SessionSeq));
      if owed[i].NeedsQso then
         begin
         (* A QSO the server has never been given goes whole, with whatever
           edits it has had: the packet is the row as it stands when it goes. *)
         GResendBox.Add(NET_WIRE_QSO_ID, owed[i].RowId, tag, owed[i].Guid);
         Inc(Result.Qsos);
         end;
      if owed[i].NeedsEdit then
         begin
         GResendBox.Add(NET_WIRE_EDIT_ID, owed[i].RowId, tag, owed[i].Guid);
         Inc(Result.Edits);
         end;
      end;

   (* The first slice now: a short outage is resent whole before this returns. *)
   NetServiceOutbox;
end;

function NetResentQsoCount: integer;
begin
   Result := GResentQsoCount;
end;

procedure NetServiceResend;
begin
   if not GResendDue then
      begin
      Exit;
      end;
   GResendDue := False;
   ResendOfflineWork;
end;

procedure NetServiceCatchUp;
begin
   if not GCatchUpDue then
      begin
      Exit;
      end;
   GCatchUpDue := False;

   (* THE SAME GUARDS AS THE RESEND: a station refused for its computer id has
     been disowned by the server, and one whose link has already dropped has
     nothing to ask. The fetch uses its own connection, but it is the link that
     says this server is ours to trust. *)
   if (not NetIsConnected) or (not FServerHelloSeen) or (FRefusedComputerID <> #0) then
      begin
      Exit;
      end;

   StartServerCatchUp(cuOnConnect);
end;

(* WHAT THE WRITER HAS FINISHED WITH, AND WHAT THE SERVER HAS CONFIRMED, taken
  in and written down. Main thread. Flags only, in one transaction: a QSO is
  marked sent when the server says it holds it, an edit is cleared when every
  edit packet for it has been confirmed, and anything else is left exactly as it
  was -- owing. A written packet changes no flag; it starts the reply clock. *)
procedure SettleServerProgress;
var
   sent, edited: TNetMarks;
   sentKeys, editKeys: TQsoSessionKeys;
   lost, i: integer;
   written: boolean;
   id1, id2: Cardinal;
begin
   if GNetDelivery = nil then
      begin
      Exit;
      end;

   written := GNetDelivery.Unsettled > 0;
   GNetDelivery.Settle(GetTickCount64, lost);
   GNetDelivery.TakeMarks(sent, edited);

   SetLength(sentKeys, Length(sent));
   for i := 0 to High(sent) do
      begin
      NetTagIds(sent[i].Tag, id1, id2);
      sentKeys[i].SessionId := id1;
      sentKeys[i].SessionSeq := id2;
      sentKeys[i].RowId := sent[i].RowId;
      end;
   SetLength(editKeys, Length(edited));
   for i := 0 to High(edited) do
      begin
      NetTagIds(edited[i].Tag, id1, id2);
      editKeys[i].SessionId := id1;
      editKeys[i].SessionSeq := id2;
      editKeys[i].RowId := edited[i].RowId;
      end;

   if (Length(sentKeys) > 0) or (Length(editKeys) > 0) then
      begin
      if not LogStoreMarkServerProgress(sentKeys, editKeys) then
         begin
         logger.Error('[Net] could not record that the server confirmed %d QSO(s) ' +
                      'and %d edit(s); they stay unsent and go again on the next ' +
                      'link', [Length(sentKeys), Length(editKeys)]);
         end;
      end;

   if lost > 0 then
      begin
      logger.Warn('[Net] %d QSO packet(s) did not reach the server; a logged ' +
                  'QSO''s row stays unsent and goes again when the link is back, ' +
                  'and a restock is planned again from the server''s log', [lost]);
      end;

   if written or (lost > 0) or (Length(sentKeys) > 0) or (Length(editKeys) > 0) then
      begin
      RefreshUnconfirmedCount;
      end;
end;

function ReceivedGuidIsKnown(const aGuid: string; const aCall: string): boolean;
begin
   Result := False;
   if aGuid = '' then
      begin
      Exit;
      end;

   Result := LogStoreRowIdByGuid(aGuid) <> 0;
   if Result then
      begin
      Inc(GDuplicateQsos);
      logger.Info('[Net] QSO %s (guid %s) is already in the log; the copy that ' +
                  'just arrived is ignored', [aCall, aGuid]);
      end;
end;

function NetDuplicateQsosIgnored: integer;
begin
   Result := GDuplicateQsos;
end;

(* THE ONE PLACE A QSO, EDIT OR OFFLINE MESSAGE IS BUILT AND POSTED (protocol 5).

  THE ROW IS THE SOURCE. aValues are a COMMITTED row's wire values
  (ReadWireValues for one row, ReadWireValuesBatch for the outbox), made a wire
  message by BuildWireMessage: header, this station's computer id as the sender
  byte, the UTF-8 JSON with defaults omitted and the record checksum. Nothing is
  built from a ContestExchange, so the message carries the stored guid and every
  on-wire column, my_* and my_source included. The packet says nothing about
  "sent" or "dirty": those are this database's own columns and never travel.

  THE TAG is the row's local network pair (uNetResend.NetQsoTag), handed back by
  the writer when the bytes are written so the right row is marked sent or clean.
  0 = nothing to settle (the restock sends rows that are already marked sent).

  A message over the wire's limit or a refusal at SendToNet posts nothing and
  answers False (the first is logged here). aRowId is for that log line. aGuid
  is the row's guid for the caller's ledger ('' when nothing was built). True
  means POSTED, not delivered. A posted row with a tag then AWAITS the server's
  reply (the ledger). An EDIT that cannot be posted is told to the ledger too
  (PostWireValues, PostWireRow), so that no earlier edit's reply clears the
  row's dirty flag. *)
function TryPostWireValues(aRecordType: Word; aRowId: Int64;
                           const aValues: TWireValues; aTag: Int64;
                           out aGuid: string): boolean;
var
   packet: TBytes;
begin
   Result := False;
   aGuid := '';
   if not NetIsConnected then
      begin
      Exit;
      end;
   aGuid := aValues[QsoWireColumns.IndexOfName('guid')];

   try
      (* WHO PUT THIS ON THE WIRE: this station's ordinal 1..26. The receivers
        judge the row's contest by what THIS station announced; the server
        re-stamps the byte from the accepted HELLO. *)
      packet := BuildWireMessage(aRecordType, Byte(Ord(WireComputerID)),
                                 QsoWireColumns, aValues);
   except
      on E: EWireQsoError do
         begin
         logger.Error('[Net] row %d (guid %s) cannot be sent: %s', [aRowId, aGuid, E.Message]);
         Exit;
         end;
   end;

   if (not OutboundWireMessageIsWellFormed(packet)) or
      (SendToNet(packet[0], Length(packet), aTag) <> Length(packet)) then
      begin
      Exit;
      end;

   if GNetDelivery <> nil then
      begin
      GNetDelivery.Posted(aRecordType, aGuid, aTag, aRowId);
      end;
   Result := True;
end;

function PostWireValues(aRecordType: Word; aRowId: Int64;
                        const aValues: TWireValues; aTag: Int64;
                        out aGuid: string): boolean;
begin
   Result := TryPostWireValues(aRecordType, aRowId, aValues, aTag, aGuid);
   if (not Result) and (aRecordType = NET_WIRE_EDIT_ID) and (GNetDelivery <> nil) then
      begin
      GNetDelivery.EditNotPosted;
      end;
end;

(* ONE ROW, READ AND POSTED: what a QSO being logged or edited uses. *)
function PostWireRow(aRecordType: Word; aRowId: Int64; aTag: Int64;
                     out aGuid: string): boolean;
var
   values: TWireValues;
begin
   Result := False;
   aGuid := '';
   if NetIsConnected and (aRowId <> 0) then
      begin
      if LogStoreReadWireValues(aRowId, values) then
         begin
         Result := PostWireValues(aRecordType, aRowId, values, aTag, aGuid);
         Exit;
         end;
      logger.Error('[Net] row %d could not be read for the server; nothing was sent',
                   [aRowId]);
      end;
   if (aRecordType = NET_WIRE_EDIT_ID) and (GNetDelivery <> nil) then
      begin
      GNetDelivery.EditNotPosted;
      end;
end;

function SendRowToServer(RecordType: Word; aRowId: Int64; aTag: Int64): boolean;
var
   guid: string;
begin
   Result := PostWireRow(RecordType, aRowId, aTag, guid);
end;

function SendRecordToServer(RecordType: Word; const rec: ContestExchange): boolean;
var
   rowId: Int64;
begin
   Result := False;
   (* THE ROW, FROM THE RECORD'S LOCAL PAIR. A record whose pair is (0, 0) names
     no row; a row not in the log (a refused QSO) is not found, so it sends
     nothing. *)
   if not QsoHasNetworkIdentity(rec) then
      begin
      Exit;
      end;
   rowId := LogStoreRowIdBySessionIds(rec.ceQSOID1, rec.ceQSOID2);
   if rowId = 0 then
      begin
      logger.Warn('[Net] QSO %s (%d/%d) is not in the log; nothing was sent',
                  [string(rec.Callsign), rec.ceQSOID1, rec.ceQSOID2]);
      Exit;
      end;
   Result := SendRowToServer(RecordType, rowId,
                             NetQsoTag(rec.ceQSOID1, rec.ceQSOID2));
end;

function NetResentThisLink: TGuidSet;
begin
   Result := GResentKeys;
end;

function NetCanRestock: boolean;
begin
   Result := NetIsConnected and FServerHelloSeen and (FRefusedComputerID = #0);
end;

function RestockServer(aPlan: TPushPlan; out aQueued: integer): boolean;
var
   i: integer;
   waiting: TGuidSet;
begin
   Result := False;
   aQueued := 0;

   if not NetCanRestock then
      begin
      logger.Info('[Net] restock: the link is not usable now; nothing was sent');
      Exit;
      end;

   (* ROWS ALREADY WAITING STAY (issue 381). The new plan leaves out a waiting
     row that has been edited since (it is owed), and the edit is answered
     "stored" by a server that lacks the row: dropped from the box, it would be
     in neither log until a later link. The plan's other rows are appended. *)
   if (GRestockBox.Pending = 0) or (GRestockBox.Session <> GLinkSession) then
      begin
      GRestockBox.Start(GLinkSession);
      end;
   waiting := TGuidSet.Create;
   try
      for i := 0 to GRestockBox.Pending - 1 do
         begin
         waiting.Add(GRestockBox.Item(i).Guid);
         end;
      for i := 0 to aPlan.Count - 1 do
         begin
         (* AS AN OFFLINE ROW: stored by the server, acknowledged, not relayed. *)
         if not waiting.Contains(aPlan.Guid(i)) then
            begin
            GRestockBox.Add(NET_WIRE_OFFLINE_ID, aPlan.RowId(i), 0, aPlan.Guid(i));
            end;
         end;
   finally
      waiting.Free;
   end;
   aQueued := aPlan.Count;

   GRestockNothingSent := False;
   NetServiceOutbox;
   Result := not GRestockNothingSent;
   if not Result then
      begin
      aQueued := 0;
      end;
end;

procedure ShowServerMessage(ServMess: TServerMessage);
begin
//  FillChar(s, SizeOf(s), 0);
  case ServMess.smMessage of
    SM_SERVERLOG_CHANGED_MESSAGE:
      begin
        QuickDisplay(SysUtils.Format(AnsiString(LclText(TC_SERVER_LOG_CHANGED)), [ServMess.smParam]));
      end;
    SM_CLEARALLLOGS_MESSAGE: QuickDisplay(TC_ALL_LOGS_NETWORK_CLEARED);
//    SM_CLEARSERVERLOG_MESSAGE: ShowTrayTips();
  end;

end;

procedure SetComputerName;
begin
  SendStationStatus(sstComputerNameAndID);
end;

procedure SendFullStationStatus;
var
  s                                     : StationStatusType;
begin
  for s := Low(StationStatusType) to High(StationStatusType) do
     begin
     SendStationStatus(s);
     end;
end;

procedure NetAnnounceStation;
begin
   SendFullStationStatus;
   SendClientStatus;
   ServerMessage.smMessage := SM_GETSTATUS_MESSAGE;
   SendToNet(ServerMessage, SizeOf(ServerMessage));
end;

procedure SendSerialNumberChange(Status: TSerialNumberType);
begin
  if not NetIsConnected then Exit;
  if ServerSerialNumber = 0 then Exit; // no serial number lockout
  if PreviousSerialNumberType = Status then Exit;
  ServerMessage.smMessage := SM_SERIAL_NUMBER_CHANGED;
  ServerMessage.smParam := integer(Status);
  SendToNet(ServerMessage, SizeOf(ServerMessage));
  PreviousSerialNumberType := Status;
  if Status = sntReserved then
     begin
     DisplayNextQSONumber;
     end;
end;

(* THE INITIALIZATION SECTION.

  It existed and set one variable. The two objects the reader thread hands its
  bytes through were declared `= nil` and created NOWHERE -- so NetDataArrived's
  first statement, GNetLock.Acquire, faulted on the first byte of every
  connection and the multi-op link has not received one since the Indy
  conversion (found 2026-09-06, from a reader-thread access violation two
  milliseconds after each connect).

  HERE, rather than in a routine somebody has to call. They are unit-scoped
  singletons with no dependencies and no configuration; giving them a lifetime
  as long as the unit's removes the question of whether the thing that creates
  them ran, which is the question that was answered wrongly for weeks. *)
initialization
  { Cardinal, matching the declaration -- see uNet's STARTTIMEOFTHETR4W. }
  STARTTIMEOFTHETR4W := Cardinal(GetTickCount64);
//GetDiskFreeSpace(nil,STARTTIMEOFTHETR4W,STARTTIMEOFTHETR4W,STARTTIMEOFTHETR4W,STARTTIMEOFTHETR4W);

  GNetLock    := SyncObjs.TCriticalSection.Create;
  GStationStateLock := SyncObjs.TCriticalSection.Create;
  NetTunnelLog := TunnelLogLine;
  LogStoreTellPeers := SendIntercomToNet;
  GNetDrainer := TNetDrainer.Create;
  GPeers      := TNetPeers.Create;
  GSendRefusals := TNetSendRefusals.Create;
  GNetDelivery := TNetDelivery.Create;
  GResentKeys := TGuidSet.Create;
  GResendBox := TNetOutbox.Create;
  GRestockBox := TNetOutbox.Create;

finalization
  (* SAFE BY ORDER, not by a lock. Unit finalization runs after the program
    body has returned, and ExitProgram calls NetLinkShutdown (which calls
    NetDisconnect) long before that -- which stops the writer and the reader
    thread and waits for them. (Until 2026-10-27 this comment said so and no
    such call existed.) So nothing is inside
    the lock, or about to take it, when it goes. *)
  FreeAndNil(GNetDrainer);
  FreeAndNil(GPeers);
  FreeAndNil(GSendRefusals);
  FreeAndNil(GNetDelivery);
  FreeAndNil(GResentKeys);
  FreeAndNil(GResendBox);
  FreeAndNil(GRestockBox);
  FreeAndNil(GNetLock);
  FreeAndNil(GStationStateLock);

end.
{
��� ���������� �����            - SendSerialNumberChange(sntFree);
��� �������� ������ � ������ CQ - SendSerialNumberChange(sntReserved);

tr4wserver:
���� �������� sntReserved �� ������ � ���� �������� ����������������
}

