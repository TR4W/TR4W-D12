unit uListOrder;

(* THE ORDER AN OPERATOR READS A LIST IN (NY4I, 2026-12-14: "organize the list
  of radios and profiles ... Clusters in the drop down too. But if IP
  addresses, use their numeric value, not their alphanumeric value").

  Preferences' "My radios" list, its Station profile drop-down and the DX
  cluster Server drop-down (and the setup wizard's, which shares the reader)
  were shown in the order the store or TRCLUSTER.DAT held them.

  THE DISPLAY IS SORTED, NEVER THE DATA. Nothing here reorders a store or
  rewrites a file. The radio and profile stores refer to each other BY NAME
  (a profile's Radio1Name / Radio2Name, ActiveProfileName), and a row in
  Preferences carries its name as its tag, so a sorted row still resolves to
  its definition; selection follows the tag, never the row index.

  WHY NOT Sorted := True ON THE CONTROL, OR TStringList.Sort: those compare the
  row's TEXT with the platform's collation (locale on Linux, ordinal on
  Windows), a radio row's text is its summary and not its name, and neither
  can compare an IP address by its numbers. SortedOrder hands back a
  permutation and the caller feeds the control in that order.

  NO LCL AND NO STORE: uTestListOrder pins every rule. *)

{$I tr4w.inc}

interface

uses
   Classes;

type
   (* Positions into the caller's own list, in display order. *)
   TIndexOrder = array of integer;

   TTextCompare = function(const a, b: string): integer;

(* Case-insensitive, then exact text as the tiebreak so the result is total. *)
function CompareNamesNoCase(const a, b: string): integer;

(* A CLUSTER SERVER LINE ('host', 'host:port', with or without a description
  after it -- SplitClusterServer's grammar). HOST NAMES COME FIRST, sorted
  case-insensitively; THEN IPv4 ADDRESSES, by their four numbers (9.x before
  10.x before 192.168.73.9 before 192.168.73.108). A tie on the host is broken
  by the port's number (no port sorts before any port), then by the whole
  line, so the order never depends on where the rows started. Names first
  because the directory is mostly names and an operator scanning for a node
  reads names; an address is rarely what anyone looks for by eye. *)
function CompareClusterServers(const a, b: string): integer;

(* True only for exactly four dot-separated parts of one to three digits,
  each 0..255. Anything else -- 300.1.1.1, 1.2.3, 1.2.3.4.5 -- is a NAME.
  aValue is the address as one number, first part most significant. *)
function TryParseIPv4(const aHost: string; out aValue: Int64): boolean;

(* A CLUSTER SERVER AS THE OPERATOR MAY WRITE IT -- 'host', 'host:port', an IP
  address with or without a port, or a TRCLUSTER.DAT line with a description
  after the address -- split into the host and the port text.  aPort is ''
  when none was given. (Moved here from uSetupWizard so the sort and the
  wizard read a line by one rule.) *)
procedure SplitClusterServer(const aText: string; out aHost, aPort: string);

(* The positions of aKeys in aCompare's order. STABLE: equal keys keep their
  relative order. Insertion sort: these lists are tens of rows, and the
  directory's 726 lines are sorted once per program run. *)
function SortedOrder(const aKeys: array of string;
                     const aCompare: TTextCompare): TIndexOrder;

(* Reorder a list of cluster server lines in place. The strings are moved, not
  rewritten, so nothing is converted on the way. *)
procedure SortClusterServerLines(const aLines: TStrings);

implementation

uses
   SysUtils;

function CompareNamesNoCase(const a, b: string): integer;
begin
   Result := UnicodeCompareText(a, b);
   if Result = 0 then
      begin
      Result := UnicodeCompareStr(a, b);
      end;
end;

function TryParseIPv4(const aHost: string; out aValue: Int64): boolean;
var
   i, parts, digits, part: integer;
begin
   Result := False;
   aValue := 0;
   parts  := 0;
   digits := 0;
   part   := 0;
   if aHost = '' then
      begin
      Exit;
      end;
   for i := 1 to Length(aHost) + 1 do
      begin
      if (i > Length(aHost)) or (aHost[i] = '.') then
         begin
         (* The end of one part: it must have digits, and fit in a byte. *)
         if (digits = 0) or (part > 255) then
            begin
            Exit;
            end;
         Inc(parts);
         if parts > 4 then
            begin
            Exit;
            end;
         aValue := aValue * 256 + part;
         digits := 0;
         part   := 0;
         end
      else if (aHost[i] >= '0') and (aHost[i] <= '9') then
         begin
         Inc(digits);
         if digits > 3 then
            begin
            Exit;
            end;
         part := part * 10 + (Ord(aHost[i]) - Ord('0'));
         end
      else
         begin
         Exit;
         end;
      end;
   Result := parts = 4;
   if not Result then
      begin
      aValue := 0;
      end;
end;

procedure SplitClusterServer(const aText: string; out aHost, aPort: string);
var
   text: string;
   i, colon: integer;
begin
   text := Trim(aText);
   (* A TRCLUSTER.DAT line carries a description after the address. *)
   i := 1;
   while (i <= Length(text)) and (text[i] > ' ') do
      begin
      Inc(i);
      end;
   text := Copy(text, 1, i - 1);

   colon := Pos(':', text);
   if colon > 0 then
      begin
      aHost := Copy(text, 1, colon - 1);
      aPort := Copy(text, colon + 1, MaxInt);
      end
   else
      begin
      aHost := text;
      aPort := '';
      end;
end;

(* The port as a number: -1 for none, so a bare host sorts before host:port;
  a port that is not all digits (or absurdly long) sorts after every number. *)
function PortRank(const aPort: string): Int64;
var
   i: integer;
begin
   if aPort = '' then
      begin
      Result := -1;
      Exit;
      end;
   if Length(aPort) > 9 then
      begin
      Result := High(Int64);
      Exit;
      end;
   Result := 0;
   for i := 1 to Length(aPort) do
      begin
      if (aPort[i] < '0') or (aPort[i] > '9') then
         begin
         Result := High(Int64);
         Exit;
         end;
      Result := Result * 10 + (Ord(aPort[i]) - Ord('0'));
      end;
end;

function CompareInt64(const a, b: Int64): integer;
begin
   if a < b then
      begin
      Result := -1;
      end
   else if a > b then
      begin
      Result := 1;
      end
   else
      begin
      Result := 0;
      end;
end;

function CompareClusterServers(const a, b: string): integer;
var
   hostA, portA, hostB, portB: string;
   ipA, ipB: Int64;
   isIPA, isIPB: boolean;
begin
   SplitClusterServer(a, hostA, portA);
   SplitClusterServer(b, hostB, portB);
   isIPA := TryParseIPv4(hostA, ipA);
   isIPB := TryParseIPv4(hostB, ipB);

   if isIPA <> isIPB then
      begin
      (* Names first, then addresses. *)
      if isIPA then
         begin
         Result := 1;
         end
      else
         begin
         Result := -1;
         end;
      Exit;
      end;

   if isIPA then
      begin
      Result := CompareInt64(ipA, ipB);
      end
   else
      begin
      Result := UnicodeCompareText(hostA, hostB);
      end;
   if Result = 0 then
      begin
      Result := CompareInt64(PortRank(portA), PortRank(portB));
      end;
   if Result = 0 then
      begin
      Result := CompareNamesNoCase(Trim(a), Trim(b));
      end;
end;

function SortedOrder(const aKeys: array of string;
                     const aCompare: TTextCompare): TIndexOrder;
var
   i, j, held: integer;
begin
   SetLength(Result, Length(aKeys));
   for i := 0 to High(Result) do
      begin
      Result[i] := i;
      end;
   for i := 1 to High(Result) do
      begin
      held := Result[i];
      j := i - 1;
      (* Strictly greater moves: an equal key stays behind, which is what
        keeps the sort stable. *)
      while (j >= 0) and (aCompare(aKeys[Result[j]], aKeys[held]) > 0) do
         begin
         Result[j + 1] := Result[j];
         Dec(j);
         end;
      Result[j + 1] := held;
      end;
end;

procedure SortClusterServerLines(const aLines: TStrings);
var
   keys: array of string;
   order: TIndexOrder;
   sorted: TStringList;
   i: integer;
begin
   SetLength(keys, aLines.Count);
   for i := 0 to aLines.Count - 1 do
      begin
      keys[i] := aLines[i];
      end;
   order := SortedOrder(keys, @CompareClusterServers);
   sorted := TStringList.Create;
   try
      for i := 0 to High(order) do
         begin
         sorted.AddObject(aLines[order[i]], aLines.Objects[order[i]]);
         end;
      aLines.Assign(sorted);
   finally
      sorted.Free;
   end;
end;

end.
