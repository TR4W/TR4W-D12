"""Pin the peer to raw replies captured from a genuine K1EL WK3.1.

Source: vu2cpl/vukeyer, docs/k1el-probe-2026-09-13,
k1el-probe1.log, k1el-probe2.log and k1el-probe6.log.
These expectations are literal captured bytes, not a TR4W implementation.
"""

import unittest
import socket
import threading

from wk3_peer import ADMIN_NAMES, IMMEDIATE_NAMES, ProtocolError, Teller, WK3Peer, serve_client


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

   def test_text_is_answered_as_a_real_keyer_answered_it(self):
      # tr4w/test/bench/bench_winkeyer on NY4I's WinKeyer 3, 2026-12-24, literally:
      recorded = bytes.fromhex("C4 43 51 50 4F 54 41 20 4E 59 34 49 20 4E 59 34 49 20 C0")
      peer = WK3Peer()
      peer.feed(bytes.fromhex("00 02 0f 84 14 04 32 00 00 0a 28 00 00 12 32 32 06 ff 07"), now=0)
      heard = peer.feed(b"CQPOTA NY4I NY4I ", now=0)
      self.assertEqual(b"\xc4", heard)      # busy at once, no character yet
      self.assertEqual(b"\xc4", peer.feed(b"\x15", now=0))
      while peer.next_due() is not None:
         heard += peer.tick(peer.next_due())
      self.assertEqual(recorded, heard)
      self.assertEqual(b"\xc0", peer.feed(b"\x15", now=99))

   def test_paris_takes_its_time(self):
      for speed, seconds in ((20, 3.0), (30, 2.0)):
         peer = WK3Peer()
         peer.feed(bytes((0x00, 0x02, 0x02, speed)), now=0)
         peer.feed(b"PARIS ", now=0)
         self.assertNotIn(0xC0, peer.tick(seconds - 0.01))
         self.assertEqual(b" \xc0", peer.tick(seconds + 0.001))

   def test_a_clear_stops_the_message(self):
      peer = WK3Peer()
      peer.feed(bytes.fromhex("00 02"), now=0)
      peer.feed(b"CQ CQ", now=0)
      self.assertEqual(b"\xc0", peer.feed(b"\x0a", now=0.01))
      self.assertIsNone(peer.next_due())
      self.assertEqual(b"", peer.tick(99))

   def test_a_speed_inside_the_text_waits_its_turn(self):
      peer = WK3Peer()
      peer.feed(bytes.fromhex("00 02 02 14"), now=0)
      peer.feed(b"E\x1c\x28E", now=0)      # 20 WPM, then 40: 0x28 is no text
      self.assertAlmostEqual(0.24, peer.next_due())
      self.assertEqual(b"E", peer.tick(0.24))
      self.assertAlmostEqual(0.36, peer.next_due())
      self.assertEqual(b"E\xc0", peer.tick(0.37))

   def test_the_memory_has_the_sidetone(self):
      # Constructed: the length is a real keyer's, byte 2 is 62500 / Hz.
      memory = WK3Peer(sidetone_hz=500).feed(bytes.fromhex("00 03 00 0c"))
      self.assertEqual((288, 125, 0), (len(memory), memory[2], memory[14] & 0x80))
      peer = WK3Peer()
      peer.feed(bytes.fromhex("00 02"))
      with self.assertRaisesRegex(ProtocolError, "host open"):
         peer.feed(bytes.fromhex("00 0c"))

   def test_every_command_has_a_name(self):
      self.assertEqual(set(WK3Peer.IMMEDIATE_LENGTHS), set(IMMEDIATE_NAMES))
      self.assertEqual(set(WK3Peer.ADMIN_LENGTHS), set(ADMIN_NAMES))

   def test_what_verbose_says(self):
      said = []
      teller = Teller()
      teller.say = said.append
      peer = WK3Peer()
      peer.teller = teller
      peer.feed(bytes.fromhex("00 02 02 14") + b"CQ", now=0)
      teller.answer(b"\x1f")
      teller.answer(b"\xc4CQ\xc0\x88")
      teller.answer(bytes(288))
      self.assertEqual(["TR4W:  host open", "TR4W:  speed 20", "TR4W:  text 'CQ'", "keyer: 31 (1f)", "keyer: busy (c4)", "keyer: sent 'CQ'",
         "keyer: idle (c0)", "keyer: pot at step 8 (88)", "keyer: 288 bytes of memory"], said)

   def test_tcp_sends_the_echo_unasked(self):
      host, keyer = socket.socketpair()
      worker = threading.Thread(target=serve_client, args=(keyer,))
      worker.start()
      heard = b""
      try:
         host.settimeout(3)
         host.sendall(bytes.fromhex("00 02 02 63") + b"TEST")
         while not heard.endswith(b"\xc0"):
            part = host.recv(16)
            self.assertTrue(part)
            heard += part
      finally:
         host.close()
         worker.join(timeout=1)
      self.assertEqual(b"\x1f\xc4TEST\xc0", heard)
      self.assertFalse(worker.is_alive())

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
