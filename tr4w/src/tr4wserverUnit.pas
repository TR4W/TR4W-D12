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
unit tr4wserverUnit;
{$I tr4w.inc}
{$IMPORTEDDATA OFF}
interface

uses
  SysUtils,
  uFileText,     // RenameFileTo -- the old flat log is set aside through the write owner
  (* WINDOWS AND WINSOCK2 ARE GONE FROM THIS UNIT (2026-09-08).

    The note that stood here recorded, on 2026-09-06, that there was not one
    live Win32 API CALL left in this unit or in tr4wserver.lpr -- every
    `Windows.` the compiler could see was inside a comment -- and that what
    still dragged both units in was a handful of TYPE names. That is now done,
    and each was its own kind of nothing:

      TClientHandle        the client's identity, 20 sites. IT WAS NEVER A SOCKET:
                     the server's networking has been Indy for some time, and
                     every one of these values is passed straight to
                     uServerNet.SendToClient, whose parameter is a Cardinal.
                     So the type name outlived the socket by a whole
                     rewrite. It is TClientHandle now -- an alias for
                     Cardinal, declared here, named for what it holds. A
                     rename, not a port, exactly as the old note predicted.
      HWND           ApplicationHandle, which was the message box's parent.
                     MessageDlg does not need one, so this goes with it.
      SYSTEMTIME     inside a protocol record -- on the WIRE between stations.
                     VC declares a layout-identical version off Windows; this
                     unit should use that, not its own.
      sockaddr_in,
      POverlapped,
      BOOL           leftovers of bind() and TransmitFile, both deleted. Dead
                     declarations, and they can simply go.

    Removing the two uses entries is therefore a real piece of work rather than
    a line edit, and it is written down here rather than half-done. *)
  VC,
  uNetFraming,  // NetMessageSize -- the one size table the client parses with
  uNetHello,    // THelloMessage, JudgeProtocol -- the first message on every link
  uWireQso,         // TWireValues -- a QSO as the columns of its row
  uQsoColumns,      // QsoWireColumns -- the wire's column list
  uServerWireStore, // the server log: its own SQLite database (design 13)
  uServerWireFrames,// what the server decides about one wire QSO message (a leaf, tested)
  uServerLogHealth, // what the operator and the stations are told when the log cannot be written
  Log4D,       // server logging: InitServerLogger / logger, restored from the fork
  Version,      // TR4WSERVER_CURRENTVERSION, used by FullServerVersion below
  TF,
  uComputerID,   // the station-id rule, kept away from the sockets so it can be tested
  Classes,       // TStringList -- the client list is built and handed over whole
  uServerNet,    // the transport: Indy, not WSAAsyncSelect
  IdStack,       // GStack.LocalAddress -- the IP readout
  Dialogs,       // MessageDlg -- was MessageBoxW
  LCLType,       // MB_YESNO, IDYES, IDNO, IDOK -- was the Windows unit
  Controls,      // mrYes -- the modal results MessageDlg answers with
  Forms,         // Application.QueueAsyncCall -- the full-disk dialog (issue 314)
  utils_text,   // SetCharBuffer -- a fixed AnsiChar field through its own bounds
  uAppPaths,     // LogFilePath -- where a written file goes, per platform
  uLogConfig,    // CreateTR4WLogLayout -- the same timestamps the client writes
  uServerForm;   // the readouts, by name instead of by control number
type
   (* THE CLIENT'S IDENTITY, as uServerNet hands it out.

     Was WinSock2's TClientHandle, which it has not been since the server moved to
     Indy -- uServerNet.SendToClient takes a Cardinal and always did. Naming
     it here says what it is and takes WinSock2 out of a unit that has no
     socket in it. *)
   TClientHandle = Cardinal;

   (* The server log is uServerWireStore's (a SQLite database) since protocol 5. *)

(* SIX DECLARATIONS FROM THE PRE-INDY SERVER, ALL UNUSED, DELETED 2026-09-08.

  _TRANSMIT_FILE_BUFFERS and its three aliases, TAcceptEx, and a commented-out
  AcceptEx prototype -- scaffolding for an overlapped-I/O accept loop that was
  never written. Nothing referenced any of them: the one variable of the record
  type, Server_TRANSMIT_FILE_BUFFERS, was declared and never read or written,
  and the AcceptEx variable that TAcceptEx existed for is itself commented out.

  They were not free. Between them they named TClientHandle, POverlapped, BOOL and
  DWORD, which is what held `uses Windows, WinSock2` in a unit whose actual
  networking has been Indy for some time. Deleting them takes both imports out
  -- so this is a dependency the compiler was enforcing on behalf of code that
  does not exist.

  Indy declares its own TRANSMIT_FILE_BUFFERS in IdWinsock2 if anyone ever
  needs it. *)

type
  TServerLogArray = packed record
    slaCID: Byte;
    slaID1: Word;
    slaID2: Cardinal;
    slaAddress: Word;
    slaQSOTime: SYSTEMTIME;
  end;

//  ServerLogArray = array of ContestExchange;
//  ServerLogArrayPtr = ^ServerLogArray;

type
  TClientEntry = packed record
    clSerialNumber: integer;
    clSocket: Cardinal;
    clIPAdr: array[0..15] of AnsiChar;
    clName: array[0..31] of AnsiChar;

    clSerialNumberStatus: TSerialNumberType;
    clConnectedToTelnet: boolean;
    clID: AnsiChar;
    (* NETWORK PROTOCOL 2.  clHelloSeen: this connection has sent its HELLO, so
      anything else from it is now allowed.  clHello: the last HELLO it sent
      that the server ACCEPTED (clHello.hmID is NET_HELLO_ID once there is
      one) -- kept so a station that joins later is told what everyone else
      announced.  Both are cleared with the rest of the slot when it is
      reused. *)
    clHelloSeen: boolean;
    clHello: THelloMessage;
  end;

type
  DebugMessageType =
    (
    dmSpotViaNet,
    dmRX,
    dmTX,
    dmRun,
    dmDisc,
    dmMF,
    dmRXDisc,
    dmQSOInfo,
    dmList,
    dmAccept,
    dmTransmitFile,
    dmLogInfo,
    dmPass,
    dmStationStatus,
    dmDXSpot,
    dmParam,
    dmIntercom,
    dmEditQSO,
    dmClearLogs,
    dmClearDupeSheet,
    dmSeverLogChanged,
    dmMessage,
    dmTR4W,
    dmROLQ,
    dmHello
    );

const
  (* DebugMessagesArray WAS HERE -- a PAnsiChar spelling for each
    DebugMessageType. Nothing read it; rg and grep both find only its own
    declaration. The ENUM stays, and so does the `mt` every send passes -- but
    NOTHING READS THE TAG any more: its one reader, WriteToServerDebugFile,
    never compiled and was deleted (2026-09-15). Dropping the parameter from
    the call sites is its own change. *)

  // TransmitFile flag from MSWSOCK.  Was supplied by the vendored WinSock2.pas;
  // the RTL's Winapi.WinSock2 does not declare the MSWSOCK extensions, and
  // TransmitFile itself is already loaded here as a function pointer.
  TF_DISCONNECT                         = $01;

  _TR4WSERVER                           = 'TR4WSERVER';
  _TR4WSERVERINIFILE                    = 'TR4WSERVER.INI';

  tsIPADDRESS                           = 106;
  tsCLIENTS                             = 110;
  MAXCLIENTS                            = 26;
  FullServerVersion                     = _TR4WSERVER + ' ' + TR4WSERVER_CURRENTVERSION;
//  MAXSERIALNUMBER                       = 20000;
var
//  SerialsNumber                         : array[1..MAXSERIALNUMBER] of TSerialNumberType;

  MSWSOCKLoaded                         : boolean = False;
  SerialNumberLockoutEnable             : boolean = False;
//  tGetLogTimeout                        : integer = 50;
  lpdwBytesReceived                     : DWORD;
  ServerMessagePtr                      : TServerMessagePtr;
  ServerMessage                         : TServerMessage = (smID: NET_SERVERMESSAGE_ID);
{
  ServerMF                              : MultsFrequencies =
    (
    (1810000, 3550000, 7040000, 14070000, 21070000, 28070000),
    (0000000, 0000000, 0000000, 00000000, 00000000, 00000000),
    (1890000, 3680000, 7100000, 14110000, 21160000, 28505000)
    );
}
//  NetMF                                 : NetMultsFrequencies = (mfID: NET_MULTSFREQUENCIES_ID);


//  AcceptEx                              : TAcceptEx;

//  LogArrayPtr                           : ServerLogArray;
  ServerLogFileInformation             : TLogFileInformation = (liID: NET_LOGCOMPARE_ID);

  SENDTR4W                              : array[0..3] of AnsiChar = 'TR4W';
  PASSTR4W                              : array[0..3] of AnsiChar = 'PASS';

  ServerSyncMode                        : boolean;
  (* SET BY ProcessClientBuffer WHEN THE CONNECTION IT WAS PARSING MUST BE
    CLOSED -- a first message that was not HELLO, or a protocol the server does
    not speak -- and read, then cleared, by the caller (uServerNet.SyncParse).
    A flag rather than a Disconnect from here: the engine runs on the main
    thread and the connection belongs to its own. *)
  DropRequested                         : boolean = False;

  TempLongBool                          : LongBool;
  CorrectPortNumber                     : LongBool;

  answer                                : array[1..2] of AnsiChar;
  ClientsSoocketsArray                  : array[1..MAXCLIENTS] of TClientEntry;
  (* 131072: a whole maximum wire frame (6 + 60000) always fits beside the tail
    of the previous read (protocol 5, design 13.7). *)
  ServerBuffer                          : array[0..NET_RECEIVE_BUFFER_SIZE - 1] of AnsiChar;
  (* OFFLINE QSOs stored in the run being held, whose ACK waits for the commit:
    sent only after the store's Release returned True (13.6 rule 11). *)
  (* The replies a held run of OFFLINE rows owes after its commit. *)
  OfflineReplies                        : TWireReplyRun = nil;
  tr4wServerPassword                    : array[0..010] of AnsiChar;
  (* The message-only window that receives WM_SOCK_*. Owned by the program
    (tr4wserver.lpr); declared here because RunServer and RunSyncListener are
    the ones that name it in WSAAsyncSelect. Goes when Indy lands. *)
  ServerLogFileName                     : array[0..255] of AnsiChar;
//  MultsFrequenciesFileName              : array[0..255] of Char;
  DisplayBuffer                         : array[0..063] of AnsiChar;

  (* FOUR MORE PRE-INDY LEFTOVERS, DELETED 2026-09-08: client_addr, mysaddr
    (both sockaddr_in), net_mywsadata and myhostent. Declared, never read,
    never written -- the address and startup structures of a WinSock server
    that no longer exists. They were the last thing naming WinSock2 here. *)

  (* ApplicationHandle is GONE (2026-09-07).  It held frmServer.Handle and was
    read by NOTHING -- a leftover from when the server WAS a Win32 dialog and
    its socket events were posted to that handle.  It was the last HWND in
    tr4wserver. *)
  (* THE SERVER LOG, BEHIND ONE SEAM (phase P1 of docs/TR4WSERVER_SQLITE_DESIGN.md).

    Was a TFileStream here, with the held-QSO set and the cached CRC beside it
    and thirty-odd operations on it in this unit. All of that is uServerLogStore
    now; this unit only asks. Created by tr4wserver.lpr (CreateServerLogStore)
    once the file name is known, and never freed while the program runs: the
    sync port's connection threads may still ask it for the image. *)
  ServerLogStore                        : TServerWireStore = nil;
  (* ServerTempLogHandle went with them: a THandle initialised to
    INVALID_HANDLE_VALUE and referenced nowhere, which is the last thing in
    this unit that named the Windows unit. *)

  LogArraySize                          : integer;
  ENABLE_TCP_NODELAY                    : integer = 1;
  Bufindex                              : integer;
  nclients                              : integer;

  (* FIVE MORE UNREFERENCED GLOBALS, DELETED 2026-09-08: net_sock_rx,
    net_sock_tx, addrlen, MSWSOCK_DLL and ServerOS. Byte counters for a socket
    this unit no longer owns, the length of a sockaddr_in it never fills, a
    handle for an mswsock.dll it never loads, and a Windows version it never
    reads.

    addrlen is the one worth naming: `SizeOf(sockaddr_in)` in its INITIALISER
    is what kept WinSock2 in the uses clause after every socket call was gone
    -- a dependency held by an expression that is evaluated once, at compile
    time, for a variable nothing looks at. *)
  PortNumber                            : Cardinal;
  (* THE LOG'S WRITE HEALTH (issue 314, review H9). ServerLogFailures counts the
    stores and edits that failed since the server started; ServerLogFailing is
    True from a failed write to the next one that succeeds. The window and the
    stations are told on the TRANSITIONS, and the window shows the count. *)
  ServerLogFailures                     : integer = 0;
  ServerLogFailing                      : boolean = False;
  ServerLogLastError                    : string = '';
  (* appender.WriteFailures as last shown (issue 312). *)
  LogFileFailuresShown                  : integer = 0;
//  SetPointerEvent                       : Cardinal;
  BytesWritten                          : Cardinal;

  logger                                : TLogLogger;
  appender                              : TLogRollingFileAppender;

  LastDisplayedBytesRCVD                : Cardinal = 0;
  LastDisplayedBytesSEND                : Cardinal = 0;

  BytesRCVD                             : Cardinal = 0;
  BytesSEND                             : Cardinal = 0;

  ServerSocket                          : Cardinal;
  ListenerSocket                        : Cardinal;
  ServerThread                          : Cardinal;
  ServerThreadID                        : Cardinal;
  NewClientThread                       : Cardinal;
  NewClientThreadID                     : Cardinal;
  ThreadID                              : Cardinal;
  SendLogTo                             : Cardinal;
(* The server's own WSAAsyncSelect message ids stood here and are GONE
  (2026-09-07), the same way and for the same reason as VC.pas's -- see the
  note there.  The const block went with them; they were all it held. *)

//procedure SortServerLog;
//function SortServerLogArrayShell: boolean;

procedure SendWireReply(s: TClientHandle; const aReply: TWireReply);
procedure SendWireReplies(s: TClientHandle; const aReplies: TWireReplies);
procedure SerialNumbersChanged;
procedure UpdateSerialNumbersStatus(s: TClientHandle; Status: TSerialNumberType);
(* THE ADDRESS TO BIND TO, from TR4WSERVER.INI key BIND ADDRESS.

  EMPTY MEANS EVERY INTERFACE and is the default. A station that must always
  bind to one NIC says so once in the ini; everybody else gets what this server
  has always done.

  READ-ONLY, like every other key in that file -- nothing in this program
  writes it. So the ini decides where the drop-down STARTS and the operator
  decides where it ends up for this session. *)
var
  ServerBindAddress: string = '';

{ Fills the drop-down and preselects ServerBindAddress. Called before the
  server starts, which is why it can be: GetLocalAddresses brings Indy's stack
  up itself rather than needing a live listener. }
procedure ShowBindAddresses;

procedure RunServerThread;
procedure RunServer;
function sSend(s: TClientHandle; var buf; Len: integer; mt: DebugMessageType): integer;
function ServerMessageBox(const Text: string; uType: Cardinal): integer;
procedure InitServerLogger;
procedure ScanLogForSerialsNumbers;
procedure StopServer;
procedure AddSocketToArray(soc: Cardinal; const IP, Name: string);
procedure DeleteSocketFromArray(soc: Cardinal);
procedure SendMessageToClients(From: Cardinal; Count: integer; ToAll: boolean; mt: DebugMessageType);
procedure ProcessClientBuffer(aSocket: Cardinal; aBytes: integer);
procedure DisplayRCVDBytes;
procedure DisplaySENDBytes;
procedure DisplayClients;
(* THE WINDOW'S QSO COUNT, called by the log store whenever the count changes. *)
procedure DisplayServerLogCount(aCount: integer);
(* MAKE THE LOG STORE for the file named in ServerLogFileName and wire its three
  notifications (a write failed, a write worked, the count changed) to the
  routines below. Call once, after the file name is set and before the log is
  initialised. *)
procedure CreateServerLogStore;
//procedure SetServerIcon(Icon: PChar);
(* THE LOG COULD NOT BE WRITTEN (issue 314, review H9), or can be again.
  NoteServerLogFailure counts it, keeps the reason, shows it in the server
  window and, on the FIRST failure of a run, tells every connected station once
  (an intercom line -- the protocol's existing text message, so nothing new on
  the wire and an older station shows it too). NoteServerLogWritten clears the
  state after a success and tells the stations once. A QSO the log could not
  store is still RELAYED: the stations have it, and a station that reconnects
  pushes what the server lacks (the restock), so refusing to relay would only
  take the QSO from the others' dupe and multiplier checks. *)
procedure NoteServerLogFailure(const aReason: string);
procedure NoteServerLogWritten;
(* Compose the window's problem line from the log's write state and from
  tr4wserver.log's own (issue 312: Log4D counts a failed write, it does not
  raise, and this is what reads the count). *)
procedure ShowServerProblems;
(* SAY SO TO EVERY CONNECTED STATION, as the intercom's own line. *)
procedure SendNoticeToStations(const aText: string);
(* THE OLD FLAT FILE, SERVERLOG.TRW, beside the new database: renamed with a
  stamp and said once in the server log (never read, never deleted). Call it
  only after the database opened cleanly. *)
procedure ReportUnusedFlatLog;
(* A WIRE QSO MESSAGE AT ServerBuffer[aAt], handled; returns the bytes it
  occupied (header + payload). *)
function HandleWireFrame(aSocket: Cardinal; aAt: integer): integer;
(* THE END OF A RUN OF OFFLINE QSOs: commit, and only then acknowledge the rows
  the run stored (13.6 rule 11). Safe to call when no run is held. *)
procedure FinishOfflineRun(aSocket: Cardinal);
procedure SendLogFileInformation(s: TClientHandle);
(* True when the log was cleared (the serial numbers are then scanned again). *)
function ClearServerLog: boolean;
procedure SendDisconnectMessage(Client: AnsiChar);
(* True when the id was accepted; False when it was refused (the station has been
  told). *)
function SetComputerID(ID: AnsiChar; s: TClientHandle;
                       const aVersion, aContest: string): boolean;
(* NETWORK PROTOCOL 2 -- see uNetHello. MessageAllowedNow: may this connection
  send a message with this id yet (only HELLO until it has sent one)?
  AcceptHello: judge a HELLO, answer it, record it and tell the others. *)
function ClientSlot(s: TClientHandle): integer;
function MessageAllowedNow(s: TClientHandle; aId: word): boolean;
procedure AcceptHello(s: TClientHandle; const aHello: THelloMessage);
procedure SetStatus(Status: TClientStatus; s: TClientHandle);
procedure SendSpotViaNet(Status: TSendSpotViaNetwork; s: TClientHandle);
function CorrectPassword(s: TClientHandle; BytesReceived: integer): boolean;
//procedure LoadinMultsFrequencies;
//procedure SaveMultsFrequencies;
//procedure SendMFToClients;

implementation

procedure ShowBindAddresses;
var
  addrs: TStringList;
begin
  addrs := TStringList.Create;
  try
     try
        GetLocalAddresses(addrs);
     except
        (* A STACK THAT CANNOT BE ENUMERATED IS NOT A REASON NOT TO START.
          The list is a convenience; binding to all interfaces needs no
          address at all, so the failure is reported and the drop-down offers
          the one entry that always works. *)
        on E: Exception do
           begin
           logger.Warn('[Net] cannot list local addresses (%s): %s',
                       [E.ClassName, E.Message]);
           addrs.Clear;
           end;
     end;

     (* SAY SO WHEN THE PREFERENCE NO LONGER EXISTS. A NIC removed or a DHCP
       lease moved leaves BIND ADDRESS naming something that is not there, and
       the drop-down quietly falls back to all interfaces. Quietly is the
       problem: the operator asked for one interface and would get every one
       of them with nothing said. *)
     if (ServerBindAddress <> '') and (addrs.IndexOf(ServerBindAddress) < 0) then
        begin
        logger.Warn('[Net] BIND ADDRESS %s is not a local address on this ' +
                    'machine -- binding to all interfaces instead',
                    [ServerBindAddress]);
        end;

     SetBindAddresses(addrs, ServerBindAddress);
  finally
     addrs.Free;
  end;
end;

procedure RunServerThread;
begin
  //  ServerThread := CreateThread(nil, 0, @RunServer, nil, 0, ServerThreadID);
  RunServer;
end;

// Restored from the tr4wserver/src fork (commit 60620b2, "TR4WServer logging").
// The D12 string work branched from a copy that predated it, so this and the
// two logging sites below were absent from the copy being modernized -- and
// tr4wserver.lpr calls this at WM_INITDIALOG.
procedure InitServerLogger;
begin
  (* THROUGH uAppPaths, LIKE EVERYTHING ELSE THIS PROGRAM OPENS.

    It was the bare relative name 'tr4wserver.log', which resolves against the
    working directory -- correct on Windows, and wrong on macOS and Linux where
    the application directory is read-only and a written file belongs in the
    user's home. LogFilePath knows which platform it is on; a relative name
    does not. *)
  appender := TLogRollingFileAppender.Create('name',
                 LogFilePath('tr4wserver.log'));

  (* THE CLIENT'S LAYOUT, NOT A SECOND COPY OF THE PATTERN.

    This built its own TLogPatternLayout and never set the dateFormat option,
    so %d fell back to Log4D's default -- ShortDateFormat, which is a DATE AND
    NO TIME. Every line read '8/29/2026 30304 [20516] debug', where the only
    clue to WHEN was a millisecond tick since start (NY4I, 2026-09-06: "the log
    header timestamp is pretty weak"). On a contest server, where the question
    is always "what happened at 0247z", that is close to useless.

    CreateTR4WLogLayout is what the client calls and it sets the option, giving
    '06 Sep 2026 01:30:37.910'. One layout, one place to change it. *)
  appender.Layout := CreateTR4WLogLayout;
  TLogBasicConfigurator.Configure(appender);
  logger := TLogLogger.GetLogger('TR4WServer');
  logger.Level := All;
  logger.Info('TR4WServer starting');
end;

procedure RunServer;
label
  UnSucc;
begin

  DisplayRCVDBytes;
  DisplaySENDBytes;
  DisplayClients;
//  FillChar(ClientsSoocketsArray, SizeOf(ClientsSoocketsArray), 0);

  (* BOTH LISTENERS, IN ONE CALL. This was socket/bind/listen plus a
    WSAAsyncSelect naming a window, and RunSyncListener was the same again on
    PortNumber + 1. Indy owns the accept loop and the per-client threads; the
    reporting on failure is unchanged, and still a message box, because a
    server that cannot listen has nothing else to say. *)
  (* BIND WHERE THE OPERATOR ASKED. Empty is every interface, which is what
    this has always done and is still the default. *)
  if not StartServerNet(PortNumber, PortNumber + 1, GetBindAddress) then
     begin
     goto UnSucc;
     end;

  (* NOTHING TO REPORT HERE ANY MORE. This read GStack.LocalAddress and put it
    in a label -- one address out of several, chosen by the stack, next to a
    listener that was bound to all of them. The drop-down above now says what
    the server is bound to because it is what SET it, and StartServerNet logs
    the same fact. *)

  { ONE state, not two enables kept in step by hand -- see SetServerRunning. }
  SetServerRunning(True);
//  SetServerIcon(IDI_APPLICATION);
//  DisplayClients;
  Exit;
  UnSucc:


end;

(* SHUT THE LISTENERS DOWN AND FORGET THE CLIENTS.

  Was: cancel each client's WSAAsyncSelect, closesocket it, then the same for
  the listening socket. Indy closes the connections when the server goes
  inactive, so what is left here is the engine's own bookkeeping. *)
procedure StopServer;
var
  i: integer;
begin
  StopServerNet;

  for i := 1 to maxclients do
     begin
     ClientsSoocketsArray[i].clSocket := 0;
     end;
  nclients := 0;

  { SAY SO ON SCREEN. This zeroed the client table and told nobody, which did
    not matter while stopping also closed the window -- now that the window
    stays, a stopped server would go on listing stations it no longer has. }
  DisplayClients;

  SetServerRunning(False);
end;

procedure SendMessageToClients(From: Cardinal; Count: integer; ToAll: boolean; mt: DebugMessageType);
var
  i                                     : Cardinal;
  I2                                    : integer;
begin
  for i := 1 to maxclients do
    if ClientsSoocketsArray[i].clSocket <> 0 then
       begin
       if ToAll = False then if ClientsSoocketsArray[i].clSocket = From then Continue;
       I2 := sSend(ClientsSoocketsArray[i].clSocket, ServerBuffer[Bufindex], Count, mt);

       Sleep(0);
       end;
end;

procedure AddSocketToArray(soc: Cardinal; const IP, Name: string);
var
  i                                     : integer;
begin
  for i := 1 to maxclients do
    if ClientsSoocketsArray[i].clSocket = 0 then
       begin
       (* FillChar and StrPLCopy, not ZeroMemory and lstrcpyA.

         The `- 4` is preserved and is not an accident: it skips
         clSerialNumber, which survives a client reconnecting. StrPLCopy also
         BOUNDS the copy, which lstrcpyA did not -- a reverse-DNS name longer
         than 31 characters would have run off the end of clName. *)
       FillChar(ClientsSoocketsArray[i].clSocket, SizeOf(TClientEntry) - 4, 0);
       ClientsSoocketsArray[i].clSocket := soc;
       SetCharBuffer(ClientsSoocketsArray[i].clIPAdr, IP);
       (* THE NAME IS COPIED UNCONDITIONALLY. An `if Name = nil` arm wrote '?'
         here, and it could not be reached: the only caller, uServerNet, cast
         its string with PAnsiChar(AnsiString(...)), and FPC makes even an
         EMPTY AnsiString a non-nil pointer. The '?' that arm meant is
         supplied where the peer is first seen -- uServerNet holds FPeerName
         at '?' until a name resolves -- so the client list shows exactly what
         it showed before. *)
       SetCharBuffer(ClientsSoocketsArray[i].clName, Name);
       inc(nclients);
       Break;
       end;
end;

procedure DeleteSocketFromArray(soc: Cardinal);
var
  b                                     : Byte;
begin
  for b := 1 to maxclients do
    if ClientsSoocketsArray[b].clSocket = soc then
       begin
       ClientsSoocketsArray[b].clSocket := 0;
       SendDisconnectMessage(ClientsSoocketsArray[b].clID);
       dec(nclients);
       Break;
       end;
end;

(* ONE CLIENT'S BYTES, PARSED. EXTRACTED FROM THE DIALOG PROCEDURE, NOT
  REWRITTEN.

  This was the WM_SOCK_NET_RX arm of TR4wServerDlgProc: 190 lines of message
  ids, forwarding rules and log writes, with two labels and four gotos. It is
  the multi-op protocol, nothing in this tree tests it, and the surest way to
  break a contest would be to retype it. So it moved verbatim -- the only edits
  are the two identifiers that used to be dialog-procedure locals (wp is
  aSocket, BytesReceived is aBytes) and the removal of the read itself.

  THE READ IS THE TRANSPORT'S JOB NOW. The arm began by calling sRecv and
  treating <= 0 as a disconnect; Indy reads, and says a connection closed by
  raising rather than by returning zero. See uServerNet.

  RUNS ON THE MAIN THREAD. uServerNet marshals with Synchronize, so every
  routine called from here -- SendMessageToClients, the log writes, the
  readouts -- sees exactly the single-threaded world it always did. That is
  deliberate: Indy gives each client a thread, and letting those threads into
  this would turn a protocol parser into a concurrency problem. *)
procedure ProcessClientBuffer(aSocket: Cardinal; aBytes: integer);
label
  1, CheckBuffer;
var
  StepStart: integer;
  SkipSize: integer;
begin
        Bufindex := 0;
        //            if br mod 5 <> 0 then MessageBox(ApplicationHandle, PChar(IntToStr(br)), 'recv', MB_YESNO or MB_ICONQUESTION or MB_TOPMOST or MB_DEFBUTTON2);

        CheckBuffer:

        StepStart := Bufindex;

        (* THE HOLD ON THE LOG LASTS ONLY ACROSS CONSECUTIVE OFFLINEQSO
          PACKETS (issue 149). Any other message, and the end of the read, sees
          the log exactly as it did before the hold existed. At the top of the
          first pass this also clears a hold an exception left behind. *)
        if PWORD(@ServerBuffer[Bufindex])^ <> NET_WIRE_OFFLINE_ID then
           begin
           FinishOfflineRun(aSocket);
           end;

        (* NETWORK PROTOCOL 2: UNTIL A CONNECTION HAS SENT ITS HELLO, ANYTHING
          ELSE IS A REFUSAL. A 4.x station sends COMPUTERID first and is told
          nothing it could read; it is logged and dropped. Asked before the
          case so no arm below ever runs for an unidentified connection. *)
        if not MessageAllowedNow(aSocket, PWORD(@ServerBuffer[Bufindex])^) then
           begin
           DropRequested := True;
           goto 1;
           end;

        case PWORD(@ServerBuffer[Bufindex])^ of

          NET_HELLO_ID:
            begin
              AcceptHello(aSocket, THelloMessagePtr(@ServerBuffer[Bufindex])^);
              Bufindex := Bufindex + SizeOf(THelloMessage);
              if DropRequested then
                 begin
                 goto 1;
                 end;
            end;

          NET_MESSAGESTATE_ID:
            begin
              SendMessageToClients(aSocket, SizeOf(TMessageState), True, dmMessage);
              Bufindex := Bufindex + SizeOf(TMessageState);
            end;

          NET_STATIONSTATUS_ID:
            begin
              SendMessageToClients(aSocket, SizeOf(TStationState), True, dmStationStatus);
              Bufindex := Bufindex + SizeOf(TStationState);
              if Bufindex = aBytes then goto 1;
            end;

          NET_NETWORKDXSPOT_ID:
            begin
              SendMessageToClients(aSocket, SizeOf(TNetDXSpot), False, dmDXSpot);
              Bufindex := Bufindex + SizeOf(TNetDXSpot);
            end;

          NET_TIMESYN_ID:
            begin
              (* REMOVED 2026-11-03: a station may not set another's clock. An
                older station still sends this packet; it is SKIPPED by its
                frame size, NOT relayed, and not the "not one the server
                handles" warning below. *)
              logger.Debug('[Net] time-sync packet from an older station skipped, not relayed');
              Bufindex := Bufindex + NET_TIMESYN_SIZE;
            end;

          NET_PARAMETER_ID:
            begin
              SendMessageToClients(aSocket, SizeOf(TParameterToNetwork), False, dmParam);
              Bufindex := Bufindex + SizeOf(TParameterToNetwork);
            end;

          NET_INTERCOMMESSAGE_ID:
            begin
              SendMessageToClients(aSocket, SizeOf(TIntercomMessage), True, dmIntercom);
              Bufindex := Bufindex + SizeOf(TIntercomMessage);
            end;

          NET_WIRE_QSO_ID,
          NET_WIRE_EDIT_ID,
          NET_WIRE_OFFLINE_ID:
            begin
              (* PROTOCOL 5: a QSO is id, 4-byte length, sender byte, JSON. What is
                decided about it (store, relay, ACK) is uServerWireFrames; this
                arm sends. It consumes the whole frame whatever the verdict: a
                refused row does not drop the link. *)
              Bufindex := Bufindex + HandleWireFrame(aSocket, Bufindex);
            end;

          NET_WIRE_REPLY_ID:
            begin
              SkipSize := NET_WIRE_HEADER_SIZE +
                          (Ord(ServerBuffer[Bufindex + 2]) or
                           (Ord(ServerBuffer[Bufindex + 3]) shl 8) or
                           (Ord(ServerBuffer[Bufindex + 4]) shl 16) or
                           (Ord(ServerBuffer[Bufindex + 5]) shl 24));
              logger.Warn('[Net] a station sent a server reply message -- skipped');
              Bufindex := Bufindex + SkipSize;
            end;

          NET_CLIENTSTATUS_ID:
            begin
              SetStatus(TClientStatusPtr(@ServerBuffer[Bufindex])^, aSocket);
              inc(Bufindex, SizeOf(TClientStatus));
            end;

          NET_SPOTVIANETWORK_ID:
            begin
              SendSpotViaNet(TSendSpotViaNetworkPtr(@ServerBuffer[Bufindex])^, aSocket);
              inc(Bufindex, SizeOf(TSendSpotViaNetwork));
            end;

          NET_COMPUTERID_ID:
            begin
              SetComputerID(TComputerNetIDPtr(@ServerBuffer[Bufindex])^.ciComputerID, aSocket,
                             '', '');
              Bufindex := Bufindex + SizeOf(TComputerNetID);
            end;
{
          NET_MULTSFREQUENCIES_ID:
            begin
              Move(ServerBuffer[Bufindex + 2], ServerMF, SizeOf(MultsFrequencies));
              SendMFToClients;
              Bufindex := Bufindex + SizeOf(NetMultsFrequencies);
            end;
}
          NET_SERVERMESSAGE_ID:
            begin
              ServerMessagePtr := @ServerBuffer[Bufindex];
              case ServerMessagePtr.smMessage of
{
                SM_CLEARSERVERLOG_MESSAGE:
                  begin
                    if ClearServerLog then SendMessageToClients(aSocket, SizeOf(TServerMessage), True, dmClearLogs);
                  end;
}

                SM_SERIAL_NUMBER_CHANGED:
                  begin
                    if SerialNumberLockoutEnable then
                      UpdateSerialNumbersStatus(aSocket, TSerialNumberType(ServerMessagePtr.smParam));
                  end;

                SM_CLEARALLLOGS_MESSAGE:
                  begin
                    if ClearServerLog then SendMessageToClients(aSocket, SizeOf(TServerMessage), True, dmClearLogs);
                  end;

                SM_CLEAR_DUPESHEET_MESSAGE:
                  begin
                    if ServerLogStore.ClearFlags(wfaSetClearDupesheet) then SendMessageToClients(aSocket, SizeOf(TServerMessage), True, dmClearLogs);
                  end;

                SM_CLEAR_MULTSHEET_MESSAGE:
                  begin
                    if ServerLogStore.ClearFlags(wfaClearMults) then SendMessageToClients(aSocket, SizeOf(TServerMessage), True, dmClearLogs);
                  end;
{
                SM_SORTLOG_MESSAGE:
                  begin
                    if OpenServerLog(slOpenExisting) then
                    begin
                      SortServerLog;
                      CloseServerLog;
                    end;
                  end;
}
                SM_SERVERLOG_CHANGED_MESSAGE:
                  begin
                    SendMessageToClients(aSocket, SizeOf(TServerMessage), False, dmClearLogs);
                  end;

                SM_GETSTATUS_MESSAGE:
                  SendMessageToClients(aSocket, SizeOf(TServerMessage), False, dmClearLogs);

              end;
              Bufindex := Bufindex + SizeOf(TServerMessage);

            end;

        else
          begin
            (* A message the framing table knows (a log-compare packet or a
              take-server-QSO record) but that no client has any business
              sending the server. It is SKIPPED by its size and said so; the
              log-compare sentinel has no size here and is handled below. *)
            SkipSize := NetMessageSize(PWORD(@ServerBuffer[Bufindex])^);
            if SkipSize > 0 then
               begin
               logger.Warn('[Net] message id ' + IntToStr(PWORD(@ServerBuffer[Bufindex])^) +
                 ' is not one the server handles -- skipped, ' + IntToStr(SkipSize) + ' bytes');
               Bufindex := Bufindex + SkipSize;
               end;
          end;

        end;

        if Bufindex >= aBytes then goto 1;

        if PDWORD(@ServerBuffer[Bufindex])^ = NET_LOGINFO_MESSAGE then
        begin
          SendLogFileInformation(aSocket);
          Bufindex := Bufindex + SizeOf(NET_LOGINFO_MESSAGE);
          if Bufindex >= aBytes then goto 1;
        end;

        (* THE CALLER HANDS THIS A BUFFER OF WHOLE MESSAGES (uNetFraming), SO
          EVERY PASS ADVANCES. The old cap of 25 passes silently discarded the
          rest of a burst; what is left to guard against is only a pass that
          advanced nothing, which would otherwise spin for ever. *)
        if Bufindex = StepStart then
           begin
           logger.Error('[Net] the server buffer did not advance at offset ' +
             IntToStr(Bufindex) + ' of ' + IntToStr(aBytes) + ' -- the rest is discarded');
           goto 1;
           end;

        goto CheckBuffer;
        1:
        FinishOfflineRun(aSocket);
        DisplayRCVDBytes;

end;

(* THE FOUR READOUTS. Each was a control NUMBER written straight into the
  Win32 dialog -- 108, 112, 109, 115 -- with the meaning of the number living in
  a .res nobody could open in a designer. They name what they are reporting now
  and uServerForm decides where it appears; see that unit's header. *)

procedure DisplayRCVDBytes;
begin
  (* tr4wserver.log's own write failures (issue 312): Log4D counts them instead
    of raising, and this fires on every receive, so it is the cheap place to
    notice the count has moved. *)
  if (appender <> nil) and (appender.WriteFailures <> LogFileFailuresShown) then
     begin
     LogFileFailuresShown := appender.WriteFailures;
     ShowServerProblems;
     end;
  { Still throttled to whole kilobytes. This fires on EVERY recv, so the guard
    is not cosmetic -- it is why a busy multi-op does not repaint per packet. }
  if (BytesRCVD - LastDisplayedBytesRCVD) < 1024 then Exit;
  SetBytesReceivedKB(BytesRCVD div 1024);
  LastDisplayedBytesRCVD := BytesRCVD
end;

procedure DisplaySENDBytes;
begin
  if (BytesSEND - LastDisplayedBytesSEND) < 1024 then Exit;
  SetBytesSentKB(BytesSEND div 1024);
  LastDisplayedBytesSEND := BytesSEND;
end;

procedure DisplayClients;
var
  i     : integer;
  lines : TStringList;
begin
  (* THE WHOLE LIST AT ONCE. This was LB_RESETCONTENT followed by one
    LB_ADDSTRING per client, built through TF.Format into a shared AnsiChar
    buffer. A TStringList says the same thing and the form assigns it in one
    step, so there is no window in which the list is half-rebuilt. *)
  lines := TStringList.Create;
  try
     for i := 1 to maxclients do
       if ClientsSoocketsArray[i].clSocket <> 0 then
          begin
          lines.Add(Format('%s: %s',
                           [CharBufferText(ClientsSoocketsArray[i].clIPAdr),
                            CharBufferText(ClientsSoocketsArray[i].clName)]));
          end;
     SetClientList(lines);
  finally
     lines.Free;
  end;

  { The count, and the title bar with it -- see SetClientCount. }
  SetClientCount(nclients);
end;

procedure DisplayServerLogCount(aCount: integer);
begin
  SetServerLogQSOs(aCount);
end;

procedure CreateServerLogStore;
begin
  (* CharBufferBytes, NOT CharBufferText. tr4wserver.lpr fills the buffer with
    SetCharBufferBytes(AnsiString(...)) -- system-codepage bytes, copied
    unchanged -- so the read is their inverse. CharBufferText would decode
    them as UTF-8, which is not what was written, and a non-ASCII install
    path would name a file that does not exist. *)
  ServerLogStore := TServerWireStore.Create(QsoWireColumns,
                       string(CharBufferBytes(ServerLogFileName)));
  ServerLogStore.Logger := logger;
  ServerLogStore.OnWriteFailed := NoteServerLogFailure;
  ServerLogStore.OnWritten := NoteServerLogWritten;
  ServerLogStore.OnCountChanged := DisplayServerLogCount;
end;
{
procedure SetServerIcon(Icon: PChar);
begin
  SendMessage(ApplicationHandle, WM_SETICON, ICON_SMALL, LoadIcon(0, Icon));
end;
}
{
procedure CreateServerLog;
var
   I, i2                           : Cardinal;
begin

      begin
         for I := 1 to maxclients do
            if ClientsSoocketsArray[I].clSocket <> 0 then
               begin
                  i2 := Send(ClientsSoocketsArray[I].clSocket, SYNCMESSAGE, SizeOf(SYNCMESSAGE), 0);
                  BytesSEND := BytesSEND + i2;
               end;

      end;
end;
}


(* THE IN-MEMORY BUFFER IS GONE (review H9). It held at most 30 QSOs the log
  could not take, nothing ever wrote it out (WriteContestExchangesBufferToServerLog
  had no caller), and it was lost when the server stopped -- a promise of
  durability that was never kept. A QSO the log cannot take is now reported
  (NoteServerLogFailure) and recovered by the next station to link. *)

procedure ShowServerProblems;
var
  text: string;
begin
  text := '';
  if ServerLogFailing then
     begin
     text := ServerLogProblemText(ServerLogFailures, ServerLogLastError);
     end;
  if (appender <> nil) and (appender.WriteFailures > 0) then
     begin
     if text <> '' then
        begin
        text := text + #13#10;
        end;
     text := text + 'tr4wserver.log not writable (' + IntToStr(appender.WriteFailures) +
             ' lost): ' + ClipReason(appender.LastWriteError, 40);
     end;
  SetServerLogProblem(text);
end;

(* THE OPERATOR IS TOLD WITH A MODAL ERROR (NY4I on issue 314, 2026-11-16: the
  relay stays, "it is a modal error to have the user resolve the disk space
  issue"). Queued, not shown in place: NoteServerLogFailure runs inside the
  handling of a station's QSO, and a modal loop there would hold that packet
  half-processed. *)
type
  TServerLogDialogRelay = class
     Reason: string;
     procedure Show(aData: PtrInt);
  end;

var
  ServerLogDialogRelay: TServerLogDialogRelay = nil;

procedure TServerLogDialogRelay.Show(aData: PtrInt);
begin
  ServerMessageBox('The server log cannot be saved: ' + Reason +
                   #13#10#13#10 +
                   'QSOs are still relayed to the stations, but they are NOT being stored here. ' +
                   'Free some disk space; the stations will be told when saving works again.',
                   MB_ICONWARNING);
end;

procedure NoteServerLogFailure(const aReason: string);
var
  first: boolean;
begin
  inc(ServerLogFailures);
  ServerLogLastError := aReason;
  first := not ServerLogFailing;
  ServerLogFailing := True;
  ShowServerProblems;
  if first then
     begin
     logger.Error('[Log] the server log is NOT SAVING: ' + aReason +
                  ' -- QSOs are still relayed to the stations and are not stored');
     SendNoticeToStations(ServerLogFailureNotice(aReason));
     if ServerLogDialogRelay = nil then
        begin
        ServerLogDialogRelay := TServerLogDialogRelay.Create;
        end;
     ServerLogDialogRelay.Reason := aReason;
     Application.QueueAsyncCall(ServerLogDialogRelay.Show, 0);
     end;
end;

procedure NoteServerLogWritten;
begin
  if not ServerLogFailing then
     begin
     Exit;
     end;
  ServerLogFailing := False;
  ShowServerProblems;
  logger.Warn('[Log] the server log is saving again after ' + IntToStr(ServerLogFailures) +
              ' failed write(s); the QSOs it missed are not in it until a station links and pushes them');
  SendNoticeToStations(ServerLogRecoveredNotice);
end;

procedure SendNoticeToStations(const aText: string);
var
  packet: TIntercomMessage;
  i: integer;
begin
  (* An intercom line holds 79 characters; the texts are built to fit
    (uServerLogHealth) and a longer one is dropped, never cut. *)
  if Length(aText) > SERVER_NOTICE_MAX then
     begin
     logger.Error('[Net] server notice too long (' + IntToStr(Length(aText)) + '), not sent: ' + aText);
     Exit;
     end;
  packet := Default(TIntercomMessage);
  packet.imID := NET_INTERCOMMESSAGE_ID;
  packet.imSender := '#';
  packet.imMessage := ShortString(AnsiString(aText));
  for i := 1 to maxclients do
     begin
     if ClientsSoocketsArray[i].clSocket <> 0 then
        begin
        sSend(ClientsSoocketsArray[i].clSocket, packet, SizeOf(packet), dmIntercom);
        end;
     end;
end;

procedure ReportUnusedFlatLog;
var
  trw, stamped: string;
begin
  trw := ChangeFileExt(string(CharBufferBytes(ServerLogFileName)), '.TRW');
  if not FileExists(trw) then
     begin
     Exit;
     end;
  (* SET ASIDE WITH A STAMP, NEVER DELETED (design D4, NY4I 2026-11-23), and
    only after the database opened cleanly (the caller). The new name stops the
    warning repeating on every start and keeps the file as it was, so it is
    still the rollback for an older server. It is not imported: a flat record
    has no guid, the identity the wire and this store use (design 13.7). *)
  stamped := ChangeFileExt(trw, '') + ' before the server log database ' +
             FormatDateTime('yyyymmdd"T"hhnnss', Now) + '.TRW';
  if FileExists(stamped) then
     begin
     logger.Warn('[Log] ' + trw + ' (the old flat server log) is not used by this server ' +
                 'and could not be set aside: ' + stamped + ' already exists. It is left as it is.');
     Exit;
     end;
  if RenameFileTo(trw, stamped) then
     begin
     logger.Warn('[Log] ' + trw + ' (the old flat server log) is not used by this server ' +
                 '(protocol 5 keeps its log in a SQLite database). It was renamed to ' + stamped +
                 ' and is never read or deleted; QSOs in it reach the new log only when a ' +
                 'station that holds them links and pushes them.');
     end
  else
     begin
     logger.Warn('[Log] ' + trw + ' (the old flat server log) is not used by this server ' +
                 'and could not be renamed; it is left where it is.');
     end;
end;

(* A WIRE QSO MESSAGE: header (id, 4-byte length), sender byte, JSON. The frame
  is whole (uNetFraming); its payload is copied out by index, judged and stored
  by uServerWireFrames.ProcessWireFrame, and this routine does the SENDING.

  A RELAYED FRAME IS RE-STAMPED: its sender byte is replaced by the ordinal
  from the HELLO the server ACCEPTED for this connection, so the receivers'
  contest judge and own-echo test never trust what a station wrote about
  itself. A connection with no accepted HELLO (refused for its computer id, which
  leaves it connected but unidentified) has its QSO frames refused: logged, not
  stored, not relayed. *)
function HandleWireFrame(aSocket: Cardinal; aAt: integer): integer;
var
  id: word;
  declared: integer;
  payload: TBytes;
  i, slot: integer;
  outcome: TWireFrameOutcome;
  mt: DebugMessageType;
begin
  id := Word(Ord(ServerBuffer[aAt])) or (Word(Ord(ServerBuffer[aAt + 1])) shl 8);
  declared := Ord(ServerBuffer[aAt + 2]) or (Ord(ServerBuffer[aAt + 3]) shl 8) or
              (Ord(ServerBuffer[aAt + 4]) shl 16) or (Ord(ServerBuffer[aAt + 5]) shl 24);
  Result := NET_WIRE_HEADER_SIZE + declared;

  slot := ClientSlot(aSocket);
  if (slot = 0) or (ClientsSoocketsArray[slot].clHello.hmID <> NET_HELLO_ID) then
     begin
     logger.Warn('[Net] a QSO message (id %d) from a connection with no accepted HELLO: ' +
                 'refused, not stored, not relayed', [id]);
     Exit;
     end;

  SetLength(payload, declared);
  for i := 0 to declared - 1 do
     begin
     payload[i] := Ord(ServerBuffer[aAt + NET_WIRE_HEADER_SIZE + i]);
     end;

  outcome := ProcessWireFrame(ServerLogStore, QsoWireColumns, id, payload);
  case outcome.Level of
     wlInfo: logger.Info(outcome.Detail);
     wlWarn: logger.Warn(outcome.Detail);
     wlError: logger.Error(outcome.Detail);
  else
     logger.Debug(outcome.Detail);
  end;

  if outcome.RunFailed then
     begin
     (* The whole held run was rolled back: everything it owed is "not
       stored", and goes before this row's own reply. *)
     if OfflineReplies <> nil then
        begin
        SendWireReplies(aSocket, OfflineReplies.Take(False));
        end;
     end;
  case outcome.ReplyTiming of
     wrNow:
        begin
        SendWireReply(aSocket, outcome.Reply);
        end;
     wrAfterRelease:
        begin
        if OfflineReplies = nil then
           begin
           OfflineReplies := TWireReplyRun.Create;
           end;
        OfflineReplies.Defer(outcome.Reply);
        end;
  end;
  if outcome.Relay then
     begin
     ServerBuffer[aAt + NET_WIRE_HEADER_SIZE] := AnsiChar(ClientsSoocketsArray[slot].clHello.hmComputerID);
     if id = NET_WIRE_EDIT_ID then
        begin
        mt := dmEditQSO;
        end
     else
        begin
        mt := dmQSOInfo;
        end;
     SendMessageToClients(aSocket, Result, False, mt);
     end;
end;

procedure FinishOfflineRun(aSocket: Cardinal);
var
  committed: boolean;
begin
  if ServerLogStore = nil then
     begin
     Exit;
     end;
  committed := ServerLogStore.Release;
  if (OfflineReplies = nil) or (OfflineReplies.Count = 0) then
     begin
     Exit;
     end;
  if not committed then
     begin
     logger.Error('[Net] the commit of a run of OFFLINE QSOs failed: ' +
                  IntToStr(OfflineReplies.Count) + ' row(s) are answered "not stored"');
     end;
  SendWireReplies(aSocket, OfflineReplies.Take(committed));
end;

(* THE LOG-INFO PACKET (sent on admit) now carries the ROW COUNT in
  liServerLogSize; the contest and checksum fields are 0 (13.7: the whole-log
  CRC32 is retired and the contest travels in the sync stream's header). *)
procedure SendLogFileInformation(s: TClientHandle);
var
  rows: integer;
begin
  rows := ServerLogStore.Count;
  if rows < 0 then
     begin
     Exit;
     end;
  ServerLogFileInformation.liServerLogSize := Cardinal(rows);
  ServerLogFileInformation.liContest := NoContest;
  ServerLogFileInformation.liSeverCRC32 := 0;
  sSend(s, ServerLogFileInformation, SizeOf(TLogFileInformation), dmLogInfo);
end;

(* CLEAR ALL LOGS: a DATED BACKUP COPY of the database FIRST (design D9);
  after it, the delete. A backup that cannot be taken means the log is NOT cleared and the
  stations are not told it was. The contest is forgotten with the rows: the next
  station's HELLO names the contest the log now holds. *)
function ClearServerLog: boolean;
var
  name, backup, why: string;
  rows: integer;
begin
  Result := False;
  rows := ServerLogStore.Count;
  if rows < 0 then
     begin
     (* A log that cannot even be counted cannot be shown to be empty, so it is
       not cleared: Count is -1 for an unreadable store and that used to skip
       the backup and clear anyway. *)
     logger.Error('[Log] clear all logs REFUSED: the log could not be read, so it cannot be backed up');
     SendNoticeToStations('Server log NOT cleared: it could not be read to back it up.');
     Exit;
     end;
  if rows > 0 then
     begin
     name := string(CharBufferBytes(ServerLogFileName));
     backup := ChangeFileExt(name, '') + ' before clear ' +
               FormatDateTime('yyyymmdd"T"hhnnss', Now) + WIRE_STORE_EXTENSION;
     if not ServerLogStore.BackupTo(backup, why) then
        begin
        logger.Error('[Log] clear all logs REFUSED: could not back the log up first (' + why + ')');
        SendNoticeToStations('Server log NOT cleared: it could not be backed up first.');
        Exit;
        end;
     logger.Warn('[Log] clear all logs: the log was copied to ' + backup + ' first');
     end;
  if not ServerLogStore.Clear then
     begin
     Exit;
     end;
  ServerLogStore.ForgetContest;
  ScanLogForSerialsNumbers;
  Result := True;
end;

procedure SendDisconnectMessage(Client: AnsiChar);
var
  i                                     : Cardinal;
begin
  for i := 1 to maxclients do
    if ClientsSoocketsArray[i].clSocket <> 0 then
       begin
       ServerMessage.smMessage := SM_DISCONECT_CLIENT_MESSAGE;
       ServerMessage.smParam := integer(Client);
       sSend(ClientsSoocketsArray[i].clSocket, ServerMessage, SizeOf(ServerMessage), dmDisc);
       Sleep(0);
       end;
end;

var
  (* WHEN EACH LETTER WAS LAST TAKEN OVER from a stale session (GetTickCount64;
    0 = never), for the flap window. Main thread only, like the client array. *)
  IdTakeoverTick                        : array[FIRST_COMPUTER_ID..LAST_COMPUTER_ID] of QWord;

{ Tell one station its id is not available and leave it unidentified.

  IT IS NOT DISCONNECTED HERE.  The socket is the server's only handle on a
  client and tearing it down races the send; the client latches on this message
  and drops itself, which is also what lets it say something useful to the
  operator.  A client that ignores the message stays connected WITHOUT an id,
  which is exactly where every client sits between connecting and announcing --
  so the failure mode is the status quo, not something new. }
procedure RefuseComputerID(s: TClientHandle; ID: AnsiChar; const aWhy: string);
begin
  ServerMessage.smMessage := SM_COMPUTERID_IN_USE_MESSAGE;
  ServerMessage.smParam := Ord(ID);
  sSend(s, ServerMessage, SizeOf(ServerMessage), dmDisc);
  logger.Warn('Refused computer ID %s (%s): %s',
              [ComputerIDLetter(ID), aWhy, 'station left unidentified']);
end;

{ WHAT THIS USED TO BE: three lines that stored the letter and asked nothing.

  The server has held every connected station's id in one array all along, and
  never compared them -- clID was written here and read in exactly ONE other
  place in the whole program, SendDisconnectMessage.  So a second station
  claiming a letter already in use was accepted in silence, and the damage
  landed on the CLIENTS: StatusArray is INDEXED by the id (uNet.pas:331), so the
  two stations become one row on every machine in the network, and three
  separate "is this QSO mine?" tests -- MainUnit, LOGEDIT, and the Cabrillo
  transmitter-id column in PostUnit -- start attributing one station's QSOs to
  the other.  Nothing anywhere reports it and the log looks correctly merged.

  FIRST COME, FIRST SERVED.  The station already holding the id is operating;
  the one that just arrived is not.  Disturbing the wrong one of those in the
  middle of a contest would be worse than the collision. }
function SetComputerID(ID: AnsiChar; s: TClientHandle;
                       const aVersion, aContest: string): boolean;
var
  i                                     : integer;
  mine                                  : integer;
  h                                     : integer;
  now                                   : QWord;
  holderAddress                         : string;
  verdict                               : TTakeoverVerdict;
  taken                                 : TComputerIDSet;
  { Which slot holds each id, so the refusal can name the station that has it.
    An address is worth more to the operator than "some other station". }
  holder                                : array[FIRST_COMPUTER_ID..LAST_COMPUTER_ID] of integer;
begin
  Result := False;
  FillChar(holder, SizeOf(holder), 0);
  mine := ClientSlot(s);

  if mine = 0 then
     begin
     { A socket with no slot.  Nothing to record it against, and refusing it
       would send to a client the server does not believe in. }
     Exit;
     end;

  { WHICH IDS ARE ACTUALLY TAKEN.  Only CONNECTED slots count, and this
    station's own slot is excluded -- DeleteSocketFromArray clears clSocket and
    leaves clID standing, so counting either would refuse a station reclaiming
    the letter it held before its own reconnect.  Locking an operator out of his
    own network would be a worse defect than the one being fixed. }
  taken := [];
  for i := 1 to maxclients do
     begin
     if (i <> mine) and (ClientsSoocketsArray[i].clSocket <> 0) and
        (Ord(ClientsSoocketsArray[i].clID) in
           [FIRST_COMPUTER_ID..LAST_COMPUTER_ID]) then
        begin
        Include(taken, Ord(ClientsSoocketsArray[i].clID));
        holder[Ord(ClientsSoocketsArray[i].clID)] := i;
        end;
     end;

  case JudgeComputerID(ID, taken) of
     cidOutOfRange:
        begin
        RefuseComputerID(s, ID, 'not a letter A..Z');
        Exit;
        end;

     cidInUse:
        begin
        h := holder[Ord(ID)];
        holderAddress := CharBufferText(ClientsSoocketsArray[h].clIPAdr);
        now := GetTickCount64;
        (* THE ONE EXCEPTION TO FIRST COME, FIRST SERVED (NY4I 2026-11-24): the
          server learns a connection is dead only when it reads or writes on it,
          so a station restarted within minutes finds its OWN previous session
          holding its letter. The same peer address (host name, version and
          contest not disagreeing) is the same station: the old session is
          closed as a disconnect and the new claim stands. The same letter taken
          over again inside the flap window is two live stations sharing an
          address, and is refused as before. Parity with TR4WServerPy's
          _claim_computer_id (uComputerID holds the rule and its tests). *)
        verdict := JudgeTakeover(
           IsSameStation(CharBufferText(ClientsSoocketsArray[mine].clIPAdr),
                         holderAddress,
                         CharBufferText(ClientsSoocketsArray[mine].clName),
                         CharBufferText(ClientsSoocketsArray[h].clName),
                         aVersion,
                         HelloAppVersion(ClientsSoocketsArray[h].clHello),
                         aContest,
                         HelloContestId(ClientsSoocketsArray[h].clHello)),
           IdTakeoverTick[Ord(ID)], now);
        case verdict of
           tvNotSameStation:
              begin
              RefuseComputerID(s, ID, 'already held by ' + holderAddress);
              Exit;
              end;

           tvFlap:
              begin
              RefuseComputerID(s, ID, Format(
                 'two stations on %s are using the same ID; it was already ' +
                 'taken over within %d s',
                 [holderAddress, ID_TAKEOVER_FLAP_WINDOW_MS div 1000]));
              Exit;
              end;
        end;

        IdTakeoverTick[Ord(ID)] := now;
        logger.Info('Computer ID %s taken over from the stale session of %s',
                    [ComputerIDLetter(ID), holderAddress]);
        DropStaleClient(ClientsSoocketsArray[h].clSocket);
        end;
  end;

  ClientsSoocketsArray[mine].clID := ID;
  logger.Debug('Computer ID %s accepted for client %d',
               [ComputerIDLetter(ID), mine]);
  Result := True;
end;

(* WHICH SLOT OF ClientsSoocketsArray IS THIS CONNECTION, or 0.  One lookup for
  the code written with protocol 2; the older loops of the same shape (SetStatus,
  DeleteSocketFromArray) are left as they were. *)
function ClientSlot(s: TClientHandle): integer;
var
  i                                     : integer;
begin
  Result := 0;
  for i := 1 to maxclients do
     begin
     if ClientsSoocketsArray[i].clSocket = s then
        begin
        Result := i;
        Exit;
        end;
     end;
end;

function MessageAllowedNow(s: TClientHandle; aId: word): boolean;
var
  slot                                  : integer;
begin
  Result := True;
  slot := ClientSlot(s);
  if (slot = 0) or (aId = NET_HELLO_ID) or ClientsSoocketsArray[slot].clHelloSeen then
     begin
     Exit;
     end;

  Result := False;
  logger.Warn('[Net] %s: first message was not HELLO (id %d): a 4.x client? ' +
              'Connection dropped.',
              [CharBufferText(ClientsSoocketsArray[slot].clIPAdr), aId]);
end;

(* A HELLO, JUDGED, ANSWERED, RECORDED AND PASSED ON.

  The order is deliberate. The protocol is judged first, because a station that
  speaks another protocol cannot be told anything else. The server's own HELLO
  is sent BEFORE the computer id is judged, so a station refused for its id has
  already seen which protocol it is talking to. The id is judged by the rule
  the COMPUTERID message always used. Only an ACCEPTED hello is kept and
  passed on, so a refused station never appears to the others.

  The server reads no contest from it. It stores the text and relays it. *)
procedure AcceptHello(s: TClientHandle; const aHello: THelloMessage);
var
  slot, i                               : integer;
  first                                 : boolean;
  reply                                 : THelloMessage;
begin
  slot := ClientSlot(s);
  if slot = 0 then
     begin
     Exit;
     end;

  if JudgeProtocol(NET_PROTOCOL_VERSION, aHello.hmProtocol) <> pvSame then
     begin
     ServerMessage.smMessage := SM_PROTOCOL_MISMATCH_MESSAGE;
     ServerMessage.smParam := NET_PROTOCOL_VERSION;
     sSend(s, ServerMessage, SizeOf(ServerMessage), dmDisc);
     logger.Warn('[Net] %s: refused, it speaks network protocol %d (version %s) ' +
                 'and this server speaks %d. Connection dropped.',
                 [CharBufferText(ClientsSoocketsArray[slot].clIPAdr),
                  aHello.hmProtocol, HelloAppVersion(aHello), NET_PROTOCOL_VERSION]);
     DropRequested := True;
     Exit;
     end;

  first := not ClientsSoocketsArray[slot].clHelloSeen;
  ClientsSoocketsArray[slot].clHelloSeen := True;

  if first and BuildHello(NET_PROTOCOL_VERSION, 0, TR4WSERVER_CURRENTVERSION, '', reply) then
     begin
     sSend(s, reply, SizeOf(reply), dmHello);
     end;

  if not SetComputerID(AnsiChar(aHello.hmComputerID), s,
                       HelloAppVersion(aHello), HelloContestId(aHello)) then
     begin
     Exit;
     end;

  ClientsSoocketsArray[slot].clHello := aHello;

  (* THE SERVER HOLDS ONE CONTEST (13.7 ruling 4): the first accepted station's
    announced id is recorded in the log's meta and never changed until the log is
    cleared. The server still judges nothing; a station compares it at catch-up. *)
  if (ServerLogStore <> nil) and ServerLogStore.RememberContest(HelloContestId(aHello)) then
     begin
     logger.Info('[Log] this server''s log is for contest "%s" (the first station''s HELLO)',
                 [HelloContestId(aHello)]);
     end;

  (* A STATION ON ANOTHER BUILD THAN THIS SERVER IS REPORTED, NOT REFUSED
    (issue 120 item 4; NY4I: "Clients should all be same version as server or
    report it"). The server is built from the same tree, so it compares the
    station's program version with its own. One line per accepted HELLO; the
    protocol (JudgeProtocol above) alone decides who may talk. *)
  if JudgeAppVersion(TR4W_CURRENTVERSION_NUMBER, HelloAppVersion(aHello)) = avDiffers then
     begin
     logger.Error('[Net] station %s runs TR4W %s but this server was built from ' +
                  'TR4W %s: all stations should run the same version',
                  [ComputerIDLetter(AnsiChar(aHello.hmComputerID)),
                   HelloAppVersion(aHello), TR4W_CURRENTVERSION_NUMBER]);
     end;
  logger.Info('[Net] station %s hello: protocol %d, version %s, contest "%s"',
              [ComputerIDLetter(AnsiChar(aHello.hmComputerID)), aHello.hmProtocol,
               HelloAppVersion(aHello), HelloContestId(aHello)]);

  for i := 1 to maxclients do
     begin
     if (i = slot) or (ClientsSoocketsArray[i].clSocket = 0) then
        begin
        Continue;
        end;

     if first and (ClientsSoocketsArray[i].clHello.hmID = NET_HELLO_ID) then
        begin
        sSend(s, ClientsSoocketsArray[i].clHello, SizeOf(THelloMessage), dmHello);
        end;

     if ClientsSoocketsArray[i].clHelloSeen then
        begin
        sSend(ClientsSoocketsArray[i].clSocket, ClientsSoocketsArray[slot].clHello,
              SizeOf(THelloMessage), dmHello);
        end;
     end;
end;

procedure SetStatus(Status: TClientStatus; s: TClientHandle);
var
  i                                     : integer;
begin
  for i := 1 to maxclients do
    if ClientsSoocketsArray[i].clSocket = s then
       begin
       ClientsSoocketsArray[i].clConnectedToTelnet := Status.csTelnet;
       Break;
       end;
end;

procedure SendSpotViaNet(Status: TSendSpotViaNetwork; s: TClientHandle);
var
  i                                     : integer;
begin
  for i := 1 to maxclients do
    if ClientsSoocketsArray[i].clConnectedToTelnet then
      if ClientsSoocketsArray[i].clSocket <> s then
         begin
         sSend(ClientsSoocketsArray[i].clSocket, Status, SizeOf(Status), dmSpotViaNet);
         Break;
         end;
end;

function CorrectPassword(s: TClientHandle; BytesReceived: integer): boolean;
var
  i                                     : integer;
  Offset                                : integer;
begin
  Offset := 0;
  if BytesReceived > 10 then
     begin
     (* The two tags were read as integers (542393671 and 1397965136); they
       are the slices 'GET ' at byte 0 and 'PASS' at byte 6, which is what the
       integers spelled. Pointer audit 3.4; the slices are pinned in
       uTestUtilsText. *)
     if (CharBufferSlice(ServerBuffer, 0, 4) = 'GET ') and
        (CharBufferSlice(ServerBuffer, 6, 4) = 'PASS') then
        begin
        Offset := 11;
        end;
     end;
  Result := False;
  for i := 0 to 9 do
    if ServerBuffer[i + Offset] <> tr4wServerPassword[i] then
       begin
       sSend(s, PASSTR4W, SizeOf(PASSTR4W), dmPass);
       Exit;
       end;
  Result := True;
end;

(* THE WIRE WRITE, THROUGH INDY. Was WinSock's Send() on a raw handle; the
  handle is still how the engine names a client, and uServerNet turns it back
  into a connection. Everything else here -- the byte accounting and the
  readout -- is unchanged. *)
function sSend(s: TClientHandle; var buf; Len: integer; mt: DebugMessageType): integer;
begin
  Result := SendToClient(s, buf, Len);
  BytesSEND := BytesSEND + DWORD(Result);
  DisplaySENDBytes;
end;

(* THE REPLY TO ONE QSO MESSAGE (protocol 7), to its sender only. *)
procedure SendWireReply(s: TClientHandle; const aReply: TWireReply);
var
  packet: TBytes;
begin
  packet := BuildWireReply(aReply.KindId, aReply.Outcome, aReply.Guid);
  sSend(s, packet[0], Length(packet), dmROLQ);
end;

procedure SendWireReplies(s: TClientHandle; const aReplies: TWireReplies);
var
  i: integer;
begin
  for i := 0 to High(aReplies) do
     begin
     SendWireReply(s, aReplies[i]);
     end;
end;

function ServerMessageBox(const Text: string; uType: Cardinal): integer;
begin
  (* THE LCL'S DIALOG, NOT MessageBoxW.

    uType carried Win32 MB_* flags. Only two shapes were ever used -- a warning
    with OK, and a yes/no question -- so the flag is read for MB_YESNO and
    everything else is an OK box. The result is still IDYES/IDNO/IDOK because
    the callers compare against those. *)
  if (uType and MB_YESNO) = MB_YESNO then
     begin
     if MessageDlg(String(_TR4WSERVER), Text, mtConfirmation, [mbYes, mbNo], 0) = mrYes then
        begin
        Result := IDYES;
        end
     else
        begin
        Result := IDNO;
        end;
     end
  else
     begin
     MessageDlg(String(_TR4WSERVER), Text, mtWarning, [mbOK], 0);
     Result := IDOK;
     end;
end;

procedure ScanLogForSerialsNumbers;
var
  i                                     : Cardinal;
  NextNumberToSend                      : integer;
  MaxSent                               : integer;
begin
  if not SerialNumberLockoutEnable then Exit;
  if not ServerLogStore.MaxNumberSent(MaxSent) then Exit;

  NextNumberToSend := MaxSent + 1;

  for i := 1 to MAXCLIENTS do
     begin
     ClientsSoocketsArray[i].clSerialNumber := NextNumberToSend;
     ClientsSoocketsArray[i].clSerialNumberStatus := sntFree;
     end;
  SerialNumbersChanged;
end;

procedure SerialNumbersChanged;
var
  i                                     : integer;
begin
  if not SerialNumberLockoutEnable then Exit;
  for i := 1 to maxclients do
     begin
     if ClientsSoocketsArray[i].clSocket <> 0 then
       if ClientsSoocketsArray[i].clSerialNumberStatus = sntFree then
          begin
          ServerMessage.smMessage := SM_SERIAL_NUMBER_CHANGED;
          ServerMessage.smParam := ClientsSoocketsArray[i].clSerialNumber;
          sSend(ClientsSoocketsArray[i].clSocket, ServerMessage, SizeOf(ServerMessage), dmROLQ);
          end;
     end;
end;

procedure UpdateSerialNumbersStatus(s: TClientHandle; Status: TSerialNumberType);
var
  i                                     : integer;
begin
  if not SerialNumberLockoutEnable then Exit;
  for i := 1 to maxclients do
     begin
     if ClientsSoocketsArray[i].clSocket = s then
        begin
        ClientsSoocketsArray[i].clSerialNumberStatus := Status;
        Break;
        end;
     end;

  if Status = sntReserved then
     begin
     for i := 1 to maxclients do
        begin
        inc(ClientsSoocketsArray[i].clSerialNumber);
        end;
     end;

  SerialNumbersChanged;

end;

end.
{

Serial number server

N1MM logger supports a single sequence of serial numbers for SO2R, MS, M2 and MM.

The serial number is reserved in
S&P mode when the cursor leaves the callsign field or the Exchange key (F2 default) is sent.
Either through spacing, tabbing, or hitting Enter in ESM or pressing the Exchange key.
This is needed so you can enter calls to check for dupes while not reserving a serial number.
RUN mode as soon as you enter a letter in the call-sign field.
This because on SSB people frequently talk before they type, and they need to see the serial number displayed earlier. A serial number is not assigned in S&P mode until the space bar is pressed, so you can do dupe and check multipliers without committing a serial number to it, by entering it in the callsign field without pressing [Enter] or [Space].
In SO2R and SO2V, doing Alt+W (wipe) after a serial number has been reserved or wipe through QSY will "un-reserve" that number.

Because of the way the serial number server works, there are a couple of cautions:
Serial numbers issued by the second radio may be out of time sequence with those issued by the main one. This occurs because certain program actions cause a serial number to be reserved for the use of a station, and if that station does not use that number until after the other station has made several QSOs, when the log is viewed in chronological order the serial number will appear to be out of order. I don't think there is anything to be done about this.
For similar reasons, depending on operator actions at one or the other station, such as shutting down the program while a number is reserved, there may be some gaps (numbers not issued) when reviewing the final log.
The most important aspects of serial numbering are that the serial sent to a station be correctly logged, and that there be no duplicate serial numbers sent; N1MM logger seems to meet both these criteria.
Sometimes it's possible a number will be skipped when given out but not used (example: QSO not made after all or deleted). Contest committees do accept this behavior!.
The maximum sent number to give is 32767. The maximum receive number is 99999.
 Most sponsors are more interested in serial number accuracy than in serial number time order. If you think about it, it is impossible to guarantee the order of serial numbers in a two radio situation. This assumes that you always log the time when the QSO is added to the log, which is the right time from a rules point of view. i.e. end of contact.
Addendum by Steve, N2IC
Let me say a few words about the way serial numbers are "reserved" in N1MM Logger. For the sake of this discussion, I'll assume that ESM is being used.

When you enter a callsign in the Entry Window, and hit the Enter or Space key, a serial number is reserved and locked-in to that QSO. If it turns out that the QSO is not completed and logged, that serial number is "lost", and will be not used for a subsequent QSO.

This gets to be especially interesting with SO2R and SO2V. Let's say you are running on Radio 1, and search-and-pouncing on Radio 2. You enter a call on Radio 2, and hit the Enter key, reserving a serial number on Radio 2. You get beaten out on Radio 2, and go back to running stations on Radio 1, advancing the serial number beyond the number reserved on Radio 2. A few minutes pass, and you finally work the station on Radio 2. Your log now appears to have non-sequential serial numbers. If you never work that station on Radio 2, the reserved serial number on Radio 2 is lost, and will not be used for any subsequent QSO.

I can't speak for all contest sponsors, but for Sweepstakes and CW/SSB WPX, this is not an issue. There is no problem for these log adjudicators if your serial numbers are out-of-sequence, or if there are missing serial numbers in your log. Your log will be correctly processed. In addition, the N1MM Logger Summary window reports the correct number of successfully completed QSO's.

In summary, stop fretting about out-of-sequence or missing serial numbers. The software is working as designed
}

