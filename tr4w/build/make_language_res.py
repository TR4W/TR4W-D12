#!/usr/bin/env python3
"""Compile the .po catalogues into one .res so the binary carries every language.

THE UNIX COUNTERPART OF Make-LanguageRes.ps1 AND LanguageResStamp.ps1, NOT A
REPLACEMENT.  Those two files remain the specification: this script implements
the same trimming, fuzzy-flag and escape rules against the SAME inputs, and the
manifest it writes to tr4w_languages.res.inputs must match
LanguageResStamp.ps1's Get-Tr4wLanguageManifest exactly -- that is what lets
Windows, Linux and macOS each recognise a .res any one of them built as current.
Change a rule here, change it there too, in the same commit.

WHY THIS EXISTS.  Until 2026-12-19, only Windows could regenerate
tr4w/res/tr4w_languages.res -- check-language-res.sh could only REFUSE to ship
a stale one, on the stated belief that "fpcres is a Windows-hosted step".  It
is not: fpcres ships with every FPC install, including the ones already on
linux-ci-build (/usr/bin/fpcres) and mac-ci (/opt/homebrew/bin/fpcres) via their
distro and Homebrew packages respectively.  What was Windows-only was the
GENERATOR SCRIPT, written in PowerShell.  This is the same generator, ported.

ONE KNOWN GAP, STATED RATHER THAN HIDDEN: the LCL's own lclstrconsts.<lang>.po
catalogues (Lazarus's shipped translations for its own dialogs/buttons) are
embedded too, deliberately NOT hashed into the stamp -- see the "WHAT IS NOT
HASHED" note in LanguageResStamp.ps1.  Whichever machine runs this script
embeds whatever Lazarus install it finds, so a .res built here can differ in
its LCL_<LANG> entries from one built on Windows, without either being wrong
or the stamp noticing.  That was already true before this script existed
(it is why the note says a Lazarus upgrade does not regenerate by itself); it
is mentioned here because it is the one way this port cannot promise a
byte-identical .res to Windows's own output, only an equally current one.
"""

import argparse
import glob
import os
import re
import shutil
import subprocess
import sys
import tempfile

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))

# The mode the build produces. Must read the same word LanguageResStamp.ps1's
# $script:LanguageResModeDefault writes.
LANGUAGE_RES_MODE_DEFAULT = 'fuzzy-included'

# One escape sequence of a quoted .po string, read left to right: \r\n, then
# \r, then any other backslash pair -- mirrors Make-LanguageRes.ps1's
# $script:PoEscape exactly, including the alternation order (longest first).
PO_ESCAPE = re.compile(r'\\r\\n|\\r|\\.')


def convert_to_lazutils_escapes(line):
    """Rewrite every \\r and \\r\\n escape in a .po line as \\n; every other
    escape is returned unchanged. LazUtils keeps the LETTER of an escape it
    does not know (lazutf8.pas:1044), so \\r reached the screen as "r"."""
    def repl(m):
        if m.group(0) in ('\\r\\n', '\\r'):
            return '\\n'
        return m.group(0)
    return PO_ESCAPE.sub(repl, line)


def has_cr_escape(line):
    """Does this line still hold a \\r escape -- read the same way, so an
    escaped backslash followed by r is not mistaken for one?"""
    for m in PO_ESCAPE.finditer(line):
        if m.group(0).startswith('\\r'):
            return True
    return False


def sha256_no_cr(path):
    """sha256 of a file with every CR byte removed, matching
    LanguageResStamp.ps1's Get-Tr4wFileHashNoCR (Latin-1 round trip there is
    byte-preserving; stripping the raw byte here is the same operation)."""
    import hashlib
    with open(path, 'rb') as f:
        data = f.read()
    return hashlib.sha256(data.replace(b'\r', b'')).hexdigest()


def get_language_manifest(repo, mode=LANGUAGE_RES_MODE_DEFAULT):
    """The list of inputs, one "<sha256>  <path>" line each, preceded by the
    mode line -- the exact text LanguageResStamp.ps1's
    Get-Tr4wLanguageManifest produces, so the two are interchangeable."""
    i18n_dir = os.path.join(repo, 'i18n')
    rel = sorted(
        'i18n/' + os.path.basename(p)
        for p in glob.glob(os.path.join(i18n_dir, 'tr4w_*.po'))
    )
    rel.append('tr4w/build/Make-LanguageRes.ps1')
    rel.append('tr4w/build/LanguageResStamp.ps1')
    rel.append('tr4w/build/make_language_res.py')

    lines = ['mode  %s' % mode]
    for r in rel:
        h = sha256_no_cr(os.path.join(repo, r))
        lines.append('%s  %s' % (h, r))
    return lines


def write_language_stamp(repo, res_path, mode):
    header = [
        '# tr4w_languages.res was generated from exactly these inputs (sha256, CRs removed).',
        '# Written by Make-LanguageRes.ps1 or make_language_res.py; read by the build.',
        '# See build/LanguageResStamp.ps1.',
    ]
    body = header + get_language_manifest(repo, mode)
    with open(res_path + '.inputs', 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join(body) + '\n')


def test_has_translation(lines):
    """Is this block's msgstr non-empty? The value may continue over several
    quoted lines, so the quoted parts from msgstr onward are joined."""
    seen = False
    text = ''
    for line in lines:
        if re.match(r'^msgstr', line):
            seen = True
        elif not seen:
            continue
        elif not line.startswith('"'):
            break
        for m in re.finditer(r'"((?:[^"\\]|\\.)*)"', line):
            text += m.group(1)
    return text.strip() != ''


def candidate_rank(cand):
    """Which of two entries claiming one key ships: one WITH a translation
    beats one without, then a REVIEWED one beats a fuzzy one. A tie keeps the
    first seen -- the pas2po entry, in source order, ahead of the copies
    po_merge appended later."""
    rank = 0
    if cand['has_text']:
        rank += 2
    if not cand['fuzzy']:
        rank += 1
    return rank


def write_trimmed_catalogue(source, dest, include_fuzzy):
    """Keep msgctxt, msgid, msgstr and EVERY IDENTIFIER. Drop translator
    notes, the pas2po source references (path:line tokens) and obsolete
    entries. The #, flag line is never emitted, which is what lets a fuzzy
    entry through the run-time gate. ONE IDENTIFIER PER EMITTED ENTRY, AND ONE
    ENTRY PER IDENTIFIER -- the only shape LazUtils reads correctly. Returns
    (reviewed, fuzzy, shadowed) counts."""

    fuzzy = [False]
    shadowed = [0]
    block = []
    keys = []
    slots = []
    slot_of = {}

    def flush():
        if not block:
            keys.clear()
            fuzzy[0] = False
            return
        has_text = test_has_translation(block)
        eligible = (not fuzzy[0]) or (include_fuzzy and has_text)
        if eligible:
            body = list(block)
            if not keys:
                slots.append({'key': None, 'body': body, 'fuzzy': fuzzy[0], 'has_text': has_text})
            for k in keys:
                cand = {'key': k, 'body': body, 'fuzzy': fuzzy[0], 'has_text': has_text}
                if k not in slot_of:
                    slot_of[k] = len(slots)
                    slots.append(cand)
                else:
                    shadowed[0] += 1
                    at = slot_of[k]
                    if candidate_rank(cand) > candidate_rank(slots[at]):
                        slots[at] = cand
        block.clear()
        keys.clear()
        fuzzy[0] = False

    with open(source, 'r', encoding='utf-8') as f:
        for raw_line in f:
            line = raw_line.rstrip('\n').rstrip('\r')
            if line == '':
                flush()
                continue
            if line.startswith('#~'):   # obsolete
                continue
            if line.startswith('#.'):   # translator note
                continue
            if line.startswith('#,'):
                if 'fuzzy' in line:
                    fuzzy[0] = True
                continue
            if line.startswith('#:'):
                # EVERY TOKEN, not the whole line: a line may hold an
                # identifier and a source reference together. A source
                # reference is a path or ends in a line number; anything else
                # is an identifier. LazUtils turns ':' into '.' and
                # lower-cases, so the key is normalised the same way.
                rest = line[2:].strip()
                for tok in re.split(r'\s+', rest):
                    if tok == '' or re.search(r'[/\\]', tok) or re.search(r':\d+$', tok):
                        continue
                    k = tok.replace(':', '.').lower()
                    if k not in keys:
                        keys.append(k)
                continue
            if line.startswith('#'):
                continue
            # \r -> \n: the one line break escape LazUtils decodes.
            block.append(convert_to_lazutils_escapes(line))
    flush()

    out = []
    kept = 0
    fuzzy_kept = 0
    for s in slots:
        if s['key'] is not None:
            out.append('#: ' + s['key'])
        out.extend(s['body'])
        out.append('')
        if s['fuzzy']:
            fuzzy_kept += 1
        else:
            kept += 1

    # FAIL RATHER THAN SHIP A \r. It would reach the screen as the letter r,
    # silently, in a build that is otherwise green.
    for o in out:
        if has_cr_escape(o):
            raise RuntimeError(
                "make_language_res: a \\r escape survived into the shipped copy of "
                "%s -- LazUtils would show it as the letter r (lazutf8.pas:1044): %s" % (source, o)
            )

    with open(dest, 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join(out))
        if out:
            f.write('\n')

    return kept, fuzzy_kept, shadowed[0]


def find_fpcres():
    """fpcres ships beside fpc on every platform this project builds. FPC_HOME
    is the same override Find-Toolchain.ps1 honours on Windows; elsewhere PATH
    is enough, because there is no x86_64-win64-specific pairing question for
    a plain text-resource compile."""
    home = os.environ.get('FPC_HOME')
    if home:
        for cand in (os.path.join(home, 'fpcres'), os.path.join(home, 'bin', 'fpcres')):
            if os.path.isfile(cand):
                return cand
    found = shutil.which('fpcres')
    if found:
        return found
    # A non-interactive shell's PATH does not always carry Homebrew's bin
    # directory (seen on mac-ci: an ssh session missed /opt/homebrew/bin even
    # though the real CI job's PATH has it) -- these are the common package
    # layouts, tried as a fallback rather than the first guess.
    for cand in ('/opt/homebrew/bin/fpcres', '/usr/local/bin/fpcres', '/usr/bin/fpcres'):
        if os.path.isfile(cand):
            return cand
    return None


def find_lazarus_dir():
    """Where to find the LCL's own lclstrconsts.<lang>.po catalogues. LAZARUS_DIR
    is the same override Find-Toolchain.ps1 honours. Not finding one is NOT
    fatal here -- unlike the Windows x86_64-win64 build, this script's own
    output does not need LCL units, only the plain-text .po files beside them,
    and a language simply ships without its LCL_<LANG> entry if none is found."""
    env = os.environ.get('LAZARUS_DIR')
    if env and os.path.isdir(os.path.join(env, 'lcl', 'languages')):
        return env
    candidates = [
        os.path.expanduser('~/lazarus'),
        os.path.expanduser('~/fpcupdeluxe/lazarus'),
        '/usr/share/lazarus',
        '/usr/lib/lazarus',
        '/opt/homebrew/share/lazarus',
        '/usr/local/share/lazarus',
    ]
    for base in candidates:
        if os.path.isdir(base):
            # fpcupdeluxe/distro layouts sometimes nest a version directory
            # under the base (e.g. /usr/share/lazarus/<ver>); try both.
            direct = os.path.join(base, 'lcl', 'languages')
            if os.path.isdir(direct):
                return base
            try:
                for entry in sorted(os.listdir(base), reverse=True):
                    nested = os.path.join(base, entry, 'lcl', 'languages')
                    if os.path.isdir(nested):
                        return os.path.join(base, entry)
            except OSError:
                pass
    return None


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--repo', default=os.path.dirname(os.path.dirname(SCRIPT_DIR)))
    parser.add_argument('--out-res', default='')
    parser.add_argument('--reviewed-only', action='store_true',
                         help='Ship only entries a human has reviewed -- see the FUZZY note.')
    parser.add_argument('--quiet', action='store_true')
    args = parser.parse_args()

    repo = os.path.abspath(args.repo)
    res = args.out_res or os.path.join(repo, 'tr4w', 'res', 'tr4w_languages.res')
    i18n_dir = os.path.join(repo, 'i18n')

    fpcres = find_fpcres()
    if not fpcres:
        print('make_language_res: fpcres not found (checked FPC_HOME and PATH)', file=sys.stderr)
        return 2

    laz_dir = find_lazarus_dir()
    if not laz_dir and not args.quiet:
        print('  WARNING: no Lazarus install found (set LAZARUS_DIR) -- '
              'shipping without the LCL\'s own translated dialogs/buttons.', file=sys.stderr)

    work = tempfile.mkdtemp(prefix='tr4wlang_')
    try:
        rc_lines = []
        total = 0
        total_fuzzy = 0

        po_files = sorted(glob.glob(os.path.join(i18n_dir, 'tr4w_*.po')))
        for po in po_files:
            base = os.path.basename(po)
            lang = base[len('tr4w_'):-len('.po')]
            trim = os.path.join(work, lang + '.po')
            kept, fuzzy, shadowed = write_trimmed_catalogue(po, trim, include_fuzzy=not args.reviewed_only)
            total += kept
            total_fuzzy += fuzzy

            # RCDATA named TR4W_<LANG> in upper case -- the runtime asks for
            # exactly that. Forward slashes: the resource compiler treats a
            # backslash as an escape.
            rc_lines.append('TR4W_%s RCDATA "%s"' % (lang.upper(), trim.replace('\\', '/')))

            if laz_dir:
                lcl = os.path.join(laz_dir, 'lcl', 'languages', 'lclstrconsts.%s.po' % lang)
                if os.path.isfile(lcl):
                    lcl_copy = os.path.join(work, 'lcl_%s.po' % lang)
                    shutil.copyfile(lcl, lcl_copy)
                    rc_lines.append('LCL_%s RCDATA "%s"' % (lang.upper(), lcl_copy.replace('\\', '/')))

            if not args.quiet:
                kb = round(os.path.getsize(trim) / 1024)
                print('  %-6s %5d reviewed + %5d unreviewed  %4d KB  %4d twins' %
                      (lang, kept, fuzzy, kb, shadowed))

        rc_path = os.path.join(work, 'tr4w_languages.rc')
        with open(rc_path, 'w', encoding='utf-8', newline='\n') as f:
            f.write('\n'.join(rc_lines))
            if rc_lines:
                f.write('\n')

        os.makedirs(os.path.dirname(res), exist_ok=True)
        proc = subprocess.run([fpcres, '-of', 'res', '-o', res, rc_path],
                               capture_output=True, text=True)
        if proc.returncode != 0 or not os.path.isfile(res):
            print(proc.stdout, file=sys.stderr)
            print(proc.stderr, file=sys.stderr)
            raise RuntimeError('fpcres failed on %s' % rc_path)

        mode = 'reviewed-only' if args.reviewed_only else LANGUAGE_RES_MODE_DEFAULT
        write_language_stamp(repo, res, mode)

        size = round(os.path.getsize(res) / 1024)
        ours = sum(1 for l in rc_lines if l.startswith('TR4W_'))
        lcls = sum(1 for l in rc_lines if l.startswith('LCL_'))
        print('make_language_res: %d reviewed + %d unreviewed entries across %d language(s) -> %s (%d KB)' %
              (total, total_fuzzy, ours, os.path.basename(res), size))
        print('  plus %d Lazarus catalogue(s), so the LCL own strings translate too' % lcls)
        if args.reviewed_only:
            print('  --reviewed-only: fuzzy entries were dropped; the binary carries only approved text.')
        else:
            print('  UNREVIEWED TEXT SHIPS. %d entries were fuzzy in the .po and are embedded' % total_fuzzy)
            print('  without the flag, which is what gets them past translations.pas:1223.')
        return 0
    finally:
        shutil.rmtree(work, ignore_errors=True)


if __name__ == '__main__':
    sys.exit(main())
