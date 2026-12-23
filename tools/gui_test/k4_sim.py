"""A K4 on 127.0.0.1 for the GUI harness: tools/radiosim's Elecraft personality
behind a TCP listener, recording EVERY frame TR4W sends (KY included).

radiosim's core has only a serial transport, so the listener is here. The
personality answers what it knows (IF, FA, FB, MD, DT, FT, ...); this wrapper
adds what the network K4 driver also sends: KY (CW text, accepted), TS (TX test
query, answered TS1 like the bench K4), PING (answered PONG: TR4W drops a
network K4 that is silent for 5 s, issue 455). Anything else is recorded and
not answered. Nothing here can key anything: there is no radio.

Frames go to <output>/k4sim-frames.jsonl: {"t": UTC, "conn": n, "rx": frame,
"reply": text or null}.
"""

import json
import socket
import threading
from datetime import datetime, timezone

from radiosim.core import RadioState
from radiosim.elecraft import Elecraft

HOST = "127.0.0.1"


class K4Sim:
   def __init__(self, port, record_path, vfo_a=28025000):
      if HOST != "127.0.0.1":
         raise RuntimeError("The simulator listens on loopback only")
      self.port = port
      self.record_path = record_path
      self.personality = Elecraft("Elecraft K4 (sim)", RadioState(vfo_a=vfo_a, vfo_b=vfo_a + 5000, mode="CW"))
      self.lock = threading.Lock()
      self.stop = threading.Event()
      self.connections = 0
      self.server = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
      self.server.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
      self.server.bind((HOST, port))
      self.server.listen(4)
      self.server.settimeout(0.5)
      threading.Thread(target=self.accept_loop, daemon=True).start()

   def record(self, conn, frame, reply):
      entry = {"t": datetime.now(timezone.utc).strftime("%H:%M:%S.%f")[:-3], "conn": conn, "rx": frame,
         "reply": reply}
      with self.lock:
         with self.record_path.open("a", encoding="utf-8") as stream:
            stream.write(json.dumps(entry) + "\n")

   def accept_loop(self):
      while not self.stop.is_set():
         try:
            client, _ = self.server.accept()
         except socket.timeout:
            continue
         except OSError:
            return
         self.connections += 1
         threading.Thread(target=self.serve, args=(client, self.connections), daemon=True).start()

   def answer(self, text):
      head = text[:2].upper()
      if head == "KY":
         return ""
      if head == "TS":
         return "TS1;"
      if text.upper().startswith("PING"):
         return "PONG;"
      reply = self.personality.handle(text.encode("ascii", "replace"))
      if reply is None:
         return None
      return reply

   def serve(self, client, conn):
      # Split on ';' WITHOUT radiosim's strip(): a KY frame's spaces are the evidence.
      buffer = b""
      client.settimeout(0.5)
      self.record(conn, "<connected>", None)
      try:
         while not self.stop.is_set():
            try:
               data = client.recv(4096)
            except socket.timeout:
               continue
            if not data:
               break
            buffer += data
            while b";" in buffer:
               frame, buffer = buffer.split(b";", 1)
               body = frame.decode("latin-1").lstrip("\r\n")
               if not body.strip():
                  continue
               text = body + ";"
               reply = self.answer(body)
               self.record(conn, text, reply)
               if reply:
                  client.sendall(reply.encode("ascii"))
      except OSError as error:
         self.record(conn, "<error " + repr(error) + ">", None)
      finally:
         self.record(conn, "<closed>", None)
         client.close()

   def close(self):
      self.stop.set()
      self.server.close()


def ky_frames(record_path, start_line=0):
   """The KY frames recorded from line start_line on, and the new line count."""
   if not record_path.exists():
      return [], start_line
   lines = record_path.read_text(encoding="utf-8").splitlines()
   found = [json.loads(line) for line in lines[start_line:]]
   return [entry["t"] + " " + entry["rx"] for entry in found if entry["rx"].upper().startswith("KY")], len(lines)
