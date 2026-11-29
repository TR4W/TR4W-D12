unit uCloudlogClient;
{$I tr4w.inc}
(* THE CLOUDLOG / WAVELOG CLIENT (issue 204). One API serves both programs:

      POST <base>/api/qso      (an instance served through index.php enters
                                 <base> as https://host/index.php)
      {"key": ..., "station_profile_id": ..., "type": "adif", "string": <ADIF>}

   THE KEY TRAVELS IN THE BODY, not in an Authorization header, so
   THttpRequest.BearerToken is the wrong mechanism (it would add a header the
   server never reads). The request names the key as its Password with no
   Username: uHTTPDownload scrubs Password out of every log line it writes
   (the [HTTP] DEBUG line carries the body) and the transport sends basic
   authentication only when Username is not empty. Pinned in uTestCloudlog.

   WHAT THE SERVERS ANSWER (read from the Wavelog and Cloudlog sources,
   Api.php and Logbook_model.php, 2026-11-07):
      201  created  - Wavelog: adif_count, adif_errors, messages
                      Cloudlog: imported_count, messages
                      A 201 does NOT prove an import: Cloudlog answers 201 even
                      when every record was refused (a duplicate), so the COUNT
                      is what is checked, against the one record we send.
      400  abort    - Wavelog: the import reported an error (a duplicate or a
                      validation failure). A refusal of THIS contact.
      401           - bad key, a station profile the key's owner does not own,
                      and (Cloudlog) a STATION_CALLSIGN that does not match the
                      profile's, or an empty call.
      403           - Wavelog: a read-only key.
      200  failed   - malformed JSON (Wavelog and Cloudlog both answer 200).
      429           - Wavelog's rate limit, with a Retry-After.

   THERE IS NO EDIT AND NO DELETE ENDPOINT, and a re-POST is no substitute: both
   servers refuse a record whose call, minute, band, mode and station match one
   they hold as a duplicate (Wavelog 400, Cloudlog imported_count 0), and a
   re-POST with a changed key field creates a SECOND row. So an edit or a delete
   of a contact already delivered settles as an explicit FAILURE the operator
   sees (design doc: an unsupported operation fails visibly, never reports
   success). A contact never delivered is simply sent (edit) or cancelled
   locally (delete). *)
interface
uses uExternalDeliveryClient, uExternalDelivery, uHTTPDownload, uHttpTransport,
   uExternalLoggerRegistry;
const
   (* Local delivery marker, never sent anywhere. The outbox needs a nonempty
      remote identity on a confirmed creation and these servers return none; the
      marker also tells a later job "created remotely" from "never sent". *)
   CLOUDLOG_CREATED_MARKER = 'cloudlog:created';
type
   TCloudlogClient = class(TExternalDeliveryClient)
   private
      FBaseUrl, FProfileId, FKey: string;
      function Post(const aAdif: string): TExternalDeliveryResult;
   protected
      function NewRequest(const aURL: string): THttpRequest; virtual;
   public
      constructor Create(const aBaseUrl, aProfileId, aApiKey: string);
      function Deliver(const aJob: TDeliveryJob): TExternalDeliveryResult; override;
      (* THE EDITOR'S "FIND..." (NY4I, 2026-11-24): ONE read-only GET of
         <base>/api/station_info/<key>, which lists the station locations the
         key's owner has. aChoices gets one row per station (Value = the
         station_id, the number the Station profile wants). Returns '' when at
         least one was found, else the sentence to show the operator. Worker-
         thread safe; sends no contact. The key is in the URL PATH, so it is
         also the request's Password (no Username): the shared layer scrubs it
         out of every line it writes, URL included. The base is the editor's
         unsaved text; AllowInsecure and VerifyServer are the client's own. *)
      function ReadStations(const aChoices: TLoggerChoices): string;
   end;
(* base + '/api/qso', with trailing slashes on the base dropped. *)
function CloudlogQsoUrl(const aBaseUrl: string): string;
(* base + '/api/station_info/' + the key encoded as ONE path segment
   (uHTTPDownload.EncodeUrlSegment, the form ScrubSecret masks). *)
function CloudlogStationInfoUrl(const aBaseUrl, aKey: string): string;
(* The station_info answer as a pick list: False when aBody is not a JSON array
   (an HTML page, an error object); True for an array, which may be empty.
   One row per element that has a station_id made of digits, as a number or a
   string. Display = 'id - name (call)', with ' [inactive]' (the word is
   SLoggerFindInactive) when station_active is 0, false or "0". Other fields
   (Wavelog sends many) are ignored; a missing name or call is just left out. *)
function CloudlogParseStations(const aBody: string; const aChoices: TLoggerChoices): boolean;
(* THE WHOLE OUTCOME AS WORDS, pure: what the request ended as (aFailure,
   aStatus, aBody) to the sentence the operator reads, '' when the list was
   filled. 401 and 404 and the not-sent kinds each have their own sentence. *)
function CloudlogFindOutcomeText(aFailure: THttpFailure; aStatus: integer;
   const aBody: string; const aChoices: TLoggerChoices): string;
(* WHICH 401 IT WAS. The servers answer 401 for several problems and say which
   in the JSON body's "reason" (read from Api.php, 2026-11-24):
      'station id does not belong to the API key owner.'  CLOUDLOG_STATION_NOT_OWNED
      'station callsign does not match ... profile.'      CLOUDLOG_CALLSIGN_MISMATCH
      'missing api key' / 'missing or wrong api key'      CLOUDLOG_KEY_REJECTED
   anything else, an unreadable body or no reason        CLOUDLOG_UNAUTHORIZED
   The station-id text also contains "api key", so it is tested first. Pure. *)
function CloudlogUnauthorizedCode(const aBody: string): string;
implementation
uses SysUtils, fpjson, uJSON, uAppStrings;

(* The address as typed, without surrounding blanks or trailing slashes: the one
   tidy-up both URLs below share. *)
function TidyBase(const aBaseUrl: string): string;
begin
   Result := Trim(aBaseUrl);
   while (Result <> '') and (Result[Length(Result)] = '/') do
      begin
      Delete(Result, Length(Result), 1);
      end;
end;

function CloudlogQsoUrl(const aBaseUrl: string): string;
begin
   Result := TidyBase(aBaseUrl) + '/api/qso';
end;

function CloudlogStationInfoUrl(const aBaseUrl, aKey: string): string;
begin
   Result := TidyBase(aBaseUrl) + '/api/station_info/' + EncodeUrlSegment(aKey);
end;

(* A station_id is the NUMBER the Station profile wants: digits only. *)
function AllDigits(const aText: string): boolean;
var
   i: integer;
begin
   Result := aText <> '';
   for i := 1 to Length(aText) do
      begin
      if not (aText[i] in ['0'..'9']) then
         begin
         Result := False;
         Exit;
         end;
      end;
end;

(* One member as text: '' when it is absent, null, an object or an array (AsString
   of a null RAISES, and a station with a null name must not end the list). *)
function MemberText(aObject: TJSONObject; const aName: string): string;
var
   item: TJSONData;
begin
   Result := '';
   item := aObject.Find(AnsiString(aName));
   if (item <> nil) and (item.JSONType in [jtString, jtNumber, jtBoolean]) then
      begin
      Result := item.AsString;
      end;
end;

function CloudlogParseStations(const aBody: string; const aChoices: TLoggerChoices): boolean;
var
   root: TJSONData;
   item: TJSONObject;
   i: integer;
   id, name, call, flag, text, labelText: string;
begin
   Result := False;
   root := nil;
   try
      try
         root := GetJSON(UTF8Encode(aBody));
      except
         Exit;
      end;
      if (root = nil) or (root.JSONType <> jtArray) then
         begin
         Exit;
         end;
      Result := True;
      for i := 0 to root.Count - 1 do
         begin
         if root.Items[i].JSONType <> jtObject then
            begin
            Continue;
            end;
         item := TJSONObject(root.Items[i]);
         id := Trim(MemberText(item, 'station_id'));
         if not AllDigits(id) then
            begin
            Continue;
            end;
         name := Trim(MemberText(item, 'station_profile_name'));
         call := Trim(MemberText(item, 'station_callsign'));
         flag := LowerCase(Trim(MemberText(item, 'station_active')));
         text := id;
         labelText := name;
         if call <> '' then
            begin
            if labelText <> '' then
               begin
               labelText := labelText + ' ';
               end;
            labelText := labelText + '(' + call + ')';
            end;
         (* The list line: 'id - name (call)', or 'id (call)' for a station with no
            name; the name kept for the box is 'name (call)' either way. *)
         if name <> '' then
            begin
            text := text + ' - ' + labelText;
            end
         else if call <> '' then
            begin
            text := text + ' ' + labelText;
            end;
         if (flag = '0') or (flag = 'false') or (flag = 'n') or (flag = 'no') then
            begin
            text := text + ' [' + SLoggerFindInactive + ']';
            end;
         aChoices.Add(id, text, labelText);
         end;
   finally
      root.Free;
   end;
end;

function CloudlogFindOutcomeText(aFailure: THttpFailure; aStatus: integer;
   const aBody: string; const aChoices: TLoggerChoices): string;
begin
   Result := '';
   case aFailure of
      hfNone:
         begin
         end;
      hfPlaintextNotAllowed:
         begin
         Result := SLoggerFindPlainHttp;
         Exit;
         end;
      hfBadScheme:
         begin
         Result := SLoggerFindBadAddress;
         Exit;
         end;
      hfTlsUnavailable, hfTlsLibraryFault, hfTrustUnavailable,
      hfVerificationUnavailable, hfVerificationFailed:
         begin
         Result := SLoggerFindSecure;
         Exit;
         end;
   else
      begin
      Result := SLoggerFindNoAnswer;
      Exit;
      end;
   end;
   if aStatus = 200 then
      begin
      if not CloudlogParseStations(aBody, aChoices) then
         begin
         Result := SLoggerFindNotList;
         end
      else if aChoices.Count = 0 then
         begin
         Result := SLoggerFindEmpty;
         end;
      Exit;
      end;
   if aStatus = 401 then
      begin
      Result := SLoggerFind401;
      end
   else if aStatus = 404 then
      begin
      Result := SLoggerFind404;
      end
   else if (aStatus >= 300) and (aStatus < 400) then
      begin
      Result := SLoggerWhyCloudlogRedirect;
      end
   else
      begin
      Result := UnicodeFormat(SLoggerFindHttp, [aStatus]);
      end;
end;

function CloudlogUnauthorizedCode(const aBody: string): string;
var
   root: TJSONData;
   reason: string;
begin
   Result := 'CLOUDLOG_UNAUTHORIZED';
   if aBody = '' then
      begin
      Exit;
      end;
   root := nil;
   try
      try
         root := GetJSON(UTF8Encode(aBody));
         if root.JSONType <> jtObject then
            begin
            Exit;
            end;
         reason := LowerCase(JSONGetStr(TJSONObject(root), 'reason', ''));
      except
         Exit;
      end;
      if Pos('does not belong', reason) > 0 then
         begin
         Result := 'CLOUDLOG_STATION_NOT_OWNED';
         end
      else if Pos('callsign', reason) > 0 then
         begin
         Result := 'CLOUDLOG_CALLSIGN_MISMATCH';
         end
      else if Pos('api key', reason) > 0 then
         begin
         Result := 'CLOUDLOG_KEY_REJECTED';
         end;
   finally
      root.Free;
   end;
end;

constructor TCloudlogClient.Create(const aBaseUrl, aProfileId, aApiKey: string);
begin
   inherited Create;
   FBaseUrl := aBaseUrl;
   FProfileId := aProfileId;
   FKey := aApiKey;
end;

function TCloudlogClient.NewRequest(const aURL: string): THttpRequest;
begin
   Result := THttpRequest.Create(aURL);
end;

(* A count the server reported, as a number. False when it is absent or not one. *)
function ReadCount(const aRoot: TJSONObject; const aName: string; out aCount: Int64): boolean;
var
   value: TJSONData;
begin
   aCount := 0;
   value := aRoot.Find(AnsiString(aName));
   Result := (value <> nil) and (value.JSONType = jtNumber);
   if Result then
      begin
      aCount := value.AsInt64;
      end;
end;

function TCloudlogClient.Post(const aAdif: string): TExternalDeliveryResult;
var
   request: THttpRequest;
   body: TJSONObject;
   root: TJSONData;
   status: string;
   imported, count, errors: Int64;
begin
   (* Anything not classified below is "may have been imported, cannot tell":
      uncertain and paused, never replayed blindly. *)
   Result := Default(TExternalDeliveryResult);
   Result.Outcome := doUncertain;
   Result.Pause := True;
   Result.ErrorCode := 'CLOUDLOG_RESPONSE_REQUIRES_REVIEW';
   body := TJSONObject.Create;
   request := NewRequest(CloudlogQsoUrl(FBaseUrl));
   try
      StampRequest(request);
      body.Add('key', UTF8Encode(FKey));
      body.Add('station_profile_id', UTF8Encode(FProfileId));
      body.Add('type', 'adif');
      body.Add('string', UTF8Encode(aAdif));
      request.Method := 'POST';
      request.Body := UTF8Decode(body.AsJSON);
      request.ContentType := 'application/json';
      request.UserAgent := 'TR4W';
      (* THE KEY IS SCRUBBED AS A PASSWORD: no Username, so no Authorization
         header is made, but every log line has it masked. *)
      request.Password := FKey;
      request.Sensitive := True;
      request.FollowRedirects := False;
      (* NY4I, 2026-11-19: the POST is repeated at a redirect target, same body
        (the key is in it) and headers, but ONLY at the same host and port
        (THttpRequest.RepostOnRedirect); anything else is reported below. *)
      request.RepostOnRedirect := True;
      request.ConnectMs := 5000;
      request.IOMs := 20000;
      (* The 201 echoes the whole ADIF string back. *)
      request.MaxResponseBytes := 262144;
      request.Send;
      (* Kept here, the one place every outcome below has passed. *)
      KeepServerMessage(request, Result);
      Result.Status := request.StatusCode;
      if ApplyNothingSent(request, 'CLOUDLOG_', 'Cloudlog', Result) then
         begin
         Exit;
         end;
      if ApplyRateLimited(request, 'CLOUDLOG_', Result) then
         begin
         Exit;
         end;
      if Result.Status = 401 then
         begin
         (* The key, the station profile, or (Cloudlog) the STATION_CALLSIGN. The
            worker stops on 401 and keeps the work. *)
         Result.Outcome := doFailed;
         Result.ErrorCode := CloudlogUnauthorizedCode(request.Response);
         Exit;
         end;
      if Result.Status = 403 then
         begin
         Result.Outcome := doFailed;
         Result.ErrorCode := 'CLOUDLOG_READ_ONLY_KEY';
         Exit;
         end;
      if Result.Status = 303 then
         begin
         (* 303 (issue 255): "the POST was handled, the result is at that
            address". It is never repeated, and it is NOT "nothing imported":
            uncertain and paused (the default above), never replayed blindly. *)
         Exit;
         end;
      if (Result.Status >= 300) and (Result.Status < 400) then
         begin
         (* A redirect that RepostOnRedirect did not repeat (a 303, another
            host, https to http, too many). The usual cause is a wrong base
            address; nothing was imported. *)
         Result.Outcome := doFailed;
         Result.ErrorCode := 'CLOUDLOG_REDIRECT';
         Exit;
         end;
      if (Result.Status >= 400) and (Result.Status < 500) and (Result.Status <> 400) then
         begin
         (* 404 (a wrong base address), 405, 413, ...: the request was refused
            before any import, and nothing here will cure itself. *)
         Result.Outcome := doFailed;
         Result.ErrorCode := 'CLOUDLOG_HTTP_' + string(IntToStr(Result.Status));
         Exit;
         end;
      if (Result.Status <> 200) and (Result.Status <> 201) and (Result.Status <> 400) then
         begin
         (* 5xx, 1xx, 202...: the import may or may not have happened. *)
         Exit;
         end;
      root := nil;
      try
         try
            root := GetJSON(UTF8Encode(request.Response));
            if root.JSONType <> jtObject then
               begin
               Exit;
               end;
            status := JSONGetStr(TJSONObject(root), 'status', '');
            if Result.Status = 400 then
               begin
               Result.Outcome := doFailed;
               if status = 'abort' then
                  begin
                  (* This contact was refused (a duplicate, a validation error).
                     Settled once and visible; the destination keeps working. *)
                  Result.Pause := False;
                  Result.ErrorCode := 'CLOUDLOG_IMPORT_REJECTED';
                  end
               else
                  begin
                  Result.ErrorCode := 'CLOUDLOG_HTTP_400';
                  end;
               Exit;
               end;
            if status = 'failed' then
               begin
               (* HTTP 200: the request itself was malformed. A defect, not a
                  refusal of one contact, so the destination pauses. *)
               Result.Outcome := doFailed;
               Result.ErrorCode := 'CLOUDLOG_REQUEST_REFUSED';
               Exit;
               end;
            if (Result.Status <> 201) or (status <> 'created') then
               begin
               Exit;
               end;
            (* 201 created. We sent ONE record; count what the server says it took. *)
            if ReadCount(TJSONObject(root), 'imported_count', imported) then
               begin
               (* Cloudlog. *)
               if imported = 1 then
                  begin
                  Result.Outcome := doConfirmed;
                  end
               else if imported = 0 then
                  begin
                  Result.Outcome := doFailed;
                  Result.Pause := False;
                  Result.ErrorCode := 'CLOUDLOG_IMPORT_REJECTED';
                  Exit;
                  end
               else
                  begin
                  Exit;
                  end;
               end
            else if ReadCount(TJSONObject(root), 'adif_count', count) and
                    ReadCount(TJSONObject(root), 'adif_errors', errors) then
               begin
               (* Wavelog. *)
               if (count = 1) and (errors = 0) then
                  begin
                  Result.Outcome := doConfirmed;
                  end
               else if (count = 0) or (errors > 0) then
                  begin
                  Result.Outcome := doFailed;
                  Result.Pause := False;
                  Result.ErrorCode := 'CLOUDLOG_IMPORT_REJECTED';
                  Exit;
                  end
               else
                  begin
                  Exit;
                  end;
               end
            else
               begin
               Exit;
               end;
            Result.RemoteId := CLOUDLOG_CREATED_MARKER;
            Result.Pause := False;
            Result.ErrorCode := '';
         except
            on E: Exception do
               begin
               Result.ErrorCode := 'CLOUDLOG_INVALID_RESPONSE';
               if Result.Status = 400 then
                  begin
                  (* Refused, in a form we cannot read: still a refusal. *)
                  Result.Outcome := doFailed;
                  end;
               end;
         end;
      finally
         root.Free;
      end;
   finally
      request.Free;
      body.Free;
   end;
end;

function TCloudlogClient.ReadStations(const aChoices: TLoggerChoices): string;
var
   request: THttpRequest;
begin
   (* An empty key is refused BEFORE a request: ScrubSecret leaves text alone
      for an empty secret, and a locked vault leaves the box empty. *)
   if Trim(FBaseUrl) = '' then
      begin
      Result := SLoggerFindNoAddress;
      Exit;
      end;
   if FKey = '' then
      begin
      Result := SLoggerFindNoKey;
      Exit;
      end;
   request := NewRequest(CloudlogStationInfoUrl(FBaseUrl, FKey));
   try
      StampRequest(request);
      request.Method := 'GET';
      request.UserAgent := 'TR4W';
      (* THE KEY IS IN THE URL PATH: named as the Password, with no Username,
         so no Authorization header is made but the shared layer masks it (and
         its encoded form) in every line it writes -- the request, the failure,
         the refusal and the redirect lines. *)
      request.Password := FKey;
      request.Sensitive := True;
      (* Not followed: a followed redirect hands the caller a FinalURL, and a
         redirect on a read means the address is wrong (the sentence says so). *)
      request.FollowRedirects := False;
      request.ConnectMs := 5000;
      request.IOMs := 10000;
      (* Wavelog adds many fields to every station. *)
      request.MaxResponseBytes := 262144;
      request.Send;
      Result := CloudlogFindOutcomeText(request.Failure, request.StatusCode,
         request.Response, aChoices);
   finally
      request.Free;
   end;
end;

function TCloudlogClient.Deliver(const aJob: TDeliveryJob): TExternalDeliveryResult;
begin
   Result := Default(TExternalDeliveryResult);
   (* Pause is False on every local outcome below, on purpose: the worker halts
      the whole destination on Pause, and one unsupported edit must not. Status
      0 spends no API budget and adds no back-off. *)
   Result.Outcome := doFailed;
   Result.Pause := False;
   if aJob.Deleted and (aJob.RemoteId = '') then
      begin
      (* Never created remotely: nothing to delete. *)
      Result.Outcome := doConfirmed;
      Exit;
      end;
   if aJob.Deleted then
      begin
      Result.ErrorCode := 'CLOUDLOG_DELETE_UNSUPPORTED';
      Exit;
      end;
   if aJob.RemoteId <> '' then
      begin
      Result.ErrorCode := 'CLOUDLOG_EDIT_UNSUPPORTED';
      Exit;
      end;
   if (FBaseUrl = '') or (FProfileId = '') or (FKey = '') then
      begin
      Result.Pause := True;
      Result.ErrorCode := 'CLOUDLOG_SETUP_REQUIRED';
      Exit;
      end;
   Result := Post(aJob.Payload);
end;
end.
