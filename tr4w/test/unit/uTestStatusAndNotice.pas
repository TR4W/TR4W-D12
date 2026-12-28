unit uTestStatusAndNotice;
{$I ..\..\src\tr4w.inc}

(* THE TWO CHANNELS THE MAIN WINDOW HAS FOR TELLING THE OPERATOR SOMETHING.

  Until 2026-09-26 there was one -- pnlQuickCommand's caption, written from ~120
  call sites -- and it carried both kinds of message:

     a NOTICE    an EVENT announcement.  "142 QSOs imported".
     a STATUS    a projection of a CONDITION.  "Auth failed - check
                 credentials", which is true until an operator fixes it.

  MIXING THEM MEANT "SET BY ONE PATH, CLEARED BY ANOTHER" WAS ALWAYS POSSIBLE,
  and NY4I measured it: a corrected IC-7760 password connected while the banner
  still read the old authentication failure, because the radio had been REBUILT
  and the thread that wrote the message no longer existed to clear it.

  SO THE ASSERTIONS HERE ARE ABOUT THE SPLIT, not about either channel's text.
  A status must not arm a timer; a notice must; and one owner's panel must be
  unreachable from another owner.  Test_ClearingOneOwnerLeavesTheOthersAlone is
  the one that makes the whole change worth doing -- it is the defect above,
  expressed as something that can no longer happen.

  THE FORM IS LOADED FROM ITS RESOURCE, NOT BUILT IN CODE.  VERIFYING A DESIGNED
  FORM BY REBUILDING IT IN CODE PROVES NOTHING ABOUT THE FORM: the status strip
  and the notice timer live in uMainForm.lfm, and a hand-built TStatusBar with
  four panels would pass while the .lfm carried three.
  Test_TheStripHasOnePanelPerOwner asks the streamed form. *)

interface

uses
   SysUtils, Classes, Forms, ComCtrls, Graphics,
   uTR4WTestFramework,
   uTR4WStrings,    (* TC_CONNECTEDTO and its three siblings -- the PREFIXES
                      both the cluster console and the two status panels use *)
   VC,              (* TStatusOwner, mweQuickCommand *)
   LogRadio,        (* RadioStatusOwner, Radio1, Radio2 *)
   uCrashLog,       (* InstallCrashLog -- see EnsureMainForm; it is what puts
                      the MAIN THREAD on record *)
   uPanelUpdate,    (* PostStatusText / CurrentStatusText -- the marshalled
                      writer and the cache a view reads when it opens; and
                      StatusSubsystemName, the one statement of "a panel names
                      its owner" that a test can reach *)
   uRadioPolling,   (* ShowRadioLinkFailure -- the condition/remedy split *)
   uElementPanel,   (* TElementPanel -- the need-strip cells *)
   uMainGrids,      (* BindMainGrids / SetMultNeedBands -- the need strips *)
   uMainForm,       (* the form, the panels and the notice timer *)
   uTestMainFormHarness; (* EnsureTestMainForm / ReleaseTestMainForm *)

type
   TStatusAndNoticeTests = class(TTestCase)
   private
      (* The designed main window, streamed once.  See EnsureMainForm. *)
      procedure EnsureMainForm;
      procedure ReleaseMainForm;
      (* Drain the LCL's async queue -- which is what PostStatusText hands to --
        for up to budgetMs, or until aOwner's panel reads aWanted. *)
      function  DrainUntilStatus(const aOwner: TStatusOwner;
                                 const aWanted: string;
                                 const aBudgetMs: Cardinal): boolean;
      procedure Drain;
   protected
      procedure Test_TheStripHasOnePanelPerOwner;
      procedure Test_TheNoticeTimerIsAThirtySecondOneShot;
      procedure Test_ANoticeSetsTheCaptionAndArmsTheTimer;
      procedure Test_ASecondNoticeRestartsTheWipe;
      procedure Test_TheWipeClearsTheCaption;
      procedure Test_AnEmptyNoticeClearsAndDisarms;
      procedure Test_ANoticeThatIsNoLongerTrueIsWithdrawn;
      procedure Test_AStatusArmsNoTimer;
      procedure Test_ClearingOneOwnerLeavesTheOthersAlone;
      procedure Test_AStatusWrittenOffTheMainThreadLands;
      procedure Test_PostStatusTextSaysWhetherItTravelled;
      procedure Test_RadioStatusOwnerAnswersForBothSlots;
      procedure Test_ThePanelsSpanTheStrip;
      procedure Test_TheConditionGoesToTheStatusAndTheRemedyToTheNotice;
      procedure Test_TheRemedyIsNotRepeatedOnARetry;
      procedure Test_APanelOpeningLaterCanReadTheCondition;
      procedure Test_EveryStatusNamesItsOwnSubsystem;
      procedure Test_NoStatusOverrunsItsPanel;
      procedure Test_ANotNeededBandIsAnEmptyCellNotAHiddenOne;
      procedure Test_TheMultStripSaysBothOnlyBesideASplitQSOStrip;
      procedure Test_LoggingAQSOTakesItsBandOutOfTheNeedsStrips;
      procedure Test_TheQSONeedsStripOffersOnlyTheContestsBands;
      procedure Test_TheMultNeedsStripOffersOnlyTheContestsBands;
      procedure Test_TheTotalsHeadersNameOnlyTheContestsBands;
      procedure Test_TheSweepstakesMultHeaderNamesTheSection;
      procedure Test_TheMultHeaderIsTheMultiplierInEveryDomesticFileContest;
      procedure Test_TheMultHeaderPinsOfIssue207;
      procedure Test_IOTAMultNeedsFollowAnIslandWorkedOnAnotherBand;
      procedure Test_EUHFCYearNeedFollowsTheRememberedExchange;
      procedure Test_TheNeedsStripTakesASpotsSection;
      procedure Test_ACallHistoryEntryPrefillsAndYieldsToASpot;
      procedure Test_TheSweepstakesPrefillTakesTheSerialInFront;
      procedure Test_TypingACallNeverChangesASpotsM;
      procedure Test_AnInhibitedKeyUpTurnsThePTTIndicator;
      procedure Test_EachRadioWindowShowsItsOwnTransmit;
      procedure Test_APolledTransmitBelongsToItsRadio;
      procedure Test_TheBoxesSayWhatTheyAre;
      procedure Test_ARadioSpeedChangeIsDrawnOnTheMainThread;
      procedure Test_ARadioThatCannotSayItsFrequencyLogsNoOldOne;
      procedure Test_AFrequencyThatIsGoneLeavesTheScreen;
      procedure Test_AContactInSatelliteModeIsLoggedAsTheOperatorSetIt;
      procedure Test_AnInactiveRadioThatCannotSayKeepsItsBand;
      procedure Test_TheCodeSpeedCellIsGreyInDigital;
      procedure Test_ANoticeFromAWorkerThreadIsHandedOverWhole;
      procedure Test_TheCWThreadLeavesTheAutoCQRepeatToTheMainThread;
      procedure Test_TheDVKPlaybackEndIsDrawnOnTheMainThread;
      procedure Test_NoKeyingThreadBodyNamesTheUIWork;
      procedure Test_ApplyProfileStopsAndReopensTheWinKeyer;
      procedure HandleRadioMessage(sMessage: string);
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   uSettingsModel,     (* Settings.Qso / Settings.Mult -- by band, not by mode *)
   uCTYDAT,            (* ctyLoadInCountryFile, ctyLocateCall *)
   uMults,             (* mo -- the multiplier sheet the Mult strip reads *)
   uCallsigns,         (* ClearAllDupeSheets -- the dupe sheet the QSO strip reads *)
   uContestRegistry,   (* ContestHandleOf *)
   uContestFactory,    (* ReleaseActiveContest *)
   LogWind,            (* ActiveBand, ActiveMode *)
   LogStuff,           (* StationInformationCall, the "already shown" latch *)
   LogDupe,            (* Sheet, ClearContestExchange, NumberDifferentMults *)
   LogEdit,            (* ShowStationInformation, SetDXQTHAndPrefix, AddQSOToDupeSheets *)
   LogSubs2,           (* RefreshNeedsAfterLoggedQSO -- issue #100 *)
   PostUnit,           (* Contest -- the active contest's handle *)
   ExtCtrls,           (* TPanel -- MainElement's type *)
   StdCtrls,           (* TEdit -- the exchange box a prefill is typed into *)
   Log4D,              (* TLogLevel, ILogAppender *)
   Tree,               (* CodeSpeed *)
   MainUnit, uAppLogger,           (* logger, PTTIndicatorBack, RefreshMainWindowElementColors *)
   uSpots,             (* SpotsList -- the needs strip reads a spot's section *)
   uTelnet,            (* tCreateAndAddNewSpot -- the first Enter's own spot *)
   uWindowTable,       (* tr4w_WindowsArray -- the band map "exists" *)
   uDXSpotParse,       (* ParseDXSpotLine *)
   uAppStrings,        (* STXInhibitedStatus, STXInhibitedIndicator *)
   uRadioState,        (* RadioState.KeyedRadio -- what the bridge paints from *)
   uStateBridge,       (* InstallStateBridge -- the PTT indicator's painter *)
   uTXInhibitView,     (* ReviewTXInhibit, ResetTXInhibitAlerts -- issue #97 *)
   uTestLogCapture,    (* TCaptureAppender *)
   uTestTXInhibitAlert, (* SetSettledTXState *)
   uRadioPanelForm,     (* the transmit box, issue 549 *)
   uFactoryRadioBase,  (* TFactoryRadioBase -- the speed-reporting probe, #108 *)
   LogDom,             (* DomQTHTable -- issue 207's domestic table *)
   ZoneCont,           (* DomesticCountries -- issue 207 *)
   uContestBase,       (* ContestUsesDomesticFile, TSessionDefaults -- issue 207 *)
   uContestSession,    (* ContestSession -- the exchange kind the remembered text reads *)
   uAppPaths,          (* ExistingDataFile -- issue 207 *)
   uTestContestObjects, (* ShippedDomDir -- issue 207 *)
   uTestShippedDom,    (* LoadShippedDomFollowingIncludes -- issue 207 *)
   uTestContestKindPin, (* MatrixStation, SessionContestName -- issue 207 *)
   LogK1EA,           (* CWBufferStart/End, tWaitForNextChar, DVPOn -- issue #132 *)
   LOGDVP,             (* tDVPPlayThreadproc, DVPMessagesArray -- issue #132 *)
   uAppTimers,         (* AppTimerRunning(atAutoCQ) -- issue #132 *)
   uCWKeyerBase,       (* KeyerCPU -- the CW thread's real starter, issue #132 *)
   uTotal,             (* UpdateTotals2, ClearTotals -- the totals headers *)
   uRadioIcom9700,     (* TIcom9700Radio -- satellite mode *)
   uLogStore,          (* the contact as the log holds it *)
   uTestScratchLog,    (* an empty log *)
   uTestEngineEntry;   (* SetUpSession -- ParametersOkay as Enter runs it *)

(* ISSUE #108: A RADIO THAT IS UP AND REPORTS A KEYER SPEED, AND NOTHING ELSE.

  Connected and operational from the first call, no polling of its own, every
  query the base's do-nothing, and the speed set once through the same door a
  driver uses (NoteCWSpeedFromRadio).  Run under the SHIPPED polling thread
  (uRadioPolling.BeginPolling), so what is tested is the poller's real pass. *)
type
   TSpeedReportingRadio = class(TFactoryRadioBase)
   protected
      function GetISConnected: boolean; override;
   public
      constructor CreateProbe(AHandler: TProcessMsgRef; ASpeed: integer);
      procedure SetCWSpeed(speed: integer); override;
   end;

   (* The same, and its VFOs cannot be read: an IC-9700 in satellite mode. *)
   TNoFrequencyRadio = class(TSpeedReportingRadio)
   public
      function VFOsAddressable: boolean; override;
   end;

   (* THE SHIPPED IC-9700 DRIVER, AND A RADIO THAT ANSWERS IT: 144.200 CW in
     both VFOs, and in satellite mode every $25 and $26 refused. Answers are
     given after the send has returned, as a radio's are. Everything is sent on
     the polling thread; the test only sets Satellite. *)
   TAnswering9700 = class(TIcom9700Radio)
   private
      FAnswers: TStringList;
      FAnswering: boolean;
      FLock: TRTLCriticalSection;   (* the keys send on the main thread *)
      function AnswerTo(const aFrame: string): string;
   protected
      function GetIsConnected: boolean; override;
      function GetIsOperational: boolean; override;
   public
      Satellite: boolean;
      Sets: integer;                (* frames that set a frequency or mode *)
      constructor CreateProbe;
      destructor Destroy; override;
      procedure SendToRadio(s: string); overload; override;
   end;

   (* Puts one notice up from a worker thread, then exits. *)
   TNoticeWriterThread = class(TThread)
   private
      FText: string;
   protected
      procedure Execute; override;
   public
      constructor Create(const aText: string);
   end;

var
   (* The probe's slot.  A global, because RadioObject is an old-style object
     and its polling thread is handed @Self -- the address must outlive the
     test.  Not Radio1: the test makes it the ACTIVE radio and puts it back. *)
   gSpeedRig: RadioObject;

constructor TSpeedReportingRadio.CreateProbe(AHandler: TProcessMsgRef; ASpeed: integer);
begin
   inherited Create(AHandler);
   requiresPolling := False;
   NoteCWSpeedFromRadio(ASpeed);
end;

function TSpeedReportingRadio.GetISConnected: boolean;
begin
   Result := True;
end;

function TNoFrequencyRadio.VFOsAddressable: boolean;
begin
   Result := False;
end;

constructor TAnswering9700.CreateProbe;
begin
   inherited Create;
   pollingInterval := 50;
   InitCriticalSection(FLock);
   FAnswers := TStringList.Create;
end;

destructor TAnswering9700.Destroy;
begin
   inherited Destroy;
   FreeAndNil(FAnswers);
   DoneCriticalSection(FLock);
end;

function TAnswering9700.GetIsConnected: boolean;
begin
   Result := True;
end;

function TAnswering9700.GetIsOperational: boolean;
begin
   Result := True;
end;

(* The body of the radio's answer, '' for none. A question is seven bytes:
  FE FE A2 E0 <command> <sub-command> FD. *)
function TAnswering9700.AnswerTo(const aFrame: string): string;
var
   sub: Char;
begin
   Result := '';
   if Length(aFrame) <> 7 then
      begin
      Exit;
      end;
   sub := aFrame[6];
   case Ord(aFrame[5]) of
      $16:
         begin
         Result := Char($16) + sub + Char(Ord(Satellite));
         end;
      $25:
         begin
         Result := Char($25) + sub + Char($00) + Char($00) + Char($20) + Char($44) + Char($01);
         end;
      $26:
         begin
         Result := Char($26) + sub + Char($03) + Char($00) + Char($01);
         end;
   end;
   if Satellite and (Ord(aFrame[5]) in [$25, $26]) then
      begin
      Result := Char($FA);
      end;
end;

procedure TAnswering9700.SendToRadio(s: string);
var
   body: string;
begin
   if FAnswers = nil then
      begin
      Exit;
      end;
   EnterCriticalSection(FLock);
   try
      if (Length(s) > 5) and
         ((Ord(s[5]) in [$05, $06]) or
          ((Ord(s[5]) in [$25, $26]) and (Length(s) > 7))) then
         begin
         Inc(Sets);
         end;
      body := AnswerTo(s);
      if body <> '' then
         begin
         FAnswers.Add(body);
         end;
      if FAnswering then
         begin
         Exit;
         end;
      FAnswering := True;
      while FAnswers.Count > 0 do
         begin
         body := FAnswers[0];
         FAnswers.Delete(0);
         ProcessMsg(Char($FE) + Char($FE) + Char($E0) + Char($A2) + body + Char($FD));
         end;
      FAnswering := False;
   finally
      LeaveCriticalSection(FLock);
   end;
end;

procedure TSpeedReportingRadio.SetCWSpeed(speed: integer);
begin
   (* Never pushed to: the probe's slot has CW SPEED SYNC on. *)
end;

constructor TNoticeWriterThread.Create(const aText: string);
begin
   FText := aText;
   FreeOnTerminate := False;
   inherited Create(False);
end;

procedure TNoticeWriterThread.Execute;
begin
   ShowQuickCommandNotice(FText);
end;

(* ISSUE #132: RUNS THE SHIPPED DVK PLAYBACK THREAD BODY, ONCE, ON A WORKER.
  LogSend starts it with tCreateThread; what is under test is the body, and a
  TThread gives the test a Finished to wait on. *)
type
   TDVPPlaybackThread = class(TThread)
   protected
      procedure Execute; override;
   public
      constructor Create;
   end;

constructor TDVPPlaybackThread.Create;
begin
   FreeOnTerminate := False;
   inherited Create(False);
end;

procedure TDVPPlaybackThread.Execute;
begin
   tDVPPlayThreadproc(nil);
end;

(* PASCAL SOURCE WITH ITS COMMENTS AND STRING LITERALS BLANKED, for the source
  guard below: a comment that explains what MOVED OUT of a thread names the
  routine, and must not read as a call.  Brace, paren-star and line comments;
  a quote toggles a literal, which also gets '' right. *)
function CodeOnly(const aSource: string): string;
var
   i, n: integer;
   inBrace, inParen, inLine, inString: boolean;
   c: Char;
begin
   Result := '';
   n := Length(aSource);
   inBrace := False;
   inParen := False;
   inLine := False;
   inString := False;
   i := 1;
   while i <= n do
      begin
      c := aSource[i];
      if inBrace then
         begin
         inBrace := c <> '}';
         end
      else if inParen then
         begin
         if (c = '*') and (i < n) and (aSource[i + 1] = ')') then
            begin
            inParen := False;
            Inc(i);
            end;
         end
      else if inLine then
         begin
         if (c = #10) or (c = #13) then
            begin
            inLine := False;
            Result := Result + c;
            end;
         end
      else if inString then
         begin
         inString := c <> '''';
         end
      else if c = '{' then
         begin
         inBrace := True;
         end
      else if (c = '(') and (i < n) and (aSource[i + 1] = '*') then
         begin
         inParen := True;
         Inc(i);
         end
      else if (c = '/') and (i < n) and (aSource[i + 1] = '/') then
         begin
         inLine := True;
         end
      else if c = '''' then
         begin
         inString := True;
         end
      else
         begin
         Result := Result + c;
         end;
      Inc(i);
      end;
end;

(* THE BODY OF ONE ROUTINE IN A SOURCE FILE, comments stripped: from aHeader
  (which must be unique) to the first column-zero "end;". '' if absent. *)
function RoutineBody(const aRelativePath, aHeader: string): string;
var
   lines: TStringList;
   text: string;
   p, q: integer;
begin
   Result := '';
   lines := TStringList.Create;
   try
      lines.LoadFromFile(AnsiString(ExpandFileName(ExtractFilePath(ParamStr(0)) +
                         '..' + PathDelim + '..' + PathDelim + 'src' + PathDelim +
                         aRelativePath)));
      text := lines.Text;
   finally
      lines.Free;
   end;
   p := Pos(aHeader, text);
   if p = 0 then
      begin
      Exit;
      end;
   text := Copy(text, p, Length(text));
   q := Pos(LineEnding + 'end;', text);
   if q = 0 then
      begin
      Exit;
      end;
   Result := CodeOnly(Copy(text, 1, q));
end;

(* A WORKER THREAD THAT WRITES ONE STATUS AND EXITS.

  IT EXITS ON PURPOSE, IMMEDIATELY.  That is the case the transport choice is
  about: TThread.Queue stamps an entry with the calling thread's id and
  TThread.Destroy purges by it, so this thread would delete its own pending
  write -- and a radio polling thread is destroyed on every reconnect, which is
  exactly when a link-failure message matters.  QueueAsyncCall is not tied to a
  thread's lifetime, and this test fails if that ever changes. *)
type
   TStatusWriterThread = class(TThread)
   private
      FOwner: TStatusOwner;
      FText:  string;
   protected
      procedure Execute; override;
   public
      constructor Create(const aOwner: TStatusOwner; const aText: string);
   end;

constructor TStatusWriterThread.Create(const aOwner: TStatusOwner;
                                       const aText: string);
begin
   FOwner := aOwner;
   FText  := aText;
   FreeOnTerminate := False;
   inherited Create(False);
end;

procedure TStatusWriterThread.Execute;
begin
   PostStatusText(FOwner, FText);
end;

(* ---------------------------------------------------------------------- *)

(* THE DESIGNED MAIN WINDOW, STREAMED ONCE -- uTestMainFormHarness, lifted
  from here (2026-11-12) when uTestLogReceivedYear became its second caller;
  the reasons for each step are written there. FREED AT THE END OF THE SUITE:
  see ReleaseMainForm. *)
procedure TStatusAndNoticeTests.EnsureMainForm;
begin
   EnsureTestMainForm;
end;

(* PUT THE PROCESS BACK AS IT WAS FOUND, AND THIS IS NOT TIDINESS.

  TWO OTHER SUITES ASSERT AGAINST TR4WMainForm BEING NIL -- uTestEditingKeys
  pins that the main window is exempt from the editing-key rule, and says in its
  own comment that a console test can only ask it that way.  Leaving a form
  behind failed three of their assertions, which is the clearest possible
  demonstration that a suite must not leave global state behind. *)
procedure TStatusAndNoticeTests.ReleaseMainForm;
begin
   ReleaseTestMainForm;
end;

procedure TStatusAndNoticeTests.Drain;
begin
   if Application <> nil then
      begin
      Application.ProcessMessages;
      end;
end;

function TStatusAndNoticeTests.DrainUntilStatus(const aOwner: TStatusOwner;
                                                const aWanted: string;
                                                const aBudgetMs: Cardinal): boolean;
var
   (* QWord with GetTickCount64: `deadline := now + timeout` wraps past its own
     start on a 32-bit counter and ends the wait immediately. *)
   started: QWord;
begin
   started := GetTickCount64;
   repeat
      Drain;
      Result := StatusText(aOwner) = aWanted;
      if Result then
         begin
         Exit;
         end;
      Sleep(1);
   until GetTickCount64 - started >= aBudgetMs;

   Result := StatusText(aOwner) = aWanted;
end;

procedure TStatusAndNoticeTests.Test_TheStripHasOnePanelPerOwner;
begin
   EnsureMainForm;

   CheckTrue(TR4WMainForm.sbStatus <> nil,
             'uMainForm.lfm must carry sbStatus');

   (* ONE PER OWNER IS THE WHOLE DESIGN.  A strip with fewer panels than owners
     would silently give two subsystems the same panel back, which is the shared
     caption again with extra steps. *)
   CheckEquals(Ord(High(TStatusOwner)) + 1,
               TR4WMainForm.sbStatus.Panels.Count,
               'one status panel per TStatusOwner');

   CheckFalse(TR4WMainForm.sbStatus.SimplePanel,
              'SimplePanel would collapse all four into one caption');
end;

procedure TStatusAndNoticeTests.Test_TheNoticeTimerIsAThirtySecondOneShot;
begin
   EnsureMainForm;

   CheckTrue(TR4WMainForm.tmrQuickCommandNotice <> nil,
             'uMainForm.lfm must carry tmrQuickCommandNotice');

   (* THE DESIGNED VALUES, because both were wrong in the mechanism this
     replaced: the old wipe was 30 s and armed from any thread, and a timer that
     ships ENABLED would wipe the first notice of the session early. *)
   CheckEquals(30000, TR4WMainForm.tmrQuickCommandNotice.Interval,
               'the 30 s wipe NY4I asked to keep');
   CheckFalse(TR4WMainForm.tmrQuickCommandNotice.Enabled,
              'it is armed by a notice, not by loading the form');
end;

procedure TStatusAndNoticeTests.Test_ANoticeSetsTheCaptionAndArmsTheTimer;
begin
   EnsureMainForm;

   ShowQuickCommandNotice('142 QSOs imported');

   CheckEquals('142 QSOs imported',
               string(MainElement(mweQuickCommand).Caption),
               'a notice goes on pnlQuickCommand');
   CheckTrue(QuickCommandNoticeArmed,
             'and arms the wipe -- a notice has no condition to be cleared by');
end;

procedure TStatusAndNoticeTests.Test_ASecondNoticeRestartsTheWipe;
var
   saved: integer;
begin
   EnsureMainForm;

   (* A 30 s assertion is not a test.  Shorten the interval, and put it back:
     the designed value is pinned by its own case above. *)
   saved := TR4WMainForm.tmrQuickCommandNotice.Interval;
   try
      TR4WMainForm.tmrQuickCommandNotice.Interval := 120;

      ShowQuickCommandNotice('first');
      DrainUntilStatus(stoRadio1, '@never', 80);   (* 80 ms of pumping *)

      ShowQuickCommandNotice('second');
      DrainUntilStatus(stoRadio1, '@never', 80);   (* 160 ms since 'first' *)

      (* WITHOUT THE RESTART the countdown started at 'first' and has expired,
        so the caption would be blank 160 ms in.  With it, 'second' has only
        had 80 ms of its own 120. *)
      CheckEquals('second', string(MainElement(mweQuickCommand).Caption),
                  'the second notice RESTARTS the wipe rather than inheriting '
                  + 'what was left of the first one''s');
      CheckTrue(QuickCommandNoticeArmed, 'and the wipe is still armed');
   finally
      TR4WMainForm.tmrQuickCommandNotice.Enabled := False;
      TR4WMainForm.tmrQuickCommandNotice.Interval := saved;
   end;
end;

procedure TStatusAndNoticeTests.Test_TheWipeClearsTheCaption;
var
   saved:   integer;
   started: QWord;
begin
   EnsureMainForm;

   saved := TR4WMainForm.tmrQuickCommandNotice.Interval;
   try
      TR4WMainForm.tmrQuickCommandNotice.Interval := 60;
      ShowQuickCommandNotice('this should go away');

      started := GetTickCount64;
      while (MainElement(mweQuickCommand).Caption <> '') and
            (GetTickCount64 - started < 3000) do
         begin
         Drain;
         Sleep(1);
         end;

      CheckEquals('', string(MainElement(mweQuickCommand).Caption),
                  'the wipe fires and clears the notice');
      CheckFalse(QuickCommandNoticeArmed,
                 'ONE SHOT: it disarms itself rather than wiping every 30 s');
   finally
      TR4WMainForm.tmrQuickCommandNotice.Enabled := False;
      TR4WMainForm.tmrQuickCommandNotice.Interval := saved;
   end;
end;

procedure TStatusAndNoticeTests.Test_AnEmptyNoticeClearsAndDisarms;
begin
   EnsureMainForm;

   ShowQuickCommandNotice('something');
   CheckTrue(QuickCommandNoticeArmed, 'armed by the notice');

   (* QuickDisplay('') has always meant "clear it", and there is nothing left to
     wipe -- so arming a timer for it would keep the main thread waking up for
     thirty seconds to do nothing. *)
   ShowQuickCommandNotice('');

   CheckEquals('', string(MainElement(mweQuickCommand).Caption), 'cleared');
   CheckFalse(QuickCommandNoticeArmed, 'and the wipe is disarmed, not armed');
end;

procedure TStatusAndNoticeTests.Test_ANoticeThatIsNoLongerTrueIsWithdrawn;
begin
   BeginTest('Test_ANoticeThatIsNoLongerTrueIsWithdrawn');
   EnsureMainForm;

   ShowQuickCommandNotice('satellite mode is on');
   WithdrawQuickCommandNotice('satellite mode is on');
   Drain;
   CheckEquals('', string(MainElement(mweQuickCommand).Caption), 'cleared');
   CheckFalse(QuickCommandNoticeArmed, 'and the wipe is disarmed');

   ShowQuickCommandNotice('satellite mode is on');
   ShowQuickCommandNotice('142 QSOs imported');
   WithdrawQuickCommandNotice('satellite mode is on');
   Drain;
   CheckEquals('142 QSOs imported', string(MainElement(mweQuickCommand).Caption),
               'a newer notice stays');
   CheckTrue(QuickCommandNoticeArmed, 'with its wipe');

   ShowQuickCommandNotice('');
end;

procedure TStatusAndNoticeTests.Test_AStatusArmsNoTimer;
begin
   EnsureMainForm;

   ShowQuickCommandNotice('');            (* a known, disarmed starting point *)
   CheckFalse(QuickCommandNoticeArmed, 'precondition');

   SetStatusText(stoRadio1, 'IC7760: Auth failed - check credentials');

   (* THE ASSERTION THE WHOLE SPLIT EXISTS FOR.  A condition that auto-wipes is
     a condition an operator stops being told about while it is still true. *)
   CheckFalse(QuickCommandNoticeArmed,
              'a STATUS never arms the wipe -- it stays until the condition ends');
   CheckEquals('IC7760: Auth failed - check credentials',
               StatusText(stoRadio1), 'and it is on Radio 1''s own panel');
   CheckEquals('', string(MainElement(mweQuickCommand).Caption),
               'and not on the notice panel');

   SetStatusText(stoRadio1, '');
end;

procedure TStatusAndNoticeTests.Test_ClearingOneOwnerLeavesTheOthersAlone;
begin
   EnsureMainForm;

   SetStatusText(stoRadio1, 'radio one');
   SetStatusText(stoRadio2, 'radio two');
   SetStatusText(stoCluster, 'cluster');
   SetStatusText(stoNetwork, 'network');

   (* Radio 1 recovers.  THIS IS THE 2026-09-26 DEFECT MADE UNREPRESENTABLE:
     with one shared caption, whichever subsystem spoke last owned it, so a
     recovery could wipe somebody else's live condition and a notice could wipe
     a failure that was still true. *)
   SetStatusText(stoRadio1, '');

   CheckEquals('', StatusText(stoRadio1), 'Radio 1 cleared its own panel');
   CheckEquals('radio two', StatusText(stoRadio2), 'Radio 2 untouched');
   CheckEquals('cluster', StatusText(stoCluster), 'the cluster untouched');
   CheckEquals('network', StatusText(stoNetwork), 'the network untouched');

   SetStatusText(stoRadio2, '');
   SetStatusText(stoCluster, '');
   SetStatusText(stoNetwork, '');
end;

procedure TStatusAndNoticeTests.Test_AStatusWrittenOffTheMainThreadLands;
var
   th: TStatusWriterThread;
begin
   EnsureMainForm;
   SetStatusText(stoRadio2, '');

   th := TStatusWriterThread.Create(stoRadio2, 'from the polling thread');
   try
      th.WaitFor;         (* and the thread is GONE before anything is drained *)
   finally
      th.Free;
   end;

   CheckTrue(DrainUntilStatus(stoRadio2, 'from the polling thread', 3000),
             'a status posted from a worker thread that has since EXITED still '
             + 'reaches its panel -- see TStatusWriterThread for why that is '
             + 'the case worth testing');

   SetStatusText(stoRadio2, '');
end;

procedure TStatusAndNoticeTests.Test_PostStatusTextSaysWhetherItTravelled;
begin
   EnsureMainForm;

   (* THIS IS WHAT REPLACED RadioObject.LinkFailureShown.  "Is there a message
     on screen for this radio" is answered by the writer's own record of what it
     handed over, under its own lock -- not by a boolean kept beside the
     control, which is the shape CLAUDE.md says to remove and which could not
     survive the radio being rebuilt. *)
   CheckTrue(PostStatusText(stoCluster, 'connected to dxc.example:7300'),
             'a new value travels');
   CheckFalse(PostStatusText(stoCluster, 'connected to dxc.example:7300'),
              'the same value again is coalesced away -- a poll must not flood '
              + 'the main thread');
   CheckTrue(PostStatusText(stoCluster, ''),
             'and there WAS something to clear, so the clear travels');
   CheckFalse(PostStatusText(stoCluster, ''),
              'clearing an empty panel reports nothing happened -- which is how '
              + 'a recovery that recovered nothing stays out of the log');

   Drain;
end;

procedure TStatusAndNoticeTests.Test_RadioStatusOwnerAnswersForBothSlots;
begin
   (* NO FORM NEEDED: this is the mapping, and it is the one place that answers
     "which panel is this rig's".  A rig pointer that is neither answers Radio 1
     rather than raising -- on the polling thread, a diagnostic message is not
     worth an exception. *)
   CheckEquals(Ord(stoRadio1), Ord(RadioStatusOwner(@Radio1)), 'Radio 1');
   CheckEquals(Ord(stoRadio2), Ord(RadioStatusOwner(@Radio2)), 'Radio 2');
   CheckEquals(Ord(stoRadio1), Ord(RadioStatusOwner(nil)),
               'an unknown rig falls back to Radio 1 rather than raising');
end;

(* THE FOUR PANELS SHARE THE STRIP, WHATEVER WIDTH IT IS.

  A TStatusBar PANEL HAS A FIXED WIDTH AND DOES NOT FOLLOW ITS PARENT, and the
  .lfm's four add up to 806, the design-time client width until the bands
  (2026-11-21) made it 782; neither is what the strip gets at run time.  The running
  window is sized from the layout instead (ws * 46, a font measurement), so the
  panels overran the client area and the last one clipped -- NY4I, bench,
  2026-09-26: "we overran the border for radio 2 just a bit".

  ASSERTED AT TWO WIDTHS, one narrower than the design and one wider, because a
  single width cannot tell "recomputed" from "happens to match". *)
procedure TStatusAndNoticeTests.Test_ThePanelsSpanTheStrip;
var
   bar: TStatusBar;

   procedure CheckSpansAt(const aWidth: integer);
   var
      i: integer;
      total: integer;
   begin
      bar.Width := aWidth;
      LayOutStatusPanels;

      total := 0;
      for i := 0 to bar.Panels.Count - 1 do
         begin
         CheckTrue(bar.Panels[i].Width > 0,
                   Format('panel %d has a width at strip width %d', [i, aWidth]));
         total := total + bar.Panels[i].Width;
         end;

      CheckEquals(bar.Width, total,
                  Format('the panels span the strip exactly at width %d -- no '
                         + 'overrun and no gap from integer division',
                         [aWidth]));
   end;

begin
   EnsureMainForm;
   bar := TR4WMainForm.sbStatus;

   CheckSpansAt(782);      (* ws = 17: narrower than the .lfm panels' 806 *)
   CheckSpansAt(829);      (* ws = 18, and not divisible by four *)
end;

(* THE CONDITION IS WHAT HOLDS; THE REMEDY IS AN EVENT.

  ONE STRING WENT TO BOTH SURFACES UNTIL NOW, which is why the status read
  "IC7760: Auth failed - check credentials" and clipped mid-word.  Widening the
  panel was not the fix: "Auth failed" is WHAT IS TRUE and belongs on a panel
  that holds it; "check credentials" is WHAT TO DO and belongs on the notice
  channel, which beeps once and expires. *)
procedure TStatusAndNoticeTests.Test_TheConditionGoesToTheStatusAndTheRemedyToTheNotice;
var
   savedName: Str20;      (* the field's OWN type -- assigning a ShortString
                           back into a string[20] is a narrowing conversion *)
   savedSlot: integer;
begin
   EnsureMainForm;

   savedName := Radio1.RadioName;
   savedSlot := Radio1.tRadioPanelSlot;
   try
      Radio1.RadioName := 'TESTRIG';
      (* No panel open, so nothing is posted to a radio panel's label -- this
        test is about the two MAIN-WINDOW channels. *)
      Radio1.tRadioPanelSlot := 0;

      SetStatusText(stoRadio1, '');
      PostStatusText(stoRadio1, '');
      ShowQuickCommandNotice('');
      Drain;

      ShowRadioLinkFailure(@Radio1, 'Auth failed', 'check credentials');

      CheckTrue(DrainUntilStatus(stoRadio1, 'TESTRIG: Auth failed', 3000),
                'the STATUS panel gets the condition and only the condition -- '
                + 'no remedy, so it fits');

      CheckEquals('TESTRIG: Auth failed - check credentials',
                  string(MainElement(mweQuickCommand).Caption),
                  'and the fuller sentence, remedy included, goes to the NOTICE '
                  + 'channel, which beeps and expires');

      CheckTrue(QuickCommandNoticeArmed,
                'the remedy is an EVENT, so it is armed to expire; the condition '
                + 'on the panel is not');
   finally
      Radio1.RadioName := savedName;
      Radio1.tRadioPanelSlot := savedSlot;
      PostStatusText(stoRadio1, '');
      ShowQuickCommandNotice('');
      Drain;
   end;
end;

(* ONCE PER RUN OF FAILURES, NOT ONCE PER RETRY.

  A network radio retries after an authentication rejection, so a beep and a
  notice on every attempt would be a beep every 60 s for as long as the password
  is wrong.  The gate is SetRadioStatus's return value -- an unchanged condition
  coalesces away -- and both the beep and the notice sit inside it.  The beep
  property arrived in 62e6781b; this pins that adding the notice did not lose
  it. *)
procedure TStatusAndNoticeTests.Test_TheRemedyIsNotRepeatedOnARetry;
var
   savedName: Str20;      (* the field's OWN type -- assigning a ShortString
                           back into a string[20] is a narrowing conversion *)
   savedSlot: integer;
begin
   EnsureMainForm;

   savedName := Radio1.RadioName;
   savedSlot := Radio1.tRadioPanelSlot;
   try
      Radio1.RadioName := 'TESTRIG';
      Radio1.tRadioPanelSlot := 0;
      PostStatusText(stoRadio1, '');
      Drain;

      ShowRadioLinkFailure(@Radio1, 'Auth failed', 'check credentials');
      CheckTrue(DrainUntilStatus(stoRadio1, 'TESTRIG: Auth failed', 3000),
                'the first failure reports');

      (* A SECOND, IDENTICAL FAILURE.  The notice is cleared first so that a
        notice arriving again is visible as a change rather than as the same
        text still sitting there. *)
      ShowQuickCommandNotice('');
      Drain;

      ShowRadioLinkFailure(@Radio1, 'Auth failed', 'check credentials');
      Drain;

      CheckEquals('', string(MainElement(mweQuickCommand).Caption),
                  'a retry with the same condition raises NO second notice -- '
                  + 'and therefore no second beep');

      CheckEquals('TESTRIG: Auth failed', StatusText(stoRadio1),
                  'while the condition is still on the panel, because it is '
                  + 'still true');
   finally
      Radio1.RadioName := savedName;
      Radio1.tRadioPanelSlot := savedSlot;
      PostStatusText(stoRadio1, '');
      ShowQuickCommandNotice('');
      Drain;
   end;
end;

(* A RADIO PANEL OPENED AFTER THE FAILURE CAN STILL SEE IT.

  NY4I, bench, 2026-09-26: "i opened radio 2 window AFTER I stated the program
  and received the status message. The newly opened radio 2 window does not have
  the AUTH FAILED like radio 1 which was open."  A view that is only ever PUSHED
  to is blank if it missed the push -- the same root shape as the stale banner --
  and for Radio 2 nothing was even posted, because tRadioPanelSlot is 0 while
  the panel is closed.

  WHAT IS ASSERTED IS WHAT THE OPENING PANEL READS.  RadioPanelStatusText is
  the single source: uPanelUpdate's cache, the same one SetRadioStatus wrote and
  ClearRadioLinkFailure interrogates -- no field on the form, which is the
  LinkFailureShown shape that was deleted.  The one call site that hands it to
  the label is uRadioPanelForm.SyncPanelStatusFromCondition; constructing that
  form needs a parented, handle-allocated window and is not something a console
  test should build.

  AND THE UNPREFIXED CASE, IN THE SAME TEST, because it is the rule that keeps
  an opened panel agreeing with an open one: the split warning writes the radio's
  status panel with no "<name>: ", the radio panel shows split as an INDICATOR
  instead, so RadioPanelStatusText must answer empty for it. *)
procedure TStatusAndNoticeTests.Test_APanelOpeningLaterCanReadTheCondition;
var
   savedName: Str20;      (* the field's OWN type -- assigning a ShortString
                           back into a string[20] is a narrowing conversion *)
   savedSlot: integer;
begin
   EnsureMainForm;

   savedName := Radio2.RadioName;
   savedSlot := Radio2.tRadioPanelSlot;
   try
      Radio2.RadioName := '9700-IP';
      Radio2.tRadioPanelSlot := 0;      (* the panel is CLOSED -- his case *)
      PostStatusText(stoRadio2, '');
      Drain;

      CheckEquals('', RadioPanelStatusText(@Radio2),
                  'nothing wrong, nothing to show');

      ShowRadioLinkFailure(@Radio2, 'Auth failed', 'check credentials');
      Drain;

      CheckEquals('9700-IP: Auth failed', CurrentStatusText(stoRadio2),
                  'the condition is recorded for this owner even with no panel '
                  + 'open to receive it');

      CheckEquals('AUTH FAILED', RadioPanelStatusText(@Radio2),
                  'so a panel opening NOW reads the condition, in its own short '
                  + 'voice, without having witnessed the failure');

      (* The split warning: same panel, no name prefix, and not this label's. *)
      PostStatusText(stoRadio2, 'Warning: You are in SPLIT MODE !!!');
      Drain;
      CheckEquals('', RadioPanelStatusText(@Radio2),
                  'a status with no "<name>: " prefix is not the radio panel''s '
                  + '-- the split warning is an indicator there, not a sentence');

      CheckTrue(ClearRadioLinkFailure(@Radio2),
                'and clearing reports that something was there');
      Drain;
      CheckEquals('', RadioPanelStatusText(@Radio2), 'cleared');
   finally
      Radio2.RadioName := savedName;
      Radio2.tRadioPanelSlot := savedSlot;
      PostStatusText(stoRadio2, '');
      Drain;
   end;
end;

(* A STATUS PANEL SAYS WHOSE CONDITION IT IS SHOWING.

  THE STRIP CARRIES NO LABELS.  Four panels, three of them usually empty, so
  position is the only other thing that identifies an owner -- and NY4I could
  not use it, the day after the strip reached the bench: "'Connected to host' is
  not specific enough. What host? Do you mean connected to DX Cluster? Connected
  to radio host (via IP)?"

  WHAT IS ASSERTED IS THE PROPERTY, NOT THE WORDING.  Re-typing the expected
  sentences here would assert only that this file and uTelnet hold the same
  literal.  So: each owner has a name, the two names differ, and neither is one
  of the two generic nouns that were there for a day.

  AND IT ASKS THE PRODUCTION CODE, WHICH TOOK MOVING ONE LINE.  uTelnet's writer
  is implementation-private and uNet's has side effects on the network window,
  so a test can reach neither; uPanelUpdate.StatusSubsystemName is the single
  statement of the rule that both of them now ask, and that this can ask too.

  THE RADIO OWNERS ARE IN IT BECAUSE THEY ARE THE HALF THAT WAS ALREADY RIGHT,
  and the rule is one rule.  A radio names itself from its own RadioName, which
  is why StatusSubsystemName answers EMPTY for those two slots rather than
  guessing at a rig this unit cannot see. *)
procedure TStatusAndNoticeTests.Test_EveryStatusNamesItsOwnSubsystem;
var
   cluster:   string;
   network:   string;
   savedName: Str20;      (* the field's OWN type -- see the test above *)
   savedSlot: integer;
begin
   EnsureMainForm;

   cluster := StatusSubsystemName(stoCluster);
   network := StatusSubsystemName(stoNetwork);

   CheckTrue(cluster <> '',
             'the Cluster panel has a subsystem name to state');
   CheckTrue(network <> '',
             'the Network panel has a subsystem name to state');
   CheckTrue(cluster <> network,
             'and the two names differ, or the panels still do not say which '
             + 'is which');

   (* THE TWO WORDS THAT WERE THERE FOR A DAY.  They are bounded, which was the
     problem they were solving, and they identify nothing, which is the problem
     they caused.  Named as literals on purpose: this guards against them
     coming back, so it must not be written in terms of whatever is there now. *)
   CheckFalse(SameText(cluster, 'host'),
              'the Cluster panel names the cluster, not a generic "host"');
   CheckFalse(SameText(network, 'server'),
              'the Network panel names the network, not a generic "server"');

   (* A RADIO SLOT HAS NO FIXED NAME, and asking for one would be a second
     answer to "which rig is in slot 1". *)
   CheckEquals('', StatusSubsystemName(stoRadio1),
               'a radio slot has no fixed subsystem name -- the RADIO supplies '
               + 'it');
   CheckEquals('', StatusSubsystemName(stoRadio2),
               'and the same for slot 2');

   savedName := Radio1.RadioName;
   savedSlot := Radio1.tRadioPanelSlot;
   try
      Radio1.RadioName        := 'TESTRIG';
      Radio1.tRadioPanelSlot  := 0;

      PostStatusText(stoRadio1, '');
      ShowQuickCommandNotice('');
      Drain;

      ShowRadioLinkFailure(@Radio1, 'Auth failed', 'check credentials');
      Drain;

      CheckEquals(1, Pos('TESTRIG', CurrentStatusText(stoRadio1)),
                  'a radio''s status leads with the radio''s own name, which is '
                  + 'the half of the strip that was never ambiguous');
   finally
      Radio1.RadioName       := savedName;
      Radio1.tRadioPanelSlot := savedSlot;
      PostStatusText(stoRadio1, '');
      ShowQuickCommandNotice('');
      Drain;
   end;
end;

(* AND IT FITS THE PANEL IT IS SHOWN IN.

  A PANEL DOES NOT SCROLL, HAS NO TOOLTIP AND CLIPS MID-WORD.  NY4I reported an
  overrun within an hour of the strip going on the bench, so lengthening a
  status is not free: naming the subsystem instead of a generic noun added six
  characters to every cluster line and one to every network line.

  MEASURED IN PIXELS, NOT CHARACTERS.  The rule beside VC.TStatusOwner says
  "about twenty-five characters", which is a rule of thumb for a writer; what
  decides whether text clips is its width in the strip's own font.  A bitmap's
  canvas carries that font rather than the strip's, because a TStatusBar paints
  its panels itself and its canvas is only valid inside that paint -- the FONT
  is the part that matters and it is the same object.

  AT BOTH RUNNING WIDTHS for the reason Test_ThePanelsSpanTheStrip uses them:
  the window is sized from a font measurement, so 782 and 829 are both real.

  THE ALLOWANCE IS PANEL_PADDING.  A status-bar panel insets its text by a few
  pixels each side and the amount is the widget set's business; 8 is a
  deliberate under-estimate of the room, so this errs towards failing.

  MEASURED ON THIS MACHINE, 2026-09-28, AT THE NARROW WIDTH (panel = 195 px,
  so avail = 187):

     Connected to Network             120 px
     Connecting to Network            124 px
     Connected to DX Cluster          130 px
     Connecting to DX Cluster         134 px
     Failed to connect to Network     153 px
     Failed to connect to DX Cluster  163 px
     ** DISCONNECTED from Network     177 px
     ** DISCONNECTED from DX Cluster  187 px   <-- exactly at the allowance

  THAT LAST ONE IS THE ONE TO WATCH, AND IT IS DELIBERATELY LEFT ALONE.
  TC_DISCONNECTEDFROM is '** DISCONNECTED from ' -- a console line's attention
  marker, shouting, in a panel that has no traffic to stand out from.  It is
  ALSO the only string in the set with no margin.  It was not changed because
  the three surfaces that report a transition -- the telnet console, the
  network window's caption and these panels -- share these four prefixes on
  purpose, so they cannot word one differently; a panel-only spelling means a
  new translatable string AND either a second prefix parameter through
  uNet.ShowConnectionStatus or a hidden comparison against a constant.  Same
  call as TC_SPLIT_WARN in 6509e862: left at the limit, measured, and said out
  loud rather than fixed by inventing a constant. *)
procedure TStatusAndNoticeTests.Test_NoStatusOverrunsItsPanel;
const
   PANEL_PADDING = 8;
var
   bar:   TStatusBar;
   probe: TBitmap;

   procedure CheckFitsAt(const aStripWidth: integer; const aOwner: TStatusOwner;
                         const aText: string);
   var
      avail: integer;
      px:    integer;
   begin
      bar.Width := aStripWidth;
      LayOutStatusPanels;

      avail := bar.Panels[Ord(aOwner)].Width - PANEL_PADDING;
      px    := probe.Canvas.TextWidth(aText);

      CheckTrue(px <= avail,
                Format('"%s" is %d px wide and its panel offers %d at strip '
                       + 'width %d', [aText, px, avail, aStripWidth]));
   end;

   procedure CheckOwnerAtBothWidths(const aOwner: TStatusOwner);
   var
      name: string;
   begin
      name := StatusSubsystemName(aOwner);

      CheckFitsAt(782, aOwner, TC_CONNECTINGTO      + name);
      CheckFitsAt(782, aOwner, TC_CONNECTEDTO       + name);
      CheckFitsAt(782, aOwner, TC_FAILEDTOCONNECTTO + name);
      CheckFitsAt(782, aOwner, TC_DISCONNECTEDFROM  + name);

      CheckFitsAt(829, aOwner, TC_CONNECTINGTO      + name);
      CheckFitsAt(829, aOwner, TC_CONNECTEDTO       + name);
      CheckFitsAt(829, aOwner, TC_FAILEDTOCONNECTTO + name);
      CheckFitsAt(829, aOwner, TC_DISCONNECTEDFROM  + name);
   end;

begin
   EnsureMainForm;
   bar := TR4WMainForm.sbStatus;

   probe := TBitmap.Create;
   try
      probe.Canvas.Font.Assign(bar.Font);

      CheckOwnerAtBothWidths(stoCluster);
      CheckOwnerAtBothWidths(stoNetwork);
   finally
      probe.Free;
   end;
end;

(* A BAND THAT IS NOT NEEDED IS AN EMPTY CELL, NOT A HIDDEN ONE.

  NY4I, CQ WW SSB 2026-10-24: "Mult needs for D4K", and the 15 m cell -- the
  one band not needed -- showed a block of dark stripes instead of plain
  background. The cell had just been HIDDEN, which left its rectangle for the
  form to repaint. The strips no longer hide a cell; this pins that, and that
  what each cell means is in its own Caption and Color where it can be read. *)
procedure TStatusAndNoticeTests.Test_ANotNeededBandIsAnEmptyCellNotAHiddenOne;
var
   cell:  array[Band160..Band10] of TElementPanel;
   band:  BandType;
   mask:  Cardinal;
   multBack: integer;
begin
   EnsureMainForm;
   BindMainGrids;

   cell[Band160] := TR4WMainForm.FindComponent('pnlMultNeedR1_160') as TElementPanel;
   cell[Band80]  := TR4WMainForm.FindComponent('pnlMultNeedR1_80') as TElementPanel;
   cell[Band40]  := TR4WMainForm.FindComponent('pnlMultNeedR1_40') as TElementPanel;
   cell[Band20]  := TR4WMainForm.FindComponent('pnlMultNeedR1_20') as TElementPanel;
   cell[Band15]  := TR4WMainForm.FindComponent('pnlMultNeedR1_15') as TElementPanel;
   cell[Band10]  := TR4WMainForm.FindComponent('pnlMultNeedR1_10') as TElementPanel;

   for band := Band160 to Band10 do
      begin
      if cell[band] = nil then
         begin
         CheckTrue(False, 'uMainForm.lfm has every mult-need cell of row 1');
         Exit;
         end;
      end;

   multBack := tr4wColorsArray[TWindows[mweNewMultStatus].mweBackG];

   (* Bound and nothing needed yet: six empty cells, all shown. *)
   for band := Band160 to Band10 do
      begin
      CheckTrue(cell[band].Visible, 'a cell is shown from the moment it is bound');
      CheckEquals('', cell[band].Caption, 'nothing is needed before a call is typed');
      end;

   (* The screenshot: every band but 15 m. *)
   mask := 0;
   for band := Band160 to Band10 do
      begin
      if band <> Band15 then
         begin
         mask := mask or (1 shl Ord(band));
         end;
      end;
   SetMultNeedBands(Both, mask);

   CheckTrue(cell[Band15].Visible, 'the band not needed is still SHOWN -- never hidden');
   CheckEquals('', cell[Band15].Caption, 'the band not needed has no text');
   CheckTrue(cell[Band15].ParentColor, 'the band not needed takes the form''s colour');
   CheckEquals('20', Trim(string(cell[Band20].Caption)), 'a needed band reads its name');
   CheckEquals('10', Trim(string(cell[Band10].Caption)), 'a needed band reads its name');
   CheckEquals(multBack, integer(cell[Band20].Color), 'a needed band has the new-mult colour');
   CheckFalse(cell[Band20].ParentColor, 'a needed band does not take the form''s colour');

   (* And back: 15 m needed again gets its name and its colour back. *)
   SetMultNeedBands(Both, mask or (1 shl Ord(Band15)));
   CheckEquals('15', Trim(string(cell[Band15].Caption)), 'needed again, the cell reads 15');
   CheckEquals(multBack, integer(cell[Band15].Color), 'needed again, the cell is the new-mult colour');
   CheckFalse(cell[Band15].ParentColor, 'needed again, the cell no longer follows the form');

   (* Nothing needed: every cell empty, every cell still shown. *)
   SetMultNeedBands(Both, 0);
   for band := Band160 to Band10 do
      begin
      CheckTrue(cell[band].Visible, 'no band needed hides no cell');
      CheckEquals('', cell[band].Caption, 'no band needed leaves every cell empty');
      end;
end;

(* THE MULT STRIP'S ROW-ONE LABEL SAYS 'Both:' ONLY BESIDE A SPLIT QSO STRIP
  (NY4I, 2026-11-08, ARRL SS CW: a yellow 'Both:' in a single-mode contest).

  Not by mode on either strip -- the single-mode case -- the label is empty
  AND NOT YELLOW: it takes the QSO strip's label colours, so no empty
  new-mult block is left behind. QSOs by mode and mults not: 'Both:' in the
  new-mult colours, D7's display, because there it contrasts with the CW:/SSB:
  rows above. Both by mode: CW:/SSB: on both strips. *)
procedure TStatusAndNoticeTests.Test_TheMultStripSaysBothOnlyBesideASplitQSOStrip;
var
   multOne:  TElementPanel;
   multTwo:  TElementPanel;
   qsoOne:   TElementPanel;
   multBack: integer;
begin
   BeginTest('Test_TheMultStripSaysBothOnlyBesideASplitQSOStrip');
   EnsureMainForm;
   BindMainGrids;

   multOne := TR4WMainForm.FindComponent('pnlMultNeedR1Label') as TElementPanel;
   multTwo := TR4WMainForm.FindComponent('pnlMultNeedR2Label') as TElementPanel;
   qsoOne  := TR4WMainForm.FindComponent('pnlQSONeedR1Label') as TElementPanel;
   if (multOne = nil) or (multTwo = nil) or (qsoOne = nil) then
      begin
      CheckTrue(False, 'uMainForm.lfm has both strips'' row labels');
      Exit;
      end;

   multBack := tr4wColorsArray[TWindows[mweNewMultStatus].mweBackG];

   try
      (* Single mode: nothing on row one, and not the new-mult yellow. *)
      ConfigureNeedRows(False, False);
      CheckEquals('', string(multOne.Caption), 'single-mode: the mult strip names no mode split');
      CheckEquals('', string(qsoOne.Caption), 'single-mode: the QSO strip names none either');
      CheckTrue(integer(multOne.Color) <> multBack,
                'single-mode: the empty mult label is not a yellow block');
      CheckEquals(integer(qsoOne.Color), integer(multOne.Color),
                  'single-mode: the empty mult label has the QSO label''s colours');
      CheckFalse(multTwo.Visible, 'single-mode: the second mult row is hidden');

      (* QSOs by mode, mults not: 'Both:' is the contrast, in the new-mult colour. *)
      ConfigureNeedRows(True, False);
      CheckEquals('Both:', string(multOne.Caption),
                  'QSOs split and mults not: the mult strip says Both:');
      CheckEquals(multBack, integer(multOne.Color), 'Both: is in the new-mult colours');
      CheckEquals('CW:', string(qsoOne.Caption), 'the QSO strip above is split');
      CheckFalse(multTwo.Visible, 'mults not by mode: one mult row');

      (* Both by mode. *)
      ConfigureNeedRows(True, True);
      CheckEquals('CW:', string(multOne.Caption), 'mults by mode: row one is CW:');
      CheckEquals('SSB:', string(multTwo.Caption), 'mults by mode: row two is SSB:');
      CheckEquals(multBack, integer(multOne.Color), 'CW: is in the new-mult colours');
      CheckTrue(multTwo.Visible, 'mults by mode: both mult rows shown');
   finally
      (* Back to the session's own rows, for the tests after this one. *)
      ConfigureNeedRows(Settings.Qso.ByMode, Settings.Mult.ByMode);
   end;
end;

(* A LOGGED QSO TAKES ITS BAND OUT OF BOTH NEEDS STRIPS -- issue #100.

  NY4I, CQ WW SSB 2026-10-25 23:29Z: PJ4K logged on 20 m SSB as a new country,
  and afterwards "QSO needs for PJ4K" and "Mult needs for PJ4K" both still read
  160 80 40 20. The sheets had the QSO; nothing asked the strips again. The
  post-log ShowStationInformation in TryLogContact met its own "already shown"
  latch (StationInformationCall, cleared only after it) and returned at once.

  SO THIS TEST TAKES THE PATH THE OPERATOR TOOK: ShowStationInformation on the
  typed call (which sets that latch), the QSO onto the same sheets LogContact
  writes and in its order, then LogContact's post-log step. The database and
  the network are not reached -- RefreshNeedsAfterLoggedQSO is that step, made
  public for this.

  AND IT MUST NOT OVERWRITE THE NEXT CALL. Tail-ending, the strips already show
  the station being worked next when the previous QSO is logged; a peer's QSO
  arrives while this operator looks at someone else. Neither may replace what
  is on screen. *)
procedure TStatusAndNoticeTests.Test_LoggingAQSOTakesItsBandOutOfTheNeedsStrips;
var
   savedContest:      TContestHandle;
   savedQsoByBand:    boolean;
   savedQsoByMode:    boolean;
   savedMultByBand:   boolean;
   savedMultByMode:   boolean;
   savedNumberMults:  Byte;
   savedActiveBand:   BandType;
   savedActiveMode:   ModeType;
   savedLatch:        CallString;
   savedRestart:      RestartInfo;
   ctyPath:           string;
   qsoNeed20:         TElementPanel;
   qsoNeed40:         TElementPanel;
   multNeed20:        TElementPanel;
   multNeed40:        TElementPanel;

   (* One SSB QSO, onto the sheets as LogContact puts it there: the flags, the
     multiplier sheet, the dupe sheet. The country, DX QTH and zone are what
     ParametersOkay would have left on the record. *)
   procedure LogOnTheSheets(const aCall: CallString; aBand: BandType);
   var
      rx: ContestExchange;
   begin
      ClearContestExchange(rx);
      rx.ceRecordKind := rkQSO;
      rx.Callsign := aCall;
      rx.Band := aBand;
      rx.Mode := Phone;
      ctyLocateCall(aCall, rx.QTH);
      rx.Zone := rx.QTH.Zone;
      SetDXQTHAndPrefix(rx);
      Sheet.SetMultFlags(rx);
      Sheet.AddQSOToSheets(@rx, False);
      AddQSOToDupeSheets(rx, False);
   end;

   function Cell(const aName: string): TElementPanel;
   begin
      Result := TR4WMainForm.FindComponent(aName) as TElementPanel;
   end;

   function Reads(const aPanel: TElementPanel): string;
   begin
      Result := Trim(string(aPanel.Caption));
   end;

begin
   BeginTest('Test_LoggingAQSOTakesItsBandOutOfTheNeedsStrips');

   EnsureMainForm;
   BindMainGrids;

   qsoNeed20  := Cell('pnlQSONeedR1_20');
   qsoNeed40  := Cell('pnlQSONeedR1_40');
   multNeed20 := Cell('pnlMultNeedR1_20');
   multNeed40 := Cell('pnlMultNeedR1_40');
   if (qsoNeed20 = nil) or (qsoNeed40 = nil) or
      (multNeed20 = nil) or (multNeed40 = nil) then
      begin
      CheckTrue(False, 'uMainForm.lfm has the 20 m and 40 m need cells of row 1');
      Exit;
      end;

   (* The country and zone come from the shipped CTY.DAT, as uTestOffBandCredit
     loads it. *)
   ctyPath := ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' +
              PathDelim + 'target' + PathDelim + 'cty.dat';
   CheckTrue(ctyLoadInCountryFile(ctyPath, False, False, True), 'cty.dat loads');

   savedContest     := Contest;
   savedQsoByBand   := Settings.Qso.ByBand;
   savedQsoByMode   := Settings.Qso.ByMode;
   savedMultByBand  := Settings.Mult.ByBand;
   savedMultByMode  := Settings.Mult.ByMode;
   savedNumberMults := NumberDifferentMults;
   savedActiveBand  := ActiveBand;
   savedActiveMode  := ActiveMode;
   savedLatch       := StationInformationCall;
   savedRestart     := tRestartInfo;
   try
      (* CQ WW SSB as NY4I ran it: QSOs and multipliers per band, not per mode;
        a DX and a zone multiplier. NumberDifferentMults is counted once at
        start-up by LogCfg, which a test binary never runs -- with it at 0 the
        Mult strip is never written at all. *)
      Contest := ContestHandleOf(CQWWSSB);
      Settings.Qso.ByBand := True;
      Settings.Qso.ByMode := False;
      Settings.Mult.ByBand := True;
      Settings.Mult.ByMode := False;
      NumberDifferentMults := 2;
      ActiveBand := Band20;
      ActiveMode := Phone;
      mo.ClearAllMults;
      ClearAllDupeSheets;
      StationInformationCall := '';

      (* THE CALL IS TYPED AND ENTER IS PRESSED: everything is needed. *)
      ShowStationInformation('PJ4K');
      CheckEquals('20', Reads(qsoNeed20), 'before the QSO, PJ4K is a needed QSO on 20 m');
      CheckEquals('20', Reads(multNeed20), 'before the QSO, PJ4K is a needed mult on 20 m');

      (* THE QSO IS LOGGED, then LogContact's post-log step. *)
      LogOnTheSheets('PJ4K', Band20);
      RefreshNeedsAfterLoggedQSO('PJ4K', True);

      CheckEquals('', Reads(qsoNeed20), 'after the 20 m QSO, PJ4K is no longer needed on 20 m');
      CheckEquals('', Reads(multNeed20), 'after the 20 m QSO, PJ4 is no longer a mult on 20 m');
      CheckEquals('40', Reads(qsoNeed40), 'and PJ4K is still a needed QSO on 40 m');
      CheckEquals('40', Reads(multNeed40), 'and PJ4 is still a needed mult on 40 m');

      (* The operator moves on to the next call, DL1ABC. (A tail-ending case
        stood here until the feature was withdrawn, 2026-11-22, issue 60.) *)
      ShowNeedsForCall('DL1ABC');

      (* A PEER'S QSO: the strips keep the call this operator is looking at. *)
      LogOnTheSheets('PJ4K', Band40);
      RefreshNeedsAfterLoggedQSO('PJ4K', False);
      CheckTrue(Pos('DL1ABC', string(TR4WMainForm.pnlMultNeedsHeader.Caption)) > 0,
                'a peer''s QSO: the Mult strip still names this operator''s call');
   finally
      mo.ClearAllMults;
      ClearAllDupeSheets;
      tRestartInfo := savedRestart;
      StationInformationCall := savedLatch;
      ActiveMode := savedActiveMode;
      ActiveBand := savedActiveBand;
      NumberDifferentMults := savedNumberMults;
      Settings.Mult.ByMode := savedMultByMode;
      Settings.Mult.ByBand := savedMultByBand;
      Settings.Qso.ByMode := savedQsoByMode;
      Settings.Qso.ByBand := savedQsoByBand;
      Contest := savedContest;
      ReleaseActiveContest;
      end;
end;

(* THE QSO NEEDS STRIP OFFERS ONLY THE BANDS THE CONTEST USES -- NY4I, Florida
  QSO Party 2026-11-07: "QSO needs for <call>" listed 160 and 80, which the
  Florida class does not use, while the Mult strip correctly left them blank.
  An off-band QSO never reaches the dupe sheet, so the dupe question alone
  said "needed" there for every call; LOGEDIT's CreateModeSpecificQSOInfo now
  clears those bands through CreditedBands, as the Mult strip's mask is.

  ShowQSOStatus is asked directly -- the QSO strip's own writer -- so neither
  ShowNeedsForCall's contest gate nor the domestic path is in the way. By
  mode, so BOTH rows are judged. Three contests: Florida (40-10 only), CQ WW
  (all six) and ARRL 160 (160 only). The hard-coded checks state the
  expectation independently; the per-cell loop then holds every cell of both
  rows to the class's own UsesBand. (The strip has no WARC cells -- it is
  160..10 -- so a WARC contest has nothing more to show here.) *)
procedure TStatusAndNoticeTests.Test_TheQSONeedsStripOffersOnlyTheContestsBands;
var
   savedContest:    TContestHandle;
   savedQsoByBand:  boolean;
   savedQsoByMode:  boolean;
   savedActiveBand: BandType;
   savedActiveMode: ModeType;
   call:            CallString;

   function Cell(const aRow: integer; const aBand: BandType): TElementPanel;
   begin
      Result := TR4WMainForm.FindComponent(
                   Format('pnlQSONeedR%d_%s',
                          [aRow, string(BandStringsArrayWithOutSpaces[aBand])]))
                as TElementPanel;
   end;

   function Reads(const aRow: integer; const aBand: BandType): string;
   begin
      Result := Trim(string(Cell(aRow, aBand).Caption));
   end;

   (* Every cell of both rows against the class's UsesBand. *)
   procedure CheckEveryCellFollowsTheClass(const aName: string);
   var
      row:  integer;
      band: BandType;
   begin
      for row := 1 to 2 do
         begin
         for band := Band160 to Band10 do
            begin
            if ContestIdentity(Contest).UsesBand(band) then
               begin
               CheckEquals(Trim(string(BandStringsArrayWithOutSpaces[band])),
                           Reads(row, band),
                           Format('%s row %d: a band the contest uses reads its name', [aName, row]));
               end
            else
               begin
               CheckEquals('', Reads(row, band),
                           Format('%s row %d: a band the contest does not use is an empty cell', [aName, row]));
               end;
            end;
         end;
   end;

var
   row:  integer;
   band: BandType;
begin
   BeginTest('Test_TheQSONeedsStripOffersOnlyTheContestsBands');

   EnsureMainForm;
   BindMainGrids;

   for row := 1 to 2 do
      begin
      for band := Band160 to Band10 do
         begin
         if Cell(row, band) = nil then
            begin
            CheckTrue(False, 'uMainForm.lfm has every QSO-need cell of rows 1 and 2');
            Exit;
            end;
         end;
      end;

   savedContest    := Contest;
   savedQsoByBand  := Settings.Qso.ByBand;
   savedQsoByMode  := Settings.Qso.ByMode;
   savedActiveBand := ActiveBand;
   savedActiveMode := ActiveMode;
   try
      (* QSOs per band and per mode; the operator on 20 m, so the strip walks
        160..10 (from 6 m it walks the VHF bands instead). *)
      Settings.Qso.ByBand := True;
      Settings.Qso.ByMode := True;
      ActiveBand := Band20;
      ActiveMode := CW;
      ClearAllDupeSheets;
      call := 'W1AW';

      (* FLORIDA: the defect. *)
      Contest := ContestHandleOf(FLORIDAQSOPARTY);
      VisibleLog.ShowQSOStatus(call);
      CheckEquals('', Reads(1, Band160), 'Florida, CW row: 160 m is not offered');
      CheckEquals('', Reads(1, Band80),  'Florida, CW row: 80 m is not offered');
      CheckEquals('', Reads(2, Band160), 'Florida, SSB row: 160 m is not offered');
      CheckEquals('', Reads(2, Band80),  'Florida, SSB row: 80 m is not offered');
      CheckEquals('40', Reads(1, Band40), 'Florida, CW row: 40 m is needed');
      CheckEquals('10', Reads(2, Band10), 'Florida, SSB row: 10 m is needed');
      CheckEveryCellFollowsTheClass('Florida');

      (* CQ WW: every one of the six. *)
      Contest := ContestHandleOf(CQWWSSB);
      VisibleLog.ShowQSOStatus(call);
      CheckEquals('160', Reads(1, Band160), 'CQ WW: 160 m is offered');
      CheckEquals('80',  Reads(2, Band80),  'CQ WW: 80 m is offered');
      CheckEveryCellFollowsTheClass('CQ WW');

      (* ARRL 160: the other way round -- 160 m and nothing else. *)
      Contest := ContestHandleOf(ARRL160);
      VisibleLog.ShowQSOStatus(call);
      CheckEquals('160', Reads(1, Band160), 'ARRL 160: 160 m is offered');
      CheckEquals('', Reads(1, Band40),     'ARRL 160: 40 m is not');
      CheckEveryCellFollowsTheClass('ARRL 160');

      (* ARRL 10: 10 m and nothing else (issue 56, the QSO strip's half). *)
      Contest := ContestHandleOf(ARRL10);
      VisibleLog.ShowQSOStatus(call);
      CheckEquals('10', Reads(1, Band10),  'ARRL 10, CW row: 10 m is offered');
      CheckEquals('10', Reads(2, Band10),  'ARRL 10, SSB row: 10 m is offered');
      CheckEquals('', Reads(1, Band20),    'ARRL 10, CW row: 20 m is not');
      CheckEquals('', Reads(2, Band160),   'ARRL 10, SSB row: 160 m is not');
      CheckEveryCellFollowsTheClass('ARRL 10');
   finally
      ClearAllDupeSheets;
      ActiveMode := savedActiveMode;
      ActiveBand := savedActiveBand;
      Settings.Qso.ByMode := savedQsoByMode;
      Settings.Qso.ByBand := savedQsoByBand;
      Contest := savedContest;
      ReleaseActiveContest;
      end;
end;

(* THE MULT NEEDS STRIP OFFERS ONLY THE BANDS THE CONTEST USES -- issue 56
  (NY4I, ARRL 10, 2024-12-14): "Mult needs for AZ" listed every band of the
  strip in a single-band contest. The strip renders LOGEDIT's mask verbatim
  and LOGEDIT clears every band the contest does not credit through
  CreditedBands -- so the answer is the class's UsesBand, and ARRL 10 had not
  stated one (the base credits every band).

  SetMultStatus is asked directly -- the Mult strip's own writer -- with the
  multipliers per mode and not per band, as ARRL 10 counts them, so BOTH rows
  (CW, SSB) are judged. AZ is on no sheet, so it is needed wherever the
  contest credits it. CQ WW is the control: every band. *)
procedure TStatusAndNoticeTests.Test_TheMultNeedsStripOffersOnlyTheContestsBands;
var
   savedContest:     TContestHandle;
   savedMultByBand:  boolean;
   savedMultByMode:  boolean;
   savedNumberMults: Byte;
   savedActiveBand:  BandType;
   savedActiveMode:  ModeType;
   ctyPath:          string;

   function Cell(const aRow: integer; const aBand: BandType): TElementPanel;
   begin
      Result := TR4WMainForm.FindComponent(
                   Format('pnlMultNeedR%d_%s',
                          [aRow, string(BandStringsArrayWithOutSpaces[aBand])]))
                as TElementPanel;
   end;

   function Reads(const aRow: integer; const aBand: BandType): string;
   begin
      Result := Trim(string(Cell(aRow, aBand).Caption));
   end;

   (* Every cell of both rows against the class's UsesBand. *)
   procedure CheckEveryCellFollowsTheClass(const aName: string);
   var
      row:  integer;
      band: BandType;
   begin
      for row := 1 to 2 do
         begin
         for band := Band160 to Band10 do
            begin
            if ContestIdentity(Contest).UsesBand(band) then
               begin
               CheckEquals(Trim(string(BandStringsArrayWithOutSpaces[band])),
                           Reads(row, band),
                           Format('%s row %d: a band the contest uses reads its name', [aName, row]));
               end
            else
               begin
               CheckEquals('', Reads(row, band),
                           Format('%s row %d: a band the contest does not use is an empty cell', [aName, row]));
               end;
            end;
         end;
   end;

var
   row:  integer;
   band: BandType;
begin
   BeginTest('Test_TheMultNeedsStripOffersOnlyTheContestsBands');

   EnsureMainForm;
   BindMainGrids;

   for row := 1 to 2 do
      begin
      for band := Band160 to Band10 do
         begin
         if Cell(row, band) = nil then
            begin
            CheckTrue(False, 'uMainForm.lfm has every Mult-need cell of rows 1 and 2');
            Exit;
            end;
         end;
      end;

   (* The hint locates the call first (a DX-multiplier contest exits on an
     unknown country), so the shipped CTY.DAT is loaded, as above. *)
   ctyPath := ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' +
              PathDelim + 'target' + PathDelim + 'cty.dat';
   CheckTrue(ctyLoadInCountryFile(ctyPath, False, False, True), 'cty.dat loads');

   savedContest     := Contest;
   savedMultByBand  := Settings.Mult.ByBand;
   savedMultByMode  := Settings.Mult.ByMode;
   savedNumberMults := NumberDifferentMults;
   savedActiveBand  := ActiveBand;
   savedActiveMode  := ActiveMode;
   try
      (* ARRL 10 as it counts: per mode, not per band. NumberDifferentMults is
        LogCfg's start-up count, which a test binary never runs -- at 0 the
        strip is never written. *)
      Settings.Mult.ByBand := False;
      Settings.Mult.ByMode := True;
      NumberDifferentMults := 2;
      ActiveBand := Band10;
      ActiveMode := CW;
      mo.ClearAllMults;
      ClearAllDupeSheets;

      (* ARRL 10: the defect. *)
      Contest := ContestHandleOf(ARRL10);
      VisibleLog.SetMultStatus('W7XYZ', 'AZ');
      CheckEquals('10', Reads(1, Band10),  'ARRL 10, CW row: AZ is needed on 10 m');
      CheckEquals('10', Reads(2, Band10),  'ARRL 10, SSB row: AZ is needed on 10 m');
      CheckEquals('', Reads(1, Band160),   'ARRL 10, CW row: 160 m is not offered');
      CheckEquals('', Reads(1, Band20),    'ARRL 10, CW row: 20 m is not offered');
      CheckEquals('', Reads(2, Band40),    'ARRL 10, SSB row: 40 m is not offered');
      CheckEquals('', Reads(2, Band15),    'ARRL 10, SSB row: 15 m is not offered');
      CheckEveryCellFollowsTheClass('ARRL 10');

      (* CQ WW: the control -- a DX call is needed on every band. *)
      Contest := ContestHandleOf(CQWWSSB);
      ActiveBand := Band20;
      ActiveMode := Phone;
      VisibleLog.SetMultStatus('PJ4K', '');
      CheckEquals('160', Reads(1, Band160), 'CQ WW: 160 m is offered');
      CheckEquals('20', Reads(2, Band20),   'CQ WW: 20 m is offered');
      CheckEveryCellFollowsTheClass('CQ WW');
   finally
      mo.ClearAllMults;
      ClearAllDupeSheets;
      ActiveMode := savedActiveMode;
      ActiveBand := savedActiveBand;
      NumberDifferentMults := savedNumberMults;
      Settings.Mult.ByMode := savedMultByMode;
      Settings.Mult.ByBand := savedMultByBand;
      Contest := savedContest;
      ReleaseActiveContest;
      end;
end;

(* THE TOTALS GRID NAMES ONLY THE BANDS THE CONTEST USES -- the same Florida
  report. The band columns are at fixed positions, so a band the contest does
  not use keeps its column with no header (its cells could only read 0: an
  off-band QSO counts toward no total). The All column is a key, not a band,
  and always keeps its header. *)
procedure TStatusAndNoticeTests.Test_TheTotalsHeadersNameOnlyTheContestsBands;
var
   savedContest:    TContestHandle;
   savedActiveBand: BandType;
   savedActiveMode: ModeType;

   function Head(const aColumn: integer): string;
   var
      c: TComponent;
   begin
      c := TR4WMainForm.FindComponent(Format('pnlTotalHead_%d', [aColumn]));
      if c is TElementPanel then
         begin
         Result := Trim(string(TElementPanel(c).Caption));
         end
      else
         begin
         Result := '<missing>';
         end;
   end;

begin
   BeginTest('Test_TheTotalsHeadersNameOnlyTheContestsBands');

   EnsureMainForm;
   BindMainGrids;

   savedContest    := Contest;
   savedActiveBand := ActiveBand;
   savedActiveMode := ActiveMode;
   try
      ActiveBand := Band20;
      ActiveMode := CW;

      (* Columns 1..6 are 160..10, column 7 is All. *)
      Contest := ContestHandleOf(FLORIDAQSOPARTY);
      UpdateTotals2;
      CheckEquals('', Head(1), 'Florida: the 160 m column has no header');
      CheckEquals('', Head(2), 'Florida: the 80 m column has no header');
      CheckEquals(Trim(string(BandStringsArrayWithOutSpaces[Band40])), Head(3),
                  'Florida: 40 m keeps its column and its header');
      CheckEquals(Trim(string(BandStringsArrayWithOutSpaces[Band10])), Head(6),
                  'Florida: 10 m keeps its column and its header');
      CheckEquals(Trim(string(BandStringsArrayWithOutSpaces[AllBands])), Head(7),
                  'Florida: the All column keeps its header');

      (* ARRL 10 (issue 56): only the 10 m column and All are named. *)
      Contest := ContestHandleOf(ARRL10);
      ActiveBand := Band10;
      UpdateTotals2;
      CheckEquals('', Head(1), 'ARRL 10: the 160 m column has no header');
      CheckEquals('', Head(4), 'ARRL 10: the 20 m column has no header');
      CheckEquals('', Head(5), 'ARRL 10: the 15 m column has no header');
      CheckEquals(Trim(string(BandStringsArrayWithOutSpaces[Band10])), Head(6),
                  'ARRL 10: 10 m keeps its column and its header');
      CheckEquals(Trim(string(BandStringsArrayWithOutSpaces[AllBands])), Head(7),
                  'ARRL 10: the All column keeps its header');
      ActiveBand := Band20;

      Contest := ContestHandleOf(CQWWSSB);
      UpdateTotals2;
      CheckEquals(Trim(string(BandStringsArrayWithOutSpaces[Band160])), Head(1),
                  'CQ WW: the 160 m column is named');
      CheckEquals(Trim(string(BandStringsArrayWithOutSpaces[Band80])), Head(2),
                  'CQ WW: the 80 m column is named');
   finally
      ClearTotals(0);
      ActiveMode := savedActiveMode;
      ActiveBand := savedActiveBand;
      Contest := savedContest;
      ReleaseActiveContest;
      end;
end;

(* THE SWEEPSTAKES "MULT NEEDS FOR" HEADER NAMES THE SECTION -- NY4I bench,
  ARRL SS SSB, 2026-11-04. After W7ST (33M 18 UT) was logged it read
  "Mult needs for 18 UT :". LogContact remembers the exchange as check +
  section and its post-log step (RefreshNeedsAfterLoggedQSO -> ShowNeedsForCall)
  showed that text whole; the contest's DomesticMultiplierHint now answers the
  section. The same header is shown when a worked call is typed again
  (ShowStationInformation -> ShowNeedsForCall), which is where "32 IN" came
  from. Section multipliers count once per contest: not by band, not by mode. *)
procedure TStatusAndNoticeTests.Test_TheSweepstakesMultHeaderNamesTheSection;
var
   savedContest:      TContestHandle;
   savedMultByBand:   boolean;
   savedMultByMode:   boolean;
   savedNumberMults:  Byte;
   savedList:         TCallsignsList;
   savedTable:        TDomQTHTable;
   savedMults:        TMultsObject;
   header:            string;
begin
   BeginTest('Test_TheSweepstakesMultHeaderNamesTheSection');

   EnsureMainForm;
   BindMainGrids;

   savedContest     := Contest;
   savedMultByBand  := Settings.Mult.ByBand;
   savedMultByMode  := Settings.Mult.ByMode;
   savedNumberMults := NumberDifferentMults;
   savedList        := CallsignsList;
   CallsignsList    := TCallsignsList.Create;
   savedTable       := DomQTHTable;
   savedMults       := mo;
   (* THE SESSION'S SECTION TABLE, as a real SS log loads it: since issue
      209 option 1 a remembered text the table maps nothing in names the
      call, so the test must have the table the header maps through. *)
   DomQTHTable      := TDomQTHTable.Create;
   mo               := TMultsObject.Create;
   try
      Contest := ContestHandleOf(ARRLSSSSB);
      ReleaseActiveContest;
      LoadShippedDomFollowingIncludes(DomQTHTable, 'arrlsect.dom', True, 0);
      Settings.Mult.ByBand := False;
      Settings.Mult.ByMode := False;
      NumberDifferentMults := 1;
      mo.ClearAllMults;

      (* WHAT LogContact REMEMBERS FOR W7ST, and its post-log step. *)
      CallsignsList.AddIniitialExchange('W7ST', '18 UT');
      TR4WMainForm.pnlMultNeedsHeader.Caption := '';
      RefreshNeedsAfterLoggedQSO('W7ST', True);
      header := string(TR4WMainForm.pnlMultNeedsHeader.Caption);
      CheckTrue(Pos('UT', header) > 0, 'the header names the section: ' + header);
      CheckTrue(Pos('18', header) = 0, 'the header holds no check: ' + header);

      (* A WORKED CALL TYPED AGAIN -- the "32 IN" NY4I saw first. *)
      CallsignsList.AddIniitialExchange('W9XX', '32 IN');
      TR4WMainForm.pnlMultNeedsHeader.Caption := '';
      ShowNeedsForCall('W9XX');
      header := string(TR4WMainForm.pnlMultNeedsHeader.Caption);
      CheckTrue(Pos('IN', header) > 0, 'the typed call''s header names the section: ' + header);
      CheckTrue(Pos('32', header) = 0, 'the typed call''s header holds no check: ' + header);
   finally
      mo.Free;
      mo := savedMults;
      DomQTHTable.Free;
      DomQTHTable := savedTable;
      CallsignsList.Free;
      CallsignsList := savedList;
      NumberDifferentMults := savedNumberMults;
      Settings.Mult.ByMode := savedMultByMode;
      Settings.Mult.ByBand := savedMultByBand;
      Contest := savedContest;
      ReleaseActiveContest;
      end;
end;

(* ---------------------------------------------------------------------------
   ISSUE 207 -- THE "MULT NEEDS FOR" HEADER NAMES THE MULTIPLIER.

   The header is built from the exchange the log REMEMBERS for a call (the
   prefill text: name + QTH, class + section, serial + state, an alias as
   typed), so until 2026-11-05 it read 'TOM CA', '2A CT', 'WF' and the needs
   strip looked that text up on the multiplier sheet -- never found, every band
   needed. LOGDUPE.DomesticMultiplierOfRememberedExchange maps it to the
   multiplier key; the header shows the key upper-cased.

   ONE SESSION AT A TIME, as FoundContest would leave it for what these read:
   the contest, a fresh domestic table AND multiplier list (the loader writes
   every multiplier into mo.DomList, so a shared one would carry the last
   contest's keys), the exchange kind its US station runs, its field list,
   a US station's country, an empty call history.
   --------------------------------------------------------------------------- *)

var
   gNeedsSavedContest: TContestHandle;
   gNeedsSavedTable: TDomQTHTable;
   gNeedsSavedList: TCallsignsList;
   gNeedsSavedQualified: TQualifiedDupeSheet;
   gNeedsSavedMults: TMultsObject;
   gNeedsSavedFields: ExchangeInformationRecord;
   gNeedsSavedExchange: ExchangeType;
   gNeedsSavedInitial: InitialExchangeType;
   gNeedsSavedCountry: string;
   gNeedsSavedFilename: string;
   gNeedsSavedCountries: TStringList;
   gNeedsSavedNumberMults: Byte;
   gNeedsSavedByBand: boolean;
   gNeedsSavedByMode: boolean;
   gNeedsSavedDomByBand: TAdditionalMultByBand;
   gNeedsSavedBand: BandType;
   gNeedsSavedMode: ModeType;

procedure SaveNeedsSession;
var
   i: integer;
begin
   gNeedsSavedContest := Contest;
   gNeedsSavedTable := DomQTHTable;
   gNeedsSavedList := CallsignsList;
   gNeedsSavedQualified := QualifiedDupes;
   gNeedsSavedMults := mo;
   gNeedsSavedFields := ExchangeInformation;
   gNeedsSavedExchange := ContestSession.Exchange;
   gNeedsSavedInitial := ContestSession.InitialExchange;
   gNeedsSavedCountry := Settings.My.Country;
   gNeedsSavedFilename := Settings.Contest.DomesticFilename;
   gNeedsSavedNumberMults := NumberDifferentMults;
   gNeedsSavedByBand := Settings.Mult.ByBand;
   gNeedsSavedByMode := Settings.Mult.ByMode;
   gNeedsSavedDomByBand := DomesticMultByBand;
   gNeedsSavedBand := ActiveBand;
   gNeedsSavedMode := ActiveMode;
   gNeedsSavedCountries := TStringList.Create;
   for i := 0 to DomesticCountries.Count - 1 do
      begin
      gNeedsSavedCountries.Add(DomesticCountries.IDs[i]);
      end;
   DomQTHTable := nil;
   mo := nil;
   CallsignsList := nil;
   QualifiedDupes := nil;
   Settings.My.DeriveCountry('K');
end;

(* aContest's session, its file aDomFile ('' for none) loaded into a fresh
   table and list. Frees the previous session's objects. *)
procedure OpenNeedsSession(aContest: TContestHandle; const aDomFile: string;
                           const aCountries: array of string);
var
   i: integer;
   stated: TSessionDefaults;
   kind: ExchangeType;
begin
   DomQTHTable.Free;
   mo.Free;
   CallsignsList.Free;
   QualifiedDupes.Free;
   DomQTHTable := TDomQTHTable.Create;
   mo := TMultsObject.Create;
   CallsignsList := TCallsignsList.Create;
   QualifiedDupes := TQualifiedDupeSheet.Create;

   DomesticCountries.Clear;
   for i := Low(aCountries) to High(aCountries) do
      begin
      DomesticCountries.Add(CallString(aCountries[i]));
      end;

   Contest := aContest;
   ReleaseActiveContest;
   if aDomFile <> '' then
      begin
      LoadShippedDomFollowingIncludes(DomQTHTable, aDomFile, True, 0);
      end;
   Settings.Contest.DomesticFilename := aDomFile;

   (* THE EXCHANGE KIND, as ApplyContestTraits + ApplySessionDefaults resolve
      it for a US station -- the remembered text's builder reads it. *)
   kind := ContestIdentity(aContest).ExchangeKind;
   stated := TSessionDefaults.Create;
   try
      ContestIdentity(aContest).DescribeSession(
         MatrixStation('K0AAA', 'K', NorthAmerica, 'KS', 'KS', 'EM17', False,
                       SessionContestName(aContest, False)), stated);
      if stated.IsStated(svExchange) then
         begin
         kind := stated.Exchange;
         end;
   finally
      stated.Free;
      end;
   ContestSession.WriteExchange(kind);
   ExchangeInformation := ContestReceivedExchangeFields(ActiveContest(Contest));
end;

procedure RestoreNeedsSession;
var
   i: integer;
begin
   DomQTHTable.Free;
   mo.Free;
   CallsignsList.Free;
   QualifiedDupes.Free;
   DomQTHTable := gNeedsSavedTable;
   mo := gNeedsSavedMults;
   CallsignsList := gNeedsSavedList;
   QualifiedDupes := gNeedsSavedQualified;
   DomesticCountries.Clear;
   for i := 0 to gNeedsSavedCountries.Count - 1 do
      begin
      DomesticCountries.Add(CallString(gNeedsSavedCountries[i]));
      end;
   gNeedsSavedCountries.Free;
   ExchangeInformation := gNeedsSavedFields;
   ContestSession.WriteExchange(gNeedsSavedExchange);
   ContestSession.WriteInitialExchange(gNeedsSavedInitial);
   Settings.My.DeriveCountry(gNeedsSavedCountry);
   Settings.Contest.DomesticFilename := gNeedsSavedFilename;
   NumberDifferentMults := gNeedsSavedNumberMults;
   Settings.Mult.ByBand := gNeedsSavedByBand;
   Settings.Mult.ByMode := gNeedsSavedByMode;
   DomesticMultByBand := gNeedsSavedDomByBand;
   ActiveBand := gNeedsSavedBand;
   ActiveMode := gNeedsSavedMode;
   Contest := gNeedsSavedContest;
   ReleaseActiveContest;
end;

(* A QSO from W1AW with every field a field list can mark filled with a value
   that is NOT a QTH -- the name, class, age, check, zone, chapter, power and
   precedence the remembered text can join to the QTH -- and aQTH as typed.
   The domestic multiplier is what the loaded table gives aQTH. *)
procedure NeedsQSO(const aQTH: string; out aRX: ContestExchange);
begin
   ClearContestExchange(aRX);
   aRX.ceRecordKind := rkQSO;
   aRX.Callsign := 'W1AW';
   aRX.Band := Band20;
   aRX.Mode := CW;
   aRX.Name := 'TOM';
   aRX.ceClass := '2A';
   aRX.Age := 45;
   aRX.Check := 18;
   aRX.Zone := 5;
   aRX.Chapter := 'TAC';
   aRX.Power := 'KW';
   aRX.Precedence := 'A';
   (* ASCII aliases from a .dom file, at most ten characters (the caller
      skips longer ones), so the narrowing is bounded. *)
   aRX.QTHString := ShortString(aQTH);
   FoundDomesticQTH(aRX);
end;

(* The header ShowNeedsForCall leaves for aCall, whose remembered exchange is
   aRemembered. *)
function HeaderFor(const aCall: string; const aRemembered: string): string;
begin
   CallsignsList.AddIniitialExchange(aCall, aRemembered);
   TR4WMainForm.pnlMultNeedsHeader.Caption := '';
   ShowNeedsForCall(CallString(aCall));
   Result := string(TR4WMainForm.pnlMultNeedsHeader.Caption);
end;

(* The header ShowDomesticMultiplierStatus writes for aKey -- the expected
   caption, in whatever language the catalogue holds. *)
function HeaderNaming(const aKey: string): string;
begin
   TR4WMainForm.pnlMultNeedsHeader.Caption := '';
   VisibleLog.ShowDomesticMultiplierStatus(Str10(aKey));
   Result := string(TR4WMainForm.pnlMultNeedsHeader.Caption);
end;

(* THE TABLE OF ISSUE 207, KEPT: every registered contest that looks its QTH
   up in its domestic file, every alias of its file (the top file; its
   INCLUDEs are other contests' top files), a QSO carrying it, the remembered
   text the log builds, and the header. The header must name the QSO's
   multiplier, upper-cased, and the text the strip looks up must be the key
   exactly as the list spells it.

   Not asked, and counted so a reader sees them: an alias longer than ten
   characters or holding a blank (cut to a Str10, never found -- issue 208),
   an alias the table does not give a multiplier, and a QSO
   whose remembered text does not hold the QTH at all (RF Championship
   remembers no QTH; issue 211). A ONE-CHARACTER KEY IS ASKED like any
   other since issue 209 (the header's two-character guard is gone), and
   counted. *)
procedure TStatusAndNoticeTests.Test_TheMultHeaderIsTheMultiplierInEveryDomesticFileContest;
var
   handles: TContestHandleList;
   h: integer;
   fileName: string;
   path: string;
   lines: TStringList;
   items: TStringList;
   i, j, p: integer;
   alias: string;
   rx: ContestExchange;
   remembered: string;
   header: string;
   expected: string;
   lookup: string;
   contests: integer;
   asked: integer;
   failures: integer;
   report: string;
   skippedLong: integer;
   askedOneCharacter: integer;
   skippedUnknown: integer;
   skippedNotRemembered: integer;
begin
   BeginTest('Test_TheMultHeaderIsTheMultiplierInEveryDomesticFileContest');
   EnsureMainForm;
   BindMainGrids;

   contests := 0;
   asked := 0;
   failures := 0;
   report := '';
   skippedLong := 0;
   askedOneCharacter := 0;
   skippedUnknown := 0;
   skippedNotRemembered := 0;
   handles := KnownContests;
   SaveNeedsSession;
   lines := TStringList.Create;
   items := TStringList.Create;
   try
      items.Delimiter := ',';
      items.StrictDelimiter := True;
      for h := Low(handles) to High(handles) do
         begin
         fileName := ContestIdentity(handles[h]).DomesticFileName;
         if fileName = '' then
            begin
            Continue;
            end;
         fileName := fileName + '.dom';
         path := ExistingDataFile(ShippedDomDir + fileName);
         if not FileExists(path) then
            begin
            Continue;
            end;
         OpenNeedsSession(handles[h], fileName, DomesticCountriesKVEKH6KL);
         if not ContestUsesDomesticFile(ActiveContest(Contest)) then
            begin
            Continue;
            end;
         Inc(contests);
         NumberDifferentMults := 0;

         lines.LoadFromFile(AnsiString(path));
         for i := 0 to lines.Count - 1 do
            begin
            p := Pos('=', string(lines[i]));
            if (p = 0) or (Pos('INCLUDE', UpperCase(string(lines[i]))) = 1) then
               begin
               Continue;
               end;
            items.DelimitedText := AnsiString(Copy(string(lines[i]), p + 1, MaxInt));
            for j := 0 to items.Count - 1 do
               begin
               alias := UpperCase(Trim(string(items[j])));
               if (alias = '') or (alias[1] = '^') then
                  begin
                  Continue;
                  end;
               if (Length(alias) > 10) or (Pos(' ', alias) > 0) then
                  begin
                  Inc(skippedLong);
                  Continue;
                  end;
               NeedsQSO(alias, rx);
               if rx.DomMultQTH = '' then
                  begin
                  Inc(skippedUnknown);
                  Continue;
                  end;
               remembered := GetInitialExchangeStringFromContestExchange(rx);
               if Pos(alias, remembered) = 0 then
                  begin
                  Inc(skippedNotRemembered);
                  Continue;
                  end;
               Inc(asked);
               if Length(rx.DomMultQTH) = 1 then
                  begin
                  Inc(askedOneCharacter);
                  end;
               expected := HeaderNaming(string(rx.DomMultQTH));
               header := HeaderFor('W1AW', remembered);
               lookup := DomStringParse(Str14(remembered));
               (* NOT ONLY header = expected: both are '' when the gate
                  refuses the key, which is how issue 209 hid. The header
                  must be there and name the key upper-cased. *)
               if (header <> expected) or
                  (expected = '') or
                  (Pos(UpperCase(string(rx.DomMultQTH)), UpperCase(header)) = 0) or
                  (lookup <> string(rx.DomMultQTH)) then
                  begin
                  Inc(failures);
                  if failures <= 12 then
                     begin
                     report := report + sLineBreak + '   ' + ContestId(handles[h]) +
                               ' ' + alias + ': remembered "' + remembered +
                               '" header "' + Trim(header) + '" looked up "' + lookup +
                               '", multiplier "' + string(rx.DomMultQTH) + '"';
                     end;
                  end;
               end;
            end;
         end;
   finally
      items.Free;
      lines.Free;
      RestoreNeedsSession;
      end;

   CheckEquals(0, failures, 'headers that do not name the multiplier:' + report);
   (* THE WALK REACHED THE CONTESTS IT IS ABOUT -- 102 contest-station pairs
      used a file in the issue 207 measurement; this walk, at the US
      station, reached 98 contests and asked 12956 aliases on 2026-11-05.
      Floors, so a walk that stops finding them fails. *)
   CheckTrue(contests >= 90, 'domestic-file contests walked: ' + IntToStr(contests));
   CheckTrue(asked >= 12000, 'aliases asked: ' + IntToStr(asked));
   CheckTrue(askedOneCharacter > 0, 'one-character keys asked (issue 209): ' + IntToStr(askedOneCharacter));
   logger.info('[issue 207] %d contests, %d aliases asked (%d of them one-character keys); not asked: %d long or blank, %d unknown, %d not in the remembered text',
               [contests, asked, askedOneCharacter, skippedLong, skippedUnknown, skippedNotRemembered]);
end;

(* THE PINS NAMED ON ISSUE 207, through the header and the strip. *)
procedure TStatusAndNoticeTests.Test_TheMultHeaderPinsOfIssue207;
var
   rx: ContestExchange;
   header: string;
   multNeed20: TElementPanel;

   procedure LogIt(var aRX: ContestExchange);
   begin
      ctyLocateCall(aRX.Callsign, aRX.QTH);
      SetDXQTHAndPrefix(aRX);
      Sheet.SetMultFlags(aRX);
      Sheet.AddQSOToSheets(@aRX, False);
      AddQSOToDupeSheets(aRX, False);
   end;

   (* One MWC QSO from aCall, scored by the class: its multiplier is aKey,
      the header names it before and after, and the 20 m cell goes from
      needed to worked. *)
   procedure MWCPin(const aCall: string; const aKey: string);
   var
      qso: ContestExchange;
      shown: string;
   begin
      ClearContestExchange(qso);
      qso.ceRecordKind := rkQSO;
      qso.Callsign := CallString(aCall);
      qso.Band := Band20;
      qso.Mode := CW;
      ActiveContest(Contest).ScoreQSO(qso);
      CheckEquals(aKey, string(qso.DomMultQTH), 'MWC ' + aCall + ': the multiplier is the last character');
      shown := HeaderNaming(string(qso.DomMultQTH));
      CheckTrue(Pos(' ' + aKey, shown) > 0, 'MWC ' + aCall + ': the header names ' + aKey + ': ' + shown);
      CheckEquals('20', Trim(string(multNeed20.Caption)), 'MWC ' + aCall + ': before the QSO, ' + aKey + ' is needed on 20 m');
      LogIt(qso);
      shown := HeaderNaming(string(qso.DomMultQTH));
      CheckTrue(Pos(' ' + aKey, shown) > 0, 'MWC ' + aCall + ': after the QSO the header still names ' + aKey);
      CheckEquals('', Trim(string(multNeed20.Caption)), 'MWC ' + aCall + ': after the QSO, ' + aKey + ' is worked: the cell is empty');
   end;

   (* One zone-only station and one HQ station in aContest, through the
      logging tail and a retype -- see the caller. *)
   procedure IARUZonePin(aContest: TContestHandle; const aName: string);
   var
      qso: ContestExchange;
      multNeed40: TElementPanel;
      shown: string;
   begin
      multNeed40 := TR4WMainForm.FindComponent('pnlMultNeedR1_40') as TElementPanel;
      OpenNeedsSession(aContest, 'iaruhq.dom', DomesticCountriesKVEKH6KL);
      Settings.Mult.ByBand := True;
      Settings.Mult.ByMode := False;
      NumberDifferentMults := 1;
      ActiveBand := Band20;
      ActiveMode := CW;
      ClearContestExchange(qso);
      qso.ceRecordKind := rkQSO;
      qso.Callsign := 'K1ABC';
      qso.Band := Band40;
      qso.Mode := CW;
      qso.Zone := 8;
      ctyLocateCall(qso.Callsign, qso.QTH);
      SetDXQTHAndPrefix(qso);
      ActiveContest(Contest).ScoreQSO(qso);
      CallsignsList.AddIniitialExchange('K1ABC', GetInitialExchangeStringFromContestExchange(qso));
      CheckEquals('8 ', CallsignsList.GetIniitialExchange('K1ABC'), aName + ': the log remembers the zone alone');
      Sheet.SetMultFlags(qso);
      Sheet.AddQSOToSheets(@qso, True);
      AddQSOToDupeSheets(qso, False);
      RefreshNeedsAfterLoggedQSO('K1ABC', True);
      shown := string(TR4WMainForm.pnlMultNeedsHeader.Caption);
      CheckTrue(Pos('K1ABC', shown) > 0, aName + ' K1ABC logged: the header names the call: ' + shown);
      ShowNeedsForCall('K1ABC');
      shown := string(TR4WMainForm.pnlMultNeedsHeader.Caption);
      CheckTrue(Pos('K1ABC', shown) > 0, aName + ' K1ABC retyped: the header names the call: ' + shown);
      CheckEquals('', Trim(string(multNeed40.Caption)), aName + ' K1ABC retyped: zone 8 is worked on 40 m');

      CallsignsList.AddIniitialExchange('W1AW', 'ARRL');
      ShowNeedsForCall('W1AW');
      shown := string(TR4WMainForm.pnlMultNeedsHeader.Caption);
      CheckTrue(Pos(' ARRL', shown) > 0, aName + ' W1AW: an HQ header is unchanged: ' + shown);
   end;

   (* ISSUE 213, NY4I's bench (IARU HF, 2026-11-05): W1AW logged on 160 m CW
      with zone 7 -- CTY.DAT says ITU 8 -- and retyped on 80 m. The strip
      showed 160 needed, following the call's zone. A PRIOR CONTACT'S ZONE
      TRUMPS THE CALL'S; with several, the MOST RECENTLY LOGGED one; with
      none, the call's. The call-window MULT flag (DetermineIfNewMult) asks
      the same lookup. *)
   (* aCall remembered as aRemembered in aContest: the header names aHeaderKey
      (upper case), or the call when aHeaderKey is ''. *)
   procedure BareFieldPin(aContest: TContestHandle; const aDomFile: string;
                          const aCall: string; const aRemembered: string;
                          const aHeaderKey: string);
   var
      shown: string;
      what: string;
   begin
      OpenNeedsSession(aContest, aDomFile, DomesticCountriesKVEKH6KL);
      what := ContestId(aContest) + ' ' + aCall + ' remembered "' + aRemembered + '"';
      shown := HeaderFor(aCall, aRemembered);
      if aHeaderKey = '' then
         begin
         CheckTrue(Pos(aCall, shown) > 0, what + ': the header names the call: ' + shown);
         CheckEquals('', DomStringParse(Str14(aRemembered)), what + ': no hint');
         end
      else
         begin
         CheckTrue(Pos(' ' + aHeaderKey, UpperCase(shown)) > 0, what + ': the header names ' + aHeaderKey + ': ' + shown);
         CheckTrue(Pos(aCall, shown) = 0, what + ': not the call: ' + shown);
         end;
   end;

   procedure PriorZonePin;
   var
      qso: ContestExchange;
      multNeed160: TElementPanel;

      procedure LogZone(const aCall: string; aBand: BandType; aZone: integer);
      begin
         ClearContestExchange(qso);
         qso.ceRecordKind := rkQSO;
         qso.Callsign := CallString(aCall);
         qso.Band := aBand;
         qso.Mode := CW;
         qso.Zone := aZone;
         ctyLocateCall(qso.Callsign, qso.QTH);
         SetDXQTHAndPrefix(qso);
         ActiveContest(Contest).ScoreQSO(qso);
         CallsignsList.AddIniitialExchange(aCall, GetInitialExchangeStringFromContestExchange(qso));
         Sheet.SetMultFlags(qso);
         Sheet.AddQSOToSheets(@qso, True);
         AddQSOToDupeSheets(qso, False);
      end;

   begin
      multNeed160 := TR4WMainForm.FindComponent('pnlMultNeedR1_160') as TElementPanel;
      OpenNeedsSession(ContestHandleOf(IARU), 'iaruhq.dom', DomesticCountriesKVEKH6KL);
      Settings.Mult.ByBand := True;
      Settings.Mult.ByMode := False;
      NumberDifferentMults := 1;
      ActiveBand := Band80;
      ActiveMode := CW;
      CheckEquals(8, integer(ctyGetITUZone('W1AW')), 'the control: CTY.DAT gives W1AW ITU zone 8');

      LogZone('W1AW', Band160, 7);
      ShowNeedsForCall('W1AW');
      CheckEquals('', Trim(string(multNeed160.Caption)),
                  'IARU W1AW logged zone 7 on 160, retyped on 80: 160 is worked (zone 7)');
      CheckFalse(VisibleLog.DetermineIfNewMult('W1AW', Band160, CW),
                 'IARU W1AW: no new multiplier on 160 -- the MULT flag agrees with the strip');

      (* No prior contact: the call's zone, 8, not worked on 160. *)
      ShowNeedsForCall('W2XYZ');
      CheckEquals('160', Trim(string(multNeed160.Caption)),
                  'IARU W2XYZ, never worked: its CTY zone 8 is needed on 160');
      CheckTrue(VisibleLog.DetermineIfNewMult('W2XYZ', Band160, CW),
                'IARU W2XYZ: a new multiplier on 160');

      (* Several prior contacts: the most recently logged zone. W1AW again,
         on 40 m with zone 6: zone 6 is not worked on 160. *)
      LogZone('W1AW', Band40, 6);
      ShowNeedsForCall('W1AW');
      CheckEquals('160', Trim(string(multNeed160.Caption)),
                  'IARU W1AW last logged zone 6: zone 6 is needed on 160');
   end;

begin
   BeginTest('Test_TheMultHeaderPinsOfIssue207');
   EnsureMainForm;
   BindMainGrids;
   multNeed20 := TR4WMainForm.FindComponent('pnlMultNeedR1_20') as TElementPanel;
   CheckTrue(multNeed20 <> nil, 'uMainForm.lfm has the 20 m mult need cell of row 1');
   CheckTrue(ctyLoadInCountryFile(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' +
                                  PathDelim + 'target' + PathDelim + 'cty.dat', False, False, True),
             'cty.dat loads');

   SaveNeedsSession;
   try
      (* SWEEPSTAKES 'WF': arrlsect.dom files it as 'WcF = WC, WF, WCF'. The
         header shows WCF; the strip looks up WcF, so it goes worked. *)
      OpenNeedsSession(ContestHandleOf(ARRLSSSSB), 'arrlsect.dom', DomesticCountriesARRLSections);
      Settings.Mult.ByBand := False;
      Settings.Mult.ByMode := False;
      NumberDifferentMults := 1;
      ActiveBand := Band20;
      ActiveMode := Phone;
      NeedsQSO('WF', rx);
      rx.Mode := Phone;
      rx.Check := 59;
      CheckEquals('WCF', UpperCase(string(rx.DomMultQTH)), 'WF is the WcF multiplier');
      CheckEquals('A WF 59', GetInitialExchangeStringFromContestExchange(rx), 'the remembered text holds the alias as typed');
      CheckEquals('WcF', DomStringParse('59 WF'), 'the strip looks up the key as the list spells it');
      header := HeaderFor('W1AW', '59 WF');
      CheckEquals(HeaderNaming('WcF'), header, 'before the QSO: the header names WCF');
      CheckTrue(Pos('WCF', header) > 0, 'upper-cased: ' + header);
      CheckEquals('20', Trim(string(multNeed20.Caption)), 'before the QSO, WcF is needed on 20 m');
      LogIt(rx);
      TR4WMainForm.pnlMultNeedsHeader.Caption := '';
      RefreshNeedsAfterLoggedQSO('W1AW', True);
      CheckTrue(Pos('WCF', string(TR4WMainForm.pnlMultNeedsHeader.Caption)) > 0,
                'after the QSO the header still names WCF');
      CheckEquals('', Trim(string(multNeed20.Caption)), 'after the QSO, WcF is worked: the cell is empty');

      (* NO MULTIPLIER IN THE REMEMBERED TEXT: the call's own status, not the
         previous header left on screen. *)
      TR4WMainForm.pnlMultNeedsHeader.Caption := 'Mult needs for STALE :';
      CallsignsList.AddIniitialExchange('W7ST', '18');
      ShowNeedsForCall('W7ST');
      header := string(TR4WMainForm.pnlMultNeedsHeader.Caption);
      CheckTrue(Pos('W7ST', header) > 0, 'SS 18: the header names the call: ' + header);
      CheckTrue(Pos('STALE', header) = 0, 'SS 18: the previous header is gone: ' + header);

      (* NAQP: the name before the state. 'DE CA' is Del in California -- the
         whole text maps to nothing, and the LAST word the file knows is the
         QTH, so CA (DE is a state too). *)
      OpenNeedsSession(ContestHandleOf(NAQSOCW), 'naqp.dom', DomesticCountriesKVEKH6KL);
      CheckEquals('CA', UpperCase(DomStringParse('TOM CA')), 'NAQP TOM CA: the multiplier');
      CheckEquals('CA', UpperCase(DomStringParse('DE CA')), 'NAQP DE CA: the last word that maps');
      header := HeaderFor('N6ABC', 'TOM CA');
      CheckEquals(HeaderNaming(DomStringParse('TOM CA')), header, 'NAQP TOM CA: the header');
      CheckTrue(Pos('TOM', header) = 0, 'no name in the header: ' + header);
      header := HeaderFor('N6DEL', 'DE CA');
      CheckTrue((Pos(' CA', header) > 0) and (Pos('DE', header) = 0), 'NAQP DE CA: the header names CA: ' + header);

      (* ISSUE 209: A ONE-CHARACTER KEY IS A MULTIPLIER. MWC's multiplier is
         the call's last character (TContestMWC.CalculateQSOPoints) -- W for
         OK1W, C for OK2C. ShowDomesticMultiplierStatus, handed it, names it
         and the strip goes from needed to worked on 20 m; the two-character
         guard refused both. This pins the routine; the live path follows. *)
      OpenNeedsSession(ContestHandleOf(MWC), 'mwc.dom', ['MWC']);
      Settings.Mult.ByBand := True;
      Settings.Mult.ByMode := False;
      NumberDifferentMults := 1;
      ActiveBand := Band20;
      ActiveMode := CW;
      CheckTrue(ContestIsValidDomesticMultiplier(ActiveContest(Contest), 'W'),
                'MWC: W is a multiplier');
      CheckFalse(ContestIsValidDomesticMultiplier(ActiveContest(Contest), ''),
                 'MWC: an empty text is not');
      MWCPin('OK1W', 'W');
      MWCPin('OK2C', 'C');

      (* MWC ON THE LIVE PATH (issue 209, NY4I 2026-11-05: a multiplier
         computed from the call is what the header and strip use, as CQ WW's
         zone is). MWC remembers no exchange text, so ShowNeedsForCall shows
         the CALL's status -- the header names the call, as for CQ WW -- and
         the strip asks the class's DomesticMultiplierFromCall for the
         letter. Measured before the class answered it: the strip was empty
         for every call, fresh, after the QSO and retyped. *)
      OpenNeedsSession(ContestHandleOf(MWC), 'mwc.dom', ['MWC']);
      Settings.Mult.ByBand := True;
      Settings.Mult.ByMode := False;
      NumberDifferentMults := 1;
      ActiveBand := Band20;
      ActiveMode := CW;
      ShowNeedsForCall('OK1W');
      header := string(TR4WMainForm.pnlMultNeedsHeader.Caption);
      CheckTrue(Pos('OK1W', header) > 0, 'MWC OK1W typed: the header names the call: ' + header);
      CheckEquals('20', Trim(string(multNeed20.Caption)), 'MWC OK1W typed: W is needed on 20 m');
      ClearContestExchange(rx);
      rx.ceRecordKind := rkQSO;
      rx.Callsign := 'OK1W';
      rx.Band := Band20;
      rx.Mode := CW;
      ActiveContest(Contest).ScoreQSO(rx);
      LogIt(rx);
      RefreshNeedsAfterLoggedQSO('OK1W', True);
      CheckEquals('', Trim(string(multNeed20.Caption)), 'MWC OK1W logged: W is worked on 20 m');
      ShowNeedsForCall('OK5W');
      CheckEquals('', Trim(string(multNeed20.Caption)), 'MWC OK5W typed: its W is worked on 20 m');
      ShowNeedsForCall('OK1Z');
      CheckEquals('20', Trim(string(multNeed20.Caption)), 'MWC OK1Z typed: Z is still needed on 20 m');
      ShowNeedsForCall('OK1W');
      CheckEquals('', Trim(string(multNeed20.Caption)), 'MWC OK1W retyped: still worked');

      (* A GRID CONTEST KEEPS THE OLD ANSWER: WSJT-X hands the first two
         characters of whatever grid it decoded, and one is not a grid
         field. *)
      OpenNeedsSession(ContestHandleOf(WWDIGI), '', []);
      CheckFalse(ContestIsValidDomesticMultiplier(ActiveContest(Contest), 'F'),
                 'WW Digi: one character is not a grid field');
      CheckTrue(ContestIsValidDomesticMultiplier(ActiveContest(Contest), 'FN'),
                'WW Digi: FN is');
      CheckEquals('', HeaderNaming('F'), 'WW Digi: no header for F');
      CheckTrue(Pos('FN', HeaderNaming('FN')) > 0, 'WW Digi: the header names FN');

      (* IARU HF AND WRTC: A ZONE ALONE IS NOT AN HQ (issue 209, NY4I
         2026-11-05) -- the zone comes from the call, as in CQ WW. K1ABC sent
         zone 8 and no HQ on 40 m; the log remembers '8 '. Measured before:
         the header read "8" and every band showed needed. Now the header
         names the call and the strip follows its ITU zone: worked on 40,
         needed on 20. An HQ station's header is unchanged. *)
      IARUZonePin(ContestHandleOf(IARU), 'IARU HF');
      IARUZonePin(ContestHandleOf(WRTC), 'WRTC');

      PriorZonePin;

      (* ISSUE 209 OPTION 1 (NY4I 2026-11-05): A REMEMBERED TEXT THE DOMESTIC
         FILE MAPS NOTHING IN IS A BARE FIELD, NOT A MULTIPLIER -- the header
         names the call. Measured before: 30 domestic-file contests showed
         the field ('6 ' a zone, 'TOM ' a name). YOTA's age IS its
         multiplier (UnmappedHintIsTheMultiplier) and still heads the strip;
         a key that is not its own alias still maps (michigan_cty.dom
         'Presq = PRES'). *)
      BareFieldPin(ContestHandleOf(CQWWRTTY), 's48p14dc.dom', 'XE1ABC', '6 ', '');
      BareFieldPin(ContestHandleOf(CQ160CW), 's48p14dc.dom', 'XE1ABC', '6 ', '');
      BareFieldPin(ContestHandleOf(NAQSOCW), 'naqp.dom', 'N6ABC', 'TOM ', '');
      BareFieldPin(ContestHandleOf(YOTA), 'YOTA.dom', 'DL1ABC', '9', '9');
      BareFieldPin(ContestHandleOf(MICHQSOPARTY), 'michigan_cty.dom', 'W8ABC', 'PRES', 'PRESQ');
   finally
      RestoreNeedsSession;
      end;
end;

(* ISSUE 79 (GM0GAV, RSGB IOTA): "Mult needs for" did not follow an island
   worked on another band. GM0GAV gave EU5 on 40 m CW; typed again on 20 m
   CW the strip must name EU-005 and show it needed on 20 m and worked on
   40 m, and once the 20 m QSO is logged, worked on 20 m too. IOTA has no
   domestic file: its multiplier is the reference the class reads from the
   typed text (TContestRSGBIOTA.DomesticMultiplierFromQTH), and the header's
   hint is the same reading of the remembered text (DomesticMultiplierHint).
   By band AND by mode, as the class's flags state, so row 1 is CW.

   THE QSO IS ENTERED AS TYPED (ParametersOkay), then put on the sheets and
   remembered as LogContact does -- so the remembered text is the one the
   entry path leaves ('EU5', the literal the SQLite log also stores and the
   loader re-remembers; uTestLogRepository round-trips QTHString). The
   entry shapes the parser documents ('599 12 EU5', '12 EU5') pass on the
   current code: GM0GAV's own 2016 port of the domestic "needs" display
   (D7 6961582d, n4af/tr4w #81) and issue #100's post-log refresh are what
   this pins. ONE SHAPE REPRODUCED THE SYMPTOM: '5NN 12 EU5' was ACCEPTED
   with QTH '5NN' -- the '<word> <number>' branch of
   ProcessRSTQSONumberAndPossibleDomesticQTHExchange overwrote the
   FoundDomesticQTH answer with True (as D7 did) -- so the QSO had no island,
   scored 2, and the header named the call. Since issue 263 it is refused
   with its message and writes nothing; uTestPossibleDomesticQTHEntry pins
   it. *)
procedure TStatusAndNoticeTests.Test_IOTAMultNeedsFollowAnIslandWorkedOnAnotherBand;
var
   multNeed20: TElementPanel;
   multNeed40: TElementPanel;
   header: string;
   savedCallWindow: CallString;

   procedure LogIsland(const aCall: string; aBand: BandType; const aTyped: string);
   var
      qso: ContestExchange;
      hz: integer;
   begin
      qso := Default(ContestExchange);
      if aBand = Band40 then
         begin
         hz := 7025000;
         end
      else
         begin
         hz := 14025000;
         end;
      CallWindowString := CallString(aCall);
      ExchangeErrorMessage := '';
      CheckTrue(ParametersOkay(CallString(aCall), Str40(aTyped), aBand, CW, hz, qso),
                'IOTA ' + aCall + ' "' + aTyped + '" is accepted: ' + string(ExchangeErrorMessage));
      CheckEquals('EU-005', string(qso.DomMultQTH), 'IOTA "' + aTyped + '": the multiplier is EU-005');
      CheckEquals(15, integer(qso.QSOPoints), 'IOTA "' + aTyped + '": an island QSO scores 15');
      qso.ceRecordKind := rkQSO;
      CallsignsList.AddIniitialExchange(aCall, GetInitialExchangeStringFromContestExchange(qso));
      CheckEquals('EU5', CallsignsList.GetIniitialExchange(aCall),
                  'IOTA ' + aCall + ': the log remembers the reference as typed');
      Sheet.SetMultFlags(qso);
      Sheet.AddQSOToSheets(@qso, True);
      AddQSOToDupeSheets(qso, False);
   end;

begin
   BeginTest('Test_IOTAMultNeedsFollowAnIslandWorkedOnAnotherBand');
   EnsureMainForm;
   BindMainGrids;
   multNeed20 := TR4WMainForm.FindComponent('pnlMultNeedR1_20') as TElementPanel;
   multNeed40 := TR4WMainForm.FindComponent('pnlMultNeedR1_40') as TElementPanel;
   if (multNeed20 = nil) or (multNeed40 = nil) then
      begin
      CheckTrue(False, 'uMainForm.lfm has the 20 m and 40 m mult need cells of row 1');
      Exit;
      end;
   CheckTrue(ctyLoadInCountryFile(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' +
                                  PathDelim + 'target' + PathDelim + 'cty.dat', False, False, True),
             'cty.dat loads');

   savedCallWindow := CallWindowString;
   SaveNeedsSession;
   try
      OpenNeedsSession(ContestHandleOf(IOTA), '', []);
      (* WHAT FoundContest AND LogCfg DERIVE, asked of the contest rather than
         assumed: by band and by mode (ApplyContestTraits reads these flags),
         and one multiplier kind, the domestic one -- LogCfg counts
         NumberDifferentMults from the Doing*Mults answers, and at 0 the
         strip is never written. *)
      CheckTrue(ContestIdentity(Contest).MultByBand, 'IOTA counts multipliers by band');
      CheckTrue(ContestIdentity(Contest).MultByMode, 'IOTA counts multipliers by mode');
      CheckTrue(DoingDomesticMults, 'IOTA has a domestic multiplier');
      CheckFalse(DoingDXMults or DoingZoneMults or DoingPrefixMults, 'IOTA has no other multiplier');
      Settings.Mult.ByBand := ContestIdentity(Contest).MultByBand;
      Settings.Mult.ByMode := ContestIdentity(Contest).MultByMode;
      NumberDifferentMults := 1;
      ActiveBand := Band20;
      ActiveMode := CW;

      (* WORKED ON 40 m CW WITH HIS ISLAND. *)
      LogIsland('GM0GAV', Band40, '599 12 EU5');
      RefreshNeedsAfterLoggedQSO('GM0GAV', True);
      header := string(TR4WMainForm.pnlMultNeedsHeader.Caption);
      CheckTrue(Pos('EU-005', header) > 0, 'logged on 40: the header names EU-005: ' + header);
      CheckEquals('', Trim(string(multNeed40.Caption)), 'logged on 40: EU-005 is worked on 40 m CW');
      CheckEquals('20', Trim(string(multNeed20.Caption)), 'logged on 40: EU-005 is still needed on 20 m CW');

      (* TYPED AGAIN ON 20 m. *)
      TR4WMainForm.pnlMultNeedsHeader.Caption := '';
      ShowNeedsForCall('GM0GAV');
      header := string(TR4WMainForm.pnlMultNeedsHeader.Caption);
      CheckTrue(Pos('EU-005', header) > 0, 'retyped on 20: the header names EU-005: ' + header);
      CheckEquals('', Trim(string(multNeed40.Caption)), 'retyped on 20: EU-005 is worked on 40 m CW');
      CheckEquals('20', Trim(string(multNeed20.Caption)), 'retyped on 20: EU-005 is needed on 20 m CW');

      (* AND LOGGED ON 20 m: the strip takes 20 out. *)
      LogIsland('GM0GAV', Band20, '12 EU5');
      RefreshNeedsAfterLoggedQSO('GM0GAV', True);
      header := string(TR4WMainForm.pnlMultNeedsHeader.Caption);
      CheckTrue(Pos('EU-005', header) > 0, 'logged on 20: the header names EU-005: ' + header);
      CheckEquals('', Trim(string(multNeed20.Caption)), 'logged on 20: EU-005 is worked on 20 m CW');

      (* ANOTHER STATION ON THE SAME ISLAND, never worked: EU-005 is worked on
         both bands already, whoever sent it. *)
      CallsignsList.AddIniitialExchange('GM3ABC', 'EU005');
      ShowNeedsForCall('GM3ABC');
      CheckEquals('', Trim(string(multNeed20.Caption)), 'GM3ABC on EU005: EU-005 is worked on 20 m CW');
      CheckEquals('', Trim(string(multNeed40.Caption)), 'GM3ABC on EU005: EU-005 is worked on 40 m CW');
   finally
      RestoreNeedsSession;
      CallWindowString := savedCallWindow;
      end;
end;

(* ISSUE 70 (HB9RB): THE EUROPEAN HF CHAMPIONSHIP'S MULTIPLIER IS THE YEAR THE
   OPERATOR WAS FIRST LICENSED, 00 TO 99, sent where a zone goes ('599 85'). The
   call alone cannot say it -- unlike a CQ or ITU zone, CTY.DAT has no year --
   so the hint had no opinion and no call or spot was ever shown needing a
   year. What INITIAL.EX, a call history file or the log REMEMBERS for the call
   can say it: the class reads that text as the year
   (TContestBase.ZoneMultiplierFromCall), and the need strip, the call-window
   MULT flag and the band map's M (all GetMultArray) follow it.

   THE QSO IS ENTERED AS TYPED (ParametersOkay), so the year lands in the cell
   the parser and SetMultFlags use -- the hint must read the same cell. YEAR 00
   IS A YEAR: 0 is never "none" for this contest. *)
var
   gEUHFCRemembered: string;

function EUHFCRememberedText(const aCall: string): string;
begin
   Result := gEUHFCRemembered;
end;

(* The class's reading of a remembered text alone: True and the year, or
   False ('-' in the result). *)
function EUHFCYearOf(const aRemembered: string): string;
var
   lookups: TMultiplierHintLookups;
   year: integer;
begin
   lookups := Default(TMultiplierHintLookups);
   lookups.InitialExchangeOf := @EUHFCRememberedText;
   gEUHFCRemembered := aRemembered;
   if ContestIdentity(ContestHandleOf(EUROPEANHFC)).ZoneMultiplierFromCall('S50A', lookups, year) then
      begin
      Result := IntToStr(year);
      end
   else
      begin
      Result := '-';
      end;
end;

procedure TStatusAndNoticeTests.Test_EUHFCYearNeedFollowsTheRememberedExchange;
var
   multNeed20: TElementPanel;
   multNeed40: TElementPanel;
   savedCallWindow: CallString;
   savedZoneMode: ZoneModeType;
   baseProbe: integer;

   procedure LogYear(const aCall: string; const aTyped: string; aYear: integer);
   var
      qso: ContestExchange;
   begin
      qso := Default(ContestExchange);
      CallWindowString := CallString(aCall);
      ExchangeErrorMessage := '';
      CheckTrue(ParametersOkay(CallString(aCall), Str40(aTyped), Band20, CW, 14025000, qso),
                'EUHFC ' + aCall + ' "' + aTyped + '" is accepted: ' + string(ExchangeErrorMessage));
      (* The year's own field since issue 298; stage 4 stopped copying it
         into the zone slot. *)
      CheckTrue(qso.RcvdYearKnown, 'EUHFC "' + aTyped + '": a year is received');
      CheckEquals(aYear, integer(qso.RcvdYear), 'EUHFC "' + aTyped + '": the year is the year field');
      qso.ceRecordKind := rkQSO;
      CallsignsList.AddIniitialExchange(aCall, GetInitialExchangeStringFromContestExchange(qso));
      CheckEquals(IntToStr(aYear), Trim(CallsignsList.GetIniitialExchange(aCall)),
                  'EUHFC ' + aCall + ': the log remembers the year');
      Sheet.SetMultFlags(qso);
      CheckTrue(qso.ZoneMult, 'EUHFC ' + aCall + ': the year is a new multiplier on 20 m');
      Sheet.AddQSOToSheets(@qso, True);
      AddQSOToDupeSheets(qso, False);
   end;

   procedure StripFor(const aCall: string; const aNeed20: string; const aNeed40: string;
                      const aWhat: string);
   begin
      ShowNeedsForCall(CallString(aCall));
      CheckEquals(aNeed20, Trim(string(multNeed20.Caption)), aWhat + ': the 20 m cell');
      CheckEquals(aNeed40, Trim(string(multNeed40.Caption)), aWhat + ': the 40 m cell');
   end;

begin
   BeginTest('Test_EUHFCYearNeedFollowsTheRememberedExchange');
   (* THE CLASS'S READING: the last word, one or two digits. *)
   CheckEquals('85', EUHFCYearOf('85'), 'EUHFC remembered "85"');
   CheckEquals('5', EUHFCYearOf('5 '), 'EUHFC remembered "5 " (year 05, as the log writes it)');
   CheckEquals('0', EUHFCYearOf('00'), 'EUHFC remembered "00"');
   CheckEquals('85', EUHFCYearOf('599 85'), 'EUHFC remembered "599 85"');
   CheckEquals('-', EUHFCYearOf(''), 'EUHFC nothing remembered');
   CheckEquals('-', EUHFCYearOf('1985'), 'EUHFC remembered "1985": not guessed');
   CheckEquals('-', EUHFCYearOf('TOM'), 'EUHFC remembered "TOM"');
   CheckEquals('-', EUHFCYearOf('8A'), 'EUHFC remembered "8A"');
   CheckFalse(ContestIdentity(ContestHandleOf(IOTA)).ZoneMultiplierFromCall('S50A',
                 Default(TMultiplierHintLookups), baseProbe),
              'the base has no opinion');

   EnsureMainForm;
   BindMainGrids;
   multNeed20 := TR4WMainForm.FindComponent('pnlMultNeedR1_20') as TElementPanel;
   multNeed40 := TR4WMainForm.FindComponent('pnlMultNeedR1_40') as TElementPanel;
   if (multNeed20 = nil) or (multNeed40 = nil) then
      begin
      CheckTrue(False, 'uMainForm.lfm has the 20 m and 40 m mult need cells of row 1');
      Exit;
      end;
   CheckTrue(ctyLoadInCountryFile(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' +
                                  PathDelim + 'target' + PathDelim + 'cty.dat', False, False, True),
             'cty.dat loads');

   savedCallWindow := CallWindowString;
   savedZoneMode := CTY.ctyZoneMode;
   SaveNeedsSession;
   try
      OpenNeedsSession(ContestHandleOf(EUROPEANHFC), '', []);
      (* THE CTY ZONE MODE FoundContest SETS (ApplyContestTraits): ITU, so the
         parser's CQ-zone limit (40) does not refuse a year above it. *)
      CheckTrue(ContestIdentity(Contest).ZoneMode = ITUZoneMode, 'EUHFC runs ITU zone mode');
      CTY.ctyZoneMode := ContestIdentity(Contest).ZoneMode;
      CheckTrue(DoingZoneMults, 'EUHFC has a zone (year) multiplier');
      CheckFalse(DoingDXMults or DoingDomesticMults or DoingPrefixMults, 'EUHFC has no other multiplier');
      Settings.Mult.ByBand := ContestIdentity(Contest).MultByBand;
      Settings.Mult.ByMode := ContestIdentity(Contest).MultByMode;
      CheckTrue(Settings.Mult.ByBand, 'EUHFC counts its multiplier by band');
      NumberDifferentMults := 1;
      ActiveBand := Band20;
      ActiveMode := CW;

      (* INITIAL.EX SAYS S51B WAS LICENSED IN 85, nothing is logged: 85 is
         needed everywhere. This is the issue: it read "not needed". *)
      CallsignsList.AddIniitialExchange('S51B', '85');
      CheckTrue(VisibleLog.DetermineIfNewMult('S51B', Band20, CW),
                'EUHFC S51B remembered 85, nothing logged: a new multiplier on 20 m');
      StripFor('S51B', '20', '40', 'EUHFC S51B remembered 85, nothing logged');

      (* NOTHING REMEMBERED: no opinion, as before -- not "needed". *)
      CheckFalse(VisibleLog.DetermineIfNewMult('S53D', Band20, CW),
                 'EUHFC S53D, nothing remembered: no year, so no new multiplier');

      (* S50A LOGGED ON 20 m WITH 85: 85 is worked on 20, still needed on 40,
         for S50A and for S51B alike. *)
      LogYear('S50A', '599 85', 85);
      CheckFalse(VisibleLog.DetermineIfNewMult('S51B', Band20, CW),
                 'EUHFC 85 logged on 20: S51B (85) is not a new multiplier on 20 m');
      CheckTrue(VisibleLog.DetermineIfNewMult('S51B', Band40, CW),
                'EUHFC 85 logged on 20: S51B (85) is a new multiplier on 40 m');
      StripFor('S51B', '', '40', 'EUHFC 85 logged on 20, S51B remembered 85');
      StripFor('S50A', '', '40', 'EUHFC S50A logged 85 on 20, retyped');

      (* YEAR 00 IS A YEAR, NOT "NONE". *)
      CallsignsList.AddIniitialExchange('S52C', '00');
      CheckTrue(VisibleLog.DetermineIfNewMult('S52C', Band20, CW),
                'EUHFC S52C remembered 00: year 00 is a new multiplier on 20 m');
      LogYear('S54E', '599 00', 0);
      CheckFalse(VisibleLog.DetermineIfNewMult('S52C', Band20, CW),
                 'EUHFC 00 logged on 20: S52C (00) is not a new multiplier on 20 m');
      StripFor('S52C', '', '40', 'EUHFC 00 logged on 20, S52C remembered 00');

      (* A REMEMBERED TEXT THAT IS NOT A YEAR is no opinion. *)
      CallsignsList.AddIniitialExchange('S55F', 'TOM');
      CheckFalse(VisibleLog.DetermineIfNewMult('S55F', Band20, CW),
                 'EUHFC S55F remembered TOM: no year, so no new multiplier');
   finally
      RestoreNeedsSession;
      CTY.ctyZoneMode := savedZoneMode;
      CallWindowString := savedCallWindow;
      end;
end;

(* ISSUE 12 FOLLOW-UP (NY4I): THE "MULT NEEDS FOR" STRIP OF A TYPED CALL USES THE
  SECTION A CLUSTER SPOT FOR THAT CALL CARRIES, as the band map does, when the
  program remembers none. Gated on CLUSTER SPOT COMMENT MULTIPLIER like the band
  map; what the log or the call history remembers always wins; of several spots
  the one on the active band, then the newest. No per-contest code: Sweepstakes
  (a section), a Michigan QSO party (a county) and NAQP (a state) are all
  asked the same way. *)
function SpotLineFor(const aKHz: string; const aCall: string; const aSection: string): string;
begin
   (* The corpus layout: the frequency ends on column 24, the comment's last
      three columns hold the section, right-aligned, then the time. *)
   Result := 'DX de AC0C-1-#:' + StringOfChar(' ', 9 - Length(aKHz)) + aKHz + '  ' +
             aCall + StringOfChar(' ', 12 - Length(aCall)) +
             'CW 21 dB 14 WPM CQ ' + StringOfChar(' ', 11 - Length(aSection)) + aSection + ' 0127Z';
end;

(* Each band gets its own frequency, so two spots for one call are two spots. *)
procedure PutSpot(const aCall: string; const aSection: string; aBand: BandType;
                  aArrivedAt: TDateTime);
var
   spot: TSpotRecord;
   khz: string;
begin
   case aBand of
      Band20: khz := '14037.0';
      Band15: khz := '21037.0';
   else
      khz := '7037.0';
   end;
   spot := Default(TSpotRecord);
   ParseDXSpotLine(SpotLineFor(khz, aCall, aSection), spot);
   spot.FBand := aBand;
   spot.FMode := CW;
   spot.FSysTime := aArrivedAt;
   SpotsList.AddSpot(spot, False);
end;

procedure TStatusAndNoticeTests.Test_TheNeedsStripTakesASpotsSection;
var
   header: string;
   savedSetting: boolean;

   function StripFor(const aCall: string): string;
   begin
      TR4WMainForm.pnlMultNeedsHeader.Caption := 'Mult needs for STALE :';
      ShowNeedsForCall(CallString(aCall));
      Result := string(TR4WMainForm.pnlMultNeedsHeader.Caption);
   end;

begin
   BeginTest('Test_TheNeedsStripTakesASpotsSection');
   EnsureMainForm;
   BindMainGrids;
   CheckTrue(ctyLoadInCountryFile(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' +
                                  PathDelim + 'target' + PathDelim + 'cty.dat', False, False, True),
             'cty.dat loads');
   savedSetting := Settings.Cluster.SpotCommentMultiplier;
   SaveNeedsSession;
   SpotsList.Clear;
   try
      OpenNeedsSession(ContestHandleOf(ARRLSSSSB), 'arrlsect.dom', DomesticCountriesARRLSections);
      Settings.Mult.ByBand := False;
      Settings.Mult.ByMode := False;
      NumberDifferentMults := 1;
      ActiveBand := Band40;
      ActiveMode := CW;

      (* NO SPOT: as before -- the call's own status. *)
      Settings.Cluster.SpotCommentMultiplier := True;
      header := StripFor('K1DW');
      CheckTrue(Pos('K1DW', header) > 0, 'no spot: the header names the call: ' + header);
      CheckTrue(Pos('NTX', header) = 0, 'no spot: no section: ' + header);

      (* A SPOT WITH A SECTION, NOTHING REMEMBERED: the strip names it, as the
         band map's M does. *)
      PutSpot('K1DW', 'NTX', Band40, Now);
      header := StripFor('K1DW');
      CheckEquals(HeaderNaming(SpotSectionHint('K1DW', 'CQ NTX')), header,
                  'a spot with NTX: the strip is the section''s header');
      CheckTrue(Pos('NTX', header) > 0, 'the header names NTX: ' + header);

      (* THE SETTING OFF REMOVES IT. *)
      Settings.Cluster.SpotCommentMultiplier := False;
      header := StripFor('K1DW');
      CheckTrue(Pos('NTX', header) = 0, 'setting off: no section: ' + header);
      CheckTrue(Pos('K1DW', header) > 0, 'setting off: the call: ' + header);
      Settings.Cluster.SpotCommentMultiplier := True;

      (* WHAT THE PROGRAM REMEMBERS WINS over the spot. *)
      CallsignsList.AddIniitialExchange('K1DW', '18 WY');
      header := StripFor('K1DW');
      CheckTrue(Pos('WY', header) > 0, 'remembered WY wins: ' + header);
      CheckTrue(Pos('NTX', header) = 0, 'and the spot''s NTX is not shown: ' + header);

      (* A REMEMBERED TEXT WITH NO SECTION IN IT falls through to the spot. *)
      CallsignsList.AddIniitialExchange('K1DW', '18');
      header := StripFor('K1DW');
      CheckTrue(Pos('NTX', header) > 0, 'a lone check: the spot answers: ' + header);

      (* SEVERAL SPOTS: the active band first, then the newest. *)
      SpotsList.Clear;
      CallsignsList.AddIniitialExchange('K1DW', '');
      PutSpot('K1DW', 'NLI', Band20, Now);
      PutSpot('K1DW', 'NTX', Band40, Now - 0.01);
      ActiveBand := Band40;
      header := StripFor('K1DW');
      CheckTrue(Pos('NTX', header) > 0, 'on 40 m the 40 m spot is preferred: ' + header);
      ActiveBand := Band20;
      header := StripFor('K1DW');
      CheckTrue(Pos('NLI', header) > 0, 'on 20 m the 20 m spot is preferred: ' + header);
      ActiveBand := Band15;
      header := StripFor('K1DW');
      CheckTrue(Pos('NLI', header) > 0, 'on 15 m neither is: the newest wins: ' + header);

      (* A SECOND CONTEST, NOT SWEEPSTAKES: a Michigan QSO party county. *)
      SpotsList.Clear;
      OpenNeedsSession(ContestHandleOf(MICHQSOPARTY), 'michigan_cty.dom', DomesticCountriesKVEKH6KL);
      ActiveBand := Band40;
      CheckTrue(Pos('PRESQ', StripFor('W8ABC')) = 0, 'Michigan, no spot: no county');
      PutSpot('W8ABC', 'PRES', Band40, Now);
      header := StripFor('W8ABC');
      CheckTrue(Pos('PRESQ', header) > 0, 'Michigan: the spot''s county heads the strip: ' + header);

      (* A THIRD, A STATE: NAQP. *)
      SpotsList.Clear;
      OpenNeedsSession(ContestHandleOf(NAQSOCW), 'naqp.dom', DomesticCountriesKVEKH6KL);
      PutSpot('N6ABC', 'CA', Band40, Now);
      header := StripFor('N6ABC');
      CheckTrue(Pos(' CA', header) > 0, 'NAQP: the spot''s state heads the strip: ' + header);
   finally
      SpotsList.Clear;
      Settings.Cluster.SpotCommentMultiplier := savedSetting;
      RestoreNeedsSession;
      end;
end;

(* A STATION ALREADY KNOWN, WORKED AGAIN -- issue 518, NY4I: the exchange is
  'A WCF 92' with the cursor right before the A, so typing 28 gives
  '28A WCF 92'. The whole path: a QSO parsed by the engine, the text the log
  remembers, the prefill, the caret the program places, a serial inserted at
  that caret, and the engine's parse of the result. *)
procedure TStatusAndNoticeTests.Test_TheSweepstakesPrefillTakesTheSerialInFront;
const
   RUNNINGS: array[0..1] of ContestType = (ARRLSSCW, ARRLSSSSB);
   SERIALS: array[0..3] of string = ('7', '28', '92', '123');
var
   savedEdit: TEdit;
   savedCursor: InitialExchangeCursorPosType;
   savedCall: CallString;
   savedPrefilledOverwrite: boolean;
   savedLeaveCursor: boolean;
   savedUpdate: boolean;
   stated: TSessionDefaults;
   r, s: integer;
   update: boolean;
   first: ContestExchange;
   bare: ContestExchange;

   function Parse(const aExch: string; out aRX: ContestExchange): boolean;
   begin
      aRX := Default(ContestExchange);
      ExchangeErrorMessage := '';
      Result := ParametersOkay('K1ABC', Str160(aExch), Band20, CW, 14025000, aRX);
   end;

   (* The exchange box as the program leaves it, then aTyped at its caret. *)
   function PrefilledThenTyped(const aTyped: string): string;
   var
      at: integer;
   begin
      CallWindowString := 'K1ABC';
      SetEntryText(TR4WExchangeEdit, '');
      tSetExchWindInitExchangeEntry;
      CheckAndSetInitialExchangeCursorPos;
      CheckEquals(0, EntrySelLength(TR4WExchangeEdit), 'nothing is selected, so typing replaces nothing');
      Result := EntryText(TR4WExchangeEdit);
      at := EntrySelStart(TR4WExchangeEdit);
      Insert(aTyped, Result, at + 1);
   end;

   procedure CheckParsed(const aExch: string; aSerial: integer; const aWho: string);
   var
      rx: ContestExchange;
      accepted: boolean;
   begin
      accepted := Parse(aExch, rx);
      CheckTrue(accepted, aWho + ' "' + aExch + '" is taken: ' + string(ExchangeErrorMessage));
      CheckEquals(aSerial, Integer(rx.NumberReceived), aWho + ' "' + aExch + '": the serial');
      CheckEquals('A', string(rx.Precedence), aWho + ' "' + aExch + '": the precedence');
      CheckEquals(7, Integer(rx.Check), aWho + ' "' + aExch + '": the check');
      CheckEquals('WCF', string(rx.QTHString), aWho + ' "' + aExch + '": the section');
   end;

begin
   BeginTest('Test_TheSweepstakesPrefillTakesTheSerialInFront');
   EnsureMainForm;
   BindMainGrids;
   CheckTrue(ctyLoadInCountryFile(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' +
                                  PathDelim + 'target' + PathDelim + 'cty.dat', False, False, True),
             'cty.dat loads');
   savedEdit := TR4WExchangeEdit;
   savedCursor := InitialExchangeCursorPos;
   savedCall := CallWindowString;
   savedPrefilledOverwrite := Settings.Contest.InitialExchangeOverwrite;
   savedLeaveCursor := Settings.CallWindow.LeaveCursor;
   savedUpdate := Settings.CallWindow.CallsignUpdateEnable;
   SaveNeedsSession;
   TR4WMainForm.HandleNeeded;
   TR4WExchangeEdit := TEdit.Create(nil);
   try
      TR4WExchangeEdit.Parent := TR4WMainForm;
      TR4WExchangeEdit.HandleNeeded;
      Settings.Contest.InitialExchangeOverwrite := False;
      Settings.CallWindow.LeaveCursor := False;
      for r := Low(RUNNINGS) to High(RUNNINGS) do
         begin
         OpenNeedsSession(ContestHandleOf(RUNNINGS[r]), 'arrlsect.dom', DomesticCountriesARRLSections);
         ActiveBand := Band20;
         ActiveMode := CW;

         (* THE CARET IS THE CONTEST'S STATEMENT, as FCONTEST applies it. *)
         stated := TSessionDefaults.Create;
         try
            ContestIdentity(Contest).DescribeSession(
               MatrixStation('K0AAA', 'K', NorthAmerica, 'KS', 'KS', 'EM17', False, 'SS'), stated);
            CheckTrue(stated.InitialExchangeCursorAtStart, 'the contest puts the cursor at the start');
         finally
            stated.Free;
            end;
         InitialExchangeCursorPos := AtStart;

         for update := False to True do
            begin
            Settings.CallWindow.CallsignUpdateEnable := update;

            (* LOGGED ONCE, with a check of 07. *)
            CheckTrue(Parse('1A WCF 07', first), 'the first QSO is taken: ' + string(ExchangeErrorMessage));
            CallsignsList.AddIniitialExchange('K1ABC', GetInitialExchangeStringFromContestExchange(first));
            CheckEquals('A WCF 07', CallsignsList.GetIniitialExchange('K1ABC'), 'what the log remembers');
            CheckEquals('28A WCF 07', TrimRight(PrefilledThenTyped('28')), 'NY4I''s 28');
            for s := Low(SERIALS) to High(SERIALS) do
               begin
               CheckParsed(PrefilledThenTyped(SERIALS[s]), StrToIntDef(SERIALS[s], 0), 'known precedence');
               end;

            (* NO PRECEDENCE KNOWN: the section and the check, the serial and
               its precedence typed in front as a word of their own. *)
            bare := first;
            bare.Precedence := #0;
            CallsignsList.AddIniitialExchange('K1ABC', GetInitialExchangeStringFromContestExchange(bare));
            CheckEquals('WCF 07', CallsignsList.GetIniitialExchange('K1ABC'), 'remembered with no precedence');
            for s := Low(SERIALS) to High(SERIALS) do
               begin
               CheckParsed(PrefilledThenTyped(SERIALS[s] + 'A'), StrToIntDef(SERIALS[s], 0), 'no precedence known');
               end;

            (* AN OLD ENTRY (INITIAL.EX), check first, still parses. *)
            CallsignsList.AddIniitialExchange('K1ABC', '7 WCF');
            CheckParsed(PrefilledThenTyped('28A'), 28, 'the old order');
            end;

         (* A RECORD THAT HOLDS NONE OF THE THREE is remembered as nothing. *)
         bare := Default(ContestExchange);
         CheckEquals('', GetInitialExchangeStringFromContestExchange(bare), 'nothing to remember');
         end;
   finally
      TR4WExchangeEdit.Free;
      TR4WExchangeEdit := savedEdit;
      InitialExchangeCursorPos := savedCursor;
      CallWindowString := savedCall;
      Settings.Contest.InitialExchangeOverwrite := savedPrefilledOverwrite;
      Settings.CallWindow.LeaveCursor := savedLeaveCursor;
      Settings.CallWindow.CallsignUpdateEnable := savedUpdate;
      ExchangeErrorMessage := '';
      ExchangeErrorToken := '';
      RestoreNeedsSession;
      end;
end;

(* A CALL HISTORY FILE THROUGH THE REAL SESSION (NY4I, 2026-11-07): the real
  loader reads the fixture into the session's store, and a TYPED call then
  gets the file's text through the existing prefill (InitialExchangeEntry)
  and the needs strip (ShowNeedsForCall) -- N6TV, a row of NY4I's SSCW.txt,
  gives 'SCV 72'. The strip prefers a spot comment's section to the file's
  (N4AF: file NC, spot WY), and what the log remembers to both. *)
procedure TStatusAndNoticeTests.Test_ACallHistoryEntryPrefillsAndYieldsToASpot;
var
   header: string;
   savedSetting: boolean;
   savedUse: boolean;
   savedName: string;
   savedOverwrite: boolean;

   function StripFor(const aCall: string): string;
   begin
      TR4WMainForm.pnlMultNeedsHeader.Caption := 'Mult needs for STALE :';
      ShowNeedsForCall(CallString(aCall));
      Result := string(TR4WMainForm.pnlMultNeedsHeader.Caption);
   end;

begin
   BeginTest('Test_ACallHistoryEntryPrefillsAndYieldsToASpot');
   EnsureMainForm;
   BindMainGrids;
   CheckTrue(ctyLoadInCountryFile(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' +
                                  PathDelim + 'target' + PathDelim + 'cty.dat', False, False, True),
             'cty.dat loads');
   savedSetting := Settings.Cluster.SpotCommentMultiplier;
   savedUse := Settings.Contest.UseCallHistoryFile;
   savedName := Settings.Contest.CallHistoryFilename;
   savedOverwrite := Settings.Contest.InitialExchangeOverwrite;
   SaveNeedsSession;
   SpotsList.Clear;
   try
      OpenNeedsSession(ContestHandleOf(ARRLSSCW), 'arrlsect.dom', DomesticCountriesARRLSections);
      Settings.Mult.ByBand := False;
      Settings.Mult.ByMode := False;
      Settings.Contest.InitialExchangeOverwrite := False;
      NumberDifferentMults := 1;
      ActiveBand := Band40;
      ActiveMode := CW;

      Settings.Contest.UseCallHistoryFile := True;
      Settings.Contest.CallHistoryFilename := ExtractFilePath(ParamStr(0)) + 'fixtures' +
                                              PathDelim + 'callhistory_ss_sample.txt';
      CheckTrue(LoadCallHistoryFile > 0, 'the loader read the fixture');

      (* THE PREFILL: the text as typed into the exchange window. *)
      CheckEquals('SCV 72', Trim(InitialExchangeEntry('N6TV')), 'N6TV prefills section and check');
      CheckEquals('WCF 80', Trim(InitialExchangeEntry('NY4I')), 'NY4I');
      CheckEquals('VA 08', Trim(InitialExchangeEntry('AA1RB')), 'a one-digit check, two digits');
      CheckEquals('U MO 60', Trim(InitialExchangeEntry('AA0A')), 'a row with a precedence');

      (* THE STRIP, no spot: the file's section. *)
      Settings.Cluster.SpotCommentMultiplier := True;
      header := StripFor('N6TV');
      CheckTrue(Pos('SCV', header) > 0, 'the strip names the file''s section: ' + header);
      CheckTrue(Pos('72', header) = 0, 'and holds no check: ' + header);

      (* A SPOT COMMENT OUTRANKS THE FILE. *)
      CheckTrue(Pos('NC', StripFor('N4AF')) > 0, 'N4AF, no spot: the file''s NC');
      PutSpot('N4AF', 'WY', Band40, Now);
      header := StripFor('N4AF');
      CheckTrue(Pos('WY', header) > 0, 'the spot''s WY beats the file: ' + header);
      CheckTrue(Pos(' NC', header) = 0, 'and the file''s NC is not shown: ' + header);
      CheckEquals('NC 58', Trim(InitialExchangeEntry('N4AF')),
                  'the PREFILL still offers the file''s text (no spot section in the prefill)');

      (* THE SETTING OFF: the file answers again. *)
      Settings.Cluster.SpotCommentMultiplier := False;
      CheckTrue(Pos('NC', StripFor('N4AF')) > 0, 'setting off: the file''s NC');
      Settings.Cluster.SpotCommentMultiplier := True;

      (* WHAT THE LOG REMEMBERS OUTRANKS THE SPOT. *)
      CallsignsList.AddIniitialExchange('N4AF', '58 NC');
      header := StripFor('N4AF');
      CheckTrue(Pos('NC', header) > 0, 'the log''s NC beats the spot: ' + header);
      CheckTrue(Pos('WY', header) = 0, 'and the spot''s WY is not shown: ' + header);
   finally
      SpotsList.Clear;
      Settings.Cluster.SpotCommentMultiplier := savedSetting;
      Settings.Contest.UseCallHistoryFile := savedUse;
      Settings.Contest.CallHistoryFilename := savedName;
      Settings.Contest.InitialExchangeOverwrite := savedOverwrite;
      RestoreNeedsSession;
      end;
end;

(* ISSUE 12, NY4I BENCH 2026-11-07: TYPING A CALL AND PRESSING THE FIRST ENTER
  (ShowStationInformation -> ShowNeedsForCall) MUST NOT CHANGE ANY SPOT'S M.
  The spot's state changes when a QSO is logged, nothing else. Asked at limit
  1 and 2, the section never worked, worked once, and worked to the limit. *)
procedure TStatusAndNoticeTests.Test_TypingACallNeverChangesASpotsM;
var
   savedSetting: boolean;
   savedLimit: integer;
   savedLatch: string;
   savedFreq: LONGINT;
   savedBmBand: BandType;
   savedBmMode: ModeType;
   limit: integer;
   worked: integer;
   before: TSpotRecord;
   after: TSpotRecord;
   rx: ContestExchange;
   i: integer;
begin
   BeginTest('Test_TypingACallNeverChangesASpotsM');
   EnsureMainForm;
   BindMainGrids;
   CheckTrue(ctyLoadInCountryFile(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' +
                                  PathDelim + 'target' + PathDelim + 'cty.dat', False, False, True),
             'cty.dat loads');
   savedSetting := Settings.Cluster.SpotCommentMultiplier;
   savedLimit := Settings.BandMap.WorkedMultLimit;
   savedLatch := StationInformationCall;
   savedFreq := Radio1.FilteredStatus.Freq;
   savedBmBand := BandmapBand;
   savedBmMode := BandmapMode;
   SaveNeedsSession;
   SpotsList.Clear;
   try
      for limit := 1 to 2 do
         begin
         for worked := 0 to 2 do
            begin
            OpenNeedsSession(ContestHandleOf(ARRLSSCW), 'arrlsect.dom', DomesticCountriesARRLSections);
            SpotsList.Clear;
            Settings.Mult.ByBand := False;
            Settings.Mult.ByMode := False;
            NumberDifferentMults := 1;
            ActiveBand := Band20;
            ActiveMode := CW;
            Settings.Cluster.SpotCommentMultiplier := True;
            Settings.BandMap.WorkedMultLimit := limit;
            for i := 1 to worked do
               begin
               rx := Default(ContestExchange);
               rx.ceRecordKind := rkQSO;
               rx.Callsign := CallString('W7WYS' + Chr(Ord('A') + i));
               rx.Band := Band40;
               rx.Mode := CW;
               rx.Zone := DUMMYZONE;
               rx.QTHString := 'WWA';
               FoundDomesticQTH(rx);
               Sheet.SetMultFlags(rx);
               Sheet.AddQSOToSheets(@rx, False);
               end;
            PutSpot('K7GT', 'WWA', Band20, Now);
            SpotsList.UpdateSpotsMultiplierStatus;
            before := SpotsList.Get(0);
            (* THE PREMISE: the state the band map shows before any typing. *)
            CheckTrue(before.FMult = (worked = 0),
                      Format('limit %d, worked %d: red M before', [limit, worked]));
            CheckTrue(before.FWorkedMult = ((worked >= 1) and (worked < limit)),
                      Format('limit %d, worked %d: orange M before', [limit, worked]));

            (* THE FIRST ENTER, as the log shows it: the call is shown. *)
            StationInformationCall := '';
            ShowStationInformation('K7GT');
            SpotsList.UpdateSpotsMultiplierStatus;
            after := SpotsList.Get(0);
            CheckTrue(before.FMult = after.FMult,
                      Format('limit %d, worked %d: FMult after the first Enter', [limit, worked]));
            CheckTrue(before.FWorkedMult = after.FWorkedMult,
                      Format('limit %d, worked %d: FWorkedMult after the first Enter', [limit, worked]));

            (* AND WHAT THE FIRST ENTER ALSO DOES IN SEARCH-AND-POUNCE
               (ReturnInSAPOpMode): a spot for the call at the radio's
               frequency. The radio is ON the cluster spot's frequency (the
               operator clicked it), so it replaced the cluster spot with one
               that carried no comment -- and the section went with it. *)
            tr4w_WindowsArray[tw_BANDMAPWINDOW_INDEX].WndForm := TR4WMainForm;
            Radio1.FilteredStatus.Freq := before.FFrequency;
            BandmapBand := Band20;
            BandmapMode := CW;
            try
               tCreateAndAddNewSpot('K7GT', False, @Radio1);
            finally
               tr4w_WindowsArray[tw_BANDMAPWINDOW_INDEX].WndForm := nil;
            end;
            SpotsList.UpdateSpotsMultiplierStatus;
            CheckEquals(1, SpotsList.Count,
                        Format('limit %d, worked %d: still one spot', [limit, worked]));
            after := SpotsList.Get(0);
            CheckTrue(before.FMult = after.FMult,
                      Format('limit %d, worked %d: FMult after the call''s own spot', [limit, worked]));
            CheckTrue(before.FWorkedMult = after.FWorkedMult,
                      Format('limit %d, worked %d: FWorkedMult after the call''s own spot', [limit, worked]));
            end;
         end;
   finally
      SpotsList.Clear;
      Settings.Cluster.SpotCommentMultiplier := savedSetting;
      Settings.BandMap.WorkedMultLimit := savedLimit;
      StationInformationCall := savedLatch;
      Radio1.FilteredStatus.Freq := savedFreq;
      BandmapBand := savedBmBand;
      BandmapMode := savedBmMode;
      RestoreNeedsSession;
      end;
end;

(* ISSUE #97 ON THE STREAMED MAIN WINDOW: the PTT indicator and radio 1's status
  panel for a key-up on a radio in TX test mode, driven exactly as the program
  drives them -- the settled status, then the review the polling thread asks
  for (ReviewTXInhibit is the mtTXInhibitAlert job), then the state bridge
  painting from RadioState.

  - key-up while inhibited: the indicator reads INH on the alert colour, and
    the status panel says TX INHIBITED: <reason>;
  - re-reading the same key-up does not log again -- one Warn per key-up;
  - unkey: the indicator and the status panel go back;
  - a second key-up logs a second line;
  - not inhibited: the ordinary ON on the ordinary colour, nothing logged;
  - and the sentence fits radio 1's status panel at the narrow strip width. *)
function CountTXInhibitWarnings(aCapture: TCaptureAppender): integer;
var
   i: integer;
begin
   Result := 0;
   for i := 0 to aCapture.Lines.Count - 1 do
      begin
      if Pos('[TX inhibit]', aCapture.Lines[i]) > 0 then
         begin
         Inc(Result);
         end;
      end;
end;

procedure TStatusAndNoticeTests.Test_AnInhibitedKeyUpTurnsThePTTIndicator;
const
   REASON = 'TX test mode';
   NARROW_STRIP = 782;      (* Test_NoStatusOverrunsItsPanel's narrow width *)
   PANEL_PADDING = 8;
var
   pnl: TPanel;
   capture: TCaptureAppender;
   keep: ILogAppender;
   savedLevel: TLogLevel;
   savedStatus1: RadioStatusRecord;
   savedStatus2: RadioStatusRecord;
   savedDisc1: boolean;
   savedDisc2: boolean;
   savedPTT1: PTTStatusType;
   sentence: string;
   probe: TBitmap;
   i: integer;

   procedure KeyUp(const aInhibited: boolean);
   begin
      if aInhibited then
         begin
         SetSettledTXState(@Radio1, True, True, REASON);
         end
      else
         begin
         SetSettledTXState(@Radio1, True, False, '');
         end;
      (* What ProcessFilteredStatus and PTTStatusChanged do with TXOn. *)
      Radio1.tPTTStatus := PTT_ON;
      ReviewTXInhibit;
      RefreshMainWindowElementColors;
   end;

   procedure Unkey;
   begin
      SetSettledTXState(@Radio1, False, True, REASON);
      Radio1.tPTTStatus := PTT_OFF;
      ReviewTXInhibit;
      RefreshMainWindowElementColors;
   end;

begin
   BeginTest('Test_AnInhibitedKeyUpTurnsThePTTIndicator');
   EnsureMainForm;
   InstallStateBridge;
   Drain;

   pnl := MainElement(mwePTTStatus);
   CheckTrue(pnl = TR4WMainForm.pnlPTTStatus, 'mwePTTStatus is the designed pnlPTTStatus');
   pnl.HandleNeeded;
   CheckTrue(ActiveRadioPtr = @Radio1, 'precondition: radio 1 is active');

   sentence := Format(STXInhibitedStatus, [REASON]);
   savedStatus1 := ReadRadioStatus(@Radio1);
   savedDisc1 := Radio1.RadioDisconnected;
   savedStatus2 := ReadRadioStatus(@Radio2);
   savedDisc2 := Radio2.RadioDisconnected;
   savedPTT1 := Radio1.tPTTStatus;

   capture := TCaptureAppender.Create('tx-inhibit');
   keep := capture;
   savedLevel := logger.Level;
   logger.Level := Log4D.Warn;
   logger.AddAppender(keep);
   try
      Radio1.RadioDisconnected := False;
      ResetTXInhibitAlerts;

      (* TRIGGER 2: the radio reports TX -- a footswitch TR4W never saw. *)
      KeyUp(True);
      CheckEquals(STXInhibitedIndicator, pnl.Caption,
                  'the PTT indicator says the key-up is inhibited');
      CheckTrue(PTTIndicatorBack = trRed, 'on radio 1''s color');
      CheckEquals(tr4wColorsArray[trRed], pnl.Color, 'and the panel is painted so');
      CheckTrue(DrainUntilStatus(stoRadio1, sentence, 2000),
                'radio 1''s status panel says "' + sentence + '", got "' +
                StatusText(stoRadio1) + '"');
      CheckEquals(1, CountTXInhibitWarnings(capture), 'one Warn line for the key-up');

      for i := 1 to 5 do
         begin
         ReviewTXInhibit;      (* the same key-up, re-read *)
         end;
      CheckEquals(1, CountTXInhibitWarnings(capture),
                  'one line per KEY-UP, not per status update');

      Unkey;
      CheckEquals(STXInhibitedIndicator, pnl.Caption,
                  'unkeyed but still in TX test: the indicator stays INH');
      (* This element's own background is the neutral one, and on macOS the
        panel stores the window colour for it (TElementPanel.SetColor). *)
      {$IFDEF DARWIN}
      CheckEquals(clForm, pnl.Color, 'and is back on its own background');
      {$ELSE}
      CheckEquals(tr4wColorsArray[TWindows[mwePTTStatus].mweBackG], pnl.Color,
                  'and is back on its own background');
      {$ENDIF}
      CheckTrue(DrainUntilStatus(stoRadio1, '', 2000),
                'and the status panel is cleared, got "' + StatusText(stoRadio1) + '"');

      KeyUp(True);
      CheckEquals(2, CountTXInhibitWarnings(capture), 'the next key-up logs again');
      Unkey;

      (* TX TEST OFF while receiving: OFF again. *)
      SetSettledTXState(@Radio1, False, False, '');
      ReviewTXInhibit;
      CheckEquals(SDigitalTxCaption, pnl.Caption, 'not inhibited, idle: TX');

      (* NOT INHIBITED: an ordinary key-up looks as it always has. *)
      KeyUp(False);
      CheckEquals(SDigitalTxCaption, pnl.Caption, 'not inhibited, keyed: TX');
      CheckTrue(PTTIndicatorFore = trWhite, 'in white');
      CheckTrue(PTTIndicatorBack = trRed, 'on radio 1''s ordinary TX colour');
      CheckEquals('', StatusText(stoRadio1), 'nothing on the status panel');
      CheckEquals(2, CountTXInhibitWarnings(capture), 'and nothing logged');
      Unkey;

      (* THE INACTIVE RADIO IS KEYED (issue 549): yellow, inhibited or not. *)
      Radio2.RadioDisconnected := False;
      SetSettledTXState(@Radio2, True, True, REASON);
      ReviewTXInhibit;
      CheckEquals(STXInhibitedIndicator, pnl.Caption, 'radio 2 keyed in TX test: INH');
      CheckTrue(PTTIndicatorBack = trYellow, 'on radio 2''s color');
      SetSettledTXState(@Radio2, True, False, '');
      ReviewTXInhibit;
      CheckEquals(SDigitalTxCaption, pnl.Caption, 'radio 2 transmits: TX');
      CheckTrue(PTTIndicatorBack = trYellow, 'on yellow');
      CheckEquals(tr4wColorsArray[trYellow], pnl.Color, 'and the panel is painted so');
      SetSettledTXState(@Radio2, False, False, '');
      ReviewTXInhibit;
      CheckTrue(PTTIndicatorBack = TWindows[mwePTTStatus].mweBackG, 'and unkeyed');

      (* THE SENTENCE FITS radio 1's panel at the narrow strip width. *)
      probe := TBitmap.Create;
      try
         probe.Canvas.Font.Assign(TR4WMainForm.sbStatus.Font);
         TR4WMainForm.sbStatus.Width := NARROW_STRIP;
         LayOutStatusPanels;
         CheckTrue(probe.Canvas.TextWidth(sentence) <=
                   TR4WMainForm.sbStatus.Panels[Ord(stoRadio1)].Width - PANEL_PADDING,
                   '"' + sentence + '" fits radio 1''s status panel');
      finally
         probe.Free;
      end;
   finally
      logger.RemoveAppender(keep);
      logger.Level := savedLevel;
      keep := nil;
      SetSettledTXState(@Radio1, savedStatus1.TXOn, savedStatus1.TXInhibited,
                        string(savedStatus1.TXInhibitReason));
      Radio1.RadioDisconnected := savedDisc1;
      SetSettledTXState(@Radio2, savedStatus2.TXOn, savedStatus2.TXInhibited,
                        string(savedStatus2.TXInhibitReason));
      Radio2.RadioDisconnected := savedDisc2;
      Radio1.tPTTStatus := savedPTT1;
      ResetTXInhibitAlerts;
      Drain;
   end;
end;

(* ISSUE 549: a tooltip on every box that shows a bare word or number. *)
procedure TStatusAndNoticeTests.Test_TheBoxesSayWhatTheyAre;
const
   BOXES: array[0..19] of TMainWindowElement =
      (mwePTTStatus, mweWinKey, mweOpMode, mweInsert, mweCurrentOperator,
       mweComputerID, mweCodeSpeed, mweQSONumber, mweLocator, mweCQQSOCounter,
       mweSPQSOCounter, mweRate, mweOnAirTimeCounter, mweLastQSOTime,
       mweLocalTime, mweQSOsWithThisStation, mweMasterStatus, mweNewMultStatus,
       mweQSOB4Status, mweWSJTX);
var
   i: integer;
   box: TPanel;
   savedMode: OpModeType;
begin
   BeginTest('Test_TheBoxesSayWhatTheyAre');
   EnsureMainForm;
   for i := Low(BOXES) to High(BOXES) do
      begin
      box := MainElement(BOXES[i]);
      CheckTrue((box <> nil) and box.ShowHint and (box.Hint <> ''),
                string(TWindows[BOXES[i]].mweName) + ' has a tooltip');
      end;
   CheckEquals('Current Operator - Click to change',
               string(TR4WMainForm.pnlCurrentOperator.Hint), 'and what a click does');
   ShowSentExchange('5NN TOM FL');
   CheckEquals('The exchange you send to the other station',
               string(TR4WMainForm.pnlSentExchange.Hint), 'not the exchange over again');
   ShowSentExchange('');

   savedMode := OpMode;
   try
      SetOpMode(SearchAndPounceOpMode);
      CheckEquals('Search & pounce mode', string(TR4WMainForm.pnlOpMode.Hint),
                  'one &, as a tooltip shows it');
      SetOpMode(CQOpMode);
      CheckEquals('CQ Mode', string(TR4WMainForm.pnlOpMode.Hint), 'CQ');
   finally
      SetOpMode(savedMode);
   end;
end;

(* ISSUE 549: each radio's own window says that it transmits, active or not. *)
procedure TStatusAndNoticeTests.Test_EachRadioWindowShowsItsOwnTransmit;
var
   forms: array[1..2] of TfrmRadioPanel;
   saved: array[1..2] of RadioStatusRecord;
   savedDown: array[1..2] of boolean;
   i: integer;

   function RadioOf(const aSlot: integer): RadioPtr;
   begin
      Result := @Radio1;
      if aSlot = 2 then
         begin
         Result := @Radio2;
         end;
   end;

   (* The words, and a star where the box has a color of its own. *)
   function Box(const aForm: TfrmRadioPanel): string;
   begin
      Result := string(aForm.pnlTransmit.Caption);
      if not aForm.pnlTransmit.ParentColor then
         begin
         Result := Result + '*';
         end;
   end;

   function Boxes: string;
   begin
      forms[1].SyncTransmit;
      forms[2].SyncTransmit;
      Result := Box(forms[1]) + '|' + Box(forms[2]);
   end;

begin
   BeginTest('Test_EachRadioWindowShowsItsOwnTransmit');
   ResetTXInhibitAlerts;
   for i := 1 to 2 do
      begin
      saved[i] := ReadRadioStatus(RadioOf(i));
      savedDown[i] := RadioOf(i)^.RadioDisconnected;
      RadioOf(i)^.RadioDisconnected := False;
      SetSettledTXState(RadioOf(i), False, False, '');
      forms[i] := TfrmRadioPanel.Create(nil);
      forms[i].Slot := i;
      end;
   try
      CheckEquals('TX|TX', Boxes, 'both receive');
      CheckEquals(SHintRadioTransmit, string(forms[2].pnlTransmit.Hint), 'its tooltip');
      CheckTrue(forms[2].pnlTransmit.ShowHint, 'and it is shown');

      SetSettledTXState(@Radio2, True, False, '');
      CheckEquals('TX|TX*', Boxes, 'radio 2 transmits: its window alone says so');
      CheckEquals(clWhite, forms[2].pnlTransmit.Font.Color, 'white on red');

      SetSettledTXState(@Radio2, False, True, 'TX test mode');
      CheckEquals('TX|INH', Boxes, 'inhibited, not keyed');

      SetSettledTXState(@Radio2, True, True, 'TX test mode');
      CheckEquals('TX|INH*', Boxes, 'keyed while inhibited');

      Radio2.RadioDisconnected := True;
      CheckEquals('TX|TX', Boxes, 'a link that is down is not believed');
      Radio2.RadioDisconnected := False;
      SetSettledTXState(@Radio2, False, False, '');

      Radio1.PTTHeldLine := cklRTS;
      CheckEquals('TX*|TX', Boxes, 'a PTT line TR4W holds, before any report');
      Radio1.PTTHeldLine := cklNone;
      CheckEquals('TX|TX', Boxes, 'and dropped');
   finally
      Radio1.PTTHeldLine := cklNone;
      for i := 1 to 2 do
         begin
         forms[i].Free;
         RadioOf(i)^.RadioDisconnected := savedDown[i];
         SetSettledTXState(RadioOf(i), saved[i].TXOn, saved[i].TXInhibited,
                           saved[i].TXInhibitReason);
         end;
      ResetTXInhibitAlerts;
   end;
end;

(* A radio's TX is its own, never the active radio's. *)
procedure TStatusAndNoticeTests.Test_APolledTransmitBelongsToItsRadio;
var
   saved: array[1..2] of PTTStatusType;
   savedTX: boolean;
   other: RadioPtr;
begin
   BeginTest('Test_APolledTransmitBelongsToItsRadio');
   other := @Radio2;
   if ActiveRadioPtr = @Radio2 then
      begin
      other := @Radio1;
      end;
   saved[1] := ActiveRadioPtr^.tPTTStatus;
   saved[2] := other^.tPTTStatus;
   savedTX := other^.CurrentStatus.TXOn;
   try
      ActiveRadioPtr^.tPTTStatus := PTT_OFF;
      other^.CurrentStatus.TXOn := True;
      DisplayCurrentStatus(other);
      CheckTrue(other^.tPTTStatus = PTT_ON, 'the radio that reported TX');
      CheckTrue(ActiveRadioPtr^.tPTTStatus = PTT_OFF, 'and not the active one');

      ActiveRadioPtr^.tPTTStatus := PTT_ON;
      other^.CurrentStatus.TXOn := False;
      DisplayCurrentStatus(other);
      CheckTrue(other^.tPTTStatus = PTT_OFF, 'back in receive');
      CheckTrue(ActiveRadioPtr^.tPTTStatus = PTT_ON, 'the active one still transmits');
      ReviewTXInhibit;
      CheckTrue(RadioState.KeyedRadio <> 0, 'and the main window says so');
   finally
      ActiveRadioPtr^.tPTTStatus := saved[1];
      other^.tPTTStatus := saved[2];
      other^.CurrentStatus.TXOn := savedTX;
      ReviewTXInhibit;
   end;
end;

procedure TStatusAndNoticeTests.HandleRadioMessage(sMessage: string);
begin
   (* The probe reports nothing worth asserting. *)
end;

(* ISSUE #108: THE RADIO POLLING THREAD WRITES NO CONTROL.

  A radio with CW SPEED SYNC on reports 27 WPM; the shipped polling thread
  sees it.  The live speed must change and the WPM panel must show it -- and
  the panel must be written on the MAIN thread.  The poller called
  DisplayCodeSpeed itself, which assigns pnlCodeSpeed.Caption from the poller;
  TElementPanel reports that through uCrashLog.ReportOffMainThread, and this
  test fails on the count.  The panel gets a real window first, so the old
  write really went through the widget set (a cross-thread WM_SETTEXT, which
  Drain's ProcessMessages answers). *)
procedure TStatusAndNoticeTests.Test_ARadioSpeedChangeIsDrawnOnTheMainThread;
const
   WANTED = 27;
   BUDGET_MS = 3000;
var
   probe: TSpeedReportingRadio;
   savedActive: RadioPtr;
   savedSpeed: integer;
   savedMode: ModeType;
   savedCWEnabled: boolean;
   reportsBefore: LongInt;
   started: QWord;
   shown: boolean;
   handler: TProcessMsgRef;
begin
   BeginTest('Test_ARadioSpeedChangeIsDrawnOnTheMainThread');
   EnsureMainForm;
   MainElement(mweCodeSpeed).HandleNeeded;

   savedActive := ActiveRadioPtr;
   savedSpeed := CodeSpeed;
   savedMode := ActiveMode;
   savedCWEnabled := CWEnabled;
   try
      ActiveMode := CW;
      CWEnabled := True;
      CodeSpeed := 20;
      SetElementText(mweCodeSpeed, '');

      gSpeedRig.RadioName := 'SPEEDRIG';
      gSpeedRig.tRadioPanelSlot := 0;
      gSpeedRig.CWSpeedSync := True;
      gSpeedRig.PollingStopRequested := False;
      handler := HandleRadioMessage;
      probe := TSpeedReportingRadio.CreateProbe(handler, WANTED);
      gSpeedRig.tFactoryObject := probe;
      ActiveRadioPtr := @gSpeedRig;
      Drain;

      reportsBefore := OffMainThreadReportCount;
      gSpeedRig.StartPollingThread;

      started := GetTickCount64;
      repeat
         Drain;
         Sleep(1);
         shown := (CodeSpeed = WANTED) and
                  (string(MainElement(mweCodeSpeed).Caption) = '27 WPM');
      until shown or (GetTickCount64 - started >= BUDGET_MS);

      (* Stopped before asserting, so nothing the poller does afterwards can
        move the count under the assertion. *)
      gSpeedRig.ShutDownRadioInterface;
      Drain;

      CheckEquals(WANTED, CodeSpeed, 'the live speed follows the radio');
      CheckEquals('27 WPM', string(MainElement(mweCodeSpeed).Caption),
                  'the WPM panel shows the radio''s speed');
      CheckEquals(WANTED, gSpeedRig.SpeedMemory,
                  'and the radio remembers it (DisplayCodeSpeed stores SpeedMemory)');
      CheckEquals(reportsBefore, OffMainThreadReportCount,
                  'the polling thread wrote a control: every write must run on the ' +
                  'main thread, through a uMainThreadWork job (issue #108)');
   finally
      if gSpeedRig.tFactoryObject <> nil then
         begin
         gSpeedRig.ShutDownRadioInterface;
         end;
      ActiveRadioPtr := savedActive;
      CodeSpeed := savedSpeed;
      ActiveMode := savedMode;
      CWEnabled := savedCWEnabled;
      SetElementText(mweCodeSpeed, '');
      Drain;
   end;
end;

(* A CONTACT IS LOGGED WITH LastDisplayedFreq, which a report of 0 used to
  leave at the last frequency read. *)
procedure TStatusAndNoticeTests.Test_ARadioThatCannotSayItsFrequencyLogsNoOldOne;
var
   savedActive: RadioPtr;
   savedMode: ModeType;
   started: QWord;
   handler: TProcessMsgRef;
begin
   BeginTest('Test_ARadioThatCannotSayItsFrequencyLogsNoOldOne');
   EnsureMainForm;
   savedActive := ActiveRadioPtr;
   savedMode := ActiveMode;
   try
      gSpeedRig.RadioName := 'SPEEDRIG';
      gSpeedRig.tRadioPanelSlot := 0;
      gSpeedRig.CWSpeedSync := False;
      gSpeedRig.PollingStopRequested := False;
      gSpeedRig.LastDisplayedFreq := 144200000;
      handler := HandleRadioMessage;
      gSpeedRig.tFactoryObject := TNoFrequencyRadio.CreateProbe(handler, 20);
      ActiveRadioPtr := @gSpeedRig;
      gSpeedRig.StartPollingThread;

      started := GetTickCount64;
      repeat
         Drain;
         Sleep(1);
      until (gSpeedRig.LastDisplayedFreq = 0) or (GetTickCount64 - started >= 3000);
      gSpeedRig.ShutDownRadioInterface;
      Drain;
      CheckEquals(0, gSpeedRig.LastDisplayedFreq, 'nothing old is left to log');
   finally
      if gSpeedRig.tFactoryObject <> nil then
         begin
         gSpeedRig.ShutDownRadioInterface;
         end;
      gSpeedRig.LastDisplayedFreq := 0;
      ActiveRadioPtr := savedActive;
      ActiveMode := savedMode;
      Drain;
   end;
end;

(* The frequency row is drawn when the radio stops saying where it is, too. *)
procedure TStatusAndNoticeTests.Test_AFrequencyThatIsGoneLeavesTheScreen;
var
   savedElement: TMainWindowElement;
begin
   BeginTest('Test_AFrequencyThatIsGoneLeavesTheScreen');
   EnsureMainForm;
   savedElement := gSpeedRig.FreqElement;
   try
      gSpeedRig.tRadioPanelSlot := 0;
      gSpeedRig.FreqElement := mweRadioTwoFreq;
      gSpeedRig.CurrentStatus.Freq := 144187720;
      gSpeedRig.CurrentStatus.VFO[VFOA].Frequency := 144187720;
      DisplayCurrentStatus(@gSpeedRig);
      Drain;
      CheckEquals('144187.72', Trim(string(MainElement(mweRadioTwoFreq).Caption)), 'shown');

      gSpeedRig.CurrentStatus.Freq := 0;
      gSpeedRig.CurrentStatus.VFO[VFOA].Frequency := 0;
      DisplayCurrentStatus(@gSpeedRig);
      Drain;
      CheckEquals('', string(MainElement(mweRadioTwoFreq).Caption), 'and gone');
   finally
      gSpeedRig.FreqElement := savedElement;
      SetElementText(mweRadioTwoFreq, '');
   end;
end;

(* A WHOLE CONTACT WHILE AN IC-9700 IS IN SATELLITE MODE: the shipped poller and
  driver, the band and mode keys, the routine Enter calls, and the log. No
  frequency is stored, and the band and mode are the ones the operator set. *)
procedure TStatusAndNoticeTests.Test_AContactInSatelliteModeIsLoggedAsTheOperatorSetIt;
const
   BUDGET_MS = 5000;
var
   radio: TAnswering9700;
   savedActive: RadioPtr;
   savedBand: BandType;
   savedMode: ModeType;
   savedBands, savedModes, savedVhf: boolean;
   savedRadio: RadioType;
   savedFactory: TFactoryRadioBase;
   savedElement: TMainWindowElement;
   setsBefore: integer;
   bandSet: BandType;
   modeSet: ModeType;
   rx, stored: ContestExchange;
   logOpened: boolean;

   function WaitForFrequency(const aHz: integer): boolean;
   var
      started: QWord;
   begin
      started := GetTickCount64;
      repeat
         Drain;
         Sleep(1);
      until (gSpeedRig.LastDisplayedFreq = aHz) or (GetTickCount64 - started >= BUDGET_MS);
      Result := gSpeedRig.LastDisplayedFreq = aHz;
   end;

   procedure LetItPoll;
   var
      started: QWord;
   begin
      started := GetTickCount64;
      repeat
         Drain;
         Sleep(1);
      until GetTickCount64 - started >= 300;
   end;

begin
   BeginTest('Test_AContactInSatelliteModeIsLoggedAsTheOperatorSetIt');
   EnsureMainForm;
   savedActive := ActiveRadioPtr;
   savedBand := ActiveBand;
   savedMode := ActiveMode;
   savedBands := Settings.Contest.MultipleBands;
   savedModes := Settings.Contest.MultipleModes;
   savedVhf := Settings.Bands.VhfEnabled;
   savedRadio := ActiveRadio;
   savedFactory := Radio1.tFactoryObject;
   savedElement := gSpeedRig.FreqElement;
   SetUpSession(POTA, ['K', 'VE'], '');
   StartScratchLog;
   try
      logOpened := LogStoreEnsureOpen;
      CheckTrue(logOpened, 'an empty log opens: ' + LogStoreFailureReason);
      Settings.Contest.MultipleBands := True;
      Settings.Contest.MultipleModes := True;
      Settings.Bands.VhfEnabled := True;
      ActiveBand := Band20;
      ActiveMode := Phone;

      gSpeedRig.RadioName := '9700RIG';
      gSpeedRig.tRadioPanelSlot := 0;
      gSpeedRig.CWSpeedSync := False;
      gSpeedRig.FreqElement := mweRadioTwoFreq;
      gSpeedRig.PollingStopRequested := False;
      gSpeedRig.LastDisplayedFreq := 0;
      gSpeedRig.BandMemory := NoBand;
      gSpeedRig.ModeMemory := NoMode;
      radio := TAnswering9700.CreateProbe;
      gSpeedRig.tFactoryObject := radio;
      ActiveRadioPtr := @gSpeedRig;
      (* The keys tune ActiveRadio by its number: the same driver. *)
      ActiveRadio := RadioOne;
      Radio1.tFactoryObject := radio;
      gSpeedRig.StartPollingThread;

      CheckTrue(WaitForFrequency(144200000), 'satellite mode off: the frequency is read');
      CheckTrue(ActiveBand = Band2, 'and the band');
      CheckTrue(ActiveMode = CW, 'and the mode');

      radio.Satellite := True;
      CheckTrue(WaitForFrequency(0), 'on: the frequency is gone');
      LetItPoll;
      CheckTrue(Pos('satellite', string(MainElement(mweQuickCommand).Caption)) > 0,
                'and the notice is up');

      (* The operator's own keys. The radio takes no command and must not take
        the band or the mode back. *)
      setsBefore := radio.Sets;
      BandDownOrUp(DirectionUp);
      ToggleModes;
      CheckEquals(setsBefore, radio.Sets, 'neither key sets anything on the radio');
      bandSet := ActiveBand;
      modeSet := ActiveMode;
      CheckTrue(bandSet <> Band2, 'the band key changes the band');
      CheckTrue(modeSet <> CW, 'the mode key changes the mode');
      LetItPoll;
      CheckTrue(ActiveBand = bandSet, 'the band stays');
      CheckTrue(ActiveMode = modeSet, 'the mode stays');
      CheckEquals(0, gSpeedRig.LastDisplayedFreq, 'and no frequency comes back');

      rx := Default(ContestExchange);
      CallWindowString := 'NY4I';
      CheckTrue(ParametersOkay(CallWindowString, '59 US-1880', ActiveBand, ActiveMode,
                               ActiveRadioPtr.LastDisplayedFreq, rx), 'Enter takes the contact');
      CheckTrue(LogStoreAppendQSO(rx), 'it is logged');
      CheckTrue(LogStoreReadLastLoggedQSO(stored) = llqRead, 'and read back');
      CheckEquals('NY4I', string(stored.Callsign), 'the call');
      CheckEquals(0, stored.Frequency, 'no frequency, and not the old one');
      CheckTrue(stored.Band = bandSet, 'the band the operator set');
      CheckTrue(stored.Mode = modeSet, 'the mode the operator set');
      CheckTrue(stored.ExtMode <> eCW, 'and not the old mode in the exported one');

      (* What the keys above may have shown is not the notice under test. *)
      radio.Satellite := False;
      CheckTrue(WaitForFrequency(144200000), 'off: the frequency is back');
      radio.Satellite := True;
      CheckTrue(WaitForFrequency(0), 'on again');
      LetItPoll;
      CheckTrue(Pos('satellite', string(MainElement(mweQuickCommand).Caption)) > 0,
                'the notice is up again');
      radio.Satellite := False;
      CheckTrue(WaitForFrequency(144200000), 'off again');
      LetItPoll;
      CheckEquals('', string(MainElement(mweQuickCommand).Caption), 'and the notice is gone');
      CheckTrue(ActiveBand = Band2, 'and the band');
      CheckTrue(ActiveMode = CW, 'and the mode');

      setsBefore := radio.Sets;
      BandDownOrUp(DirectionUp);
      CheckTrue(radio.Sets > setsBefore, 'off: the band key tunes the radio, so the count above is real');
   finally
      Radio1.tFactoryObject := savedFactory;
      ActiveRadio := savedRadio;
      if gSpeedRig.tFactoryObject <> nil then
         begin
         gSpeedRig.ShutDownRadioInterface;
         end;
      Drain;
      gSpeedRig.LastDisplayedFreq := 0;
      gSpeedRig.FreqElement := savedElement;
      ClearRadioStatus(@gSpeedRig);
      gSpeedRig.BandMemory := NoBand;
      gSpeedRig.ModeMemory := NoMode;
      SetElementText(mweRadioTwoFreq, '');
      ActiveRadioPtr := savedActive;
      StopScratchLog;
      RestoreSession;
      Settings.Contest.MultipleBands := savedBands;
      Settings.Contest.MultipleModes := savedModes;
      Settings.Bands.VhfEnabled := savedVhf;
      ActiveBand := savedBand;
      ActiveMode := savedMode;
      Drain;
   end;
end;

(* A SWAP MAKES THE INACTIVE RADIO'S BAND MEMORY THE ACTIVE BAND, so a radio that
  stops saying where it is must not write "no band" there. *)
procedure TStatusAndNoticeTests.Test_AnInactiveRadioThatCannotSayKeepsItsBand;
var
   savedActive, savedInactive: RadioPtr;
begin
   BeginTest('Test_AnInactiveRadioThatCannotSayKeepsItsBand');
   EnsureMainForm;
   savedActive := ActiveRadioPtr;
   savedInactive := InActiveRadioPtr;
   try
      ActiveRadioPtr := @Radio1;
      InActiveRadioPtr := @gSpeedRig;
      ClearRadioStatus(@gSpeedRig);
      gSpeedRig.BandMemory := Band432;
      gSpeedRig.ModeMemory := Phone;
      ProcessFilteredStatus(@gSpeedRig);
      Drain;
      CheckTrue(gSpeedRig.BandMemory = Band432, 'no frequency: the band is kept');
      CheckTrue(gSpeedRig.ModeMemory = Phone, 'and the mode');

      gSpeedRig.FilteredStatus.Freq := 144200000;
      gSpeedRig.FilteredStatus.Band := Band2;
      gSpeedRig.FilteredStatus.Mode := CW;
      ProcessFilteredStatus(@gSpeedRig);
      Drain;
      CheckTrue(gSpeedRig.BandMemory = Band2, 'a frequency again: its band is taken');
      CheckTrue(gSpeedRig.ModeMemory = CW, 'and its mode');
   finally
      ActiveRadioPtr := savedActive;
      InActiveRadioPtr := savedInactive;
      ClearRadioStatus(@gSpeedRig);
      gSpeedRig.BandMemory := NoBand;
      gSpeedRig.ModeMemory := NoMode;
      gSpeedRig.LastDisplayedFreq := 0;
      Drain;
   end;
end;

(* THE CODE SPEED CELL IS GREY WHERE IT MEANS NOTHING (NY4I, 2026-12-14).

  In Digital nothing writes the cell, so the last CW speed stayed and looked
  live. It keeps its text and is disabled; CW and Phone enable it again, and
  Phone keeps its voice keyer text. ActiveRadioPtr is nil for the test so the
  CW arm does not write a real radio's SpeedMemory. *)
procedure TStatusAndNoticeTests.Test_TheCodeSpeedCellIsGreyInDigital;
var
   savedActive: RadioPtr;
   savedSpeed: integer;
   savedMode: ModeType;
   savedCWEnabled: boolean;
   savedEnabled: boolean;
   cell: TPanel;
begin
   BeginTest('Test_TheCodeSpeedCellIsGreyInDigital');
   EnsureMainForm;
   cell := MainElement(mweCodeSpeed);
   cell.HandleNeeded;

   savedActive := ActiveRadioPtr;
   savedSpeed := CodeSpeed;
   savedMode := ActiveMode;
   savedCWEnabled := CWEnabled;
   savedEnabled := cell.Enabled;
   try
      ActiveRadioPtr := nil;
      CWEnabled := True;
      CodeSpeed := 23;

      ActiveMode := CW;
      DisplayCodeSpeed;
      CheckTrue(cell.Enabled, 'in CW the speed cell is live');
      CheckEquals('23 WPM', string(cell.Caption), 'in CW it shows the speed');

      ActiveMode := Digital;
      DisplayCodeSpeed;
      CheckFalse(cell.Enabled, 'in Digital the speed cell is greyed');
      CheckEquals('23 WPM', string(cell.Caption),
                  'and keeps the parked speed rather than blanking');

      ActiveMode := Phone;
      DisplayCodeSpeed;
      CheckTrue(cell.Enabled, 'in Phone the cell is live again (the voice keyer)');
      CheckTrue(Pos('DVK', string(cell.Caption)) = 1,
                'and shows the voice keyer state');

      ActiveMode := CW;
      DisplayCodeSpeed;
      CheckTrue(cell.Enabled, 'back in CW the speed cell is live again');
   finally
      ActiveRadioPtr := savedActive;
      CodeSpeed := savedSpeed;
      ActiveMode := savedMode;
      CWEnabled := savedCWEnabled;
      cell.Enabled := savedEnabled;
      SetElementText(mweCodeSpeed, '');
      Drain;
   end;
end;

(* ISSUE #108: A NOTICE FROM A WORKER THREAD IS HANDED OVER, NOT REPORTED.

  ShowQuickCommandNotice is the marshalling seam for a notice -- the radio
  poller's link-failure remedy goes through it.  It used to write the caption
  through SetElementText from the worker, which deferred it but reported the
  caller as a stray control write.  Now the text and the wipe make one hop, and
  the report count must not move. *)
procedure TStatusAndNoticeTests.Test_ANoticeFromAWorkerThreadIsHandedOverWhole;
const
   NOTICE_TEXT = 'from a worker thread';
var
   writer: TNoticeWriterThread;
   reportsBefore: LongInt;
   started: QWord;
begin
   BeginTest('Test_ANoticeFromAWorkerThreadIsHandedOverWhole');
   EnsureMainForm;
   ShowQuickCommandNotice('');
   Drain;

   reportsBefore := OffMainThreadReportCount;
   writer := TNoticeWriterThread.Create(NOTICE_TEXT);
   try
      writer.WaitFor;
   finally
      writer.Free;
   end;
   CheckEquals(reportsBefore, OffMainThreadReportCount,
               'a notice from a worker thread was reported as a stray control write');

   started := GetTickCount64;
   repeat
      Drain;
      Sleep(1);
   until (string(MainElement(mweQuickCommand).Caption) = NOTICE_TEXT) or
         (GetTickCount64 - started >= 2000);

   CheckEquals(NOTICE_TEXT, string(MainElement(mweQuickCommand).Caption),
               'the notice reached the panel');
   CheckTrue(QuickCommandNoticeArmed, 'and its wipe is armed, on the main thread');

   ShowQuickCommandNotice('');
   Drain;
end;

(* ISSUE #132: THE CW THREAD ARMS NO TIMER -- THE MAIN THREAD DOES.

  The SHIPPED CW thread, started by the CPU keyer's own SendString with an
  empty message: it finds an empty ring and runs straight to its end, where it
  used to call tStartAutoCQ itself.  That enabled an LCL TTimer from the CW
  thread -- on Windows a SetTimer owned by a thread with no message loop that
  is about to exit, so the auto-CQ repeat could not fire.

  Two halves, and the first is the one that fails on the old code: with the
  thread finished and the main thread NOT YET DRAINED, the auto-CQ timer must
  not be running and nothing may have been reported; after the drain it must
  be running.  PTT is disabled, the radio is in TR0 (no swap) and the delay is
  the longest the setting allows, so nothing keys and the repeat cannot fire
  inside the test. *)
procedure TStatusAndNoticeTests.Test_TheCWThreadLeavesTheAutoCQRepeatToTheMainThread;
const
   BUDGET_MS = 3000;
var
   savedAutoCQ: boolean;
   savedAutoSend: boolean;
   savedWaitForNext: boolean;
   savedPTT: boolean;
   savedDelay: TAutoCqDelay;
   savedTwoRadio: TRMode;
   savedSync: boolean;
   savedSpeed: integer;
   reportsBefore: LongInt;
   started: QWord;
begin
   BeginTest('Test_TheCWThreadLeavesTheAutoCQRepeatToTheMainThread');
   EnsureMainForm;
   CheckTrue(ActiveRadioPtr <> nil, 'there is an active radio');
   CheckTrue(KeyerCPU <> nil, 'the CPU keyer exists');
   CheckFalse(KeyerCPU.StillBeingSent, 'no CW thread is running before the test');
   StopAppTimer(atAutoCQ);
   Drain;

   savedAutoCQ := tAutoCQMode;
   savedAutoSend := tAutoSendMode;
   savedWaitForNext := tWaitForNextChar;
   savedPTT := Settings.Ptt.Enable;
   savedDelay := Settings.Cq.AutoDelay;
   savedTwoRadio := ActiveRadioPtr^.tTwoRadioMode;
   savedSync := ActiveRadioPtr^.CWSpeedSync;
   savedSpeed := CodeSpeed;
   try
      Settings.Ptt.Enable := False;
      Settings.Cq.AutoDelay := High(TAutoCqDelay);
      tAutoCQMode := True;
      tAutoSendMode := False;
      tWaitForNextChar := False;
      ActiveRadioPtr^.tTwoRadioMode := TR0;
      ActiveRadioPtr^.CWSpeedSync := False;
      CWBufferStart := CWBufferEnd;

      reportsBefore := OffMainThreadReportCount;
      KeyerCPU.SendString('', 0);

      started := GetTickCount64;
      while KeyerCPU.StillBeingSent and (GetTickCount64 - started < BUDGET_MS) do
         begin
         Sleep(1);
         end;
      CheckFalse(KeyerCPU.StillBeingSent, 'the CW thread ran to its end');
      (* ClearThread is near the end, not at it: give the last statements
        time to run before judging what they did. *)
      Sleep(100);

      CheckFalse(AppTimerRunning(atAutoCQ),
                 'the CW thread armed the auto-CQ timer itself: it must ask the ' +
                 'main thread (mtCWMessageEnded, issue #132)');
      CheckEquals(reportsBefore, OffMainThreadReportCount,
                  'the CW thread touched a control or a timer off the main thread');

      started := GetTickCount64;
      repeat
         Drain;
         Sleep(1);
      until AppTimerRunning(atAutoCQ) or (GetTickCount64 - started >= BUDGET_MS);
      CheckTrue(AppTimerRunning(atAutoCQ),
                'and the main thread armed it, as the message ended');
   finally
      StopAppTimer(atAutoCQ);
      tAutoCQMode := savedAutoCQ;
      tAutoSendMode := savedAutoSend;
      tWaitForNextChar := savedWaitForNext;
      Settings.Ptt.Enable := savedPTT;
      Settings.Cq.AutoDelay := savedDelay;
      ActiveRadioPtr^.tTwoRadioMode := savedTwoRadio;
      ActiveRadioPtr^.CWSpeedSync := savedSync;
      CodeSpeed := savedSpeed;
      Drain;
   end;
end;

(* ISSUE #132: A DVK MESSAGE'S END IS DRAWN ON THE MAIN THREAD.

  The SHIPPED playback thread body over a one-slot message that plays nothing
  (no .WAV, recorded signs off), so it runs straight to its end.  That end used
  to call tStartAutoCQ, DisplayCodeSpeed (the 'DVK ON / OFF' panel) and
  BackToInactiveRadioAfterQSO from the playback thread.  The panel gets a real
  window first, so the old write really went through the widget set and
  TElementPanel reported it.  WINDOWS ONLY: off Windows the playback thread is
  a stub that returns at once, and voice keying says so on screen. *)
procedure TStatusAndNoticeTests.Test_TheDVKPlaybackEndIsDrawnOnTheMainThread;
{$IFDEF WINDOWS}
const
   BUDGET_MS = 3000;
var
   player: TDVPPlaybackThread;
   savedAutoCQ: boolean;
   savedPTT: boolean;
   savedDelay: TAutoCqDelay;
   savedTwoRadio: TRMode;
   savedMode: ModeType;
   savedDvk: boolean;
   savedSigns: boolean;
   savedDVPOn: boolean;
   reportsBefore: LongInt;
   started: QWord;
   done: boolean;
{$ENDIF}
begin
   BeginTest('Test_TheDVKPlaybackEndIsDrawnOnTheMainThread');
{$IFDEF WINDOWS}
   EnsureMainForm;
   CheckTrue(ActiveRadioPtr <> nil, 'there is an active radio');
   MainElement(mweCodeSpeed).HandleNeeded;
   StopAppTimer(atAutoCQ);
   Drain;

   savedAutoCQ := tAutoCQMode;
   savedPTT := Settings.Ptt.Enable;
   savedDelay := Settings.Cq.AutoDelay;
   savedTwoRadio := ActiveRadioPtr^.tTwoRadioMode;
   savedMode := ActiveMode;
   savedDvk := Settings.Dvk.Enable;
   savedSigns := Settings.Dvk.UseRecordedSigns;
   savedDVPOn := DVPOn;
   try
      Settings.Ptt.Enable := False;
      Settings.Cq.AutoDelay := High(TAutoCqDelay);
      Settings.Dvk.UseRecordedSigns := False;
      tAutoCQMode := True;
      ActiveRadioPtr^.tTwoRadioMode := TR0;
      ActiveMode := Phone;
      Settings.Dvk.Enable := True;
      DVPOn := True;
      DVPMessagesArray[1] := 'X';      (* plays nothing: no .WAV, no signs *)
      DVPMessagesArrayIndex := 2;      (* one slot *)
      SetElementText(mweCodeSpeed, '');
      Drain;

      reportsBefore := OffMainThreadReportCount;
      player := TDVPPlaybackThread.Create;
      try
         (* DRAINED WHILE IT RUNS: the old body's cross-thread caption write
           waited for the main thread, and a plain WaitFor would deadlock
           against it rather than fail. *)
         started := GetTickCount64;
         repeat
            Drain;
            Sleep(1);
            done := player.Finished;
         until done or (GetTickCount64 - started >= BUDGET_MS);
         CheckTrue(done, 'the playback thread ran to its end');
         player.WaitFor;
      finally
         player.Free;
      end;

      started := GetTickCount64;
      repeat
         Drain;
         Sleep(1);
      until ((string(MainElement(mweCodeSpeed).Caption) = 'DVK OFF') and
             AppTimerRunning(atAutoCQ)) or
            (GetTickCount64 - started >= BUDGET_MS);

      CheckEquals(reportsBefore, OffMainThreadReportCount,
                  'the playback thread touched a control or a timer off the main ' +
                  'thread: it must ask the main thread (mtDVPMessageEnded, issue #132)');
      CheckEquals('DVK OFF', string(MainElement(mweCodeSpeed).Caption),
                  'the panel says the DVK is off, drawn after DVPOn was cleared');
      CheckTrue(AppTimerRunning(atAutoCQ), 'and the auto-CQ repeat is armed');
   finally
      StopAppTimer(atAutoCQ);
      DVPMessagesArrayIndex := 1;
      DVPMessagesArray[1] := '';
      tAutoCQMode := savedAutoCQ;
      Settings.Ptt.Enable := savedPTT;
      Settings.Cq.AutoDelay := savedDelay;
      Settings.Dvk.UseRecordedSigns := savedSigns;
      ActiveRadioPtr^.tTwoRadioMode := savedTwoRadio;
      ActiveMode := savedMode;
      Settings.Dvk.Enable := savedDvk;
      DVPOn := savedDVPOn;
      SetElementText(mweCodeSpeed, '');
      Drain;
   end;
{$ELSE}
   CheckTrue(True, 'no DVK playback thread off Windows');
{$ENDIF}
end;

(* ISSUE #132: NO KEYING THREAD BODY NAMES THE UI WORK IT HANDS OVER.

  A SOURCE GUARD, for the half no test can drive: the WinKeyer reader needs a
  keyer on a serial port, and the CW thread's auto call terminate needs the
  whole entry window.  Comments are stripped first -- each body says in a
  comment what moved out of it.  The behavioural tests above cover the CW
  thread's end and the DVK's end. *)
procedure TStatusAndNoticeTests.Test_NoKeyingThreadBodyNamesTheUIWork;
const
   UI_WORK: array[0..5] of string = (
      'RETURNINCQOPMODE', 'BACKTOINACTIVERADIOAFTERQSO', 'TSTARTAUTOCQ',
      'DISPLAYCODESPEED', 'STARTAPPTIMER', 'ATTACHTHREADINPUT');

   procedure CheckBody(const aWhat, aBody: string);
   var
      i: integer;
   begin
      CheckTrue(aBody <> '', aWhat + ' is where the guard expects it');
      for i := Low(UI_WORK) to High(UI_WORK) do
         begin
         CheckEquals(0, Pos(UI_WORK[i], UpperCase(aBody)),
                     aWhat + ' calls ' + UI_WORK[i] + ' on its own thread');
         end;
   end;

begin
   BeginTest('Test_NoKeyingThreadBodyNamesTheUIWork');
   CheckBody('CWThreadProc',
             RoutineBody('trdos' + PathDelim + 'logk1ea.pas',
                         'function CWThreadProc(aParameter: Pointer): DWORD; stdcall;' +
                         LineEnding + 'label'));
   CheckBody('AutoCallTerminateIsDue',
             RoutineBody('trdos' + PathDelim + 'logk1ea.pas',
                         'function AutoCallTerminateIsDue: boolean;' +
                         LineEnding + 'begin'));
   CheckBody('wkReadThreadProc',
             RoutineBody('uWinKey.pas',
                         'function wkReadThreadProc(aParameter: Pointer): DWORD; stdcall;' +
                         LineEnding + 'label'));
   CheckBody('tDVPPlayThreadproc',
             RoutineBody('trdos' + PathDelim + 'logdvp.pas',
                         'function tDVPPlayThreadproc(aParameter: Pointer): DWORD; stdcall;' +
                         LineEnding + 'label'));
end;

(* A PROFILE APPLY REOPENS THE WINKEYER, IN THE ORDER THAT WORKS -- a source
  guard, because ApplyProfile needs real radios and ports to run.  It never
  opened or closed the WinKeyer: one added in the setup wizard or Preferences
  waited for a restart, and one moved to another port kept its old port and
  reader thread.

  The ORDER is the point.  wkStop must come before ApplyKeyersForProfile,
  which rewrites the port the WinKeyer is open on; wkStart after the last
  radio is reopened (phase 3), because wkOpen reads ActiveRadioPtr.  And no
  other caller may open it any way but wkStart. *)
procedure TStatusAndNoticeTests.Test_ApplyProfileStopsAndReopensTheWinKeyer;
var
   body: string;
   stopAt, keyersAt, lastPortsAt, startAt, p: integer;
begin
   BeginTest('Test_ApplyProfileStopsAndReopensTheWinKeyer');
   (* The IMPLEMENTATION's header: the interface declaration ends at its
     parameter list, so the body's first local makes it unique. *)
   body := UpperCase(RoutineBody('uRadioConfigApply.pas',
                                 'const aKeyers: TKeyerConfigStore = nil): boolean;' +
                                 LineEnding + 'var' + LineEnding + '   slot: integer;'));
   CheckTrue(body <> '', 'ApplyProfile is where the guard expects it');

   stopAt   := Pos('WKSTOP;', body);
   keyersAt := Pos('APPLYKEYERSFORPROFILE(', body);
   startAt  := Pos('WKSTART;', body);
   lastPortsAt := 0;
   p := Pos('CHECKANDINITIALIZEPORTS_FORTHISRADIO', body);
   while p > 0 do
      begin
      lastPortsAt := p;
      p := Pos('CHECKANDINITIALIZEPORTS_FORTHISRADIO', body, p + 1);
      end;

   CheckTrue(stopAt > 0, 'ApplyProfile stops the WinKeyer');
   CheckTrue(keyersAt > 0, 'ApplyProfile applies the keyers');
   CheckTrue(lastPortsAt > 0, 'ApplyProfile reopens the radios');
   CheckTrue(startAt > 0, 'ApplyProfile starts the WinKeyer');
   CheckTrue(stopAt < keyersAt,
             'the WinKeyer stops BEFORE its port and settings are rewritten');
   CheckTrue(startAt > lastPortsAt,
             'the WinKeyer starts AFTER the radios are reopened (phase 3)');
   CheckEquals(0, Pos('WKOPEN', body), 'ApplyProfile opens only through wkStart');
   CheckEquals(0, Pos('WKCLOSE', body), 'ApplyProfile closes only through wkStop');
end;

procedure TStatusAndNoticeTests.RunAllTests;
begin
   Test_TheStripHasOnePanelPerOwner;
   Test_TheNoticeTimerIsAThirtySecondOneShot;
   Test_ANoticeSetsTheCaptionAndArmsTheTimer;
   Test_ASecondNoticeRestartsTheWipe;
   Test_TheWipeClearsTheCaption;
   Test_AnEmptyNoticeClearsAndDisarms;
   Test_ANoticeThatIsNoLongerTrueIsWithdrawn;
   Test_AStatusArmsNoTimer;
   Test_ClearingOneOwnerLeavesTheOthersAlone;
   Test_AStatusWrittenOffTheMainThreadLands;
   Test_PostStatusTextSaysWhetherItTravelled;
   Test_RadioStatusOwnerAnswersForBothSlots;
   Test_ThePanelsSpanTheStrip;
   Test_TheConditionGoesToTheStatusAndTheRemedyToTheNotice;
   Test_TheRemedyIsNotRepeatedOnARetry;
   Test_APanelOpeningLaterCanReadTheCondition;
   Test_EveryStatusNamesItsOwnSubsystem;
   Test_NoStatusOverrunsItsPanel;
   Test_ANotNeededBandIsAnEmptyCellNotAHiddenOne;
   Test_TheMultStripSaysBothOnlyBesideASplitQSOStrip;
   Test_LoggingAQSOTakesItsBandOutOfTheNeedsStrips;
   Test_TheQSONeedsStripOffersOnlyTheContestsBands;
   Test_TheMultNeedsStripOffersOnlyTheContestsBands;
   Test_TheTotalsHeadersNameOnlyTheContestsBands;
   Test_TheSweepstakesMultHeaderNamesTheSection;
   Test_TheMultHeaderIsTheMultiplierInEveryDomesticFileContest;
   Test_TheMultHeaderPinsOfIssue207;
   Test_IOTAMultNeedsFollowAnIslandWorkedOnAnotherBand;
   Test_EUHFCYearNeedFollowsTheRememberedExchange;
   Test_TheNeedsStripTakesASpotsSection;
   Test_ACallHistoryEntryPrefillsAndYieldsToASpot;
   Test_TheSweepstakesPrefillTakesTheSerialInFront;
   Test_TypingACallNeverChangesASpotsM;
   Test_AnInhibitedKeyUpTurnsThePTTIndicator;
   Test_EachRadioWindowShowsItsOwnTransmit;
   Test_APolledTransmitBelongsToItsRadio;
   Test_TheBoxesSayWhatTheyAre;
   Test_ARadioSpeedChangeIsDrawnOnTheMainThread;
   Test_ARadioThatCannotSayItsFrequencyLogsNoOldOne;
   Test_AFrequencyThatIsGoneLeavesTheScreen;
   Test_AContactInSatelliteModeIsLoggedAsTheOperatorSetIt;
   Test_AnInactiveRadioThatCannotSayKeepsItsBand;
   Test_TheCodeSpeedCellIsGreyInDigital;
   Test_ANoticeFromAWorkerThreadIsHandedOverWhole;
   Test_TheCWThreadLeavesTheAutoCQRepeatToTheMainThread;
   Test_TheDVKPlaybackEndIsDrawnOnTheMainThread;
   Test_NoKeyingThreadBodyNamesTheUIWork;
   Test_ApplyProfileStopsAndReopensTheWinKeyer;
   ReleaseMainForm;
end;

end.
