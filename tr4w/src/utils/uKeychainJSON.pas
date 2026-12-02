unit uKeychainJSON;
{$I ..\tr4w.inc}
interface
uses uJSON;
(*
  A LIBRARY DEFINITION'S PASSWORD IN THE VAULT, AND ITS <member>Ref IN THE
  JSON. Used by the radio and cluster libraries (uRadioConfigStore) and the
  external logger definitions (uExternalLoggerConfig).

  AN EMPTY PASSWORD ASKS THE VAULT NOTHING UNLESS AN ENTRY OF OURS MAY EXIST
  (issue 392). Two cases look the same here -- the value is '' -- and want
  different answers:

    * CLEARED: the definition was loaded with a Ref, or this session stored
      its password. An entry may be in the vault, so StoreSecret(name, '')
      removes it (or, if this session could not read it, keeps it and its Ref;
      see uKeychain.StoreSecret).
    * ALWAYS EMPTY: no Ref was loaded and nothing was stored. There is nothing
      to remove, so no call is made and no Ref is written. A first start that
      adds a radio, cluster or logger with no password asks the vault
      nothing -- on a Linux account with no keyring each such call was a
      wait.

  uKeychain.SecretMayBeStored is the question; ReadProtectedPassword notes
  every Ref it loads, before the read and whatever the read answers. The
  settings object's four secrets follow the same rule by their own route
  (TR4WSettings.ProtectSecretsInDocument).
*)
procedure AddProtectedPassword(const aTarget: TJSONObject;
   const aMember, aSecretName, aPlain: string; aKeepReference: boolean = False);
function ReadProtectedPassword(const aObject: TJSONObject;
   const aMember: string; const aExpectedName: string = ''): string;
implementation
uses SysUtils, uKeychain;
procedure AddProtectedPassword(const aTarget: TJSONObject;
   const aMember, aSecretName, aPlain: string; aKeepReference: boolean = False);
begin
   if (aPlain = '') and (not SecretMayBeStored(aSecretName)) then
      begin
      (* ALWAYS EMPTY: nothing to store, nothing to remove, no Ref. *)
      Exit;
      end;
   if StoreSecret(aSecretName, aPlain) or (aKeepReference and (aPlain <> '')) then
      begin
      aTarget.AddPair(aMember + KEYCHAIN_REF_SUFFIX, aSecretName);
      end;
end;
function ReadProtectedPassword(const aObject: TJSONObject;
   const aMember: string; const aExpectedName: string): string;
var
   reference: string;
begin
   Result := JSONGetStr(aObject, aMember, '');
   if Result <> '' then
      begin
      Exit;
      end;
   reference := JSONGetStr(aObject, aMember + KEYCHAIN_REF_SUFFIX, '');
   if reference = '' then
      begin
      Exit;
      end;
   if (aExpectedName <> '') and (reference <> aExpectedName) then
      begin
      raise EConvertError.Create('Credential reference does not match its definition ID');
      end;
   (* An entry may exist under this name whatever the read answers, so a
     later save of an empty password can still remove it. *)
   NoteSecretReference(reference);
   FetchSecret(reference, Result);
end;
end.
