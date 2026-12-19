(*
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
*)
unit uFldigiXmlRpc;
{$I ..\tr4w.inc}

(* THE FLDIGI XML-RPC CLIENT (issue 460, stage 4).  Called extensively by
  uFldigiEngine.pas (the send/receive engine) and uDigitalProgramLaunch.pas
  (the fldigi.version startup probe and the fldigi.terminate polite-quit
  path) -- built, never run against a real fldigi; see the fldigi agent's
  "Current status" for exactly what is verified and what is not.

  Two halves.  The first is PURE: it builds a <methodCall>, frames it as an
  HTTP POST, parses the HTTP reply and parses the <methodResponse> -- a value,
  a fault, or a typed error.  Nothing in it raises into its caller and nothing
  in it touches a socket, so uTestFldigiXmlRpc pins it without fldigi running.
  The second half is TFldigiXmlRpcClient: one Indy connection per call, with a
  transport method pointer a test can replace.

  THE METHOD TABLE.  Every method below was read from fldigi's own source,
  src/network/xmlrpc.cxx (the fldigi git checkout, class line and the
  _signature string it declares).  Signature letters are xmlrpc-c's: n = nil,
  s = string, i = int, 6 = base64 bytestring, A = array.  The line is where the
  class begins.

    fldigi.version      s:n   line  429   Fldigi_version_string
    fldigi.name_version s:n   line  446   Fldigi_name_version
    modem.get_name      s:n   line  525   Modem_get_name
    modem.set_by_name   s:s   line  667   Modem_set_by_name (returns the old name)
    modem.set_carrier   i:i   line  718   Modem_set_carrier (returns the old one)
    modem.get_carrier   i:n   line  758   Modem_get_carrier
    main.tx             n:n   line 1703   Main_tx
    main.tune           n:n   line 1724   Main_tune
    main.rx             n:n   line 1745   Main_rx
    main.abort          n:n   line 1766   Main_abort
    main.get_trx_state  s:n   line 2108   Main_get_trx_state: "TX" (also TUNE),
                                          "RX" or "OTHER"
    text.add_tx         n:s   line 3624   Text_add_tx
    text.add_tx_bytes   n:6   line 3643   Text_add_tx_bytes
    text.clear_tx       n:n   line 3665   Text_clear_tx
    rxtx.get_data       6:n   line 3686   RXTX_get_data
    rx.get_data         6:n   line 3721   RX_get_data
    tx.get_data         6:n   line 3756   TX_get_data

  NOT implemented, on purpose: fldigi.list (A:n, line 374) answers an array of
  STRUCTS, which this parser does not read; main.get_status and
  text.get_tx_length were not found in xmlrpc.cxx.

  THE WIRE.  POST /RPC2 (src/xmlrpcpp/XmlRpcClient.cpp:61, 311), Content-Type
  text/xml and "Content-length" (XmlRpcClient.cpp:350); the default port is
  7362 (src/include/data_io.h:43).  The server reads Content-length
  case-insensitively and requires it (XmlRpcServerConnection.cpp:97, 122), and
  closes after the reply when the request says "Connection: close"
  (XmlRpcServerConnection.cpp:99, 143) -- this client says so, so a dead
  fldigi is noticed as a failed connect on the NEXT call, never as a stale
  socket.

  TEXT FLDIGI CANNOT RECEIVE AS A STRING.  The server decodes only the five
  named entities lt gt amp apos quot (XmlRpcUtil.cpp:263-302), never a numeric
  character reference, and a control character cannot appear in XML 1.0 at
  all.  So a string with such a character goes out through text.add_tx_bytes
  as base64 (FldigiBuildAddTxCall chooses).  text.add_tx_bytes builds its
  std::string from a NUL-terminated pointer (xmlrpc.cxx:3659), so a NUL byte
  ends the text there.

  HOW TX ENDS (read, fldigi 4.x source): main.tx only presses the transmit
  button (xmlrpc.cxx:1718).  get_tx_char (dialogs/fl_digi.cxx:9770) answers
  GET_TX_CHAR_NODATA when the TX text is exhausted, and the PSK modem answers
  that with idle bits (psk/psk.cxx:2636) -- it does NOT return to receive.
  TX ends on the ETX answer, which comes from the ^r control token in the text
  (fl_digi.cxx, case 'r': clears the TX text, queues Rx_queue_execute,
  returns GET_TX_CHAR_ETX) or from main.rx / main.abort.  The message text
  therefore ends in ^r.  main.get_trx_state is how the end is observed. *)

interface

uses
   SysUtils, Classes, IdTCPClient, IdGlobal;

const
   FLDIGI_DEFAULT_HOST = '127.0.0.1';
   FLDIGI_DEFAULT_PORT = 7362;       // data_io.h:43 DEFAULT_XMLRPC_IP_PORT
   FLDIGI_RPC_PATH     = '/RPC2';    // XmlRpcClient.cpp:61
   FLDIGI_CONNECT_TIMEOUT_MS = 2000;
   FLDIGI_REPLY_TIMEOUT_MS   = 2000;
   FLDIGI_MAX_REPLY_BYTES    = 16 * 1024 * 1024;

   FLDIGI_METHOD_VERSION      = 'fldigi.version';
   FLDIGI_METHOD_NAME_VERSION = 'fldigi.name_version';
   FLDIGI_METHOD_MODEM_GET_NAME    = 'modem.get_name';
   FLDIGI_METHOD_MODEM_SET_BY_NAME = 'modem.set_by_name';
   FLDIGI_METHOD_MODEM_SET_CARRIER = 'modem.set_carrier';
   FLDIGI_METHOD_MODEM_GET_CARRIER = 'modem.get_carrier';
   FLDIGI_METHOD_MAIN_TX    = 'main.tx';
   FLDIGI_METHOD_MAIN_TUNE  = 'main.tune';
   FLDIGI_METHOD_MAIN_RX    = 'main.rx';
   FLDIGI_METHOD_MAIN_ABORT = 'main.abort';
   FLDIGI_METHOD_GET_TRX_STATE = 'main.get_trx_state';
   (* fldigi.terminate n:i -- registered src/network/xmlrpc.cxx:4202, class
     Fldigi_terminate at :480-521 (fldigi 4.2.13, e7c3ab3).  The int is a
     bitmask of what to save: TERM_SAVE_OPTIONS=1, TERM_SAVE_LOG=2,
     TERM_SAVE_MACROS=4; TR4W sends 7, all three.  Queued async (REQ), so the
     nil reply returns before shutdown finishes -- a dropped connection after
     is expected, not a failure.  clean_exit forces RX first if fldigi was
     transmitting, so a terminate during TX aborts it rather than waiting.
     UNVERIFIED: whether a brand-new (first_use) fldigi profile shows a
     modal "Confirm Quit" dialog that would block this; if so, TR4W's
     grace-then-force-kill fallback already covers it.  There is no
     main.terminate. *)
   FLDIGI_METHOD_TERMINATE    = 'fldigi.terminate';
   FLDIGI_METHOD_ADD_TX       = 'text.add_tx';
   FLDIGI_METHOD_ADD_TX_BYTES = 'text.add_tx_bytes';
   FLDIGI_METHOD_CLEAR_TX     = 'text.clear_tx';
   FLDIGI_METHOD_RXTX_GET_DATA = 'rxtx.get_data';
   FLDIGI_METHOD_RX_GET_DATA   = 'rx.get_data';
   FLDIGI_METHOD_TX_GET_DATA   = 'tx.get_data';

type
   (* How a <methodResponse> read. *)
   TFldigiOutcome = (
      foValue,       // one value
      foFault,       // a fault, FaultCode and FaultText filled in
      foMalformed    // not a response this parser accepts; Error says why
      );

   TFldigiValueKind = (fvNone, fvNil, fvString, fvInt, fvDouble, fvBoolean, fvBytes, fvArray);

   (* One parsed answer.  Text holds the lexical form of every scalar (a number
     is its trimmed digits), so a caller can log what came back whatever its
     type.  Items holds the elements of an array of scalars as Text. *)
   TFldigiResult = class
   private
      FItems: TStringList;
   public
      Outcome:    TFldigiOutcome;
      Kind:       TFldigiValueKind;
      Text:       string;
      IntValue:   Int64;
      FloatValue: Double;
      BoolValue:  boolean;
      Bytes:      RawByteString;
      FaultCode:  Int64;
      FaultText:  string;
      Error:      string;
      constructor Create;
      destructor  Destroy; override;
      procedure   Clear;
      property    Items: TStringList read FItems;
   end;

   (* The HTTP reply, as far as the bytes in hand go. *)
   TFldigiHttpState = (
      hpIncomplete,   // header or body not all here yet
      hpComplete,     // aStatus and aBody are valid
      hpMalformed     // not an HTTP reply this parser accepts
      );

   TFldigiCallStatus = (
      fcOk,           // an answer of the type the caller expects
      fcFault,        // fldigi answered with a fault (aResult.FaultCode, FaultText)
      fcLinkFailed,   // could not connect, write, or read in time: fldigi is unreachable
      fcBadReply      // answered, but not HTTP 200 / not a response / the wrong type
      );

   TFldigiTrxState = (ftsUnknown, ftsRX, ftsTX, ftsOther);

(* ---- pure: building --------------------------------------------------- *)

(* & < > as the named entities.  Quote and apostrophe are left alone in element
  text. *)
function FldigiEscape(const aText: string): string;

(* True when every character can be written in an XML 1.0 element: TAB, LF, CR
  and anything from space up, except U+FFFE and U+FFFF. *)
function FldigiTextCarriable(const aText: string): boolean;

(* One <value>, for FldigiBuildCall.  FldigiStringParam escapes; it does NOT
  filter, so test FldigiTextCarriable first (FldigiBuildAddTxCall does). *)
function FldigiStringParam(const aText: string): string;
function FldigiIntParam(aValue: Int64): string;
function FldigiBytesParam(const aBytes: RawByteString): string;

(* A whole <methodCall>.  aParams are <value> fragments from the functions
  above. *)
function FldigiBuildCall(const aMethod: string; const aParams: array of string): string;

(* The call that puts aText in fldigi's TX widget: text.add_tx when the text is
  carriable, text.add_tx_bytes (UTF-8, base64) when it is not. *)
function FldigiBuildAddTxCall(const aText: string): string;

(* Base64 (RFC 4648, no line breaks).  Decode is strict: whitespace is
  ignored, then the length must be a multiple of four, the alphabet exact and
  padding only at the end; False otherwise. *)
function FldigiBase64Encode(const aBytes: RawByteString): string;
function FldigiBase64Decode(const aText: string; out aBytes: RawByteString): boolean;

(* ---- pure: HTTP framing ----------------------------------------------- *)

(* The whole POST, as the bytes to write: header, blank line, body in UTF-8.
  Content-length is the UTF-8 byte count, not the character count. *)
function FldigiFrameRequest(const aBody, aHost: string; aPort: integer): RawByteString;

(* Read a reply from the bytes received so far.  hpIncomplete means read more;
  hpComplete gives the status code and the body (Content-length bytes, decoded
  as UTF-8).  A reply with no Content-length, a status line that is not
  HTTP/1.x nnn, or a body over FLDIGI_MAX_REPLY_BYTES is hpMalformed. *)
function FldigiParseHttpResponse(const aRaw: RawByteString;
                                 out aStatus: integer; out aBody: string): TFldigiHttpState;

(* ---- pure: parsing ---------------------------------------------------- *)

(* Parse a <methodResponse> into aResult (cleared first).  Reads string, i4,
  int, i8, double, boolean, nil, base64 and an array of those; a struct, or an
  array inside an array, is foMalformed.  Never raises. *)
function FldigiParseResponse(const aXml: string; aResult: TFldigiResult): TFldigiOutcome;

(* main.get_trx_state's answer (xmlrpc.cxx:2119-2124). *)
function FldigiParseTrxState(const aText: string): TFldigiTrxState;

(* ---- the client ------------------------------------------------------- *)

type
   (* Send aRequest, answer the bytes read back.  False with aError set when the
     link failed.  The default is the Indy one below; a test replaces it. *)
   TFldigiTransport = function(const aRequest: RawByteString;
                               out aResponse: RawByteString;
                               out aError: string): boolean of object;

   (* NOT THREAD-SAFE and NEVER FOR THE MAIN THREAD: Call blocks for up to the
     connect timeout plus the reply timeout.  It creates no thread; the caller
     owns that.  One TFldigiXmlRpcClient per calling thread. *)
   TFldigiXmlRpcClient = class
   private
      FHost:        string;
      FPort:        integer;
      FConnectMs:   integer;
      FReplyMs:     integer;
      FTransport:   TFldigiTransport;
      FLastError:   string;
      FLastStatus:  integer;
      function IndyTransport(const aRequest: RawByteString;
                             out aResponse: RawByteString;
                             out aError: string): boolean;
      function Expect(aStatus: TFldigiCallStatus; aResult: TFldigiResult;
                      aKind: TFldigiValueKind): TFldigiCallStatus;
   public
      constructor Create(const aHost: string; aPort: integer);
      (* One call: build, frame, send, read, parse.  aResult is cleared and
        filled.  fcOk means a value (of any type) came back. *)
      function Call(const aMethod: string; const aParams: array of string;
                    aResult: TFldigiResult): TFldigiCallStatus;
      (* The same with the answer's type checked: fcBadReply when fldigi
        answered a different type than the method's signature promises. *)
      function CallExpect(const aMethod: string; const aParams: array of string;
                          aKind: TFldigiValueKind; aResult: TFldigiResult): TFldigiCallStatus;

      function Tx(aResult: TFldigiResult): TFldigiCallStatus;
      function Rx(aResult: TFldigiResult): TFldigiCallStatus;
      function Tune(aResult: TFldigiResult): TFldigiCallStatus;
      function Abort(aResult: TFldigiResult): TFldigiCallStatus;
      (* Ask fldigi to quit, saving the options, log and macros (mask 7).  fldigi
        may close the connection before it answers, so a link failure here is
        not an error the caller can tell from success. *)
      function Terminate(aResult: TFldigiResult): TFldigiCallStatus;
      function ClearTx(aResult: TFldigiResult): TFldigiCallStatus;
      function AddTxText(const aText: string; aResult: TFldigiResult): TFldigiCallStatus;
      function GetTrxState(out aState: TFldigiTrxState; aResult: TFldigiResult): TFldigiCallStatus;
      function GetModemName(aResult: TFldigiResult): TFldigiCallStatus;
      function SetModemByName(const aName: string; aResult: TFldigiResult): TFldigiCallStatus;
      function GetCarrier(aResult: TFldigiResult): TFldigiCallStatus;
      function SetCarrier(aHz: integer; aResult: TFldigiResult): TFldigiCallStatus;
      function GetVersion(aResult: TFldigiResult): TFldigiCallStatus;
      function GetNameVersion(aResult: TFldigiResult): TFldigiCallStatus;
      function GetRxData(aResult: TFldigiResult): TFldigiCallStatus;
      function GetTxData(aResult: TFldigiResult): TFldigiCallStatus;
      function GetRxTxData(aResult: TFldigiResult): TFldigiCallStatus;

      property Host: string read FHost;
      property Port: integer read FPort;
      property ConnectTimeoutMs: integer read FConnectMs write FConnectMs;
      property ReplyTimeoutMs: integer read FReplyMs write FReplyMs;
      property Transport: TFldigiTransport read FTransport write FTransport;
      property LastError: string read FLastError;
      property LastHttpStatus: integer read FLastStatus;
   end;

implementation

uses
   uHostResolve, uIndyLink, utils_text;

(* ====================================================================== *)
(* TFldigiResult                                                          *)
(* ====================================================================== *)

constructor TFldigiResult.Create;
begin
   inherited Create;
   FItems := TStringList.Create;
   Clear;
end;

destructor TFldigiResult.Destroy;
begin
   FItems.Free;
   inherited Destroy;
end;

procedure TFldigiResult.Clear;
begin
   Outcome    := foMalformed;
   Kind       := fvNone;
   Text       := '';
   IntValue   := 0;
   FloatValue := 0;
   BoolValue  := False;
   Bytes      := '';
   FaultCode  := 0;
   FaultText  := '';
   Error      := '';
   FItems.Clear;
end;

(* ====================================================================== *)
(* building                                                               *)
(* ====================================================================== *)

function FldigiEscape(const aText: string): string;
var
   i: integer;
begin
   Result := '';
   for i := 1 to Length(aText) do
      begin
      case aText[i] of
         '&':
            begin
            Result := Result + '&amp;';
            end;
         '<':
            begin
            Result := Result + '&lt;';
            end;
         '>':
            begin
            Result := Result + '&gt;';
            end;
      else
         begin
         Result := Result + aText[i];
         end;
      end;
      end;
end;

(* XML whitespace.  Compared character by character: a set of AnsiChar does
  not take a Unicode Char cleanly. *)
function IsXmlSpace(c: Char): boolean;
begin
   Result := (c = #9) or (c = #10) or (c = #13) or (c = ' ');
end;

function FldigiTextCarriable(const aText: string): boolean;
var
   i: integer;
   code: integer;
begin
   Result := True;
   for i := 1 to Length(aText) do
      begin
      code := Ord(aText[i]);
      if ((code < 32) and (code <> 9) and (code <> 10) and (code <> 13)) or
         (code >= $FFFE)                                                  then
         begin
         Result := False;
         Exit;
         end;
      end;
end;

function FldigiStringParam(const aText: string): string;
begin
   Result := '<value><string>' + FldigiEscape(aText) + '</string></value>';
end;

function FldigiIntParam(aValue: Int64): string;
begin
   Result := '<value><i4>' + IntToStr(aValue) + '</i4></value>';
end;

function FldigiBytesParam(const aBytes: RawByteString): string;
begin
   Result := '<value><base64>' + FldigiBase64Encode(aBytes) + '</base64></value>';
end;

function FldigiBuildCall(const aMethod: string; const aParams: array of string): string;
var
   i: integer;
begin
   Result := '<?xml version="1.0"?>' + #13#10 +
             '<methodCall><methodName>' + FldigiEscape(aMethod) + '</methodName>' + #13#10;
   if Length(aParams) = 0 then
      begin
      Result := Result + '<params></params>' + #13#10;
      end
   else
      begin
      Result := Result + '<params>' + #13#10;
      for i := Low(aParams) to High(aParams) do
         begin
         Result := Result + '<param>' + aParams[i] + '</param>' + #13#10;
         end;
      Result := Result + '</params>' + #13#10;
      end;
   Result := Result + '</methodCall>' + #13#10;
end;

function FldigiBuildAddTxCall(const aText: string): string;
var
   bytes: RawByteString;
begin
   if FldigiTextCarriable(aText) then
      begin
      Result := FldigiBuildCall(FLDIGI_METHOD_ADD_TX, [FldigiStringParam(aText)]);
      end
   else
      begin
      bytes := UTF8Encode(aText);
      Result := FldigiBuildCall(FLDIGI_METHOD_ADD_TX_BYTES, [FldigiBytesParam(bytes)]);
      end;
end;

const
   BASE64_ALPHABET = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';

function FldigiBase64Encode(const aBytes: RawByteString): string;
var
   i, n: integer;
   b0, b1, b2: integer;
begin
   Result := '';
   n := Length(aBytes);
   i := 1;
   while i <= n do
      begin
      b0 := Ord(aBytes[i]);
      if i + 1 <= n then
         begin
         b1 := Ord(aBytes[i + 1]);
         end
      else
         begin
         b1 := 0;
         end;
      if i + 2 <= n then
         begin
         b2 := Ord(aBytes[i + 2]);
         end
      else
         begin
         b2 := 0;
         end;
      Result := Result + BASE64_ALPHABET[(b0 shr 2) + 1];
      Result := Result + BASE64_ALPHABET[(((b0 and 3) shl 4) or (b1 shr 4)) + 1];
      if i + 1 <= n then
         begin
         Result := Result + BASE64_ALPHABET[(((b1 and 15) shl 2) or (b2 shr 6)) + 1];
         end
      else
         begin
         Result := Result + '=';
         end;
      if i + 2 <= n then
         begin
         Result := Result + BASE64_ALPHABET[(b2 and 63) + 1];
         end
      else
         begin
         Result := Result + '=';
         end;
      i := i + 3;
      end;
end;

function Base64Digit(c: Char): integer;
begin
   case c of
      'A'..'Z':
         begin
         Result := Ord(c) - Ord('A');
         end;
      'a'..'z':
         begin
         Result := Ord(c) - Ord('a') + 26;
         end;
      '0'..'9':
         begin
         Result := Ord(c) - Ord('0') + 52;
         end;
      '+':
         begin
         Result := 62;
         end;
      '/':
         begin
         Result := 63;
         end;
   else
      begin
      Result := -1;
      end;
   end;
end;

function FldigiBase64Decode(const aText: string; out aBytes: RawByteString): boolean;
var
   clean: string;
   i, pad: integer;
   d0, d1, d2, d3: integer;
begin
   Result := False;
   aBytes := '';
   clean := '';
   for i := 1 to Length(aText) do
      begin
      if not IsXmlSpace(aText[i]) then
         begin
         clean := clean + aText[i];
         end;
      end;
   if (Length(clean) mod 4) <> 0 then
      begin
      Exit;
      end;
   i := 1;
   while i <= Length(clean) do
      begin
      d0 := Base64Digit(clean[i]);
      d1 := Base64Digit(clean[i + 1]);
      pad := 0;
      if clean[i + 2] = '=' then
         begin
         (* "xx==" is legal only as the last quad. *)
         if (clean[i + 3] <> '=') or (i + 3 <> Length(clean)) then
            begin
            Exit;
            end;
         d2 := 0;
         d3 := 0;
         pad := 2;
         end
      else
         begin
         d2 := Base64Digit(clean[i + 2]);
         if clean[i + 3] = '=' then
            begin
            if i + 3 <> Length(clean) then
               begin
               Exit;
               end;
            d3 := 0;
            pad := 1;
            end
         else
            begin
            d3 := Base64Digit(clean[i + 3]);
            end;
         end;
      if (d0 < 0) or (d1 < 0) or (d2 < 0) or (d3 < 0) then
         begin
         Exit;
         end;
      aBytes := aBytes + AnsiChar(((d0 shl 2) or (d1 shr 4)) and $FF);
      if pad < 2 then
         begin
         aBytes := aBytes + AnsiChar((((d1 and 15) shl 4) or (d2 shr 2)) and $FF);
         end;
      if pad < 1 then
         begin
         aBytes := aBytes + AnsiChar((((d2 and 3) shl 6) or d3) and $FF);
         end;
      i := i + 4;
      end;
   Result := True;
end;

(* ====================================================================== *)
(* HTTP framing                                                           *)
(* ====================================================================== *)

function FldigiFrameRequest(const aBody, aHost: string; aPort: integer): RawByteString;
var
   body: RawByteString;
   header: string;
begin
   body := UTF8Encode(aBody);
   header := 'POST ' + FLDIGI_RPC_PATH + ' HTTP/1.1' + #13#10 +
             'User-Agent: TR4W' + #13#10 +
             'Host: ' + aHost + ':' + IntToStr(aPort) + #13#10 +
             'Connection: close' + #13#10 +
             'Content-Type: text/xml' + #13#10 +
             'Content-length: ' + IntToStr(Length(body)) + #13#10 +
             #13#10;
   Result := UTF8Encode(header) + body;
end;

(* Index of the first byte after CR LF CR LF, or 0 when the header is not all
  here.  Compared byte by byte: no string conversion of a possibly-binary
  buffer. *)
function HeaderEnd(const aRaw: RawByteString): integer;
var
   i: integer;
begin
   Result := 0;
   for i := 1 to Length(aRaw) - 3 do
      begin
      if (aRaw[i] = #13) and (aRaw[i + 1] = #10) and
         (aRaw[i + 2] = #13) and (aRaw[i + 3] = #10) then
         begin
         Result := i + 4;
         Exit;
         end;
      end;
end;

function FldigiParseHttpResponse(const aRaw: RawByteString;
                                 out aStatus: integer; out aBody: string): TFldigiHttpState;
var
   bodyAt, lineEnd, p, code, contentLength: integer;
   header, line, name, value: string;
   bodyBytes: RawByteString;
   lines: TStringList;
   i: integer;
begin
   aStatus := 0;
   aBody := '';
   Result := hpMalformed;
   bodyAt := HeaderEnd(aRaw);
   if bodyAt = 0 then
      begin
      (* No blank line yet.  A header that is already huge is not a header. *)
      if Length(aRaw) > 65536 then
         begin
         Result := hpMalformed;
         end
      else
         begin
         Result := hpIncomplete;
         end;
      Exit;
      end;

   header := UTF8Decode(Copy(aRaw, 1, bodyAt - 5));
   lines := TStringList.Create;
   try
      lineEnd := 1;
      p := 1;
      while p <= Length(header) do
         begin
         if (header[p] = #13) and (p < Length(header)) and (header[p + 1] = #10) then
            begin
            lines.Add(AnsiString(Copy(header, lineEnd, p - lineEnd)));
            p := p + 2;
            lineEnd := p;
            end
         else
            begin
            p := p + 1;
            end;
         end;
      lines.Add(AnsiString(Copy(header, lineEnd, MaxInt)));

      (* Status line: HTTP/1.x nnn reason *)
      line := lines[0];
      if (Length(line) < 12) or (Copy(line, 1, 7) <> 'HTTP/1.') or (line[9] <> ' ') then
         begin
         Exit;
         end;
      code := 0;
      ValChecked(Copy(line, 10, 3), code, p);
      if (p <> 0) or (code < 100) or (code > 599) then
         begin
         Exit;
         end;
      aStatus := code;

      contentLength := -1;
      for i := 1 to lines.Count - 1 do
         begin
         line := lines[i];
         p := Pos(':', line);
         if p > 1 then
            begin
            name := LowerCase(Trim(Copy(line, 1, p - 1)));
            value := Trim(Copy(line, p + 1, MaxInt));
            if name = 'content-length' then
               begin
               ValChecked(value, contentLength, p);
               if (p <> 0) or (contentLength < 0) then
                  begin
                  Exit;
                  end;
               end;
            end;
         end;
   finally
      lines.Free;
   end;

   if (contentLength < 0) or (contentLength > FLDIGI_MAX_REPLY_BYTES) then
      begin
      Exit;
      end;
   if Length(aRaw) - bodyAt + 1 < contentLength then
      begin
      Result := hpIncomplete;
      Exit;
      end;
   bodyBytes := Copy(aRaw, bodyAt, contentLength);
   aBody := UTF8Decode(bodyBytes);
   Result := hpComplete;
end;

(* ====================================================================== *)
(* response parsing                                                       *)
(* ====================================================================== *)

const
   MAX_RESPONSE_CHARS = FLDIGI_MAX_REPLY_BYTES;

type
   (* A cursor over the document.  Every method sets FError and answers False
     on a defect; the caller stops at the first one. *)
   TResponseReader = class
   private
      FText:  string;
      FPos:   integer;
      FError: string;
      function Fail(const aMessage: string): boolean;
      procedure SkipSpace;
      function ReadTag(out aName: string; out aClosing, aEmpty: boolean): boolean;
      function PeekTag(out aName: string; out aClosing: boolean): boolean;
      function ReadText(out aText: string): boolean;
      function ExpectOpen(const aName: string; out aEmpty: boolean): boolean;
      function ExpectClose(const aName: string): boolean;
      function ParseValue(aResult: TFldigiResult; aDepth: integer): boolean;
      function ParseFault(aResult: TFldigiResult): boolean;
   public
      function Parse(const aXml: string; aResult: TFldigiResult): TFldigiOutcome;
   end;

function TResponseReader.Fail(const aMessage: string): boolean;
begin
   if FError = '' then
      begin
      FError := aMessage + ' (at character ' + IntToStr(FPos) + ')';
      end;
   Result := False;
end;

procedure TResponseReader.SkipSpace;
begin
   while (FPos <= Length(FText)) and IsXmlSpace(FText[FPos]) do
      begin
      FPos := FPos + 1;
      end;
end;

function TResponseReader.ReadTag(out aName: string; out aClosing, aEmpty: boolean): boolean;
var
   closeAt, spaceAt: integer;
   inner: string;
begin
   aName := '';
   aClosing := False;
   aEmpty := False;
   if (FPos > Length(FText)) or (FText[FPos] <> '<') then
      begin
      Result := Fail('a tag was expected');
      Exit;
      end;
   closeAt := FPos + 1;
   while (closeAt <= Length(FText)) and (FText[closeAt] <> '>') do
      begin
      closeAt := closeAt + 1;
      end;
   if closeAt > Length(FText) then
      begin
      Result := Fail('a tag is not closed');
      Exit;
      end;
   inner := Copy(FText, FPos + 1, closeAt - FPos - 1);
   if (inner = '') or (inner[1] = '!') or (inner[1] = '?') then
      begin
      Result := Fail('a comment, declaration or empty tag inside the response');
      Exit;
      end;
   if inner[1] = '/' then
      begin
      aClosing := True;
      Delete(inner, 1, 1);
      end;
   if (inner <> '') and (inner[Length(inner)] = '/') then
      begin
      aEmpty := True;
      Delete(inner, Length(inner), 1);
      end;
   spaceAt := Pos(' ', inner);
   if spaceAt > 0 then
      begin
      inner := Copy(inner, 1, spaceAt - 1);
      end;
   if inner = '' then
      begin
      Result := Fail('a tag has no name');
      Exit;
      end;
   aName := inner;
   FPos := closeAt + 1;
   Result := True;
end;

function TResponseReader.PeekTag(out aName: string; out aClosing: boolean): boolean;
var
   saved: integer;
   isEmpty: boolean;
begin
   SkipSpace;
   saved := FPos;
   Result := ReadTag(aName, aClosing, isEmpty);
   FPos := saved;
end;

(* Character data up to the next '<', with the five named entities and numeric
  references decoded.  An unknown entity is a defect, not literal text. *)
function TResponseReader.ReadText(out aText: string): boolean;
var
   semi, code, status: integer;
   body: string;
begin
   aText := '';
   while (FPos <= Length(FText)) and (FText[FPos] <> '<') do
      begin
      if FText[FPos] <> '&' then
         begin
         aText := aText + FText[FPos];
         FPos := FPos + 1;
         end
      else
         begin
         semi := FPos + 1;
         while (semi <= Length(FText)) and (semi - FPos <= 10) and (FText[semi] <> ';') do
            begin
            semi := semi + 1;
            end;
         if (semi > Length(FText)) or (FText[semi] <> ';') then
            begin
            Result := Fail('an entity is not terminated');
            Exit;
            end;
         body := Copy(FText, FPos + 1, semi - FPos - 1);
         if body = 'lt' then
            begin
            aText := aText + '<';
            end
         else if body = 'gt' then
            begin
            aText := aText + '>';
            end
         else if body = 'amp' then
            begin
            aText := aText + '&';
            end
         else if body = 'quot' then
            begin
            aText := aText + '"';
            end
         else if body = 'apos' then
            begin
            aText := aText + '''';
            end
         else if (Length(body) > 1) and (body[1] = '#') then
            begin
            code := 0;
            if (body[2] = 'x') or (body[2] = 'X') then
               begin
               ValChecked('$' + Copy(body, 3, MaxInt), code, status);
               end
            else
               begin
               ValChecked(Copy(body, 2, MaxInt), code, status);
               end;
            if (status <> 0) or (code < 1) or (code > $FFFD) or
               ((code < 32) and (code <> 9) and (code <> 10) and (code <> 13)) then
               begin
               Result := Fail('a character reference XML cannot carry');
               Exit;
               end;
            aText := aText + WideChar(code);
            end
         else
            begin
            Result := Fail('unknown entity &' + body + ';');
            Exit;
            end;
         FPos := semi + 1;
         end;
      end;
   Result := True;
end;

function TResponseReader.ExpectOpen(const aName: string; out aEmpty: boolean): boolean;
var
   name: string;
   closing: boolean;
begin
   SkipSpace;
   Result := ReadTag(name, closing, aEmpty);
   if Result and ((name <> aName) or closing) then
      begin
      Result := Fail('expected <' + aName + '> but found ' + name);
      end;
end;

function TResponseReader.ExpectClose(const aName: string): boolean;
var
   name: string;
   closing, isEmpty: boolean;
begin
   SkipSpace;
   Result := ReadTag(name, closing, isEmpty);
   if Result and ((name <> aName) or (not closing) or isEmpty) then
      begin
      Result := Fail('expected </' + aName + '> but found ' + name);
      end;
end;

function IsBlank(const s: string): boolean;
var
   i: integer;
begin
   Result := True;
   for i := 1 to Length(s) do
      begin
      if not IsXmlSpace(s[i]) then
         begin
         Result := False;
         Exit;
         end;
      end;
end;

(* One <value>.  aDepth 0 is the top; an array's elements are parsed at depth
  1 and may not be arrays. *)
function TResponseReader.ParseValue(aResult: TFldigiResult; aDepth: integer): boolean;
var
   isEmpty, closing: boolean;
   raw, typeName, text: string;
   code: integer;
   element: TFldigiResult;
begin
   Result := False;
   if not ExpectOpen('value', isEmpty) then
      begin
      Exit;
      end;
   if isEmpty then
      begin
      aResult.Kind := fvString;
      aResult.Text := '';
      Result := True;
      Exit;
      end;
   if not ReadText(raw) then
      begin
      Exit;
      end;
   if not PeekTag(typeName, closing) then
      begin
      Exit;
      end;
   if closing and (typeName = 'value') then
      begin
      (* An untyped value is a string, whitespace and all. *)
      aResult.Kind := fvString;
      aResult.Text := raw;
      Result := ExpectClose('value');
      Exit;
      end;
   if not IsBlank(raw) then
      begin
      Result := Fail('text beside a typed value');
      Exit;
      end;
   if closing then
      begin
      Result := Fail('unexpected closing tag ' + typeName);
      Exit;
      end;
   if not ExpectOpen(typeName, isEmpty) then
      begin
      Exit;
      end;

   text := '';
   if (typeName = 'nil') then
      begin
      aResult.Kind := fvNil;
      if not isEmpty then
         begin
         if not ExpectClose('nil') then
            begin
            Exit;
            end;
         end;
      end
   else if typeName = 'array' then
      begin
      if (aDepth > 0) or isEmpty then
         begin
         Result := Fail('an array here is not supported');
         Exit;
         end;
      aResult.Kind := fvArray;
      if not ExpectOpen('data', isEmpty) then
         begin
         Exit;
         end;
      if not isEmpty then
         begin
         element := TFldigiResult.Create;
         try
            while True do
               begin
               if not PeekTag(typeName, closing) then
                  begin
                  Exit;
                  end;
               if closing then
                  begin
                  Break;
                  end;
               element.Clear;
               if not ParseValue(element, aDepth + 1) then
                  begin
                  Exit;
                  end;
               aResult.Items.Add(AnsiString(element.Text));
               end;
         finally
            element.Free;
         end;
         if not ExpectClose('data') then
            begin
            Exit;
            end;
         end;
      if not ExpectClose('array') then
         begin
         Exit;
         end;
      end
   else if (typeName = 'string') or (typeName = 'i4') or (typeName = 'int') or
           (typeName = 'i8') or (typeName = 'double') or (typeName = 'boolean') or
           (typeName = 'base64') then
      begin
      if isEmpty then
         begin
         text := '';
         end
      else
         begin
         if not ReadText(text) then
            begin
            Exit;
            end;
         if not ExpectClose(typeName) then
            begin
            Exit;
            end;
         end;
      if typeName = 'string' then
         begin
         aResult.Kind := fvString;
         aResult.Text := text;
         end
      else if (typeName = 'i4') or (typeName = 'int') or (typeName = 'i8') then
         begin
         text := Trim(text);
         ValChecked(text, aResult.IntValue, code);
         if (text = '') or (code <> 0) then
            begin
            Result := Fail('not an integer: ' + text);
            Exit;
            end;
         aResult.Kind := fvInt;
         aResult.Text := text;
         end
      else if typeName = 'double' then
         begin
         text := Trim(text);
         ValChecked(text, aResult.FloatValue, code);
         if (text = '') or (code <> 0) then
            begin
            Result := Fail('not a number: ' + text);
            Exit;
            end;
         aResult.Kind := fvDouble;
         aResult.Text := text;
         end
      else if typeName = 'boolean' then
         begin
         text := Trim(text);
         if (text <> '0') and (text <> '1') then
            begin
            Result := Fail('not a boolean: ' + text);
            Exit;
            end;
         aResult.Kind := fvBoolean;
         aResult.BoolValue := (text = '1');
         aResult.Text := text;
         end
      else
         begin
         if not FldigiBase64Decode(text, aResult.Bytes) then
            begin
            Result := Fail('invalid base64');
            Exit;
            end;
         aResult.Kind := fvBytes;
         aResult.Text := '';
         end;
      end
   else
      begin
      Result := Fail('unsupported value type <' + typeName + '>');
      Exit;
      end;

   Result := ExpectClose('value');
end;

function TResponseReader.ParseFault(aResult: TFldigiResult): boolean;
var
   isEmpty, closing, haveCode, haveText: boolean;
   name, memberName: string;
   member: TFldigiResult;
begin
   Result := False;
   haveCode := False;
   haveText := False;
   if not ExpectOpen('value', isEmpty) then
      begin
      Exit;
      end;
   if isEmpty or (not ExpectOpen('struct', isEmpty)) or isEmpty then
      begin
      Fail('a fault without a struct');
      Exit;
      end;
   member := TFldigiResult.Create;
   try
      while True do
         begin
         if not PeekTag(name, closing) then
            begin
            Exit;
            end;
         if closing then
            begin
            Break;
            end;
         if (not ExpectOpen('member', isEmpty)) or isEmpty then
            begin
            Fail('an empty fault member');
            Exit;
            end;
         if not ExpectOpen('name', isEmpty) then
            begin
            Exit;
            end;
         if isEmpty then
            begin
            memberName := '';
            end
         else
            begin
            if (not ReadText(memberName)) or (not ExpectClose('name')) then
               begin
               Exit;
               end;
            end;
         member.Clear;
         if not ParseValue(member, 1) then
            begin
            Exit;
            end;
         if not ExpectClose('member') then
            begin
            Exit;
            end;
         if memberName = 'faultCode' then
            begin
            if member.Kind <> fvInt then
               begin
               Fail('faultCode is not an integer');
               Exit;
               end;
            aResult.FaultCode := member.IntValue;
            haveCode := True;
            end
         else if memberName = 'faultString' then
            begin
            if member.Kind <> fvString then
               begin
               Fail('faultString is not a string');
               Exit;
               end;
            aResult.FaultText := member.Text;
            haveText := True;
            end;
         end;
   finally
      member.Free;
   end;
   if not (haveCode and haveText) then
      begin
      Fail('a fault lacks faultCode or faultString');
      Exit;
      end;
   Result := ExpectClose('struct') and ExpectClose('value') and ExpectClose('fault');
end;

function TResponseReader.Parse(const aXml: string; aResult: TFldigiResult): TFldigiOutcome;
var
   isEmpty, closing: boolean;
   name: string;
   ok: boolean;
begin
   aResult.Clear;
   FText := aXml;
   FPos := 1;
   FError := '';
   Result := foMalformed;
   if Length(aXml) > MAX_RESPONSE_CHARS then
      begin
      aResult.Error := 'the response is too large';
      Exit;
      end;
   SkipSpace;
   if Copy(FText, FPos, 5) = '<?xml' then
      begin
      while (FPos <= Length(FText)) and (Copy(FText, FPos, 2) <> '?>') do
         begin
         FPos := FPos + 1;
         end;
      if FPos > Length(FText) then
         begin
         aResult.Error := 'the XML declaration is not closed';
         Exit;
         end;
      FPos := FPos + 2;
      end;

   ok := ExpectOpen('methodResponse', isEmpty) and (not isEmpty) and PeekTag(name, closing) and (not closing);
   if ok then
      begin
      if name = 'fault' then
         begin
         ok := ExpectOpen('fault', isEmpty) and (not isEmpty) and ParseFault(aResult);
         if ok then
            begin
            aResult.Kind := fvNone;
            aResult.Outcome := foFault;
            end;
         end
      else
         begin
         ok := ExpectOpen('params', isEmpty) and (not isEmpty) and
               ExpectOpen('param', isEmpty) and (not isEmpty) and
               ParseValue(aResult, 0) and
               ExpectClose('param') and ExpectClose('params');
         if ok then
            begin
            aResult.Outcome := foValue;
            end;
         end;
      end;
   if ok then
      begin
      ok := ExpectClose('methodResponse');
      end;
   if ok then
      begin
      SkipSpace;
      if FPos <= Length(FText) then
         begin
         ok := Fail('data after </methodResponse>');
         end;
      end;
   if not ok then
      begin
      aResult.Outcome := foMalformed;
      aResult.Kind := fvNone;
      if FError = '' then
         begin
         FError := 'not a methodResponse';
         end;
      aResult.Error := FError;
      end;
   Result := aResult.Outcome;
end;

function FldigiParseResponse(const aXml: string; aResult: TFldigiResult): TFldigiOutcome;
var
   reader: TResponseReader;
begin
   reader := TResponseReader.Create;
   try
      try
         Result := reader.Parse(aXml, aResult);
      except
         on E: Exception do
            begin
            (* Nothing above should raise; if something does, it is a defect
              that must not reach the caller as an exception. *)
            aResult.Clear;
            aResult.Error := 'parser failure: ' + E.ClassName + ': ' + E.Message;
            Result := foMalformed;
            end;
      end;
   finally
      reader.Free;
   end;
end;

function FldigiParseTrxState(const aText: string): TFldigiTrxState;
begin
   if aText = 'TX' then
      begin
      Result := ftsTX;
      end
   else if aText = 'RX' then
      begin
      Result := ftsRX;
      end
   else if aText = 'OTHER' then
      begin
      Result := ftsOther;
      end
   else
      begin
      Result := ftsUnknown;
      end;
end;

(* ====================================================================== *)
(* the client                                                             *)
(* ====================================================================== *)

constructor TFldigiXmlRpcClient.Create(const aHost: string; aPort: integer);
begin
   inherited Create;
   FHost := aHost;
   FPort := aPort;
   FConnectMs := FLDIGI_CONNECT_TIMEOUT_MS;
   FReplyMs := FLDIGI_REPLY_TIMEOUT_MS;
   FTransport := IndyTransport;
end;

(* ONE CONNECTION PER CALL.  The reply is read until FldigiParseHttpResponse
  says it is whole or the reply timeout runs out.  uIndyLink makes the
  client's IOHandler first, so a failed connect only closes it. *)
function TFldigiXmlRpcClient.IndyTransport(const aRequest: RawByteString;
                                           out aResponse: RawByteString;
                                           out aError: string): boolean;
var
   client: TIdTCPClient;
   outBytes, inBytes: TIdBytes;
   status, got: integer;
   body: string;
   deadline: QWord;
   gotIndex: integer;
begin
   Result := False;
   aResponse := '';
   aError := '';
   client := TIdTCPClient.Create(nil);
   try
      try
         IndyLinkOwnHandler(client, nil);
         client.Host := AnsiString(ResolveHostForConnect(FHost));
         client.Port := FPort;
         client.ConnectTimeout := FConnectMs;
         client.ReadTimeout := FReplyMs;
         client.Connect;

         (* A request is a few hundred bytes: an element-wise copy, not Move
           (Count-LiveMove forbids a new raw byte copy). *)
         SetLength(outBytes, Length(aRequest));
         for gotIndex := 1 to Length(aRequest) do
            begin
            outBytes[gotIndex - 1] := Byte(aRequest[gotIndex]);
            end;
         client.IOHandler.Write(outBytes);

         deadline := GetTickCount64 + QWord(FReplyMs);
         while True do
            begin
            if FldigiParseHttpResponse(aResponse, status, body) <> hpIncomplete then
               begin
               Result := True;
               Break;
               end;
            if GetTickCount64 > deadline then
               begin
               aError := 'no complete reply within ' + IntToStr(FReplyMs) + ' ms';
               Break;
               end;
            if (client.IOHandler.InputBuffer.Size = 0) and
               (not client.IOHandler.CheckForDataOnSource(100)) then
               begin
               Continue;
               end;
            got := client.IOHandler.InputBuffer.Size;
            if got > 0 then
               begin
               SetLength(inBytes, 0);
               client.IOHandler.ReadBytes(inBytes, got, False);
               for gotIndex := 0 to Length(inBytes) - 1 do
                  begin
                  aResponse := aResponse + AnsiChar(inBytes[gotIndex]);
                  end;
               end;
            end;
      except
         on E: Exception do
            begin
            (* A refused connect, a reset, a timeout: the link is down. *)
            aError := E.ClassName + ': ' + E.Message;
            Result := False;
            end;
      end;
   finally
      try
         client.Disconnect(False);
      except
         // the link is already gone
      end;
      client.Free;
   end;
end;

function TFldigiXmlRpcClient.Call(const aMethod: string; const aParams: array of string;
                                  aResult: TFldigiResult): TFldigiCallStatus;
var
   raw: RawByteString;
   status: integer;
   body, error: string;
begin
   aResult.Clear;
   FLastError := '';
   FLastStatus := 0;
   if not Assigned(FTransport) then
      begin
      FLastError := 'no transport';
      Result := fcLinkFailed;
      Exit;
      end;
   if not FTransport(FldigiFrameRequest(FldigiBuildCall(aMethod, aParams), FHost, FPort),
                     raw, error) then
      begin
      FLastError := error;
      Result := fcLinkFailed;
      Exit;
      end;
   case FldigiParseHttpResponse(raw, status, body) of
      hpComplete:
         begin
         FLastStatus := status;
         end;
      hpIncomplete:
         begin
         FLastError := 'the reply ended before it was complete';
         Result := fcLinkFailed;
         Exit;
         end;
   else
      begin
      FLastError := 'the reply is not HTTP';
      Result := fcBadReply;
      Exit;
      end;
   end;
   if status <> 200 then
      begin
      FLastError := 'HTTP status ' + IntToStr(status);
      Result := fcBadReply;
      Exit;
      end;
   case FldigiParseResponse(body, aResult) of
      foValue:
         begin
         Result := fcOk;
         end;
      foFault:
         begin
         FLastError := 'fault ' + IntToStr(aResult.FaultCode) + ': ' + aResult.FaultText;
         Result := fcFault;
         end;
   else
      begin
      FLastError := aResult.Error;
      Result := fcBadReply;
      end;
   end;
end;

function TFldigiXmlRpcClient.Expect(aStatus: TFldigiCallStatus; aResult: TFldigiResult;
                                    aKind: TFldigiValueKind): TFldigiCallStatus;
begin
   Result := aStatus;
   (* fldigi's "no value" is NOT the spec's <nil/>: every n:n and n:s method
     (main.tx, text.add_tx, main.abort ...) answers <value></value>, an
     untyped EMPTY value, which this parser reads as an empty string.  Read
     off the wire from a real fldigi on the first bench (2026-12-13), after
     the source reading that said otherwise: the reply to text.clear_tx is
     exactly  <param>\r\n\t<value></value>\r\n</param>.  When a nil is expected,
     that empty string IS the nil. *)
   if (aStatus = fcOk) and (aKind = fvNil) and (aResult.Kind = fvString) and
      (aResult.Text = '') then
      begin
      aResult.Kind := fvNil;
      end;
   (* The same tolerance for an EMPTY bytestring (rx.get_data with nothing
     received): xmlrpc.cxx:3742 builds an empty vector, which should arrive as
     <base64></base64>, but an untyped empty value is read as nothing too
     rather than as a failed call (UNVERIFIED on the wire). *)
   if (aStatus = fcOk) and (aKind = fvBytes) and (aResult.Kind = fvString) and
      (aResult.Text = '') then
      begin
      aResult.Kind := fvBytes;
      aResult.Bytes := '';
      end;
   if (aStatus = fcOk) and (aResult.Kind <> aKind) then
      begin
      FLastError := 'the answer is not of the type the method promises';
      Result := fcBadReply;
      end;
end;

function TFldigiXmlRpcClient.CallExpect(const aMethod: string; const aParams: array of string;
                                        aKind: TFldigiValueKind;
                                        aResult: TFldigiResult): TFldigiCallStatus;
begin
   Result := Expect(Call(aMethod, aParams, aResult), aResult, aKind);
end;

function TFldigiXmlRpcClient.Tx(aResult: TFldigiResult): TFldigiCallStatus;
begin
   Result := CallExpect(FLDIGI_METHOD_MAIN_TX, [], fvNil, aResult);       // n:n, xmlrpc.cxx:1703
end;

function TFldigiXmlRpcClient.Rx(aResult: TFldigiResult): TFldigiCallStatus;
begin
   Result := CallExpect(FLDIGI_METHOD_MAIN_RX, [], fvNil, aResult);       // n:n, xmlrpc.cxx:1745
end;

function TFldigiXmlRpcClient.Tune(aResult: TFldigiResult): TFldigiCallStatus;
begin
   Result := CallExpect(FLDIGI_METHOD_MAIN_TUNE, [], fvNil, aResult);     // n:n, xmlrpc.cxx:1724
end;

function TFldigiXmlRpcClient.Abort(aResult: TFldigiResult): TFldigiCallStatus;
begin
   Result := CallExpect(FLDIGI_METHOD_MAIN_ABORT, [], fvNil, aResult);    // n:n, xmlrpc.cxx:1766
end;

function TFldigiXmlRpcClient.Terminate(aResult: TFldigiResult): TFldigiCallStatus;
begin
   Result := CallExpect(FLDIGI_METHOD_TERMINATE, [FldigiIntParam(7)], fvNil, aResult);   // n:i
end;

function TFldigiXmlRpcClient.ClearTx(aResult: TFldigiResult): TFldigiCallStatus;
begin
   Result := CallExpect(FLDIGI_METHOD_CLEAR_TX, [], fvNil, aResult);      // n:n, xmlrpc.cxx:3665
end;

function TFldigiXmlRpcClient.AddTxText(const aText: string;
                                       aResult: TFldigiResult): TFldigiCallStatus;
var
   bytes: RawByteString;
begin
   (* text.add_tx n:s (xmlrpc.cxx:3624) or text.add_tx_bytes n:6 (3643): the
     same choice FldigiBuildAddTxCall makes, made here so the call goes through
     Call. *)
   if FldigiTextCarriable(aText) then
      begin
      Result := CallExpect(FLDIGI_METHOD_ADD_TX, [FldigiStringParam(aText)], fvNil, aResult);
      end
   else
      begin
      bytes := UTF8Encode(aText);
      Result := CallExpect(FLDIGI_METHOD_ADD_TX_BYTES, [FldigiBytesParam(bytes)], fvNil, aResult);
      end;
end;

function TFldigiXmlRpcClient.GetTrxState(out aState: TFldigiTrxState;
                                         aResult: TFldigiResult): TFldigiCallStatus;
begin
   aState := ftsUnknown;
   Result := CallExpect(FLDIGI_METHOD_GET_TRX_STATE, [], fvString, aResult);   // s:n, xmlrpc.cxx:2108
   if Result = fcOk then
      begin
      aState := FldigiParseTrxState(aResult.Text);
      end;
end;

function TFldigiXmlRpcClient.GetModemName(aResult: TFldigiResult): TFldigiCallStatus;
begin
   Result := CallExpect(FLDIGI_METHOD_MODEM_GET_NAME, [], fvString, aResult);   // s:n, xmlrpc.cxx:525
end;

function TFldigiXmlRpcClient.SetModemByName(const aName: string;
                                            aResult: TFldigiResult): TFldigiCallStatus;
begin
   (* s:s, xmlrpc.cxx:667; the answer is the OLD modem name. *)
   Result := CallExpect(FLDIGI_METHOD_MODEM_SET_BY_NAME, [FldigiStringParam(aName)],
                        fvString, aResult);
end;

function TFldigiXmlRpcClient.GetCarrier(aResult: TFldigiResult): TFldigiCallStatus;
begin
   Result := CallExpect(FLDIGI_METHOD_MODEM_GET_CARRIER, [], fvInt, aResult);   // i:n, xmlrpc.cxx:758
end;

function TFldigiXmlRpcClient.SetCarrier(aHz: integer;
                                        aResult: TFldigiResult): TFldigiCallStatus;
begin
   (* i:i, xmlrpc.cxx:718; the answer is the OLD carrier. *)
   Result := CallExpect(FLDIGI_METHOD_MODEM_SET_CARRIER, [FldigiIntParam(aHz)], fvInt, aResult);
end;

function TFldigiXmlRpcClient.GetVersion(aResult: TFldigiResult): TFldigiCallStatus;
begin
   Result := CallExpect(FLDIGI_METHOD_VERSION, [], fvString, aResult);          // s:n, xmlrpc.cxx:429
end;

function TFldigiXmlRpcClient.GetNameVersion(aResult: TFldigiResult): TFldigiCallStatus;
begin
   Result := CallExpect(FLDIGI_METHOD_NAME_VERSION, [], fvString, aResult);     // s:n, xmlrpc.cxx:446
end;

function TFldigiXmlRpcClient.GetRxData(aResult: TFldigiResult): TFldigiCallStatus;
begin
   Result := CallExpect(FLDIGI_METHOD_RX_GET_DATA, [], fvBytes, aResult);       // 6:n, xmlrpc.cxx:3721
end;

function TFldigiXmlRpcClient.GetTxData(aResult: TFldigiResult): TFldigiCallStatus;
begin
   Result := CallExpect(FLDIGI_METHOD_TX_GET_DATA, [], fvBytes, aResult);       // 6:n, xmlrpc.cxx:3756
end;

function TFldigiXmlRpcClient.GetRxTxData(aResult: TFldigiResult): TFldigiCallStatus;
begin
   Result := CallExpect(FLDIGI_METHOD_RXTX_GET_DATA, [], fvBytes, aResult);     // 6:n, xmlrpc.cxx:3686
end;

end.
