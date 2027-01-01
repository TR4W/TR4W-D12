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
unit uTelnet;
{$I tr4w.inc}
{$IMPORTEDDATA OFF}

interface

uses
  LCLType,         // IDYES, YesOrNo's answer -- FIRST, so every other unit outranks it
  Classes,         // TStringList -- the DX-cluster alert list
  Menus,           // TMenuItem -- the commands popup is an LCL menu now
  uConfigValues,   // Config -- migrated settings
  // ClipBrd (Vcl.ClipBrd) was listed here and never referenced -- there is no
  // Clipboard use anywhere in this unit.  Removed with the rest of the VCL.
  uCTYDAT,
  uGradient,
  PostUnit,
  VC,
  TF,
  utils_text,
  utils_file,
  uCallSignRoutines,
  LogK1EA,
  uCallsigns,
  LogStuff,
  //Country9,
  LogRadio,
  uSpots,
  uSpotAge,   // UTCNow
  uLogTime,   // LogNowText -- the one log timestamp (UTC, with a Z)
  uCrashLog,    // RegisterCrashContext -- see TelnetCrashContext
  uTelnetTrace,  // the in-memory ring this unit fills and dumps
  LogEdit,
  LogDupe,
  LogWind,
  //  uSpotsFilter,
  //  uDXSSpotsFilter,
  Tree,
  LogPack,
  uTR4WStrings;

//type  ClusterType = (ctDXSpider, ctARCluster);
type
  TelnetStringType = (tstTR4W, tstSend, tstReceived, tstReceivedDupe,
    tstReceivedMult, tstError, tstAlert,
    (* LAST, so no ordinal moves (issue 12): a spot whose multiplier wants a
       backup (TSpotRecord.FWorkedMult) and whose call is not a dupe. *)
    tstReceivedWorkedMult);

type
  TTBButton = packed record
    iBitmap: integer;
    idCommand: integer;
    fsState: Byte;
    fsStyle: Byte;
    bReserved: array[1..2] of Byte;
    dwData: LONGINT;
    iString: integer;
  end;
{$IFDEF AUTOSPOT}
var
  first: boolean;
{$ENDIF}
procedure SendClientStatus;
function TelnetThreadProc(Param: Pointer): DWORD; stdcall;   // Issue #23 -- DX cluster I/O thread
procedure StartTelnetConnect;                                // Issue #23 -- main-thread launcher
procedure Disconnect;
procedure TelnetConnectionError(wsaErr: integer);            // Issue #23 -- explicit code (marshaled)
function SendViaTelnetSocket(const p: AnsiString): integer;
// Is the DX cluster link up?  Exported because MainUnit asks (it used to test
// the raw `TelnetSock <> 0`); the client object itself stays private to this
// unit so nothing outside can drive the socket behind the UI's back.
function TelnetIsConnected: boolean;
procedure AddStringToTelnetConsole(p: string; c: TelnetStringType;
                                   aSpecial: boolean = False);
{ SOMETHING HAS GONE WRONG AND THE CLUSTER MIGHT EXPLAIN IT.  Writes the ring
  into tr4w.log whatever the log level is, rate-limited -- see the body. }
procedure ReportTelnetTrouble(const aReason: string);
procedure EnableTelnetToolbatButtons(b: boolean);
procedure ProcessTelnetLine(const Line: AnsiString);
(* ONE LINE OF AN SH/DX REPLY (issue 69): True when the line is one. With
  InListBox it only decodes into TempSpot (the console double-click, which
  tunes whatever the operator clicked, however old). Otherwise the spot is
  band-mapped from ITS OWN date and time unless it is already older than BAND
  MAP DECAY TIME. See uDXSpotParse.ParseSHDXLine. *)
function ProcessSHDX(const Line: AnsiString; InListBox: boolean; var Stringtype:
  TelnetStringType): boolean;
function ProcessDX(const Line: AnsiString; InListBox: boolean; var Stringtype:
  TelnetStringType): boolean;
(* THE "YOU ARE SPOTTED" NOTICE, NAMING THE SPOTTER (issue 68): where the
  station's signal was heard is what the operator wants from it. aSpotter is
  the spot's source call as the cluster gave it (a skimmer's "-#" kept); an
  empty one falls back to the old sentence, which names nobody. *)
function SpottedByAnotherStationText(const aSpotter: AnsiString): AnsiString;
procedure tCreateAndAddNewSpot(Call: CallString; Dupe: boolean; Radio:
  RadioPtr);
procedure AppendTelnetPopupMenu(const MenuText: string);
{ Rebuild the cluster drop-down after the library has been edited, KEEPING the
  operator's current choice. Called by Preferences when it saves. }
procedure TelnetRefreshClusterList;
(* FILL THE DROP-DOWN FROM A LIBRARY AND SELECT AN ENTRY, in the open form
  (issue 415).  aServers and aNames are the defined clusters, aActiveName the
  active one's name, aChosen what the box said before ('' on a first show).
  The current server is Settings.Telnet.Server.  This is the half of
  TelnetRefreshClusterList that needs no file, so a test can drive the real
  window's box. *)
procedure ShowClusterHosts(const aServers, aNames: array of string;
                           const aActiveName, aChosen: string);
procedure EmunDXCLUSTERALERTLISTTXT(var FileString: ShortString);
procedure EnumCLUSTERCOMMANDSTXT(var FileString: string);

const
  MAXITEMSINTELNETPOPUPMENU = 70;
  (* The Tags of the two actions at the foot of the Commands menu (issue 404).
    A command item's Tag is 1000 and up, so these can never be mistaken for
    one, and they are not counted against MAXITEMSINTELNETPOPUPMENU. *)
  TELNET_MENU_EDIT_COMMANDS = 900;
  TELNET_MENU_SHOW_COMMANDS = 901;
  TELNETBUTTONS = 6{$IFDEF LANG_RUS} + 1{$ENDIF};

var
  ItemsInTelnetPopupMenu: integer;
  ClientStatus: TClientStatus = (csID: NET_CLIENTSTATUS_ID);
  //  ClusterTypeDetermined            : boolean;

  //  tClusterType                          : ClusterType = ctDXSpider;

  (* TelnetServer is gone (2026-09-12) -- Settings.Telnet.Server. *)
  TempSpot: TSpotRecord;

const
  SOCK_IDLE = 0;
  SOCK_CLIENT = 3;
  DXSpotLength = 76;

var
  FirstChar: integer;
  //  NextFirstChar                         : integer;
  OldTelnetFreezeMode: boolean;
  TelnetFreezeMode: boolean;
  TelThreadID: TThreadID;
  TelThreadHandle: TThreadID;     // Issue #23 -- kept so we can join the I/O thread before teardown
  TelnetStopRequested: boolean; // Issue #23 -- set by Disconnect so a thread that is still
                                // connecting bails out after connect instead of orphaning
  // TelnetSock is GONE -- the socket now lives inside TDXClusterClient, and
  // "are we connected" is ClusterClient.IsConnected.  It was doubling as a
  // connected-flag in four places, which is exactly the two-sources-of-truth
  // shape that lets a stale handle read as a live link.
  { The submenu currently being filled, nil at the top level.  Replaces the
    TelLastPopMemu HMENU: the item that owns a submenu and the submenu itself
    are ONE object now, so they cannot disagree. }
  TelLastMenuParent: TMenuItem;

  telnet_callsign_alert_list_loaded: boolean;
  (* THE DX-CLUSTER ALERT LIST -- A LIST, NOT A WINDOW.

    This was an HWND: a LISTBOX created at 0,0,0,0 inside the Telnet window,
    invisible, existing only to hold callsigns and answer LB_FINDSTRINGEXACT.
    A hidden control used as a data structure costs a window handle, a parent
    and a message round trip per spot -- to answer a set-membership question. *)
  TelnetCallsignAlertList: TStringList = nil;
implementation
uses
   uWindowTable,   { tr4w_WindowsArray, tWindowsExist -- moved out of VC/TF } uNet,
  Forms,             // Application.QueueAsyncCall -- the event transport
  ExtCtrls,          // TTimer -- the retry and login timers, off the dialog's WM_TIMER
  uTelnetForm,       // the window itself, a designed form since 2026-08-25
  uSettingsModel,      // Settings.My.ResolvedPostalCode
  Generics.Collections, // TObjectList -- the library as the drop-down was built from it
  uRadioConfigStore,   // the cluster library -- what the drop-down now lists
  uKeyerConfigStore,   // LoadConfig fills both libraries from the one file
  uUDPBroadcastConfig, // TUDPBroadcastConfig -- LoadConfig fills it too
  uRadioConfigApply,   // RadioStoreFileName
  uTR4WConfigFile,     // LoadConfig
  uPrefsForm,          // ShowPreferencesAtPage / NAV_CLUSTER -- the Configure button
  SyncObjs,          // the queue lock, shared with the cluster reader thread
  uClusterTokens,    // the braced-token parser, a leaf so it can be tested
  uStateDistance,    // {MY_STATE_DISTANCE:200}, the states near us (issue 426)
  uClusterHostList,  // the drop-down's content and selection, a leaf likewise
  uClusterCommandsFile, // where the commands file is, and its editable copy
  uUnattendedGuard,     // no question when nobody is there to answer
  uAppPaths,         // WritableSettingsDir, DataDir -- the commands file's tiers
  uDXClusterClient,  // the socket half, extracted so it can be tested headless
  uDXSpotParse,       // the decode half, likewise -- ProcessDX keeps only APPLY
  uSpecialCalls,      // SpecialCallBase, TSpecialCallProblem
  uSpecialCallStatus, // SpotIsSpecial, ToggleSpecialCall
  uAppStrings,        // SYouAreSpottedBy -- SpottedByAnotherStationText
  uBandmap,
  uPanelUpdate,   // PostStatusText, and StatusSubsystemName -- the Cluster
                  // status panel and the name it states
  LogGrid,
  SysUtils,   // Issue #997: provides SysUtils.Format/StrPCopy for asm removal.
              // ORDER/QUALIFICATION MATTERS: SysUtils also declares SysErrorMessage,
              // which differs from TF.SysErrorMessage (SysUtils trims the trailing
              // CRLF, TF does not).  Call sites needing TF's behavior are explicitly
              // TF-qualified (see TelnetConnectionError / WinSock error display).
  MainUnit, uAppLogger;

// Issue #23 -- DX cluster I/O thread -> main-thread event protocol.  The
// cluster thread does ALL blocking network I/O (connect + recv) and never
// touches UI or shared spot/bandmap state; it hands each piece of news to the
// main thread, which does that work there.
//
// IT USED TO BE A WINDOW MESSAGE.  WM_TELNET_MSG was PostMessage'd to the
// telnet window's HWND, which made that window part of the TRANSPORT -- the
// same shape that stopped uNet's network window becoming a form until the
// socket moved to Indy.  Nothing about "a line arrived from the cluster"
// needs a window, and a handle of 0 (the window closed, or not yet created)
// silently DROPPED the news and LEAKED the heap block carrying it.
//
// Application.QueueAsyncCall instead, for the reason uPanelUpdate and uNet
// both document: TThread.Queue purges by the calling thread's id when that
// thread dies, and a cluster reader dies exactly when a disconnect needs
// reporting.
//
// ONE ORDERED QUEUE FOR ALL FIVE KINDS, not a queue for data and direct calls
// for lifecycle.  A window message queue is FIFO, and the handler relied on
// that: CLOSED must not overtake the DATA lines that preceded it, or the last
// thing the node said before hanging up is lost -- which on a login failure is
// the only line that explains why.

const
  // Auto-reconnect: WM_TIMER id on the telnet window, and the backoff bounds.
  // First retry is quick because the common case is a node bouncing; the cap
  // keeps a node that is down for hours to one attempt a minute.
  TELNET_RETRY_TIMER = 1;
  RETRY_DELAY_MIN    = 5000;    // 5 s
  RETRY_DELAY_MAX    = 60000;   // 60 s -- NY4I's cap

  // The login fallback: send the callsign anyway if no `login:` has arrived.
  // Covers nodes that prompt in prose we deliberately do not match, and nodes
  // that do not prompt at all.  4 s is comfortably past a banner on a live link
  // and short enough that a node which never prompts is not left hanging.
  TELNET_LOGIN_TIMER = 2;
  LOGIN_PROMPT_WAIT  = 4000;

type
  TClusterEventKind = (
    cekConnected,       // Code unused
    cekConnectFailed,   // Code = WSA error code (0 = none reported)
    cekData,            // Text = one complete line, terminator already stripped
    cekPending,         // Text = an UNTERMINATED line, in practice a login prompt
    cekClosed);         // Code = WSA error code (0 = graceful close)

  // THE TEXT IS AN AnsiString, not the 8 KB fixed buffer this used to carry.
  // New/Dispose managed that buffer by hand and the HANDLER owned the free, so
  // any path that did not reach the handler leaked it -- a window handle of 0
  // being exactly such a path.  It also capped a line at 8192 characters for no
  // reason the cluster protocol requires.
  TClusterEvent = record
    Kind: TClusterEventKind;
    Code: Integer;
    Text: AnsiString;
  end;

  // Cluster events arrive on the client's READER THREAD.  Every one of these
  // does nothing but append to the queue and ask the main thread to drain it:
  // the handlers touch the bandmap, the log and the UI, none of which is
  // thread-safe.
  //
  // A class because the event methods are `of object` and QueueAsyncCall needs
  // a method; it holds no state of its own.  The queue is a unit global under a
  // lock, so a drain already scheduled still finds work queued after it.
  TClusterEvents = class
    procedure Line(const L: AnsiString);
    procedure PendingText(const L: AnsiString);
    procedure Connected;
    procedure Disconnected(const Text: string; Code: Integer);
    procedure Drain(Data: PtrInt);
  end;

var
  // Declared HERE, above the window procedure, because Pascal needs the
  // declaration before the first use and the toolbar arms ask IsConnected
  // long before the event methods are implemented.
  ClusterClient: TDXClusterClient;
  ClusterEvents: TClusterEvents;

  // THE QUEUE, and the lock that is the ONLY thing shared with the reader
  // thread.  SyncObjs-QUALIFIED for the reason uNet records: a long uses
  // clause can put a RECORD named TCriticalSection in scope, and FPC then
  // reads `= nil` as a record initialiser and asks for a '('.
  GClusterLock: SyncObjs.TCriticalSection = nil;
  GClusterQueue: array of TClusterEvent;
  // Reentrancy guard.  A handler can call Disconnect, which blocks; nothing
  // in that path pumps messages today, but a nested drain would hand the
  // same event to two handlers, and that is not a failure anyone would
  // diagnose from a log.
  GClusterDraining: boolean = False;
  // Scratch for one received line, main thread only (the window procedure and
  // the list-box re-decode).  Replaces the 20 KB TelnetBuffer global in TF.pas.
  TelnetLine: AnsiString;
  // "A session was established and has not been torn down yet" -- the UI's own
  // state, NOT the socket's.  These are different facts the moment the far end
  // hangs up: the socket is gone while the toolbar still shows a live session.
  // This is what `TelnetSock <> 0` actually meant before the socket moved into
  // TDXClusterClient.  Main thread only.
  TelnetSessionActive: boolean;

  // ---- auto-reconnect ------------------------------------------------------
  // Armed when a session we did not end goes away; cancelled the moment the
  // OPERATOR ends one.  Gated on CONNECTION AT STARTUP (Config.tConnectionAtStartup):
  // an operator who does not want TR4W dialling the cluster on its own has
  // already said so with that command, and reconnecting would contradict it.
  //
  // Radios have had this for a while (TFactoryRadioBase, 1 s -> 30 s backoff);
  // the cluster is the one link that stayed down until somebody noticed the
  // window had gone quiet.  Mid-contest that tends to be twenty minutes.
  TelnetRetryArmed: boolean;
  TelnetRetryDelay: integer;   // ms, doubles per failure to RETRY_DELAY_MAX
  (* THE HOST, AS A STRING -- 2026-09-14.

    It was array[0..255] of AnsiChar, and EVERY reader had to cast its way
    back out: PAnsiChar(@PendingTelnetHost[0]) where that was remembered, and
    a bare @PendingTelnetHost[0] where it was not -- which is the defect
    below. A string has no wrong way to read it.

    Still set on the main thread before the I/O thread starts, which is what
    makes sharing it safe; that has not changed. *)
  PendingTelnetHost: string;
  PendingTelnetPort: Word;

// Forward-declared: the window procedure below arms and cancels the retry, but
// the helpers need AddStringToTelnetConsole, which is declared after it.
procedure ArmTelnetRetry; forward;
procedure CancelTelnetRetry; forward;

// The login sequence, forward-declared for the same reason: the cluster-event
// handler runs it and it needs SendViaTelnetSocket, which is declared later.
procedure ArmClusterLogin; forward;
procedure CancelClusterLogin; forward;
procedure SendClusterLogin; forward;
{ aComplete distinguishes a whole line from an unterminated prompt.  It exists
  for the LINE BUDGET only -- both kinds are still offered to the prompt tests,
  because a login or password prompt characteristically arrives WITHOUT a
  terminator and the pending path is the only way it is ever seen. }
procedure AnswerClusterLoginPrompts(const Line: AnsiString;
                                    const aComplete: boolean); forward;

var
  // Armed on connect, disarmed when the callsign goes out. See ArmClusterLogin.
  ClusterLoginArmed: boolean;
  // ---- the login sequence --------------------------------------------------
  // Main thread only: everything here runs from HandleClusterEvent.
  //
  // Armed on connect when the session's cluster has a password, and disarmed the
  // moment one is sent OR the budget below runs out.  A password is a secret
  // being matched against a live public feed, so it gets a window, not a
  // standing subscription: without one, ANY later line containing "password:"
  // -- an announcement, somebody's spot comment -- would transmit it as a
  // command, in the clear, to everyone on the node.
  ClusterPasswordArmed: boolean;
  ClusterPasswordLinesLeft: integer;
  // Held back until the login is done.  Sending it with the callsign would
  // offer it up as the answer to a password prompt.
  ClusterPendingConnectCommand: AnsiString;

const
  // Lines of grace for the prompt to arrive.  A DXSpider banner is a few dozen
  // lines and the prompt comes FIRST, so this is generous; the point is that it
  // is finite.
  CLUSTER_PASSWORD_LINE_BUDGET = 60;

// ---------------------------------------------------------------------------
//  Issue #973 - field substitution in cluster_commands.txt
//
//  Cluster command lines may embed {TOKEN} placeholders.  The Commands menu
//  shows each line with them filled in, and the line is expanded again from the
//  template when it is picked, so TIME, FREQ, CALL and BAND are live.
//  Doubled braces are literal escapes: {{ -> {  and  }} -> }.
//  Unknown tokens are left verbatim, and sent, so a typo is visible.
//  A known token with no value blocks the command (uClusterTokens).
// ---------------------------------------------------------------------------

// THE TOKEN VOCABULARY -- the half that needs the application's state.
//
// The parser itself now lives in uClusterTokens, which links without the
// socket, the spot model or this dialog procedure and is therefore under unit
// test.  What stays here is the part that could never move: knowing that
// MY_CALL means the Settings.My.Call global.
//
// Result is False for an unrecognised token so the parser can leave it
// verbatim.  A known token with no value is True with ''.  This is the single
// source of truth for the token vocabulary.
//
// THE MY_ TOKENS ARE THE STATION'S FACTS AS THIS CONTEST HAS THEM -- the
// Resolved* values, design 7.12: an operator who took the laptop to Utah and
// stated zone 3 and grid DN40 for this contest tells the cluster where he IS.
// Still NOT the contest's SENT state (FCONTEST.SentMyState): a contest rule
// that sends a blank or a grid in the state's place says nothing about where
// the station is (design 8.2m).
function TelnetClusterTokenValue(const Token: string; out Value: string): boolean;
var
   RealFreq: Real;
   FreqStr: ShortString;
begin
   Result := True;
   Value := '';

   if Token = 'MY_CALL' then
      begin
      Value := string(Settings.My.Call)
      end
   else if Token = 'MY_STATE' then
      begin
      (* As in a message: our state, never a QSO party's county (issue 561). *)
      Value := StationWordText('MY_STATE')
      end
   else if Token = 'MY_SECTION' then
      begin
      Value := Settings.My.ResolvedSection
      end
   else if Token = 'MY_NAME' then
      begin
      Value := Settings.My.ResolvedName
      end
   else if Token = 'MY_GRID' then
      begin
      Value := Settings.My.ResolvedGrid
      end
   else if IsStateDistanceToken(Token) then
      begin
      Value := StateDistanceTokenValue(Token, Settings.My.ResolvedGrid,
                                       Settings.Log.DistanceMode = DistanceMiles)
      end
   else if Token = 'MY_ZONE' then
      begin
      Value := Settings.My.ResolvedZone
      end
   else if Token = 'MY_CHECK' then
      begin
      Value := Settings.My.ResolvedCheck
      end
   else if Token = 'MY_PREC' then
      begin
      Value := Settings.My.ResolvedPrec
      end
   else if Token = 'MY_CLASS' then
      begin
      Value := Settings.My.ResolvedFdClass
      end
   else if Token = 'MY_PARK' then
      begin
      Value := Settings.My.ResolvedPark
      end
   else if Token = 'MY_POSTALCODE' then
      begin
      Value := Settings.My.ResolvedPostalCode
      end
   (* {MY_CTY} AND {MY_CONT} (issue 404) -- the station's entity prefix and
     continent, so the shipped filter lines need no operator's values typed
     into them.  A station that could not be placed has an empty prefix or the
     continent 'NONE'; both come back as '', and an empty value blocks the
     command (ComposeClusterCommand).  Sending 'spottercty=' either errors or
     filters every spot away. *)
   else if Token = 'MY_CTY' then
      begin
      ClusterCountryTokenValue(Settings.My.Country, Value);
      end
   else if Token = 'MY_CONT' then
      begin
      if MyContinent <> UnknownContinent then
         begin
         ClusterContinentTokenValue(ContinentTypeSA[MyContinent], Value);
         end;
      end
   else if Token = 'CALL' then
      begin
      Value := string(CallWindowString)
      end
   else if Token = 'DATE' then
      begin
      Value := string(GetDateString)
      end
   else if Token = 'TIME' then
      begin
      Value := GetTimeString
      end
   else if Token = 'BAND' then
      begin
      Value := string(BandStringsArrayWithOutSpaces[ActiveBand])
      end
   else if Token = 'FREQ' then
      begin
      RealFreq := Radio1.FilteredStatus.Freq / 1000.0;   { Hz -> kHz }
      Str(RealFreq: 0: 1, FreqStr);
      Value := string(FreqStr);
      end
   else
      begin
      Result := False;
      end;
end;

(* WHAT THE DIALOG PROCEDURE USED TO DO.

  TelnetWndDlgProc is GONE and so is the tracking tooltip it drove.  Everything
  below is the same work, reached the same way, with the WM_ dispatch replaced
  by the form calling back.  The button ids are deliberately unchanged so the
  arms can be read against the originals.

  The tooltip showed a command's expanded value on hover.  The Commands menu
  captions show it now (AppendTelnetPopupMenu). *)

{ THE TWO TIMERS.  Both were SetTimer against the dialog's HWND with the tick
  handled in its WM_TIMER arm, so both had to convert with it.

  TTimer, not uWinTimer: these are the form's behaviour and the LCL owns its own
  hidden timer window, so neither depends on the telnet window having a handle.
  The window GUARD is kept regardless -- see ArmTelnetRetry, which still refuses
  to arm when the window is gone, because that is the behaviour that shipped and
  changing it is a separate decision. }
var
  TelnetRetryTimer: TTimer = nil;
  ClusterLoginTimer: TTimer = nil;

type
  TTelnetTimers = class
    procedure RetryTick(Sender: TObject);
    procedure LoginTick(Sender: TObject);
  end;

var
  TelnetTimers: TTelnetTimers = nil;

procedure TTelnetTimers.RetryTick(Sender: TObject);
begin
  // One-shot: stop it first, then try.  If the attempt fails, cekConnectFailed
  // arms the next one with a longer delay, so the loop continues without this
  // handler knowing how many have gone by.
  TelnetRetryTimer.Enabled := False;
  TelnetRetryArmed := False;
  AddStringToTelnetConsole('Reconnecting...', tstTR4W);
  StartTelnetConnect;
end;

procedure TTelnetTimers.LoginTick(Sender: TObject);
begin
  // No `login:` arrived in time.  Send the callsign anyway: the node may prompt
  // in prose we deliberately do not match, or not prompt at all.
  ClusterLoginTimer.Enabled := False;
  if ClusterLoginArmed then
     begin
     logger.Info('[Telnet] No login prompt within %d ms -- sending the callsign anyway',
                 [LOGIN_PROMPT_WAIT]);
     end;
  SendClusterLogin;
end;

{ Fill the drop-down from the operator's cluster library, and put up the
  prompt when there is nothing in it.

  ENTRY FORMAT IS 'host:port  Name' -- host FIRST, then whitespace, then a
  label. That is not cosmetic: TelnetConnect parses the combo text by taking
  everything up to the first space as host:port (see the note there, and the
  control-id bug it records). Preferences shows the same cluster the other way
  round, 'Name - host:port', because nothing parses that. }
var
  (* WHAT THE DROP-DOWN WAS LAST BUILT FROM, kept so the selection can be
    decided without asking the combo, and the active cluster's NAME so that two
    defined clusters sharing an address select the one the operator made
    active. *)
  GHostEntries: TClusterHostEntries;
  GActiveClusterName: string = '';
  (* THE DEFINITIONS BEHIND THE DROP-DOWN, copied when it was built, so every
    connect -- an automatic reconnect too -- has the chosen cluster's own login
    without reading the settings file. *)
  GClusters: TObjectList<TClusterDefinition>;
  (* THE CLUSTER THIS SESSION IS WITH: a copy, set by StartTelnetConnect from
    the drop-down, so a later edit cannot change a login half way through. *)
  GSessionCluster: TClusterDefinition;
  (* THE ADDRESS KEPT IN THE COMBO ONLY BECAUSE THE LINK WAS UP TO IT after the
    library was edited (see SelectClusterHost).  '' when nothing is kept.
    Disconnect releases it: auto-reconnect dials the combo text, so a removed
    address left there would be retried for the rest of the contest. *)
  GKeptHostAddress: string = '';
  (* Lines of the commands file AppendTelnetPopupMenu refused because the menu
    was at MAXITEMSINTELNETPOPUPMENU.  Reset by every rebuild of the menu. *)
  GClusterCommandsDropped: integer = 0;
  (* The operator has been asked about the sample commands file this session
    (or told there is none).  Not saved: the next run asks again until there is
    a file. *)
  GClusterSampleOffered: boolean = False;

type
   TClusterTexts = array of string;

(* THE CLUSTER LIBRARY, AS THE FILE HOLDS IT: the servers and names in library
  order, GClusters (the logins the connect path reads) and GActiveClusterName. *)
procedure ReadClusterLibrary(out servers, names: TClusterTexts);
var
   store: TRadioConfigStore;
   keyers: TKeyerConfigStore;
   udp: TUDPBroadcastConfig;
   cluster: TClusterDefinition;
   loadErr: string;
   i: integer;
begin
   SetLength(servers, 0);
   SetLength(names, 0);
   GActiveClusterName := '';
   GClusters.Clear;
   if FileExists(RadioStoreFileName) then
      begin
      store  := TRadioConfigStore.Create;
      keyers := TKeyerConfigStore.Create;
      udp    := TUDPBroadcastConfig.Create;
      try
         if LoadConfig(RadioStoreFileName, store, keyers, loadErr, udp) then
            begin
            GActiveClusterName := store.ActiveClusterName;
            SetLength(servers, store.ClusterCount);
            SetLength(names, store.ClusterCount);
            for i := 0 to store.ClusterCount - 1 do
               begin
               servers[i] := store.Cluster(i).Server;
               names[i] := store.Cluster(i).Name;
               cluster := TClusterDefinition.Create;
               cluster.Assign(store.Cluster(i));
               GClusters.Add(cluster);
               end;
            end
         else
            begin
            logger.Warn('[Telnet] cluster library could not be read: %s', [loadErr]);
            end;
      finally
         udp.Free;
         keyers.Free;
         store.Free;
      end;
      end;
end;

(* THE ENTRIES, ADDED TO THE STAGING LIST (between TelnetBeginHostList and
  TelnetEndHostList), and the "define a cluster" prompt shown or withdrawn. *)
procedure AddDefinedClustersToHostList(const servers, names: array of string);
var
   i, defined: integer;
begin
   defined := 0;

   { THE SERVER ACTUALLY IN USE IS OFFERED WHEN NO DEFINED CLUSTER HAS ITS
     ADDRESS. An operator upgrading from a version without a library has TELNET
     SERVER in their ini and a cluster that works; taking it out of the list
     because it has no definition yet would be a regression dressed as tidiness.
     When a defined cluster DOES have that address it is already listed, with
     its name, and adding the bare address as well showed one cluster twice
     (issue 415). It does NOT count towards `defined` -- it is not a library
     entry, and if it is the only thing here the prompt still belongs on screen.
     The rule is BuildClusterHostEntries'; it is pinned by uTestClusterHostList. }
   GHostEntries := BuildClusterHostEntries(servers, names,
                                           Trim(Settings.Telnet.Server), defined);
   for i := 0 to High(GHostEntries) do
      begin
      TelnetAddHostItem(GHostEntries[i]);
      end;

   TelnetSetNoClustersHint(defined = 0);
end;

(* THE LOGIN TRAVELS WITH THE CLUSTER CHOSEN IN THE DROP-DOWN (NY4I,
  2026-12-21).  The call, password and command used to come from the ACTIVE
  cluster whatever the drop-down said, so switching logged in as the wrong
  station and could send one node's password to another.  An address with no
  definition gets the station call, no password and no command. *)
procedure ChooseSessionCluster(const aChosen: string);
var
   servers, names: array of string;
   i, chosen: integer;
begin
   SetLength(servers, GClusters.Count);
   SetLength(names, GClusters.Count);
   for i := 0 to GClusters.Count - 1 do
      begin
      servers[i] := GClusters[i].Server;
      names[i] := GClusters[i].Name;
      end;

   FreeAndNil(GSessionCluster);
   GSessionCluster := TClusterDefinition.Create;
   chosen := ClusterForEntry(servers, names, aChosen, GActiveClusterName);
   if chosen >= 0 then
      begin
      GSessionCluster.Assign(GClusters[chosen]);
      end;

   // The password itself is never logged, at any level.
   logger.Info('[Telnet] "%s" is cluster "%s": login "%s", password set: %s',
               [aChosen, GSessionCluster.Name, GSessionCluster.LoginCall,
                BoolToStr(GSessionCluster.Password <> '', True)]);
end;

(* THE ADDRESS THE LIVE SESSION WAS DIALLED WITH, '' when there is none.  Only
  fields are read (IsConnected is not a socket probe), so this is safe at any
  time on the main thread. *)
function ConnectedClusterAddress: string;
begin
   Result := '';
   if ClusterClient.IsConnected then
      begin
      Result := PendingTelnetHost + ':' + IntToStr(PendingTelnetPort);
      end;
end;

(* PUT THE RIGHT ENTRY IN THE COMBO after it has been (re)built from the
  library.  aChosen is what it said before, '' on a first show.  The decision
  is uClusterHostList.DecideClusterSelection's; this only carries it out and
  remembers an address kept on account of the live link. *)
procedure SelectClusterHost(const aChosen: string);
var
   entryIndex: integer;
begin
   GKeptHostAddress := '';
   case DecideClusterSelection(GHostEntries, aChosen, Trim(Settings.Telnet.Server),
                               GActiveClusterName, ConnectedClusterAddress,
                               entryIndex) of
      cskNothing:
         begin
         // no choice and no current server: the combo stays as it is
         end;
      cskEntry:
         begin
         TelnetSelectHostItem(GHostEntries[entryIndex]);
         end;
      cskKeepChosen:
         begin
         TelnetSelectHostItem(aChosen);
         GKeptHostAddress := ClusterEntryAddress(aChosen);
         end;
   end;
end;

{ Rebuild the drop-down after the cluster library has been edited, KEEPING THE
  OPERATOR'S CURRENT CHOICE.

  Called from Preferences when it saves. The selection is read before the
  rebuild and put back after (SelectClusterHost), so editing an unrelated
  cluster -- or adding one -- does not silently repoint the window at a
  different server.

  IF THE ENTRY THEY HAD SELECTED IS GONE the old text is kept ONLY WHILE THE
  LINK IS UP TO THAT ADDRESS, so the combo never disagrees with the live
  connection. Otherwise the current server is selected. Putting the old text
  back unconditionally (issue 415) meant a corrected address was never
  selected, and because TelnetConnect dials the combo text, the next connect
  and every auto-reconnect retried the address that had just been fixed.

  DOES NOTHING IF THE WINDOW HAS NEVER BEEN OPENED -- there is no list to
  rebuild, and TelnetFormShowHandler will build it correctly when it is. }
procedure ShowClusterHosts(const aServers, aNames: array of string;
                           const aActiveName, aChosen: string);
begin
   GActiveClusterName := aActiveName;
   TelnetBeginHostList;
   AddDefinedClustersToHostList(aServers, aNames);
   TelnetEndHostList;
   SelectClusterHost(aChosen);
end;

procedure TelnetRefreshClusterList;
var
   chosen: string;
   servers, names: TClusterTexts;
begin
   { NO 'does the window exist' TEST HERE. Every accessor below guards itself --
     TelnetHostText returns '' and the list calls no-op when there is no form --
     so a second check would only be a second place to get it wrong. }
   chosen := TelnetHostText;

   ReadClusterLibrary(servers, names);
   ShowClusterHosts(servers, names, GActiveClusterName, chosen);
end;

(* THE LINK IS DOWN: A KEPT ADDRESS HAS DONE ITS JOB.  Called from Disconnect,
  the one teardown both the operator's button and a server-initiated close
  reach, which is before ArmTelnetRetry arms the next attempt.

  Only when the combo still says the kept address.  If the operator has chosen
  or typed something since, that is their choice and it stands -- this must
  never replace a host somebody typed. *)
procedure ReleaseKeptClusterHost;
begin
   if GKeptHostAddress = '' then
      begin
      Exit;
      end;

   if SameClusterAddress(TelnetHostText, GKeptHostAddress) then
      begin
      logger.Info('[Telnet] %s is no longer a defined cluster and the link to it is down -- ' +
                  'selecting the current server', [GKeptHostAddress]);
      SelectClusterHost('');
      end;
   GKeptHostAddress := '';
end;

(* THE THREE FOLDERS THE COMMANDS FILE IS LOOKED FOR IN (issue 404); the order
  and the reasons are uClusterCommandsFile's.  The settings folder is
  WritableSettingsDir -- the one that follows --settings and is writable on
  every platform -- and the install one is DataDir, which holds the shipped
  sample, is READ-ONLY (inside the signed bundle on macOS, a read-only mount in
  an AppImage) and is never written. *)
function ClusterCommandsFileInUse(out aTier: TClusterCommandsTier): string;
begin
   Result := ResolveClusterCommandsFile(
                                        ContestFileFolder(CharBufferText(TR4W_LOG_PATH_NAME),
                                                          CLUSTER_COMMANDS_FILENAME),
                                        uAppPaths.WritableSettingsDir,
                                        uAppPaths.DataDir, aTier);
end;

(* The commands files beside the one in use, which the menu warns about. *)
function UnusedCommandsFiles: TClusterCommandsPaths;
begin
   Result := UnusedClusterCommandsFiles(
                                        ContestFileFolder(CharBufferText(TR4W_LOG_PATH_NAME),
                                                          CLUSTER_COMMANDS_FILENAME),
                                        uAppPaths.WritableSettingsDir,
                                        uAppPaths.DataDir);
end;

(* A line at the foot of the Commands menu that only tells: gray, and nothing to
  pick. '&' in a path would be an accelerator. *)
procedure AddFileNotice(const aFormat, aPath: string);
var
   item: TMenuItem;
begin
   item := TelnetMenuAddItem(nil, UnicodeStringReplace(UnicodeFormat(aFormat, [aPath]),
                                                       '&', '&&', [rfReplaceAll]));
   if item <> nil then
      begin
      item.Enabled := False;
      end;
end;

(* ONLY A SAMPLE IS SHIPPED (issue 404), so an operator with no commands file
  is asked, once a session, whether to use it.  Called from the Commands button
  BEFORE the menu is built and popped -- never from BuildClusterCommandsMenu,
  which also runs when the window is shown, at start-up.  No leaves the four
  built-in commands. *)
procedure OfferClusterCommandsSample;
var
   path, reason: string;
   tier: TClusterCommandsTier;
begin
   if GClusterSampleOffered or (ClusterCommandsFileInUse(tier) <> '') then
      begin
      Exit;
      end;
   // Set before the question, so nothing can ask it twice.
   GClusterSampleOffered := True;

   if ClusterCommandsSamplePath(uAppPaths.DataDir) = '' then
      begin
      logger.Warn('[Telnet] No %s and no %s in %s', [CLUSTER_COMMANDS_FILENAME,
                  CLUSTER_COMMANDS_SAMPLE_FILENAME, uAppPaths.DataDir]);
      AddStringToTelnetConsole(UnicodeFormat(SClusterCommandsFileMissing,
                               [CLUSTER_COMMANDS_SAMPLE_FILENAME]), tstError);
      Exit;
      end;

   // --unattended ends the run at any window that waits for an answer.
   if UnattendedGuardInstalled then
      begin
      logger.Info('[Telnet] Unattended run: the sample commands file was not offered');
      Exit;
      end;

   if YesOrNo(SClusterUseSampleQuestion) <> IDYES then
      begin
      logger.Info('[Telnet] The operator declined the sample commands file');
      Exit;
      end;

   if CopyClusterCommandsSample(uAppPaths.WritableSettingsDir, uAppPaths.DataDir,
                                path, reason) then
      begin
      logger.Info('[Telnet] Sample commands file copied to %s', [path]);
      end
   else
      begin
      logger.Warn('[Telnet] Could not copy the sample commands file %s: %s',
                  [path, reason]);
      AddStringToTelnetConsole(UnicodeFormat(SClusterCommandsFileNoCopy,
                                             [reason]), tstError);
      end;
end;

(* THE COMMANDS POPUP, rebuilt from the file as it is NOW.  It was built once,
  when the window was shown, so an edit did not appear until the window was
  closed and reopened; it is now rebuilt every time Commands is clicked.

  THE TWO ACTIONS AT THE BOTTOM ARE OUTSIDE THE 70-ITEM CAP: they are added
  after the file's lines by a different routine and are not counted in
  ItemsInTelnetPopupMenu, so a file that fills the menu cannot push them out.
  TelLastMenuParent is reset first, or a file that ends inside a '>' submenu
  would swallow them into it. *)
procedure BuildClusterCommandsMenu;
var
   path: string;
   tier: TClusterCommandsTier;
   unused: TClusterCommandsPaths;
   where: string;
   i: integer;
begin
   ItemsInTelnetPopupMenu := 0;
   TelLastMenuParent := nil;
   GClusterCommandsDropped := 0;

   TelnetMenuClear;
   AppendTelnetPopupMenu('HELP');
   AppendTelnetPopupMenu('SHOW/USERS');
   AppendTelnetPopupMenu('SHOW/WWV');
   AppendTelnetPopupMenu('SHOW/FILTER');

   path := ClusterCommandsFileInUse(tier);
   if path <> '' then
      begin
      // A qualified path, which EnumerateTextLinesInFile uses as given.
      // Whole lines: a filter cut at 255 bytes is another filter (issue 426).
      EnumerateTextLinesInFile(path, EnumCLUSTERCOMMANDSTXT, True);
      end
   else
      begin
      logger.Info('[Telnet] No %s found; the Commands menu holds only the built-in commands',
                  [CLUSTER_COMMANDS_FILENAME]);
      end;

   if GClusterCommandsDropped > 0 then
      begin
      logger.Warn('[Telnet] %s has more lines than the Commands menu can hold (%d items): ' +
                  '%d line(s) were not shown', [path, MAXITEMSINTELNETPOPUPMENU,
                                                GClusterCommandsDropped]);
      end;

   TelLastMenuParent := nil;
   TelnetMenuAddItem(nil, '-');
   TelnetMenuAddAction(SClusterEditCommandsFile, TELNET_MENU_EDIT_COMMANDS);
   TelnetMenuAddAction(SClusterShowCommandsFile, TELNET_MENU_SHOW_COMMANDS);

   (* A SECOND FILE IS EASILY EDITED BY MISTAKE, and nothing came of the edit
     (NY4I, 2026-12-31). The file in use, then the others, last in the menu. *)
   unused := UnusedCommandsFiles;
   if Length(unused) > 0 then
      begin
      TelnetMenuAddItem(nil, '-');
      AddFileNotice(SClusterCommandsFileInUse, path);
      end;
   for i := 0 to High(unused) do
      begin
      if IsInstallCommandsFile(unused[i], uAppPaths.DataDir) then
         begin
         where := SClusterCommandsAlsoInProgram;
         end
      else
         begin
         where := SClusterCommandsAlsoInSettings;
         end;
      AddFileNotice(where, unused[i]);
      end;
end;

(* EDIT / SHOW COMMANDS FILE.  Reached through TelnetFormOnMenuAction, never
  through the handler that sends an item's caption to the cluster. *)
procedure TelnetFormMenuActionHandler(const aId: integer);
var
   path, reason: string;
   tier: TClusterCommandsTier;
begin
   case aId of
      TELNET_MENU_EDIT_COMMANDS:
         begin
         // The operator's copy, made from an install-folder file or the sample
         // the first time.
         if PrepareClusterCommandsForEdit(
                                          ContestFileFolder(CharBufferText(TR4W_LOG_PATH_NAME),
                                                            CLUSTER_COMMANDS_FILENAME),
                                          uAppPaths.WritableSettingsDir,
                                          uAppPaths.DataDir, path, reason) then
            begin
            logger.Info('[Telnet] Editing %s', [path]);
            OpenInDefaultTextEditor(path);
            end
         else if path = '' then
            begin
            // No file of any kind: the sample itself is missing.
            logger.Warn('[Telnet] No %s to edit and no %s', [CLUSTER_COMMANDS_FILENAME,
                        CLUSTER_COMMANDS_SAMPLE_FILENAME]);
            AddStringToTelnetConsole(UnicodeFormat(SClusterCommandsFileMissing,
                                     [CLUSTER_COMMANDS_SAMPLE_FILENAME]), tstError);
            end
         else
            begin
            logger.Warn('[Telnet] Could not copy %s for editing: %s', [path, reason]);
            AddStringToTelnetConsole(UnicodeFormat(SClusterCommandsFileNoCopy,
                                                   [reason]), tstError);
            end;
         end;

      TELNET_MENU_SHOW_COMMANDS:
         begin
         // The file the menu is showing (revealed, never opened for editing).
         path := ClusterCommandsFileInUse(tier);
         if path = '' then
            begin
            AddStringToTelnetConsole(UnicodeFormat(SClusterCommandsFileMissing,
                                                   [CLUSTER_COMMANDS_FILENAME]), tstError);
            end
         else
            begin
            ShowPathInFileManager(path);
            end;
         end;
   end;
end;

{ WM_INITDIALOG.  A dialog was rebuilt every time it opened; a form is created
  once and reshown, so this runs on every show and must be idempotent -- which
  is why the menu and the host list are CLEARED first.  The Win32 version could
  not get this wrong because its controls did not survive a close. }
procedure TelnetFormShowHandler;
var
  i: integer;
  clusterServers, clusterNames: TClusterTexts;
begin
  telnet_callsign_alert_list_loaded := False;
  ItemsInTelnetPopupMenu := 0;
  TelLastMenuParent := nil;

  EnumerateLinesInFile('DXCLUSTER_ALERT_LIST.TXT',
    EmunDXCLUSTERALERTLISTTXT, True);

  // THE DROP-DOWN LISTS THE OPERATOR'S OWN CLUSTERS, NOT A CATALOGUE.
  //
  // It used to be the 726 lines of TRCLUSTER.DAT, which is every public node
  // that existed when the file was compiled.  Now that clusters are DEFINED --
  // name, server, login, password, post-connect command -- offering a list of
  // 726 servers TR4W knows nothing about invites the operator to pick one that
  // has no credentials attached and will not log them in.
  //
  // NO FALLBACK TO THE FILE WHEN NOTHING IS DEFINED, and that is deliberate.
  // NY4I, 2026-08-30: "the fallback would be confusing for a first time user.
  // They will never look for the settings dialog."  A first run therefore shows
  // one greyed line telling them to define a cluster, which is a signpost; 726
  // hostnames are not.
  //
  // BATCHED.  Adding hosts one at a time blocked the main thread for 1.7 s on
  // every open -- and start-up opens this window before the message loop runs,
  // so that was 1.7 s of unpainted main window.  See TelnetBeginHostList.
  ReadClusterLibrary(clusterServers, clusterNames);
  ShowClusterHosts(clusterServers, clusterNames, GActiveClusterName, '');

  BuildClusterCommandsMenu;

  TelnetSetConnected(TelnetIsConnected);
  TelnetSetFreezePressed(TelnetFreezeMode);

  // CONNECT ON OPEN, and only when nothing is connected yet -- reshowing the
  // window must not dial a second time.
  if Settings.Cluster.ConnectionAtStartup and (not TelnetIsConnected) and
     (not ThreadStarted(TelThreadID)) then
     begin
     StartTelnetConnect;
     end;

  i := 0;   // silences the unused-variable note when the block above compiles out
  if i <> 0 then
     begin
     Exit;
     end;
end;

{ The toolbar.  Same ids the Win32 WM_COMMAND carried. }
procedure TelnetFormCommandHandler(const aId: integer);
begin
  case aId of
    TELNET_CMD_CONNECT:
      begin
      StartTelnetConnect;   // Issue #23 -- launch the DX cluster I/O thread
      end;

    // Operator clicked Disconnect: cancel FIRST, so a retry armed by an earlier
    // drop cannot fire and drag the link back up against their wishes.  This is
    // the one place that must beat the timer.
    TELNET_CMD_DISCONNECT:
      begin
      CancelTelnetRetry;
      Disconnect;
      end;

    TELNET_CMD_COMMANDS:
      begin
      // Ask first, then pop the menu; rebuilt from the file as it is now, so
      // an edit (or the sample just copied) shows at once.
      OfferClusterCommandsSample;
      BuildClusterCommandsMenu;
      TelnetShowCommandMenu;
      end;

    TELNET_CMD_FREEZE:
      begin
      InvertBoolean(TelnetFreezeMode);
      TelnetSetFreezePressed(TelnetFreezeMode);
      if not TelnetFreezeMode then
         begin
         TelnetConsoleScrollToEnd;   // catch up with what arrived while frozen
         end;
      end;

    TELNET_CMD_CLEAR:
      begin
      TelnetConsoleClear;
      end;

    TELNET_CMD_SHOW50:
      begin
      SendViaTelnetSocket('SH/DX 50');   //n4af 04-11-2014
      end;

    { Straight to the page that defines clusters. Answered HERE rather than in
      the form so the cluster window keeps no dependency on the settings tree. }
    TELNET_CMD_CONFIGURE:
      begin
      if not ShowPreferencesAtPage(NAV_CLUSTER) then
         begin
         logger.Warn('[Telnet] Preferences has no DX Cluster page to open');
         end;
      end;
  end;
end;

{ The Send button, and Enter in the command box. }
procedure TelnetFormSendHandler;
var
  Text: string;
begin
  Text := Trim(TelnetCommandText);
  if Text = '' then
     begin
     Exit;
     end;

  (* The same plain cast the unit's other SendViaTelnetSocket calls use.
    Cluster commands are ASCII; re-encoding them was a no-op with a cost. *)
  SendViaTelnetSocket(AnsiString(Text));
  TelnetRememberCommand(Text);
  TelnetSetCommandText('');
end;

(* A cluster command chosen from the popup.  What is sent comes from the
  item's TEMPLATE, expanded now, never from its caption. *)
procedure TelnetFormMenuHandler(const aId: integer);
var
  Wire: AnsiString;
  Template, BlockingToken: string;
begin
  Template := TelnetMenuTemplate(aId);
  if Template = '' then
     begin
     Exit;
     end;

  if not ComposeClusterCommand(Template, TelnetClusterTokenValue,
                               Wire, BlockingToken) then
     begin
     // Send NOTHING, and tell the operator why.
     if BlockingToken = '' then
        begin
        logger.Warn('[Telnet] Not sent, %d characters (limit %d): %s',
                    [Length(Wire), CLUSTER_COMMAND_MAX_LENGTH, string(Wire)]);
        AddStringToTelnetConsole(UnicodeFormat(SClusterCommandTooLong,
                                               [Length(Wire), CLUSTER_COMMAND_MAX_LENGTH]),
                                 tstError);
        Exit;
        end;
     logger.Warn('[Telnet] Not sent, {%s} has no value: %s',
                 [BlockingToken, Template]);
     AddStringToTelnetConsole(UnicodeFormat(SClusterCommandNotSent,
                                            [BlockingToken]), tstError);
     Exit;
     end;
  SendViaTelnetSocket(Wire);
end;

{ A console line was double-clicked: if it is a spot, tune to it.  Re-decoded
  from the line itself, exactly as the LBN_DBLCLK arm did. }
procedure TelnetFormConsoleDblClickHandler(const aIndex: integer);
var
  StringType: TelnetStringType;
begin
  TelnetLine := AnsiString(TelnetConsoleLine(aIndex));
  if Copy(TelnetLine, 1, 6) = 'DX de ' then
     begin
     if ProcessDX(TelnetLine, True, StringType) then
        begin
        TuneRadioToSpot(TempSpot, RadioOne);
        end;
     end
  else if ProcessSHDX(TelnetLine, True, StringType) then
     begin
     // A line of an SH/DX reply (issue 69) tunes like a spot's own line.
     TuneRadioToSpot(TempSpot, RadioOne);
     end;
end;

(* THE CONSOLE'S RIGHT-CLICK (special calls): the row is re-decoded as the
  double click does, with the list-box flag so nothing is looked up, applied or
  alerted -- the only thing wanted is the call. A CQ or NEW marker is not a
  station and offers nothing. *)
function TelnetFormSpecialCallOfRowHandler(const aIndex: integer;
                                           out aCall: string;
                                           out aListed: boolean): boolean;
var
  StringType: TelnetStringType;
  Decoded: boolean;
begin
  aCall := '';
  aListed := False;
  TelnetLine := AnsiString(TelnetConsoleLine(aIndex));
  if Copy(TelnetLine, 1, 6) = 'DX de ' then
     begin
     Decoded := ProcessDX(TelnetLine, True, StringType);
     end
  else
     begin
     Decoded := ProcessSHDX(TelnetLine, True, StringType);
     end;
  Result := Decoded and (not SpotCallIsCQMarker(TempSpot.FCall)) and
            (not SpotCallIsNewMarker(TempSpot.FCall));
  if Result then
     begin
     aCall := SpecialCallBase(string(TempSpot.FCall));
     aListed := SpecialCallList.Contains(aCall);
     end;
end;

procedure TelnetFormSpecialCallHandler(const aIndex: integer);
var
  call: string;
  listed, nowSpecial, saved: boolean;
  problem: TSpecialCallProblem;
begin
  if not TelnetFormSpecialCallOfRowHandler(aIndex, call, listed) then
     begin
     Exit;
     end;
  problem := ToggleSpecialCall(call, nowSpecial, saved);
  if problem <> scpNone then
     begin
     AddStringToTelnetConsole(SpecialCallProblemText(problem, call), tstTR4W);
     Exit;
     end;
  if nowSpecial then
     begin
     AddStringToTelnetConsole(Format(SSpecialCallAdded, [call]), tstTR4W);
     end
  else
     begin
     AddStringToTelnetConsole(Format(SSpecialCallRemoved, [call]), tstTR4W);
     end;
  if not saved then
     begin
     AddStringToTelnetConsole(SSpecialCallNotSaved, tstTR4W);
     end;
  SpotsList.RequestRepaint;
end;

(* THE CLUSTER'S OWN STATUS PANEL ON THE MAIN WINDOW.

  A LINK IS A CONDITION, so it gets a panel rather than a notice.  This is NEW
  rather than a reclassification: the three transitions below have always
  reported into the telnet CONSOLE, which is only visible while that window is
  open -- and an operator working spots off the band map has it closed.

  THE SAME THREE CONSTANTS THE CONSOLE USES, so there is no new English to
  translate and the two surfaces cannot word it differently.

  AND IT NAMES NO HOST.  It used to append "<host>:<port>", which is a string of
  no bounded length going into a panel a quarter of the window wide -- whether
  it fitted depended on who the operator's cluster was.  NY4I, 2026-09-26: "for
  cluster and network messages you can jsut generically state host or server.
  The user wil check the specific window for mor einfo".

  SO THE SUBSYSTEM'S OWN NAME GOES WHERE THE HOST WAS -- AND THE GENERIC NOUN
  THAT STOOD HERE FOR A DAY IS THE SECOND BENCH REPORT.  "host" is bounded, and
  it identifies nothing.  NY4I, 2026-09-27: "'Connected to host' is not specific
  enough. What host? Do you mean connected to DX Cluster? Connected to radio
  host (via IP)?"  The strip has four panels, no labels, and three of them are
  usually empty, so position was the only thing naming an owner -- and only the
  radio panels named themselves ("IC7760: Auth failed"), because a radio's name
  was never the unbounded part.

  THE NAME COMES FROM uPanelUpdate.StatusSubsystemName AND NOT FROM A CONSTANT
  SPELLED OUT HERE, because uNet's network panel needs exactly the same rule
  and two spellings of one rule are free to disagree.  It answers RC_TELNET --
  'DX Cluster', what the Windows menu and this window's own title already call
  it, translated in every catalogue.  The TC_ constants are unchanged and still
  used verbatim -- they are prefixes ("Connected to "), not format strings, so
  nothing was re-typed and nothing lost a placeholder.  THE CONSOLE STILL NAMES
  THE HOST, on the line right beside this one, which is the window an operator
  opens for the detail. *)
procedure SetClusterStatus(const aOperation: string);
begin
  PostStatusText(stoCluster, aOperation + StatusSubsystemName(stoCluster));
end;

// ON THE MAIN THREAD.  One event, handled exactly as the WM_TELNET_MSG arms
// handled it -- this is a move, not a rewrite.  What changed is how it got
// here, and that the text arrived with it instead of on the heap.
procedure HandleClusterEvent(const aEvent: TClusterEvent);
begin
  case aEvent.Kind of
    cekConnected:
      begin
        if TR4W_TELNET_DEBUG then
           begin
           logger.Info('[Telnet] Connected to %s:%d', [PendingTelnetHost, PendingTelnetPort]);
           end;
        TelnetSessionActive := True;   // there is now something to tear down
        // We are back: forget any pending retry and reset the backoff, so
        // the NEXT outage starts at 5 s again rather than inheriting the
        // 60 s this one may have crept up to.
        CancelTelnetRetry;
        AddStringToTelnetConsole(Format('%s%s:%u',
           [TC_CONNECTEDTO, PendingTelnetHost, PendingTelnetPort]), tstTR4W);
        SetClusterStatus(TC_CONNECTEDTO);
        // (The TelnetBuffer clear that stood here is gone with the buffer
        // -- there is no shared receive state to reset between sessions.)
        // LOG IN.  Until 2026-08-11 this branch sent ConnectionCommand
        // INSTEAD of the callsign when one was configured -- so anybody
        // who set a connection command never logged in at all -- and
        // otherwise merely PRE-FILLED the input box with Settings.My.Call and waited
        // for the operator to press Enter.
        //
        // WAIT FOR THE PROMPT, with a timeout.  The first version of this
        // sent the callsign the instant the socket opened, on the argument
        // that TR4W had always effectively done so.  It had not: the old
        // code only PRE-FILLED the input box and the operator pressed
        // Enter after seeing the prompt.  HamAlert discarded a callsign
        // that arrived before its banner and then sat at `login:` waiting
        // (NY4I, 2026-08-12).  See ArmClusterLogin.
        ArmClusterLogin;
        SendClientStatus;
        EnableTelnetToolbatButtons(True);
        // The send box is ungreyed by TelnetSetConnected above -- one call for
        // one fact.  This used to be a separate EnableWindow against control
        // 104, which is how the toolbar and the send box got out of step.
      end;

    cekConnectFailed:
      begin
        // Issue #23 -- keep the detailed WinSock reason in the log for
        // diagnostics, but show the operator a short message naming the
        // host they tried to reach (the raw message is long and unwrapped).
        // CODE 0 MEANS NO SOCKET ERROR, so SysErrorMessage(0) renders as
        // "The operation completed successfully" -- a failure line that
        // says nothing failed, which is exactly how the already-connected
        // refusal disguised itself.  The real reason came through
        // OnDisconnected; do not overwrite it with a lie.
        if aEvent.Code = 0 then
           begin
           logger.Error('[Telnet] Could not connect to %s:%d -- no socket error reported ' +
                        '(see the preceding reason)',
             [PendingTelnetHost, PendingTelnetPort]);
           end
        else
           begin
           logger.Error('[Telnet] Could not connect to %s:%d -- WinSock %d: %s',
             [PendingTelnetHost, PendingTelnetPort, aEvent.Code,
              SysUtils.SysErrorMessage(aEvent.Code)]);
           end;

        // TEARDOWN BEFORE COSMETICS.  Disconnect used to sit after the
        // console formatting, and the whole log shows it NEVER RAN across
        // three failures -- leaving the session up and wedging every
        // later attempt.  Whatever aborted the handler did so before this
        // line; putting the state change first means a formatting problem
        // can no longer cost the teardown.
        Disconnect;

        AddStringToTelnetConsole(Format('%s%s:%u',
           [TC_FAILEDTOCONNECTTO, PendingTelnetHost, PendingTelnetPort]), tstError);
        SetClusterStatus(TC_FAILEDTOCONNECTTO);
        // Keep trying, with a longer gap each time.  A failed RETRY comes
        // back through here, which is what makes the backoff advance --
        // and a first connect that fails is retried too, so a TR4W
        // started before the network is up still ends up connected.
        ArmTelnetRetry;
      end;

    cekData:
      begin
        // Exactly ONE complete line, terminator already stripped by the
        // transport.  No shared receive buffer, no NUL bookkeeping, no
        // re-scanning for line breaks -- and no heap block to dispose of:
        // the text travelled on the event and dies with it.
        TelnetLine := aEvent.Text;
        // BEFORE the spot decoder, and unconditionally: a login prompt
        // is not a spot, and the answer must go out before anything
        // else this line might trigger.  Costs one Pos() per line and
        // only while the window is open -- it returns immediately once
        // the password has gone or the budget has run out.
        AnswerClusterLoginPrompts(TelnetLine, True);
        ProcessTelnetLine(TelnetLine);
      end;

    // AN UNTERMINATED PROMPT. Answered, but NOT decoded and NOT displayed:
    // it is an incomplete line by definition, and the complete one arrives
    // later through TELNET_DATA. Feeding it to ProcessDX would decode the
    // same text twice.
    cekPending:
      begin
        TelnetLine := aEvent.Text;
        AnswerClusterLoginPrompts(TelnetLine, False);
      end;

    cekClosed:
      begin
        // Guard on the SESSION, not on the socket.  This asks "is there a
        // session still to tear down", which is exactly what the old
        // `TelnetSock <> 0` meant -- that handle was cleared only by our
        // own Disconnect.
        //
        // Asking ClusterClient.IsConnected here was WRONG and shipped
        // broken: on a SERVER-initiated close the socket is already down
        // by the time this posted message is handled, so the guard was
        // False precisely in the case it exists to handle.  Disconnect
        // never ran, so the toolbar kept showing a live session -- Connect
        // greyed, Disconnect enabled -- and TelThreadID was never cleared,
        // which also blocked reconnecting.  (NY4I: sent `bye` to the
        // simulator, 2026-08-04.)
        //
        // THE REASON IS LOGGED FIRST, session or not: a failed connect has no
        // session, so the line below that explains it ("could not resolve ...")
        // used to be discarded and the log read "no socket error reported".
        if aEvent.Text <> '' then
           begin
           logger.Warn('[Telnet] Link reported: %s', [string(aEvent.Text)]);
           end;
        if TelnetSessionActive then
           begin
           if aEvent.Code <> 0 then
              begin
              TelnetConnectionError(aEvent.Code);
              end;
           Disconnect;
           SetClusterStatus(TC_DISCONNECTEDFROM);
           // We did not ask for this -- the node hung up or the link
           // died -- so start trying to get it back.  Disconnect has
           // already restored the toolbar, so the operator can still
           // take over at any point and CancelTelnetRetry will stop us.
           ArmTelnetRetry;
           end;
      end;
  end;
end;

// ON THE MAIN THREAD, from the LCL's async queue.  Takes ONE event at a time
// and releases the lock before handling it: a handler calls Disconnect, which
// joins the reader thread, and holding the lock across that would deadlock
// against a reader trying to report its own exit.
procedure TClusterEvents.Drain(Data: PtrInt);
var
  ev: TClusterEvent;
  n: integer;
begin
  if GClusterDraining then
     begin
     Exit;
     end;

  GClusterDraining := True;
  try
    while True do
       begin
       GClusterLock.Acquire;
       try
         n := Length(GClusterQueue);
         if n = 0 then
            begin
            Exit;
            end;
         // `ev` takes its OWN counted reference to the Text, and Delete
         // finalises slot 0 and shifts the rest with the compiler's managed-
         // type handling.  This was a raw Move + FillChar, which overwrote
         // slot 0's string pointer without releasing it: every dequeued
         // event leaked its Text, all contest long (heaptrc: one unfreed
         // block per event).  Never shift an array of records holding a
         // string with Move.
         ev := GClusterQueue[0];
         Delete(GClusterQueue, 0, 1);
       finally
         GClusterLock.Release;
       end;

       HandleClusterEvent(ev);
       end;
  finally
    GClusterDraining := False;
  end;
end;

// ON THE READER THREAD (and, for the connect failure, on the connect thread).
// Appends one event and asks the main thread to drain.  Everything the handler
// needs travels IN the event; nothing here reads UI or contest state.
procedure QueueClusterEvent(aKind: TClusterEventKind; aCode: Integer;
                            const aText: AnsiString);
var
  n: integer;
begin
  GClusterLock.Acquire;
  try
    n := Length(GClusterQueue);
    SetLength(GClusterQueue, n + 1);
    GClusterQueue[n].Kind := aKind;
    GClusterQueue[n].Code := aCode;
    GClusterQueue[n].Text := aText;
  finally
    GClusterLock.Release;
  end;

  // Queue first, THEN schedule.  A drain already running picks up what we just
  // added; one that is not gets scheduled here.  The reverse order can leave an
  // event sitting with no drain pending.
  if (Application = nil) or Application.Terminated then
     begin
     Exit;
     end;
  Application.QueueAsyncCall(ClusterEvents.Drain, 0);
end;

procedure TClusterEvents.Line(const L: AnsiString);
begin
  if TR4W_TELNET_DEBUG then
     begin
     logger.Info('[Telnet RX %d] %s', [Length(L), string(L)]);
     end;
  QueueClusterEvent(cekData, 0, L);
end;

// Same marshalling as Line, and for the same reason -- this fires on the reader
// thread and the handler answers prompts and touches UI state.
procedure TClusterEvents.PendingText(const L: AnsiString);
begin
  if TR4W_TELNET_DEBUG then
     begin
     logger.Info('[Telnet RX pending %d] %s', [Length(L), string(L)]);
     end;
  QueueClusterEvent(cekPending, 0, L);
end;

procedure TClusterEvents.Connected;
begin
  QueueClusterEvent(cekConnected, 0, '');
end;

procedure TClusterEvents.Disconnected(const Text: string; Code: Integer);
begin
  // Connect failure and mid-session close are the same message to the user; the
  // handler distinguishes them, as before, by which KIND it receives.
  (* THE REASON TRAVELS WITH THE EVENT (issue 415, related item).  It was dropped
    here -- '' was queued -- so a name that would not resolve reached the log as
    "no socket error reported (see the preceding reason)" with no reason
    anywhere before it: the resolver's error carries code 0, and the text was
    the only place it lived. *)
  QueueClusterEvent(cekClosed, Code, AnsiString(Text));
end;

// Runs on its own thread purely because Connect BLOCKS (10 s timeout) and must
// not freeze the UI.  Once connected, the client's own reader thread takes over
// and this one exits -- there is no recv loop here any more.
function TelnetThreadProc(Param: Pointer): DWORD; stdcall;
begin
  Result := 0;

  if TR4W_TELNET_DEBUG then
     begin
     logger.Info('[Telnet] Connecting to %s:%d', [PendingTelnetHost, PendingTelnetPort]);
     end;

  if not ClusterClient.Connect(PendingTelnetHost,
                               PendingTelnetPort) then
     begin
     // Reason already reported through OnDisconnected; say the ATTEMPT failed
     // so the console prints "failed to connect" rather than "closed".
     QueueClusterEvent(cekConnectFailed, 0, '');
     Exit;
     end;

  // Issue #23 -- Disconnect/window-close while we were blocked in connect: drop
  // the link we just made instead of leaving it orphaned.
  if TelnetStopRequested then
     begin
     ClusterClient.Disconnect;
     end;
end;

// Runs on the MAIN thread (Connect button).  Reads host:port from the dialog
// (UI access stays on the UI thread), then spawns the I/O thread.
procedure StartTelnetConnect;
var
  Host: string;
  Port: integer;
begin
  if ThreadStarted(TelThreadID) then
     begin
     Exit;   // already connecting / connected
     end;

  // A LIVE SESSION IS TORN DOWN FIRST.  Connecting while already connected used
  // to reach TDXClusterClient.Connect, which refused with a bare False; the
  // operator saw "Could not connect -- WinSock 0", the old session was left up,
  // and because IsConnected stayed true EVERY later attempt failed the same way
  // until TR4W was restarted (NY4I, 2026-08-12, three failures in the log).
  //
  // Asking to connect is unambiguous about intent -- especially now that the
  // active cluster can change in Preferences -- so switch, rather than refuse.
  if ClusterClient.IsConnected then
     begin
     logger.Info('[Telnet] Connect requested while connected -- dropping the current session first');
     Disconnect;
     end;

  PendingTelnetPort := 23;

  { HOST[:PORT] FOLLOWED BY AN OPTIONAL DESCRIPTION, which is the TRCLUSTER.DAT
    line format -- "dxc.example.com:7300  Some Node".

    Was GetDlgItemTextA(hwnd, 102, ...) plus a backwards scan for ':' and ' '.
    THE CONTROL ID IS WHAT MADE THIS DANGEROUS: 102 stopped existing when the
    window became a form, and nothing failed to compile -- it simply read an
    empty string and TR4W dialled ":23" forever, retrying on the backoff with a
    perfectly healthy-looking log.  A number is not a name and the compiler
    cannot check it. }
  (* THE SAME ROUTINE THE DROP-DOWN USES to tell whether two entries are one
    server (issue 415): the address is taken out of an entry in one place. *)
  if SplitClusterAddress(TelnetHostText, Host, Port) then
     begin
     PendingTelnetPort := Port;
     end
  else
     begin
     Host := '';
     end;

  if Host = '' then
     begin
     { REPORTED, not dialled.  The empty-host case used to be indistinguishable
       from a node being down. }
     AddStringToTelnetConsole('No cluster host selected -- choose one from the list.', tstError);
     logger.Error('[Telnet] Connect requested with no host selected');
     Exit;
     end;

  (* Plain assignment. This was StrLCopy into a 256-byte buffer through a
    PAnsiChar cast of a temporary AnsiString -- three conversions to store a
    host name the caller already had as a string. *)
  PendingTelnetHost := Host;
  ChooseSessionCluster(TelnetHostText);

  // Issue #23 -- immediate visual feedback so connect is not a black box:
  // show the attempt in the window and switch the toolbar to the connected
  // state (grays Connect, enables Disconnect) the instant the user clicks.
  (* A RAW POINTER WHERE %s WANTS A STRING, AND FPC BLAMES THE WRONG THING.

    This line read

        Format(AnsiString('%s%s:%u'),
               [PAnsiChar(LclText(TC_CONNECTINGTO)),
                @PendingTelnetHost[0],
                PendingTelnetPort])

    and every click of Connect raised

        EConvertError: Invalid argument index in format "%s%s:%u"

    which says the ARGUMENT COUNT is wrong. It is not -- there are three
    specifiers and three arguments. `@PendingTelnetHost[0]` under {$T-} is an
    UNTYPED Pointer, so it reaches the TVarRec as vtPointer, and %s does not
    accept vtPointer (%p does). FPC's CheckArg reports a type mismatch using
    the invalid-index message, so the diagnostic names the one thing that is
    correct.

    NOT A LINUX BUG, although that is where NY4I hit it. Reproduced on
    Windows with a five-line program: the pointer form raises, the PAnsiChar
    cast and the plain-string form both print. Every Windows build has had
    this since the line was written; clicking Connect in the cluster window is
    all it takes.

    THE FIX IS THE ONE CLAUDE.md ASKS FOR -- pass strings. That removes the
    pointer, and with it a SECOND latent fault on the same line:
    PAnsiChar(LclText(...)) takes the address of a function-result temporary,
    which is the dangling-PChar trap this tree has paid for before.

    LclText IS GONE FROM THESE FIVE LINES and that is not a regression.
    AddStringToTelnetConsole takes a `string` and hands it to
    TelnetConsoleAdd, which is LCL code; the UTF-8 conversion belongs at the
    widget boundary, not four layers above it. The round trip here was a
    leftover from when this wrote into a Win32 listbox. *)
  AddStringToTelnetConsole(Format('%s%s:%u',
     [TC_CONNECTINGTO, PendingTelnetHost, PendingTelnetPort]), tstTR4W);
  EnableTelnetToolbatButtons(True);

  // Issue #23 -- start each session live: a Freeze left on from a previous
  // connection would silently suppress auto-scroll on reconnect, looking like
  // the cluster is dead.  Clear the mode and un-press the Freeze toolbar button.
  TelnetFreezeMode := False;
  OldTelnetFreezeMode := False;
  TelnetSetFreezePressed(False);

  TelnetStopRequested := False;
  logger.Debug('Starting DX cluster I/O thread');
  TelThreadHandle := tCreateThread(TelnetThreadProc, TelThreadID);
  logger.Debug('Created DX cluster thread with threadid of %u', [PtrUInt(TelThreadID)]);
end;

procedure Disconnect;
begin
  // NOT gated on TELNET DEBUG any more.  "Did the teardown run?" turned out to
  // be the one question the log could not answer: three failed connects in a
  // row left the session up, and the absence of this line -- with debug ON --
  // was the only evidence that Disconnect never executed.  A state change this
  // consequential should say so unconditionally; it is one line per session.
  logger.Info('[Telnet] Disconnecting (connected=%s)',
              [BoolToStr(ClusterClient.IsConnected, True)]);

  // HERE, because this is the ONE teardown both paths reach -- the operator's
  // Disconnect button and a server-initiated close.  A login timer left running
  // would otherwise fire after the link is gone, or against the next session.
  CancelClusterLogin;

  (* A LOCAL HELD THE TELNET WINDOW'S HANDLE HERE and nothing ever read it --
    assigned 0, then reassigned from the form, then never mentioned again. The
    third dead handle-fetch of this exact shape found today; the other two were
    in LOGWIND.QuickEditResponse and uTelnet.ArmTelnetRetry. *)

  // Issue #23 -- show a disconnect message only if we were actually connected.
  // A failed connect routes through here too but never connected, so
  // "DISCONNECTED from" would be wrong there.
  //
  // Guarded on the SESSION for the same reason as the TELNET_CLOSED handler: on
  // a server-initiated close the socket is already gone, so IsConnected would
  // suppress the very message the operator most needs to see.
  if TelnetSessionActive then
     begin
     AddStringToTelnetConsole(Format('%s%s:%u',
        [TC_DISCONNECTEDFROM, PendingTelnetHost, PendingTelnetPort]), tstTR4W);
     end;

  // Tell a still-connecting thread to bail (it checks this after connect, since
  // we can't unblock an in-progress connect).
  TelnetStopRequested := True;

  // Drop the link first -- this unblocks the client's reader so it can exit --
  // then JOIN the connect thread before any teardown.  Without the join the
  // main thread tore down (and kept allocating/logging) while the I/O thread
  // was still terminating, which corrupted state and crashed.  Disconnect
  // itself joins the reader, so both threads are gone before we return.
  ClusterClient.Disconnect;
  if ThreadStarted(TelThreadHandle) then
     begin
     (* WaitForThreadTerminate / CloseThread -- the RTL's pair for a TThreadID,
       which is what BeginThread returned. On Windows the wait IS
       WaitForSingleObject, so the timeout behaves exactly as before.
       OFF WINDOWS THE TIMEOUT IS IGNORED (cthreads joins the thread), so
       a worker that never exits would hang the teardown there rather
       than being abandoned. Noted, not solved -- it needs a real answer
       when this program runs on those platforms. *)
     WaitForThreadTerminate(TelThreadHandle, 5000);
     CloseThread(TelThreadHandle);
     ClearThread(TelThreadHandle);
     end;
  ClearThread(TelThreadID);
  // Session is over: the next TELNET_CLOSED (a late one from the reader, say)
  // must not run this teardown a second time.
  TelnetSessionActive := False;

  // The link is down, so an address kept in the combo only because the link was
  // up to it (the library was edited meanwhile) must not outlive the session:
  // the retry that follows dials the combo text.
  ReleaseKeptClusterHost;

  { One call, one fact -- see the note in the connected handler.  The two
    EnableWindow calls against control ids 104 and 102 that stood here are part
    of TelnetSetConnected now. }
  EnableTelnetToolbatButtons(False);
  //  tEnableMenuItem(menu_ctrl_sendspot, MF_BYCOMMAND + MF_GRAYED);
  SendClientStatus;
end;

procedure TelnetConnectionError(wsaErr: integer);
var
  msg: string;
begin
  // Issue #23 -- log the WinSock error to the general error log always
  // (independent of TELNET DEBUG) and show it in the telnet window.  The code is
  // passed in (not read from WSAGetLastError) because it may have been captured
  // on the I/O thread and marshaled here -- WSAGetLastError is per-thread.
  msg := SysUtils.SysErrorMessage(wsaErr);
  logger.Error('[Telnet] WinSock error %d: %s', [wsaErr, msg]);
  AddStringToTelnetConsole(msg, tstError);
end;

function SendViaTelnetSocket(const p: AnsiString): integer;
var
  sent: integer;
begin
  Result := 0;
  if not ClusterClient.IsConnected then
     begin
     Exit;
     end;
  if TR4W_TELNET_DEBUG then   // Issue #23
     begin
     logger.Info('[Telnet TX] %s', [p]);
     end;
  AddStringToTelnetConsole(p, tstSend);
  // The CRLF the old code appended by hand is now SendLine's job, and the
  // shared wsprintfBuffer it formatted through is gone with it -- that global
  // was only ever safe because this runs on the main thread.
  //
  // Failure is an exception from Indy rather than a SOCKET_ERROR return, so the
  // teardown that used to follow a bad send() lives in the handler below.  Same
  // outcome: report, then drop the dead link.
  try
    ClusterClient.SendLine(p);
  except
    on E: Exception do
       begin
       Result := -1;
       (* AddStringToTelnetConsole takes a STRING. The cast chain widened the
         message, narrowed it to cp1252 and widened it again, so an accented
         word in an exception came back mangled on its way to the console. *)
       AddStringToTelnetConsole(E.Message, tstError);
       Disconnect;
       end;
  end;
end;

{ ------------------------------------------------------- the login sequence --

  Three steps, in order, and the order is the whole design:

     connect  ->  send the callsign
              ->  answer `password:` if the cluster has one
              ->  send the "After connecting" command

  WHY THE CALLSIGN IS SENT UNPROMPTED.  Nodes do prompt, but the prose forms
  ("Enter your callsign", 228 lines of the capture corpus) are sysop text that a
  localised node translates -- and prompts carry NO LINE TERMINATOR, so they
  arrive smeared into the next chunk. Matching either is fragile in a way that
  fails on somebody else's node. Sending on connect needs no matching at all.

  WHY THE PASSWORD IS NOT.  `password:` is a protocol token from the same layer
  as `login:` -- a Spanish DXSpider node that translates its entire banner still
  prints both in English -- so matching it is safe in a way the prose is not.
  And a password must NEVER be sent unprompted: a node that did not ask reads it
  as a command, which puts it on the screen and in that node's logs.
                                                                              }

// The password goes out WITHOUT the console echo and WITHOUT the [Telnet TX]
// log line that SendViaTelnetSocket writes for everything else -- which is the
// entire reason this does not simply call it. Sending the operator's password
// through the normal path would print it in the telnet window and write it to
// tr4w.log in the clear.
procedure SendClusterPasswordQuietly;
begin
   if not ClusterClient.IsConnected then
      begin
      Exit;
      end;

   try
      ClusterClient.SendLine(AnsiString(GSessionCluster.Password));
      // The console still SAYS something happened -- an operator watching a
      // login stall needs to know the password went, just not what it was.
      AddStringToTelnetConsole('<password sent>', tstSend);
   except
      on E: Exception do
         begin
         AddStringToTelnetConsole(E.Message, tstError);
         Disconnect;
         end;
   end;
end;

procedure SendClusterConnectCommand;
begin
   if ClusterPendingConnectCommand = '' then
      begin
      Exit;
      end;

   SendViaTelnetSocket(ClusterPendingConnectCommand);
   // Once only: this is reached from two places -- straight after the login when
   // there is no password, and after the password when there is.
   ClusterPendingConnectCommand := '';
end;

// Called on connect. Nothing is sent yet -- we wait for `login:`, and start a
// timer so that a node which never sends one still gets a callsign.
//
// WHY WAITING IS RIGHT AND SENDING WAS NOT. HamAlert discards a callsign that
// arrives before its banner, then prompts and waits forever. The corpus proves
// prompts EXIST; it could not prove an early send is accepted, because TR4W has
// never made one -- the operator always typed it after seeing the prompt. The
// first version of this read the corpus as licence to send early. It was not.
//
// The timer is what keeps the prompt-matching honest. Because a node that
// prompts in prose ("Enter your callsign") or in a translation is handled by the
// clock rather than by a word list, LineAsksForLogin can stay at the one token
// that survives translation instead of growing a phrasebook.
// Called wherever a session ends, so a pending login timer cannot outlive it and
// fire against the next connection -- or, worse, against a link the operator has
// just deliberately dropped.  SendViaTelnetSocket would refuse on a closed
// socket anyway, but a timer nobody cancelled is the kind of thing that only
// misbehaves once the code around it changes.
procedure CancelClusterLogin;
begin
   if ClusterLoginArmed then
      begin
      ClusterLoginTimer.Enabled := False;
      ClusterLoginArmed := False;
      end;
   ClusterPasswordArmed := False;
   ClusterPendingConnectCommand := '';
end;

procedure ArmClusterLogin;
begin
   // Any leftovers from a previous session go first: reconnecting must start the
   // sequence cleanly, not inherit a half-finished one.
   CancelClusterLogin;
   ClusterLoginArmed := True;

   // Held back until the login is done -- see the header above.
   ClusterPendingConnectCommand := AnsiString(Trim(GSessionCluster.ConnectCommand));
   ClusterPasswordArmed := False;
   ClusterPasswordLinesLeft := 0;

   ClusterLoginTimer.Interval := LOGIN_PROMPT_WAIT;
   ClusterLoginTimer.Enabled := True;
end;

procedure SendClusterLogin;
var
   call: string;
begin
   if not ClusterLoginArmed then
      begin
      // Already sent. Reached from both the prompt and the timer, and whichever
      // loses the race must do nothing -- sending the callsign twice puts the
      // second copy in as a COMMAND once the node has logged us in.
      Exit;
      end;

   ClusterLoginArmed := False;
   ClusterLoginTimer.Enabled := False;

   // BLANK MEANS MY CALL, which is what the Preferences field promises. Resolved
   // HERE and not at config-apply time, because Settings.My.Call can change between
   // startup and a connect -- a different contest, a different operator.
   call := Trim(GSessionCluster.LoginCall);
   if call = '' then
      begin
      call := Trim(string(Settings.My.Call));
      end;

   if call = '' then
      begin
      // No callsign anywhere. Reported rather than sending an empty line and
      // leaving the operator looking at a node that never greets them.
      AddStringToTelnetConsole('No callsign configured -- cannot log in to the cluster',
                               tstError);
      logger.Warn('[Telnet] Connected but neither the cluster login nor MY CALL is set');
      (* ALREADY-DETECTED TROUBLE, so the trace goes with it: the session
        cannot proceed, and what the node said before this point is the only
        thing that will tell an operator why their configuration is wrong. *)
      ReportTelnetTrouble('connected with no callsign to log in with');
      Exit;
      end;

   SendViaTelnetSocket(AnsiString(call));

   if GSessionCluster.Password <> '' then
      begin
      ClusterPasswordArmed := True;
      ClusterPasswordLinesLeft := CLUSTER_PASSWORD_LINE_BUDGET;
      logger.Info('[Telnet] Logged in as %s; waiting for a password prompt', [call]);
      end
   else
      begin
      logger.Info('[Telnet] Logged in as %s', [call]);
      SendClusterConnectCommand;
      end;
end;

// Called for every received line. Answers whichever prompt is outstanding --
// the login first, then the password -- and returns immediately once neither is.
procedure AnswerClusterLoginPrompts(const Line: AnsiString;
                                    const aComplete: boolean);
begin
   if ClusterLoginArmed then
      begin
      if LineAsksForLogin(Line) then
         begin
         SendClusterLogin;
         end;
      // Nothing else to do with this line: the password prompt cannot precede
      // the callsign, and the timer covers a prompt that never comes.
      Exit;
      end;

   if not ClusterPasswordArmed then
      begin
      Exit;
      end;

   // The test itself lives in uDXSpotParse, with the other line decoders and
   // under test -- see LineAsksForPassword for why it is a substring, why the
   // colon is load-bearing, and why English is the right answer here.
   if LineAsksForPassword(Line) then
      begin
      ClusterPasswordArmed := False;
      SendClusterPasswordQuietly;
      SendClusterConnectCommand;
      Exit;
      end;

   { COMPLETE LINES ONLY, AND THE NAME IS THE SPECIFICATION.

     This is a budget of LINES -- it says so, and so does the message below.
     It was decremented once per CALL, and this routine is called from BOTH
     the cekData and cekPending arms, so a line split across a TCP segment
     was charged TWICE: once when the transport surfaced the fragment as a
     possible prompt, once when the terminator arrived.

     Measured on a live NC7J session, 2026-08-29: 63 receive events carried 46
     complete "DX de" lines, so about a quarter were split.  That turns a
     60-line budget into roughly 47 and gets worse the busier the node is --
     and a skimmer node blasting spots during login is precisely when the
     budget is under pressure.

     The failure is quiet and looks like something else: the budget expires,
     the stored password is never sent, and the operator sees a node that
     rejects them.  The log line then states a number of lines that were never
     counted, so the evidence contradicts itself.

     Charging only the complete line makes the count mean what it says. }
   if not aComplete then
      begin
      Exit;
      end;

   Dec(ClusterPasswordLinesLeft);
   if ClusterPasswordLinesLeft <= 0 then
      begin
      // The window closed with no prompt. Said out loud: the alternative is a
      // configured password that silently never gets used, which looks like the
      // password being wrong.
      ClusterPasswordArmed := False;
      logger.Info('[Telnet] No password prompt in %d lines -- the stored password was not sent',
                  [CLUSTER_PASSWORD_LINE_BUDGET]);
      (* A LOGIN THAT STALLED, and the banner that should have carried the
        prompt is exactly what the ring is holding.  The comment above records
        that this failure "looks like something else" -- the node appearing to
        reject a correct password -- which is the case where an operator needs
        to see the lines rather than be told a count. *)
      ReportTelnetTrouble('no password prompt within the line budget');
      // The command still goes, because the node evidently did not want a
      // password and the operator asked for this to be sent after connecting.
      SendClusterConnectCommand;
      end;
end;

procedure AddStringToTelnetConsole(p: string; c: TelnetStringType;
                                   aSpecial: boolean = False);
begin
  if TR4W_TELNET_DEBUG then   // Issue #23 -- every line written to the telnet window
     begin
     logger.Info('[Telnet WINDOW t=%d] %s', [Ord(c), p]);
     end;

  (* THE RING FIRST, AND IT IS NOT GATED ON THE WINDOW.  TelnetConsoleAdd is
    a no-op when there is no form and keeps only Settings.Telnet.ConsoleLines
    rows when there is; the trace has to be independent of both, because the
    session it explains is the one where the window was closed.

    THIS IS THE SEAM THAT HAS ALREADY BEEN REDACTED, and that is why the ring
    is filled here rather than at the socket.  SendClusterPasswordQuietly
    hands the password straight to ClusterClient.SendLine and tells the
    console '<password sent>' instead, so the secret has never been an
    argument to this procedure.  Buffering raw TX bytes would capture it --
    and then put it in the trace we ask an operator to email us, which is a
    security defect created by a diagnostic.

    The timestamp is UTC, like everything else a contest operator reads.  It
    costs one concatenation per cluster line and is what makes the dump worth
    reading: "what was happening just before" is a question about time. *)
  TelnetTraceAdd(LogNowText + ' ' + p);

  // The 1023-character cap that stood here is GONE with the reason for it.  It
  // existed because the owner-draw handler read each item back through
  // LB_GETTEXT into a fixed stack buffer, so an over-long item was a stack
  // overrun; the view holds strings now and draws them without copying.
  (* THE CAP IS PASSED, NOT HELD BY THE VIEW: it is a setting, and a copy of a
    setting is a copy that drifts.  See TelnetConsoleTrim. *)
  TelnetConsoleAdd(p, c, Settings.Telnet.ConsoleLines, aSpecial);

  if TelnetFreezeMode then
     begin
     Exit;
     end;
  TelnetConsoleScrollToEnd;
end;

(* THE CLUSTER'S CONTRIBUTION TO A CRASH REPORT.

  IT USED TO BE A FILE.  Every console line was written to
  DXCluster\dxcluster <date> <time>.txt as it arrived, and before that the
  window's Items were serialised there at exit.  Both are gone (NY4I,
  2026-09-24): the traffic lives in a ring in memory and reaches the disk only
  when something has gone wrong.  See uTelnetTrace for the reasoning; the
  short form is that an issue which happens once is not a significant issue,
  TR4W already has a deliberate full-capture switch, and this removes the I/O.

  WHAT THAT CHANGE DID NOT REINTRODUCE, said out loud because the three
  defects it removed were properties of the exit-time dump and it would be
  easy to assume they came back with it:

    * closing the DX cluster window no longer loses anything -- the ring is
      filled before the view is touched and does not consult it;
    * neither does pressing Clear, for the same reason;
    * a crash is now the case this works BEST in rather than the case it lost
      everything, because the crash handler is what prints it.

  What IS lost, and is accepted: a crash or a reboot loses the ring, and a
  clean exit leaves no artifact at all.  That was the trade.

  REGISTERED FROM THIS UNIT'S INITIALIZATION, NOT REFERENCED FROM uCrashLog.
  uCrashLog links into tr4wserver, which has no LCL and no cluster; it must
  never name a subsystem.  A program that does not link uTelnet registers
  nothing and the mechanism costs it nothing. *)
procedure TelnetCrashContext(aWrite: TCrashContextWriter);
var
   i, held: integer;
begin
   (* NOTHING THAT CAN RAISE ESCAPES.  This runs while the program is already
     dying and its only job is to not make that worse. *)
   try
      held := TelnetTraceCount;

      (* THE HEADER GOES OUT EVEN WHEN THERE IS NOTHING TO SAY.  "The cluster
        was never connected" is real information about a crash, and it is not
        the same answer as a section that is missing because the dumper was
        never registered. *)
      if held = 0 then
         begin
         aWrite('DX cluster: no traffic this session');
         Exit;
         end;

      aWrite(SysUtils.Format('DX cluster: last %d of %d line(s), oldest first',
                             [held, TelnetTraceTotal]));
      for i := 0 to held - 1 do
         begin
         aWrite('  ' + TelnetTraceLine(i));
         end;
   except
      (* Deliberately empty -- there is nothing left to report it to, and a
        second fault inside the handler destroys the report this exists to
        produce. *)
   end;
end;

(* ASKING FOR THE TRACE WITHOUT A CRASH.

  NY4I's objection to dumping on error was the right one: it assumes our error
  handling knows an error occurred.  For an UNHANDLED fault it does, and
  uCrashLog covers that.  This is for the places uTelnet has ALREADY decided
  something is wrong, and it deliberately adds no new detection.

  RATE-LIMITED, AND THE LIMIT IS WHY THIS IS SAFE TO CALL FROM A FAILURE PATH.
  Auto-reconnect retries a bad node every 5 seconds doubling to 60, so a
  trouble site that dumps unconditionally would write two hundred lines into
  tr4w.log once a minute for the length of a contest -- turning a diagnostic
  into the thing that makes the log unreadable.  One dump a minute is enough
  to catch a recurring fault and cheap enough to ignore.

  THE CRASH PATH IS NOT RATE-LIMITED and does not come through here. *)
var
   GLastTroubleDumpTick: QWord = 0;
   GTroubleDumpSeen: boolean = False;

const
   TROUBLE_DUMP_INTERVAL_MS = 60 * 1000;

procedure ReportTelnetTrouble(const aReason: string);
var
   nowTick: QWord;
begin
   nowTick := GetTickCount64;

   if GTroubleDumpSeen and
      ((nowTick - GLastTroubleDumpTick) < TROUBLE_DUMP_INTERVAL_MS) then
      begin
      (* SAID ONCE PER SUPPRESSION, not silently dropped: a reader who knows a
        node is failing every minute should be able to see that the trace was
        withheld rather than that nothing happened. *)
      logger.Info('[Telnet] %s -- trace withheld, one was written less than '
                  + '%d seconds ago', [aReason, TROUBLE_DUMP_INTERVAL_MS div 1000]);
      Exit;
      end;

   GTroubleDumpSeen     := True;
   GLastTroubleDumpTick := nowTick;

   (* EVERY registered section, not only this unit's.  If something is wrong
     enough to want the cluster trace, whatever else a subsystem has to say
     about the same moment is wanted too. *)
   WriteCrashContext('Telnet: ' + aReason);
end;

{ "b" MEANS CONNECTED.  Kept as a one-liner over the view's own routine rather
  than deleted, because six call sites pass it and the name says what those
  sites mean.  The Win32 body reached into the toolbar with TB_ENABLEBUTTON per
  button and INVERTED the sense for Connect by hand; the view owns that now,
  along with the send box the old code enabled somewhere else entirely -- which
  is how the two got out of step when a teardown path missed one. }
procedure EnableTelnetToolbatButtons(b: boolean);
begin
  TelnetSetConnected(b);
end;

function SpottedByAnotherStationText(const aSpotter: AnsiString): AnsiString;
begin
   if aSpotter = '' then
      begin
      Result := AnsiString(TC_YOUARESPOTTEDBYANOTHERSTATION);
      end
   else
      begin
      Result := SysUtils.Format(AnsiString(SYouAreSpottedBy), [aSpotter]);
      end;
end;

// Handle ONE complete cluster line: show it, and if it is a spot, decode it.
//
// Was ProcessTelnetString(ByteReceived), which scanned a shared receive buffer
// for line breaks itself.  It no longer has to -- the transport delivers whole
// lines (uDXClusterClient) -- and it no longer can get it wrong: that scan
// restarted per chunk with no carry-over, so a line split across two TCP
// segments was cut in half and both halves dropped.
//
// The `d > 120` force-break went with it.  It existed to stop a runaway
// terminator-less stream from swallowing the buffer; with the terminator now
// doing that job, its only remaining effect would be to chop a long comment
// into two console lines.
procedure ProcessTelnetLine(const Line: AnsiString);
var
  AddedSpot, Decoded, Special: boolean;
  StringType: TelnetStringType;

begin
  AddedSpot := False;
  Decoded := False;
  StringType := tstReceived;

  // "DX de " -- the two PInteger compares this replaces were $64205844 ("DX d")
  // at the line start and $20656420 (" de ") two bytes in, which together spell
  // exactly these six characters.  Same test, minus the endian puzzle.
  if Copy(Line, 1, 6) = 'DX de ' then
     begin
     AddedSpot := ProcessDX(Line, False, StringType);
     Decoded := AddedSpot;
     end
  else
     begin
     // An SH/DX reply line (issue 69). Not "AddedSpot": that gates the AUTOSPOT
     // tuning test code, and a history is not a spot that just arrived.
     Decoded := ProcessSHDX(Line, False, StringType);
     end;

  (* A SPECIAL CALL'S LINE IS DECIDED HERE, ONCE, from the spot just decoded
    (TempSpot): the console keeps the answer with the row, so a later change
    to the list does not repaint history -- a line is a record of what
    arrived. *)
  Special := Decoded and SpotIsSpecial(TempSpot);

  // The wire->display edge: one decode, here, of one complete line.
  AddStringToTelnetConsole(string(Line), StringType, Special);

  if AddedSpot then
  begin
    // `sleep(BMDelay)` stood here -- a sleep on the MAIN THREAD, inside a
    // message handler, once per accepted spot, stalling the message pump for
    // every window in the program.  Its comment said it was to avoid driving
    // the radio too fast, which is a concern for the AUTOSPOT tuning path
    // below, not for the message loop.  BMDelay was `= 0` with no CFG row and
    // no way to set it, so nothing changes today -- but a throttle for the
    // radio belongs on the radio call, not on the pump.
    //
    // The BandMapNeedsRefresh block that stood here is gone too: AddSpot bumps
    // SpotsList's repaint token itself, so the 250 ms timer picks the spot up
    // whether or not this path remembers to ask.  The band/mode test it was
    // guarded by only decided whether the spot was VISIBLE -- which is
    // Display's filter pass's job, and it re-runs anyway.

{$IFDEF AUTOSPOT}
    if Settings.So2r.TwoRadioMode then
       begin
       if first then
          begin
          //TLogger.GetInstance.Debug(Format('Writing to Radio One: %s',[TempSpot.FFreqString]));
          TuneRadioToSpot(TempSpot, RadioOne); // ny4i test code to exercise radio
          first := false;
          end
       else
          begin
          first := true;
          //TLogger.GetInstance.Debug(Format('Writing to Radio Two: %s',[TempSpot.FFreqString]));
          TuneRadioToSpot(TempSpot, RadioTwo);
          end;
       end
    else
       begin
       //TLogger.GetInstance.Debug(Format('Writing to Radio One: %s',[TempSpot.FFreqString]));
       TuneRadioToSpot(TempSpot, RadioOne);
       end;

{$ENDIF}
  end;

end;

(* THE LOG'S OPINION OF A DECODED SPOT, shared by a live spot (ProcessDX) and
  a line of an SH/DX reply (ProcessSHDX) so the two cannot drift: the band and
  mode, the dupe flag, and the multiplier / worked-multiplier flags, all on
  TempSpot, and the console colour they imply in Stringtype. *)
procedure ClassifyTempSpot(var Stringtype: TelnetStringType);
begin
  GetBandMapBandModeFromFrequency(TempSpot.FFrequency, TempSpot.FBand,
    TempSpot.FMode);

  //  if TempSpot.FBand = Band20 then    TempSpot.FQSXFrequency := TempSpot.FFrequency + 1000;

  TempSpot.FDupe :=
    //CallsignsList.CallsignIsDupe(TempSpot.FCall, TempSpot.FBand, TempSpot.FMode, I1);
  VisibleLog.CallIsADupe(TempSpot.FCall, TempSpot.FBand, TempSpot.FMode);

  if TempSpot.FDupe then
     begin
     Stringtype := tstReceivedDupe;
     end;

  if not TempSpot.FDupe then
     begin
     (* THE SAME ROUTINE AS THE RE-ASK AFTER A LOG CHANGE
       (TDXSpotsList.UpdateSpotsMultiplierStatus): it reads the spot's
       comment when CLUSTER SPOT COMMENT MULTIPLIER is on (issue 83). *)
     (* ONE ASK GIVES BOTH FLAGS (issue 12): needed (worked 0 times on this
       band/mode), or a backup wanted (worked fewer than BAND MAP WORKED MULT
       LIMIT times). Never both. *)
     VisibleLog.DetermineSpotMultStatus(TempSpot, TempSpot.FMult,
                                        TempSpot.FWorkedMult);
     //    TempSpot.FMult := MultString <> 0;
     if TempSpot.FMult then
        begin
        Stringtype := tstReceivedMult;
        end
     else if TempSpot.FWorkedMult then
        begin
        Stringtype := tstReceivedWorkedMult;
        end;

     end
  else
     begin
     TempSpot.FWorkedMult := False;
     end;
end;

(* The outcome word for a [Spot] Debug line: a dupe is shown on the console and
  stored only with CALL WINDOW SHOW ALL SPOTS (for the call window; the map
  hides it). *)
function SpotOutcomeText(aDupe: boolean): string;
begin
  if aDupe and Settings.CallWindow.ShowAllSpots then
     begin
     Result := 'KEPT(dupe, call window only)';
     end
  else if aDupe then
     begin
     Result := 'REFUSED(dupe)';
     end
  else
     begin
     Result := 'ACCEPTED';
     end;
end;

function ProcessSHDX(const Line: AnsiString; InListBox: boolean; var Stringtype:
  TelnetStringType): boolean;
var
  SpotUTC: TDateTime;
  Now_: TDateTime;
  Existing: integer;
begin
  Result := False;
  Stringtype := tstReceived;

  if not ParseSHDXLine(Line, TempSpot, SpotUTC) then
     begin
     Exit;
     end;
  Result := True;

  // The console double-click: the decoded fields only, however old the spot.
  if InListBox then
     begin
     Exit;
     end;

  // AGED FROM ITS OWN TIME, NOT FROM ARRIVAL (NY4I, issue 69, 2026-11-22). A
  // reply carries a full UTC date and time, so the HHMM objection that makes a
  // live spot age from arrival does not apply; stamped at arrival, a history of
  // fifty spots hours old would all look fresh. A spot already older than BAND
  // MAP DECAY TIME is not loaded at all. The line is still shown, and still
  // double-clickable: Result stays True.
  Now_ := UTCNow;
  if not HistorySpotIsLive(SpotUTC, Now_, Settings.BandMap.DecayTime) then
     begin
     // Debug, and only after a successful parse: a banner or prompt never
     // reaches here, so the log is not flooded.
     logger.Debug('[Spot] REFUSED sh/dx %s %s: age %d s is not under BAND MAP DECAY TIME %d min (or is in the future)',
        [string(TempSpot.FCall), string(TempSpot.FFreqString),
         AgeSeconds(SpotUTC, Now_), Settings.BandMap.DecayTime]);
     (* For the empty band map's notice. A spot dated in the future is refused
       too, but it is not an old one (AgeSeconds answers 0). *)
     if AgeSeconds(SpotUTC, Now_) >= Settings.BandMap.DecayTime * 60 then
        begin
        SpotsList.NoteTooOld(Settings.BandMap.DecayTime);
        end;
     Exit;
     end;

  ClassifyTempSpot(Stringtype);

  TempSpot.FSysTime := SpotUTC;
  TempSpot.FAgeSeconds := SpotAgeSeconds(TempSpot);

  // A reply lists newest first, but the store keeps ONE spot per frequency and
  // a later add REPLACES it: do not let an older reply entry overwrite a newer
  // spot (live, or a newer line of this same reply) already on that frequency.
  if SpotsList.FindSpot(TempSpot, Existing) then
     begin
     if SpotsList.Get(Existing).FSysTime >= SpotUTC then
        begin
        logger.Debug('[Spot] REFUSED sh/dx %s %s: a newer spot is already on that frequency',
           [string(TempSpot.FCall), string(TempSpot.FFreqString)]);
        Exit;
        end;
     end;

  // No "spotted by another station" notice, no alert-list beep: those are for
  // a spot made just now. And SendToNetwork False: the other stations were
  // sent these when they were live, and a reply must not be shared again.
  if (not TempSpot.FDupe) or Settings.CallWindow.ShowAllSpots then
     begin
     SpotsList.AddSpot(TempSpot, False);
     end;
  logger.Debug('[Spot] %s sh/dx %s %d Hz band=%d mode=%d age=%d s (map band=%d mode=%d)',
     [SpotOutcomeText(TempSpot.FDupe), string(TempSpot.FCall),
      TempSpot.FFrequency, Ord(TempSpot.FBand), Ord(TempSpot.FMode),
      TempSpot.FAgeSeconds, Ord(BandMapBand), Ord(BandMapMode)]);
end;

// Decode ONE complete cluster line and apply it to the running program.
//
// The DECODE half now lives in uDXSpotParse: it is a pure function of the line,
// so it links into the unit-test EXE and is pinned there (uTestDXSpotParse).
// What is left here is everything that needs the running program and therefore
// cannot -- the log (dupe and multiplier), the spot list, the alert list box,
// the display and the clock.  That mixture is exactly why the decoder had no
// test for as long as the two halves shared a function.
function ProcessDX(const Line: AnsiString; InListBox: boolean; var Stringtype:
  TelnetStringType): boolean;
var
  ct: TDateTime;   { now, UTC -- see the stamping block below }
  { Held across the SendMessageA below -- see the note there. }
  alertCall: AnsiString;
begin
  Result := False;
  Stringtype := tstReceived;

  if not ParseDXSpotLine(Line, TempSpot) then
     begin
     Exit;
     end;

  // The telnet window's list box wants the decoded fields only: no log lookup,
  // no band map, no alerting.  This was a `goto 1` past the whole apply half.
  if InListBox then
     begin
     Result := True;
     Exit;
     end;

  ClassifyTempSpot(Stringtype);

  // WHEN IT ARRIVED, NOT WHEN THE SPOTTER SAYS IT WAS MADE.
  //
  // The cluster line carries HHMM and nothing finer, so stamping from it put
  // EVERY spot of a given clock minute on the same timestamp -- and they then
  // all expired on the same tick, which is the chunking NY4I was still seeing
  // after the TDateTime change (2026-08-25).  Moving to a TDateTime fixed the
  // arithmetic and left this, because ParseDXSpotTimeUTC simply has no seconds
  // to give:
  //
  //     EncodeTime(MinuteOfDay div 60, MinuteOfDay mod 60, 0, 0)
  //                                                        ^ always
  //
  // UTCNow has milliseconds, so two spots a second apart now differ by a second
  // and fall off a second apart.
  //
  // WHAT THIS GIVES UP, said plainly: a spot RELAYED late -- made ten minutes
  // ago and only reaching us now -- is treated as new and lives a full decay
  // time from arrival.  That is the trade NY4I asked for, and it is the right
  // way round: the map is a picture of what is workable now, and a stale spot
  // arriving late is still news to this station.  ParseDXSpotTimeUTC keeps its
  // other callers; it is only the AGE that stops using it.
  TempSpot.FSysTime := UTCNow;
  TempSpot.FAgeSeconds := SpotAgeSeconds(TempSpot);

  if TempSpot.FCall = Settings.My.Call then
     begin
     Stringtype := tstAlert;
     QuickDisplay(SpottedByAnotherStationText(AnsiString(TempSpot.FSourceCall)));
     QuickBeep;
     end;
  (* A DUPE IS KEPT ONLY FOR THE CALL WINDOW (CALL WINDOW SHOW ALL SPOTS,
    D7 help: "every callsign TR4W knows appears in the call window, even when
    it does not appear on the band map"). The map, NEXTBANDMAP and the counts
    already filter on the dupe flag (BAND MAP DUPE DISPLAY), so a stored dupe
    is invisible there; DisplayCallsignOnThisFreq reads the whole list. A dupe
    is never shared with the network, as before. *)
  if not TempSpot.FDupe then // 4.93.4
     begin
     SpotsList.AddSpot(TempSpot, True);
     end
  else if Settings.CallWindow.ShowAllSpots then
     begin
     SpotsList.AddSpot(TempSpot, False);
     end;
  logger.Debug('[Spot] %s live %s %d Hz band=%d mode=%d (map band=%d mode=%d)',
     [SpotOutcomeText(TempSpot.FDupe), string(TempSpot.FCall),
      TempSpot.FFrequency, Ord(TempSpot.FBand), Ord(TempSpot.FMode),
      Ord(BandMapBand), Ord(BandMapMode)]);

  (* THE Win32 BOUNDARY THAT WAS HERE IS GONE, not fixed a second time.

    LB_FINDSTRINGEXACT wanted a NUL-terminated PAnsiChar while the source is a
    ShortString, which has none -- so the search ran past the callsign into
    whatever followed FCall in the spot record, and matched or missed on that.
    The fix was an AnsiString held in a local, to keep a valid pointer alive
    across the call.

    A TStringList takes a string. No pointer, no terminator, no lifetime to get
    right: the class of bug is unreachable rather than handled. *)
  if telnet_callsign_alert_list_loaded and (TelnetCallsignAlertList <> nil) then
    begin
    if TelnetCallsignAlertList.IndexOf(AnsiString(TempSpot.FCall)) >= 0 then
       begin
       Stringtype := tstAlert;

       (* THE ShortStringS THEMSELVES, not @X[1].  Each of those was a bare
         pointer into a string with no NUL terminator, so the formatter read
         past the end of the value; an array of const takes the ShortString
         and its length together. *)
       QuickDisplay(SysUtils.Format(
          AnsiString('New DX Cluster spot: %s was spoted by %s on %s'),
          [TempSpot.FCall, TempSpot.FSourceCall, TempSpot.FFreqString]));

       Tree.QuickBeep;
       end;
    end;

  Result := True;
end;

procedure tCreateAndAddNewSpot(Call: CallString; Dupe: boolean; Radio:
  RadioPtr);
label
  1;
var
  TempFrequency: LONGINT;
  Mult: boolean;
begin
  if not BandMapEnable then
     begin
     Exit;
     end;
  // A SECOND COPY OF DEFECT 3.1, and it drops data for the same reason: this
  // returned when the band map had focus, so a CQ marker for the frequency the
  // operator was sitting on was never created at all.  BandMapPreventRefresh is
  // gone with the Win32 window -- freezing the VIEW is the form's business and
  // it does not involve refusing to record anything.
  if StringIsAllNumbers(Call) then
     begin
     Exit;
     end;
  //  if ActiveRadio = RadioOne then TempFrequency := Radio1.FilteredStatus.Freq;
  //  if ActiveRadio = RadioTwo then TempFrequency := Radio2.FilteredStatus.Freq;
  TempFrequency := Radio^.FilteredStatus.Freq;
  if TempFrequency = 0 then
    //    if OpMode = SearchAndPounceOpMode then
    if Settings.Operating.AskForFrequencies then
       begin
       // Issue #997: asm wsprintf -> Format
       TempFrequency := QuickEditFreq(
          SysUtils.Format(TC_FREQUENCYFORCALLINKHZ, [string(Call)]), 10);
       end;
  if TempFrequency <= 0 then
     begin
     Exit;
     end;

  (* A SPOT FOR THIS CALL IS ALREADY ON THIS FREQUENCY -- the operator clicked
    it, so the radio sits on it. AddSpot REPLACES the entry on a frequency, and
    ours has no comment, so it would take away the spot's section (and with it
    its M on the band map) the moment the first Enter is pressed, and ESC would
    not bring it back (NY4I, ARRL SS, 2026-11-07). The cluster's spot already
    says everything ours would; leave it. A marker is not a call and is not
    asked. *)
  if (not SpotCallIsCQMarker(Call)) and (not SpotCallIsNewMarker(Call)) then
     begin
     TempSpot := Default(TSpotRecord);
     TempSpot.FCall := Call;
     TempSpot.FFrequency := TempFrequency;
     if SpotsList.IndexOfSpot(TempSpot) >= 0 then
        begin
        Exit;
        end;
     end;

  FillChar(TempSpot, SizeOf(TempSpot), 0);

  if SpotCallIsCQMarker(Call) then
     begin
     Mult := False;
     TempSpot.FCQ := True; //GAV changed from true to false
     goto 1;
     end;

  if SpotCallIsNewMarker(Call) then
     begin
     Mult := False;
     goto 1;
     end;

  Mult := VisibleLog.DetermineIfNewMult(Call, ActiveBand, ActiveMode);
  //  Mult := MultString <> 0;

  1:
  TempSpot.FCall := Call;

  TempSpot.FFrequency := TempFrequency;

  if TempSpot.FCQ then
    //GAV      issue, picking activeband on dupecheck   changed from ActiveBand / mode to BandmapBand / mode  if not CQ
     begin
     TempSpot.FBand := ActiveBand;
     TempSpot.FMode := ActiveMode;
     end
  else
     begin
     TempSpot.FBand := BandmapBand;
     TempSpot.FMode := BandmapMode;
     end;

  TempSpot.FQSXFrequency := 0;
  TempSpot.FDupe := Dupe;
  TempSpot.FMult := Mult;
  TempSpot.FAgeSeconds := 0;
  TempSpot.FSourceCall := UTF8Encode(Settings.My.Call + '-' + Settings.Computer.Id);
  TempSpot.FNotes[0] := #0;
  // OUR OWN spot: made now, by definition.
  TempSpot.FSysTime := UTCNow;
  SpotsList.AddSpot(TempSpot, True);

  DisplayBandMap;
end;

function TelnetIsConnected: boolean;
begin
  Result := (ClusterClient <> nil) and ClusterClient.IsConnected;
end;

// Stop retrying.  Called wherever the OPERATOR takes charge of the link --
// clicking Disconnect, or closing the window -- so an automatic reconnect can
// never undo a deliberate act.
procedure CancelTelnetRetry;
begin
  if TelnetRetryArmed then
     begin
     TelnetRetryTimer.Enabled := False;
     TelnetRetryArmed := False;
     end;
  TelnetRetryDelay := 0;
end;

// Schedule the next attempt, backing off.  Silent retrying is worse than none
// -- the operator would have no way to tell a reconnecting cluster from a dead
// one -- so every attempt is announced in the console.
procedure ArmTelnetRetry;
begin
  if not Settings.Cluster.ConnectionAtStartup then
     begin
     Exit;   // operator has opted out of TR4W dialling on its own
     end;

  if TelnetRetryDelay = 0 then
     begin
     TelnetRetryDelay := RETRY_DELAY_MIN;
     end
  else
     begin
     TelnetRetryDelay := TelnetRetryDelay * 2;
     if TelnetRetryDelay > RETRY_DELAY_MAX then
        begin
        TelnetRetryDelay := RETRY_DELAY_MAX;
        end;
     end;

  if tr4w_WindowsArray[tw_TELNETWINDOW_INDEX].WndForm = nil then
     begin
     Exit;   // window gone; nothing to reconnect into
     end;
  (* NOTHING READ THAT HANDLE. `wnd := ...WndForm.Handle` stood here and was
    never used again -- the reconnect notice goes to AddStringToTelnetConsole
    and the retry to a TTimer, neither of which wants a window. The nil test
    above is NOT dead and stays: it asks whether the form still exists. *)

  // TF.Format is wsprintf-style: positional arguments, not an open array.
  (* THE FIFTH, and the one that would have fired most often: auto-reconnect
    is on by default, so every retry raised the same EConvertError. *)
  AddStringToTelnetConsole(Format('Reconnecting to %s:%u in %u seconds...',
     [PendingTelnetHost, PendingTelnetPort, TelnetRetryDelay div 1000]), tstTR4W);

  TelnetRetryTimer.Interval := TelnetRetryDelay;
  TelnetRetryTimer.Enabled := True;
  TelnetRetryArmed := True;
end;

procedure SendClientStatus;
begin
  ClientStatus.csTelnet := ClusterClient.IsConnected;
  SendToNet(ClientStatus, SizeOf(ClientStatus));
end;

{ ONE LINE OF CLUSTER_COMMANDS.TXT -> ONE MENU ITEM.

  The prefix characters are the file format and are unchanged:
     -  a separator
     .  return to the top level
     >  start a submenu, titled by the rest of the line
     #  present but greyed
     !  present and ticked
     =  a plain item (an explicit escape, so a command may start with a prefix
        character)

  WHAT CHANGED IS THE PARENT.  The Win32 version tracked TelLastPopMemu, a bare
  HMENU, and appended to whichever menu it happened to be pointing at; here it
  is a TMenuItem and nil means top level.  Same shape, but the item that owns
  the submenu and the submenu itself are now ONE object rather than two that
  could disagree. }
procedure AppendTelnetPopupMenu(const MenuText: string);
var
  Text: string;
  Enabled: boolean;
  Offset: integer;
  Template, BlockingToken, Caption: string;
  Wire: AnsiString;
begin
  if ItemsInTelnetPopupMenu > MAXITEMSINTELNETPOPUPMENU - 1 then
     begin
     // Counted, so BuildClusterCommandsMenu can say how many lines of the file
     // the menu could not show -- they used to vanish without a word.
     Inc(GClusterCommandsDropped);
     Exit;
     end;
  if MenuText = '' then
     begin
     Exit;
     end;

  Text := MenuText;
  Enabled := True;
  Offset := 1;

  if Text[1] = '-' then
     begin
     TelnetMenuAddItem(TelLastMenuParent, '-');
     Inc(ItemsInTelnetPopupMenu);
     Exit;
     end;

  if Text[1] = '.' then
     begin
     TelLastMenuParent := nil;
     Exit;
     end;

  if Text[1] = '>' then
     begin
     TelLastMenuParent := TelnetMenuAddItem(nil, Copy(Text, 2, MaxInt));
     Inc(ItemsInTelnetPopupMenu);
     Exit;
     end;

  if Text[1] = '#' then
     begin
     Enabled := False;
     Offset := 2;
     end
  else if (Text[1] = '!') or (Text[1] = '=') then
     begin
     Offset := 2;
     end;

  (* The caption is the line as it would go out now; a token with no value stays
    in braces.  The menu is rebuilt before every popup. *)
  Template := Copy(Text, Offset, MaxInt);
  ComposeClusterCommand(Template, TelnetClusterTokenValue, Wire, BlockingToken);
  Caption := string(Wire);
  if Length(Caption) > CLUSTER_COMMAND_MAX_LENGTH then
     begin
     // Too long to send; the menu shows the start of it.
     Caption := Copy(Caption, 1, CLUSTER_COMMAND_MAX_LENGTH) + '...';
     end;
  TelnetMenuAddCommand(TelLastMenuParent, Template, Caption,
                       1000 + ItemsInTelnetPopupMenu, Enabled);
  Inc(ItemsInTelnetPopupMenu);
end;

procedure EmunDXCLUSTERALERTLISTTXT(var FileString: ShortString);
begin
  if TelnetCallsignAlertList = nil then
     begin
     TelnetCallsignAlertList := TStringList.Create;
     (* Sorted makes the lookup a binary search where the listbox scanned
       linearly; dupIgnore because the file may name a call twice. *)
     TelnetCallsignAlertList.Sorted := True;
     TelnetCallsignAlertList.Duplicates := dupIgnore;
     end;

  (* EMPTIED ON EVERY RELOAD. TelnetFormShowHandler clears the flag and re-reads
    the file on each show, so without this the list would double every time. The
    Win32 version leaked an entire listbox at that point instead. *)
  if not telnet_callsign_alert_list_loaded then
     begin
     TelnetCallsignAlertList.Clear;
     end;

  TelnetCallsignAlertList.Add(AnsiString(FileString));
  telnet_callsign_alert_list_loaded := True;
end;

procedure EnumCLUSTERCOMMANDSTXT(var FileString: string);
begin
  if FileString[1] = ';' then
     begin
     Exit;
     end;
  AppendTelnetPopupMenu(FileString);
end;

initialization
  (* THE CLUSTER TRACE JOINS THE CRASH REPORT, from here rather than from
    uCrashLog -- see TelnetCrashContext for why the arrow points this way. *)
  RegisterCrashContext('DX cluster', @TelnetCrashContext);

  GClusterLock := SyncObjs.TCriticalSection.Create;
  ClusterEvents := TClusterEvents.Create;
  GClusters := TObjectList<TClusterDefinition>.Create(True);
  GSessionCluster := TClusterDefinition.Create;

  { THE TIMERS, off the dialog's WM_TIMER.  Created disabled; nothing starts
    until a session is attempted, so the headless export path never runs one. }
  TelnetTimers := TTelnetTimers.Create;
  TelnetRetryTimer := TTimer.Create(nil);
  TelnetRetryTimer.Enabled := False;
  TelnetRetryTimer.OnTimer := TelnetTimers.RetryTick;
  ClusterLoginTimer := TTimer.Create(nil);
  ClusterLoginTimer.Enabled := False;
  ClusterLoginTimer.OnTimer := TelnetTimers.LoginTick;

  { THE VIEW'S CALLBACKS.  Assigned rather than called directly because
    uTelnetForm's interface uses THIS unit for TelnetStringType -- see its
    header.  This is the only place the two are tied together. }
  TelnetFormOnShow            := @TelnetFormShowHandler;
  TelnetFormOnCommand         := @TelnetFormCommandHandler;
  TelnetFormOnSend            := @TelnetFormSendHandler;
  TelnetFormOnMenu            := @TelnetFormMenuHandler;
  TelnetFormOnMenuAction      := @TelnetFormMenuActionHandler;
  TelnetFormOnConsoleDblClick := @TelnetFormConsoleDblClickHandler;
  TelnetFormSpecialCallOfRow  := @TelnetFormSpecialCallOfRowHandler;
  TelnetFormOnSpecialCall     := @TelnetFormSpecialCallHandler;
  ClusterClient := TDXClusterClient.Create;
  ClusterClient.OnLine         := ClusterEvents.Line;
  ClusterClient.OnPendingText  := ClusterEvents.PendingText;
  ClusterClient.OnConnected    := ClusterEvents.Connected;
  ClusterClient.OnDisconnected := ClusterEvents.Disconnected;

finalization
  // Destroy stops the reader and closes the socket; do it before the events
  // object goes, or a line arriving during teardown would call into freed code.
  ClusterClient.Free;
  // AND BEFORE THE OBJECT IS FREED, drop any drain still queued against it --
  // the reader can have queued one on its way out, and an async call into a
  // freed method is a crash with no useful stack.
  if Application <> nil then
     begin
     Application.RemoveAsyncCalls(ClusterEvents);
     end;
  ClusterEvents.Free;
  GClusterQueue := nil;
  FreeAndNil(GClusterLock);
  FreeAndNil(TelnetRetryTimer);
  FreeAndNil(ClusterLoginTimer);
  FreeAndNil(TelnetTimers);
  FreeAndNil(GSessionCluster);
  FreeAndNil(GClusters);

end.

