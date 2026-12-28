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
  A rotator serves the bands of the antennas it turns (NY4I, 2026-12-07); a band
  no antenna serves turns nothing.  A station with no antennas defined at all has
  its first rotator turn for every band -- which is nearly everybody -- so no
  operator has to learn the feature exists.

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

(* TRUE WHEN THE ROTATOR WINDOW'S BUTTONS SHOULD BE ENABLED: a live rotator or
  the UDP broadcast.  NOT BAND-KEYED (NY4I, 2026-12-06): the window can turn a
  CHOSEN rotator whatever the band, so a band no antenna serves must not grey
  the buttons.  A turn BY BAND on such a band turns nothing and says why
  (TurnRotator). *)
function RotatorHasRoute: boolean;

(* WHICH ROTATOR(S) A TURN ON THIS BAND GOES TO, by name, comma-separated; ''
  when none serves the band -- a band no antenna serves turns nothing (NY4I,
  2026-12-07).  The rotator window shows it so the operator can see which
  controller a button will move. *)
function RotatorNamesFor(const aBandName: string): string;

(* THE LIVE ROTATORS BY NAME, for the rotator window's selector.  aIndex runs
  0..LiveRotatorCount - 1. *)
function LiveRotatorName(const aIndex: integer): string;

(* THE NAME OF THE LIVE ROTATOR HOLDING THIS SERIAL PORT OPEN, '' when none.
  For uPortHolder (issue #434): a failed open elsewhere can then say the
  rotator has it. Only an OPEN link counts -- a closed one holds nothing.
  Main thread. *)
function RotatorHoldingSerialPort(const aDeviceName: string): string;

(* THE MAIN WINDOW'S NOTICE after a band-keyed turn on a band no antenna serves. *)
function RotatorNoAntennaNotice(const aBandName: string): string;

(* TWO RADIOS, ONE ROTATOR (NY4I, 2026-12-07: "warn, we may make it less of a
  warning later but need it for testing now").  The warning text when a turn
  for aBandName moves a live rotator -- aRotatorName, or every rotator serving
  aBandName when it is '' -- that ALSO serves aOtherBandName, the band the OTHER
  radio (number aOtherRadio) is on; '' when none does, when aOtherBandName is
  blank, or when it is aBandName.  Pure over the live set: no radio is asked, so
  a test injects the other band. *)
function RotatorSharedBandWarningFor(const aBandName, aOtherBandName: string;
   const aOtherRadio: integer; const aRotatorName: string = ''): string;

(* THE WARNING THE LAST TURN RAISED, '' when it raised none.  Set by every
  TurnRotator; the rotator window shows it. *)
function RotatorSharedBandWarning: string;

(* THE NAME THE UDP ROTOR BROADCAST CARRIES for a band: the first rotator that
  serves it (or the fallback of a directed turn), as the operator named it, so
  a listener such as N1MM or PstRotator can tell which rotator is meant.
  'rotor name' when no rotator is live. *)
function RotatorBroadcastName(const aBandName: string): string;

(* WHETHER A BEAM CURRENTLY AT aCurrent IS ALREADY ON aTarget, to within half the
  beamwidth (the -3 dB width: it hears equally well that far either side).  False
  when the width is not stated or either heading is unknown. *)
function HeadingWithinBeam(const aCurrent, aTarget, aBeamwidth: integer): boolean;

(* FOR AN AUTOMATIC TURN ONLY: whether every rotator serving the band reports a
  beam already within its antenna's beamwidth of aHeading, so the turn can be
  skipped.  A turn the operator asks for must never consult this.  False when
  any cannot say. *)
function RotatorWithinBeamwidth(const aHeading: integer; const aBandName: string): boolean;

{ Rebuild the live rotators from the library.  Called at startup and whenever
  the settings are saved.  Seeds from the legacy settings when the library is
  empty -- see the unit header. }
procedure ConfigureRotators(const aStore: TRadioConfigStore);

(* POINT WHICHEVER ROTATOR SERVES aBandName, or the one NAMED.  aBandName is the
  BandStringsArrayWithOutSpaces spelling ('20', '40'); blank matches only an
  antenna that serves every band.

  aRotatorName '' is a turn BY BAND: every live rotator with an antenna serving
  the band turns, offset by that antenna; a band none serves turns NOTHING,
  logs at Info and shows RotatorNoAntennaNotice (NY4I, 2026-12-07 -- the old
  fallback to the first rotator swung a beam nobody asked for).  A NAME is the
  rotator window's manual override: that live rotator turns whatever the band,
  offset by its antenna serving the band, or 0.  Either way, in two radio mode
  the other radio's band is checked (RotatorSharedBandWarningFor). *)
procedure TurnRotator(const aHeading: integer; const aBandName: string;
                      const aRotatorName: string = '');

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
  can read the azimuth back. The band map uses this to choose which spots its
  display limit keeps; its outline prefers the report (RotatorReadHeading,
  issue 405). For that choice, a rotator turned by hand or by its own
  controller after TR4W's last command is not seen. A turn the TCP link
  dropped is forgotten (-1) unless a newer turn has been issued since. *)
function RotatorBeamHeading(const aBandName: string;
                            const aRotatorName: string = ''): integer;

(* STOP AND READBACK, as each driver declares them.  RotatorStop stops every
  live rotator serving the band that can stop.  RotatorPoll is called while the
  rotator window is visible, or the band map is visible in beam order (the
  rate limit is per rotator, so two callers do not double the queries): it
  never blocks, never opens a serial port, and
  asks about once a second.

  RotatorPoll ASKS EVERY ROTATOR THAT CAN ANSWER, WHATEVER THE BAND (NY4I,
  2026-12-06).  It used to ask only a rotator claiming the current band, so a
  hand turn of the controller on a band it did not claim was never seen -- the
  window showed a dash for a heading that is an objective fact.  One query a
  second to one controller costs nothing worth a setting.

  RotatorReadHeading is what the controller itself last reported, or -1 --
  never the commanded heading.  It prefers a rotator that serves the band;
  only when NONE does, it reports any rotator's fresh reading.  A rotator that
  serves the band but is silent is -1, not a neighbour's heading.

  aRotatorName, when not '', is the rotator window's chosen rotator: Stop and
  the reading then concern THAT rotator only. *)
function RotatorCanStop(const aBandName: string;
                        const aRotatorName: string = ''): boolean;
procedure RotatorStop(const aBandName: string; const aRotatorName: string = '');
procedure RotatorPoll;
function RotatorReadHeading(const aBandName: string;
                            const aRotatorName: string = ''): integer;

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
   LOGSTUFF,     // SendPSTRotorCommand -- the UDP socket, reused not rebuilt; OtherRadioBand
   LogRadio,     // ActiveRadioPtr, Radio1 -- which radio a turn's band belongs to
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
   uAppLogger;     // logger

type
   (* ONE ANTENNA OF A LIVE ROTATOR: the bands it serves and the two numbers that
     decide how a heading is used.  See TAntennaDefinition. *)
   TLiveAntenna = class(TObject)
   public
      Bands: string;
      Offset: integer;
      Beamwidth: integer;
   end;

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
      (* The offset in force when LastHeading was sent.  LastHeading is what the
        ROTATOR was told; the beam is there plus this.  0 before the first turn. *)
      LastOffset: integer;
      (* The antennas this rotator turns; nil or empty when it has none, in which
        case Bands is the claim and there is no offset. *)
      Antennas: TObjectList<TLiveAntenna>;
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
   FreeAndNil(Antennas);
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

(* DEGREES INTO 0..359, whatever the sign. *)
function NormalizeDegrees(const aDegrees: integer): integer;
begin
   Result := ((aDegrees mod 360) + 360) mod 360;
end;

(* THE ANTENNA OF THIS ROTATOR THAT SERVES THE BAND, nil when it has none
  (a rotator from before antennas) or none serves the band. *)
function LiveAntennaFor(const aLive: TLiveRotator; const aBandName: string): TLiveAntenna;
var
   antenna: TLiveAntenna;
begin
   Result := nil;
   if aLive.Antennas = nil then
      begin
      Exit;
      end;
   for antenna in aLive.Antennas do
      begin
      if ServesBand(antenna.Bands, aBandName) then
         begin
         Result := antenna;
         Exit;
         end;
      end;
end;

(* WHETHER A ROTATOR SERVES A BAND: through its antennas when it has any,
  otherwise by its own Bands claim.  The one place that decides. *)
function LiveServesBand(const aLive: TLiveRotator; const aBandName: string): boolean;
begin
   if (aLive.Antennas <> nil) and (aLive.Antennas.Count > 0) then
      begin
      Result := LiveAntennaFor(aLive, aBandName) <> nil;
      end
   else
      begin
      Result := ServesBand(aLive.Bands, aBandName);
      end;
end;

(* THE OFFSET OF THE ANTENNA SERVING THE BAND; 0 when there is none. *)
function BandOffset(const aLive: TLiveRotator; const aBandName: string): integer;
var
   antenna: TLiveAntenna;
begin
   Result := 0;
   antenna := LiveAntennaFor(aLive, aBandName);
   if antenna <> nil then
      begin
      Result := antenna.Offset;
      end;
end;

(* WHETHER A ROTATOR CLAIMS EVERY BAND: no antennas and a blank Bands, or an
  antenna with a blank one. *)
function ClaimsEveryBand(const aLive: TLiveRotator): boolean;
var
   antenna: TLiveAntenna;
begin
   if (aLive.Antennas = nil) or (aLive.Antennas.Count = 0) then
      begin
      Result := Trim(aLive.Bands) = '';
      Exit;
      end;
   Result := False;
   for antenna in aLive.Antennas do
      begin
      if Trim(antenna.Bands) = '' then
         begin
         Result := True;
         end;
      end;
end;

function RotatorBroadcastName(const aBandName: string): string;
var
   names: string;
   comma: integer;
begin
   names := RotatorNamesFor(aBandName);
   comma := Pos(', ', names);
   if comma > 0 then
      begin
      names := Copy(names, 1, comma - 1);
      end;
   (* THE BROADCAST IS UNCHANGED by "a band no antenna serves turns nothing"
     (NY4I, 2026-12-07): its listener decides for itself, so a band no local
     antenna serves still names the first live rotator, as it did. *)
   if (names = '') and (GLive <> nil) and (GLive.Count > 0) then
      begin
      names := GLive[0].Name;
      end;
   if names = '' then
      begin
      names := 'rotor name';
      end;
   Result := names;
end;

function RotatorNamesFor(const aBandName: string): string;
var
   live: TLiveRotator;
begin
   Result := '';
   if (GLive = nil) or (GLive.Count = 0) then
      begin
      Exit;
      end;
   for live in GLive do
      begin
      if LiveServesBand(live, aBandName) then
         begin
         if Result <> '' then
            begin
            Result := Result + ', ';
            end;
         Result := Result + live.Name;
         end;
      end;
end;

function LiveRotatorName(const aIndex: integer): string;
begin
   Result := '';
   if (GLive <> nil) and (aIndex >= 0) and (aIndex < GLive.Count) then
      begin
      Result := GLive[aIndex].Name;
      end;
end;

function RotatorHoldingSerialPort(const aDeviceName: string): string;
var
   live: TLiveRotator;
begin
   Result := '';
   if (GLive = nil) or (aDeviceName = '') then
      begin
      Exit;
      end;
   for live in GLive do
      begin
      if (live.Link <> nil) and
         live.Link.IsOpen and
         SameDeviceName(live.Link.PortName, aDeviceName) then
         begin
         Result := live.Name;
         Exit;
         end;
      end;
end;

(* THE LIVE ROTATOR WITH THIS NAME, nil when none.  The window passes back the
  name it was given, so the comparison only has to ignore case. *)
function LiveNamed(const aRotatorName: string): TLiveRotator;
var
   live: TLiveRotator;
begin
   Result := nil;
   if (GLive = nil) or (Trim(aRotatorName) = '') then
      begin
      Exit;
      end;
   for live in GLive do
      begin
      if SameTextAscii(live.Name, Trim(aRotatorName)) then
         begin
         Result := live;
         Exit;
         end;
      end;
end;

function RotatorNoAntennaNotice(const aBandName: string): string;
begin
   Result := Format(SRotatorNoAntennaForBand, [aBandName]);
end;

function RotatorHasRoute: boolean;
begin
   Result := UDPBroadcaster.Enabled(usRotor) or
             ((GLive <> nil) and (GLive.Count > 0));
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
   i: integer;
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
      for i := 0 to High(query) do
         begin
         text[i + 1] := AnsiChar(query[i]);
         end;
      aLive.UDPLink := TPstRotatorUdpLink.Create(Trim(aLive.IPAddress), word(aLive.UDPPort),
                                                 text, aLive.Driver.ParseHeadingReply);
      logger.Info('[uRotatorControl] %s: asking %s:%d for its heading, listening on %d',
                  [aLive.Name, Trim(aLive.IPAddress), aLive.UDPPort, aLive.UDPPort + 1]);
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

(* MAKE aWanted THE LIVE SET.  Takes ownership of every rotator in it; the list
  itself stays the caller's.  A wanted rotator that reaches the same wire as one
  already live REPLACES it by carrying over the name and band claim only, so a
  save that changed nothing about the connection keeps its open port, link and
  last reading.  Several may be live (NY4I, 2026-12-06). *)
procedure SetLive(const aWanted: TObjectList<TLiveRotator>);
var
   next: TObjectList<TLiveRotator>;
   wanted, kept, item: TLiveRotator;
   i: integer;
begin
   if GLive = nil then
      begin
      GLive := TObjectList<TLiveRotator>.Create(True);
      end;

   next := TObjectList<TLiveRotator>.Create(False);
   try
      for wanted in aWanted do
         begin
         kept := nil;
         for i := 0 to GLive.Count - 1 do
            begin
            if SameConnection(GLive[i], wanted) then
               begin
               kept := GLive[i];
               Break;
               end;
            end;
         if kept <> nil then
            begin
            GLive.Extract(kept);     // out of the owning list, not freed
            kept.Name := wanted.Name;
            kept.Bands := wanted.Bands;
            FreeAndNil(kept.Antennas);
            kept.Antennas := wanted.Antennas;   // moved, so wanted must not free them
            wanted.Antennas := nil;
            wanted.Free;
            next.Add(kept);
            end
         else
            begin
            next.Add(wanted);
            end;
         end;

      GLive.Clear;                   // whatever is left is no longer wanted
      for item in next do
         begin
         GLive.Add(item);
         end;
   finally
      next.Free;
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

(* ADD ONE DEFINITION TO THE WANTED SET, unless it would share a serial port
  with one already in it.  Two controllers cannot own one port (NY4I,
  2026-09-07), and the second would fail to open with nothing saying why. *)
procedure AddWanted(const aWanted: TObjectList<TLiveRotator>;
                    const aStore: TRadioConfigStore;
                    const aRotator: TRotatorDefinition);
var
   live, other: TLiveRotator;
   i: integer;
   definition: TAntennaDefinition;
   antenna: TLiveAntenna;
begin
   (* NO BANDS CLAIM: antennas are the only source of bands (NY4I, 2026-12-07);
     a Bands text left on a definition was migrated on load. *)
   live := BuildLive(aRotator.Name, aRotator.RotatorId, aRotator.ControlPort,
                     '', aRotator.IPAddress, aRotator.UDPPort,
                     aRotator.BaudRate, aRotator.TCPPort);
   if live = nil then
      begin
      Exit;
      end;
   live.Antennas := TObjectList<TLiveAntenna>.Create(True);
   (* A STATION WITH NO ANTENNAS AT ALL: this is its first rotator
     (RotatorIsLive), and it serves every band at no offset -- one synthetic
     antenna with a blank Bands, so the one-rotator station needs no setup. *)
   if aStore.AntennaCount = 0 then
      begin
      live.Antennas.Add(TLiveAntenna.Create);
      end;
   (* THE ANTENNAS IT TURNS, snapshotted so a later edit of the library cannot
     change a live rotator under a turn in progress. *)
   for i := 0 to aStore.AntennaCount - 1 do
      begin
      definition := aStore.Antenna(i);
      if aStore.RotatorTurnsAntenna(aRotator, definition.Id) then
         begin
         antenna := TLiveAntenna.Create;
         antenna.Bands := definition.Bands;
         antenna.Offset := definition.OffsetDegrees;
         antenna.Beamwidth := definition.BeamwidthDegrees;
         live.Antennas.Add(antenna);
         end;
      end;
   for other in aWanted do
      begin
      if (live.Driver.Transport = rotSerial) and (other.Driver.Transport = rotSerial) and
         (live.PortName <> '') and SameTextAscii(live.PortName, other.PortName) then
         begin
         logger.Warn('[uRotatorControl] "%s" uses %s, which "%s" already has; ' +
                     '"%s" is not made live', [live.Name, live.PortName, other.Name,
                     live.Name]);
         live.Free;
         Exit;
         end;
      if ClaimsEveryBand(live) or ClaimsEveryBand(other) then
         begin
         logger.Warn('[uRotatorControl] "%s" and "%s" both turn for a band: one ' +
                     'of them claims every band', [live.Name, other.Name]);
         end;
      end;
   aWanted.Add(live);
end;

procedure ConfigureRotators(const aStore: TRadioConfigStore);
var
   wanted: TObjectList<TLiveRotator>;
   legacy: TLiveRotator;
   i: integer;
begin
   wanted := TObjectList<TLiveRotator>.Create(False);
   try
      if aStore <> nil then
         begin
         (* A ROTATOR IS LIVE IFF IT TURNS AN ANTENNA (NY4I, 2026-12-07), or it
           is the first rotator of a station with no antennas at all -- the one
           rule, TRadioConfigStore.RotatorIsLive.  The legacy Active flag and its
           "Use this" toggle are not asked. *)
         for i := 0 to aStore.RotatorCount - 1 do
            begin
            if aStore.RotatorIsLive(aStore.Rotator(i)) then
               begin
               AddWanted(wanted, aStore, aStore.Rotator(i));
               end
            else
               begin
               logger.Info('[uRotatorControl] "%s" turns no antenna, so it does not turn',
                           [aStore.Rotator(i).Name]);
               end;
            end;
         end;

      (* THE LEGACY SEED ONLY FOR A LIBRARY WITH NO ROTATORS: a library whose
        rotators turn no antenna has said "turn nothing", and seeding one from
        the old ini keys would contradict it. *)
      if (wanted.Count = 0) and ((aStore = nil) or (aStore.RotatorCount = 0)) then
         begin
         legacy := LegacySeed;
         if legacy <> nil then
            begin
            wanted.Add(legacy);
            end;
         end;
      SetLive(wanted);
   finally
      wanted.Free;
   end;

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

var
   (* THE SHARED-BAND WARNING the last turn raised, and the one the main window
     was last shown.  Main thread only: TurnRotator is the writer. *)
   GSharedWarning: string = '';
   GSharedNoticeShown: string = '';

(* ONE ROTATOR TURNED: the bearing asked for, less the offset of its antenna
  serving the band (0 when none does). *)
procedure TurnOne(const aLive: TLiveRotator; const aHeading: integer;
                  const aBandName: string);
var
   rotorHeading: integer;
begin
   (* THE ROTATOR IS SENT WHERE THE ANTENNA'S BEAM WOULD HAVE IT.  A dipole
     mounted 90 degrees off is turned to 90 less than the bearing, so its beam,
     90 clockwise of the rotator, lands on it. *)
   aLive.LastOffset := BandOffset(aLive, aBandName);
   rotorHeading := NormalizeDegrees(aHeading - aLive.LastOffset);
   // Recorded BEFORE the turn: the send happens inside TurnTo, and the
   // UDP and TCP paths read them from here.
   aLive.LastHeading := rotorHeading;
   aLive.LastTurnId := GTurnCounter;
   aLive.Driver.TurnTo(rotorHeading);
end;

function RotatorSharedBandWarningFor(const aBandName, aOtherBandName: string;
   const aOtherRadio: integer; const aRotatorName: string): string;
var
   live: TLiveRotator;
   named: boolean;
begin
   Result := '';
   if (GLive = nil) or (Trim(aOtherBandName) = '') or
      SameTextAscii(Trim(aOtherBandName), Trim(aBandName)) then
      begin
      Exit;
      end;
   named := Trim(aRotatorName) <> '';
   for live in GLive do
      begin
      if named and (not SameTextAscii(live.Name, Trim(aRotatorName))) then
         begin
         Continue;
         end;
      if (not named) and (not LiveServesBand(live, aBandName)) then
         begin
         Continue;
         end;
      if LiveServesBand(live, aOtherBandName) then
         begin
         Result := Format(SRotatorSharedBandWarning,
                          [aOtherRadio, Trim(aOtherBandName), live.Name]);
         Exit;
         end;
      end;
end;

function RotatorSharedBandWarning: string;
begin
   Result := GSharedWarning;
end;

(* THE OTHER RADIO'S BAND, through LOGSTUFF.OtherRadioBand: in two radio mode
  only, and only from a radio that is connected and reporting -- its own reading,
  never BandMemory, which the log restores from the last run.  '' otherwise.
  The ACTIVE radio is the one whose band a turn is for; aOtherRadio is the
  other's number. *)
function OtherRadioBandName(out aOtherRadio: integer): string;
var
   band: BandType;
begin
   Result := '';
   aOtherRadio := 2;
   if ActiveRadioPtr <> @Radio1 then
      begin
      aOtherRadio := 1;
      end;
   if (OtherRadioBand(ActiveRadioPtr, band) = obHeld) and (band <> NoBand) then
      begin
      Result := string(BandStringsArrayWithOutSpaces[band]);
      end;
end;

(* AFTER A TURN: is a rotator that moved also the other radio's?  The rotator
  window shows the warning on every such turn; the main window and the log say
  it once per occurrence -- again only when it has cleared or changed. *)
procedure CheckSharedBand(const aBandName, aRotatorName: string);
var
   otherRadio: integer;
begin
   GSharedWarning := RotatorSharedBandWarningFor(aBandName,
                        OtherRadioBandName(otherRadio), otherRadio, aRotatorName);
   if GSharedWarning = '' then
      begin
      GSharedNoticeShown := '';
      Exit;
      end;
   if GSharedWarning <> GSharedNoticeShown then
      begin
      logger.Warn('[uRotatorControl] %s', [GSharedWarning]);
      QuickDisplay(GSharedWarning);
      GSharedNoticeShown := GSharedWarning;
      end;
end;

procedure TurnRotator(const aHeading: integer; const aBandName: string;
                      const aRotatorName: string);
var
   i: integer;
   turned: boolean;
   live: TLiveRotator;
begin
   if GLive = nil then
      begin
      Exit;
      end;

   turned := False;
   Inc(GTurnCounter);
   if Trim(aRotatorName) <> '' then
      begin
      (* THE OPERATOR CHOSE THIS ROTATOR in the rotator window: it turns whatever
        the band, offset by its antenna for the band if it has one. *)
      live := LiveNamed(aRotatorName);
      if live = nil then
         begin
         logger.Info('[uRotatorControl] "%s" is not a live rotator -- nothing turned',
                     [aRotatorName]);
         end
      else
         begin
         TurnOne(live, aHeading, aBandName);
         turned := True;
         end;
      end
   else
      begin
      // EVERY rotator that serves this band, not just the first.  A station with
      // two antennas on one band has a reason for both, and picking one silently
      // would be this code deciding something the operator already decided.
      for i := 0 to GLive.Count - 1 do
         begin
         if LiveServesBand(GLive[i], aBandName) then
            begin
            TurnOne(GLive[i], aHeading, aBandName);
            turned := True;
            end;
         end;

      (* NO ANTENNA SERVES THIS BAND: NOTHING TURNS (NY4I, 2026-12-07).  The old
        fallback swung the first rotator, which on a station with 40 m on one
        rotator and 20 on another turns the 20 m beam for a 40 m contact.  Said
        on the notice line, so a turn that does not happen is never silent; not
        when no rotator is live at all (a broadcast-only station). *)
      if (not turned) and (GLive.Count > 0) then
         begin
         logger.Info('[uRotatorControl] no antenna serves band "%s" -- no rotator turned',
                     [aBandName]);
         QuickDisplay(RotatorNoAntennaNotice(aBandName));
         end;
      end;

   if not turned then
      begin
      GSharedWarning := '';
      Exit;
      end;

   CheckSharedBand(aBandName, aRotatorName);
   if (Settings.BandMap.SortByBeamHeading) and (SpotsList <> nil) then
      begin
      // The band map is ordered by where the beam points, and it has just moved.
      SpotsList.RequestRepaint;
      end;
end;

function RotatorBeamHeading(const aBandName: string; const aRotatorName: string): integer;
var
   i: integer;
   live: TLiveRotator;
begin
   Result := -1;
   if GLive = nil then
      begin
      Exit;
      end;
   if Trim(aRotatorName) <> '' then
      begin
      live := LiveNamed(aRotatorName);
      if (live <> nil) and (live.LastHeading >= 0) then
         begin
         Result := NormalizeDegrees(live.LastHeading + live.LastOffset);
         end;
      Exit;
      end;
   for i := 0 to GLive.Count - 1 do
      begin
      if LiveServesBand(GLive[i], aBandName) and (GLive[i].LastHeading >= 0) then
         begin
         (* WHERE THE BEAM POINTS: what the rotator was sent, plus the antenna's
           offset.  The band map sorts by this. *)
         Result := NormalizeDegrees(GLive[i].LastHeading + GLive[i].LastOffset);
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

(* TRUE WHEN NO LIVE ROTATOR SERVES THE BAND.  A Stop by band is sent to
  every live rotator in that case: stopping moves nothing, so a Stop that
  reaches too many is harmless and one that reaches none is not. *)
function NoRotatorClaims(const aBandName: string): boolean;
var
   live: TLiveRotator;
begin
   Result := True;
   if GLive = nil then
      begin
      Exit;
      end;
   for live in GLive do
      begin
      if LiveServesBand(live, aBandName) then
         begin
         Exit(False);
         end;
      end;
end;

(* WHETHER A STOP FOR THIS BAND, OR FOR THE NAMED ROTATOR, REACHES aLive. *)
function StopReaches(const aLive: TLiveRotator; const aBandName, aRotatorName: string;
                     const aUnclaimed: boolean): boolean;
begin
   if Trim(aRotatorName) <> '' then
      begin
      Result := SameTextAscii(aLive.Name, Trim(aRotatorName));
      end
   else
      begin
      Result := aUnclaimed or LiveServesBand(aLive, aBandName);
      end;
end;

function RotatorCanStop(const aBandName: string; const aRotatorName: string): boolean;
var
   live: TLiveRotator;
   unclaimed: boolean;
begin
   Result := UDPBroadcaster.Enabled(usRotor);
   if Result or (GLive = nil) then
      begin
      Exit;
      end;
   unclaimed := NoRotatorClaims(aBandName);
   for live in GLive do
      begin
      if StopReaches(live, aBandName, aRotatorName, unclaimed) and
         live.Driver.Supports(rcStop) then
         begin
         Exit(True);
         end;
      end;
end;

procedure RotatorStop(const aBandName: string; const aRotatorName: string);
var
   live: TLiveRotator;
   unclaimed: boolean;
begin
   (* THE BROADCAST FIRST, and whether or not a rotator is live: a station that
     only broadcasts (N1MM's rotor listener) must hear a Stop too. *)
   if UDPBroadcaster.Enabled(usRotor) then
      begin
      SendUDPRotorStop;
      end;
   if GLive = nil then
      begin
      Exit;
      end;
   unclaimed := NoRotatorClaims(aBandName);
   for live in GLive do
      begin
      if (not StopReaches(live, aBandName, aRotatorName, unclaimed)) or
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

procedure RotatorPoll;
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
      if not live.Driver.Supports(rcReadAzimuth) then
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

(* ONE ROTATOR'S FRESH REPORT, or -1.  Split out so RotatorReadHeading can ask
  the rotators that serve the band first, and the others only if none does. *)
function FreshReading(const aLive: TLiveRotator): integer;
var
   heading: integer;
   tick: QWord;
begin
   Result := -1;
   if not aLive.Driver.Supports(rcReadAzimuth) then
      begin
      Exit;
      end;
   heading := aLive.Reading;
   tick := aLive.ReadingTick;
   if (aLive.Driver.Transport = rotTCP) and
      ((aLive.TCPLink = nil) or (not aLive.TCPLink.LatestHeading(heading, tick))) then
      begin
      tick := 0;
      end;
   if (aLive.Driver.Transport = rotUDP) and
      ((aLive.UDPLink = nil) or (not aLive.UDPLink.LatestHeading(heading, tick))) then
      begin
      tick := 0;
      end;
   if (tick <> 0) and (GetTickCount64 - tick <= ROTATOR_READING_LIFE_MS) then
      begin
      Result := heading;
      end;
end;

function HeadingWithinBeam(const aCurrent, aTarget, aBeamwidth: integer): boolean;
var
   apart: integer;
begin
   if (aBeamwidth <= 0) or (aCurrent < 0) or (aTarget < 0) then
      begin
      Result := False;
      Exit;
      end;
   apart := Abs(NormalizeDegrees(aCurrent - aTarget));
   if apart > 180 then
      begin
      apart := 360 - apart;
      end;
   Result := apart * 2 <= aBeamwidth;
end;

function RotatorWithinBeamwidth(const aHeading: integer; const aBandName: string): boolean;
var
   live: TLiveRotator;
   antenna: TLiveAntenna;
   reading: integer;
   anyServes: boolean;
begin
   Result := False;
   if GLive = nil then
      begin
      Exit;
      end;
   anyServes := False;
   for live in GLive do
      begin
      if not LiveServesBand(live, aBandName) then
         begin
         Continue;
         end;
      anyServes := True;
      antenna := LiveAntennaFor(live, aBandName);
      reading := FreshReading(live);
      if (antenna = nil) or (reading < 0) or
         (not HeadingWithinBeam(NormalizeDegrees(reading + antenna.Offset), aHeading,
                                antenna.Beamwidth)) then
         begin
         Result := False;      // one that must move, or cannot say, is enough
         Exit;
         end;
      end;
   Result := anyServes;
end;

function RotatorReadHeading(const aBandName: string; const aRotatorName: string): integer;
var
   live: TLiveRotator;
   anyServes: boolean;
begin
   Result := -1;
   if GLive = nil then
      begin
      Exit;
      end;
   if Trim(aRotatorName) <> '' then
      begin
      (* THE CHOSEN ROTATOR'S OWN REPORT, its antenna's offset added back. *)
      live := LiveNamed(aRotatorName);
      if live <> nil then
         begin
         Result := FreshReading(live);
         if Result >= 0 then
            begin
            Result := NormalizeDegrees(Result + BandOffset(live, aBandName));
            end;
         end;
      Exit;
      end;
   anyServes := False;
   for live in GLive do
      begin
      if LiveServesBand(live, aBandName) then
         begin
         anyServes := True;
         Result := FreshReading(live);
         if Result >= 0 then
            begin
            // The beam, not the rotator: the antenna's offset is added back.
            Result := NormalizeDegrees(Result + BandOffset(live, aBandName));
            Exit;
            end;
         end;
      end;
   if anyServes then
      begin
      Exit;   // a rotator serves this band and is silent: say so, not a neighbour's heading
      end;
   for live in GLive do
      begin
      Result := FreshReading(live);
      if Result >= 0 then
         begin
         Exit;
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
