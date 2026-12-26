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
unit uKeyerConfigApply;
{$I tr4w.inc}

{
  Puts a keyer DEFINITION into the live program state.

  THIS UNIT IS NOW LOAD-BEARING, not a convenience.  The seventeen WK command
  rows were retired to csJSON, so CheckCommand no longer applies them and the
  ini no longer configures the WinKeyer at all.  If this unit does not push a
  device's settings into WinKeySettings, they are simply lost -- which is why
  the retirement and this code belong to the same piece of work.

  WHAT IT TOUCHES.  uWinKey's WinKeySettings record, which is a PACKED record
  with reserved bytes: it mirrors a wire/persistence layout, so fields are
  assigned individually and the record is never rebuilt wholesale.

  RESOLUTION, not policy.  Deciding WHICH keyer a slot uses is the profile's
  business; this unit is told the device and writes it out.  The vocabularies
  (KeyerModeSA, SidetoneFrequencySA, PortTypeSA) are the legacy spellings the
  store holds as strings, mapped back to their enums here -- the one place that
  translation belongs, since a wrong spelling silently selects the wrong value.
}

interface

uses
   uWinKey,            (* TwkTimings *)
   uKeyerConfigStore;

// Writes the device's settings into WinKeySettings.  Returns False with a
// reason when a stored vocabulary value is not one the program knows, rather
// than silently substituting a default -- a WinKeyer quietly running in the
// wrong keyer mode is the kind of fault an operator blames on the hardware.
function ApplyKeyerToWinKey(const aKeyer: TKeyerDefinition; out aError: string): boolean;

// Whether the WinKeyer is in use at all.  Separate from ApplyKeyerToWinKey
// because that is a property of the PROFILE, not of the device: the same keyer
// sits on the desk whether or not tonight's profile keys through it.  Exposed
// here so this unit stays the only one that touches WinKeySettings.
procedure SetWinKeyerEnabled(const aEnabled: boolean);

(* Which radios it keys: the slots whose CW output names it. *)
procedure SetWinKeyerRadios(const aRadio1, aRadio2: boolean);

{ Seed ONE WinKeyer into an EMPTY keyer library from the legacy WinKeySettings,
  returning True if it added one so the caller knows to write the file.

  IT LIVES HERE, not in uRadioConfigApply where it is called from, because this
  unit is the only one that touches WinKeySettings -- see SetWinKeyerEnabled
  above.  Writing the seed there would have meant exporting the enum-typed
  spelling converters and letting another unit read the legacy record, which is
  exactly the boundary this unit exists to hold. }
function SeedKeyerLibraryFromLegacy(const aKeyers: TKeyerConfigStore): boolean;

{ THE VOCABULARIES a settings screen must offer, as SPELLINGS.

  Here rather than in the form for the same reason PaletteSpellings is in
  uRadioConfigApply: this unit owns the mapping, and a list typed into the UI
  would offer a value ApplyKeyerToWinKey then refuses.  Both combos were
  DECLARED and never populated (found 2026-08-21), so keyer mode and sidetone
  frequency could not be set at all. }
function KeyerModeSpellings: TArray<string>;
function SidetoneSpellings: TArray<string>;

(* THE SIDETONE THE KEYER ITSELF IS SET TO, as a spelling, when TR4W has read it
  from the keyer on aStoredPort; '' when it has not. *)
function OwnSidetoneSpelling(const aStoredPort: string): string;

(* What a blank number of the keyer on this port is; False when TR4W's standard ones
  are used because the keyer's own have not been read. *)
function BlankTimings(const aStoredPort: string; out aTimings: TwkTimings): boolean;

implementation

uses
   SysUtils,
   Tree,           // PortType -- the kind enum the live globals still carry
   uPortAddress,   (* THE PORT-NAMING RULES, in one place: the store holds an
                     OS name now, so this unit parses one rather than matching
                     PortTypeSA's 'SERIAL n'. *)
   VC;

// The vocabulary lookups are written out rather than done with an index,
// because the STORE holds a spelling and the program holds an enum, and an
// index would re-point silently the next time either list changed.  Returning
// False on an unknown spelling is deliberate: see the interface note.
procedure SetWinKeyerEnabled(const aEnabled: boolean);
begin
   WinKeySettings.wksWinKey2Enable := aEnabled;
end;

procedure SetWinKeyerRadios(const aRadio1, aRadio2: boolean);
begin
   WinKeySettings.wksKeysRadio1 := aRadio1;
   WinKeySettings.wksKeysRadio2 := aRadio2;
end;

function KeyerModeSpellings: TArray<string>;
var
   m: TWK2KeyerMode;
begin
   SetLength(Result, Ord(High(TWK2KeyerMode)) - Ord(Low(TWK2KeyerMode)) + 1);
   for m := Low(TWK2KeyerMode) to High(TWK2KeyerMode) do
      begin
      Result[Ord(m)] := KeyerModeSA[m];
      end;
end;

function SidetoneSpellings: TArray<string>;
var
   f: TWKSidetoneFrequency;
begin
   SetLength(Result, Ord(High(TWKSidetoneFrequency)) - Ord(Low(TWKSidetoneFrequency)) + 1);
   for f := Low(TWKSidetoneFrequency) to High(TWKSidetoneFrequency) do
      begin
      Result[Ord(f)] := SidetoneFrequencySA[f];
      end;
end;

function BlankTimings(const aStoredPort: string; out aTimings: TwkTimings): boolean;
begin
   Result := wkOwnTimings(DeviceNameFromStoredPort(aStoredPort), aTimings);
end;

function OwnSidetoneSpelling(const aStoredPort: string): string;
var
   f: TWKSidetoneFrequency;
begin
   Result := '';
   if wkOwnSidetone(DeviceNameFromStoredPort(aStoredPort), f) then
      begin
      Result := SidetoneFrequencySA[f];
      end;
end;

function SeedKeyerLibraryFromLegacy(const aKeyers: TKeyerConfigStore): boolean;
var
   k: TKeyerDefinition;
begin
   // WHY THIS EXISTS.  The seventeen WK rows are csJSON, so an upgrading
   // station's WinKeyer settings are carried into the store and applied into
   // WinKeySettings -- the keyer KEYS correctly.  But the editor does not read
   // WinKeySettings; it reads the keyer LIBRARY, and nothing ever seeded that.
   //
   // So on a station that had a WinKeyer configured, every option applied and
   // none of them could be seen or changed: "where did all those winkeyer
   // options go?" (NY4I, 2026-08-21).  They had not gone anywhere, which is
   // exactly what made it hard to see.
   //
   // Same shape as the rotator library, which seeds one rotator from the legacy
   // ROTATOR TYPE / ROTATOR PORT for the same reason.
   Result := False;

   if aKeyers = nil then
      begin
      Exit;
      end;

   // ONLY INTO AN EMPTY LIBRARY.  An operator who has defined keyers has said
   // what they want, and a legacy record must not add a phantom device beside
   // them on every start.
   if aKeyers.KeyerCount > 0 then
      begin
      Exit;
      end;

   // NOTHING TO SEED FROM.  A station that never enabled a WinKeyer should get
   // an empty list, not a device it has to work out how to delete.
   if not WinKeySettings.wksWinKey2Enable then
      begin
      Exit;
      end;

   k := aKeyers.AddKeyer(aKeyers.UniqueKeyerName('WinKeyer'), kkWinKeyer);
   if k = nil then
      begin
      Exit;
      end;

   // NO "Enabled" IS SET, because a keyer definition has no such field: whether
   // the WinKeyer is in use is a property of the PROFILE, settled by
   // ApplyKeyersForProfile.  See SetWinKeyerEnabled.  The seed describes the
   // DEVICE on the desk and nothing more.
   //
   // SPELLINGS, through the same arrays the FromString functions read back --
   // the store holds 'SERIAL 1' and 'IAMBIC B', not ordinals.
   (* THE OS NAME, not the PortTypeSA token.  This wrote 'SERIAL 15' into the
     library, which is the spelling the 2026-09-13 ruling removes -- and it
     would be read back by a parser that no longer looks for it. *)
   k.Port    := EffectiveDeviceName(WinKeySettings.wksWinKey2PortName,
                                    WinKeySettings.wksWinKey2Port);

   k.WKAutospace          := WinKeySettings.wksAutospace;
   k.WKCTSpacing          := WinKeySettings.wksCTSpacing;
   k.WKIgnoreSpeedPot     := WinKeySettings.wksIgnoreSpeedSpot;
   k.WKSidetoneEnable     := WinKeySettings.wksSideTEnable;
   k.WKPaddleOnlySidetone := WinKeySettings.wksPadOnlySideT;
   k.WKPaddleSwap         := WinKeySettings.wksPaddleSwap;

   k.WKKeyerMode          := KeyerModeSA[WinKeySettings.wksKeyerMode];
   k.WKSidetoneFrequency  := SidetoneFrequencySA[WinKeySettings.wksValueList.vlSidetoneFrequency];

   k.WKWeight             := WinKeySettings.wksValueList.vlWeight;
   k.WKDitDahRatio        := WinKeySettings.wksValueList.vlDitDahRatio;
   k.WKLeadInTime         := WinKeySettings.wksValueList.vlLeadInTime;
   k.WKTailTime           := WinKeySettings.wksValueList.vlTailTime;
   k.WKFirstExtension     := WinKeySettings.wksValueList.vl1stExtension;
   k.WKKeyerCompensation  := WinKeySettings.wksValueList.vlKeyCompensation;
   k.WKPaddleSwitchpoint  := WinKeySettings.wksValueList.vlPaddleSWPoint;

   // NOT LOGGED HERE.  This unit has no logger and deliberately no MainUnit
   // dependency; the caller has both and reports it.
   Result := True;
end;

function KeyerModeFromString(const aText: string; out aMode: TWK2KeyerMode): boolean;
var
   m: TWK2KeyerMode;
begin
   Result := False;
   aMode := kmIambicB;
   for m := Low(TWK2KeyerMode) to High(TWK2KeyerMode) do
      begin
      if SameText(Trim(aText), KeyerModeSA[m]) then
         begin
         aMode := m;
         Result := True;
         Exit;
         end;
      end;
end;

function SidetoneFromString(const aText: string; out aFreq: TWKSidetoneFrequency): boolean;
var
   f: TWKSidetoneFrequency;
begin
   Result := False;
   aFreq := stf800;
   for f := Low(TWKSidetoneFrequency) to High(TWKSidetoneFrequency) do
      begin
      if SameText(Trim(aText), SidetoneFrequencySA[f]) then
         begin
         aFreq := f;
         Result := True;
         Exit;
         end;
      end;
end;

(* A STORED PORT -> THE OS NAME, AND THE ORDINAL THAT STILL SHADOWS IT.

  IT NO LONGER WALKS PortTypeSA.  That table's serial half spells 'SERIAL 15',
  which NY4I ruled out on 2026-09-13 -- "ports should be the OS name... not
  pretty but what the user would expect versus an artificial abstraction".
  Matching against it meant a store holding 'COM15' was UNRECOGNISED and a
  keyer on /dev/ttyUSB0 could not be expressed at all.

  BOTH SPELLINGS ARE READ, because a store written before the ruling holds
  'SERIAL 15': DeviceNameFromStoredPort translates that one case and passes
  everything else through untouched.  Nothing is migrated on disk; the value is
  rewritten the next time the keyer is saved.

  THE ORDINAL IS DERIVED, NOT STORED, and is empty for a device node -- which
  is correct rather than a gap.  It exists only for the sites that still ask
  `in SerialPorts`; the NAME is what gets opened. *)
function PortFromString(const aText: string; out aPort: PortType;
                        out aName: string): boolean;
begin
   aName := DeviceNameFromStoredPort(aText);

   (* DERIVED, NOT DECIDED HERE.  uPortAddress owns both directions of the
     name/ordinal rule; duplicating the arithmetic is how the five copies of
     SerialDeviceName came about in the first place. *)
   aPort := PortValueFromDeviceName(aName);

   (* TRUE EVEN WITH NO ORDINAL, and true for no port at all.  '/dev/ttyUSB0'
     is a perfectly good port that no ordinal can express, and a keyer
     definition may legitimately name no port -- the caller reports that case
     with its own message. *)
   Result := True;
end;

function ApplyKeyerToWinKey(const aKeyer: TKeyerDefinition; out aError: string): boolean;
var
   port: PortType;
   portName: string;
   mode: TWK2KeyerMode;
   freq: TWKSidetoneFrequency;

   (* Not stated, or not a number the keyer takes: the keyer's own, filled in as it opens. The standard value until
     then, never what an earlier keyer or setting left there. *)
   procedure SetTiming(const aTiming: TwkTiming; const aValue: integer);
   begin
      if (aValue < WK_LOWEST_TIMINGS[aTiming]) or (aValue > WK_HIGHEST_TIMINGS[aTiming]) then
         begin
         Exclude(WinKeySettings.wksTimingsStated, aTiming);
         wkSetTiming(aTiming, WK_STANDARD_TIMINGS[aTiming]);
         end
      else
         begin
         Include(WinKeySettings.wksTimingsStated, aTiming);
         wkSetTiming(aTiming, Byte(aValue));
         end;
   end;

begin
   aError := '';
   Result := False;

   if aKeyer = nil then
      begin
      aError := 'No keyer supplied.';
      Exit;
      end;

   if aKeyer.Kind <> kkWinKeyer then
      begin
      // A YCCC box is a different device with its own settings; this routine
      // speaks only WinKeyer. Reported rather than silently doing nothing.
      aError := Format('"%s" is not a WinKeyer.', [aKeyer.Name]);
      Exit;
      end;

   if not PortFromString(aKeyer.Port, port, portName) then
      begin
      aError := Format('Keyer "%s" has an unrecognised port "%s".',
                       [aKeyer.Name, aKeyer.Port]);
      Exit;
      end;

   // The PORT only.  Whether the WinKeyer is IN USE is a property of the
   // profile, not of the device, so wksWinKey2Enable is settled once per
   // profile by the caller -- see ApplyKeyersForProfile.  Enabling it here
   // would mean a profile that stops using the keyer could never turn it off,
   // because nothing would run to say so.
   //
   // BOTH, AND THE NAME IS THE ONE THAT OPENS.  The ordinal is kept beside it
   // for the sites that still ask what kind of port this is.
   WinKeySettings.wksWinKey2Port     := port;
   WinKeySettings.wksWinKey2PortName := portName;

   if Trim(aKeyer.WKKeyerMode) <> '' then
      begin
      if not KeyerModeFromString(aKeyer.WKKeyerMode, mode) then
         begin
         aError := Format('Keyer "%s" has an unrecognised keyer mode "%s".',
                          [aKeyer.Name, aKeyer.WKKeyerMode]);
         Exit;
         end;
      WinKeySettings.wksKeyerMode := mode;
      end;

   (* None chosen: the keyer's own, read as it opens. *)
   WinKeySettings.wksSidetoneStated := Trim(aKeyer.WKSidetoneFrequency) <> '';
   if WinKeySettings.wksSidetoneStated then
      begin
      if not SidetoneFromString(aKeyer.WKSidetoneFrequency, freq) then
         begin
         aError := Format('Keyer "%s" has an unrecognised sidetone frequency "%s".',
                          [aKeyer.Name, aKeyer.WKSidetoneFrequency]);
         Exit;
         end;
      WinKeySettings.wksValueList.vlSidetoneFrequency := freq;
      end;

   WinKeySettings.wksAutospace       := aKeyer.WKAutospace;
   WinKeySettings.wksCTSpacing       := aKeyer.WKCTSpacing;
   WinKeySettings.wksIgnoreSpeedSpot := aKeyer.WKIgnoreSpeedPot;
   WinKeySettings.wksSideTEnable     := aKeyer.WKSidetoneEnable;
   WinKeySettings.wksPadOnlySideT    := aKeyer.WKPaddleOnlySidetone;
   WinKeySettings.wksPaddleSwap      := aKeyer.WKPaddleSwap;
   WinKeySettings.wksRadio1KeyPort   := aKeyer.WKRadio1KeyPort;
   WinKeySettings.wksRadio2KeyPort   := aKeyer.WKRadio2KeyPort;

   SetTiming(wtWeight,         aKeyer.WKWeight);
   SetTiming(wtLeadIn,         aKeyer.WKLeadInTime);
   SetTiming(wtTail,           aKeyer.WKTailTime);
   SetTiming(wtRatio,          aKeyer.WKDitDahRatio);
   SetTiming(wtFirstExtension, aKeyer.WKFirstExtension);
   SetTiming(wtCompensation,   aKeyer.WKKeyerCompensation);
   SetTiming(wtSwitchpoint,    aKeyer.WKPaddleSwitchpoint);

   Result := True;
end;

end.
