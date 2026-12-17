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
unit uMults;
{$I tr4w.inc}

{$IMPORTEDDATA OFF}

interface

uses

  VC,
  uSortedStringList,
  uCallSignRoutines,
  uCTYDAT,
  //Country9,
  Log4D,
  (* TContestBase -- FillVisibleBytes' parameter (M11 S4). A leaf over VC
    and uSettingsModel, already linked by the unit tests. *)
  uContestBase,   // Issue #1034: dropped uCallsigns (unused here)
  (* TDictionary -- the worked counts (issue 12). *)
  Generics.Collections;


const
  ZoneMultArraySize                     = 100;

type
  (* THE THREE TABLES, NAMED so ClearAllMults can assign Default() to each
    rather than FillChar it. A record TYPE called DXMultsArray (28 bytes,
    used nowhere) stood here beside a FIELD of the same name -- and the
    FillChar's SizeOf(DXMultsArray) resolved to the field only because a
    method searches its own fields first. Deleted, with the ambiguity
    (uTestSortedStringList pins that the last country is cleared). *)
  TDXMultsTable = array[0..MaxCountries - 1] of TDupesArray;
  TZoneMultsTable = array[0..ZoneMultArraySize] of TDupesArray;
  TMultTotals = array[BandType, CW..Both, RemainingMultiplierType] of Word;

  (* THE MULTIPLIER SHEET -- a CLASS since 2026-10-17 (pointer audit P8,
    docs/POINTER_AUDIT.md 6.7). It was an old-style `object` held by value in
    the global `mo`, with its two sorted lists Init'd from this unit's
    initialization block. Now `mo` is created there and freed at
    finalization, and the instance owns its lists. Nothing ever copied `mo`
    or took its address, so no caller depended on the value semantics; the
    tests that kept a sheet of their own create one. *)
  TMultsObject = class
  private
    FWorkedCounts: TDictionary<string, integer>;
    function WorkedCountKey(aKind: RemainingMultiplierType; const aKey: string;
                            aBand: BandType; aMode: ModeType): string;
  public
    DXMultsArray: TDXMultsTable;
    ZoneMultsArray: TZoneMultsTable;
    PrfList: TSortedStringList;
    DomList: TSortedStringList;

    MTotals: TMultTotals;

    (* HOW MANY TIMES EACH MULTIPLIER IS WORKED -- issue 12 (NY4I 2026-11-07),
      for the band map's red / orange / no M. The bit tables above say only
      worked or not, and are set by the FIRST working alone; this counts every
      QSO that earned the multiplier, dupes and X-QSOs never.

      KEYED as the bits are: aKey is the multiplier (a country or zone
      number, a prefix, a domestic key -- compared without case and cut at
      ten characters, as TSortedStringList compares). CountWorked takes the
      QSO's REAL band and mode and counts four cells (band and AllBands,
      mode and Both), as SetDXMult and IncrementTotals do; WorkedCount is
      asked with the sheet's keys, LOGDUPE.MultiplierSheetBand /
      MultiplierSheetMode -- AllBands / Both where the contest does not
      count by band / mode.

      WRITTEN ONLY by LOGDUPE.CountWorkedMultipliers from AddQSOToSheets --
      the one routine the loader, the rescore and LogContact all reach --
      and EMPTIED with the bits by ClearAllMults. A delete or an edit is a
      reload or a rescore, so there is no decrement. *)
    procedure CountWorked(aKind: RemainingMultiplierType; const aKey: string;
                          aBand: BandType; aMode: ModeType);
    function WorkedCount(aKind: RemainingMultiplierType; const aKey: string;
                         aBand: BandType; aMode: ModeType): integer;

    constructor Create;
    destructor Destroy; override;

    (* aWeight: the multiplier points the ONE mark is worth in the totals --
      TContestBase.MultiplierWeight, passed by LOGDUPE.AddQSOToSheets (the
      Gagarin Cup's cosmonauts count 2, 2026-12-16). 1 everywhere else. The
      bits, the lists and the worked counts take no weight: a key is worked or
      not. *)
    procedure IncrementTotals(Band: BandType; Mode: ModeType; m: RemainingMultiplierType;
                              aWeight: integer = 1);
    procedure ClearAllMults;
    procedure FillRemMultsBytes(rm: RemainingMultiplierType);

    procedure SetZnMult(Zone: Word; Band: BandType; Mode: ModeType; aWeight: integer = 1);
    procedure SetDXMult(Cntr: Word; Band: BandType; Mode: ModeType; aWeight: integer = 1);
    procedure SetPxMult(const Prfx: string; Band: BandType; Mode: ModeType; aWeight: integer = 1);
    procedure SetDmMult(const Dom: string; Band: BandType; Mode: ModeType; aWeight: integer = 1);

    function IsZnMult(Zone: Word; Band: BandType; Mode: ModeType): boolean;
    (* THE ZONES THE REMAINING-MULTS WINDOW LISTS, in order -- issue 267.
      aCount is the contest's zone count (MaxNumberOfZones); aFromZero says
      it numbers them 0..aCount-1 (the European HF Championship and KVP, whose
      zone is the year licensed, 00..99), else 1..aCount. aIncludeWorked lists
      every zone (HiLight mode); otherwise only those still needed on aBand /
      aMode. The index asked and the index answered are ONE index: a zone is
      stored, labelled and coloured at its own number. LOGEDIT used to ask
      zone i and list zone i - 1 for the zero-based contests, so in erase mode
      a worked year 85 hid 84 and kept 85 on show (D7, LOGEDIT.PAS 1262). *)
    function RemainingZoneIndices(aCount: integer; aFromZero, aIncludeWorked: boolean;
                                  aBand: BandType; aMode: ModeType): TArray<integer>;
    function IsDXMult(Country: Word; Band: BandType; Mode: ModeType): boolean;
    function IsPxMult(const Prfx: string; Band: BandType; Mode: ModeType): boolean;
    (* aKeyedOnGridField: the contest's domestic multiplier is the grid FIELD
      (TContestBase.HasGridFieldMultiplier) -- the caller asks the contest,
      M11 S6 part 1. It was the session's DomesticMultType, of which this
      tested one member. *)
    function IsDmMult(const Dom: string; Band: BandType; Mode: ModeType; aKeyedOnGridField: boolean): boolean;
    (* WHICH CTY COUNTRIES THE REMAINING-MULTS WINDOW LISTS. aContest is the
      active contest (ActiveContest(Contest)), asked which countries its
      filter keeps -- TContestBase.ListsRemainingDXCountry, M11 S4; nil, the
      classless DUMMYCONTEST, keeps them all. *)
    procedure FillVisibleBytes(aContest: TContestBase);
  end;

var
  (* Created in this unit's initialization, freed in its finalization. *)
  mo                                    : TMultsObject;
  
implementation

(* uContestSession WAS USED HERE for ContestSession.DoingDXMults (M10 S9d /
  M11 S2). Since M11 S4 part 2 the contest answers whether it has a DX
  multiplier (HasDXMultiplier) and its filter (ListsRemainingDXCountry), both
  through uContestBase, so this unit reads no session kind at all. *)

// Issue #1034: own Log4D logger (initialized below), replacing the former
// MainUnit.logger borrow. MainUnit + LogDupe were otherwise unused here, so
// dropping them removes uMults's direct MainUnit -> LogStuff coupling and lets
// the multiplier logic be linked into the dependency-light unit-test EXE.
var
  logger: TLogLogger;

constructor TMultsObject.Create;
begin
  inherited Create;
  PrfList := TSortedStringList.Create;
  DomList := TSortedStringList.Create;
  FWorkedCounts := TDictionary<string, integer>.Create;
end;

destructor TMultsObject.Destroy;
begin
  FWorkedCounts.Free;
  DomList.Free;
  PrfList.Free;
  inherited Destroy;
end;

procedure TMultsObject.IncrementTotals(Band: BandType; Mode: ModeType; m: RemainingMultiplierType;
  aWeight: integer);
begin
  // MTotals mode dim is CW..Both; FM (ordinal 5) is outside it -> remap to
  // Phone (FM counts as Phone) so MTotals[Band, FM, m] is not out of bounds.
  Mode := DupeSlot(Mode);
  inc(MTotals[Band, Mode, m], aWeight);

  if Mode <> Both then
     begin
     inc(MTotals[Band, Both, m], aWeight);
     end;

  if Band <> AllBands then
     begin
     inc(MTotals[AllBands, Mode, m], aWeight);
     end;

   if ((Mode <> Both) and (Band <> AllBands)) then
      begin
      inc(MTotals[AllBands, Both, m], aWeight);
      end;
end;

procedure TMultsObject.ClearAllMults;
begin
  ZoneMultsArray := Default(TZoneMultsTable);
  DXMultsArray := Default(TDXMultsTable);
  MTotals := Default(TMultTotals);
  PrfList.ClearDupes;
  DomList.ClearDupes;
  FWorkedCounts.Clear;
end;

(* ONE KEY FOR THE WRITE AND THE READ. The multiplier is upper-cased ASCII
  and cut at ten characters because that is how the sheet's sorted lists
  compare it (a Str10, CompareKeyIgnoreCase): 'Ut' and 'UT' are one domestic
  multiplier there, so they are one count here. FM is Phone's slot. *)
function TMultsObject.WorkedCountKey(aKind: RemainingMultiplierType;
  const aKey: string; aBand: BandType; aMode: ModeType): string;
begin
  Result := Chr(Ord(aKind)) + Chr(Ord(aBand)) + Chr(Ord(DupeSlot(aMode))) +
            string(UpCase(ShortString(Copy(aKey, 1, 10))));
end;

procedure TMultsObject.CountWorked(aKind: RemainingMultiplierType;
  const aKey: string; aBand: BandType; aMode: ModeType);

  procedure Bump(aCellBand: BandType; aCellMode: ModeType);
  var
    k: string;
    n: integer;
  begin
    k := WorkedCountKey(aKind, aKey, aCellBand, aCellMode);
    if FWorkedCounts.TryGetValue(k, n) then
       begin
       FWorkedCounts[k] := n + 1;
       end
    else
       begin
       FWorkedCounts.Add(k, 1);
       end;
  end;

begin
  if aKey = '' then
     begin
     Exit;
     end;
  (* THE FOUR CELLS IncrementTotals KEEPS, and the bit setters beside it: the
    QSO's band and AllBands, its mode and Both. The scope -- per band or
    not, per mode or not -- is applied by the READER's key, as the bits'
    is, so a scope changed without a reload cannot leave the counts behind
    the bits. *)
  aMode := DupeSlot(aMode);
  Bump(aBand, aMode);
  if aMode <> Both then
     begin
     Bump(aBand, Both);
     end;
  if aBand <> AllBands then
     begin
     Bump(AllBands, aMode);
     if aMode <> Both then
        begin
        Bump(AllBands, Both);
        end;
     end;
end;

function TMultsObject.WorkedCount(aKind: RemainingMultiplierType;
  const aKey: string; aBand: BandType; aMode: ModeType): integer;
begin
  if (aKey = '') or
     (not FWorkedCounts.TryGetValue(WorkedCountKey(aKind, aKey, aBand, aMode), Result)) then
     begin
     Result := 0;
     end;
end;

procedure TMultsObject.SetZnMult(Zone: Word; Band: BandType; Mode: ModeType; aWeight: integer);
begin
  Mode := DupeSlot(Mode);   // FM shares the Phone slot (TDupesArray is CW..NoMode)
  if not (Zone in [0..ZoneMultArraySize]) then
     begin
     Exit;
     end;
  ZoneMultsArray[Zone][Mode] := ZoneMultsArray[Zone][Mode] or (1 shl Ord(Band));
  ZoneMultsArray[Zone][Both] := ZoneMultsArray[Zone][Both] or (1 shl Ord(Band));
  ZoneMultsArray[Zone][Mode] := ZoneMultsArray[Zone][Mode] or (1 shl Ord(AllBands));
  ZoneMultsArray[Zone][Both] := ZoneMultsArray[Zone][Both] or (1 shl Ord(AllBands));
  IncrementTotals(Band, Mode, rmZone, aWeight);
end;

procedure TMultsObject.SetDXMult(Cntr: Word; Band: BandType; Mode: ModeType; aWeight: integer);
begin
  Mode := DupeSlot(Mode);   // FM shares the Phone slot (TDupesArray is CW..NoMode)
  if Cntr >= CTY.ctyNumberCountries then
     begin
     Exit;
     end;

  DXMultsArray[Cntr][Mode] := DXMultsArray[Cntr][Mode] or (1 shl Ord(Band));
  DXMultsArray[Cntr][Both] := DXMultsArray[Cntr][Both] or (1 shl Ord(Band));
  DXMultsArray[Cntr][Mode] := DXMultsArray[Cntr][Mode] or (1 shl Ord(AllBands));
  DXMultsArray[Cntr][Both] := DXMultsArray[Cntr][Both] or (1 shl Ord(AllBands));
  IncrementTotals(Band, Mode, rmDX, aWeight);
end;

procedure TMultsObject.SetPxMult(const Prfx: string; Band: BandType; Mode: ModeType; aWeight: integer);
begin
  // (dropped the ShortString null-terminator Prfx[Ord(Prfx[0])+1]:=#0 -- a native
  //  string carries its own length, and uSortedStringList.AddString now takes a string.)
  PrfList.AddString(Prfx, Band, Mode, False);
  IncrementTotals(Band, Mode, rmPrefix, aWeight);
end;

procedure TMultsObject.SetDmMult(const Dom: string; Band: BandType; Mode: ModeType; aWeight: integer);
begin
  // (dropped the ShortString null-terminator; native string + uSortedStringList.AddString(string).)
  DomList.AddString(Dom, Band, Mode, False);
  IncrementTotals(Band, Mode, rmDomestic, aWeight);
end;

function TMultsObject.IsZnMult(Zone: Word; Band: BandType; Mode: ModeType): boolean;
begin
  Mode := DupeSlot(Mode);   // FM shares the Phone slot (TDupesArray is CW..NoMode)
  if Zone in [0..ZoneMultArraySize] then
     begin
     Result := (ZoneMultsArray[Zone][Mode] and (1 shl Ord(Band))) = 0
     end
  else
     begin
     Result := False;
     end;
end;

function TMultsObject.RemainingZoneIndices(aCount: integer;
  aFromZero, aIncludeWorked: boolean; aBand: BandType; aMode: ModeType): TArray<integer>;
var
  first, last, i, n: integer;
begin
  Result := nil;
  if aCount <= 0 then
     begin
     Exit;
     end;
  if aFromZero then
     begin
     first := 0;
     last := aCount - 1;
     end
  else
     begin
     first := 1;
     last := aCount;
     end;
  SetLength(Result, last - first + 1);
  n := 0;
  for i := first to last do
     begin
     if aIncludeWorked                  or
        IsZnMult(i, aBand, aMode)       then
        begin
        Result[n] := i;
        inc(n);
        end;
     end;
  SetLength(Result, n);
end;

function TMultsObject.IsDXMult(Country: Word; Band: BandType; Mode: ModeType): boolean;
begin
  Mode := DupeSlot(Mode);   // FM shares the Phone slot (TDupesArray is CW..NoMode)
  if Country < MaxCountries then
     begin
     Result := (DXMultsArray[Country][Mode] and (1 shl Ord(Band))) = 0
     end
    else
       begin
       Result := False;
       end;
end;

function TMultsObject.IsPxMult(const Prfx: string; Band: BandType; Mode: ModeType): boolean;
var
  Index                                 : integer;
begin
  Result := not PrfList.StringIsDupe(Prfx, Band, Mode, Index);
  if Index = -1 then
     begin
     logger.debug('In TMultsObject.IsPxMult, for Prfx of ' + Prfx + ', Result = true');
     Result := True;
     end;
end;

function TMultsObject.IsDmMult(const Dom: string; Band: BandType; Mode: ModeType; aKeyedOnGridField: boolean): boolean;
var
  Index                                 : integer;
  InsertPos                             : integer;
  StoredKey                             : string;
  FieldKey                              : string;
begin

  // For GridFields the mult unit is the 2-char field ("FN"), not the full
  // 4-char grid square ("FN20" or "FN25"). Truncate the query to 2 chars so
  // that any FN-prefixed grid in the store matches, regardless of whether the
  // stored key is the field ("FN", new format) or the full grid ("FN20", old
  // log records). GridSquares uses the full 4-char key and is unaffected.
  if aKeyedOnGridField then
     begin
     FieldKey := Copy(Dom, 1, 2);
     Result := not DomList.StringIsDupe(FieldKey, Band, Mode, Index);
     if Index = -1 then
        begin
        // Exact 2-char field not found — store may have full-grid keys.
        // FindMult returns the insertion point, which lands at the first
        // stored entry whose prefix matches FieldKey (e.g. "FN20").
        DomList.FindMult(FieldKey, InsertPos);
        if InsertPos < DomList.Count then
           begin
           StoredKey := DomList.Get(InsertPos);
           if Copy(StoredKey, 1, 2) = FieldKey then
              begin
              Result := not DomList.StringIsDupeByIndex(InsertPos, Band, Mode);
              Exit;
              end;
           end;
        Result := True;
        end;
     Exit;
     end;

  Result := not DomList.StringIsDupe(Dom, Band, Mode, Index);
  if Index = -1 then
     begin
     Result := True;
     end;

end;

procedure TMultsObject.FillRemMultsBytes(rm: RemainingMultiplierType);
begin

end;

procedure TMultsObject.FillVisibleBytes(aContest: TContestBase);
label
  1;
var
  i                                     : integer;
  (* Asked once, not per country: a station test can allocate. *)
  countsDX                              : boolean;
begin
  countsDX := ContestHasDXMultiplier(aContest);
  for i := 0 to MaxCountries - 1 do
     begin
     if CTY.ctyCountryMode = ARRLCountryMode then
       if CTY.ctyTable[i].ID[1] = '*' then
          begin
          1:
          CTY.ctyTable[i].VisibleInRM := 0;
          Continue;
          end;

     if not countsDX then
        begin
        goto 1;
        end;

     (* THE CONTEST'S FILTER -- M11 S4, 2026-10-14. Three tests on the
       session's DX kind stood here: CQNonEuropeanCountries (no contest ran
       it since M11 S2), CQEuropeanCountries (WAE, for an entrant outside
       Europe) and CQUBAEuropeanCountries (UBA, outside Belgium). The contest
       answers now, reproducing exactly those -- not its whole DX rule, which
       this window never knew (plan F7). *)
     if not ContestListsRemainingDXCountry(aContest, CTY.ctyTable[i].ID,
                                           CTY.ctyTable[i].DefaultContinent) then
        begin
        Continue;
        end;

     if CTY.ctyCustomRemainingCountryListFound then Continue;

     if CTY.ctyTable[i].VisibleInRM <> 1 then
        begin
        CTY.ctyTable[i].VisibleInRM := 2;
        end;

     end;
end;

initialization
  logger := TLogLogger.GetLogger('uMults');   // Issue #1034: own logger (was MainUnit.logger)
  mo := TMultsObject.Create;

finalization
  mo.Free;
  mo := nil;

end.

