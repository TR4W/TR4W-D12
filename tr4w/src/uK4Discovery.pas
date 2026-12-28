unit uK4Discovery;
{$I tr4w.inc}

{
  Elecraft K4 Network Radio Discovery -- Issue #853

  Stimulus/response model (mirrors uIcomNetworkDiscovery):
    1. Broadcast the ASCII string 'findk4' as a UDP datagram to
       255.255.255.255 on port 9100.
    2. Each K4 on the subnet unicasts back a colon-delimited ASCII reply
       'k4:<index>:<ip>:<serial>'  (or 'k4z:...' for a K4 Zero).
    3. Collect replies for TimeoutMs, de-duped by IP.

  Usage:
    var Radios: TK4DiscoveredRadios;
    Radios := TK4Discovery.DiscoverRadios(5000);
    // a dynamic array of values: nothing to free.

  ParseResponse is exposed as a class function so the (Indy-free) reply parsing
  can be unit-tested without a live radio.
}

interface

uses
  SysUtils, Classes,
  IdUDPClient, IdGlobal, IdStack,
  Log4D;

const
  K4_DISCOVERY_PORT       = 9100;        // UDP discovery port (probe + reply)
  K4_DISCOVERY_TIMEOUT_MS = 5000;        // default collect window
  K4_DISCOVERY_STIMULUS   = 'findk4';    // broadcast probe string
  K4_RESPONSE_PREFIX      = 'k4';        // valid replies start with this (also matches 'k4z')

type
  TK4DiscoveredRadio = record
    RigType      : string;    // 'k4' or 'k4z'
    RigIndex     : Integer;   // radio index, typically 0
    IPAddress    : string;    // the radio's IP, from the reply
    SerialNumber : string;    // radio serial, e.g. '278'
    (* Any further addresses of the SAME radio, space separated, or ''.
      A K4 Zero with Wi-Fi enabled AND Ethernet plugged in answers
      'k4z:0:192.168.73.159 192.168.73.110:199': one address per adapter
      (NY4I, 2026-11-19; the reply cannot say which is which). Every address is
      offered, each as its own choice. *)
    OtherAddresses : string;
  end;
  (* THE RESULT IS A DYNAMIC ARRAY OF VALUES, NOT A TList OF New'd RECORDS
     (pointer audit 2.7, 2026-11-05): the caller freed every item by hand
     through a typed cast, and nothing tied the cast to the type that was
     allocated.  A value array owns its strings and frees itself. *)
  TK4DiscoveredRadios = array of TK4DiscoveredRadio;

  TK4Discovery = class(TObject)
  public
    // Broadcasts 'findk4' and collects K4 replies for TimeoutMs, one entry
    // per IP address.
    class function DiscoverRadios(TimeoutMs: Integer = K4_DISCOVERY_TIMEOUT_MS): TK4DiscoveredRadios;

    // Parses one reply ('k4:0:192.168.1.100:278').  Returns False unless it
    // starts with 'k4' AND has exactly four ':'-separated fields with a
    // non-empty IP.  No Indy / network dependency -- unit-testable.
    class function ParseResponse(const Reply: string; var Radio: TK4DiscoveredRadio): Boolean;

    // When a reply lists several addresses and the datagram's own source
    // address is one of them, that one is listed first: it is the address this
    // PC has just proved it can reach. Pure, no network -- unit-testable.
    class procedure PreferSender(var Radio: TK4DiscoveredRadio; const aSender: string);

    // Friendly mDNS-style host name, e.g. K4 serial 278 -> 'K4-SN00278.local'
    // (serial left-padded with zeros to 5 digits; 'K4Z' prefix for a K4 Zero).
    class function Hostname(const Radio: TK4DiscoveredRadio): string;

    // ONE CHOICE PER ADDRESS. A radio with two adapters is two entries in the
    // wizard's "Found" list. AddressAt(0) is IPAddress; the rest come from
    // OtherAddresses; '' past the end. Pure, no network -- unit-testable.
    class function AddressCount(const Radio: TK4DiscoveredRadio): Integer;
    class function AddressAt(const Radio: TK4DiscoveredRadio; aIndex: Integer): string;

    // The Found-list entry for one address: '<address>=<address> (<hostname>)',
    // for example '192.168.73.159=192.168.73.159 (K4Z-SN00199.local)'. Before
    // the '=' is the value the IP field receives; after it, what the drop-down
    // shows.
    class function FoundEntry(const Radio: TK4DiscoveredRadio; aIndex: Integer): string;
  end;

(* What a radio registers as its search: see uRadioRegistry.TRadioDiscovery. *)
procedure DiscoverK4Radios(aFound: TStrings);

implementation

uses
  StrUtils,
  utils_text,   // AnsiStringFromBytes -- the reply, from its bytes
  VC;   // TIdText -- Indy's own string type, which is not `string` on both compilers

var
  logger: TLogLogger;

class function TK4Discovery.ParseResponse(const Reply: string;
                                          var Radio: TK4DiscoveredRadio): Boolean;
var
  c1, c2, c3: Integer;
  k: Integer;
  field, token: string;
begin
  Result := False;
  Radio.RigType := '';
  Radio.RigIndex := 0;
  Radio.IPAddress := '';
  Radio.SerialNumber := '';
  Radio.OtherAddresses := '';

  if LowerCase(Copy(Reply, 1, Length(K4_RESPONSE_PREFIX))) <> K4_RESPONSE_PREFIX then
     begin
     Exit;
     end;

  // Exactly four fields: rigType : rigIndex : ip : serial
  c1 := Pos(':', Reply);
  if c1 = 0 then Exit;
  c2 := PosEx(':', Reply, c1 + 1);
  if c2 = 0 then Exit;
  c3 := PosEx(':', Reply, c2 + 1);
  if c3 = 0 then Exit;
  if PosEx(':', Reply, c3 + 1) <> 0 then Exit;   // a 5th ':' means malformed

  // Trim() also strips any trailing #0/CR/LF the datagram may carry.
  Radio.RigType      := LowerCase(Trim(Copy(Reply, 1, c1 - 1)));
  Radio.RigIndex     := StrToIntDef(Trim(Copy(Reply, c1 + 1, c2 - c1 - 1)), 0);
  Radio.SerialNumber := Trim(Copy(Reply, c3 + 1, Length(Reply) - c3));

  (* THE ADDRESS FIELD CAN HOLD SEVERAL ADDRESSES, space separated -- a K4
    Zero with Wi-Fi and Ethernet both up sends one per adapter. They are split
    so each is its own address (a drop-down item reading "192.168.73.159
    192.168.73.110" is not an address, and filled the IP field with two). The
    first stays in IPAddress; the rest are in OtherAddresses. *)
  field := Trim(Copy(Reply, c2 + 1, c3 - c2 - 1));
  for k := 1 to Length(field) do
     begin
     if (field[k] = ',') or (field[k] = ';') then
        begin
        field[k] := ' ';
        end;
     end;
  while field <> '' do
     begin
     k := Pos(' ', field);
     if k = 0 then
        begin
        token := field;
        field := '';
        end
     else
        begin
        token := Copy(field, 1, k - 1);
        field := Trim(Copy(field, k + 1, Length(field)));
        end;
     if Radio.IPAddress = '' then
        begin
        Radio.IPAddress := token;
        end
     else if Radio.OtherAddresses = '' then
        begin
        Radio.OtherAddresses := token;
        end
     else
        begin
        Radio.OtherAddresses := Radio.OtherAddresses + ' ' + token;
        end;
     end;

  Result := Radio.IPAddress <> '';
end;

class procedure TK4Discovery.PreferSender(var Radio: TK4DiscoveredRadio;
                                          const aSender: string);
var
  others: string;
  k: Integer;
begin
  if (aSender = '') or (aSender = Radio.IPAddress) or (Radio.OtherAddresses = '') then
     begin
     Exit;
     end;

  (* The others, padded with a space at each end so ' <sender> ' finds a whole
    address and never part of a longer one. *)
  others := ' ' + Radio.OtherAddresses + ' ';
  k := Pos(' ' + aSender + ' ', others);
  if k = 0 then
     begin
     Exit;   // the sender is not named in the reply: keep the first address
     end;

  (* The sender is the radio. The address that used to be first takes its
    place among the others. *)
  Delete(others, k, Length(aSender) + 2);
  Insert(' ' + Radio.IPAddress + ' ', others, k);
  Radio.IPAddress := aSender;
  Radio.OtherAddresses := Trim(others);
end;

class function TK4Discovery.Hostname(const Radio: TK4DiscoveredRadio): string;
var
  prefix, sn: string;
begin
  if Radio.RigType = 'k4z' then
     begin
     prefix := 'K4Z';
     end
  else
     begin
     prefix := 'K4';
     end;

  sn := Radio.SerialNumber;
  while Length(sn) < 5 do
     begin
     sn := '0' + sn;
     end;

  Result := prefix + '-SN' + sn + '.local';
end;

class function TK4Discovery.AddressCount(const Radio: TK4DiscoveredRadio): Integer;
var
  rest: string;
  k: Integer;
begin
  Result := 0;
  if Radio.IPAddress = '' then
     begin
     Exit;
     end;

  Result := 1;
  rest := Radio.OtherAddresses;
  while rest <> '' do
     begin
     Inc(Result);
     k := Pos(' ', rest);
     if k = 0 then
        begin
        rest := '';
        end
     else
        begin
        rest := Trim(Copy(rest, k + 1, Length(rest)));
        end;
     end;
end;

class function TK4Discovery.AddressAt(const Radio: TK4DiscoveredRadio;
                                      aIndex: Integer): string;
var
  rest: string;
  k, n: Integer;
begin
  Result := '';
  if (aIndex < 0) or (aIndex >= AddressCount(Radio)) then
     begin
     Exit;
     end;
  if aIndex = 0 then
     begin
     Result := Radio.IPAddress;
     Exit;
     end;

  rest := Radio.OtherAddresses;
  n := 1;
  while rest <> '' do
     begin
     k := Pos(' ', rest);
     if k = 0 then
        begin
        Result := rest;
        rest := '';
        end
     else
        begin
        Result := Copy(rest, 1, k - 1);
        rest := Trim(Copy(rest, k + 1, Length(rest)));
        end;
     if n = aIndex then
        begin
        Exit;
        end;
     Inc(n);
     end;
  Result := '';
end;

class function TK4Discovery.FoundEntry(const Radio: TK4DiscoveredRadio;
                                       aIndex: Integer): string;
var
  address: string;
begin
  address := AddressAt(Radio, aIndex);
  Result := address + '=' + address + ' (' + Hostname(Radio) + ')';
end;

class function TK4Discovery.DiscoverRadios(TimeoutMs: Integer): TK4DiscoveredRadios;
var
  clients: TList;
  client: TIdUDPClient;
  SendBytes: TIdBytes;
  RecvBuf: TIdBytes;
  RecvLen: Integer;
  PeerIP: TIdText;   // var parameter of Indy's ReceiveBuffer -- must match Indy exactly
  PeerPort: Word;
  { GetTickCount64, not Windows.GetTickCount64: the RTL declares it for every
    platform. StartTime widens to QWord with it -- this loop measures a short
    discovery timeout, so the 32-bit wrap it used to inherit was a hazard it
    never needed to carry. }
  StartTime: QWord;
  Reply: string;
  Parsed: TK4DiscoveredRadio;
  localIPs: TStrings;
  ip: string;
  i, c: Integer;
  isDuplicate: Boolean;
begin
  (* A managed function result is NOT empty on entry in FPC. *)
  Result := nil;

  // Stimulus is the literal ASCII 'findk4'.
  SetLength(SendBytes, Length(K4_DISCOVERY_STIMULUS));
  for i := 1 to Length(K4_DISCOVERY_STIMULUS) do
     begin
     SendBytes[i - 1] := Byte(K4_DISCOVERY_STIMULUS[i]);
     end;

  clients := TList.Create;
  TIdStack.IncUsage;   // ensure the Indy stack so GStack.LocalAddresses is valid
  try
    localIPs := GStack.LocalAddresses;   // GStack-owned -- do NOT free

    // Broadcast 'findk4' out EACH local IPv4 interface.  A single
    // 255.255.255.255 send only leaves the default-route interface, so a K4 on
    // another subnet is never reached; binding a socket to each interface IP
    // makes the broadcast go out that NIC.  Mirrors the QK4 per-interface send.
    // The K4's reply (to the source port) is received on the same socket.
    for i := 0 to localIPs.Count - 1 do
       begin
       ip := localIPs[i];
       if (ip = '') or (ip = '127.0.0.1') or (Pos(':', ip) > 0) then
          begin
          Continue;   // skip blanks, loopback, and IPv6
          end;

       client := TIdUDPClient.Create(nil);
       try
         client.BoundIP := ip;            // send out this specific interface
         client.BroadcastEnabled := True;
         client.ReceiveTimeout := 150;
         client.SendBuffer('255.255.255.255', K4_DISCOVERY_PORT, SendBytes);
         logger.Info('[K4Discovery] Sent findk4 from %s to 255.255.255.255:%d',
                     [ip, K4_DISCOVERY_PORT]);
         clients.Add(client);
       except
         on E: Exception do
            begin
            logger.Warn('[K4Discovery] Send from %s failed: %s', [ip, E.Message]);
            client.Free;
            end;
       end;
       end;

    if clients.Count = 0 then
       begin
       raise Exception.Create('no network interface could send the search');
       end;

    // Collect replies across all interface sockets for TimeoutMs.
    StartTime := GetTickCount64;
    while (clients.Count > 0) and ((GetTickCount64 - StartTime) < LongWord(TimeoutMs)) do
       begin
       for c := 0 to clients.Count - 1 do
          begin
          client := TIdUDPClient(clients[c]);
          try
            SetLength(RecvBuf, 1024);
            RecvLen := client.ReceiveBuffer(RecvBuf, PeerIP, PeerPort);

            if RecvLen > 0 then
               begin
               (* THE REPLY'S BYTES, AS TEXT. SetString of a string from a
                 PAnsiChar widened the bytes by the ANSI code page; the
                 AnsiString-to-string conversion here is the same widening,
                 without the pointer into the receive buffer. *)
               Reply := string(AnsiStringFromBytes(RecvBuf, 0, RecvLen));
               logger.Debug('[K4Discovery] RX %d bytes from %s:%d = [%s]',
                            [RecvLen, PeerIP, PeerPort, Reply]);

               if ParseResponse(Reply, Parsed) then
                  begin
                  PreferSender(Parsed, PeerIP);
                  if Parsed.OtherAddresses <> '' then
                     begin
                     logger.Info('[K4Discovery] the reply from %s also lists %s -- ' +
                                 'one entry for each address', [Parsed.IPAddress, Parsed.OtherAddresses]);
                     end;
                  isDuplicate := False;
                  for i := 0 to High(Result) do
                     begin
                     if Result[i].IPAddress = Parsed.IPAddress then
                        begin
                        isDuplicate := True;
                        Break;
                        end;
                     end;

                  if not isDuplicate then
                     begin
                     SetLength(Result, Length(Result) + 1);
                     Result[High(Result)] := Parsed;
                     logger.Info('[K4Discovery] Found %s serial %s at %s',
                                 [Parsed.RigType, Parsed.SerialNumber, Parsed.IPAddress]);
                     end;
                  end
               else
                  begin
                  logger.Info('[K4Discovery] reply did not parse as K4: [%s]', [Reply]);
                  end;
               end;
          except
            on E: Exception do
               begin
               // ReceiveTimeout on this socket -- move to the next interface.
               end;
          end;
          end;
       end;

    logger.Info('[K4Discovery] Discovery complete: %d interface(s) probed, %d radio(s) found',
                [clients.Count, Length(Result)]);
  finally
    for c := 0 to clients.Count - 1 do
       begin
       TIdUDPClient(clients[c]).Free;
       end;
    clients.Free;
    TIdStack.DecUsage;
  end;
end;

procedure DiscoverK4Radios(aFound: TStrings);
var
  radios: TK4DiscoveredRadios;
  i, a: Integer;
begin
  radios := TK4Discovery.DiscoverRadios(3000);
  for i := 0 to High(radios) do
     begin
     (* ONE ENTRY PER ADDRESS, labelled with the radio's hostname: a K4 Zero with
       Wi-Fi and Ethernet up reports both its addresses in one reply. *)
     for a := 0 to TK4Discovery.AddressCount(radios[i]) - 1 do
        begin
        (* ASCII only, so narrowing to AnsiString cannot lose a character. *)
        aFound.Add(AnsiString(TK4Discovery.FoundEntry(radios[i], a)));
        end;
     end;
end;

initialization
  logger := TLogLogger.GetLogger('uK4Discovery');

end.
