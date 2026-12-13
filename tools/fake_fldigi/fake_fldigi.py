"""A stand-in for fldigi's XML-RPC server, for testing TR4W's side only.

Read README.md first: it says what this proves and what it does not.  Every
reply form below cites the fldigi source line it copies (checkout at
C:\\Users\\toms\\projects\\fldigi, src/).  Where neither the source nor a capture
from a real fldigi says what happens, the behaviour is marked UNVERIFIED here,
in the README, and in the call log, and is kept to the plainest form.

Python standard library only.  One thread per connection.
"""

import argparse
import base64
import socket
import socketserver
import sys
import threading
import time
import urllib.parse
import xmlrpc.client

# xmlrpcpp/XmlRpcUtil.cpp:40 XMLRPC_VERSION; written by generateHeader.
SERVER_NAME = "XMLRPC++ 0.8"
# The version a real fldigi on this PC answered (status_log.txt,
# "fldigi.version_string: 4.2.13", 2026-12-13).
DEFAULT_VERSION = "4.2.13"
# fl_digi.cxx:9284 RAW_BUFF_LEN: a buffer that reaches it is emptied, then the
# new byte is added (add_rx_char / add_tx_char).
RAW_BUFF_LEN = 4096

# Methods real fldigi has and TR4W's client knows, but this fake does not
# model.  They fault with a fake-specific text so nobody reads the fault as
# fldigi's behaviour.
NOT_MODELLED = {"fldigi.name_version", "modem.get_name", "modem.set_by_name",
   "modem.set_carrier", "modem.get_carrier", "main.tune", "rxtx.get_data"}


def xml_encode(text):
   # XmlRpcUtil.cpp:263-264: exactly these five, nothing numeric.
   out = []
   for ch in text:
      out.append({"<": "&lt;", ">": "&gt;", "&": "&amp;", "'": "&apos;", '"': "&quot;"}.get(ch, ch))
   return "".join(out)


def string_value(text):
   # XmlRpcValue.cpp:459 stringToXml: bare <value>, no <string> tag.
   return "<value>" + xml_encode(text) + "</value>"


def nil_value():
   # xmlrpc.cxx:109 value_nil is a plain XmlRpcValue (TypeInvalid), and
   # XmlRpcServer.cpp:430-431 turns an invalid result into std::string(), so a
   # no-value method answers an EMPTY STRING VALUE, never <nil/>.
   return string_value("")


def base64_value(data):
   # XmlRpcValue.cpp:525-538 and XmlRpcBase64.h put(): a bare "\n" after every
   # 18 full groups (72 characters), including after the last group when the
   # length is a multiple of 54 bytes; a short final group ends the text.
   encoded = base64.b64encode(data).decode("ascii")
   pieces = []
   for start in range(0, len(encoded), 4):
      pieces.append(encoded[start:start + 4])
      group = start // 4
      if group % 18 == 17 and len(encoded[start:start + 4]) == 4 and not encoded[start:start + 4].endswith("="):
         pieces.append("\n")
   return "<value><base64>" + "".join(pieces) + "</base64></value>"


def response_body(value_xml):
   # XmlRpcServer.cpp:490-496 RESPONSE_1 / RESPONSE_2.
   return ("<?xml version=\"1.0\"?>\r\n<methodResponse><params><param>\r\n\t" + value_xml +
      "\r\n</param></params></methodResponse>\r\n")


def fault_body(text, code=-1):
   # XmlRpcServer.cpp:525-535; the struct is a std::map (XmlRpcValue.h:61), so
   # faultCode sorts before faultString; an int is <i4> (XmlRpcValue.cpp:414).
   struct = ("<value><struct><member><name>faultCode</name><value><i4>" + str(code) +
      "</i4></value></member><member><name>faultString</name>" + string_value(text) +
      "</member></struct></value>")
   return "<?xml version=\"1.0\"?>\r\n<methodResponse><fault>\r\n\t" + struct + "\r\n</fault></methodResponse>\r\n"


def http_reply(body):
   # XmlRpcServer.cpp:507-520 generateHeader.
   data = body.encode("utf-8")
   header = ("HTTP/1.1 200 OK\r\nServer: " + SERVER_NAME + "\r\nContent-Type: text/xml\r\nContent-length: " +
      str(len(data)) + "\r\n\r\n")
   return header.encode("ascii") + data


class FakeState:
   """Everything a request can change, under one lock."""

   def __init__(self, options, log):
      self.options = options
      self.log = log
      self.lock = threading.Lock()
      self.tx_text = ""          # the TX widget's text, not yet sent
      self.transmitting = False
      self.ending = False        # ^r has been consumed: next state poll is RX
      self.rx_buffer = bytearray()
      self.tx_buffer = bytearray()
      self.requests = 0
      self.main_tx_calls = 0
      self.stall_until = 0.0
      self.stalled_once = False
      self.feeder_started = False
      self.rx_delivered = 0      # bytes handed out by rx.get_data

   # --- buffers ------------------------------------------------------------
   @staticmethod
   def _add(buffer, data):
      for byte in data:
         if len(buffer) == RAW_BUFF_LEN:
            buffer.clear()
         buffer.append(byte)

   def add_rx(self, data):
      with self.lock:
         self._add(self.rx_buffer, data)

   def take(self, buffer):
      data = bytes(buffer)
      buffer.clear()
      return data

   # --- the transmission ---------------------------------------------------
   def _advance_tx(self):
      """Called on each main.get_trx_state while transmitting.  FAKE-DEFINED,
      counted in polls not time: send up to --tx-chars-per-poll characters
      into the tx.get_data buffer.  The first poll after main.tx always
      answers TX, so TR4W sees the transmission begin."""
      if self.ending:
         self.transmitting = False
         self.ending = False
         return "RX"
      budget = self.options.tx_chars_per_poll
      while budget > 0 and self.tx_text:
         if self.tx_text.startswith("^r"):
            # fl_digi.cxx:9938 get_tx_char case 'r': clears the TX text and returns
            # ETX; the token itself is not transmitted.
            self.tx_text = ""
            self.ending = True
            break
         self._add(self.tx_buffer, self.tx_text[0].encode("utf-8"))
         self.tx_text = self.tx_text[1:]
         budget -= 1
      if self.tx_text.startswith("^r"):
         self.tx_text = ""
         self.ending = True
      return "TX"

   def call(self, method, params):
      """Answer one method.  Returns (body, note) where note is logged."""
      with self.lock:
         if method == "fldigi.version":
            return response_body(string_value(self.options.version)), ""
         if method == "main.get_trx_state":
            # xmlrpc.cxx:2108: "TX" (also TUNE), "RX", or "OTHER".
            state = self._advance_tx() if self.transmitting else "RX"
            return response_body(string_value(state)), state
         if method == "text.add_tx":
            self.tx_text += str(params[0]) if params else ""
            return response_body(nil_value()), ""
         if method == "text.add_tx_bytes":
            raw = bytes(params[0]) if params else b""
            # xmlrpc.cxx:3654-3659: std::string(char*) - a NUL ends the text.
            raw = raw.split(b"\x00", 1)[0]
            self.tx_text += raw.decode("utf-8", "replace")
            return response_body(nil_value()), ""
         if method == "text.clear_tx":
            self.tx_text = ""
            return response_body(nil_value()), ""
         if method == "main.tx":
            self.main_tx_calls += 1
            if self.main_tx_calls <= self.options.reject_main_tx:
               # FAKE-ONLY SYMPTOM: answers like fldigi but never transmits.
               return response_body(nil_value()), "ignored (--reject-main-tx; fake-only symptom)"
            self.transmitting = True
            self.ending = False
            return response_body(nil_value()), ""
         if method in ("main.rx", "main.abort"):
            # xmlrpc.cxx:1745 Main_rx, 1766 Main_abort.  UNVERIFIED: whether fldigi goes to RX at
            # once and what it does with unsent TX text; the fake answers RX
            # on the next poll and drops the unsent text.
            self.transmitting = False
            self.ending = False
            self.tx_text = ""
            return response_body(nil_value()), "UNVERIFIED: RX at once, unsent text dropped"
         if method == "rx.get_data":
            self._start_feeder()
            data = self.take(self.rx_buffer)
            # A test asserts the client TOOK every scripted byte, not only that
            # the fake fed them.
            self.rx_delivered += len(data)
            return response_body(base64_value(data)), repr(data)
         if method == "tx.get_data":
            data = self.take(self.tx_buffer)
            return response_body(base64_value(data)), repr(data)
         if method in NOT_MODELLED:
            return fault_body(method + ": not modelled by fake_fldigi"), "NOT MODELLED (real fldigi answers this)"
         # XmlRpcServer.cpp:353 and generateFaultResponse's default code -1.
         return fault_body(method + ": unknown method name"), "unknown"

   # --- the RX script -------------------------------------------------------
   def _start_feeder(self):
      if self.feeder_started or not self.options.rx_script_bytes:
         return
      self.feeder_started = True
      thread = threading.Thread(target=self._feed, daemon=True)
      thread.start()

   def _feed(self):
      data = self.options.rx_script_bytes
      chunk = max(1, self.options.rx_chunk)
      for start in range(0, len(data), chunk):
         self.add_rx(data[start:start + chunk])
         self.log("feed " + repr(data[start:start + chunk]))
         time.sleep(self.options.rx_interval)
      self.log("feed complete " + str(len(data)) + " bytes")


def read_request(sock):
   """One HTTP request: (header text, body bytes), or None at EOF."""
   data = b""
   while b"\r\n\r\n" not in data and b"\n\n" not in data:
      piece = sock.recv(65536)
      if not piece:
         return None
      data += piece
   split = data.find(b"\r\n\r\n")
   head_len = split + 4 if split >= 0 else data.find(b"\n\n") + 2
   header = data[:head_len].decode("latin-1")
   body = data[head_len:]
   length = 0
   for line in header.splitlines():
      if line.lower().startswith("content-length:"):
         length = int(line.split(":", 1)[1].strip())
   while len(body) < length:
      piece = sock.recv(65536)
      if not piece:
         return None
      body += piece
   return header, body


def short(params):
   text = repr(params)
   return text if len(text) <= 80 else text[:77] + "..."


class Handler(socketserver.BaseRequestHandler):

   def handle(self):
      server = self.server
      state = server.state
      while True:
         request = read_request(self.request)
         if request is None:
            return
         header, body = request
         first = header.split("\r\n", 1)[0]
         if first.startswith("GET /feed"):
            # Test control, not part of fldigi: GET /feed?text=... appends to
            # the rx.get_data buffer.
            query = urllib.parse.urlparse(first.split(" ")[1]).query
            text = urllib.parse.parse_qs(query).get("text", [""])[0]
            state.add_rx(text.encode("utf-8"))
            server.log("feed (control) " + repr(text))
            self.request.sendall(b"HTTP/1.1 200 OK\r\nContent-length: 2\r\n\r\nok")
            return
         with state.lock:
            state.requests += 1
            count = state.requests
            stall = (server.options.stall_after > 0 and not state.stalled_once and
               count > server.options.stall_after)
            if stall:
               state.stalled_once = True
               state.stall_until = time.monotonic() + server.options.stall_seconds
            stalling = time.monotonic() < state.stall_until
         if server.options.upstream:
            server.proxy(header, body, self.request)
            return
         try:
            method, params = parse_call(body)
         except Exception as error:
            method, params = "?", ()
            server.log("unparsable request: " + str(error))
         if stalling:
            # FAKE-ONLY SYMPTOM: hold the connection unanswered, then close.
            server.log(method + " " + short(params) + " -> STALLED (fake-only symptom)")
            time.sleep(max(0.0, state.stall_until - time.monotonic()))
            return
         reply, note = state.call(method, params)
         server.log(method + " " + short(params) + (" -> " + note if note else ""))
         self.request.sendall(http_reply(reply))
         # XmlRpcServerConnection.cpp:139-145: HTTP/1.1 keeps the connection
         # unless the request says Connection: close (TR4W says so).
         if "connection: close" in header.lower() or "HTTP/1.0" in first:
            return


def parse_call(body):
   params, method = xmlrpc.client.loads(body.decode("utf-8"), use_builtin_types=True)
   return method, params


class FakeServer(socketserver.ThreadingTCPServer):
   daemon_threads = True
   allow_reuse_address = False

   def __init__(self, options):
      self.options = options
      self.log_stream = open(options.log, "a", encoding="utf-8") if options.log else None
      self.log_lock = threading.Lock()
      self.lines = []
      self.state = FakeState(options, self.log)
      super().__init__((options.host, options.port), Handler)

   def log(self, line):
      stamp = time.strftime("%H:%M:%S", time.gmtime()) + "Z "
      with self.log_lock:
         self.lines.append(line)
         print(stamp + line, flush=True)
         if self.log_stream:
            self.log_stream.write(stamp + line + "\n")
            self.log_stream.flush()

   def proxy(self, header, body, client):
      # --upstream/--record: pass the request to a real fldigi and record both.
      host, port = self.options.upstream.rsplit(":", 1)
      with socket.create_connection((host, int(port)), timeout=5) as upstream:
         upstream.sendall(header.encode("latin-1") + body)
         reply = b""
         while True:
            piece = upstream.recv(65536)
            if not piece:
               break
            reply += piece
            head, _, rest = reply.partition(b"\r\n\r\n")
            lengths = [l for l in head.split(b"\r\n") if l.lower().startswith(b"content-length:")]
            if lengths and len(rest) >= int(lengths[0].split(b":")[1]):
               break
      if self.options.record:
         with open(self.options.record, "ab") as stream:
            stream.write(b"=== REQUEST\r\n" + header.encode("latin-1") + body + b"\r\n=== REPLY\r\n" + reply + b"\r\n")
      self.log("proxied " + str(len(body)) + " -> " + str(len(reply)) + " bytes")
      client.sendall(reply)


def build_parser():
   parser = argparse.ArgumentParser(description="Stand-in fldigi XML-RPC server (see README.md)")
   parser.add_argument("--host", default="127.0.0.1")
   parser.add_argument("--port", type=int, default=7362)
   parser.add_argument("--version", default=DEFAULT_VERSION)
   parser.add_argument("--rx-script", help="file whose bytes are fed into rx.get_data")
   parser.add_argument("--rx-chunk", type=int, default=8)
   parser.add_argument("--rx-interval", type=float, default=0.3)
   parser.add_argument("--tx-chars-per-poll", type=int, default=64,
      help="FAKE-DEFINED: characters sent per main.get_trx_state while transmitting")
   parser.add_argument("--stall-after", type=int, default=0,
      help="after N requests, leave requests unanswered for --stall-seconds, once")
   parser.add_argument("--stall-seconds", type=float, default=12.0)
   parser.add_argument("--reject-main-tx", type=int, default=0,
      help="the first N main.tx calls answer but never transmit")
   parser.add_argument("--log", help="also append the call log to this file")
   parser.add_argument("--upstream", help="HOST:PORT of a real fldigi: pass every request through")
   parser.add_argument("--record", help="with --upstream, append raw request/reply pairs here")
   return parser


def make_server(argv):
   options = build_parser().parse_args(argv)
   options.rx_script_bytes = b""
   if options.rx_script:
      with open(options.rx_script, "rb") as stream:
         options.rx_script_bytes = stream.read()
   return FakeServer(options)


def main():
   server = make_server(sys.argv[1:])
   host, port = server.server_address
   server.log("fake_fldigi listening on " + host + ":" + str(port) + " (NOT fldigi; see README)")
   try:
      server.serve_forever()
   except KeyboardInterrupt:
      pass
   finally:
      server.server_close()


if __name__ == "__main__":
   main()
