"""Self-test for fake_fldigi.  Runs the server in-process on a free port
(port 0: never 7362, where a real fldigi may be listening) and speaks raw
XML-RPC over raw sockets, one request per connection as TR4W does.

   python -I -m unittest discover -s tools/fake_fldigi -p "test_*.py"
"""

import os
import socket
import sys
import threading
import time
import unittest
import xmlrpc.client

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fake_fldigi  # noqa: E402

SCRIPTS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "scripts")


def call_body(method, params_xml=""):
   # The shape TR4W's FldigiBuildCall writes: bare <value> strings.
   return ("<?xml version=\"1.0\"?><methodCall><methodName>" + method + "</methodName><params>" +
      params_xml + "</params></methodCall>")


def raw_call(port, method, params_xml="", timeout=3.0):
   body = call_body(method, params_xml).encode("utf-8")
   request = ("POST /RPC2 HTTP/1.1\r\nHost: 127.0.0.1\r\nContent-Type: text/xml\r\nContent-length: " +
      str(len(body)) + "\r\nConnection: close\r\n\r\n").encode("ascii") + body
   with socket.create_connection(("127.0.0.1", port), timeout=timeout) as sock:
      sock.sendall(request)
      reply = b""
      while True:
         piece = sock.recv(65536)
         if not piece:
            break
         reply += piece
   return reply


def body_of(reply):
   return reply.split(b"\r\n\r\n", 1)[1].decode("utf-8")


def value_of(reply):
   params, _ = xmlrpc.client.loads(body_of(reply), use_builtin_types=True)
   return params[0]


class FakeFldigiTest(unittest.TestCase):

   def start(self, *extra):
      server = fake_fldigi.make_server(["--port", "0"] + list(extra))
      server.log = lambda line: server.lines.append(line)
      server.state.log = server.log
      thread = threading.Thread(target=server.serve_forever, daemon=True)
      thread.start()
      self.addCleanup(server.server_close)
      self.addCleanup(server.shutdown)
      return server, server.server_address[1]

   def test_header_and_version(self):
      _, port = self.start()
      reply = raw_call(port, "fldigi.version")
      self.assertTrue(reply.startswith(b"HTTP/1.1 200 OK\r\nServer: XMLRPC++ 0.8\r\nContent-Type: text/xml\r\nContent-length: "))
      self.assertIn(b"<params><param>\r\n\t<value>4.2.13</value>\r\n</param></params>", reply)
      self.assertEqual(value_of(reply), "4.2.13")
      head, body = reply.split(b"\r\n\r\n", 1)
      self.assertEqual(int(head.split(b"Content-length: ")[1]), len(body))

   def test_no_value_method_is_empty_value_not_nil(self):
      _, port = self.start()
      for method in ("main.tx", "main.rx", "main.abort", "text.clear_tx"):
         reply = raw_call(port, method)
         self.assertIn(b"\t<value></value>\r\n", reply, method)
         self.assertNotIn(b"<nil/>", reply, method)
      reply = raw_call(port, "text.add_tx", "<param><value>a&amp;b</value></param>")
      self.assertIn(b"\t<value></value>\r\n", reply)

   def test_unknown_method_fault(self):
      _, port = self.start()
      text = body_of(raw_call(port, "no.such"))
      self.assertIn("<methodResponse><fault>\r\n\t<value><struct><member><name>faultCode</name>"
         "<value><i4>-1</i4></value></member><member><name>faultString</name>"
         "<value>no.such: unknown method name</value></member></struct></value>", text)
      with self.assertRaises(xmlrpc.client.Fault):
         xmlrpc.client.loads(text)
      text = body_of(raw_call(port, "main.tune"))
      self.assertIn("not modelled by fake_fldigi", text)

   def test_buffers_clear_on_read(self):
      server, port = self.start()
      empty = raw_call(port, "rx.get_data")
      self.assertIn(b"<value><base64></base64></value>", empty)
      server.state.add_rx(b"W4TA de W4AFC")
      self.assertEqual(value_of(raw_call(port, "rx.get_data")), b"W4TA de W4AFC")
      self.assertEqual(value_of(raw_call(port, "rx.get_data")), b"")
      self.assertEqual(value_of(raw_call(port, "tx.get_data")), b"")

   def test_base64_line_breaks(self):
      self.assertEqual(fake_fldigi.base64_value(b"x" * 54).count("\n"), 1)
      self.assertTrue(fake_fldigi.base64_value(b"x" * 54).endswith("\n</base64></value>"))
      self.assertEqual(fake_fldigi.base64_value(b"x" * 53).count("\n"), 0)
      self.assertEqual(fake_fldigi.base64_value(b"x" * 60).count("\n"), 1)

   def test_buffer_overflow_empties(self):
      server, _ = self.start()
      server.state.add_rx(b"a" * 4096 + b"b")
      self.assertEqual(bytes(server.state.rx_buffer), b"b")

   def test_tx_cycle_ends_on_caret_r(self):
      _, port = self.start("--tx-chars-per-poll", "4")
      raw_call(port, "text.add_tx", "<param><value>CQ TEST^r</value></param>")
      self.assertEqual(value_of(raw_call(port, "main.get_trx_state")), "RX")
      raw_call(port, "main.tx")
      states = [value_of(raw_call(port, "main.get_trx_state")) for _ in range(4)]
      self.assertEqual(states, ["TX", "TX", "RX", "RX"])
      self.assertEqual(value_of(raw_call(port, "tx.get_data")), b"CQ TEST")

   def test_tx_without_caret_r_stays_tx(self):
      _, port = self.start()
      raw_call(port, "text.add_tx", "<param><value>CQ</value></param>")
      raw_call(port, "main.tx")
      states = [value_of(raw_call(port, "main.get_trx_state")) for _ in range(3)]
      self.assertEqual(states, ["TX", "TX", "TX"])
      raw_call(port, "main.rx")
      self.assertEqual(value_of(raw_call(port, "main.get_trx_state")), "RX")

   def test_abort_drops_transmission(self):
      _, port = self.start("--tx-chars-per-poll", "2")
      raw_call(port, "text.add_tx", "<param><value>W4TA W4TA^r</value></param>")
      raw_call(port, "main.tx")
      self.assertEqual(value_of(raw_call(port, "main.get_trx_state")), "TX")
      raw_call(port, "main.abort")
      self.assertEqual(value_of(raw_call(port, "main.get_trx_state")), "RX")
      self.assertEqual(value_of(raw_call(port, "tx.get_data")), b"W4")

   def test_add_tx_bytes_stops_at_nul(self):
      server, port = self.start()
      raw_call(port, "text.add_tx_bytes", "<param><value><base64>QUJDAERFRg==</base64></value></param>")
      self.assertEqual(server.state.tx_text, "ABC")

   def test_clear_tx(self):
      server, port = self.start()
      raw_call(port, "text.add_tx", "<param><value>XYZ</value></param>")
      raw_call(port, "text.clear_tx")
      self.assertEqual(server.state.tx_text, "")

   def test_reject_main_tx(self):
      _, port = self.start("--reject-main-tx", "1")
      raw_call(port, "text.add_tx", "<param><value>CQ^r</value></param>")
      raw_call(port, "main.tx")
      self.assertEqual(value_of(raw_call(port, "main.get_trx_state")), "RX")
      raw_call(port, "main.tx")
      self.assertEqual(value_of(raw_call(port, "main.get_trx_state")), "TX")

   def test_stall_once(self):
      _, port = self.start("--stall-after", "1", "--stall-seconds", "0.5")
      self.assertEqual(value_of(raw_call(port, "fldigi.version")), "4.2.13")
      started = time.monotonic()
      self.assertEqual(raw_call(port, "fldigi.version"), b"")
      self.assertGreaterEqual(time.monotonic() - started, 0.4)
      self.assertEqual(value_of(raw_call(port, "fldigi.version")), "4.2.13")

   def test_rx_script_feeds_from_first_poll(self):
      path = os.path.join(SCRIPTS, "wfd-exchange.txt")
      with open(path, "rb") as stream:
         expected = stream.read()
      server, port = self.start("--rx-script", path, "--rx-chunk", "8", "--rx-interval", "0.01")
      got = b""
      deadline = time.monotonic() + 5
      while got != expected and time.monotonic() < deadline:
         got += value_of(raw_call(port, "rx.get_data"))
         time.sleep(0.02)
      self.assertEqual(got, expected)
      self.assertTrue(expected.endswith(b"\r\n"))

   def test_feed_control(self):
      _, port = self.start()
      with socket.create_connection(("127.0.0.1", port), timeout=3) as sock:
         sock.sendall(b"GET /feed?text=W4TA%20de%20K1AB HTTP/1.1\r\nHost: x\r\n\r\n")
         self.assertIn(b"ok", sock.recv(100))
      self.assertEqual(value_of(raw_call(port, "rx.get_data")), b"W4TA de K1AB")

   def test_record_proxy_fake_to_fake(self):
      # Proxy to a SECOND fake, never to a real fldigi.
      _, upstream_port = self.start()
      record = os.path.join(os.environ.get("TEMP", "."), "fake_fldigi_record_test.txt")
      if os.path.exists(record):
         os.remove(record)
      _, port = self.start("--upstream", "127.0.0.1:" + str(upstream_port), "--record", record)
      self.assertEqual(value_of(raw_call(port, "fldigi.version")), "4.2.13")
      with open(record, "rb") as stream:
         data = stream.read()
      os.remove(record)
      self.assertIn(b"=== REQUEST", data)
      self.assertIn(b"<value>4.2.13</value>", data)


if __name__ == "__main__":
   unittest.main()
