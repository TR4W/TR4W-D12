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
unit uStations;
{$I tr4w.inc}
{$IMPORTEDDATA OFF}
interface

uses
  Classes,
  SysUtils,
  TF,
  VC,
  Tree,
(* Windows and Messages: named, and used nowhere in this unit (2026-09-08). *)
  uCallsigns,
  LogDupe,
  LogWind,
  uTR4WStrings,
  utils_text;

procedure FillStationsColumn;
function AddCallsignToStationColumn(Call: CallString): integer;
(* A QSO with Call is in the log: its row is there, up to date, selected and
  in view. Callable from any thread. *)
procedure UpdateStationStatus(Call: CallString);
function FindStationInCallsignColumn(Call: CallString): integer;
procedure UpdateAllStationsList;
procedure UpdateCallsignAfterEditing(Before, After: CallString);
procedure SetStationsCallsignMask;
procedure EnumSTATIONSTXT(var FileString: ShortString);
procedure BuildStationsColumns;
procedure ClearStationsColumn;
procedure StationsWindowShown;

var
//  StationsListView                      : HWND;
  StationsListFileInUse                 : boolean;
  StationsStartBand                     : BandType;

implementation

uses
   uWindowTable,   { tr4w_WindowsArray, tWindowsExist -- moved out of VC/TF }
  MainUnit,
  Forms,           { Application.QueueAsyncCall -- the marshalling below }
  SyncObjs,
  uCrashLog,       { OnMainThread }
  uSettingsModel,  { Settings.Qso.ByMode, Settings.Stations.CallsignsMask }
  uStationsForm;   { the view -- see the model note below }

{ ---------------------------------------------------------------------------
  THE ROWS ARE A MODEL NOW, NOT THE CONTROL.

  The Win32 version kept the row set INSIDE the list view and had no choice
  about it: the control was created with LVS_SORTASCENDING, so IT decided the
  order, insertion index did not equal row index, and the only identity a row
  had was the text in column 0.  Two routines paid for that -- one found a
  station with LVM_FINDITEM, the other walked every row calling
  ListView_GetItemText just to learn which callsign it was looking at.

  StationRows is that set, sorted, and the list view is a projection of it: row
  i shows StationRows[i].  The view holds nothing: it is told the count
  (StationsShowRows) and asks StationCell for each row it paints, so a worked
  band is read from CallsignsList at that moment and is stored nowhere else.

  Sorted, CaseSensitive False IS LVS_SORTASCENDING's rule -- the control sorted
  with lstrcmpi -- and callsigns are upper-cased on the way in besides.
  Duplicates are ACCEPTED rather than ignored, because the control accepted them
  and this change is not the place to decide they are wrong.
  --------------------------------------------------------------------------- }
var
  StationRows: TStringList = nil;

function Rows: TStringList;
begin
  if StationRows = nil then
     begin
     StationRows := TStringList.Create;
     StationRows.CaseSensitive := False;
     StationRows.Duplicates := dupAccept;
     StationRows.Sorted := True;
     end;
  Result := StationRows;
end;

{ StationsDlgProc IS GONE, and with it the last Win32 in this unit.

  Its four arms, and where each went:

    WM_SIZE            -> tListBoxClientAlign, stretching the list over the
                          client area.  The .lfm says Align = alClient.
    WM_WINDOWPOSCHANGING, WM_EXITSIZEMOVE
                       -> DefTR4WProc.  Neither converted form wires an
                          equivalent (the band map and the function keys window
                          do not either), so the FrmSetFocus-after-resize
                          nicety is not reproduced.  Stated rather than
                          silently dropped.
    WM_NOTIFY          -> FrmSetFocus on NM_RELEASEDCAPTURE, same nicety.
    WM_INITDIALOG      -> StationsWindowShown, reached through the form's
                          OnShow.  See the seam in uStationsForm. }

{ The header, rebuilt from scratch each time the window opens.

  SIX BAND COLUMNS, and the six are not fixed: Band160..Band10 is the whole
  contest-HF set in BandType order (160, 80, 40, 20, 15, 10 -- 30/17/12 sit
  AFTER Band10 in the enum), and UpdateAllStationsList re-captions all six from
  StationsStartBand, which becomes Band6 on a VHF band.  So the header follows
  the operator to VHF and the widths do not have to change with it. }
procedure BuildStationsColumns;
var
  TempBand: BandType;
begin
  StationsClearColumns;
  StationsAddColumn(string(RC_CALLSIGN), 75, False);
  for TempBand := Band160 to Band10 do
     begin
     StationsAddColumn(string(BandStringsArrayWithOutSpaces[TempBand]), 36, True);
     end;
end;

procedure FillStationsColumn;
var
  Index                                 : integer;
begin
  StationsListFileInUse := False;
  if EnumerateLinesInFile('STATIONS.TXT', EnumSTATIONSTXT, True) then
     begin
     // The file supplied the list, so nothing else adds to it -- set AFTER the
     // enumeration, not per line.  See EnumSTATIONSTXT.
     StationsListFileInUse := True;
     end
  else
{
  if OpenFileForRead(FileRead, TR4W_LOG_PATH_NAME + 'STATIONS.TXT') then
  begin
    StationsListFileInUse := False;
    while not Eof(FileRead) do
    begin
      ReadLn(FileRead, Call);
      if Call <> '' then
        if Call[1] <> ';' then
          AddCallsignToStationColumn(Call);
    end;
    Close(FileRead);
    StationsListFileInUse := True;
  end
  else
}
     begin
     for Index := 0 to CallsignsList.Count - 1 do
       if CallsignsList.GetQSOs(Index) > 0 then
          begin
          AddCallsignToStationColumn(CallsignsList.Get(Index));
          end;
     StationsListFileInUse := False;
     end;
  UpdateAllStationsList;
end;

{ Empty the rows.  MainUnit reloads the log and then refills this window. }
procedure ClearStationsColumn;
begin
  Rows.Clear;
  StationsShowRows(0);
end;

{ Returns the row this callsign now occupies, or -1 IF IT WAS NOT ADDED. The
  model only: the caller shows the rows when it has added them all. }
function AddCallsignToStationColumn(Call: CallString): integer;
var
  s: string;
  mask: string;
begin
  Result := -1;
  if StationsListFileInUse then Exit;

  (* READ ONCE, into a native string: the mask is a property now, and
    UpperCase(string(Call)) below is the same shape.  Pos on two native
    strings, so nothing narrows. *)
  mask := Settings.Stations.CallsignsMask;
  if mask <> '' then
     begin
     if pos(mask, string(Call)) = 0 then
        begin
        Exit;
        end;
     end;

  s := UpperCase(string(Call));
  Result := Rows.Add(s);         // sorted -- this IS the row position
end;

{ A CELL, asked for by the list for each row it paints.  '+' is a band the
  station has been worked on, in this mode where the contest counts QSOs by
  mode. }
function StationCell(aRow, aColumn: integer): string;
var
  Index                                 : integer;
  da                                    : TDupesArray;
  mode                                  : ModeType;
begin
  Result := '';
  if (aRow < 0) or (aRow >= Rows.Count) then
     begin
     Exit;
     end;
  if aColumn = 0 then
     begin
     Result := Rows[aRow];
     Exit;
     end;

  if not CallsignsList.FindCallsign(Rows[aRow], Index) then
     begin
     Exit;
     end;
  if not CallsignsList.GetDupesArray(Index, da) then
     begin
     Exit;
     end;
  mode := Both;
  if Settings.Qso.ByMode then
     begin
     mode := ActiveMode;
     end;
  if (da[mode] and (1 shl (Ord(StationsStartBand) + aColumn - 1))) <> 0 then
     begin
     Result := '+';
     end;
end;

{ UpdateStationStatus IS CALLED FROM A SOCKET THREAD, AND IT CHANGES A TListView.

  LogContact does display work as well as logging -- UpdateStationStatus,
  ShowDomesticMultiplierStatus, DisplayHour, DisplayNamePercentage -- and
  uWSJTX calls LogContact directly from its UDP listener. Measured 2026-08-30:
  thread 30356, one worked QSO.

  THE MAIN-WINDOW GUARD DOES NOT COVER THIS ONE, and that is the point worth
  recording. uMainForm's element accessors defer, so everything reaching the
  main window off-thread was made safe by a funnel. THIS window has its own
  accessors, with no thread check at all -- ListUsable tests nil and
  HandleAllocated and nothing else. So the off-thread report, which only
  instruments SetMainWindowText and
  the main-window accessors, could never have named it: the converted tool
  windows each have their own way in.

  A TListView change from a socket thread is worse than a caption write: it is
  the class of race that corrupts rather than the class that flickers. So the
  whole routine is marshalled. }
procedure QueueStationStatus(const aCall: CallString); forward;

procedure UpdateStationStatus(Call: CallString);
var
  ItemIndex                             : integer;
begin
  if tr4w_WindowsArray[tw_STATIONS_INDEX].WndForm = nil then
     begin
     Exit;
     end;

  if not OnMainThread then
     begin
     QueueStationStatus(Call);
     Exit;
     end;

  ItemIndex := FindStationInCallsignColumn(Call);
  if ItemIndex < 0 then
     begin
     ItemIndex := AddCallsignToStationColumn(Call);
     end;
  // AddCallsignToStationColumn declines a callsign the mask excludes, and any
  // callsign when STATIONS.TXT supplied the list.
  if ItemIndex < 0 then
     begin
     Exit;
     end;

  StationsShowRows(Rows.Count);
  StationsSelectAndShow(ItemIndex);
end;

{ LVM_FINDITEM was a linear scan of the control's own text.  A sorted list finds
  it by bisection and, more to the point, answers from the model -- so the answer
  is a row number the caller can hand straight back to any other routine here. }
function FindStationInCallsignColumn(Call: CallString): integer;
begin
  if not Rows.Find(UpperCase(string(Call)), Result) then
     begin
     Result := -1;
     end;
end;

procedure UpdateAllStationsList;
var
  Index                                 : integer;
begin
  if tr4w_WindowsArray[tw_STATIONS_INDEX].WndForm = nil then Exit;
  if ActiveBand in [Band6..BandLight] then StationsStartBand := Band6 else StationsStartBand := Band160;
  for Index := 0 to 5 do
     begin
     StationsSetColumnCaption(Index + 1,
       string(BandStringsArrayWithOutSpaces[BandType(Index + Ord(StationsStartBand))]));
     end;

  StationsShowRows(Rows.Count);

  StationsSetCaption(SysUtils.Format(AnsiString(LclText(TC_STATIONSINMODE)),
                                     [ModeStringArray[ActiveMode]]));
end;

procedure UpdateCallsignAfterEditing(Before, After: CallString);
var
  Index                                 : integer;
begin
  if tr4w_WindowsArray[tw_STATIONS_INDEX].WndForm = nil then Exit;
  if Before = After then Exit;
  Index := FindStationInCallsignColumn(Before);
  if Index = -1 then Exit;

  Rows.Delete(Index);
  AddCallsignToStationColumn(After);
  StationsShowRows(Rows.Count);
end;

procedure SetStationsCallsignMask;
begin
  if tr4w_WindowsArray[tw_STATIONS_INDEX].WndForm = nil then Exit;
  ClearStationsColumn;
  FillStationsColumn;
end;

{ ONE LINE OF STATIONS.TXT USED TO LOAD, AND ONLY ONE.

  This callback added a callsign and then set StationsListFileInUse := True --
  but AddCallsignToStationColumn opens with `if StationsListFileInUse then
  Exit`, so every line after the first was dropped in silence.  The flag means
  "this list came from the file, so do not add worked callsigns to it
  dynamically" (see UpdateStationStatus, which reads it exactly that way), and
  that is a fact about the WHOLE enumeration, not about a line.  It is set by
  FillStationsColumn when the enumeration finishes.

  Found while moving the rows out of the control, 2026-08-24.  Not reproducible
  here -- no STATIONS.TXT exists in target\ -- which is consistent with the
  feature being rarely used rather than with it working. }
procedure EnumSTATIONSTXT(var FileString: ShortString);
begin
  if FileString[1] <> ';' then
     begin
     AddCallsignToStationColumn(FileString);
     end;
end;

{ Everything the dialog's WM_INITDIALOG did, minus the two lines that were about
  being a dialog: the window handle is recorded by OpenTR4WWindow, and the list
  view is in the .lfm.  Reached through the form's OnShow -- see the seam there. }
procedure StationsWindowShown;
begin
  BuildStationsColumns;
  ClearStationsColumn;
  FillStationsColumn;
end;

{ ------------------------------------------------------------ marshalling --
  A FIFO, not a single pending slot. Two QSOs logged in quick succession are two
  different callsigns, and the LAST one is not the only one that matters here --
  each has its own row to paint. That is the opposite of the station-display
  case in uWSJTX, where newest-wins is right because there is one "who are you
  working" and a newer answer supersedes the older. }
type
  TStationStatusWork = class(TObject)
  public
    procedure Drain(Data: PtrInt);
  end;

var
  GStatusQueue: array of CallString;
  GStatusLock: TCriticalSection = nil;
  GStatusWork: TStationStatusWork = nil;

procedure TStationStatusWork.Drain(Data: PtrInt);
var
  item: CallString;
  n: integer;
begin
  while True do
     begin
     GStatusLock.Acquire;
     try
       n := Length(GStatusQueue);
       if n = 0 then
          begin
          Exit;
          end;
       item := GStatusQueue[0];
       Delete(GStatusQueue, 0, 1);
     finally
       GStatusLock.Release;
     end;

     // On the main thread now, so this takes the normal path.
     UpdateStationStatus(item);
     end;
end;

procedure QueueStationStatus(const aCall: CallString);
var
  n: integer;
begin
  if GStatusWork = nil then
     begin
     GStatusWork := TStationStatusWork.Create;
     end;

  GStatusLock.Acquire;
  try
    n := Length(GStatusQueue);
    SetLength(GStatusQueue, n + 1);
    GStatusQueue[n] := aCall;
  finally
    GStatusLock.Release;
  end;

  // Queue first, THEN schedule -- a drain already running picks up what we just
  // added; the reverse order can leave an entry with no drain pending.
  // QueueAsyncCall RAISES on a shut-down queue rather than returning False.
  if (Application = nil) or Application.Terminated then
     begin
     Exit;
     end;
  Application.QueueAsyncCall(GStatusWork.Drain, 0);
end;

initialization
  GStatusLock := TCriticalSection.Create;
  StationsOnShow := @StationsWindowShown;
  StationsOnCell := @StationCell;

finalization
  GStatusWork.Free;
  GStatusWork := nil;
  GStatusLock.Free;
  GStatusLock := nil;
  StationRows.Free;
  StationRows := nil;

end.

