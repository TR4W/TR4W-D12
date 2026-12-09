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
 Public License along with TR4W in GPL_License.TXT.
 If not, ref: http://www.gnu.org/licenses/gpl-3.0.txt
*)
unit uLegacyIniLocations;
{$I tr4w.inc}

(*
  WHERE A 4.x tr4w.ini IS LIKELY TO BE, WHEN IT IS NOT BESIDE THIS PROGRAM
  (issue 447).

  The first-run offer (uLegacyConversionCheck) looks in ONE place: the
  settings folder of the copy being run.  An operator who installs 5.x in a
  new folder and leaves 4.x where it was has no ini there, so nothing is
  offered.  This unit answers the two questions the file picker and the
  start-up offer need for that operator:

      which folder should the picker open in?         LegacyIniStartFolder
      is there a 4.x ini in one of the usual places?  LegacyIniFoundIn

  and the one question that decides whether a conversion happened:

      did the converter write the settings file?      ConversionWroteSettings

  A LEAF ON PURPOSE, as uLegacyConversionCheck is: no LCL, no logger, no file
  system of its own.  Every question about the disk is asked through a
  predicate the caller passes, so the unit tests can describe a machine
  without building one (uTestLegacyIniLocations).

  WINDOWS ONLY, AND THE CALLER SAYS WHICH PLATFORM IT IS.  4.x ran only on
  Windows, so there is no 4.x folder to look for anywhere else -- and off
  Windows the converter has no terminal to ask its question in.  The platform
  is a parameter rather than an {$IFDEF} here so a test on any platform can
  pin both answers.

  4.x KEPT ITS INI IN <install>\settings\tr4w.ini, so each install folder is
  tried as <folder>\settings first and as <folder> second.
*)

interface

type
   (* "Does this path exist?" -- a folder or a file, as the caller means it. *)
   TLegacyPathTest = function(const aPath: string): boolean;

   TLegacyFolderList = array of string;

(* The install folders 4.x was usually put in, most likely first:
  C:\TR4W, C:\Program Files\TR4W, C:\Program Files (x86)\TR4W, and
  <Documents>\TR4W when aDocumentsDir is not empty.  Empty off Windows. *)
function LegacyIniBaseFolders(const aOnWindows: boolean;
                              const aDocumentsDir: string): TLegacyFolderList;

(* The folder the picker opens in: the first base folder's settings folder
  that exists, else the base folder itself, in the order above.  '' when none
  exists (the dialog then opens where the widget set chooses). *)
function LegacyIniStartFolder(const aOnWindows: boolean;
                              const aDocumentsDir: string;
                              const aDirExists: TLegacyPathTest): string;

(* The first tr4w.ini found in those folders (settings folder first), or ''. *)
function LegacyIniFoundIn(const aOnWindows: boolean;
                          const aDocumentsDir: string;
                          const aFileExists: TLegacyPathTest): string;

(* DID THE CONVERTER WRITE THE SETTINGS FILE?  tr4wconvert exits 0 whether it
  converted or the operator answered No (uFirstRunConvert's header), so the
  file is the evidence.  A file that was absent and is now there was written.
  A file that was already there was written only if its time stamp moved --
  the picker can be used on a station whose settings file exists (the setup
  wizard run from --wizard), and "it exists" proves nothing there.

  The ages are whatever the caller measured before and after (FileAge), and
  are compared, never interpreted. *)
function ConversionWroteSettings(const aExistedBefore: boolean;
                                 const aAgeBefore: Int64;
                                 const aExistsAfter: boolean;
                                 const aAgeAfter: Int64): boolean;

implementation

uses
   SysUtils;

const
   (* The 4.x file name, and the folder it lived in under the install. *)
   LEGACY_INI_NAME     = 'tr4w.ini';
   LEGACY_SETTINGS_DIR = 'settings';

(* Joined with a backslash, not PathDelim: these are Windows paths whatever
  platform a test runs on, and only Windows ever asks for them. *)
function WinJoin(const aFolder, aName: string): string;
begin
   if (aFolder <> '') and
      ((aFolder[Length(aFolder)] = '\') or (aFolder[Length(aFolder)] = '/')) then
      begin
      Result := aFolder + aName;
      end
   else
      begin
      Result := aFolder + '\' + aName;
      end;
end;

function LegacyIniBaseFolders(const aOnWindows: boolean;
                              const aDocumentsDir: string): TLegacyFolderList;
begin
   Result := nil;
   if not aOnWindows then
      begin
      Exit;
      end;

   if Trim(aDocumentsDir) = '' then
      begin
      Result := ['C:\TR4W',
                 'C:\Program Files\TR4W',
                 'C:\Program Files (x86)\TR4W'];
      end
   else
      begin
      Result := ['C:\TR4W',
                 'C:\Program Files\TR4W',
                 'C:\Program Files (x86)\TR4W',
                 WinJoin(Trim(aDocumentsDir), 'TR4W')];
      end;
end;

function LegacyIniStartFolder(const aOnWindows: boolean;
                              const aDocumentsDir: string;
                              const aDirExists: TLegacyPathTest): string;
var
   base: string;
   settingsDir: string;
begin
   Result := '';
   if not Assigned(aDirExists) then
      begin
      Exit;
      end;

   for base in LegacyIniBaseFolders(aOnWindows, aDocumentsDir) do
      begin
      settingsDir := WinJoin(base, LEGACY_SETTINGS_DIR);
      if aDirExists(settingsDir) then
         begin
         Result := settingsDir;
         Exit;
         end;
      if aDirExists(base) then
         begin
         Result := base;
         Exit;
         end;
      end;
end;

function LegacyIniFoundIn(const aOnWindows: boolean;
                          const aDocumentsDir: string;
                          const aFileExists: TLegacyPathTest): string;
var
   base: string;
   candidate: string;
begin
   Result := '';
   if not Assigned(aFileExists) then
      begin
      Exit;
      end;

   for base in LegacyIniBaseFolders(aOnWindows, aDocumentsDir) do
      begin
      candidate := WinJoin(WinJoin(base, LEGACY_SETTINGS_DIR), LEGACY_INI_NAME);
      if aFileExists(candidate) then
         begin
         Result := candidate;
         Exit;
         end;
      candidate := WinJoin(base, LEGACY_INI_NAME);
      if aFileExists(candidate) then
         begin
         Result := candidate;
         Exit;
         end;
      end;
end;

function ConversionWroteSettings(const aExistedBefore: boolean;
                                 const aAgeBefore: Int64;
                                 const aExistsAfter: boolean;
                                 const aAgeAfter: Int64): boolean;
begin
   if not aExistsAfter then
      begin
      Result := False;
      end
   else if not aExistedBefore then
      begin
      Result := True;
      end
   else
      begin
      Result := aAgeAfter <> aAgeBefore;
      end;
end;

end.
