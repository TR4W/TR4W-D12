unit uTestListOrder;
{$I ..\..\src\tr4w.inc}

(*
  Unit tests for uListOrder (the order Preferences shows its radios, profiles
  and cluster servers in, NY4I 2026-12-14) and for the two fillers in
  uLCLFormHelpers that put a list into a control in that order and keep the
  chosen item by its TAG.

  The filler tests use the same calls RefreshRadioList and RefreshProfileCombo
  make (SortedOrder + FillTaggedListInOrder / FillTaggedComboInOrder), on real
  controls -- one of them with a window, so Items is the widget set's own list.
*)

interface

uses
   SysUtils, Classes, StdCtrls, Forms, uTR4WTestFramework;

type
   TListOrderTests = class(TTestCase)
   protected
      procedure Test_NamesSortCaseInsensitively;
      procedure Test_OctetsCompareAsNumbers;
      procedure Test_NamesComeBeforeAddresses;
      procedure Test_PortBreaksAHostTie;
      procedure Test_AMalformedAddressIsAName;
      procedure Test_ADescriptionAfterTheAddressIsIgnored;
      procedure Test_SortedOrderIsStable;
      procedure Test_ClusterLinesSortInPlace;
      procedure Test_ARadioListKeepsTheSelectedRadio;
      procedure Test_ANewRadioIsSelectedInItsSortedPlace;
      procedure Test_ARemovedRadioLeavesARowSelected;
      procedure Test_AProfileComboKeepsTheActiveProfile;
      procedure Test_WithHandle_TheSortedListKeepsItsTags;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   uSearchBox,
   uListOrder,
   uLCLFormHelpers;

(* The tag of one row, read through the public helper. *)
function TagOfListRow(const aList: TListBox; const aRow: integer): string;
begin
   aList.ItemIndex := aRow;
   Result := SelectedListTag(aList);
end;

function Before(const a, b: string): boolean;
begin
   Result := CompareClusterServers(a, b) < 0;
end;

procedure TListOrderTests.Test_NamesSortCaseInsensitively;
begin
   BeginTest('Host names sort case-insensitively');
   CheckTrue(Before('AB7AA.no-ip.org', 'dxc.ham.hr:7300'), 'A before d');
   CheckTrue(Before('dxc.ham.hr:7300', 'Foc.dj1yfk.de:7300'), 'd before F');
   CheckTrue(CompareNamesNoCase('k4d-278', 'K4D-300') < 0, 'radio names ignore case');
   CheckTrue(CompareNamesNoCase('7100-18V', 'K4D-278') < 0, 'a digit sorts before a letter');
end;

procedure TListOrderTests.Test_OctetsCompareAsNumbers;
var
   v: Int64;
begin
   BeginTest('An IPv4 host compares by its four numbers, never as text');
   CheckTrue(Before('9.1.1.1:7300', '10.1.1.1:7300'), '9 before 10');
   CheckTrue(Before('10.1.1.1:7300', '100.1.1.1:7300'), '10 before 100');
   CheckTrue(Before('192.168.73.9:7300', '192.168.73.108:7300'), '.9 before .108');
   CheckTrue(Before('62.150.41.82:8000', '104.128.238.234:7300'), '62 before 104');
   CheckTrue(TryParseIPv4('192.168.73.108', v), 'a plain address parses');
   CheckTrue(v = Int64($C0A8496C), 'the address as one number');
end;

procedure TListOrderTests.Test_NamesComeBeforeAddresses;
begin
   BeginTest('Every host name sorts before every IPv4 address');
   CheckTrue(Before('zz.example.net', '1.1.1.1'), 'a late name still before an address');
   CheckFalse(Before('1.1.1.1', 'aa.example.net'), 'an address never before a name');
end;

procedure TListOrderTests.Test_PortBreaksAHostTie;
begin
   BeginTest('A tie on the host is broken by the port as a number');
   CheckTrue(Before('dxc.example.net:800', 'dxc.example.net:7300'), '800 before 7300');
   CheckTrue(Before('dxc.example.net', 'dxc.example.net:23'), 'no port before a port');
   CheckTrue(Before('10.0.0.1:800', '10.0.0.1:7300'), 'the same on an address');
   CheckEquals(0, CompareClusterServers('a.net:23', 'a.net:23'), 'equal lines are equal');
end;

procedure TListOrderTests.Test_AMalformedAddressIsAName;
var
   v: Int64;
begin
   BeginTest('A dotted host that is not a valid IPv4 address sorts as a name');
   CheckFalse(TryParseIPv4('300.1.1.1', v), 'an octet over 255');
   CheckFalse(TryParseIPv4('1.2.3', v), 'three parts');
   CheckFalse(TryParseIPv4('1.2.3.4.5', v), 'five parts');
   CheckFalse(TryParseIPv4('1..2.3', v), 'an empty part');
   CheckFalse(TryParseIPv4('1.2.3.0004', v), 'a four-digit part');
   CheckFalse(TryParseIPv4('', v), 'empty');
   CheckTrue(TryParseIPv4('0.0.0.0', v), 'zeros are an address');
   (* As names they sort among the names, before any real address. *)
   CheckTrue(Before('300.1.1.1:7300', '1.1.1.1:7300'), '300.1.1.1 is a name');
   CheckTrue(Before('1.2.3:7300', '1.1.1.1:7300'), '1.2.3 is a name');
   CheckTrue(Before('1.2.3:7300', 'aa.example.net'), 'and sorts by its text among names');
end;

procedure TListOrderTests.Test_ADescriptionAfterTheAddressIsIgnored;
begin
   BeginTest('A TRCLUSTER.DAT description after the address does not move the row');
   CheckTrue(Before('9.9.9.9:23  Some Node', '10.0.0.1:23'), 'the address decides');
   CheckTrue(Before('  b.example.net  ', 'c.example.net'), 'surrounding blanks ignored');
end;

(* Only the first character counts, so keys sharing it tie. *)
function CompareFirstLetter(const a, b: string): integer;
begin
   Result := Ord(a[1]) - Ord(b[1]);
end;

procedure TListOrderTests.Test_SortedOrderIsStable;
var
   order: TIndexOrder;
begin
   BeginTest('SortedOrder is a stable permutation');
   (* CompareFirstLetter makes 'b1' and 'b2' (and 'a1' and 'a2') TIES, so the
     only thing that orders them is stability: each keeps its input order. A
     case tiebreak cannot be pinned here -- which case comes first is the
     platform's collation (lowercase first on Windows). *)
   order := SortedOrder(['b1', 'a1', 'b2', 'a2'], @CompareFirstLetter);
   CheckEquals(4, Length(order));
   CheckEquals(1, order[0], 'a1 first');
   CheckEquals(3, order[1], 'a2 after a1, as given');
   CheckEquals(0, order[2], 'b1');
   CheckEquals(2, order[3], 'b2 after b1, as given');
   order := SortedOrder(['b', 'A', 'c'], @CompareNamesNoCase);
   CheckEquals(1, order[0], 'case is ignored: A first');
   CheckEquals(0, order[1], 'then b');
   CheckEquals(2, order[2], 'then c');
   order := SortedOrder([], @CompareNamesNoCase);
   CheckEquals(0, Length(order), 'an empty list');
end;

procedure TListOrderTests.Test_ClusterLinesSortInPlace;
var
   lines: TStringList;
begin
   BeginTest('A directory sorts names, then addresses by number');
   lines := TStringList.Create;
   try
      lines.Add('telnet.reversebeacon.net:7000');
      lines.Add('192.168.73.108:7300');
      lines.Add('foc.dj1yfk.de:7300');
      lines.Add('10.0.0.5:7300');
      lines.Add('192.168.73.9:7300');
      lines.Add('9.0.0.1:23');
      lines.Add('AB7AA.no-ip.org');
      SortClusterServerLines(lines);
      CheckEquals(7, lines.Count);
      CheckEquals('AB7AA.no-ip.org', lines[0]);
      CheckEquals('foc.dj1yfk.de:7300', lines[1]);
      CheckEquals('telnet.reversebeacon.net:7000', lines[2]);
      CheckEquals('9.0.0.1:23', lines[3]);
      CheckEquals('10.0.0.5:7300', lines[4]);
      CheckEquals('192.168.73.9:7300', lines[5]);
      CheckEquals('192.168.73.108:7300', lines[6]);
   finally
      lines.Free;
   end;
end;

(* The rows of NY4I's own radio list, in the store's (insertion) order. *)
const
   RADIO_TEXTS: array[0..2] of string = (
      'K4D-278 [192.168.73.108:9200]',
      '7100-18V [COM18 @ 19200]',
      'IC-9700 [COM7 @ 19200]');
   RADIO_NAMES: array[0..2] of string = ('K4D-278', '7100-18V', 'IC-9700');

procedure FillRadios(const aList: TListBox; const aKeep: string;
                     const aFallback: integer);
begin
   FillTaggedListInOrder(aList, RADIO_TEXTS, RADIO_NAMES,
                         SortedOrder(RADIO_NAMES, @CompareNamesNoCase),
                         aKeep, aFallback);
end;

procedure TListOrderTests.Test_ARadioListKeepsTheSelectedRadio;
var
   l: TListBox;
begin
   BeginTest('The radio list is sorted by name and keeps the radio, not the row');
   l := TListBox.Create(nil);
   try
      FillRadios(l, '', 0);
      CheckEquals(3, l.Items.Count);
      CheckEquals('7100-18V', TagOfListRow(l, 0));
      CheckEquals('IC-9700', TagOfListRow(l, 1));
      CheckEquals('K4D-278', TagOfListRow(l, 2));
      (* K4D-278 was the store's first radio: row 0 by index, row 2 sorted. *)
      FillRadios(l, 'K4D-278', 0);
      CheckEquals(2, l.ItemIndex, 'the kept radio, wherever it sorted');
      CheckEquals('K4D-278', SelectedListTag(l));
      (* A refill keeps it again. *)
      FillRadios(l, SelectedListTag(l), l.ItemIndex);
      CheckEquals('K4D-278', SelectedListTag(l));
   finally
      l.Free;
   end;
end;

procedure TListOrderTests.Test_ANewRadioIsSelectedInItsSortedPlace;
const
   TEXTS: array[0..3] of string = (
      'K4D-278 [192.168.73.108:9200]', '7100-18V [COM18 @ 19200]',
      'IC-9700 [COM7 @ 19200]', 'FT-991A [COM3 @ 38400]');
   NAMES: array[0..3] of string = ('K4D-278', '7100-18V', 'IC-9700', 'FT-991A');
var
   l: TListBox;
begin
   BeginTest('A radio added last in the store is selected where its name sorts');
   l := TListBox.Create(nil);
   try
      FillRadios(l, 'K4D-278', 0);
      FillTaggedListInOrder(l, TEXTS, NAMES,
                            SortedOrder(NAMES, @CompareNamesNoCase),
                            'FT-991A', l.ItemIndex);
      CheckEquals(4, l.Items.Count);
      CheckEquals(1, l.ItemIndex, 'FT-991A sorts second');
      CheckEquals('FT-991A', SelectedListTag(l));
   finally
      l.Free;
   end;
end;

procedure TListOrderTests.Test_ARemovedRadioLeavesARowSelected;
const
   TEXTS: array[0..1] of string = ('7100-18V [COM18 @ 19200]', 'IC-9700 [COM7 @ 19200]');
   NAMES: array[0..1] of string = ('7100-18V', 'IC-9700');
var
   l: TListBox;
begin
   BeginTest('Removing the selected radio keeps a row selected, clamped');
   l := TListBox.Create(nil);
   try
      FillRadios(l, 'K4D-278', 0);
      CheckEquals(2, l.ItemIndex);
      FillTaggedListInOrder(l, TEXTS, NAMES,
                            SortedOrder(NAMES, @CompareNamesNoCase),
                            SelectedListTag(l), l.ItemIndex);
      CheckEquals(1, l.ItemIndex, 'the old row, clamped to the shorter list');
      FillTaggedListInOrder(l, [], [], [], 'IC-9700', 0);
      CheckEquals(0, l.Items.Count, 'an empty store gives an empty list');
   finally
      l.Free;
   end;
end;

procedure TListOrderTests.Test_AProfileComboKeepsTheActiveProfile;
const
   NAMES: array[0..2] of string = ('testSave', 'K4 SO1R', '9700/7100');
var
   c: TSearchBox;
begin
   BeginTest('The profile combo is sorted and keeps the active profile');
   c := TSearchBox.Create(nil);
   try
      FillTaggedComboInOrder(c, NAMES, NAMES,
                             SortedOrder(NAMES, @CompareNamesNoCase), 'testSave');
      CheckEquals(3, c.Items.Count);
      CheckEquals('9700/7100', c.Items[0]);
      CheckEquals('K4 SO1R', c.Items[1]);
      CheckEquals('testSave', c.Items[2]);
      CheckEquals('testSave', SelectedTag(c), 'the active profile stays selected');
      CheckEquals(2, c.ItemIndex);
   finally
      c.Free;
   end;
end;

procedure TListOrderTests.Test_WithHandle_TheSortedListKeepsItsTags;
var
   f: TForm;
   l: TListBox;
begin
   BeginTest('With a window, the sorted rows carry their own tags');
   if Application <> nil then
      begin
      Application.Initialize;
      end;
   f := TForm.CreateNew(nil);
   try
      f.SetBounds(-10000, -10000, 320, 240);
      l := TListBox.Create(f);
      l.Parent := f;
      l.HandleNeeded;
      FillRadios(l, 'IC-9700', 0);
      CheckEquals(1, l.ItemIndex);
      CheckEquals('IC-9700', SelectedListTag(l));
      CheckEquals('IC-9700 [COM7 @ 19200]', l.Items[l.ItemIndex]);
      FillRadios(l, SelectedListTag(l), l.ItemIndex);
      CheckEquals('IC-9700', SelectedListTag(l), 'kept across a refill');
   finally
      f.Free;
   end;
end;

procedure TListOrderTests.RunAllTests;
begin
   Test_NamesSortCaseInsensitively;
   Test_OctetsCompareAsNumbers;
   Test_NamesComeBeforeAddresses;
   Test_PortBreaksAHostTie;
   Test_AMalformedAddressIsAName;
   Test_ADescriptionAfterTheAddressIsIgnored;
   Test_SortedOrderIsStable;
   Test_ClusterLinesSortInPlace;
   Test_ARadioListKeepsTheSelectedRadio;
   Test_ANewRadioIsSelectedInItsSortedPlace;
   Test_ARemovedRadioLeavesARowSelected;
   Test_AProfileComboKeepsTheActiveProfile;
   Test_WithHandle_TheSortedListKeepsItsTags;
end;

end.
