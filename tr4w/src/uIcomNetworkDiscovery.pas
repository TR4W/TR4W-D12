{
 Copyright Thomas M. Schaefer, NY4I (c) 2026.
 This file is part of TR4W  (SRC)
 TR4W is free software: you can redistribute it and/or
 modify it under the terms of the GNU General Public License as
 published by the Free Software Foundation, either version 2 of the
 License, or (at your option) any later version.
 TR4W is distributed in the hope that it will be useful,
 but WITHOUT ANY WARRANTY; without even the implied warranty of
 MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 GNU General Public License for more details.
 You should have received a copy of the GNU General
     Public License along with TR4W in  GPL_License.TXT.
If not, ref:
http://www.gnu.org/licenses/gpl-3.0.txt
}
unit uIcomNetworkDiscovery;
{$I tr4w.inc}

{
  Icom Network Radio Discovery

  Sends broadcast "Are You There" packets on the local network
  and collects "I Am Here" responses from Icom radios.

  Usage:
    var Radios: TDiscoveredRadios;
    Radios := TIcomNetworkDiscovery.DiscoverRadios(3000);
    // a dynamic array of values: nothing to free.
}

interface

uses
  SysUtils, Classes,
  IdUDPClient, IdGlobal, IdSocketHandle, IdStack,
  IdUDPServer,
  uIcomNetworkTypes, Log4D;

type
  TIcomNetworkDiscovery = class(TObject)
  public
    class function DiscoverRadios(TimeoutMs: Integer = 3000): TDiscoveredRadios;
  end;

(* What a radio registers as its search: see uRadioRegistry.TRadioDiscovery. *)
procedure DiscoverIcomRadios(aFound: TStrings);

implementation

uses
  VC;   // TIdText -- Indy's own string type, which is not `string` on both compilers

var
  logger: TLogLogger;

(* Sends one control packet from this socket.

  THE SENDER'S ID IS THE SOCKET'S OWN, as it is for a connection. It was the
  fixed $12345678: an IC-9700 and an IC-7110 answered it once, and neither
  answered it again from another port 13 minutes later (2026-12-28). *)
procedure SendControl(aClient: TIdUDPClient; const aAddress: string;
                      aType: Word; aRemoteId: LongWord);
var
  pkt: TControlPacket;
  bytes: TIdBytes;
begin
  FillChar(pkt, SizeOf(TControlPacket), 0);
  pkt.Len := ICOM_CONTROL_PKT_SIZE;
  pkt.PktType := aType;
  pkt.Seq := 1;
  pkt.SentID := CalculateMyId(IPv4ToUInt32(aClient.BoundIP), aClient.Binding.Port);
  pkt.RcvdID := aRemoteId;
  SetLength(bytes, SizeOf(TControlPacket));
  Move(pkt, bytes[0], SizeOf(TControlPacket));
  aClient.SendBuffer(AnsiString(aAddress), ICOM_DEFAULT_CONTROL_PORT, bytes);
end;

class function TIcomNetworkDiscovery.DiscoverRadios(TimeoutMs: Integer): TDiscoveredRadios;
var
  clients: TList;
  client: TIdUDPClient;
  RecvBuf: TIdBytes;
  RecvLen: Integer;
  PeerIP: TIdText;   // var parameter of Indy's ReceiveBuffer -- must match Indy exactly
  PeerPort: Word;
  { GetTickCount64, not Windows.GetTickCount64: the RTL declares it for every
    platform. StartTime widens to QWord with it -- this loop measures a short
    discovery timeout, so the 32-bit wrap it used to inherit was a hazard it
    never needed to carry. }
  StartTime: QWord;
  LastSent: QWord;
  ResponsePkt: TControlPacket;
  Radio: TDiscoveredRadio;
  localIPs: TStrings;
  ip: string;
  i, c: Integer;
  isDuplicate: Boolean;
  answeredOn: array of Integer;   // for each radio in Result, the socket it answered
begin
  (* A managed function result is NOT empty on entry in FPC. *)
  Result := nil;

  answeredOn := nil;
  clients := TList.Create;
  TIdStack.IncUsage;   // ensure the Indy stack so GStack.LocalAddresses is valid
  try
    localIPs := GStack.LocalAddresses;   // GStack-owned -- do NOT free

    // Broadcast the AYT out EACH local IPv4 interface.  A single
    // 255.255.255.255 send only leaves the default-route NIC, so an Icom on
    // another subnet is never reached; binding a socket per interface IP makes
    // the broadcast go out that NIC.  Mirrors the K4 per-interface discovery.
    for i := 0 to localIPs.Count - 1 do
       begin
       ip := localIPs[i];
       if (ip = '') or (ip = '127.0.0.1') or (Pos(':', ip) > 0) then
          begin
          Continue;   // skip blanks, loopback, and IPv6
          end;

       client := TIdUDPClient.Create(nil);
       try
         client.BoundIP := ip;             // send out this specific interface
         client.BroadcastEnabled := True;
         client.ReceiveTimeout := 150;
         SendControl(client, '255.255.255.255', ICOM_PKT_ARE_YOU_THERE, 0);
         logger.Info('[IcomDiscovery] Sent AYT from %s to 255.255.255.255:%d',
                     [ip, ICOM_DEFAULT_CONTROL_PORT]);
         clients.Add(client);
       except
         on E: Exception do
            begin
            logger.Warn('[IcomDiscovery] Send from %s failed: %s', [ip, E.Message]);
            client.Free;
            end;
       end;
       end;

    if clients.Count = 0 then
       begin
       raise Exception.Create('no network interface could send the search');
       end;

    // Collect "I Am Here" replies across all interface sockets for TimeoutMs.
    StartTime := GetTickCount64;
    LastSent := StartTime;
    while (clients.Count > 0) and ((GetTickCount64 - StartTime) < LongWord(TimeoutMs)) do
       begin
       (* ASK AGAIN: one datagram lost on a Wi-Fi link was "no radios found".
         From the same socket with the same id, so a radio that has answered
         sees one caller and not several (see ICOM_AYT_INTERVAL). *)
       if (GetTickCount64 - LastSent) >= ICOM_AYT_INTERVAL then
          begin
          LastSent := GetTickCount64;
          for c := 0 to clients.Count - 1 do
             begin
             try
               SendControl(TIdUDPClient(clients[c]), '255.255.255.255',
                           ICOM_PKT_ARE_YOU_THERE, 0);
             except
               on E: Exception do
                  begin
                  logger.Debug('[IcomDiscovery] Repeat failed: %s', [E.Message]);
                  end;
             end;
             end;
          end;

       for c := 0 to clients.Count - 1 do
          begin
          client := TIdUDPClient(clients[c]);
          try
            SetLength(RecvBuf, 1024);
            RecvLen := client.ReceiveBuffer(RecvBuf, PeerIP, PeerPort);

            if RecvLen >= SizeOf(TControlPacket) then
               begin
               Move(RecvBuf[0], ResponsePkt, SizeOf(TControlPacket));
               if ResponsePkt.PktType = ICOM_PKT_I_AM_HERE then
                  begin
                  isDuplicate := False;
                  for i := 0 to High(Result) do
                     begin
                     if Result[i].IPAddress = PeerIP then
                        begin
                        isDuplicate := True;
                        Break;
                        end;
                     end;

                  if not isDuplicate then
                     begin
                     Radio.IPAddress := PeerIP;
                     Radio.RadioName := '';   // not carried in "I Am Here"
                     Radio.CivAddress := 0;
                     Radio.RemoteId := ResponsePkt.SentID;
                     SetLength(Result, Length(Result) + 1);
                     Result[High(Result)] := Radio;
                     SetLength(answeredOn, Length(Result));
                     answeredOn[High(answeredOn)] := c;
                     logger.Info('[IcomDiscovery] Found radio at %s, remoteId=$%.8x',
                                 [PeerIP, ResponsePkt.SentID]);
                     end;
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

    (* SAY GOODBYE, as a connection does: "are you there" may open a session on
      the radio, and nothing else would close it. *)
    for i := 0 to High(Result) do
       begin
       try
         SendControl(TIdUDPClient(clients[answeredOn[i]]), Result[i].IPAddress,
                     ICOM_PKT_DISCONNECT, Result[i].RemoteId);
       except
         on E: Exception do
            begin
            logger.Debug('[IcomDiscovery] Disconnect to %s failed: %s',
                         [Result[i].IPAddress, E.Message]);
            end;
       end;
       end;

    logger.Info('[IcomDiscovery] Discovery complete: %d interface(s) probed, %d radio(s) found',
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

procedure DiscoverIcomRadios(aFound: TStrings);
var
  radios: TDiscoveredRadios;
  i: Integer;
begin
  radios := TIcomNetworkDiscovery.DiscoverRadios(3000);
  for i := 0 to High(radios) do
     begin
     aFound.Add(AnsiString(radios[i].IPAddress));
     end;
end;

initialization
  logger := TLogLogger.GetLogger('uIcomNetworkDiscovery');

end.
