"""A deliberately narrow, loopback-only WinKey peer for serial bridge tests.

Replies identified as measured below come from the K1EL WK3.1 probe logs in
the VUKEYER repository, dated 2026-09-13. Setup commands without a measured
reply are consumed so TR4W can finish opening. Unknown commands fail closed.

CW text is answered as NY4I's WinKeyer 3 (firmware 31) answered it on 2026-12-24:
C4 (busy), each character as it is sent, C0 (idle). When each one comes is worked
out from the speed (PARIS), not recorded. The memory dump is CONSTRUCTED: only its
length (288 bytes, from the same keyer) and the bytes TR4W reads a sidetone from
mean anything. This peer keys nothing.
"""

import argparse
import json
import os
import socket
import sys
import threading
import time
from collections import deque
from pathlib import Path


MORSE = {
   "A": ".-", "B": "-...", "C": "-.-.", "D": "-..", "E": ".", "F": "..-.", "G": "--.", "H": "....", "I": "..",
   "J": ".---", "K": "-.-", "L": ".-..", "M": "--", "N": "-.", "O": "---", "P": ".--.", "Q": "--.-", "R": ".-.",
   "S": "...", "T": "-", "U": "..-", "V": "...-", "W": ".--", "X": "-..-", "Y": "-.--", "Z": "--..",
   "0": "-----", "1": ".----", "2": "..---", "3": "...--", "4": "....-", "5": ".....", "6": "-....", "7": "--...",
   "8": "---..", "9": "----.", ".": ".-.-.-", "/": "-..-.", "?": "..--.."}
MEMORY_BYTES = 288
BUSY, IDLE = 0xC4, 0xC0
# On Windows, Python hears Ctrl-C only between two waits: none is longer than this.
LONGEST_WAIT = 0.25


IMMEDIATE_NAMES = {0x01: "sidetone", 0x02: "speed", 0x03: "weighting", 0x04: "PTT lead and tail", 0x05: "pot range",
   0x07: "read the pot", 0x08: "backspace", 0x09: "key port and pins", 0x0A: "clear", 0x0B: "key down or up",
   0x0E: "mode", 0x0F: "load settings", 0x13: "null", 0x15: "read the status", 0x17: "dit-dah ratio", 0x18: "PTT",
   0x1C: "speed inside the text"}
ADMIN_NAMES = {0x00: "calibrate", 0x02: "host open", 0x03: "host close", 0x04: "echo test", 0x0A: "WK1 mode",
   0x0B: "WK2 mode", 0x0C: "read the memory"}


class ProtocolError(Exception):
   pass


def dits(character):
   """How long CHARACTER lasts, in dits, with the space after it. PARIS and a
   word space are 50."""
   if character == " ":
      return 4      # three are part of the character before it
   if character == "|":
      return 0.5    # the half space TR4W sends for ^
   return sum(1 if element == "." else 3 for element in MORSE[character]) + len(MORSE[character]) - 1 + 3


class WK3Peer:
   # Only commands needed for the observed probes and TR4W's open sequence.
   # A missing command is an error, so extending a test cannot silently pass.
   IMMEDIATE_LENGTHS = {
      0x01: 1,   # sidetone setting
      0x02: 1,   # speed, 0: the pot sets it
      0x03: 1,   # weighting
      0x04: 2,   # PTT lead and tail
      0x05: 3,   # pot minimum, range, 0
      0x07: 0,   # get pot
      0x08: 0,   # backspace
      0x09: 1,   # pin configuration
      0x0A: 0,   # clear buffer
      0x0B: 1,   # key immediate
      0x0E: 1,   # mode register
      0x0F: 15,  # load defaults
      0x13: 0,   # null
      0x15: 0,   # request status
      0x17: 1,   # dit-dah ratio
      0x18: 1,   # PTT, in its turn with the text
      0x1C: 1,   # speed, in its turn with the text
   }
   ADMIN_LENGTHS = {
      0x00: 1,   # Calibrate; RUMlogNG session trace, not K1EL probe
      0x02: 0,   # host open
      0x03: 0,   # host close
      0x04: 1,   # echo
      0x0A: 0,   # WK1 status mode
      0x0B: 0,   # WK2 status mode
      0x0C: 0,   # dump the memory; TR4W asks with the host closed
   }

   def __init__(self, pot_step=8, sidetone_hz=500):
      if not 0 <= pot_step <= 63:
         raise ValueError("pot step must be between 0 and 63")
      if not 245 < sidetone_hz <= 4167:
         raise ValueError("sidetone must be between 246 and 4167 Hz")
      self.sidetone_hz = sidetone_hz
      self.teller = None
      self.pot_minimum = 10
      self.speed = 0          # 0: the pot's
      self.echo = True
      self.waiting = deque()  # text, and the commands that wait their turn in it
      self.sending = None     # (the character, when it is done)
      self.pot_step = pot_step
      self.host_open = False
      self.wk2_mode = False
      self.command = None
      self.admin = False
      self.awaiting_subcommand = False
      self.remaining = 0
      self.parameters = bytearray()

   def wpm(self):
      return max(self.speed or self.pot_minimum + self.pot_step, 1)

   def next_due(self):
      """When tick has something to do, or None."""
      return self.sending[1] if self.sending else None

   def tick(self, now):
      """What the keyer says by NOW without being asked: the text as it goes out."""
      replies = bytearray()
      while self.sending and self.sending[1] <= now:
         character, done = self.sending
         if self.echo:
            replies.append(ord(character))
         self.sending = None
         if not self._send_next(done):
            replies.append(IDLE)
      return bytes(replies)

   def _send_next(self, start):
      while self.waiting:
         item = self.waiting.popleft()
         if isinstance(item, str):
            self.sending = (item, start + dits(item) * 1.2 / self.wpm())
            return True
         command, value = item
         if command == 0x1C:
            self.speed = value
      return False

   def _add(self, item, now):
      """ITEM behind what waits already; busy is said when the first character starts."""
      self.waiting.append(item)
      if self.sending is None and self._send_next(now):
         return bytes((BUSY,))
      return b""

   def feed(self, data, now=None):
      now = time.monotonic() if now is None else now
      replies = bytearray(self.tick(now))
      text = ""
      for value in data:
         if self.remaining:
            self.parameters.append(value)
            self.remaining -= 1
            if self.remaining == 0:
               replies.extend(self._finish(now))
            continue

         if self.awaiting_subcommand:
            self.awaiting_subcommand = False
            self.command = value
            self.remaining = self.ADMIN_LENGTHS.get(value, -1)
            if self.remaining < 0:
               raise ProtocolError(f"unsupported admin command 00 {value:02x}")
            if self.remaining == 0:
               replies.extend(self._finish(now))
            continue

         if value == 0x00:
            self.admin = True
            self.awaiting_subcommand = True
            continue

         character = chr(value)
         if character in MORSE or character in " |":
            if not self.host_open:
               raise ProtocolError("text before the host open")
            replies.extend(self._add(character, now))
            text += character
            continue

         self.admin = False
         self.command = value
         self.remaining = self.IMMEDIATE_LENGTHS.get(value, -1)
         if self.remaining < 0:
            raise ProtocolError(f"unsupported immediate command {value:02x}")
         if self.remaining == 0:
            replies.extend(self._finish(now))
      if text and self.teller is not None:
         self.teller.text(text)
      return bytes(replies)

   def _memory(self):
      """CONSTRUCTED: byte 2 is 62500 / Hz, for the first of two users, with its weight 55,
      lead-in 2, tail 3, first extension 4, compensation 5, switchpoint 45 and ratio 52.
      The rest is empty."""
      memory = bytearray(MEMORY_BYTES)
      memory[2] = round(62500 / self.sidetone_hz)
      for place, value in ((3, 55), (4, 2), (5, 3), (8, 4), (9, 5), (11, 45), (12, 52)):
         memory[place] = value
      return bytes(memory)

   def _finish(self, now):
      command = self.command
      parameters = bytes(self.parameters)
      self.command = None
      self.parameters.clear()
      if self.teller is not None:
         self.teller.command(self.admin, command, parameters)
      if self.admin:
         if command == 0x02:
            self.host_open = True
            self.wk2_mode = False
            return b"\x1f"  # measured K1EL WK3.1 host-open reply
         if command == 0x03:
            self.host_open = False
            self.waiting.clear()
            self.sending = None
            return b""
         if command == 0x0C:
            if self.host_open:
               raise ProtocolError("memory dump with the host open")
            return self._memory()
         if command == 0x04:
            return parameters  # measured before and after host open
         if command == 0x0A:
            self.wk2_mode = False
         if command == 0x0B:
            self.wk2_mode = True
            return b"\xc8" if self.host_open else b""
         return b""

      if command == 0x02:
         self.speed = parameters[0]
      if command == 0x05:
         self.pot_minimum = parameters[0]
      if command == 0x08 and self.waiting:
         self.waiting.pop()
      if command == 0x0E:
         self.echo = bool(parameters[0] & 4)
      if command == 0x0F:
         self.echo = bool(parameters[0] & 4)
         self.speed, self.pot_minimum = parameters[1], parameters[6]
      if command in (0x18, 0x1C):
         return self._add((command, parameters[0]), now)
      if command == 0x07:
         return bytes((0x80 | self.pot_step,))
      if command == 0x15:
         return bytes((BUSY,)) if self.sending else b"\xc0"  # measured idle status
      if command == 0x0A:
         self.waiting.clear()
         self.sending = None
         return b"\xc0" if self.host_open else b""
      if command == 0x0B and self.host_open:
         if parameters[0]:
            return b"\xd0\xd4" if self.wk2_mode else b"\xd8\xdc"
         return b"\xc0"
      return b""


class Teller:
   """-v: one line for each command, each piece of text and each answer."""

   def __init__(self):
      self.echoed, self.busy = "", False

   def say(self, line):
      print(time.strftime("%H:%M:%S ") + line, flush=True)

   def command(self, admin, command, parameters):
      name = (ADMIN_NAMES if admin else IMMEDIATE_NAMES)[command]
      values = str(parameters[0]) if len(parameters) == 1 else parameters.hex(" ")
      self.say(("TR4W:  " + name + " " + values).rstrip())

   def text(self, text):
      self.say("TR4W:  text " + repr(text))

   def answer(self, data):
      if len(data) > 16:
         self.say("keyer: %d bytes of memory" % len(data))
         return
      for value in data:
         if value < 0x80:
            if self.busy:
               self.echoed += chr(value)
            else:
               self.say("keyer: %d (%02x)" % (value, value))
            continue
         if self.echoed:
            self.say("keyer: sent " + repr(self.echoed))
            self.echoed = ""
         if value >= 0xC0:
            self.busy = bool(value & 4)
            self.say("keyer: " + ("busy" if value & 4 else "idle") + " (%02x)" % value)
         else:
            self.say("keyer: pot at step %d (%02x)" % (value & 0x3F, value))


def drive(peer, read, write, record_path=None, teller=None):
   """Until the other end closes. READ(seconds) answers None when nothing came in
   that time, and b"" when the link is closed."""
   while True:
      due = peer.next_due()
      data = read(LONGEST_WAIT if due is None else min(max(due - time.monotonic(), 0.001), LONGEST_WAIT))
      if data == b"":
         return
      reply = peer.feed(data or b"")
      if record_path is not None and (data or reply):
         with record_path.open("a", encoding="utf-8") as stream:
            stream.write(json.dumps({"rx": (data or b"").hex(), "tx": reply.hex()}) + "\n")
      if reply:
         if teller is not None:
            teller.answer(reply)
         write(reply)


def serve_client(client, record_path=None, peer=None, teller=None):
   peer = peer or WK3Peer()
   peer.teller = teller

   def read(seconds):
      client.settimeout(seconds)
      try:
         return client.recv(4096)
      except socket.timeout:      # TimeoutError has this name only from Python 3.10
         return None
      finally:
         client.settimeout(None)

   with client:
      try:
         drive(peer, read, client.sendall, record_path, teller)
      except ProtocolError as error:
         print(str(error), file=sys.stderr, flush=True)
      except ConnectionError:
         print("TR4W went away", file=sys.stderr, flush=True)


def serve(port, record_path=None, sidetone_hz=500, verbose=False):
   with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as server:
      server.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
      server.bind(("127.0.0.1", port))
      server.listen(1)
      print(f"WK3 test peer listening on 127.0.0.1:{server.getsockname()[1]}. Ctrl-C stops it.", flush=True)
      server.settimeout(LONGEST_WAIT)
      while True:
         try:
            client, _ = server.accept()
         except socket.timeout:
            continue
         teller = Teller() if verbose else None
         if teller is not None:
            teller.say("TR4W connected")
         serve_client(client, record_path, WK3Peer(sidetone_hz=sidetone_hz), teller)
         if teller is not None:
            teller.say("TR4W disconnected")


def main():
   parser = argparse.ArgumentParser(description=__doc__)
   parser.add_argument("--port", type=int, default=8088)
   parser.add_argument("--record", type=Path)
   parser.add_argument("--sidetone", type=int, default=500, metavar="HZ", help="the keyer's own setting (default 500)")
   parser.add_argument("--stop-after", type=float, metavar="SECONDS", help="end by itself, for a test that may die")
   parser.add_argument("-v", "--verbose", action="store_true", help="show what TR4W sends and what is answered")
   args = parser.parse_args()
   if args.stop_after:
      timer = threading.Timer(args.stop_after, os._exit, (0,))
      timer.daemon = True
      timer.start()
   try:
      serve(args.port, args.record, args.sidetone, args.verbose)
   except KeyboardInterrupt:
      pass


if __name__ == "__main__":
   main()
