unit uOpenSSLLoader;
{$I ..\tr4w.inc}
(*
  MAKE FPC'S OpenSSL LOADER FIND THE LIBRARY THIS MACHINE ACTUALLY HAS.

  Call EnsureOpenSSL once before the first HTTPS request.  It returns True when
  TLS is usable and False when it is not, and it never raises.

  WINDOWS NEEDS NOTHING AND GETS NOTHING.  FPC already looks for ssleay32.dll
  and libeay32.dll, which is exactly what the installer puts beside tr4w.exe --
  verified 2026-09-09 by fetching cty.dat with the bundled pair untouched.

  ON macOS THERE IS NO OpenSSL TR4W CAN USE, AND FPC'S DEFAULT MUST NOT BE
  ASKED.  `ls /usr/lib/libssl*.dylib` finds no files, but that proves nothing:
  macOS serves system libraries from a cache, and dlopen can load one that has
  no file.  Measured with a plain InitSSLInterface, 2026-11-30:

      Apple silicon, macOS 27.2.1, FPC 3.2.2    loads nothing
      Intel, macOS 15, FPC 3.2.2                loads Apple's libssl.0.9.8,
                                                which has no X509_check_host
      Intel, macOS 15.7.4, FPC 3.2.4rc1         loads Apple's libssl.46

  In the middle case the load SUCCEEDED, so the bundled copy was never tried
  and uTLSTrust refused every https request.  So on macOS the plain attempt is
  not made at all, and no system copy is ever a fallback.

  SO TR4W.app CARRIES ITS OWN, as of 5.0.16.  build-unix.sh's packaging stage
  copies libssl and libcrypto into Contents/Frameworks, rewrites their install
  names to @loader_path, and mac-sign.sh signs them with the same Developer ID
  as the executable; this unit looks there FIRST.  Homebrew and MacPorts stay
  in the list behind it, for a developer running the binary out of build-out
  with no bundle around it.

  WHAT THIS FIXED, and it was not a degradation: through 5.0.15 a Mac without
  Homebrew had NO TLS AT ALL, so the country-file update, the TRMASTER update,
  the version check, the POTA fetch and the score post -- every one of which is
  an https:// URL -- simply did not work (NY4I, 5.0.15 on his own Mac).  The
  build machine has Homebrew, so the build machine could never see it.

  LINUX IS THE PROBLEM, AND IT IS A NAME, NOT AN API.

  FPC 3.2.2 loads OpenSSL by trying `libssl.so` plus each entry of a hardcoded
  version list.  That list ends at .1.1 (openssl.pas:114) -- it predates
  OpenSSL 3 -- and the bare `libssl.so` it tries first is a symlink shipped by
  libssl-DEV, a package no operator installs.  A current distribution has

      libssl.so.3        libcrypto.so.3

  and nothing else, so TR4W could not fetch CTY.DAT on a machine whose SSL was
  in perfect order (NY4I, Linux Mint, 2026-09-09).

  THE API IS FINE.  Proved on the runner before this unit was written: with the
  NAME made resolvable and nothing else changed, FPC downloaded cty.dat from
  country-files.com, all 105,954 bytes of it.  OpenSSL 3 is API-compatible
  enough with 1.1 for FPC's bindings, so the only thing missing is a name FPC
  will try.

  SO WE GIVE IT ONE.  Find the real library, symlink it into a directory we own
  as plain `libssl.so`, and point DLLSSLName there -- FPC's first attempt is
  `<name>.so`, so it hits on the first try.  No root, no -dev package, no
  vendored copy of the RTL, and nothing written outside our own settings tree.

  WHY NOT PATCH FPC'S UNIT INSTEAD: DLLVersions is a const, so it cannot be
  changed at run time, and vendoring five thousand lines of RTL to alter one
  array is a maintenance burden that outlives the problem -- FPC fixed it
  upstream after 3.2.2.  When the toolchain moves, EnsureOpenSSL's first
  attempt simply succeeds on Linux and the symlink work stops running.  (Not on
  macOS, where that attempt is not made: see above.)

  Newer FPC OpenSSL units remove DLLSSLName/DLLUtilName and accept full
  library filenames through InitSSLInterface instead. Test for the old API's
  declaration rather than a compiler version: packaged 3.2.3 snapshots differ.
  Only the old API needs the Linux symlink and Darwin suffix adjustments.

  WHY NOT INDY, which is what this program used before: Indy 10.6.3.3 does not
  fail to FIND OpenSSL 3, it REFUSES it -- "Unsupported SSL Library version:
  300000D0" -- with and without the symlink, measured both ways.  That is a
  hard version gate, and lifting it means Indy PR #529, which is unmerged and
  replaces the entire 22,000-line headers unit.  Indy keeps every other job it
  does here; only HTTPS moved.
*)

interface

(* True when TLS is usable.  Safe to call repeatedly and from any thread.  A
  positive answer is remembered.  A negative one is remembered on Linux and
  macOS, and on Windows is retried after OPENSSL_RETRY_MS (30 s). *)
function EnsureOpenSSL: boolean;

(* What EnsureOpenSSL did, or could not do -- for the log and for the
  "Reason:" slot in the download failure dialog.  '' before the first call. *)
function OpenSSLDiagnostic: string;

(* TEST SEAM: a non-empty reason makes EnsureOpenSSL answer False with that
  diagnostic, whatever the machine has; '' puts it back. Production never
  calls it. *)
procedure SetOpenSSLForcedUnavailable(const aReason: string);

implementation

uses
   SysUtils, SyncObjs,
{$IFDEF UNIX}
   BaseUnix,
{$ENDIF}
   openssl,
   uAppPaths;

const
   OPENSSL_RETRY_MS = 30000;   (* Windows: minimum gap between load retries *)

var
   (* EnsureOpenSSL is called from delivery-worker threads as well as the main
     thread, and InitSSLInterface is not re-entrant, so every global below is
     read and written under GLock. *)
   GLock:       TCriticalSection;
   GTried:      boolean = False;
   GUsable:     boolean = False;
   GDiagnostic: string  = '';
   GLastAttempt: QWord  = 0;
   GForcedUnavailable: string = '';

function OpenSSLDiagnostic: string;
begin
   GLock.Enter;
   try
      Result := GDiagnostic;
   finally
      GLock.Leave;
   end;
end;

{$IFDEF UNIX}
(* SHARED BY BOTH UNIXES. These were written for Linux and then needed by the
  macOS arm too -- so they live above both rather than being copied, which is
  the whole reason this file has one loader and not two. *)

(* THE NEWEST ONE, NOT THE FIRST ONE.  A machine can carry several -- a distro
  libssl.so.3 beside a libssl.so.1.1 left by something older -- and picking by
  directory order would take whichever the loop happened to reach first.

  Compares the version tail NUMERICALLY, component by component, so .10 ranks
  above .9 rather than below it on a string compare.  A non-numeric tail
  (libssl.so.1.0.2k) stops the parse and keeps what was read, which is enough
  to rank it. *)
function VersionRank(const aName, aStem: string): int64;
var
   tail, part: string;
   i, parts:   integer;
begin
   Result := -1;
   if Copy(aName, 1, Length(aStem)) <> aStem then
      begin
      Exit;
      end;

   tail := Copy(aName, Length(aStem) + 1, MaxInt);
   if tail = '' then
      begin
      Exit;
      end;

   Result := 0;
   parts  := 0;
   part   := '';
   for i := 1 to Length(tail) + 1 do
      begin
      if (i > Length(tail)) or (tail[i] = '.') then
         begin
         if parts >= 3 then
            begin
            Break;
            end;
         Result := Result * 1000 + StrToIntDef(part, 0);
         Inc(parts);
         part := '';
         end
      else if (tail[i] >= '0') and (tail[i] <= '9') then
         begin
         part := part + tail[i];
         end
      else
         begin
         Break;
         end;
      end;

   (* Pad to a fixed width so '3' outranks '1.1' instead of losing to it on
     digit count alone. *)
   while parts < 3 do
      begin
      Result := Result * 1000;
      Inc(parts);
      end;
end;

{$ENDIF}

{$IFDEF DARWIN}
(* THE COPY WE SHIP, INSIDE TR4W.app -- Contents/Frameworks, which is where
  build-unix.sh's packaging stage puts libssl and libcrypto.

  NAMED BY uAppPaths AND NOT COMPUTED HERE. Where this program keeps the
  libraries it ships itself is a platform question, and that unit is the one
  place that answers platform questions about paths.

  A DEVELOPER BUILD HAS NO BUNDLE and this simply names a directory that is
  not there, which the search below skips like any other. *)
function BundledSSLDir: string;
begin
   Result := PrivateLibraryDir;
end;

(* WHERE A MAC KEEPS AN OpenSSL.  OURS FIRST, AND THAT ORDER IS THE POINT:
  the library TR4W was built against and signed with is the one it should
  load, on every Mac, whether or not the operator has ever heard of Homebrew.
  Apple's own copies in /usr/lib are deliberately not in this list.

  The rest are fallbacks for a build that is not in a bundle (a developer
  running the binary straight out of build-out) and for an operator whose
  bundle has been picked apart.  Homebrew on Apple Silicon lives under
  /opt/homebrew and on Intel under /usr/local; MacPorts is the other common
  answer.

  Each of these was checked on a real machine or is the documented prefix of
  its package manager.  A directory that is not there is skipped. *)
function DarwinSSLDirs: TStringArray;
begin
   Result := TStringArray.Create(
      BundledSSLDir,
      '/opt/homebrew/opt/openssl@3/lib',
      '/opt/homebrew/opt/openssl/lib',
      '/opt/homebrew/lib',
      '/usr/local/opt/openssl@3/lib',
      '/usr/local/opt/openssl/lib',
      '/usr/local/lib',
      '/opt/local/lib');
end;

(* The newest <base>.N.dylib in one directory, or '' -- Homebrew names them
  libssl.3.dylib. Ranked the same way as the Linux arm so a machine carrying
  both 1.1 and 3 gets 3. *)
function NewestDylib(const aDir, aBaseName: string): string;
var
   rec:  TSearchRec;
   rank: int64;
   best: int64;
begin
   Result := '';
   best   := -1;
   if not DirectoryExists(aDir) then
      begin
      Exit;
      end;

   if FindFirst(IncludeTrailingPathDelimiter(aDir) + aBaseName + '.*.dylib',
                faAnyFile, rec) = 0 then
      begin
      try
         repeat
            (* Reuse the shared ranker by handing it the same shape it expects:
              the stem it strips is "<base>." and the tail here ends '.dylib',
              which stops the numeric parse exactly as a letter suffix does. *)
            rank := VersionRank(rec.Name, aBaseName + '.');
            if rank > best then
               begin
               best   := rank;
               Result := IncludeTrailingPathDelimiter(aDir) + rec.Name;
               end;
         until FindNext(rec) <> 0;
      finally
         FindClose(rec);
      end;
      end;
end;

(* '.3' out of 'libssl.3.dylib', '.1.1' out of 'libssl.1.1.dylib' -- the piece
  FPC appends to the base name, which is what the caller has to hand it.  The
  path may be absolute; only the file name is read. *)
function DylibVersionSuffix(const aPath, aBaseName: string): string;
var
   name: string;
begin
   name   := ExtractFileName(aPath);
   Result := Copy(name, Length(aBaseName) + 1,
                  Length(name) - Length(aBaseName) - Length('.dylib'));
end;
{$ENDIF}

{$IFDEF LINUX}
(* The directories a distribution puts its shared libraries in.  Multiarch
  first, because that is where Debian and its derivatives keep them.  A wrong
  guess costs nothing -- a directory that is not there is skipped. *)
function LibrarySearchDirs: TStringArray;
begin
   Result := TStringArray.Create(
      '/usr/lib/' + {$I %FPCTARGETCPU%} + '-linux-gnu',
      '/usr/lib64',
      '/usr/lib',
      '/lib/' + {$I %FPCTARGETCPU%} + '-linux-gnu',
      '/lib64',
      '/lib',
      '/usr/local/lib');
end;

function NewestLibrary(const aBaseName: string): string;
var
   dirs: TStringArray;
   stem: string;
   rec:  TSearchRec;
   d:    integer;
   rank: int64;
   best: int64;
begin
   Result := '';
   best   := -1;
   stem   := aBaseName + '.so.';
   dirs   := LibrarySearchDirs;

   for d := 0 to High(dirs) do
      begin
      if not DirectoryExists(dirs[d]) then
         begin
         Continue;
         end;

      if FindFirst(IncludeTrailingPathDelimiter(dirs[d]) + aBaseName + '.so.*',
                   faAnyFile, rec) = 0 then
         begin
         try
            repeat
               rank := VersionRank(rec.Name, stem);
               if rank > best then
                  begin
                  best   := rank;
                  Result := IncludeTrailingPathDelimiter(dirs[d]) + rec.Name;
                  end;
            until FindNext(rec) <> 0;
         finally
            FindClose(rec);
            end;
         end;
      end;
end;

(* Point a plain `<dir>/<base>.so` at the real file.  REPLACES an existing link
  rather than trusting it: the machine may have been upgraded since we last
  ran, and a symlink to a library that is gone is worse than no link at all. *)
function LinkInto(const aDir, aBaseName, aTarget: string): boolean;
var
   link:      string;
   linkBytes: AnsiString;
   destBytes: AnsiString;
begin
   link := IncludeTrailingPathDelimiter(aDir) + aBaseName + '.so';

   (* A REAL C BOUNDARY, so PAnsiChar here is the justified kind -- fpSymlink
     is a thin wrapper over the symlink(2) system call and takes NUL-terminated
     bytes by definition. Two things about it are not obvious:

     PChar WOULD BE WRONG. `string` in this program is UnicodeString, so PChar
     means PWideChar, and the compiler says so:

         Incompatible type for arg no. 2: Got "PWideChar", expected "PChar"

     NAMED LOCALS, NOT PAnsiChar(AnsiString(expr)). A pointer taken from a
     temporary is valid only until the compiler decides the temporary is dead,
     which this tree has been bitten by before. Holding the AnsiString in a
     variable makes the lifetime the variable's, which outlives the call. *)
   linkBytes := AnsiString(link);
   destBytes := AnsiString(aTarget);

   fpUnlink(linkBytes);
   Result := fpSymlink(PAnsiChar(destBytes), PAnsiChar(linkBytes)) = 0;
end;
{$ENDIF}

(* The real work, called with GLock held by EnsureOpenSSL. *)
function LoadOpenSSL: boolean;
{$IFDEF LINUX}
var
   sslPath:    string;
   cryptoPath: string;
   dir:        string;
{$ENDIF}
{$IFDEF DARWIN}
var
   dir:        string;
   sslPath:    string;
   cryptoPath: string;
   i:          integer;
{$ENDIF}
begin
   GTried       := True;
   GLastAttempt := GetTickCount64;

   (* FIRST, JUST ASK -- everywhere but macOS.  On Windows, on a Linux box that
     has the -dev symlink, and on a Linux FPC whose version list has caught up,
     this succeeds and nothing below ever runs.  On macOS a success here is
     Apple's library and not the one TR4W ships: see the header. *)
{$IFNDEF DARWIN}
   if InitSSLInterface then
      begin
      GUsable     := True;
{$IF DECLARED(DLLSSLName)}
      GDiagnostic := 'OpenSSL loaded as ' + DLLSSLName;
{$ELSE}
      GDiagnostic := 'OpenSSL loaded by the system library search';
{$ENDIF}
      Result      := True;
      Exit;
      end;
{$ENDIF}

{$IFDEF LINUX}
   sslPath    := NewestLibrary('libssl');
   cryptoPath := NewestLibrary('libcrypto');

   if (sslPath = '') or (cryptoPath = '') then
      begin
      GDiagnostic := 'no OpenSSL library found -- looked for libssl.so.* and '
                     + 'libcrypto.so.* in the usual library directories';
      Result := False;
      Exit;
      end;

{$IF DECLARED(DLLSSLName)}
   dir := IncludeTrailingPathDelimiter(SettingsDir) + 'ssl';
   if not ForceDirectories(dir) then
      begin
      GDiagnostic := 'found ' + sslPath + ' but could not create ' + dir;
      Result := False;
      Exit;
      end;

   if not (LinkInto(dir, 'libssl', sslPath) and
           LinkInto(dir, 'libcrypto', cryptoPath)) then
      begin
      GDiagnostic := 'found ' + sslPath + ' but could not link it into ' + dir;
      Result := False;
      Exit;
      end;

   (* FPC appends '.so' to this, so name the STEM and not the file. *)
   DLLSSLName  := IncludeTrailingPathDelimiter(dir) + 'libssl';
   DLLUtilName := IncludeTrailingPathDelimiter(dir) + 'libcrypto';

   GUsable := InitSSLInterface;
{$ELSE}
   GUsable := InitSSLInterface(sslPath, cryptoPath);
{$ENDIF}
   if GUsable then
      begin
      GUsable     := True;
      GDiagnostic := 'OpenSSL loaded from ' + sslPath;
      Result      := True;
      Exit;
      end;

   GDiagnostic := 'found ' + sslPath + ', but OpenSSL still '
                  + 'would not initialise';
   Result := False;
{$ELSE}
{$IFDEF DARWIN}
   (* THE LINK IS NAMED .1.1 ON PURPOSE, AND IT IS NOT A MISTAKE.

     FPC will not try the unversioned name on this platform. LoadLibraries
     does this before it looks for anything (openssl.pas:5620):

         {$IFDEF DARWIN}
           // Mac OS no longer allows you to load the unversioned one.
           DLLVERSIONS[1]:=DLLVERSIONS[2];
         {$ENDIF}

     -- it OVERWRITES the empty first entry with '.1.1'. So on macOS the names
     FPC ever attempts are libssl.1.1.dylib, .11, .10, .1.0.2 and older. Plain
     libssl.dylib is deliberately skipped, and .3 is not in the list at all,
     because the list predates OpenSSL 3.

     Homebrew ships exactly the two forms FPC will not try: libssl.dylib and
     libssl.3.dylib. That is why a Mac with a perfectly good OpenSSL installed
     still had no TLS -- measured on an Apple Silicon Mac, 2026-09-09, where
     FPC's own LoadLibrary opened the file happily when handed the full name.

     THE FIX IS NOT TO RENAME A LIBRARY. It is to tell FPC the suffix the
     file we found actually carries. DLLVersions is a VAR in that unit, not a
     const -- FPC writes to it itself, two lines up -- so slot 2 is set to the
     version we are about to load, and the Darwin line above then copies it
     into slot 1. The very first name attempted is therefore the file we
     located, by its real name, with the rest of the list left intact behind
     it for any later attempt.

     THIS REPLACED A SYMLINK FARM (through 5.0.15): the previous code linked
     libssl.3.dylib under the name libssl.1.1.dylib in the settings directory
     so that FPC's stale list would hit it. Nothing read that 1.1 as a
     version, but a library renamed to be found is a thing every future reader
     has to be talked out of, and it wrote into the operator's settings tree
     to do it.

     THE REMAINING END STATE IS STILL NSURLSession -- Apple's own HTTPS,
     verified against the Keychain, no OpenSSL on this platform at all. See
     the long note at the foot of uTLSTrust's header for what it buys and what
     it costs. Until then TR4W.app CARRIES ITS OWN OpenSSL, the way the
     Windows installer ships the DLLs, and BundledSSLDir is where the
     packaging stage puts it. *)
   for i := 0 to High(DarwinSSLDirs) do
      begin
      dir := DarwinSSLDirs[i];
      sslPath    := NewestDylib(dir, 'libssl');
      cryptoPath := NewestDylib(dir, 'libcrypto');
      if (sslPath = '') or (cryptoPath = '') then
         begin
         Continue;
         end;

      (* Both halves have to answer to the same suffix, since FPC walks one
        list for the pair. A directory holding libssl.3 beside libcrypto.1.1
        is not a usable pair; skip it rather than load a mismatch. *)
      if DylibVersionSuffix(sslPath, 'libssl')
         <> DylibVersionSuffix(cryptoPath, 'libcrypto') then
         begin
         Continue;
         end;

{$IF DECLARED(DLLSSLName)}
      DLLVersions[2] := DylibVersionSuffix(sslPath, 'libssl');
      DLLSSLName     := IncludeTrailingPathDelimiter(dir) + 'libssl';
      DLLUtilName    := IncludeTrailingPathDelimiter(dir) + 'libcrypto';
      GUsable := InitSSLInterface;
{$ELSE}
      GUsable := InitSSLInterface(sslPath, cryptoPath);
{$ENDIF}
      if GUsable then
         begin
         GUsable     := True;
         GDiagnostic := 'OpenSSL loaded from ' + sslPath;
         Result      := True;
         Exit;
         end;
      end;

   (* THE BUNDLED COPY IS MISSING, which is the only way to reach here on a
     shipped TR4W.app -- the packaging stage fails rather than produce a
     bundle without it. So this text describes a broken install, and names
     the directory an operator or a support answer can actually look at. *)
   GDiagnostic := 'no OpenSSL could be loaded. TR4W.app ships its own in '
                  + BundledSSLDir + ' -- that directory is empty or its '
                  + 'libraries will not load, which means this copy of '
                  + 'TR4W.app is incomplete.';
   Result := False;
{$ELSE}
   GDiagnostic := 'OpenSSL could not be initialised by the system library search';
   Result := False;
{$ENDIF}
{$ENDIF}
end;

function EnsureOpenSSL: boolean;
begin
   GLock.Enter;
   try
      if GForcedUnavailable <> '' then
         begin
         GDiagnostic := GForcedUnavailable;
         Result      := False;
         Exit;
         end;

      if GTried then
         begin
         Result := GUsable;
         (* WINDOWS ONLY: A FAILURE IS NOT FOREVER. The two DLLs sit beside the
           exe, so a failure there can be an antivirus lock or a half-finished
           update that a few seconds fixes, and remembering it for the life of
           the process left a delivery worker failing until the program was
           restarted. The unix arms search the machine, which does not change
           mid-session, so they keep the answer. The interval bounds the cost:
           a failing machine retries the load at most once per interval. *)
{$IFDEF WINDOWS}
         if (not GUsable) and
            (GetTickCount64 - GLastAttempt >= OPENSSL_RETRY_MS) then
            begin
            Result := LoadOpenSSL;
            end;
{$ENDIF}
         Exit;
         end;

      Result := LoadOpenSSL;
   finally
      GLock.Leave;
   end;
end;

procedure SetOpenSSLForcedUnavailable(const aReason: string);
begin
   GLock.Enter;
   try
      GForcedUnavailable := aReason;
   finally
      GLock.Leave;
   end;
end;

initialization
   GLock := TCriticalSection.Create;

finalization
   FreeAndNil(GLock);

end.
