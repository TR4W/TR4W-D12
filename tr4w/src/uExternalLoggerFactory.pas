unit uExternalLoggerFactory;
{$I tr4w.inc}

{
  External Logger Factory Pattern Implementation

  Purpose: Centralized creation of external logger instances based on logger type

  Usage:
    var logger: TExternalLoggerService;
    logger := TExternalLoggerFactory.CreateLogger(lt_DXKeeper, 'localhost', 52001, @MyProcessMsg);
}

interface

uses
   uExternalLoggerBase, uExternalLoggerService, uExternalLogger,
   uExternalLoggerConfig, SysUtils;

type
   TExternalLoggerFactory = class
   private
      class function LoggerTypeToString(loggerType: ExternalLoggerType): string;
   public
      class function CreateLogger(loggerType: ExternalLoggerType;
                                   address: string;
                                   port: integer;
                                   msgCallback: TProcessMsgRef): TExternalLoggerService; overload;
      class function CreateLogger(const aDefinition: TExternalLoggerDefinition;
         aComputerId: AnsiChar): TExternalLoggerService; overload;
      class function GetSupportedLoggers: string;
      class function IsLoggerSupported(loggerType: ExternalLoggerType): boolean;
      (* THE CONFIG-FILE TOKEN FOR A TYPE, AND BACK.

        The settings model holds a STRING and knows nothing about what logger
        programs exist -- see ExternalLogger.LoggerType. This is where the two
        meet, and it is the only place: ExternalLoggerTypeSA is the same array
        the config parser used to match against.

        An unknown token answers lt_NoExternalLogger rather than raising: a
        settings file from a later build naming a logger this one does not
        have should leave the feature off, not stop the program. *)
      class function TokenToLoggerType(const aToken: string): ExternalLoggerType;
      class function LoggerTypeToToken(loggerType: ExternalLoggerType): string;
   end;

(*
  START THE EXTERNAL LOGGER, IF THE OPERATOR ASKED FOR ONE.

  THE CALLER SAYS NOTHING ABOUT LOGGER TYPES. NY4I, 2026-09-13: the main code
  should "just call the external logger and if the factory is not set, it would
  simply return" -- so this reads the setting, and a token of NONE, an unknown
  token or a disabled logger all mean the same thing here: return, quietly.

  It is a plain procedure rather than another class function because there is
  nothing to choose: the answer is in the settings.
*)
   EExternalLoggerFactoryException = class(Exception);

procedure StartExternalLoggerFromSettings;

(* True ONCE if StartExternalLoggerFromSettings switched WRL off because a
  different contest log is open; the caller tells the operator after the main
  window exists. *)
function TakeWrlSwitchedOffNotice: boolean;

(* APPLY A SAVED CONFIGURATION TO THE RUNNING LOGGERS (issues 233 and 511),
   main thread, called by Preferences after the file is written. Starts a
   service for an added or re-addressed definition, retires one nobody names,
   switches each destination on or off, sets the delivery order and hands over
   changed settings (TExternalLoggers.ApplyConfiguration), then starts the
   delivery of any destination just switched on so its pending outbox resumes
   now rather than at the next QSO (a refreshed one resumes when the old
   worker has left). Returns how many switched-on definitions are NOT being
   served as saved (could not be started, or kept an old key); no restart is
   needed for anything else. *)
function ApplyExternalLoggerConfiguration(const aConfig: TExternalLoggerConfig): integer;

implementation

uses
   Log4D, uWRLExternalLogger, uClubLogExternalLogger, uCloudlogExternalLogger,
   uQRZExternalLogger, uACLogExternalLogger, uLogStore,
   uExternalLoggerRegistry, uExternalLoggers, uExternalLoggerMigration,
   uRadioConfigStore, uTR4WConfigFile, uWRLLogSwitch,
   utils_text,        (* CharBufferText *)
   VC,                (* tSilentExport, TR4W_CFG_FILENAME *)
   MainUnit,         (* externalLogger -- the process-wide instance *)
   uSettingsModel;    (* Settings.ExternalLogger, and the vocabulary *)

var
   logger: TLogLogger;
   (* Set by StartExternalLoggerFromSettings when it switched WRL off; read
     once by TakeWrlSwitchedOffNotice. *)
   gWrlSwitchedOff: boolean = False;

function TakeWrlSwitchedOffNotice: boolean;
begin
   Result := gWrlSwitchedOff;
   gWrlSwitchedOff := False;
end;

class function TExternalLoggerFactory.CreateLogger(
   const aDefinition: TExternalLoggerDefinition;
   aComputerId: AnsiChar): TExternalLoggerService;
begin
   Result := CreateExternalLogger(aDefinition, aComputerId);
end;

class function TExternalLoggerFactory.CreateLogger(loggerType: ExternalLoggerType;
                                                    address: string;
                                                    port: integer;
                                                    msgCallback: TProcessMsgRef): TExternalLoggerService;
var
   definition: TExternalLoggerDefinition;
begin
   definition := TExternalLoggerDefinition.Create;
   try
      definition.ProviderId := LoggerTypeToToken(loggerType);
      definition.Name := LoggerTypeToString(loggerType);
      definition.Address := address;
      definition.Port := port;
      Result := CreateExternalLogger(definition, Settings.Computer.Id);
   finally
      definition.Free;
   end;
end;

class function TExternalLoggerFactory.LoggerTypeToString(loggerType: ExternalLoggerType): string;
begin
   case loggerType of
      lt_NoExternalLogger:  Result := 'None';
      lt_DXKeeper:          Result := 'DXKeeper';
      lt_ACLog:             Result := 'ACLog';
      lt_HRD:               Result := 'Ham Radio Deluxe';
      lt_WRL:               Result := 'World Radio League';
   else
      Result := 'Unknown';
   end;
end;

class function TExternalLoggerFactory.TokenToLoggerType(
   const aToken: string): ExternalLoggerType;
var
   t: ExternalLoggerType;
   wanted: string;
begin
   Result := lt_NoExternalLogger;
   wanted := UpperCase(Trim(aToken));
   for t := Low(ExternalLoggerType) to High(ExternalLoggerType) do
      begin
      if wanted = UpperCase(ExternalLoggerTypeSA[t]) then
         begin
         Result := t;
         Exit;
         end;
      end;
end;

class function TExternalLoggerFactory.LoggerTypeToToken(
   loggerType: ExternalLoggerType): string;
begin
   Result := ExternalLoggerTypeSA[loggerType];
end;

class function TExternalLoggerFactory.GetSupportedLoggers: string;
var
   i: integer;
begin
   Result := 'Supported external loggers:';
   for i := 0 to ExternalLoggerProviderCount - 1 do
      begin
      Result := Result + #13#10 + '  - ' + ExternalLoggerRegistration(i).DisplayName;
      end;
end;

class function TExternalLoggerFactory.IsLoggerSupported(loggerType: ExternalLoggerType): boolean;
var
   registration: TExternalLoggerRegistration;
begin
   Result := FindExternalLoggerRegistration(LoggerTypeToToken(loggerType), registration);
end;

(* HOW A SAVED DEFINITION BECOMES A SERVICE AFTER START-UP (issue 511): the
   composite's builder. Main thread. *)
function BuildServiceForDefinition(
   const aDefinition: TExternalLoggerDefinition): TExternalLoggerService;
begin
   Result := TExternalLoggerFactory.CreateLogger(aDefinition, Settings.Computer.Id);
end;

procedure StartExternalLoggerFromSettings;
var
   store: TRadioConfigStore;
   manager: TExternalLoggers;
   error, cur: string;
   count: integer;
begin
   if externalLogger <> nil then
      begin
      Exit;
      end;
   store := TRadioConfigStore.Create;
   manager := TExternalLoggers.Create;
   manager.Builder := BuildServiceForDefinition;
   try
      if FileExists(TR4WConfigFileName) and
         not store.LoadFromFile(TR4WConfigFileName, error) then
         begin
         logger.Error('External logger settings could not be loaded; delivery is disabled');
         Exit;
         end;
      if store.ExternalLoggers.Error <> '' then
         begin
         logger.Error('External logger settings are invalid; delivery is disabled');
         Exit;
         end;
      if SeedExternalLoggers(store.ExternalLoggers, Settings.ExternalLogger) then
         begin
         SaveConfig(TR4WConfigFileName, store, nil);
         end;
      (* WRL IS SPECIFIC TO ONE CONTEST LOG (NY4I, 2026-12-20). TR4W_CFG_FILENAME
        is known here (the contest file was chosen well above), and
        store.LatestConfigFile is still the PREVIOUS start's file:
        uProgramMain records this start's only after the main window exists.
        A headless run (/EXPORT, /IMPORT, /RESCORE) neither rewrites the
        settings nor speaks. See uWRLLogSwitch. *)
      cur := CharBufferText(TR4W_CFG_FILENAME);
      if (not tSilentExport) and
         WrlShouldTurnOff(HasActiveWrl(store.ExternalLoggers),
                          store.LatestConfigFile, cur) then
         begin
         count := TurnOffActiveWrl(store.ExternalLoggers);
         SaveConfig(TR4WConfigFileName, store, nil);
         gWrlSwitchedOff := True;
         logger.Warn('[WRL] a different contest log is open (%s, last was %s): ' +
                     '%d WRL real-time upload definition(s) switched off',
                     [cur, store.LatestConfigFile, count]);
         end;
      (* THE SAME ROUTINE AS A SAVE (issue 511): every saved definition gets a
         service (an inactive one owns no worker), and one that cannot be built
         is remembered with its reason so the status says "Not sending". *)
      manager.ApplyConfiguration(store.ExternalLoggers);
      externalLogger := manager;
      manager := nil;
   finally
      manager.Free;
      store.Free;
   end;
end;

function ApplyExternalLoggerConfiguration(const aConfig: TExternalLoggerConfig): integer;
begin
   Result := 0;
   if externalLogger = nil then
      begin
      (* Start-up built no service (the settings file could not be read): a
         switched-on definition is not being served, and the status says so
         (QueryExternalLoggerState). *)
      Result := aConfig.ActiveIds.Count;
      Exit;
      end;
   Result := externalLogger.ApplyConfiguration(aConfig);
   LogStoreStartExternalDelivery;
end;

(* The vocabulary the settings model offers and refuses by -- the subsystem's
  own array, passed BY NAME.

  By name rather than built here, because Lint-SpellingTables finds a table
  through the identifier at the registration. A list assembled in a loop is a
  list that lint cannot check, and building one cost four spellings their
  guard before this was written the other way. *)
procedure PublishLoggerVocabulary;
begin
   RegisterSettingAllowedValues('ExternalLogger.LoggerType',
                                ExternalLoggerTypeSA);
end;

initialization
   logger := TLogLogger.GetLogger('uExternalLoggerFactory');
   logger.Info('External Logger Factory initialized');
   PublishLoggerVocabulary;

finalization
   logger.Info('External Logger Factory finalized');

end.
