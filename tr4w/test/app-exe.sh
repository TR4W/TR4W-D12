# app-exe.sh -- the ONE definition of which app binary the corpus, the ADIF round
# trip and the contest matrix run. Source it; every runner under test/ does.
#
# TR4W_APP_EXE_REL is relative to the repository root, and names the freshly
# BUILT (pre-package) binary -- never a staged/packaged one. Windows's two
# callers (the ADIF round trip, the contest matrix) copy it into tr4w/target
# and run the copy from there; the corpus compares its mtime against the
# staged tr4w/target/tr4w.exe to refuse a stale run.
#
# WINDOWS (unchanged): x86_64-win64 only, so a plain build\Build-App.ps1
# writes build-out/app-x86_64-win64/tr4w_fpc.exe and that is what every
# caller compares against / copies.  ${OS} is Windows_NT only there (Git Bash
# sets it); real bash/zsh on Linux and macOS never define it.
#
# LINUX and macOS (issue 489): build-unix.sh's app stage writes
# build-out/app-$CPU-$OS/tr4w, so that is TR4W_APP_EXE_REL. THE CORPUS AND THE
# ROUND TRIP DO NOT RUN THAT FILE there: macOS finds its data only inside the
# .app bundle (uAppPaths.pas), so they run the packaged binary that
# tr4w_staged_exe names, and use TR4W_APP_EXE_REL only to refuse a stale one.
# The contest matrix still copies into tr4w/target and runs on Windows only.
if [ "${OS:-}" = "Windows_NT" ]; then
   TR4W_APP_EXE_REL="build-out/app-x86_64-win64/tr4w_fpc.exe"
else
   case "$(uname -m 2>/dev/null)" in
      x86_64|amd64)      _tr4w_appexe_cpu=x86_64 ;;
      aarch64|arm64)     _tr4w_appexe_cpu=aarch64 ;;
      armv7l|armv6l|arm) _tr4w_appexe_cpu=arm ;;
      i386|i486|i586|i686) _tr4w_appexe_cpu=i386 ;;
      *)                 _tr4w_appexe_cpu="$(uname -m 2>/dev/null)" ;;
   esac
   case "$(uname -s 2>/dev/null)" in
      Linux)  _tr4w_appexe_os=linux ;;
      Darwin) _tr4w_appexe_os=darwin ;;
      *)      _tr4w_appexe_os="$(uname -s 2>/dev/null)" ;;
   esac
   TR4W_APP_EXE_REL="build-out/app-$_tr4w_appexe_cpu-$_tr4w_appexe_os/tr4w"
   unset _tr4w_appexe_cpu _tr4w_appexe_os
fi

# tr4w_staged_exe <repository root>   (Linux and macOS)
# The binary build-unix.sh's package stage made, named from Version.pas as
# read_version() there does. It fails rather than guessing: a glob could pick a
# leftover build. TR4W_EXE (a full path) overrides it.
tr4w_staged_exe(){
   if [ -n "${TR4W_EXE:-}" ]; then
      printf '%s\n' "$TR4W_EXE"
      return 0
   fi
   local version dist
   version=$(tr -d '\r' < "$1/tr4w/src/Version.pas" |
             sed -n "s/.*TR4W_CURRENTVERSION_NUMBER[ 	]*=[ 	]*'\([^']*\)'.*/\1/p" |
             head -1)
   if [ -z "$version" ]; then
      echo "ERROR: could not parse TR4W_CURRENTVERSION_NUMBER from $1/tr4w/src/Version.pas" >&2
      return 1
   fi
   # build-out/app-<cpu>-<os>/tr4w -> <cpu>-<os>
   dist="${TR4W_APP_EXE_REL#build-out/app-}"
   dist="build-out/dist/tr4w-$version-${dist%/tr4w}"
   case "$dist" in
      *-darwin) printf '%s\n' "$1/$dist/TR4W.app/Contents/MacOS/tr4w" ;;
      *-linux)  printf '%s\n' "$1/$dist/tr4w" ;;
      *)        echo "ERROR: unsupported host $(uname -s)" >&2; return 1 ;;
   esac
}

# tr4w_refuse_if_stale <script name> <built binary> <binary to be run>
# A run against the previous build reports PASS for code that never ran.
tr4w_refuse_if_stale(){
   if [ -f "$2" ] && [ -f "$3" ] && [ "$2" -nt "$3" ]; then
      echo "$1: REFUSING TO RUN -- $3 is older than $2." >&2
      echo "        It would measure the previous build and report PASS" >&2
      echo "        for code that never ran.  Copy it into place first:" >&2
      echo "          cp $2 $3" >&2
      echo "        (Windows: FullBuild.ps1 puts it there; elsewhere: build-unix.sh --package.)" >&2
      return 1
   fi
   return 0
}
