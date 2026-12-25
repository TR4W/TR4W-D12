unit uStartupArgs;

(* WHAT THE COMMAND LINE ASKS FOR, as pure functions over an argument list, so
  the unit tests can pin them.

  WHY --unattended EXISTS (NY4I, 2026-11-26). A script ran /IMPORTLOG from Git
  Bash, which rewrote the switch into "C:/Program Files/Git/IMPORTLOG".  TR4W
  did not recognise it, started as for an operator, asked whether to download a
  country file, and waited from 06:34 until NY4I came in.

  --unattended says "nobody is here": the command line must name a job that ends
  the program by itself, or TR4W exits at once with EXITCODE_UNATTENDED.  Being
  spelled with two dashes it is not rewritten as a path by Git Bash, so it still
  arrives when the argument beside it has been mangled.

  IT IS NOT tSilentExport.  That flag means "do not ask, carry on with the
  default"; this one means "if the job cannot finish by itself, stop". *)

{$IFDEF FPC}{$MODE Delphi}{$MODESWITCH UnicodeStrings}{$ENDIF}

interface

type
   TStartupArgs = array of string;

const
   SWITCH_UNATTENDED = '--unattended';

   (* A DEVELOPER'S OVERRIDE OF THE WORLD RADIO LEAGUE API ADDRESS, so TR4W can
     be pointed at a mock server (NY4I, 2026-12-22: command line ONLY -- never
     a setting, never in Preferences, never persisted). Both `--wrl-api <url>`
     and `--wrl-api=<url>`. *)
   SWITCH_WRL_API = '--wrl-api';

   (* A TESTER'S OVERRIDE OF THE WINKEYER'S PORT: `--winkeyer-test-port <number>`
     connects the WinKeyer to a test program on this computer (NY4I, 2026-12-25;
     uWinKeyerTestPort). The command line ONLY, as --wrl-api is. *)
   SWITCH_WINKEYER_TEST_PORT = '--winkeyer-test-port';

(* ParamStr(1)..ParamStr(ParamCount). *)
function CommandLineStartupArgs: TStartupArgs;

(* Was --wrl-api given?  True with its value ('' when the value is missing, which
  the caller refuses as an invalid address).  The first one wins. *)
function WrlApiOverrideOf(const aArgs: array of string;
                          out aValue: string): boolean;

(* The same for --winkeyer-test-port. The value is as typed: uWinKeyerTestPort
  refuses one that is no port number. *)
function WinKeyerTestPortOf(const aArgs: array of string;
                            out aValue: string): boolean;

function ArgumentsRequestUnattended(const aArgs: array of string): boolean;

(* The arguments without --unattended, --settings, --lang, --wrl-api and
  --winkeyer-test-port (and the values the last four take).  The headless jobs are read BY POSITION -- the contest file,
  then /EXPORT -- so a switch that may be written anywhere must not move them. *)
function PositionalArguments(const aArgs: array of string): TStartupArgs;

(* The 1-based positional argument, '' past the end: ParamStr over
  PositionalArguments. *)
function PositionalArgumentOf(const aArgs: array of string;
                              aIndex: integer): string;
function PositionalArgument(aIndex: integer): string;

(* IS THIS ARGUMENT A SWITCH RATHER THAN A FILE?  A leading '-' is.  A leading
  '/' is only when nothing after it looks like a path -- no second '/' and no
  '.' -- because on Linux and macOS every full path starts with '/', and a
  contest file given that way was being ignored (2026-12-04). *)
function IsSwitchArgument(const aArg: string): boolean;

(* The contest file: the first argument that is neither a switch nor the value
  of --settings or --lang.  '' when there is none. *)
function ContestFileArgumentOf(const aArgs: array of string): string;

(* The file named after /IMPORT, wherever /IMPORT stands, or ''. *)
function ImportFileOf(const aArgs: array of string): string;

(* A headless switch has no operator, so nothing may open a dialog.  Asked of
  every argument: an earlier version asked ParamStr(2) alone, and `tr4w.exe
  /EXPORT` started an interactive session. *)
function IsHeadlessSwitch(const aArg: string): boolean;
function ArgumentsHaveHeadlessSwitch(const aArgs: array of string): boolean;

(* True when this command line names a job TR4W will do and then exit -- each
  one tested at the position uProgramMain reads it from. *)
function ArgumentsNameAHeadlessJob(const aArgs: array of string): boolean;

implementation

uses
   SysUtils;

function CommandLineStartupArgs: TStartupArgs;
var
   i: integer;
begin
   SetLength(Result, ParamCount);
   for i := 1 to ParamCount do
      begin
      Result[i - 1] := ParamStr(i);
      end;
end;

(* `<switch> <value>` or `<switch>=<value>`; the first one wins. *)
function SwitchValueOf(const aArgs: array of string;
                       const aSwitch: string;
                       out aValue: string): boolean;
var
   i: integer;
   arg: string;
begin
   Result := False;
   aValue := '';
   for i := Low(aArgs) to High(aArgs) do
      begin
      arg := aArgs[i];
      if UnicodeSameText(Copy(arg, 1, Length(aSwitch) + 1), aSwitch + '=') then
         begin
         aValue := Copy(arg, Length(aSwitch) + 2, MaxInt);
         Result := True;
         Exit;
         end;
      if UnicodeSameText(arg, aSwitch) then
         begin
         Result := True;
         if i < High(aArgs) then
            begin
            aValue := aArgs[i + 1];
            end;
         Exit;
         end;
      end;
end;

function WrlApiOverrideOf(const aArgs: array of string;
                          out aValue: string): boolean;
begin
   Result := SwitchValueOf(aArgs, SWITCH_WRL_API, aValue);
end;

function WinKeyerTestPortOf(const aArgs: array of string;
                            out aValue: string): boolean;
begin
   Result := SwitchValueOf(aArgs, SWITCH_WINKEYER_TEST_PORT, aValue);
end;

function ArgumentsRequestUnattended(const aArgs: array of string): boolean;
var
   i: integer;
begin
   Result := False;
   for i := Low(aArgs) to High(aArgs) do
      begin
      if UnicodeSameText(aArgs[i], SWITCH_UNATTENDED) then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

function PositionalArguments(const aArgs: array of string): TStartupArgs;
var
   i, count: integer;
   arg: string;
begin
   SetLength(Result, Length(aArgs));
   count := 0;
   i := Low(aArgs);
   while i <= High(aArgs) do
      begin
      arg := aArgs[i];
      Inc(i);

      if UnicodeSameText(arg, '--settings') or UnicodeSameText(arg, '--lang')
         or UnicodeSameText(arg, '-l') or UnicodeSameText(arg, SWITCH_WRL_API)
         or UnicodeSameText(arg, SWITCH_WINKEYER_TEST_PORT) then
         begin
         Inc(i);        // the value after it
         Continue;
         end;

      if UnicodeSameText(arg, SWITCH_UNATTENDED)
         or (Pos('--settings=', LowerCase(arg)) = 1)
         or (Pos('--lang=', LowerCase(arg)) = 1)
         or (Pos(SWITCH_WRL_API + '=', LowerCase(arg)) = 1)
         or (Pos(SWITCH_WINKEYER_TEST_PORT + '=', LowerCase(arg)) = 1) then
         begin
         Continue;
         end;

      Result[count] := arg;
      Inc(count);
      end;
   SetLength(Result, count);
end;

function PositionalArgumentOf(const aArgs: array of string;
                              aIndex: integer): string;
var
   positional: TStartupArgs;
begin
   Result := '';
   positional := PositionalArguments(aArgs);
   if (aIndex >= 1) and (aIndex <= Length(positional)) then
      begin
      Result := positional[aIndex - 1];
      end;
end;

function PositionalArgument(aIndex: integer): string;
begin
   Result := PositionalArgumentOf(CommandLineStartupArgs, aIndex);
end;

function IsSwitchArgument(const aArg: string): boolean;
var
   rest: string;
begin
   Result := False;
   if aArg = '' then
      begin
      Exit;
      end;
   if aArg[1] = '-' then
      begin
      Result := True;
      Exit;
      end;
   if aArg[1] = '/' then
      begin
      rest := Copy(aArg, 2, MaxInt);
      Result := (Pos('/', rest) = 0) and (Pos('.', rest) = 0);
      end;
end;

function ContestFileArgumentOf(const aArgs: array of string): string;
var
   positional: TStartupArgs;
   i: integer;
begin
   Result := '';
   positional := PositionalArguments(aArgs);
   for i := 0 to Length(positional) - 1 do
      begin
      if (positional[i] <> '') and (not IsSwitchArgument(positional[i])) then
         begin
         Result := positional[i];
         Exit;
         end;
      end;
end;

function ImportFileOf(const aArgs: array of string): string;
var
   positional: TStartupArgs;
   i: integer;
begin
   Result := '';
   positional := PositionalArguments(aArgs);
   for i := 0 to Length(positional) - 2 do
      begin
      if UnicodeSameText(positional[i], '/IMPORT') then
         begin
         Result := positional[i + 1];
         Exit;
         end;
      end;
end;

function IsHeadlessSwitch(const aArg: string): boolean;
begin
   (* /FIELDCHECK is deliberately absent: it halts before any of this and never
     reaches a contest file. *)
   Result := UnicodeSameText(aArg, '/EXPORT') or
             UnicodeSameText(aArg, '/RESCORE') or
             UnicodeSameText(aArg, '/IMPORT') or
             UnicodeSameText(aArg, '/IMPORTLOG') or
             UnicodeSameText(aArg, '/MATRIX') or
             UnicodeSameText(aArg, '/MATRIXLIST') or
             UnicodeSameText(aArg, '/ENTERQSO') or
             UnicodeSameText(aArg, '/NEWCONTESTPROMPTS');
end;

function ArgumentsHaveHeadlessSwitch(const aArgs: array of string): boolean;
var
   i: integer;
begin
   Result := False;
   for i := Low(aArgs) to High(aArgs) do
      begin
      if IsHeadlessSwitch(aArgs[i]) then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

function ArgumentsNameAHeadlessJob(const aArgs: array of string): boolean;
var
   first, second: string;
begin
   first  := PositionalArgumentOf(aArgs, 1);
   second := PositionalArgumentOf(aArgs, 2);
   Result := UnicodeSameText(first, '/IMPORTLOG') or
             UnicodeSameText(first, '/MATRIXLIST') or
             UnicodeSameText(first, '/NEWCONTESTPROMPTS') or
             UnicodeSameText(first, '/FIELDCHECK') or
             UnicodeSameText(second, '/EXPORT') or
             UnicodeSameText(second, '/RESCORE') or
             UnicodeSameText(second, '/MATRIX') or
             UnicodeSameText(second, '/ENTERQSO') or
             (ImportFileOf(aArgs) <> '');
end;

end.
