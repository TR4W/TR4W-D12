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

(* THE STATE AN ACTIVATION IS IN, WHILE ITS PARKS ARE BEING CHOSEN -- issues
  400, 501, 502, 516 and 524.

  The rules of the "State you are in" row and of what the operator is told about
  the parks. They were uNewContest's own until issue 524 gave them a second
  window: New Contest and "Parks of this log" (uParkPickerForm) both ask here,
  so they cannot disagree. What each state question means is uPOTAActivation's.

  NO WIDGET SET. The window lends its box as a TParkStateBox and shows the
  verdict of Judge; this unit decides both. *)
unit uParkStateRow;

{$I tr4w.inc}

interface

uses
   uPOTAReference,     (* TPOTAParkArray *)
   uPOTAActivation;    (* TParkStateQuestion, ParkStateConflict *)

type
   (* THE ROW AS ITS WINDOW DRAWS IT: a list, a box to type in, or neither. *)
   TParkStateBox = class
   public
      (* The state given, '' for none. *)
      function  Text: string; virtual; abstract;
      (* Emptied and out of sight. *)
      procedure Hide; virtual; abstract;
      (* A list of these, none chosen. *)
      procedure ShowChoices(const aStates: TPOTAParkArray); virtual; abstract;
      (* Nothing when the list does not hold it. *)
      procedure Choose(const aState: string); virtual; abstract;
      (* An empty box to type in. *)
      procedure ShowEntry; virtual; abstract;
      procedure SetText(const aState: string); virtual; abstract;
   end;

   (* WHAT THE OPERATOR IS TOLD: nothing, that something is still to be given or
     looked at, or that the parks and the state cannot both be right. *)
   TParkVerdict = (pvFine, pvCaution, pvProblem);

   TParkStateRow = class
   private
      FBox: TParkStateBox;
      FActive: boolean;
      FPrompt: string;
      (* What the box was last set up for, so a change that leaves the question
        as it was does not clear the answer. *)
      FAsked: string;
      FQuestion: TParkStateQuestion;
      FNoSharedState: boolean;
      function  StateNotice(const aParks: string; out aConflict: boolean): string;
   public
      (* Owns aBox. *)
      constructor Create(aBox: TParkStateBox);
      destructor Destroy; override;

      (* The window asks for the state; aPrompt is the contest's text for
        typing it. *)
      procedure Start(const aPrompt: string);
      (* It does not ask any more. *)
      procedure Stop;
      (* THE BOX, SET FOR THESE PARKS. Called whenever they change, or the park
        list arrives. A state already given is kept while it is possible. *)
      procedure ParksChanged(const aParks: string);
      (* THE PARKS AND THE STATE AS THEY STAND. aBlocks: they may not be
        accepted so. A state still to be given is StillToGive's, not this. *)
      function  Judge(const aParks: string; out aText: string;
                      out aBlocks: boolean): TParkVerdict;
      (* The state is asked for, and nothing is given. *)
      function  StillToGive: boolean;

      property Active: boolean read FActive;
      (* psqNone: the row is out of sight and asks nothing. *)
      property Question: TParkStateQuestion read FQuestion;
   end;

(* A CHOSEN PARK THE LIST DOES NOT HOLD (issue 516, NY4I 2026-12-23: 'IS-2710'
  went in unseen). A caution and not a refusal: the park may be newer than the
  list. '' when there is none. *)
function UnlistedParksNotice(const aParks: string): string;

implementation

uses
   SysUtils,
   uPOTAParkChoice,    (* ParksForDisplay *)
   uAppStrings;        (* SParkState*, SParkListNotInList *)

function UnlistedParksNotice(const aParks: string): string;
var
   unlisted: TPOTAParkArray;
begin
   Result := '';
   unlisted := ParksNotInTheList(aParks);
   if Length(unlisted) > 0 then
      begin
      Result := UnicodeFormat(SParkListNotInList, [ParksForDisplay(unlisted)]);
      end;
end;

constructor TParkStateRow.Create(aBox: TParkStateBox);
begin
   inherited Create;
   FBox := aBox;
   FQuestion := psqNone;
end;

destructor TParkStateRow.Destroy;
begin
   FBox.Free;
   inherited Destroy;
end;

procedure TParkStateRow.Start(const aPrompt: string);
begin
   FActive := True;
   FPrompt := aPrompt;
   FAsked := '';
   FQuestion := psqNone;
   FNoSharedState := False;
end;

procedure TParkStateRow.Stop;
begin
   FActive := False;
end;

procedure TParkStateRow.ParksChanged(const aParks: string);
var
   states: TPOTAParkArray;
   asked: string;
   given: string;
   wasFilledIn: boolean;
   i: integer;
begin
   if not FActive then
      begin
      Exit;
      end;

   wasFilledIn := FQuestion = psqKnown;
   FQuestion := ParkStateQuestion(aParks, states, FNoSharedState);
   asked := IntToStr(Ord(FQuestion)) + ':';
   for i := 0 to High(states) do
      begin
      asked := asked + states[i] + ',';
      end;
   if asked = FAsked then
      begin
      Exit;
      end;
   (* FIRST: filling the box may raise the change event that calls this. *)
   FAsked := asked;
   given := FBox.Text;

   case FQuestion of
      psqNone:
         begin
         FBox.Hide;
         end;
      psqKnown,
      psqChoose:
         begin
         FBox.ShowChoices(states);
         if FQuestion = psqKnown then
            begin
            given := states[0];
            end;
         FBox.Choose(given);
         end;
      psqType:
         begin
         (* A STATE TR4W FILLED IN IS NOT THE OPERATOR'S. It came from the parks
           chosen before, and the one just added is why it is asked. *)
         if wasFilledIn then
            begin
            given := '';
            end;
         FBox.ShowEntry;
         FBox.SetText(given);
         end;
   end;
end;

function TParkStateRow.StillToGive: boolean;
begin
   Result := FActive and
             (FQuestion <> psqNone) and
             (Trim(FBox.Text) = '');
end;

(* WHAT THE OPERATOR READS ABOUT THE STATE, '' when there is nothing to say.
  aConflict: the parks cannot all be right (no state in common); otherwise the
  state is only still to be given, which is no mistake. *)
function TParkStateRow.StateNotice(const aParks: string; out aConflict: boolean): string;
begin
   Result := '';
   aConflict := False;
   if not FActive then
      begin
      Exit;
      end;
   if FNoSharedState and (FQuestion = psqType) then
      begin
      Result := SParkStateNoneShared;
      aConflict := True;
      end
   else if StillToGive then
      begin
      if FQuestion = psqChoose then
         begin
         Result := SParkStateChoose;
         if Pos(',', aParks) = 0 then
            begin
            Result := SParkStateChooseOnePark;
            end;
         end
      else if FQuestion = psqType then
         begin
         Result := FPrompt;
         end;
      end;
end;

function TParkStateRow.Judge(const aParks: string; out aText: string;
                             out aBlocks: boolean): TParkVerdict;
var
   conflict: boolean;
begin
   Result := pvFine;
   aText := '';
   aBlocks := False;

   (* A CHOSEN PARK NOT IN THE STATE YOU ARE IN -- issue 502, NY4I: block. Asked
     of the parks in the list now, so removing the park that caused it clears
     it. A state the parks decide or offer is one of theirs and is never refused
     here; what is judged is a state TYPED. *)
   if FActive and (FQuestion <> psqNone) then
      begin
      aText := ParkStateConflict(aParks, FBox.Text);
      if aText <> '' then
         begin
         aBlocks := True;
         Result := pvProblem;
         Exit;
         end;
      end;

   aText := StateNotice(aParks, conflict);
   if conflict then
      begin
      Result := pvProblem;
      Exit;
      end;
   aText := Trim(UnlistedParksNotice(aParks) + ' ' + aText);
   if aText <> '' then
      begin
      Result := pvCaution;
      end;
end;

end.
