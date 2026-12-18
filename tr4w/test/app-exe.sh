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
# LINUX and macOS (2026-12-18, issue 489): build-unix.sh's own `--app` stage
# writes build-out/app-$CPU-$OS/tr4w the same way (same ARCH spelling as
# build-unix.sh's detect_cpu()), so this is that path.  ONLY THE CORPUS
# (export-d12-corpus.sh) has been ported to actually RUN on Unix with this --
# it does not copy this binary into tr4w/target, because macOS's DataDir has
# no beside-the-binary fallback (uAppPaths.pas: BundleResources is always
# Contents/Resources of the .app the executable sits inside) and a bare copy
# here could never find cty.dat.  It runs the real, fully-staged
# build-out/dist/tr4w-<version>-<arch>/TR4W.app (or, on Linux, the flat
# sibling of that) instead, and uses TR4W_APP_EXE_REL only for the same
# staleness check Windows does.  The ADIF round trip and the contest matrix
# still assume the copy-into-tr4w/target pattern and have NOT been ported --
# they do not run on Unix today.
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
