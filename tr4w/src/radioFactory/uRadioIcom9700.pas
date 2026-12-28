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
 unit uRadioIcom9700;
{$I ..\tr4w.inc}

{
  Icom IC-9700 Radio Implementation

  The IC-9700 is a VHF/UHF/1.2GHz all-mode transceiver that uses the CI-V protocol.
  CI-V address: 0xA2

  Features:
  - Full CI-V command support via TIcomRadio base class
  - Polling-based operation (no auto-info mode like K4)
  - Standard polling interval: 100ms
  - Triple receivers (Main/Sub/Sub2)
  - Supports 2m, 70cm, and 23cm bands -- AND SAYS SO ITSELF.  This driver
    declares no band list, deliberately.  Measured on NY4I's radio over LAN
    (2026-09-24): $1E $00 answers a BCD count of 3, and $1E $01 <n> for n=1..3
    returns 144.000-148.000, 430.000-450.000 and 1240.000-1300.000 MHz.  The
    base class turns those into transmit coverage, and band stepping reads it.
    A hand-typed list here could only repeat -- or contradict -- what the rig
    already tells us, per region and per fitted option.  See
    docs/ICOM_BAND_ENUMERATION.md for the raw capture.

  VFO tracking:
  - IC-9700 $07 $D2 selects Main/Sub band — it is NOT a VFO A/B query.
  - FSupportsActiveVFOQuery is therefore left False.
  - On $00 transceive push the base class issues $25 $00 / $25 $01 to read
    both VFO slots explicitly.  This correctly populates the display regardless
    of which VFO is currently active, without relying on knowing the active VFO.
  - $25/$26 return FA (NG) when the radio is in satellite mode, and what $05 and
    $06 tune there has not been tried on a radio. So the driver asks for the
    satellite setting ($16 $5A) first of all and with each poll. Until the radio
    says it is OFF, TR4W asks for and sets no frequency or mode and shows none.
    ON is said to the operator once per connection.

  Usage:
    radio := TIcom9700Radio.Create;
    radio.Connect;  // Opens serial or network connection
}

interface

uses
  uRadioIcomBase, uRadioIcomModern, uFactoryRadioBase, VC, uRadioRegistry;

type
  (* smUnknown is the FIRST, so a new object starts there. *)
  TSatelliteMode = (smUnknown, smOff, smOn);

  TIcom9700Radio = class(TIcomModernRadio)
  private
    FSatelliteMode: TSatelliteMode;
    procedure NoteSatelliteMode(aMode: TSatelliteMode);
    procedure QuerySatelliteMode;
  protected
    procedure ProcessCIVFrame(frame: string); override;
    procedure CommandRefused; override;
    procedure ResetPerLinkState; override;
  public
    constructor Create; reintroduce;
    destructor Destroy; override;
    function Connect: integer; override;
    function VFOsAddressable: boolean; override;
    procedure PollRadioState; override;
    procedure QueryActiveVFO; override;
    // IC-9700 has no XIT — manual lists only $21 $00 (RIT offset) and $21 $01 (RIT on/off)
    procedure QueryXITState; override;
    procedure XITOn(vfo: TVFO); override;
    procedure XITOff(vfo: TVFO); override;
    procedure XITClear(vfo: TVFO); override;
    procedure SetXITFreq(vfo: TVFO; hz: integer); override;
  end;

implementation

uses
  Log4D, uIcomNetworkDiscovery, uRadioBand, uAppStrings, LogWind;   // LogWind: QuickDisplayError

var
  logger: TLogLogger;

constructor TIcom9700Radio.Create;
begin
  inherited Create;

  // Set IC-9700 specific CI-V address
  RadioAddress := $A2;

  // Radio identification
  radioModel := 'Icom IC-9700';

  // IC-9700 CI-V transceive is at menu item $0127, not the default $0150 (IC-7610/IC-7760)
  FTransceiveMenuBytes := #$01 + #$27;

  // IC-9700 and IC-9100: $25/$26 only address the MAIN band VFOs.
  // In satellite mode the radio returns FA (NG) for them: see VFOsAddressable.
  FMainBandProcessingOnly := True;

  // IC-9700 $07 D2 selects Main Band vs Sub Band — it is NOT a VFO A/B query.
  // VFO A and VFO B both live on the Main Band. No active-VFO tracking needed.
  FSupportsActiveVFOQuery := False;  // No usable VFO A/B selection query on IC-9700

  // IC-9700 $25/$26: $00 = selected (active) VFO, $01 = unselected VFO.
  // Mapped straight to nrVFOA (top) and nrVFOB (bottom) — selected VFO always
  // displayed on top regardless of whether it is physically VFO A or VFO B.
  // This is a known CI-V limitation: no command exists to read which VFO is active.

  logger.Info('[TIcom9700Radio.Create] Created IC-9700 radio instance with CI-V address $A2');
   // Capabilities from LOGRADIO's RadioSupports* lists.  These say what the
   // RADIO can do; the operator's config setting says what they WANT.  Both
   // are required -- a user can enable CW-by-CAT on a radio that cannot do it.
   FCapabilities.Flags := FCapabilities.Flags + [rcCWByCAT, rcCWSpeedSync, rcPlayDVK, rcSpectrum];

   { THE BANDSCOPE GEOMETRY.  Declared HERE because it is a per-model hardware
     fact that nothing else the radio says implies -- see
     TIcomRadio.DeclareScopeGeometry for why it is not in TRadioCapabilities.

     MEASURED ON A LIVE RADIO, not read from a guide -- 618 consecutive scope
     frames off an IC-9700 through the RS-BA1 CI-V stream, every one 475 points
     wide, with the frame's own bounds cross-checking (centre 439.864060 MHz at
     a 500 kHz span = 1052.6 Hz per pixel).  HamLib has no spectrum caps for
     this model, so that capture is the only evidence there is.

     Worth recording precisely BECAUSE it could not be assumed: the IC-7610
     below is the counter-example, and it differs in both numbers.

     rcSpectrum above says the MODEL has a scope; whether THIS connection can
     deliver it is SpectrumAvailable's question, and it answers no on a serial
     link until someone has watched the divided path work. }
   DeclareScopeGeometry(475, 160);
   // PTT by CAT: "Yes" in the TR4W Feature to Radio Feature Matrix (issue 36).
   FCapabilities.PTTByCAT := pbcConfirmed;
end;

procedure TIcom9700Radio.QueryActiveVFO;
begin
  // IC-9700 has no queryable VFO A/B selection command:
  //   Plain $07 returns FB (not supported)
  //   $07 $D2 only reports Main/Sub band selection, not VFO A/B
  // Rely on transceive pushes ($07 $00/$01) if the radio sends them on VFO toggle.
  // This is the first question on every new link, and the satellite setting is
  // what every other VFO question waits for.
  QuerySatelliteMode;
end;

(* SATELLITE MODE MAY HAVE JUST COME ON: the radio pushes a frequency then and
  refuses the questions that follow, 0.8 s before the next poll (NY4I,
  2026-12-28). Asked, not assumed: the answer "off" changes nothing, so a
  command refused for another reason cannot start a loop. *)
procedure TIcom9700Radio.CommandRefused;
begin
  QuerySatelliteMode;
end;

procedure TIcom9700Radio.QuerySatelliteMode;
begin
  SendToRadio(BuildCIVCommand($16, #$5A));
end;

(* A new link knows nothing. BOTH, because the network Connect does not come
  through ResetPerLinkState and a reopened serial port does not come through
  Connect. *)
function TIcom9700Radio.Connect: integer;
begin
  NoteSatelliteMode(smUnknown);
  Result := inherited Connect;
end;

destructor TIcom9700Radio.Destroy;
begin
  // A radio taken out of the profile leaves no notice behind.
  if FSatelliteMode = smOn then
     begin
     QuickDisplayWithdraw(radioModel + ': ' + SRadioSatelliteMode);
     end;
  inherited Destroy;
end;

procedure TIcom9700Radio.ResetPerLinkState;
begin
  inherited ResetPerLinkState;
  NoteSatelliteMode(smUnknown);
end;

function TIcom9700Radio.VFOsAddressable: boolean;
begin
  Result := FSatelliteMode = smOff;
end;

procedure TIcom9700Radio.ProcessCIVFrame(frame: string);
begin
  inherited ProcessCIVFrame(frame);
  // FE FE <to> <from> 16 5A <00 or 01> FD, from the radio
  if (Length(frame) = 8) and (Ord(frame[4]) = RadioAddress) and
     (Ord(frame[5]) = $16) and (Ord(frame[6]) = $5A)        then
     begin
     if Ord(frame[7]) = $00 then
        begin
        NoteSatelliteMode(smOff);
        end
     else
        begin
        NoteSatelliteMode(smOn);
        end;
     end;
end;

procedure TIcom9700Radio.NoteSatelliteMode(aMode: TSatelliteMode);
var
  v: TVFO;
  changed: boolean;
  notice: string;
begin
  changed := aMode <> FSatelliteMode;
  notice := radioModel + ': ' + SRadioSatelliteMode;
  if changed and (FSatelliteMode = smOn) then
     begin
     QuickDisplayWithdraw(notice);
     end;
  FSatelliteMode := aMode;
  if changed then
     begin
     logger.Info('[%s] satellite mode: %d (0 unknown, 1 off, 2 on)', [radioModel, Ord(aMode)]);
     end;

  if aMode = smOff then
     begin
     if changed then
        begin
        QueryVFOAFrequency;
        QueryVFOAMode;
        QueryVFOBFrequency;
        QueryVFOBMode;
        end;
     Exit;
     end;

  // What was read before says nothing about where the radio is now. With EVERY
  // answer, not only the first: a tune on another thread may have passed the
  // check just before the change and stored its frequency just after it.
  for v := nrVFOA to nrVFOB do
     begin
     Self.vfo[v].Frequency := 0;
     Self.vfo[v].Band := rbNone;
     Self.vfo[v].Mode := rmNone;
     Self.vfo[v].dataMode := rmNone;
     end;
  if changed and (aMode = smOn) then
     begin
     QuickDisplayError(notice);
     end;
end;

procedure TIcom9700Radio.PollRadioState;
begin
  QuerySatelliteMode;   // see VFOsAddressable
  // IC-9700 freq/mode are not polled — $00 and $04 transceive pushes act as
  // triggers that request $25/$26 queries for both VFOs on demand.
  // Only states that the radio never pushes need periodic polling here.
  QueryRITState;    // $21 $01 + $21 $00
  QuerySplitState;  // $0F
  QueryTXStatus;    // $1C $00
end;

procedure TIcom9700Radio.QueryXITState;
begin
  // IC-9700 has no XIT — $21 $02 returns FA (NG). No-op.
end;

procedure TIcom9700Radio.XITOn(vfo: TVFO);
begin
  // IC-9700 has no XIT. No-op.
end;

procedure TIcom9700Radio.XITOff(vfo: TVFO);
begin
  // IC-9700 has no XIT. No-op.
end;

procedure TIcom9700Radio.XITClear(vfo: TVFO);
begin
  // IC-9700 has no XIT. No-op.
end;

procedure TIcom9700Radio.SetXITFreq(vfo: TVFO; hz: integer);
begin
  // IC-9700 has no XIT. No-op.
end;

// NAMED unit-level constructors, not anonymous functions.  None of these
// captured anything, so the anonymous form bought nothing and cost a
// closure-capable compiler; TRadioCtor is a plain procedure pointer now.
function CreateIcom9700: TFactoryRadioBase;
begin
   Result := TIcom9700Radio.Create;
end;

initialization
  logger := TLogLogger.GetLogger('uRadioIcom9700');
  RegisterRadio(IC9700,
     CreateIcom9700,
     'Icom IC-9700', [rlSerial, rlNetwork], 50001, DiscoverIcomRadios,
     SerialParams(38400, 8, PARITY_NONE, 1)
     ,
     3081
     , 162);

  // This radio's NETWORK link authenticates, so the editor offers user and
  // password. ApplyNetworkCredentials on the class is what USES them; this is
  // what lets the UI ask before a radio object exists.
  MarkNetworkCredentials(IC9700);
  MarkRadioSettings(IC9700, [rsFilterNumber, rsDataModeID]);

end.
