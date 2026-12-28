(*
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
*)
unit uRadioIcom7700;
{$I ..\tr4w.inc}

(*
  Icom IC-7700 -- CI-V address $74.

  One of only TWO radios in this migration batch that get the FULL Icom profile
  rather than the read-limited one.  That is not a guess from the model number:
  LOGRADIO's IcomRadiosThatSupportRIT and IcomRadiosThatSupportVFOB both list
  IC7700 and IC7800, and no other unmigrated CI-V model appears in either set.
  Those sets were built from bench work over years, so they decide it.

  Full profile means the inherited TIcomRadio behaviour: $25/$26 VFO-B frequency
  and mode reads, $21 RIT read, $0F split read, $1C TX status -- all the things
  uRadioIcomLegacy has to no-op for the older radios.

  SERIAL AND NETWORK.  The rig has its own LAN port and is registered
  [rlSerial, rlNetwork] like every other network Icom (03935174, NY4I: "the 7700
  is a network radio. That was an oversight.").  An earlier version of this
  comment said serial only; the registration below is the authority.

  ****  NOT BENCH-VALIDATED, on either link -- keep on the tester list  ****

  BENCH NOTES (issue 31):
  - Confirm the four reads above actually answer rather than NAK.  If any of
    them NAKs, this radio belongs on the read-limited profile for that command
    instead -- which is a capability change, not a protocol rewrite.  Hamlib
    (rigs/icom/ic7700.c, ic7700_rig_open) sets x25cmdfails and x26cmdfails to
    1 for this model, and with x25x26_always = 0 that means it NEVER sends
    $25/$26 here and never re-probes them (its generic probe runs only while
    the flags are -1; icom_rig_open does not reset them, and only a SATMODE
    change does, which this rig has not got), so Hamlib always takes its
    non-$25/$26 path on this model.  TR4W has no such fallback: a refused $25/$26 is not demoted at
    run time (review 2026-11-16, reported to NY4I).  That is the first thing
    to watch.
  - No $07 $D2: Hamlib lists VFO A/B/MEM only, so FSupportsActiveVFOQuery stays
    at the base default (False).
  - FTransceiveMenuBytes is NOT set here, so the CI-V transceive read at link-up
    asks $1A $05 $01 $50 -- the IC-7610/IC-7760 item.  The 7700's own item is
    unconfirmed: one note suggests $00 $95, but no second source (Hamlib, the D7
    tree, a manual in docs/) has been found, so it is not written in.  Read the
    set-mode item from the radio's manual or menu on the bench and set it in the
    constructor, as the IC-7100/7300MK2/9700/905/705 do.
*)

interface

uses uFactoryRadioBase, uRadioIcomBase, uRadioIcomModern, uRadioRegistry, VC;

type
  TIcom7700Radio = class(TIcomModernRadio)
  public
    constructor Create; reintroduce;
  end;

implementation

uses Log4D, uIcomNetworkDiscovery;

var
  logger: TLogLogger;

constructor TIcom7700Radio.Create;
begin
  inherited Create;
  RadioAddress := $74;
  radioModel := 'Icom IC-7700';
  logger.Info('[TIcom7700Radio.Create] Created IC-7700 instance with CI-V address $74');
   // Capabilities from LOGRADIO's RadioSupports* lists.  These say what the
   // RADIO can do; the operator's config setting says what they WANT.  Both
   // are required -- a user can enable CW-by-CAT on a radio that cannot do it.
   FCapabilities.Flags := FCapabilities.Flags + [rcCWByCAT, rcCWSpeedSync];

   (* NO rcSpectrum, AND THAT IS A FINDING RATHER THAN AN OMISSION.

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
     rcSpectrum above and a DeclareScopeGeometry with the measured numbers. *)
   // PTT by CAT: "Yes" in the TR4W Feature to Radio Feature Matrix (issue 36).
   FCapabilities.PTTByCAT := pbcConfirmed;
end;

// NAMED unit-level constructors, not anonymous functions.  None of these
// captured anything, so the anonymous form bought nothing and cost a
// closure-capable compiler; TRadioCtor is a plain procedure pointer now.
function CreateIcom7700: TFactoryRadioBase;
begin
   Result := TIcom7700Radio.Create;
end;

initialization
  logger := TLogLogger.GetLogger('uRadioIcom7700');
  RegisterRadio(IC7700,
     CreateIcom7700,
     'Icom IC-7700', [rlSerial, rlNetwork], 50001, DiscoverIcomRadios,
     SerialParams(19200, 8, PARITY_NONE, 1)
     ,
     3062
     , 116);

  // The network link authenticates, as on every other network Icom.
  MarkNetworkCredentials(IC7700);
  MarkRadioSettings(IC7700, [rsFilterNumber, rsDataModeID]);

end.
