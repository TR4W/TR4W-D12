program bench_mmtty;

(* MMTTY REMOTE MODE, ON A REAL MMTTY -- A MEASURING INSTRUMENT, NOT A TEST.
   (2026-12-17)  NOT RUN BY THE AGENT THAT WROTE IT.

   WHAT IT DOES, RECEIVE ONLY: it makes TR4W's link window and the shared memory
   (uMmttyLink: the same code the program runs), starts MMTTY with
   "-m -h<hex window>", and for a few seconds logs

      - every TXM message MMTTY posts, in order (THREAD, HANDLE, START, ...),
        with the sender's reply to TXM_HANDLE going out as in the program,
      - the handshake state and the time it took,
      - the shared memory once a second: version, the lost-sound and overflow
        flags, the clock error, the demodulator rate, the transmit buffer
        count, the first profile name,
      - the characters MMTTY decodes (TXM_CHAR),

   then asks MMTTY to quit (RXM_EXIT) and, if it is still there three seconds
   later, ends the process this bench started.

   IT NEVER TRANSMITS: no RXM_PTT, no RXM_CHAR.  THE ONE THING IT CANNOT PROMISE
   is what MMTTY does with the PTT port.  MMTTY opens the port named in ITS OWN
   setup unless it is told otherwise, and this bench tells it MMTTY_NO_PORT
   ('NONE', a TODO(verify) in uMmttyProtocol -- the original gives no such
   value).  If MMTTY ignores that and opens the configured port, it opens the
   station's PTT line.  Run it only with the radio's PTT port free to be
   opened and the radio safe if the line moves.

   Usage:  bench_mmtty <path to MMTTY.EXE> [seconds, default 20]
           bench_mmtty <path to MMTTY.EXE> [seconds] owns   (MMTTY keeps its own PTT port)

   WINDOWS ONLY: the window message and the shared memory have no counterpart
   elsewhere.  Built by Build-Bench.ps1 with every other bench_*.lpr; it does
   not link MainUnit (nothing here may touch the global logger). *)

{$MODE DELPHI}
{$H+}
{$MODESWITCH UnicodeStrings}  (* string = UnicodeString, as in the units it links *)

uses
   (* Interfaces FIRST: the link's window is an LCL one (AllocateHWnd) and the
      LCL without its widgetset half fails at LINK time. *)
   Interfaces,
   SysUtils,
   Classes,
   Forms,
   Process,
   uMmttyProtocol,
   uMmttyLink;

var
   GStartTick: QWord = 0;
   GLastReport: QWord = 0;
   GChars: string = '';

function Elapsed: QWord;
begin
   Result := GetTickCount64 - GStartTick;
end;

procedure Say(const aText: string);
begin
   WriteLn(Format('%6d ms  %s', [Elapsed, aText]));
   Flush(Output);
end;

procedure LinkLog(aLevel: TMmttyLinkLogLevel; const aText: string);
const
   LEVELS: array[TMmttyLinkLogLevel] of string = ('info ', 'WARN ', 'ERROR', 'debug');
begin
   Say('link ' + LEVELS[aLevel] + ' ' + aText);
end;

procedure LinkMessage(aWParam: PtrUInt; aLParam32: LongWord);
begin
   case aWParam of
      TXM_CHAR:
         begin
         GChars := GChars + Chr(aLParam32 and $FF);
         end;
      TXM_PTTEVENT:
         begin
         Say(Format('TXM_PTTEVENT %d (a receive-only bench: unexpected if 1)', [aLParam32]));
         end;
   else
      Say(Format('TXM $%x  lParam $%x', [aWParam, aLParam32]));
   end;
end;

procedure ReportShared;
var
   snap: TMmttySnapshot;
begin
   snap := TMmttySnapshot.Create;
   try
      if MmttyLinkSnapshot(snap) then
         begin
         Say(Format('shared: version "%s"  lostSound=%d overflow=%d clock=%d ppm'
                    + '  demod=%d  txBuf=%d  fftFresh=%d  profile0 "%s"',
                    [string(snap.Version), Ord(snap.LostSound), Ord(snap.Overflow),
                     snap.ErrorClock, snap.DemodRate, snap.TxBufCount,
                     Ord(snap.FFTFresh), string(snap.ProfileNames[0])]));
         end
      else
         begin
         Say('shared: nothing read yet');
         end;
   finally
      snap.Free;
   end;
end;

const
   STATE_NAMES: array[TMmttyHandshakeState] of string =
      ('idle', 'launching', 'connected', 'failed');

var
   exePath: string;
   seconds: integer;
   owns: boolean;
   window: PtrUInt;
   proc: TProcess;
   lastState: TMmttyHandshakeState;
   waited: integer;

begin
{$IFDEF WINDOWS}
   if ParamCount < 1 then
      begin
      WriteLn('usage: bench_mmtty <path to MMTTY.EXE> [seconds] [owns]');
      Halt(2);
      end;
   exePath := ParamStr(1);
   seconds := 20;
   if ParamCount >= 2 then
      begin
      seconds := StrToIntDef(ParamStr(2), 20);
      end;
   owns := (ParamCount >= 3) and SameText(ParamStr(3), 'owns');
   if not FileExists(exePath) then
      begin
      WriteLn('no such file: ', exePath);
      Halt(2);
      end;

   Application.Initialize;
   GStartTick := GetTickCount64;
   MmttyLinkLog := LinkLog;
   MmttyLinkOnMessage := LinkMessage;

   (* THE ORDER THE PROGRAM USES: the window, then the mapping, then the launch. *)
   window := MmttyLinkOpen('bench_mmtty', owns);
   Say(Format('window $%x  shared memory state %d  (0 none, 1 ours, 2 foreign, 3 failed)',
              [window, Ord(MmttyLinkSharedState)]));
   if window = 0 then
      begin
      Say('no window: nothing started');
      Halt(1);
      end;

   proc := TProcess.Create(nil);
   try
      proc.Executable := exePath;
      proc.Parameters.Add('-m');
      proc.Parameters.Add(MmttyHandleArgument(window));
      proc.Options := [];
      proc.Execute;
      Say(Format('started pid %d: %s -m %s', [proc.ProcessID, exePath, MmttyHandleArgument(window)]));
      MmttyLinkProcessStarted(LongWord(proc.ProcessID));

      lastState := MmttyLinkState;
      GLastReport := Elapsed;
      while (Elapsed < QWord(seconds) * 1000) and proc.Running do
         begin
         Application.ProcessMessages;
         if MmttyLinkState <> lastState then
            begin
            lastState := MmttyLinkState;
            Say('handshake state: ' + STATE_NAMES[lastState]);
            end;
         if Elapsed - GLastReport >= 1000 then
            begin
            GLastReport := Elapsed;
            ReportShared;
            end;
         Sleep(10);
         end;

      Say('decoded text: "' + GChars + '"');
      Say('asking MMTTY to quit (RXM_EXIT)');
      MmttyLinkRequestExit;
      waited := 0;
      while proc.Running and (waited < 3000) do
         begin
         Application.ProcessMessages;
         Sleep(50);
         Inc(waited, 50);
         end;
      if proc.Running then
         begin
         Say('MMTTY did not quit in 3 s: ending the process this bench started');
         proc.Terminate(0);
         end
      else
         begin
         Say('MMTTY quit');
         end;
      MmttyLinkClose(not proc.Running);
   finally
      proc.Free;
   end;
{$ELSE}
   WriteLn('bench_mmtty is Windows only (MMTTY''s window message and shared memory).');
{$ENDIF}
end.
