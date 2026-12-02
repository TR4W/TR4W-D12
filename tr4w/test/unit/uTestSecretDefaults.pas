unit uTestSecretDefaults;
{$I tr4w.inc}

(*
  A SECRET THE OPERATOR NEVER SET DOES NOT GO NEAR THE VAULT (issue 392).

  On a Linux account with no keyring the first settings save of a true first
  start stopped the program for good: ProtectSecretsInDocument stored
  Server.Password, which held only its built-in 'TR4WSERVER', and the keyring
  call never returned. The rule these tests pin, per secret:

    empty or the built-in value, and no entry of ours can exist
        -> no vault call and no reference;
    empty, and an entry may exist (a reference was loaded, or this object
    stored it)
        -> removed, or kept with its reference when this session could not
           read it (uKeychain.StoreSecret, unchanged);
    anything else -> stored, as before.

  And the load half: the vault is read only for a secret whose <Name>Ref the
  file carries. Before this, a secret never stored was read at every start
  (a "holds no such secret" warning on every Mac start), and Server.Password,
  never empty, was never read back at all.

  EVERY TEST USES TReadLockedKeychain, an in-memory vault that counts its
  calls. Nothing here touches the machine's real vault.
*)

interface

uses
   uTR4WTestFramework;

type
   TSecretDefaultsTests = class(TTestCase)
   protected
      procedure TestAFreshSaveAsksTheVaultNothing;
      procedure TestALoadWithNoReferenceAsksTheVaultNothing;
      procedure TestAReferenceWithNoEntryIsStillReported;
      procedure TestAChangedServerPasswordComesBack;
      procedure TestClearingAStoredSecretRemovesIt;
      procedure TestBackToTheDefaultDoesNotResurrectTheOld;
      procedure TestAnUnreadSecretKeepsItsReference;
      procedure TestARefusedStoreKeepsTheStoredReference;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils,
   uJSON,
   uKeychain,
   uSettingsModel,
   uTestKeychain;   (* TReadLockedKeychain, shared rather than copied *)

const
   (* Every secret the settings object has, by path. *)
   SECRET_PATHS: array[0..3] of string = (
      'Server.Password',
      'Server.TailcatAddress',
      'Hamscore.Password',
      'ExternalLogger.ApiKey');

var
   GNotices: integer = 0;

procedure CountNotice(const aName, aMessage: string);
begin
   Inc(GNotices);
end;

(* A fresh counting vault, installed. uKeychain owns it from here and frees it
  when the next vault with its name is installed. *)
function InstallCountingVault: TReadLockedKeychain;
begin
   Result := TReadLockedKeychain.Create;
   RegisterKeychainBackend(Result);
   GNotices := 0;
   SetKeychainNotice(@CountNotice);
end;

procedure RestoreVault;
begin
   SetKeychainNotice(nil);
   InstallTestKeychain;
end;

function VaultCalls(const aVault: TReadLockedKeychain): integer;
begin
   Result := aVault.Reads + aVault.Writes + aVault.Deletes;
end;

function HasMember(const aDoc: TJSONObject; const aPath: string): boolean;
begin
   Result := aDoc.FindPath(UTF8Encode(aPath)) <> nil;
end;

procedure TSecretDefaultsTests.TestAFreshSaveAsksTheVaultNothing;
var
   vault: TReadLockedKeychain;
   s: TR4WSettings;
   doc: TJSONObject;
   i: integer;
begin
   BeginTest('a first save stores no secret the operator never set');
   vault := InstallCountingVault;
   s := TR4WSettings.Create;
   try
      CheckEquals('TR4WSERVER', string(s.Server.Password),
                  'the server password starts at its built-in value');
      doc := s.ToJSON;
      try
         CheckEquals(0, VaultCalls(vault), 'the vault is not asked anything');
         CheckEquals(0, GNotices, 'and nothing is reported');
         for i := Low(SECRET_PATHS) to High(SECRET_PATHS) do
            begin
            CheckFalse(HasMember(doc, SECRET_PATHS[i] + KEYCHAIN_REF_SUFFIX),
                       SECRET_PATHS[i] + ': no reference is written');
            CheckFalse(HasMember(doc, SECRET_PATHS[i]),
                       SECRET_PATHS[i] + ': and no value either');
            end;
         CheckTrue(Pos('TR4WSERVER', string(doc.AsJSON)) = 0,
                   'the built-in password is not in the file');
      finally
         doc.Free;
      end;
   finally
      s.Free;
      RestoreVault;
   end;
end;

procedure TSecretDefaultsTests.TestALoadWithNoReferenceAsksTheVaultNothing;
var
   vault: TReadLockedKeychain;
   s: TR4WSettings;
   doc: TJSONObject;
begin
   BeginTest('a load reads no secret the file holds no reference for');
   vault := InstallCountingVault;
   s := TR4WSettings.Create;
   try
      doc := TJSONObject(TJSONObject.ParseJSONValue(
         '{"Server":{"Port":1061},"Hamscore":{"Username":"NY4I"}}'));
      try
         s.FromJSON(doc);
      finally
         doc.Free;
      end;
      CheckEquals(0, vault.Reads, 'the vault is not read');
      CheckEquals(0, GNotices, 'so "holds no such secret" is not logged');
      CheckEquals('TR4WSERVER', string(s.Server.Password),
                  'the server password keeps its built-in value');
      CheckEquals('', string(s.Hamscore.Password), 'an unset one stays empty');
   finally
      s.Free;
      RestoreVault;
   end;
end;

procedure TSecretDefaultsTests.TestAReferenceWithNoEntryIsStillReported;
var
   vault: TReadLockedKeychain;
   s: TR4WSettings;
   doc: TJSONObject;
begin
   (* A FILE FROM ANOTHER MACHINE, or an entry removed by hand: the reference
     promises a value the vault does not have. That is worth saying. *)
   BeginTest('a reference whose entry is missing is still read and reported');
   vault := InstallCountingVault;
   s := TR4WSettings.Create;
   try
      doc := TJSONObject(TJSONObject.ParseJSONValue(
         '{"Hamscore":{"PasswordRef":"Hamscore.Password"}}'));
      try
         s.FromJSON(doc);
      finally
         doc.Free;
      end;
      CheckEquals(1, vault.Reads, 'the vault is asked once');
      CheckEquals(1, GNotices, 'and the missing entry is reported');
      CheckEquals('', string(s.Hamscore.Password), 'the setting reads empty');
   finally
      s.Free;
      RestoreVault;
   end;
end;

procedure TSecretDefaultsTests.TestAChangedServerPasswordComesBack;
var
   vault: TReadLockedKeychain;
   a, b: TR4WSettings;
   doc: TJSONObject;
begin
   (* THE DEFECT THE OLD LOAD HAD: it asked the vault only for an EMPTY
     property, and Server.Password is built holding 'TR4WSERVER', so a stored
     server password was never read back. *)
   BeginTest('a changed server password survives a save and a load');
   vault := InstallCountingVault;
   a := TR4WSettings.Create;
   b := TR4WSettings.Create;
   try
      a.Server.Password := 'Custom1';
      doc := a.ToJSON;
      try
         CheckTrue(vault.Holds('Server.Password'), 'it is stored');
         CheckTrue(HasMember(doc, 'Server.PasswordRef'), 'and referenced');
         b.FromJSON(doc);
      finally
         doc.Free;
      end;
      CheckEquals('Custom1', string(b.Server.Password),
                  'and a fresh object reads it back');
   finally
      b.Free;
      a.Free;
      RestoreVault;
   end;
end;

procedure TSecretDefaultsTests.TestClearingAStoredSecretRemovesIt;
var
   vault: TReadLockedKeychain;
   a, b: TR4WSettings;
   doc: TJSONObject;
begin
   BeginTest('clearing a stored secret still removes it from the vault');
   vault := InstallCountingVault;
   a := TR4WSettings.Create;
   b := TR4WSettings.Create;
   try
      (* STORED BY ONE OBJECT, CLEARED BY ANOTHER that only loaded the
        reference -- the next session, as the program meets it. *)
      a.Hamscore.Password := 'pw';
      doc := a.ToJSON;
      try
         b.FromJSON(doc);
      finally
         doc.Free;
      end;
      CheckEquals('pw', string(b.Hamscore.Password), 'read back');

      b.Hamscore.Password := '';
      doc := b.ToJSON;
      try
         CheckFalse(vault.Holds('Hamscore.Password'), 'the entry is removed');
         CheckFalse(HasMember(doc, 'Hamscore.PasswordRef'), 'with its reference');
      finally
         doc.Free;
      end;

      (* AND THE SAME OBJECT STORING AND CLEARING, within one session. *)
      a.Server.TailcatAddress := 'tcABCD';
      doc := a.ToJSON;
      doc.Free;
      CheckTrue(vault.Holds('Server.TailcatAddress'), 'stored');
      a.Server.TailcatAddress := '';
      doc := a.ToJSON;
      doc.Free;
      CheckFalse(vault.Holds('Server.TailcatAddress'), 'and removed by the next save');
   finally
      b.Free;
      a.Free;
      RestoreVault;
   end;
end;

procedure TSecretDefaultsTests.TestBackToTheDefaultDoesNotResurrectTheOld;
var
   vault: TReadLockedKeychain;
   a, b, c: TR4WSettings;
   first, second: TJSONObject;
begin
   BeginTest('a password changed back to its built-in value stays that value');
   vault := InstallCountingVault;
   a := TR4WSettings.Create;
   b := TR4WSettings.Create;
   c := TR4WSettings.Create;
   first := nil;
   second := nil;
   try
      a.Server.Password := 'Custom1';
      first := a.ToJSON;

      b.FromJSON(first);
      b.Server.Password := 'TR4WSERVER';
      second := b.ToJSON;
      c.FromJSON(second);
      CheckEquals('TR4WSERVER', string(c.Server.Password),
                  'the next session has the built-in value, not the old one');
      FreeAndNil(second);

      (* AND WHEN THE SESSION COULD NOT READ THE OLD ONE: the property is
        empty after the failed read, the operator types the built-in value,
        and the save must replace the entry rather than keep it. *)
      FreeAndNil(b);
      FreeAndNil(c);
      b := TR4WSettings.Create;
      c := TR4WSettings.Create;
      vault.FailReads := True;
      b.FromJSON(first);
      CheckEquals('', string(b.Server.Password), 'the read failed');
      b.Server.Password := 'TR4WSERVER';
      second := b.ToJSON;
      vault.FailReads := False;
      c.FromJSON(second);
      CheckEquals('TR4WSERVER', string(c.Server.Password),
                  'the old password does not come back');
   finally
      second.Free;
      first.Free;
      c.Free;
      b.Free;
      a.Free;
      RestoreVault;
   end;
end;

procedure TSecretDefaultsTests.TestAnUnreadSecretKeepsItsReference;
var
   vault: TReadLockedKeychain;
   a, b: TR4WSettings;
   first, second: TJSONObject;
begin
   (* uKeychain's protection must still be reached: a vault locked at startup
     leaves the property empty, and the save must neither delete the entry
     nor drop its reference. *)
   BeginTest('a secret this session could not read keeps its entry and reference');
   vault := InstallCountingVault;
   a := TR4WSettings.Create;
   b := TR4WSettings.Create;
   first := nil;
   second := nil;
   try
      a.Hamscore.Password := 'pw';
      first := a.ToJSON;

      vault.FailReads := True;
      b.FromJSON(first);
      CheckEquals('', string(b.Hamscore.Password), 'the read failed');
      second := b.ToJSON;
      CheckTrue(vault.Holds('Hamscore.Password'), 'the entry is kept');
      CheckTrue(HasMember(second, 'Hamscore.PasswordRef'), 'and so is its reference');
   finally
      vault.FailReads := False;
      second.Free;
      first.Free;
      b.Free;
      a.Free;
      RestoreVault;
   end;
end;

procedure TSecretDefaultsTests.TestARefusedStoreKeepsTheStoredReference;
var
   vault: TReadLockedKeychain;
   a, b, c: TR4WSettings;
   first, second: TJSONObject;
begin
   (* AFTER ONE LINUX KEYRING TIMEOUT EVERY WRITE OF THE SESSION IS REFUSED.
     The load reads the vault only for a referenced secret, so a save that
     dropped the reference would orphan the stored value for good. *)
   BeginTest('a refused store over a stored secret keeps its reference');
   vault := InstallCountingVault;
   a := TR4WSettings.Create;
   b := TR4WSettings.Create;
   c := TR4WSettings.Create;
   first := nil;
   second := nil;
   try
      a.Hamscore.Password := 'pw';
      first := a.ToJSON;

      b.FromJSON(first);
      b.Hamscore.Password := 'newpw';
      vault.FailWrites := True;
      second := b.ToJSON;
      vault.FailWrites := False;
      CheckTrue(HasMember(second, 'Hamscore.PasswordRef'), 'the reference is kept');
      CheckTrue(vault.Holds('Hamscore.Password'), 'and so is the entry');
      c.FromJSON(second);
      CheckEquals('pw', string(c.Hamscore.Password),
                  'the next session reads the older stored value');

      (* AND A NEW SECRET THE VAULT REFUSED HAS NOTHING TO POINT AT. *)
      FreeAndNil(second);
      a.Server.TailcatAddress := 'tcABCD';
      vault.FailWrites := True;
      second := a.ToJSON;
      vault.FailWrites := False;
      CheckFalse(HasMember(second, 'Server.TailcatAddressRef'),
                 'no reference for a value that was never stored');
   finally
      vault.FailWrites := False;
      second.Free;
      first.Free;
      c.Free;
      b.Free;
      a.Free;
      RestoreVault;
   end;
end;

procedure TSecretDefaultsTests.RunAllTests;
begin
   TestAFreshSaveAsksTheVaultNothing;
   TestALoadWithNoReferenceAsksTheVaultNothing;
   TestAReferenceWithNoEntryIsStillReported;
   TestAChangedServerPasswordComesBack;
   TestClearingAStoredSecretRemovesIt;
   TestBackToTheDefaultDoesNotResurrectTheOld;
   TestAnUnreadSecretKeepsItsReference;
   TestARefusedStoreKeepsTheStoredReference;
end;

end.
