"""The full-disk case's cleanup touches only what is provably its own (issue 311).

These run the REAL PowerShell of full_disk_volume, on this machine, over a scratch
folder. No disk is made or removed: without the disk image the cleanup never reaches
diskpart or a process. Making and removing the disk itself is seen on the VM.
"""

import json
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

import full_disk_volume as volume


def powershell(text):
   return subprocess.run(["powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-Command", text],
      capture_output=True, text=True, timeout=60)


@unittest.skipUnless(sys.platform == "win32", "Windows PowerShell")
class CleanupTests(unittest.TestCase):
   def setUp(self):
      self.top = Path(tempfile.mkdtemp(prefix="tr4w-fulldisk-test-")).resolve()
      self.folder = self.top / "fulldisk"
      self.addCleanup(shutil.rmtree, self.top, ignore_errors=True)

   def cleanup(self):
      return powershell(volume.script(volume.CLEANUP, folder=str(self.folder), root=str(self.top)))

   def test_nothing_there_is_clean(self):
      done = self.cleanup()
      self.assertEqual(done.returncode, 0, done.stderr)
      self.assertEqual(done.stdout.strip(), "clean")

   def test_an_unexpected_file_is_kept_and_refused_without_the_image(self):
      self.folder.mkdir()
      other, own = self.folder / "somebody-elses.txt", self.folder / "attach.txt"
      other.write_text("keep me", encoding="ascii")
      own.write_text("ours", encoding="ascii")
      done = self.cleanup()
      self.assertNotEqual(done.returncode, 0)
      self.assertIn("nothing was removed", done.stderr)
      self.assertEqual(other.read_text(encoding="ascii"), "keep me")
      self.assertTrue(own.is_file(), "refused before anything was removed")

   def test_an_unexpected_folder_is_kept_even_under_a_known_name(self):
      inside = self.folder / "attach.txt" / "file.txt"
      inside.parent.mkdir(parents=True)
      inside.write_text("keep me", encoding="ascii")
      self.assertNotEqual(self.cleanup().returncode, 0)
      self.assertTrue(inside.is_file())

   def test_its_own_leftovers_are_removed(self):
      self.folder.mkdir()
      for name in ("attach.txt", "detach.txt"):
         (self.folder / name).write_text("ours", encoding="ascii")
      done = self.cleanup()
      self.assertEqual(done.returncode, 0, done.stderr)
      self.assertFalse(self.folder.exists())
      self.assertTrue(self.top.is_dir())


@unittest.skipUnless(sys.platform == "win32", "Windows PowerShell")
class ProcessOwnershipTests(unittest.TestCase):
   def setUp(self):
      self.top = Path(tempfile.mkdtemp(prefix="tr4w-fulldisk-test-")).resolve()
      self.addCleanup(shutil.rmtree, self.top, ignore_errors=True)
      self.exe = self.top / "bench-main-1" / "app" / "tr4w_fpc.exe"
      self.line = '"%s" V:\\runs\\suite-1-full-disk\\databases\\x.db --settings V:\\runs\\suite-1-full-disk\\tr4w.json' % self.exe
      record = self.top / "bench-main-1" / "runs" / "suite-1-full-disk" / "owned-process.json"
      record.parent.mkdir(parents=True)
      record.write_text(json.dumps({"pid": 4242, "executable": str(self.exe)}), encoding="utf-8")

   def owned(self, pid=4242, exe=None, line=None):
      def quoted(value):
         return "'" + str(value).replace("'", "''") + "'"
      done = powershell(volume.script(volume.OWNED, root=str(self.top)) +
         "\nTest-OwnedProcess ([pscustomobject]@{ProcessId=%d;ExecutablePath=%s;CommandLine=%s})" % (
            pid, quoted(exe or self.exe), quoted(self.line if line is None else line)))
      self.assertEqual(done.returncode, 0, done.stderr)
      self.assertIn(done.stdout.strip(), ("True", "False"))
      return done.stdout.strip() == "True"

   def test_the_recorded_process_is_ours(self):
      self.assertTrue(self.owned())

   def test_another_process_id_is_not(self):
      self.assertFalse(self.owned(pid=4243))

   def test_a_program_from_elsewhere_is_not(self):
      self.assertFalse(self.owned(exe=r"C:\TR4W\tr4w_fpc.exe"))

   def test_a_run_with_no_record_is_not(self):
      self.assertFalse(self.owned(line=self.line.replace("suite-1-", "suite-2-")))

   def test_a_program_not_running_on_the_test_volume_is_not(self):
      self.assertFalse(self.owned(line=self.line.replace("V:\\", "C:\\")))


class CleanupOrderTests(unittest.TestCase):
   def test_every_refusal_comes_before_the_first_change(self):
      text = volume.CLEANUP[len(volume.OWNED):]
      first_change = min(text.index(word) for word in ("Stop-Process", "Set-Content", "diskpart", "Remove-Item"))
      for refusal in ("nothing was removed", "is not on the test disk", "Not the test disk", "not the test size",
            "Not the test volume", "names another disk", "not this test's own"):
         self.assertLess(text.index(refusal), first_change, refusal)
      self.assertNotIn("-Recurse", text)


if __name__ == "__main__":
   unittest.main()
