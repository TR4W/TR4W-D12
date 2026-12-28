program bench_wrl;

(* THE WRL PROBE (NY4I, 2026-12-22): TR4W's own WRL code against a mock WRL
  server, over https, with nothing but the window and the keystrokes left out.

  What runs is the real thing: uWRLContact.WRLContactFromADIF turns one ADIF
  contact into the WRL JSON, the real TWRLClient makes the requests (Deliver:
  the POST, the PATCH diff, the DELETE, the operator notice) through the real
  shared HTTP layer (uHTTPDownload, TLS, the bearer gate), and the address is
  uExternalLoggerActions.WRLApiBase, which the program takes from its own
  command line (--wrl-api <url>) exactly as the application does.

  The probe only RECORDS: a THttpRequest subclass notes the method, address
  and body before Send and the status and answer after it. It changes no WRL
  behavior; a defect it finds is reported, never fixed here.

  SAFETY: it refuses to run unless --wrl-api was given and accepted, so it can
  never talk to the real service.

  Usage:  bench_wrl --wrl-api https://127.0.0.1:8766/v1 --key <token> [--no-verify]
          --no-verify turns the WRL logger's "Verify server certificate" off
          (needed for a self-signed mock certificate).
  libeay32.dll / ssleay32.dll must be beside the exe for https
  (tr4w\redist\x86_64-win64; Build-Bench.ps1 does not stage DLLs).
  Exit code 0 only if every check passed. docs\WRL_API.md has the recipe. *)

{$I ..\..\src\tr4w.inc}

uses
   (* Interfaces FIRST, as every bench: the app units reach the LCL. *)
   Interfaces,
   SysUtils,
   Classes,
   Generics.Collections,
   fpjson,
   uJSON,
   Log4D,
   MainUnit, uAppLogger,  (* logger -- units below log through it *)
   uHTTPDownload,
   uExternalDelivery,
   uExternalDeliveryClient,
   uExternalLoggerActions,
   uAppStrings,
   uWRLContact,
   uWRLClient;

type
   (* One request and what came back, as the shared layer saw them. *)
   TExchange = class
   public
      Method, URL, Body, Response, FailReason: string;
      Status: integer;
   end;

   TExchangeLog = class(TObjectList<TExchange>)
   end;

   TRecordingRequest = class(THttpRequest)
   public
      Exchanges: TExchangeLog;
      function Send: boolean; override;
   end;

   TProbeClient = class(TWRLClient)
   protected
      function NewRequest(const aURL: string): THttpRequest; override;
   public
      Exchanges: TExchangeLog;
   end;

const
   OUTCOME_NAME: array[TDeliveryOutcome] of string =
      ('confirmed', 'retry', 'uncertain', 'failed');
   (* Same date for every case: the mock calls two QSOs with the same call,
     station, band and mode within 15 minutes a duplicate, so every case has
     its own call. *)
   BASE_TAIL = '<BAND:3>20m<FREQ:6>14.031<MODE:2>CW<QSO_DATE:8>20261222';

var
   gKey: string = '';
   gNoVerify: boolean = False;
   gChecks: integer = 0;
   gFailed: integer = 0;

function TRecordingRequest.Send: boolean;
var
   item: TExchange;
begin
   item := TExchange.Create;
   item.Method := Method;
   item.URL := URL;
   item.Body := Body;
   Result := inherited Send;
   item.Status := StatusCode;
   item.Response := Response;
   item.FailReason := FailReason;
   Exchanges.Add(item);
end;

function TProbeClient.NewRequest(const aURL: string): THttpRequest;
var
   request: TRecordingRequest;
begin
   request := TRecordingRequest.Create(aURL);
   request.Exchanges := Exchanges;
   Result := request;
end;

(* An ADIF field: <NAME:length>value *)
function Tag(const aName, aValue: string): string;
begin
   Result := '<' + aName + ':' + IntToStr(Length(aValue)) + '>' + aValue;
end;

function Trimmed(const aText: string; aMax: integer): string;
begin
   Result := StringReplace(StringReplace(aText, #13, ' ', [rfReplaceAll]), #10, ' ', [rfReplaceAll]);
   if Length(Result) > aMax then
      begin
      Result := Copy(Result, 1, aMax) + '...(' + IntToStr(Length(aText)) + ' chars)';
      end;
end;

procedure Check(aCondition: boolean; const aText: string);
begin
   Inc(gChecks);
   if aCondition then
      begin
      WriteLn('   PASS: ', aText);
      end
   else
      begin
      Inc(gFailed);
      WriteLn('   FAIL: ', aText);
      end;
end;

function ParseObject(const aText: string): TJSONObject;
var
   node: TJSONData;
begin
   Result := nil;
   try
      node := GetJSON(UTF8Encode(aText));
   except
      node := nil;
   end;
   if (node <> nil) and (node.JSONType = jtObject) then
      begin
      Result := TJSONObject(node);
      end
   else
      begin
      node.Free;
      end;
end;

(* The references of one side, joined with commas, '<absent>' when the key is
  not there. The type of every entry must be POTA (the only one these cases use). *)
function RefsOf(aObj: TJSONObject; const aSide: string): string;
var
   node: TJSONData;
   i: integer;
begin
   Result := '<absent>';
   if aObj = nil then
      begin
      Exit;
      end;
   node := aObj.Find(aSide);
   if (node = nil) or (node.JSONType <> jtArray) then
      begin
      Exit;
      end;
   Result := '';
   for i := 0 to node.Count - 1 do
      begin
      if i > 0 then
         begin
         Result := Result + ',';
         end;
      Result := Result + string(TJSONObject(TJSONArray(node)[i]).Get('type', UnicodeString(''))) +
                ':' + string(TJSONObject(TJSONArray(node)[i]).Get('ref', UnicodeString('')));
      end;
end;

function StateOf(aObj: TJSONObject): string;
var
   node: TJSONData;
begin
   Result := '<absent>';
   if aObj = nil then
      begin
      Exit;
      end;
   node := aObj.Find('state');
   if (node <> nil) and (node.JSONType = jtString) then
      begin
      Result := string(node.AsString);
      end
   else if node <> nil then
      begin
      Result := '<null>';
      end;
end;

function KeyCount(aObj: TJSONObject): integer;
begin
   Result := -1;
   if aObj <> nil then
      begin
      Result := aObj.Count;
      end;
end;

procedure ShowExchanges(aLog: TExchangeLog; aFrom: integer);
var
   i: integer;
   x: TExchange;
begin
   for i := aFrom to aLog.Count - 1 do
      begin
      x := aLog[i];
      WriteLn('   request : ', x.Method, ' ', x.URL);
      if x.Body <> '' then
         begin
         WriteLn('   body    : ', x.Body);
         end;
      WriteLn('   status  : ', x.Status);
      if x.FailReason <> '' then
         begin
         WriteLn('   failed  : ', Trimmed(x.FailReason, 300));
         end;
      WriteLn('   response: ', Trimmed(x.Response, 400));
      end;
end;

procedure ShowResult(const aResult: TWRLResult);
begin
   WriteLn('   outcome : ', OUTCOME_NAME[aResult.Outcome], '  errorCode=', aResult.ErrorCode,
           '  remoteId=', aResult.RemoteId, '  deleted=', aResult.Deleted);
   WriteLn('   notice  : ', aResult.OperatorNotice);
   if aResult.ServerMessage <> '' then
      begin
      WriteLn('   server  : ', Trimmed(aResult.ServerMessage, 300));
      end;
end;

(* Everything one case does: the job goes through the real Deliver; the last
  request the client made is left in aLast (nil when none). *)
function Deliver(aClient: TProbeClient; const aTitle: string; const aJob: TDeliveryJob;
                 out aLast: TExchange): TWRLResult;
var
   from: integer;
begin
   WriteLn;
   WriteLn('== ', aTitle);
   from := aClient.Exchanges.Count;
   Result := aClient.Deliver(aJob);
   ShowExchanges(aClient.Exchanges, from);
   ShowResult(Result);
   aLast := nil;
   if aClient.Exchanges.Count > from then
      begin
      aLast := aClient.Exchanges[aClient.Exchanges.Count - 1];
      end;
end;

function NewJob(const aLogbook, aPayload: string): TDeliveryJob;
begin
   Result := Default(TDeliveryJob);
   Result.Key.Logger := 'bench_wrl';
   Result.Key.Logbook := aLogbook;
   Result.Key.Contact := 'bench';
   Result.Payload := aPayload;
end;

(* The mock's own copy of a contact, read back with the same shared HTTP layer
  (this part is inspection of the mock, not TR4W's WRL code). *)
function ReadBack(const aId: string; out aStatus: integer): TJSONObject;
var
   request: THttpRequest;
   root: TJSONObject;
   data: TJSONData;
begin
   Result := nil;
   request := THttpRequest.Create(WRLApiBase + '/contacts/' + aId);
   try
      request.Method := 'GET';
      request.BearerToken := gKey;
      request.FollowRedirects := False;
      request.VerifyServer := not gNoVerify;
      request.Destination := 'bench_wrl';
      request.ConnectMs := 5000;
      request.IOMs := 10000;
      if not request.Send then
         begin
         aStatus := request.StatusCode;
         WriteLn('   readback failed: ', Trimmed(request.FailReason, 300));
         Exit;
         end;
      aStatus := request.StatusCode;
      WriteLn('   GET /contacts/', aId, ' -> ', aStatus, ' ', Trimmed(request.Response, 500));
      root := ParseObject(request.Response);
      try
         if root <> nil then
            begin
            data := root.Find('data');
            if (data <> nil) and (data.JSONType = jtObject) then
               begin
               Result := TJSONObject(data.Clone);
               end;
            end;
      finally
         root.Free;
      end;
   finally
      request.Free;
   end;
end;

function IdOf(const aResult: TWRLResult): string;
begin
   Result := aResult.RemoteId;
end;

procedure ParseArguments;
var
   i: integer;
   arg: string;
begin
   i := 1;
   while i <= ParamCount do
      begin
      arg := ParamStr(i);
      if SameText(arg, '--key') and (i < ParamCount) then
         begin
         gKey := ParamStr(i + 1);
         Inc(i);
         end
      else if SameText(arg, '--no-verify') then
         begin
         gNoVerify := True;
         end
      else if SameText(arg, '--wrl-api') then
         begin
         (* read by uExternalLoggerActions itself; skip its value *)
         Inc(i);
         end;
      Inc(i);
      end;
end;

var
   client: TProbeClient;
   books: TWRLLogbookList;
   logbook, errorCode, accountId: string;
   identity: TWRLResult;
   r1, r2, r3, r4, r5, r6: TWRLResult;
   last: TExchange;
   body, stored: TJSONObject;
   adif1, adif1Edit, adif2, adif3, adif4, parks, payload1, payload3: string;
   job: TDeliveryJob;
   i, from, readStatus: integer;

begin
   (* Any standalone EXE that links app units must assign the MainUnit global
     logger or it AVs on the first log call. *)
   logger := TLogLogger.GetLogger('bench_wrl');
   ParseArguments;
   WriteLn('WRL probe: TR4W''s own WRLContactFromADIF and TWRLClient against a mock server');
   WriteLn('API base : ', WRLApiBase, '  (overridden: ', WRLApiOverridden, ')');
   WriteLn('Verify   : ', not gNoVerify);
   if not WRLApiOverridden then
      begin
      WriteLn('REFUSING: no valid --wrl-api <url> was given; this program never talks to the real service.');
      Halt(2);
      end;
   if gKey = '' then
      begin
      WriteLn('REFUSING: --key <token> is required (the mock accepts any non-empty token).');
      Halt(2);
      end;

   client := TProbeClient.Create(gKey);
   client.Exchanges := TExchangeLog.Create(True);
   client.VerifyServer := not gNoVerify;
   client.Destination := 'bench_wrl';
   books := TWRLLogbookList.Create(True);
   try
      (* THE LOGBOOK, through the client's own listing. *)
      WriteLn;
      WriteLn('== account and logbooks (the editor''s own loader calls)');
      from := client.Exchanges.Count;
      identity := client.Identity;
      ShowExchanges(client.Exchanges, from);
      Check(identity.Outcome = doConfirmed, 'GET /me confirmed (' + identity.ErrorCode + ')');
      from := client.Exchanges.Count;
      if WRLReadAccountId(client, accountId, errorCode) then
         begin
         WriteLn('   account id: ', accountId);
         end
      else
         begin
         WriteLn('   account id not read: ', errorCode);
         end;
      from := client.Exchanges.Count;
      if not WRLReadLogbooks(client, books, errorCode) then
         begin
         ShowExchanges(client.Exchanges, from);
         Check(False, 'logbook list read (' + errorCode + ')');
         Halt(1);
         end;
      ShowExchanges(client.Exchanges, from);
      Check(books.Count > 0, 'at least one logbook listed (' + IntToStr(books.Count) + ')');
      if books.Count = 0 then
         begin
         Halt(1);
         end;
      logbook := books[0].Id;
      WriteLn('   using logbook: ', books[0].Name, ' (', logbook, ')');

      (* The ADIF of a contact, in the shape ADIFContactForExternal gives a
        POTA QSO: the tags EmitADIFRecord and the contest's fields write. *)
      adif1 := Tag('CALL', 'K6RB') + BASE_TAIL + Tag('TIME_ON', '123015') +
               Tag('POTA_REF', 'US-0663,US-1234') + '<EOR>';
      adif1Edit := Tag('CALL', 'K6RB') + BASE_TAIL + Tag('TIME_ON', '123015') +
                   Tag('POTA_REF', 'US-0663') + '<EOR>';
      adif2 := Tag('CALL', 'K6RC') + BASE_TAIL + Tag('TIME_ON', '124015') +
               Tag('POTA_REF', 'US-4562@US-CA') + '<EOR>';
      adif3 := Tag('CALL', 'K6RD') + BASE_TAIL + Tag('TIME_ON', '125015') +
               Tag('MY_POTA_REF', 'US-1234,US-9876@US-NY') + Tag('POTA_REF', 'US-1880') + '<EOR>';
      parks := '';
      for i := 1 to 8 do
         begin
         if i > 1 then
            begin
            parks := parks + ',';
            end;
         parks := parks + 'US-' + IntToStr(1000 + i);
         end;
      adif4 := Tag('CALL', 'K6RE') + BASE_TAIL + Tag('TIME_ON', '130015') +
               Tag('POTA_REF', parks) + '<EOR>';

      (* CASE 1 *)
      payload1 := WRLContactFromADIF(adif1, 'NY4I');
      r1 := Deliver(client, 'case 1: their two-fer, POTA_REF US-0663,US-1234', NewJob(logbook, payload1), last);
      body := nil;
      if last <> nil then
         begin
         body := ParseObject(last.Body);
         end;
      Check((last <> nil) and (last.Method = 'POST') and (Pos('/contacts', last.URL) > 0), 'a POST to /contacts');
      Check(RefsOf(body, 'theirActivities') = 'POTA:US-0663,POTA:US-1234', 'theirActivities = US-0663, US-1234 (' + RefsOf(body, 'theirActivities') + ')');
      Check((last <> nil) and (last.Status = 201), 'HTTP 201');
      Check((r1.Outcome = doConfirmed) and (r1.RemoteId <> ''), 'confirmed with a remote id');
      Check(r1.OperatorNotice = '', 'no operator notice');
      body.Free;

      (* CASE 2 *)
      r2 := Deliver(client, 'case 2: located park, POTA_REF US-4562@US-CA, no STATE', NewJob(logbook, WRLContactFromADIF(adif2, 'NY4I')), last);
      body := nil;
      if last <> nil then
         begin
         body := ParseObject(last.Body);
         end;
      Check(RefsOf(body, 'theirActivities') = 'POTA:US-4562', 'ref US-4562, no @location (' + RefsOf(body, 'theirActivities') + ')');
      Check(StateOf(body) = 'CA', 'state CA (' + StateOf(body) + ')');
      Check((last <> nil) and (last.Status = 201) and (r2.Outcome = doConfirmed), 'HTTP 201, confirmed');
      body.Free;

      (* CASE 3 *)
      payload3 := WRLContactFromADIF(adif3, 'NY4I');
      r3 := Deliver(client, 'case 3: my two-fer MY_POTA_REF US-1234,US-9876@US-NY plus their US-1880', NewJob(logbook, payload3), last);
      body := nil;
      if last <> nil then
         begin
         body := ParseObject(last.Body);
         end;
      Check(RefsOf(body, 'myActivities') = 'POTA:US-1234,POTA:US-9876', 'myActivities = US-1234, US-9876 (' + RefsOf(body, 'myActivities') + ')');
      Check(RefsOf(body, 'theirActivities') = 'POTA:US-1880', 'theirActivities = US-1880 (' + RefsOf(body, 'theirActivities') + ')');
      Check(Pos('@', last.Body) = 0, 'no @location anywhere in the body');
      Check(StateOf(body) = '<absent>', 'no state from my side''s location (' + StateOf(body) + ')');
      Check((last <> nil) and (last.Status = 201) and (r3.Outcome = doConfirmed), 'HTTP 201, confirmed');
      body.Free;

      (* CASE 4 *)
      r4 := Deliver(client, 'case 4: 8 parks on their side', NewJob(logbook, WRLContactFromADIF(adif4, 'NY4I')), last);
      body := nil;
      if last <> nil then
         begin
         body := ParseObject(last.Body);
         end;
      Check((body <> nil) and (body.Find('theirActivities') <> nil) and (body.Find('theirActivities').Count = 7), '7 activities sent');
      Check(RefsOf(body, 'theirActivities') =
            'POTA:US-1001,POTA:US-1002,POTA:US-1003,POTA:US-1004,POTA:US-1005,POTA:US-1006,POTA:US-1007', 'the FIRST 7, in order');
      Check(Pos('activitiesLeftOut', last.Body) = 0, 'the left-out count is not sent');
      Check((last <> nil) and (last.Status = 201) and (r4.Outcome = doConfirmed), 'HTTP 201, confirmed');
      Check(r4.OperatorNotice = Format(SWRLActivitiesLeftOut, [1, 'K6RE']), 'operator notice: "' + r4.OperatorNotice + '"');
      body.Free;

      (* CASE 5: the edit. What the worker holds after case 1 is the payload it
        sent (ConfirmedPayload) and the id the server answered with. *)
      job := NewJob(logbook, WRLContactFromADIF(adif1Edit, 'NY4I'));
      job.RemoteId := r1.RemoteId;
      job.ConfirmedPayload := payload1;
      r5 := Deliver(client, 'case 5: EDIT of case 1, US-1234 removed (PATCH replaces their side)', job, last);
      body := nil;
      if last <> nil then
         begin
         body := ParseObject(last.Body);
         end;
      Check((last <> nil) and (last.Method = 'PATCH') and (r1.RemoteId <> '') and
            (Pos('/contacts/' + r1.RemoteId, last.URL) > 0), 'a PATCH to /contacts/<id of case 1>');
      Check(RefsOf(body, 'theirActivities') = 'POTA:US-0663', 'theirActivities = one activity, US-0663 (' + RefsOf(body, 'theirActivities') + ')');
      Check(KeyCount(body) = 1, 'the PATCH body is that one field only (' + IntToStr(KeyCount(body)) + ' key(s))');
      Check((last <> nil) and (last.Status = 200) and (r5.Outcome = doConfirmed), 'HTTP 200, confirmed');
      body.Free;

      (* CASE 6: the delete of case 3. *)
      job := NewJob(logbook, '');
      job.RemoteId := r3.RemoteId;
      job.ConfirmedPayload := payload3;
      job.Deleted := True;
      r6 := Deliver(client, 'case 6: DELETE of case 3', job, last);
      Check((last <> nil) and (last.Method = 'DELETE') and (r3.RemoteId <> '') and
            (Pos('/contacts/' + r3.RemoteId, last.URL) > 0), 'a DELETE of /contacts/<id of case 3>');
      Check((last <> nil) and (last.Status = 200) and (r6.Outcome = doConfirmed) and r6.Deleted, 'HTTP 200, confirmed, deleted');

      (* WHAT THE MOCK STORED *)
      WriteLn;
      WriteLn('== what the mock stored (GET each contact back)');
      stored := ReadBack(r1.RemoteId, readStatus);
      Check((readStatus = 200) and (RefsOf(stored, 'theirActivities') = 'POTA:US-0663'),
            'case 1 (edited): theirActivities = US-0663 (' + RefsOf(stored, 'theirActivities') + '), state ' + StateOf(stored));
      stored.Free;
      stored := ReadBack(r2.RemoteId, readStatus);
      Check((readStatus = 200) and (RefsOf(stored, 'theirActivities') = 'POTA:US-4562') and (StateOf(stored) = 'CA'),
            'case 2: theirActivities = US-4562 (' + RefsOf(stored, 'theirActivities') + '), state CA (' + StateOf(stored) + ')');
      stored.Free;
      ReadBack(r3.RemoteId, readStatus).Free;
      Check(readStatus = 404, 'case 3 (deleted): the mock answers 404 (' + IntToStr(readStatus) + ')');
      stored := ReadBack(r4.RemoteId, readStatus);
      Check((readStatus = 200) and (stored <> nil) and (stored.Find('theirActivities') <> nil) and
            (stored.Find('theirActivities').Count = 7),
            'case 4: 7 activities stored (' + RefsOf(stored, 'theirActivities') + ')');
      stored.Free;
   finally
      books.Free;
      client.Exchanges.Free;
      client.Free;
   end;
   WriteLn;
   WriteLn('checks: ', gChecks, ', failed: ', gFailed);
   if gFailed = 0 then
      begin
      WriteLn('RESULT: ALL PASS');
      end
   else
      begin
      WriteLn('RESULT: FAILED');
      Halt(1);
      end;
end.
