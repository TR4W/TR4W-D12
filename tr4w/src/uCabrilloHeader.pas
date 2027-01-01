unit uCabrilloHeader;
{$I tr4w.inc}
{
  THE EXPORT HEADERS -- name, club, location, address, the CATEGORY-* tags, and
  ERMAK's operator roster.

  They live in settings\tr4w.json, as the radio store's header sections
  (HEADER_SECTIONS), and nowhere else.  An old 4.x header reaches them through
  tr4wconvert (uSettingsConvert.CarryExportHeaders); this unit reads no ini.

  ONE PATH, N SECTIONS.  Load and save iterate HEADER_SECTIONS, so a header
  section is a row there rather than a second copy of load/save.

  WHAT IT IS NOT.  These are not settings: no registration, absent from
  Preferences and from the search index.  PostUnit aborts a Winter Field Day
  or ARRL10 export when LOCATION is empty, and under headless /EXPORT there is
  no dialog to read it from, so this header is the only source.

  ONE GLOBAL HEADER, STILL.  Moving the storage does not change whose details
  these are: re-exporting a 2024 log stamps TODAY's address on it, exactly as
  before.  That is a real integrity problem and it is deliberately NOT fixed
  here -- doing both at once would mean a storage change and a behaviour change
  in one step, with the golden corpus unable to tell them apart because it
  normalises the header.  See docs/CFG_MIGRATION_PLAN.md.
}

interface

uses
   Classes;

// The value for a header tag ('_LOCATION', '_CLUB', '_OP_INFO_101', ...) in one
// section ('REPORT', 'ERMAKREPORT'), or '' when unset.  Tag spellings are the
// 4.x ones, so uCbrSum's tag table stays the one place that says what a header
// contains -- and ERMAK's roster keys keep the spelling uErmak already formats.
function HeaderValue(const aSection, aTag: string): string;

// Set one tag and persist immediately.  Immediately rather than on close: the
// Cabrillo dialog is the only writer and an operator who fills it in and then
// exports expects the export to see it.
procedure SetHeaderValue(const aSection, aTag, aValue: string);

(* THE PAnsiChar FORM IS GONE (2026-09-14).  It existed to serve "the Win32
  dialog and export code that works in fixed buffers", and there is no such
  caller left: the dialogs are designed forms, and PostUnit's three uses each
  spelled out

      if HeaderTagText(SECTION, '_TAG', buf, SizeOf(buf)) > 0 then
         s := string(buf)
      else
         s := '';

  which is HeaderValue(SECTION, '_TAG') in eleven lines.  The buffer was
  ceremony -- filled, length-tested, converted straight back to a string --
  and SetHeaderTagText had no caller at all.

  Use HeaderValue / SetHeaderValue.  If a fixed buffer is ever genuinely
  needed again, convert AT that call site: the pointer belongs inside the
  transport, not in this unit's public surface. *)

// Hold the save until EndHeaderBatch, for a caller that sets many tags at once.
// The ERMAK dialog writes 90 values (10 operators x 9 fields) when it closes,
// and SetHeaderValue's load-modify-save per tag would be 90 round trips through
// the whole config file.  Nestable, and End ALWAYS saves what Begin deferred --
// call it from a finally, or a cancelled dialog loses the roster it collected.
procedure BeginHeaderBatch;
procedure EndHeaderBatch;

// Drop the cache so the next read reloads.  For a caller that has replaced the
// store underneath us.
procedure InvalidateCabrilloHeader;

(* THE OPEN CONTEST'S OWN HEADER VALUES -- issue 327.

  The store above is the STATION'S, and its values are the defaults.  A
  contest's own values live in its log; uLogStore reads them here when the log
  is opened and forgets them when it is closed, and this unit never touches the
  database.  A tag the contest holds is the answer EVEN WHEN IT IS BLANK (the
  operator cleared it for this contest); a tag it does not hold is answered by
  the station store.

  Main thread only, as the log store is. *)
procedure ClearContestHeader;

(* Replace the contest's values with aRows, tag=value lines. *)
procedure SetContestHeader(aRows: TStrings);

procedure PutContestHeaderValue(const aTag, aValue: string);

function ContestHeaderValue(const aTag: string; out aValue: string): boolean;

(* WHAT A CABRILLO HEADER, A SUMMARY SHEET OR A SCORE POST SAYS FOR aTag: the
  contest's value, else the station default of CABRILLOSECTION. A blank name,
  state or postal code is then the Station page's (NY4I, 2027-01-01): those
  three are facts already entered there. *)
function HeaderValueInForce(const aTag: string): string;

(* WHETHER CLOSING THE SUMMARY WINDOW RECORDS A ROW FOR THIS CONTEST.  aShown is
  the control's text, aInForce HeaderValueInForce.  A closed drop-down with
  nothing selected was left alone.  Otherwise a value is recorded, and so is the
  blank that clears a value in force.  A blank over nothing records nothing, so
  a station default added later still reaches this contest. *)
function ContestHeaderValueToRecord(aUnselectedClosedList: boolean;
                                    const aShown, aInForce: string): boolean;

implementation

uses
   SysUtils,
   Log4D,
   VC,                    (* CABRILLOSECTION *)
   uSettingsModel,        (* Settings.My *)
   uRadioConfigStore,
   uKeyerConfigStore,
   uUDPBroadcastConfig,
   utils_text,            (* LclText -- the lists hold UTF-8 *)
   uTR4WConfigFile;       // LoadConfig / SaveConfig -- one file, three tenants

var
   // Own logger rather than MainUnit's global: this unit is linked by the
   // export path, which a standalone tool may drive without MainUnit.
   logger: TLogLogger;

   // Section name -> its Name=Value list, owned.  All sections load together:
   // the cost is one file read either way.
   GCache: TStringList = nil;
   GLoaded: boolean = False;
   GBatch: integer = 0;   // >0 while a caller is setting many tags at once

   (* The open contest's values, tag=value, a blank one included.  NOT through
     TStrings.Values: assigning '' there DELETES the entry, and a blank is an
     answer here. *)
   GContest: TStringList = nil;

function StoreFileName: string;
begin
   // Delegated. This used to re-derive the path with a comment noting it was
   // done "the same way uRadioConfigApply derives it" -- two copies of one
   // rule, which is the arrangement that drifts.
   Result := TR4WConfigFileName;
end;

// The cached list for one section, created on demand so a caller never has to
// test for nil and an unknown section reads as an empty header.
function CacheFor(const aSection: string): TStringList;
var
   idx: integer;
begin
   if GCache = nil then
      begin
      GCache := TStringList.Create;
      GCache.CaseSensitive := False;
      end;
   idx := GCache.IndexOf(aSection);
   if idx < 0 then
      begin
      Result := TStringList.Create;
      GCache.AddObject(aSection, Result);
      end
   else
      begin
      Result := TStringList(GCache.Objects[idx]);
      end;
end;

procedure ClearCache;
var
   i: integer;
begin
   if GCache = nil then
      begin
      Exit;
      end;
   for i := 0 to GCache.Count - 1 do
      begin
      GCache.Objects[i].Free;
      end;
   GCache.Clear;
end;

procedure EnsureLoaded;
var
   store: TRadioConfigStore;
   keyers: TKeyerConfigStore;
   loadErr: string;
   i, s: integer;
   mine: TStringList;
begin
   if GLoaded then
      begin
      Exit;
      end;

   ClearCache;
   GLoaded := True;      // set first: a failure below must not retry per tag

   store  := TRadioConfigStore.Create;
   keyers := TKeyerConfigStore.Create;
   try
      if FileExists(StoreFileName) then
         begin
         if not LoadConfig(StoreFileName, store, keyers, loadErr) then
            begin
            logger.Warn('[CabrilloHeader] %s could not be read (%s); the export header is empty',
                        [StoreFileName, loadErr]);
            end;
         end;

      for s := Low(HEADER_SECTIONS) to High(HEADER_SECTIONS) do
         begin
         mine := CacheFor(HEADER_SECTIONS[s].Section);
         for i := 0 to store.Header(HEADER_SECTIONS[s].Section).Count - 1 do
            begin
            mine.Values[store.Header(HEADER_SECTIONS[s].Section).Names[i]] :=
               store.Header(HEADER_SECTIONS[s].Section).ValueFromIndex[i];
            end;
         end;
   finally
      keyers.Free;
      store.Free;
   end;
end;

function HeaderValue(const aSection, aTag: string): string;
begin
   EnsureLoaded;
   Result := CacheFor(aSection).Values[aTag];
end;

// Write every cached section back to the store file.
procedure PersistHeaders;
var
   store: TRadioConfigStore;
   keyers: TKeyerConfigStore;
   udp: TUDPBroadcastConfig;
   loadErr: string;
   s: integer;
begin
   store  := TRadioConfigStore.Create;
   keyers := TKeyerConfigStore.Create;
   udp    := TUDPBroadcastConfig.Create;
   try
      // All three libraries load and save together: they share one file, and
      // saving a store loaded without the others would drop their sections.
      if FileExists(StoreFileName) then
         begin
         if not LoadConfig(StoreFileName, store, keyers, loadErr, udp) then
            begin
            // REFUSE rather than write over a file we could not read.
            logger.Error('[CabrilloHeader] not saving: %s could not be read (%s)',
                         [StoreFileName, loadErr]);
            Exit;
            end;
         end;

      // Write back EVERY cached section, not just the one that changed: the
      // store was just re-loaded from disk, so a section left un-assigned would
      // be saved from the file rather than from the cache the program has been
      // reading -- and a set of REPORT would silently revert an unsaved ERMAK.
      for s := Low(HEADER_SECTIONS) to High(HEADER_SECTIONS) do
         begin
         store.Header(HEADER_SECTIONS[s].Section).Assign(
            CacheFor(HEADER_SECTIONS[s].Section));
         end;
      SaveConfig(StoreFileName, store, keyers, udp);
   finally
      udp.Free;
      keyers.Free;
      store.Free;
   end;
end;

procedure SetHeaderValue(const aSection, aTag, aValue: string);
begin
   EnsureLoaded;
   CacheFor(aSection).Values[aTag] := aValue;
   if GBatch = 0 then
      begin
      PersistHeaders;
      end;
end;

procedure BeginHeaderBatch;
begin
   // Load INSIDE the batch, not at the first Set, so the batch's one write
   // starts from what the file held.
   EnsureLoaded;
   Inc(GBatch);
end;

procedure EndHeaderBatch;
begin
   if GBatch > 0 then
      begin
      Dec(GBatch);
      end;
   if GBatch = 0 then
      begin
      PersistHeaders;
      end;
end;

procedure InvalidateCabrilloHeader;
begin
   GLoaded := False;
end;

procedure ClearContestHeader;
begin
   if GContest <> nil then
      begin
      GContest.Clear;
      end;
end;

procedure PutContestHeaderValue(const aTag, aValue: string);
var
   idx: integer;
begin
   if GContest = nil then
      begin
      GContest := TStringList.Create;
      GContest.CaseSensitive := False;
      end;
   idx := GContest.IndexOfName(LclText(aTag));
   if idx >= 0 then
      begin
      GContest.Delete(idx);
      end;
   GContest.Add(LclText(aTag + '=' + aValue));
end;

procedure SetContestHeader(aRows: TStrings);
var
   i: integer;
begin
   ClearContestHeader;
   for i := 0 to aRows.Count - 1 do
      begin
      PutContestHeaderValue(aRows.Names[i], aRows.ValueFromIndex[i]);
      end;
end;

function ContestHeaderValue(const aTag: string; out aValue: string): boolean;
var
   idx: integer;
begin
   aValue := '';
   Result := False;
   if GContest = nil then
      begin
      Exit;
      end;
   idx := GContest.IndexOfName(LclText(aTag));
   if idx < 0 then
      begin
      Exit;
      end;
   aValue := GContest.ValueFromIndex[idx];
   Result := True;
end;

(* What the Station page holds for aTag, '' for a tag it has no field for. *)
function StationPageHeaderValue(const aTag: string): string;
begin
   Result := '';
   if aTag = '_NAME' then
      begin
      Result := Trim(string(Settings.My.Name));
      end
   else if aTag = '_ADDRESS-STATE-PROVINCE' then
      begin
      Result := Trim(string(Settings.My.State));
      end
   else if aTag = '_ADDRESS-POSTALCODE' then
      begin
      Result := Trim(string(Settings.My.PostalCode));
      end;
end;

function HeaderValueInForce(const aTag: string): string;
begin
   if not ContestHeaderValue(aTag, Result) then
      begin
      Result := HeaderValue(CABRILLOSECTION, aTag);
      end;
   if Trim(Result) = '' then
      begin
      Result := StationPageHeaderValue(aTag);
      end;
end;

function ContestHeaderValueToRecord(aUnselectedClosedList: boolean;
                                    const aShown, aInForce: string): boolean;
begin
   if aUnselectedClosedList and (aShown = '') then
      begin
      Result := False;
      Exit;
      end;
   Result := (aShown <> '') or (aInForce <> '');
end;

initialization
   logger := TLogLogger.GetLogger('TR4WDebugLog.CabrilloHeader');

finalization
   ClearCache;
   FreeAndNil(GCache);
   FreeAndNil(GContest);

end.
