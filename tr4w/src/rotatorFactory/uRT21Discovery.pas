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
unit uRT21Discovery;
{$I ..\tr4w.inc}

interface

type
   IRT21ScanCancellation = interface
      function IsCancelled: boolean;
   end;

   TRT21Found = record
      Host: string;
      Port: integer;
      Firmware: string;
   end;

{ A hit must return a heading and RT-21 firmware or status on the same socket. }
function ProbeRT21(const aHost: string; aPort: word): TRT21Found;

(* Call from a worker. An empty Host in the result means no hit or cancelled.
  Live TCP links give up their connections for the duration, because the
  controller accepts one client. aScanLan False stops after the entered host:
  the tests use it so they can never reach a controller on the LAN. *)
function FindRT21(const aHost: string; aPort: integer;
                  const aCancelled: IRT21ScanCancellation;
                  aScanLan: boolean = True): TRT21Found;

implementation

uses
   Classes, SysUtils, SyncObjs, IdGlobal, IdStack, Log4D, uRT21TCP;

const
   MAX_SCAN_HOSTS = 512;
   MAX_SCAN_WORKERS = 32;
   SCAN_BUDGET_MS = 14000;
   CONNECT_MS = 500;
   REPLY_MS = 400;
   (* Time for the controller to free its one slot after a link closes. A
     guess: not measured on hardware. *)
   SLOT_SETTLE_MS = 250;
   CONTROLLER_PORTS: array[0..1] of word = (6555, 6665);

type
   TRT21Target = record
      Host: string;
      Port: word;
   end;

   TRT21Scan = class
   private
      FLock: TCriticalSection;
      FTargets: array of TRT21Target;
      FNext: integer;
      FDeadline: QWord;
      FCancel: IRT21ScanCancellation;
      FFound: TRT21Found;
   public
      constructor Create(const aHosts: TStrings; aPort: integer;
                         const aCancelled: IRT21ScanCancellation);
      destructor Destroy; override;
      function NextTarget(out aTarget: TRT21Target): boolean;
      procedure RecordHit(const aFound: TRT21Found);
   end;

   TRT21ProbeWorker = class(TThread)
   private
      FScan: TRT21Scan;
   protected
      procedure Execute; override;
   public
      constructor Create(aScan: TRT21Scan);
   end;

var
   logger: TLogLogger;

function ProbeRT21(const aHost: string; aPort: word): TRT21Found;
var
   connection: TRT21TCPConnection;
begin
   Result := Default(TRT21Found);
   connection := TRT21TCPConnection.Create(aHost, aPort, CONNECT_MS);
   try
      try
         logger.Trace('[RT-21] probing %s:%d', [aHost, aPort]);
         connection.Connect;
         if connection.Identify(REPLY_MS, Result.Firmware) then
            begin
            Result.Host := aHost;
            Result.Port := aPort;
            end;
      except
         on E: Exception do
            begin
            // Most candidate sockets refuse the connection or time out.
            logger.Trace('[RT-21] probe %s:%d failed: %s', [aHost, aPort, E.Message]);
            Result := Default(TRT21Found);
            end;
      end;
   finally
      connection.Free;
   end;
end;

function LocalInterface(const aAddress: TIdStackLocalAddress): boolean;
const
   virtualNames: array[0..15] of string = ('virtual', 'vpn', 'tun', 'tap', 'wsl', 'hyper-v',
      'vbox', 'vmware', 'bluetooth', 'loopback', 'npcap', 'pseudo', 'teredo', 'isatap',
      'docker', 'vethernet');
var
   name, marker: string;
begin
   Result := False;
   if aAddress.IPVersion <> Id_IPv4 then
      begin
      Exit;
      end;
   name := LowerCase(aAddress.InterfaceName + ' ' + aAddress.Description + ' ' + aAddress.FriendlyName);
   for marker in virtualNames do
      begin
      if Pos(marker, name) > 0 then
         begin
         Exit;
         end;
      end;
   Result := True;
end;

procedure AddLocalHosts(const aHosts: TStringList);
var
   addresses: TIdStackLocalAddressList;
   address: TIdStackLocalAddress;
   ip, mask, first, last, candidate: UInt32;
   host: AnsiString;
   i: integer;
begin
   TIdStack.IncUsage;
   try
      addresses := TIdStackLocalAddressList.Create;
      try
         GStack.GetLocalAddressList(addresses);
         for i := 0 to addresses.Count - 1 do
            begin
            address := addresses[i];
            if not LocalInterface(address) then
               begin
               Continue;
               end;
            ip := IPv4ToUInt32(address.IPAddress);
            if (ip = 0) or ((ip shr 24) = 127) or ((ip shr 16) = $A9FE) or
               ((ip shr 24) >= 224) then
               begin
               Continue;
               end;

            // Scan at most the local /24 per address, honoring smaller subnets.
            mask := IPv4ToUInt32(TIdStackLocalAddressIPv4(address).SubNetMask) or $FFFFFF00;
            first := (ip and mask) + 1;
            last := (ip or (not mask)) - 1;
            for candidate := first to last do
               begin
               if aHosts.Count >= MAX_SCAN_HOSTS then
                  begin
                  Exit;
                  end;
               if candidate = ip then
                  begin
                  Continue;
                  end;
               host := MakeUInt32IntoIPv4Address(candidate);
               if aHosts.IndexOf(host) < 0 then
                  begin
                  aHosts.Add(host);
                  end;
               end;
            end;
      finally
         addresses.Free;
      end;
   finally
      TIdStack.DecUsage;
   end;
end;

constructor TRT21Scan.Create(const aHosts: TStrings; aPort: integer;
                             const aCancelled: IRT21ScanCancellation);
var
   ports: array[0..2] of word;
   portCount, h, p, target: integer;
begin
   inherited Create;
   FLock := TCriticalSection.Create;
   FCancel := aCancelled;
   ports[0] := CONTROLLER_PORTS[0];
   ports[1] := CONTROLLER_PORTS[1];
   portCount := Length(CONTROLLER_PORTS);
   if (aPort > 0) and (aPort <= High(word)) and (aPort <> ports[0]) and (aPort <> ports[1]) then
      begin
      ports[portCount] := word(aPort);
      Inc(portCount);
      end;
   SetLength(FTargets, aHosts.Count * portCount);
   target := 0;
   for h := 0 to aHosts.Count - 1 do
      begin
      for p := 0 to portCount - 1 do
         begin
         FTargets[target].Host := UTF8Decode(aHosts[h]);
         FTargets[target].Port := ports[p];
         Inc(target);
         end;
      end;
   FDeadline := GetTickCount64 + SCAN_BUDGET_MS;
end;

destructor TRT21Scan.Destroy;
begin
   FLock.Free;
   inherited Destroy;
end;

function TRT21Scan.NextTarget(out aTarget: TRT21Target): boolean;
begin
   FLock.Acquire;
   try
      Result := (FFound.Host = '') and (FNext < Length(FTargets)) and
                (GetTickCount64 < FDeadline) and ((FCancel = nil) or (not FCancel.IsCancelled));
      if Result then
         begin
         aTarget := FTargets[FNext];
         Inc(FNext);
         end;
   finally
      FLock.Release;
   end;
end;

procedure TRT21Scan.RecordHit(const aFound: TRT21Found);
begin
   FLock.Acquire;
   try
      if FFound.Host = '' then
         begin
         FFound := aFound;
         end;
   finally
      FLock.Release;
   end;
end;

constructor TRT21ProbeWorker.Create(aScan: TRT21Scan);
begin
   inherited Create(True);
   FScan := aScan;
   Start;
end;

procedure TRT21ProbeWorker.Execute;
var
   target: TRT21Target;
   found: TRT21Found;
begin
   while FScan.NextTarget(target) do
      begin
      found := ProbeRT21(target.Host, target.Port);
      if found.Host <> '' then
         begin
         FScan.RecordHit(found);
         Exit;
         end;
      end;
end;

function ScanHosts(const aHosts: TStrings; aPort: integer;
                   const aCancelled: IRT21ScanCancellation): TRT21Found;
var
   scan: TRT21Scan;
   workers: array of TRT21ProbeWorker;
   workerCount, i: integer;
begin
   Result := Default(TRT21Found);
   scan := TRT21Scan.Create(aHosts, aPort, aCancelled);
   try
      workerCount := Length(scan.FTargets);
      if workerCount > MAX_SCAN_WORKERS then
         begin
         workerCount := MAX_SCAN_WORKERS;
         end;
      logger.Debug('[RT-21] probing up to %d TCP endpoints on %d hosts with %d workers',
         [Length(scan.FTargets), aHosts.Count, workerCount]);
      workers := nil;
      SetLength(workers, workerCount);
      try
         for i := 0 to High(workers) do
            begin
            workers[i] := TRT21ProbeWorker.Create(scan);
            end;
      finally
         for i := 0 to High(workers) do
            begin
            if workers[i] <> nil then
               begin
               workers[i].WaitFor;
               workers[i].Free;
               end;
            end;
      end;
      if (aCancelled = nil) or (not aCancelled.IsCancelled) then
         begin
         Result := scan.FFound;
         end;
   finally
      scan.Free;
   end;
end;

function SearchForRT21(const aHost: string; aPort: integer;
                       const aCancelled: IRT21ScanCancellation;
                       aScanLan: boolean): TRT21Found;
var
   hosts: TStringList;
   host: string;
   started: QWord;
begin
   Result := Default(TRT21Found);
   if (aCancelled <> nil) and aCancelled.IsCancelled then
      begin
      Exit;
      end;

   host := Trim(aHost);
   started := GetTickCount64;
   logger.Info('[RT-21] Find started (entered host "%s", custom port %d)', [host, aPort]);
   hosts := TStringList.Create;
   try
      // Try the address the operator supplied before opening a LAN sweep.
      if host <> '' then
         begin
         hosts.Add(UTF8Encode(host));
         Result := ScanHosts(hosts, aPort, aCancelled);
         end;
      if aScanLan and (Result.Host = '') and
         ((aCancelled = nil) or (not aCancelled.IsCancelled)) then
         begin
         AddLocalHosts(hosts);
         if host <> '' then
            begin
            hosts.Delete(0); // Already tried, and AddLocalHosts deduplicates.
            end;
         Result := ScanHosts(hosts, aPort, aCancelled);
         end;
   finally
      hosts.Free;
   end;
   if (aCancelled <> nil) and aCancelled.IsCancelled then
      begin
      Result := Default(TRT21Found);
      logger.Info('[RT-21] Find cancelled after %d ms', [GetTickCount64 - started]);
      end
   else if Result.Host <> '' then
      begin
      logger.Info('[RT-21] Find confirmed %s:%d in %d ms',
         [Result.Host, Result.Port, GetTickCount64 - started]);
      end
   else
      begin
      logger.Info('[RT-21] Find found no controller after %d ms', [GetTickCount64 - started]);
      end;
end;

function FindRT21(const aHost: string; aPort: integer;
                  const aCancelled: IRT21ScanCancellation;
                  aScanLan: boolean): TRT21Found;
begin
   try
      if HoldRT21Links then
         begin
         Sleep(SLOT_SETTLE_MS);
         end;
      Result := SearchForRT21(aHost, aPort, aCancelled, aScanLan);
   finally
      ResumeRT21Links;
   end;
end;

initialization
   logger := TLogLogger.GetLogger('TR4WDebugLog');

end.
