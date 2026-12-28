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
unit uBandmap;
{$I tr4w.inc}
{$IMPORTEDDATA OFF}
interface

uses
  uConfigValues,
  SysUtils,
  uMenu,
  uCTYDAT,
  uSpots,
  TF,
  VC,
  uTelnet,
  uWinKey,
(* Windows: named but used nowhere in this unit (2026-09-08). *)
  LogCW,
  LogEdit,
  uGradient,
  uCallsigns,
  LogStuff,
  LogSubs2,
  LogK1EA,
  LogWind,
  LogRadio,
  LogDupe,
  LOGSUBS1,
  Tree
  ,
  uAppStrings,   (* SInBandLockoutRefused *)
  uTR4WStrings;

{
const
  bm_hotkey_escape                      = 1;
  bm_hotkey_delete                      = 2;
  bm_hotkey_return                      = 3;
  bm_hotkey_pause                       = 4;
}

(* TBandMapButtons IS DELETED (2026-09-08). A record of HMENU and PAnsiChar,
  declared and referenced NOWHERE -- checked with the comment-blanking reader.
  It described the buttons of the Win32 band map, which is a designed LCL form
  (uBandMapForm) now, and it was the last thing in this unit that named a
  Windows type. *)
  {
  const
    BandMapButtonsCount                   = 6;
    BandMapButtonsArray                   : array[0..BandMapButtonsCount - 1] of TBandMapButtons =
      (
      (Menu: Ord(BAB); Text: 'All bands'),
      (Menu: Ord(BAM); Text: 'All modes'),
      (Menu: Ord(BCQ); Text: 'Display CQ'),
      (Menu: Ord(BDD); Text: 'Dupe display'),
      (Menu: Ord(VBE); Text: 'VHF band'),
      (Menu: Ord(WBE); Text: 'WARC band')
      );
  }
type
   (* WHO CHOSE THE RADIO (issue 406).

     strBySettings -- a click or NEXTBANDMAP: BAND MAP SO2R DISPLAY may send
     the spot to the other radio, and QSY INACTIVE RADIO says whether this
     is an inactive-radio tune.

     strNamed -- NEXTBANDMAP_ACTIVE / _INACTIVE: the radio passed is the one
     tuned, and it alone says whether this is an inactive-radio tune. The
     operator's settings are not changed to get that. *)
   TSpotTuneRadio = (strBySettings, strNamed);

(* Where to transmit for a spot heard at aQsxHz, moved by aQzbOffset. 0 when the
  spot gives no other frequency: no split. *)
function SpotTransmitFrequency(aQsxHz, aQzbOffset: integer): integer;

(* Tunes to the spot and, unless the spot is a CQ/NEW marker or goes to the
  inactive radio, puts its call in the call window. TRUE when it put the call
  there -- the one case BAND MAP CLICK GOES TO EXCHANGE acts on (issue 185).
  A caller that does not care ignores the result. *)
function TuneRadioToSpot(Spot: TSpotRecord; Radio: RadioType;
                         aChoice: TSpotTuneRadio = strBySettings): boolean;

(* TuneRadioToSpot, and aRefused says the in-band lockout or the radio's
  transverter turned the tune away (the notice is up, and nothing was tuned). The one
  caller that follows the tune with work of its own needs to know. *)
function TuneToSpot(Spot: TSpotRecord; Radio: RadioType;
                    aChoice: TSpotTuneRadio; out aRefused: boolean): boolean;

(* ISSUE 544, THE ONE ROUTINE FOR "TUNE THE INACTIVE RADIO TO THIS SPOT", asked
  by the band map's double-click (QSY INACTIVE RADIO on, aChoice
  strBySettings) and by its right-click item "Tune inactive radio to <call>"
  (aChoice strNamed, so the switch and BAND MAP SO2R DISPLAY play no part and
  nothing is written to either).

  Tunes first, so the in-band lockout can refuse BEFORE anything else moves:
  a refused tune loads no Alt-D call and leaves the mode alone. Then the
  Alt-D call is loaded and checked for a dupe on the inactive radio, the
  band map's step anchor notes the spot, and the operator stays in CQ on the
  active radio. The caller puts the focus back. TRUE when the radio was tuned. *)
function TuneInactiveRadioToSpot(const Spot: TSpotRecord;
                                 aChoice: TSpotTuneRadio): boolean;

(* PURE: may the right-click item tune the inactive radio? Two radio mode on,
  both radios with a frequency (the double-click asks the same), a spot
  chosen, and that spot a station (not a CQ or NEW marker). *)
function InactiveTuneItemEnabled(aTwoRadioMode, aBothRadiosTuned, aSpotChosen,
                                 aSpotIsMarker: boolean): boolean;

(* PURE: does the in-band lockout refuse this tune? aHeld is the lockout
  being on with the other radio connected. The radio tuned is the inactive one
  (aTuneIsInactive) or the active one; the rule is that a radio may not be
  moved onto the band the OTHER radio holds, unless it is already there. *)
function InBandLockoutRefuses(aHeld, aTuneIsInactive: boolean;
                              aInactiveBandMemory, aActiveBand, aEntryBand,
                              aOtherBand: BandType): boolean;

(* WHAT THE OPERATOR IS TOLD THEN. It said "ERROR: 2 Radios on single band" of
  two radios that were not, because the click had been refused (NY4I,
  2026-12-24). *)
function InBandLockoutText(aTunedRadio: integer; aBand: BandType): string;

(* PURE: is this tune the inactive radio's? It decides which radio the in-band
  lockout checks and whether the call stays out of the call window. *)
function SpotTuneIsForInactive(aNamed, aRadioIsInactive, aQsyInactive,
                               aTwoRadioMode: boolean): boolean;

(* ISSUE 185, PURE: the cursor goes to the EXCHANGE window after a spot tune
  only when the operator turned BAND MAP CLICK GOES TO EXCHANGE on AND the
  tune put the spot's call in the call window. Otherwise it stays in the call
  window, which is D7's behaviour and the default. *)
function SpotTuneFocusesExchange(aOptionOn, aCallPlaced: boolean): boolean;

(* Puts the cursor where SpotTuneFocusesExchange says, for this setting:
  the exchange window, or the call window. aCallPlaced is TuneRadioToSpot's
  answer. *)
procedure FocusEntryAfterSpotTune(aCallPlaced: boolean);

var
  // WHAT IS LEFT.  Everything else that stood here -- the list box and status bar
  // handles, the background brush, the DRAWITEMSTRUCT pointer, the measured
  // frequency width, the status-bar panel pixel table, the focus-freeze flags --
  // described a Win32 control.  The control is a TDrawGrid on uBandMapForm now,
  // and a form owns its own widgets.
  //
  // These three are OPERATOR SETTINGS (BANDMAP ITEM HEIGHT, BANDMAP ITEM WIDTH,
  // BAND MAP DISPLAY GHZ) and are read from the CFG table by address, so they
  // stay module-level rather than becoming form fields.
  PreviousDisplayedBandmapBand: BandType;

implementation
uses
   MainUnit, uAppLogger,
   uCrashLog,        // OnMainThread
   uDupesheet,
   uDXSpotParse,     // SpotCallIsCQMarker / SpotCallIsNewMarker, SpotCommentForDisplay
   uSettingsModel;   // Settings.BandMap -- the eight display filters

(* WHAT TYPING A CALL AND THEN PRESSING SPACE DOES, FOR A CALL A SPOT CLICK
  FILLED IN (issue 244), plus the spot's comment (issue 247).

  Typing runs only ShowPartialCallMults (from CallWindowChange); the full
  needs / mult / name / country pass is ShowStationInformation, which Space and
  Enter run. A spot click used to stop at the field write, so the needs strip
  and the "Mult needs for" header waited for a keystroke. This runs the SAME
  routine -- nothing is derived a second time -- and then the comment.

  It logs nothing and moves no focus (TuneRadioToSpot has already returned focus
  to the call field). A dupe still shows: DispalayB4 below and ShowInformation
  from CallWindowChange are untouched.

  StationInformationCall is a latch against repeats that only a logged QSO
  clears; a click is a deliberate new look, so it is cleared first. Nothing is
  done unless the field really holds the spot's call (the call is refused when
  it is our own) or off the main thread, where the panels must not be touched. *)
procedure ShowClickedSpotInformation(const Spot: TSpotRecord);
begin
  if not OnMainThread then
     begin
     Exit;
     end;
  if CallWindowString <> Spot.FCall then
     begin
     Exit;
     end;
  StationInformationCall := '';
  ShowStationInformation(CallWindowString);
  DisplaySpotComment(SpotCommentForDisplay(SpotNotesText(Spot)));
  (* AND THE LOOKUP SPACE WOULD BROADCAST (issue 49), so a listener such as
    DXView loads the clicked call as it does a typed one. *)
  BroadcastLookupForCall(CallWindowString);
end;

function SpotTuneFocusesExchange(aOptionOn, aCallPlaced: boolean): boolean;
begin
   Result := aOptionOn and aCallPlaced;
end;

procedure FocusEntryAfterSpotTune(aCallPlaced: boolean);
begin
   if SpotTuneFocusesExchange(Settings.BandMap.ClickGoesToExchange, aCallPlaced) then
      begin
      tExchangeWindowSetFocus;
      end
   else
      begin
      tCallWindowSetFocus;
      end;
end;

function SpotTuneIsForInactive(aNamed, aRadioIsInactive, aQsyInactive,
                               aTwoRadioMode: boolean): boolean;
begin
   if aNamed then
      begin
      Result := aRadioIsInactive;
      end
   else
      begin
      Result := aQsyInactive and aTwoRadioMode;
      end;
end;

function InactiveTuneItemEnabled(aTwoRadioMode, aBothRadiosTuned, aSpotChosen,
                                 aSpotIsMarker: boolean): boolean;
begin
   Result := aTwoRadioMode and aBothRadiosTuned and aSpotChosen and
             (not aSpotIsMarker);
end;

function InBandLockoutText(aTunedRadio: integer; aBand: BandType): string;
var
   band: string;
begin
   band := string(BandStringsArrayWithOutSpaces[aBand]);
   if aBand in [Band160..Band2] then
      begin
      band := band + ' m';
      end;
   Result := UnicodeFormat(SInBandLockoutRefused, [aTunedRadio, band, 3 - aTunedRadio]);
end;

function InBandLockoutRefuses(aHeld, aTuneIsInactive: boolean;
                              aInactiveBandMemory, aActiveBand, aEntryBand,
                              aOtherBand: BandType): boolean;
begin
   if not aHeld then
      begin
      Result := False;
      end
   else if aTuneIsInactive then
      begin
      Result := (aInactiveBandMemory <> aEntryBand) and (aEntryBand = aOtherBand);
      end
   else
      begin
      Result := (aActiveBand <> aEntryBand) and (aEntryBand = aOtherBand); // 4.92.1
      end;
end;

(* NO FREQUENCY because there is no radio. A connected one that cannot say where
  it is (an IC-9700 in satellite mode) is there, and must not turn the two radio
  settings off for the session. IsOperational too: a network radio that is
  switched off counts as connected while TR4W keeps trying. *)
function RadioIsAbsent(aRadio: RadioPtr): boolean;
begin
   Result := (aRadio^.FilteredStatus.Freq = 0) and
             ((aRadio^.tFactoryObject = nil)             or
              (not aRadio^.tFactoryObject.IsConnected)   or
              (not aRadio^.tFactoryObject.IsOperational) or
              aRadio^.tFactoryObject.VFOsAddressable);
end;

function SpotTransmitFrequency(aQsxHz, aQzbOffset: integer): integer;
begin
  Result := 0;
  if (aQsxHz > 0) and (aQsxHz + aQzbOffset > 0) then
     begin
     Result := aQsxHz + aQzbOffset;
     end;
end;

function TuneRadioToSpot(Spot: TSpotRecord; Radio: RadioType;
                         aChoice: TSpotTuneRadio): boolean;
var
  refused: boolean;
begin
  Result := TuneToSpot(Spot, Radio, aChoice, refused);
end;

function TuneToSpot(Spot: TSpotRecord; Radio: RadioType;
                    aChoice: TSpotTuneRadio; out aRefused: boolean): boolean;
var
  EntryBand: BandType;
  EntryMode: ModeType;
  lockout: TOtherRadioBand;
  otherBand: BandType;
  //  Index                                 : integer;
  QZBOffset: integer;
  splitTX: integer;
  named: boolean;
  forInactive: boolean;
  heldCheckIsInactive: boolean;
  tunedRadio: integer;
  tuned: RadioPtr;
const
  MAX_QZB_OFFSET = 30;
begin
  Result := False;
  aRefused := False;
  if (OpMode = SearchAndPounceOpMode) then
     begin
     LastSPFrequency := ActiveRadioPtr^.LastDisplayedFreq;
     LastSPMode := ActiveMode;
     end;

  //?
  EntryBand := NoBand;
  EntryMode := NoMode;
  logger.Trace('Entering TuneRadioToSpot %s - %d', [Spot.FCall,
    Spot.FFrequency]);
  GetBandMapBandModeFromFrequency(Spot.FFrequency, EntryBand, EntryMode);
  if (EntryBand = NoBand) then
     begin
     logger.trace('Exiting TuneRadioToSpot due to NoBand');
     exit;
     end;
  (* THE NOTICE BELONGS TO THE SPOT BEFORE THIS ONE (NY4I on the air,
    2026-11-28: "DR1A is a dupe!!" stayed up beside the next call). Cleared
    HERE, ahead of every notice this tune can raise. *)
  ClearQuickDisplayText;
  (* THESE THREE ARE RUN-TIME STATE WRITTEN INTO SETTINGS, so the operator's
    configured values are kept first, as forced (NY4I, 2026-11-15): the file
    keeps what the operator chose, not "off because radio 2 was switched off"
    or the last spot's radio. Once per property; cheap after the first. *)
  Settings.KeepStationValue('QSY INACTIVE RADIO', True);
  if RadioIsAbsent(@Radio1) or RadioIsAbsent(@Radio2) then
     begin
     Settings.KeepStationValue('BAND MAP SO2R DISPLAY', True);
     Settings.KeepStationValue('IN BAND LOCKOUT', True);
     Settings.BandMap.So2rDisplay := False;
     Settings.So2r.QsyInactiveRadio := False;
     Settings.So2r.InBandLockout := False;
     end;
  (* NOT WITHOUT TWO RADIO MODE (NY4I, 2026-11-28): this sends the spot to the
    other radio, which is a two radio rule. *)
  named := aChoice = strNamed;
  if (not named) and Settings.BandMap.So2rDisplay and
     Settings.So2r.TwoRadioMode then
     begin
     // B1: was (not WKBusy).  This is the WIDEST of the B1 substitutions -- CPU,
     // CAT and YCCC keying now also block a same-band SO2R spot tune, where
     // before only the WinKeyer did.  4.105.15
     if (ActiveBand = Spot.FBand) and (not CWStillBeingSent) then
        begin
        Radio := ActiveRadio;
        Settings.So2r.QsyInactiveRadio := False;
        end
     else
        begin
        Settings.So2r.QsyInactiveRadio := True;
        Radio := InactiveRadio;
        end;
     end;
  (* THE LOCKOUT COMPARES WITH THE RADIO THAT IS NOT BEING TUNED, and only
    while that one is connected (logstuff.OtherRadioBand). *)
  (* Asked AFTER the SO2R display block, which can change both the radio and
    QSY INACTIVE RADIO. *)
  forInactive := SpotTuneIsForInactive(named, Radio = InactiveRadio,
                                       Settings.So2r.QsyInactiveRadio,
                                       Settings.So2r.TwoRadioMode);
  (* The held arm below has always read QSY INACTIVE RADIO alone. *)
  if named then
     begin
     heldCheckIsInactive := forInactive;
     end
  else
     begin
     heldCheckIsInactive := Settings.So2r.QsyInactiveRadio;
     end;
  lockout := obOff;
  if Settings.So2r.InBandLockout then
     begin
     if forInactive then
        begin
        lockout := OtherRadioBand(InActiveRadioPtr, otherBand);
        end
     else
        begin
        lockout := OtherRadioBand(ActiveRadioPtr, otherBand);
        end;
     end;
  if InBandLockoutRefuses(lockout = obHeld, heldCheckIsInactive,
                          InActiveRadioPtr.BandMemory, ActiveBand, EntryBand,
                          otherBand) then
     begin
     tunedRadio := 1;
     if (ActiveRadio = RadioTwo) <> heldCheckIsInactive then
        begin
        tunedRadio := 2;
        end;
     QuickDisplay(InBandLockoutText(tunedRadio, EntryBand));
     aRefused := True;
     exit;
     end;

  (* Before anything is changed: split, the exchange, the band memory. *)
  tuned := @Radio1;
  if Radio = RadioTwo then
     begin
     tuned := @Radio2;
     end;
  if (Settings.Qzb.RandomOffsetEnable and (EntryMode = CW)) then
     begin
     { GetTickCount64: this wants a varying number, so which 32 bits it
       lands on does not matter -- but the Windows call did. }
     QZBOffset := GetTickCount64 mod (MAX_QZB_OFFSET * 2);
     if QZBOffset > MAX_QZB_OFFSET then
        begin
        QZBOffset := QZBOffset - MAX_QZB_OFFSET * 2;
        end;
     end
  else
     begin
     QZBOffset := 0;
     end;
  splitTX := SpotTransmitFrequency(Spot.FQSXFrequency, QZBOffset);
  (* BOTH OF A SPLIT SPOT'S FREQUENCIES. One the radio refuses would leave
    VFO B where it was, and split would then transmit there (issue 345). *)
  if tuned^.RefusesFrequency(Spot.FFrequency) or
     tuned^.RefusesFrequency(splitTX) then
     begin
     aRefused := True;
     exit;
     end;

  // Sleep(100);  4.92.4
  logger.trace('[TuneRadioToSpot] Calling SetRadioFreq %d', [Spot.FFrequency]);
  SetRadioFreq(Radio, Spot.FFrequency, EntryMode, 'A');
  PutRadioOutOfSplit(Radio);

  if splitTX > 0 then
     begin
     case Settings.BandMap.SplitMode of
       ByCutoffFrequency:
         begin
           SetRadioFreq(Radio, splitTX, EntryMode, 'B');
           SetRadioFreq(Radio, Spot.FFrequency, EntryMode, 'A');
         end;
       AlwaysPhone:
         begin
           SetRadioFreq(Radio, splitTX, Phone, 'B');
           SetRadioFreq(Radio, Spot.FFrequency, Phone, 'A');
         end;
     end;
     PutRadioIntoSplit(Radio);
     end;

  if Radio = InactiveRadio then
     begin
     InActiveRadioPtr.BandMemory := Spot.FBand; //Gav 4.37
     InActiveRadioPtr.ModeMemory := Spot.FMode; //Gav 4.37
  //   Exit;  // .126.8
     end;
  (* THE EXCHANGE BELONGS TO THE ACTIVE RADIO'S CONTACT (issue 544): a tune of
    the inactive radio leaves what the operator has typed there alone. *)
  if not forInactive then
     begin
     tCleareExchangeWindow;
     end;
  tCallWindowSetFocus;
  if not forInactive then
     begin
     CallAlreadySent := False;
     ExchangeHasBeenSent := False;
     end;
  SetOpMode(SearchAndPounceOpMode);

  if SpotCallIsCQMarker(Spot.FCall) then
     begin
     Exit;
     end;
  if SpotCallIsNewMarker(Spot.FCall) then
     begin
     Exit;
     end;
    if not forInactive then
   //  tSetExchWindInitExchangeEntry ; // 4.138.2
       begin
       PutCallToCallWindow(Spot.FCall);
       ShowClickedSpotInformation(Spot);
       (* Issue 500: the parks the spot's comment names, for POTA. The
         notes are cut at their 32 characters when they fill them. *)
       tSetExchWindSpotParks(string(Spot.FCall), string(SpotNotesText(Spot)),
                             Length(SpotNotesText(Spot)) >= Length(Spot.FNotes));
       Result := True;
       end;


  if not Settings.Qso.ByMode then
     begin
     EntryMode := Both;
     end;
  DispalayB4(integer(
    //  CallsignsList.CallsignIsDupe(CallWindowString, EntryBand, EntryMode, Index)
    VisibleLog.CallIsADupe(CallWindowString, EntryBand, EntryMode)
    ));

  (* LAST, so nothing the tune shows covers it. *)
  if lockout = obNotConnected then
     begin
     if Radio = InactiveRadio then
        begin
        WarnOtherRadioNotConnected(InActiveRadioPtr);
        end
     else
        begin
        WarnOtherRadioNotConnected(ActiveRadioPtr);
        end;
     end;

  (* ISSUE 185: the call window was focused above, before the call went in;
    with BAND MAP CLICK GOES TO EXCHANGE on, the cursor moves on to the
    exchange window. Focus only -- the exchange is not filled (option A). *)
  if SpotTuneFocusesExchange(Settings.BandMap.ClickGoesToExchange, Result) then
     begin
     tExchangeWindowSetFocus;
     end;
end;

function TuneInactiveRadioToSpot(const Spot: TSpotRecord;
                                 aChoice: TSpotTuneRadio): boolean;
var
  refused: boolean;
begin
  TuneToSpot(Spot, InActiveRadio, aChoice, refused);
  Result := not refused;
  if refused then
     begin
     (* Its notice is up; nothing moved, so nothing else changes. *)
     Exit;
     end;
  tClearDupeInfoCall;
  ClearAltD;
  DupeInfoCall := Spot.FCall;
  DupeCheckOnInactiveRadio(True);
  NoteBandMapTune(Spot, InActiveRadio, True);
  (* The operator stays in CQ on the active radio. *)
  SetOpMode(CQOpMode);
end;
end.

