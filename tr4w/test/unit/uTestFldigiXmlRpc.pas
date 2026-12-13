unit uTestFldigiXmlRpc;
{$I ..\..\src\tr4w.inc}

(*
  THE FLDIGI XML-RPC CLIENT (issue 460, stage 4), pure and with a fake
  transport: no socket, no fldigi.

  THE CANNED RESPONSES ARE CONSTRUCTED, NOT CAPTURED.  They follow what fldigi's
  server writes (src/xmlrpcpp/XmlRpcServer.cpp:492-531: an XML declaration,
  <methodResponse><params><param> and one value; a fault is a struct with
  faultCode and faultString; HTTP/1.1 200 OK with "Content-length").  A capture
  from a running fldigi belongs beside these once docs/BENCH_QUEUE.md has one.
*)

interface

uses
   SysUtils, Classes, uTR4WTestFramework, uFldigiXmlRpc;

type
   TFldigiXmlRpcTests = class(TTestCase)
   private
      FReply:   RawByteString;       // what the fake transport answers
      FFail:    boolean;             // the fake transport reports a dead link
      FSeen:    RawByteString;       // the last request the fake transport saw
      function Fake(const aRequest: RawByteString; out aResponse: RawByteString;
                    out aError: string): boolean;
   protected
      procedure Test_EscapeAmpLtGt;
      procedure Test_ControlCharacterGoesAsBase64;
      procedure Test_GoldenCallNoParams;
      procedure Test_GoldenCallWithParams;
      procedure Test_Base64RoundTripAndStrict;
      procedure Test_FrameRequest;
      procedure Test_ParseHttp;
      procedure Test_ParseScalars;
      procedure Test_ParseBytesAndArray;
      procedure Test_ParseFault;
      procedure Test_ParseMalformed;
      procedure Test_TrxState;
      procedure Test_ClientAgainstFake;
   public
      procedure RunAllTests; override;
   end;

implementation

(* A whole methodResponse around one <value>. *)
function Response(const aValueXml: string): string;
begin
   Result := '<?xml version="1.0"?>' + #13#10 +
             '<methodResponse><params><param>' + #13#10 + #9 +
             aValueXml + #13#10 +
             '</param></params></methodResponse>' + #13#10;
end;

function Parse(const aXml: string; aResult: TFldigiResult): TFldigiOutcome;
begin
   Result := FldigiParseResponse(aXml, aResult);
end;

function HttpReply(const aBody: string; aStatusLine: string = 'HTTP/1.1 200 OK'): RawByteString;
var
   body: RawByteString;
begin
   body := UTF8Encode(aBody);
   Result := UTF8Encode(aStatusLine + #13#10 + 'Server: XMLRPC++ 0.7' + #13#10 +
                        'Content-Type: text/xml' + #13#10 +
                        'Content-length: ' + IntToStr(Length(body)) + #13#10 + #13#10) + body;
end;

function TFldigiXmlRpcTests.Fake(const aRequest: RawByteString;
                                 out aResponse: RawByteString; out aError: string): boolean;
begin
   FSeen := aRequest;
   aResponse := FReply;
   aError := '';
   Result := not FFail;
   if FFail then
      begin
      aError := 'connection refused';
      end;
end;

procedure TFldigiXmlRpcTests.Test_EscapeAmpLtGt;
begin
   BeginTest('Test_EscapeAmpLtGt');
   CheckEquals('a &amp; b &lt;c&gt;', FldigiEscape('a & b <c>'), 'the three');
   CheckEquals('&amp;lt;', FldigiEscape('&lt;'), 'an entity is escaped, not passed through');
   CheckEquals('CQ CQ de NY4I', FldigiEscape('CQ CQ de NY4I'), 'plain text unchanged');
   CheckEquals('<value><string>1 &lt; 2</string></value>', FldigiStringParam('1 < 2'), 'a string param');
end;

procedure TFldigiXmlRpcTests.Test_ControlCharacterGoesAsBase64;
var
   call: string;
begin
   BeginTest('Test_ControlCharacterGoesAsBase64');
   CheckTrue(FldigiTextCarriable('line one' + #13#10 + #9 + 'tab'), 'TAB CR LF can be written');
   CheckFalse(FldigiTextCarriable('a' + #1 + 'b'), 'SOH cannot');
   CheckFalse(FldigiTextCarriable('a' + #27 + 'b'), 'ESC cannot');

   call := FldigiBuildAddTxCall('CQ & <CQ>');
   CheckTrue(Pos('<methodName>text.add_tx</methodName>', call) > 0, 'a plain text uses add_tx: ' + call);
   CheckTrue(Pos('CQ &amp; &lt;CQ&gt;', call) > 0, 'and is escaped: ' + call);

   call := FldigiBuildAddTxCall('A' + #3 + 'B');
   CheckTrue(Pos('<methodName>text.add_tx_bytes</methodName>', call) > 0, 'a control character uses add_tx_bytes: ' + call);
   CheckTrue(Pos('<base64>QQNC</base64>', call) > 0, 'A ETX B is QQNC: ' + call);
end;

procedure TFldigiXmlRpcTests.Test_GoldenCallNoParams;
begin
   BeginTest('Test_GoldenCallNoParams');
   CheckEquals('<?xml version="1.0"?>' + #13#10 +
               '<methodCall><methodName>main.tx</methodName>' + #13#10 +
               '<params></params>' + #13#10 +
               '</methodCall>' + #13#10,
               FldigiBuildCall('main.tx', []), 'main.tx');
end;

procedure TFldigiXmlRpcTests.Test_GoldenCallWithParams;
begin
   BeginTest('Test_GoldenCallWithParams');
   CheckEquals('<?xml version="1.0"?>' + #13#10 +
               '<methodCall><methodName>modem.set_by_name</methodName>' + #13#10 +
               '<params>' + #13#10 +
               '<param><value><string>BPSK31</string></value></param>' + #13#10 +
               '</params>' + #13#10 +
               '</methodCall>' + #13#10,
               FldigiBuildCall('modem.set_by_name', [FldigiStringParam('BPSK31')]), 'set_by_name');
   CheckEquals('<value><i4>1500</i4></value>', FldigiIntParam(1500), 'int param');
   CheckEquals('<value><i4>-5</i4></value>', FldigiIntParam(-5), 'negative int param');
end;

procedure TFldigiXmlRpcTests.Test_Base64RoundTripAndStrict;
var
   bytes: RawByteString;
begin
   BeginTest('Test_Base64RoundTripAndStrict');
   CheckEquals('', FldigiBase64Encode(''), 'empty');
   CheckEquals('Zg==', FldigiBase64Encode('f'), 'f');
   CheckEquals('Zm8=', FldigiBase64Encode('fo'), 'fo');
   CheckEquals('Zm9v', FldigiBase64Encode('foo'), 'foo');
   CheckEquals('Zm9vYg==', FldigiBase64Encode('foob'), 'foob');
   CheckTrue(FldigiBase64Decode('Zm9v' + #13#10 + 'Yg==', bytes), 'whitespace is ignored');
   CheckEquals('foob', UTF8Decode(bytes), 'decoded');
   CheckFalse(FldigiBase64Decode('Zm9', bytes), 'length not a multiple of four');
   CheckFalse(FldigiBase64Decode('Zm9!', bytes), 'a character outside the alphabet');
   CheckFalse(FldigiBase64Decode('Zg==Zg==', bytes), 'padding in the middle');
   CheckFalse(FldigiBase64Decode('=AAA', bytes), 'padding first');
end;

procedure TFldigiXmlRpcTests.Test_FrameRequest;
var
   framed: RawByteString;
   body: string;
begin
   BeginTest('Test_FrameRequest');
   body := '<x>' + WideChar($00E9) + '</x>';        // e acute: 2 bytes in UTF-8
   framed := FldigiFrameRequest(body, '127.0.0.1', 7362);
   CheckEquals('POST /RPC2 HTTP/1.1' + #13#10 +
               'User-Agent: TR4W' + #13#10 +
               'Host: 127.0.0.1:7362' + #13#10 +
               'Connection: close' + #13#10 +
               'Content-Type: text/xml' + #13#10 +
               'Content-length: 9' + #13#10 + #13#10,
               UTF8Decode(Copy(framed, 1, Length(framed) - 9)),
               'header: Content-length is the BYTE count (9), not 8 characters');
end;

procedure TFldigiXmlRpcTests.Test_ParseHttp;
var
   status: integer;
   body: string;
   raw: RawByteString;
begin
   BeginTest('Test_ParseHttp');
   raw := HttpReply('<ok/>');
   CheckTrue(FldigiParseHttpResponse(raw, status, body) = hpComplete, 'complete');
   CheckEquals(200, status, 'status');
   CheckEquals('<ok/>', body, 'body');

   CheckTrue(FldigiParseHttpResponse(Copy(raw, 1, Length(raw) - 2), status, body) = hpIncomplete,
             'body short by two bytes');
   CheckTrue(FldigiParseHttpResponse('HTTP/1.1 200 OK' + #13#10 + 'Content-length: 5', status, body) = hpIncomplete,
             'header not finished');
   CheckTrue(FldigiParseHttpResponse(raw + 'trailing', status, body) = hpComplete, 'extra bytes ignored');
   CheckEquals('<ok/>', body, 'and not in the body');

   raw := HttpReply('x', 'HTTP/1.1 500 Internal Server Error');
   CheckTrue(FldigiParseHttpResponse(raw, status, body) = hpComplete, 'a 500 is still a complete reply');
   CheckEquals(500, status, 'its status');

   CheckTrue(FldigiParseHttpResponse('GARBAGE' + #13#10 + 'Content-length: 1' + #13#10 + #13#10 + 'x',
             status, body) = hpMalformed, 'not HTTP');
   CheckTrue(FldigiParseHttpResponse('HTTP/1.1 200 OK' + #13#10 + #13#10 + 'x', status, body) = hpMalformed,
             'no Content-length');
   CheckTrue(FldigiParseHttpResponse('HTTP/1.1 200 OK' + #13#10 + 'Content-length: abc' + #13#10 + #13#10,
             status, body) = hpMalformed, 'Content-length not a number');
   CheckTrue(FldigiParseHttpResponse('HTTP/1.1 200 OK' + #13#10 + 'content-LENGTH: 1' + #13#10 + #13#10 + 'x',
             status, body) = hpComplete, 'the header name is case-insensitive');
end;

procedure TFldigiXmlRpcTests.Test_ParseScalars;
var
   r: TFldigiResult;
begin
   BeginTest('Test_ParseScalars');
   r := TFldigiResult.Create;
   try
      CheckTrue(Parse(Response('<value><string>BPSK31</string></value>'), r) = foValue, 'string outcome');
      CheckTrue(r.Kind = fvString, 'string kind');
      CheckEquals('BPSK31', r.Text, 'string text');

      CheckTrue(Parse(Response('<value>fldigi 4.2</value>'), r) = foValue, 'untyped outcome');
      CheckTrue(r.Kind = fvString, 'untyped is a string');
      CheckEquals('fldigi 4.2', r.Text, 'untyped text');

      CheckTrue(Parse(Response('<value><string>1 &lt; 2 &amp; 3 &gt; 2</string></value>'), r) = foValue, 'entities');
      CheckEquals('1 < 2 & 3 > 2', r.Text, 'entities decoded');

      CheckTrue(Parse(Response('<value><i4>1500</i4></value>'), r) = foValue, 'i4');
      CheckTrue(r.Kind = fvInt, 'i4 kind');
      CheckEquals(1500, Integer(r.IntValue), 'i4 value');

      CheckTrue(Parse(Response('<value><int> -7 </int></value>'), r) = foValue, 'int with spaces');
      CheckEquals(-7, Integer(r.IntValue), 'int value');

      CheckTrue(Parse(Response('<value><double>7070.5</double></value>'), r) = foValue, 'double');
      CheckTrue(r.Kind = fvDouble, 'double kind');
      CheckTrue(Abs(r.FloatValue - 7070.5) < 0.0001, 'double value');

      CheckTrue(Parse(Response('<value><boolean>1</boolean></value>'), r) = foValue, 'boolean');
      CheckTrue(r.Kind = fvBoolean, 'boolean kind');
      CheckTrue(r.BoolValue, 'boolean true');
      CheckTrue(Parse(Response('<value><boolean>0</boolean></value>'), r) = foValue, 'boolean 0');
      CheckFalse(r.BoolValue, 'boolean false');

      CheckTrue(Parse(Response('<value><nil/></value>'), r) = foValue, 'nil');
      CheckTrue(r.Kind = fvNil, 'nil kind');
      (* fldigi's real "no value", read off the wire: <value></value>.  The parser
        reads it as an empty string; the CLIENT turns that into nil when a nil
        is expected (see the n:n call test below). *)
      CheckTrue(Parse(Response('<value></value>'), r) = foValue, 'fldigi empty value is a value');
      CheckTrue(r.Kind = fvString, 'fldigi empty value parses as an empty string');
      CheckEquals('', r.Text, 'and it is empty');
      CheckTrue(Parse(Response('<value><string/></value>'), r) = foValue, 'empty string element');
      CheckEquals('', r.Text, 'empty text');
   finally
      r.Free;
   end;
end;

procedure TFldigiXmlRpcTests.Test_ParseBytesAndArray;
var
   r: TFldigiResult;
begin
   BeginTest('Test_ParseBytesAndArray');
   r := TFldigiResult.Create;
   try
      CheckTrue(Parse(Response('<value><base64>Q1EgQ1E=</base64></value>'), r) = foValue, 'base64');
      CheckTrue(r.Kind = fvBytes, 'bytes kind');
      CheckEquals('CQ CQ', UTF8Decode(r.Bytes), 'bytes value');

      CheckTrue(Parse(Response('<value><base64></base64></value>'), r) = foValue, 'empty base64');
      CheckEquals(0, Length(r.Bytes), 'no bytes');

      CheckTrue(Parse(Response('<value><array><data>' + #13#10 +
                 '<value><string>BPSK31</string></value>' + #13#10 +
                 '<value><i4>2</i4></value></data></array></value>'), r) = foValue, 'array');
      CheckTrue(r.Kind = fvArray, 'array kind');
      CheckEquals(2, r.Items.Count, 'two items');
      CheckEquals('BPSK31', r.Items[0], 'first');
      CheckEquals('2', r.Items[1], 'second');

      CheckTrue(Parse(Response('<value><array><data></data></array></value>'), r) = foValue, 'empty array');
      CheckEquals(0, r.Items.Count, 'no items');

      CheckTrue(Parse(Response('<value><array><data><value><array><data></data></array></value></data></array></value>'), r) = foMalformed,
                'an array inside an array');
      CheckTrue(Parse(Response('<value><struct><member><name>a</name><value><i4>1</i4></value></member></struct></value>'), r) = foMalformed,
                'a struct is not supported');
   finally
      r.Free;
   end;
end;

procedure TFldigiXmlRpcTests.Test_ParseFault;
var
   r: TFldigiResult;
begin
   BeginTest('Test_ParseFault');
   r := TFldigiResult.Create;
   try
      CheckTrue(Parse('<?xml version="1.0"?>' + #13#10 +
                '<methodResponse><fault>' + #13#10 + #9 +
                '<value><struct>' +
                '<member><name>faultCode</name><value><i4>-1</i4></value></member>' +
                '<member><name>faultString</name><value><string>Method &lt;x&gt; does not exist</string></value></member>' +
                '</struct></value>' + #13#10 +
                '</fault></methodResponse>' + #13#10, r) = foFault, 'fault outcome');
      CheckEquals(-1, Integer(r.FaultCode), 'code');
      CheckEquals('Method <x> does not exist', r.FaultText, 'text');

      CheckTrue(Parse('<methodResponse><fault><value><struct>' +
                '<member><name>faultCode</name><value><i4>1</i4></value></member>' +
                '</struct></value></fault></methodResponse>', r) = foMalformed, 'a fault without faultString');
      CheckTrue(Parse('<methodResponse><fault><value><struct>' +
                '<member><name>faultCode</name><value><string>x</string></value></member>' +
                '<member><name>faultString</name><value><string>y</string></value></member>' +
                '</struct></value></fault></methodResponse>', r) = foMalformed, 'faultCode of the wrong type');
   finally
      r.Free;
   end;
end;

procedure TFldigiXmlRpcTests.Test_ParseMalformed;
var
   r: TFldigiResult;
   i: integer;
   long: string;
begin
   BeginTest('Test_ParseMalformed');
   r := TFldigiResult.Create;
   try
      CheckTrue(Parse('', r) = foMalformed, 'empty');
      CheckTrue(r.Error <> '', 'and says why');
      CheckTrue(Parse('not xml at all', r) = foMalformed, 'text');
      CheckTrue(Parse('<methodResponse>', r) = foMalformed, 'truncated');
      CheckTrue(Parse('<methodResponse><params><param><value><i4>12', r) = foMalformed, 'truncated mid value');
      CheckTrue(Parse(Response('<value><i4>abc</i4></value>'), r) = foMalformed, 'i4 not a number');
      CheckTrue(Parse(Response('<value><i4></i4></value>'), r) = foMalformed, 'i4 empty');
      CheckTrue(Parse(Response('<value><i4>99999999999999999999</i4></value>'), r) = foMalformed, 'i4 overflows 64 bits');
      CheckTrue(Parse(Response('<value><boolean>yes</boolean></value>'), r) = foMalformed, 'boolean spelled yes');
      CheckTrue(Parse(Response('<value><double>x</double></value>'), r) = foMalformed, 'double not a number');
      CheckTrue(Parse(Response('<value><base64>@@@@</base64></value>'), r) = foMalformed, 'bad base64');
      CheckTrue(Parse(Response('<value><string>a &bogus; b</string></value>'), r) = foMalformed, 'unknown entity');
      CheckTrue(Parse(Response('<value><string>a &#1; b</string></value>'), r) = foMalformed, 'a character reference XML cannot carry');
      CheckTrue(Parse(Response('<value><string>x</i4></value>'), r) = foMalformed, 'mismatched close tag');
      CheckTrue(Parse(Response('<value>text<i4>1</i4></value>'), r) = foMalformed, 'text beside a typed value');
      CheckTrue(Parse(Response('<value><fancy>1</fancy></value>'), r) = foMalformed, 'unknown type');
      CheckTrue(Parse(Response('<value><i4>1</i4></value>') + 'junk', r) = foMalformed, 'data after the end');
      CheckTrue(Parse('<methodCall><methodName>x</methodName></methodCall>', r) = foMalformed, 'a methodCall is not a response');
      CheckTrue(Parse('<methodResponse><params></params></methodResponse>', r) = foMalformed, 'no param');
      CheckTrue(r.Kind = fvNone, 'a malformed parse leaves no value behind');

      long := '<methodResponse><params><param><value><string>';
      for i := 1 to 2000 do
         begin
         long := long + '<<<<<<<<<<';
         end;
      CheckTrue(Parse(long, r) = foMalformed, 'a hostile body is an error, not an exception');
   finally
      r.Free;
   end;
end;

procedure TFldigiXmlRpcTests.Test_TrxState;
begin
   BeginTest('Test_TrxState');
   CheckTrue(FldigiParseTrxState('TX') = ftsTX, 'TX');
   CheckTrue(FldigiParseTrxState('RX') = ftsRX, 'RX');
   CheckTrue(FldigiParseTrxState('OTHER') = ftsOther, 'OTHER');
   CheckTrue(FldigiParseTrxState('tx') = ftsUnknown, 'case matters: fldigi writes upper case');
   CheckTrue(FldigiParseTrxState('') = ftsUnknown, 'empty');
end;

procedure TFldigiXmlRpcTests.Test_ClientAgainstFake;
var
   client: TFldigiXmlRpcClient;
   r: TFldigiResult;
   state: TFldigiTrxState;
begin
   BeginTest('Test_ClientAgainstFake');
   client := TFldigiXmlRpcClient.Create('127.0.0.1', 7362);
   r := TFldigiResult.Create;
   try
      client.Transport := Fake;

      FFail := False;
      FReply := HttpReply(Response('<value><nil/></value>'));
      CheckTrue(client.Tx(r) = fcOk, 'main.tx answered nil');
      CheckTrue(Pos('<methodName>main.tx</methodName>', UTF8Decode(FSeen)) > 0, 'the request named main.tx');
      CheckTrue(Pos('POST /RPC2 HTTP/1.1', UTF8Decode(FSeen)) = 1, 'and is an HTTP POST');

      (* THE REAL REPLY of a fldigi to an n:n or n:s method, captured from the
        wire on the first bench (text.clear_tx, 2026-12-13): an EMPTY value. *)
      FReply := HttpReply(Response('<value></value>'));
      CheckTrue(client.Tx(r) = fcOk, 'main.tx answered the empty value a real fldigi sends');
      CheckTrue(r.Kind = fvNil, 'and it is read as nil');
      CheckTrue(client.AddTxText('CQ TEST', r) = fcOk, 'text.add_tx answered the empty value');
      CheckTrue(client.Abort(r) = fcOk, 'main.abort answered the empty value');

      FReply := HttpReply(Response('<value><string>TX</string></value>'));
      CheckTrue(client.GetTrxState(state, r) = fcOk, 'get_trx_state');
      CheckTrue(state = ftsTX, 'TX');

      FReply := HttpReply(Response('<value><string>BPSK31</string></value>'));
      CheckTrue(client.Tx(r) = fcBadReply, 'a string where nil was promised is a bad reply');

      FReply := HttpReply(Response('<value><i4>1500</i4></value>'));
      CheckTrue(client.GetCarrier(r) = fcOk, 'get_carrier');
      CheckEquals(1500, Integer(r.IntValue), 'carrier');

      FReply := HttpReply('<?xml version="1.0"?><methodResponse><fault><value><struct>' +
                '<member><name>faultCode</name><value><i4>-1</i4></value></member>' +
                '<member><name>faultString</name><value><string>no such modem</string></value></member>' +
                '</struct></value></fault></methodResponse>');
      CheckTrue(client.SetModemByName('NOPE', r) = fcFault, 'a fault');
      CheckEquals('no such modem', r.FaultText, 'fault text');
      CheckTrue(Pos('<string>NOPE</string>', UTF8Decode(FSeen)) > 0, 'the name went as a string param');

      FReply := HttpReply('x', 'HTTP/1.1 404 Not Found');
      CheckTrue(client.Rx(r) = fcBadReply, 'HTTP 404');

      FReply := HttpReply('garbage');
      CheckTrue(client.Rx(r) = fcBadReply, 'a body that is not XML-RPC');

      FReply := '';
      CheckTrue(client.Rx(r) = fcLinkFailed, 'an empty reply: the link closed with nothing');

      FFail := True;
      CheckTrue(client.Rx(r) = fcLinkFailed, 'the transport failed');
      CheckEquals('connection refused', client.LastError, 'and says why');

      FFail := False;
      FReply := HttpReply(Response('<value><nil/></value>'));
      CheckTrue(client.AddTxText('A' + #3 + 'B', r) = fcOk, 'add_tx with a control character');
      CheckTrue(Pos('text.add_tx_bytes', UTF8Decode(FSeen)) > 0, 'went as add_tx_bytes');
   finally
      r.Free;
      client.Free;
   end;
end;

procedure TFldigiXmlRpcTests.RunAllTests;
begin
   Test_EscapeAmpLtGt;
   Test_ControlCharacterGoesAsBase64;
   Test_GoldenCallNoParams;
   Test_GoldenCallWithParams;
   Test_Base64RoundTripAndStrict;
   Test_FrameRequest;
   Test_ParseHttp;
   Test_ParseScalars;
   Test_ParseBytesAndArray;
   Test_ParseFault;
   Test_ParseMalformed;
   Test_TrxState;
   Test_ClientAgainstFake;
end;

end.
