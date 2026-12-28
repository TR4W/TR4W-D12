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
 Public License along with TR4W in GPL_License.TXT.
 If not, ref: http://www.gnu.org/licenses/gpl-3.0.txt
}
unit uFirstRunConvert;
{$I ..\..\tr4w.inc}

(*
  THE FIRST START AFTER AN UPGRADE: OFFER TO RUN tr4wconvert.

  NY4I, 2026-09-20: "the answer is when we first run, if you do see an INI
  file but no json file, should you immediately ask them to run the convert
  program? Warn them if they continue, they could overwrite some saved
  settings in the new program?"

  WHAT THIS IS NOT.  An in-program detector for a leftover ini existed and was
  removed the day before this was written -- "it frankly kept getting in the
  way and causing confusion" -- and nothing here may grow back into it.  The
  condition lives in uLegacyConversionCheck and is two file tests; read the
  note there for why it can fire at most once in a station's life and needs no
  remembered answer.

  A 5.x IN A NEW FOLDER (issue 447).  When no ini is beside the program and
  TR4W has no settings file yet, the usual 4.x folders are looked in
  (uLegacyIniLocations) -- still at most once, for the same reason.  And
  "Find my old settings..." lets the operator pick the ini with an open
  dialog, here and on the setup wizard's first page, through ONE routine
  (PickAndConvertLegacyIni).  Windows only.

  IT OFFERS TO RUN THE PROGRAM, IT DOES NOT DICTATE A COMMAND.  An operator who
  is told to open a command prompt and type something has been handed a chore
  at the worst possible moment.  tr4wconvert already reports what it would
  change and asks before writing -- defaulting to No -- so launching it is not
  taking a decision away from anybody; it is saving them the typing.

  IT WAITS.  TR4W is about to load the settings file the converter writes, so
  starting it and carrying on would be a race against the operator's own
  answer.  Waiting is correct here and nowhere else: this happens once, before
  any window exists.

  AND IT CHECKS THE RESULT ON DISK RATHER THAN BELIEVING THE EXIT CODE.
  tr4wconvert exits 0 whether it converted or the operator declined, which is
  right for a shell script and useless as a test of what happened.  Two other
  things also end with nothing converted -- an operator who answered No, and a
  launch with no terminal for it to ask in, which is what happens off Windows
  from a desktop icon.  All three deserve the same honest sentence, and
  "did the settings file appear" is the one test that covers them.

  NO LOOP.  The offer is made once per start, the outcome is reported once,
  and TR4W continues either way.

  HEADLESS NEVER SEES ANY OF IT -- the caller in uProgramMain is guarded by
  tSilentExport, for the reason every modal there is: the golden-master corpus
  drives thirteen /EXPORT runs with nobody to dismiss a dialog.
*)

interface

(* Ask, and act on the answer.  Silent and immediate when the condition does
  not hold, which is every start but the first after an upgrade.

  BOTH PATHS ARE PASSED IN rather than resolved here: the caller knows which
  two files this start is actually using -- a --settings switch moves them
  both -- and resolving them a second time is how the offer ends up asking
  about a file the program does not read. *)
procedure OfferFirstRunConversion(const aLegacyIniPath: string;
                                  const aSettingsFilePath: string);

(* True when the offer was made this start and the settings were NOT carried
  across.

  IT EXISTS FOR ONE CALLER AND ONE REASON.  OfferToRetireLegacyIni runs much
  later and offers to DELETE the old ini, on the strength of a settings file
  existing -- and after this offer is declined a settings file DOES exist,
  full of defaults, with nothing converted into it.  Offering to delete an
  operator's only copy of their 4.x configuration minutes after they said
  "not now" is the one way this feature could destroy something, so it is
  suppressed for the rest of the session. *)
function FirstRunConversionDeclined: boolean;

(* WHETHER "Find my old settings..." IS OFFERED AT ALL (issue 447): Windows
  only.  4.x ran only there, and off Windows the converter has no terminal to
  ask its question in.  Callers hide the button when this is False. *)
function LegacyIniPickerAvailable: boolean;

(* "FIND MY OLD SETTINGS..." (issue 447): an open dialog starting in the usual
  4.x folder, then the converter on the PICKED file into aSettingsFilePath,
  then the result checked on disk.  True only when the settings file was
  written.  The ONE routine behind the button on the start-up question and on
  the setup wizard's first page.  Says why when nothing was converted; says
  nothing when the operator cancels the dialog. *)
function PickAndConvertLegacyIni(const aSettingsFilePath: string): boolean;

implementation

uses
   SysUtils,
   Dialogs,         (* QuestionDlg, ShowMessage, TOpenDialog -- the LCL's own, no HWND *)
   Controls,        (* mrYes / mrNo / mrRetry *)
{$IFDEF WINDOWS}
   (* The RTL's known-folder wrapper, for the Documents folder: uAppPaths'
     reason, and no DLL declaration in this tree. *)
   WinDirs,
{$ENDIF}
   uAppPaths,       (* SiblingProgramPath -- where tr4wconvert is, per platform *)
   uAppStrings,
   uLegacyConversionCheck,
   uLegacyIniLocations,   (* where a 4.x ini usually is; did the converter write *)
   uPlatformProcess,   (* RunConsoleProgramAndWait -- the ONE process launcher *)
   MainUnit, uAppLogger;           (* logger *)

var
   (* Session state, and deliberately not persisted.  There is nothing to
     remember across starts: the condition cannot hold twice. *)
   GDeclined: boolean = False;


function FirstRunConversionDeclined: boolean;
begin
   Result := GDeclined;
end;


(* The conversion program ships beside TR4W -- full.nsi installs
  tr4wconvert.exe into the same directory as tr4w.exe, and FullBuild puts it
  beside the binary in the tree.  uAppPaths owns both halves of that
  sentence: which directory, and what an executable is called here. *)
function ConverterPath: string;
begin
   Result := SiblingProgramPath('tr4wconvert');
end;


function LegacyIniPickerAvailable: boolean;
begin
{$IFDEF WINDOWS}
   Result := True;
{$ELSE}
   Result := False;
{$ENDIF}
end;


(* The operator's Documents folder, from the shell; '' when it does not
  answer, and always '' off Windows (no 4.x folder exists there). *)
function DocumentsDir: string;
begin
   Result := '';
{$IFDEF WINDOWS}
   try
      Result := string(GetWindowsSpecialDirUnicode(FOLDERID_Documents, False));
   except
      on E: Exception do
         begin
         Result := '';
         end;
   end;
{$ENDIF}
end;


(* The disk, for uLegacyIniLocations' predicates. *)
function FolderIsThere(const aPath: string): boolean;
begin
   Result := DirectoryExists(aPath);
end;

function FileIsThere(const aPath: string): boolean;
begin
   Result := FileExists(aPath);
end;


(* RUN tr4wconvert ON aIniPath INTO aSettingsFilePath, AND JUDGE IT BY THE DISK.
  The one launch, for the start-up offer and the picker alike.  True only when
  the settings file was written (ConversionWroteSettings: it appeared, or its
  time stamp moved).  Every way it can end with nothing converted is said to
  the operator here, once. *)
function RunConverterOn(const aIniPath: string;
                        const aSettingsFilePath: string): boolean;
var
   converter: string;
   exitStatus: integer;
   started: boolean;
   errorCode: integer;
   errorText: string;
   existedBefore: boolean;
   ageBefore, ageAfter: Int64;
begin
   Result := False;

   converter := ConverterPath;
   if not FileExists(converter) then
      begin
      logger.Warn('[FirstRun] the conversion program is not there: %s',
                  [converter]);
      ShowMessage(ConverterNotRunText(converter, False, 0, ''));
      Exit;
      end;

   existedBefore := FileExists(aSettingsFilePath);
   ageBefore := FileAge(aSettingsFilePath);

   (* BOTH FILES, EXPLICITLY, AND NEITHER RE-DERIVED.  Left to itself
     tr4wconvert resolves both the same way the program does, which is the
     right default for an operator typing it -- but "the same way" includes a
     portable settings folder beside the BINARY and this program's own path
     rules, and the two can only be guaranteed to agree by naming the files.
     A converter that writes a file the program does not read, or reads an ini
     that is not the one this offer was made about, fails in silence.

     The command line is built in uLegacyConversionCheck beside the condition
     -- it is a pure function of the same two paths, and that is what makes it
     assertable from the test binary, which cannot load this unit. *)
   started := RunConsoleProgramAndWait(converter,
                                       LegacyConversionArguments(aIniPath,
                                                                 aSettingsFilePath),
                                       exitStatus, errorCode, errorText);

   if not started then
      begin
      (* It is there and the system would not start it: say so, and why.
        uPlatformProcess has already logged it. *)
      ShowMessage(ConverterNotRunText(converter, True, errorCode, errorText));
      Exit;
      end;

   logger.Info('[FirstRun] tr4wconvert finished, exit status %d', [exitStatus]);

   (* THE FILE IS THE EVIDENCE -- see the unit header for why the exit code is
     not.  If it was written, TR4W is about to load it; nothing more needs
     saying to the operator, who has just watched the converter say it. *)
   ageAfter := FileAge(aSettingsFilePath);
   if ConversionWroteSettings(existedBefore, ageBefore,
                              FileExists(aSettingsFilePath), ageAfter) then
      begin
      logger.Info('[FirstRun] %s was written -- the settings were converted from %s',
                  [aSettingsFilePath, aIniPath]);
      Result := True;
      Exit;
      end;

   logger.Info('[FirstRun] nothing was converted -- %s was not written',
               [aSettingsFilePath]);
   ShowMessage(Format(SFirstRunConvertNothingDone, [converter]));
end;


(* The open dialog: the LCL's own.  Starts in the first usual 4.x folder that
  exists (uLegacyIniLocations), filtered to tr4w.ini.  False when cancelled. *)
function PickLegacyIni(out aIniPath: string): boolean;
var
   dlg: TOpenDialog;
begin
   aIniPath := '';
   dlg := TOpenDialog.Create(nil);
   try
      dlg.Title       := SFirstRunConvertPickTitle;
      dlg.Filter      := SFirstRunConvertPickFilter;
      dlg.FilterIndex := 1;
      dlg.InitialDir  := AnsiString(LegacyIniStartFolder(LegacyIniPickerAvailable,
                                                      DocumentsDir, @FolderIsThere));
      dlg.Options     := dlg.Options + [ofFileMustExist, ofPathMustExist];
      Result := dlg.Execute;
      if Result then
         begin
         aIniPath := dlg.FileName;
         end;
   finally
      dlg.Free;
   end;
end;


function PickAndConvertLegacyIni(const aSettingsFilePath: string): boolean;
var
   ini: string;
begin
   Result := False;
   if not LegacyIniPickerAvailable then
      begin
      Exit;
      end;

   logger.Info('[FirstRun] "Find my old settings" -- opening the file picker');
   if not PickLegacyIni(ini) then
      begin
      logger.Info('[FirstRun] the file picker was cancelled');
      Exit;
      end;

   logger.Info('[FirstRun] operator picked %s -- converting into %s',
               [ini, aSettingsFilePath]);
   Result := RunConverterOn(ini, aSettingsFilePath);
end;


procedure OfferFirstRunConversion(const aLegacyIniPath: string;
                                  const aSettingsFilePath: string);
var
   ini: string;
   answer: integer;
   converted: boolean;
begin
   ini := aLegacyIniPath;
   if LegacyConversionOffered(ini, aSettingsFilePath) then
      begin
      logger.Info('[FirstRun] %s is present and %s is not -- offering to convert',
                  [ini, aSettingsFilePath]);
      end
   else
      begin
      (* NOT BESIDE THE PROGRAM (issue 447): a 5.x in a new folder, 4.x left
        where it was.  Looked for in the usual 4.x folders -- and ONLY while
        TR4W has no settings file of its own, so this stays what
        uLegacyConversionCheck requires: it can fire at most once in a
        station's life.  Nothing found asks nothing; the setup wizard's first
        page offers the picker for that operator. *)
      if (Trim(aSettingsFilePath) = '') or FileExists(aSettingsFilePath) then
         begin
         Exit;
         end;
      ini := LegacyIniFoundIn(LegacyIniPickerAvailable, DocumentsDir, @FileIsThere);
      if ini = '' then
         begin
         Exit;
         end;
      logger.Info('[FirstRun] no old ini beside the program; found %s and %s ' +
                  'is not there -- offering to convert', [ini, aSettingsFilePath]);
      end;

   (* THE ANSWER IS READ AS A RESULT, NEVER BY POSITION.  Windows draws the
     affirmative button first and GTK draws it last; the decision to follow
     the desktop rather than force one order is NY4I's (2026-09-09) and is
     written up at MainUnit.YesOrNo.  Comparing mrYes is what makes that
     difference harmless.

     'IsDefault' binds to the button BEFORE it, so Convert now is the
     default.  That is the recommended action, and pressing it by accident
     costs nothing: tr4wconvert asks its own question and defaults to No.

     "Find my old settings..." (mrRetry, Windows only) is for the operator
     whose real 4.x ini is not the one found. *)
   if LegacyIniPickerAvailable then
      begin
      answer := QuestionDlg(SFirstRunConvertTitle,
                            Format(SFirstRunConvertPrompt, [ini, aSettingsFilePath]),
                            mtConfirmation,
                            [mrYes,   SFirstRunConvertNow, 'IsDefault',
                             mrRetry, SFirstRunConvertFind,
                             mrNo,    SFirstRunConvertSkip], 0);
      end
   else
      begin
      answer := QuestionDlg(SFirstRunConvertTitle,
                            Format(SFirstRunConvertPrompt, [ini, aSettingsFilePath]),
                            mtConfirmation,
                            [mrYes, SFirstRunConvertNow, 'IsDefault',
                             mrNo,  SFirstRunConvertSkip], 0);
      end;

   if answer = mrYes then
      begin
      converted := RunConverterOn(ini, aSettingsFilePath);
      end
   else if answer = mrRetry then
      begin
      converted := PickAndConvertLegacyIni(aSettingsFilePath);
      end
   else
      begin
      logger.Info('[FirstRun] operator chose to continue without converting');
      converted := False;
      end;

   if not converted then
      begin
      GDeclined := True;
      end;
end;

end.
