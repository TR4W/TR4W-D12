unit uWRLLogSwitch;
{$I tr4w.inc}

(* WRL REAL-TIME UPLOAD BELONGS TO ONE CONTEST LOG (NY4I, 2026-12-20).

  A WRL definition names ONE logbook, and a contest log is meant for one
  logbook. After a night of testing a different contest, every QSO went into
  the wrong WRL logbook. So when the contest log opened at start-up is not the
  one that was last open, every active WRL definition is switched OFF, the
  operator is told once, and turning it on again is a deliberate act.

  WRL ONLY (not Cloudlog, Club Log, DXKeeper ...): those are not tied to a
  logbook in this way.

  THE "LAST LOG" IS NOT A NEW SETTING. uProgramMain already records the
  contest file of every start in settings\tr4w.json (SetLatestConfigFile,
  `latestConfigFile`, written AFTER the external logger step and never by a
  headless run), so at the moment the external loggers are started that value
  is still the PREVIOUS session's. Nothing is stored here.

  This unit holds the rule and the one store-level step, with no program
  globals, so both can be tested. *)

interface

uses
   uExternalLoggerConfig;

(* THE RULE. aHasActiveWrl: some WRL definition is active. aLast is the
  contest file recorded by the previous start ('' on a first run, which adopts
  silently); aCur is the file open now. Same-file is the open-log comparison
  (uOpenLogRelaunch.IsSameLogFile: full path, case by the platform). An empty
  aCur is "unknown", never a different log. *)
function WrlShouldTurnOff(aHasActiveWrl: boolean;
   const aLast, aCur: string): boolean;

(* Is any ACTIVE definition a WRL one? *)
function HasActiveWrl(const aConfig: TExternalLoggerConfig): boolean;

(* Switch every active WRL definition off; returns how many. Other providers
  stay as they are. The caller saves the configuration. *)
function TurnOffActiveWrl(const aConfig: TExternalLoggerConfig): integer;

implementation

uses
   Classes, SysUtils, uOpenLogRelaunch;

const
   WRL_PROVIDER_ID = 'WRL';

function IsWrlDefinition(const aDefinition: TExternalLoggerDefinition): boolean;
begin
   Result := (aDefinition <> nil) and
             (UpperCase(Trim(aDefinition.ProviderId)) = WRL_PROVIDER_ID);
end;

function WrlShouldTurnOff(aHasActiveWrl: boolean;
   const aLast, aCur: string): boolean;
begin
   Result := aHasActiveWrl and
             (aLast <> '') and
             (aCur <> '') and
             (not IsSameLogFile(aLast, aCur));
end;

function HasActiveWrl(const aConfig: TExternalLoggerConfig): boolean;
var
   id: AnsiString;
begin
   Result := False;
   for id in aConfig.ActiveIds do
      begin
      if IsWrlDefinition(aConfig.Find(string(id))) then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

function TurnOffActiveWrl(const aConfig: TExternalLoggerConfig): integer;
var
   ids: TStringList;
   i: integer;
begin
   Result := 0;
   (* A COPY: SetActive edits ActiveIds while it is walked. *)
   ids := TStringList.Create;
   try
      ids.Assign(aConfig.ActiveIds);
      for i := 0 to ids.Count - 1 do
         begin
         if IsWrlDefinition(aConfig.Find(string(ids[i]))) then
            begin
            aConfig.SetActive(string(ids[i]), False);
            Inc(Result);
            end;
         end;
   finally
      ids.Free;
   end;
end;

end.
