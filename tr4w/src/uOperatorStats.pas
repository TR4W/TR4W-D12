unit uOperatorStats;
{$I tr4w.inc}

(* CONTACTS PER OPERATOR, KEPT AS THE LOG GROWS (issue 184): the whole log and the last
  60 minutes. The Statistics window shows it.

  WHAT A CONTACT IS, AND THE ORDER, ARE uOperatorList's, so the first name here is the
  first name of the Cabrillo OPERATORS line. An X-QSO is a contact there, so it counts
  here, although the score leaves it out.

  KEPT WITH THE TOTALS, NOT READ FROM THE LOG: emptied with them (LOGDUPE), filled by the
  loader (MainUnit.LoadinLog), extended by a QSO once it is in the log, ours or another
  station's (LOGSUBS2.LiveQSORelease). An edit, a delete, an import and a rescore all end
  in the loader. Main thread only. *)

interface

uses
   VC,
   uOperatorList;

type
   TOperatorStats = class
   private
      FAll: TOperatorTally;
      (* The contacts of the last hour: when, and by whom. *)
      FRecentTimes: array of TDateTime;
      FRecentNames: array of string;
      procedure DropOldContacts(const aNow: TDateTime);
   public
      constructor Create;
      destructor Destroy; override;
      procedure Clear;
      (* aNow is UTC, as the time of a QSO is. *)
      procedure AddRecord(const aQso: ContestExchange; const aNow: TDateTime);
      (* The whole log. Do not free or keep it. *)
      property All: TOperatorTally read FAll;
      (* Counts the contacts of the last hour into aTally. *)
      procedure CountLastHour(const aNow: TDateTime; const aTally: TOperatorTally);
   end;

(* The open log's. Ask each time; do not keep it. *)
function LogOperatorStats: TOperatorStats;

(* One record of the open log, stored or just logged. *)
procedure CountOperatorOf(const aQso: ContestExchange);

implementation

uses
   SysUtils,
   DateUtils,
   utils_text,
   uLogBinaryFile,   (* QSOTimeToUnixUTC *)
   uSpotAge;         (* UTCNow, HistorySpotIsLive *)

const
   LAST_HOUR_MINUTES = 60;

var
   GLogOperatorStats: TOperatorStats = nil;

(* A time well ahead of the clock is a wrong date, not a contact of this hour; a small
  lead is another station's clock. HistorySpotIsLive draws that line for spots. *)
function InLastHour(const aWhen, aNow: TDateTime): boolean;
begin
   Result := HistorySpotIsLive(aWhen, aNow, LAST_HOUR_MINUTES);
end;

constructor TOperatorStats.Create;
begin
   inherited Create;
   FAll := TOperatorTally.Create;
end;

destructor TOperatorStats.Destroy;
begin
   FreeAndNil(FAll);
   inherited Destroy;
end;

procedure TOperatorStats.Clear;
begin
   FAll.Clear;
   SetLength(FRecentTimes, 0);
   SetLength(FRecentNames, 0);
end;

procedure TOperatorStats.DropOldContacts(const aNow: TDateTime);
var
   i, kept: integer;
begin
   kept := 0;
   for i := 0 to High(FRecentTimes) do
      begin
      if InLastHour(FRecentTimes[i], aNow) then
         begin
         FRecentTimes[kept] := FRecentTimes[i];
         FRecentNames[kept] := FRecentNames[i];
         Inc(kept);
         end;
      end;
   SetLength(FRecentTimes, kept);
   SetLength(FRecentNames, kept);
end;

procedure TOperatorStats.AddRecord(const aQso: ContestExchange; const aNow: TDateTime);
var
   when: TDateTime;
   count: integer;
begin
   if not LogRecordIsContact(aQso) then
      begin
      Exit;
      end;
   FAll.AddRecord(aQso);

   when := UnixToDateTime(QSOTimeToUnixUTC(aQso.tSysTime));
   if not InLastHour(when, aNow) then
      begin
      Exit;
      end;
   (* Here too, or the list would grow all contest long with the window closed. *)
   DropOldContacts(aNow);
   count := Length(FRecentTimes);
   SetLength(FRecentTimes, count + 1);
   SetLength(FRecentNames, count + 1);
   FRecentTimes[count] := when;
   FRecentNames[count] := CharBufferText(aQso.ceOperator);
end;

procedure TOperatorStats.CountLastHour(const aNow: TDateTime; const aTally: TOperatorTally);
var
   i: integer;
begin
   DropOldContacts(aNow);
   aTally.Clear;
   for i := 0 to High(FRecentNames) do
      begin
      aTally.Add(FRecentNames[i]);
      end;
end;

function LogOperatorStats: TOperatorStats;
begin
   if GLogOperatorStats = nil then
      begin
      GLogOperatorStats := TOperatorStats.Create;
      end;
   Result := GLogOperatorStats;
end;

procedure CountOperatorOf(const aQso: ContestExchange);
begin
   LogOperatorStats.AddRecord(aQso, UTCNow);
end;

finalization
   FreeAndNil(GLogOperatorStats);

end.
