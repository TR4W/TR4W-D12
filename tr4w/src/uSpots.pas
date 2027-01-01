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
unit uSpots;
{$I tr4w.inc}
{$IMPORTEDDATA OFF}

interface

uses
  Graphics,   (* TColor -- first, so every unit below still wins a name they share *)
  uConfigValues,
  VC,
  TF,
  uDupesheet,
  LogStuff,
  LogDupe,
  LogEdit,
  LogPack,
  LogRadio,
  LogSCP,
  Tree,
  SyncObjs,
  Generics.Collections;

type

  (* THE SPOT STORE'S CONTAINER (2026-10-17).

    History, because each step removed a hand-managed thing:

        PSpotsList = ^TSpotsList;
        TSpotsList = array[0..1000] of TSpotRecord;     (a pointer to a block)

    became `array of TSpotRecord` on 2026-09-14 (NY4I: "the band map which uses
    an array for an unknown reason FList[i] in bandmap code. All that has to go
    away."), and that is now a generic list. The list owns the count, the
    capacity and the shifting of records on insert and delete, so this unit no
    longer carries Grow / SetCapacity / an indexed-copy loop of its own, and an
    index outside the list RAISES instead of reading whatever was there.

    A list of RECORDS returns a copy from Items[], so a field cannot be assigned
    through it: every in-place edit below reads the record, changes the copy and
    writes it back. TSpotRecord holds only ShortStrings, AnsiChar arrays and
    ordinals, so the copy is a plain byte copy and nothing managed is involved. *)
  TSpotsList = TList<TSpotRecord>;

  (* WHICH FILTER KEEPS A SPOT OFF THE MAP: the first one, in FilterSpots'
    order, that refuses it. The band map says these when it has nothing to
    show (NY4I, 2026-12-21). *)
  TSpotHiddenBy = (shBand, shMode, shDupe, shCQ, shWarc, shMultsOnly,
                   shDigital, shVhf);
  TSpotsHidden = array[TSpotHiddenBy] of integer;

  (* WHICH THREAD TOUCHES THE STORE -- the invariant this class keeps.

    The MAIN thread is the only one that CHANGES the list: the cluster's reader
    thread never touches it (it queues events; TClusterEvents.Drain runs
    ProcessDX, and so AddSpot, on the main thread via QueueAsyncCall), uNet's
    DX-spot arm and LoadBandMap run on the main thread, and the ageing tick, the
    band map form's Delete / Clear and the dupe / multiplier refreshes are all
    main-thread work.

    The RADIO POLLING thread READS it: uRadioPolling calls
    DisplayCallsignOnThisFreq and TuneDupeCheck, and RequestRepaint. Those two
    scans therefore take FCriticalSection -- a list that shrinks under an unlocked
    reader would otherwise raise out of the poller -- and every mutator takes it
    for the part that changes the list. The main thread's own reads (Get,
    BuildVisibleSpots, IndexOfSpot) are unlocked, which is safe exactly because
    only the main thread writes.

    The token is bumped from either thread with a plain Inc. A lost increment
    needs two bumps to collide and still leaves the token different from the
    painted one, so the only cost would be one coalesced repaint. *)
  TDXSpotsList = class

  private
    FList: TSpotsList;
    FCurrentCursorFreq: integer;
    FCriticalSection: TCriticalSection;
    // THE REPAINT TOKEN.  Bumped by every mutator and by RequestRepaint; the
    // band map compares it against what it last painted.  It replaces the
    // global boolean BandMapNeedsRefresh, which three units raised and a fourth
    // cleared -- a mutator that forgot to raise it simply did not appear until
    // something unrelated repainted, and there was no way to tell that from a
    // spot that had not arrived.  A counter cannot be missed or double-cleared.
    FRepaintToken: cardinal;
    FPaintedToken: cardinal;
    (* The commanded beam heading when the last beam-ordered list was built,
      or NO_HEADING (issue 405). *)
    FBeamReference: integer;
    (* What the last filter pass hid, by filter. *)
    FHidden: TSpotsHidden;
    (* THE SPOTS OF THE LAST SH/DX REPLY THAT WERE TOO OLD TO STORE, and the
      decay time in minutes they were refused by. They are never in FList, so
      nothing else remembers them. *)
    FTooOldCount: integer;
    FTooOldMinutes: integer;
    FTooOldAt: QWord;
    function GetCount: integer;
    (* THE MAP'S FILTERS, one copy for the display and for NEXTBANDMAP. Writes
      the passing FList indexes to aIndex in frequency order and returns how
      many. aBand and aMode apply when ALL BANDS / ALL MODES are off. *)
    function FilterSpots(var aIndex: array of integer; const aBand: BandType;
                         const aMode: ModeType;
                         var aCursorRow: integer): integer;
    (* The aLimit filtered spots of aIndex[0..aFilteredCount-1] nearest the
      beam, in order of their own headings (issue 82, uBandMapOrder.BeamWindow),
      written back to aIndex; returns how many.
      aBand is the band whose rotator gives the beam's heading. *)
    function BeamOrderedWindow(var aIndex: array of integer;
                               const aFilteredCount: integer;
                               var aCursorRow: integer;
                               const aLimit: integer;
                               const aBand: BandType): integer;

  protected
    function CompareStrings(const s1, s2: CallString): integer;

  public
    constructor Create;
    destructor Destroy; override;
    function Get(Index: integer): TSpotRecord;
    function AddSpot(var Spot: TSpotRecord; SendToNetwork: boolean): integer;
    procedure Clear;
    procedure SetCursor;
    procedure DecrementSpotsTimes;
    procedure UpdateSpotsMultiplierStatus;
    procedure UpdateSpotsDupeStatus(const RXCall: string; RXBand: BandType;
      RXMode: ModeType);
    // WHICH spots to show, in display order -- the filter pass and the centring
    // window, with no control anywhere in it.  Returns the count; aIndex[0..n-1]
    // are indexes into FList and aCursorRow is the row carrying the cursor
    // frequency, or whatever the caller passed in when no row does.
    //
    // FList INDEXES, NOT COPIES, because the Win32 list box stores them as item
    // data and reads them back through Get().  A caller that keeps them past
    // the call must copy: an insert shifts the list, so it renumbers every
    // index above it.  The LCL form takes copies immediately.
    //
    // aCursorRow IS THE SELECTED SPOT'S ROW, NOT THE RADIO'S: FCurrentCursorFreq
    // is the frequency of the spot the operator selected (SetCursor), so it
    // must not be used to mark where the VFO is (issue 65 --
    // uBandMapOrder.NearestSpotIndex does that).
    //
    // aLimit IS HOW MANY TO SHOW, at most (issue 65): the band map passes
    // uBandMapOrder.EffectiveDisplayLimit, the smaller of BAND MAP DISPLAY
    // LIMIT and what fits in its window. 0, the default, is the setting.
    function BuildVisibleSpots(var aIndex: array of integer;
                               var aCursorRow: integer;
                               const aLimit: integer = 0): integer;
    procedure Delete(Index: integer);
    //    procedure ClearDupes;
    procedure ResetSpotsTimes;
    procedure ResetSpotsDupes;

    procedure DisplayCallsignOnThisFreq(Freq: integer);
    procedure TuneDupeCheck(Freq: integer);
    function FindSpot(const Spot: TSpotRecord; var Index: integer): boolean;
    (* THE SPOT FOR A TYPED CALL (issue 12 follow-up): the "Mult needs for"
      strip asks what a spot for the call says about its section. Of several
      spots for aCall the one on aBand is preferred, then the newest by
      FSysTime (arrival, never the HHMM of the cluster line). Locked, as the
      other scans a non-list thread may reach are. *)
    function FindSpotByCall(const aCall: CallString; aBand: BandType;
      out aSpot: TSpotRecord): boolean;
    property Count: integer read GetCount;

    // Ask for a repaint WITHOUT changing the list -- the VFO moved, or a filter
    // was toggled.  Mutators do this for themselves; this is for the callers
    // whose change is to the VIEW.
    procedure RequestRepaint;
    function NeedsRepaint: boolean;

    // "I have drawn everything up to here."  Display does this for itself at
    // the end of its own successful path; the LCL form has to say so explicitly
    // because it paints from a snapshot rather than inside this object.
    procedure MarkPainted;

    // WHERE A SPOT IS NOW, found by identity rather than trusted from an index
    // the caller kept.  An insert shifts the list, so an index taken a quarter
    // second ago may name a different spot -- which is exactly how the old band
    // map could paint, and delete, the wrong row.  Frequency AND callsign,
    // because the list may legitimately hold the same call twice on different
    // frequencies.  Linear over at most a thousand entries and only ever called
    // from an operator action.
    function IndexOfSpot(const aSpot: TSpotRecord): integer;
    (* THE LIST NEXTBANDMAP STEPS THROUGH (issue 406): the map's filters and
      order for aBand and aMode, built for the caller's band whatever the map
      is set to, and with or without a window. FList indexes in aIndex, which
      must hold Count entries; returns how many. Main thread.

        aOneBandMode  only aBand/aMode spots, even with ALL BANDS or ALL
                      MODES on -- a radio is named.
        aBeamLimit    how many the map shows in beam order (0 = BAND MAP
                      DISPLAY LIMIT). Frequency order has no limit: the shown
                      window slides with the radio, so it is the whole list. *)
    function StepSpots(var aIndex: array of integer; const aBand: BandType;
                       const aMode: ModeType; const aOneBandMode: boolean;
                       const aBeamLimit: integer = 0): integer;
    property RepaintToken: cardinal read FRepaintToken;
    (* WHERE THE BEAM WAS FOR THE LIST JUST BUILT. Meaningful straight after
      BuildVisibleSpots in beam order: the map's outline reads it, so the
      spots kept and the outline use one heading. *)
    property BeamReference: integer read FBeamReference;
    (* WHY THE MAP HAS NOTHING TO SHOW. Hidden is meaningful straight after
      BuildVisibleSpots, as BeamReference is. NoteTooOld counts one spot of an
      SH/DX reply refused for its age; a spot stored, Clear, or a later reply
      starts the count again. *)
    property Hidden: TSpotsHidden read FHidden;
    property TooOldCount: integer read FTooOldCount;
    property TooOldMinutes: integer read FTooOldMinutes;
    procedure NoteTooOld(const aDecayMinutes: integer);
  end;

{ HOW OLD A SPOT IS, IN WHOLE SECONDS.  The arithmetic is uSpotAge, which is a
  leaf and therefore unit-tested; this is only the spot-shaped wrapper. }
function SpotAgeSeconds(const aSpot: TSpotRecord): integer;

(* THE COLOUR OF A WORKED-MULTIPLIER SPOT (issue 12) -- BAND MAP WORKED MULT
   COLOR, a tr4wColorsSA spelling, as a palette member. A spelling the palette
   does not hold (a hand-edited file) gives trOrange, the default, so a spot is
   never drawn in no colour. The band map and the telnet window both ask THIS,
   so they cannot disagree. *)
function WorkedMultColorOf(const aToken: string): tr4wColors;
function WorkedMultColor: tr4wColors;

(* A PALETTE SPELLING AS A PALETTE MEMBER, case and blanks ignored, or
   aDefault for a spelling the palette does not hold (a hand-edited file).
   The one lookup WorkedMultColorOf and BandMapRoleColorOf share. *)
function PaletteColorOf(const aToken: string; aDefault: tr4wColors): tr4wColors;

type
   (* THE BAND MAP'S COLOUR ROLES -- issue 59. Each is a setting in
      Settings.BandMap; see TBandMapSettings. *)
   TBandMapColorRole = (bmcSelection, bmcDupe, bmcMultiplier,
                        bmcActiveBand, bmcOtherBand, bmcVFOMarker,
                        bmcSpecialCall);

const
   (* EACH ROLE'S DEFAULT: THE COLOUR THE BAND MAP DREW IT IN BEFORE IT WAS A
      ROLE -- clHighlight, clYellow, clRed, clBlue, clSilver, clRed. The
      settings' default tokens spell these (uTestSpotCommentMultiplier pins
      both, and that the palette values are those exact TColors).
      THE SPECIAL CALL ROLE is new, not a colour the map ever drew: magenta,
      which no other role defaults to. *)
   BAND_MAP_ROLE_DEFAULTS: array[TBandMapColorRole] of tr4wColors =
      (trHighlight, trYellow, trRed, trBlue, trSilver, trRed, trMagenta);

(* aRole's colour for the spelling aToken: the palette member it names, or
   the role's default. *)
function BandMapRoleColorOf(aRole: TBandMapColorRole; const aToken: string): tr4wColors;

(* aRole's colour as the operator has set it. The band map draws with
   tr4wColorsArray[BandMapRoleColor(role)]. *)
function BandMapRoleColor(aRole: TBandMapColorRole): tr4wColors;

(* ...AS IT IS DRAWN, light or dark (issue 408): a role still on its default has
   a dark counterpart, one the operator set is kept. *)
function BandMapDrawnColor(aRole: TBandMapColorRole): Graphics.TColor;

(* BAND MAP WORKED MULT COLOR the same way: as a background, and as text on a
   window of the color aWindow. *)
function WorkedMultDrawnColor: Graphics.TColor;
procedure WorkedMultTextOn(aWindow: Graphics.TColor; out aBack, aInk: Graphics.TColor);

(* WHAT BAND MAP MULTS ONLY KEEPS: A SPOT THAT STILL SHOWS AN M -- the red M
   (FMult) or the orange M (FWorkedMult, issue 12) -- and a CQ spot. The
   navigation scan and BuildVisibleSpots both ask THIS, so they cannot drift. *)
function SpotPassesMultsOnly(const aSpot: TSpotRecord): boolean;

(* BAND MAP FILTER OUT DIGITAL (issue 73): False for a digital spot while the
  setting is on, True for everything else. A CQ or NEW marker is never a
  station, so it is never filtered whatever its frequency. The setting is
  tested first so that, off, no spot's comment is ever tokenized. *)
function SpotPassesDigitalFilter(const aSpot: TSpotRecord): boolean;

(* THE BEAM HEADING TO A SPOT (issues 82 and 186): from the station's grid to
  the grid CTY.DAT gives the spotted call, in degrees, or NO_HEADING (-1) for a
  CQ or NEW marker, no station grid, or no grid for the call. The band map's
  sort and its status-bar country panel both ask THIS. *)
function SpotBeamHeading(const aSpot: TSpotRecord): integer;

var
  SpotsList: TDXSpotsList;
  SpotsDisplayed: integer;

implementation
uses
   uDrawnColors,       (* DrawnFill, DrawnTextPair -- light or dark, issue 408 *)
   uSpecialCallStatus, // SpecialCallsLogChanged -- the bonus answers go stale
   uSettingsModel,     // Settings.BandMap -- the eight display filters
  uMainForm,   { the call field, named -- wh[] round 3 }
  uSpotAge,   // UTCNow, AgeSeconds -- the leaf the tests can link
  uDXSpotParse, // SpotCallIsCQMarker / SpotCallIsNewMarker
  SysUtils,   // Issue #997: Format/StrPCopy
  utils_text, // D12: ANSI StrPCopy for wsprintfBuffer
  LOGSUBS2,
  MainUnit, uAppLogger,
  uNet,
  uBandMapView,   // BandMapSelected -- ask the view, do not reach into it
  uBandmap,
  uBandMapOrder,  // BeamWindow, NO_HEADING -- the pure arithmetic
  uRotatorControl, // RotatorBeamHeading -- where the beam points
  uCTYDAT,        // ctyGetGrid
  LogGrid,        // GetBeamHeading
  LogWind;

function SpotAgeSeconds(const aSpot: TSpotRecord): integer;
begin
   Result := AgeSeconds(aSpot.FSysTime, UTCNow);
end;

function PaletteColorOf(const aToken: string; aDefault: tr4wColors): tr4wColors;
var
  c: tr4wColors;
begin
  Result := aDefault;
  for c := Low(tr4wColors) to High(tr4wColors) do
     begin
     if UnicodeSameText(tr4wColorsSA[c], Trim(aToken)) then
        begin
        Result := c;
        Exit;
        end;
     end;
end;

function WorkedMultColorOf(const aToken: string): tr4wColors;
begin
  Result := PaletteColorOf(aToken, trOrange);
end;

function WorkedMultColor: tr4wColors;
begin
  Result := WorkedMultColorOf(Settings.BandMap.WorkedMultColor);
end;

function BandMapRoleColorOf(aRole: TBandMapColorRole; const aToken: string): tr4wColors;
begin
  Result := PaletteColorOf(aToken, BAND_MAP_ROLE_DEFAULTS[aRole]);
end;

function BandMapRoleColor(aRole: TBandMapColorRole): tr4wColors;
var
  token: string;
begin
  token := '';
  case aRole of
     bmcSelection:
        begin
        token := Settings.BandMap.SelectionColor;
        end;
     bmcDupe:
        begin
        token := Settings.BandMap.DupeColor;
        end;
     bmcMultiplier:
        begin
        token := Settings.BandMap.MultColor;
        end;
     bmcActiveBand:
        begin
        token := Settings.BandMap.ActiveBandColor;
        end;
     bmcOtherBand:
        begin
        token := Settings.BandMap.OtherBandColor;
        end;
     bmcVFOMarker:
        begin
        token := Settings.BandMap.VfoMarkerColor;
        end;
     bmcSpecialCall:
        begin
        token := Settings.BandMap.SpecialCallColor;
        end;
  end;
  Result := BandMapRoleColorOf(aRole, token);
end;

function BandMapDrawnColor(aRole: TBandMapColorRole): Graphics.TColor;
var
  c: tr4wColors;
begin
  c := BandMapRoleColor(aRole);
  Result := DrawnFill(c, c = BAND_MAP_ROLE_DEFAULTS[aRole]);
end;

function WorkedMultDrawnColor: Graphics.TColor;
begin
  Result := DrawnFill(WorkedMultColor, WorkedMultColor = trOrange);
end;

procedure WorkedMultTextOn(aWindow: Graphics.TColor; out aBack, aInk: Graphics.TColor);
begin
  DrawnTextPair(aWindow, WorkedMultColor, WorkedMultColor = trOrange, aBack, aInk);
end;

function SpotPassesMultsOnly(const aSpot: TSpotRecord): boolean;
begin
  (* Gav added FCQ to stop CQ spots being trapped by the Mult only filter. *)
  Result := aSpot.FMult or aSpot.FWorkedMult or aSpot.FCQ;
end;

function SpotPassesDigitalFilter(const aSpot: TSpotRecord): boolean;
begin
  Result := True;
  if not Settings.BandMap.FilterOutDigital then
     begin
     Exit;
     end;
  if aSpot.FCQ or SpotCallIsCQMarker(aSpot.FCall) or
     SpotCallIsNewMarker(aSpot.FCall) then
     begin
     Exit;
     end;
  Result := not SpotIsDigital(aSpot);
end;

{ TStringList }

constructor TDXSpotsList.Create;
begin
  inherited Create;
  FList := TSpotsList.Create;
  FCriticalSection := TCriticalSection.Create;
  FCurrentCursorFreq := -1;
  FBeamReference := NO_HEADING;
end;

destructor TDXSpotsList.Destroy;
begin
  FreeAndNil(FCriticalSection);
  FreeAndNil(FList);
  inherited Destroy;
end;

function TDXSpotsList.GetCount: integer;
begin
  Result := FList.Count;
end;

function TDXSpotsList.AddSpot(var Spot: TSpotRecord; SendToNetwork: boolean):
  integer;
var
  i: integer;
  //ie: str80;

begin

  SetCursor;
  ie_check := False;
  // The BandMapPreventRefresh gate that stood here DISCARDED the spot: it
  // returned before InsertSpot, so a spot arriving while the operator had the
  // band map focused never entered the list at all.  SendAndClearBuffer was
  // meant to replay those, but InsertSpotBuffer -- the only thing that could
  // fill the buffer -- was declared, defined and never called, so BCount never
  // left zero and the replay was a no-op.  The whole BList group is gone with
  // this gate.
  //
  // Focus must freeze the VIEW, never the MODEL.  Display still honours the
  // flag, so the rows stay put under the operator's mouse; the spots are now
  // waiting there when focus leaves instead of being lost.
  if Settings.BandMap.So2rDisplay and Settings.So2r.TwoRadioMode then
    if ((Radio1.FilteredStatus.Freq <> 0) and (Radio2.FilteredStatus.Freq <> 0))
      then
      if ((ActiveBand <> Spot.Fband) and (InactiveRadioptr.BandMemory <>
        Spot.Fband)) then
         begin
         exit; // 4.105.14
         end;
  for i := 0 to FList.Count - 1 do
     begin
     // 4.102.5 - filter the added spots to match the actual bm display

     if not Settings.BandMap.AllBands then
       if FList[i].FBand <> BandmapBand then
          begin
          Continue; //Gav  ActiveBand changed to BandmapBand
          end;
     if not Settings.BandMap.AllModes then
       if FList[i].FMode <> BandmapMode then
          begin
          Continue; //Gav  ActiveMode changed to BandmapMode
          end;
     if not Settings.BandMap.DupeDisplay then
       if FList[i].FDupe then
          begin
          Continue;
          end;
     if not Settings.BandMap.DisplayCQ then
       if FList[i].FCQ then
          begin
          Continue;
          end;
     if not Settings.Bands.WarcEnabled then
       if FList[i].FWARCBand then
          begin
          Continue;
          end;
     //if Settings.So2r.TwoRadioMode then
     if ((ActiveBand <> Spot.Fband) and (InactiveRadioptr.BandMemory <>
       Spot.Fband)) then
        begin
        Continue;
        end;
     if Settings.BandMap.MultsOnly then
       if not SpotPassesMultsOnly(FList[i]) then
          begin
          Continue;
          end;
     if not SpotPassesDigitalFilter(FList[i]) then
        begin
        Continue;
        end;
     if not Settings.Bands.VhfEnabled then
       if (FList[i].FBand > Band12) then
          begin
          Continue;
          end;
     if (FList[i].FBand = Spot.FBand) and (FList[i].FCall = Spot.FCall) then
        begin
        continue;
        end;
     end;
  if Spot.FBand in [Band30, Band17, Band12] then
     begin
     Spot.FWARCBand := True;
     end;
  if (Settings.Operating.IeSwitch) then
     begin
     ie_check := True;
     if (InitialExchangeEntry(Spot.FCall) = '') then
        begin
        exit;
        end;
     end;

  // A spot on a frequency the list already holds REPLACES that entry (FindSpot
  // keys on frequency alone); otherwise it goes in at the insertion point.  The
  // search is inside the lock with the change it decides, so the index it
  // returns cannot go stale between the two.
  FCriticalSection.Enter;
  try
     if FindSpot(Spot, Result) then
        begin
        FList[Result] := Spot;
        end
     else
        begin
        FList.Insert(Result, Spot);
        end;
  finally
     FCriticalSection.Leave;
  end;
  FTooOldCount := 0;
  RequestRepaint;
  //  if CallWinKeyDown then
  //   Windows.SetFocus(wh[mweCall]);
  // end;

  (* Network.ShareSpots is read HERE, at the moment of the spot, so changing it
    needs no restart.  A spot received from the network is added with
    SendToNetwork False, which is why a station never posts back what it was
    sent. *)
  if (SendToNetwork)                       and
     (Settings.Network.ShareSpots)         and
     (not SpotCallIsCQMarker(Spot.FCall))  and
     (NetIsConnected)                      then
     begin
     SendDXSpotToNet(Spot);
     end;

end;

function TDXSpotsList.FilterSpots(var aIndex: array of integer;
                                  const aBand: BandType;
                                  const aMode: ModeType;
                                  var aCursorRow: integer): integer;
var
  k: integer;
  i: integer;
  NumberEntriesDisplayed: integer;
  // Diagnostic counters -- per-filter rejection tallies (issue: bandmap-startup-clear).
  // Total of all reject* + rejNoNext + NumberEntriesDisplayed should equal FList.Count.
  rejDupeNext, rejBand, rejMode, rejDupeFlag, rejCQ, rejWARC, rejMultsOnly, rejVHF, rejDigital: Integer;
begin
  rejDupeNext := 0; rejBand := 0; rejMode := 0; rejDupeFlag := 0;
  rejCQ := 0; rejWARC := 0; rejMultsOnly := 0; rejVHF := 0; rejDigital := 0;
  NumberEntriesDisplayed := 0;
  k := 0;
  for i := 0 to FList.Count - 1 do
     begin
     // Drop a spot whose call matches the NEXT one in the frequency-sorted list.
     // The last element has no next: `FList[i + 1]` at i = FList.Count - 1 read one
     // past the live entries, and past the declared array[0..1000] altogether
     // once the list was full, comparing against whatever happened to be there.
     // Usually that garbage did not match and the spot survived, so the bug was
     // invisible -- but a chance match silently dropped the highest spot.
     if (i < FList.Count - 1) and (FList[i].FCall = FList[i + 1].FCall) then
        begin
        Inc(rejDupeNext);
        continue;
        end;
     if not Settings.BandMap.AllBands then
       if FList[i].FBand <> aBand then
          begin
          Inc(rejBand);
          Continue; //Gav  ActiveBand changed to BandmapBand
          end;
     if not Settings.BandMap.AllModes then
       if FList[i].FMode <> aMode then
          begin
          Inc(rejMode);
          Continue; //Gav  ActiveMode changed to BandmapMode
          end;
     if not Settings.BandMap.DupeDisplay then
       if FList[i].FDupe then
          begin
          Inc(rejDupeFlag);
          Continue;
          end;
     if not Settings.BandMap.DisplayCQ then
       if FList[i].FCQ then
          begin
          Inc(rejCQ);
          Continue;
          end;
     if not Settings.Bands.WarcEnabled then
       if FList[i].FWARCBand then
          begin
          Inc(rejWARC);
          Continue;
          end;
     if Settings.BandMap.MultsOnly then
       if not SpotPassesMultsOnly(FList[i]) then
          begin
          Inc(rejMultsOnly);
          Continue;
          end;
     if not SpotPassesDigitalFilter(FList[i]) then
        begin
        Inc(rejDigital);
        Continue;
        end;
     if not Settings.Bands.VhfEnabled then
       if (FList[i].FBand > Band12) then
          begin
          Inc(rejVHF);
          Continue;
          end;

     if FList[i].FFrequency = FCurrentCursorFreq then
        begin
        aCursorRow := NumberEntriesDisplayed;
        end;
     aIndex[k] := i;
     inc(NumberEntriesDisplayed);
     inc(k);

     end;
  logger.Trace('[FilterSpots] filter pass: FList.Count=%d, passed=%d, rejected by: NextDup=%d Band=%d Mode=%d DupeFlag=%d CQ=%d WARC=%d MultsOnly=%d VHF=%d Digital=%d',
    [FList.Count, NumberEntriesDisplayed, rejDupeNext, rejBand, rejMode, rejDupeFlag,
     rejCQ, rejWARC, rejMultsOnly, rejVHF, rejDigital]);
  FHidden[shBand]      := rejBand;
  FHidden[shMode]      := rejMode;
  FHidden[shDupe]      := rejDupeFlag;
  FHidden[shCQ]        := rejCQ;
  FHidden[shWarc]      := rejWARC;
  FHidden[shMultsOnly] := rejMultsOnly;
  FHidden[shDigital]   := rejDigital;
  FHidden[shVhf]       := rejVHF;
  Result := k;
end;

function TDXSpotsList.StepSpots(var aIndex: array of integer;
                                const aBand: BandType; const aMode: ModeType;
                                const aOneBandMode: boolean;
                                const aBeamLimit: integer): integer;
var
  count: integer;
  limit: integer;
  cursorRow: integer;
  i: integer;
begin
  UpdateSpotsMultiplierStatus;
  cursorRow := -1;
  count := FilterSpots(aIndex, aBand, aMode, cursorRow);

  (* BEAM ORDER SHOWS N SPOTS, so stepping stays inside them. *)
  if Settings.BandMap.SortByBeamHeading then
     begin
     limit := aBeamLimit;
     if limit <= 0 then
        begin
        limit := Settings.BandMap.DisplayLimit;
        end;
     count := BeamOrderedWindow(aIndex, count, cursorRow, limit, aBand);
     end;

  Result := count;
  if not aOneBandMode then
     begin
     Exit;
     end;

  (* A NAMED RADIO: its band and mode only, the order kept. *)
  Result := 0;
  for i := 0 to count - 1 do
     begin
     if (FList[aIndex[i]].FBand = aBand) and (FList[aIndex[i]].FMode = aMode) then
        begin
        aIndex[Result] := aIndex[i];
        Inc(Result);
        end;
     end;
end;

function TDXSpotsList.BuildVisibleSpots(var aIndex: array of integer;
                                        var aCursorRow: integer;
                                        const aLimit: integer): integer;
var
  limit: integer;
  FilteredSpotCount: integer;
  k: integer;
  bottom: integer;
  top: integer;
  centre: integer;
  centrefound: boolean;
begin
  limit := aLimit;
  if limit <= 0 then
     begin
     limit := Settings.BandMap.DisplayLimit;
     end;
  bottom := 0;
  top := 1;
  centrefound := False; // 4.79.3
  //  inc(SpotsDisplayed);
  //  setwindowtext(OpModeWindowHandle,inttopchar(SpotsDisplayed));
  UpdateSpotsMultiplierStatus;
  FilteredSpotCount := FilterSpots(aIndex, BandmapBand, BandmapMode, aCursorRow);

  //Gav   Start of added section to limit and centre bandmap on vfo, using pointers to Flist stored in aIndex arrray

  (* BEAM HEADING ORDER (issue 82): the window is not a stretch of the
    frequency-ordered list round the cursor, so the centring below does not
    apply. The display limit keeps the N spots nearest the beam instead. *)
  if Settings.BandMap.SortByBeamHeading then
     begin
     Result := BeamOrderedWindow(aIndex, FilteredSpotCount, aCursorRow, limit,
                                 BandmapBand);
     Exit;
     end;

  if FilteredSpotCount > limit then
     begin
     // Every endpoint test below must go through aIndex.  The window
     // (bottom..top) indexes the FILTERED list, so asking the UNFILTERED FList
     // about it is asking a different list: with any filter active FList[0] is
     // not the first spot on display, and FList[FilteredSpotCount] is not the
     // last -- it is an unrelated spot, and off the end of the array[0..1000]
     // once the list fills up.
     if FList[aIndex[0]].FFrequency >= BandMapCursorFrequency then
        begin
        // Everything on display is at or above the cursor -- show the low end.
        top := limit - 1;
        bottom := 0;
        centrefound := true;
        end;

     if FList[aIndex[FilteredSpotCount - 1]].FFrequency <= BandMapCursorFrequency then
        begin
        // Everything on display is at or below the cursor -- show the high end.
        top := FilteredSpotCount - 1;
        bottom := FilteredSpotCount - limit;
        centrefound := true;
        end;

     // Named bound, NOT `to k - 1`.  Treating the loop variable as a value is
     // what produced the out-of-range window this routine used to clamp.
     for k := 0 to FilteredSpotCount - 1 do
        begin
        if FList[aIndex[k]].FFrequency > BandMapCursorFrequency then
           begin
           centre := k;
           if (centre >= (limit div 2)) and (centre <=
             (FilteredSpotCount - (limit div 2))) then
              begin
              top := centre + ((limit div 2) - 1);
              bottom := centre - (limit div 2);
              centrefound := true;
              end;
           if centre > (FilteredSpotCount - (limit div 2)) then
              begin
              top := FilteredSpotCount - 1;
              bottom := FilteredSpotCount - limit;
              centrefound := true;
              end;
           if centre < (limit div 2) then
              begin
              top := limit - 1;
              bottom := 0;
              centrefound := true;
              end;
           break;
           end;
        end;

     if (centrefound <> true) then
        begin
        // No displayed spot is above the cursor, so the cursor sits at or beyond
        // the top of the list: the high end is the window to show -- the same one
        // the second test above picks, which is why this should now be
        // unreachable.  It is kept because centrefound is set in four places and
        // a later branch could leave it False.
        //
        // This read `centre := abs((k - 1) div 2)`.  After a for loop completes
        // normally, Delphi leaves the loop variable UNDEFINED -- so that line
        // centred the window on a garbage value, and `centre - (limit div 2)`
        // could land below zero.  THAT is the wrong range the clamp below was
        // added to absorb.
        top := FilteredSpotCount - 1;
        bottom := FilteredSpotCount - limit;
        end;
     end

  else
     begin
     top := FilteredSpotCount - 1;
     bottom := 0;
     end;

  // BACKSTOP, not the fix.  The four branches above are now each provably in
  // range, so neither clamp should ever fire; the Warn is how we find out if a
  // later edit breaks that.  The guard stays at the indexing loop rather than
  // in any one branch because the invariant belongs here: whatever the branches
  // decide, this array may only be read within its bounds.
  //
  // NOTE ON WHAT THIS DOES *NOT* EXPLAIN.  This clamp was added believing it
  // was the cause of an ERangeError NY4I saw in this routine.  It cannot be:
  // range checking is OFF in this build (tr4w.lproj, DCC_RangeChecking=false)
  // and no unit here turns it on, so a negative index is a SILENT bad read, not
  // a raised exception.  With $R-, an ERangeError comes from the RTL itself --
  // chiefly SetLength with a NEGATIVE length, which in this routine means
  // `setlength(aIndex, FList.Count)` above with FList.Count < 0.  That crash is
  // still unexplained; do not treat it as fixed by this clamp.
  if bottom < 0 then
     begin
     logger.Warn('[BuildVisibleSpots] bottom=%d clamped to 0 (top=%d, filtered=%d, limit=%d)',
                 [bottom, top, FilteredSpotCount, limit]);
     bottom := 0;
     end;
  if top > FilteredSpotCount - 1 then
     begin
     logger.Warn('[BuildVisibleSpots] top=%d clamped to %d (bottom=%d, limit=%d)',
                 [top, FilteredSpotCount - 1, bottom, limit]);
     top := FilteredSpotCount - 1;
     end;
  // The caller renders aIndex[bottom..top].  Returning the COUNT and the
  // bottom row rather than a pair of endpoints would be a second convention to
  // get wrong; these are the same two numbers the list box loop already used.
  Result := 0;
  if FilteredSpotCount > 0 then
     begin
     for k := bottom to top do
        begin
        aIndex[Result] := aIndex[k];
        Inc(Result);
        end;
     end;
  logger.Trace('[BuildVisibleSpots] window: bottom=%d, top=%d, rows=%d, cursorRow=%d, limit=%d',
    [bottom, top, Result, aCursorRow, limit]);
end;

function TDXSpotsList.BeamOrderedWindow(var aIndex: array of integer;
                                        const aFilteredCount: integer;
                                        var aCursorRow: integer;
                                        const aLimit: integer;
                                        const aBand: BandType): integer;
var
  headings: array of integer;
  order: array of integer;
  passed: array of integer;
  reference: integer;
  i: integer;
begin
  Result := 0;
  if aFilteredCount <= 0 then
     begin
     Exit;
     end;

  // Where the beam points, for the band of the list being built: the map's
  // own, or the band NEXTBANDMAP is stepping.
  reference := RotatorBeamHeading(string(BandStringsArrayWithOutSpaces[aBand]));
  FBeamReference := reference;

  SetLength(headings, aFilteredCount);
  SetLength(order, aFilteredCount);
  SetLength(passed, aFilteredCount);
  for i := 0 to aFilteredCount - 1 do
     begin
     passed[i]   := aIndex[i];
     headings[i] := SpotBeamHeading(FList[aIndex[i]]);
     end;

  Result := BeamWindow(headings, reference, aLimit, order);
  for i := 0 to Result - 1 do
     begin
     aIndex[i] := passed[order[i]];
     if FList[aIndex[i]].FFrequency = FCurrentCursorFreq then
        begin
        aCursorRow := i;
        end;
     end;
  logger.Trace('[BuildVisibleSpots] beam order: reference=%d, rows=%d, limit=%d',
    [reference, Result, aLimit]);
end;

function SpotBeamHeading(const aSpot: TSpotRecord): integer;
var
  countryId: DXMultiplierString;
begin
  Result := NO_HEADING;
  (* A CQ or NEW marker is not a station and has no country. *)
  if aSpot.FCQ or SpotCallIsCQMarker(aSpot.FCall) or
     SpotCallIsNewMarker(aSpot.FCall) then
     begin
     Exit;
     end;
  if Settings.My.ResolvedGrid = '' then
     begin
     Exit;
     end;
  countryId := '';
  Result := GetBeamHeading(Settings.My.ResolvedGrid,
                           ctyGetGrid(string(aSpot.FCall), countryId));
  if Result < 0 then
     begin
     Result := NO_HEADING;
     end;
end;

procedure TDXSpotsList.NoteTooOld(const aDecayMinutes: integer);
const
  (* A reply arrives within a second or two; a longer gap is another reply. *)
  SAME_REPLY_MS = 10000;
begin
  if SysUtils.GetTickCount64 - FTooOldAt > SAME_REPLY_MS then
     begin
     FTooOldCount := 0;
     end;
  FTooOldAt := SysUtils.GetTickCount64;
  FTooOldMinutes := aDecayMinutes;
  Inc(FTooOldCount);
  RequestRepaint;
end;

procedure TDXSpotsList.Clear;
begin
  FTooOldCount := 0;
  RequestRepaint;
  FCriticalSection.Enter;
  try
     FList.Clear;
  finally
     FCriticalSection.Leave;
  end;
end;

procedure TDXSpotsList.RequestRepaint;
begin
  Inc(FRepaintToken);
end;

function TDXSpotsList.NeedsRepaint: boolean;
begin
  Result := FRepaintToken <> FPaintedToken;
end;

procedure TDXSpotsList.MarkPainted;
begin
  FPaintedToken := FRepaintToken;
end;

function TDXSpotsList.IndexOfSpot(const aSpot: TSpotRecord): integer;
var
  i: integer;
begin
  Result := -1;
  for i := 0 to FList.Count - 1 do
     begin
     if (FList[i].FFrequency = aSpot.FFrequency) and
        (FList[i].FCall = aSpot.FCall) then
        begin
        Result := i;
        Exit;
        end;
     end;
end;

procedure TDXSpotsList.Delete(Index: integer);
begin
  // THE Enter WAS MISSING once.  This routine had `try ... finally
  // FCriticalSection.Leave end` with nothing acquiring the section first, so it
  // called LeaveCriticalSection on a section this thread did not own -- which
  // decrements the recursion count of whoever DOES own it and can hand the list
  // to two threads at once.  The range test is inside the lock for the same
  // reason the search in AddSpot is: the count it tests must be the count it
  // deletes from.
  FCriticalSection.Enter;
  try
     if (Index < 0) or (Index >= FList.Count) then
        begin
        Exit;
        end;
     FList.Delete(Index);
  finally
     FCriticalSection.Leave;
  end;
  RequestRepaint;
end;

function TDXSpotsList.FindSpot(const Spot: TSpotRecord; var Index: integer):
  boolean;
var
  l, h, i, c: integer;
begin
  Result := False;
  l := 0;
  h := FList.Count - 1;
  while l <= h do
     begin
     i := (l + h) shr 1;
     c := FList[i].FFrequency - Spot.FFrequency;
       //CompareStrings(FList[I].FCall, s);
     if c < 0 then
        begin
        l := i + 1
        end
     else
        begin
        h := i - 1;
        if c = 0 then
           begin
           Result := True;
           l := i;
           end;
        end;
     end;
  Index := l;
end;

function TDXSpotsList.FindSpotByCall(const aCall: CallString; aBand: BandType;
  out aSpot: TSpotRecord): boolean;
var
  i: integer;
  Candidate: TSpotRecord;
  CandidateOnBand: boolean;
  BestOnBand: boolean;
begin
  Result := False;
  aSpot := Default(TSpotRecord);
  BestOnBand := False;
  FCriticalSection.Enter;
  try
     for i := 0 to FList.Count - 1 do
        begin
        Candidate := FList[i];
        if Candidate.FCall = aCall then
           begin
           CandidateOnBand := Candidate.FBand = aBand;
           if (not Result)                                              or
              (CandidateOnBand and (not BestOnBand))                    or
              ((CandidateOnBand = BestOnBand) and
               (Candidate.FSysTime > aSpot.FSysTime))                   then
              begin
              aSpot := Candidate;
              BestOnBand := CandidateOnBand;
              Result := True;
              end;
           end;
        end;
  finally
     FCriticalSection.Leave;
  end;
end;

function TDXSpotsList.Get(Index: integer): TSpotRecord;
begin
  Result := Default(TSpotRecord); // ny4i Test to return null Issue #115
  if (Index < 0) or (Index >= FList.Count) then
     begin
     Exit;
     end;
  Result := FList[Index];
end;

procedure TDXSpotsList.UpdateSpotsMultiplierStatus;
var
  i: integer;
  Spot: TSpotRecord;
begin
  (* THE LOG (OR THE CONTEST) CHANGED, so which bonus stations still give a
    bonus changed too: the special-call answers are asked again. *)
  SpecialCallsLogChanged;
  for i := 0 to FList.Count - 1 do
     begin
     Spot := FList[i];
     if (not SpotCallIsCQMarker(Spot.FCall)) and
        (not SpotCallIsNewMarker(Spot.FCall)) then
        begin
        // The multiplier question is asked OUTSIDE the lock (it walks the
        // log); only the write-back is locked, so the poller never sees a
        // half-written record.  Only the main thread changes the list, so
        // entry i is still the one that was read.
        (* THE DUPE FLAG IS ASKED OF THE LOG HERE TOO (issue 495). It used to be
          set once, when the spot arrived, and after that only by a QSO logged
          in this session. A spot saved in bandmap.bin by another contest's
          session, or one that arrived before the log was the one now open,
          came back with that session's answer -- not a dupe -- so a call
          already worked showed on a map set to hide dupes, with the orange
          backup M. One definition of "dupe", the log's, asked each time the
          multiplier is. *)
        Spot.FDupe := VisibleLog.CallIsADupe(Spot.FCall, Spot.FBand, Spot.FMode);
        VisibleLog.DetermineSpotMultStatus(Spot, Spot.FMult, Spot.FWorkedMult);
        (* A DUPE IS A DUPE, NOT A BACKUP (issue 12). *)
        if Spot.FDupe then
           begin
           Spot.FWorkedMult := False;
           end;
        FCriticalSection.Enter;
        try
           FList[i] := Spot;
        finally
           FCriticalSection.Leave;
        end;
        end;
     end;
  RequestRepaint;
end;

{ AGE EVERY SPOT AND DROP THE ONES PAST THE LIMIT.

  BAND MAP DECAY TIME is stated in MINUTES -- the help file and the operator's
  habit both say so -- but it is compared in SECONDS, so a spot expires sixty
  seconds after IT arrived rather than at the next minute boundary.  That is
  the whole difference between spots falling off one at a time and the map
  emptying in one tick. }
procedure TDXSpotsList.DecrementSpotsTimes;
var
  i: integer;
  Spot: TSpotRecord;
begin
  if FList.Count = 0 then
     begin
     Exit;
     end;
  // Past the empty-list guard, every remaining path changes FAgeSeconds.
  RequestRepaint;

  FCriticalSection.Enter;
  try
     i := 0;
     while i < FList.Count do
        begin
        Spot := FList[i];
        Spot.FAgeSeconds := SpotAgeSeconds(Spot);
        if Spot.FAgeSeconds >= Settings.BandMap.DecayTime * 60 then
           begin
           // The next spot has just moved into slot i, so i does not advance.
           FList.Delete(i);
           end
        else
           begin
           FList[i] := Spot;
           Inc(i);
           end;
        end;
  finally
     FCriticalSection.Leave;
  end;
end;

procedure TDXSpotsList.UpdateSpotsDupeStatus(const RXCall: string; RXBand:
  BandType; RXMode: ModeType);
var
  i: integer;
  Spot: TSpotRecord;
begin
  FCriticalSection.Enter;
  try
     for i := 0 to FList.Count - 1 do
        begin
        Spot := FList[i];
        if (Spot.FBand = RXBand) and
           (Spot.FMode = RXMode) and
           (Spot.FCall = RXCall) then
           begin
           Spot.FDupe := True;
           Spot.FWorkedMult := False;
           FList[i] := Spot;
           end;
        end;
  finally
     FCriticalSection.Leave;
  end;
  // Was `Display` -- a model routine painting a control.  Its caller
  // (logsubs2.pas:1710) calls DisplayBandMap immediately afterwards anyway.
  RequestRepaint;
end;

function TDXSpotsList.CompareStrings(const s1, s2: CallString): integer;
var
  L1, L2, l, i: integer;
begin
  L1 := length(s1);
  L2 := length(s2);
  if L1 > L2 then
     begin
     l := L2
     end
  else
     begin
     l := L1;
     end;
  for i := 1 to l do
     begin
     Result := Ord(s1[i]) - Ord(s2[i]);
     if Result <> 0 then
        begin
        Exit;
        end;
     end;
  if Result = 0 then
     begin
     Result := L1 - L2;
     end;

  //  Result := CompareString(LOCALE_SYSTEM_DEFAULT, NORM_IGNORECASE, @s1[1], length(s1), @s2[1], length(s2)) - 2;

end;

procedure TDXSpotsList.ResetSpotsTimes;
var
  Index: integer;
  Spot: TSpotRecord;
begin
  FCriticalSection.Enter;
  try
     for Index := 0 to FList.Count - 1 do
        begin
        Spot := FList[Index];
        Spot.FAgeSeconds := 0;
        FList[Index] := Spot;
        end;
  finally
     FCriticalSection.Leave;
  end;
  RequestRepaint;
end;

procedure TDXSpotsList.ResetSpotsDupes;
var
  Index: integer;
  Spot: TSpotRecord;
begin
  FCriticalSection.Enter;
  try
     for Index := 0 to FList.Count - 1 do
        begin
        Spot := FList[Index];
        Spot.FDupe := False;
        FList[Index] := Spot;
        end;
  finally
     FCriticalSection.Leave;
  end;
  RequestRepaint;
end;

procedure TDXSpotsList.SetCursor;
begin
  FCriticalSection.Enter;
  try
     // WHICH SPOT THE OPERATOR IS ON, remembered as a FREQUENCY so the
     // centring window can find it again after the list has been rebuilt.
     // This used to ask the list box for its selected item's data; the band
     // map is a form now and answers through the view seam.
     if Assigned(BandMapSelected) then
        begin
        FCurrentCursorFreq := BandMapSelected;
        if (FCurrentCursorFreq >= 0) and (FCurrentCursorFreq < FList.Count) then
           begin
           FCurrentCursorFreq := FList[FCurrentCursorFreq].FFrequency;
           end;
        end;
  finally
     FCriticalSection.Leave;
  end;
end;

procedure TDXSpotsList.TuneDupeCheck(Freq: integer);
var
  Index: integer;
  FoundCall: CallString;
  Spot: TSpotRecord;
  d: integer;
  a: integer;
begin
  if not BandMapEnable then
     begin
     Exit;
     end;

  d := MaxLongint  { was Windows.MaxLongint: same $7FFFFFFF, declared by System };
  FoundCall := '';
  // THE POLLING THREAD RUNS THIS, so the scan holds the lock: the main thread
  // may delete from the list while it walks.  Everything that touches the call
  // window happens after the lock is released, off the copy in FoundCall.
  FCriticalSection.Enter;
  try
     for Index := 0 to FList.Count - 1 do
        begin
        Spot := FList[Index];
        a := Abs(Spot.FFrequency - Freq);
        if a = 0 then
           begin
           Exit;
           end;
        if (a < Settings.BandMap.GuardBand) and
           (not SpotCallIsCQMarker(Spot.FCall)) then
           begin
           if (a < d) then
              begin
              d := a;
              FoundCall := Spot.FCall;
              end;
           DupeInfoCall := FoundCall;
           break; // stop search on match 4.130.1
           end;
        end;
  finally
     FCriticalSection.Leave;
  end;
  if (d >= Settings.BandMap.GuardBand) or (Pos(UTF8Encode(Settings.My.Call), FoundCall) > 0) then
    // 4.57.8  // 4.72.1
     begin
     ClearAltD;
     tClearDupeInfoCall;

     end;

  if d <= Settings.BandMap.GuardBand then
     begin
     {  if not Settings.Contest.SprintQsyRule then
       begin
        switch := False;    // n4af 4.56.1
        switchnext := False;
       end;   }
     tClearDupeInfoCall; // 4.57.10
     ClearAltD; // 4.65.2
     DupeInfoCall := FoundCall; // 4.65.2
     DupeCheckOnInactiveRadio(True);
     DupeInfoCallWindowCleared := False;
     tCallWindowSetFocus;
     end;
end;

(* ONE LINE FOR EACH LOOK, so that "the call window did not follow my tuning" can
  be answered from a log (issue 496). Debug level: it runs on every move of the
  VFO. aNearest is '' where no spot was looked at. *)
procedure LogCallOnFrequency(const aFreq, aDistance: integer;
                             const aNearest: CallString; const aResult: string);
var
   mode, nearest: string;
begin
   if not logger.IsDebugEnabled then
      begin
      Exit;
      end;
   mode := 'CQ';
   if OpMode = SearchAndPounceOpMode then
      begin
      mode := 'S&P';
      end;
   nearest := 'none';
   if aNearest <> '' then
      begin
      nearest := string(aNearest) + ' at ' + SysUtils.IntToStr(aDistance) + ' Hz';
      end;
   logger.Debug('[Spots] call on %d Hz: %s; mode %s, guard band %d, nearest spot %s',
                [aFreq, aResult, mode, Settings.BandMap.GuardBand, nearest]);
end;

procedure TDXSpotsList.DisplayCallsignOnThisFreq(Freq: integer);
var
  Index: integer;
  FoundCall: CallString;
  Spot: TSpotRecord;
  d: integer;
  a: integer;
begin
  if not BandMapEnable then
     begin
     LogCallOnFrequency(Freq, 0, '', 'not looked up, the band map is off');
     Exit;
     end;
  if not Settings.BandMap.CallWindowEnable then
     begin
     LogCallOnFrequency(Freq, 0, '', 'not looked up, BAND MAP CALL WINDOW ENABLE is off');
     Exit;
     end;
  if CallsignIsTypedByOperator then
     begin
     LogCallOnFrequency(Freq, 0, '', 'not looked up, the operator typed a call');
     Exit;
     end;

  d := MaxLongint;
  FoundCall := '';
  // THE POLLING THREAD RUNS THIS -- see TuneDupeCheck for why the scan is
  // locked and the call window is touched only after it.
  FCriticalSection.Enter;
  try
     for Index := 0 to FList.Count - 1 do
        begin
        Spot := FList[Index];
        a := Abs(Spot.FFrequency - Freq);
        (* The nearest of all, near enough or not: the log names it. *)
        if (a < d) and (not SpotCallIsCQMarker(Spot.FCall)) then
           begin
           d := a;
           FoundCall := Spot.FCall;
           end;
        end;
  finally
     FCriticalSection.Leave;
  end;

  if d < Settings.BandMap.GuardBand then
     begin
     if (FoundCall <> Settings.My.Call) and
        (OpMode = SearchAndPounceOpMode) then // n4af 4.45.10
        begin
        LogCallOnFrequency(Freq, d, FoundCall, 'call put in the call window');
        tCleareCallWindow('band map call on frequency');
        tClearDupeInfoCall; // 4.55.6
        PutCallToCallWindow(FoundCall);
        SetEntrySel(TR4WCallEdit, 0, -1);
        CallsignIsPastedFromBandMap := True;
        // tSetExchWindInitExchangeEntry ; // 4.139.1
        // Windows.SetFocus(wh[mweCall]);      // 4.139.2
        end
     else
        begin
        LogCallOnFrequency(Freq, d, FoundCall, 'not shown, CQ mode or our own call');
        end;
     Exit;
     end;
  LogCallOnFrequency(Freq, d, FoundCall, 'no spot near enough');

  if not CallWindowEmpty then
    if (CallsignIsPastedFromBandMap)  then
       begin
       tCleareCallWindow('band map: left the spot frequency');
       tCleareExchangeWindow;
       //tCallWindowSetFocus;
       end
    else
     if CallWindowEmpty then
        begin
        tcleareExchangeWindow;
        tcleareCallWindow;
        tCallWindowSetFocus;
        end;

end;

initialization
  SpotsList := TDXSpotsList.Create;
  tCallWindowSetFocus;    // 4.139.1

finalization
  FreeAndNil(SpotsList);
end.


