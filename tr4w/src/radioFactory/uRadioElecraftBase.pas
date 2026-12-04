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
unit uRadioElecraftBase;
{$I ..\tr4w.inc}

{
  What every Elecraft radio has in common, regardless of how it is connected.

  The K2/K3/KX3 (serial) and the K4 (network) are separate classes with separate
  transports, and until 2026-08-04 they were separate all the way down to
  TFactoryRadioBase -- so any fact true of "Elecraft" had to be stated twice.
  That is not hypothetical.  Both parsed the same IF response, they drifted, and
  it cost:

    * the SAME RIT/XIT bug had to be found and fixed TWICE -- each copy wrote
      only the legacy scalar and not the per-VFO offset the radio window reads,
      so the serial K3 and the serial K4 each showed a blank indicator until
      someone noticed, separately, months apart;
    * the IF length guard was fixed in one copy and left broken in the other.

  DECODING was lifted out first, into uElecraftIF -- a pure function over a
  string, unit-tested against captured responses (uTestElecraftIF).  APPLYING
  stayed duplicated, on the reasoning that the two radios legitimately differ in
  what they do with a decoded IF.  Reading both bodies side by side, they differ
  in ONE statement out of about fifty: the K3 selects between VFOs, the K4 uses
  the SWAP model (A/B exchange contents, so A is always the operating VFO) and
  must not be told to switch.

  So the apply lives here too, and that one statement is a virtual --
  SelectOperatingVFO -- which is what the difference actually is.  A difference
  worth one override is not a reason to keep a second copy of the other forty
  nine lines.

  ModeStrToMode came along for the same reason: both copies were
  character-for-character wrappers of the shared uElecraftIF decode.

  BN AND SetBand LIVE HERE TOO (issue #412, 2026-11-30), for the same reason
  and because the copies had drifted into two defects:

    * each driver's BN arm WROTE THE BAND, and re-queried whenever the BN band
      differed from the band the frequency gave.  The K4's BN is its band
      SETTING, which the dial can leave: on 30m tuned to 12.9 MHz, BN said 30m,
      FA/IF said 20m, the re-query asked for both again, and TR4W sent the
      re-query 38,710 times in 29 seconds while the band display flipped.  The
      frequency is now the ONLY source of a band (FA/FB/IF), and BN only says
      "the radio's band setting moved -- ask for the rest" -- once per change,
      per VFO (HandleBandReport).  BN$ also wrote VFO A's band; it writes none.
    * the K4's SetBand built the BN code and then sent Ord(band) instead,
      which is one band off ("BN 5;" -- the K4's 20m -- for 30m).  One code
      table now, ElecraftBandCode, and one SetBand.
}

interface

uses
   uFactoryRadioBase, uRadioKYBase, uRadioBand;

(* The Elecraft BN band code for a band -- '00' (160 m) .. '10' (6 m), the
  K3/KX3/K4 table -- or '' for a band the BN command cannot name.  Pure, so
  the table can be pinned without a radio. *)
function ElecraftBandCode(band: TRadioBand): string;

(* An on/off report's data ('0' or '1', as in XTn; or RTn;).  False -- and
  isOn untouched -- for anything else, above all the radio's '?' for a command
  it does not accept: the K4 answers XT$; with 'XT?', and reading that as
  "not '1'" switched VFO A's XIT off (issue #412).  Pure. *)
function ElecraftOnOff(const sData: string; out isOn: boolean): boolean;

const
   (* What the operator is shown, for every Elecraft that reports it. *)
   ELECRAFT_TX_TEST_REASON = 'TX test mode';

type
   TElecraftRadio = class(TKYRadio)
   private
      (* THE LAST BN NUMBER THE RADIO REPORTED, PER VFO (issue #412).  Not a
        band: the number as the radio sent it, so a code outside the HF table
        (a K4 transverter band) is still a distinct value.  FBandCodeHeard
        False = nothing reported on THIS link -- cleared in ResetPerLinkState
        (Connect, and a serial reopen), so the first BN of every link
        re-queries.  Written on the reading thread (HandleBandReport) and the
        polling thread (ResetPerLinkState, when no link is up); plain integers
        and booleans, no managed type. *)
      FBandCode: array[TVFO] of integer;
      FBandCodeHeard: array[TVFO] of boolean;
   protected
      procedure DeclareCWProsigns; override;

      (* A BN (whichVFO = A) or BN$ (B) report.  Re-queries the radio's state
        when the number differs from the last one this VFO reported on this
        link -- and ONLY then.  NEVER WRITES A BAND: the band comes from the
        frequency (FA, FB, IF), because BN is the radio's band SETTING and
        the dial can leave it -- see the unit header. *)
      procedure HandleBandReport(whichVFO: TVFO; const sCode: string);

      (* What to ask after the band setting moved.  A TRAIT OF THE SUBCLASS;
        the base never asks which radio it is.  (The K4's string used to add
        IF$; it is gone -- see HandleIFReport.  The two strings are identical
        now.) *)
      function  BandChangeQueries: string; virtual; abstract;

      // Apply a decoded IF (Transceiver Information) response to this radio's
      // state.  Decoding is uElecraftIF.ParseElecraftIF; this is everything
      // after it.
      function  ParseIFCommand(cmd: string): boolean;

      // THE ONE THING THE K3 AND K4 DO DIFFERENTLY with an IF response.
      //
      // The K3 selects between VFOs, so it reports which one is receiving and
      // TR4W follows.  The K4 uses the swap model -- A and B exchange contents,
      // so A is ALWAYS the operating VFO -- and calling SetActiveVFO there
      // would fight the radio.  Base does the K3 thing; the K4 overrides with
      // nothing.
      procedure SelectOperatingVFO(rxVFOIsB: boolean); virtual;

      // Elecraft wire-format helper, shared for the same reason.
      function  ModeStrToMode(sMode: string; sDataMode: string): TRadioMode;
      (* A new link has reported no band yet -- then the base's list.  Reached
        from Connect (first connect, network reconnect) and from a serial
        reopen, which does not go through Connect. *)
      procedure ResetPerLinkState; override;

      (* An IF report.  A '$'-addressed one (whichVFO = B) is LOGGED AND
        DROPPED: the K4 Programmer's Reference gives IF no sub-receiver form,
        the K4 answers IF$ with a plain IF carrying VFO A, and an IF carries
        RIT, XIT, split and TX state that no VFO-B reply is documented to
        report.  A plain IF goes to ParseIFCommand.  Issue #412. *)
      procedure HandleIFReport(whichVFO: TVFO; const sData: string);
   public
      (* BN<code>; from ElecraftBandCode.  vfo is not used: BN addresses VFO A,
        as both drivers' copies did before (issue #412 changed only the code). *)
      procedure SetBand(band: TRadioBand; vfo: TVFO = nrVFOA); override;
   end;

implementation

uses
   SysUtils,
   // The comment that used to sit here said "the logger this radio was given at
   // connect" -- and that is exactly right, which is why MainUnit is NOT needed:
   // the logger is a FIELD on TFactoryRadioBase, not the main window's global.
   uElecraftIF;     // the pure decode: ParseElecraftIF, ElecraftModeToRadioMode

procedure TElecraftRadio.DeclareCWProsigns;
begin
   // Elecraft KY spellings.  Order: half space, SN, AR, SK, BT.
   //
   // The half space is a whole space: a KY string has no half space.
   //
   // '' FOR SN IS DELIBERATE AND IS NOT "undeclared".  Elecraft has no SN, so
   // TR4W's '!' is CONSUMED and keys nothing -- which is not the same as
   // letting '!' through to be keyed as a literal character.  See
   // TFactoryRadioBase.CWProsign, where a declared-but-empty spelling and an
   // undeclared grammar are two different answers.
   FCapabilities.CWProsigns := CWProsigns(' ', '', '+', '*', '=');
end;

procedure TElecraftRadio.SelectOperatingVFO(rxVFOIsB: boolean);
begin
   if rxVFOIsB then
      begin
      Self.SetActiveVFO(nrVFOB);
      end
   else
      begin
      Self.SetActiveVFO(nrVFOA);
      end;
end;

function TElecraftRadio.ParseIFCommand(cmd: string): boolean;
var
   info: TElecraftIF;
   err: TElecraftIFError;
   vfo: TRadioVFO;
begin
   Result := false;

   err := ParseElecraftIF(cmd, info);
   if err <> ifeNone then
      begin
      logger.Error('[ParseIFCommand] %s', [ElecraftIFErrorText(err, cmd)]);
      Exit;
      end;

   // Base setters, not the raw scalars: they also write the per-VFO RITOffset
   // the radio window reads (uFactoryRadioBase.GetRITOffset).  On a SERIAL
   // Elecraft (AI off, IF;FB; polling) this IF response is the ONLY ongoing
   // RIT/XIT source -- the K4's network AI path at RT/XT/RO writes vfo[] itself
   // -- so writing just the scalar left the window indicator stuck off.  That
   // is the bug that was found and fixed twice, once per copy.
   Self.SetRITOffset(info.RITXITOffsetHz);
   Self.SetXITOffset(Self.localRITOffset);   // one shared register on Elecraft
   logger.trace('[ParseIFCommand] RITOffset = %d', [Self.localRITOffset]);

   Self.SetRITOn(info.RITOn);
   Self.SetXITOn(info.XITOn);
   logger.trace('[ParseIFCommand] RIT is %s, XIT is %s',
                [BoolToStr(info.RITOn, True), BoolToStr(info.XITOn, True)]);

   if info.Transmitting then
      begin
      Self.RadioState := rsTransmit;
      end
   else
      begin
      Self.RadioState := rsReceive;
      end;

   Self.SetSplitOn(info.SplitOn);

   // Route to the RX (operating) VFO reported by the IF 'v' field.  Whether
   // this radio should also be told to SWITCH to it is per-model: see
   // SelectOperatingVFO.
   if not info.RXVFOIsB then
      begin
      vfo := Self.vfo[nrVFOA];
      end
   else
      begin
      vfo := Self.vfo[nrVFOB];
      end;
   SelectOperatingVFO(info.RXVFOIsB);

   vfo.frequency := info.FrequencyHz;
   // Serial polling only sends IF;FB; (AI off), so BN never arrives on a band
   // change -- derive band from frequency here, as every other modern radio
   // class does (Icom/Flex/TS-890).  Keeps the band label in sync when the
   // operator changes bands on the radio.
   vfo.band := FreqToRadioBand(info.FrequencyHz);
   vfo.mode := ModeStrToMode(info.ModeChar, info.DataModeChar);
   Result := true;
end;

function TElecraftRadio.ModeStrToMode(sMode: string; sDataMode: string): TRadioMode;
var
   problem: string;
begin
   // The mapping itself lives in uElecraftIF alongside the IF decode.
   Result := ElecraftModeToRadioMode(sMode, sDataMode, problem);
   if problem <> '' then
      begin
      logger.Error('[ModeStrToMode] %s', [problem]);
      end;
end;

function ElecraftOnOff(const sData: string; out isOn: boolean): boolean;
begin
   Result := (sData = '0') or (sData = '1');
   if Result then
      begin
      isOn := sData = '1';
      end;
end;

function ElecraftBandCode(band: TRadioBand): string;
begin
   case band of
      rb160m: Result := '00';
      rb80m:  Result := '01';
      rb60m:  Result := '02';
      rb40m:  Result := '03';
      rb30m:  Result := '04';
      rb20m:  Result := '05';
      rb17m:  Result := '06';
      rb15m:  Result := '07';
      rb12m:  Result := '08';
      rb10m:  Result := '09';
      rb6m:   Result := '10';
   else
      begin
      Result := '';
      end;
   end;
end;

procedure TElecraftRadio.ResetPerLinkState;
var
   v: TVFO;
begin
   (* WHAT THE LAST LINK SAID IS NOT WHAT THIS ONE WILL SAY.  Without this, a
     radio whose band setting is unchanged across a reconnect -- the usual
     case -- would never get the re-query its first BN should trigger, and
     FirstProcessMessage (which runs Initialize) is armed only once per
     object, not per link. *)
   for v := Low(TVFO) to High(TVFO) do
      begin
      FBandCodeHeard[v] := False;
      FBandCode[v] := 0;
      end;
   inherited ResetPerLinkState;
end;

procedure TElecraftRadio.HandleIFReport(whichVFO: TVFO; const sData: string);
begin
   if whichVFO = nrVFOB then
      begin
      logger.Debug('[HandleIFReport] IF$ reply (%s) ignored -- IF has no VFO B form', [sData]);
      Exit;
      end;
   Self.ParseIFCommand(sData);
end;

(* '$' for VFO B, as the wire spells it -- for the log lines only. *)
function BNSuffix(whichVFO: TVFO): string;
begin
   if whichVFO = nrVFOB then
      begin
      Result := '$';
      end
   else
      begin
      Result := '';
      end;
end;

procedure TElecraftRadio.HandleBandReport(whichVFO: TVFO; const sCode: string);
var
   code: integer;
begin
   code := StrToIntDef(Trim(sCode), -1);
   if code < 0 then
      begin
      logger.Warn('[HandleBandReport] BN%s with a non-numeric band (%s) -- ignored',
                  [BNSuffix(whichVFO), sCode]);
      Exit;
      end;

   if FBandCodeHeard[whichVFO] and (FBandCode[whichVFO] = code) then
      begin
      (* The SAME setting again -- most often the radio answering our own
        re-query.  Asking again here is what made the loop. *)
      logger.Trace('[HandleBandReport] BN%s%.2d unchanged', [BNSuffix(whichVFO), code]);
      Exit;
      end;

   (* Remember BEFORE sending, so the answer to this re-query -- which carries
     BN and BN$ -- finds the value already recorded. *)
   FBandCode[whichVFO] := code;
   FBandCodeHeard[whichVFO] := True;
   logger.Debug('[HandleBandReport] BN%s%.2d -- band setting changed, re-querying %s',
                [BNSuffix(whichVFO), code, BandChangeQueries]);
   Self.SendToRadio(BandChangeQueries);
end;

procedure TElecraftRadio.SetBand(band: TRadioBand; vfo: TVFO = nrVFOA);
var
   code: string;
begin
   code := ElecraftBandCode(band);
   if code = '' then
      begin
      logger.Error('[SetBand] band %d has no Elecraft BN code -- nothing sent', [Ord(band)]);
      Exit;
      end;
   Self.SendToRadio('BN' + code + ';');
end;

end.
