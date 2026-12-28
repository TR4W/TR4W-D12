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
unit uRadioIcom7110;
{$I ..\tr4w.inc}

{
   Icom IC-7110 CI-V profile, originally derived from the IC-705.
   Icom guide A7894-4J confirms $BA/$E0 framing, CAT CW, voice memories,
   and the scope geometry. USB, REMOTE and Wi-Fi operation await a TR4W bench.

   TWO RECEIVERS, MAIN AND SUB, EACH WITH ITS OWN VFO A AND B. $25/$26 reach
   MAIN's pair only, and the radio transmits on MAIN with SUB selected (NY4I,
   2026-12-28), so SUB is ignored: FMainBandProcessingOnly. $07 $D2 says which
   receiver is selected. The scope has one selectable source ($27 $12).
}

interface

uses
  uRadioIcomBase, uRadioIcomModern, uFactoryRadioBase, uRadioBand, VC, uRadioRegistry;

type
  TIcom7110Radio = class(TIcomModernRadio)
  public
    constructor Create; reintroduce;
  protected
    procedure DeclareCoverage; override;
  end;

implementation

uses
  SysUtils, Log4D, uIcomNetworkDiscovery;

var
  logger: TLogLogger;

constructor TIcom7110Radio.Create;
begin
   inherited Create;
   RadioAddress := $BA;
   radioModel := 'Icom IC-7110';
   // A7894-4J p. 10: $0136 is CI-V Transceive. $0131 is USB CW keying.
   FTransceiveMenuBytes := #$01 + #$36;
   FMainBandProcessingOnly := True;
   logger.Info('[TIcom7110Radio.Create] Created IC-7110 instance with CI-V address $BA');
   FCapabilities.Flags := FCapabilities.Flags + [rcCWByCAT, rcCWSpeedSync, rcPlayDVK, rcSpectrum];

   // A7894-4J p. 29: 475 points at levels 0..160, one Wi-Fi frame.
   DeclareScopeGeometry(475, 160);
end;

// Fallback until $1E $00/$01 supplies the connected radio's TX ranges.
// Icom lists 4 m on EUR models. Verify enumeration on that version before
// relying on 4 m band stepping.
procedure TIcom7110Radio.DeclareCoverage;
begin
   AddCoverageRange(1800000, 54000000);         (* 160 m through 6 m, contiguous *)
   AddCoverageRange(144000000, 148000000);      (* 2 m *)
   AddCoverageRange(430000000, 450000000);      (* 70 cm *)
end;

// NAMED unit-level constructors, not anonymous functions.  None of these
// captured anything, so the anonymous form bought nothing and cost a
// closure-capable compiler; TRadioCtor is a plain procedure pointer now.
function CreateIcom7110: TFactoryRadioBase;
begin
   Result := TIcom7110Radio.Create;
end;

initialization
  logger := TLogLogger.GetLogger('uRadioIcom7110');

  { REGISTERED BY ID, NOT BY ENUM -- and that is the whole point of this unit.

    RegisterRadio(IC7110, ...) would need an InterfacedRadioType member in
    VC.pas, which is a second file to edit for one radio and, historically, a
    second list to fall out of step with (two of them did; four Kenwoods
    selected the wrong driver for years). RegisterRadioById needs nothing
    outside this file.

    What it costs: the enum-keyed unit tests walk Low(InterfacedRadioType) to
    High and cannot see an id-only radio, so this driver is not covered by the
    exhaustive per-model pins. uTestCWFraming covers it explicitly by id
    instead, because a radio declaring rcCWByCAT with no frame rule has an
    uninitialised maxLen -- the silent zero that shipped the TS-850 as "no
    limit". Any future id-only radio needs the same treatment. }
  RegisterRadioById('IC7110',
     CreateIcom7110,
     'Icom IC-7110', [rlSerial, rlNetwork], 50001, DiscoverIcomRadios,
     SerialParams(19200, 8, PARITY_NONE, 1),
     3085,        // HamLib: the IC-705's, until this radio has its own
     186);        // CI-V $BA

  // This radio's NETWORK link authenticates, so the editor offers user and
  // password. ApplyNetworkCredentials on the class is what USES them; this is
  // what lets the UI ask before a radio object exists.
  MarkNetworkCredentials('IC7110');
  MarkRadioSettings('IC7110', [rsFilterNumber, rsDataModeID]);

end.
