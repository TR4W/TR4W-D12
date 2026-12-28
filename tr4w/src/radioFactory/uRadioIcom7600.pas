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
unit uRadioIcom7600;
{$I ..\tr4w.inc}

{
  Icom IC-7600 Radio Implementation

  The IC-7600 is an HF/50MHz transceiver with network capability.
  CI-V address: 0x7A
  Controller address: 0xE0 (standard)
  Network capable: Yes
  VFO B format: Standard ($25)
}

interface

uses
  uRadioIcomBase, uRadioIcomModern, VC, uRadioRegistry;

type
  TIcom7600Radio = class(TIcomModernRadio)
  public
    constructor Create; reintroduce;
  end;

implementation

uses
  Log4D, uIcomNetworkDiscovery;

var
  logger: TLogLogger;

constructor TIcom7600Radio.Create;
begin
  inherited Create;
  RadioAddress := $7A;
  radioModel := 'Icom IC-7600';
  FSupportsActiveVFOQuery := True;  // Supports $07 $D2 Main/Sub band selection
  logger.Info('[TIcom7600Radio.Create] Created IC-7600 instance with CI-V address $7A');
   // Capabilities from LOGRADIO's RadioSupports* lists.  These say what the
   // RADIO can do; the operator's config setting says what they WANT.  Both
   // are required -- a user can enable CW-by-CAT on a radio that cannot do it.
   FCapabilities.Flags := FCapabilities.Flags + [rcCWByCAT, rcCWSpeedSync];

   { NO rcSpectrum, AND THAT IS A FINDING RATHER THAN AN OMISSION.

     This radio has a spectrum scope on its own front panel.  What no source
     says is that it streams one over CI-V: HamLib carries spectrum caps for
     the IC-7300 family, the IC-7610, the IC-785x and the IC-R8600 and none for
     this model, and AetherSDR's table does not list it either.  CI-V wave
     output ($27 $00) arrived with the IC-7300 generation; this rig predates
     it.

     DECLARING IT ANYWAY WOULD COST MORE THAN IT SAVES.  The Spectrum button
     would appear, StartSpectrum would enable a data output the rig does not
     implement, and the window would sit empty -- the exact silent failure this
     seam is most able to produce.  An absent button says "not on this radio"
     without words.

     If someone shows this rig answering $27 $00, the change is two lines:
     rcSpectrum above and a DeclareScopeGeometry with the measured numbers. }
   // PTT by CAT: "Yes" in the TR4W Feature to Radio Feature Matrix (issue 36).
   FCapabilities.PTTByCAT := pbcConfirmed;
end;

// NAMED unit-level constructors, not anonymous functions.  None of these
// captured anything, so the anonymous form bought nothing and cost a
// closure-capable compiler; TRadioCtor is a plain procedure pointer now.
function CreateIcom7600: TFactoryRadioBase;
begin
   Result := TIcom7600Radio.Create;
end;

initialization
  logger := TLogLogger.GetLogger('uRadioIcom7600');
  RegisterRadio(IC7600,
     CreateIcom7600,
     'Icom IC-7600', [rlSerial, rlNetwork], 50001, DiscoverIcomRadios,
     SerialParams(9600, 8, PARITY_NONE, 1)
     ,
     3063
     , 122);

  // This radio's NETWORK link authenticates, so the editor offers user and
  // password. ApplyNetworkCredentials on the class is what USES them; this is
  // what lets the UI ask before a radio object exists.
  MarkNetworkCredentials(IC7600);
  MarkRadioSettings(IC7600, [rsFilterNumber, rsDataModeID]);

end.
