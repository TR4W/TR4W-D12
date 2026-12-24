unit uFunctionKeyColors;

(* THE COLORS OF THE FUNCTION KEYS, AS THE OPERATOR CHOSE THEM (issue 408; NY4I
  2026-12-23: "Add a function key color but use the default we use today").

  Two pairs, because the keys have two colors: F5 to F8 stand out as the middle
  group of four. The keys are a window of their own, not an element of the main
  window, so they are not in TMainWindowElement and TWindows. They are kept
  beside those elements all the same: the "colors" section of tr4w.json is keyed
  by name, and FUNCTION_KEY_COLOR_NAMES are their names there.

  Palette entries only. What is drawn, light or dark, is uDrawnColors'. *)

{$I tr4w.inc}

interface

uses
   VC;   (* tr4wColors *)

type
   TFunctionKeyGroup = (
      fkgOuter,    (* F1 to F4 and F9 to F12 *)
      fkgMiddle    (* F5 to F8 *)
      );

   TFunctionKeyColorPair = record
      Fore: tr4wColors;
      Back: tr4wColors;
   end;

const
   (* ON DISK: never renamed, never translated. *)
   FUNCTION_KEY_COLOR_NAMES: array[TFunctionKeyGroup] of string =
      ('FUNCTION KEYS', 'FUNCTION KEYS F5 TO F8');

   FUNCTION_KEY_DEFAULTS: array[TFunctionKeyGroup] of TFunctionKeyColorPair = (
      (Fore: trBlack; Back: trWhite),
      (Fore: trBlack; Back: trYellow)
      );

var
   (* What is in force. Written by uRadioConfigApply.ApplyElementColors. *)
   FunctionKeyColors: array[TFunctionKeyGroup] of TFunctionKeyColorPair = (
      (Fore: trBlack; Back: trWhite),
      (Fore: trBlack; Back: trYellow)
      );

(* The group a key is in: 112 (F1) to 123 (F12), as everything that talks about
  these keys counts them. *)
function FunctionKeyGroupOf(const aKey: integer): TFunctionKeyGroup;

(* The group a name of the "colors" section means. False: it is not one. *)
function FunctionKeyGroupNamed(const aName: string; out aGroup: TFunctionKeyGroup): boolean;

implementation

uses
   SysUtils;

function FunctionKeyGroupOf(const aKey: integer): TFunctionKeyGroup;
begin
   Result := fkgOuter;
   if (aKey >= 116) and (aKey <= 119) then
      begin
      Result := fkgMiddle;
      end;
end;

function FunctionKeyGroupNamed(const aName: string; out aGroup: TFunctionKeyGroup): boolean;
var
   g: TFunctionKeyGroup;
begin
   Result := False;
   aGroup := fkgOuter;
   for g := Low(TFunctionKeyGroup) to High(TFunctionKeyGroup) do
      begin
      if UnicodeSameText(FUNCTION_KEY_COLOR_NAMES[g], aName) then
         begin
         aGroup := g;
         Result := True;
         Exit;
         end;
      end;
end;

end.
