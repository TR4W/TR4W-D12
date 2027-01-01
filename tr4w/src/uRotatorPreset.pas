unit uRotatorPreset;

{$I tr4w.inc}

(* THE ROTATOR WINDOW'S PRESETS: what a button says (issue 462).

  A preset is a VALUE, which turns the rotator, and an optional LABEL, which is
  only shown: 'Australia (VK)'. They are two lists beside each other in
  Settings.Rotator, one entry for each slot, so a file from before the labels
  loads unchanged.

  THE VALUE IS NEVER CUT. It is what the button does. Where the button has no
  room for both, the label is shortened, and where not one letter of it fits the
  value stands alone.

  A LEAF: no form, and the caller says how wide a text is. *)

interface

uses
   Classes;

const
   ROTATOR_PRESET_COUNT = 8;

type
   (* How wide a text is where it will be shown, in the unit of aRoom below. *)
   TPresetTextWidth = function(const aText: string): integer of object;

(* Slot 1..ROTATOR_PRESET_COUNT of a stored list; '' where the list is shorter,
  as the labels of an older settings file are. *)
function PresetSlot(const aList: TStrings; aSlot: integer): string;

(* 'Australia (VK)', or the value alone without a label. *)
function PresetText(const aLabel, aValue: string): string;

(* The same, with the label shortened until it fits aRoom. *)
function PresetTextToFit(const aLabel, aValue: string; aRoom: integer;
                         aTextWidth: TPresetTextWidth): string;

implementation

uses
   SysUtils;

const
   ELLIPSIS = #$2026;

function PresetSlot(const aList: TStrings; aSlot: integer): string;
begin
   Result := '';
   if (aSlot >= 1) and (aSlot <= aList.Count) then
      begin
      Result := UTF8Decode(aList[aSlot - 1]);
      end;
end;

function PresetText(const aLabel, aValue: string): string;
begin
   Result := aValue;
   if (aLabel <> '') and (aValue <> '') then
      begin
      Result := aLabel + ' (' + aValue + ')';
      end;
end;

(* The first aLength characters, without half of a surrogate pair at the end. *)
function ShortLabel(const aLabel: string; aLength: integer): string;
begin
   if (aLength > 0) and (aLabel[aLength] >= #$D800) and (aLabel[aLength] <= #$DBFF) then
      begin
      aLength := aLength - 1;
      end;
   Result := TrimRight(Copy(aLabel, 1, aLength));
end;

function PresetTextToFit(const aLabel, aValue: string; aRoom: integer;
                         aTextWidth: TPresetTextWidth): string;
var
   low, high, middle: integer;
   candidate, part: string;
begin
   Result := PresetText(aLabel, aValue);
   if (aLabel = '') or (aValue = '') or (aTextWidth(Result) <= aRoom) then
      begin
      Exit;
      end;

   (* The longest label that fits, by halves: a window being dragged asks this
     for eight buttons at every step. Result is always one that fits, or the
     value alone. *)
   Result := aValue;
   low := 1;
   high := Length(aLabel) - 1;
   while low <= high do
      begin
      middle := (low + high) div 2;
      part := ShortLabel(aLabel, middle);
      candidate := PresetText(part + ELLIPSIS, aValue);
      if aTextWidth(candidate) <= aRoom then
         begin
         if part <> '' then
            begin
            Result := candidate;
            end;
         low := middle + 1;
         end
      else
         begin
         high := middle - 1;
         end;
      end;
end;

end.
