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
(* ISSUE 460, STAGE 5: the DIGITAL PROGRAM PATH and how it is started.

  THE ARGUMENTS are golden strings: MMTTY's must not move (it is what every
  station has run since D7), fldigi's are the form its own --help documents.

  THE SETTING: Digital.ProgramPath, read from the old Mmtty.Engine member
  when the file carries no new one, never written back; MMTTY ENGINE still
  reaches it by name.

  THE LAUNCHER is asked only the questions that start nothing: an empty path,
  and an fldigi that already answers (a stub probe -- nothing is dialled). *)
unit uTestDigitalProgram;
{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TDigitalProgramTests = class(TTestCase)
   protected
      procedure Test_TheArgumentsPerEngine;
      procedure Test_TheLaunchDecision;
      procedure Test_TheProgramNameMatch;
      procedure Test_TheOldMemberIsReadAsAnAlias;
      procedure Test_TheOldNameStillWorks;
      procedure Test_TheLauncherStartsNothingItNeedNot;
      procedure Test_ThePreferencesRowIsOnTheMmttyPage;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   Classes,
   SysUtils,
   uJSON,             (* TJSONObject, as uTestSettingsModel uses it *)
   uSettingsModel,
   uDigitalProgram,
   uPlatformProcess,  (* ProgramNameMatches *)
   uDigitalProgramLaunch;

var
   GProbeCalls: integer = 0;

function StubAnswering(const aHost: string; aPort: integer): boolean;
begin
   Inc(GProbeCalls);
   Result := True;
end;

procedure TDigitalProgramTests.Test_TheArgumentsPerEngine;
begin
   BeginTest('the digital program''s arguments, per engine (issue 460 stage 5)');
   CheckEquals('-t -s -u -r',
               DigitalProgramArguments('MMTTY', '127.0.0.1', 7362),
               'MMTTY: exactly what the MMTTY window always passed');
   CheckEquals('-t -s -u -r',
               DigitalProgramArguments('', '127.0.0.1', 7362),
               'an unknown or empty engine is MMTTY');
   CheckEquals('--xmlrpc-server-address 127.0.0.1 --xmlrpc-server-port 7362',
               DigitalProgramArguments('FLDIGI', '127.0.0.1', 7362),
               'FLDIGI: the XML-RPC address and port, fldigi''s documented form');
   CheckEquals('--xmlrpc-server-address 10.0.0.5 --xmlrpc-server-port 7400',
               DigitalProgramArguments(' fldigi ', ' 10.0.0.5 ', 7400),
               'case and blanks do not matter');
   CheckEquals('"C:\Program Files\MMTTY\MMTTY.EXE" -t -s -u -r',
               DigitalProgramCommandLine('C:\Program Files\MMTTY\MMTTY.EXE',
                                         'MMTTY', '127.0.0.1', 7362),
               'the executable is quoted: it is a command line');
   CheckEquals(4, Length(DigitalProgramArgumentList('FLDIGI', '127.0.0.1', 7362)),
               'fldigi gets four argv entries, the values separate');
end;

procedure TDigitalProgramTests.Test_TheLaunchDecision;
begin
   BeginTest('what opening the window does about the program');
   CheckTrue(DigitalLaunchDecision('', 'MMTTY', False, False) = dlNothing,
             'no path: nothing, as MMTTY did');
   CheckTrue(DigitalLaunchDecision('  ', 'FLDIGI', False, False) = dlNothing,
             'a blank path: nothing');
   CheckTrue(DigitalLaunchDecision('mmtty.exe', 'MMTTY', True, False) = dlStartMmtty,
             'MMTTY starts when no other copy runs, whatever answers on fldigi''s port');
   CheckTrue(DigitalLaunchDecision('fldigi.exe', 'FLDIGI', False, False) = dlStartFldigi,
             'fldigi not answering: start it');
   CheckTrue(DigitalLaunchDecision('fldigi.exe', 'FLDIGI', True, False) = dlAlreadyRunning,
             'fldigi answering: never a second one');
   CheckTrue(DigitalLaunchDecision('mmtty.exe', 'MMTTY', False, True) = dlForeignMmttyRunning,
             'an MMTTY TR4W did not start is running: no second copy');
   CheckTrue(DigitalLaunchDecision('mmtty.exe', '', False, True) = dlForeignMmttyRunning,
             'an empty engine is MMTTY');
   CheckTrue(DigitalLaunchDecision('', 'MMTTY', False, True) = dlNothing,
             'no path: nothing, even with another MMTTY about');
   CheckTrue(DigitalLaunchDecision('fldigi.exe', 'FLDIGI', False, True) = dlStartFldigi,
             'a foreign-MMTTY answer never changes fldigi''s decision');
end;

procedure TDigitalProgramTests.Test_TheProgramNameMatch;
begin
   BeginTest('a running process is the configured program by its file name');
   CheckTrue(ProgramNameMatches('MMTTY.EXE', 'C:\Ham\MMTTY\mmtty.exe'),
             'case and folders do not matter');
   CheckTrue(ProgramNameMatches('mmtty.exe', 'mmtty.exe'),
             'a bare name matches');
   CheckFalse(ProgramNameMatches('mmtty64.exe', 'C:\Ham\MMTTY\mmtty.exe'),
              'a different file name is another program');
   CheckFalse(ProgramNameMatches('notmmtty.exe', 'mmtty.exe'),
              'only the whole file name matches');
   CheckFalse(ProgramNameMatches('mmtty.exe', ''),
              'no configured program matches nothing');
   CheckFalse(ProgramNameMatches('mmtty.exe', 'C:\Ham\MMTTY\'),
              'a folder names no file');
end;

procedure TDigitalProgramTests.Test_TheOldMemberIsReadAsAnAlias;
var
   s: TR4WSettings;
   saved: TJSONObject;
   savedText: string;

   procedure Load(const aText: string);
   var
      obj: TJSONObject;
   begin
      obj := TJSONObject(TJSONObject.ParseJSONValue(aText));
      CheckTrue(obj <> nil, 'the fixture must parse');
      try
         s.FromJSON(obj);
      finally
         obj.Free;
      end;
   end;

begin
   BeginTest('Mmtty.Engine is read as Digital.ProgramPath, and not written back');

   (* The old member only: it is carried. *)
   s := TR4WSettings.Create;
   try
      Load('{"Mmtty":{"Engine":"C:\\Ham\\MMTTY\\mmtty.exe"}}');
      CheckEquals('C:\Ham\MMTTY\mmtty.exe', s.Digital.ProgramPath,
                  'the old member fills an empty ProgramPath');
      saved := s.ToJSON;
      try
         savedText := saved.AsJSON;
      finally
         saved.Free;
      end;
      CheckTrue(Pos('"Mmtty"', savedText) = 0, 'the next save writes no Mmtty group');
      CheckTrue(Pos('"ProgramPath"', savedText) > 0, 'it writes the new member');
   finally
      s.Free;
   end;

   (* The new member only. *)
   s := TR4WSettings.Create;
   try
      Load('{"Digital":{"ProgramPath":"C:\\radio\\fldigi.exe"}}');
      CheckEquals('C:\radio\fldigi.exe', s.Digital.ProgramPath, 'the new member');
   finally
      s.Free;
   end;

   (* Both: the new one wins. *)
   s := TR4WSettings.Create;
   try
      Load('{"Digital":{"ProgramPath":"C:\\radio\\fldigi.exe"},'
           + '"Mmtty":{"Engine":"C:\\Ham\\MMTTY\\mmtty.exe"}}');
      CheckEquals('C:\radio\fldigi.exe', s.Digital.ProgramPath,
                  'the new member wins over the old');
   finally
      s.Free;
   end;

   (* An old member that is not a string is not carried. *)
   s := TR4WSettings.Create;
   try
      Load('{"Mmtty":{"Engine":42}}');
      CheckEquals('', s.Digital.ProgramPath, 'a non-string old member is ignored');
   finally
      s.Free;
   end;
end;

procedure TDigitalProgramTests.Test_TheOldNameStillWorks;
var
   s: TR4WSettings;
   value: string;
begin
   BeginTest('MMTTY ENGINE still sets the digital program by name');
   s := TR4WSettings.Create;
   try
      CheckTrue(s.OwnsCommand('DIGITAL PROGRAM PATH'), 'the primary name');
      CheckTrue(s.OwnsCommand('MMTTY ENGINE'), 'the former name, for config files');
      CheckTrue(s.TrySetByCommand('MMTTY ENGINE', 'C:\radio\fldigi.exe'),
                'a config line under the old name');
      CheckEquals('C:\radio\fldigi.exe', s.Digital.ProgramPath, 'lands on the new property');
      CheckTrue(s.TryGetByCommand('DIGITAL PROGRAM PATH', value), 'read by the new name');
      CheckEquals('C:\radio\fldigi.exe', value, 'the same value');
   finally
      s.Free;
   end;
end;

procedure TDigitalProgramTests.Test_TheLauncherStartsNothingItNeedNot;
var
   savedProbe: TFldigiAnsweringProbe;
begin
   BeginTest('the launcher: no path starts nothing, a running fldigi is used');
   savedProbe := FldigiAnsweringProbe;
   FldigiAnsweringProbe := StubAnswering;
   try
      GProbeCalls := 0;
      CheckTrue(LaunchDigitalProgramFor('', DIGITAL_ENGINE_FLDIGI, '127.0.0.1', 7362) = dlNothing,
                'empty path: nothing');
      CheckTrue(LaunchDigitalProgramFor('  ', DIGITAL_ENGINE_MMTTY, '127.0.0.1', 7362) = dlNothing,
                'a blank path is empty too');
      CheckEquals(0, GProbeCalls, 'and no probe either');

      CheckTrue(LaunchDigitalProgramFor('C:\radio\fldigi.exe', DIGITAL_ENGINE_FLDIGI,
                                        '127.0.0.1', 7362) = dlAlreadyRunning,
                'fldigi answering: not started again');
      CheckEquals(1, GProbeCalls, 'asked once');
   finally
      FldigiAnsweringProbe := savedProbe;
   end;
end;

procedure TDigitalProgramTests.Test_ThePreferencesRowIsOnTheMmttyPage;
var
   lines: TStringList;
   text, page: string;
   p, q: integer;
begin
   BeginTest('Preferences: the Digital program row is on the MMTTY page');
   lines := TStringList.Create;
   try
      lines.LoadFromFile(AnsiString(ExpandFileName(ExtractFilePath(ParamStr(0)) +
                         '..' + PathDelim + '..' + PathDelim + 'src' + PathDelim +
                         'ui' + PathDelim + 'lcl' + PathDelim + 'uPrefsForm.lfm')));
      text := lines.Text;
   finally
      lines.Free;
   end;
   p := Pos('object layMMTTY: TPanel', text);
   CheckTrue(p > 0, 'uPrefsForm.lfm has the MMTTY page');
   q := Pos('object layCluster: TPanel', text);
   CheckTrue(q > p, 'and the page after it');
   page := Copy(text, p, q - p);
   CheckTrue(Pos('object edtMMTTYEngine: TEdit', page) > 0, 'the path box is on it');
   CheckTrue(Pos('Caption = ''Digital program:''', page) > 0,
             'labelled Digital program');

   lines := TStringList.Create;
   try
      lines.LoadFromFile(AnsiString(ExpandFileName(ExtractFilePath(ParamStr(0)) +
                         '..' + PathDelim + '..' + PathDelim + 'src' + PathDelim +
                         'ui' + PathDelim + 'lcl' + PathDelim + 'uPrefsForm.pas')));
      text := lines.Text;
   finally
      lines.Free;
   end;
   CheckTrue(Pos('ApplyIfChanged(''DIGITAL PROGRAM PATH''', text) > 0,
             'the box saves DIGITAL PROGRAM PATH, the primary name');
   CheckTrue(Pos('ApplyIfChanged(''MMTTY ENGINE''', text) = 0,
             'not the former name');
end;

procedure TDigitalProgramTests.RunAllTests;
begin
   Test_TheArgumentsPerEngine;
   Test_TheLaunchDecision;
   Test_TheProgramNameMatch;
   Test_TheOldMemberIsReadAsAnAlias;
   Test_TheOldNameStillWorks;
   Test_TheLauncherStartsNothingItNeedNot;
   Test_ThePreferencesRowIsOnTheMmttyPage;
end;

end.
