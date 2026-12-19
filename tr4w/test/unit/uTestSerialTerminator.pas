unit uTestSerialTerminator;
{$I ..\..\src\tr4w.inc}

(*
  What follows every ASCII serial CAT command on the wire (2026-12-19).

  TFactoryRadioBase.WriteNow used to append a CR to EVERY non-binary serial
  command.  Measured on a Yaesu FT-891 (a field test, 2026-12-19): the radio
  answers a CR '?;' and then discards the next command that arrives inside its
  CAT TOT window, so with TOT at 1000 msec the IF reply was lost on every poll
  after the first.  The terminator is now the radio's own: SerialCommandTerminator,
  default #13, '' for the Yaesu ASCII family (TYaesuSerial).

  THE WALK IS EXHAUSTIVE, ON PURPOSE (the shape of uTestRadioPTTByCAT).  Every
  registered radio that writes ASCII text through the base serial path must be
  named in EXACTLY ONE list below and carry exactly that terminator, so a new
  driver is classified on purpose, and a stale pin fails.

  Also pinned: the FT-891's poll and connect-prime bytes (no FT;, no CR), that
  every OTHER Yaesu ASCII model's connect prime is still IF;OI;FT;TX;, and the
  FT-891 EX menu-answer parser.
*)

interface

uses
   SysUtils, Classes, uTR4WTestFramework, uFactoryRadioBase, uRadioRegistry,
   uRadioYaesuASCII, uRadioYaesuFT891, uRadioElecraftK3;

type
   TSerialTerminatorTests = class(TTestCase)
   protected
      procedure Test_DefaultTerminatorIsCR;
      procedure Test_YaesuASCIISendsNoTerminator;
      procedure Test_EverySerialTextRadioIsClassified;
      procedure Test_FT891_PollWireBytes;
      procedure Test_FT891_ConnectPrimeIsItsPoll;
      procedure Test_OtherYaesuASCII_ConnectPrimeUnchanged;
      procedure Test_FT891_CATSettingText;
      procedure Test_FT891_AsksCATSettingsOncePerLink;
      procedure Test_WriteNow_YaesuWritesNoCR;
      procedure Test_WriteNow_DefaultWritesCR;
      procedure Test_WriteNow_BinaryArmHasNoTerminator;
   public
      procedure RunAllTests; override;
   end;

implementation

const
   (* Display names, '|'-separated, as in uTestRadioPTTByCAT. *)

   // Every command already ends in ';' -- the whole terminator for the
   // family.  These are exactly the TYaesuSerial descendants.
   TERMINATOR_NONE =
      '|Yaesu FT-450|Yaesu FT-710|Yaesu FT-891|Yaesu FT-950|Yaesu FT-991' +
      '|Yaesu FT-1200|Yaesu FT-2000|Yaesu FTDX-10|Yaesu FTDX-101' +
      '|Yaesu FTDX-3000|Yaesu FTDX-5000|Yaesu FTDX-9000|Yaesu FTX-1F|';

   // CR is part of the radio's own protocol.  STATE OF TODAY, NOT A RULING:
   // the Orion appends its own CR AND gets the base's, so it sends TWO.  Not
   // changed by the 2026-12-19 work; an open question (docs/BENCH_QUEUE.md).
   TERMINATOR_CR_BY_PROTOCOL =
      '|Ten-Tec Orion|';

   // The protocol needs nothing after ';', but these families tolerate a CR
   // and were bench-run with it (Kenwood serial, Elecraft, Flex CAT), so they
   // keep it, unchanged.
   TERMINATOR_CR_TOLERATED =
      '|Elecraft K2|Elecraft K3|Elecraft K4|Elecraft KX3' +
      '|Flex 6000+' +
      '|Kenwood TS-140|Kenwood TS-440|Kenwood TS-450|Kenwood TS-480' +
      '|Kenwood TS-570|Kenwood TS-590|Kenwood TS-690|Kenwood TS-850' +
      '|Kenwood TS-870|Kenwood TS-890S|Kenwood TS-940|Kenwood TS-950' +
      '|Kenwood TS-990S|Kenwood TS-2000|';

   // A probe command; what follows it is the terminator.
   PROBE_COMMAND = 'IF;';

type
   (* Reaches the protected ConnectPrimeText of any TYaesuSerial built by the
     registry.  Never instantiated: a cast, so the call is virtual and answers
     for the real class. *)
   TYaesuSerialPrimeAccess = class(TYaesuSerial)
   end;

   // The production FT-891 plus a capture of what it would send.
   TFT891WireProbe = class(TFT891Radio)
   public
      sent: string;
      procedure SendToRadio(s: string); overload; override;
      function PrimeText: string;
   end;

   (* WRITE-SIDE PROBES.  The production radio with a serial link that is
     "open" and a port that records instead of writing: WriteNow itself runs,
     so what is captured is what WriteNow would have put on the wire.  Only the
     test seams are overridden (SerialLinkIsOpen, WriteSerialText,
     WriteSerialBytes).  Text and bytes are captured separately so a write on
     the wrong arm shows.  Written on the send thread; read after
     FlushSendQueue, or after a direct WriteNow on this thread. *)
   TFT891LinkProbe = class(TFT891Radio)
   protected
      function SerialLinkIsOpen: boolean; override;
      procedure WriteSerialText(const aWire: string); override;
      procedure WriteSerialBytes(const aBytes: TBytes); override;
   public
      writtenText: string;
      writtenBytes: string;
      procedure NewLink;
   end;

   TK3LinkProbe = class(TK3Radio)
   protected
      function SerialLinkIsOpen: boolean; override;
      procedure WriteSerialText(const aWire: string); override;
      procedure WriteSerialBytes(const aBytes: TBytes); override;
   public
      writtenText: string;
      writtenBytes: string;
   end;

procedure TFT891WireProbe.SendToRadio(s: string);
begin
   sent := sent + s;      // capture instead of transmitting; no port is open
end;

function TFT891WireProbe.PrimeText: string;
begin
   Result := ConnectPrimeText;
end;

function BytesAsText(const aBytes: TBytes): string;
var
   i: integer;
begin
   Result := '';
   for i := 0 to High(aBytes) do
      begin
      Result := Result + Char(aBytes[i]);
      end;
end;

function TFT891LinkProbe.SerialLinkIsOpen: boolean;
begin
   Result := True;
end;

procedure TFT891LinkProbe.WriteSerialText(const aWire: string);
begin
   writtenText := writtenText + aWire;
end;

procedure TFT891LinkProbe.WriteSerialBytes(const aBytes: TBytes);
begin
   writtenBytes := writtenBytes + BytesAsText(aBytes);
end;

procedure TFT891LinkProbe.NewLink;
begin
   ResetPerLinkState;
end;

function TK3LinkProbe.SerialLinkIsOpen: boolean;
begin
   Result := True;
end;

procedure TK3LinkProbe.WriteSerialText(const aWire: string);
begin
   writtenText := writtenText + aWire;
end;

procedure TK3LinkProbe.WriteSerialBytes(const aBytes: TBytes);
begin
   writtenBytes := writtenBytes + BytesAsText(aBytes);
end;

function InList(const aList, aName: string): boolean;
begin
   Result := Pos('|' + aName + '|', aList) > 0;
end;

(* Every name in a '|'-list that is not in aSeen, as one readable string. *)
function UnseenNames(const aList: string; aSeen: TStringList): string;
var
   names: TStringList;
   i: integer;
begin
   Result := '';
   names := TStringList.Create;
   try
      names.StrictDelimiter := True;
      names.Delimiter := '|';
      names.DelimitedText := aList;
      for i := 0 to names.Count - 1 do
         begin
         if (names[i] <> '') and (aSeen.IndexOf(names[i]) < 0) then
            begin
            Result := Result + names[i] + '; ';
            end;
         end;
   finally
      names.Free;
   end;
end;

(* The registry's serial instance of the radio with this display name, or nil. *)
function CreateSerialByDisplayName(const aName: string): TFactoryRadioBase;
var
   ids: TArray<string>;
   id: string;
begin
   Result := nil;
   ids := uRadioRegistry.RegisteredIds;
   for id in ids do
      begin
      if (uRadioRegistry.DisplayNameId(id) = aName) and
         uRadioRegistry.SupportsSerialId(id) then
         begin
         Result := uRadioRegistry.CreateInstanceForLinkId(id, rlSerial);
         Exit;
         end;
      end;
end;

function HexOf(const s: string): string;
var
   i: integer;
begin
   Result := '';
   for i := 1 to Length(s) do
      begin
      if Result <> '' then
         begin
         Result := Result + ' ';
         end;
      Result := Result + IntToHex(Ord(s[i]) and $FF, 2);
      end;
end;

(* An FT-891 IF reply as ProcessMessage sees it (the ';' stripped): VFO A on
  7.025 MHz CW. *)
const
   FT891_IF_REPLY = 'IF' + '001' + '007025000' + '+' + '0000' + '0' + '0' + '3' + '00000';

procedure TSerialTerminatorTests.Test_DefaultTerminatorIsCR;
var
   r: TFactoryRadioBase;
begin
   BeginTest('Serial terminator: the base default is CR, so families not changed keep it');
   r := CreateSerialByDisplayName('Elecraft K3');
   try
      CheckTrue(r <> nil, 'the registry must build an Elecraft K3 on serial');
      if r <> nil then
         begin
         CheckEquals(#13, r.SerialCommandTerminator, 'K3 terminator');
         CheckEquals(HexOf(PROBE_COMMAND + #13), HexOf(r.SerialWireText(PROBE_COMMAND)),
                     'K3 wire text is the command plus CR');
         end;
   finally
      r.Free;
   end;
end;

procedure TSerialTerminatorTests.Test_YaesuASCIISendsNoTerminator;
var
   r: TFT891WireProbe;
begin
   BeginTest('Serial terminator: a Yaesu ASCII radio writes the bare ;-terminated command');
   r := TFT891WireProbe.Create;
   try
      CheckEquals('', r.SerialCommandTerminator, 'FT-891 terminator');
      CheckEquals(HexOf(PROBE_COMMAND), HexOf(r.SerialWireText(PROBE_COMMAND)),
                  'FT-891 wire text is the command alone');
   finally
      r.Free;
   end;
end;

procedure TSerialTerminatorTests.Test_EverySerialTextRadioIsClassified;
var
   ids: TArray<string>;
   id: string;
   r: TFactoryRadioBase;
   radioName: string;
   expected: string;
   listed: integer;
   unclassified: string;
   ambiguous: string;
   wrong: string;
   seen: TStringList;
   checked: integer;
begin
   BeginTest('Registry: every ASCII serial radio states its terminator, exactly as pinned');
   unclassified := '';
   ambiguous := '';
   wrong := '';
   checked := 0;
   seen := TStringList.Create;
   try
      ids := uRadioRegistry.RegisteredIds;
      for id in ids do
         begin
         if not uRadioRegistry.SupportsSerialId(id) then
            begin
            Continue;
            end;
         r := uRadioRegistry.CreateInstanceForLinkId(id, rlSerial);
         if r = nil then
            begin
            Continue;
            end;
         try
            // Only radios whose bytes go through WriteNow's ASCII arm: not a
            // binary frame, and not a driver with its own transport (HamLib,
            // FLRig, Commander, TCI).
            if r.SerialProtocolIsBinary or
               (not r.UsesBaseSendQueue) then
               begin
               Continue;
               end;
            Inc(checked);
            radioName := uRadioRegistry.DisplayNameId(id);
            if seen.IndexOf(radioName) < 0 then
               begin
               seen.Add(radioName);
               end;

            listed := 0;
            expected := '';
            if InList(TERMINATOR_NONE, radioName) then
               begin
               Inc(listed);
               expected := '';
               if not (r is TYaesuSerial) then
                  begin
                  wrong := wrong + radioName + ' is pinned with no terminator but is not a TYaesuSerial; ';
                  end;
               end;
            if InList(TERMINATOR_CR_BY_PROTOCOL, radioName) then
               begin
               Inc(listed);
               expected := #13;
               end;
            if InList(TERMINATOR_CR_TOLERATED, radioName) then
               begin
               Inc(listed);
               expected := #13;
               end;

            if listed = 0 then
               begin
               unclassified := unclassified + radioName + '; ';
               end
            else if listed > 1 then
               begin
               ambiguous := ambiguous + radioName + '; ';
               end
            else if r.SerialWireText(PROBE_COMMAND) <> PROBE_COMMAND + expected then
               begin
               wrong := wrong + radioName + ' writes [' + HexOf(r.SerialWireText(PROBE_COMMAND)) +
                        '], expected [' + HexOf(PROBE_COMMAND + expected) + ']; ';
               end;
         finally
            r.Free;
         end;
         end;

      CheckTrue(checked > 0, 'the registry produced no ASCII serial radios to check');
      CheckEquals('', unclassified,
                  'every ASCII serial radio must be classified -- add it to ONE terminator list');
      CheckEquals('', ambiguous, 'a radio may appear in only one list');
      CheckEquals('', wrong, 'a radio writes a different terminator than its list says');
      CheckEquals('', UnseenNames(TERMINATOR_NONE, seen) +
                      UnseenNames(TERMINATOR_CR_BY_PROTOCOL, seen) +
                      UnseenNames(TERMINATOR_CR_TOLERATED, seen),
                  'a pinned name matches no ASCII serial radio -- a stale pin or a renamed radio');
   finally
      seen.Free;
   end;
end;

procedure TSerialTerminatorTests.Test_FT891_PollWireBytes;
var
   r: TFT891WireProbe;
begin
   BeginTest('FT-891: the poll on the wire is IF;OI;ST;TX; and nothing after the last ;');
   r := TFT891WireProbe.Create;
   try
      r.sent := '';
      r.PollRadioState;
      CheckEquals('49 46 3B 4F 49 3B 53 54 3B 54 58 3B', HexOf(r.SerialWireText(r.sent)),
                  'FT-891 poll wire bytes (no 0D)');
   finally
      r.Free;
   end;
end;

procedure TSerialTerminatorTests.Test_FT891_ConnectPrimeIsItsPoll;
var
   r: TFT891WireProbe;
begin
   BeginTest('FT-891: the connect prime is its own poll text -- no FT;, which it answers ?;');
   r := TFT891WireProbe.Create;
   try
      r.sent := '';
      r.PollRadioState;
      CheckEquals(r.sent, r.PrimeText, 'prime = poll text');
      CheckTrue(Pos('FT;', r.PrimeText) = 0, 'the prime must not ask FT;');
      CheckEquals('49 46 3B 4F 49 3B 53 54 3B 54 58 3B', HexOf(r.SerialWireText(r.PrimeText)),
                  'FT-891 connect prime wire bytes (no 0D)');
   finally
      r.Free;
   end;
end;

procedure TSerialTerminatorTests.Test_OtherYaesuASCII_ConnectPrimeUnchanged;
var
   ids: TArray<string>;
   id: string;
   r: TFactoryRadioBase;
   radioName: string;
   wrong: string;
   checked: integer;
begin
   BeginTest('Registry: every Yaesu ASCII model but the FT-891 still primes with IF;OI;FT;TX;');
   wrong := '';
   checked := 0;
   ids := uRadioRegistry.RegisteredIds;
   for id in ids do
      begin
      if not uRadioRegistry.SupportsSerialId(id) then
         begin
         Continue;
         end;
      r := uRadioRegistry.CreateInstanceForLinkId(id, rlSerial);
      if r = nil then
         begin
         Continue;
         end;
      try
         if not (r is TYaesuSerial) then
            begin
            Continue;
            end;
         radioName := uRadioRegistry.DisplayNameId(id);
         if radioName = 'Yaesu FT-891' then
            begin
            Continue;
            end;
         Inc(checked);
         if TYaesuSerialPrimeAccess(r).ConnectPrimeText <> 'IF;OI;FT;TX;' then
            begin
            wrong := wrong + radioName + ' primes with ' + TYaesuSerialPrimeAccess(r).ConnectPrimeText + '; ';
            end;
      finally
         r.Free;
      end;
      end;
   CheckTrue(checked > 0, 'the registry produced no other Yaesu ASCII radios');
   CheckEquals('', wrong, 'a Yaesu ASCII connect prime changed');
end;

procedure TSerialTerminatorTests.Test_FT891_CATSettingText;
begin
   BeginTest('FT-891: EX menu answers for CAT RATE / TOT / RTS read as log text');
   CheckEquals('radio menu 05-06 CAT RATE = 4800 bps', FT891CATSettingText('EX05060'), 'rate 0');
   CheckEquals('radio menu 05-06 CAT RATE = 38400 bps', FT891CATSettingText('EX05063'), 'rate 3');
   CheckEquals('radio menu 05-07 CAT TOT = 10 msec', FT891CATSettingText('EX05070'), 'tot 0');
   CheckEquals('radio menu 05-07 CAT TOT = 100 msec', FT891CATSettingText('EX05071'), 'tot 1');
   CheckEquals('radio menu 05-07 CAT TOT = 1000 msec', FT891CATSettingText('EX05072'), 'tot 2');
   CheckEquals('radio menu 05-07 CAT TOT = 3000 msec', FT891CATSettingText('EX05073'), 'tot 3');
   CheckEquals('radio menu 05-08 CAT RTS = DISABLE', FT891CATSettingText('EX05080'), 'rts 0');
   CheckEquals('radio menu 05-08 CAT RTS = ENABLE', FT891CATSettingText('ex05081'), 'rts 1, lower case');
   CheckEquals('radio menu 05-08 CAT RTS = unrecognised value 7', FT891CATSettingText('EX05087'),
               'a value the manual does not list');
   CheckEquals('', FT891CATSettingText('?'), 'a refusal is not a setting');
   CheckEquals('', FT891CATSettingText('EX0507'), 'no value digit');
   CheckEquals('', FT891CATSettingText('EX050722'), 'too long');
   CheckEquals('', FT891CATSettingText('EX05A72'), 'non-digit menu');
   CheckEquals('', FT891CATSettingText('EX01011'), 'a menu this driver does not read');
   CheckEquals('', FT891CATSettingText('IF05072'), 'not an EX answer');
end;

procedure TSerialTerminatorTests.Test_FT891_AsksCATSettingsOncePerLink;
(* Through the REAL send queue and WriteNow: what is captured is what the port
  would have been handed. *)
var
   r: TFT891LinkProbe;
begin
   BeginTest('FT-891: the CAT menu reads go once per link, after the first IF reply, never in the poll');
   r := TFT891LinkProbe.Create;
   try
      r.writtenText := '';
      r.PollRadioState;
      CheckTrue(r.FlushSendQueue(2000), 'the poll was written');
      CheckEquals('IF;OI;ST;TX;', r.writtenText, 'the poll never carries the menu reads');

      r.writtenText := '';
      r.ProcessMessage(FT891_IF_REPLY);
      CheckTrue(r.FlushSendQueue(2000), 'the menu reads were written');
      CheckEquals('EX0506;EX0507;EX0508;', r.writtenText, 'first IF reply on the link asks the three menus, no CR');
      CheckEquals(7025000, r.vfo[nrVFOA].frequency, 'the IF reply is still parsed');

      r.writtenText := '';
      r.ProcessMessage(FT891_IF_REPLY);
      r.ProcessMessage('EX05072');
      CheckTrue(r.FlushSendQueue(2000), 'the queue drained');
      CheckEquals('', r.writtenText, 'a later IF reply, and an EX answer, ask nothing more');
      CheckEquals(7025000, r.vfo[nrVFOA].frequency, 'an EX answer changes no radio state');

      r.NewLink;
      r.writtenText := '';
      r.ProcessMessage(FT891_IF_REPLY);
      CheckTrue(r.FlushSendQueue(2000), 'the menu reads were written again');
      CheckEquals('EX0506;EX0507;EX0508;', r.writtenText, 'a new link asks again');
      CheckEquals('', r.writtenBytes, 'nothing went down the binary arm');
   finally
      r.Free;
   end;
end;

(* WriteNow ITSELF, not SerialWireText: these fail if WriteNow ever appends a
  hard-coded CR again, or skips the radio's terminator. *)
procedure TSerialTerminatorTests.Test_WriteNow_YaesuWritesNoCR;
var
   r: TFT891LinkProbe;
begin
   BeginTest('WriteNow: a Yaesu ASCII radio puts exactly the ;-terminated command on the port, no 0D');
   r := TFT891LinkProbe.Create;
   try
      r.WriteNow('IF;OI;ST;TX;');
      CheckEquals('49 46 3B 4F 49 3B 53 54 3B 54 58 3B', HexOf(r.writtenText), 'FT-891 bytes written');
      CheckEquals('', r.writtenBytes, 'an ASCII radio does not use the binary arm');
   finally
      r.Free;
   end;
end;

procedure TSerialTerminatorTests.Test_WriteNow_DefaultWritesCR;
var
   r: TK3LinkProbe;
begin
   BeginTest('WriteNow: a radio on the default terminator (Elecraft K3) still writes the command plus 0D');
   r := TK3LinkProbe.Create;
   try
      r.WriteNow('FA;');
      CheckEquals('46 41 3B 0D', HexOf(r.writtenText), 'K3 bytes written');
      CheckEquals('', r.writtenBytes, 'an ASCII radio does not use the binary arm');
   finally
      r.Free;
   end;
end;

procedure TSerialTerminatorTests.Test_WriteNow_BinaryArmHasNoTerminator;
var
   r: TK3LinkProbe;
begin
   BeginTest('WriteNow: the binary arm writes the frame byte-exact and appends nothing, whatever the terminator');
   r := TK3LinkProbe.Create;
   try
      r.SerialProtocolIsBinary := True;
      r.WriteNow('IF;');
      CheckEquals('49 46 3B', HexOf(r.writtenBytes), 'binary frame written as-is, no 0D');
      CheckEquals('', r.writtenText, 'a binary frame does not use the text arm');
   finally
      r.Free;
   end;
end;

procedure TSerialTerminatorTests.RunAllTests;
begin
   Test_DefaultTerminatorIsCR;
   Test_YaesuASCIISendsNoTerminator;
   Test_EverySerialTextRadioIsClassified;
   Test_FT891_PollWireBytes;
   Test_FT891_ConnectPrimeIsItsPoll;
   Test_OtherYaesuASCII_ConnectPrimeUnchanged;
   Test_FT891_CATSettingText;
   Test_FT891_AsksCATSettingsOncePerLink;
   Test_WriteNow_YaesuWritesNoCR;
   Test_WriteNow_DefaultWritesCR;
   Test_WriteNow_BinaryArmHasNoTerminator;
end;

end.
