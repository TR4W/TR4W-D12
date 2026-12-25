"""Expose the WK3 test peer on a Unix PTY or one half of a virtual COM pair.

The virtual port is test infrastructure. It cannot model a removed USB device.
"""

import argparse
import os
import select
import sys

from wk3_peer import ProtocolError, WK3Peer, drive


def run_pty():
   if os.name == "nt":
      raise RuntimeError("a PTY is available only on Unix; use --serial on Windows")
   import pty
   import tty

   master, slave = pty.openpty()
   try:
      tty.setraw(slave)
      print(f"TR4W serial port: {os.ttyname(slave)}", flush=True)

      def read(seconds):
         ready, _, _ = select.select([master], [], [], seconds)
         return os.read(master, 4096) if ready else None

      drive(WK3Peer(), read, lambda data: os.write(master, data))
   finally:
      os.close(master)
      os.close(slave)


def run_serial(port):
   try:
      import serial
   except ImportError as error:
      raise RuntimeError("--serial requires pyserial") from error

   with serial.Serial(port, 1200, bytesize=8, parity="N", stopbits=1, timeout=0.2) as link:
      print(f"WK3 test peer on {port}", flush=True)

      def read(seconds):
         link.timeout = seconds
         return link.read(1) + link.read(link.in_waiting) or None

      drive(WK3Peer(), read, link.write)


def main():
   parser = argparse.ArgumentParser(description=__doc__)
   endpoint = parser.add_mutually_exclusive_group(required=True)
   endpoint.add_argument("--pty", action="store_true")
   endpoint.add_argument("--serial", metavar="PORT")
   args = parser.parse_args()
   try:
      if args.pty:
         run_pty()
      else:
         run_serial(args.serial)
   except KeyboardInterrupt:
      return 0
   except (OSError, RuntimeError, ProtocolError) as error:
      print(f"WK3 test peer: {error}", file=sys.stderr)
      return 1
   return 0


if __name__ == "__main__":
   sys.exit(main())
