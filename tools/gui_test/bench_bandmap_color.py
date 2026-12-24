"""Issue 528: a band map color changed in Preferences shows at Save.

   bench-save-bandmap   the band map open with spots on it and no more coming in;
                        BAND MAP OTHER BAND COLOR typed as another color: nothing
                        until Save, and at Save the map is drawn in it. Twice, so
                        that a map drawn anew by chance would have to do it twice.

The spots come from bench_backup_mult_slides.MockCluster on 127.0.0.1 and are on
40 m, while the main window is on 160 m. The picture is taken from the screen and
no window is brought forward for it, because that alone would draw the map again.
"""

import time

from PIL import ImageGrab

from bench_backup_mult_slides import MockCluster, PORT
from bench_parks398 import expect
from bench_preferences import write_value
from bench_specialcalls import Job as ClusterJob, seed as seed_cluster
from prefs_run import PrefsRun, guarded

SETTING = "BAND MAP OTHER BAND COLOR"


def steps(run, cluster):
   screen = ClusterJob(run.root, run.run_name, run.output, run.journal, cluster)

   def start():
      title = run.open_log()
      screen.app, screen.main = run.app, run.main
      screen.connect()
      screen.push()
      window = screen.window("Bandmap", "Band Map")
      # Clear of Preferences and of the shadow it casts on what is beside it.
      window.move_window(x=930, y=40, width=340, height=330)
      time.sleep(1.0)
      return title

   def colors(name):
      """How many pixels of the map have each of its commonest colors."""
      rect = screen.grid().rectangle()
      image = ImageGrab.grab(bbox=(rect.left, rect.top, rect.right, rect.bottom)).convert("RGB")
      image.save(run.output / ("map-" + name + ".png"))
      return {color: count for count, color in image.getcolors(1 << 24) if count > 200}

   def change(value, name):
      def action():
         prefs = run.open()
         prefs.move_window(x=0, y=0)
         control, seen = run.find(SETTING)
         before = colors(name + "-before")
         write_value(control, seen, value, run.journal)
         time.sleep(3.0)
         waiting = colors(name + "-chosen")
         expect(waiting == before, "The map changed before Save: " + repr((before, waiting)))
         run.save_prefs()
         time.sleep(1.0)
         after = colors(name + "-saved")
         run.cancel()
         # The fill of the frequency fields; the edges of the letters on it change too.
         gone, new = [max((one[color], color) for color in set(one) - set(other)) if set(one) - set(other) else None
            for one, other in ((before, after), (after, before))]
         expect(gone and new and new[0] > 1000 and abs(gone[0] - new[0]) < gone[0] // 10,
            "At Save the map's colors went from " + repr(before) + " to " + repr(after))
         return {"was": seen["value"], "gone": gone, "new": new}
      return action

   if run.step("start", start):
      if run.step("light-green", change("LIGHT GREEN", "green")):
         run.step("orange", change("ORANGE", "orange"))


def run(root, run_name, output, journal, phase):
   job = PrefsRun(root, run_name, output, journal)
   cluster = MockCluster(PORT)
   try:
      seed_cluster(job)
      return guarded(job, lambda: steps(job, cluster))
   finally:
      cluster.close()
