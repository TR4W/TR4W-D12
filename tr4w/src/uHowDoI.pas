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
unit uHowDoI;
{$I tr4w.inc}

(*
  "HOW DO I...?" -- KEYS AND MENU COMMANDS, SEARCHED AS A QUESTION (issue 396,
  stage 4).

  The help for CODE SPEED describes the STARTING speed; the live change is
  PgUp / PgDn or Alt+S. A settings-only search cannot answer "how do I change
  my CW speed", so this searches the other half: every command on the main
  menu, with the keystroke that runs it and where it sits in the menu.

  THE DATA IS WHAT THE PROGRAM ALREADY HOLDS, joined by command id:

    * uMenu.T_MENU_ARRAY -- each row's caption (translated, filled by
      InitializeMenuText) and its place in the menu, walked with the same
      three markers BuildTR4WMainMenu reads (MAXWORD a top-level popup,
      MAXWORD - 1 a submenu of it, MAXWORD - 2 back out);
    * uAccelerators.ACCELERATORS -- the keystroke text for that id.

  Nothing is typed twice, so a caption, a key or a menu move reaches this
  window with no edit here. uTestHowDoI pins the path against the BUILT menu.

  WHAT IT DOES NOT COVER, on purpose and stated: a keystroke with NO MENU ROW
  is not found -- Enter (10651, no menu_ constant), the function-key messages
  (F1..F12 and their Ctrl/Alt banks are the operator's own, in the function
  key window), and the editing keys of the entry fields. Those have no row to
  join and no caption to search. tr4w/docs/keyboard_shortcuts.md is stale and
  is not a source.

  THE SCORE IS uPrefsSearch.TPrefsQuestion's, unchanged: the caption is the
  name, the key text stands where a command name stands, and the menu path is
  searched like help text (at a word start, ranked below the caption). So
  "export cabrillo" finds File > Export > Cabrillo, and a language with no
  word lists of its own still gets the literal all-words pass first.

  NO CONTROL, FORM OR HANDLE IN HERE. The unit links uMenu (which links the
  LCL's Menus for its TMainMenu builder) and uCaptionText (the LCL's
  StripHotkey), and needs no widget set: the unit tests run it over the real
  tables. The window is uHowDoIForm, and it only renders what this returns.

  IT NEVER RUNS A COMMAND. A row is an answer, not a button -- the menu holds
  Clear Log.
*)

interface

uses
   Contnrs;   (* TFPObjectList -- the index owns its rows *)

const
   (* Between the levels of a menu path, and between two keys of one command.
     Symbols, not words: nothing to translate. *)
   HOWDOI_PATH_SEPARATOR = ' > ';
   HOWDOI_KEY_SEPARATOR  = ', ';

type
   (* ONE MENU COMMAND: what it is called, which keys run it, where it is. *)
   THowDoIRow = class(TObject)
   private
      FMenuId: word;
      FCaption: string;
      FKeys: string;
      FMenuPath: string;
      FPathWords: string;
   public
      constructor Create(const aMenuId: word;
                         const aCaption, aKeys, aMenuPath: string);
      property MenuId: word read FMenuId;
      (* As it paints: hotkey marks removed. *)
      property Caption: string read FCaption;
      (* 'Alt+S', 'Alt+P, Ctrl+Alt+W', or '' when no key runs it. *)
      property Keys: string read FKeys;
      (* 'Tools > Commands' -- the popups above the command, not the command. *)
      property MenuPath: string read FMenuPath;
   end;

   THowDoIRowArray = array of THowDoIRow;

   (* EVERY MENU COMMAND, built once from the tables, searched per keystroke. *)
   THowDoIIndex = class(TObject)
   private
      FRows: TFPObjectList;
   public
      (* Walks T_MENU_ARRAY as it is NOW: call it after InitializeMenuText,
        or every caption is blank and the index is empty. *)
      constructor CreateFromMenu;
      destructor Destroy; override;

      function Count: integer;
      function Row(const aIndex: integer): THowDoIRow;

      (* The rows that answer aNeedle, best first; rows of equal score keep
        their menu order. The rows belong to the index -- do not free them.
        aFillerWords / aLocalGroups are the UI language's own lists, as
        TPrefsQuestion takes them (PrefsLocalRelatedGroups for the groups);
        '' and [] add nothing to the English ones. *)
      function Search(const aNeedle, aFillerWords: string;
                      const aLocalGroups: array of string): THowDoIRowArray;
   end;

implementation

uses
   SysUtils,
   Controls,        (* TCaption -- what DisplayedText takes and gives *)
   LCLType,         (* MAXWORD, the menu table's markers *)
   uMenu,           (* T_MENU_ARRAY, T_MENU_ARRAY_SIZE *)
   uAccelerators,   (* AcceleratorDisplaysFor *)
   uCaptionText,    (* DisplayedText -- 'E&xit' is searched and shown as Exit *)
   uPrefsSearch;    (* TPrefsQuestion, PrefsHelpWords *)

constructor THowDoIRow.Create(const aMenuId: word;
                              const aCaption, aKeys, aMenuPath: string);
begin
   inherited Create;
   FMenuId    := aMenuId;
   FCaption   := aCaption;
   FKeys      := aKeys;
   FMenuPath  := aMenuPath;
   (* Prepared once, here, not per keystroke -- as Preferences prepares help. *)
   FPathWords := PrefsHelpWords(aMenuPath);
end;

(* What a menu caption paints, as this tree's string. *)
function ShownCaption(const aText: string): string;
begin
   Result := Trim(string(DisplayedText(TCaption(aText))));
end;

constructor THowDoIIndex.CreateFromMenu;
var
   i: integer;
   text, top, sub, path: string;
   inSub: boolean;
begin
   inherited Create;
   FRows := TFPObjectList.Create(True);

   top   := '';
   sub   := '';
   inSub := False;

   for i := 0 to T_MENU_ARRAY_SIZE do
      begin
      text := T_MENU_ARRAY[i].mrText;

      (* THE SAME THREE MARKERS BuildTR4WMainMenu READS, in the same order. *)
      if T_MENU_ARRAY[i].mrId = MAXWORD then
         begin
         top   := ShownCaption(text);
         inSub := False;
         Continue;
         end;
      if T_MENU_ARRAY[i].mrId = MAXWORD - 1 then
         begin
         sub   := ShownCaption(text);
         inSub := True;
         Continue;
         end;
      if T_MENU_ARRAY[i].mrId = MAXWORD - 2 then
         begin
         inSub := False;
         Continue;
         end;

      (* A separator ('-', id 0) or a row with no caption (the two calendar
        rows) is nothing an operator can look for. *)
      if (T_MENU_ARRAY[i].mrId = 0) or (text = '') or (text[1] = '-') then
         begin
         Continue;
         end;

      if inSub then
         begin
         path := top + HOWDOI_PATH_SEPARATOR + sub;
         end
      else
         begin
         path := top;
         end;

      (* ONE ROW PER MENU ROW, not per id: Download CTY.DAT and Download POTA
        Parks each sit in two menus, and both places are true answers. *)
      FRows.Add(THowDoIRow.Create(T_MENU_ARRAY[i].mrId,
                                  ShownCaption(text),
                                  AcceleratorDisplaysFor(T_MENU_ARRAY[i].mrId,
                                                         HOWDOI_KEY_SEPARATOR),
                                  path));
      end;
end;

destructor THowDoIIndex.Destroy;
begin
   FRows.Free;
   inherited Destroy;
end;

function THowDoIIndex.Count: integer;
begin
   Result := FRows.Count;
end;

function THowDoIIndex.Row(const aIndex: integer): THowDoIRow;
begin
   Result := THowDoIRow(FRows[aIndex]);
end;

function THowDoIIndex.Search(const aNeedle, aFillerWords: string;
                             const aLocalGroups: array of string): THowDoIRowArray;
var
   question: TPrefsQuestion;
   scores: array of integer;
   i, n, j, s: integer;
   r: THowDoIRow;
begin
   Result := nil;
   scores := nil;

   question := TPrefsQuestion.Create(aNeedle, aFillerWords, aLocalGroups);
   try
      n := 0;
      for i := 0 to FRows.Count - 1 do
         begin
         r := Row(i);
         s := question.Score(r.Caption, r.Keys, r.FPathWords);
         if s <= PREFS_MATCH_NONE then
            begin
            Continue;
            end;

         (* INSERTED IN PLACE, best first. Strictly greater moves a row up, so
           equal scores keep their menu order and the list does not reshuffle
           under the operator while he types. Under two hundred rows. *)
         SetLength(Result, n + 1);
         SetLength(scores, n + 1);
         j := n;
         while (j > 0) and (scores[j - 1] < s) do
            begin
            Result[j] := Result[j - 1];
            scores[j] := scores[j - 1];
            j := j - 1;
            end;
         Result[j] := r;
         scores[j] := s;
         n := n + 1;
         end;
   finally
      question.Free;
   end;
end;

end.
