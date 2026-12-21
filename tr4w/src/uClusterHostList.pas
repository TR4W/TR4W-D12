unit uClusterHostList;

(* THE DX CLUSTER WINDOW'S SERVER DROP-DOWN: WHAT IT HOLDS, AND WHAT IT SHOWS.

  A LEAF, deliberately -- the same reason as uClusterTokens.  The decisions
  below were made inside uTelnet and the cluster form, which cannot be linked
  into the unit tests, and every one of them is a way to put the wrong server
  in front of an operator mid-contest.  Nothing here reads a setting, a form
  or a socket: the caller hands in what it knows and gets an answer back.

  AN ENTRY IS 'host:port' OR 'host:port  Name' -- the address FIRST, followed
  by whitespace and a label.  The address is what TelnetConnect dials, so it is
  taken from an entry in ONE place (SplitClusterAddress) and the connect path
  asks that same routine.  Two spellings of "take the address out of the combo
  text" is how the window came to list one cluster twice (issue 415): the list
  builder compared whole strings and the connect path compared nothing.

  TWO ENTRIES ARE THE SAME SERVER WHEN THEIR ADDRESSES ARE: host without
  regard to case, and a missing port is 23, because that is what the connect
  path dials (a host typed without a port IS the same server as host:23).
  Two entries with the same address and DIFFERENT names are both kept: they
  are two logins on one node. *)

{$I tr4w.inc}

interface

type
   TClusterHostEntries = array of string;

(* The address part of an entry: everything before the first space or tab.
  '' for a blank entry. *)
function ClusterEntryAddress(const aEntry: string): string;

(* The label part of an entry: what follows the address, trimmed. '' when the
  entry is a bare address. *)
function ClusterEntryName(const aEntry: string): string;

(* THE ONE ROUTINE THAT TAKES host AND port OUT OF AN ENTRY (or out of a typed
  address).  A missing, non-numeric or out-of-range port is 23, which is what
  the connect path always did.  False when there is no host. *)
function SplitClusterAddress(const aEntry: string; out aHost: string;
                             out aPort: integer): boolean;

(* THE SAME SERVER: the same host without regard to case, and the same port
  with a missing port counted as 23.  False when either has no host. *)
function SameClusterAddress(const aEntryA, aEntryB: string): boolean;

(* 'server' or 'server  name', as the drop-down shows it. *)
function ClusterEntryText(const aServer, aName: string): string;

(* THE DROP-DOWN'S CONTENT, in library order.

  aServers and aNames are the defined clusters, parallel.  A blank server is a
  half-entered definition and is skipped.  An entry whose whole text repeats an
  earlier one is dropped; one that differs only in NAME is kept.

  aCurrentServer, the address in use, is appended as a bare entry ONLY WHEN NO
  DEFINED CLUSTER HAS THAT ADDRESS -- it exists to keep a working server that
  has no definition yet visible (an operator upgrading from a version without a
  library), not to list a defined one twice.

  aDefinedCount is the number of library entries, which is what decides
  whether the "define a cluster" prompt is shown; the current server does not
  count. *)
function BuildClusterHostEntries(const aServers, aNames: array of string;
                                 const aCurrentServer: string;
                                 out aDefinedCount: integer): TClusterHostEntries;

(* WHICH ENTRY A TEXT MEANS, or -1.  An entry whose whole text matches (without
  regard to case) wins; failing that, an entry with the same ADDRESS -- the
  one named aPreferName if several share it, else the first.  aPreferName is
  the active cluster's name, so the current server selects the entry the
  operator named rather than whichever came first. *)
function FindClusterEntry(const aEntries: array of string; const aText: string;
                          const aPreferName: string): integer;

(* WHICH DEFINED CLUSTER A DROP-DOWN TEXT MEANS: an index into aServers and
  aNames, or -1 for an address no definition has (one typed by hand).  The
  connect path asks this so that the call, the password and the command are the
  chosen cluster's own (NY4I, 2026-12-21: they were the active cluster's,
  whatever the drop-down said).  Two logins on one node are told apart by name;
  a bare address they share is aActiveName's. *)
function ClusterForEntry(const aServers, aNames: array of string;
                         const aChosen, aActiveName: string): integer;

type
   TClusterSelectionKind = (
      cskNothing,       (* nothing to select: no choice and no current server *)
      cskEntry,         (* select aEntries[Index] *)
      cskKeepChosen);   (* leave the operator's text where it is, and remember it *)

(* WHAT THE DROP-DOWN SHOWS AFTER IT IS REBUILT.

  aChosen is what the combo said before (or '' on a first show).
  aConnectedAddress is the address the live session was dialled with, '' when
  there is none.

    1  the choice still names an entry     -> that entry, so editing an
                                              unrelated cluster moves nothing
    2  it does not, but the link is up to
       it                                  -> keep it (cskKeepChosen): the
                                              combo must not disagree with the
                                              live connection
    3  it does not and nothing is up to it -> the current server's entry.  THIS
                                              IS THE FIX: the old text used to
                                              be put back unconditionally, so
                                              an address the operator had just
                                              corrected stayed selected and
                                              TelnetConnect dialled it.

  Nothing chosen (a first show) goes straight to 3. *)
function DecideClusterSelection(const aEntries: array of string;
                                const aChosen, aCurrentServer, aActiveName,
                                aConnectedAddress: string;
                                out aIndex: integer): TClusterSelectionKind;

implementation

uses
   SysUtils,
   utils_text;

const
   DEFAULT_CLUSTER_PORT = 23;

function IsBlank(const aChar: Char): boolean;
begin
   Result := (aChar = ' ') or (aChar = #9);
end;

function ClusterEntryAddress(const aEntry: string): string;
var
   i: integer;
   s: string;
begin
   s := Trim(aEntry);
   i := 1;
   while (i <= Length(s)) and (not IsBlank(s[i])) do
      begin
      Inc(i);
      end;
   Result := Copy(s, 1, i - 1);
end;

function ClusterEntryName(const aEntry: string): string;
var
   s: string;
begin
   s := Trim(aEntry);
   Result := Trim(Copy(s, Length(ClusterEntryAddress(s)) + 1, MaxInt));
end;

function SplitClusterAddress(const aEntry: string; out aHost: string;
                             out aPort: integer): boolean;
var
   address, portText: string;
   colon, code: integer;
   port: Longint;
begin
   aPort := DEFAULT_CLUSTER_PORT;
   address := ClusterEntryAddress(aEntry);
   colon := Pos(':', address);
   if colon > 0 then
      begin
      portText := Copy(address, colon + 1, MaxInt);
      aHost := Copy(address, 1, colon - 1);
      port := 0;
      ValChecked(portText, port, code);
      if (code = 0) and (port >= 1) and (port <= 65535) then
         begin
         aPort := port;
         end;
      end
   else
      begin
      aHost := address;
      end;
   Result := aHost <> '';
end;

function SameClusterAddress(const aEntryA, aEntryB: string): boolean;
var
   hostA, hostB: string;
   portA, portB: integer;
begin
   Result := SplitClusterAddress(aEntryA, hostA, portA) and
             SplitClusterAddress(aEntryB, hostB, portB) and
             (portA = portB) and
             SameTextAscii(hostA, hostB);
end;

function ClusterEntryText(const aServer, aName: string): string;
begin
   Result := Trim(aServer);
   if Trim(aName) <> '' then
      begin
      Result := Result + '  ' + Trim(aName);
      end;
end;

function IndexOfText(const aEntries: TClusterHostEntries; const aCount: integer;
                     const aText: string): integer;
var
   i: integer;
begin
   Result := -1;
   for i := 0 to aCount - 1 do
      begin
      if SameTextAscii(aEntries[i], aText) then
         begin
         Result := i;
         Exit;
         end;
      end;
end;

function BuildClusterHostEntries(const aServers, aNames: array of string;
                                 const aCurrentServer: string;
                                 out aDefinedCount: integer): TClusterHostEntries;
var
   i, n: integer;
   name, text: string;
   currentAddress: boolean;
begin
   SetLength(Result, Length(aServers) + 1);
   n := 0;
   aDefinedCount := 0;
   currentAddress := False;

   for i := 0 to High(aServers) do
      begin
      if Trim(aServers[i]) = '' then
         begin
         Continue;     (* a half-entered definition is not a choice *)
         end;
      name := '';
      if i <= High(aNames) then
         begin
         name := aNames[i];
         end;
      Inc(aDefinedCount);
      if SameClusterAddress(aServers[i], aCurrentServer) then
         begin
         currentAddress := True;
         end;
      text := ClusterEntryText(aServers[i], name);
      if IndexOfText(Result, n, text) < 0 then
         begin
         Result[n] := text;
         Inc(n);
         end;
      end;

   if (Trim(aCurrentServer) <> '') and (not currentAddress) then
      begin
      text := Trim(aCurrentServer);
      if IndexOfText(Result, n, text) < 0 then
         begin
         Result[n] := text;
         Inc(n);
         end;
      end;

   SetLength(Result, n);
end;

function FindClusterEntry(const aEntries: array of string; const aText: string;
                          const aPreferName: string): integer;
var
   i, firstSame: integer;
begin
   Result := -1;
   if Trim(aText) = '' then
      begin
      Exit;
      end;

   for i := 0 to High(aEntries) do
      begin
      if SameTextAscii(Trim(aEntries[i]), Trim(aText)) then
         begin
         Result := i;
         Exit;
         end;
      end;

   firstSame := -1;
   for i := 0 to High(aEntries) do
      begin
      if SameClusterAddress(aEntries[i], aText) then
         begin
         if firstSame < 0 then
            begin
            firstSame := i;
            end;
         if (aPreferName <> '') and
            SameTextAscii(ClusterEntryName(aEntries[i]), Trim(aPreferName)) then
            begin
            Result := i;
            Exit;
            end;
         end;
      end;
   Result := firstSame;
end;

function ClusterForEntry(const aServers, aNames: array of string;
                         const aChosen, aActiveName: string): integer;
var
   entries: TClusterHostEntries;
   i: integer;
begin
   SetLength(entries, Length(aServers));
   for i := 0 to High(aServers) do
      begin
      entries[i] := ClusterEntryText(aServers[i], aNames[i]);
      end;
   Result := FindClusterEntry(entries, aChosen, aActiveName);
end;

function DecideClusterSelection(const aEntries: array of string;
                                const aChosen, aCurrentServer, aActiveName,
                                aConnectedAddress: string;
                                out aIndex: integer): TClusterSelectionKind;
begin
   aIndex := -1;
   Result := cskNothing;

   if Trim(aChosen) <> '' then
      begin
      aIndex := FindClusterEntry(aEntries, aChosen, '');
      if aIndex >= 0 then
         begin
         Result := cskEntry;
         Exit;
         end;
      if (aConnectedAddress <> '') and
         SameClusterAddress(aChosen, aConnectedAddress) then
         begin
         Result := cskKeepChosen;
         Exit;
         end;
      end;

   aIndex := FindClusterEntry(aEntries, aCurrentServer, aActiveName);
   if aIndex >= 0 then
      begin
      Result := cskEntry;
      end;
end;

end.
