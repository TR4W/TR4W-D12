"""A deliberately narrow, loopback-only WinKey peer for serial bridge tests.

Replies identified as measured below come from the K1EL WK3.1 probe logs in
the VUKEYER repository, dated 2026-09-13. Setup commands without a measured
reply are consumed so TR4W can finish opening. Unknown commands fail closed.
This peer does not generate CW or model keying time.
"""

import argparse
import json
import socket
import sys
from pathlib import Path


class ProtocolError(Exception):
   pass


class WK3Peer:
   # Only commands needed for the observed probes and TR4W's open sequence.
   # A missing command is an error, so extending a test cannot silently pass.
   IMMEDIATE_LENGTHS = {
      0x01: 1,   # sidetone setting
      0x02: 1,   # speed
      0x07: 0,   # get pot
      0x09: 1,   # pin configuration
      0x0A: 0,   # clear buffer
      0x0B: 1,   # key immediate
      0x0F: 15,  # load defaults
      0x13: 0,   # null
      0x15: 0,   # request status
   }
   ADMIN_LENGTHS = {
      0x00: 1,   # Calibrate; RUMlogNG session trace, not K1EL probe
      0x02: 0,   # host open
      0x03: 0,   # host close
      0x04: 1,   # echo
      0x0A: 0,   # WK1 status mode
      0x0B: 0,   # WK2 status mode
   }

   def __init__(self, pot_step=8):
      if not 0 <= pot_step <= 63:
         raise ValueError("pot step must be between 0 and 63")
      self.pot_step = pot_step
      self.host_open = False
      self.wk2_mode = False
      self.command = None
      self.admin = False
      self.awaiting_subcommand = False
      self.remaining = 0
      self.parameters = bytearray()

   def feed(self, data):
      replies = bytearray()
      for value in data:
         if self.remaining:
            self.parameters.append(value)
            self.remaining -= 1
            if self.remaining == 0:
               replies.extend(self._finish())
            continue

         if self.awaiting_subcommand:
            self.awaiting_subcommand = False
            self.command = value
            self.remaining = self.ADMIN_LENGTHS.get(value, -1)
            if self.remaining < 0:
               raise ProtocolError(f"unsupported admin command 00 {value:02x}")
            if self.remaining == 0:
               replies.extend(self._finish())
            continue

         if value == 0x00:
            self.admin = True
            self.awaiting_subcommand = True
            continue

         self.admin = False
         self.command = value
         self.remaining = self.IMMEDIATE_LENGTHS.get(value, -1)
         if self.remaining < 0:
            raise ProtocolError(f"unsupported immediate command {value:02x}")
         if self.remaining == 0:
            replies.extend(self._finish())
      return bytes(replies)

   def _finish(self):
      command = self.command
      parameters = bytes(self.parameters)
      self.command = None
      self.parameters.clear()
      if self.admin:
         if command == 0x02:
            self.host_open = True
            self.wk2_mode = False
            return b"\x1f"  # measured K1EL WK3.1 host-open reply
         if command == 0x03:
            self.host_open = False
            return b""
         if command == 0x04:
            return parameters  # measured before and after host open
         if command == 0x0A:
            self.wk2_mode = False
         if command == 0x0B:
            self.wk2_mode = True
            return b"\xc8" if self.host_open else b""
         return b""

      if command == 0x07:
         return bytes((0x80 | self.pot_step,))
      if command == 0x15:
         return b"\xc0"  # measured idle status
      if command == 0x0A:
         return b"\xc0" if self.host_open else b""
      if command == 0x0B and self.host_open:
         if parameters[0]:
            return b"\xd0\xd4" if self.wk2_mode else b"\xd8\xdc"
         return b"\xc0"
      return b""


def serve_client(client, record_path=None):
   peer = WK3Peer()
   with client:
      while True:
         data = client.recv(4096)
         if not data:
            return
         try:
            reply = peer.feed(data)
         except ProtocolError as error:
            print(str(error), file=sys.stderr, flush=True)
            return
         if record_path is not None:
            with record_path.open("a", encoding="utf-8") as stream:
               stream.write(json.dumps({"rx": data.hex(), "tx": reply.hex()}) + "\n")
         if reply:
            client.sendall(reply)


def serve(port, record_path=None):
   with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as server:
      server.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
      server.bind(("127.0.0.1", port))
      server.listen(1)
      print(f"WK3 test peer listening on 127.0.0.1:{server.getsockname()[1]}", flush=True)
      while True:
         client, _ = server.accept()
         serve_client(client, record_path)


def main():
   parser = argparse.ArgumentParser(description=__doc__)
   parser.add_argument("--port", type=int, default=8088)
   parser.add_argument("--record", type=Path)
   args = parser.parse_args()
   serve(args.port, args.record)


if __name__ == "__main__":
   main()
