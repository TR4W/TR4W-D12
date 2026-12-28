{
 Copyright Dmitriy Gulyaev UA4WLI 2015.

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
unit uCheckLatestVersion;
{$I tr4w.inc}

(* IS THERE A NEWER TR4W? -- ASKED OF A JSON ENDPOINT, OVER INDY.

  NY4I, 2026-09-08, and this is a PLACEHOLDER by his description: "assume the
  uCheckLatestVersion will call a URL on https://tr4w.net/version.json and that
  file [has] a single field called version. Use Indy to get the file. If you
  get an error accessing it, just [log] it in the log. We will update the exact
  fields in the file (and to handle multi-platform) later."

  WHAT THIS REPLACED, because the shape of it is the reason the feature was
  switched off. It was a hand-written HTTP/1.1 request pushed down a RAW
  WINSOCK SOCKET on port 80, followed by `Sleep(2000)` ON THE UI THREAD, a
  single `recv` into a shared global buffer, and a hunt for the blank line that
  separates headers from body. Whatever came back after that blank line WAS
  TREATED AS THE VERSION. So when tr4w.net answered with a Cloudflare error
  page, the operator was shown

      The last version on server: <html><head><title>400 Bad Request</title>...

  and invited to download it. That is why Check for Updates came off the menu
  on 2026-08-28, and why the fix is a PARSEABLE endpoint rather than a tidier
  socket: a JSON object either has a `version` string or it does not.

  ERRORS ARE LOGGED, NEVER SHOWN. A failed update check is not the operator's
  problem in the middle of a contest, and the old code's habit of showing them
  whatever arrived is exactly what this removes. The only things that reach the
  screen are the two real answers: you are current, or here is a newer one.

  THE REQUEST RUNS ON A WORKER THREAD (issues 194 and 249, 2026-11-15). It was
  synchronous on the UI thread; now only the answer -- the "you are current"
  message or the download question -- is shown on the main thread. The timeouts
  below still bound the worker, and are short on purpose. *)

interface

uses
  Version;        // TR4W_WEBSITE; and TR4W_CURRENTVERSION, TR4W_CURRENTVERSION_NUMBER

const
  (* PROVISIONAL, and expected to change -- NY4I: "We will update the exact
    fields in the file (and to handle multi-platform) later." Both the URL and
    the field name are here so that change is one edit.

    BUILT FROM Version.TR4W_WEBSITE, the one spelling of the site, and in the
    interface so uTestTR4WWebsite can pin it:
    https://tr4w.net/version.json -- written out for
    build\referenced-urls.txt (issue 248), whose endpoint row probes it. *)
  VERSION_URL   = TR4W_WEBSITE + '/version.json';

procedure CheckLatestVersion;

(* THE PROGRAM IS EXITING (review M15): a check still in flight shows nothing
  when it finishes -- no "you are current" box and no download question over a
  closing program -- and no new check starts. Main thread, from
  MainUnit.tr4w_ShutDown. NOT A JOIN: the worker is not waited for (up to 5 s
  to connect and 5 s to read); off Windows it may still be in the request, and
  log, after Log4D's finalization. *)
procedure VersionCheckShutdown;

implementation

uses
  SysUtils,
  Classes,
  uHTTPDownload,
  IdComponent,
  fpjson,
  LCLType,        // IDYES -- what YesOrNo answers with
  uJSON,          // GetJSON + the TJSONObject helpers, as the settings store uses
  VC,             // TR4W_DOWNLOAD_LINK
  TF,             // OpenURL
  MainUnit, uAppLogger,       // logger, YesOrNo, ShowMessage
  uTR4WStrings;

const
  (* The field VERSION_URL's document carries -- see VERSION_URL in the
    interface, which this changes with. *)
  VERSION_FIELD = 'version';

  { Short on purpose: this runs on the calling thread, so the worst case is how
    long the operator waits for a window that was never important. }
  CONNECT_TIMEOUT_MS = 5000;
  READ_TIMEOUT_MS    = 5000;

{ The body of VERSION_URL, or '' with the reason logged. }
function FetchVersionDocument: string;
var
   why: string;
begin
   (* THE TRANSPORT IS uHTTPDownload'S, NOT THIS UNIT'S (2026-09-09).

     This built its own TIdHTTP and its own TLS handler, as four other units
     also did. That is five copies of a transport, and it cost exactly what a
     copy always costs: when Indy turned out to be unable to speak to OpenSSL 3
     -- it finds the library and refuses it -- there were five places to find
     rather than one.

     EVERY failure still ends in the log and nowhere else: no network, no DNS,
     a TLS refusal, a 404, a timeout. The operator is told nothing, which is
     the instruction and also the right answer -- see the header. *)
   logger.Debug('[VersionCheck] GET %s', [VERSION_URL]);

   (* FIVE SECONDS, NOT THE SHARED DEFAULT: this runs at startup, and the
     program should not wait thirty seconds on a server that is not answering
     before it shows the operator a window. *)
   if not HttpGetText(VERSION_URL, Result, why,
                      'TR4W ' + string(TR4W_CURRENTVERSION_NUMBER),
                      CONNECT_TIMEOUT_MS, READ_TIMEOUT_MS) then
      begin
      logger.Error('[VersionCheck] %s could not be read (%s)',
                   [VERSION_URL, why]);
      Result := '';
      end;
end;

(* The one field, or '' with the reason logged.

  GetJSON RAISES on malformed input rather than returning nil, which is the
  fpjson behaviour uJSON's header calls out -- so the parse is inside the try
  as much as the fetch is. A body that is not an object, or an object without
  a `version` STRING, is the Cloudflare-error case in its modern form and is
  treated as a failure rather than as a version. *)
function VersionFrom(const aBody: string): string;
var
   data : TJSONData;
   obj  : TJSONObject;
   val  : TJSONValue;
begin
   Result := '';
   if Trim(aBody) = '' then
      begin
      logger.Error('[VersionCheck] %s returned an empty document', [VERSION_URL]);
      Exit;
      end;

   data := nil;
   try
      try
         (* UTF8Encode, not an implicit narrowing: GetJSON takes UTF8String
           and Indy hands back a UnicodeString, so the conversion happens
           either way. Stated here, and it is the RIGHT conversion -- a JSON
           document is UTF-8 by definition, so encoding it is what the parser
           expects rather than a lossy cast to the ANSI codepage. *)
         data := GetJSON(UTF8Encode(aBody));
      except
         on E: Exception do
            begin
            logger.Error('[VersionCheck] %s is not JSON (%s: %s)',
                         [VERSION_URL, E.ClassName, E.Message]);
            Exit;
            end;
      end;

      if not (data is TJSONObject) then
         begin
         logger.Error('[VersionCheck] %s is JSON but not an object', [VERSION_URL]);
         Exit;
         end;

      obj := TJSONObject(data);
      val := obj.GetValue(VERSION_FIELD);
      if (val <> nil) and (val is TJSONString) then
         begin
         Result := JSONText(val);
         end;
      if Result = '' then
         begin
         logger.Error('[VersionCheck] %s has no "%s" string field',
                      [VERSION_URL, VERSION_FIELD]);
         end;
   finally
      data.Free;
   end;
end;

(* WHAT THE OPERATOR IS TOLD ONCE THE WORKER HAS THE ANSWER. Main thread only:
  it shows a message or asks a question. *)
procedure ReportLatestVersion(const latest: string);
var
   current : string;
begin
   if latest = '' then
      begin
      { Already logged, with the reason. Nothing reaches the screen. }
      Exit;
      end;

   current := string(TR4W_CURRENTVERSION_NUMBER);
   logger.Info('[VersionCheck] server says %s, this build is %s', [latest, current]);

   (* A PLAIN STRING COMPARE, and it is not good enough -- stated rather than
     hidden. '5.0.10' sorts BELOW '5.0.9' this way. The old code had the same
     flaw with StrComp, so this is not a regression, and a proper component
     compare belongs with the endpoint's real shape when NY4I settles the
     multi-platform fields. *)
   if latest = current then
      begin
      ShowMessage(TC_YOU_ARE_USING_THE_LATEST_VERSION + ' - ' + current + '.');
      Exit;
      end;

   if latest < current then
      begin
      { Ahead of the server -- a test build. Say nothing to the operator. }
      logger.Info('[VersionCheck] this build is newer than the server''s; nothing to offer');
      Exit;
      end;

   if YesOrNo(SysUtils.Format('%s: %s. %s: %s.'#13#10'%s',
                              [TC_VERSIONONSERVER, latest,
                               TC_THISVERSION2, current,
                               TC_DOWNLOADIT])) = IDYES then
      begin
      OpenURL(TR4W_DOWNLOAD_LINK);
      end;
end;

(* THE FETCH RUNS ON A WORKER, THE ANSWER IS SHOWN ON THE MAIN THREAD (issues 194
  and 249). Same pattern as uCTYUpdate's DownloadCTYAsync: the thread stores its
  result during Execute, and OnTerminate -- which the RTL raises through
  Synchronize -- runs the report on the main thread. *)
type
   TVersionCheckThread = class(TThread)
   private
      FLatest: string;
      procedure ReportChecked(Sender: TObject);
   protected
      procedure Execute; override;
   public
      constructor Create;
   end;

var
   (* Main thread only: a second menu click while one check is in flight is
     ignored rather than stacking a second request. *)
   GCheckRunning: boolean = False;
   (* Main thread only: set by VersionCheckShutdown. *)
   GShuttingDown: boolean = False;

constructor TVersionCheckThread.Create;
begin
   inherited Create(True);
   OnTerminate     := ReportChecked;
   FreeOnTerminate := True;
end;

procedure TVersionCheckThread.Execute;
begin
   FLatest := '';
   try
      FLatest := VersionFrom(FetchVersionDocument);
   except
      on E: Exception do
         begin
         logger.Error('[VersionCheck] the check failed (%s: %s)',
                      [E.ClassName, E.Message]);
         FLatest := '';
         end;
   end;
end;

procedure TVersionCheckThread.ReportChecked(Sender: TObject);
begin
   GCheckRunning := False;
   if GShuttingDown then
      begin
      Exit;
      end;
   ReportLatestVersion(FLatest);
end;

procedure CheckLatestVersion;
begin
   if GCheckRunning or GShuttingDown then
      begin
      Exit;
      end;
   GCheckRunning := True;
   TVersionCheckThread.Create.Resume;
end;

procedure VersionCheckShutdown;
begin
   GShuttingDown := True;
end;

end.
