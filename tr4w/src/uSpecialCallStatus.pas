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

(* IS THIS SPOT A SPECIAL CALL -- the program's half of the feature.

  The list and its matching are the leaf uSpecialCalls; the drawing is the two
  windows'. This unit joins them to the running program: the operator's list
  in Settings.BandMap.SpecialCalls, the BAND MAP SPECIAL CALL BONUS STATIONS
  switch with the contest's own bonus stations, and the one door that adds or
  removes a call from a window (a right-click) and keeps it.

  A SPOT IS SPECIAL when its base call is in the list, or -- with the bonus
  switch on -- when the contest declares it a bonus station that would still
  pay for a contact on that spot's band and mode. NOTHING IS STORED ON THE
  SPOT: the list can be edited and the log changes (a bonus station gets
  worked), so a flag set when the spot arrived would go stale, and
  TSpotRecord's size is the band map file's and the multi-op wire's.

  THE LIST IS PARSED ONCE AND RE-PARSED WHEN ITS STORED TEXT CHANGES, which is
  one string compare per question. The bonus answer walks the log, so it is
  cached by call, band and mode and dropped when the log or the contest
  changes (SpecialCallsLogChanged, from the multiplier re-ask). MAIN THREAD
  ONLY: neither the radio poll nor the cluster reader asks. *)
unit uSpecialCallStatus;

{$I tr4w.inc}

interface

uses
   Classes, Types, Graphics, Controls, Generics.Collections, VC, uSpecialCalls;

(* THE ONE PAINT OF A SPECIAL CALL, for both windows: the call's field filled
  with the operator's special colour, the text black or white by the fill's
  luminance (so it reads over any palette colour on a light or a dark theme),
  and a small star after it, drawn as a polygon (no glyph, so no font needs it).
  aField is the box to fill -- the band map's call field, or one of
  SpecialCallWidth in the console -- and aTextX where the call starts, so a
  special call lines up with the others. A call too long for the star keeps its
  letters and has no star; the colour still marks it. The text is drawn with
  the canvas font as it stands. *)
procedure PaintSpecialCall(aCanvas: TCanvas; const aField: TRect;
                           aTextX: integer; const aCall: string);

(* The width of aCall and its star, for a row of aHeight. *)
function SpecialCallWidth(aCanvas: TCanvas; aHeight: integer;
                          const aCall: string): integer;

(* The width the star adds to a call field, for a row of aHeight. *)
function SpecialStarWidth(aHeight: integer): integer;

(* The star alone, in aColor, centred in the box of SpecialStarWidth at aX: a
  SELECTED band map cell keeps its selection colours and shows only this. *)
procedure PaintSpecialStar(aCanvas: TCanvas; aX, aTop, aHeight: integer;
                           aColor: TColor);

(* The operator's list, current with Settings.BandMap.SpecialCalls. *)
function SpecialCallList: TSpecialCallList;

(* WHAT BOTH RIGHT-CLICK MENUS SAY ABOUT A SPECIAL CALL, ready to be a menu
  caption: "Special call: N4AF (a friend)", or without the brackets when there
  is no note. A '&' in the note is doubled: it is not an accelerator. *)
function SpecialCallMenuInfo(const aCall: string): string;

(* THE NOTE AS A TOOLTIP (NY4I, 2026-12-21). Both windows call this as the
  mouse moves, with the special call under it or '' for none. aControl carries
  the note while there is one and no tooltip otherwise; it does nothing while
  the answer stays the same, so a mouse move costs a lookup. *)
procedure ShowSpecialCallNote(aControl: TControl; const aCall: string);

(* Is aCall special on aBand and aMode: listed, or (switch on) a bonus station
  that still gives one. A CQ or NEW marker is never special. *)
function CallIsSpecial(const aCall: string; aBand: BandType;
                       aMode: ModeType): boolean;

(* The same for a spot, over its own call, band and mode. *)
function SpotIsSpecial(const aSpot: TSpotRecord): boolean;

(* THE LOG OR THE CONTEST CHANGED: forget the bonus answers. *)
procedure SpecialCallsLogChanged;

(* THE QUICK ADD/REMOVE a right-click does: aCall's base call is removed when
  listed, else added (no note). The list is stored in Settings and the
  settings file saved. aNowSpecial is the state afterwards. The answer is the
  entry problem (scpNone when it took); a file that could not be written is
  aSaved False -- the change still holds for this session. *)
function ToggleSpecialCall(const aCall: string; out aNowSpecial: boolean;
                           out aSaved: boolean): TSpecialCallProblem;

(* THE PREFERENCES EDITOR'S ADD: aText ("CALL" or "CALL note") is put in the
  list, or gives a listed call its new note, and the file is saved. A refused
  entry changes nothing and the answer says why. aCall is the base call kept.
  aSaved False when the file could not be written. *)
function PutSpecialCall(const aText: string; out aCall: string;
                        out aSaved: boolean): TSpecialCallProblem;

(* ITS REMOVE: exactly this one call leaves the list. False when it was not
  listed. *)
function RemoveSpecialCall(const aCall: string; out aSaved: boolean): boolean;

(* WHO WANTS TO HEAR THAT THE LIST CHANGED: raised once by each of the three
  doors above that changed it, after the file was written or refused. A window
  that shows the list adds itself and takes itself off in its destructor.
  Called on the main thread, like the rest of this unit; Sender is nil. *)
procedure AddSpecialCallsObserver(const aObserver: TNotifyEvent);
procedure RemoveSpecialCallsObserver(const aObserver: TNotifyEvent);
(* How many are listening, so a test can say that a freed window is not. *)
function  SpecialCallsObserverCount: integer;

(* The words for a refusal, in the operator's language. aEntry is the text
  that was refused. *)
function SpecialCallProblemText(aProblem: TSpecialCallProblem;
                                const aEntry: string): string;

implementation

uses
   SysUtils,
   LazMethodList,        (* TMethodList -- the list's observers *)
   uSettingsModel,
   uAppStrings,
   uDXSpotParse,         (* SpotCallIsCQMarker, SpotCallIsNewMarker *)
   uTR4WConfigFile,      (* SaveSettings, TR4WConfigFileName *)
   uScoreTotals,         (* BonusStationStillGivesInLog *)
   PostUnit,             (* Contest -- the open contest *)
   Forms,                (* Application.CancelHint *)
   utils_text,           (* LclText *)
   uSpots,              (* BandMapRoleColor, bmcSpecialCall *)
   MainUnit;             (* logger *)

function SpecialStarWidth(aHeight: integer): integer;
begin
   Result := aHeight - 2;
   if Result < 8 then
      begin
      Result := 8;
      end;
end;

procedure PaintSpecialStar(aCanvas: TCanvas; aX, aTop, aHeight: integer;
                           aColor: TColor);
var
   w: integer;
   pts: TStarPoints;
begin
   w := SpecialStarWidth(aHeight);
   pts := StarPoints(aX + w div 2, aTop + aHeight div 2, (w - 2) div 2);
   aCanvas.Pen.Color := aColor;
   aCanvas.Brush.Color := aColor;
   aCanvas.Brush.Style := bsSolid;
   aCanvas.Polygon(pts);
end;

function SpecialCallWidth(aCanvas: TCanvas; aHeight: integer;
                          const aCall: string): integer;
begin
   Result := aCanvas.TextWidth(LclText(aCall)) + 2 + SpecialStarWidth(aHeight);
end;

procedure PaintSpecialCall(aCanvas: TCanvas; const aField: TRect;
                           aTextX: integer; const aCall: string);
var
   fill, ink: TColor;
   height: integer;
   shown: RawByteString;
begin
   height := aField.Bottom - aField.Top;
   fill := ColorToRGB(tr4wColorsArray[BandMapRoleColor(bmcSpecialCall)]);
   if FillWantsWhiteText(fill) then
      begin
      ink := clWhite;
      end
   else
      begin
      ink := clBlack;
      end;
   shown := LclText(aCall);   (* the LCL canvas takes UTF-8 *)
   aCanvas.Brush.Color := fill;
   aCanvas.Brush.Style := bsSolid;
   aCanvas.FillRect(aField);
   aCanvas.Font.Color := ink;
   aCanvas.Brush.Style := bsClear;
   aCanvas.TextOut(aTextX, aField.Top + ((height - aCanvas.TextHeight(shown)) div 2), shown);
   if aTextX + SpecialCallWidth(aCanvas, height, aCall) <= aField.Right then
      begin
      PaintSpecialStar(aCanvas, aTextX + aCanvas.TextWidth(shown) + 2,
                       aField.Top, height, ink);
      end;
end;

function SpecialCallMenuInfo(const aCall: string): string;
var
   note: string;
begin
   Result := SpecialCallBase(aCall);
   note := SpecialCallList.NoteOf(aCall);
   if note <> '' then
      begin
      Result := Result + ' (' + note + ')';
      end;
   Result := UnicodeStringReplace(UnicodeFormat(SSpecialCallMenuInfo, [Result]),
                                  '&', '&&', [rfReplaceAll]);
end;

procedure ShowSpecialCallNote(aControl: TControl; const aCall: string);
var
   shown: TCaption;
begin
   shown := '';
   if aCall <> '' then
      begin
      (* The LCL cuts a hint at '|' (short and long hint). *)
      shown := LclText(UnicodeStringReplace(SpecialCallList.NoteOf(aCall), '|', '/',
                                            [rfReplaceAll]));
      end;
   if (aControl.Hint = shown) and (aControl.ShowHint = (shown <> '')) then
      begin
      Exit;
      end;
   (* The tooltip on screen belongs to the call the mouse has left. *)
   Application.CancelHint;
   aControl.Hint     := shown;
   aControl.ShowHint := shown <> '';
end;

var
   GList: TSpecialCallList = nil;
   (* The stored text GList was parsed from. *)
   GBuiltFrom: string = '';
   GBuilt: boolean = False;
   (* Bonus answers by "call|band|mode". *)
   GBonus: TDictionary<string, boolean> = nil;
   GObservers: TMethodList = nil;

procedure AddSpecialCallsObserver(const aObserver: TNotifyEvent);
begin
   if GObservers = nil then
      begin
      GObservers := TMethodList.Create;
      end;
   GObservers.Add(TMethod(aObserver));
end;

procedure RemoveSpecialCallsObserver(const aObserver: TNotifyEvent);
begin
   (* nil at shutdown, when a window outlives this unit's finalization. *)
   if GObservers <> nil then
      begin
      GObservers.Remove(TMethod(aObserver));
      end;
end;

function SpecialCallsObserverCount: integer;
begin
   Result := 0;
   if GObservers <> nil then
      begin
      Result := GObservers.Count;
      end;
end;

function SpecialCallList: TSpecialCallList;
var
   stored: string;
   rejected: TStringList;
   why: TList<TSpecialCallProblem>;
   i: integer;
begin
   if GList = nil then
      begin
      GList := TSpecialCallList.Create;
      end;
   stored := Settings.BandMap.SpecialCalls.Text;
   if (not GBuilt) or (stored <> GBuiltFrom) then
      begin
      rejected := TStringList.Create;
      why := TList<TSpecialCallProblem>.Create;
      try
         GList.LoadFrom(Settings.BandMap.SpecialCalls, rejected, why);
         (* A HAND-EDITED FILE MAY HOLD A BAD LINE: it is never matched, and the
           log says so, once per change of the stored text. *)
         for i := 0 to rejected.Count - 1 do
            begin
            logger.Warn('[SpecialCalls] Not used: "%s" -- %s (BAND MAP SpecialCalls in tr4w.json)',
               [rejected[i], SpecialCallProblemEnglish(why[i])]);
            end;
      finally
         why.Free;
         rejected.Free;
      end;
      GBuiltFrom := stored;
      GBuilt := True;
      end;
   Result := GList;
end;

function CallIsSpecial(const aCall: string; aBand: BandType;
                       aMode: ModeType): boolean;
var
   key: string;
begin
   Result := False;
   if aCall = '' then
      begin
      Exit;
      end;
   if SpecialCallList.Contains(aCall) then
      begin
      Result := True;
      Exit;
      end;
   if not Settings.BandMap.SpecialCallBonusStations then
      begin
      Exit;
      end;
   if GBonus = nil then
      begin
      GBonus := TDictionary<string, boolean>.Create;
      end;
   (* The call AS GIVEN, not its base: the contest decides what matches its
     bonus station (BonusCallMatches is virtual and W0MA/P need not be W0MA). *)
   key := UpperCase(aCall) + '|' + IntToStr(Ord(aBand)) + '|' +
          IntToStr(Ord(aMode));
   if not GBonus.TryGetValue(key, Result) then
      begin
      Result := BonusStationStillGivesInLog(Contest, aCall, aBand, aMode);
      GBonus.Add(key, Result);
      end;
end;

function SpotIsSpecial(const aSpot: TSpotRecord): boolean;
begin
   Result := False;
   if aSpot.FCQ or SpotCallIsCQMarker(aSpot.FCall) or
      SpotCallIsNewMarker(aSpot.FCall) then
      begin
      Exit;
      end;
   Result := CallIsSpecial(string(aSpot.FCall), aSpot.FBand, aSpot.FMode);
end;

procedure SpecialCallsLogChanged;
begin
   if GBonus <> nil then
      begin
      GBonus.Clear;
      end;
end;

(* The list as it stands, into the stored lines, then the file; then whoever
  shows it is told, the file written or not -- the change holds either way. *)
function KeepList(aList: TSpecialCallList): boolean;
begin
   aList.SaveTo(Settings.BandMap.SpecialCalls);
   GBuiltFrom := Settings.BandMap.SpecialCalls.Text;
   GBuilt := True;
   Result := SaveSettings(TR4WConfigFileName, Settings);
   if GObservers <> nil then
      begin
      GObservers.CallNotifyEvents(nil);
      end;
end;

function ToggleSpecialCall(const aCall: string; out aNowSpecial: boolean;
                           out aSaved: boolean): TSpecialCallProblem;
var
   list: TSpecialCallList;
   added: string;
begin
   list := SpecialCallList;
   aSaved := True;
   Result := scpNone;
   if list.Contains(aCall) then
      begin
      list.Remove(aCall);
      aNowSpecial := False;
      logger.Info('[SpecialCalls] removed %s', [SpecialCallBase(aCall)]);
      end
   else
      begin
      if not list.Add(aCall, added, Result) then
         begin
         aNowSpecial := False;
         Exit;
         end;
      aNowSpecial := True;
      logger.Info('[SpecialCalls] added %s', [added]);
      end;
   aSaved := KeepList(list);
end;

function PutSpecialCall(const aText: string; out aCall: string;
                        out aSaved: boolean): TSpecialCallProblem;
var
   list: TSpecialCallList;
begin
   aSaved := True;
   list := SpecialCallList;
   if list.Put(aText, aCall, Result) then
      begin
      logger.Info('[SpecialCalls] kept %s', [aCall]);
      aSaved := KeepList(list);
      end;
end;

function RemoveSpecialCall(const aCall: string; out aSaved: boolean): boolean;
var
   list: TSpecialCallList;
begin
   aSaved := True;
   list := SpecialCallList;
   Result := list.Remove(aCall);
   if Result then
      begin
      logger.Info('[SpecialCalls] removed %s', [SpecialCallBase(aCall)]);
      aSaved := KeepList(list);
      end;
end;

function SpecialCallProblemText(aProblem: TSpecialCallProblem;
                                const aEntry: string): string;
begin
   case aProblem of
      scpEmpty:
         begin
         Result := SSpecialCallEmpty;
         end;
      scpNotACall:
         begin
         Result := Format(SSpecialCallNotACall, [aEntry]);
         end;
      scpNoteTooLong:
         begin
         Result := Format(SSpecialCallNoteTooLong,
                          [aEntry, SPECIAL_CALL_NOTE_MAX]);
         end;
      scpDuplicate:
         begin
         Result := Format(SSpecialCallDuplicate, [aEntry]);
         end;
   else
      begin
      Result := '';
      end;
   end;
end;

finalization
   FreeAndNil(GObservers);
   FreeAndNil(GBonus);
   FreeAndNil(GList);

end.
