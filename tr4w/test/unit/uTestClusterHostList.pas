unit uTestClusterHostList;

(* THE DX CLUSTER WINDOW'S SERVER DROP-DOWN (issue 415).

  Two defects, both in what the window offered and selected:

    1  ONE CLUSTER LISTED TWICE.  A defined cluster went in as
       'host:port  Name', then the current server went in as the bare
       'host:port', and the two were compared as whole strings.
    2  A CORRECTED ADDRESS COULD KEEP THE OLD ONE.  After the library was
       edited the previous combo text was put back whether or not anything was
       still using it, and TelnetConnect dials the combo text.

  The routines are a leaf so these cases can run without a form or a socket;
  every case below is a decision uTelnet used to make inline. *)

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TClusterHostListTests = class(TTestCase)
   protected
      procedure TestAddressIsTakenFromAnEntry;
      procedure TestPortDefaultsTo23;
      procedure TestAnUnusablePortIsTheDefault;
      procedure TestAddressesCompareWithoutCaseAndWithDefaultPort;
      procedure TestOneNamedClusterIsListedOnce;
      procedure TestTheCurrentServerWithADifferentSpellingIsNotAddedAgain;
      procedure TestACurrentServerNotInTheLibraryIsOffered;
      procedure TestNoLibraryAndNoServerIsEmpty;
      procedure TestSameAddressDifferentNamesBothStay;
      procedure TestTheActiveNameWinsAmongSharedAddresses;
      procedure TestAnIdenticalEntryIsListedOnce;
      procedure TestABlankDefinitionIsSkipped;
      procedure TestAnEditedAddressWhileDisconnectedSelectsTheNewServer;
      procedure TestAnEditedAddressWhileConnectedKeepsTheOldOne;
      procedure TestAnUnrelatedEditMovesNothing;
      procedure TestARenamedClusterIsFollowedByAddress;
      procedure TestNothingChosenSelectsTheCurrentServer;
      procedure TestConnectedToSomethingElseDoesNotKeepAnotherAddress;
      procedure TestNoCurrentServerAndNoChoiceSelectsNothing;
      procedure TestTheChosenEntryDecidesTheLogin;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils, uClusterHostList;

function One(const aText: string): TClusterHostEntries;
begin
   SetLength(Result, 1);
   Result[0] := aText;
end;

procedure TClusterHostListTests.TestAddressIsTakenFromAnEntry;
var
   host: string;
   port: integer;
begin
   BeginTest('TestAddressIsTakenFromAnEntry');
   CheckEquals('dxc.example.com:7300', ClusterEntryAddress('dxc.example.com:7300  Example Node'),
               'the address is everything before the first blank');
   CheckEquals('Example Node', ClusterEntryName('dxc.example.com:7300  Example Node'),
               'the name is the rest, trimmed');
   CheckEquals('', ClusterEntryName('dxc.example.com:7300'), 'a bare address has no name');
   CheckTrue(SplitClusterAddress('dxc.example.com:7300  Example Node', host, port),
             'an entry with a name splits');
   CheckEquals('dxc.example.com', host, 'host');
   CheckEquals(7300, port, 'port');
   CheckFalse(SplitClusterAddress('   ', host, port), 'a blank entry has no host');
   CheckFalse(SplitClusterAddress(':7300', host, port), 'a port with no host is no host');
end;

procedure TClusterHostListTests.TestPortDefaultsTo23;
var
   host: string;
   port: integer;
begin
   BeginTest('TestPortDefaultsTo23');
   CheckTrue(SplitClusterAddress('dxc.example.com', host, port), 'a bare host splits');
   CheckEquals('dxc.example.com', host, 'host');
   CheckEquals(23, port, 'no port is telnet');
end;

procedure TClusterHostListTests.TestAnUnusablePortIsTheDefault;
var
   host: string;
   port: integer;
begin
   BeginTest('TestAnUnusablePortIsTheDefault');
   SplitClusterAddress('h:abc', host, port);
   CheckEquals(23, port, 'text is not a port');
   SplitClusterAddress('h:99999', host, port);
   CheckEquals(23, port, 'too large is not a port');
   SplitClusterAddress('h:0', host, port);
   CheckEquals(23, port, 'zero is not a port');
   SplitClusterAddress('h:', host, port);
   CheckEquals(23, port, 'nothing after the colon is not a port');
   CheckEquals('h', host, 'the host survives a bad port');
end;

procedure TClusterHostListTests.TestAddressesCompareWithoutCaseAndWithDefaultPort;
begin
   BeginTest('TestAddressesCompareWithoutCaseAndWithDefaultPort');
   CheckTrue(SameClusterAddress('DXC.Example.com:7300', 'dxc.example.com:7300  Name'),
             'case is not a difference, a name is not part of the address');
   CheckTrue(SameClusterAddress('dxc.example.com', 'dxc.example.com:23'),
             'a missing port is the port the connect path dials');
   CheckFalse(SameClusterAddress('dxc.example.com:7300', 'dxc.example.com:7373'),
              'a different port is a different server');
   CheckFalse(SameClusterAddress('', ''), 'two blanks are not the same server');
end;

procedure TClusterHostListTests.TestOneNamedClusterIsListedOnce;
var
   entries: TClusterHostEntries;
   defined: integer;
begin
   BeginTest('TestOneNamedClusterIsListedOnce');
   (* THE REPORTED CASE: one defined cluster with a name, and it is also the
     current server, which TELNET SERVER holds as the bare address. *)
   entries := BuildClusterHostEntries(['dxc.example.com:7300'], ['Example'],
                                      'dxc.example.com:7300', defined);
   CheckEquals(1, Length(entries), 'one cluster is one entry');
   CheckEquals('dxc.example.com:7300  Example', entries[0], 'and it is the named one');
   CheckEquals(1, defined, 'one library entry');
end;

procedure TClusterHostListTests.TestTheCurrentServerWithADifferentSpellingIsNotAddedAgain;
var
   entries: TClusterHostEntries;
   defined: integer;
begin
   BeginTest('TestTheCurrentServerWithADifferentSpellingIsNotAddedAgain');
   entries := BuildClusterHostEntries(['dxc.example.com'], ['Example'],
                                      'DXC.EXAMPLE.COM:23', defined);
   CheckEquals(1, Length(entries), 'case and an explicit default port make no new entry');
end;

procedure TClusterHostListTests.TestACurrentServerNotInTheLibraryIsOffered;
var
   entries: TClusterHostEntries;
   defined: integer;
begin
   BeginTest('TestACurrentServerNotInTheLibraryIsOffered');
   entries := BuildClusterHostEntries(['a.example.com:7300'], ['A'],
                                      'b.example.com:7300', defined);
   CheckEquals(2, Length(entries), 'the library entry and the current server');
   CheckEquals('a.example.com:7300  A', entries[0], 'library first');
   CheckEquals('b.example.com:7300', entries[1], 'the current server, bare');
   CheckEquals(1, defined, 'the current server is not a library entry');
end;

procedure TClusterHostListTests.TestNoLibraryAndNoServerIsEmpty;
var
   entries: TClusterHostEntries;
   defined: integer;
begin
   BeginTest('TestNoLibraryAndNoServerIsEmpty');
   entries := BuildClusterHostEntries([], [], '   ', defined);
   CheckEquals(0, Length(entries), 'nothing to list');
   CheckEquals(0, defined, 'and the prompt belongs on screen');
   entries := BuildClusterHostEntries([], [], 'old.example.com:23', defined);
   CheckEquals(1, Length(entries), 'only a current server');
   CheckEquals(0, defined, 'which still leaves the prompt on screen');
end;

procedure TClusterHostListTests.TestSameAddressDifferentNamesBothStay;
var
   entries: TClusterHostEntries;
   defined: integer;
begin
   BeginTest('TestSameAddressDifferentNamesBothStay');
   entries := BuildClusterHostEntries(['dxc.example.com:7300', 'dxc.example.com:7300'],
                                      ['Primary login', 'Backup login'],
                                      'dxc.example.com:7300', defined);
   CheckEquals(2, Length(entries), 'two logins on one node are two choices');
   CheckEquals(2, defined, 'two library entries');
end;

procedure TClusterHostListTests.TestTheActiveNameWinsAmongSharedAddresses;
var
   entries: TClusterHostEntries;
   defined: integer;
begin
   BeginTest('TestTheActiveNameWinsAmongSharedAddresses');
   entries := BuildClusterHostEntries(['dxc.example.com:7300', 'dxc.example.com:7300'],
                                      ['Primary login', 'Backup login'],
                                      'dxc.example.com:7300', defined);
   CheckEquals(1, FindClusterEntry(entries, 'dxc.example.com:7300', 'Backup login'),
               'the active cluster is selected, not the first with that address');
   CheckEquals(0, FindClusterEntry(entries, 'dxc.example.com:7300', ''),
               'no active name falls back to the first');
   CheckEquals(0, FindClusterEntry(entries, 'dxc.example.com:7300', 'No such name'),
               'an unknown active name falls back to the first');
end;

procedure TClusterHostListTests.TestAnIdenticalEntryIsListedOnce;
var
   entries: TClusterHostEntries;
   defined: integer;
begin
   BeginTest('TestAnIdenticalEntryIsListedOnce');
   entries := BuildClusterHostEntries(['a.example.com:23', 'A.EXAMPLE.COM:23'],
                                      ['Same', 'same'], '', defined);
   CheckEquals(1, Length(entries), 'the same text without case is one entry');
end;

procedure TClusterHostListTests.TestABlankDefinitionIsSkipped;
var
   entries: TClusterHostEntries;
   defined: integer;
begin
   BeginTest('TestABlankDefinitionIsSkipped');
   entries := BuildClusterHostEntries(['', 'a.example.com:23'], ['Half entered', 'A'],
                                      '', defined);
   CheckEquals(1, Length(entries), 'a half-entered definition is not a choice');
   CheckEquals(1, defined, 'and does not count');
end;

procedure TClusterHostListTests.TestAnEditedAddressWhileDisconnectedSelectsTheNewServer;
var
   entries: TClusterHostEntries;
   defined, index: integer;
begin
   BeginTest('TestAnEditedAddressWhileDisconnectedSelectsTheNewServer');
   (* The operator corrected the address: the combo said the OLD one, the
     library and TELNET SERVER now hold the new one, and nothing is connected. *)
   entries := BuildClusterHostEntries(['new.example.com:7300'], ['Example'],
                                      'new.example.com:7300', defined);
   CheckTrue(DecideClusterSelection(entries, 'old.example.com:7300  Example',
                                    'new.example.com:7300', 'Example', '', index) = cskEntry,
             'the new server is selected');
   CheckEquals(0, index, 'the one entry');
end;

procedure TClusterHostListTests.TestAnEditedAddressWhileConnectedKeepsTheOldOne;
var
   entries: TClusterHostEntries;
   defined, index: integer;
begin
   BeginTest('TestAnEditedAddressWhileConnectedKeepsTheOldOne');
   entries := BuildClusterHostEntries(['new.example.com:7300'], ['Example'],
                                      'new.example.com:7300', defined);
   CheckTrue(DecideClusterSelection(entries, 'old.example.com:7300  Example',
                                    'new.example.com:7300', 'Example',
                                    'old.example.com:7300', index) = cskKeepChosen,
             'the live link is to the old address, so the combo keeps saying so');
   (* And once that link is down the same inputs, with nothing connected, pick
     the new server -- which is what releases a kept address. *)
   CheckTrue(DecideClusterSelection(entries, 'old.example.com:7300  Example',
                                    'new.example.com:7300', 'Example', '', index) = cskEntry,
             'link down: the new server');
end;

procedure TClusterHostListTests.TestAnUnrelatedEditMovesNothing;
var
   entries: TClusterHostEntries;
   defined, index: integer;
begin
   BeginTest('TestAnUnrelatedEditMovesNothing');
   entries := BuildClusterHostEntries(['a.example.com:7300', 'b.example.com:7300'],
                                      ['A', 'B'], 'a.example.com:7300', defined);
   CheckTrue(DecideClusterSelection(entries, 'b.example.com:7300  B',
                                    'a.example.com:7300', 'A', '', index) = cskEntry,
             'the operator chose B and B still exists');
   CheckEquals(1, index, 'B stays selected although A is the active cluster');
end;

procedure TClusterHostListTests.TestARenamedClusterIsFollowedByAddress;
var
   entries: TClusterHostEntries;
   defined, index: integer;
begin
   BeginTest('TestARenamedClusterIsFollowedByAddress');
   entries := BuildClusterHostEntries(['a.example.com:7300'], ['Renamed'],
                                      'a.example.com:7300', defined);
   CheckTrue(DecideClusterSelection(entries, 'a.example.com:7300  Old name',
                                    'a.example.com:7300', 'Renamed', '', index) = cskEntry,
             'same address, new name');
   CheckEquals(0, index, 'the renamed entry');
end;

procedure TClusterHostListTests.TestNothingChosenSelectsTheCurrentServer;
var
   entries: TClusterHostEntries;
   defined, index: integer;
begin
   BeginTest('TestNothingChosenSelectsTheCurrentServer');
   entries := BuildClusterHostEntries(['a.example.com:7300', 'dxc.example.com:7300'],
                                      ['A', 'DXC'], 'dxc.example.com:7300', defined);
   CheckTrue(DecideClusterSelection(entries, '', 'dxc.example.com:7300', 'DXC', '', index)
             = cskEntry, 'a first show selects the current server');
   CheckEquals(1, index, 'its named entry');
end;

procedure TClusterHostListTests.TestConnectedToSomethingElseDoesNotKeepAnotherAddress;
var
   entries: TClusterHostEntries;
   defined, index: integer;
begin
   BeginTest('TestConnectedToSomethingElseDoesNotKeepAnotherAddress');
   entries := BuildClusterHostEntries(['new.example.com:7300'], ['Example'],
                                      'new.example.com:7300', defined);
   CheckTrue(DecideClusterSelection(entries, 'old.example.com:7300',
                                    'new.example.com:7300', 'Example',
                                    'elsewhere.example.com:7300', index) = cskEntry,
             'only the address the link is up to is kept');
end;

procedure TClusterHostListTests.TestNoCurrentServerAndNoChoiceSelectsNothing;
var
   entries: TClusterHostEntries;
   index: integer;
begin
   BeginTest('TestNoCurrentServerAndNoChoiceSelectsNothing');
   entries := One('a.example.com:7300  A');
   CheckTrue(DecideClusterSelection(entries, '', '', '', '', index) = cskNothing,
             'no choice and no current server leaves the combo alone');
end;

procedure TClusterHostListTests.TestTheChosenEntryDecidesTheLogin;
const
   SERVERS: array[0..3] of string = ('one.example.com:7300', '127.0.0.1:7373',
                                     'two.example.com', 'one.example.com:7300');
   NAMES: array[0..3] of string = ('One', 'Local', 'Two', 'One again');
begin
   BeginTest('TestTheChosenEntryDecidesTheLogin');
   CheckEquals(1, ClusterForEntry(SERVERS, NAMES, '127.0.0.1:7373  Local', 'One'),
               'the chosen cluster, not the active one');
   CheckEquals(3, ClusterForEntry(SERVERS, NAMES, 'one.example.com:7300  One again', 'One'),
               'two logins on one node are told apart by name');
   CheckEquals(3, ClusterForEntry(SERVERS, NAMES, 'one.example.com:7300', 'One again'),
               'a bare address they share is the active one''s');
   CheckEquals(2, ClusterForEntry(SERVERS, NAMES, 'TWO.example.com:23', 'One'),
               'a typed address with a definition is that cluster');
   CheckEquals(-1, ClusterForEntry(SERVERS, NAMES, 'elsewhere.example.com:7300', 'One'),
               'an address with no definition borrows nobody''s login');
   CheckEquals(-1, ClusterForEntry([], [], 'one.example.com:7300', ''), 'no library');
end;

procedure TClusterHostListTests.RunAllTests;
begin
   TestAddressIsTakenFromAnEntry;
   TestPortDefaultsTo23;
   TestAnUnusablePortIsTheDefault;
   TestAddressesCompareWithoutCaseAndWithDefaultPort;
   TestOneNamedClusterIsListedOnce;
   TestTheCurrentServerWithADifferentSpellingIsNotAddedAgain;
   TestACurrentServerNotInTheLibraryIsOffered;
   TestNoLibraryAndNoServerIsEmpty;
   TestSameAddressDifferentNamesBothStay;
   TestTheActiveNameWinsAmongSharedAddresses;
   TestAnIdenticalEntryIsListedOnce;
   TestABlankDefinitionIsSkipped;
   TestAnEditedAddressWhileDisconnectedSelectsTheNewServer;
   TestAnEditedAddressWhileConnectedKeepsTheOldOne;
   TestAnUnrelatedEditMovesNothing;
   TestARenamedClusterIsFollowedByAddress;
   TestNothingChosenSelectsTheCurrentServer;
   TestConnectedToSomethingElseDoesNotKeepAnotherAddress;
   TestNoCurrentServerAndNoChoiceSelectsNothing;
   TestTheChosenEntryDecidesTheLogin;
end;

end.
