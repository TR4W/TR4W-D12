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
unit uRotatorControl;
{$I tr4w.inc}

{
  WHICH ROTATOR TURNS, and how the bytes get out.

  The facade between TR4W and the rotator factory, and it lives in src/ rather
  than inside LOGSTUFF on purpose: src/trdos is proven contest logic, and the
  house rule is to add units beside it rather than grow it.  LOGSTUFF's
  RotorControl becomes a one-line delegation to here -- the same strangler shape
  the radio factory and the CW keyer factory used, where the old entry point
  survives as a name while everything behind it moves.

  TWO THINGS THIS OWNS that the old `case ActiveRotatorType of` could not:

  SELECTION BY BAND.  NY4I: "I could see a case of defining a band to a rotator
  and when we tell the program to turn the rotator for a contact on 20m, it
  knows to turn the Orion rotator but on 40 meters, it turns the Yaesu rotator."
  A rotator definition claims bands; a blank claim means every band.  With one
  rotator defined -- which is nearly everybody -- the answer is always that one,
  and no operator has to learn the feature exists.

  TRANSPORT.  A driver builds bytes and knows nothing about where they go.  Here
  is where a rotator's frame reaches serial or TCP, or a PstRotator heading
  reaches its UDP socket. The factory can test each frame without hardware.

  MIGRATION, and why nothing breaks for an operator who has not opened the new
  page.  If the library is empty, Configure SEEDS one rotator from the legacy
  ROTATOR TYPE and ROTATOR PORT settings.  So an existing station keeps working
  unchanged, the legacy `case` can be deleted rather than kept as a fallback,
  and there is exactly one code path from the start -- which is the thing that
  makes the old path safe to remove instead of leaving two to drift.
}

interface

uses
   SysUtils,
   Generics.Collections,
   uRotatorBase,
   uRadioConfigStore;

type
   TRotatorDestinationStatus = (rdsInvalid, rdsNeedsGrid, rdsReady);

{ Resolve an azimuth or a CTY.DAT callsign/prefix on the main thread.
  aHeading is -1 unless the destination is ready to turn. }
function ResolveRotatorHeading(const aDestination, aStationGrid: string;
   out aHeading: integer): TRotatorDestinationStatus;
function RotatorPathHeading(aHeading: integer; aLongPath: boolean): integer;

{ True when a turn can be routed to a configured rotator or UDP broadcast. }
function RotatorHasRoute(const aBandName: string): boolean;

{ Rebuild the live rotators from the library.  Called at startup and whenever
  the settings are saved.  Seeds from the legacy settings when the library is
  empty -- see the unit header. }
procedure ConfigureRotators(const aStore: TRadioConfigStore);

{ Point whichever rotator serves aBandName.  aBandName is the
  BandStringsArrayWithOutSpaces spelling ('20', '40'); blank means "do not
  care", which matches every rotator that has not claimed specific bands. }
procedure TurnRotator(const aHeading: integer; const aBandName: string);

{ Open the serial port of every live rotator that has one.  Call AFTER
  ConfigureRotators -- the startup order does exactly that (tr4w.lpr:974, then
  LogCfg from :1091). }
procedure OpenRotatorPorts;

{ How many rotators are live.  For the log and for a test. }
function LiveRotatorCount: integer;

(* NOTE ON ConfigureRotators: a call that leaves the active rotator's
  transport settings as they were keeps the live rotator -- its connection, any
  turn still queued, and the last commanded heading. Only a change to what the
  driver or transport actually uses rebuilds it. *)

(* WHERE THE BEAM POINTS NOW, for the band map's sort by beam heading (issue 82):
  the heading the first rotator serving aBandName was last TOLD to reach, or -1
  when there is none (no rotator serves the band, or none has been turned yet).

  It is the commanded heading, not the rotator's own report: not every driver
  can read the azimuth back. The band map's ORDER uses this; its outline
  prefers the report (RotatorReadHeading, issue 405). For the order, a rotator
  turned by hand or by its own
  controller after TR4W's last command is not seen. A turn the TCP link
  dropped is forgotten (-1) unless a newer turn has been issued since. *)
function RotatorBeamHeading(const aBandName: string): integer;

(* STOP AND READBACK, as each driver declares them.  RotatorStop stops every
  live rotator serving the band that can stop.  RotatorPoll is called while the
  rotator window is visible, or the band map is visible in beam order (the
  rate limit is per rotator, so two callers do not double the queries): it
  never blocks, never opens a serial port, and
  asks about once a second.  RotatorReadHeading is what the controller itself
  last reported, or -1 -- never the commanded heading. *)
function RotatorCanStop(const aBandName: string): boolean;
procedure RotatorStop(const aBandName: string);
procedure RotatorPoll(const aBandName: string);
function RotatorReadHeading(const aBandName: string): integer;

(* THE PRE-FILL RULE for the operator window's destination, with its memory.
  Acts only when the call changes, so an operator who clears or edits the box
  is left alone.  True when aNewDestination should replace the box. *)
type
   TRotatorPrefill = record
      LastCall: string;
      AutoText: string;
   end;

function RotatorPrefillDestination(var aState: TRotatorPrefill;
   const aCall, aDestination: string; aEditingPresets: boolean;
   out aNewDestination: string): boolean;

(* A PRESET PUT aText IN THE BOX. It is not the operator's typing, so the next
  call replaces it (and clearing the call clears it), as with an auto-fill. *)
procedure RotatorPrefillPresetShown(var aState: TRotatorPrefill; const aText: string);

(* A TURN THE TCP LINK DISCARDED (it expired, or the link was reconnecting).
  The link calls RotatorTurnDropped on ITS OWN thread; that counts it and hands
  the heading and turn id to the main thread, which shows
  RotatorTurnDroppedNotice on the main window's notice line and, if that turn
  is still the rotator's newest, stops RotatorBeamHeading reporting it. A newer
  turn is never cleared by an older one's drop: the turn id says which is
  which. *)
procedure RotatorTurnDropped(aHeading: integer; aTurnId: int64);
function RotatorTurnDroppedNotice(const aHeading: integer): string;

(* How many drops the links have reported since start. For a test. *)
function RotatorTurnDropCount: integer;

implementation

uses
   utils_text,     // SameTextAscii -- no narrowing at the comparison
   uPortAddress,   // SerialDeviceName -- the one port-name rule
   VC,
   Tree,
   uSerialPort,  // TSerialPort -- the one serial transport, no Win32 here
   uRT21TCP,
   uPstRotatorUdp,  // where PstRotator points, asked over UDP
   LOGSTUFF,     // SendPSTRotorCommand -- the UDP socket, reused not rebuilt
   LOGWIND,      (* ActiveRotatorPort -- ROTATOR PORT is still a CFGCA row.
                   The rotator TYPE left this unit; the PORT has not, and it
                   goes with the port slice *)
   uRotatorRegistry,
   uCallSignRoutines, // ValidCallCharacter
   uCTYDAT,         // ctyGetGrid -- the country and call-area grids
   uGridShape,      // IsGoodLookingGrid
   LogGrid,         // GetBeamHeading
   uUDPBroadcastConfig,
   uUDPBroadcaster,
   uSettingsModel, // Settings.Rotator -- the PstRotator endpoint
   uSpots,         // SpotsList.RequestRepaint -- the band map's beam order
   uAppStrings,    // SRotatorTurnNotSent
   uMainThread,    // RunOnMainThread -- a drop is handed over from the link
   MainUnit;     // logger

type
   { A live rotator: the driver, plus the routing facts the driver must not
     know about. }
   TLiveRotator = class(TObject)
   public
      Driver: TRotatorBase;
      Port: PortType;
      (* THE DEVICE NAME when the ordinal cannot carry it -- /dev/ttyUSB0 --
        and '' otherwise, so a COM port behaves exactly as before.  Read
        through RotatorPortKind / RotatorPortText, never on its own.  Issue
        423; the same split as RadioObject.tCATPortName. *)
      PortName: string;
      Bands: string;
      Name: string;
      RotatorId: string;
      { The heading this rotator was last told to reach.  Kept because the UDP
        path takes a HEADING while a driver produces BYTES -- see SendToRotator.
        Reconstructing it from the payload would work today and would break the
        first time a UDP rotator sent anything but bare digits. }
      LastHeading: integer;
      (* Which turn LastHeading came from: GTurnCounter at that TurnRotator,
        0 before the first. A drop names its turn by this, so only the drop of
        THIS turn may clear LastHeading. *)
      LastTurnId: int64;
      { THE UDP ENDPOINT, on the rotator rather than in a global.

        It was two globals -- Settings.Rotator.IpAddress and Settings.Rotator.UdpPort, fed by
        the PSTROTATOR IP ADDRESS / UDP PORT rows in tr4w.ini -- while the
        rotator LIBRARY had IPAddress and UDPPort on every definition, edited in
        Preferences and saved to tr4w.json. Two owners, and the one the operator
        could see did nothing: ConfigureRotators never carried those two fields
        across, so editing a PstRotator's address in Preferences saved happily
        and changed nothing about where the datagram went.

        Same shape as the band output port: a value with a visible editor and an
        invisible second owner. Holding it here makes the definition the single
        source, and means two PstRotator definitions on different hosts are
        expressible at all -- which a pair of globals could never be. }
      IPAddress: string;
      UDPPort: integer;
      TCPPort: integer;
      TCPLink: TRT21TCPLink;
      (* PstRotator's readback: a thread that asks over UDP and listens on
        the port above the one it sends to.  nil until the first poll. *)
      UDPLink: TPstRotatorUdpLink;
      (* Serial readback: bytes not yet parsed, the last reading and when
        (0 = none), when to ask next, the last poll call, and the first
        unanswered query (0 = none). *)
      RxBuffer: RawByteString;
      Reading: integer;
      ReadingTick: QWord;
      NextQueryTick: QWord;
      LastPollTick: QWord;
      AskedTick: QWord;
      SilenceReported: boolean;
      { 0 means "whatever the driver prefers" -- the store's own wording, and the
        reason a definition need not know that a DCU-1 wants 4800. }
      BaudRate: integer;
      { Whether the "port is not available" line has already been logged.

        The port comes and goes with the hardware -- NY4I: "as soon as I turn the
        rotor controller on, COM3 will come back" -- so the open is retried on
        every send. Without this the log would gain a line per attempt for a
        rotator that is simply switched off, which buries anything real. }
      PortReported: boolean;
      (* THIS ROTATOR'S SERIAL PORT, and it is ITS OWN.

        NY4I, 2026-09-07: "Two rotator boxes cannot share one serial port. [...]
        the individual rotator controller should have its own serial port [...]
        The reason is we can define multiple rotators on unique serial ports and
        then add them to the station profile or keep them both live."

        So a definition names a port and owns it, and defining a second rotator
        means giving it a different one. This replaces two things that both got
        it wrong: CPUKeyer.SerialPortConfigured_Handle[], the CW keyer's array,
        which rotators reached into because it happened to hold open COM ports;
        and a port-keyed table here that briefly replaced it, carrying forward
        a claim from the older code that two rotators might share a line.

        THE CODE ALREADY DISAGREED WITH THAT CLAIM. TRotatorBase.TurnFrame takes
        an azimuth and nothing else -- no driver emits an address byte -- so two
        controllers on one wire would receive identical frames and turn
        together. There was never a way to address the second one.

        nil until the first successful open, which is the state a rotator whose
        controller is switched off spends most of its life in. *)
      Link: TSerialPort;
      { The driver's outlet. A METHOD on the live rotator rather than a closure
        capturing it: same effect, and it names the owner instead of implying it.
        Each driver is handed ITS OWN rotator's SendBytes, which is what stops
        one rotator's frame going out on another's wire. }
      procedure SendBytes(const aBytes: TBytes);
      destructor Destroy; override;
   end;

var
   GLive: TObjectList<TLiveRotator> = nil;
   (* Main thread only: TurnRotator is its one writer. *)
   GTurnCounter: int64 = 0;
   (* Written by link threads, read by tests. *)
   GDropCount: LongInt = 0;
   (* Set first in finalization: a drop reported after it is not handed on,
     and one already queued does nothing when it runs. *)
   GClosed: boolean = False;


procedure SendToRotator(const aLive: TLiveRotator; const aBytes: TBytes); forward;

const
   ROTATOR_QUERY_MS = 1000;
   (* A silent controller is asked less often. *)
   ROTATOR_SILENT_QUERY_MS = 5000;
   ROTATOR_SILENT_AFTER_MS = 5000;
   (* An older reading is not shown. *)
   ROTATOR_READING_LIFE_MS = 3500;

(* WHAT KIND OF PORT this rotator is on -- the name first, as everywhere. *)
function RotatorPortKind(const aLive: TLiveRotator): TPortKind;
begin
   Result := PortKindOf(aLive.PortName, aLive.Port);
end;

(* The port as a log line spells it: the device name when there is one, the
  legacy token otherwise -- which is what every line here printed before. *)
function RotatorPortText(const aLive: TLiveRotator): string;
begin
   if aLive.PortName <> '' then
      begin
      Result := aLive.PortName;
      end
   else
      begin
      Result := PortTypeSA[aLive.Port];
      end;
end;

// Forward for the same reason: SendToRotator retries the open before it
// writes, and the routine that does the opening needs the driver's
// PreferredBaudRate, so it lives further down with the rest of the setup.
function OpenPortFor(const aLive: TLiveRotator): boolean; forward;

destructor TLiveRotator.Destroy;
begin
   (* The rotator owns its port, so it closes it. Nothing else can be holding
     it: a port belongs to exactly one controller. *)
   FreeAndNil(UDPLink);
   FreeAndNil(TCPLink);
   FreeAndNil(Link);
   FreeAndNil(Driver);
   inherited Destroy;
end;

procedure TLiveRotator.SendBytes(const aBytes: TBytes);
begin
   SendToRotator(Self, aBytes);
end;

function PortFromName(const aName: string): PortType;
var
   p: PortType;
begin
   // By NAME, through the same table the rest of the program uses.  An index
   // would re-point at a different port the day the list changes -- the trap the
   // radio store documents and the reason ControlPort is stored as text.
   Result := PortValueFromDeviceName(aName);
   if (Result <> NoPort) and SameTextAscii(SerialDeviceName(Result), Trim(aName)) then
      begin
      Exit;
      end;
   Result := NoPort;
   for p := Low(PortType) to High(PortType) do
      begin
      if SameTextAscii(PortTypeSA[p], aName) then
         begin
         Result := p;
         Exit;
         end;
      end;
end;

function ResolveRotatorHeading(const aDestination, aStationGrid: string;
   out aHeading: integer): TRotatorDestinationStatus;
var
   destination, grid: string;
   countryId: DXMultiplierString;
   character: char;
   heading, parseCode: integer;
begin
   Result := rdsInvalid;
   aHeading := -1;
   destination := UpperCase(Trim(aDestination));
   if (destination = '') or (Length(destination) > CallstringLength) then
      begin
      Exit;
      end;

   if StringIsAllNumbers(destination) then
      begin
      ValChecked(destination, heading, parseCode);
      if (parseCode = 0) and (heading >= 0) and (heading <= 360) then
         begin
         aHeading := heading mod 360;
         Result := rdsReady;
         end;
      Exit;
      end;

   if (destination[1] = '/') or (destination[Length(destination)] = '/') or
      (Pos('//', destination) > 0) then
      begin
      Exit;
      end;
   for character in destination do
      begin
      if not ValidCallCharacter(character) then
         begin
         Exit;
         end;
      end;

   countryId := '';
   grid := ctyGetGrid(destination, countryId);
   if not IsGoodLookingGrid(grid) then
      begin
      Exit;
      end;
   heading := GetBeamHeading(aStationGrid, grid);
   if heading < 0 then
      begin
      Result := rdsNeedsGrid;
      Exit;
      end;
   // The great-circle calculation can round a near-north bearing to 360.
   aHeading := heading mod 360;
   Result := rdsReady;
end;

function RotatorPathHeading(aHeading: integer; aLongPath: boolean): integer;
begin
   Result := aHeading;
   if aLongPath then
      begin
      Result := (aHeading + 180) mod 360;
      end;
end;

{ Does this rotator serve this band? }
function ServesBand(const aClaim, aBandName: string): boolean;
var
   claim: string;
begin
   claim := Trim(aClaim);

   // NO CLAIM MEANS EVERY BAND.  The common station has one rotator and one
   // antenna; making that operator enumerate bands to get the behaviour they
   // already had would be a feature charging rent.
   if claim = '' then
      begin
      Result := True;
      Exit;
      end;

   if Trim(aBandName) = '' then
      begin
      // The caller does not know the band.  A rotator that claimed specific
      // bands cannot be shown to serve this one, so it does not -- better a
      // rotator that does not move than the wrong one that does.
      Result := False;
      Exit;
      end;

   // Space-separated, matched whole: ' 20 ' inside ' 20 15 10 ' hits, and does
   // not also match the '20' inside '220'.
   Result := Pos(' ' + Trim(aBandName) + ' ', ' ' + claim + ' ') > 0;
end;

function RotatorHasRoute(const aBandName: string): boolean;
var
   live: TLiveRotator;
begin
   Result := UDPBroadcaster.Enabled(usRotor);
   if Result or (GLive = nil) then
      begin
      Exit;
      end;
   for live in GLive do
      begin
      if ServesBand(live.Bands, aBandName) then
         begin
         Exit(True);
         end;
      end;
end;

function EnsureTCPLink(const aLive: TLiveRotator): boolean;
begin
   if aLive.TCPLink = nil then
      begin
      if not RotatorTcpEndpointIsValid(aLive.IPAddress, aLive.TCPPort) then
         begin
         if not aLive.PortReported then
            begin
            logger.Warn('[Rotator] "%s" needs a host and TCP port in Preferences > Rotators',
                        [aLive.Name]);
            aLive.PortReported := True;
            end;
         Exit(False);
         end;
      aLive.TCPLink := TRT21TCPLink.Create(Trim(aLive.IPAddress), word(aLive.TCPPort),
                                           RotatorTurnDropped);
      end;
   Result := True;
end;

function EnsureUDPLink(const aLive: TLiveRotator): boolean;
var
   query: TBytes;
   text: RawByteString;
begin
   if aLive.UDPLink = nil then
      begin
      if not PstRotatorUdpEndpointIsValid(aLive.IPAddress, aLive.UDPPort) then
         begin
         if not aLive.PortReported then
            begin
            logger.Warn('[Rotator] "%s" needs a host and a UDP port below 65535 in '
                        + 'Preferences > Rotators to read its heading', [aLive.Name]);
            aLive.PortReported := True;
            end;
         Exit(False);
         end;
      // The driver states the query as bytes; the link sends text.
      query := aLive.Driver.HeadingQuery;
      SetLength(text, Length(query));
      if Length(query) > 0 then
         begin
         Move(query[0], text[1], Length(query));
         end;
      aLive.UDPLink := TPstRotatorUdpLink.Create(Trim(aLive.IPAddress), word(aLive.UDPPort),
                                                 text, aLive.Driver.ParseHeadingReply);
      end;
   Result := True;
end;

(* A write failed: the port went away.  Closing it makes the next COMMAND
  reopen it; a poll never does. *)
procedure CloseFailedPort(const aLive: TLiveRotator; const aReason: string);
begin
   logger.Warn('[uRotatorControl] %s: write to %s failed (%s) -- closing '
               + 'the port; it will be reopened on the next command',
               [aLive.Name, RotatorPortText(aLive), aReason]);
   aLive.Link.Close;
   // Say it again when it comes back.
   aLive.PortReported := False;
   aLive.ReadingTick := 0;
   aLive.RxBuffer := '';
end;

procedure SendToRotator(const aLive: TLiveRotator; const aBytes: TBytes);
begin
   if Length(aBytes) = 0 then
      begin
      Exit;
      end;

   case aLive.Driver.Transport of
      rotUDP:
         begin
         SendPSTRotorCommand(aLive.LastHeading, aLive.IPAddress, aLive.UDPPort);
         Exit;
         end;
      rotTCP:
         begin
         if not EnsureTCPLink(aLive) then
            begin
            Exit;
            end;
         aLive.TCPLink.QueueTurn(aBytes, aLive.LastHeading, aLive.LastTurnId);
         Exit;
         end;
   end;

   // RETRY HERE, because the hardware comes and goes: the port only exists
   // while the controller is powered, and TR4W is usually started first. Opening
   // solely at startup meant an operator who switched the controller on
   // afterwards had to restart the program, with nothing on screen to say why
   // the rotator did not move.
   if not OpenPortFor(aLive) then
      begin
      Exit;
      end;

   (* A WRITE THAT FAILS MEANS THE PORT WENT AWAY, and the handle does not say
     so. Retrying the OPEN only covers a port that was never opened -- power
     the controller off after TR4W has opened it and the port object stays
     open, so every later write goes quietly nowhere and the rotator stops
     turning with nothing to explain it.

     Closing it here is what makes the NEXT send reopen: RotatorPort treats a
     closed port as its cue. Same idea as MaintainSerialLink on the radios --
     an open port is not a working link. *)
   try
      aLive.Link.WriteBytes(aBytes);
   except
      on E: Exception do
         begin
         CloseFailedPort(aLive, E.Message);
         Exit;
         end;
   end;

   // Give the controller a moment before the next heading query.
   aLive.NextQueryTick := GetTickCount64 + ROTATOR_QUERY_MS;

   logger.Trace('[uRotatorControl] %s (%s) on %s, %d bytes',
      [aLive.Name, aLive.Driver.DisplayName, RotatorPortText(aLive),
       Length(aBytes)]);
end;

(* A rotator as a definition describes it, with nothing opened yet. nil for an
  id this build does not have. *)
function BuildLive(const aName, aRotatorId, aPortName, aBands: string;
                   const aIPAddress: string = ''; const aUDPPort: integer = 0;
                   const aBaudRate: integer = 0;
                   const aTCPPort: integer = 0): TLiveRotator;
var
   live: TLiveRotator;
begin
   Result := nil;
   live := TLiveRotator.Create;
   live.RotatorId := aRotatorId;
   live.Name  := aName;
   live.Port  := PortFromName(aPortName);
   (* A NAME ONLY WHEN THE ORDINAL HAS NONE.  PortFromName already resolved
     COMn, 'SERIAL n', NETWORK and the LPT spellings; what is left at NoPort
     with text in it is a device node ('' and 'NONE' come back as ''). *)
   if live.Port = NoPort then
      begin
      live.PortName := DeviceNameFromStoredPort(aPortName);
      end;
   live.Bands := aBands;
   live.Reading := -1;
   // Not turned yet. An object's fields start at zero, which would read as
   // "pointing north" to RotatorBeamHeading.
   live.LastHeading := -1;

   // FALL BACK TO THE LEGACY GLOBALS RATHER THAN TO NOTHING. A definition made
   // before the library carried an endpoint has neither field set, and sending
   // to '' on port 0 would be a silent failure of exactly the kind this change
   // exists to remove. The globals still carry the tr4w.ini value, so an
   // unmigrated station keeps working and says so once in the log.
   live.IPAddress := aIPAddress;
   live.UDPPort   := aUDPPort;
   live.TCPPort   := aTCPPort;
   live.BaudRate  := aBaudRate;

   // Each driver gets ITS OWN rotator's SendBytes, so a driver's frame can only
   // reach that rotator's port.  A shared send would put one rotator's frame on
   // another's wire, which on a two-rotator station is exactly the failure that
   // is hardest to believe.
   //
   // Was an anonymous method capturing `live`; a method pointer says the same
   // thing while naming the owner, and compiles without closures.
   live.Driver := CreateRotator(aRotatorId, live.SendBytes);

   if live.Driver = nil then
      begin
      // An id this build does not have -- an old settings file, or a driver unit
      // dropped from the link.  Reported, not silently skipped: a rotator that
      // simply never moves is the hardest kind of problem to chase.
      logger.Error('[uRotatorControl] rotator "%s" names unknown type "%s" -- it will not turn',
                   [aName, aRotatorId]);
      live.Free;
      Exit;
      end;

   if live.Driver.Transport = rotUDP then
      begin
      if live.IPAddress = '' then
         begin
         live.IPAddress := string(Settings.Rotator.IpAddress);
         end;
      if live.UDPPort = 0 then
         begin
         live.UDPPort := Settings.Rotator.UdpPort;
         end;
      if (aIPAddress = '') or (aUDPPort = 0) then
         begin
         logger.Info('[uRotatorControl] %s has no stored UDP endpoint; using the '
                     + 'legacy %s:%d from tr4w.ini', [aName, live.IPAddress, live.UDPPort]);
         end;
      end;

   Result := live;
end;

(* The baud rate a serial rotator would be opened at. *)
function EffectiveBaud(const aLive: TLiveRotator): integer;
begin
   Result := aLive.BaudRate;
   if Result = 0 then
      begin
      Result := aLive.Driver.PreferredBaudRate;
      end;
end;

(* Whether two rotators would put the same bytes on the same wire. Only what
  the driver's transport uses is compared; name and band claim are routing. *)
function SameConnection(const aOld, aNew: TLiveRotator): boolean;
begin
   Result := SameTextAscii(aOld.RotatorId, aNew.RotatorId);
   if not Result then
      begin
      Exit;
      end;
   case aNew.Driver.Transport of
      rotUDP:
         begin
         Result := SameTextAscii(Trim(aOld.IPAddress), Trim(aNew.IPAddress)) and
                   (aOld.UDPPort = aNew.UDPPort);
         end;
      rotTCP:
         begin
         Result := SameTextAscii(Trim(aOld.IPAddress), Trim(aNew.IPAddress)) and
                   (aOld.TCPPort = aNew.TCPPort);
         end;
   else
      begin
      Result := (aOld.Port = aNew.Port) and
                (aOld.PortName = aNew.PortName) and
                (EffectiveBaud(aOld) = EffectiveBaud(aNew));
      end;
   end;
end;

(* Make aWanted the live set (nil for none). Takes ownership of it. *)
procedure SetLive(aWanted: TLiveRotator);
begin
   if GLive = nil then
      begin
      GLive := TObjectList<TLiveRotator>.Create(True);
      end;

   if (aWanted <> nil) and (GLive.Count = 1) and SameConnection(GLive[0], aWanted) then
      begin
      GLive[0].Name := aWanted.Name;
      GLive[0].Bands := aWanted.Bands;
      aWanted.Free;
      Exit;
      end;

   GLive.Clear;
   if aWanted <> nil then
      begin
      GLive.Add(aWanted);
      end;
end;

function LegacySeed: TLiveRotator;
var
   id: string;
begin
   Result := nil;
   // THE MIGRATION PATH.  An operator who has never opened the Rotators page
   // still has ROTATOR TYPE and ROTATOR PORT from their ini, and must keep
   // working exactly as before.  Seeding one rotator from those means there is
   // ONE code path from the first run -- which is what makes the legacy `case`
   // safe to delete rather than kept alive as a fallback that quietly drifts.
   (* THE SETTING IS ALREADY THE ID. It used to be an enum that this line
     turned back into the string the registry keys on; the setting holds the
     token now, so there is nothing to translate. *)
   (* EXPLICIT AT THE BOUNDARY. This unit compiles with string = AnsiString
     and the property is a UnicodeString, so a bare assignment is one of the
     narrowing conversions the build counts -- and the ratchet caught it. The
     cast is safe because the token comes from a fixed ASCII vocabulary that
     the rotator registry owns and publishes. *)
   id := Trim(AnsiString(Settings.Rotator.RotatorType));
   (* UpperCase RATHER THAN SameText: this unit's `string` is AnsiString and
     SysUtils.SameText takes the wider one, which is a narrowing conversion
     the build counts. Both sides are AnsiString this way. *)
   if (id = '') or (UpperCase(id) = 'NONE') then
      begin
      Exit;
      end;
   (* THE PORT IS THE OS NAME NOW, straight off the setting -- it used to be
     rendered from an ordinal through PortTypeSA, which produced 'SERIAL 7'
     and could not express a device node.

     The legacy seed passes no endpoint on purpose: BuildLive fills it from the
     same globals this path already represents, in one place rather than two. *)
   (* NORMALISED, because an ini written before 2026-09-13 holds 'SERIAL 7'
     and the store holds the OS name.  DeviceNameFromStoredPort translates
     that one case and passes a device node through untouched. *)
   Result := BuildLive('Rotator', id,
           AnsiString(DeviceNameFromStoredPort(Settings.Rotator.Port)), '');
   logger.Info('[uRotatorControl] seeded one %s rotator from the legacy settings', [id]);
end;

procedure ConfigureRotators(const aStore: TRadioConfigStore);
var
   active: integer;
   wanted: TLiveRotator;
begin
   wanted := nil;

   if aStore <> nil then
      begin
      // ONE ROTATOR IS LIVE (NY4I, 2026-08-16: "just one should be active at a
      // time").
      //
      // Every defined rotator used to go live, and TurnRotator turns EVERY one
      // whose band claim matches -- a blank claim matching every band.  So two
      // rotators with blank Bands both received every command, and nothing on
      // screen said so: the Rotators list showed which one you were EDITING,
      // not which one turned.
      //
      // Same shape as the active cluster: chosen by the operator, shown with a
      // tick. BY ID since 2026-08-28 -- the editor rewrites a rotator's Name on
      // every keystroke, so a name could not survive being typed over.
      // The Bands claim still decides whether the ACTIVE one serves the band in
      // play, so the day several rotators on different bands become real work,
      // this is the one place that opens back up.
      active := aStore.IndexOfActiveRotator;

      // NO CHOICE RECORDED -- an existing config, or one written before this
      // existed.  Take the first and SAY SO, rather than falling back to the
      // turn-everything behaviour this replaces.
      if (active < 0) and (aStore.RotatorCount > 0) then
         begin
         active := 0;
         logger.Info('[uRotatorControl] no active rotator chosen; using "%s"',
                     [aStore.Rotator(0).Name]);
         end;

      if active >= 0 then
         begin
         wanted := BuildLive(aStore.Rotator(active).Name,
                 aStore.Rotator(active).RotatorId,
                 aStore.Rotator(active).ControlPort,
                 aStore.Rotator(active).Bands,
                 aStore.Rotator(active).IPAddress,
                 aStore.Rotator(active).UDPPort,
                 aStore.Rotator(active).BaudRate,
                 aStore.Rotator(active).TCPPort);
         end;

      if aStore.RotatorCount > 1 then
         begin
         logger.Info('[uRotatorControl] %d rotator(s) defined, 1 active -- the ' +
                     'others are configured but do not turn',
                     [aStore.RotatorCount]);
         end;
      end;

   if wanted = nil then
      begin
      wanted := LegacySeed;
      end;
   SetLive(wanted);

   logger.Info('[uRotatorControl] %d rotator(s) live', [LiveRotatorCount]);
end;

{ Open this rotator's port if it is not open already.  True when it is
  usable afterwards.

  QUIET ON FAILURE, DELIBERATELY. A missing port used to raise a system-modal
  message box saying only "COM3: The system cannot find the file specified" --
  at startup, naming no device, over whatever the operator was doing. A rotator
  controller that is switched off is a completely ordinary state, not an error
  worth stopping the program for. The log gets one line saying which rotator and
  which port, and the operator finds out from the rotator not turning, which is
  the same way they would find out from a modal they dismissed at start-up. }
function OpenPortFor(const aLive: TLiveRotator): boolean;
var
   baud: integer;
   port: TSerialPort;
begin
   Result := False;
   if (aLive = nil) or (not aLive.Driver.UsesSerialPort) or
      (RotatorPortKind(aLive) = pkNone) then
      begin
      Exit;
      end;

   if (aLive.Link <> nil) and aLive.Link.IsOpen then
      begin
      Result := True;
      Exit;
      end;

   (* A DRIVER THAT USES A SERIAL PORT MUST HAVE ONE.  The guard above tests
     `<> NoPort`, which a port configured as NETWORK satisfies, and the name
     formatter would then have produced 'COM65'.  Refusing and saying so beats
     opening whatever answers to that. *)
   if RotatorPortKind(aLive) <> pkSerial then
      begin
      logger.Error('[Rotator] "%s" needs a serial port and is configured for %s',
                   [aLive.Name, RotatorPortText(aLive)]);
      Exit;
      end;

   baud := aLive.BaudRate;
   if baud = 0 then
      begin
      baud := aLive.Driver.PreferredBaudRate;
      end;
   if baud <= 0 then
      begin
      if not aLive.PortReported then
         begin
         logger.Warn('[Rotator] "%s" needs an explicit baud rate in Preferences > Rotators',
                     [aLive.Name]);
         aLive.PortReported := True;
         end;
      Exit;
      end;

   if aLive.Link = nil then
      begin
      (* One rule, one place -- uPortAddress.  The object outlives any one
        open: it is created once and reopened as the controller comes and
        goes. *)
      aLive.Link := TSerialPort.Create(EffectiveDeviceName(aLive.PortName, aLive.Port));
      end;
   port := aLive.Link;

   try
      (* Data bits come from the driver. The serial protocols use no parity,
        one stop bit, and no flow control.

        DTR AND RTS ASSERTED, deliberately, because the Win32 open used to do it
        for us: it set the DCB's fDtrControl and fRtsControl bits on every port
        it opened. FPC's SerSetParams does not, so passing True here is what
        keeps a controller powered or enabled off one of those lines working.
        Nothing about a rotator protocol wants them, but something on the wire
        might. *)
      port.OpenRaw(baud, aLive.Driver.SerialDataBits, 1, 0, True, True);
      Result := port.IsOpen;
   except
      on E: Exception do
         begin
         Result := False;
         if not aLive.PortReported then
            begin
            // ONCE, not once per attempt.
            logger.Warn('[uRotatorControl] %s: %s is not available -- %s. It '
                        + 'will be opened when it appears.',
                        [aLive.Name, RotatorPortText(aLive), E.Message]);
            aLive.PortReported := True;
            end;
         Exit;
         end;
   end;

   if Result then
      begin
      logger.Info('[uRotatorControl] %s opened on %s at %d baud',
                  [aLive.Name, RotatorPortText(aLive), baud]);
      // Say it again if it goes away and comes back.
      aLive.PortReported := False;
      end;
end;

procedure OpenRotatorPorts;
var
   i: integer;
begin
   { OPEN THE PORTS THE LIVE ROTATORS NAME, which is not what used to happen.

     LogCfg opened exactly one port -- ActiveRotatorPort, the legacy
     single-rotator ini key -- at a baud rate chosen by asking
     `if ActiveRotatorType = DCU1Rotator`. Meanwhile SendToRotator writes to
     CPUKeyer.SerialPortConfigured_Handle[aLive.Port], the port named by the
     DEFINITION. Two consequences, both silent:

       * define a rotator on a different port from the legacy key and the frame
         goes to a handle nobody opened -- no error, no turn;
       * define a SECOND rotator and it could never work at all, because only
         one port was ever opened.

     The library has been able to define many rotators since it landed; this is
     the half that was missing. It also removes the last per-type branch from the
     port-opening path: the driver answers PreferredBaudRate. }
   if GLive = nil then
      begin
      Exit;
      end;

   for i := 0 to GLive.Count - 1 do
      begin
      if (not GLive[i].Driver.UsesSerialPort) or (RotatorPortKind(GLive[i]) = pkNone) then
         begin
         Continue;
         end;

      (* EACH ROTATOR OPENS ITS OWN PORT, and two of them naming the same one
        is a configuration error rather than an arrangement to support: the
        second open fails and says so, once, through OpenPortFor's existing
        report.

        A scan of the earlier rotators for a duplicate port stood here, to stop
        the second open from being attempted at all. It was defending the
        opposite model. The baud rate computed beside it was dead as well --
        OpenPortFor works it out from the same two fields. *)
      OpenPortFor(GLive[i]);
      end;
end;

procedure TurnRotator(const aHeading: integer; const aBandName: string);
var
   i: integer;
   turned: boolean;
begin
   if GLive = nil then
      begin
      Exit;
      end;

   // EVERY rotator that claims this band, not just the first.  A station with
   // two antennas on one band has a reason for both, and picking one silently
   // would be this code deciding something the operator already decided.
   turned := False;
   Inc(GTurnCounter);
   for i := 0 to GLive.Count - 1 do
      begin
      if ServesBand(GLive[i].Bands, aBandName) then
         begin
         // Recorded BEFORE the turn: the send happens inside TurnTo, and the
         // UDP and TCP paths read them from here.
         GLive[i].LastHeading := aHeading;
         GLive[i].LastTurnId := GTurnCounter;
         GLive[i].Driver.TurnTo(aHeading);
         turned := True;
         end;
      end;

   if not turned then
      begin
      logger.Debug('[uRotatorControl] no rotator serves band "%s" -- nothing turned',
                   [aBandName]);
      end
   else if (Settings.BandMap.SortByBeamHeading) and (SpotsList <> nil) then
      begin
      // The band map is ordered by where the beam points, and it has just moved.
      SpotsList.RequestRepaint;
      end;
end;

function RotatorBeamHeading(const aBandName: string): integer;
var
   i: integer;
begin
   Result := -1;
   if GLive = nil then
      begin
      Exit;
      end;
   for i := 0 to GLive.Count - 1 do
      begin
      if ServesBand(GLive[i].Bands, aBandName) and (GLive[i].LastHeading >= 0) then
         begin
         Result := GLive[i].LastHeading;
         Exit;
         end;
      end;
end;

function RotatorTurnDroppedNotice(const aHeading: integer): string;
begin
   if aHeading = RT21_STOP_HEADING then
      begin
      Result := SRotatorStopNotSent;
      Exit;
      end;
   Result := Format(SRotatorTurnNotSent, [aHeading]);
end;

function RotatorCanStop(const aBandName: string): boolean;
var
   live: TLiveRotator;
begin
   Result := False;
   if GLive = nil then
      begin
      Exit;
      end;
   for live in GLive do
      begin
      if ServesBand(live.Bands, aBandName) and live.Driver.Supports(rcStop) then
         begin
         Exit(True);
         end;
      end;
end;

procedure RotatorStop(const aBandName: string);
var
   live: TLiveRotator;
begin
   if GLive = nil then
      begin
      Exit;
      end;
   for live in GLive do
      begin
      if (not ServesBand(live.Bands, aBandName)) or
         (not live.Driver.Supports(rcStop)) then
         begin
         Continue;
         end;
      logger.Info('[uRotatorControl] stop: %s', [live.Name]);
      if live.Driver.Transport = rotTCP then
         begin
         // A turn still queued never goes out, so it is not "last commanded".
         if EnsureTCPLink(live) and live.TCPLink.QueueStop(live.Driver.StopBytes) then
            begin
            live.LastHeading := -1;
            end;
         end
      else if live.Driver.Transport = rotUDP then
         begin
         (* NOT Driver.Stop: that reaches SendToRotator, whose UDP branch sends
           the last HEADING -- a stop would turn the antenna again. *)
         SendPSTRotorStop(live.IPAddress, live.UDPPort);
         live.LastHeading := -1;   // stopped: it is not on its way anywhere
         end
      else
         begin
         live.Driver.Stop;
         end;
      end;
end;

procedure PollSerial(const aLive: TLiveRotator);
var
   data: TBytes;
   chunk: RawByteString;
   heading, i: integer;
   nowMs: QWord;
begin
   // Only a port a turn or startup has already opened.
   if (aLive.Link = nil) or (not aLive.Link.IsOpen) then
      begin
      aLive.ReadingTick := 0;
      Exit;
      end;
   nowMs := GetTickCount64;
   try
      (* 1 ms: takes what has arrived. Zero would mean no timeout at all. *)
      aLive.Link.ReadTimeoutMs := 1;
      data := aLive.Link.ReadBytes(256);
      if nowMs - aLive.LastPollTick > ROTATOR_READING_LIFE_MS then
         begin
         // The window was away: whatever is buffered is old.
         data := nil;
         aLive.RxBuffer := '';
         aLive.AskedTick := 0;
         end;
      aLive.LastPollTick := nowMs;
      if Length(data) > 0 then
         begin
         SetLength(chunk, Length(data));
         for i := 0 to High(data) do
            begin
            chunk[i + 1] := AnsiChar(data[i]);    // byte-exact
            end;
         aLive.RxBuffer := aLive.RxBuffer + chunk;
         if aLive.Driver.ParseHeadingReply(aLive.RxBuffer, heading) then
            begin
            aLive.Reading := heading;
            aLive.ReadingTick := nowMs;
            aLive.AskedTick := 0;
            if aLive.SilenceReported then
               begin
               logger.Info('[uRotatorControl] %s: heading readback restored', [aLive.Name]);
               aLive.SilenceReported := False;
               end;
            end;
         end;
      if (not aLive.SilenceReported) and (aLive.AskedTick <> 0) and
         (nowMs - aLive.AskedTick > ROTATOR_SILENT_AFTER_MS) then
         begin
         logger.Info('[uRotatorControl] %s: no heading reply on %s',
                     [aLive.Name, RotatorPortText(aLive)]);
         aLive.SilenceReported := True;
         end;
      if nowMs >= aLive.NextQueryTick then
         begin
         aLive.Link.WriteBytes(aLive.Driver.HeadingQuery);
         if aLive.AskedTick = 0 then
            begin
            aLive.AskedTick := nowMs;
            end;
         if aLive.SilenceReported then
            begin
            aLive.NextQueryTick := nowMs + ROTATOR_SILENT_QUERY_MS;
            end
         else
            begin
            // A little under the period, so a 500 ms timer asks every second.
            aLive.NextQueryTick := nowMs + ROTATOR_QUERY_MS - 100;
            end;
         end;
   except
      on E: Exception do
         begin
         CloseFailedPort(aLive, E.Message);
         end;
   end;
end;

procedure RotatorPoll(const aBandName: string);
var
   live: TLiveRotator;
   nowMs: QWord;
begin
   if GLive = nil then
      begin
      Exit;
      end;
   for live in GLive do
      begin
      if (not ServesBand(live.Bands, aBandName)) or
         (not live.Driver.Supports(rcReadAzimuth)) then
         begin
         Continue;
         end;
      case live.Driver.Transport of
         rotSerial:
            begin
            PollSerial(live);
            end;
         rotTCP:
            begin
            nowMs := GetTickCount64;
            if (nowMs >= live.NextQueryTick) and EnsureTCPLink(live) then
               begin
               live.TCPLink.RequestHeading;
               live.NextQueryTick := nowMs + ROTATOR_QUERY_MS - 100;
               end;
            end;
         rotUDP:
            begin
            nowMs := GetTickCount64;
            if (nowMs >= live.NextQueryTick) and EnsureUDPLink(live) then
               begin
               live.UDPLink.RequestHeading;
               live.NextQueryTick := nowMs + ROTATOR_QUERY_MS - 100;
               end;
            end;
         end;
      end;
end;

function RotatorReadHeading(const aBandName: string): integer;
var
   live: TLiveRotator;
   heading: integer;
   tick: QWord;
begin
   Result := -1;
   if GLive = nil then
      begin
      Exit;
      end;
   for live in GLive do
      begin
      if (not ServesBand(live.Bands, aBandName)) or
         (not live.Driver.Supports(rcReadAzimuth)) then
         begin
         Continue;
         end;
      heading := live.Reading;
      tick := live.ReadingTick;
      if (live.Driver.Transport = rotTCP) and
         ((live.TCPLink = nil) or (not live.TCPLink.LatestHeading(heading, tick))) then
         begin
         tick := 0;
         end;
      if (live.Driver.Transport = rotUDP) and
         ((live.UDPLink = nil) or (not live.UDPLink.LatestHeading(heading, tick))) then
         begin
         tick := 0;
         end;
      if (tick <> 0) and (GetTickCount64 - tick <= ROTATOR_READING_LIFE_MS) then
         begin
         Exit(heading);
         end;
      end;
end;

procedure RotatorPrefillPresetShown(var aState: TRotatorPrefill; const aText: string);
begin
   aState.AutoText := aText;
end;

function RotatorPrefillDestination(var aState: TRotatorPrefill;
   const aCall, aDestination: string; aEditingPresets: boolean;
   out aNewDestination: string): boolean;
var
   call: string;
   character: char;
   hasLetter, ours: boolean;
begin
   Result := False;
   aNewDestination := aDestination;
   if aEditingPresets then
      begin
      Exit;
      end;
   (* The call field also takes frequencies and the like; a number there must
     not become an azimuth. *)
   call := UpperCase(Trim(aCall));
   hasLetter := False;
   for character in call do
      begin
      if character in ['A'..'Z'] then
         begin
         hasLetter := True;
         end;
      end;
   if not hasLetter then
      begin
      call := '';
      end;
   if call = aState.LastCall then
      begin
      Exit;
      end;
   aState.LastCall := call;

   ours := (aState.AutoText <> '') and (aDestination = aState.AutoText);
   if ours or ((aDestination = '') and (call <> '')) then
      begin
      aState.AutoText := call;
      aNewDestination := call;
      Result := aNewDestination <> aDestination;
      end
   else
      begin
      aState.AutoText := '';
      end;
end;

function RotatorTurnDropCount: integer;
begin
   Result := InterlockedCompareExchange(GDropCount, 0, 0);
end;

(* THE HEADING AND TURN ID TRAVEL AS ONE PtrInt, so nothing is allocated and
  nothing points at a rotator or a link -- either may be freed before the main
  thread runs this. The heading is -1..359, kept in the low 16 bits. *)
function PackDroppedTurn(aHeading: integer; aTurnId: int64): PtrInt;
begin
   Result := PtrInt((aTurnId shl 16) or (aHeading and $FFFF));
end;

(* ON THE MAIN THREAD. *)
procedure ShowDroppedTurn(aData: PtrInt);
var
   heading, i: integer;
   turnId: int64;
   cleared: boolean;
begin
   if GClosed then
      begin
      Exit;
      end;
   heading := SmallInt(Word(aData and $FFFF));
   turnId := int64(aData) shr 16;

   (* Only the rotator whose NEWEST turn this was stops reporting it. A turn
     issued since keeps its heading, whatever happened to this one. *)
   cleared := False;
   if (GLive <> nil) and (turnId <> 0) then
      begin
      for i := 0 to GLive.Count - 1 do
         begin
         if GLive[i].LastTurnId = turnId then
            begin
            GLive[i].LastHeading := -1;
            cleared := True;
            end;
         end;
      end;
   if cleared and Settings.BandMap.SortByBeamHeading and (SpotsList <> nil) then
      begin
      SpotsList.RequestRepaint;
      end;

   (* A NOTICE, not a dialog: the operator is mid-contest, and the remedy is
     one keystroke away. QuickDisplay logs the text as well. *)
   QuickDisplay(RotatorTurnDroppedNotice(heading));
end;

procedure RotatorTurnDropped(aHeading: integer; aTurnId: int64);
begin
   if not GClosed then
      begin
      try
         RunOnMainThread(ShowDroppedTurn, PackDroppedTurn(aHeading, aTurnId));
      except
         on E: Exception do
            begin
            (* The async queue raises once it is shut down -- an ordinary exit.
              The link has already logged the drop itself. *)
            logger.Warn('[uRotatorControl] turn drop not shown: %s', [E.Message]);
            end;
      end;
      end;
   (* Counted AFTER the hand-over, so a test that sees the count knows the
     notice is already queued. *)
   InterlockedIncrement(GDropCount);
end;

function LiveRotatorCount: integer;
begin
   if GLive = nil then
      begin
      Result := 0;
      end
   else
      begin
      Result := GLive.Count;
      end;
end;

initialization

finalization
   (* FIRST: freeing GLive joins the link threads, and a drop they report on
     the way out must not queue work for a unit that is gone. *)
   GClosed := True;
   FreeAndNil(GLive);

end.
