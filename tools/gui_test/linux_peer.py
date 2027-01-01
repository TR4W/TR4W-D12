"""Issue 340 on a Linux machine: TR4WServerPy, and a real TR4W as station L.

   python3 linux_peer.py serve     the server and station L, until stop.txt or 15 minutes.
      When station B (bench_multi_op.py, multiop-peer) has said four lines, station L's own
      disk is filled, a contact is refused, the disk is freed and the contact is logged.
   python3 linux_peer.py fail      that second half by hand, while serving

Needed in ~/peer340: app/ (TR4W's Linux build and its data files), srv/ (TR4WServerPy),
seed.db and seed.json (the log and settings the suite's seed case leaves in the VM). Needs
Xvfb, xfwm4, xwd and sudo for the 24 MB memory disk that holds the log: the only thing ever
filled. Nothing outside ~/peer340 is written. events.txt says what happened; shots/ has the
pictures (xwd).

The workstation carries port 1261 to the VM, so no firewall is changed:
   ssh -N -L 127.0.0.1:11261:127.0.0.1:1261 <linux machine>
   ssh -N -R 127.0.0.1:1261:127.0.0.1:11261 <the VM>

typed-half and typed-whole show whether the Intercom window, which opens by itself, leaves
the keyboard with the callsign.
"""
import ctypes, json, os, shutil, subprocess, sys, time

H = os.path.expanduser('~/peer340')
VOL, RUN, SHOTS, APP = H + '/vol', H + '/run', H + '/shots', H + '/app'
DB = 'CWOPEN 2027-09-04 0000Z W1AW.db'
DISPLAY = ':78'


def say(text):
   with open(H + '/events.txt', 'a') as f:
      f.write(time.strftime('%H:%M:%S ', time.gmtime()) + text + '\n')


def shot(name):
   subprocess.run(['xwd', '-root', '-silent', '-display', DISPLAY, '-out', '%s/%s.xwd' % (SHOTS, name)], timeout=20)


class Keys:
   def __init__(self):
      self.x = ctypes.CDLL('libX11.so.6'); self.t = ctypes.CDLL('libXtst.so.6')
      self.x.XOpenDisplay.restype = ctypes.c_void_p; self.x.XStringToKeysym.restype = ctypes.c_ulong
      self.d = ctypes.c_void_p(self.x.XOpenDisplay(DISPLAY.encode()))

   def code(self, name):
      return self.x.XKeysymToKeycode(self.d, ctypes.c_ulong(self.x.XStringToKeysym(name.encode())))

   def press(self, name, ctrl=False):
      c, k = self.code('Control_L'), self.code(name)
      if ctrl:
         self.t.XTestFakeKeyEvent(self.d, c, 1, 0)
      self.t.XTestFakeKeyEvent(self.d, k, 1, 0); self.t.XTestFakeKeyEvent(self.d, k, 0, 0)
      if ctrl:
         self.t.XTestFakeKeyEvent(self.d, c, 0, 0)
      self.x.XFlush(self.d); time.sleep(0.12)

   def text(self, s):
      for c in s:
         self.press('space' if c == ' ' else c.lower())

   def click(self, x, y):
      self.t.XTestFakeMotionEvent(self.d, -1, x, y, 0)
      self.t.XTestFakeButtonEvent(self.d, 1, 1, 0); self.t.XTestFakeButtonEvent(self.d, 1, 0, 0)
      self.x.XFlush(self.d); time.sleep(0.4)


def intercom():
   for root, _, files in os.walk(H):
      for name in files:
         if name.upper() == 'INTERCOM.TXT':
            return open(os.path.join(root, name), errors='replace').read().splitlines()
   return []


def serve():
   if os.path.ismount(VOL):
      subprocess.run(['sudo', 'umount', VOL], check=True)
   for d in (VOL, RUN, SHOTS):
      shutil.rmtree(d, ignore_errors=True); os.makedirs(d)
   for f in ('stop.txt', 'events.txt'):
      if os.path.exists(H + '/' + f):
         os.remove(H + '/' + f)
   subprocess.run(['sudo', 'mount', '-t', 'tmpfs', '-o', 'size=24m,uid=%d' % os.getuid(), 'tmpfs', VOL], check=True)
   shutil.copy(H + '/seed.db', VOL + '/' + DB)
   s = json.load(open(H + '/seed.json', encoding='utf-8-sig'))
   s['settings'].update({'Server': {'Address': '127.0.0.1', 'Port': 1261, 'AutoSynchronizeLogOnConnect': True},
      'Computer': {'Id': 'L'}, 'Country': {'UpdateCheckOnStartup': False}, 'Cw': {'Enable': False}})
   s['settings'].setdefault('Network', {}).update({'AutoConnect': True, 'IntercomFileEnable': True})
   s['windows'] = {}
   json.dump(s, open(RUN + '/tr4w.json', 'w'), indent=1)
   os.makedirs(H + '/srv', exist_ok=True)
   for f in os.listdir(H + '/srv'):
      if f.startswith('SERVERLOG'):
         os.remove(H + '/srv/' + f)
   open(H + '/srv/tr4wserver.ini', 'w').write('[TR4WSERVER]\nPORT = 1261\nSERVER PASSWORD = TR4WSERVER\nLOG LEVEL = DEBUG\n')
   env = dict(os.environ, DISPLAY=DISPLAY, LANG='en_US.UTF-8', HOME=H + '/home',
      XDG_CONFIG_HOME=H + '/home/cfg', XDG_STATE_HOME=H + '/home/state', XDG_DATA_HOME=H + '/home/data')
   os.makedirs(H + '/home', exist_ok=True)
   env.pop('DBUS_SESSION_BUS_ADDRESS', None)
   procs = []
   try:
      procs.append(subprocess.Popen(['python3', 'tr4wserver.py', '-c', 'tr4wserver.ini'], cwd=H + '/srv',
         stdin=subprocess.PIPE, stdout=open(H + '/server.out', 'w'), stderr=subprocess.STDOUT))
      procs.append(subprocess.Popen(['Xvfb', DISPLAY, '-screen', '0', '1280x900x24'], stderr=subprocess.DEVNULL))
      time.sleep(2)
      procs.append(subprocess.Popen(['dbus-run-session', 'xfwm4', '--compositor=off'], env=env,
         stdout=open(H + '/wm.out', 'w'), stderr=subprocess.STDOUT))
      time.sleep(2)
      app = subprocess.Popen([APP + '/tr4w', VOL + '/' + DB, '--settings', RUN + '/tr4w.json', '--lang', 'en'],
         cwd=RUN, env=env, stdout=open(H + '/app.out', 'w'), stderr=subprocess.STDOUT)
      procs.append(app)
      say('started')
      time.sleep(9); shot('start')
      # Half a callsign: the Intercom window opens by itself and must not take the rest.
      k = Keys(); k.click(620, 560); k.text('k9'); shot('typed-half')
      told = 0
      seen, end = len(intercom()), time.time() + 900
      while time.time() < end and not os.path.exists(H + '/stop.txt'):
         if app.poll() is not None:
            say('TR4W ended, code %s' % app.returncode); break
         lines = intercom()
         if len(lines) > seen:
            for line in lines[seen:]:
               say('RECEIVED ' + line)
               told += ' B :' in line
            seen = len(lines)
            time.sleep(0.8); shot('received-%d' % seen)
            if told == 1:
               k.text('ct'); time.sleep(0.5); shot('typed-whole'); told = 1.5
            if told > 4:
               time.sleep(8); told = -99
               k.press('Escape'); k.press('Escape'); k.press('Escape')
               fail(k); shot('after-fail')
         time.sleep(0.5)
      shot('end')
   finally:
      for p in reversed(procs):
         if p.poll() is None:
            p.terminate()
            try:
               p.wait(8)
            except subprocess.TimeoutExpired:
               p.kill()
      subprocess.run(['sudo', 'umount', VOL])
      say('stopped')


def fill():
   with open(VOL + '/FILLER', 'ab', 0) as f:
      for size in (65536, 4096):
         while True:
            try:
               f.write(b'\0' * size)
            except OSError:
               break


def fail(k=None):
   if not os.path.ismount(VOL):
      raise SystemExit('no test disk')
   if k is None:
      k = Keys(); k.click(620, 560)
   log = []
   for root, _, files in os.walk(H):
      log += [os.path.join(root, n) for n in files if n == 'tr4w.log']
   path = log[0]
   start = os.path.getsize(path)

   def new():
      with open(path, 'rb') as f:
         f.seek(start)
         return f.read().decode('utf-8', 'replace')
   for i, call in enumerate(('N5DX', 'W5WMU', 'K5ZD', 'N2IC', 'K0RF', 'W0AIH')):
      fill()
      k.text(call); k.press('Return', True); time.sleep(0.5)
      k.text('%d SAM' % (6 + i)); k.press('Return', True); time.sleep(2)
      shot('fail-%d-%s' % (i, call))
      if 'READ-ONLY' in new():
         say('station L refused ' + call)
         break
   else:
      say('station L refused nothing'); return
   k.press('Return'); time.sleep(6)
   shot('fail-answered')
   os.remove(VOL + '/FILLER')
   k.press('Return'); time.sleep(3)
   shot('fail-freed')
   say('station L disk freed')


{'serve': serve, 'fail': fail}[sys.argv[1]]()
