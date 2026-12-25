"""Expose the WK3 test peer on a Unix PTY or one half of a virtual COM pair.

The virtual port is test infrastructure. It cannot model a removed USB device.
"""

import argparse
import os
import sys

from wk3_peer import ProtocolError, WK3Peer


def drive(read, write):
   peer = WK3Peer()
   while True:
      data = read()
      if not data:
         continue
      try:
         reply = peer.feed(data)
      except ProtocolError as error:
         raise RuntimeError(str(error)) from error
      if reply:
         write(reply)


def run_pty():
   if os.name == "nt":
      raise RuntimeError("a PTY is available only on Unix; use --serial on Windows")
   import pty
   import tty

   master, slave = pty.openpty()
   try:
      tty.setraw(slave)
      print(f"TR4W serial port: {os.ttyname(slave)}", flush=True)
      drive(lambda: os.read(master, 4096), lambda data: os.write(master, data))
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
      drive(lambda: link.read(4096), link.write)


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
   except (OSError, RuntimeError) as error:
      print(f"WK3 test peer: {error}", file=sys.stderr)
      return 1
   return 0


if __name__ == "__main__":
   sys.exit(main())
