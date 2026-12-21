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

(* SPECIAL CALLS -- the operator's own list of stations to pick out in the
  telnet window and on the band map (a friend, a club station), shown with a
  colour of the operator's choosing and a small star.

  A LEAF, SO IT IS UNIT-TESTED. It knows nothing of the settings object, the
  log, the band map or a canvas: the list, how an entry is read, what matches
  it, and the two pieces of arithmetic a window needs to draw one (the
  readable text colour over any fill, and the star). The decisions that need
  the running program -- the setting, the contest's bonus stations -- are
  uSpecialCallStatus.

  MATCHING IS ON THE BASE CALL, NOT ON THE TEXT: an entry for one call
  matches that call with any prefix or suffix (a portable, a visiting call)
  and nothing else. The base call is uCallSignRoutines.LongestCallPart -- the
  longest part around any '/', the first of two equal ones -- the routine
  ENFORCE VALID CALLSIGN already uses, so the program has one answer to "what
  is this station's call". It is NOT RootCall, which answers the part after a
  '/' when it has three characters. A call that merely CONTAINS an entry does
  not match, and there are no wildcards.

  ONE KNOWN LIMIT, pinned in uTestSpecialCalls rather than fixed: when two
  parts of a call are the same length the first wins, so a visiting call like
  VE3/K1A (parts of 3 and 3) is read as VE3. Entries of that shape are rare;
  a longer prefix or suffix never fools it. *)
unit uSpecialCalls;

{$I tr4w.inc}

interface

uses
   Classes, SysUtils, Types, Generics.Collections;

const
   (* The longest note kept with a call. A note is a few words ("club
     president"), shown beside the entry; a long one would only be cut by a
     window. *)
   SPECIAL_CALL_NOTE_MAX = 40;

type
   (* WHY AN ENTRY WAS NOT TAKEN -- every refusal is named, so a window can say
     so. The words are the window's (uAppStrings), never this unit's. *)
   TSpecialCallProblem = (scpNone, scpEmpty, scpNotACall, scpNoteTooLong,
                          scpDuplicate);

   (* THE LIST: base call -> note. Case is folded and blanks are dropped on the
     way in, so every lookup is by the upper-case base call. *)
   TSpecialCallList = class
   private
      FNotes: TDictionary<string, string>;
   public
      constructor Create;
      destructor Destroy; override;
      function Count: integer;
      procedure Clear;
      (* Read aText ("CALL" or "CALL note") and add it. On success aCall is
        the base call kept (a portable or visiting form is reduced to it).
        On a refusal nothing changes, aProblem says why. *)
      function Add(const aText: string; out aCall: string;
                   out aProblem: TSpecialCallProblem): boolean;
      (* THE EDITOR'S ADD: the same, but an entry already listed takes the new
        note instead of being refused, so changing a note is typing it again. *)
      function Put(const aText: string; out aCall: string;
                   out aProblem: TSpecialCallProblem): boolean;
      (* Drop the entry for aCall's base call. False when there was none. *)
      function Remove(const aCall: string): boolean;
      (* Is aSpotCall a listed station? On its base call. '' is never one. *)
      function Contains(const aSpotCall: string): boolean;
      (* The note kept with the entry for aSpotCall's base call, or ''. *)
      function NoteOf(const aSpotCall: string): string;
      (* Replace the whole list from stored lines. A line that is not an
        entry is not kept; when the two rejection lists are given, the line is
        appended to aRejectedLines and its reason to aRejectedWhy, in step.
        A duplicate after the first is rejected the same way. *)
      procedure LoadFrom(aLines: TStrings; aRejectedLines: TStrings;
                         aRejectedWhy: TList<TSpecialCallProblem>);
      (* The entries as stored lines, sorted by call, "CALL" or "CALL note". *)
      procedure SaveTo(aLines: TStrings);
   end;

(* The upper-case base call of a spotted or typed call, '' for ''. The one
  place the program's "base call" is asked for this feature. *)
function SpecialCallBase(const aCall: string): string;

(* READ ONE ENTRY: the first word is the call, the rest of the line is the
  note. aCall is the base call; aNote has its blanks trimmed. scpNone when the
  line is an entry. The call must pass the program's own callsign check
  (IsAGoodCall). *)
function SpecialCallEntryParse(const aText: string; out aCall,
                               aNote: string): TSpecialCallProblem;

(* THE ENTRY AS STORED: "CALL" or "CALL note". *)
function SpecialCallEntryText(const aCall, aNote: string): string;

(* WHY AN ENTRY WAS REFUSED, IN ENGLISH, FOR tr4w.log ONLY (a log line is
  English in every language). What the operator reads is
  uSpecialCallStatus.SpecialCallProblemText, from the catalogues. *)
function SpecialCallProblemEnglish(aProblem: TSpecialCallProblem): string;

(* WHICH TEXT COLOUR IS READABLE OVER A FILL. aRgb is an ordinary $00BBGGRR
  colour (a system colour already resolved through ColorToRGB). The special
  call's colour is whatever the operator picks, so the window fills the call
  field with it and chooses the text by luminance: True means white text, False
  black. That is readable over ANY palette colour, on a light theme and a dark
  one, which a text-only colour cannot be (the call field is black while the
  spot is fresh and the window's colour once it is old). *)
function FillWantsWhiteText(aRgb: longint): boolean;

(* THE STAR, ten points of a five-pointed star about (aCentreX, aCentreY) with
  outer radius aRadius, first point straight up. Drawn with Canvas.Polygon, so
  no glyph that a font might lack and no non-ASCII character in the source. *)
type
   TStarPoints = array[0..9] of TPoint;

function StarPoints(aCentreX, aCentreY, aRadius: integer): TStarPoints;

implementation

uses
   Math,
   uCallSignRoutines;   (* LongestCallPart, IsAGoodCall *)

function SpecialCallBase(const aCall: string): string;
begin
   Result := LongestCallPart(aCall);
end;

function HasDigit(const aText: string): boolean;
var
   i: integer;
begin
   Result := False;
   for i := 1 to Length(aText) do
      begin
      if (aText[i] >= '0') and (aText[i] <= '9') then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

function SpecialCallEntryParse(const aText: string; out aCall,
                               aNote: string): TSpecialCallProblem;
var
   work: string;
   split: integer;
   firstWord: string;
begin
   aCall := '';
   aNote := '';
   work := Trim(aText);
   if work = '' then
      begin
      Result := scpEmpty;
      Exit;
      end;

   split := 1;
   while (split <= Length(work)) and (work[split] > ' ') do
      begin
      Inc(split);
      end;
   firstWord := Copy(work, 1, split - 1);
   aNote := Trim(Copy(work, split, Length(work)));

   aCall := SpecialCallBase(firstWord);
   (* IsAGoodCall alone accepts any word of three letters ("HELLO"), which is
     no callsign: every real call has a digit, so one is required too. *)
   if (aCall = '') or (not IsAGoodCall(aCall)) or (not HasDigit(aCall)) then
      begin
      aCall := '';
      aNote := '';
      Result := scpNotACall;
      Exit;
      end;
   if Length(aNote) > SPECIAL_CALL_NOTE_MAX then
      begin
      aCall := '';
      aNote := '';
      Result := scpNoteTooLong;
      Exit;
      end;
   Result := scpNone;
end;

function SpecialCallEntryText(const aCall, aNote: string): string;
begin
   Result := aCall;
   if aNote <> '' then
      begin
      Result := Result + ' ' + aNote;
      end;
end;

function SpecialCallProblemEnglish(aProblem: TSpecialCallProblem): string;
begin
   case aProblem of
      scpEmpty:
         begin
         Result := 'the entry is empty';
         end;
      scpNotACall:
         begin
         Result := 'not a callsign';
         end;
      scpNoteTooLong:
         begin
         Result := 'the note is too long';
         end;
      scpDuplicate:
         begin
         Result := 'already listed';
         end;
   else
      begin
      Result := '';
      end;
   end;
end;

function FillWantsWhiteText(aRgb: longint): boolean;
var
   r, g, b: integer;
begin
   r := aRgb and $FF;
   g := (aRgb shr 8) and $FF;
   b := (aRgb shr 16) and $FF;
   (* The usual weights, in thousandths: green carries most of what the eye
     reads as light. Below the middle is dark enough for white text. *)
   Result := ((299 * r) + (587 * g) + (114 * b)) < 128000;
end;

function StarPoints(aCentreX, aCentreY, aRadius: integer): TStarPoints;
const
   (* The inner points sit at this fraction of the outer radius: the ratio of
     a regular pentagram. *)
   INNER_RATIO = 0.382;
var
   i: integer;
   angle: double;
   radius: double;
begin
   for i := 0 to 9 do
      begin
      angle := (-Pi / 2) + (i * Pi / 5);
      if odd(i) then
         begin
         radius := aRadius * INNER_RATIO;
         end
      else
         begin
         radius := aRadius;
         end;
      Result[i].X := aCentreX + Round(radius * Cos(angle));
      Result[i].Y := aCentreY + Round(radius * Sin(angle));
      end;
end;

{ TSpecialCallList }

constructor TSpecialCallList.Create;
begin
   inherited Create;
   FNotes := TDictionary<string, string>.Create;
end;

destructor TSpecialCallList.Destroy;
begin
   FNotes.Free;
   inherited Destroy;
end;

function TSpecialCallList.Count: integer;
begin
   Result := FNotes.Count;
end;

procedure TSpecialCallList.Clear;
begin
   FNotes.Clear;
end;

function TSpecialCallList.Add(const aText: string; out aCall: string;
                              out aProblem: TSpecialCallProblem): boolean;
var
   note: string;
begin
   aProblem := SpecialCallEntryParse(aText, aCall, note);
   if aProblem = scpNone then
      begin
      if FNotes.ContainsKey(aCall) then
         begin
         aProblem := scpDuplicate;
         end
      else
         begin
         FNotes.Add(aCall, note);
         end;
      end;
   Result := aProblem = scpNone;
end;

function TSpecialCallList.Put(const aText: string; out aCall: string;
                              out aProblem: TSpecialCallProblem): boolean;
var
   note: string;
begin
   aProblem := SpecialCallEntryParse(aText, aCall, note);
   Result := aProblem = scpNone;
   if Result then
      begin
      FNotes.AddOrSetValue(aCall, note);
      end;
end;

function TSpecialCallList.Remove(const aCall: string): boolean;
var
   base: string;
begin
   base := SpecialCallBase(aCall);
   Result := (base <> '') and FNotes.ContainsKey(base);
   if Result then
      begin
      FNotes.Remove(base);
      end;
end;

function TSpecialCallList.Contains(const aSpotCall: string): boolean;
var
   base: string;
begin
   Result := False;
   if FNotes.Count = 0 then
      begin
      Exit;
      end;
   base := SpecialCallBase(aSpotCall);
   Result := (base <> '') and FNotes.ContainsKey(base);
end;

function TSpecialCallList.NoteOf(const aSpotCall: string): string;
begin
   Result := '';
   if not FNotes.TryGetValue(SpecialCallBase(aSpotCall), Result) then
      begin
      Result := '';
      end;
end;

procedure TSpecialCallList.LoadFrom(aLines: TStrings; aRejectedLines: TStrings;
                                    aRejectedWhy: TList<TSpecialCallProblem>);
var
   i: integer;
   call: string;
   problem: TSpecialCallProblem;
begin
   FNotes.Clear;
   if aLines = nil then
      begin
      Exit;
      end;
   for i := 0 to aLines.Count - 1 do
      begin
      if not Add(aLines[i], call, problem) then
         begin
         if aRejectedLines <> nil then
            begin
            aRejectedLines.Add(aLines[i]);
            end;
         if aRejectedWhy <> nil then
            begin
            aRejectedWhy.Add(problem);
            end;
         end;
      end;
end;

procedure TSpecialCallList.SaveTo(aLines: TStrings);
var
   calls: TStringList;
   i: integer;
   key: string;
begin
   aLines.Clear;
   calls := TStringList.Create;
   try
      for key in FNotes.Keys do
         begin
         calls.Add(UTF8Encode(key));
         end;
      calls.Sort;
      for i := 0 to calls.Count - 1 do
         begin
         aLines.Add(UTF8Encode(SpecialCallEntryText(calls[i], FNotes[calls[i]])));
         end;
   finally
      calls.Free;
   end;
end;

end.
