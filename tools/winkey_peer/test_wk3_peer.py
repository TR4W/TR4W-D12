"""Pin the peer to raw replies captured from a genuine K1EL WK3.1.

Source: vu2cpl/vukeyer, docs/k1el-probe-2026-09-13,
k1el-probe1.log, k1el-probe2.log and k1el-probe6.log.
These expectations are literal captured bytes, not a TR4W implementation.
"""

import unittest
import socket
import threading

from wk3_peer import ProtocolError, WK3Peer, serve_client


class WK3PeerTests(unittest.TestCase):
   def test_probe_one_open_status_and_pot(self):
      peer = WK3Peer(pot_step=8)
      self.assertEqual(b"\xa5", peer.feed(bytes.fromhex("00 04 a5")))
      self.assertEqual(b"\x1f", peer.feed(bytes.fromhex("00 02")))
      self.assertEqual(b"", peer.feed(b""))
      self.assertEqual(b"\xc0", peer.feed(bytes.fromhex("15")))
      self.assertEqual(b"\x88", peer.feed(bytes.fromhex("07")))
      self.assertEqual(b"", peer.feed(bytes.fromhex("00 03")))

   def test_probe_two_unsupported_get_values_fails_visibly(self):
      peer = WK3Peer()
      with self.assertRaisesRegex(ProtocolError, "unsupported admin command 00 07"):
         peer.feed(bytes.fromhex("00 07"))

   def test_probe_six_mode_and_key_immediate(self):
      peer = WK3Peer()
      self.assertEqual(b"\x1f", peer.feed(bytes.fromhex("00 02")))
      self.assertEqual(b"\xd8\xdc", peer.feed(bytes.fromhex("0b 01")))
      self.assertEqual(b"\xc0", peer.feed(bytes.fromhex("0b 00")))
      self.assertEqual(b"\xc8", peer.feed(bytes.fromhex("00 0b")))
      self.assertEqual(b"\xd0\xd4", peer.feed(bytes.fromhex("0b 01")))
      self.assertEqual(b"\xc0", peer.feed(bytes.fromhex("0b 00")))
      self.assertEqual(b"", peer.feed(bytes.fromhex("00 03")))
      self.assertEqual(b"\x1f", peer.feed(bytes.fromhex("00 02")))
      self.assertEqual(b"\xd8\xdc", peer.feed(bytes.fromhex("0b 01")))

   def test_fragmented_echo_and_calibrate_keep_framing(self):
      peer = WK3Peer()
      self.assertEqual(b"", peer.feed(bytes.fromhex("00 00")))
      self.assertEqual(b"", peer.feed(bytes.fromhex("02 00 04")))
      self.assertEqual(b"\x55", peer.feed(bytes.fromhex("55")))

   def test_tr4w_open_commands_are_consumed(self):
      peer = WK3Peer()
      self.assertEqual(b"", peer.feed(bytes.fromhex("13 13 13")))
      self.assertEqual(b"\x55", peer.feed(bytes.fromhex("00 04 55")))
      self.assertEqual(b"\x1f", peer.feed(bytes.fromhex("00 02")))
      self.assertEqual(b"", peer.feed(bytes.fromhex("00 0a")))
      self.assertEqual(b"", peer.feed(bytes.fromhex("0f 85 00 00 32 00 00 0a 28 00 00 12 32 32 06 ff")))
      self.assertEqual(b"\x88", peer.feed(bytes.fromhex("07")))
      self.assertEqual(b"", peer.feed(bytes.fromhex("01 01 09 07")))
      self.assertEqual(b"\xc0", peer.feed(bytes.fromhex("0a")))

   def test_tcp_preserves_fragmented_binary_commands(self):
      host, keyer = socket.socketpair()
      worker = threading.Thread(target=serve_client, args=(keyer,))
      worker.start()
      try:
         host.settimeout(1)
         host.sendall(bytes.fromhex("00 04"))
         host.sendall(bytes.fromhex("a5"))
         self.assertEqual(b"\xa5", host.recv(1))
         host.sendall(bytes.fromhex("00 02"))
         self.assertEqual(b"\x1f", host.recv(1))
         host.sendall(bytes.fromhex("15"))
         self.assertEqual(b"\xc0", host.recv(1))
      finally:
         host.close()
         worker.join(timeout=1)
      self.assertFalse(worker.is_alive())


if __name__ == "__main__":
   unittest.main()
