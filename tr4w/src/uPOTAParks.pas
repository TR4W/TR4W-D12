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
unit uPOTAParks;
{$I tr4w.inc}
{
  POTA (Parks on the Air) parks database.

  Downloads all_parks_ext.csv from pota.app and provides fast park name
  lookup by reference code (e.g. 'US-1274').

  Abbreviated references typed by the operator are normalized by
  uPOTAReference.NormalizePOTAPark, which needs no list.

  Usage:
    - At startup: if POTAParksFilePath exists, call LoadPOTAParks silently.
    - ExchangeWindowChange: call NormalizePOTAPark then GetPOTAParkName.
    - ProcessRSTAndPOTAPark: normalize tokens before IsValidPOTAPark checks.
    - Menu handler: call DownloadPOTAParksAsync; handle WM_POTA_DOWNLOAD_DONE.
}

interface

uses
   Classes, SysUtils, IdHTTP, IdSSLOpenSSL;

const
   POTA_PARKS_URL        = 'https://pota.app/all_parks_ext.csv';
   POTA_PARKS_FILENAME   = 'pota_parks.csv';

   // The download and the startup load report back through the two events
   // declared below (TPOTADownloadDoneEvent, TPOTAParksParsedEvent), raised
   // on the main thread -- not by a posted message any more.

(* THE PARKS CSV TO READ: the copy TR4W downloaded if there is one, the copy
  that shipped otherwise.  Nothing ships one today -- full.nsi installs no
  pota_parks.csv -- so in practice this is the downloaded file or nothing; the
  shipped tier costs a FileExists and means a park list CAN be packaged later
  without another code change. *)
function POTAParksFilePath: string;

(* WHERE A DOWNLOADED PARKS CSV IS WRITTEN, which is NOT where it is read
  from.  This used to be the same function, so the download wrote back over
  whichever tier had answered -- and that tier was DataFilePath, which is
  Contents/Resources inside a signed macOS bundle and a read-only mount under
  an AppImage. *)
function POTAParksDownloadTarget: string;

// Loads parks from CSV file. Returns number of parks loaded, or -1 on error.
// Safe to call from the main thread only.
function LoadPOTAParks(const AFilename: string): Integer;

// Returns True when the park database is loaded and non-empty.
function POTAParksLoaded: Boolean;

// Look up park name by canonical reference (e.g. 'US-1274').
// Returns '' if not found or database not loaded.
function GetPOTAParkName(const AReference: string): string;

(* WHERE A PARK IS, from the same CSV row as its name (Q62, 2026-10-17): the
  row's entityId column is the park's ADIF DXCC entity code (291 USA, 6 Alaska,
  110 Hawaii, 1 Canada, 223 England ...) and its locationDesc column is the
  subdivision(s), 'US-ME', or 'US-DC,US-MD,US-WV' for a park that spans
  several.  Both are POTA's data about the park, so the DXCC of OUR station is
  read from it rather than guessed from the reference's two-letter prefix,
  which cannot tell Alaska or Hawaii from the rest of 'US'.

  True when the park is in the loaded list AND its row names an entity;
  aLocations is the row's text ('' when the row has none).  False when the
  list is not loaded, the park is not in it, or the row has no entity. *)
function GetPOTAParkEntity(const AReference: string;
                           out aDXCC: Integer;
                           out aLocations: string): Boolean;

(* THE PARKS WHOSE REFERENCE OR NAME HOLDS A TEXT -- the search behind the
  park list control (issue 398). It reads the one list in memory; the matches
  it answers are copied out, so a list replaced later does not disturb them.

  Letters A-Z match in either case; an accented letter matches as typed. The
  whole list is read every time (Total is the true count, and it is what tells
  the operator there are more), but at most aLimit parks are kept, best first:

     the reference itself, or its number ('1234' is US-1234, CA-1234 ...);
     references that begin with the text; names that begin with it;
     and then the rest, each group in reference order.

  An empty text, or no list loaded, finds nothing. Main thread only. *)
type
   TPOTAParkSearch = class
   private
      FEntries: array of string;
      FTotal: Integer;
      function GetCount: Integer;
      function GetReference(aIndex: Integer): string;
      function GetName(aIndex: Integer): string;
      function GetLocations(aIndex: Integer): string;
   public
      constructor Create(const aText: string; aLimit: Integer);
      property Count: Integer read GetCount;
      property Total: Integer read FTotal;
      property Reference[aIndex: Integer]: string read GetReference;
      property Name[aIndex: Integer]: string read GetName;
      property Locations[aIndex: Integer]: string read GetLocations;
   end;

(* THE PARK LIST FOR A WINDOW THAT WANTS IT -- issue 398. Start-up reads the
  list after the main window is up, so New Contest at start-up runs before it.

  A window ADDS an observer, REQUESTS the list, and REMOVES the observer in
  its destructor. The work is owned by this unit, so a window closed in the
  middle loses nothing and is never called again. Observers run on the main
  thread whenever the state may have changed, a list applied by any route
  included. Main thread only, all of it. *)
type
   TPOTAListState = (plsNone,            (* no list, and nothing under way *)
                     plsLoading,         (* reading the file TR4W has *)
                     plsDownloading,
                     plsDownloadFailed,
                     plsLoaded);

function POTAListState: TPOTAListState;
(* Reads the file TR4W has, off the main thread; nothing when a list is
  loaded, one is on its way, or there is no file. *)
procedure RequestPOTAParkList;
(* Downloads the list from pota.app and loads it. *)
procedure RequestPOTAParkDownload;
procedure AddPOTAListObserver(const aObserver: TNotifyEvent);
procedure RemovePOTAListObserver(const aObserver: TNotifyEvent);

(* Load the parks CSV now, on the calling thread, if no list is loaded and one
  can be read (POTAParksFilePath).  The startup load is asynchronous and a
  headless /EXPORT never starts it, so an export that needs the list asks for
  it here.  A no-op when the list is already loaded. *)
procedure EnsurePOTAParksLoaded;

// Start an asynchronous download of the parks CSV from pota.app.
// Saves to ATargetFile. On completion raises aOnDone on the main thread, whose
// handler calls LoadPOTAParks.
type
   (* Both raised ON THE MAIN THREAD -- see the note in the implementation. *)
   TPOTADownloadDoneEvent = procedure(Sender: TObject;
                                      aSucceeded: boolean) of object;

   (* aParks is the parsed list and THE HANDLER TAKES OWNERSHIP of it. It is
      nil when there was no file, or none that could be read: ApplyLoadedParks
      changes nothing for nil. *)
   TPOTAParksParsedEvent  = procedure(Sender: TObject;
                                      aParks: TStringList) of object;

procedure DownloadPOTAParksAsync(const ATargetFile: string;
                                 const aOnDone: TPOTADownloadDoneEvent);

// Start an asynchronous load of an already-downloaded parks CSV.
// Does all parsing off the UI thread. On completion it calls aOnParsed on the
// main thread with the parsed TStringList.
// That handler MUST call ApplyLoadedParks with the list it was given.
procedure LoadPOTAParksAsync(const aOnParsed: TPOTAParksParsedEvent);

// Apply a pre-parsed parks list delivered by the callback above.
// Must be called on the main thread. Takes ownership of aParks; nil changes
// nothing. It was an LPARAM carrying the list's address between two units of
// ours (pointer audit 5.6, 2026-11-05).
procedure ApplyLoadedParks(aParks: TStringList);

// ---------------------------------------------------------------------------
// Multi-park (2fer/Nfer) pending queue.
//
// When the operator enters multiple park refs in one exchange
// ("57 US-0663 US-1234"), ProcessRSTAndPOTAPark stores the first ref in
// RXData.QTHString for the QSO it is currently building and pushes the rest
// onto this queue.  TryLogContact then drains the queue inline immediately
// after the first LogContact -- one extra LogContact per queued ref, no
// window refill, no extra Enter press from the operator.
//
// The queue is rebuilt on every call to the parser, so it always reflects
// the current exchange field content.
// ---------------------------------------------------------------------------

// Push a canonical park reference onto the end of the pending queue.
procedure QueuePendingPark(const ARef: string);

// Remove and return the first park from the queue.
// Returns '' if the queue is empty.
function DequeuePendingPark: string;

// True when at least one park is waiting in the queue.
function HasPendingParks: Boolean;

// Number of parks currently in the queue.
function PendingParksCount: Integer;

// Discard all queued parks.  Called by the parser at the start of every
// exchange parse so the queue always matches the current exchange field.
procedure ClearPendingParks;

// Store / retrieve the full exchange string (RST + all parks) from the most
// recently logged POTA contact.  Used by "Repeat POTA Parks (2nd Op)" to
// re-fill the exchange for a second operator at the same station.
// Example stored value: "57 US-0663 US-1234"
procedure SetLastPOTAExchange(const AExchange: string);
function GetLastPOTAExchange: string;

implementation

uses
   uHTTPDownload,   // the shared atomic fetch -- see TPOTADownloadThread.Execute
   uAppPaths;       // PreferredDataFilePath -- downloaded copy, else shipped

// ---------------------------------------------------------------------------
// Internal state
// ---------------------------------------------------------------------------

var
   // Sorted TStringList: entries are 'REFERENCE=Park Name' (uppercase keys).
   FParks: TStringList = nil;

   (* The windows watching the list, and what is under way for them. *)
   FObservers: array of TNotifyEvent;
   FLoading: Boolean = False;
   FDownloading: Boolean = False;
   FDownloadFailed: Boolean = False;

   // Ordered queue of additional park refs for 2fer/3fer contacts.
   // Populated by ProcessRSTAndPOTAPark; consumed by HandlePOTANextPark.
   // Drained inline by TryLogContact; only ever accessed from the main thread.
   FPendingParks: TStringList = nil;

   // Full exchange string (RST + all parks) from the most recently logged
   // POTA contact.  Used by "Repeat POTA Parks (2nd Op)" to pre-fill the
   // exchange window for a second operator at the same station.
   FLastPOTAExchange : string = '';

// ---------------------------------------------------------------------------
// Internal helpers
// ---------------------------------------------------------------------------

// Extract the Nth (0-based) field from a CSV line.
// Handles double-quote quoting (RFC 4180 style).
function GetCSVField(const ALine: string; AIndex: Integer): string;
var
   I, Field: Integer;
   InQuote: Boolean;
   FieldStart: Integer;
begin
   Result := '';
   Field := 0;
   InQuote := False;
   FieldStart := 1;
   I := 1;
   while I <= Length(ALine) do
      begin
      if InQuote then
         begin
         if ALine[I] = '"' then
            begin
            if (I < Length(ALine)) and (ALine[I + 1] = '"') then
               begin
               Inc(I)  // escaped double-quote: skip extra quote
               end
            else
               begin
               InQuote := False;
               end;
            end;
         end
      else
         begin
         if ALine[I] = '"' then
            begin
            InQuote := True
            end
         else if ALine[I] = ',' then
            begin
            if Field = AIndex then
               begin
               Result := Copy(ALine, FieldStart, I - FieldStart);
               if (Length(Result) >= 2) and (Result[1] = '"') and
                  (Result[Length(Result)] = '"') then
                  begin
                  Result := Copy(Result, 2, Length(Result) - 2);
                  end;
               Exit;
               end;
            Inc(Field);
            FieldStart := I + 1;
            end;
         end;
      Inc(I);
      end;
   // Handle the last field (no trailing comma)
   if Field = AIndex then
      begin
      Result := Copy(ALine, FieldStart, Length(ALine));
      if (Length(Result) >= 2) and (Result[1] = '"') and
         (Result[Length(Result)] = '"') then
         begin
         Result := Copy(Result, 2, Length(Result) - 2);
         end;
      end;
end;

(* ONE CSV ROW AS A LIST ENTRY -- the load, synchronous and asynchronous, both
  build the list from it (they were two copies of the same loop).

  The entry is  REFERENCE=Name<TAB>entityId<TAB>locationDesc , so a Values[]
  lookup returns the name, a tab and the park's place.  A tab cannot occur in
  a CSV field here, and the two readers below split on it and nowhere else.
  The 5-column all_parks.csv carries the same two columns as all_parks_ext.csv
  (entityId is 3, locationDesc 4), so both files give a place.  '' for a row
  with no reference or no name, as before. *)
const
   PARK_ENTRY_SEPARATOR = #9;

function ParkListEntry(const ALine: string): string;
var
   Ref, Name: string;
begin
   Result := '';
   Ref := UpperCase(Trim(GetCSVField(ALine, 0)));
   Name := Trim(GetCSVField(ALine, 1));
   if (Ref <> '') and (Name <> '') then
      begin
      Result := Ref + '=' + Name + PARK_ENTRY_SEPARATOR +
                Trim(GetCSVField(ALine, 3)) + PARK_ENTRY_SEPARATOR +
                Trim(GetCSVField(ALine, 4));
      end;
end;

(* The entry's name, entity and place, split.  aValue is what Values[] gave. *)
procedure SplitParkValue(const aValue: string;
                         out aName, aEntity, aLocations: string);
var
   p1, p2: Integer;
begin
   p1 := Pos(PARK_ENTRY_SEPARATOR, aValue);
   if p1 = 0 then
      begin
      aName := aValue;
      aEntity := '';
      aLocations := '';
      Exit;
      end;
   aName := Copy(aValue, 1, p1 - 1);
   p2 := Pos(PARK_ENTRY_SEPARATOR, Copy(aValue, p1 + 1, MaxInt));
   if p2 = 0 then
      begin
      aEntity := Copy(aValue, p1 + 1, MaxInt);
      aLocations := '';
      Exit;
      end;
   p2 := p1 + p2;
   aEntity := Copy(aValue, p1 + 1, p2 - p1 - 1);
   aLocations := Copy(aValue, p2 + 1, MaxInt);
end;

(* THE PARK LIST BUILT FROM A FILE'S LINES -- the one loop both loaders use,
  the synchronous LoadPOTAParks and the asynchronous parse.  Row 0 is the CSV
  header and is skipped.  The caller owns the result. *)
function ParkListFromLines(aLines: TStringList): TStringList;
var
   I: Integer;
   Entry: string;
begin
   Result := TStringList.Create;
   Result.Sorted := True;
   Result.CaseSensitive := False;
   for I := 1 to aLines.Count - 1 do
      begin
      Entry := ParkListEntry(aLines[I]);
      if Entry <> '' then
         begin
         Result.Add(Entry);
         end;
      end;
end;

(* The stored value of one park -- name, entity and place, still joined --
  or '' when no list is loaded or the park is not in it.  The one place a
  single park is looked up.

  READ AS THE BYTES THE LIST HOLDS (2026-12-20). TStringList.Values took 13 ms
  over the real 106,000 parks, per lookup, and the exchange field asks on
  every keystroke; the park list control asks for each park it shows. The
  references are stored in upper case (ParkListEntry). *)
function ParkValue(const aReference: string): string;
var
   key: RawByteString;
   entry: RawByteString;
   i, k: Integer;
begin
   Result := '';
   key := UTF8Encode(UpperCase(Trim(aReference)));
   if (key = '') or (not Assigned(FParks)) then
      begin
      Exit;
      end;
   key := key + '=';
   for i := 0 to FParks.Count - 1 do
      begin
      entry := FParks[i];
      (* The last characters differ most often, so compare from the end. *)
      k := Length(key);
      if Length(entry) >= k then
         begin
         while (k > 0) and (entry[k] = key[k]) do
            begin
            Dec(k);
            end;
         if k = 0 then
            begin
            Result := UTF8Decode(Copy(entry, Length(key) + 1, MaxInt));
            Exit;
            end;
         end;
      end;
end;

// ---------------------------------------------------------------------------
// Public implementation
// ---------------------------------------------------------------------------

function POTAParksFilePath: string;
begin
   Result := PreferredDataFilePath(POTA_PARKS_FILENAME);
end;

function POTAParksDownloadTarget: string;
begin
   Result := DownloadedDataFilePath(POTA_PARKS_FILENAME);
end;

procedure AddPOTAListObserver(const aObserver: TNotifyEvent);
begin
   SetLength(FObservers, Length(FObservers) + 1);
   FObservers[High(FObservers)] := aObserver;
end;

procedure RemovePOTAListObserver(const aObserver: TNotifyEvent);
var
   i, j: Integer;
begin
   for i := High(FObservers) downto 0 do
      begin
      if (TMethod(FObservers[i]).Code = TMethod(aObserver).Code) and
         (TMethod(FObservers[i]).Data = TMethod(aObserver).Data) then
         begin
         for j := i to High(FObservers) - 1 do
            begin
            FObservers[j] := FObservers[j + 1];
            end;
         SetLength(FObservers, Length(FObservers) - 1);
         end;
      end;
end;

procedure NotifyPOTAListObservers;
var
   i: Integer;
begin
   (* THE OBSERVERS WRITE CONTROLS. An export may load the list from another
     thread (EnsurePOTAParksLoaded); it tells nobody, and a window finds the
     list loaded at its next search. *)
   if GetCurrentThreadId <> MainThreadID then
      begin
      Exit;
      end;
   (* From the last, so an observer may remove itself while it is told. *)
   for i := High(FObservers) downto 0 do
      begin
      if i <= High(FObservers) then
         begin
         FObservers[i](nil);
         end;
      end;
end;

function LoadPOTAParks(const AFilename: string): Integer;
var
   Lines: TStringList;
   NewParks: TStringList;
begin
   Result := -1;
   if not FileExists(AFilename) then
      begin
      Exit;
      end;
   Lines := TStringList.Create;
   NewParks := nil;
   try
      Lines.LoadFromFile(AFilename);
      NewParks := ParkListFromLines(Lines);
      // Atomically swap in the new database
      FParks.Free;
      FParks := NewParks;
      NewParks := nil;  // Ownership transferred
      Result := FParks.Count;
   finally
      Lines.Free;
      if Assigned(NewParks) then
         begin
         NewParks.Free;
         end;
   end;
   NotifyPOTAListObservers;
end;

function POTAParksLoaded: Boolean;
begin
   Result := Assigned(FParks) and (FParks.Count > 0);
end;

function GetPOTAParkName(const AReference: string): string;
var
   Entity, Locations: string;
begin
   SplitParkValue(ParkValue(AReference), Result, Entity, Locations);
end;

function GetPOTAParkEntity(const AReference: string;
                           out aDXCC: Integer;
                           out aLocations: string): Boolean;
var
   Name, Entity: string;
begin
   SplitParkValue(ParkValue(AReference), Name, Entity, aLocations);
   (* The entityId column holds digits only, so the narrowing is bounded. *)
   aDXCC := StrToIntDef(AnsiString(Entity), 0);
   Result := aDXCC > 0;
   if not Result then
      begin
      aLocations := '';
      end;
end;

(* ONE BYTE, A-Z FOR a-z. The list is searched as the UTF-8 bytes it holds:
  turning 106,000 rows into UnicodeStrings and upper-casing them on every
  keystroke is the slow part of the obvious way. *)
function FoldedByte(aByte: AnsiChar): AnsiChar;
begin
   Result := aByte;
   if (aByte >= 'a') and (aByte <= 'z') then
      begin
      Result := AnsiChar(Ord(aByte) - 32);
      end;
end;

(* WHERE aNeedle, already folded, first stands in the reference or the name
  of one entry; 0 when it does not. The place after the tab is not searched. *)
function PositionInEntry(const aNeedle, aEntry: RawByteString): Integer;
var
   i, k, last: Integer;
begin
   Result := 0;
   last := Pos(RawByteString(#9), aEntry) - 1;
   if last < 0 then
      begin
      last := Length(aEntry);
      end;
   for i := 1 to last - Length(aNeedle) + 1 do
      begin
      if FoldedByte(aEntry[i]) = aNeedle[1] then
         begin
         k := 2;
         while (k <= Length(aNeedle)) and
               (FoldedByte(aEntry[i + k - 1]) = aNeedle[k]) do
            begin
            Inc(k);
            end;
         if k > Length(aNeedle) then
            begin
            Result := i;
            Exit;
            end;
         end;
      end;
end;

(* How good a match at aPos is: 0 the best -- the order the class states. *)
function MatchRank(const aEntry: RawByteString; aPos, aLength: Integer): Integer;
var
   endsTheReference: Boolean;
begin
   endsTheReference := (aPos + aLength <= Length(aEntry)) and
                       (aEntry[aPos + aLength] = '=');
   if endsTheReference and
      ((aPos = 1) or (aEntry[aPos - 1] = '-')) then
      begin
      Result := 0;
      end
   else if aPos = 1 then
      begin
      Result := 1;
      end
   else if aEntry[aPos - 1] = '=' then
      begin
      Result := 2;
      end
   else
      begin
      Result := 3;
      end;
end;

constructor TPOTAParkSearch.Create(const aText: string; aLimit: Integer);
var
   needle: RawByteString;
   entry: RawByteString;
   kept: array[0..3] of array of Integer;
   counts: array[0..3] of Integer;
   i, place, rank, n: Integer;
begin
   inherited Create;
   FTotal := 0;
   needle := UTF8Encode(Trim(aText));
   for i := 1 to Length(needle) do
      begin
      needle[i] := FoldedByte(needle[i]);
      end;
   if (needle = '') or (not Assigned(FParks)) then
      begin
      Exit;
      end;

   for rank := 0 to High(kept) do
      begin
      SetLength(kept[rank], aLimit);
      counts[rank] := 0;
      end;

   for i := 0 to FParks.Count - 1 do
      begin
      entry := FParks[i];
      place := PositionInEntry(needle, entry);
      if place > 0 then
         begin
         Inc(FTotal);
         rank := MatchRank(entry, place, Length(needle));
         if counts[rank] < aLimit then
            begin
            kept[rank][counts[rank]] := i;
            Inc(counts[rank]);
            end;
         end;
      end;

   n := 0;
   SetLength(FEntries, aLimit);
   for rank := 0 to High(kept) do
      begin
      for i := 0 to counts[rank] - 1 do
         begin
         if n < aLimit then
            begin
            FEntries[n] := UTF8Decode(FParks[kept[rank][i]]);
            Inc(n);
            end;
         end;
      end;
   SetLength(FEntries, n);
end;

function TPOTAParkSearch.GetCount: Integer;
begin
   Result := Length(FEntries);
end;

function TPOTAParkSearch.GetReference(aIndex: Integer): string;
begin
   Result := Copy(FEntries[aIndex], 1, Pos('=', FEntries[aIndex]) - 1);
end;

function TPOTAParkSearch.GetName(aIndex: Integer): string;
var
   entity, places: string;
begin
   SplitParkValue(Copy(FEntries[aIndex], Pos('=', FEntries[aIndex]) + 1, MaxInt),
                  Result, entity, places);
end;

function TPOTAParkSearch.GetLocations(aIndex: Integer): string;
var
   parkName, entity: string;
begin
   SplitParkValue(Copy(FEntries[aIndex], Pos('=', FEntries[aIndex]) + 1, MaxInt),
                  parkName, entity, Result);
end;

procedure EnsurePOTAParksLoaded;
begin
   if POTAParksLoaded then
      begin
      Exit;
      end;
   LoadPOTAParks(POTAParksFilePath);
end;

// ---------------------------------------------------------------------------
// 2fer / 3fer pending park queue
// ---------------------------------------------------------------------------

procedure QueuePendingPark(const ARef: string);
begin
   // Create the queue lazily on first use.
   if not Assigned(FPendingParks) then
      begin
      FPendingParks := TStringList.Create;
      end;
   FPendingParks.Add(ARef);
end;

function DequeuePendingPark: string;
begin
   Result := '';
   if not Assigned(FPendingParks) or (FPendingParks.Count = 0) then
      begin
      Exit;
      end;
   // Return the front entry and remove it, preserving FIFO order so 2fer
   // parks are logged in the same sequence the operator typed them.
   Result := FPendingParks[0];
   FPendingParks.Delete(0);
end;

function HasPendingParks: Boolean;
begin
   Result := Assigned(FPendingParks) and (FPendingParks.Count > 0);
end;

function PendingParksCount: Integer;
begin
   if Assigned(FPendingParks) then
      begin
      Result := FPendingParks.Count
      end
   else
      begin
      Result := 0;
      end;
end;

procedure ClearPendingParks;
begin
   if Assigned(FPendingParks) then
      begin
      FPendingParks.Clear;
      end;
end;

procedure SetLastPOTAExchange(const AExchange: string);
begin
   FLastPOTAExchange := AExchange;
end;

function GetLastPOTAExchange: string;
begin
   Result := FLastPOTAExchange;
end;

// ---------------------------------------------------------------------------
// Async startup load thread
// Parses the CSV entirely off the UI thread and hands the result to the
// main thread via PostMessage so FParks is only ever written from one thread.
// ---------------------------------------------------------------------------

type
   TPOTALoadThread = class(TThread)
   private
      FParks:     TStringList;
      FOnParsed:  TPOTAParksParsedEvent;
      procedure ReportParsed(Sender: TObject);
   protected
      procedure Execute; override;
   public
      constructor Create(const aOnParsed: TPOTAParksParsedEvent);
   end;

constructor TPOTALoadThread.Create(const aOnParsed: TPOTAParksParsedEvent);
begin
   inherited Create(True);  // Create suspended
   FOnParsed       := aOnParsed;
   FParks          := nil;
   OnTerminate     := ReportParsed;
   FreeOnTerminate := True;
end;

procedure TPOTALoadThread.Execute;
var
   Lines: TStringList;
   NewParks: TStringList;
   Filename: string;
begin
   Filename := POTAParksFilePath;
   if not FileExists(Filename) then
      begin
      Exit;  // Nothing to load; no notification needed
      end;
   Lines := TStringList.Create;
   NewParks := nil;
   try
      Lines.LoadFromFile(Filename);
      NewParks := ParkListFromLines(Lines);
      (* Held for ReportParsed, which runs on the main thread. *)
      FParks := NewParks;
      NewParks := nil;
   except
      // Silently discard on any file/parse error
   end;
   Lines.Free;
   if Assigned(NewParks) then
      begin
      NewParks.Free;
      end;
end;

(* THE RESULTS COME BACK AS EVENTS, ON THE MAIN THREAD.

  TThread.OnTerminate is raised through Synchronize by the RTL itself
  (rtl/win/tthread.inc:46-50), so a handler assigned here runs on the main
  thread with nothing else needed -- no queue, no posted message, no window
  handle. Each thread stores its result during Execute and the event carries it
  out.

  OWNERSHIP OF THE PARSED LIST passes to the handler, exactly as it did through
  the old lParam -- but it cannot now be lost on the way. A posted message could
  be REFUSED (a full queue, a closed window), and the sender had already let go
  of the list, so the parks vanished and the TStringList leaked. An event either
  has a handler or does not, and the thread can see which. *)
procedure TPOTALoadThread.ReportParsed(Sender: TObject);
begin
   (* CALLED WITH NIL TOO, when there was no file or it could not be read:
     whoever asked is waiting for an answer (RequestPOTAParkList). *)
   if Assigned(FOnParsed) then
      begin
      FOnParsed(Self, FParks);   (* the handler owns it now *)
      end
   else
      begin
      (* NOBODY IS LISTENING, so nothing takes ownership and this frees it.
        The posted-message version could not do this: it had already released
        the list by the time it learned the post was refused. *)
      FParks.Free;
      end;

   FParks := nil;
end;

procedure LoadPOTAParksAsync(const aOnParsed: TPOTAParksParsedEvent);
var
   Thread: TPOTALoadThread;
begin
   Thread := TPOTALoadThread.Create(aOnParsed);
   Thread.Resume;
end;

procedure ApplyLoadedParks(aParks: TStringList);
begin
   if not Assigned(aParks) then
      begin
      Exit;
      end;
   FParks.Free;
   FParks := aParks;
   NotifyPOTAListObservers;
end;

// ---------------------------------------------------------------------------
// Async download thread
// ---------------------------------------------------------------------------

type
   TPOTADownloadThread = class(TThread)
   private
      FTargetFile: string;
      FSucceeded: boolean;
      FOnDone:    TPOTADownloadDoneEvent;
      procedure ReportDone(Sender: TObject);
   protected
      procedure Execute; override;
   public
      constructor Create(const ATargetFile: string;
                         const aOnDone: TPOTADownloadDoneEvent);
   end;

constructor TPOTADownloadThread.Create(const ATargetFile: string;
   const aOnDone: TPOTADownloadDoneEvent);
begin
   inherited Create(True);  // Create suspended
   FTargetFile := ATargetFile;
   FOnDone         := aOnDone;
   OnTerminate     := ReportDone;
   FreeOnTerminate := True;
end;

procedure TPOTADownloadThread.Execute;
var
   Success: Boolean;
begin
   // FOLDED ONTO uHTTPDownload (2026-08-16). This was a third hand-rolled copy
   // of the same Indy fetch, and it had a defect the other copies did not:
   //
   //   * it opened the LIVE target with fmCreate, so the file was TRUNCATED the
   //     moment the transfer began -- and the except arm then DELETED it. A
   //     network blip part-way through "Download POTA Parks" therefore destroyed
   //     a perfectly good parks database that the operator already had. The
   //     shared helper writes <target>.tmp and renames, so a failure leaves the
   //     previous file untouched.
   //   * it had no timeouts, so a black-holed connection leaked this thread for
   //     the life of the process.
   //   * it swallowed the exception with no logging at all, making "download
   //     failed" permanently unexplainable.
   //
   // The POTA URL stays in this unit -- the unit that owns the file owns its
   // address.
   Success := DownloadFileToPath(POTA_PARKS_URL, FTargetFile);

   // aData = 1 (ok), 0 (failed).
   // Main thread calls LoadPOTAParks and shows result via QuickDisplay.
   FSucceeded := Success;
end;

procedure TPOTADownloadThread.ReportDone(Sender: TObject);
begin
   if Assigned(FOnDone) then
      begin
      FOnDone(Self, FSucceeded);
      end;
end;

procedure DownloadPOTAParksAsync(const ATargetFile: string;
                                 const aOnDone: TPOTADownloadDoneEvent);
var
   Thread: TPOTADownloadThread;
begin
   Thread := TPOTADownloadThread.Create(ATargetFile, aOnDone);
   Thread.Resume;
end;

// ---------------------------------------------------------------------------
// The list, for a window that wants it
// ---------------------------------------------------------------------------

type
   (* WHAT THE THREADS REPORT TO, for the life of the program -- never the
      window that asked, which may be closed by then. *)
   TPOTAListRelay = class
   public
      procedure Parsed(Sender: TObject; aParks: TStringList);
      procedure Downloaded(Sender: TObject; aSucceeded: boolean);
   end;

var
   FRelay: TPOTAListRelay = nil;

procedure TPOTAListRelay.Parsed(Sender: TObject; aParks: TStringList);
begin
   FLoading := False;
   if Assigned(aParks) then
      begin
      ApplyLoadedParks(aParks);   (* takes the list and tells the observers *)
      end
   else
      begin
      NotifyPOTAListObservers;
      end;
end;

procedure TPOTAListRelay.Downloaded(Sender: TObject; aSucceeded: boolean);
begin
   FDownloading := False;
   FDownloadFailed := not aSucceeded;
   if aSucceeded then
      begin
      FLoading := True;
      LoadPOTAParksAsync(Parsed);
      end;
   NotifyPOTAListObservers;
end;

function POTAListState: TPOTAListState;
begin
   if POTAParksLoaded then
      begin
      Result := plsLoaded;
      end
   else if FDownloading then
      begin
      Result := plsDownloading;
      end
   else if FLoading then
      begin
      Result := plsLoading;
      end
   else if FDownloadFailed then
      begin
      Result := plsDownloadFailed;
      end
   else
      begin
      Result := plsNone;
      end;
end;

procedure RequestPOTAParkList;
begin
   if POTAParksLoaded or FLoading or FDownloading or
      (not FileExists(POTAParksFilePath)) then
      begin
      Exit;
      end;
   FLoading := True;
   LoadPOTAParksAsync(FRelay.Parsed);
end;

procedure RequestPOTAParkDownload;
begin
   if FLoading or FDownloading then
      begin
      Exit;
      end;
   FDownloading := True;
   FDownloadFailed := False;
   DownloadPOTAParksAsync(POTAParksDownloadTarget, FRelay.Downloaded);
   NotifyPOTAListObservers;
end;

// ---------------------------------------------------------------------------

initialization
   FParks        := nil;
   FPendingParks := nil;
   FRelay        := TPOTAListRelay.Create;

finalization
   FObservers := nil;
   FreeAndNil(FRelay);
   FParks.Free;
   FParks := nil;
   FPendingParks.Free;
   FPendingParks := nil;

end.
