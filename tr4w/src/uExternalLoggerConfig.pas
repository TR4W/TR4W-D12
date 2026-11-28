unit uExternalLoggerConfig;
{$I tr4w.inc}

interface

uses
   Classes, SysUtils, Generics.Collections, uJSON;

const
   LF_ADDRESS      = 'address';
   LF_PORT         = 'port';
   LF_URL          = 'url';
   LF_ACCOUNT      = 'account';
   LF_LOGBOOK      = 'logbook';
   LF_LOGBOOK_NAME = 'logbookName';
   LF_API_KEY      = 'apiKey';
   LF_PASSWORD     = 'password';
   (* The destination's own "verify the server's certificate" choice (issue
      256). A boolean field: FieldText reads '1' or '0'. *)
   LF_VERIFY_SERVER = 'verifyServer';
   (* "ALLOW INSECURE (PLAIN HTTP)" for this destination. A boolean field:
      FieldText reads '1' or '0'. Off by default; see
      TExternalLoggerDefinition.AllowInsecure. *)
   LF_ALLOW_INSECURE = 'allowInsecure';
   (* DXKeeper's port: what the legacy single-logger setting defaulted to and
      what a new definition starts with. *)
   DXKEEPER_DEFAULT_PORT = 52001;

type
   TExternalLoggerDefinition = class
   public
      Id, Name, ProviderId: string;
      Address, URL, Account, Logbook: string;
      (* The chosen logbook's NAME, for display only. Logbook holds the id.
         It is NOT part of DestinationFingerprint: renaming a logbook on the
         provider's side must not park the backlog. *)
      LogbookName: string;
      (* THE ADDRESS THE 'Open site' BUTTON OPENS (issue 356). Empty means the
         provider's default (uExternalLoggerActions.EffectiveSiteUrl). Display
         only, like LogbookName: it is in neither DestinationFingerprint nor
         SettingsStamp, so changing it parks nothing and needs no restart. *)
      SiteURL: string;
      ApiKey, Password: string;
      Port: integer;
      LegacyWRL: boolean;
      LegacySecretPending: boolean;
      ApiKeyProtected, PasswordProtected: boolean;
      (* VERIFY THE SERVER'S CERTIFICATE FOR THIS DESTINATION (issue 256).
         True by default and for a definition saved before the field existed
         (a missing value reads True). It only ever LOWERS what the global
         network.verifyServerCertificates master allows, and matters only for
         an https:// destination. It is in SettingsStamp (a changed choice is a
         connection-setting change, issue 233) and NOT in DestinationFingerprint
         (the queue must not park when the operator ticks a box). *)
      VerifyServer: boolean;
      (* THE OPERATOR ACCEPTS A PLAIN http:// ADDRESS for this destination, with
         the key and the contacts travelling unencrypted. FALSE by default and
         for a definition saved before the field existed: the shared HTTP layer
         refuses http:// unless the caller says so (THttpRequest.AllowInsecure),
         and only a provider that declares the box (Cloudlog / Wavelog) can
         say so. Like VerifyServer it is in SettingsStamp (a running service
         takes the change at Save, issue 393) and NOT in DestinationFingerprint
         (ticking a box must not park the queue). *)
      AllowInsecure: boolean;
      constructor Create;
      procedure Assign(const aOther: TExternalLoggerDefinition);
      function DeliveryId: string;
      function DestinationFingerprint: string;
      (* EVERYTHING A RUNNING SERVICE WAS BUILT FROM (issue 233): the provider
         and every field the provider reads, secrets included, as a hash so
         no secret is kept. Name and LogbookName are display only and are out.
         DeliveryId is NOT this: it names the durable queue and must not move
         when a key is replaced. The composite compares the stamp it was
         started with to the saved definition's; a difference means the
         running service holds old settings, which it either takes in place
         (TExternalLoggerService.RefreshSettings) or keeps until a restart. *)
      function SettingsStamp: string;
      (* The editor and the provider field descriptors address a setting by
         key (the LF_ constants below). An unknown key reads '' and writes
         nothing. A secret is read and written like any other value here;
         the caller decides what to show. *)
      function FieldText(const aKey: string): string;
      procedure SetFieldText(const aKey, aValue: string);
      function ToJSON: TJSONObject;
      procedure LoadJSON(const aObject: TJSONObject);
   end;

   TExternalLoggerConfig = class
   private
      FDefinitions: TObjectList<TExternalLoggerDefinition>;
      FActive: TStringList;
      FPresent: boolean;
      FError: string;
      procedure ReadJSON(const aRoot: TJSONObject);
   public
      constructor Create;
      destructor Destroy; override;
      procedure Clear;
      procedure Assign(const aOther: TExternalLoggerConfig);
      function Find(const aId: string): TExternalLoggerDefinition;
      function IndexOfId(const aId: string): integer;
      (* ActivePosition is the delivery position, 1 = first; 0 = not active.
         "Send new QSOs" and "Order" are this one fact, not two. *)
      function ActivePosition(const aId: string): integer;
      (* Activating appends to the delivery order; an already-active
         definition keeps its place. *)
      procedure SetActive(const aId: string; aActive: boolean);
      (* The order a view shows: active in delivery order, then the rest in
         definition order. *)
      procedure DisplayOrder(const aIds: TStrings);
      (* aIds is the order a view now shows. Definitions follow it, and
         ActiveIds becomes the active subset in that order. Ids the view does
         not name keep their relative order after the named ones. Returns
         whether anything changed. *)
      function ApplyOrder(const aIds: TStrings): boolean;
      (* Removal leaves the vault and any queued deliveries alone; queued rows
         stay in the contest log and are not redirected (design doc). *)
      procedure RemoveDefinition(const aId: string);
      function NewDefinitionName: string;
      function Validate(out aError: string): boolean;
      procedure LoadJSON(const aRoot: TJSONObject);
      procedure SaveJSON(const aRoot: TJSONObject);
      property Definitions: TObjectList<TExternalLoggerDefinition> read FDefinitions;
      property ActiveIds: TStringList read FActive;
      property Present: boolean read FPresent write FPresent;
      property Error: string read FError;
   end;

implementation

uses
   uKeychain, uKeychainJSON, uSHA256, uDefinitionId;

function SecretName(const aId, aField: string): string;
begin
   Result := 'ExternalLoggers/' + aId + '/' + aField;
end;

constructor TExternalLoggerDefinition.Create;
begin
   inherited Create;
   Id := NewDefinitionId;
   VerifyServer := True;
end;

function TExternalLoggerDefinition.DeliveryId: string;
begin
   (* Credentials/name/order are not destination identity. Changing an endpoint
      leaves its old outbox parked rather than replaying it to another server. *)
   Result := ProviderId + '/' + Id + '/' + DestinationFingerprint;
end;

function TExternalLoggerDefinition.DestinationFingerprint: string;
begin
   Result := string(SHA256OfBytes(UTF8Encode(URL + #0 + LowerCase(Trim(Address)) +
      #0 + string(IntToStr(Port)) + #0 + Account + #0 + Logbook)));
end;

function TExternalLoggerDefinition.SettingsStamp: string;
var
   text: string;
begin
   text := ProviderId + #0 + URL + #0 +
      LowerCase(Trim(Address)) + #0 + string(IntToStr(Port)) + #0 + Account + #0 +
      Logbook + #0 + ApiKey + #0 + Password + #0 +
      string(IntToStr(Ord(VerifyServer)));
   if AllowInsecure then
      begin
      (* APPENDED ONLY WHEN TICKED, so the stamp of every definition that never
         had the box is byte-identical to what it was. *)
      text := text + #0 + 'allowInsecure';
      end;
   Result := string(SHA256OfBytes(UTF8Encode(text)));
end;

function TExternalLoggerDefinition.FieldText(const aKey: string): string;
begin
   Result := '';
   if aKey = LF_ADDRESS then
      begin
      Result := Address;
      end
   else if aKey = LF_PORT then
      begin
      Result := string(IntToStr(Port));
      end
   else if aKey = LF_URL then
      begin
      Result := URL;
      end
   else if aKey = LF_ACCOUNT then
      begin
      Result := Account;
      end
   else if aKey = LF_LOGBOOK then
      begin
      Result := Logbook;
      end
   else if aKey = LF_LOGBOOK_NAME then
      begin
      Result := LogbookName;
      end
   else if aKey = LF_API_KEY then
      begin
      Result := ApiKey;
      end
   else if aKey = LF_PASSWORD then
      begin
      Result := Password;
      end
   else if aKey = LF_VERIFY_SERVER then
      begin
      if VerifyServer then
         begin
         Result := '1';
         end
      else
         begin
         Result := '0';
         end;
      end
   else if aKey = LF_ALLOW_INSECURE then
      begin
      if AllowInsecure then
         begin
         Result := '1';
         end
      else
         begin
         Result := '0';
         end;
      end;
end;

procedure TExternalLoggerDefinition.SetFieldText(const aKey, aValue: string);
begin
   if aKey = LF_ADDRESS then
      begin
      Address := aValue;
      end
   else if aKey = LF_PORT then
      begin
      Port := StrToIntDef(AnsiString(aValue), 0);
      end
   else if aKey = LF_URL then
      begin
      URL := aValue;
      end
   else if aKey = LF_ACCOUNT then
      begin
      Account := aValue;
      end
   else if aKey = LF_LOGBOOK then
      begin
      Logbook := aValue;
      end
   else if aKey = LF_LOGBOOK_NAME then
      begin
      LogbookName := aValue;
      end
   else if aKey = LF_API_KEY then
      begin
      ApiKey := aValue;
      end
   else if aKey = LF_PASSWORD then
      begin
      Password := aValue;
      end
   else if aKey = LF_VERIFY_SERVER then
      begin
      (* Anything but an explicit '0' is True: the safe reading. *)
      VerifyServer := aValue <> '0';
      end
   else if aKey = LF_ALLOW_INSECURE then
      begin
      (* The opposite reading: only an explicit '1' allows plain http. *)
      AllowInsecure := aValue = '1';
      end;
end;

procedure TExternalLoggerDefinition.Assign(const aOther: TExternalLoggerDefinition);
begin
   Id := aOther.Id;
   Name := aOther.Name;
   ProviderId := aOther.ProviderId;
   Address := aOther.Address;
   Port := aOther.Port;
   URL := aOther.URL;
   Account := aOther.Account;
   Logbook := aOther.Logbook;
   LogbookName := aOther.LogbookName;
   SiteURL := aOther.SiteURL;
   ApiKey := aOther.ApiKey;
   Password := aOther.Password;
   LegacyWRL := aOther.LegacyWRL;
   LegacySecretPending := aOther.LegacySecretPending;
   ApiKeyProtected := aOther.ApiKeyProtected;
   PasswordProtected := aOther.PasswordProtected;
   VerifyServer := aOther.VerifyServer;
   AllowInsecure := aOther.AllowInsecure;
end;

function TExternalLoggerDefinition.ToJSON: TJSONObject;
begin
   Result := TJSONObject.Create;
   Result.AddPair('id', Id);
   Result.AddPair('name', Name);
   Result.AddPair('provider', ProviderId);
   Result.AddPair('address', Address);
   Result.AddPair('port', TJSONNumber.Create(Port));
   Result.AddPair('url', URL);
   Result.AddPair('account', Account);
   Result.AddPair('logbook', Logbook);
   if LogbookName <> '' then
      begin
      (* Written only when known, so a definition that never had a name
         round-trips to the JSON it was loaded from. *)
      Result.AddPair('logbookName', LogbookName);
      end;
   if SiteURL <> '' then
      begin
      (* Written only when the operator set one, so a definition that never
         did round-trips to the JSON it was loaded from. *)
      Result.AddPair('siteUrl', SiteURL);
      end;
   Result.AddPair('legacyWRL', TJSONBool.Create(LegacyWRL));
   if not VerifyServer then
      begin
      (* Written only when the operator opted out, so a definition that never
         did round-trips to the JSON it was loaded from; a missing value is
         True. *)
      Result.AddPair('verifyServer', TJSONBool.Create(False));
      end;
   if AllowInsecure then
      begin
      (* Written only when ticked; a missing value is False. *)
      Result.AddPair('allowInsecure', TJSONBool.Create(True));
      end;
   if (ApiKey <> '') or ApiKeyProtected then
      begin
      AddProtectedPassword(Result, 'apiKey', SecretName(Id, 'ApiKey'), ApiKey, ApiKeyProtected);
      end;
   if (Password <> '') or PasswordProtected then
      begin
      AddProtectedPassword(Result, 'password', SecretName(Id, 'Password'), Password, PasswordProtected);
      end;
   ApiKeyProtected := Result.GetValue('apiKey' + KEYCHAIN_REF_SUFFIX) <> nil;
   PasswordProtected := Result.GetValue('password' + KEYCHAIN_REF_SUFFIX) <> nil;
   if ApiKeyProtected then
      begin
      LegacySecretPending := False;
      end;
   if LegacySecretPending and (Result.GetValue('apiKey' + KEYCHAIN_REF_SUFFIX) = nil) then
      begin
      Result.AddPair('legacySecretPending', TJSONBool.Create(True));
      end;
end;

procedure TExternalLoggerDefinition.LoadJSON(const aObject: TJSONObject);
begin
   Id := JSONGetStr(aObject, 'id', '');
   Name := JSONGetStr(aObject, 'name', '');
   ProviderId := UpperCase(JSONGetStr(aObject, 'provider', ''));
   Address := JSONGetStr(aObject, 'address', '');
   Port := JSONGetInt(aObject, 'port', 0);
   URL := JSONGetStr(aObject, 'url', '');
   Account := JSONGetStr(aObject, 'account', '');
   Logbook := JSONGetStr(aObject, 'logbook', '');
   LogbookName := JSONGetStr(aObject, 'logbookName', '');
   (* A MISSING VALUE IS '' (a definition saved before issue 356): the provider's
      default applies. *)
   SiteURL := JSONGetStr(aObject, 'siteUrl', '');
   LegacyWRL := (aObject.GetValue('legacyWRL') <> nil) and
      aObject.GetValue('legacyWRL').AsBoolean;
   (* A MISSING VALUE IS TRUE (a definition saved before issue 256), unlike
      legacyWRL above, whose absence is False. *)
   VerifyServer := (aObject.GetValue('verifyServer') = nil) or
      aObject.GetValue('verifyServer').AsBoolean;
   (* A MISSING VALUE IS FALSE: plain http stays refused unless asked for. *)
   AllowInsecure := (aObject.GetValue('allowInsecure') <> nil) and
      aObject.GetValue('allowInsecure').AsBoolean;
   ApiKey := ReadProtectedPassword(aObject, 'apiKey', SecretName(Id, 'ApiKey'));
   Password := ReadProtectedPassword(aObject, 'password', SecretName(Id, 'Password'));
   ApiKeyProtected := aObject.GetValue('apiKey' + KEYCHAIN_REF_SUFFIX) <> nil;
   PasswordProtected := aObject.GetValue('password' + KEYCHAIN_REF_SUFFIX) <> nil;
   LegacySecretPending := (aObject.GetValue('legacySecretPending') <> nil) and
      aObject.GetValue('legacySecretPending').AsBoolean;
   if LegacySecretPending and (ApiKey = '') then
      begin
      (* A locked legacy vault must not lose its only reference during upgrade. *)
      FetchSecret('ExternalLogger.ApiKey', ApiKey);
      end;
end;

constructor TExternalLoggerConfig.Create;
begin
   inherited Create;
   FDefinitions := TObjectList<TExternalLoggerDefinition>.Create(True);
   FActive := TStringList.Create;
   FActive.CaseSensitive := True;
end;

destructor TExternalLoggerConfig.Destroy;
begin
   FActive.Free;
   FDefinitions.Free;
   inherited Destroy;
end;

procedure TExternalLoggerConfig.Clear;
begin
   FDefinitions.Clear;
   FActive.Clear;
   FPresent := False;
   FError := '';
end;

function TExternalLoggerConfig.Find(const aId: string): TExternalLoggerDefinition;
var
   definition: TExternalLoggerDefinition;
begin
   Result := nil;
   for definition in FDefinitions do
      begin
      if definition.Id = aId then
         begin
         Result := definition;
         Exit;
         end;
      end;
end;

function TExternalLoggerConfig.IndexOfId(const aId: string): integer;
var
   i: integer;
begin
   Result := -1;
   for i := 0 to FDefinitions.Count - 1 do
      begin
      if FDefinitions[i].Id = aId then
         begin
         Result := i;
         Exit;
         end;
      end;
end;

function TExternalLoggerConfig.ActivePosition(const aId: string): integer;
begin
   Result := FActive.IndexOf(AnsiString(aId)) + 1;
end;

procedure TExternalLoggerConfig.SetActive(const aId: string; aActive: boolean);
var
   index: integer;
begin
   index := FActive.IndexOf(AnsiString(aId));
   if aActive and (index < 0) and (Find(aId) <> nil) then
      begin
      FActive.Add(AnsiString(aId));
      end
   else if (not aActive) and (index >= 0) then
      begin
      FActive.Delete(index);
      end;
end;

procedure TExternalLoggerConfig.DisplayOrder(const aIds: TStrings);
var
   id: AnsiString;
   definition: TExternalLoggerDefinition;
begin
   aIds.Clear;
   for id in FActive do
      begin
      if Find(string(id)) <> nil then
         begin
         aIds.Add(id);
         end;
      end;
   for definition in FDefinitions do
      begin
      if FActive.IndexOf(AnsiString(definition.Id)) < 0 then
         begin
         aIds.Add(AnsiString(definition.Id));
         end;
      end;
end;

function TExternalLoggerConfig.ApplyOrder(const aIds: TStrings): boolean;
var
   target, newActive: TStringList;
   i, at: integer;
begin
   Result := False;
   target := TStringList.Create;
   newActive := TStringList.Create;
   try
      target.CaseSensitive := True;
      for i := 0 to aIds.Count - 1 do
         begin
         if (IndexOfId(string(aIds[i])) >= 0) and (target.IndexOf(aIds[i]) < 0) then
            begin
            target.Add(aIds[i]);
            end;
         end;
      for i := 0 to FDefinitions.Count - 1 do
         begin
         if target.IndexOf(AnsiString(FDefinitions[i].Id)) < 0 then
            begin
            target.Add(AnsiString(FDefinitions[i].Id));
            end;
         end;
      (* Exchange, never Move: Definitions owns its objects, and a remove and
         insert would free them. *)
      for i := 0 to target.Count - 1 do
         begin
         at := IndexOfId(string(target[i]));
         if at <> i then
            begin
            FDefinitions.Exchange(i, at);
            Result := True;
            end;
         end;
      for i := 0 to target.Count - 1 do
         begin
         if FActive.IndexOf(target[i]) >= 0 then
            begin
            newActive.Add(target[i]);
            end;
         end;
      if newActive.Text <> FActive.Text then
         begin
         FActive.Assign(newActive);
         Result := True;
         end;
   finally
      newActive.Free;
      target.Free;
   end;
end;

procedure TExternalLoggerConfig.RemoveDefinition(const aId: string);
var
   index: integer;
begin
   SetActive(aId, False);
   index := IndexOfId(aId);
   if index >= 0 then
      begin
      FDefinitions.Delete(index);
      end;
end;

function TExternalLoggerConfig.NewDefinitionName: string;
var
   n, i: integer;
   taken: boolean;
begin
   n := FDefinitions.Count + 1;
   repeat
      Result := 'Logger ' + string(IntToStr(n));
      taken := False;
      for i := 0 to FDefinitions.Count - 1 do
         begin
         if UnicodeSameText(FDefinitions[i].Name, Result) then
            begin
            taken := True;
            end;
         end;
      Inc(n);
   until not taken;
end;

procedure TExternalLoggerConfig.Assign(const aOther: TExternalLoggerConfig);
var
   definition, copy: TExternalLoggerDefinition;
begin
   Clear;
   FPresent := aOther.Present;
   FError := aOther.Error;
   for definition in aOther.Definitions do
      begin
      copy := TExternalLoggerDefinition.Create;
      copy.Assign(definition);
      FDefinitions.Add(copy);
      end;
   FActive.Assign(aOther.ActiveIds);
end;

function TExternalLoggerConfig.Validate(out aError: string): boolean;
var
   i, j: integer;
begin
   Result := False;
   aError := '';
   if FError <> '' then
      begin
      aError := FError;
      Exit;
      end;
   for i := 0 to FDefinitions.Count - 1 do
      begin
      if (Trim(FDefinitions[i].Id) = '') or
         (Trim(FDefinitions[i].Name) = '') or
         (Trim(FDefinitions[i].ProviderId) = '') then
         begin
         aError := 'Every external logger needs an ID, name and provider';
         Exit;
         end;
      for j := 0 to i - 1 do
         begin
         if (FDefinitions[j].Id = FDefinitions[i].Id) or
            UnicodeSameText(FDefinitions[j].Name, FDefinitions[i].Name) then
            begin
            aError := 'External logger IDs and names must be unique';
            Exit;
            end;
         end;
      end;
   for i := 0 to FActive.Count - 1 do
      begin
      if (Find(string(FActive[i])) = nil) or (FActive.IndexOf(FActive[i]) <> i) then
         begin
         aError := 'Active external loggers must name distinct existing definitions';
         Exit;
         end;
      end;
   Result := True;
end;

procedure TExternalLoggerConfig.LoadJSON(const aRoot: TJSONObject);
begin
   try
      ReadJSON(aRoot);
   except
      on E: Exception do
         begin
         Clear;
         FPresent := True;
         FError := UTF8Decode(E.Message);
         end;
   end;
end;

procedure TExternalLoggerConfig.ReadJSON(const aRoot: TJSONObject);
var
   value: TJSONValue;
   definitions, active: TJSONArray;
   definition: TExternalLoggerDefinition;
   i: integer;
   error: string;
begin
   Clear;
   value := aRoot.GetValue('externalLoggers');
   FPresent := value <> nil;
   if not FPresent then
      begin
      Exit;
      end;
   if not (value is TJSONArray) then
      begin
      raise EConvertError.Create('externalLoggers must be an array');
      end;
   definitions := TJSONArray(value);
   for i := 0 to definitions.Count - 1 do
      begin
      if not (definitions.Items[i] is TJSONObject) then
         begin
         raise EConvertError.Create('External logger definition must be an object');
         end;
      definition := TExternalLoggerDefinition.Create;
      FDefinitions.Add(definition);
      definition.LoadJSON(TJSONObject(definitions.Items[i]));
      end;
   value := aRoot.GetValue('activeExternalLoggerIds');
   if (value <> nil) and not (value is TJSONArray) then
      begin
      raise EConvertError.Create('activeExternalLoggerIds must be an array');
      end;
   if value is TJSONArray then
      begin
      active := TJSONArray(value);
      for i := 0 to active.Count - 1 do
         begin
         FActive.Add(AnsiString(JSONText(active.Items[i])));
         end;
      end;
   if not Validate(error) then
      begin
      raise EConvertError.Create(UTF8Encode(error));
      end;
end;

procedure TExternalLoggerConfig.SaveJSON(const aRoot: TJSONObject);
var
   definitions, active: TJSONArray;
   definition: TExternalLoggerDefinition;
   id: AnsiString;
begin
   (* SaveConfig overlays only emitted sections, preserving an invalid section
      on disk while other libraries remain editable and local logging works. *)
   if not FPresent or (FError <> '') then
      begin
      Exit;
      end;
   definitions := TJSONArray.Create;
   active := TJSONArray.Create;
   for definition in FDefinitions do
      begin
      definitions.AddElement(definition.ToJSON);
      end;
   for id in FActive do
      begin
      active.AddElement(TJSONString.Create(string(id)));
      end;
   aRoot.AddPair('externalLoggers', definitions);
   aRoot.AddPair('activeExternalLoggerIds', active);
end;

end.
