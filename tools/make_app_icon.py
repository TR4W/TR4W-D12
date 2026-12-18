"""Render the TR4W application icon at every size macOS and Linux need,
from the one master that actually exists: tr4w/res/tr4w.ico.

Writes directly to tr4w/res/icon/tr4w_<size>.png -- the tracked art
build-unix.sh's mac_bundle_icon and its Linux icon loop both read, so this
script and that path never drift the way they had: the previous version of
this file wrote tools/tr4w_icon_<size>.png, a different directory AND a
different name, so getting its output into the tracked location needed an
unrecorded manual copy-and-rename step.

THERE IS NO LARGER MASTER ANYWHERE (NY4I, 2026-12-18, after an exhaustive
search of this machine, the D7 tree, and the shipped Windows installer's own
tr4w.exe): every .res file in both trees embeds the identical single 32x32
MAINICON, byte-identical to tr4w.ico. A prior agent session, faced with that
same 32x32 source, redrew its two-wedge mark from scratch at 1024px and
invented a "bowtie is an antenna" justification for the result -- which NY4I
confirms was never a real design decision, and the redraw drifted far enough
from the actual small icon that it read as a different, wrong image once it
reached a Finder window. Do not repeat that: there is no art here to
reinterpret, only one bitmap to enlarge faithfully.

So this upscales the ACTUAL pixels of tr4w.ico with Lanczos resampling --
every color and proportion preserved, no redrawing, no new interpretation.
It looks soft at the largest sizes, because stretching a 32x32 source 32x
has nowhere else to put the detail. That is the honest cost of there being
no bigger original, not a defect in this script.
"""
import os
from PIL import Image

TOOLS_DIR = os.path.dirname(os.path.abspath(__file__))
SOURCE = os.path.join(TOOLS_DIR, '..', 'tr4w', 'res', 'tr4w.ico')
OUT = os.path.join(TOOLS_DIR, '..', 'tr4w', 'res', 'icon')

src = Image.open(SOURCE).convert('RGBA')
for px in (1024, 512, 256, 128, 64, 32, 16):
   out_path = os.path.join(OUT, 'tr4w_%d.png' % px)
   src.resize((px, px), Image.LANCZOS).save(out_path)
   print('wrote ->', out_path)
