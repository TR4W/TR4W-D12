"""Ask PstRotator where the antenna points, and show whatever comes back.

Sends  <PST>AZ?</PST>  to PstRotator's UDP port from local port 12001, and
listens on that same local port, so a reply sent back to the source port of the
request, or to 12001 by design, is caught either way.  It is the Python twin of

   printf '<PST>AZ?</PST>' | nc -u -p 12001 -w2 192.168.73.201 12000

but it prints every datagram that arrives (source address, raw bytes, decoded
text) for the whole listen time instead of stopping at the first.

Needs PstRotator's UDP control turned on (Setup -> UDP control).  It only reads
a heading; it does not turn anything.

   python tools/pstrotator_probe.py
   python tools/pstrotator_probe.py 192.168.73.201 --send-port 12000 --local-port 12001 --seconds 5
   python tools/pstrotator_probe.py --listen-only        (send nothing, just listen)
"""

import argparse
import socket
import sys
import time


def main():
   parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
   parser.add_argument("host", nargs="?", default="192.168.73.201",
                       help="PstRotator's IP address (default 192.168.73.201)")
   parser.add_argument("--send-port", type=int, default=12000,
                       help="PstRotator's UDP port (default 12000)")
   parser.add_argument("--local-port", type=int, default=12001,
                       help="the port to send from AND listen on (default 12001)")
   parser.add_argument("--seconds", type=float, default=3.0,
                       help="how long to keep listening (default 3)")
   parser.add_argument("--command", default="<PST>AZ?</PST>",
                       help="what to send (default <PST>AZ?</PST>)")
   parser.add_argument("--listen-only", action="store_true",
                       help="send nothing; only listen")
   args = parser.parse_args()

   sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
   sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
   try:
      sock.bind(("", args.local_port))
   except OSError as error:
      print("cannot listen on UDP %d: %s" % (args.local_port, error))
      print("(is another program, or PstRotator itself, using that port?)")
      return 1

   if not args.listen_only:
      sock.sendto(args.command.encode("ascii"), (args.host, args.send_port))
      print("sent %r to %s:%d from local port %d"
            % (args.command, args.host, args.send_port, args.local_port))
   print("listening on UDP %d for %.1f s ..." % (args.local_port, args.seconds))

   deadline = time.time() + args.seconds
   count = 0
   while True:
      remaining = deadline - time.time()
      if remaining <= 0:
         break
      sock.settimeout(remaining)
      try:
         data, source = sock.recvfrom(4096)
      except socket.timeout:
         break
      count += 1
      print("[%d] from %s:%d  %d bytes" % (count, source[0], source[1], len(data)))
      print("     raw : %r" % (data,))
      print("     text: %s" % data.decode("ascii", errors="replace").strip())

   if count == 0:
      print("nothing came back.")
   return 0


if __name__ == "__main__":
   sys.exit(main())
