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
unit uGetScores;
{$I tr4w.inc}
{$IMPORTEDDATA OFF}
interface

uses
  uConfigValues,   // Config -- migrated settings

  TF,
  Version,
  VC,
//  ShellAPI,
  uMults,
  LogEdit,
  PostUnit,
  (* Windows was here for lstrlenA and a file CloseHandle, both of which
    utils_text -- already in this clause -- and the RTL answer; Messages declared
    nothing (2026-09-08). *)
  LogStuff,
  LogDupe,
  LogWind,
  utils_file,
  Classes,
  SysUtils,
  uHTTPDownload,
  uHttpTransport,       // hfPostRedirected (issue 255)
  uCTYDAT,             // Issue #930 -- ctyGetCountryID / ctyGetCQZone / ctyGetITUZone (native Pascal, no cty.dll)
  Tree
  ,
  uScoreBreakdown,      // TBreakdownTotals -- GatherBreakdownTotals fills one
  uTR4WStrings;
function CreateConnectionAndSendReportToGetScores(aParameter: Pointer): DWORD; stdcall;
(* Starts a score post. False when one is still in progress, so nothing new
   was started: the Post Now button says so, the timer ignores it. *)
function RunPOSTGetScoresThread: boolean;
//function MakePOSTRequest: integer;
//function MakePOSTRequestForRDXC2010: integer;
function MakePOSTRequestNew: integer;
procedure ShowGetScoresStatus(Status: string);

(* THE SCORE POST, CONFIGURED BUT NOT YET SENT (issue 256): the request the
   posting thread sends, built in one place so a test sees what the thread
   sends. Plain http:// is allowed (a club server may be plain), and the score
   board's own certificate choice (Settings.Score.VerifyServer) rides on it; the
   shared layer ANDs that with the global master. The caller sets the Body and
   owns the result. *)
function NewScorePostRequest(const aUrl: string): THttpPost;

(* DID A FAILED SCORE POST RUN OUT OF TIME WAITING FOR THE REPLY? (NY4I,
   2026-11-28: report it as a timeout.) True with no status and either the
   transport saying so, or the generic transport's catch-all (hfOther: a read
   that times out is only "Error reading data from socket") after the whole
   reply limit has passed. A sooner failure, or a connect failure, is False. *)
function ScorePostTimedOut(aFailure: THttpFailure; aStatus: integer;
   aElapsedMs, aLimitMs: Int64): boolean;

// Issue #783 -- HamScore RTC support reuses the dynamicresults fragment
// the existing scoreboard poster already builds.  This returns just the
// XML container (no <?xml> prolog, no `xml=` form-encoding prefix), so
// the RTC uploader can wrap it in a multi-container POST.
function BuildDynamicResultsXml: AnsiString;

(* THE TOTALS THE SCORE <breakdown> IS BUILT FROM, copied out of the globals
   CalculateTotals fills (QSOTotals, QSOPointTotals, mo.MTotals) -- every slot,
   the Both column included. Both score messages call this -- the HamScore post
   and the local UDP score -- and then uScoreBreakdown.BuildBreakdownXml, so
   there is one gather and one set of rows. Main thread only: it reads the
   live globals. *)
procedure GatherBreakdownTotals(var aTotals: TBreakdownTotals);
//procedure SendOnLineResultsToRDXC2010Site;

var
  GetScoresPostingID                    : integer;
  GetScoresBuffer                       : array[0..4096 - 1] of AnsiChar;
  GetScoresThreadID                     : TThreadID;
  GetScoresThreadHandle                 : TThreadID;
const

  GSCR                                  = ''; //#13#10;
{
  XML                                   =
    'xml=<?xml version="1.0"?><dynamicresults>' +
    GSCR + '<contest>%s</contest>' +
    GSCR + '<call>%s</call>' +
    GSCR + '<class ops="%s" mode="%s" power="%s" bands="%s"></class>' +
    GSCR + '<breakdown>' +
//    '%s' +
  '</breakdown>' +
    GSCR + '<score>%u</score>' +
    GSCR + '<timestamp>%s</timestamp>' + GSCR + '</dynamicresults>';
}
implementation
uses
   (* SetCharBuffer / CharBufferText -- a fixed AnsiChar buffer written
     and read through its OWN bounds, replacing StrPCopy and
     PAnsiChar(@buf[0]). *)
   utils_text,
  uAppPaths,         // LogOutputFilePath -- where the server's answer is saved
  MainUnit, uAppLogger,
  uPostScoresForm,   // PostScoresShowStatus -- the window is an LCL form
  uCabrilloHeader,   // the Cabrillo header, from settings\tr4w.json
  uSettingsModel,    // Settings.My.ResolvedItuZone
  uContestRegistry,  // ContestIdentity -- the contest's ADIF id
  FCONTEST;          // SentMyState -- the state sent, design 7.11 (M9a)

function RunPOSTGetScoresThread: boolean;
begin
  Result := not ThreadStarted(GetScoresThreadID);
  if Result then
     begin
     logger.Debug('Calling tCreateThread from RunPOSTGetScoresThread');
     GetScoresThreadHandle := tCreateThread(CreateConnectionAndSendReportToGetScores, GetScoresThreadID);
     logger.Debug('Created GetScores thread with threadid of %u',[PtrUInt(GetScoresThreadID)] );
     end;
//  CreateConnectionAndSendReportToGetScores;
end;

function NewScorePostRequest(const aUrl: string): THttpPost;
begin
   Result := THttpPost.Create(aUrl);
   Result.UserAgent     := TR4W_CURRENTVERSION;
   Result.ContentType   := 'application/x-www-form-urlencoded';
   Result.AllowInsecure := True;
   Result.VerifyServer  := Settings.Score.VerifyServer;
   Result.Destination   := 'score posting';
end;

function ScorePostTimedOut(aFailure: THttpFailure; aStatus: integer;
   aElapsedMs, aLimitMs: Int64): boolean;
begin
   Result := (aStatus = 0) and
             ((aFailure = hfIOTimedOut) or
              ((aFailure = hfOther) and (aElapsedMs >= aLimitMs)));
end;

function CreateConnectionAndSendReportToGetScores(aParameter: Pointer): DWORD; stdcall;
var
   post      : THttpPost;
   sURL      : string;
   started   : QWord;
   elapsed   : QWord;
   (* A FILE handle -- OpenReportFile, sWriteFile, CloseReportFile. Not a
     window, and never was. *)
   h         : THandle;
   answerPath: string;
   saved     : boolean;
begin
   Result := 0;   (* the thread exit code -- see TF.TTR4WThreadStart *)
   ShowGetScoresStatus(TC_CONNECT);
   MakePOSTRequestNew; // fills GetScoresBuffer with the URL-encoded POST body

   sURL := Settings.Score.PostingUrl;

   (* THE TRANSPORT IS uHTTPDownload'S (2026-09-09). This built its own
     TIdHTTP and TLS handler, as four other units did; Indy cannot speak to
     OpenSSL 3, so all five had to be found and fixed rather than one.

     PLAINTEXT IS STILL ALLOWED HERE, DELIBERATELY. The posting address is an
     operator setting and a club server on plain http:// is a legitimate
     configuration, which is why AllowInsecure is set -- the shared unit
     refuses http:// unless a caller says otherwise, and this caller says so.
     It is logged as plaintext either way. *)
   post := NewScorePostRequest(sURL);
   try
      post.Body          := CharBufferText(GetScoresBuffer);

      logger.Debug('Score post: URL = %s', [sURL]);
      started := GetTickCount64;
      post.Send;
      elapsed := GetTickCount64 - started;

      if post.StatusCode = 200 then
         begin
         (* THE SERVER'S ANSWER, SAVED FOR DIAGNOSTICS -- AND IT HAD STOPPED
           BEING SAVED AT ALL.

           D7 named this file in the dialog's WM_INITDIALOG handler:
           Format(GetScoresAnswerFileName, '%sscoresserveranswer.html', ...).
           When the window became an LCL form on 2026-08-25 (69e28932) that
           handler went, and the line naming the file went with it. The global
           was never set again, so this opened '', FileCreate failed, and the
           dump was skipped on every post.

           AND D7 NEVER SAVED THE ANSWER EITHER. It wrote GetScoresBuffer,
           which holds the REQUEST body MakePOSTRequestNew built -- nothing read
           the reply into it. The file is called scoresserveranswer.html and
           this comment has always said "server response", so it now writes
           post.Response, which is what both always meant.

           The path is built here, where it is used, rather than in a global
           that exists only to be set once.

           THROUGH THE CHECKED REPORT FILE (issue 313): a full disk leaves the
           previous answer whole rather than a truncated one, and the log says
           which file and why. A log line, not a dialog: this is a diagnostic
           copy, written on the posting thread, and the post itself worked. *)
         answerPath := LogOutputFilePath(wfReport,
                          CharBufferText(TR4W_LOG_PATH_NAME) +
                          'scoresserveranswer.html');
         saved := False;
         if OpenReportFile(h, answerPath) then
            begin
            sWriteFileFromString(h, UTF8Encode(post.Response));
            saved := CloseReportFile(h, True);
            end;
         if not saved then
            begin
            logger.Warn('Score post: the server''s answer was not saved to %s: %s',
                        [answerPath, ReportFileProblem(h)]);
            end;
         ShowGetScoresStatus(TC_UPLOADEDSUCCESSFULLY);
         end
      else
         begin
         logger.Warn('Score post: server returned %d for %s', [post.StatusCode, sURL]);
         if post.Failure = hfPostRedirected then
            begin
            (* Issue 255: the post is never re-sent to a redirect target. The
              operator is told which address the server named and where to
              report it, in the score window rather than a dialog. *)
            ShowGetScoresStatus(post.FailReason);
            end
         else if ScorePostTimedOut(post.Failure, post.StatusCode, elapsed, post.IOMs) then
            begin
            logger.Warn('Score post: timeout after %d ms', [integer(elapsed)]);
            ShowGetScoresStatus(TC_SCOREPOSTTIMEOUT);
            end
         else
            begin
            ShowGetScoresStatus(TC_FAILEDTOCONNECTTOGETSCORESORG);
            end;
         end;

   except
      on E: Exception do
         begin
         logger.Error('Score post failed for %s: %s', [sURL, E.Message]);
         ShowGetScoresStatus(TC_FAILEDTOCONNECTTOGETSCORESORG);
         end;
   end;

   post.Free;
   ClearThread(GetScoresThreadID);
   { CloseThread, not CloseHandle: tCreateThread is FPC's BeginThread, so
     what this holds is a TThreadID and the RTL has the matching pair. }
   CloseThread(GetScoresThreadHandle);
end;

{ CALLED FROM THE UPLOAD WORKER THREAD as well as from the main one --
  CreateConnectionAndSendReportToGetScores runs under tCreateThread and reports
  every stage through here.

  It used to be SetDlgItemTextA against the dialog's static, which was safe from
  a worker BY ACCIDENT: SetDlgItemText is a kernel call and Windows marshals it
  to the window's thread.  The window is an LCL form now and assigning a Caption
  marshals nothing, so the hop is explicit and lives with the form. }
procedure ShowGetScoresStatus(Status: string);
begin
  PostScoresShowStatus(GetTimeString + ' : ' + Status);
end;

{
procedure SendOnLineResultsToRDXC2010Site;
begin
  WinSock2.Send(GetScoresSocket, GetScoresBuffer, MakePOSTRequestForRDXC2010, 0);
end;
}

// Issue #930 -- refactored to call BuildDynamicResultsXml as the single source
// of truth for the <dynamicresults> payload.  Previously this function
// duplicated the entire XML build, with a maintenance comment warning that
// the two had to stay aligned.  Now MakePOSTRequestNew is a thin wrapper that
// prepends the form-encoding key and the XML prolog and writes the result
// into GetScoresBuffer for the legacy 5-minute scoreboard poster.
function MakePOSTRequestNew: integer;
var
   sBody: AnsiString;
   begin
   sBody := AnsiString('xml=<?xml version="1.0"?>') + BuildDynamicResultsXml;
   (* The body is XML built from AnsiString parts and posted as bytes;
     WinAnsi was re-encoding text that is already the bytes to send. *)
   SetCharBuffer(GetScoresBuffer, string(sBody));
   logger.Debug('[MakePOSTRequestNew] %s', [GetScoresBuffer]);
   Result := Length(CharBufferText(GetScoresBuffer));
   end;

// ---------------------------------------------------------------------------
// Issue #783 -- standalone <dynamicresults> builder for the HamScore RTC
// uploader (uHamScore).  Mirrors the XML produced by MakePOSTRequestNew but
// returns an AnsiString so the RTC worker thread can build its own copy
// without sharing the GetScoresBuffer global with the existing 5-minute
// scoreboard poster.
//
// IMPORTANT: when MakePOSTRequestNew's XML schema changes, mirror the change
// here.  The two functions must stay aligned because hamscore.com expects
// the same dynamicresults shape.
// ---------------------------------------------------------------------------

// Issue #930 -- read a Cabrillo-summary field from the Cabrillo header.
// Used for <club> (key=_CLUB), which the
// user enters in the Cabrillo summary dialog (uCbrSum) rather than in a CFG.
function ReadCabrilloSummaryField(const Key: string): string;
begin
   // The Cabrillo header lives in settings\tr4w.json.  CABRILLOSECTION, not
   // the ERMAK section: the scores server takes the standard Cabrillo tags, and an ERMAK contest
   // posts the same club and overlay it always did.
   (* STRAIGHT FROM THE STORE. The value used to be copied into a 256-byte
     buffer and read back out -- once to test it for empty, once through a
     cast of the whole array -- which only capped it at 255 bytes. Trim of
     an empty value is already ''. *)
   Result := Trim(HeaderValue(CABRILLOSECTION, Key));
end;

// Issue #930 -- escape XML special chars so user-entered strings (club name,
// city, etc.) can't break the dynamicresults parser at the receiver.
function XmlEscape(const s: string): string;
var
   i: Integer;
   c: Char;
   begin
   Result := '';
   for i := 1 to Length(s) do
      begin
      c := s[i];
      case c of
         '&': Result := Result + '&amp;';
         '<': Result := Result + '&lt;';
         '>': Result := Result + '&gt;';
         '"': Result := Result + '&quot;';
         '''': Result := Result + '&apos;';
         else
            Result := Result + c;
         end;
      end;
   end;

procedure GatherBreakdownTotals(var aTotals: TBreakdownTotals);
var
  TempBand:     BandType;
  TempMode:     ModeType;
  m:            RemainingMultiplierType;
begin
  for TempBand := Band160 to AllBands do
     begin
     for TempMode := CW to Both do
        begin
        aTotals.QSOs[TempBand, TempMode]   := QSOTotals[TempBand, TempMode];
        aTotals.Points[TempBand, TempMode] := QSOPointTotals[TempBand, TempMode];
        for m := Low(RemainingMultiplierType) to High(RemainingMultiplierType) do
           begin
           aTotals.Mults[TempBand, TempMode, m] := mo.MTotals[TempBand, TempMode, m];
           end;
        end;
     end;
end;

function BuildDynamicResultsXml: AnsiString;
var
  totals:       TBreakdownTotals;
  sContest:     string;
  ts:           string;
  sClub:        string;
  sOverlay:     string;
  sDXCC:        DXMultiplierString;
  sSection:     string;
  sState:       string;
  sGrid4:       string;
  sZone:        string;
  qth:          string;
begin
  (* The contest's ADIF id, asked of the contest -- M1. *)
  sContest := ContestIdentity(Contest).ADIFContestId;

  // <ops> = Settings.My.Call (single-op) -- issue #930.  Multi-op operator-list comes
  // from the Cabrillo summary _OPERATORS in production use; defer until users
  // request it (the spec accepts a single call here for single-op).
  // <club> + <overlay> come from the Cabrillo summary stored in the Cabrillo
  // header (settings\tr4w.json) -- single source of truth with the Cabrillo header.
  sClub    := ReadCabrilloSummaryField('_CLUB');
  (* THE CONTEST'S OVERLAY -- a contest-scoped setting since issue 122
     (2026-11-19), no longer a copy in the header store. *)
  sOverlay := Trim(Settings.Contest.CategoryOverlay);
  if sOverlay = '' then
     begin
     sOverlay := 'N/A';
     end;

  Result := AnsiString(Format(
    '<dynamicresults>' +
    '<soft>TR4W</soft>' +
    '<version>%s</version>' +
    '<contest>%s</contest>' +
    '<call>%s</call>' +
    '<ops>%s</ops>',
    [TR4W_CURRENTVERSION_NUMBER,
     XmlEscape(sContest),
     XmlEscape(string(Settings.My.Call)),
     XmlEscape(string(Settings.My.Call))]));

  if sClub <> '' then
     begin
     Result := Result + AnsiString('<club>' + XmlEscape(sClub) + '</club>');
     end;

  Result := Result + AnsiString(Format(
    '<class ops="%s" mode="%s" power="%s" bands="%s" transmitter="%s" assisted="%s" overlay="%s"></class>',
    [tCategoryOperatorSA[Settings.Contest.CategoryOperator],
     tCategoryModeSA[Settings.Contest.CategoryMode],
     tCategoryPowerSA[Settings.Contest.CategoryPower],
     tCategoryBandSA[Settings.Contest.CategoryBand],
     tCategoryTransmitterSA[Settings.Contest.CategoryTransmitter],
     tCategoryAssistedSA[Settings.Contest.CategoryAssisted],
     XmlEscape(sOverlay)]));

  // <qth> block -- emit only sub-elements whose source is set.
  //
  // Sourcing notes:
  //   <dxcccountry>: CTY.DAT lookup on Settings.My.Call (definitive).
  //   <cqzone>:      CTY.DAT lookup on Settings.My.Call.  Do NOT use MY ZONE -- its
  //                  meaning flips per contest (CQ-zone-mode vs ITU-zone-mode
  //                  per ContestsBooleanArray bit 6), so it cannot be trusted
  //                  as a CQ-zone source.
  //   <iaruzone>:    MY ITU ZONE CFG when explicit (multi-zone country
  //                  override), else CTY.DAT ITU lookup which honors
  //                  per-callsign exceptions in CTY.DAT.
  //   <arrlsection>: MY SECTION CFG, falling back to Cabrillo summary
  //                  [REPORT]/_LOCATION (where users typically enter it).
  //   <stprvoth>:    MY STATE CFG, falling back to Cabrillo summary
  //                  [REPORT]/_ADDRESS-STATE-PROVINCE.
  //   <grid4>/<grid6>: <grid6> when the operator's grid is 6+ chars (all
  //                    capitals, as the scoreboard document's example
  //                    FN36QA; see ScoreboardGrid6);
  //                    <grid4> when 4 chars; nothing when empty.
  sDXCC    := '';
  if Settings.My.Call <> '' then
     begin
     sDXCC := ctyGetCountryID(UTF8Encode(Settings.My.Call));
     end;

  sSection := Trim(Settings.My.ResolvedSection);
  if sSection = '' then
     begin
     sSection := ReadCabrilloSummaryField('_LOCATION');
     end;

  (* The state SENT in this contest -- design 7.11 (M9a). *)
  sState := Trim(SentMyState);
  if sState = '' then
     begin
     sState := ReadCabrilloSummaryField('_ADDRESS-STATE-PROVINCE');
     end;

  sZone := '';
  if Settings.My.Call <> '' then
     begin
     sZone := IntToStr(ctyGetCQZone(Settings.My.Call));
     end;

  // Grid: emit <grid6> when the operator's grid has the subsquare (6+
  // chars), <grid4> when only the 4-char square is known.  The New Contest
  // dialog truncates it to 4 chars for RTC and many other contests
  // (uNewContest.pas:419), so 4 chars is the common case; a 6-char value
  // appears when the user manually set MY GRID in tr4w.ini or used a
  // contest dialog that prompts for the full grid.
  sGrid4 := QthGrid(Settings.My.Grid, Settings.My.ResolvedGrid);

  qth := '';
  if sDXCC <> '' then
     begin
     qth := qth + '<dxcccountry>' + XmlEscape(string(sDXCC)) + '</dxcccountry>';
     end;
  if sZone <> '' then
     begin
     qth := qth + '<cqzone>' + XmlEscape(sZone) + '</cqzone>';
     end;
  if Settings.My.ResolvedItuZone > 0 then
     begin
     qth := qth + '<iaruzone>' + IntToStr(Settings.My.ResolvedItuZone) + '</iaruzone>'
     end
  else if Settings.My.Call <> '' then
     begin
     qth := qth + '<iaruzone>' + IntToStr(ctyGetITUZone(Settings.My.Call)) + '</iaruzone>';
     end;
  if sSection <> '' then
     begin
     qth := qth + '<arrlsection>' + XmlEscape(sSection) + '</arrlsection>';
     end;
  if sState <> '' then
     begin
     qth := qth + '<stprvoth>' + XmlEscape(sState) + '</stprvoth>';
     end;
  if Length(sGrid4) >= 6 then
     begin
     qth := qth + '<grid6>' +
       XmlEscape(ScoreboardGrid6(sGrid4)) +
       '</grid6>'
     end
  else if Length(sGrid4) >= 4 then
     begin
     qth := qth + '<grid4>' + XmlEscape(UpperCase(Copy(sGrid4, 1, 4))) + '</grid4>';
     end;
  if qth <> '' then
     begin
     Result := Result + AnsiString('<qth>' + qth + '</qth>');
     end;

  (* THE ROWS ARE uScoreBreakdown'S: one all-modes row per band and one
    total/ALL summary, each multiplier labelled by the contest -- DXLog's
    shape. This used to write every (band, mode) combination the multiplier
    sheet keeps, so the scorer saw each count four times (RTC, 2026-11-01).
    The local UDP score message builds the same rows from the same gather. *)
  GatherBreakdownTotals(totals);

  Result := Result + AnsiString('<breakdown>') +
            BuildBreakdownXml(totals, ContestIdentity(Contest));

  tGetSystemTime;
  ts := SystemTimeToString(UTC);
  Result := Result + AnsiString(Format(
    '</breakdown><score>%d</score><timestamp>%s</timestamp></dynamicresults>',
    [TotalScore, ts]));
end;

end.

