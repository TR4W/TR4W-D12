unit uTestClusterHostForm;
{$I ..\..\src\tr4w.inc}

(* THE DX CLUSTER WINDOW'S SERVER BOX, FILLED IN THE REAL FORM (issue 415).

  uTestClusterHostList pins the decisions as pure functions.  These cases fill
  the real window's combo box through uTelnet.ShowClusterHosts -- the code the
  window's show handler and Preferences' save both run -- and read back what an
  operator would see (the items) and what Connect would dial (the box's text
  through SplitClusterAddress, the one routine StartTelnetConnect asks).

  A REAL FORM WITH A HANDLE, NEVER SHOWN: the host-list routines are silent
  no-ops until the form has a handle (as the console's are), so each test first
  asserts the items came back before it believes anything else.

  NOT COVERED HERE: the "connected to the old address" half.  It needs a live
  link, and its decision is DecideClusterSelection's, pinned in
  uTestClusterHostList (TestAnEditedAddressWhileConnectedKeepsTheOldOne). *)

interface

uses
   uTR4WTestFramework;

type
   TClusterHostFormTests = class(TTestCase)
   protected
      procedure Test_OneNamedClusterIsOneItemAndSelected;
      procedure Test_ACurrentServerOutsideTheLibraryIsOffered;
      procedure Test_TwoLoginsOnOneAddressBothStayAndTheActiveOneIsSelected;
      procedure Test_AnEditedAddressWhileDisconnectedIsWhatConnectDials;
      procedure Test_AnUnrelatedEditLeavesTheChoiceAlone;
      procedure Test_AHandTypedHostSurvivesNothingButTheLink;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils, Forms,
   uSettingsModel,
   uClusterHostList,
   uTelnet,
   uTelnetForm;

var
   GSavedServer: string;

procedure MakeForm(const aServer: string);
begin
   if Application <> nil then
      begin
      Application.Initialize;
      end;
   GSavedServer := Settings.Telnet.Server;
   Settings.Telnet.Server := aServer;
   TR4WTelnetForm := TfrmTelnet.Create(nil);
   TR4WTelnetForm.cboHost.HandleNeeded;
end;

procedure DropForm;
begin
   FreeAndNil(TR4WTelnetForm);
   Settings.Telnet.Server := GSavedServer;
end;

(* What Connect would dial: host and port out of the box's text. *)
function DialledAddress: string;
var
   host: string;
   port: integer;
begin
   Result := '';
   if SplitClusterAddress(TelnetHostText, host, port) then
      begin
      Result := host + ':' + IntToStr(port);
      end;
end;

procedure TClusterHostFormTests.Test_OneNamedClusterIsOneItemAndSelected;
begin
   BeginTest('Cluster box: one named cluster is listed once and selected');
   MakeForm('dxc.example.com:7300');
   try
      ShowClusterHosts(['dxc.example.com:7300'], ['Main'], 'Main', '');
      CheckEquals(1, TR4WTelnetForm.cboHost.Items.Count,
                  'the cluster and the current server are one item');
      CheckEquals('dxc.example.com:7300  Main', TR4WTelnetForm.cboHost.Items[0],
                  'the named entry, not the bare address');
      CheckEquals('dxc.example.com:7300  Main', TelnetHostText, 'selected');
      CheckEquals('dxc.example.com:7300', DialledAddress, 'what Connect dials');
   finally
      DropForm;
   end;
end;

procedure TClusterHostFormTests.Test_ACurrentServerOutsideTheLibraryIsOffered;
begin
   BeginTest('Cluster box: a current server no cluster defines is offered, and selected');
   MakeForm('legacy.example.com:7000');
   try
      ShowClusterHosts(['dxc.example.com:7300'], ['Main'], 'Main', '');
      CheckEquals(2, TR4WTelnetForm.cboHost.Items.Count, 'the cluster and the bare server');
      CheckEquals('legacy.example.com:7000', TR4WTelnetForm.cboHost.Items[1], 'the bare entry');
      CheckEquals('legacy.example.com:7000', DialledAddress, 'the current server is chosen');
   finally
      DropForm;
   end;
end;

procedure TClusterHostFormTests.Test_TwoLoginsOnOneAddressBothStayAndTheActiveOneIsSelected;
begin
   BeginTest('Cluster box: two logins on one address both stay; the active one is selected');
   MakeForm('DXC.example.com:7300');
   try
      ShowClusterHosts(['dxc.example.com:7300', 'dxc.example.com:7300'],
                       ['Home', 'Contest'], 'Contest', '');
      CheckEquals(2, TR4WTelnetForm.cboHost.Items.Count, 'both definitions stay');
      CheckEquals('dxc.example.com:7300  Contest', TelnetHostText,
                  'the active cluster''s entry, not whichever came first');
      CheckEquals(1, ClusterForEntry(['dxc.example.com:7300', 'dxc.example.com:7300'],
                                     ['Home', 'Contest'], TelnetHostText, 'Contest'),
                  'and Connect takes that one''s login');
   finally
      DropForm;
   end;
end;

procedure TClusterHostFormTests.Test_AnEditedAddressWhileDisconnectedIsWhatConnectDials;
var
   shown: string;
begin
   BeginTest('Cluster box: after an address is edited, the box holds the NEW one');
   MakeForm('old.example.com:7300');
   try
      ShowClusterHosts(['old.example.com:7300'], ['Main'], 'Main', '');
      shown := TelnetHostText;
      CheckEquals('old.example.com:7300', DialledAddress, 'before the edit');

      (* Preferences' save: the active cluster's address is applied to TELNET
        SERVER, then the list is rebuilt with the box's old text as the choice. *)
      Settings.Telnet.Server := 'new.example.com:7300';
      ShowClusterHosts(['new.example.com:7300'], ['Main'], 'Main', shown);
      CheckEquals(1, TR4WTelnetForm.cboHost.Items.Count, 'the old address is gone from the list');
      CheckEquals('new.example.com:7300  Main', TelnetHostText, 'the new entry is selected');
      CheckEquals('new.example.com:7300', DialledAddress,
                  'Connect and every auto-reconnect dial the new address');
   finally
      DropForm;
   end;
end;

procedure TClusterHostFormTests.Test_AnUnrelatedEditLeavesTheChoiceAlone;
var
   shown: string;
begin
   BeginTest('Cluster box: editing another cluster moves nothing');
   MakeForm('a.example.com:23');
   try
      ShowClusterHosts(['a.example.com:23', 'b.example.com:23'], ['A', 'B'], 'A', '');
      TelnetSelectHostItem('b.example.com:23  B');
      shown := TelnetHostText;
      CheckEquals('b.example.com:23  B', shown, 'the operator chose B');

      ShowClusterHosts(['a.example.com:23', 'b.example.com:23', 'c.example.com:23'],
                       ['A renamed', 'B', 'C'], 'A renamed', shown);
      CheckEquals(3, TR4WTelnetForm.cboHost.Items.Count, 'the new cluster is there');
      CheckEquals('b.example.com:23  B', TelnetHostText, 'still B');
   finally
      DropForm;
   end;
end;

procedure TClusterHostFormTests.Test_AHandTypedHostSurvivesNothingButTheLink;
begin
   BeginTest('Cluster box: a typed host that is not in the library is replaced when nothing is up to it');
   MakeForm('a.example.com:23');
   try
      ShowClusterHosts(['a.example.com:23'], ['A'], 'A', '');
      TR4WTelnetForm.cboHost.Text := 'typed.example.com:7373';
      ShowClusterHosts(['a.example.com:23'], ['A'], 'A', TelnetHostText);
      CheckEquals('a.example.com:23  A', TelnetHostText,
                  'with no link to it, the current server is selected');
   finally
      DropForm;
   end;
end;

procedure TClusterHostFormTests.RunAllTests;
begin
   Test_OneNamedClusterIsOneItemAndSelected;
   Test_ACurrentServerOutsideTheLibraryIsOffered;
   Test_TwoLoginsOnOneAddressBothStayAndTheActiveOneIsSelected;
   Test_AnEditedAddressWhileDisconnectedIsWhatConnectDials;
   Test_AnUnrelatedEditLeavesTheChoiceAlone;
   Test_AHandTypedHostSurvivesNothingButTheLink;
end;

end.
