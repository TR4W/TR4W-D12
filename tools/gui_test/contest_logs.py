"""Where a run's contest logs and their exports are (issue 499).

A new contest's log goes to the run folder's databases folder; a log seeded into
the run folder itself is still listed and opened there. An export goes to the
exports folder in both cases.
"""


def logs_in(run, pattern="*.db"):
   """Every contest log of a run, the databases folder's first."""
   return sorted((run / "databases").glob(pattern)) + sorted(run.glob(pattern))


def export_of(run, database, suffix):
   """The path TR4W exports a log to; suffix is ".adi", ".log" or ".csv"."""
   return run / "exports" / (database.stem + suffix)
