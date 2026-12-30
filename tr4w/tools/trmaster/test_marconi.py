"""
Tests for the Marconi Club member list in trmaster_build.py: the number and the call
are taken as from the CWops roster, the name only when nothing better names the call.
Plain asserts; run:  python -I test_marconi.py    No network.
"""

import os
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import trmaster_build as tb
import trmaster_codec as tc


def check(got, want, label):
   assert got == want, "%s: got %r, wanted %r" % (label, got, want)


def parse(text):
   with tempfile.TemporaryDirectory() as d:
      path = os.path.join(d, "marconi.csv")
      with open(path, "w", encoding="utf-8", newline="") as f:
         f.write(text)
      return tb.parse_marconi_csv(path)


def test_the_list():
   got = parse("MC number;Call;Name\r\nMC1;K1AAA;Baldur\r\nMC8;K1BBB;Pres.SHSC\r\n"
               "MC9;N0CALL;no_name\r\n;K1CCC;Tom\r\nMC10;K1DDD\r\n")
   check(got, {"K1AAA": {"User3": "1", "Name": "BALDUR"}, "K1BBB": {"User3": "8"}},
         "number and name; a title is no name; the placeholder and broken rows are out")


def test_anything_else_stops_the_build():
   for text in ("", "<html>503</html>", "MC number;Call;Name\r\n"):
      try:
         parse(text)
      except ValueError:
         continue
      raise AssertionError("accepted %r" % text)


def test_the_name_ranks_below_qrz_and_the_call_is_added():
   marconi = {"K1AAA": {"User3": "1", "Name": "THOMAS"},
              "K1BBB": {"User3": "2", "Name": "MARIO"}}
   names = tb.add_missing_names({"K1AAA": "TOM"},
                                {c: m["Name"] for c, m in marconi.items()})
   merged = tb.merge(set(), {}, {}, {}, {}, {}, names, marconi=marconi)
   want = {"K1AAA": {"User3": "1", "Name": "TOM"}, "K1BBB": {"User3": "2", "Name": "MARIO"}}
   check(merged, want, "merged")
   with tempfile.TemporaryDirectory() as d:
      path = os.path.join(d, "out.dta")
      tc.write_dta(path, merged)
      check(tc.read_dta(path)["calls"], want, "read back from the file")


if __name__ == "__main__":
   for name, test in sorted(globals().items()):
      if name.startswith("test_"):
         test()
         print("PASS", name)
