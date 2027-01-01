
{
 Copyright Dmitriy Gulyaev UA4WLI 2015.

 This file is part of TR4W (SRC)

 TR4W is free software: you can redistribute it and/or
 modify it under the terms of the GNU General Public License as
 published by the Free Software Foundation, either version 2 of the
 License, or (at your option) any later version.

 TR4W is distributed in the hope that it will be useful,
 but WITHOUT ANY WARRANTY; without even the implied warranty of
 MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 GNU General Public License for more details.

 You should have received a copy of the GNU General
 Public License along with TR4W in GPL_License.TXT.
If not, ref:
http://www.gnu.org/licenses/gpl-3.0.txt
 }

unit MainUnit;
{$I tr4w.inc}

{$IMPORTEDDATA OFF}

interface

uses
  (* TQsoMyFacts -- an imported record's own station, ParseADIFRecord (log
    schema 3). FIRST, so every unit below still wins any name it shares. *)
  uQsoMyFacts,
  uMainLayout,     // the main window's arithmetic -- LayOutMainWindow
  uMainWindowProc, // TTR4WEntryField -- CreateCallOrExchangeWin names the field
  Graphics,        // TFont -- ApplyMainFontTo, for controls the LCL draws
  uConfigValues,   // Settings.Cw.SpeedIncrement
  Types,               // TRect -- the OnDrawItem signature qualifies it as
                       // Types.TRect because this unit also uses Windows,
                       // whose TRect is a DIFFERENT declaration; a method
                       // built on the wrong one will not match TDrawItemEvent
                       // however identical the two records look.
  Controls,            // TWinControl -- the OnDrawItem signature (Phase 3b).
  Forms,               // TCustomForm -- the tw_ windows that are LCL forms
                       // TRect is QUALIFIED as Types.TRect where that signature is
                       // declared: this unit also uses Windows, whose TRect is a
                       // DIFFERENT declaration, and a method built on the wrong one
                       // will not match TDrawItemEvent however identical the two
                       // records look.  Types is already in the implementation uses.
  uFlasher,    { the call-field flash is a timer now }
  StdCtrls,            // TListBox, TOwnerDrawState -- same
  LCLIntf,             // OpenURL / OpenDocument -- the cross-platform launchers
  LCLType,             // BOOL, SM_CXSCREEN, VK_CONTROL, VK_MENU -- was Windows
  FileUtil,            // CopyFile -- QUALIFIED at the call site, because this
                       // unit also uses Windows and CopyFile is a name in both
  uPlatformProcess,    // RunProgram / RunWindowsUtility / RevealInFileManager
                       // -- the only launchers
  Logstuff,
  uADIF,
  uMenu,
  uAltD,
  uMessagesList,
  uMMTTY,
  utils_text,
  uCallSignRoutines,
  uCallsigns,
  uCTYDAT,
  uBMCF,
  utils_file,
  { $ IF LANG = 'RUS'}
  { $ IFEND}

  // ShellAPI,
  uMults,
  // uSelectFile,
  //
  uCheckLatestVersion,
  // uMakeHelpFile,
  uAltP,
(* THE WINDOWS-ONLY IMPORTS, TOGETHER (2026-09-08, NY4I).

  Windows moved here from its own line further down. A `uses` entry is resolved
  BEFORE any conditional inside the unit body, so gating the CODE while leaving
  the clause ungated is a gate that can never fire -- the compiler fails on the
  clause and never reaches the code. That is the same lesson TF learned; see
  the note on its own gated block.

  THIS DOES NOT MEAN MainUnit COMPILES OFF WINDOWS. It has plenty of Win32 left
  in it. What it means is that the ones already gated now have a clause that
  agrees with them, and the next one to go leaves a shorter list rather than
  changing nothing measurable. *)
{$IFDEF WINDOWS}
  MMSystem,     // sndPlaySound + timeKillEvent, both gated at their call site
{$ENDIF}
  uCRC32,
  uCFG,
  uWinKey,
  // uStack,
  uStations,
  uGetScores,
  uSpots,
  uIntercom,
  uGetServerLog,
  uMessages,
  uQTCS,
  uQTCR,
  uCbrSum,
  PostUnit,
  uWinManager,
  uBandmap,
  TF, uWarningBox,
  VC,
  uGradient,
  uNet,
  uNetResend,   (* ResendNeedsOf, NextQsoSequence *)
  uCAT,
  uAutoCQ,
  uFileView,
  uTelnet,
  uFunctionKeys,
  uRadio12,
  uSendKeyboard,
  uSendSpot,
  uSelfSpot,   (* SelfSpotFromMenu, SelfSpotTick -- issue 188 *)
  uDupesheet,
  uRemMults,
  // uReminder,
  uTotal,
  uMaster,
  uInputQuery,
  uEditQSO,
  uSynTime,
  uBeacons,
  (* A NOTE STOOD HERE CLAIMING "uCommctrl IS STILL HERE FOR TLVItem", AND IT
    WAS WRONG TWICE (removed 2026-09-08). There was no `uCommctrl` in this
    clause, and there is no uCommctrl.pas in the tree -- the unit was deleted
    and its note was not. And the type it named came from the WINDOWS unit
    (FPC declares it in rtl/win/wininc/struct.inc), not from a commctrl
    header at all.

    NY4I put it plainly: "the whole concept of a commctrl unit in an LCL
    application makes no sense anymore." It does not, and there was not one --
    only a comment insisting otherwise, which I read and repeated before
    checking.

    The type itself is gone now too; see EmitCol. *)
  uDialogs,
  uLogSearch,
  (* WINDOWS STAYS, AND THE REMAINING BILL IS SMALL -- SMALLER THAN THE NOTE
    THAT STOOD HERE CLAIMED (corrected 2026-09-08, NY4I).

    THE EARLIER MEASUREMENT WAS TAKEN WRONG, and the mistake is the useful
    part. It removed the import, built for WINDOWS, and reported all 53
    errors as the bill. But on a Windows build every {$IFDEF WINDOWS} block
    is LIVE, so that count includes code which is already gated and is not a
    portability problem at all. It conflated "needs the Windows unit when
    building for Windows" with "still binds this unit to Windows".

    Measured properly -- by gate state, not by error count:

    UNGATED `Windows.`-QUALIFIED CALLS: TWO.

      SetEvent           (~1180)  one of the four CreateEvent objects shared
                                  with uNet and uProgramMain. They move
                                  together or not at all, and logk1ea's
                                  tCWSleep waits on one with a timeout, so
                                  this is CW element timing.
      (LoadLibrary is GONE -- RichEditOperation moved to uMMTTYForm on
       2026-09-08, taking the RICHED32 refcount and VC's RichEditObject
       globals with it. Both its callers were MMTTY window lifecycle.)

    ALREADY GATED, and therefore NOT remaining work: CreateFontW,
    GetWindowRect, FindFirstFileA, FindClose, lstrcatA -- five calls the old
    note listed as outstanding.

    UNGATED CALLS WRITTEN WITHOUT THE `Windows.` PREFIX: THREE.

      ExitProcess              (~3784) how tr4w_ShutDown leaves. Halt is the
                                       portable one and the difference is
                                       REAL -- Halt runs finalization
                                       sections, ExitProcess does not -- so
                                       this is a decision about shutdown,
                                       not a swap.
      SetThreadPriority +
        THREAD_PRIORITY_LOWEST (~7505) FPC has ThreadSetPriority; the value
                                       mapping is not one-for-one.
      EscapeCommFunction       (~6753) serial line control, and uSerialPort's
                                       business rather than this unit's.

    EVERYTHING ELSE UNGATED IS A CONSTANT OR A TYPE LCLType ALREADY DECLARES,
    and that part is mechanical: IDYES/IDNO/IDOK/IDCANCEL, SW_HIDE,
    SW_SHOWNORMAL, SWP_NOSIZE, SWP_SHOWWINDOW, VK_CONTROL, VK_MENU,
    MF_GRAYED, MF_BYPOSITION, SM_CXSCREEN, BOOL, INVALID_HANDLE_VALUE,
    LoWord. (LVIF_TEXT and the list-view item type were on this list and are
    gone entirely -- see EmitCol.)

    AND TWO ARE NOT WINDOWS AT ALL: odSelected and odFocused are the LCL's
    own TOwnerDrawState.

    ORDER THAT MAKES IT CHEAP: LCLType first (mechanical, most of the list),
    then ExitProcess/SetThreadPriority/EscapeCommFunction, then the four
    shared events LAST because they are not this unit's to move alone.

    HOW TO RE-MEASURE THIS, AND THE LISTS ABOVE ARE NOT THE BEST SOURCE.
    NY4I, 2026-09-08: "unqualified identifiers reported by the compiler are
    the best source of truth." He is right, and the lists above are a GREP
    MODEL of what the compiler would say -- useful, but not authoritative,
    and the earlier version of this note was wrong precisely because a grep
    and a Windows-target build were treated as if they were.

    THE AUTHORITATIVE MEASUREMENT IS tools/Compile-Linux.ps1 MainUnit.pas:
    it takes the NON-Windows arm of every gate, so its "Identifier not found"
    list is exactly the ungated bill, with no judgement of mine in between.

    IT CANNOT ANSWER YET, AND THAT IS THE REAL BLOCKER. MainUnit's
    dependencies fail first, so the compiler never reaches this unit. As of
    2026-09-08 the chain is: logk1ea (FIXED -- feInvalidHandle, this commit),
    then uMMTTY, which needs UINT, TColorRef and LF_FACESIZE and is
    Windows-only by nature. Clear the chain and the compiler replaces every
    list above with a fact. *)
{$IFDEF WINDOWS}
  Windows,
  Messages,
{$ENDIF}
  LogK1EA,
  BeepUnit,
  //LOGDDX,
  LogDom,
  LogDupe,
  LOGDVP,
  LogEdit,
  LogGrid,
  // LOGMENU,
  LogNet,
  LogPack,
  LogRadio,
  LogSCP,
  LOGSUBS1,
  LOGSUBS2,
  LOGWAE,
  LogWind,
  Tree,
  SysUtils,
  StrUtils,
  ZoneCont,
  classes,
  IdGlobal,
  uWSJTX,
  uYCCCSO2R,        // YCCCShutDown
  uDXLabPathfinder,
  Math,
  Log4D, uAppLogger,
  uFactoryRadioBase,
  uRadioBand,
  uExternalLoggerService,
  IdURI
  ,
  uTR4WStrings,
  uAppStrings,   { SCouldNotShowInFileManager -- new UI text does not go in uTR4WStrings }
  LCLStrConsts;

var
  Begin_QSO: boolean = False; // 4.115.3
  JA_Switch: boolean = False; // 4.72.5
  VK_Switch: boolean = False; // 4.72.5
  K_Switch: boolean = False; // 4.72.5
  VE_Switch: boolean = False; // 4.72.5
  PTT_SET: boolean = False; //4.53.9
  InSplit: boolean = False;
  { QWord with GetTickCount64: the on-air timer subtracts this from a tick,
    and a 32-bit stamp against a 64-bit clock only agrees under 49.7 days
    of uptime. Written by LogCfg and logwind, read by logwind. }
  StartCPU: QWord;
  STString: Str10; // 4.56.7
  Switch: boolean = False;
  SwitchNext: boolean = False; // 4.52.3
  CallWinKeyDown: boolean = False; // 4.52.4
  CallWindowCharConsumed: boolean = False; // set by CallWindowKeyDownProc when it fully handles a char
  FontS: integer;
  FirstQSO: Cardinal;
  T1: Cardinal;
  Esc_Counter: integer = 0;
  Call_Found: Boolean = False;
  Second: Boolean = False;
  Third: Boolean = False;
  // saveLastADIFName / saveLastContest cache moved to uADIF.pas with
  // GetContestByADIFName (Issue #887).
  appender: TLogFileAppender;
  Act_Freq: Cardinal = 0;
  Act_Band: BandType;
  Inact_Freq: Cardinal = 0;
  Inact_Band: BandType;
  so2r_swap: boolean = false;

procedure CheckNumber;
procedure OpenListOfMessages;
procedure OpenStationInformationWindow(const aOnAccept: TCabrilloSummaryAction);
(* LOGIN: aCall becomes this position's operator -- checked as a callsign
  (uContestValues.OperatorCallProblem: Login's two tiers), then the operator
  panel, the restart file and the peers' station status. False, changing
  nothing, when the call is refused. ONE routine for the Login menu item and
  the contest values window's Operator row (plan 2.5), so the two cannot
  drift. It never writes MY CALL or a setting. Main thread. *)
function ApplyOperatorLogin(const aCall: string): boolean;
(* THE LOGIN PROMPT: asks for the current operator's call and hands it to
  ApplyOperatorLogin, saying so when the call is refused. The Login menu item
  (OPON, Ctrl+Alt+I), a click on the operator panel and the swap command with
  nobody to swap back to all come here (issue 508). Main thread. *)
procedure PromptOperatorLogin;
function GetAddMultBand(Mult: TAdditionalMultByBand; Band: BandType): BandType;
procedure scWK_RESET; // n4af 4.43.10
procedure SetCommand(const c: string);
(* IMPORT AN ADIF FILE INTO THE CONTEST LOG.

  aFileName EMPTY means ASK -- the file dialog, which is what the menu item
  has always done. A name supplied means import THAT, which is what the
  headless /IMPORT switch needs and what lets the corpus prove the import
  path without a human.

  WHY A PARAMETER RATHER THAN A SECOND ROUTINE: an import that runs from a
  script and an import that runs from the menu must be the SAME import, or
  the one nobody watches is the one that drifts. Only the two questions --
  which file, and append to a log that already has QSOs -- differ, and both
  are asked here rather than duplicated.

  ALL OR NOTHING (NY4I, 2026-10-14). Every record is read first and the lot
  is written in ONE transaction (uLogStore.LogStoreAppendQSOs); one record
  that will not go in, and none does. The operator is told either way --
  how many were imported, or that NOTHING was, which record failed and why,
  and that the log is unchanged. False only when the import FAILED;
  cancelling is not a failure. aReport is that sentence, for /IMPORT, which
  has no dialog to show it in. *)
function ImportFromADIF(const aFileName: string = ''): boolean; overload;
function ImportFromADIF(const aFileName: string; out aReport: string): boolean; overload;
procedure CheckQuestionMark;
(* TelnetWantsClipboardKey IS GONE (2026-09-07) -- it had no caller.

  Issue #23: it told the hand-rolled message loop to skip TranslateAccelerator
  when Ctrl-C/V/X/A/Z was pressed inside the DX cluster window, so the cluster's
  edit field got the keystroke instead of the main accelerator table stealing it
  (Ctrl-V was Execute Config File, Ctrl-C was Clear Mult Sheet).

  BOTH HALVES OF THAT ARE GONE. There is no hand-rolled loop -- the program runs
  Application.Run -- and TranslateAccelerator appears nowhere in live code. An
  LCL edit control receives its own clipboard keys, which is what made the
  function unnecessary rather than merely uncalled. *)
(* SHOW A FILE OR FOLDER IN THE DESKTOP'S FILE MANAGER, AND SAY SO WHEN IT
  CANNOT BE DONE.  Was RunExplorer, which named a Windows program and ran one;
  see uPlatformProcess.RevealInFileManager for what it does now and why it
  did nothing at all on a Mac. *)
procedure ShowPathInFileManager(const aPath: string);
procedure OpenInDefaultTextEditor(const FileName: string);   // Issue #986
{ THE POSSIBLE-CALL LIST'S OWNER-DRAW, declared here because CreateMainWindow
  assigns it long before the drawing code appears further down.

  A CLASS because OnDrawItem is a METHOD pointer -- the same reason
  TTR4WEntryEvents exists for the entry fields' key handlers.  One instance, no
  state; it exists to give the handler an implicit Self. }
procedure RunOptionsDialog(f: CFGFunc);
// A STRING, NOT A PChar.  The declaration was PChar, which binds to PWideChar
// in this unit, while every interesting caller holds an ANSI buffer -- so the
// two menu items repointed here in 2026-08 did not compile until the TYPE was
// fixed rather than cast at the call site.  See CLAUDE.md on type honesty:
// the program passes strings, and conversions belong at the real boundary.
procedure OpenUrl(const url: string);
(* aMyFacts and aSentExchange are the RECORD'S OWN station and sent exchange
  (log schema 3, stage 2) -- its MY_* tags and STX_STRING, and never today's
  settings: uADIF.MyFactsFromADIF / SentExchangeFromADIF. *)
function ParseADIFRecord(sADIF: string; var exch: ContestExchange;
                         out aMyFacts: TQsoMyFacts;
                         out aSentExchange: AnsiString): boolean; overload;
(* AND aUnmatchedContestId: a non-blank CONTEST_ID no contest answers to, as
  written ('' otherwise) -- the import reports it (issue 119). The record
  keeps the contest it was given. *)
function ParseADIFRecord(sADIF: string; var exch: ContestExchange;
                         out aMyFacts: TQsoMyFacts;
                         out aSentExchange: AnsiString;
                         out aUnmatchedContestId: string): boolean; overload;
(* WITHOUT THEM -- WSJT-X's logged QSO, which is a QSO logged HERE, NOW, and so
  has its station captured live by the store (uLogStore.CaptureMyFactsNow),
  not read from the message. *)
function ParseADIFRecord(sADIF: string; var exch: ContestExchange): boolean; overload;
(* A RECORD LOGGED BY THIS SESSION -- WSJT-X's logged QSO. Read exactly as
  the overload above, except that its CONTEST_ID is NOT read: the QSO was
  made here, now, in the contest that is open, so exch keeps the contest the
  caller gave it (ClearContestExchange's), and that contest interprets the
  record. WSJT-X writes the contest of its own overlay -- the Delaware QSO
  Party asks for the Field Day overlay, so its FT8 and FT4 QSOs arrive as
  ARRL-FIELD-DAY (NY4I, 2026-11-20: the import "must not raise a flag").
  Read as the file import does, that id made the record a Field Day QSO:
  Field Day's class interpreted it, the off-contest stamp judged it by Field
  Day's rules, and the log store rewrote the log's contest row to Field Day
  on the append (uLogStore.AppendLiveQSOsOnce, the live append's one attempt,
  sets the contest from the record). *)
function ParseSessionADIFRecord(sADIF: string; var exch: ContestExchange): boolean;
// GetContestByADIFName moved to uADIF.pas (Issue #887).
function GetTR4WBandFromNetworkBand(band: TRadioBand): BandType;
// GetRadioBandFromBandType moved to radioFactory\uRadioBand.pas (2026-08-07),
// beside the other band mappings.  Its only caller is a radio driver, and
// reaching it here forced that driver to pull in this unit's whole graph.
procedure GetTRModeAndExtendedModeFromNetworkMode(netMode: TRadioMode; var mode:
  ModeType; var extMode: extendedModeType);

procedure LoadinLog;

(* RESCORE THE WHOLE LOG AND RELOAD IT -- the Rescore command. Was the pair
  `tUpdateLog(actRescore); LoadinLog;` written out at four sites (the menu,
  the QSO editor, ADIF import, a multi-op update); named at M9b, when a fifth
  needed it -- a CATEGORY-POWER change in the Cabrillo summary window.
  The answer is tUpdateLog's. *)
function RescoreLog: boolean;
(* THE TEXT OF ONE LOG ROW, COLUMN BY COLUMN.

  BuildLogRow is the only thing that knows how a QSO is displayed -- 360 lines
  and 36 columns of it. It used to write STRAIGHT INTO A WIN32 LISTVIEW, which
  a virtual grid cannot use: the grid asks "what is the text of row N, column
  C" and there was nowhere to ask.

  SO THE ROUTINE WAS LEFT ALONE AND ONLY ITS DESTINATION MOVED. Every
  condition, every goto and every special case is where it always was, and the
  31 widget calls became one helper writing into this array. That was
  deliberate: the conditionals are where a display bug would hide, and nothing
  in the corpus or the unit tests looks at a rendered row, so restructuring
  them would have been unverifiable.

  THE LISTVIEW HALF IS NOW GONE TOO (2026-09-06), with the last window that
  had one -- so this is not one of two destinations any more, it is the only
  one. tAddContestExchangeToLog, which was the other, is deleted.

  TLogRowText and PLogRowText are declared in VC, beside LogColumnsType: both
  the filler here and the LCL forms that read it need them. *)
procedure LogRowTextFor(const RXData: ContestExchange; out aText: TLogRowText);


procedure GenerateCallsignsList(const FileName: string);
procedure MakeAllCallsignsList;

procedure showint(Num: integer);
(* ShowMessage2 and ShowMessageParent are GONE (2026-09-07) -- see the body.
  One had no callers, the other had one and was identical. *)
procedure ShowMessage(Text: string);
procedure ShowSyserror(ErrorCode: Cardinal);
procedure FilePreview;

procedure tCallWindowSetFocus;
procedure tExchangeWindowSetFocus;
procedure tRuntPaddleAndFootSwitchThread;
//procedure TryToLoadRICHED32DLL;
procedure InitializeQSO;
procedure CreateCallOrExchangeWin(ID: integer; const aField: TTR4WEntryField);
procedure TimeApplet(i: Cardinal);

{ ASK THE OPERATOR, WITHOUT AN HWND.

  The parameter never carried information: fifteen of the twenty-two callers
  passed tr4whandle, a literal 0, or their own Self.Handle -- three spellings
  of "parent it to the application".  An LCL dialog is application-modal and
  parents itself to the active form, so there is nothing left to pass.

  THE DEFAULT BUTTON IS PART OF THE BEHAVIOUR, NOT OF THE STYLING.  The Win32
  call passed MB_DEFBUTTON2, so No was focused and a reflexive Enter answered
  No -- on prompts including "do you really want to clear the log".  Plain
  MessageDlg focuses the FIRST button, so the obvious swap would have moved
  every one of those defaults to Yes: same buttons, same words, one keystroke
  away from a different outcome, and invisible in review.  QuestionDlg takes
  an IsDefault marker that applies to the button before it (LCL
  promptdialog.inc:900), which keeps Yes/No in that order with No focused.
  NY4I, 2026-08-28: "that could impact operator muscle memory".

  The captions now come from the LCL and are translated with the rest of the
  program; MessageBoxW took them from the OS locale, which ignored --lang.

  MB_TOPMOST is gone with the HWND.  It existed to beat TR4W's always-on-top
  main window, and an application-modal LCL dialog does not need it. }
(* THE HWND FORMS ARE GONE, on their own terms.

  Two overloads took an owner window and called MessageBoxW/MessageBoxA, under
  a note that read "THE HWND FORMS, FOR THE SEVEN CALLERS THAT STILL HAVE A
  REAL ONE: uQTCR, uQTCS and uNewContest are Win32 DIALOGS ... These die when
  those three convert; do not add callers."

  All three converted. Measured 2026-09-06: all TWENTY-TWO call sites in the
  tree pass a string and nothing else, so the overloads had no callers at all
  while the comment still asserted seven. `overload` goes with them -- each
  name is a single function again. *)
function YesOrNo(const Text: string): integer;
function YesOrNo2(const Text: string): integer;
(* THE ONLY ROUTE TO A HAMSCORE RE-SEND. A three-button dialog: Re-send only,
  Delete and re-send (the only path that sends <deletelog>), Cancel (default
  and Escape; queues nothing). Both the Tools menu and the status window's
  button come here. True when a re-send was queued. *)
function HamScoreResyncWithConfirmation: boolean;
(* PTTOffWhenStopWAV IS GONE (2026-09-07). It was a Win32 TIMERPROC that
  nothing ever registered -- no SetTimer, no timeSetEvent, anywhere in the tree
  -- so the PTT it was meant to drop after a WAV finished was never dropped by
  it. WAV_STOP_PTT_TIMER_IDENTIFIER was read only inside it and was never
  assigned a timer id either, which made its KillTimer a call against zero. *)
procedure OneSecondTick;

procedure SaveTR4WPOSFILE;
procedure StartLayoutAutosave;
procedure StopLayoutAutosave;
procedure LoadTR4WPOSFILE;
procedure RevalidateOpenWindowsOnScreen;

procedure FrmSetFocus;
procedure tAltE;
procedure SetWindowSize;
(* The scale globals -- ws, ws2, MainWindowChildsWidth -- for aWS.
  SetWindowSize is this at the starting scale, MainWindowScale. *)
procedure ApplyMainWindowScale(const aWS: integer);
procedure ShowPreviousDupeQSOsWnd(show: boolean);
procedure TryPutSpaceinExchangeWindow;
procedure ShowInformation;
procedure QuickQSLProcedure(Key: Char);
procedure StartSendingNow(FromKeyBoard: boolean);
procedure ClearLog;
//function TryToCheckTheLatestVersion: boolean;
procedure tGetSystemTime;
(* ONE CLOCK READING, into the caller's own record (issue 413): the system's UTC
  clock, or in hand-log mode the operator's time held in UTC. Never writes the
  global UTC, which the score-post thread also writes. *)
procedure ReadUTCClock(out aReading: SYSTEMTIME);
(* Reads the clock once, refreshes the global UTC from that reading (outside
  hand-log mode) and paints the date, HH:MM and full time from it. The one
  painter of those three panels. Returns the reading. *)
function ShowUTCClock: SYSTEMTIME;
function AddRecordToLogAndSendToNetwork(var CE: ContestExchange): boolean;
(* THE TWO HALVES OF IT, for a caller that commits several records in one
  store call (the WAE QTC series): stamp each record as this station's, new,
  now; then, only after the commit, send it. *)
procedure StampLocalLogRecord(var CE: ContestExchange);
function PublishCommittedRecord(const CE: ContestExchange): boolean;
procedure CompleteCallsign;
function GetRealVirtualKey(var Key: integer): Byte;
procedure Escape_proc;
function GetCPU: int64;
function TuneOnFreqFromCallWindow: boolean;
procedure ReturnInCQOpMode;
procedure ReturnInSAPOpMode;
function Send_DE: boolean;
procedure SendB4;
// procedure ProcessKeyDownTerm; // 4.46.2
function TryLogContact: boolean;
procedure SpaceBarProc;
procedure SpaceBarProc2;

procedure FindAndSaveRectOfAllWindows;
function TryKillAutoCQ: boolean;
procedure RunAutoCQ;

procedure FlashCallWindow;
procedure ProcessCommandLine;
procedure PutCallToCallWindow(Call: CallString);
procedure SetColumnsWidth;
procedure ExecuteConfigurationFile(const f: AnsiString);

const
  (* THE LOG PANE'S HEIGHT IN ROWS, now that ROW COUNT is retired
    (2026-11-21). MINIMUM is the fewest the window may be dragged down to --
    NY4I's three -- and so its MinHeight. START is what CreateMainWindow
    builds the window at: five rows, the old ROW COUNT default. FIRST_RUN is
    how tall a window with no saved size opens: twelve rows. After that the
    saved window position decides. DEFINED in uMainLayout, with the
    arithmetic that uses them (2026-11-21). *)
  MAIN_LOG_MINIMUM_ROWS   = uMainLayout.MAIN_LOG_MINIMUM_ROWS;
  MAIN_LOG_START_ROWS     = uMainLayout.MAIN_LOG_START_ROWS;
  MAIN_LOG_FIRST_RUN_ROWS = uMainLayout.MAIN_LOG_FIRST_RUN_ROWS;

function MainLogHeightForRows(const aRows: integer): integer;

(* PUT EVERY CONTROL ON THE MAIN WINDOW WHERE SCALE aWS PUTS IT, WITH ITS FONT.

  CreateMainWindow CREATES the controls; this PLACES them: the three bands,
  the TWindows[] panels, the entry fields, the progress bars, the minitour
  row, the possible-call strip, the totals grid and the need strips, and
  every font that follows ws. The arithmetic is uMainLayout's, and every
  position is in the control's own band (plan stage e5).

  THE LOG IS NOT PLACED: it is alClient, and takes what the bands leave. So
  there is no log height to pass, and a taller or wider window needs no call
  here at all.

  IDEMPOTENT: a second call with the same aWS changes nothing, and a call with
  another aWS re-places and re-fonts every control that depends on it. It sets
  the scale globals (ws, MainWindowChildsWidth ...) first.

  IT DOES NOT SIZE THE WINDOW. Call MakeMainWindowResizeable FIRST: the bottom
  band is placed against the window's current client height, and a window
  that is not shown yet does not re-align its children when it is resized.
  Safe on a form that is never shown (the headless /EXPORT path builds one). *)
procedure LayOutMainWindow(const aWS: integer);

(* THE EXCHANGE ABOUT TO BE SENT, above the call field (issue 355): asks
  PostUnit.SessionSentExchangeDisplayText (the active contest's statement)
  and shows it, or hides the panel for ''. MAIN THREAD ONLY: from any other
  thread it returns. Its callers are the changes it follows: the serial
  (LOGWIND.DisplayNextQSONumber, which every serial change already calls),
  the band and mode (LOGWIND.DisplayBandMode), and a contest opening (the
  end of RestoreToolWindows). A station fact changed in Preferences shows at
  the next of those -- not yet at the save itself. RefreshSentExchangeFor is the same for a band and
  mode being displayed before the active globals move. *)
procedure RefreshSentExchange;
procedure RefreshSentExchangeFor(const aBand: BandType; const aMode: ModeType);

(* THE CONTEST TIME LEFT PANEL (issue 243; the rule is uContestTimeLeft's).
  SetUpContestTimeLeft runs once a contest and its log are open (the end of
  RestoreToolWindows): it shows the panel only for a contest whose schedule
  is ONE timed period.
  RefreshContestTimeLeft runs on OneSecondTick and writes the caption, the
  tooltip and the warning colours each only when it changed; the colours
  are also re-applied by RefreshMainWindowElementColors' sweep, which reads
  the same level, so a palette change never wipes a warning and the end of
  one restores the operator's colours. ApplyContestTimeLeftSetting is the SHOW CONTEST TIME
  LEFT effect (uSettingsEffects): it re-decides the panel's visibility from the
  setting and what set-up found, with no re-read of the log. MAIN THREAD ONLY:
  from any other thread all three return. *)
procedure SetUpContestTimeLeft;
procedure RefreshContestTimeLeft;
procedure ApplyContestTimeLeftSetting;

(* THE STANDING POTA REMINDER (issue 507): pnlParkReminder, row 6 of the top
  band under the totals grid, says what Ctrl-T does. Shown, with its caption,
  only where the open contest offers the park tools (OffersParkTools, the
  answer that also hides the park menu rows); otherwise hidden with no
  caption. Runs once a contest and its log are open (the end of
  RestoreToolWindows). MAIN THREAD ONLY: from any other thread it returns. *)
procedure SetUpParkReminder;

(* THE MINITOUR ROW, FROM MINITOUR DURATION (issue 484): shown or hidden, the
  quick-command panel narrowed or widened to make room (PlaceBottomBand), and
  the bar drawn at the current minute (LOGWIND.DisplayTourDuration). The
  startup's and the setting's effect (uSettingsEffects) -- one routine, so a
  duration set at startup and one set while the program runs are drawn the
  same. NEVER clears a sheet: that is the minute tick's. Safe before the window
  exists; MAIN THREAD ONLY, from any other thread it returns. *)
procedure ApplyMinitourSetting;

(* THE BOTTOM BAND'S CONTROLS, STRETCHED ACROSS aBandWidth (uMainLayout.StretchX):
  the TWindows[] panels of that band, the entry fields, the progress bars, the
  minitour row and the auto-send arrow. BOUNDS ONLY -- no font is changed, so it
  is cheap enough for a resize that does not change ws (uMainForm.
  RescaleToClient). LayOutMainWindow calls it after its fonts. At aBandWidth =
  LayoutWidth(aWS) every bound is the unstretched one. *)
procedure PlaceBottomBand(const aWS, aBandWidth: integer);

function CheckCommandInCallsignWindow(const aCommand: string): boolean;
procedure ClearMultSheet_CtrlC;
procedure tClearMultSheet;
procedure ReCalculateHourDisplay;
procedure SetRemMultsColumnWidth;
procedure CheckInactiveRigCallingCQ;
procedure tAltI;
procedure tr4w_alt_n_transmit_frequency;
procedure TransmitOnTypedFrequency(Freq: integer);
procedure tr4w_toggle_sidetone;
procedure tClearDupesheet_Ctrl_K;
procedure tClearDupesheet;
procedure tr4w_add_note_in_log;
procedure tr4w_log_qso_without_cw;
(* THE UDP "lookupinfo" BROADCAST FOR A CALL THE OPERATOR IS LOOKING AT (issue
  49), sent every time it is called. A band-map click calls it: a click is a new
  look. Everything else goes through BroadcastLookupForAcceptedCall. Does
  nothing when the lookup stream is off. *)
procedure BroadcastLookupForCall(const aCall: CallString);
(* THE CALL WAS ACCEPTED -- Enter, F1 in S&P, or Space (issue 573). Sends the
  lookup unless the call in the window already had one, from here or from a
  spot click: ONE FOR EACH ATTEMPT, because a QSO recorder starts at it. *)
procedure BroadcastLookupForAcceptedCall(const aCall: CallString);
(* The call window was emptied: the next call is a new station. *)
procedure ForgetBroadcastLookup;
(* THE MAIN WINDOW'S NATIVE HANDLE, derived, never cached.

  For the handful of Windows-only APIs that take one -- DWM, HtmlHelp, MAPI
  and MMTTY -- and for nothing else. Everything that merely wants to parent,
  own, show or address a window has an LCL form to do it with.

  Answers 0 before the form exists, which is what every caller's guard already
  tested tr4whandle for. *)
function MainWindowHandle: THandle;

procedure tr4w_ShutDown;
procedure CallWindowChange;
(* AUTO-SEND IS OF THE CALL IN THE FIELD, so it ends with it. *)
procedure EndAutoSendOfTheCall;
procedure ExchangeWindowChange;
procedure ShowParkAtCaret;
procedure CreateFonts;
//procedure CreateMWFonts;
function MainFontCellHeight: integer;
procedure ApplyMainFontTo(aFont: TFont);
(* THE MAIN WINDOW'S SCALE STEP, ws, AND THE CLIENT WIDTH IT GIVES (46 * ws).
  Stated once: SetWindowSize assigns ws and MainWindowChildsWidth from these,
  and the status strip sizes its font from the width before SetWindowSize has
  run (uMainForm.ApplyStatusStripFont, called when the form streams). *)
function MainWindowScale: integer;
function MainWindowLayoutWidth: integer;

var
  (* THE MAIN WINDOW'S SCALE AS THE WINDOW LAYOUT SAVED IT (plan stage e4):
    LoadWindowLayoutFromJSON sets it, MainWindowScale reads it. 0 when the
    file states none. *)
  SavedMainWindowScale: integer = 0;

(* Set by a start with no saved window layout; PlaceFirstRunFunctionKeys
  clears it. *)
  GPlaceKeysUnderMainWindow: boolean = False;

//function DrawEdit(lParam: lParam; wParam: wParam): Cardinal;
procedure ProcessMenu(menuID: integer);
procedure ProcessTAB(lowparam: Word);
procedure ProcessReturn;
procedure CreateMainWindow;
procedure CallWindowKeyDownProc(wParam: integer);
(* Whether a call-window keystroke made while CW auto-send is running is
  CW TEXT, to be keyed now, or a call-window COMMAND that must not be keyed.
  The commands are the start-sending-now key and the three possible-call
  keys (issue 258); see the body. *)
function AutoSendKeysCallWindowKey(aKey: Char): boolean;
procedure CallWindowKeyUpProc;
procedure ExchangeWindowKeyDownProc(wParam: integer);
procedure RepeatLastCWMessage;
{ Re-title the radio panels from whatever radio is now in each slot. Call after
  anything that repoints a slot -- activating a profile, or changing the radio
  in the CAT dialog. Safe when a panel is closed. }
procedure RefreshRadioWindowCaptions;

(* THE NAME A RADIO SLOT'S WINDOWS CARRY -- "Radio 1 K4D-278" -- for the radio
   panel and its panadapter alike (aSlot 2 is Radio 2, anything else Radio 1).
   One routine, because the two windows built it in two copies. *)
function RadioWindowTitle(const aSlot: integer): string;

(* SET A MENU ITEM'S ENABLED / CHECKED / CAPTION BY COMMAND ID, or do nothing
  if the menu has no such row.

  These replace CheckMenuItem / EnableMenuItem / ModifyMenu on the menu HANDLE.
  MenuItemById answers nil for an id the menu does not contain, and that is an
  ORDINARY outcome here -- the POTA rows are hidden outside a POTA contest, and
  the window menu is asked about ids a given build may not have. Reaching a nil
  would be an access violation inside a menu handler, so the guard lives in one
  place rather than at twenty call sites. *)
procedure SetMenuEnabled(const aId: word; const aEnabled: boolean);
procedure SetMenuChecked(const aId: word; const aChecked: boolean);
procedure SetMenuCaption(const aId: word; const aText: string);

{ The item's caption, or '' when the menu has no such row. }
function MenuCaption(const aId: word): string;

(* aTakeFocusBack: hand the keyboard back to the main window once the tool
  window is shown -- what every menu and keyboard path wants. The start-up
  restore passes False and focuses the call window ONCE when the last window
  is up (issue 219: one focus hand-back per window was half the flashing). *)
procedure OpenTR4WWindow(ID: WindowsType; aTakeFocusBack: boolean = True);
procedure OpenOtherWindows;
procedure CloseTR4WWindow(ID: WindowsType);

{ CLOSE A WINDOW FROM OUTSIDE IT -- the door for anything that is not the
  window's own OnClose.

  CloseTR4WWindow is the PRIMITIVE: it destroys the handle and updates the
  table, and a form's OnClose is expected to have already decided to hide.
  Calling it on an LCL form that is still Visible destroys the handle behind
  the framework's back, and the widget set simply RECREATES it -- the window
  does not go away, and WndHandle is left 0, so the next request opens it
  again. That is the caNone failure reached through a different door, and it is
  why the Windows-menu entry and the accelerator would not close the Stations
  window (NY4I, bench queue). Measured 2026-08-26: open -> 11 windows, command
  again -> still 11.

  So: if this ID is an LCL form, ask the FORM to close. Its OnClose sets
  caHide and calls CloseTR4WWindow itself. }
procedure RequestCloseTR4WWindow(ID: WindowsType);

procedure SetOpMode(OperationMode: OpModeType);

{ Push the entry fields' colours into the controls.  Cheap and idempotent; call
  it after anything that changes either the palette or the operating mode. }
procedure RefreshEntryFieldColors;

{ The same, for the main window's own elements -- including the five whose
  colour depends on live state.  See the implementation. }
procedure RefreshMainWindowElementColors;

(* The entry area's log status panel: see the implementation. *)
procedure RefreshEntryStatus;

{ See the implementation: the one rule both the sweep and uStateBridge use. }
function WSJTXIndicatorBack: tr4wColors;

{ The PTT indicator's background -- the sweep's one rule for it, named so a
  test can ask it.  See the implementation. }
function PTTIndicatorBack: tr4wColors;
(* ...and its text: white on radio one's red, the element's own otherwise. *)
function PTTIndicatorFore: tr4wColors;

(* aKeypadDigit is the numeric-keypad digit that sent Key, or -1 for every
  other caller: a keypad key that sends an EMPTY memory says so on the notice
  line, once per press (issue #429). A real function key stays quiet. *)
procedure ProcessFuntionKeys(Key: integer; aKeypadDigit: integer = -1);
procedure CreateDirectoryIfNotExist;
procedure CheckAndSetInitialExchangeCursorPos;
procedure ClearInfoWindows;
function Get_Ctl_Code(nr: integer): Cardinal;
procedure DebugMsg(s: string); // ny4i
function IsCWByCATActive(theRadio: RadioPtr): boolean; overload;
// ny4i Issue # 111
function IsCWByCATActive: boolean; overload; // ny4i Issue # 111

// ADIFDateStringToQSOTime, ADIFTimeStringToQSOTime moved to uADIF.pas (Issue #887).
function DigitsIn(n: smallInt): byte;
function GetModeFromExtendedMode(extMode: ExtendedModeType): ModeType;

(* The submode of a contact being logged, unless it has one (WSJT-X states its
  own): the radio's, when the radio is in the contact's mode, and otherwise the
  answer for the mode the program shows (issue 582). A radio that has gone
  keeps its last mode, so that one is not taken for a mode set by hand since. *)
procedure StateSubmode(var aQso: ContestExchange; aRadioSubmode: ExtendedModeType);

(* aPreParsed (2026-11-25, NY4I: "we should parse the adif record into the qso
   record properly regardless of the contest"): RData was already filled from
   an ADIF record by MainUnit.ReadADIFRecord and the contest's ApplyADIFImport
   (uInboundQso -- WSJT-X, the N1MM listener), and those fields are the QSO.
   Nothing that reads TEXT runs: no blank-exchange exit, no on-deck or
   corrected call, no sent RST from the text, no clearing of QTHString, no
   ProcessExchange, and ExchString is left as the record had it. Everything
   else runs as for a typed entry: the log and call checks, band, mode,
   frequency, the sent serial, the report defaults for a report of 0, the
   country, the DX QTH and prefix, and the QSO's points. ExchangeString is
   then only logged. *)
function ParametersOkay(Call: CallString;
  ExchangeString: Str160 {CallString};
  Band: BandType;
  Mode: ModeType;
  Freq: LONGINT;
  var RData: ContestExchange;
  aPreParsed: boolean = False): boolean;

(* ENTER IN CQ MODE ON AN EMPTY EXCHANGE: SAY SO? (issue 292)  True only for a
   SECOND Enter -- the call and the exchange were both already sent when this
   Enter arrived -- with the exchange still empty (spaces count as empty) in a
   contest that does not accept a blank one.  The first Enter, and LOG WITH
   SINGLE ENTER's logging attempt on it, stay silent: both reach ParametersOkay
   with an empty exchange as ordinary flow, as does the first Enter after CW
   auto-send has sent the call. *)
function EmptyExchangeEnterNeedsNotice(aCallSentBefore: boolean;
                                       aExchangeSentBefore: boolean;
                                       const aExchange: string;
                                       aContestAcceptsBlank: boolean): boolean;

(* ENTER IN CQ MODE ON A CALL THAT IS NOT ALL COPIED (issue 595): 'K6?' asks for
  the rest, and no exchange goes with it. Only while SEND PARTIAL CALL ONLY is
  on, and never once the exchange has been sent. *)
function EnterSendsPartialCallOnly(const aCall: string; aSettingOn: boolean;
                                   aCallSentBefore: boolean): boolean;

(* THAT SAME ENTER, PRESSED IN THE CALL WINDOW, IS NOT A REQUEST TO LOG: the
  operator came back to correct the call. True means take the cursor to the
  exchange window instead of complaining (NY4I, 2026-12-10). Never when the
  operator has asked to leave the cursor in the call window. *)
function EmptyExchangeEnterGoesBackToExchange(aNeedsNotice: boolean;
                                              aInCallWindow: boolean;
                                              aLeaveCursor: boolean): boolean;

(* IS THE EXCHANGE STILL THE PREFILL OF THE CALL THAT WAS SENT? The call has
  since been corrected, the exchange reads exactly what was prefilled for the
  old call (nothing at all included), and the new call would prefill something
  else. An exchange the operator typed or edited is never stale. *)
function ExchangePrefillIsStale(const aCallNow, aCallSent, aExchange,
                                aPrefillForSent, aPrefillForNow: string): boolean;

//procedure PossibleCallsProc(PCDRAWITEMSTRUCT: PDrawItemStruct);

procedure EditableLogWindowDblClick;
procedure tClearDupeInfoCall;
(* aReason: who is clearing, for the debug log line (a clear nobody could
  attribute is what the 2026-11-25 WSJT-X session left unexplained). *)
procedure tCleareCallWindow(const aReason: string = '');
procedure tCleareExchangeWindow;
procedure tSetExchWindInitExchangeEntry;
(* A CLICKED SPOT'S PARKS IN THE EXCHANGE -- issue 500. See the body. *)
procedure tSetExchWindSpotParks(const aCall, aComment: string; aCommentMayBeCut: boolean);
procedure HandleRepeatPOTAParks;
(* WHAT "REPEAT LAST LOCATION (2ND OP)" FILLS IN -- issue 510: True with
  aLocation, or False with the words for the operator in aRefusal. *)
function LocationToRepeat(out aLocation, aRefusal: string): boolean;
//function AddCallsignAndExchangeToInitialExchangesList(Call: CallString; InitialExchangeString: CallString): boolean;
//function FindStringInInitCallsignListBox(s: CallString; var Index: integer): boolean;

procedure tWinHelp(WindowHelpID: Byte);




procedure UpdateWindows;
(* True when every record was read and every changed one is in the log. False:
  nothing was written, the store has said why, and the stored points, dupes and
  multipliers may be out of date -- so nobody may be told them (issue 580). *)
function tUpdateLog(UpdAction: UpadateAction): boolean;
(* The per-QSO body of the rescore -- see the implementation. *)
procedure RecomputeQSOScoring(var aRX: ContestExchange); overload;
(* A STORED QSO, SCORED BY ITS OWN RECORDED STATION (log schema 3, stage 3) --
  the rescore's. The one-argument form scores by the session's station: a QSO
  being built now, as the contest matrix builds them. *)
procedure RecomputeQSOScoring(var aRX: ContestExchange;
                              const aMyFacts: TQsoMyFacts); overload;
(* The country lookup live entry and ADIF import both run on a new QSO --
  exported for the contest matrix, which builds a stored QSO the same way. *)
function ctyLocateCallStripRover(const Call: CallString; var QTH: QTHRecord): Boolean;
//procedure SelectFileOfFolder(Parent: HWND; FileName: PChar; Mask: PChar; SelectType: CFGType);

//procedure main(LogFileName: pchar; var CreatedReport: pchar; var ReLoadLog: boolean); stdcall external 'Plugins/tr4wSortLog.dll' name 'main';

(* EITHER radio is transmitting: SO2R can have the one that is not active keyed. *)
function AnyRadioTransmitting: boolean;
procedure PTTOn;
procedure PTTOff;
(* PTT ON A NAMED RADIO, for the CPU keyer (issue 546): a message can be keyed
  on the radio that is not active, and its PTT line goes with its key line. The
  ACTIVE radio takes PTTOn / PTTOff, unchanged. For the other one only the PTT
  LINE of its keyer port is raised -- this is CW keyed on its own line, and CAT
  PTT is never sent for that (issue #427) -- and an RX goes out only if a CAT TX
  is outstanding there. *)
procedure PTTOnFor(const aRadio: RadioPtr);
procedure PTTOffFor(const aRadio: RadioPtr);
(* TR4W holds this radio's PTT on: its line, or the WinKeyer's, or a CAT TX on a
  radio that cannot say itself whether it transmits (one that can is asked). *)
function PTTIsHeldOn(const aRadio: RadioPtr): boolean;

procedure ResetRadioPorts;

(* Tmain AND Ttr4wGetPlugin WERE HERE -- the ABI of the binary plug-in
  interface, deleted 2026-09-16 with the subsystem. They were the last
  PAnsiChar in this unit. *)

// TADIF_Fields enum moved to uADIF.pas (Issue #887).

var
  debugstr: string;
const
  CWByCATBufferTerminator = Chr(242);
  (* tAboutText WAS HERE -- the old MessageBox About text, with a
    compile-time translator credit behind an IFNDEF on LANG_ENG. Unreferenced since
    uAboutForm, which credits the translator at run time; deleted
    2026-10-16. *)
  // Radio1AsPchar : PChar = TC_RADIO1;
  // Radio2AsPchar : PChar = TC_RADIO2;

implementation

uses
{$IFDEF WINDOWS}
   (* FIRST, so every unit after it wins a name they share. Used QUALIFIED. *)
   jwawinuser,       // AllowSetForegroundWindow -- FPC's Windows unit lacks it
{$ENDIF}
   uDigitalEngine,   (* BeginDigitalGroup, EndDigitalGroup -- issue 464 *)
   uDrawnColors,     (* DrawnElement, DrawnFill -- light or dark, issue 408 *)
{$IFDEF LINUX}
   uDrawingDark,     (* DrawingDark *)
{$ENDIF}
   uMacAppearance,   (* FollowMacAppearance *)
   uSettingsModel,   // Settings -- where retired CFGCA rows live
   uOtherMessages,   // OtherMessageToSend -- the eight templates by mode (issue 464)
   uExchangeTokens,  (* CaretAfterWord -- the caret after a refused word *)
   uQTCSeries,      (* QTCRecordCounts, QTCSeriesHighWater -- LoadinLog *)
   Version,          (* TR4W_WEBSITE -- Help > Home Page *)
   uCategoryWindow,  (* CategoryOpeningWindow -- issue 201 *)
   uFreqTimeFormat,  (* FormatHourMinute, FormatFullTime -- ShowUTCClock *)
  uMoveLogsForm,  // MoveOlderLogs -- File > Move Older Logs (issue 499)
  uAppPaths,  // ContestDir, DownloadedDataFilePath, BackupDir -- where files live
   uAppTimers,   (* StartAppTimer / StopAppTimer -- LCL TTimers, not SetTimer *)
   uPlatformFonts,   (* MonospaceFontName -- the QSO number and the entry fields *)
  Menus,              // TMenuItem -- the menu is a TMainMenu now
   uCaptionText,      (* DisplayedText -- a window title is a menu row without its '&' *)
   uWindowTable,   { tr4w_WindowsArray, tWindowsExist -- moved out of VC/TF }
  { The SQLite shadow -- an IMPLEMENTATION-section use, so no interface
    cycle. It never raises and never blocks logging: see uLogStore. }
  uLogStore,
  uBackupCopyService, (* BackupCopyStop -- the backup destination's copier,
                        stopped before the log closes *)
  uPeriodicBackupService, (* PeriodicBackupStop -- the periodic backup's
                            worker, stopped before the copier (issue 350) *)
  uCallbookFactory,   (* CallbookLookupsShutdown -- no late reply at exit *)
  uLogEditForm,      // View / Edit Log -- an LCL virtual list now; also
                      // SaveLogEditLayout, see SaveTR4WPOSFILE
  uContestFileKind,   // ClassifyContestFile -- File > Open Log's plan
  uOpenLogRelaunch,   (* File > Open Log: the refusal, the child's arguments, the
                        one-shot relaunch tr4w_ShutDown starts (issue 218) *)
  uNewContestForm,    (* TNewContestChoice, ncmSwitchContest -- Open Log's dialog (issue 228) *)
  uNewContest,        (* RunNewContestDialog -- the startup dialog, reused (issue 228) *)
  uCallStation,        (* the station of an imported file's callsign (issue 604) *)
  uOpenLogExchange,    (* ReceivedExchangeChoiceNow, RecordOpenLogExchange *)
  uNewContestCommands, (* Save/ClearNewContestChoices -- a new contest's hand-off *)
  uRoverForm,         (* ShowRoverDialog -- the ROVER command, issues 133 and 87 *)
  uRoverState,        (* RovingCall -- the call on the air while roving *)
  (* Which store a log READ comes from -- step B4.  Its implementation
     uses this unit back, which is legal: both edges are
     implementation-section. *)
  uLogSource,
  (* ~~uContestSession~~ stood here for SetColumnsWidth's reads of the
     session's exchange shape, its last in this unit; the Sweepstakes
     columns ask the field list now (M11 S9e part 1). *)
  (* ExchangeFieldsShowPrecedenceColumn / ...ShowCheckColumn. *)
  uExchangeFields,
  uEntryStatus,       (* EntryStatusKind -- the entry area's log status, RefreshEntryStatus *)
{$IF tDebugMode}
  // uDocumentation,
{$IFEND}

// FMX is Delphi-only.  Under FPC the LCL is the intended replacement (proven on
// the bench: an LCL form runs inside TR4W's own GetMessage loop, and TThread.Queue
// drains), but that port is not done, and blocking every other unit on it would
// mean never finding out whether the CONTEST ENGINE works under FPC.  Excluded
// here so the FPC build can be built and tested; the three commands below are
// simply unavailable in it.  This guard comes OUT with the LCL port.
  uUDPBroadcastConfig, // TUDPStream / usLookup
  uPanelUpdate,     // ForgetPanel -- see CloseTR4WWindow
  uUDPBroadcaster,  // Enabled() -- the broadcaster owns the enable rule
  Dialogs,             // QuestionDlg -- the HWND-free YesOrNo, see below
  uMainForm,
  uMainGrids,          // PositionMainGrids -- LayOutMainWindow places the grids
  uMinitour,           // MinitourRowShown -- the minitour row (issue 484)
  uAboutForm,   // ShowAboutBox -- the designed About box        // the main window IS
  uBandMapForm,        // CreateTR4WBandMapWindow -- the band map tool window
  uCrashLog,           // LogCaughtException, OnMainThread
  uStateBridge,        // InstallStateBridge -- the domain/UI crossing
  uMainThreadWork,     // mtMainWindowElementColors
  uStationsForm,       // CreateTR4WStationsWindow -- the stations tool window
  uTelnetForm,         // CreateTR4WTelnetWindow -- the DX cluster tool window
  uDupeSheetForm,      // CreateTR4WDupeSheetWindow -- both dupe sheets
  uMasterForm,             // CreateTR4WMasterWindow -- the SCP window
  uPostScoresForm,         // CreateTR4WPostScoresWindow
  uHamScoreForm,           // CreateTR4WHamScoreWindow
  uExternalLoggersStatusForm, // CreateTR4WExternalLoggersWindow
  uRotatorForm,               // CreateTR4WRotatorWindow
  uDigitalForm,               // CreateTR4WDigitalWindow (issue 460)
  uYCCCBoxForm,               // CreateTR4WYCCCBoxWindow
  uStatisticsForm,            // CreateTR4WStatisticsWindow (issue 184)
  uOperatorStats,             // CountOperatorOf -- LoadinLog (issue 184)
  uDigitalProgramLaunch,      // StopDigitalProgramIfOwned -- the program TR4W started comes down at exit
  uRotatorControl,           // RotatorPathHeading
  uVerificationForm,       // ShowVerificationChecks -- Tools menu
  uMissingSubmode,         // SubmodeFromRadio; FillMissingSubmode -- a contact the radio gave no submode
  uHowDoIForm,             // ShowHowDoI -- Help menu, issue 396
  uSupportBundleForm,      // ShowSupportBundle -- Help menu, 2026-12-15
  uSetupWizardForm,        // ShowSetupWizard -- Tools menu
  uContestValuesForm,  // ShowContestValues -- Tools menu, plan 2.4 (issues 223, 241, 401, 418)
   uSentExchangeForm,   (* OpenSentExchangeWindow -- issue 594 *)
  uContestValues,      // OperatorCallProblem -- ApplyOperatorLogin's check
  uOperatorSwap,       // PreviousOperatorAfterLogin, SwapOperatorTarget -- issue 508
  uIntercomForm,           // CreateTR4WIntercomWindow
  uRadioPanelForm,         // CreateTR4WRadioPanelWindow -- both radios
  uNetworkForm,            // CreateTR4WNetworkWindow
  uServerLogForm,          // ShowServerLogSync -- Net > Synchronize with the server
  uRemMultsForm,      // CreateTR4WRemMultsWindow -- all five mult windows
  uFunctionKeysForm,   // CreateTR4WFunctionKeysWindow -- the first LCL tool window a TForm now -- CreateTR4WMainForm
  uADIFRecords,     // SplitADIFRecords -- the ADIF import
  uFileText,        // ReadAllTextUTF8 -- the same
  uProgressForm,    // ShowProgress -- the ADIF import
  uPrefsForm,       // the PREF command -- the radio Preferences window
  uTCIServer,       // the TCI server, stopped in tr4w_ShutDown
  uRadioPolling,
  uRadioRegistry,   // the rc* capability members (re-exported for using units)
  uHamScore,        // Issue #783 -- HamScoreResyncFromScratch (Tools menu)
  LogCfg,
  LogCW,
  uCWKeyerBase,     // ActiveCWKeyer -- autosend routing (B2)
  uCT1BOH,
  CfgCmd,
  CFGDEF,
  // Country9,
  FCONTEST,
  uPOTAParks,
  uPOTAReference,   (* POTAParksInComment *)
  uPOTAParkChoice,  (* TypedParkAt *)
  uReceivedParks,   (* ReceivedQTHText -- the log grid's QTH column; RepeatedLocationText *)
  uPendingCounties,
  uCountyLegs,      (* CountyLegOf, PerQSOExchString, ExpandImportedCounties *)
  uCTYUpdate,
  uTRMasterUpdate,  // Download TRMASTER.DTA (Super Check Partial)
  uCallHistoryDownload, // Help -> Download call history for this contest
  ExtCtrls,          // TTimer -- the window-layout autosave
  DateUtils,          // MilliSecondsBetween -- the start-up timing
  uLogSearchForm,     // SaveLogSearchLayout -- not a tw_ window, see SaveTR4WPOSFILE
  uWindowLayoutStore, // the window layout, keyed by name
  uTR4WConfigFile,   // TR4WConfigFileName / Save- LoadWindowLayout
  uLCLFormHelpers,   (* ColumnWidthsPending / FlushColumnWidths -- the grid
                        column widths ride the layout autosave (issue 234) *)
  uAltDragMove,      // EnableAltDragMove -- NO CAPTION's way to move a window
  uWindowSnap,       // SavedWindowSizeIsPlausible -- OpenTR4WWindow (issue 492)
  uWSJTXState,       // the state the WSJT-X indicator paints from
  uN1MMLogListener,  // N1MMLogListenerShutdown -- issue 45
  uRadioState,      // KeyedRadio -- the PTT indicator's color (issue 549)
  uTXInhibitView,    // NoteTransmitStarting / NoteTransmitEnded -- trigger 1
  uLogNote,          // NoteText / SetNoteText -- a note's text, spelled once
  uPanadapterForm,   // it is not a tw_ window, so it saves its own row
  uContestRegistry,  // ContestIdentity -- the contest's calendar ids, M1; ContestId, the handle (Q108 S2)
  uContestBase,      // QSOCountsTowardTotals -- which records the loader counts, M6
  uContestFactory,   // ActiveContest -- the rescore's one lookup per QSO, M11 S4
  uScoreTotals,      // AddLoggedQSO -- the bonus view, kept with the totals, M6
  uSpotAge,          (* UTCNow -- the clock the contest countdown reads, issue 243 *)
  uContestSchedule,  (* TContestSchedule -- TryTimedSchedule's answer *)
  uContestTimeLeft,  (* DecideContestTimeLeft -- the CONTEST TIME LEFT panel, issue 243 *)
  uRemMultWorkState; (* ReadableTextOn -- the text colour on a time-left warning *)




// GetCPU -- a monotonic high-resolution counter for the debug timing readout.
//
// Was `db 0fh,31h`, i.e. a raw RDTSC opcode emitted as bytes. Two problems with
// that beyond not assembling on a 64-bit compiler: the timestamp counter is
// per-core, so a thread migrating between cores can read it going BACKWARDS,
// and its tick rate is not a documented constant on modern CPUs.
//
// QueryPerformanceCounter is the supported replacement, is monotonic across
// cores, and is what every other timing site in this program already uses. The
// UNIT changes from CPU cycles to QPC ticks, which affects nothing: the only
// compiled caller displays the delta across a block that is itself inside a
// {$IF tDebugMode} switch, and the LOGK1EA caller is inside the same one. Both
// compile out of every shipping build.
//
// (These are // comments deliberately: a {$IF ...} directive inside a { } block
// comment ends that comment at its own closing brace, which is exactly how the
// first version of this note failed to compile.)

function GetCPU: int64;
begin
  (* GetTickCount64, not Windows.QueryPerformanceCounter.

    THE UNIT CHANGES AND THE NAME NO LONGER FITS. This was CPU cycles (a raw
    RDTSC), then QPC ticks, and it is MILLISECONDS now. Both remaining callers
    are inside {$IF tDebugMode} and one of them has its arithmetic commented
    out, so nothing in a shipping build reads either the value or its
    resolution -- which is the only reason a coarser clock is acceptable here.

    IF SUB-MILLISECOND TIMING IS EVER NEEDED, this is not the function to
    stretch: the assessment of per-platform high-resolution timers, EpikTimer
    included, is in docs/PLATFORM_CLOCK_ABSTRACTION.md part 2. The CW element
    clock in LOGK1EA is the caller that would want it, and it already says in
    its own comment that its off-Windows arm will not key a contest.

    Monotonic on every platform FPC targets, which the original RDTSC was not:
    the timestamp counter is per-core, so a thread migrating between cores
    could read it going backwards. *)
  Result := int64(GetTickCount64);
end;

(* MOVED TO uHostName ON 2026-09-07 -- see that unit for why it is a unit.

  In short: there is no portable RTL call for a host name (Windows has
  GetComputerNameW, Unix has unix.pp's GetHostName, and neither compiles on the
  other), so a conditional is unavoidable. What was avoidable was having it in
  the middle of this file. Its two callers -- the HamScore XML in LOGSUBS2 and
  the PSTRotator XML in uRadioPolling -- now use uHostName.LocalComputerName
  directly. *)

// Logs additional QSO records when the operator entered multiple counties in a
// single exchange.  The parser (ProcessRSTAndDomesticQTHExchange) places extras
// onto uPendingCounties's queue; this procedure drains it and writes one extra
// QSO per queued county.  (Several POTA parks are ONE record since issue 399.)
//
// Kept in its own procedure rather than inlined into TryLogContact so the
// extra ReceivedData accesses do not push TryLogContact past the threshold
// where Delphi 7 pins @ReceivedData into ESI as an optimization (an
// optimization that interacts badly with the calls in this drain logic and
// produced an AV at TryLogContact's later @ReceivedData accesses).
//
// Issue #885 (county lines).

(* TRUE WHEN THE LAST ENTER'S QSO WAS NOT SAVED -- 2026-11-18, NY4I's full D:
  drive. Set by TryLogContact: True when the exchange was good (ParametersOkay
  passed) and the log would not take the QSO (LogContact answered False).
  The CQ Enter path reads it and then does NOTHING more: the call and exchange
  stay as typed, and the reason stays on the status line. The S&P path does
  nothing after TryLogContact in any case. A refused EXCHANGE is not
  this -- it leaves the flag False and keeps its old path. *)
var
  QSOSaveRefused: boolean = False;

(* THE ENTRY AREA'S LOG STATUS -- the UI refresh proposal's save feedback
  (uEntryStatus, 2026-11-22). GEntryRefusalShown is NOT QSOSaveRefused: that
  one is reset at every Enter and read by the Enter paths; this one says the
  refusal is still on screen, and only a saved contact or a discarded entry
  (both fields blank) ends it -- an unrelated notice never does.

  RefreshEntryStatus asks the store whether the log is read-only and puts the
  answer in pnlEntryStatus. MAIN THREAD ONLY: a call from any other thread
  returns, because the store's own failure (Disable) can run off it and must
  not write a control. Its callers: TryLogContact (both outcomes), the two
  field clears (a discard), and the end of RestoreToolWindows (a log opened
  read-only). It never reports success: a save hides the panel, and the grid's
  new row is the confirmation. *)
var
  GEntryRefusalShown: boolean = False;

(* THE OPERATOR LOGGED IN BEFORE THE CURRENT ONE (issue 508), '' until the
  first login that changes the call. Written ONLY in ApplyOperatorLogin; read
  by the swap command (menu_swap_operator). Not saved: a restart starts with
  nobody to swap back to, and the swap opens the login prompt. *)
var
  GPreviousOperator: string = '';

procedure RefreshEntryStatus;
var
   callText, exchangeText, reason, condition: string;
   kind: TEntryStatusKind;
begin
   if not OnMainThread then
      begin
      Exit;
      end;

   callText := '';
   exchangeText := '';
   if TR4WCallEdit <> nil then
      begin
      callText := string(TR4WCallEdit.Text);
      end;
   if TR4WExchangeEdit <> nil then
      begin
      exchangeText := string(TR4WExchangeEdit.Text);
      end;
   GEntryRefusalShown := RefusalStillShown(GEntryRefusalShown, callText, exchangeText);

   kind := EntryStatusKind(GEntryRefusalShown, LogStoreIsReadOnly);
   condition := EntryLogCondition(LogStoreIsReadOnly, LogStoreIsUnavailable);
   reason := '';
   if kind <> eskNone then
      begin
      reason := LogStoreNotSavedText;
      end;
   ShowEntryStatus(kind, EntryStatusCaption(kind, condition),
                   EntryStatusText(kind, condition, reason));
end;

procedure RefreshSentExchangeFor(const aBand: BandType; const aMode: ModeType);
begin
   if not OnMainThread then
      begin
      Exit;
      end;
   ShowSentExchange(SessionSentExchangeDisplayText(aMode, aBand));
end;

procedure RefreshSentExchange;
begin
   RefreshSentExchangeFor(ActiveBand, ActiveMode);
end;

var
   (* THE CONTEST TIME LEFT PANEL'S SESSION STATE, set once by
     SetUpContestTimeLeft. GContestTimeLeftCounts: the open contest's
     schedule is one timed period, so the panel is shown and the tick has
     work; False until set-up (a tick before the contest and its log are open
     draws nothing) and for every other contest (the tick returns at once).
     Open Log is a restart (issue 218), so one contest per process. *)
   GContestTimeLeftCounts: boolean = False;
   (* THE WARNING LEVEL THE PANEL WEARS NOW (uContestTimeLeft decides it).
     Read by RefreshMainWindowElementColors' sweep as well as written by the
     tick, so the sweep never wipes a warning and ctwNone falls back to the
     operator's TWindows[] colours. *)
   GContestTimeLeftWarning: TContestTimeLeftWarning = ctwNone;

(* THE PANEL'S COLOURS FOR A WARNING LEVEL. ctwNone: the operator's own
  (Preferences > Colors, TWindows[]). Amber is the palette's ORANGE and red
  the operator's ALERT COLOR (red by default); the text on either is black
  or white, whichever reads (ReadableTextOn, at least 4.5:1). ColorToRGB
  first: a system colour is an index, not RGB. *)
procedure ContestTimeLeftColors(const aWarning: TContestTimeLeftWarning;
                                out aBack, aFore: TColor);
begin
   case aWarning of
      ctwAmber:
         begin
         aBack := DrawnFill(trOrange);
         aFore := TColor(uRemMultWorkState.ReadableTextOn(ColorToRGB(aBack)));
         end;
      ctwRed:
         begin
         aBack := DrawnAlertFill;
         aFore := TColor(uRemMultWorkState.ReadableTextOn(ColorToRGB(aBack)));
         end;
      else
         begin
         DrawnElement(mweContestTimeLeft, aBack, aFore);
         end;
   end;
end;

procedure ApplyContestTimeLeftColors;
var
   back: TColor;
   fore: TColor;
begin
   ContestTimeLeftColors(GContestTimeLeftWarning, back, fore);
   SetElementColors(mweContestTimeLeft, back, fore);
end;

(* THE TOOLTIP, written only when it changed; ShowHint is set here because
  the panel's .lfm block belongs to tools/gen_main_elements.py, which does
  not keep a ShowHint. *)
procedure SetContestTimeLeftHint(const aHint: string);
var
   hint: TTranslateString;   (* the type of TControl.Hint, so no conversion *)
begin
   if (TR4WMainForm = nil) or (TR4WMainForm.pnlContestTimeLeft = nil) then
      begin
      Exit;
      end;
   hint := LclText(aHint);
   if TR4WMainForm.pnlContestTimeLeft.Hint <> hint then
      begin
      TR4WMainForm.pnlContestTimeLeft.Hint := hint;
      end;
   if not TR4WMainForm.pnlContestTimeLeft.ShowHint then
      begin
      TR4WMainForm.pnlContestTimeLeft.ShowHint := True;
      end;
end;

(* BLANK TEXT, NO TOOLTIP AND THE OPERATOR'S COLOURS, written whatever the
  cached level says: set-up and the setting's effect do not trust it. *)
procedure ClearContestTimeLeftView;
begin
   SetElementText(mweContestTimeLeft, '');
   SetContestTimeLeftHint('');
   GContestTimeLeftWarning := ctwNone;
   ApplyContestTimeLeftColors;
end;

(* THE OPEN CONTEST'S SCHEDULE STRING, '' when there is no contest object. *)
function OpenContestSchedule: string;
var
   rules: TContestBase;
begin
   Result := '';
   rules := ActiveContest(Contest);
   if rules = nil then
      begin
      rules := ContestIdentity(Contest);
      end;
   if rules <> nil then
      begin
      Result := rules.Schedule;
      end;
end;

procedure SetUpContestTimeLeft;
var
   schedule: TContestSchedule;
   counts: boolean;
begin
   if not OnMainThread then
      begin
      Exit;
      end;

   counts := TryTimedSchedule(OpenContestSchedule, schedule);
   GContestTimeLeftCounts := counts;

   ClearContestTimeLeftView;
   ShowElement(mweContestTimeLeft,
               ContestTimeLeftPanelShown(Settings.MainWindow.ShowContestTimeLeft,
                                         counts));
   RefreshContestTimeLeft;
end;

procedure ApplyContestTimeLeftSetting;
begin
   if not OnMainThread then
      begin
      Exit;
      end;
   (* SAFE BEFORE SET-UP AND BEFORE THE WINDOW: GContestTimeLeftCounts is False
     until SetUpContestTimeLeft, so this hides (and set-up decides again), and
     ShowElement is a no-op while the panel does not exist. Clearing the text
     first means a panel shown again never flashes a stale countdown (or a
     stale warning colour); the refresh writes the current one at once. *)
   ClearContestTimeLeftView;
   ShowElement(mweContestTimeLeft,
               ContestTimeLeftPanelShown(Settings.MainWindow.ShowContestTimeLeft,
                                         GContestTimeLeftCounts));
   RefreshContestTimeLeft;
end;

procedure SetUpParkReminder;
var
   shown: boolean;
begin
   if not OnMainThread then
      begin
      Exit;
      end;

   shown := ContestIdentity(Contest).OffersParkTools;
   if shown then
      begin
      SetElementText(mweParkReminder, SParkRepeatReminder);
      end
   else
      begin
      SetElementText(mweParkReminder, '');
      end;
   ShowElement(mweParkReminder, shown);
end;

procedure ApplyMinitourSetting;
var
   shown: boolean;
begin
   if not OnMainThread then
      begin
      Exit;
      end;
   if TR4WMainForm = nil then
      begin
      (* A config read before the window: CreateMainWindow calls this once the
        controls exist. *)
      Exit;
      end;

   shown := MinitourRowShown(Settings.Contest.MinitourDuration);
   ShowTourRow(shown);
   (* THE QUICK-COMMAND PANEL'S WIDTH AND THE ROW'S PLACE, at the current scale
     and width: the routine every resize and layout ends with, so this cannot
     place the row differently from them. *)
   PlaceBottomBand(ws, MainClientWidth);
   DisplayTourDuration;
end;

procedure RefreshContestTimeLeft;
var
   seconds: integer;
   instant: TDateTime;
   show: TContestTimeLeftShow;
   warning: TContestTimeLeftWarning;
begin
   (* A HIDDEN PANEL HAS NO TICK WORK: the setting off means no schedule parse
     each second. *)
   if (not OnMainThread) or
      (not ContestTimeLeftPanelShown(Settings.MainWindow.ShowContestTimeLeft,
                                     GContestTimeLeftCounts)) then
      begin
      Exit;
      end;
   (* THE REAL UTC CLOCK, never the hand-log time: the countdown is about the
     contest on the air now (uContestTimeLeft's note). SetElementText asks the
     panel and writes only a changed caption; the tooltip is compared the
     same way; the colours are written only when the LEVEL changes. *)
   show := DecideContestTimeLeft(OpenContestSchedule, UTCNow, seconds, instant);
   SetElementText(mweContestTimeLeft, ContestTimeLeftText(show, seconds));
   SetContestTimeLeftHint(ContestTimeLeftHint(show, instant));
   warning := ContestTimeLeftWarning(show, seconds);
   if warning <> GContestTimeLeftWarning then
      begin
      GContestTimeLeftWarning := warning;
      ApplyContestTimeLeftColors;
      end;
end;

(* THE FURTHER LEGS OF ONE ENTER -- every queued park, every queued county,
  and a rover's copies from each further place -- logged with the first leg
  in ONE transaction, all of them or none (issue 348, plan commit 5; NY4I's
  rulings 1 and 5). Until then this was DrainPendingMultiQSORefs, one whole
  LogContact per leg, each its own commit and its own publication: a later
  leg the log refused left the earlier ones logged and sent, and the retyped
  entry logged them again under a new exchange id.

  Made once per Enter, BEFORE the submission: the queues are taken here (so
  the leg count is known), and each leg is BUILT by BuildLeg, which the
  submission calls just before it prepares that leg -- after every leg before
  it has been prepared and scored. That is the order the drain had, and it is
  load-bearing: a later leg's multiplier question must see the earlier legs
  on the sheets, or a second leg with the same call counts the country,
  prefix or zone again.

  THE LEGS, IN ORDER (as the drain logged them):
     1 .. C            the counties; each a copy of the leg before it, its
                       QTH and prefix key resolved again, ceClearDupeSheet
     C+1 ..            the rover's copies (RoverBoundaryLegs) of leg 0 and
                       of every county leg, one set per further place, each
                       with its own points
  A POTA contact with several parks has no legs: it is one record (issue 399). *)
type
   TEntryLegs = class
   private
      FCounties: array of string;
      FRoverPlaces: integer;
      FLeadsWithSerial: boolean;
      (* Made when the first rover copy is built, from the legs it copies. *)
      FRoverLegs: TRoverLegs;
   public
      (* Takes the parser's county queue; empty when there is no further
        leg. *)
      constructor Create;
      function ExtraLegCount: integer;
      procedure BuildLeg(aLeg: integer; var aLegs: array of ContestExchange);
   end;

constructor TEntryLegs.Create;
begin
  inherited Create;
  while HasPendingCounties do
     begin
     SetLength(FCounties, Length(FCounties) + 1);
     FCounties[High(FCounties)] := DequeuePendingCounty;
     end;
  FRoverPlaces := RoverState.Count;
  (* The contest is asked only for an entry of several legs, as the drain
     asked it. *)
  if ExtraLegCount > 0 then
     begin
     FLeadsWithSerial := ContestPerQSOExchangeLeadsWithSerial(ActiveContest(Contest));
     end;
end;

function TEntryLegs.ExtraLegCount: integer;
begin
  Result := Length(FCounties);
  (* RoverBoundaryLegs: one copy of each of leg 0 and the county legs per
    further place. *)
  if FRoverPlaces >= 2 then
     begin
     Result := Result + (FRoverPlaces - 1) * (1 + Length(FCounties));
     end;
end;

procedure TEntryLegs.BuildLeg(aLeg: integer; var aLegs: array of ContestExchange);
var
  TempRX : ContestExchange;
  (* A ROVER AT A BOUNDARY (issue 133): every QSO this entry logs from the
    first place, and the copies from each further place. *)
  logged: TRoverLegs;
  i: integer;
  firstRover: integer;
const
  firstCounty = 1;
begin
  firstRover := firstCounty + Length(FCounties);
  (* EVERY COUNTY LEG IS A COPY OF THE LEG BEFORE IT, as the drain's
     TempRX was: leg 0 first, and each leg after the one before it as it
     was logged. *)
  if aLeg < firstRover then
     begin
     TempRX := aLegs[aLeg - 1];
     end;
  if aLeg < firstRover then
     begin
     TempRX := CountyLegOf(TempRX, FCounties[aLeg - firstCounty], FLeadsWithSerial);
     // NumberSent is intentionally NOT incremented for county-line follow-up
     // records: per CQ Magazine guidance for the California QSO Party (and
     // other state QPs that combine serial numbers with county-line ops),
     // ALL legs of a single on-air exchange share the one transmitted serial
     // number.  Both records inherit it from the first.  The NEXT station's
     // serial moves by one, not by the number of legs (issue 28): it is
     // LOGEDIT.NextSerialToSend, the highest serial sent + 1 (Issue #954),
     // not a count of records.  Pinned by uTestAutomaticXQSO.
     aLegs[aLeg] := TempRX;
     Exit;
     end;

  (* A ROVER AT A BOUNDARY LOGS ONE QSO PER PLACE (issue 133; NY4I
    2026-11-18, the HQP rules: "Log such contacts as TWO contacts, one from
    each location"). Every QSO above went out from the first place
    (LogContact stamped it); each further place logs a copy of every one of
    them, its own place stamped, after them and with nothing in between, so
    the store files them in the entry's qso_set_id. The dupe question is
    asked of each copy as of any QSO: its key carries its place (D), so a
    place the station has not worked this call from is no dupe.

    The copies are made ONCE, when the first is built: leg 0 and every
    county leg are prepared and scored by then, as they were logged by
    then. *)
  if aLeg = firstRover then
     begin
     SetLength(logged, 1 + Length(FCounties));
     logged[0] := aLegs[0];
     for i := 0 to High(FCounties) do
        begin
        logged[1 + i] := aLegs[firstCounty + i];
        end;
     FRoverLegs := RoverBoundaryLegs(logged, RoverState);
     end;
  TempRX := FRoverLegs[aLeg - firstRover];
  (* ITS OWN POINTS: a copy of a leg that was a dupe from the first place
    carries 0, and from this place it may be new. LogContact zeroes it
    again if it is a dupe here. Worked out just before the copy is
    prepared, with every leg before it scored, as the drain did. *)
  CalculateQSOPoints(TempRX);
  aLegs[aLeg] := TempRX;
end;

// State-QP rover slash-in-call ("KG1S/MON"):
//
// The operator types a call with a /COUNTY suffix to indicate the rover's
// current county.  TR4W keeps the call AS-IS in the log (KG1S/MON) so the
// operator's intent is preserved end-to-end.  Cabrillo emits the literal
// KG1S/MON; ADIF emits the bare call in the standard <CALL> field plus the
// full form in a TR4W-specific <APP_TR4W_ROVERCALL> field (handled at
// export time in postunit.pas).
//
// At submit time (Enter, just before TryLogContact runs), if the operator
// has not already typed an exchange, move the county from the call's slash-
// suffix into the exchange field so the standard exchange parser sees a
// clean "MON" and produces the right multiplier / log row.  No keystroke-
// time interference — the operator can edit the call freely while typing.

// Detect a state-QP rover slash-in-call.  Returns True when:
//   - active exchange is a state-QP type
//   - CallWindowString contains a '/'
//   - the suffix validates as a domestic QTH (so /M, /P, /4 etc. are left
//     alone for other code paths to handle)
// On True, RoverCounty is populated with the validated county abbreviation.

// Wrap ctyLocateCall so a state-QP rover suffix (KG1S/MON) is stripped
// off the call before the country/zone lookup.  /M would otherwise be
// interpreted as a Great Britain prefix indicator, mislabeling the QSO
// with country=G.  The caller's Call value is unchanged; only the lookup
// uses the bare form.
//
// Falls through to plain ctyLocateCall behaviour when:
//   - active exchange is not a state-QP type
//   - the call has no '/'
//   - the suffix doesn't validate as a domestic QTH (e.g. /M, /P, /4)
//
// Used by ParametersOkay (live entry) and ParseADIFRecord at EOR (import).

(* THE ROVER STRIP, ON A CONTEST THE CALLER ALREADY HOLDS -- M11 S7,
  2026-10-14. Whether a /suffix may be a rover's county is the contest's
  answer (TContestBase.StripsRoverCountyFromCall); it was a test of the
  session's exchange shape (RSTDomesticQTH, RSTQTH, RSTDomesticOrDXQTH).

  THE SLASH IS TESTED FIRST, and aContest is asked only for a call that has
  one, so a caller with no contest in hand fetches one only for such a call
  (ctyLocateCallStripRover). nil is the classless DUMMYCONTEST, which
  strips nothing. The rescore and the ADIF record parse pass the contest
  they fetched for the same QSO. *)
function LocateCallStrippingRoverCounty(aContest: TContestBase;
                                        const Call: CallString;
                                        var QTH: QTHRecord): Boolean;
var
  LookupCall  : CallString;
  SlashPos    : Integer;
  ProbeRX     : ContestExchange;
  FoundQTH    : Boolean;
  ProbeSuffix : string;
begin
  LookupCall := Call;
  SlashPos := Pos('/', string(LookupCall));
  logger.Info('[ctyLocateCallStripRover] ENTER Call=[%s] SlashPos=%d',
              [string(Call), SlashPos]);
  if (SlashPos > 0) and ContestStripsRoverCountyFromCall(aContest) then
     begin
     ProbeRX.Clear;
     ProbeSuffix := UpperCase(
        Copy(string(LookupCall), SlashPos + 1,
             Length(string(LookupCall)) - SlashPos));
     ProbeRX.QTHString := ProbeSuffix;
     FoundQTH := FoundDomesticQTH(ProbeRX);
     logger.Info('[ctyLocateCallStripRover] suffix=[%s] FoundDomesticQTH=%s',
                 [ProbeSuffix, BoolToStr(FoundQTH, True)]);
     if FoundQTH then
        begin
        LookupCall := Copy(string(LookupCall), 1, SlashPos - 1);
        end;
     end
  else
     begin
     logger.Info('[ctyLocateCallStripRover] no slash, or no rover county in this contest: skipping strip', []);
     end;
  Result := ctyLocateCall(LookupCall, QTH);
  logger.Info('[ctyLocateCallStripRover] EXIT LookupCall=[%s] Result=%s CountryID=[%s] Prefix=[%s]',
              [string(LookupCall), BoolToStr(Result, True),
               string(QTH.CountryID), string(QTH.Prefix)]);
end;

(* THE ROVER STRIP FOR A CALLER WITH NO CONTEST IN HAND -- live entry, the
  ADIF import loop and the contest matrix. The open contest is fetched only
  for a call with a '/'; without one nothing asks it. *)
function ctyLocateCallStripRover(const Call: CallString; var QTH: QTHRecord): Boolean;
var
  contestRules: TContestBase;
begin
  contestRules := nil;
  if Pos('/', string(Call)) > 0 then
     begin
     contestRules := ActiveContest(Contest);
     end;
  Result := LocateCallStrippingRoverCounty(contestRules, Call, QTH);
end;

function DetectRoverSlashInCall(out RoverCounty: string): Boolean;
var
  CallStr  : string;
  SlashPos : Integer;
  ProbeRX  : ContestExchange;
begin
  Result := False;
  RoverCounty := '';

  CallStr := string(CallWindowString);
  SlashPos := Pos('/', CallStr);
  if SlashPos = 0 then
     begin
     Exit;
     end;

  (* THE CONTEST SAYS WHETHER A /SUFFIX MAY BE A ROVER'S COUNTY -- M11 S7
    (TContestBase.StripsRoverCountyFromCall); it was a test of the session's
    exchange shape, ahead of the slash. Asked only for a call with a '/'. *)
  if not ContestStripsRoverCountyFromCall(ActiveContest(Contest)) then
     begin
     Exit;
     end;

  RoverCounty := UpperCase(Copy(CallStr, SlashPos + 1, Length(CallStr) - SlashPos));
  if RoverCounty = '' then
     begin
     Exit;
     end;

  // Validate the suffix against the domestic-mults table using a scratch
  // ContestExchange so we don't disturb any global state.
  ProbeRX.Clear;
  ProbeRX.QTHString := RoverCounty;
  if not FoundDomesticQTH(ProbeRX) then
     begin
     Exit;  // /M, /P, /4 or any non-county suffix — leave alone
     end;

  Result := True;
end;

// When the operator hits Enter in the call window with a rover call
// ("KG1S/MON") and no exchange typed yet, copy the county from the call's
// slash-suffix into the exchange field and move focus there so the
// operator can confirm with another Enter to log.
//
// Called from the start of ReturnInCQOpMode / ReturnInSAPOpMode (the
// Enter-in-call-window handlers) — NOT from TryLogContact, which fires
// only when both call and exchange are filled.
//
// The call itself is left untouched: KG1S/MON is the operator's intent
// and survives through the log, Cabrillo, and the ADIF APP_TR4W_ROVERCALL
// field.

procedure PrefillExchangeFromRoverCallSuffix;
var
  RoverCounty : string;
begin
  if ExchangeWindowString <> '' then
     begin
     Exit;
     end;
  if not DetectRoverSlashInCall(RoverCounty) then
     begin
     Exit;
     end;
  ExchangeWindowString := RoverCounty;
  // The string() step is what Delphi was doing implicitly: PChar() of a
  // ShortString is not a legal cast, PChar() of a string expression is.
  SetEntryText(TR4WExchangeEdit, string(ExchangeWindowString));
  // Move focus to exchange.  The caller's existing focus-move logic only
  // fires when ExchangeWindowString is empty (which won't be true after
  // we just populated it), so we have to do it ourselves here.
  if not Settings.CallWindow.LeaveCursor then
     begin
     tExchangeWindowSetFocus;
     end;
end;

function TryLogContact: boolean;
var
  // Saved before ClearContestExchange wipes ReceivedData; passed to
  // SetPendingContactInfo so the WM_POTA_NEXT_PARK handler can restore
  // the call and pre-fill the exchange after the caller's window clears.
  SavedCall    : CallString;
  SavedRSTSent : Integer;
  (* The further legs of this Enter (issue 348), and whether all of it is in
     the log. *)
  entryLegs    : TEntryLegs;
  saved        : boolean;
begin
   Result := False;
   QSOSaveRefused := False;

   (* WHY DID ENTER DO NOTHING? -- instrumentation, 2026-09-03.

     ParametersOkay is the gate between pressing Enter and a QSO existing, and
     it refuses SILENTLY: TryLogContact returns False and the operator sees a
     log that simply did not grow. NY4I has been hitting exactly that and there
     was nothing anywhere in the log to say whether the keystroke arrived, or
     arrived and was refused.

     Both lines below are cheap and fire once per Enter, so they can stay --
     "the operator pressed Enter and no QSO appeared" is a question worth being
     able to answer from a log file rather than from a debugger. *)
   if logger <> nil then
      begin
      logger.Debug('[Log] Enter: call="%s" exch="%s" band=%d mode=%d',
                   [string(CallWindowString), string(ExchangeWindowString),
                    Ord(ActiveBand), Ord(ActiveMode)]);
      end;

   if ParametersOkay(CallWindowString, ExchangeWindowString, ActiveBand,
                     ActiveMode, ActiveRadioPtr.LastDisplayedFreq
                    {LastDisplayedFreq[ActiveRadio]},
                    ReceivedData) then
      begin
      ReceivedData.ceSearchAndPounce := OpMode = SearchAndPounceOpMode;
      ReceivedData.ceComputerID := Settings.Computer.Id;

    // Issue #889: when this is a multi-county entry, the parser has queued
    // additional counties and ParametersOkay just stamped
    // ReceivedData.ExchString with the COMBINED original input
    // (e.g. "57 PIN/HIL").  Rewrite to per-QSO form for the first QSO so
    // each ADIF SRX_STRING reflects only its own county.
      if HasPendingCounties then
         begin
         ReceivedData.ExchString :=
            PerQSOExchString(ContestPerQSOExchangeLeadsWithSerial(ActiveContest(Contest)),
                             ReceivedData);
         end;

      (* NOT SAVED: LEAVE EVERYTHING AS THE OPERATOR TYPED IT -- 2026-11-18.
         LogContact was a procedure, so a QSO the log refused (NY4I filled
         the D: drive) went on through everything below: the windows were
         cleared, so the typed QSO was gone, and ClearQuickDisplayText wiped
         the "not saved" line LogContact had just shown. Now nothing below
         runs: no further legs, no serial or timer, no ClearContestExchange,
         no clearing or refocusing of the call and exchange windows, no
         CleanUpDisplay, and NOTHING THAT TOUCHES THE STATUS LINE -- the
         reason LogContact put there, with its beep, stays. The parser's
         queues are emptied, so the next Enter parses the exchange afresh and
         queues each leg once.

         ONE ENTER, ONE TRANSACTION -- issue 348 (plan commit 5; NY4I's
         rulings 1 and 5). A county line or a rover's boundary
         are the further legs of THIS entry, written with it in one store
         call: all of them or none, nothing published unless all committed.
         Refused, the windows keep what the operator typed as for one QSO,
         and a retry is a new parse -- a new exchange id and fresh network
         sequences. One QSO with no further leg is exactly LogContact. *)
      saved := False;
      entryLegs := TEntryLegs.Create;
      try
         saved := LogEntry(ReceivedData, True, entryLegs.ExtraLegCount,
                           entryLegs.BuildLeg);
      finally
         entryLegs.Free;
      end;
      if not saved then
         begin
         QSOSaveRefused := True;
         ClearPendingCounties;
         (* Beside the entry, and kept there through unrelated notices until
           this contact is saved or discarded (uEntryStatus). The status line
           above is untouched. *)
         GEntryRefusalShown := True;
         RefreshEntryStatus;
         Exit;
         end;

      (* SAVED -- committed, so the refusal (if one was showing) is over; a
        read-only log that just recovered stops showing too. *)
      GEntryRefusalShown := False;
      RefreshEntryStatus;

    // Capture before ClearContestExchange zeroes out ReceivedData.
    // Needed for 2fer refill below.
      SavedCall    := ReceivedData.Callsign;
      SavedRSTSent := ReceivedData.RSTSent;

      tElapsedTimeFromLastQSO := GetTickCount64;
      UpdateWindows;
      (* NO ShowStationInformation HERE ANY MORE -- issue #100. It was meant to
        refresh the needs strips after the QSO, but StationInformationCall is
        only cleared at the end of this routine, so it exited at once from
        2020 (D7 e569269f) on. LogContact refreshes them itself now
        (RefreshNeedsAfterLoggedQSO). *)
      ClearContestExchange(ReceivedData);
      CallAlreadySent := False;
      ExchangeHasBeenSent := False;
      EditingCallsignSent := False;
      SeventyThreeMessageSent := False;
      EscapeDeletedCallEntry := CallWindowString;

      if (CallWindowString = DupeInfoCall) and 
         (CallWindowString <> Settings.My.Call)      then
      // n4af issue 158
         begin
         DupeInfoCallWindowState := diNone;
         TR4WMainForm.pnlDupeInfoCall.Caption := '';
         end;
    // showint(1);
      tCleareCallWindow('Escape');
    // showint(2);

      tCleareExchangeWindow;

      tCallWindowSetFocus;
      CleanUpDisplay;

    // A prior bad-exchange attempt (e.g. TC_IMPROPERARRLFIELDDAYCLASS) leaves
    // an error in the QuickCommand window on its own 30s flash timer.  Once a
    // corrected QSO is logged that error is stale, so clear it now.
      ClearQuickDisplayText;
    // AFTER that clear, or it would wipe it: "the log is writable again",
    // once, when this QSO is the first saved after a full disk (2026-11-18).
      LogStoreShowRecoveryNotice;

      Result := True;

      if OpMode = SearchAndPounceOpMode then
         begin
         SendSerialNumberChange(sntReserved);
         end;

      SendSerialNumberChange(sntFree);
      StationInformationCall := '';
    // Moved this to the very end of the process to log a contact. ny4i
      end;
end;

procedure ResetRadioPorts;
begin
  logger.info('Resetting radio ports');
  (* A CW message being keyed ends first, key and PTT down: a port it keys on
    may be the one closed below. *)
  EndCPUKeyerRun('the radio ports are being reset');
  // CheckAndInitializePorts_ForThisRadio -> SetUpRadioInterface handles stopping
  // the old polling thread, disconnecting, freeing, and recreating the radio object.
  ActiveRadioPtr.CheckAndInitializePorts_ForThisRadio;
  InActiveRadioPtr.CheckAndInitializePorts_ForThisRadio;
end;

// (The local pRadio was removed with B1 -- its only live use was the CW busy
//  predicate, which is now LogCW.CWStillBeingSent.)
procedure Escape_proc;
begin

  if CallWindowString <> '' then
     begin
     Call_Found := True
     end
  else
     begin
     Call_Found := False;
     end;

  if ActiveMode in [Phone, FM] then
     begin
     if ActiveRadioPtr^.HasCapability(rcPlayDVK) { and
    (ActiveRadioPtr^.tPTTStatus = PTT_ON) } then
        begin
        ActiveRadioPtr^.MemoryKeyer(0); // Playing memory 0 stops the message.
        end;
     end;

  if (ActiveMode = CW) then
    // ny4i Issue 130 and (IsCWByCATActive) then // n4af 4.45.5 proposed to allow
     begin
     // B5: Esc always stops a radio that is CAT-sending.  The active/inactive
     // pair that stood here is the CAT adapter's StopSending body, verbatim.
     KeyerCAT.StopSending;
     end;

  // SetOpMode(CQOpMode); // n4af 4.46.12

  TryKillAutoCQ;

  (* Issue #460 stage 6: in Digital, Escape aborts the ACTIVE digital engine's
    message at once (fldigi or MMTTY) and is spent, as the MMTTY-only test that
    stood here was.  The decision is LogCW's, where a unit test reaches it; it
    never flushes the CW keyer, so the CW/Phone busy test below is unchanged. *)
  if StopDigitalMessageOnEscape then
     begin
     Exit;
     end;

  // B1: the busy test is now the facade's -- CWStillBeingSent asks exactly the
  // ACTIVE keyer, instead of OR-ing three backends' latches together.  The
  // pRadio swap-resolution block that stood here existed only to feed
  // `pRadio.CWByCAT_Sending` into that OR (its other use was already commented
  // out), so it goes with it.  Behaviour deltas, deliberate: the CAT arm now
  // follows ActiveRadioPtr rather than the swap-resolved radio (matching every
  // other CAT busy test -- plan quirk Q6), the YCCC box is now included, and a
  // stale latch on an UNSELECTED backend can no longer make Escape think CW is
  // still going out.
  (* AND CW ON THE INACTIVE RADIO, WHATEVER THE ACTIVE ONE'S MODE (issue 546):
    a message for that radio sets ActiveMode to its mode, and the active radio's
    next report puts it back -- to Phone, with the CW still going out. *)
  if ((ActiveMode = CW) and CWStillBeingSent) or
    (KeyersSwapped and CWStillBeingSent)      or
    (* A message on a keyer port whose radio has left CW since it began (issue
      547): it is still being keyed, so Escape stops it. *)
    KeyerCPU.StillBeingSent                   or
    ((ActiveMode in [Phone, FM]) and (DVPOn = True)) then
     begin
     if tAutoSendMode then
        begin
        EditingCallsignSent := True;
        end;
     tAutoSendMode := False;
     FlushCWBufferAndClearPTT('MainUnit: typing while CW still being sent'); //n4af 4.33.3

     if DVPOn then
        begin
        tExitFromDVPThread := True;
{$IFDEF WINDOWS}
        (* Stop the file, then cancel the duration timer that would otherwise
          signal tDVP_Event again after the thread has gone.  Both are winmm
          and both are gated with their counterparts in LOGDVP -- read the
          note at the top of that unit for what replaces them. *)
        sndPlaySound(nil, SND_ASYNC);
{$ENDIF}
{$IFDEF WINDOWS}
        (* GATED WITH THE TIMER THAT SIGNALS IT. tDVP_Event is handed to
          winmm timeSetEvent in logdvp, so the multimedia timer signals this
          HANDLE -- which is why it cannot become a SyncObjs.TEvent the way
          tNet_Event just did. It moves when the element clock does. *)
        Windows.SetEvent(tDVP_Event);
{$ENDIF}
{$IFDEF WINDOWS}
        timeKillEvent(tDVPTimerEventID);
{$ENDIF}
        DVPOn := False;
        PTTOff;
        DisplayCodeSpeed;
        end;
     exit; // 4.97.4
     end;

  if ActiveRadioPtr^.tTwoRadioMode = TR2 then
    if (not Call_Found) then
       begin
       tCleareCallWindow;
       tCleareExchangeWindow;
       tCallWindowSetFocus;
       ActiveRadioPtr^.tTwoRadioMode := TR0;
       InActiveRadioPtr^.tTwoRadioMode := TR0;
       SwapRadios;
       SetOpMode(CQOpMode);
       Exit;
       end;

  // if tr4w_ExchangeWindowActive then
  if ActiveMainWindow = awExchangeWindow then
    // if ExchangeWindowString <> '' then // 4.97.2
     begin
     tCleareExchangeWindow;
     tCallWindowSetFocus;
     Exit;
     end;

  if Call_Found = True then
     begin
     EscapeDeletedCallEntry := CallWindowString;
     tCleareCallWindow('Escape (call found)');
     EditingCallsignSent := False;
     CallAlreadySent := False;
     ExchangeHasBeenSent := False;
     SeventyThreeMessageSent := False;
     ClearInfoWindows;
     if OpMode = CQOpMode then
        begin
        if OpMode2 = SearchAndPounceOpMode then
          if (not Call_Found) then
             begin
             OpMode2 := CQOpMode;
             ShowFMessages(0);
             end;
        end;
     end;

  if ExchangeWindowString <> '' then
     begin
     tCleareExchangeWindow;
     Exit; //4.90.5
     end;

  if ActiveRadioPtr^.tTwoRadioMode = TR1 then
     begin
     ActiveRadioPtr^.tTwoRadioMode := TR0;
     InActiveRadioPtr^.tTwoRadioMode := TR0;
     SwapRadios;
     if OpMode = SearchAndPounceOpMode then
       if (not Call_Found) then
          begin
          SetOpMode(CQOpMode);
          end;
     end;

  if tPreviousDupeQSOsShowed then
     begin
     ShowPreviousDupeQSOsWnd(False); //DestroyPreviousDupeQSOsWnd;
     end;

  if Call_Found = False then
     begin
     ClearMasterListBox;
     ClearAltD; // n4af 4.65.2
     tClearDupeInfoCall; //n4af 4.65.2
     end;
  if TwoRadioState = CallReady then
     begin
     TwoRadioState := Idle;
     end;

  tCallWindowSetFocus;

  if OpMode = SearchAndPounceOpMode then
    if not Call_Found then
      if (Settings.Cq.EscapeExitsSearchAndPounce) then
         begin
         SetOpMode(CQOpMode);
         end;

end;

procedure SpaceBarProc2;
begin
  if (DupeInfoCall = '') and (CallWindowString = '') and (OpMode = SearchAndPounceOpMode) then // 4.102.3
    if not Settings.Message.DeEnable then
       begin
       SendStringAndStop(UTF8Encode(RovingCall(Settings.My.Call)))
       end
    else
       begin
       SendStringAndStop(DEPlusMyCall);
       end;

  if (DupeInfoCall <> '') and (CallWindowString = '') then
     begin
     ActiveRadioPtr^.StopSendingCW;
     inActiveRadioPtr^.StopSendingCW;

     if Settings.So2r.TwoRadioMode then
        begin
        SwitchNext := False; // 4.56.1
        InActiveRadioPtr^.tTwoRadioMode := TR2;
        end
     else
        begin
        InActiveRadioPtr^.tTwoRadioMode := TR1;
        end;

     SwapRadios;
     SetOpMode(SearchAndPounceOpMode);
     PutCallToCallWindow(DupeInfoCall);
     ShowStationInformation(DupeInfoCall);
     if Settings.So2r.TwoRadioMode then
        begin
        Send_DE;
        if (length(CallWindowString) >= 3) and (ExchangeWindowString = '') then
           begin
           tExchangeWindowSetFocus;
           tSetExchWindInitExchangeEntry;
           CheckAndSetInitialExchangeCursorPos;
           end;
        end;
     ShowStationInformation(CallWindowString);
     DisplayGridSquareStatus(CallWindowString);
     end
  else
     begin
     if (OpMode <> SearchAndPounceOpMode) and ((CallWindowString = '') or not Settings.CallWindow.SpaceBarDupeCheck) then
        begin
        if CWStillBeingSent then
           begin
           FlushCWBufferAndClearPTT; { Clear CW sent on Inactive Radio}
           end;

        SetUpToSendOnActiveRadio;

        InactiveRigCallingCQ := False;

        if Settings.Message.Enable then
           begin
           if ActiveMode = CW then
              begin
              if Settings.Message.DeEnable then
                 begin
                 SendStringAndStop(DEPlusMyCall)
                 end
              else
                 begin
                 SendStringAndStop(UTF8Encode(RovingCall(Settings.My.Call)));
                 end;
              end
           else if ActiveMode = Digital then
              begin
              SendStringAndStop(UTF8Encode(CallWindowString + ' DE ' + RovingCall(Settings.My.Call) + ' KK'))
              end
           else
           end;

        KeyStamp(F1);
        DisplayNextQSONumber;
        ClearContestExchange(ReceivedData);
        ExchangeHasBeenSent := False;
        SetOpMode(SearchAndPounceOpMode);

        DisplayAutoSendCharacterCount;
        EscapeDeletedCallEntry := CallWindowString;
        end
     else
        begin
        if (Settings.Cw.StartSendingNowKey = ' ') and (OpMode = CQOpMode) then
           begin
           StartSendingNow(True)
           end
        else
           begin
           WindowDupeCheck;
           end;
        (* Once for each call: a recorder starts at it (issue 573). *)
        BroadcastLookupForAcceptedCall(CallWindowString);
        end;
     end;
end;

procedure SpaceBarProc;

begin

  if (DupeInfoCall <> '') and (CallWindowString = '') then
     begin

     FlushCWBufferAndClearPTT('MainUnit: DupeInfoCall set with an empty call window');

     if (TwoRadioState = CallReady) then
        begin
        CheckTwoRadioState(SpaceBarPressed)
        end
         {KK1L: 6.73 Should modify to handle Alt-D from SAP mode}
     else
        begin
        SwapRadios; { Changes band/mode and display }
        end;

     if TwoRadioState <> CallReady then
        begin
        SetOpMode(SearchAndPounceOpMode);
        ShowStationInformation(CallWindowString);
        DisplayGridSquareStatus(CallWindowString);
        VisibleLog.DoPossibleCalls(CallWindowString);

        if (length(CallWindowString) >= 3) and (ExchangeWindowString = '') then
           begin
           tExchangeWindowSetFocus;
           tSetExchWindInitExchangeEntry;
           CheckAndSetInitialExchangeCursorPos;
           end;

        DisplayNextQSONumber;
        ClearContestExchange(ReceivedData);
        ExchangeHasBeenSent := False;

        DisplayAutoSendCharacterCount;
        end;
     end

    { Still a SpaceBar, but not doing DupeInfoCall }

  else if ((OpMode <> SearchAndPounceOpMode)                        and 
          ((CallWindowString = '') or not Settings.CallWindow.SpaceBarDupeCheck)) then
     begin

     FlushCWBufferAndClearPTT; { Clear CW sent on Inactive Radio}

     SetUpToSendOnActiveRadio;

     InactiveRigCallingCQ := False;

     if Settings.Message.Enable then
        begin
        if ActiveMode = CW then
           begin
           if Settings.Message.DeEnable then
              begin
              SendStringAndStop(DEPlusMyCall)
              end
           else
              begin
              SendStringAndStop(UTF8Encode(RovingCall(Settings.My.Call)));
              end;
           end
        else if ActiveMode = Digital then
           begin
           SendStringAndStop(UTF8Encode(CallWindowString + ' DE ' + RovingCall(Settings.My.Call) + ' KK'))
           end
        else
          //wli SendFunctionKeyMessage (F1, SearchAndPounceOpMode);
        end;

     KeyStamp(F1);

     // repeat
     // PutUpExchangeWindow;
     DisplayNextQSONumber;
     ClearContestExchange(ReceivedData);
     ExchangeHasBeenSent := False;
     // until not SearchAndPounce;
     SetOpMode(SearchAndPounceOpMode);
     ClearContestExchange(ReceivedData);

     // RemoveWindow(ExchangeWindow);

     DisplayAutoSendCharacterCount;

     EscapeDeletedCallEntry := CallWindowString;

     // if CallWindowString = '' then ResetSavedWindowListAndPutUpCallWindow;
     end
  else
     begin
     if WindowDupeCheck then //RemoveWindow(ExchangeWindow);
       // Windows.SetWindowTextA(ExchangeWindowHandle, '');
        begin
        SetEntryText(TR4WExchangeEdit, '');
        end;
     // RestorePreviousWindow;

     end;
end;

{ THE ENTRY FIELDS KEEP THEIR OWN COPY OF THEIR COLOURS, exactly like the list
  views RefreshMainWindowColors has to re-push into.  An LCL control paints from
  its Color and Font.Color, so a change to TWindows[] or to OpMode has to be
  handed to it; invalidating alone repaints it in the colours it already holds.

  Search-and-pounce turns the exchange field green.  That used to be an arm in
  DrawWindows keyed on wh[mweExchange]; it is one assignment here, and it is the
  same assignment the normal case makes with a different colour, so the two
  cannot drift apart the way a paint-time special case and a creation-time
  default could. }
{ EVERY ELEMENT'S COLOUR, INCLUDING THE FIVE THAT DEPEND ON LIVE STATE.

  DrawWindows evaluated those five WHILE PAINTING -- PTT status, the WSJT-X
  link, the dupe-info state and the two radios' connected flags -- which is why
  they needed no push: Windows asked on every repaint.  An LCL control paints
  from a property, so the push has to exist, and this is it.

  CALLED FROM SetMainWindowText, which is not as odd as it looks: in every one
  of the five cases the code that changes the state also writes the element's
  text (uRadioPolling writes the PTT string, uWSJTX writes 'WSJTX' or clears it,
  LOGSUBS2 writes the dupe line).  So the colour lands at the same moment it
  used to, and the one-second timer refreshes as a backstop for anything that
  changes state without saying so.

  THE WSJT-X ARM USED TO SET THE TEXT FROM INSIDE THE PAINT HANDLER.  That is
  gone -- uWSJTX already writes it (uWSJTX.pas:438), and a paint handler that
  mutates what it is painting cannot be called from a text setter without
  recursing. }
(* WriteMainWindowText IS GONE, AND SO IS THE FUNNEL IT SERVED.

  Every main-window readout used to be written through
  SetMainWindowText(mweClock, s), which routed the write, re-evaluated the five
  live colour rules and reported an off-thread caller. NY4I's done-criterion
  for this phase, recorded in Lint-Win32Dialogs, was that it stop: "the above
  SetMainWindowText will be moved to something like edLocator.Text := ..".

  ALL THREE OF ITS JOBS SURVIVE, on the control rather than in a funnel:

    the ROUTING   -- a call site now names the control it writes, so
                     SetEntryText(TR4WExchangeEdit, ...) cannot be confused
                     with a panel. That routing existed because ONE path served
                     both kinds, and its comment records what that cost: three
                     writes reaching a nil panel and returning quietly.

    the COLOURS   -- TElementPanel raises ElementCaptionChanged and uMainForm
                     answers by REQUESTING the sweep as a coalescing job, which
                     is better than the direct call this made: the element-init
                     loop now costs one sweep rather than forty-three.

    the DETECTOR  -- TElementPanel.RealSetText asks whether it is on the main
                     thread, and it sees EVERY caption assignment including a
                     direct one. That is what made removing the funnel safe,
                     and it is what NY4I asked about before agreeing to it.

  A dispatcher holding an ELEMENT rather than a control -- the init loop, the
  marshalled panel update -- calls uMainForm.SetElementText, which is a plain
  Caption write and not a second funnel. *)

function WSJTXIndicatorBack: tr4wColors;
begin
   if (WSJTXState <> nil) and WSJTXState.Connected then
      begin
      Result := trGreen;
      end
   else
      begin
      Result := trRed;
      end;
end;

(* THE PTT INDICATOR'S COLOR SAYS WHICH RADIO IS KEYED, active or not: red for
  radio 1 (n4af 4.46.4), yellow for radio 2, its own designed color for neither.
  Its WORD says whether anything goes out, TX or INH (uStateBridge.ApplyPTT).
  NY4I, 2026-12-24, issue 549: an inhibited key-up was the alert color, red by
  default, and read as radio 1 transmitting. *)
function PTTIndicatorBack: tr4wColors;
var
   keyed: integer;
begin
   keyed := 0;
   if RadioState <> nil then
      begin
      keyed := RadioState.KeyedRadio;
      end;
   case keyed of
      1:
         begin
         Result := trRed;
         end;
      2:
         begin
         Result := trYellow;
         end;
      else
         begin
         Result := TWindows[mwePTTStatus].mweBackG;
         end;
      end;
end;

function PTTIndicatorFore: tr4wColors;
begin
   Result := TWindows[mwePTTStatus].mweColor;
   if (RadioState <> nil) and (RadioState.KeyedRadio = 1) then
      begin
      Result := trWhite;
      end;
end;

procedure RefreshMainWindowElementColors;
const
   { Hoisted out of DrawWindows, which is the only place it used to be needed. }
   DupeInfoCallWindowColorArray: array[DupeInfoState] of tr4wColors =
     (trBtnFace, trRed, trYellow, trLightBlue);
var
   e: TMainWindowElement;
   back: tr4wColors;
   fore: tr4wColors;
   drawnBack: TColor;
   drawnFore: TColor;
begin
   for e := Low(TMainWindowElement) to High(TMainWindowElement) do
      begin
      if TWindows[e].mweiStyle <= 2 then
         begin
         Continue;      // not one of the elements this creates
         end;

      back := TWindows[e].mweBackG;
      fore := TWindows[e].mweColor;

      // The five live rules, in the order DrawWindows had them.
      if (e = mweDupeInfoCall) and (DupeInfoCallWindowState <> diNone) then
         begin
         back := DupeInfoCallWindowColorArray[DupeInfoCallWindowState];
         end;

      if (e = mwePTTStatus) and (ActiveRadioPtr <> nil) then
         begin
         back := PTTIndicatorBack;
         fore := PTTIndicatorFore;
         end;

      if e = mweWSJTX then
         begin
         back := WSJTXIndicatorBack;
         end;

      if ((e = mweRadioOneFreq) or (e = mweRadioOne)) and Radio1.RadioDisconnected then
         begin
         fore := AlertColor;
         end;

      if ((e = mweRadioTwoFreq) or (e = mweRadioTwo)) and Radio2.RadioDisconnected then
         begin
         fore := AlertColor;
         end;

      if e = mweContestTimeLeft then
         begin
         (* A TIME-LEFT WARNING SURVIVES THE SWEEP (issue 243): the panel's
           own rule, which falls back to TWindows[] at ctwNone. Its text
           colour is not a palette entry, so it is written here directly. *)
         ApplyContestTimeLeftColors;
         Continue;
         end;

      DrawnElement(e, back, fore, drawnBack, drawnFore);
      SetElementColors(e, drawnBack, drawnFore);
      end;
end;

procedure RefreshEntryFieldColors;
var
   exchBack: tr4wColors;
   back: TColor;
   fore: TColor;
begin
   DrawnElement(mweCall, back, fore);
   SetEntryColors(TR4WCallEdit, back, fore);

   if OpMode = SearchAndPounceOpMode then
      begin
      exchBack := trGreen;
      end
   else
      begin
      exchBack := TWindows[mweExchange].mweBackG;
      end;

   DrawnElement(mweExchange, exchBack, TWindows[mweExchange].mweColor, back, fore);
   SetEntryColors(TR4WExchangeEdit, back, fore);
end;

procedure SetOpMode(OperationMode: OpModeType);
begin

  OpMode := OperationMode;
  OpMode2 := OperationMode;
  SearchAndPounceMode := OpMode = SearchAndPounceOpMode;
  TR4WMainForm.pnlOpMode.Caption := LclText(OpModeString[OperationMode]);
  TR4WMainForm.ShowOpModeHint(OperationMode);
  if OperationMode = CQOpMode then
     begin
     EditingCallsignSent := False;
     end;
  tCallWindowSetFocus;
  DisplayAutoSendCharacterCount;
  RefreshEntryFieldColors;
  ShowFMessages(0);
  SendStationStatus(sstOpMode);
end;

(* THE CALL THE EXCHANGE FIELD WAS LAST PREFILLED FOR -- set by
  tSetExchWindInitExchangeEntry, emptied with the field. *)
var
   ExchangePrefilledFor: CallString;

(* THE CALL WAS CORRECTED AND THE EXCHANGE IS STILL THE OLD CALL'S PREFILL: put
  up the new one and say so, True. The caller then stops, so the wrong
  station's data is neither sent nor logged; the next Enter takes what is on
  screen. One rule for CQ and S&P (issue 451). *)
function ReplacedStalePrefill: boolean;
begin
   Result := False;
   if (not Settings.Contest.ExchangeMemoryEnable) or
      (ExchangePrefilledFor = '')                 or
      (ExchangePrefilledFor = CallWindowString)   then
      begin
      Exit;
      end;
   if not ExchangePrefillIsStale(string(CallWindowString),
                                 string(ExchangePrefilledFor),
                                 string(ExchangeWindowString),
                                 InitialExchangeEntry(ExchangePrefilledFor),
                                 InitialExchangeEntry(CallWindowString)) then
      begin
      Exit;
      end;
   logger.Info('[Enter] the exchange was prefilled for %s and the call is now %s; prefilled again',
               [string(ExchangePrefilledFor), string(CallWindowString)]);
   if not Settings.CallWindow.LeaveCursor then
      begin
      tExchangeWindowSetFocus;
      end;
   tSetExchWindInitExchangeEntry;
   CheckAndSetInitialExchangeCursorPos;
   Result := True;
end;

(* 'K6?' is sent as it stands, and the '?' is selected, so the letters copied next
  replace it. The call is not "sent": the next Enter is a first one again, which
  sends 'K6T?' alone or, with no '?' left, the call and the exchange. *)
procedure SendPartialCallOnly;
begin
  (* Auto-send has keyed the call already, as it was typed. *)
  if Settings.Message.Enable and (not tAutoSendMode) then
     begin
     SetSpeed(DisplayedCodeSpeed);
     if not SendCrypticMessage(CallWindowString) then
        begin
        Exit;   (* refused, and nothing went out: the entry stays as it was *)
        end;
     end;
  tAutoSendMode := False;
  tCallWindowSetFocus;
  CheckQuestionMark;
end;

procedure EnterInCQOpMode;
var
  (* THIS ENTER IS A SECOND ONE (issue 292): an earlier Enter for this QSO
     already sent the call AND the exchange.  Taken before anything below
     can change either flag. *)
  callSentOnEntry: boolean;
  exchangeSentOnEntry: boolean;
  needsNotice: boolean;
begin
  callSentOnEntry     := CallAlreadySent;
  exchangeSentOnEntry := ExchangeHasBeenSent;

  if InactiveRigCallingCQ and
     Switch               then // n4af 4.44.10
     begin
     Switch := False;
     CheckInactiveRigCallingCQ; // swapradios
     InactiveRigCallingCQ := False; // n4af 4.44.3
     if (length(CallWindowString) > 0) then
        begin
        exit; // n4af 4.44.2
        end;
     end;

  if (length(CallWindowString) = 0)     and 
     (length(ExchangeWindowString) = 0) then
     begin
     if Settings.Message.Enable then
        begin
        TryKillAutoCQ;
        SendFunctionKeyMessage(F1, CQOpMode);
        InactiveRigCallingCQ := False; // n4af 4.44.3
        end;
     Exit;
     end;

  if EnterSendsPartialCallOnly(string(CallWindowString),
                               Settings.CallWindow.PartialCallOnly,
                               CallAlreadySent) then
     begin
     SendPartialCallOnly;
     Exit;
     end;

  // State-QP rover (KG1S/MON): if call has /COUNTY suffix and exchange
  // is empty, copy the county to the exchange and move focus there so
  // the operator can confirm with another Enter.
  PrefillExchangeFromRoverCallSuffix;

  BroadcastLookupForAcceptedCall(CallWindowString);

  if (length(CallWindowString) <> 0)    and 
     (length(ExchangeWindowString) = 0) and
     SwitchNext                         then // 4.52.8
     begin
     if tAutoSendMode                and 
        (Settings.Cw.AutoSendCharacterCount > 0) then
        begin
        SwitchNext := False;
        InactiveRigCallingCQ := False;
        CallAlreadySent := True;
        SwapRadios;
        end;
     end;

  if Settings.Scp.MinimumLetters > 0 then
     begin
     DisplayUserInfo(CallWindowString);
     ShowName(CallWindowString);
     end;
  DisplayGridSquareStatus(CallWindowString);

  (* ASKED OF THE CONTEST -- M9b: General QSO, a log, shows no contest
    status (TContestBase.ShowsContestStatus). *)
  if ContestIdentity(Contest).ShowsContestStatus then
     begin
     ShowStationInformation(CallWindowString); //gav 4.44.8
     VisibleLog.DoPossibleCalls(CallWindowString);
     end;

  if Settings.AutoDupe.EnableCq        and 
     tCallWindowStringIsDupe then
     begin
     CallAlreadySent := False;
     // ShowFMessages(0);
     // FlashCallWindow;
     // EscapeDeletedCallEntry := CallWindowString;
     // if tAutoSendMode = True then CallAlreadySent := True;
     // if Settings.Operating.DupeCheckSound <> DupeCheckNoSound then DoABeep(ThreeHarmonics);
     // if tAutoSendMode = True then CallAlreadySent := True;
     // tAutoSendMode := False;
     SendB4;
     // DispalayDupe; // 4.108.6
     // tCleareCallWindow;
     end;
  if CallAlreadySent = False then
     begin
     if ActiveMode in [CW, Digital] then // WLI
        begin
        OpMode2 := SearchAndPounceOpMode;
        ShowFMessages(0);
        end;
     // CheckInactiveRigCallingCQ;
     if not tAutoSendMode then
        begin
        if Settings.Message.Enable then
           begin
           SetSpeed(DisplayedCodeSpeed); // 4.106.1
           if not SendCrypticMessage(CallWindowString) then
              begin
              Exit;
              end;
           end;
        end;
     tAutoSendMode := False;
     CallAlreadySent := True;
     ExchangeHasBeenSent := True;
     CallsignICameBackTo := CallWindowString;
     if Settings.Message.Enable then
        begin
        AddOnCQExchange;
        end;

     if Settings.Qtc.Enable then
        begin
        DisplayQTCNumber(NumberQTCsThisStation(CallWindowString));
        end;

     if (ExchangeWindowString = '') and 
        (Settings.Contest.ExchangeMemoryEnable)      then // 4.83.3
        begin
        if not Settings.CallWindow.LeaveCursor then
           begin
           tExchangeWindowSetFocus;
           end;
        tSetExchWindInitExchangeEntry; // 4.83.9
        CheckAndSetInitialExchangeCursorPos;
        end;

     if not Settings.Log.WithSingleEnter then
        begin
        Exit;
        end;
     end;

  // IF K5KA.ModeEnabled THEN DupeCheckOnInactiveRadio;

  if ExchangeHasBeenSent = False then
    if Settings.Message.Enable and not BeSilent then
      if not (DebugFlag and (CWToneNow = 0)) then
         begin
         // Frm.ExchangeWindow . SetFocus;
         tExchangeWindowSetFocus;
         CallsignICameBackTo := CallWindowString;
         tAutoSendMode := False;
         AddOnCQExchange;
         end;

  (* A second Enter on a corrected call: see ReplacedStalePrefill. *)
  if callSentOnEntry       and
     exchangeSentOnEntry   and
     ReplacedStalePrefill  then
     begin
     Exit;
     end;

  if ParametersOkay(CallWindowString, ExchangeWindowString, ActiveBand,
    ActiveMode, ActiveRadioPtr.LastDisplayedFreq, ReceivedData) then
     begin
     if ActiveMode = CW then
        begin

        if not Send73Message then
           begin
           Exit;
           end;
        OpMode2 := CQOpMode;
        ShowFMessages(0);

        //SendCorrectCallIfNeeded;

        end

     else
       {................phone.....................}
       if Settings.Message.Enable and 
          not BeSilent then
          begin
          if QuickQSL <> NoQuickQSLKey then
             begin
             SendCrypticMessage(UTF8Encode(Settings.Messages.QuickQslSsb))
             end
          else
             begin
             Send73Message;
             end;
          end;
     {................phone.....................}

     if DualingCQState = DualGettingExchange then
        begin
        DualingCQState := DualSendingQSL;
        end;
     BeSilent := False;

     (* AN "if not TailEnding" STOOD AROUND THIS until 2026-11-22 (issue 60):
       nothing could set the flag, so the block always ran. *)
     // ReceivedData.ceSearchAndPounce := False;
     (* NOT SAVED (2026-11-18, a full disk): the call and the exchange
        stay as typed, and the status line keeps the reason TryLogContact
        left on it -- nothing below runs. *)
     (* The messages are complete: they do not wait for a box that logging
       may show. *)
     EndDigitalGroup;
     TryLogContact;
     if QSOSaveRefused then
        begin
        Exit;
        end;
     ShowStationInformation(ReceivedData.Callsign);
     UpdateTotals2;

     //{WLI}

     EscapeDeletedCallEntry := CallWindowString;
     tCleareCallWindow('QSO logged');
     tCleareExchangeWindow;
     tCallWindowSetFocus;
     // sendmessage(CallWindowHandle,wm_setfocus,0,0);
     // CallWindow . SetFocus;
     if OnDeckCall <> '' then // 4.102.4
        begin
        PutCallToCallWindow(OnDeckCall);
        end;
     Exit;
     end
  else
     begin
     (* NOT LOGGED, AND SAY WHY (issue 292).  ParametersOkay refuses an empty
        exchange silently, because the first Enter -- and LOG WITH SINGLE
        ENTER -- reach it empty by design.  A second Enter on an exchange
        that is still empty is the operator asking to log, so it gets the
        partial exchange's message and beep.  A message ParametersOkay has
        already shown (no log, a refused call) is left standing. *)
     logger.Debug('[Enter] CQ, nothing to log: callSent=%d exchangeSent=%d window=%d leaveCursor=%d',
                  [Ord(callSentOnEntry), Ord(exchangeSentOnEntry),
                   Ord(ActiveMainWindow), Ord(Settings.CallWindow.LeaveCursor)]);
     needsNotice := EmptyExchangeEnterNeedsNotice(callSentOnEntry, exchangeSentOnEntry,
                       string(ExchangeWindowString),
                       ContestAcceptsBlankExchange(ActiveContest(Contest))) and
                    (ExchangeErrorMessage = '');
     if EmptyExchangeEnterGoesBackToExchange(needsNotice,
                                             ActiveMainWindow = awCallWindow,
                                             Settings.CallWindow.LeaveCursor) then
        begin
        (* BACK TO THE EXCHANGE, prefilled for the call as it NOW reads.
           Nothing is sent: CallsignICameBackTo still holds the old call, so the
           closing message sends the correction as before. *)
        tExchangeWindowSetFocus;
        if Settings.Contest.ExchangeMemoryEnable then
           begin
           tSetExchWindInitExchangeEntry;
           CheckAndSetInitialExchangeCursorPos;
           end;
        end
     else if needsNotice and
             (not Settings.Log.Disabled) then
        begin
        QuickDisplayError(TC_NOTENOUGHINFOINEXCHANGE);
        end;
     end;
end;

(* One Enter is one transmission (issue 464): in Digital the call, the exchange
  and the closing message are messages of their own, and the modem would unkey
  the radio between them. *)
procedure ReturnInCQOpMode;
begin
  BeginDigitalGroup;
  try
     EnterInCQOpMode;
  finally
     EndDigitalGroup;
  end;
end;

procedure ReturnInSAPOpMode;
begin
  DebugMsg('>>>>Entering ReturnInSAPOpMode');
  ExchangeHasBeenSent := False;
  if (ExchangeWindowString = '') and (CallWindowString = '') then
    if Settings.Cq.AutoReturnToMode then
       begin
       //     tClearDupeInfoCall; // 4.126.1
       //     clearAltD;         //4.126.1
       NameCallsignPutUp := '';
       CleanUpDisplay;
       if ActiveRadioPtr^.tTwoRadioMode = TR1 then
          begin
          ActiveRadioPtr^.tTwoRadioMode := TR0;
          InActiveRadioPtr^.tTwoRadioMode := TR0;
          SwapRadios;
          end;

       SetOpMode(CQOpMode);
       if Settings.Message.Enable then
          begin
          SendFunctionKeyMessage(F1, OpMode);
          end;
       Exit;
       end;

  // State-QP rover (KG1S/MON): if call has /COUNTY suffix and exchange
  // is empty, copy the county to the exchange and move focus there so
  // the operator can confirm with another Enter.
  PrefillExchangeFromRoverCallSuffix;

  BroadcastLookupForAcceptedCall(CallWindowString);

  // if tr4w_CallWindowActive then
  if (length(CallWindowString) >= 3) then
     begin
     tCreateAndAddNewSpot(CallWindowString, tCallWindowStringIsDupe,
       ActiveRadioPtr);
     if not Settings.AutoDupe.EnableSAndP then // n4af 4.49.5
        begin
        tExchangeWindowSetFocus; // n4af issue155 4.47.12
        end;
     end;
  if (ExchangeWindowString = '') then
    if (length(CallWindowString) >= 3) and
      ((not tCallWindowStringIsDupe) or
      (not Settings.AutoDupe.EnableSAndP)) then

       begin
       // ExchangeHasBeenSent := False;
       if IsAGoodCall(CallWindowString) then
          begin
          if not Send_DE then
             begin
             Exit;
             end;
          tExchangeWindowSetFocus;
          end;
       end;

  if Settings.Qtc.Enable then
     begin
     DisplayQTCNumber(NumberQTCsThisStation(CallWindowString));
     end;

  if tCallWindowStringIsDupe and {not }Settings.AutoDupe.EnableSAndP then
     begin
     DispalayDupe;
     // if WindowDupeCheck then
     Exit;
     end;

  DisplayGridSquareStatus(CallWindowString);
  ShowStationInformation(CallWindowString);

  if (ExchangeWindowString = '') {and (Settings.Contest.ExchangeMemoryEnable)} then // 4.84.1
     begin
     if Settings.Contest.ExchangeMemoryEnable then
        begin
        tSetExchWindInitExchangeEntry;
        end;
     CheckAndSetInitialExchangeCursorPos;
     Exit;
     end;

  if ReplacedStalePrefill then
     begin
     Exit;
     end;

  VisibleLog.DoPossibleCalls(CallWindowString);
  // DDX(MaybeRespondToMyCall);

 // if TwoRadioState = StationCalled then CheckTwoRadioState(ReturnPressed)
 // else
  if Settings.Message.Enable and (not ExchangeHasBeenSent) and (not BeSilent) and
    Settings.Message.Enable then

     begin
     // Multi-county exchanges (e.g. "DAL/BAY", "DAL BAY") are handled at the
     // parser level: ProcessRSTAndDomesticQTHExchange splits and queues the
     // extras, and the drain loop in TryLogContact logs the additional QSOs
     // immediately.  No pre-split is needed here -- Issue #885.

     if ActiveMode in [CW, Digital] then

       if not SendCrypticMessage(UTF8Encode(OtherMessageToSend(omkSpExchange, ActiveMode))) then
          begin
          Exit;
          end;

     if ActiveMode in [Phone, FM] then
        begin
        SendCrypticMessage(UTF8Encode(Settings.Messages.SpExchangeSsb));
        end;

     ExchangeHasBeenSent := True;

     //if activeradioptr^.cwbycat then backtoinactiveradioafterqso; // ny4i Issue130 Moving this to after LogContact
     {TODO } // Uncomment above and comment below to check for CWBC_AutoSend ny4i 9-mar-2016
     //if activeradioptr^.cwbycat then backtoinactiveradioafterqso; // ny4i Issue153 commented out

     end;

  if TryLogContact then
     begin
     if ActiveRadioPtr^.tTwoRadioMode = TR2 then
        begin
        ActiveRadioPtr^.tTwoRadioMode := TR3;
        end;
     // TwoRadioState := SendingExchange;
     if ReceivedData.DomesticMult or ReceivedData.DXMult or ReceivedData.ZoneMult
       then
        begin
        VisibleLog.ShowRemainingMultipliers;
        end;
     if ReceivedData.DomesticMult then
        begin
        VisibleLog.DisplayGridMap(ActiveBand, ActiveMode);
        end;
     if Settings.Contest.SprintQsyRule then
        begin
        QuickDisplay(TC_SPRINTQSYRULE);
        if OpMode = SearchAndPounceOpMode then
           begin
           SetOpMode(CQOpMode);
           end;
        end;
     end;
  (* NOTHING FOLLOWS A LOGGED OR A REFUSED CONTACT (issue 558). A loop stood
    here that put the call and the first word of the exchange back and tried
    again, once for each QTH of a county line. TryLogContact logs those itself,
    and with '599 ANDE' the loop tried '599' without end: TR4W hung. *)
end;

function Send_DE: boolean;
begin
  Result := True;
  if ActiveMode = CW then
     begin
     // SetSpeed(DisplayedCodeSpeed);
     // InactiveRigCallingCQ := False;
     if Settings.Message.Enable and not BeSilent then
        begin
        if Settings.Message.DeEnable then
           begin
           Result := SendCrypticMessage(DEPlusMyCall)
           end
        else
           begin
           Result := SendCrypticMessage(UTF8Encode(RovingCall(Settings.My.Call)));
           end;
        // DebugMsg('<<<<SendCrypticMessage(Settings.My.Call)');
        KeyStamp(F1);
        end;
     Exit;
     end;

  if ActiveMode = Digital then
     begin
     (* ONE FUNCTION FOR ENTER AND F1 (issue 464): the Digital S&P call
       message, DE ENABLE honoured, the old text only when it is empty. *)
     SendDigitalSPCall;
     end

  else
     begin
     (* WITH THE DVK OFF, NOT SendFunctionKeyMessage: it clears SwitchNext,
       Switch and InactiveRigCallingCQ, so a pending SO2R switch was lost on
       every phone Enter (review M10). SendPhoneSPCall runs a radio command
       held by F1 and touches none of them (issue 66). Pinned by
       uTestCWKeyer.Test_PhoneEnterWithTheDVKOff... *)
     if Settings.Message.Enable and not BeSilent then
        begin
        if Settings.Dvk.Enable then
           begin
           SendFunctionKeyMessage(F1, SearchAndPounceOpMode);
           end
        else
           begin
           SendPhoneSPCall;
           end;
        end;
     // if (ActiveDVKPort <> NoPort) and not BeSilent then
     {KK1L: 6.73 Added mode to GetExMemoryString}
     //{WLI} (GetEXMemoryString (ActiveMode, F1));
     end;

end;

procedure SendB4;
var
  QTC: integer;
begin
  if Settings.DupeSheet.AutoDisplayQso then
     begin
     ShowPreviousDupeQSOs(CallWindowString, ActiveBand, ActiveMode);
     // EditableLogDisplayed := True;
     end;

  if ActiveMode in [CW, Digital] then //wli issue 276
     begin
     if Settings.Qtc.Enable then
        begin
        QTC := NumberQTCsThisStation(StandardCallFormat(CallWindowString, False));
        DisplayQTCNumber(QTC);
        if QTC < 10 then
           begin
           if Settings.Qtc.Enable and (MyContinent = Europe) then
              begin
              ReturnKeyersToActiveRadio;
              AddStringToBuffer(' B4 ', CWToneNow);
              // WAEQTC (CallWindowString);
              end
           else if Settings.Message.Enable and not BeSilent then
              begin
              SendCrypticMessage(UTF8Encode(CallWindowString + ' ' + OtherMessageToSend(omkQsoBefore, ActiveMode)));
              end;
           end;
        // else
        // if Settings.Message.Enable and not BeSilent then
        // SendCrypticMessage(UTF8Encode(CallWindowString + ' '
        //                    + Settings.Messages.QsoBeforeCw));

        end
     else if Settings.Message.Enable and not BeSilent then
       { if CallAlreadySent = False then
      SendCrypticMessage(UTF8Encode(CallWindowString + ' ' + Settings.Messages.QsoBeforeCw))
      else
      SendCrypticMessage(UTF8Encode(Settings.Messages.QsoBeforeCw)); }
       if DualingCQState <> NoDualingCQs then
          begin
          DualingCQState := SendingDupeMessage;
          end;
     end;

  if ActiveMode = Phone then
     begin
     //wli
     SendCrypticMessage(UTF8Encode(Settings.Messages.QsoBeforeSsb));

     // Write (' DUPE!!');
     EscapeDeletedCallEntry := CallWindowString;

     if Settings.Qtc.Enable then
        begin
        DisplayQTCNumber(NumberQTCsThisStation(StandardCallFormat(CallWindowString, False)))
        end
     end;

  CallAlreadySent := False;
  SeventyThreeMessageSent := False;
  // DispalayB4(SW_HIDE);
  // Windows.ShowWindow(B4StatusWindowHandle, SW_HIDE);

  // tCleareCallWindow

end;

// Where every window was left, into the 'windows' section of settings/tr4w.json.
//
// THE NAME IS NOW HISTORICAL.  It is kept because ExitProgram in
// logsubs2.pas calls it and renaming a routine across the trdos boundary buys
// nothing; the file it used to write is described in uWindowLayoutStore.
//
// It used to be `sWriteFile(h, tr4w_WindowsArray, SizeOf(tr4w_WindowsArray))` --
// a raw dump of the array, HWNDs and WndProcAdr pointers included. See
// uWindowLayoutStore for the three ways that silently reset an operator's
// layout, of which "someone builds this 64-bit" is the one now on the roadmap.
procedure SaveTR4WPOSFILE;
var
  store: TWindowLayoutStore;
  i: WindowsType;
begin
  FindAndSaveRectOfAllWindows;

  store := TWindowLayoutStore.Create;
  try
     // The same managed range FindAndSaveRectOfAllWindows fills.
     for i := tw_MAINWINDOW_INDEX to LastManagedWindow do
        begin
        store.SetLayout(WindowNames[i],
                        tr4w_WindowsArray[i].WndRect,
                        tr4w_WindowsArray[i].WndVisible);
        end;

     (* THE MAIN WINDOW'S TEXT SCALE, saved with its rect (plan stage e4,
       section c2): the scale follows the width, and restoring it from the
       saved width would depend on how each platform reports its frame. *)
     store.SetScale(WindowNames[tw_MAINWINDOW_INDEX], ws);

     SaveWindowLayout(TR4WConfigFileName, store);
  finally
     store.Free;
  end;

  // The panadapters are NOT tw_ windows -- they have no entry in
  // tr4w_WindowsArray, so the loop above cannot see them.  Riding this call
  // gives them the 5-second autosave AND the save-at-exit backstop without a
  // second mechanism writing the same file.
  SavePanadapterLayout;

  (* AND THE SEARCH WINDOW, for the same reason and by the same route: it is
    not a tw_ window either, so the loop above cannot see it. *)
  SaveLogSearchLayout;
  SaveLogEditLayout;

  (* AND THE COLUMN WIDTHS AN OPERATOR DRAGGED (issue 234), by the same
    route: this is the exit save and the autosave's save, so a drag reaches
    disk within five seconds and at exit, and a window's close writes it
    sooner. Writes nothing when nothing was dragged. *)
  FlushColumnWidths;
end;

// Issue #739: a saved window rectangle can land off-screen when the monitor it
// was saved on is no longer present (laptop undocked, external display removed,
// resolution lowered).  TR4W restores saved rects verbatim, so such a window
// comes back unreachable.  Validate a rect against the CURRENT monitor layout
// and, if it is not meaningfully visible, clamp/recenter it onto the nearest
// monitor's work area (taskbar excluded).

(* THE NEAREST MONITOR'S WORK AREA, FROM THE LCL (issue 492, 2026-12-19).

  This was two `external 'user32.dll'` imports (MonitorFromRect and
  GetMonitorInfoA) with off-Windows stubs that always answered "cannot
  validate", so on Linux and macOS a saved rectangle on a monitor that was gone
  was restored where nobody could reach it. Screen.MonitorFromRect is the LCL's
  own answer on every widget set (on Win32 it is the same user32 call
  underneath), and TMonitor.WorkareaRect excludes the taskbar / dock / panels.

  False means "cannot validate" -- no monitor, or a work area the widget set
  could not read (GetWorkareaRect answers an empty rect then). Both callers
  leave the saved rectangle alone in that case, as they always did. *)
function NearestWorkArea(const R: TRect; out aWork: TRect): boolean;
var
   mon: TMonitor;
begin
   aWork := Rect(0, 0, 0, 0);
   mon := Screen.MonitorFromRect(R, mdNearest);
   if mon = nil then
      begin
      Result := False;
      Exit;
      end;
   aWork := mon.WorkareaRect;
   Result := (aWork.Right > aWork.Left) and
             (aWork.Bottom > aWork.Top);
end;

type
  TRelocInfo = record
    Relocated: boolean;   // moved at startup because its saved monitor was absent
    OrigRect: TRect;      // original saved rect (restore if the display returns)
    (* WHERE TR4W PUT IT. "Has the operator moved it?" is asked against this,
      never against the saved rect, which holds OrigRect after the first save
      (the 2026-12-19 flip-flop; uWindowSnap.RelocatedWindowSaveRect). *)
    PlacedRect: TRect;
  end;

var
  RelocState: array[WindowsType] of TRelocInfo;

(* BoundsMatch moved to uWindowSnap with RelocatedWindowSaveRect. *)

(* RECORD WHERE THE FORM REALLY LANDED, for a relocated window.

  EnsureRectOnScreen predicts a rect; the open path can still change it (an
  implausible saved size keeps the form's own, Constraints grow it,
  FitFormToWorkArea moves it, MoveWindowTo keeps the size). Any of those
  differences would read as "the operator moved it" and drop OrigRect, so
  every TR4W placement of a relocated window re-stamps PlacedRect from the
  form. A window that is not relocated is left alone. *)
procedure NoteRelocatedPlacement(const aID: WindowsType; const aForm: TCustomForm);
begin
  if RelocState[aID].Relocated and
     (aForm <> nil) then
     begin
     RelocState[aID].PlacedRect := aForm.BoundsRect;
     end;
end;

{ THE WINDOW LAYOUT AUTOSAVE.

  NY4I: "you do want to save on moving the window or resizing in case the
  program crashed but the save at the end can be an extra check."  Nothing
  reached disk until ExitProgram, so a crash -- or a power cut mid-contest --
  lost every move and resize made since start-up.

  POLLED, NOT EVENT-DRIVEN, and that was the choice:

    * No per-form wiring, so nothing is missed when the next window converts and
      there is nothing to remember to add.
    * It covers the windows that are STILL WIN32 DIALOGS, which an OnChangeBounds
      hook could not.
    * It cannot miss a change.  A move made by the WINDOW MANAGER -- a snap, a
      monitor going away, a DPI change -- may raise no event at all.

  The cost is one rectangle comparison per window every few seconds, and it
  WRITES ONLY WHEN SOMETHING ACTUALLY MOVED: a station whose windows are sitting
  still writes nothing at all.

  The exit save stays as the backstop NY4I asked for. }
const
   LAYOUT_AUTOSAVE_MS = 5000;

{ Defined below, beside the window table it walks. }
procedure RestoreToolWindows; forward;

type
   TLayoutAutosave = class
      procedure Tick(Sender: TObject);
   end;

   { Exists only to give QueueAsyncCall a method to call.  Queue is a method so
     the @ resolves against Self -- taking a method pointer off a variable at
     the call site does not parse. }
   TDeferredWindowRestore = class
      procedure Queue;
      procedure Run(Data: PtrInt);
   end;

var
   GLayoutTimer: TTimer = nil;
   GLayoutAutosave: TLayoutAutosave = nil;
   GDeferredRestore: TDeferredWindowRestore = nil;
   { What is believed to be ON DISK.  Compared against the live rects; without
     it this would rewrite the file every tick. }
   GSavedLayout: array[WindowsType] of TRect;

procedure TDeferredWindowRestore.Queue;
begin
   { NO @ -- this unit compiles in Delphi mode, where a bare method name in
     a procedural-type context IS the method pointer.  ObjFPC's @Run does
     not parse here.  (And a brace comment cannot spell the mode directive
     out: Pascal comments do not nest, so it would end the comment and the
     rest would compile as code.) }
   Application.QueueAsyncCall(Self.Run, 0);
end;

procedure TDeferredWindowRestore.Run(Data: PtrInt);
begin
   RestoreToolWindows;
end;

{ Show the main window first and let the loop restore the rest -- see
  OpenOtherWindows. }
procedure QueueToolWindowRestore;
begin
   if GDeferredRestore = nil then
      begin
      GDeferredRestore := TDeferredWindowRestore.Create;
      end;
   GDeferredRestore.Queue;
end;

procedure SnapshotSavedLayout;
var
   i: WindowsType;
begin
   for i := Low(WindowsType) to High(WindowsType) do
      begin
      GSavedLayout[i] := tr4w_WindowsArray[i].WndRect;
      end;
end;

procedure TLayoutAutosave.Tick(Sender: TObject);
var
   i: WindowsType;
   changed: boolean;
begin
   FindAndSaveRectOfAllWindows;

   changed := False;
   for i := Low(WindowsType) to High(WindowsType) do
      begin
      if not BoundsMatch(tr4w_WindowsArray[i].WndRect, GSavedLayout[i]) then
         begin
         changed := True;
         { NAME THE WINDOW, not just the fact.  This fired every tick on its
           first outing -- a closed form reporting hidden bounds -- and "a
           window moved" could not say which, so the cause had to be guessed
           at.  A feature that writes to disk on a timer should be able to
           justify every write it makes. }
         if logger.IsTraceEnabled then
            begin
            logger.Trace('[Layout] %s moved or resized: (%d,%d,%d,%d) -> (%d,%d,%d,%d) -- saving',
                         [WindowNames[i],
                          GSavedLayout[i].Left, GSavedLayout[i].Top,
                          GSavedLayout[i].Right, GSavedLayout[i].Bottom,
                          tr4w_WindowsArray[i].WndRect.Left, tr4w_WindowsArray[i].WndRect.Top,
                          tr4w_WindowsArray[i].WndRect.Right, tr4w_WindowsArray[i].WndRect.Bottom]);
            end;
         Break;
         end;
      end;

   { The panadapter answers for itself -- see SavePanadapterLayout.  Asked
     AFTER the tw_ loop so that loop's Break-on-first-change logging is
     unaffected. }
   if (not changed) and PanadapterLayoutChanged then
      begin
      changed := True;
      if logger.IsTraceEnabled then
         begin
         logger.Trace('[Layout] a panadapter moved, resized or changed open state -- saving');
         end;
      end;

   (* A DRAGGED COLUMN IS A CHANGE TOO (issue 234). Without this the tick only
     saved when a window rectangle had moved, so a width dragged in a window
     left where it was waited for the close or the exit. *)
   if (not changed) and ColumnWidthsPending then
      begin
      changed := True;
      if logger.IsTraceEnabled then
         begin
         logger.Trace('[Layout] a grid column width was dragged -- saving');
         end;
      end;

   if not changed then
      begin
      Exit;
      end;

   SaveTR4WPOSFILE;
   SnapshotSavedLayout;
end;

{ Called once the layout has been LOADED and the windows placed, so the first
  tick does not report the load itself as a change and rewrite the file. }
procedure StartLayoutAutosave;
begin
   if GLayoutTimer <> nil then
      begin
      Exit;
      end;

   SnapshotSavedLayout;

   GLayoutAutosave := TLayoutAutosave.Create;
   GLayoutTimer := TTimer.Create(nil);
   GLayoutTimer.Interval := LAYOUT_AUTOSAVE_MS;
   GLayoutTimer.OnTimer := GLayoutAutosave.Tick;
   GLayoutTimer.Enabled := True;
end;

procedure StopLayoutAutosave;
begin
   if GLayoutTimer <> nil then
      begin
      GLayoutTimer.Enabled := False;
      end;
   FreeAndNil(GLayoutTimer);
   FreeAndNil(GLayoutAutosave);

   { The deferred window restore lives on the same start-up-to-shutdown scale.
     REMOVE THE QUEUED CALL FIRST: a program that exits before the loop ever
     idles would otherwise leave the LCL holding a method pointer into a freed
     object. }
   if GDeferredRestore <> nil then
      begin
      Application.RemoveAsyncCalls(GDeferredRestore);
      FreeAndNil(GDeferredRestore);
      end;
end;


/// <summary>True if R is meaningfully visible on the nearest monitor's work area.</summary>
function RectIsOnScreen(const R: TRect): boolean;
const
   MIN_VISIBLE_W = 100;
   MIN_VISIBLE_H = 60;
var
   work: TRect;
   Inter: TRect;
begin
   if (R.Right - R.Left <= 0) or
      (R.Bottom - R.Top <= 0) then
      begin
      Result := False;
      Exit;
      end;
   if not NearestWorkArea(R, work) then
      begin
      Result := True;   // can't validate -> treat as on-screen and leave it alone
      Exit;
      end;
   { ENOUGH OF IT VISIBLE TO GRAB -- OR ALL OF IT, IF IT IS SMALLER THAN THAT.

     The bare thresholds asked "are at least 100x60 pixels showing", which fails
     any window that is legitimately SMALLER than 100x60 however completely it
     is on screen.  The function-key bar is about forty pixels tall, so a
     correctly saved rect was judged off-screen and relocated to the corner --
     NY4I: "still opened in upper left", every restart (2026-08-26).

     The question is VISIBILITY, not size: a 780x38 window with all 780x38 on
     the work area is fully visible and must be left alone. }
   Result := IntersectRect(Inter, R, work) and
             ((Inter.Right - Inter.Left) >=
                Min(MIN_VISIBLE_W, R.Right - R.Left)) and
             ((Inter.Bottom - Inter.Top) >=
                Min(MIN_VISIBLE_H, R.Bottom - R.Top));
end;

/// <summary>
/// Validate one saved window against the CURRENT monitor layout.
/// </summary>
/// <remarks>
/// If it is not meaningfully visible (its saved monitor is gone), clamp it
/// onto the nearest monitor's work area, cascaded by CascadeIndex so
/// several recovered windows fan out instead of stacking.
/// Records the move in RelocState so SaveTR4WPOSFILE can
/// keep the ORIGINAL rect (restoring the multi-monitor layout when the display
/// returns) unless the user moves the window this session.
/// </remarks>
/// <param name="Idx"> (WindowsType) Index into tr4w_WindowsArray</param>
/// <param name="CascadeIndex"> (integer) returns next  tr4w_WindowsArray to access</param>

procedure EnsureRectOnScreen(Idx: WindowsType; var CascadeIndex: integer);
const
   EDGE_MARGIN = 40;
   CASCADE_STEP = 26;
var
   R: TRect;
   work: TRect;
   W : integer;
   H : integer;
   ofs: integer;
begin
   RelocState[Idx].Relocated := False;
   R := tr4w_WindowsArray[Idx].WndRect;
   W := R.Right - R.Left;
   H := R.Bottom - R.Top;
   // Skip unset / never-saved entries (no real size); the default logic owns those.
   if (W <= 0) or
      (H <= 0) then
      begin
      Exit;
      end;

   // Nearest monitor -- works even when the rect is entirely off-screen.
   if not NearestWorkArea(R, work) then
      begin
      if logger.IsTraceEnabled then
         begin
         logger.Trace('[EnsureRect] %s (idx=%d) no monitor work area -> keep saved',
                      [WindowNames[Idx], Ord(Idx)]);
         end;
      Exit;  // Can't validate -- leave the saved rect untouched.
      end;

   if logger.IsTraceEnabled then
      begin
      logger.Trace('[EnsureRect] %s (idx=%d) rect=(%d,%d,%d,%d) rcWork=(%d,%d,%d,%d)',
                   [ WindowNames[Idx]
                    ,Ord(Idx)
                    ,R.Left
                    ,R.Top
                    ,R.Right
                    ,R.Bottom
                    ,work.Left
                    ,work.Top
                    ,work.Right
                    ,work.Bottom
                   ]);
      end;

   // Visible enough if it overlaps the work area by at least a usable margin.
   if RectIsOnScreen(R) then
      begin
      if logger.IsTraceEnabled then
         begin
         logger.Trace('[EnsureRect] %s (idx=%d) KEPT (visible on this monitor)',
                      [ WindowNames[Idx]
                      ,Ord(Idx)
                      ]);
         end;
      Exit;
      end;

   // Not visible: remember the original (R is still pristine here), then clamp the
   // size to the work area and move fully inside it with a per-window cascade offset.
   RelocState[Idx].OrigRect := R;
   if W > (work.Right - work.Left) then
      begin
      W := work.Right - work.Left;
      end;
   if H > (work.Bottom - work.Top) then
      begin
      H := work.Bottom - work.Top;
      end;

   ofs := CascadeIndex * CASCADE_STEP;
   R.Left := work.Left + EDGE_MARGIN + ofs;
   R.Top := work.Top + EDGE_MARGIN + ofs;
   // Keep it fully on the work area (also pulls the cascade tail back from edges).
   if R.Left + W > work.Right then
      begin
      R.Left := work.Right - W;
      end;
   if R.Top + H > work.Bottom then
      begin
      R.Top := work.Bottom - H;
      end;
   if R.Left < work.Left then
      begin
      R.Left := work.Left;
      end;
   if R.Top < work.Top then
      begin
      R.Top := work.Top;
      end;
   R.Right := R.Left + W;
   R.Bottom := R.Top + H;

   tr4w_WindowsArray[Idx].WndRect := R;
   RelocState[Idx].PlacedRect := R;
   RelocState[Idx].Relocated := True;
   if logger.IsInfoEnabled then
      begin
      logger.Info('[EnsureRect] %s (idx=%d) RELOCATED to (%d,%d,%d,%d)',
                   [ WindowNames[Idx]
                   ,Ord(Idx)
                   ,R.Left
                   ,R.Top
                   ,R.Right
                   ,R.Bottom
                   ]);
      end;
   Inc(CascadeIndex);

end;

{ Defined below, next to the rest of the window-opening code; the rescue path
  above it is the one caller that needs it early. }
function LclFormFor(const ID: WindowsType): TCustomForm; forward;

(* MOVE THE FORM, NOT THE WINDOW.

   Every tool window is an LCL form, and a form keeps its own idea of where it
   is.  SetWindowPos moves the native window without telling it, so Left/Top go
   stale -- and the next time anything makes the LCL push its bounds down, the
   window jumps back.  That is exactly how the band map lost NY4I's saved
   position (2026-08-25), and the rule in CLAUDE.md came out of it: position a
   form through its properties.

   THE HWND FALLBACK IS GONE, PROVED RATHER THAN ASSUMED. It was a
   SetWindowPos on tr4w_WindowsArray[aID].WndHandle when LclFormFor returned
   nil. The caller only reaches here for a window whose handle is non-zero and
   passes IsWindow -- and a tw_ window HAS a handle only because
   OpenTR4WWindow built its form, which is the object LclFormFor returns. So
   nil form and live handle cannot both be true, and the fallback could only
   ever have run with nothing to move. *)
procedure MoveWindowTo(const aID: WindowsType; const aLeft, aTop: integer);
var
   frm: TCustomForm;
begin
   frm := LclFormFor(aID);
   if (frm <> nil) and frm.HandleAllocated then
      begin
      frm.SetBounds(aLeft, aTop, frm.Width, frm.Height);
      Exit;
      end;

   if logger <> nil then
      begin
      logger.Warn('[Revalidate] %s has a window but no LCL form object -- not '
                  + 'moved. This should be unreachable.', [WindowNames[aID]]);
      end;
end;

/// <summary>
/// Re-validate OPEN window positions after a live display-topology change
/// (monitor added/removed, resolution change).  Symmetric:
///   * a window whose monitor vanished is moved onto an active monitor;
///   * a previously-rescued, untouched window whose ORIGINAL monitor has
///     returned is sent back home;
///   * if the user moved a rescued window meanwhile, its new spot is adopted.
/// Every move uses SWP_NOACTIVATE | SWP_NOZORDER so focus and z-order are never
/// disturbed during a contest.  Minimized windows are left alone.
/// </summary>
procedure RevalidateOpenWindowsOnScreen;
var
   i: WindowsType;
   CascadeIndex: integer;
   frm: TCustomForm;
   live: TRect;
   saveRect: TRect;
   stillRelocated: boolean;
begin
   CascadeIndex := 0;
   for i := tw_MAINWINDOW_INDEX to LastManagedWindow do
      begin
      (* WAS h = 0 / IsWindow(h) / IsIconic(h) -- three Win32 questions about
        an object we hold. A nil entry is a closed window (IsWindow's job, and
        the zero test's), and WindowState is what IsIconic was asking. *)
      frm := tr4w_WindowsArray[i].WndForm;
      if (frm = nil) or (not frm.HandleAllocated) or
         (frm.WindowState = wsMinimized) then
         begin
         Continue;
         end;
      live := frm.BoundsRect;

      if RelocState[i].Relocated then
         begin
         (* Rescued on an earlier change and still flagged relocated. "Moved
           since the rescue?" is the save's own decision, asked against
           PlacedRect: WndRect holds OrigRect once a save has run, so the
           comparison with it that stood here adopted every rescued window. *)
         saveRect := RelocatedWindowSaveRect(True, False,
                                             RelocState[i].PlacedRect,
                                             RelocState[i].OrigRect, live,
                                             tr4w_WindowsArray[i].WndRect,
                                             stillRelocated);
         if not stillRelocated then
            begin
            // The user moved it since the rescue -> adopt the new spot.
            RelocState[i].Relocated := False;
            tr4w_WindowsArray[i].WndRect := saveRect;
            end
         else if RectIsOnScreen(RelocState[i].OrigRect) then
            begin
            // Untouched, and its original monitor is back -> send it home.
            tr4w_WindowsArray[i].WndRect := RelocState[i].OrigRect;
            MoveWindowTo(i, RelocState[i].OrigRect.Left,
                            RelocState[i].OrigRect.Top);
            RelocState[i].Relocated := False;
            if logger.IsInfoEnabled then
               begin
               logger.Info('[Revalidate] %s (idx=%d) RESTORED to original (%d,%d)',
                           [ WindowNames[i]
                           ,Ord(i)
                           ,RelocState[i].OrigRect.Left
                           ,RelocState[i].OrigRect.Top
                           ]);
               end;
            end;
         // else: still off-screen and untouched -> leave it rescued (OrigRect kept).
         end
      else
         begin
         // Not currently relocated: rescue it if this change pushed it off-screen.
         tr4w_WindowsArray[i].WndRect := live;
         EnsureRectOnScreen(i, CascadeIndex);
         if RelocState[i].Relocated then
            begin
            MoveWindowTo(i, tr4w_WindowsArray[i].WndRect.Left,
                            tr4w_WindowsArray[i].WndRect.Top);
            NoteRelocatedPlacement(i, frm);
            end;
         end;
      end;
end;

// The saved layout from the 'windows' section of settings/tr4w.json, into
// tr4w_WindowsArray.  False when there is no such section, which is every
// settings folder written before this format existed.
//
// A window the file does not MENTION is left exactly as the array already held
// it -- TryGetLayout does not touch its arguments on a miss -- so the default
// rects computed further down still apply to it.  That matters: a zero rect is
// how LoadTR4WPOSFILE decides a window has never been placed, so a miss must
// not be reported as (0,0,0,0).
function LoadWindowLayoutFromJSON: boolean;
var
   store: TWindowLayoutStore;
   i: WindowsType;
   r: TRect;
   visible: boolean;
begin
   store := TWindowLayoutStore.Create;
   try
      Result := LoadWindowLayout(TR4WConfigFileName, store);
      if not Result then
         begin
         Exit;
         end;

      for i := tw_MAINWINDOW_INDEX to LastManagedWindow do
         begin
         r       := tr4w_WindowsArray[i].WndRect;
         visible := tr4w_WindowsArray[i].WndVisible;
         if store.TryGetLayout(WindowNames[i], r, visible) then
            begin
            tr4w_WindowsArray[i].WndRect    := r;
            tr4w_WindowsArray[i].WndVisible := visible;
            end;
         end;

      (* 0 when the file states none: MainWindowScale then falls back. *)
      SavedMainWindowScale := store.ScaleOf(WindowNames[tw_MAINWINDOW_INDEX]);
   finally
      store.Free;
   end;
end;

// ONE-TIME SEED from the binary settings/tr4w.pos, so an operator upgrading
// does not lose the layout they have.  Read EXACTLY as the old loader read it,
// same size check and same whole-array read, because the job is to reproduce
// that result rather than to improve on it.
//
// THE FILE IS READ AND LEFT IN PLACE.  Deleting it would be a destructive step
// on the operator's data with nothing to undo it, and leaving it means an older
// TR4W still finds its layout.  It simply stops being read once tr4w.json has a
// 'windows' section -- which the very next exit writes.
//
// This does read HWND and WndProcAdr bytes off disk into the array, as it
// always did; the loader below zeroes the handles and reassigns every window
// procedure from literals a few lines further on.
//
// TFileStream, NOT CreateFile/GetFileSize/ReadFile (2026-09-08, NY4I).  This
// routine POST-DATES the move to JSON, so it never had a reason to be written
// against the Win32 file API -- the RTL was already the house style when it was
// written.  Nothing about reading a fixed-size record needs a Windows handle.
//
// THE SEMANTICS ARE DELIBERATELY UNCHANGED where they were load-bearing: the
// same exact-size gate, the same single whole-array read, the file left in
// place.  The job is still to reproduce the old loader's result.
//
// TWO THINGS THAT ARE BETTER, AND BOTH WERE SILENT BEFORE.  ReadFile's byte
// count went into pNumberOfBytesRead and was never looked at, so a file that
// passed the size check and then delivered fewer bytes -- truncated, or being
// rewritten by another instance -- left the layout array PARTLY overwritten
// with whatever the read managed, and nothing said so.  ReadBuffer raises on a
// short read instead.  And every failure path returned in silence, which for a
// once-per-upgrade migration means an operator loses their window layout with
// nothing to explain it; it is reported now.
procedure SeedLayoutFromLegacyPOSFile;
var
   fs: TFileStream;
   (* AnsiString, not string. TR4W_POS_FILENAME is a FileNameType -- an array
     of AnsiChar -- and TFileStream, FileExists and the rest of the RTL file
     layer take an AnsiString. Declaring this as the UTF-16 string would
     widen the bytes on the way in and narrow them back on the way out, for
     nothing. *)
   posPath: AnsiString;
begin
   (* The buffer holds a path; LclText states the UTF-8 boundary that the
     StrPas here used to cross implicitly. *)
   posPath := LclText(CharBufferText(TR4W_POS_FILENAME));

   // Not an error and not worth a log line: the overwhelming majority of
   // startups are an operator who never had a .pos file, or whose layout has
   // already been seeded and now lives in tr4w.json.
   if not FileExists(posPath) then
      begin
      Exit;
      end;

   try
      fs := TFileStream.Create(posPath, fmOpenRead or fmShareDenyNone);
      try
         // EXACT size, as before.  A .pos from a build whose window array had
         // a different member count is not partially usable -- the records
         // would land at the wrong offsets -- so refusing it is right.
         if fs.Size <> SizeOf(tr4w_WindowsArray) then
            begin
            if logger <> nil then
               begin
               logger.Warn('[Layout] %s is %d bytes, expected %d -- not seeding ' +
                           'the window layout from it',
                           [posPath, fs.Size, SizeOf(tr4w_WindowsArray)]);
               end;
            Exit;
            end;

         fs.ReadBuffer(tr4w_WindowsArray, SizeOf(tr4w_WindowsArray));
      finally
         fs.Free;
      end;
   except
      on E: EStreamError do
         begin
         if logger <> nil then
            begin
            logger.Warn('[Layout] could not read %s -- %s: %s. The window ' +
                        'layout stays at its defaults.',
                        [posPath, E.ClassName, E.Message]);
            end;
         end;
   end;
end;

procedure LoadTR4WPOSFILE;
var
  i: WindowsType;
  Left: integer;
  CascadeIndex: integer;
begin

{$IF MAKE_DEFAULT_VALUES = true}
  Exit;
{$IFEND}
  if not LoadWindowLayoutFromJSON then
     begin
     SeedLayoutFromLegacyPOSFile;
     end;
  for i := tw_BANDMAPWINDOW_INDEX to LastManagedWindow do
     begin
     if tr4w_WindowsArray[i].WndRect.Right = 0 then
        begin
        tr4w_WindowsArray[i].WndRect.Top := 400;
        tr4w_WindowsArray[i].WndRect.Left := Ord(i) * 30;
        tr4w_WindowsArray[i].WndRect.Right := Ord(i) * 30 + 220;
        tr4w_WindowsArray[i].WndRect.Bottom := 600;
        end;
     end;
  (* Issue 340: the Intercom window opens by itself to say that a station's log
     is not being saved, and 220 pixels cut that line in half. Only the default
     size is widened; a size the operator gave it stays. *)
  with tr4w_WindowsArray[tw_INTERCOMWINDOW_INDEX] do
     begin
     if (WndRect.Right - WndRect.Left = 220) and (WndRect.Bottom - WndRect.Top = 200) then
        begin
        WndRect.Right := WndRect.Left + 460;
        end;
     end;
  // Issue #783 Phase 4: give the HamScore status window enough room for
  // the URL line and the multi-line status edit.  Default 220 x N is too
  // narrow / short.  Min: 410 wide x 270 tall.
  if tr4w_WindowsArray[tw_HAMSCOREWINDOW_INDEX].WndRect.Right -
     tr4w_WindowsArray[tw_HAMSCOREWINDOW_INDEX].WndRect.Left < 410 then
     begin
     tr4w_WindowsArray[tw_HAMSCOREWINDOW_INDEX].WndRect.Right :=
       tr4w_WindowsArray[tw_HAMSCOREWINDOW_INDEX].WndRect.Left + 410;
     end;
  if tr4w_WindowsArray[tw_HAMSCOREWINDOW_INDEX].WndRect.Bottom -
     tr4w_WindowsArray[tw_HAMSCOREWINDOW_INDEX].WndRect.Top < 270 then
     begin
     tr4w_WindowsArray[tw_HAMSCOREWINDOW_INDEX].WndRect.Bottom :=
       tr4w_WindowsArray[tw_HAMSCOREWINDOW_INDEX].WndRect.Top + 270;
     end;
  // 2026-11-24: the External loggers window lists a name, provider, state and a
  // Resync and an Edit button, so the 220 x 200 default is too small. Min: 560
  // wide x 240 tall (a window the operator sized larger keeps its size).
  if tr4w_WindowsArray[tw_EXTLOGGERSWINDOW_INDEX].WndRect.Right -
     tr4w_WindowsArray[tw_EXTLOGGERSWINDOW_INDEX].WndRect.Left < 560 then
     begin
     tr4w_WindowsArray[tw_EXTLOGGERSWINDOW_INDEX].WndRect.Right :=
       tr4w_WindowsArray[tw_EXTLOGGERSWINDOW_INDEX].WndRect.Left + 560;
     end;
  if tr4w_WindowsArray[tw_EXTLOGGERSWINDOW_INDEX].WndRect.Bottom -
     tr4w_WindowsArray[tw_EXTLOGGERSWINDOW_INDEX].WndRect.Top < 240 then
     begin
     tr4w_WindowsArray[tw_EXTLOGGERSWINDOW_INDEX].WndRect.Bottom :=
       tr4w_WindowsArray[tw_EXTLOGGERSWINDOW_INDEX].WndRect.Top + 240;
     end;
  // Issue 460: the Digital window shows lines of received text, so the
  // 220 x 200 default is too small. Floor: 400 x 200, the form's own Constraints.
  if tr4w_WindowsArray[tw_DIGITALWINDOW_INDEX].WndRect.Right -
     tr4w_WindowsArray[tw_DIGITALWINDOW_INDEX].WndRect.Left < 400 then
     begin
     tr4w_WindowsArray[tw_DIGITALWINDOW_INDEX].WndRect.Right :=
       tr4w_WindowsArray[tw_DIGITALWINDOW_INDEX].WndRect.Left + 400;
     end;
  if tr4w_WindowsArray[tw_DIGITALWINDOW_INDEX].WndRect.Bottom -
     tr4w_WindowsArray[tw_DIGITALWINDOW_INDEX].WndRect.Top < 200 then
     begin
     tr4w_WindowsArray[tw_DIGITALWINDOW_INDEX].WndRect.Bottom :=
       tr4w_WindowsArray[tw_DIGITALWINDOW_INDEX].WndRect.Top + 200;
     end;

  if tr4w_WindowsArray[tw_MAINWINDOW_INDEX].WndRect.Right = 0 then
     begin
     Left := (GetSystemMetrics(SM_CXSCREEN) - MainWindowLayoutWidth) div 2;
     tr4w_WindowsArray[tw_MAINWINDOW_INDEX].WndRect.Top := 100;
     tr4w_WindowsArray[tw_MAINWINDOW_INDEX].WndRect.Left := Left;

     (* Its place depends on the main window's real size, which does not
       exist yet: RestoreToolWindows puts it under the main window. *)
     tr4w_WindowsArray[tw_FUNCTIONKEYSWINDOW_INDEX].WndVisible := True;
     GPlaceKeysUnderMainWindow := True;

     tr4w_WindowsArray[tw_NETWINDOW_INDEX].WndRect.Right := 500;
     tr4w_WindowsArray[tw_TELNETWINDOW_INDEX].WndRect.Right := 650;
     end;
  // Issue #739: validate every restored rect against the current monitor layout
  // so a window saved on a now-absent monitor is pulled back on-screen (cascaded).
  CascadeIndex := 0;
  for i := tw_MAINWINDOW_INDEX to LastManagedWindow do
     begin
     EnsureRectOnScreen(i, CascadeIndex);
     end;
  for i := tw_BANDMAPWINDOW_INDEX to LastManagedWindow do
     begin
     tr4w_WindowsArray[i].WndForm := nil;
     end;

  // No WndProcAdr for the band map: OpenTR4WWindow's seam builds an LCL form
  // for tw_BANDMAPWINDOW_INDEX and never reaches CreateDialogIndirectParam.
  // No WndProcAdr for either dupe sheet: both are LCL forms as of 2026-08-24
  // and OpenTR4WWindow's seam builds them.
  // No WndProcAdr for the function keys window either, as of 2026-09-01 -- and
  // it was the LAST ONE. OpenTR4WWindow has tested tw_FUNCTIONKEYSWINDOW_INDEX
  // FIRST and built the LCL form since 2026-08-24, so this assignment has been
  // dead ever since: written on every start-up, read by nothing. The proc it
  // pointed at went with it.
  //
  // Every entry in tr4w_WindowsArray now has a nil WndProcAdr, which is what
  // makes OpenTR4WWindow's CreateDialogIndirectParam fallback unreachable --
  // see the note where that used to be.
  // No WndProcAdr for the SCP window: it is an LCL form as of 2026-08-24.
  // No WndProcAdr for any of the five remaining-multiplier windows: they are
  // LCL forms as of 2026-08-24.
  // Neither radio panel has a WndProcAdr: they are two instances of one LCL
  // form (uRadioPanelForm) and OpenTR4WWindow reaches them directly.
  // tw_NETWINDOW_INDEX has no WndProcAdr: it is an LCL form (uNetworkForm).
  // It could not be one until the multi-op socket stopped being delivered to
  // this window by WSAAsyncSelect.
  // tw_INTERCOMWINDOW_INDEX has no WndProcAdr: it is an LCL form
  // (uIntercomForm) and OpenTR4WWindow reaches it directly.
  // tw_POSTSCORESWINDOW_INDEX has no WndProcAdr: it is an LCL form
  // (uPostScoresForm) and OpenTR4WWindow reaches it directly.
  // Issue #783 Phase 4 -- HamScore RTC status window dialog
  // tw_HAMSCOREWINDOW_INDEX has no WndProcAdr: it is an LCL form
  // (uHamScoreForm) and OpenTR4WWindow reaches it directly.
  // No WndProcAdr for the stations window either: it is an LCL form as of
  // 2026-08-24 and OpenTR4WWindow's seam builds it.
  // tw_MP3RECORDER has no WndProcAdr: it is an LCL form (uMP3RecorderForm)
  // and OpenTR4WWindow reaches it directly.

end;

procedure scWK_RESET; // n4af 4.43.10
begin
  wkSendAdminCommand(wkRESET);
end;

(* The clock and rate displays, once a second. A plain procedure now -- it read
  none of the four arguments a TIMERPROC is given. *)
procedure OneSecondTick;
begin
  wkKeepConnected;
  UpdateTimeAndRateDisplays(True, True);
  RefreshContestTimeLeft;   (* the CONTEST TIME LEFT panel, issue 243 *)
  ClockWatchTick;           (* is the computer's clock still right, issue 416 *)
  FollowMacAppearance;      (* the Mac turned dark or light, issue 408 *)
  HamScoreScoreTick;   { builds the score the HamScore uploader posts -- see uHamScore }
  SelfSpotTick;        (* the automatic self-spot, issue 188; a no-op unless CLUSTER AUTO SELF SPOT is on *)

{$IF tDebugMode}
  // Windows.SetWindowTextA(tr4whandle, inttopchar({GetHeapStatus.TotalFree}AllocMemSize));
 // Windows.SetWindowTextA(InsertWindowHandle, inttopchar(FreeMemCount));
{$IFEND}
end;

procedure FrmSetFocus;
begin
  (* THE FORM TAKES FOCUS, not a handle. Windows.SetFocus against the
    cached tr4whandle is the same trap the title bar fell into. CanFocus
    guards the case TWinControl.SetFocus raises on and the API ignored:
    a form that is not yet visible. *)
  if (TR4WMainForm <> nil) and TR4WMainForm.CanFocus then
     begin
     TR4WMainForm.SetFocus;
     end;
end;

(* THE BANK IS uFunctionKeys.BankForModifiers, the rule the labels show
  (issue #3): Ctrl wins over Alt. Result is 0, 1 or 2 for plain, Ctrl, Alt. *)
function GetRealVirtualKey(var Key: integer): Byte;
var
  bank: byte;
begin
  bank   := LiveFunctionKeyBank;
  Key    := Key + bank;
  Result := bank div FKEY_BANK_CTRL;
end;

procedure ShowSyserror(ErrorCode: Cardinal);
begin
  (* MB_TASKMODAL was asking by hand for what an LCL dialog is by default. *)
  MessageDlg('TR4W', LclText(SysUtils.SysErrorMessage(ErrorCode)), mtError, [mbOK], 0);
end;

function YesOrNo(const Text: string): integer;
begin
   (* THE BUTTON ORDER IS THE DESKTOP'S TO DECIDE, NOT OURS -- DO NOT "FIX" IT.

     On Windows this shows [Yes] [No]; on GTK it shows [No] [Yes]. That is not
     a defect and it is not a difference in this code: Windows convention puts
     the affirmative action first, GNOME puts it last, and QuestionDlg follows
     whichever widget set the program was built against. NY4I noticed the
     reversal on Linux Mint and the decision (2026-09-09) is to keep the native
     order: "sticking with the desktop environment standard is better".

     Matching Windows on both platforms would mean building this dialog by
     hand, because the LCL defers to the platform deliberately.

     WHAT WOULD ACTUALLY BE A BUG is reading the ANSWER by position. This does
     not -- it compares the RESULT (mrYes), which is the same whichever side of
     the dialog the button is drawn on. Anything added here must do the same.

     'IsDefault' binds to the button BEFORE it, so mrNo is the default. That is
     deliberate for a question that closes the program, and it is the same on
     both platforms. *)
   if QuestionDlg('TR4W', Text, mtConfirmation,
                  [mrYes, mrNo, 'IsDefault'], 0) = mrYes then
      begin
      Result := IDYES;
      end
   else
      begin
      Result := IDNO;
      end;
end;

function YesOrNo2(const Text: string): integer;
begin
   { OK/Cancel, and OK was MB_DEFBUTTON1 -- the first button, which is what
     QuestionDlg focuses anyway, so no marker is needed here. }
   if QuestionDlg('TR4W', Text, mtConfirmation,
                  [mrOk, mrCancel], 0) = mrOk then
      begin
      Result := IDOK;
      end
   else
      begin
      Result := IDCANCEL;
      end;
end;

function HamScoreResyncWithConfirmation: boolean;
var
   answer: TModalResult;
begin
   (* THREE CHOICES, CANCEL IS BOTH THE DEFAULT AND THE ESCAPE.  Nothing is
     queued and no status text shown unless the operator picks one of the first
     two.  QuestionDlg's custom caption is a string FOLLOWING its result, and its
     parser only reads ansi/short strings, never a UnicodeString -- so every
     caption and the body go through LclText (UTF-8).  The results are compared,
     never read by position, because GTK draws the buttons in the other order.
     mrOk = re-send only, mrYes = delete first. *)
   answer := QuestionDlg('TR4W',
                         LclText(Format(SHamScoreResyncBody,
                                        [HamScoreResyncContestId])),
                         mtConfirmation,
                         [mrOk,     LclText(SHamScoreResyncOnly),
                          mrYes,    LclText(SHamScoreResyncDeleteFirst),
                          mrCancel, 'IsDefault', 'IsCancel'], 0);
   Result := (answer = mrOk) or (answer = mrYes);
   if Result then
      begin
      QuickDisplay(TC_HAMSCOREQUEUEINGFULLLOGRESYNC);
      if answer = mrYes then
         begin
         HamScoreResyncFromScratch;    // enqueue <deletelog> -- only when asked
         end;
      SendFullLogToHamScore;           // enqueue every QSO from the log
      (* QUEUEING SENDS NOTHING: the uploader posts once per cycle (two
        minutes), so without this the operator is told "queueing" and then
        sees no traffic until the next cycle, or never if TR4W is closed
        first. The text it returns is the status window's, not needed here. *)
      HamScorePushNow;
      end;
end;

function TuneOnFreqFromCallWindow: boolean;
var
  TempFreq: Cardinal;
  TempMode: ModeType;
  TempBand: BandType;
  TempVFO: Char;
  TempString: CallString;
  FilteredFreq: longint;   // read once -- see the band-fallback block below
const
  QSYSHIFT = 20000;
begin
  Result := False;
  logger.debug('[TuneOnFreq] Enter: CallWindowString="%s"', [CallWindowString]);
  if CheckCommandInCallsignWindow(CallWindowString) then
     begin
     tCleareCallWindow;
     Result := True;
     Exit;
     end;
  if length(CallWindowString) < 2 then
     begin
     logger.debug('[TuneOnFreq] Exit: length < 2');
     Exit;
     end;

  TempVFO := 'A';
  TempString := CallWindowString;

  if TempString[length(TempString)] = 'B' then
     begin
     TempVFO := 'B';
     TempString[0] := AnsiChar(Ord(TempString[0]) - 1);
     end;

  if StringIsAllNumbersOrDecimal(TempString) = False then
     begin
     logger.debug('[TuneOnFreq] Exit: not all numbers/decimal, TempString="%s"', [TempString]);
     Exit;
     end;

  TempBand := ActiveBand;
  logger.debug('[TuneOnFreq] TempBand=%d, TempString="%s"', [Ord(TempBand), TempString]);

  if not (TempBand in [Band160..Band2]) then
     begin
     // READ ONCE.  This tried the radio's frequency shifted up, then the same
     // frequency shifted down, then logged it -- three separate reads of a value
     // the polling thread is free to change between them.  A QSY landing in the
     // middle made the -QSYSHIFT fallback probe a DIFFERENT base frequency than
     // the +QSYSHIFT attempt, so the two halves of one decision disagreed, and
     // the diagnostic printed a third value again.
     //
     // A single aligned 32-bit read is atomic, so this never tore; the defect
     // was assuming three reads of one field return the same answer.
     FilteredFreq := ActiveRadioPtr.FilteredStatus.Freq;

     GetBandMapBandModeFromFrequency(FilteredFreq + QSYSHIFT, TempBand, TempMode);

     if not (TempBand in [Band160..Band2]) then
        begin
        GetBandMapBandModeFromFrequency(FilteredFreq - QSYSHIFT, TempBand, TempMode);
        end;

     if not (TempBand in [Band160..Band2]) then
        begin
        logger.debug('[TuneOnFreq] Exit: TempBand not in HF range after fallback, FilteredFreq=%d', [FilteredFreq]);
        Exit;
        end;
     end;

  TempFreq := StrToIntDef(TempString, 0);
  //3500
  // 620
  // 34
  (* THE LOWER BOUND IS GONE, not forgotten: TempFreq is a Cardinal, so
    >= 0 can never be false and the compiler says so. Removed rather than
    silenced, and rather than raising the always-true ratchet, because a
    ceiling that goes up for a tautology stops meaning anything. *)
  if TempFreq <= 999 then
     begin
     if TempFreq < 100 then
        begin
        TempFreq := TempFreq * 1000 + StartingFrequencies[TempBand];
        end
     else
        begin
        TempFreq := TempFreq * 1000 + (StartingFrequencies[TempBand] div 1000000)
          * 1000000;
        end;
     end
  else
     begin
     TempFreq := TempFreq * 1000;
     end;

  logger.debug('[TuneOnFreq] TempFreq=%u before GetBandMap', [TempFreq]);
  GetBandMapBandModeFromFrequency(TempFreq, TempBand, TempMode);
  logger.debug('[TuneOnFreq] After GetBandMap: TempBand=%d, TempMode=%d', [Ord(TempBand), Ord(TempMode)]);
  if TempBand <> NoBand then
     begin
     if ActiveRadioPtr^.RefusesFrequency(longint(TempFreq)) then
        begin
        (* It was a frequency; the text stays, to be corrected. *)
        Result := True;
        Exit;
        end;
     SetRadioFreq(ActiveRadio, TempFreq, TempMode, TempVFO);
     tCleareCallWindow; // 4.139.2
     Result := True;
     logger.debug('[TuneOnFreqFromCallWindow] Clearing Mults and QSO Needs Headers');
     TR4WMainForm.pnlMultNeedsHeader.Caption := '';
     TR4WMainForm.pnlQSONeedsHeader.Caption := '';
     end;

  {
  i := 0;
  if length(TempString) = 3 then i := tBaseFrequencys[ActiveBand];
  if pos('.', TempString) in [3, 4] then i := tBaseFrequencys[ActiveBand];
  ValChecked(TempString, f, code);

  if f > (maxdword / 1000) then Exit;
  TempFreq := round((i + f) * 1000);
  TempMode := NoMode;
  GetBandMapBandModeFromFrequency(TempFreq, TempBand, TempMode);
  // CalculateBandMode(TempFreq, TempBand, TempMode);
  if TempBand <> NoBand then
  begin
  SetRadioFreq(ActiveRadio, TempFreq, TempMode, TempVFO);
  tCleareCallWindow;
  Result := True;
  end;
  }
end;

{ THE FORM BEHIND A WINDOW INDEX, or nil for one that is still a Win32 dialog
  or has not been created yet.

  ONE MAPPING, USED BY BOTH THE OPEN PATH AND THE SAVE PATH, and that is the
  whole point of it existing.  They must agree about what a window's bounds
  MEAN, and this is exactly the defect that came of them disagreeing:

    FindAndSaveRectOfAllWindows saved Windows.GetWindowRect -- the OUTER
    rectangle, frame included.  OpenTR4WWindow restored into
    lclForm.BoundsRect.  On a form whose LCL Height is its CLIENT height, the
    saved outer height became the new client height and THE WINDOW GREW BY THE
    FRAME EVERY TIME.  NY4I's function-key window: resize it shorter, quit,
    restart, and it is back where it started -- 39 pixels taller per cycle,
    measured (BoundsRect 42 against GetWindowRect 81 on the same window).

  So the save asks the FORM when there is one, and Windows only when there is
  not.  Two lists of which windows are forms would drift; there is one. }
(* THE TABLE ANSWERS THIS NOW.

  This was a twenty-arm case mapping each tw_ id to its form global -- the same
  mapping OpenTR4WWindow performs when it opens the window, written a second
  time and kept in step by hand.

  IT ALSO ANSWERED FOR CLOSED WINDOWS, which is the half that mattered. The
  form globals outlive their windows, so this returned an object for a window
  the operator had shut, and every caller had to pair it with tWindowsExist for
  the answer to mean anything. The table holds a form only while the window is
  open, so the pairing IS the lookup. *)
function LclFormFor(const ID: WindowsType): TCustomForm;
begin
   Result := tr4w_WindowsArray[ID].WndForm;
end;

var
  (* THE LAST [SaveRect] SUMMARY, so a summary that says the same thing as the
    last one is not written again.  -1 means "no call yet", which is how the
    first call always reports. *)
  LastSaveRectOpen: integer = -1;
  LastSaveRectClosed: integer = -1;

procedure FindAndSaveRectOfAllWindows;
(* IT SAID 2,541 TIMES THAT NOTHING HAPPENED.  NY4I, on his macOS 5.0.15 log:
  "Notice several repeating no open form -> keep saved messages while it is
  running".  Measured on a ten-minute session: 2,541 of 2,992 log lines --
  85% of the file -- were [SaveRect], 21 windows x 121 autosave ticks, each
  one reporting that a window is not open so its saved rectangle was kept.

  THAT MATTERS BECAUSE THE LOG IS THE DIAGNOSTIC.  Both Linux defects found on
  2026-09-20 were read out of these files; at 85% noise the signal is buried,
  and an operator sending a log after a crash sends mostly this.

  SO THE RULE HERE IS: LOG WHAT CHANGED, NOT WHAT WAS LOOKED AT.

    - a window that is not open is COUNTED, not announced. Nothing was
      decided about it, and the count is in the summary.
    - an open window is announced only when the rect that gets SAVED actually
      differs from the one already saved -- which is the event a reader is
      looking for, and it names both rects so the decision is checkable.
    - one summary line per call, and only when it differs from the last one.
      In a steady state that is silence; the moment a window opens, closes or
      moves, it speaks.

  A reader can still answer both questions the old form answered -- "did TR4W
  save my window positions" and "what did it decide" -- from strictly fewer
  lines, because a no-op was never an answer to either.

  NOT BY RAISING THE LEVEL.  Moving this to a level nobody enables would lose
  the diagnostic rather than sharpen it; it is still Trace, and it still says
  the same things. *)
var
  tipos: WindowsType;
  temprect: TRect;
  savedBefore: TRect;
  stillRelocated: boolean;
  TempBool: boolean;
  iconic: boolean;
  lclForm: TCustomForm;
  openCount: integer;
  closedCount: integer;
  changedCount: integer;
  preservedCount: integer;
begin
  openCount      := 0;
  closedCount    := 0;
  changedCount   := 0;
  preservedCount := 0;
  for tipos := tw_MAINWINDOW_INDEX to LastManagedWindow do
     begin
     { SAVE WHAT THE RESTORE WILL READ -- see LclFormFor.  Windows only for a
       window that is still a Win32 dialog. }
     { SAVE WHAT THE RESTORE WILL CONSUME.

       MEASURED, in one call, on NY4I's bench (2026-08-26):

         GetWindowRect = (1708,837,2500,919)   792 x 82   the real window
         BoundsRect    = (1708,837,2484,880)   776 x 43   what the LCL holds
         L/T = 1708,837   W/H = 776,43   client = 776,43

       LEFT AND TOP AGREE EXACTLY.  Width and Height DO NOT: the LCL's are the
       CLIENT dimensions, and the real window is bigger by the frame -- 16 and
       39 here.

       So saving GetWindowRect and restoring through BoundsRect fed an OUTER
       size in as a CLIENT size, and the window grew by the frame EVERY restart:
       792x82 -> 808x121 in the very next sample.  NY4I: resize it shorter, quit,
       restart, and it is back where it started.

       Both sides now speak the LCL's units.  Which measure is "right" does not
       matter -- only that one object answers both questions. }
     { AND ONLY WHEN THE WINDOW IS ACTUALLY OPEN.

       WndHandle is zeroed by CloseTR4WWindow, which is how this routine has
       always known a window is shut -- GetWindowRect then failed and the saved
       rect was kept.  A CLOSED LCL FORM STILL HAS AN OBJECT AND STILL HAS A
       HANDLE, so asking the form instead threw that guard away: every closed
       window reported its hidden bounds, which differ from the saved ones, so
       the autosave saw a change EVERY TICK and rewrote the file every five
       seconds -- overwriting good saved positions with a hidden form's. }
     (* THE HANDLE TEST IS THE NIL TEST NOW. It was there because LclFormFor
       answered for CLOSED windows too, and reading a closed form's bounds
       overwrote a good saved position every tick. The table only holds an open
       window's form, so the guard is the lookup -- and the GetWindowRect
       fallback goes with it: it existed for the case where there was no form,
       which is now the case where there is no window. *)
     lclForm := LclFormFor(tipos);
     TempBool := (lclForm <> nil) and lclForm.HandleAllocated;
     if TempBool then
        begin
        temprect := lclForm.BoundsRect;
        end;

     // VISIBILITY IS ITS OWN QUESTION, asked of Windows rather than inferred
     // from whether a rectangle could be read.
     //
     // The two used to be the same answer, and correctly so: every one of these
     // was a dialog whose HWND existed only between CreateDialogIndirectParam
     // and DestroyWindow, so a rect that could be read WAS an open window.  An
     // LCL form's handle outlives its visibility -- it survives being hidden,
     // and the widget set may recreate it on its own -- so the old rule now
     // reads "hidden" as "visible".
     //
     // WndVisible is what OpenOtherWindows replays at startup, so getting it
     // wrong means a window the operator closed comes back on the next run.
     // IsWindowVisible answers for a zero handle too (False), which is the
     // closed case.
     (* A window hidden because the main window is minimised is still open
       (issue 422). *)
     tr4w_WindowsArray[tipos].WndVisible := WindowIsOpen(lclForm);
     if not TempBool then
        begin
        (* COUNTED, NOT ANNOUNCED. This was one Trace line per closed window
          per tick and it was 85% of NY4I's log. Nothing is decided here --
          the saved rect is kept because there is nothing to save from -- so
          the count in the summary below is the whole of what it had to say. *)
        Inc(closedCount);
        Continue;
        end;

     Inc(openCount);
     savedBefore := tr4w_WindowsArray[tipos].WndRect;
     iconic := (lclForm <> nil) and (lclForm.WindowState = wsMinimized);

     (* Issue #739: a window relocated at startup because its saved monitor
       was absent, and not moved since, keeps its ORIGINAL rect so reconnecting
       that display restores the layout; any other open, non-minimised window
       saves where it is (negative X/Y included). The decision is
       uWindowSnap.RelocatedWindowSaveRect, asked against PlacedRect -- asked
       against savedBefore, it alternated every call (2026-12-19). *)
     tr4w_WindowsArray[tipos].WndRect :=
        RelocatedWindowSaveRect(RelocState[tipos].Relocated, iconic,
                                RelocState[tipos].PlacedRect,
                                RelocState[tipos].OrigRect, temprect,
                                savedBefore, stillRelocated);
     RelocState[tipos].Relocated := stillRelocated;
     if stillRelocated then
        begin
        Inc(preservedCount);
        end;

     (* THE ONE EVENT WORTH A LINE: the saved rectangle is not what it was.
       Both rects are named, so the decision can be checked rather than
       trusted, and iconic/reloc are here because they are the two reasons it
       might not be the live one. *)
     if not BoundsMatch(savedBefore, tr4w_WindowsArray[tipos].WndRect) then
        begin
        Inc(changedCount);
        if logger.IsTraceEnabled then
           begin
           logger.Trace('[SaveRect] %s (idx=%d) saved=(%d,%d,%d,%d) was=(%d,%d,%d,%d) live=(%d,%d,%d,%d) iconic=%d reloc=%d',
             [WindowNames[tipos], Ord(tipos),
              tr4w_WindowsArray[tipos].WndRect.Left, tr4w_WindowsArray[tipos].WndRect.Top,
              tr4w_WindowsArray[tipos].WndRect.Right, tr4w_WindowsArray[tipos].WndRect.Bottom,
              savedBefore.Left, savedBefore.Top, savedBefore.Right, savedBefore.Bottom,
              temprect.Left, temprect.Top, temprect.Right, temprect.Bottom,
              Ord(iconic), Ord(RelocState[tipos].Relocated)]);
           end;
        end;
     end;

  (* ONE LINE PER CALL, AND ONLY WHEN IT HAS NEWS. In a steady state the
    counts repeat, and repeating them 121 times is the defect this routine was
    changed for. A window opening or closing moves the counts, a move sets
    changedCount, and either makes it speak. *)
  if logger.IsTraceEnabled and
     ((changedCount > 0)
      or (openCount <> LastSaveRectOpen)
      or (closedCount <> LastSaveRectClosed)) then
     begin
     logger.Trace('[SaveRect] %d window(s): %d open, %d closed (saved rects kept), %d changed, %d preserved',
       [openCount + closedCount, openCount, closedCount, changedCount,
        preservedCount]);
     end;

  LastSaveRectOpen   := openCount;
  LastSaveRectClosed := closedCount;
end;

function TryKillAutoCQ: boolean;
begin
  Result := False;
  if tAutoCQMode = True then
     begin
     StopAppTimer(atAutoCQ);
     tAutoCQMode := False;
     TR4WMainForm.pnlOpMode.Caption := 'CQ';
     QuickDisplay('');
     Result := True;
     end;

end;

procedure RunAutoCQ;

begin
  if tAutoCQMode = False then
     begin
     (* Not started on a message that would be refused (issue 545): the send
       says why. *)
     if MessageNeedsTwoRadioMode(FunctionKeyMemoryText(AutoCQMemory, ActiveMode, CQOpMode)) then
        begin
        SendFunctionKeyMessage(AutoCQMemory, CQOpMode);
        Exit;
        end;
     SetUpToSendOnActiveRadio;
     SetOpMode(CQOpMode);
     tAutoCQMode := True;
     TR4WMainForm.pnlOpMode.Caption := 'AutoCQ';
     SendFunctionKeyMessage(AutoCQMemory, OpMode);
     tDisplayAutoCQStatus;
     end;
end;

// ALT+I -- INCREMENT THE NUMBER IN THE EXCHANGE FIELD.
//
// TALKS TO THE CONTROL, NOT TO A WINDOW.  It used to ask Windows:
//
//     SetEntryText(TR4WExchangeEdit, ...);
//
// -- three Win32 calls addressing an LCL TEdit by dialog-item id and by HWND.
// It stopped working (NY4I, 2026-08-23: "It did not work which is why I
// asked"), and it could not have been noticed by a build: GetDlgItemInt simply
// reports lpTranslated = False and the routine does nothing at all.  A silent
// no-op is the characteristic failure of reaching an LCL control through the
// Win32 API.
//
// The object has been sitting there for exactly this.  CreateEntryField keeps
// TR4WExchangeEdit and says why: "THE OBJECT IS KEPT, not only its handle.
// Nothing reads these two yet."  Something does now.
//
// This is the worked example for the other 644 HWNDs the Win32 lint counts --
// the conversion that matters is not moving a widget into a .lfm, it is
// deleting the handle that reaches it.
procedure tAltI;
var
  value: integer;
begin
  if TR4WExchangeEdit = nil then
     begin
     Exit;
     end;

  // Not a number: do nothing, which is what lpTranslated = False meant.
  if not TryStrToInt(Trim(TR4WExchangeEdit.Text), value) then
     begin
     Exit;
     end;

  // THE LEADING SPACE IS KEPT.  The old format string was ' %u' -- the field is
  // written with one and every other writer of this field matches it, so
  // dropping it here would make the exchange shift by a character only when
  // Alt+I was used.
  TR4WExchangeEdit.Text := ' ' + IntToStr(value + 1);

  TR4WExchangeEdit.SelStart  := Length(TR4WExchangeEdit.Text);
  TR4WExchangeEdit.SelLength := 0;
end;

(* What was typed at the split prompt: a negative one is for the inactive radio. *)
procedure TransmitOnTypedFrequency(Freq: integer);
var
  RadioToSet: RadioPtr {RadioType};
  TXVFOLetter: char;
begin
  RadioToSet := ActiveRadioPtr {ActiveRadio};

  if Freq < -2 then
     begin
     Freq := Freq * (-1);
     RadioToSet := InActiveRadioPtr {InactiveRadio};
     end;

  if (Freq = 0) then
     begin
     PutRadioOutOfSplit(ActiveRadio);
     end;
  if (Freq = -0) then
     begin
     PutRadioOutOfSplit(InactiveRadio);
     end;
  Freq := CompleteTypedFrequency(Freq, RadioToSet.BandMemory);
  (* Refused, the transmit VFO stays where it was, and split would transmit
    there (issue 345). Nothing is changed. *)
  if (Freq > 1000000) and RadioToSet.RefusesFrequency(Freq) then
     begin
     exit;
     end;
  // Same rule as the exit branch: a reporting radio's split state comes
  // from the radio, so do not shadow it here either.
  if not RadioToSet.HasCapability(rcReadSplit) then
     begin
     InSplit := True;
     end;
  if Freq > 1000000 then
     begin
     // SetRadioFreq(ActiveRadio, Freq, ActiveMode, 'B');
     // Issue 38: the radio names its split transmit VFO.  'B' for every
     // radio but one that tracks a selectable receive VFO (the TS-890),
     // which answers the VFO it is not receiving on.  Asked ONCE, and the
     // split is told the same VFO the frequency went to.
     TXVFOLetter := RadioToSet.SplitTransmitVFOLetter;
     RadioToSet.SetRadioFreq(Freq, RadioToSet.ModeMemory, TXVFOLetter);
     // SetRadioFreq(RadioToSet, Freq, ModeMemory[RadioToSet], 'B'); {KK1L: 6.73}
     // PutRadioIntoSplit(RadioToSet); {KK1L: 6.73}
     RadioToSet.PutRadioIntoSplitTransmittingOn(TXVFOLetter);
     SplitFreq := Freq;
     // Same rule as the exit branch: a reporting radio's split state comes
     // from the radio, so do not shadow it here either.
     if not RadioToSet.HasCapability(rcReadSplit) then
        begin
        InSplit := True;
        end;
     end;
  BandMapCursorFrequency := Freq; {KK1L: 6.68 Band map tracks transmit freq}
  DisplayBandMap;
end;

procedure tr4w_alt_n_transmit_frequency;
var
  Freq: integer;
begin
  begin

    // "-" is a TOGGLE, but InSplit only records split that TR4W ITSELF set -- it is
    // assigned nowhere except in this routine.  When the RADIO is already in split
    // (set at the front panel, or still in split when the program starts), InSplit
    // is False while the radio window's split indicator and the TC_SPLIT_WARN banner
    // are both on, because those are driven from rig.CurrentStatus.Split
    // (uRadioPolling DisplayCurrentStatus).  "-" then fell through to the "enter a
    // transmit frequency" branch and the operator had to press it twice to get out.
    // Consult the radio's state as well: CurrentStatus.Split is read back on radios
    // that report split and mirrors the commanded state on those that don't, so this
    // is a superset of InSplit and cannot regress a radio that worked before.
    if InSplit                            or 
       ActiveRadioPtr.CurrentStatus.Split then
       begin
       PutRadioOutOfSplit(ActiveRadio); // n4af 4.47.5
       PutRadioOutOfSplit(InActiveRadio);
       // THE RADIO IS THE SOURCE OF TRUTH.  For a radio that REPORTS split,
       // InSplit is not maintained at all -- the condition above already reads
       // ActiveRadioPtr.CurrentStatus.Split, so the radio's own broadcast drives
       // everything and the program cannot show a state the rig is not in.
       //
       // Only a radio that CANNOT report split needs the shadow flag, because
       // there the commanded state is the only state there is.
       //
       // Do NOT simply skip the clear for reporting radios: NOTHING else in the
       // program writes InSplit (it is assigned in exactly three places, all
       // here), so leaving it True stranded the flag and every later '-' re-ran
       // this branch and appeared to do nothing.
       if not ActiveRadioPtr.HasCapability(rcReadSplit) then
          begin
          InSplit := False;
          end;
       exit;
       end;

    Freq := QuickEditFreq(TC_TRANSMITFREQUENCYKILOHERTZ, 10);

    TransmitOnTypedFrequency(Freq);
  end;
end;

procedure tr4w_toggle_sidetone;
begin
  if (ActiveMode = Phone) and DVPActive then
     begin
     ReviewBackCopyFiles
     end
  else if CWToneNow <> 0 then
     begin
     (* A SESSION MUTE (issue 487), never the setting: CW TONE stays what
       Preferences saved, and unmuting returns to it. *)
     CWMonitorMuted := True;
     AddStringToBuffer('', CWToneNow);
     NoSound;
     end
  else
     begin
     CWMonitorMuted := False;
     AddStringToBuffer('', CWToneNow);
     end;
end;

procedure tClearDupesheet_Ctrl_K;
begin
  tInputDialogWarning := True;
  if QuickEditResponse(TC_YESTOCLEARTHEDUPESHEET, 3) = 'YES' then
     begin
     tClearDupesheet;
     end;
end;

procedure tClearDupesheet;

begin

  tUpdateLog(actSetClearDupesheetBit);
  UpdateTotals2;
  ClearAllDupeSheets;

  QuickDisplay(TC_DUPESHEETCLEARED
    { To restore, delete RESTART.BIN and start program over.'});

  // callsignsList.DisplayDupeSheet(@Radio1 {ActiveBand, ActiveMode}); //n4af 4.38.7
  CallsignsList.DisplayDupeSheet(@Radio2 {ActiveBand, ActiveMode});
  // n4af 4.38.7
  SpotsList.ResetSpotsDupes;
  // ResetBandMapDupes;
  DisplayBandMap;
  UpdateAllStationsList;

  ShowInformation;
end;

procedure tr4w_add_note_in_log;
var
  s: ShortString;
  i: integer;
begin
  tInputDialogLowerCase := True;
  s := QuickEditResponse(TC_NOTE, 80);
  i := length(s);
  logger.info('******* User added note: [%s]', [s]);
  if i = 0 then
     begin
     Exit;
     end
  else if i > 80 then
     begin
     i := 80;
     end;
  TempRXData.Clear;
  TempRXData.ceRecordKind := rkNote;
  SetNoteText(TempRXData, Copy(s, 1, i));
  (* WHERE THE NOTE WAS WRITTEN (issue 21): the active radio's frequency, read
    as ParametersOkay reads it for a QSO. The band, mode, operator and time
    are stamped by AddRecordToLogAndSendToNetwork. Nothing that lies inside
    the note's text region (ExtMode, ceRadio -- see uLogNote) is set here:
    the text overwrites it. *)
  TempRXData.Frequency := ActiveRadioPtr.LastDisplayedFreq;
  AddRecordToLogAndSendToNetwork(TempRXData);
end;

var
   (* THE CALL THE LAST LOOKUP WAS SENT FOR, '' once the call window has been
     emptied. Written by the routines below and by nothing else. *)
   LookupSentForCall: CallString;

procedure ForgetBroadcastLookup;
begin
   LookupSentForCall := '';
end;

procedure BroadcastLookupForAcceptedCall(const aCall: CallString);
begin
   if (Length(aCall) < 3) or (aCall = LookupSentForCall) then
      begin
      Exit;
      end;
   BroadcastLookupForCall(aCall);
end;

procedure BroadcastLookupForCall(const aCall: CallString);
var
   lookup: ContestExchange;
begin
   if not UDPBroadcaster.Enabled(usLookup) then
      begin
      Exit;
      end;
   (* A FRESH RECORD, NOT TempRXData. The Space path set only the call on that
     shared global and broadcast whatever else it held -- the last log record
     LoadinLog read into it, or a note -- and BuildUDPContact reads the band,
     mode, contest, time and operator too. These are the fields
     AddRecordToLogAndSendToNetwork stamps on a new record; the frequency is
     read from the radio by BuildUDPContact for a lookup. *)
   ClearContestExchange(lookup);
   lookup.Callsign := aCall;
   lookup.Band := ActiveBand;
   lookup.Mode := ActiveMode;
   lookup.ceContest := Contest;
   lookup.ceOperator := CurrentOperator;
   tGetQSOSystemTime(lookup.tSysTime);
   LookupInfoToUDP(lookup);
   LookupSentForCall := aCall;
end;

procedure tr4w_log_qso_without_cw;
var
  PeviousCWEnable: boolean;
  PeviousDVPEnable: boolean;
  PreviousBeSilent: boolean;
begin
  (* THE SESSION GATE (issue 487 deleted Config.CWEnable, its second copy,
    which is what this bracket used to clear). Restored below; never saved. *)
  PeviousCWEnable := CWEnabled;
  PeviousDVPEnable := Settings.Dvk.Enable;
  PreviousBeSilent := BeSilent;

  CWEnabled := False;
  Settings.Dvk.Enable := False;
  BeSilent := True;

  ProcessReturn;

  CWEnabled := PeviousCWEnable;
  Settings.Dvk.Enable := PeviousDVPEnable;
  BeSilent := PreviousBeSilent;
end;

(* START THE INSTANCE FILE > OPEN LOG ASKED FOR, if it asked (issue 218).

  CALLED FROM tr4w_ShutDown AFTER LogStoreClose AND BEFORE THE LOGGER GOES:
  everything ExitProgram does has been done and the log is closed, and
  RunProgram reports a failed start through the logger, which must still
  exist (see the HamScore note in tr4w_ShutDown for what logging through a
  freed one does). The child still has to wait for this process to release
  the single-instance mutex, which only its exit does -- that is what
  --wait-for-instance= tells it; see uOpenLogRelaunch.

  A FAILED START IS LOGGED AND THE EXIT GOES ON. This process is past the
  point of no return -- the radios are shut down and the log is closed -- and
  coming back to life would be a contest session with neither. *)
procedure StartRequestedRelaunch;
var
   exe:  string;
   args: TRelaunchArgs;
begin
   if not TakeRelaunchRequest(exe, args) then
      begin
      Exit;
      end;

   logger.Info('[OpenLog] starting %s on %s', [exe, args[0]]);
   (* RunProgramIndependent, not RunProgram: the child must inherit none of
     this process's sockets -- see that routine. *)
   if not RunProgramIndependent(exe, args) then
      begin
      logger.Error('[OpenLog] the new instance did not start; TR4W exits ' +
                   'without it. Start TR4W by hand on %s', [args[0]]);
      end;
end;

procedure tr4w_ShutDown;
begin
  { PTTOff; // 4.113.1
  scWK_RESET; // 4.113.1
  WkClose; // 4.113.1 }

  // Backstop only.  The call that MATTERS is at the top of ExitProgram --
  // by the time this runs the radios are already disconnected.  Left here
  // for any exit path that does not go through ExitProgram; it reports
  // honestly when there is nothing left to talk to.
  PutAllRadiosIntoReceive;

  (* The digital program (fldigi / MMTTY) comes down only if TR4W started it
    (NY4I, 2026-12-14); one already running when TR4W met it is left alone. *)
  StopDigitalProgramIfOwned(True);

  (* ExitProgram stopped the keyer. What that told the YCCC box is still being sent by
    a thread, which ExitProcess would cut short: this waits for it. *)
  YCCCShutDown;

  if IsDXLabPathfinderRunning then
     begin
     StopDXLabPathfinder;
     end;
  if Assigned(wsjtx) then
     begin
     wsjtx.Stop;
     FreeAndNil(wsjtx);
     end;

  (* The N1MM log listener (issue 45): its sockets close and any record still
    queued is logged (Stop's drain), so this stays before the log closes. *)
  N1MMLogListenerShutdown;

  // Before the radios go away.  Stop detaches the polling hook first, so the
  // poll loop cannot enter a server that is tearing its sessions down, and
  // each session's disconnect unkeys a transmitter that client was holding.
  if Assigned(TCIServer) then
     begin
     TCIServer.Stop;
     FreeAndNil(TCIServer);
     end;

  if assigned(externalLogger) then
     begin
     FreeAndNil(externalLogger);
     end;

  { A PANADAPTER MAY STILL HOLD EITHER RADIO.  Release it before the object
    goes, while StopSpectrum can still join the reading thread -- the same
    contract RadioObject.ShutDownRadioInterface honours on a profile change.

    DETACH, DO NOT CLOSE.  Closing records visible=False, which at exit would
    quietly discard "this window was open" and stop it reopening next run. }
  PanadapterRadioGoingAway(Radio1.tFactoryObject, False);
  PanadapterRadioGoingAway(Radio2.tFactoryObject, False);

  if Radio1.tFactoryObject <> nil then
     begin
     FreeAndNil(Radio1.tFactoryObject);
     end;

  if Radio2.tFactoryObject <> nil then
     begin
     FreeAndNil(Radio2.tFactoryObject);
     end;


  (* CLOSE THE LOG DATABASE. NOTHING ELSE EVER DID.

    THE SYMPTOM WAS STRAY FILES: every contest left a .db-wal and a .db-shm
    behind (NY4I, 2026-09-02). SQLite deletes both when the LAST connection
    closes cleanly, and keeps them when a process "exits without cleanly
    shutting down the database connection" -- which is precisely what this
    program did, on every run.

    THE CAUSE IS THREE LINES BELOW: ExitProcess. It terminates immediately, so
    no unit finalization runs, no destructor runs, and TLogDatabase.Destroy --
    which does close the connection properly -- was never reached. LogStoreClose
    existed, was correct, and had NO CALLERS anywhere in the tree.

    SO THE STRAY FILES WERE THE SMALL HALF OF IT. LogStoreClose also runs
    CaptureConfigurationOnClose, so the contest configuration was never recorded
    into the log at close either. A .db-wal is visible; that is not.

    BEFORE THE LOGGER GOES, deliberately -- the capture reports its own failures
    through it, and this is the last moment those reach the file.

    LEFT-OVER FILES FROM EARLIER RUNS ARE NOT OURS TO DELETE. A -wal holds
    COMMITTED transactions that are not yet checkpointed into the .db, so
    removing one by hand loses QSOs. The only safe disposal is the one SQLite
    documents: open the database and close it cleanly -- which, from this commit
    on, simply happens the next time that contest is opened. *)
  (* STOP THE HAMSCORE UPLOADER WHILE THE LOGGER STILL EXISTS (issue #783).
    The worker thread is not holding sockets when the process exits, which is the
    point of waiting for it. This was a `finally` at the bottom of tr4w.lpr, below
    the message loop, which never returns (the exit path is ExitProcess), so the
    clean shutdown ran nowhere until it moved here.

    IT WAS BELOW `FreeAndNil(logger)` FOR A WHILE, AND THE EXIT CRASHED (2026-10-29;
    the mechanism below is read from the code and the log, not from a captured stack).
    Log4D's hierarchy OWNS every logger and each child points at its parent, so
    freeing `logger` leaves 'TR4WDebugLog.HamScore.Uploader' -- and the
    uploader's last words, "Worker thread exiting" -- logging through a freed
    parent. HamScoreShutdown's own first line, "Shutdown requested", did the same
    on the main thread; it never reached the file, the exception skipped
    ExitProcess, and the LCL was torn down under the process (c0000005 in
    ThemeServices and TApplication.ReleaseComponents, reported only by Windows
    because the logger was already gone). With HAMSCORE off the routine exited
    before logging, which is why nothing happened until it was enabled. *)
  (* THE FIRE-AND-FORGET WORKERS DELIVER NOTHING FROM HERE ON (review M15): a
    callbook reply or a version answer arriving during the exit would otherwise
    fill a wizard or open a question box over a closing program. Neither is
    joined -- see each routine for why and what that leaves. *)
  CallbookLookupsShutdown;
  VersionCheckShutdown;
  HamScoreShutdown;
  (* THE BACKUP COPIER FIRST, BOUNDED (issue #98 step 2): it waits at most
    BACKUP_COPY_SHUTDOWN_MS for a copy to a share, and holds no SQLite object,
    so it never delays the log's close for long and never needs it. Before the
    logger goes, because its last word is a log line. *)
  (* THE PERIODIC BACKUP'S WORKER BEFORE IT (issue 350): a run in progress
    may still be handing its published file to the copier, and it reads the
    log through connections of its own, so it ends before the log closes. It
    waits for that run to finish -- verified and published, or reported
    failed -- and drops a request that had not started. *)
  PeriodicBackupStop;
  BackupCopyStop;
  LogStoreClose;

  StartRequestedRelaunch;

  (* THE LOGGER IS NOT FREED HERE, AND NEVER WAS OURS TO FREE (2026-11-15).
    `logger` comes from TLogLogger.GetLogger, so Log4D's hierarchy OWNS it:
    TLogHierarchy.Clear frees every logger it holds when Log4D finalises.
    Freeing it here was a double free on every path that reaches Log4D's
    finalization (Halt, off Windows), and it left every other reference to the
    same object dangling -- uRadioHamLibDirect holds its own
    GetLogger('TR4WDebugLog'), the SAME instance, and its finalization logged
    through the freed object; each child logger's parent pointer went the same
    way. Left alone, the logger lives until Log4D's finalization, which runs
    after every unit that logs (they all depend on Log4D), so no finalizer can
    log through a freed logger and none needs a guard. The file appender is on
    the ROOT logger (TLogBasicConfigurator.Configure), so this free never closed
    or flushed the file either. On Windows nothing changes: ExitProcess below
    runs no finalization. *)
  if Assigned(logger) then
     begin
     logger.Info('------------------------------Program shutdown----------------------------');
     end;
  // HamScoreShutdown is not here: it must run while the log is still being written. See above BackupCopyStop.

  (* NOTHING TO UNREGISTER. The matching RegisterClass in uProgramMain is gone
    (2026-09-06): it registered a window class that no CreateWindowEx names,
    because the main window is an LCL form. Unregistering a class that was
    never registered simply fails, which is why this never reported anything.

    The original carried a note worth keeping: the call had to be qualified,
    because an unqualified UnregisterClass binds to Classes.UnregisterClass --
    a completely different routine that deregisters a streaming class. ny4i,
    Issue 145. *)
  (* ZERO, NOT hInstance. This passed the MODULE HANDLE as the process exit
    code, so every clean shutdown of TR4W reported 4194304 ($400000, the
    default image base) to whatever launched it. Any script that checks an
    exit code -- a CI step, a harness, an operator's batch file -- reads that
    as a failure, and it has been the value since the D7 tree. *)
{$IFDEF WINDOWS}
  ExitProcess(0);
{$ELSE}
  (* Halt, NOT ExitProcess -- AND THE DIFFERENCE IS REAL, WHICH IS WHY THIS IS
    NOT A SWAP ON WINDOWS TOO.

    Halt runs FINALIZATION SECTIONS; ExitProcess does not. Every unit with a
    `finalization` block gets to run one way and not the other, and this tree
    has several that free objects and close files there -- uNet's GNetLock and
    tNet_Event among them. Something may be relying on them NOT running, and
    finding out means reading each one, so unifying the two is a DECISION
    about shutdown rather than a portability fix.

    Off Windows there is no ExitProcess to choose, so Halt it is; on Windows
    nothing changes until that decision is made. Recorded in
    docs/WIN32_ARTIFACT_SWEEP.md. *)
  Halt(0);
{$ENDIF}

end;

procedure ShowBeamAndHeadingInVHFContest(WindowString: CallString);
var
  Grid: GridString;
label
  1;
begin
  if Settings.Bands.VhfEnabled then
     begin
     1:
     Grid := RemoveFirstString(WindowString);
     if Grid = '' then
        begin
        Exit;
        end;
     if length(Grid) >= 4 then
       if LooksLikeAGrid(Grid) then
          begin
          DisplayBeamHeading(CallWindowString, Grid);
          end;
     goto 1;
     end;
end;

(* THE PARK AT THE CARET OF THE EXCHANGE, in the line under the entry fields --
  issue 515: the park just typed, not the first one. A word that is no park,
  or not yet one, leaves the line as it is, so nothing flickers on the way. *)
procedure ShowParkAtCaret;
var
  park: string;
  complete: boolean;
begin
  (* THE CONTEST SAYS WHETHER IT HAS PARKS -- OffersParkTools, the answer the
    Tools menu asks (True for POTA alone); this was a test of the session's
    exchange shape, RSTAndPOTAPark, which POTA alone runs (M11 S7). Its
    identity: the answer depends on no station. *)
  if (TR4WExchangeEdit = nil) or
     (not ContestIdentity(Contest).OffersParkTools) or
     (not POTAParksLoaded) then
     begin
     Exit;
     end;
  park := TypedParkAt(EntryText(TR4WExchangeEdit), TR4WExchangeEdit.SelStart,
                      OwnParkPrefix, complete);
  if park = '' then
     begin
     Exit;
     end;
  if GetPOTAParkName(park) <> '' then
     begin
     QuickDisplay(park + ' ' + GetPOTAParkName(park));
     end
  else if complete then
     begin
     QuickDisplay(UnicodeFormat(SParkNotInParkList, [park]));
     end;
end;

procedure ExchangeWindowChange;
var
  TestString: Str80;
  TempString: Str160;
  TempExchange: ContestExchange;
  DQTH: boolean;
begin
  ExchangeWindowString := ShortString(AnsiString(EntryText(TR4WExchangeEdit)));
  if Settings.Bands.VhfEnabled then
     begin
     ShowBeamAndHeadingInVHFContest(ExchangeWindowString);
     end;

  if DomesticCountryCall(CallWindowString) then
    if DoingDomesticMults then
       begin
       TempString := ExchangeWindowString;
       while TempString <> '' do
          begin
          TestString := RemoveFirstString(TempString);

          // if Contest in [NAQSOCW, NAQSOSSB] then
          // if TempString <> '' then Continue;

          // if ActiveDomesticMult = RDADistrict then
          // if length(TestString) <> 4 then TestString := '';
          if TestString = '' then
             begin
             Exit;
             end;
          logger.debug('[ExchangeWindowChange] Setting TempExchange.QTHString to (%s)', [TestString]);
          TempExchange.QTHString := TestString;
          DQTH := FoundDomesticQTH(TempExchange);
          if not DQTH then
             begin
             DispalayNewMult(SW_HIDE);
             //Exit;
             Continue;

             end;
          // if not DQTH then TempExchange.DomMultQTH := '' ;
          // strU(TempExchange.DomMultQTH);
          VisibleLog.SetMultStatus(CallWindowString, TempExchange.DomMultQTH);
          if DQTH then
             begin
             Exit;
             end;
          end;
       end;

  ShowParkAtCaret;
end;

(* THE CONTEST'S WARNING FOR THE RADIO'S FREQUENCY, AS A NOTICE -- M9b.

  Was WagCheck: `if Contest = WAG` at the call site and WAG's kHz windows
  here (n4af, 4.31.4 / 4.90.3). Where a sponsor wants no QSO is the
  contest's, so the windows and the words are
  TContestBase.CallEntryFrequencyWarning; what stays here is the UI's half --
  which radio, which mode, and how a warning is shown.

  THE MODE IS ActiveMode (2026-12-16, WAG's segments differ by mode): the
  mode the rest of the main window reads. uRadioPolling sets it from the
  active radio's filtered status and never to NoMode (the radio's own
  CurrentStatus.Mode can be NoMode before it reports). It can lag the
  frequency read here by one poll. *)
procedure ShowCallEntryFrequencyWarning;
var
  warning: string;
begin
  warning := ContestIdentity(Contest).CallEntryFrequencyWarning(
                ActiveRadioPtr.CurrentStatus.Freq div 1000, ActiveMode);
  if warning <> '' then
     begin
     QuickDisplay(warning);
     end;
end;

procedure EndAutoSendOfTheCall;
begin
   (* Left on, the next call was sent from its first letter: after Escape once the CW had
     gone out, and after a call backspaced out (NY4I, 2026-12-25 and 2026-12-29). *)
   tAutoSendMode := False;
   (* Backspace in a call being sent sets it, and it keeps auto-send from starting. *)
   EditingCallsignSent := False;
end;

procedure CallWindowChange;
var
  nCmdShow: integer;
begin

  // Split warning is driven by DisplayCurrentStatus (uRadioPolling) on confirmed
  // state transitions — not here, where CurrentStatus.Split may be stale.
  // CallDataBase.ClearDataEntry;
  TR4WMainForm.pnlName.Caption := '';
  TR4WMainForm.pnlUserInfo.Caption := '';
  TR4WMainForm.pnlUserInfo.Hint := '';  // a clicked spot's comment (issue 247)

  ShowCallEntryFrequencyWarning;

  CallWindowString := ShortString(AnsiString(Copy(EntryText(TR4WCallEdit), 1,
                                                  CallstringLength)));

  CallWindowEmpty := CallWindowString[0] = #0;
  if CallWindowEmpty then
     begin
     CallsignIsTypedByOperator := False;
     end;

  CallsignIsPastedFromBandMap := False;

  CallWindowKeyUpProc;
  ShowPartialCallMults(CallWindowString);
  // if VHFBandsEnabled then ShowBeamAndHeadingInVHFContest(CallWindowString);

  if CallWindowString = '' then
     begin
     (* NO CALL, SO NOTHING HAS BEEN SENT TO ANYONE. Backspacing a call out
       (rather than Escape) left both flags set, and the next caller's Enter
       transmitted nothing. *)
     CallAlreadySent := False;
     ExchangeHasBeenSent := False;
     EndAutoSendOfTheCall;
     ForgetBroadcastLookup;
     ShowElement(mweNewMultStatus, False);
     if OpMode = CQOpMode then
        begin
        if OpMode2 = SearchAndPounceOpMode then
           begin
           OpMode2 := CQOpMode;
           ShowFMessages(0);
           tCleareExchangeWindow;
           end;
        end;
     end;

  CallsignsList.CreatePartialsList(CallWindowString);

  {MASTER}

  nCmdShow := SW_HIDE;
  if length(CallWindowString) > 2 then
  begin
{$IF SCPDEBUG}
    nCmdShow := integer(scpFoundCallsign(@CallWindowString, MasterListBox,
      nil));
{$ELSE}
    if (Settings.Scp.MinimumLetters > 0) then
       begin
       ClearMasterListBox;
       if VisibleLog.SuperCheckPartial(CallWindowString, True, ActiveRadioPtr)
         then
          begin
          nCmdShow := SW_SHOWNORMAL;
          end;
       end;
{$IFEND}
  end;

  ShowElement(mweMasterStatus, nCmdShow <> SW_HIDE);
  if not InactiveRigCallingCQ then //n4af 04.40.2
     begin
     ShowInformation;
     end;

  if Settings.Network.ShowTypedCallsign then
     begin
     SendStationStatus(sstCallsign);
     end;

end;

function MainWindowHandle: THandle;
begin
   if TR4WMainForm = nil then
      begin
      Result := 0;
      Exit;
      end;
   Result := TR4WMainForm.Handle;
end;

(* THE ROUNDED-CORNER CODE IS GONE (2026-09-07). The window wears whatever
  corners the platform gives it.

  ApplyDWMRoundedCorners asked the DWM compositor for Windows 11 corners --
  DwmSetWindowAttribute(DWMWA_WINDOW_CORNER_PREFERENCE, DWMWCP_ROUND) -- with a
  Windows 10 fallback that clipped the window to a CreateRoundRectRgn.

  THE LCL HAS NO EQUIVALENT, and that was checked rather than assumed: neither
  DWMWA_WINDOW_CORNER_PREFERENCE nor DWMWCP appears anywhere in Lazarus, and the
  widgetset touches DwmApi in exactly one place (win32winapi.inc:1834) for
  DWMWA_EXTENDED_FRAME_BOUNDS. So this could only ever have been a raw Win32
  call, and it brought a LoadLibrary/GetProcAddress/FreeLibrary of its own on
  every invocation -- duplicating work FPC's DwmApi unit already does at unit
  initialisation.

  NY4I, 2026-09-07: "remove the win32 specific rounded corners code to be pure
  LCL. We will live with it or write a cross platform class we can use on our
  code, but that is not needed now."

  A DEFECT DIES WITH IT, worth recording in case the cross-platform version is
  ever written. The callers' comment said "DWM rounding is compositor-managed;
  no reapplication needed after move" -- true of the Windows 11 path and NOT of
  the fallback, which sized a region from the window as it stood at that
  instant. The main window became resizable earlier the same day, so on Windows
  10 the region would have stopped matching the frame the first time an operator
  dragged it. *)

procedure PlaceBottomBand(const aWS, aBandWidth: integer);
var
  e: TMainWindowElement;
  r: Types.TRect;

  (* Bounds from a rectangle, stretched across the band, through the setter
    that names the control. *)
  procedure PlaceBar(const aBar: TMainProgressBar; const aRect: Types.TRect);
  var
     s: Types.TRect;
  begin
     s := StretchRect(aRect, aBandWidth, aWS);
     SetProgressBounds(aBar, s.Left, s.Top, s.Right - s.Left, s.Bottom - s.Top);
  end;

  (* THE FONT HEIGHT GOES ACROSS UNCHANGED: SetEntryFieldBounds re-fonts only
    when it differs, so a re-stretch at the same ws recreates no window. *)
  procedure PlaceEntry(const aField: TTR4WEntryField; const aRect: Types.TRect);
  var
     s: Types.TRect;
  begin
     s := StretchRect(aRect, aBandWidth, aWS);
     SetEntryFieldBounds(aField, s.Left, s.Top, s.Right - s.Left, s.Bottom - s.Top,
                         EntryFontHeight(aWS));
  end;

begin
  for e := Low(TMainWindowElement) to High(TMainWindowElement) do
     begin
     if (not ElementHasPanel(e)) or (ElementBand(e) <> mbBottom) then
        begin
        Continue;
        end;

     (* THE MINITOUR ROW narrows the quick-command panel to make room for the
       tour's bar and readout (below). Chosen here rather than corrected
       afterwards, so a second layout does not move the panel twice. *)
     if (e = mweQuickCommand) and MinitourRowShown(Settings.Contest.MinitourDuration) then
        begin
        r := MinitourQuickCommandRect(aWS);
        end
     else
        begin
        r := ElementRect(e, aWS);
        end;
     r := StretchRect(r, aBandWidth, aWS);
     if MainElement(e) <> nil then
        begin
        MainElement(e).SetBounds(r.Left, r.Top, r.Right - r.Left, r.Bottom - r.Top);
        end;
     end;

  (* THE AUTO-SEND ARROW'S LEFT EDGE moves with the character count, so it is
    DisplayAutoSendCharacterCount's to set -- after the loop above, which put
    the arrow at its TWindows[] column. It stretches its origin the same way. *)
  DisplayAutoSendCharacterCount;

  (* DESIGNED IN uMainForm.lfm; positioned here, like every other element.
    The two colour arguments these calls used to carry are gone -- see the
    note on the progress bars in uMainForm: 5.x's comctl32 v6 manifest made
    the themed control ignore them (D7's manifest did not, issue 484). *)
  PlaceBar(mpbLastHour, LastHourBarRect(aWS));
  PlaceBar(mpbRate, RateBarRect(aWS));

  PlaceEntry(efCall, EntryFieldRect(efrCall, aWS));
  PlaceEntry(efExchange, EntryFieldRect(efrExchange, aWS));

  (* THE ENTRY AREA'S LOG STATUS, in cells nothing else uses (uEntryStatus). *)
  r := StretchRect(EntryStatusRect(aWS), aBandWidth, aWS);
  SetEntryStatusBounds(r.Left, r.Top, r.Right - r.Left, r.Bottom - r.Top,
                       EntryStatusFontHeight(aWS));

  (* THE EXCHANGE ABOUT TO BE SENT, above the call field (issue 355). *)
  r := StretchRect(SentExchangeRect(aWS), aBandWidth, aWS);
  SetSentExchangeBounds(r.Left, r.Top, r.Right - r.Left, r.Bottom - r.Top,
                        SentExchangeFontHeight(aWS));

  (* THE MINITOUR ROW: the tour's bar and readout, beside the quick-command
    panel the loop above narrowed. *)
  if MinitourRowShown(Settings.Contest.MinitourDuration) then
     begin
     r := StretchRect(TourDurationTextRect(aWS), aBandWidth, aWS);
     SetTourDurationBounds(r.Left, r.Top, r.Right - r.Left, r.Bottom - r.Top);
     (* NOT A TProgressBar ANY MORE (issue 484) -- see uMainForm's note on the
       progress bars -- so not PlaceBar; the same stretch. *)
     r := StretchRect(TourDurationBarRect(aWS), aBandWidth, aWS);
     SetTourBarBounds(r.Left, r.Top, r.Right - r.Left, r.Bottom - r.Top);
     end;
end;

procedure LayOutMainWindow(const aWS: integer);
var
  e: TMainWindowElement;
  r: Types.TRect;
begin
  (* THE SCALE GLOBALS FIRST: everything below, and PositionMainGrids, reads
    them. At startup they already hold aWS (SetWindowSize ran), so this
    changes nothing there. *)
  ApplyMainWindowScale(aWS);

  (* THE BANDS FIRST, at this scale's sizes. The log (alClient) takes what
    they leave; it is given only its row height and font here. *)
  PlaceMainBands(TopBandHeight(aWS), NeedsBlockWidth(aWS), BottomBandHeight(aWS));
  ScaleMainLogGrids(LogRowHeight(aWS));

  (* THE TWindows[] PANELS: bounds and font, each in its own band. What each
    one IS -- bevel, alignment, visibility, colours, a fixed caption --
    CreateMainWindow set once.

    THE PANEL'S OWN SetBounds, NOT A GUARDED SETTER: ElementUsable asks for a
    window as well, and CreateMainElement, which placed these before, checked
    only for nil. The font setter below does ask for a window, as it always
    did. *)
  for e := Low(TMainWindowElement) to High(TMainWindowElement) do
     begin
     if not ElementHasPanel(e) then
        begin
        Continue;
        end;

     (* THE BOTTOM BAND'S PANELS ARE PlaceBottomBand's, below: stretched. *)
     if (ElementBand(e) <> mbBottom) and (MainElement(e) <> nil) then
        begin
        r := ElementRect(e, aWS);
        MainElement(e).SetBounds(r.Left, r.Top, r.Right - r.Left, r.Bottom - r.Top);
        end;

     // tWM_SETFONT handed the control an HFONT; an LCL control paints from its
     // own TFont, so the SHAPE goes across instead.  These are the same three
     // numbers tCreateFont was given for MainFont.  The WSJT-X indicator and
     // the QSO number have their own, set below.
     (* THE WEIGHT IS uMainLayout.MainTextBold's (2026-11-30): labels regular,
       values BOLD FONT, the points total ('0 Pts') always bold. Here, not
       once at startup, because this loop sets every element's weight on each
       layout and would undo it. The face and the size are the window's. *)
     if (e <> mweWSJTX) and (e <> mweQSONumber) then
        begin
        SetElementFont(e, Settings.Font.Face,
                       ElementFontHeight(aWS, Settings.Font.Size),
                       MainTextBold(ElementTextRole(e), Settings.Font.Bold));
        end;
     end;

  (* THE WSJT-X INDICATOR IS THREE CELLS WIDE AND ITS TEXT IS FIVE
    CHARACTERS.  It has never fitted -- mweWSJTX is mweiWidth 3 and
    uStateBridge writes the literal 'WSJTX' (NY4I, 2026-08-26: "the WSJTX
    letters are too big for the field").

    A SMALLER FONT, NOT A WIDER CELL, and that is NY4I's call: widening it
    would push QSO B4 along and move a row of the main window that is
    otherwise exactly where it has always been.

    The size is DERIVED from the mismatch rather than picked -- see
    uMainLayout.WSJTXFontHeight -- so it tracks the operator's FONT SIZE
    setting and the window scale. *)
  SetElementFont(mweWSJTX, Settings.Font.Face,
                 WSJTXFontHeight(aWS, Settings.Font.Size), Settings.Font.Bold);

  // The QSO number is the one element with its own font -- tCreateFont(ws + 3,
  // FW_EXTRABOLD, lcfn).  FW_EXTRABOLD has no LCL counterpart; fsBold is the
  // closest a TFont offers, and the two render identically on every face TR4W
  // ships with. The face is this machine's fixed-pitch family (uPlatformFonts).
  SetElementFont(mweQSONumber, MonospaceFontName, EntryFontHeight(aWS), True);

  (* THE BOTTOM BAND: every control in it, stretched across the client width
    the bands were just given. *)
  PlaceBottomBand(aWS, MainClientWidth);

  (* THE STRIP IS alBottom IN ITS BAND, so only its height is the layout's;
    the band gives it its width and its place. *)
  r := PossibleCallRect(aWS);
  SetPossibleCallSize(r.Bottom - r.Top, aWS, PossibleCallColumnWidth(aWS));
  SetPossibleCallFont(Settings.Font.Face,
                      ElementFontHeight(aWS, Settings.Font.Size), Settings.Font.Bold);

  (* THE TOTALS GRID AND THE NEED STRIPS. Nothing until BindMainGrids has run,
    which at startup is after CreateMainWindow -- uProgramMain calls
    PositionMainGrids itself then. *)
  PositionMainGrids;

  (* ISSUE 482: whether the possible-calls and warnings rows give their text
    the height it needs, written to tr4w.log on every layout so a report of
    clipped text can be answered from the operator's log. *)
  ReportMainRowFit(aWS, Settings.Font.Size,
                   ElementFontHeight(aWS, Settings.Font.Size));
end;

procedure CreateMainWindow;
//var PanelWidth : array[0..1] of Integer;
var
  e: TMainWindowElement;
  (* The operating aids the contest allows -- M9a. *)
  aids: TOperatingAids;
  elementBack: TColor;
  elementFore: TColor;
  // OffsetY : integer;
begin
  // PHASE 3a: the main window is an LCL TForm, and tr4whandle is its Handle.
  // Behaviour-neutral -- everything below this line is unchanged, the children
  // are still parented to tr4whandle, and the hand-rolled message loop is still
  // running. See src\ui\lcl\uMainForm.pas for what did and did not change.
  //
  // Was: CreateWindowExW($00010100, tr4w_ClassName, nil,
  //                      WS_SYSMENU or WS_MINIMIZEBOX,
  //                      0, 30, MainWindowWidth, 0, 0, tr4w_main_menu,
  //                      hInstance, nil)
  (* THE FORM IS THE WINDOW. This assigned its Handle to tr4whandle, a global
    that no longer exists -- the three Windows-only callers that still need a
    native handle ask MainWindowHandle for a fresh one. *)
  CreateTR4WMainForm;
  tr4w_WindowsArray[tw_MAINWINDOW_INDEX].WndForm := TR4WMainForm;

  (* THE EDITABLE LOG IS AN LCL GRID -- see uLogGrid.

    IT HAS NO WINDOW HANDLE. wh[mweEditableLog] is not assigned and nothing
    reaches this control except through the routines uMainForm exports. The
    thirty call sites that used to set a colour, read the header, ask which row
    was selected or set a column width through that handle are those routines
    now.

    WHAT THE WIN32 CONTROL COST, since the replacement is only justified by it:
    it was created with LVS_NOSCROLL and held ROW COUNT rows, so there
    was no scrollbar and the log showed five QSOs of a contest (NY4I: "I do not
    see my vertical scroll bar and I still see the qso window as a fixed 5").
    It was created at height 0 and sized afterwards, and a loop that sized it by
    counting visible rows drove that height back to 0 against a virtual list.
    And one line in LOGWIND replaced its window style wholesale, which stripped
    LVS_OWNERDATA and left the log blank. None of those are expressible against
    a control the LCL draws.

    BUILT AT THE START HEIGHT, the five-row layout a fresh install had before
    ROW COUNT was retired; the window is sized to it at the end of this
    routine. A taller log is the window's height: the saved window position
    restores it, or OpenOtherWindows grows a first-run window to
    MAIN_LOG_FIRST_RUN_ROWS.

    IT IS alClient (plan stage e5), between the two bands. These bounds are
    the ones alignment gives it at the start size, set here because a form
    that has not been shown does not align its children, and the columns are
    built against the width the grid has now. *)
  CreateTR4WEditableLog(0, TopBandHeight(ws),
    MainWindowChildsWidth, MainLogHeightForRows(MAIN_LOG_START_ROWS));
  DispalayLogGridLines;

  (* THE WINDOW IS SIZED AT THE END OF THIS ROUTINE, by
    MakeMainWindowResizeable, and no longer here.

    What stood here was a SetWindowPos giving an OUTER size, preceded by a
    GetWindowRect whose result was never read. One routine owns the size now,
    and it sets the CLIENT height -- which is the measurement this layout
    actually cares about and the one that does not change when the border
    does. *)
  for e := Low(TMainWindowElement) to High(TMainWindowElement) do
     begin
     if not ElementHasPanel(e) then
        begin
        Continue;
        end;
     // AN LCL TPanel, not a Win32 STATIC.  Same metadata -- TWindows[] is
     // still the layout -- and the style bits become properties.  See
     // CreateMainElement.  WHERE it sits and its font are LayOutMainWindow's.
     (* wh[e] WAS WRITTEN HERE AND READ BY NOTHING. Measured 2026-09-05: the
       only live readers of wh[] are the server log's list view. Storing a
       handle for each element meant CreateMainElement had to CREATE one --
       touching TWinControl.Handle constructs the window -- so 110 windows were
       forced into existence at startup to fill an array nobody consults. *)
     CreateMainElement(
       e,
       TWindows[e].mweiStyle and (not (Cardinal(Settings.MainWindow.NoBorder) * SS_SUNKEN)));

     DrawnElement(e, elementBack, elementFore);
     SetElementColors(e, elementBack, elementFore);

     if TWindows[e].mweText <> '' then
        begin
        (* BY ELEMENT, because this is a loop over all of them. Direct
          property access is for the sites that name one; a dispatcher needs
          the indexed setter, and uMainForm's is a plain Caption write. *)
        SetElementText(e, TWindows[e].mweText)
        end
     end;

  // THE AUTO-SEND ARROW: a real code point in the main font, not byte 175 in
  // the Symbol font.
  //
  // It used to be mweText: #175#0 rendered in Symbol, where 0xAF is the down
  // arrow -- correct under D7, which set window text through SetWindowTextA and
  // handed the font a byte. SetMainWindowText now writes through
  // SetWindowTextW ("so the whole path is Unicode", TF.pas), so that byte is
  // widened by the codepage to U+00AF MACRON, which Symbol has no glyph for.
  // Windows drew the missing-glyph box.
  //
  // It went unnoticed because the arrow only appears when AUTO SEND CHARACTER
  // COUNT > 0, and on a station whose tr4w.ini could not be written that
  // setting reverted to 0 on every restart. Migrating it to the JSON store on
  // 2026-08-21 made it persist, and the box appeared (NY4I).
  //
  // U+2193 in the ordinary font also drops a Windows-only font dependency:
  // Symbol does not exist on GTK or Cocoa. See ROADMAP.md section 2.
  //
  // Where the arrow sits (DisplayAutoSendCharacterCount) is LayOutMainWindow's.
  SetElementText(mweAutoSendCount, #$2193);

  CreateCallOrExchangeWin(CALLSIGNWINDOWID, efCall);

{$IF OZCR2008}
  // QuickMemoryWindowHandle := nfCreateTR4WStaticWindow('Quick M.', col9, Line5, 4 * ws, DefStyleDis);
{$IFEND}

  DisplayInsertMode;

  CreateCallOrExchangeWin(EXCHANGEWINDOWID, efExchange);

  (* Created immediately above. The length is the contest's (issue 399): it
    was 35 for every one, and an activator's list of parks does not fit. *)
  TR4WExchangeEdit.MaxLength := ContestIdentity(Contest).ExchangeEntryMaxLength;

  // Both fields exist now, so give them their colours.  Nothing else paints
  // them any more.
  RefreshEntryFieldColors;

  (* THE MINITOUR ROW is shown at the end of this routine, after the layout
    (ApplyMinitourSetting). The block that stood here showed it through
    accessors that needed a window handle the hidden controls never had, so
    it was never seen (issue 484); and it called ShowTourDuration, which at a
    tour's first minute clears the dupe sheet -- at startup. *)

  // PHASE 3b: DESIGNED in uMainForm.lfm, positioned here.  It is addressed by
  // its Handle exactly as before, so the five LB_* messages uCallsigns and
  // LOGEDIT send it still land -- a TListBox's Handle IS that HWND.
  //
  // What moved: WM_MEASUREITEM and WM_DRAWITEM were answered by the main window
  // proc for this one control id, and are now ItemHeight and OnDrawItem.
  // Its place, row height, column width and font are LayOutMainWindow's.
  CreateTR4WPossibleCallList;

  (* THE DRAWING USED TO BE ATTACHED HERE, through a procedure variable, with
    a comment arguing that uMainForm "has no business knowing about" the
    colour table. That argument was inherited from the Win32 shape rather than
    chosen: the strip is a TStringGrid now, it holds its own callsigns, and
    the LCL's own OnPrepareCanvas sets the colours -- from the same table this
    unit was reaching for, in the unit that owns the control. There is nothing
    left to attach. *)


  (* THE CONTEST'S NAME IN TWO MENU CAPTIONS. Was ModifyMenuA, which rewrites
    the row through the menu handle; Caption is the property that row has. *)
  SetMenuCaption(menu_qrzru_calendar,
                 SysUtils.Format(TC_RULESONQRZRU, [ContestId(Contest)]));
  SetMenuCaption(menu_WA7BNM_calendar,
                 SysUtils.Format(TC_RULESONSM3CER, [ContestId(Contest)]));
  (* THE 60/30-MINUTE BREAK THAT STOOD HERE IS DELETED (Q60, 2026-10-15). It
    wrote T1 -- 60 minutes for CQ WW and IARU HF (n4af 4.35.5, 4.115.4) -- and
    NOTHING READ IT: LOGWIND's on-air-time reader sat inside a comment in D7
    too, and the only live T1 is the debug stopwatch in the log load. The
    break is the contest's, TContestBase.MinimumOffTimeMinutes, which
    PostUnit.CalculateTotals reads. *)
  (* The calendar ids, asked of the contest -- M1. 0 means "not listed". *)
  if ContestIdentity(Contest).QRZRUId = 0 then
     begin
     SetMenuEnabled(menu_qrzru_calendar, False);
     end;
  if ContestIdentity(Contest).WA7BNMId = 0 then
     begin
     SetMenuEnabled(menu_WA7BNM_calendar, False);
     end;
  (* SUBMIT ARRL LOG opens the ARRL's log portal, so it is offered only for a
    contest whose log goes there -- the contest says (SubmitsLogToARRL). It
    was enabled for every contest, the CWT included (2026-11-11). Applied
    once, here, as the calendar rows above: a later CONTEST change does not
    re-apply it. *)
  if not ContestIdentity(Contest).SubmitsLogToARRL then
     begin
     SetMenuEnabled(menu_arrl_submit, False);
     end;
  (* THE OPERATING AIDS THE CONTEST FORBIDS ARE GREYED -- M9a. This was
    `Contest = WRTC`; the contest says which aids it allows (TOperatingAid),
    and each menu row is the aid it opens. *)
  aids := ContestIdentity(Contest).PermittedOperatingAids;
  if not (oaSuperCheckPartial in aids) then
     begin
     SetMenuEnabled(menu_windows_trmasterdta, False);
     end;
  if not (oaDXCluster in aids) then
     begin
     SetMenuEnabled(menu_windows_telnet, False);
     end;
  if not (oaScorePosting in aids) then
     begin
     SetMenuEnabled(menu_windows_getscores, False);
     end;

  (* The Net menu's rows follow the link; NetLinkStartup (uProgramMain) sets
    them from the real state once startup has decided whether to connect. *)
  ApplyNetworkMenuState;

  // Windows.EnableMenuItem(tr4w_main_menu, menu_windows_mmtty, MF_BYCOMMAND or MF_ENABLED);

{$IF not OZCR2008}
  // DeleteMenu(tr4w_main_menu, menu_windows_stack, MF_BYCOMMAND or MF_GRAYED);
  // DeleteMenu(tr4w_main_menu, menu_windows_mf, MF_BYCOMMAND or MF_GRAYED);
{$IFEND}

  (* THE QTC MENU IS THE CONTEST'S -- M9a; this was the WAE range
    DARCWAEDCCW..DARCWAEDCSSB. *)
  if not ContestIdentity(Contest).OffersQTCs then
     begin
     SetMenuEnabled(menu_ctrl_qtcfunctions, False);
     end;

  (* HIDE the park rows unless the contest offers them -- invisible rather
    than greyed, because they are irrelevant there and would only clutter the
    menu. THE CONTEST SAYS WHETHER (OffersParkTools); this was a
    `Contest <> POTA` test until POTA gained its class (2026-10-13).

    Visible := False, NOT a Free. DeleteMenu removed the row from the menu
    handle; freeing the TMenuItem would leave the id index holding a dangling
    pointer, and nothing needs the row back -- as the original note says, they
    were never re-added if the operator switched contests mid-session. *)
  if not ContestIdentity(Contest).OffersParkTools then
     begin
     if MenuItemById(menu_download_pota_parks) <> nil then
        begin
        MenuItemById(menu_download_pota_parks).Visible := False;
        end;
     if MenuItemById(menu_repeat_pota_parks) <> nil then
        begin
        MenuItemById(menu_repeat_pota_parks).Visible := False;
        end;
     end;
{$IFNDEF WINDOWS}
  (* The sound-settings rows open a Windows Settings page (issue 171); the
    mixer elsewhere is a different program on every desktop.  Hidden rather
    than greyed, as the park rows above. *)
  if MenuItemById(menu_volume_control) <> nil then
     begin
     MenuItemById(menu_volume_control).Visible := False;
     end;
  if MenuItemById(menu_recording_control) <> nil then
     begin
     MenuItemById(menu_recording_control).Visible := False;
     end;
{$ENDIF}
  // AppendMenu(GetSubMenu(tr4w_main_menu, menu_rescore), MF_POPUP , 11010, 'NepItem');
  // InsertMenu(tr4w_main_menu, menu_rescore, MF_BYCOMMAND, 177, 'aa');
  (* THE MAIN WINDOW IS RESIZEABLE IN BOTH AXES, AND THE LOG IS WHAT GROWS.

    The layout is still computed from TWindows[] scaled by ws, which is what
    follows the operator's font-size setting. The controls live in three
    container bands (plan stage e5): the top band alTop, its needs block
    alRight inside it, the bottom band alBottom above the status strip, and the
    log alClient between them. So a taller window gives the log more rows, and
    a wider one gives the log, the possible-call strip and the status strip
    more width and moves the needs block to the right edge -- with no code,
    and no anchor captured from an absolute position.

    THE WIDTH IS FREE ABOVE THE LAYOUT WIDTH (plan stage e3). MinWidth is the
    layout's 46 * ws, so nothing is ever clipped. Once the window is shown,
    uMainForm.ArmScaling lets ws follow the width (plan stage e4) and lowers
    MinWidth to the layout at WS_MIN.

    MinHeight keeps MAIN_LOG_MINIMUM_ROWS log rows (NY4I: three; it was the
    five-row start layout until e5), so the
    window can never shrink far enough to eat the entry fields, which is what a
    bare bsSizeable would allow.

    THE SECOND ARGUMENT IS A CLIENT HEIGHT. The old sizing call asked for an
    OUTER height of `6 + MainWindowCaptionAndHeader + EditableLogHeight +
    ws * 14`, where MainWindowCaptionAndHeader is SM_CYMENU + SM_CYCAPTION --
    so the caption and menu terms were there to convert a client measurement
    into an outer one, and the 6 was a frame allowance for the fixed border.
    Handing over the client height directly drops both conversions and the
    assumption about how thick the frame is.

    THE ANCHORS ARE GONE (plan stage e5). AnchorMainWindowControls captured
    each control's distance from an edge out of its absolute position, which
    made "size first, then anchor" load-bearing and needed UpdateBaseBounds on
    the one designed control whose base had gone stale. A child of a band is
    placed in the band's own coordinates, and the band is placed by Align, so
    there is nothing to capture and no order to get wrong.

    PLUS THE STATUS STRIP, WHICH IS SPACE THE WINDOW GAINED. The bottom band
    sits on top of it (both alBottom), so nothing an operator has muscle memory
    for moved when the strip was added. Its height is READ FROM THE CONTROL
    rather than written down, because how tall a status bar is belongs to the
    widget set and differs on gtk2 and Cocoa. Its design-time twin is
    STATUS_BAR_HEIGHT in tools/gen_main_elements.py, which only has to keep
    the DESIGNER honest.

    SIZE FIRST, THEN LAY OUT: LayOutMainWindow places the bottom band against
    the client height, and this window is not shown yet, so it will not
    re-align when it is resized. ReportMainWindowLayout then says where
    everything landed. *)
  MakeMainWindowResizeable(MainWindowChildsWidth,
                           StartClientHeight(ws) + MainStatusBarHeight,
                           MinClientHeight(ws) + MainStatusBarHeight);
  LayOutMainWindow(ws);

  (* THE MINITOUR ROW, from a duration the contest or its log stated before
    the window existed (issue 484). After the layout, through the same
    routine the setting's effect calls; its PlaceBottomBand repeats the
    layout's last step and moves nothing that is already in place. *)
  ApplyMinitourSetting;

  ReportMainWindowLayout;

end;

{ Loud above this, trace below it.  A window that takes a fifth of a second
  to restore is worth a line in an ordinary log. }
const
  SLOW_WINDOW_OPEN_MS = 200;

{ THE TOOL WINDOWS.  Runs from the MESSAGE LOOP, not before it -- see
  OpenOtherWindows. }
(* THE FIRST START'S FUNCTION KEYS WINDOW, UNDER THE MAIN WINDOW (NY4I,
  2026-11-28). Until then it was given a fixed rectangle sized for a 782 px
  main window five log rows tall, which a first start no longer is. The main
  window is on screen by now, so its client origin says where its bottom
  really is, title bar and menu included. *)
procedure PlaceFirstRunFunctionKeys;
var
   main, keys: Types.TRect;
   work: Types.TRect;
   shiftUp: integer;
begin
   if (not GPlaceKeysUnderMainWindow) or (TR4WMainForm = nil) then
      begin
      Exit;
      end;
   GPlaceKeysUnderMainWindow := False;

   main := Types.Rect(TR4WMainForm.Left, TR4WMainForm.Top,
                      TR4WMainForm.Left + TR4WMainForm.Width,
                      TR4WMainForm.ClientOrigin.Y + TR4WMainForm.ClientHeight);
   work := TR4WMainForm.Monitor.WorkareaRect;
   keys := FirstRunKeysPlacement(main, FirstRunKeysHeight(MainWindowScale),
                                 TR4WMainForm.ClientOrigin.Y - TR4WMainForm.Top,
                                 work.Top, work.Bottom, shiftUp);
   if shiftUp > 0 then
      begin
      TR4WMainForm.Top := TR4WMainForm.Top - shiftUp;
      end;
   tr4w_WindowsArray[tw_FUNCTIONKEYSWINDOW_INDEX].WndRect := keys;
   (* A fresh placement, not a rescue: nothing original to keep. *)
   RelocState[tw_FUNCTIONKEYSWINDOW_INDEX].Relocated := False;
   logger.Info('[Startup] first start: Function Keys at (%d,%d) %d x %d, main ' +
               'window moved up %d',
               [keys.Left, keys.Top, keys.Right - keys.Left,
                keys.Bottom - keys.Top, shiftUp]);
end;

procedure RestoreToolWindows;
var
  i: WindowsType;
  startedAt: TDateTime;
  tookMs: Int64;
  chosen: WindowsType;
begin
  try
     PlaceFirstRunFunctionKeys;

     (* THE LOG FIRST. Nothing paints while the windows below open, and the log
       is what the operator is waiting to see. *)
     if TR4WEditableLog <> nil then
        begin
        TR4WEditableLog.Update;
        end;

     (* THE BAND MAP OR THE DUPE SHEET, FROM CATEGORY-ASSISTED -- issue 201.
       This runs once, when a contest is opened, so the chosen window joins
       the saved layout and opens in the loop below; a mid-contest change of
       the category moves nothing. The other window is not closed. The rule
       is uCategoryWindow's. *)
     if CategoryOpeningWindow(Settings.Contest.CategoryAssisted, chosen) then
        begin
        logger.Info('[Startup] CATEGORY-ASSISTED is %s: opening the %s window',
                    [tCategoryAssistedSA[Settings.Contest.CategoryAssisted],
                     WindowNames[chosen]]);
        tr4w_WindowsArray[chosen].WndVisible := True;
        end;

     for i := tw_BANDMAPWINDOW_INDEX to LastManagedWindow do
       begin
       if tr4w_WindowsArray[i].WndVisible then
          begin
          // TIME EACH ONE.  This whole loop logs nothing of its own, so a slow
          // start-up shows up in the log as a silent gap of seconds between the
          // band map and whatever runs next -- and "which window" then cannot be
          // answered without a rebuild.  A restored window that connects to
          // something (Telnet, a radio panel asking a rig whether it has a
          // spectrum) is exactly the kind that can block, so the loop is asked to
          // account for itself.
          startedAt := Now;
          // False: no focus hand-back per window -- FocusEntry below does it
          // once, after the last one (issue 219).
          OpenTR4WWindow(i, False);
          tookMs := MilliSecondsBetween(Now, startedAt);
          if tookMs >= SLOW_WINDOW_OPEN_MS then
             begin
             logger.Info('[Startup] restoring the %s window took %d ms', [WindowNames[i], tookMs]);
             end
          else if logger.IsTraceEnabled then
             begin
             logger.Trace('[Startup] restored %s in %d ms', [WindowNames[i], tookMs]);
             end;
          end;
       end;

     // THE OPERATOR TYPES IN THE CALL WINDOW, not in whatever opened last.  A
     // restored tool window is Shown, and showing a window can take the focus --
     // harmless when this ran before the message loop, but this now runs after
     // tCallWindowSetFocus has already put the caret where it belongs.
     //
     // AND BRING THE MAIN WINDOW FORWARD WHILE DOING IT, which plain
     // tCallWindowSetFocus does not.  Showing a tool window can take the
     // FOREGROUND, not just the focus; setting focus into a form that is not
     // frontmost records the intent -- ActiveControl -- and shows no caret, so
     // the operator starts typing with nowhere visible to type (NY4I,
     // 2026-08-28: 'after startup I do not know where the cursor is').
     //
     // FocusEntry keeps BringToFront opt-in because a caller that pulled TR4W
     // to the foreground mid-contest would be a new and unwelcome behaviour.
     // START-UP IS THE ONE PLACE THAT IS NOT TRUE: the operator just launched
     // the program, and the window they launched belongs in front.
     FocusEntry(TR4WCallEdit, True);
     (* Windows can refuse that silently, so say which happened. *)
     {$IFDEF WINDOWS}
     logger.Info('[Startup] main window in the foreground: %s',
                 [BoolToStr(Windows.GetForegroundWindow = TR4WMainForm.Handle, True)]);
     {$ENDIF}
  finally
     (* AND ONLY NOW IS THE RAISE ON ACTIVATION ARMED (issue 219). Armed before
       this restore ran, an application activation from start-up -- which the
       LCL delivers through QueueAsyncCall, so it can run after the restore --
       raised every window a second time. Arming stamps the raise as just done,
       because FocusEntry above IS a raise, so an activation still queued from
       start-up is an echo and is swallowed. A real switch back to TR4W later is
       not affected.

       IN A finally: a window that raises while it opens must not leave the
       raise unarmed for the whole session. *)
     ArmActivationRaiser;

     (* AND THE OS'S OWN QUIT REQUEST (Dock > Quit, system logout), WITH THE
       MAC'S Quit MENU ITEM (Cmd-Q), IS ARMED HERE TOO -- without it, none of
       those reached ExitProgram at
       all (NY4I, 2026-12-18): Cocoa's own quit handling calls
       Application.Terminate directly, running no TR4W cleanup, which is why
       a digital program TR4W started (fldigi) stayed running after every
       one of them. See ArmQueryEndSessionHandler. *)
     ArmQueryEndSessionHandler;

     (* AND THE SCALE FOLLOWS THE WIDTH FROM HERE (plan stage e4): the main
       window has been shown and the queue has run, so a gtk2 transient size
       from the show cannot step it down. Arming judges the restored client
       once, which is also what gives a layout saved without a scale the one
       its restored width holds. *)
     ArmMainWindowScaling;

     (* A LOG OPENED READ-ONLY (the operator's answer to a locked log) says so
       beside the entry fields from the first moment, not only at the first
       refused Enter. *)
     RefreshEntryStatus;

     {$IFDEF LINUX}
     (* THE ENTRY FIELDS ON A DARK DESKTOP (issue 408). CreateMainWindow gives
       them their colors before they have a window, which SetEntryColors skips,
       so they stood in the theme's own gray until the first change of mode. On
       a light desktop they are left as they always were. *)
     if DrawingDark then
        begin
        RefreshEntryFieldColors;
        end;
     {$ENDIF}

     (* THE EXCHANGE ABOUT TO BE SENT, once the contest is open (issue 355). *)
     RefreshSentExchange;

     (* THE CONTEST TIME LEFT PANEL, once the contest and its log are open
       (issue 243); OneSecondTick keeps it current from here. *)
     SetUpContestTimeLeft;

     (* THE POTA Ctrl-T REMINDER, once the contest is open (issue 507). *)
     SetUpParkReminder;
  end;
end;

{ THE MAIN WINDOW FIRST, THE TOOL WINDOWS AFTER THE LOOP IS RUNNING.

  This used to restore every tool window and only then show the main one, all
  before Application.Run -- so a window doing real work at open held the main
  window unpainted for exactly that long.  Telnet was measured at 1741 ms on
  2026-08-26 (726 cluster hosts into a combo box, since fixed), and the log
  showed it as a silent gap with nothing to name the cause.

  THE POINT IS NOT THAT TELNET WAS SLOW.  It is that the ordering made every
  future slow window a main-window delay, invisibly.  NY4I: "wouldn't you
  create the window then have the telnet thread run after the window is up?"

  So: show the main window NOW, and queue the rest.  QueueAsyncCall runs the
  restore on the main thread at the first idle moment inside Application.Run,
  which is after the main window has painted.  Not a thread -- these are
  windows, and windows belong to the thread that owns the loop. }
procedure OpenOtherWindows;
begin
  (* POSITION *AND* HEIGHT, THROUGH THE FORM.

    SWP_NOSIZE stood here because the window could not be resized, so its size
    was never worth restoring. It can be now, and an operator who drags the log
    taller expects to find it that way next time.

    Through BoundsRect, not SetWindowPos, and that is the whole reason this is
    not a two-line change: the LCL keeps its own idea of a form's bounds and
    pushes it back down when the form shows, so a raw SetWindowPos is silently
    undone. The same rule already governs every tool window.

    THE TWO SIDES MUST SPEAK THE SAME UNITS. LclFormFor now answers for the main
    window, so FindAndSaveRectOfAllWindows saves BoundsRect and this reads it
    back -- one object answering both questions, which is exactly the fix the
    note in that routine records. Saving an outer rect and restoring it as a
    client rect is what grew a window by its frame on every restart.

    THE WIDTH IS RESTORED TOO, since plan stage e3 freed it: never narrower
    than the layout width, which is the window's MinWidth.

    A WINDOW WITH NO SAVED SIZE GROWS BY THE ROWS BETWEEN THE START LAYOUT AND
    THE FIRST-RUN HEIGHT (2026-11-21, when ROW COUNT was retired). Whole rows of
    ws + 2, so the log -- alClient between the bands -- stays a whole number of
    rows. *)
  RestoreMainWindowBounds(tr4w_WindowsArray[tw_MAINWINDOW_INDEX].WndRect,
                          MainLogHeightForRows(MAIN_LOG_FIRST_RUN_ROWS) -
                          MainLogHeightForRows(MAIN_LOG_START_ROWS));
  // ...and tell the LCL, which cannot see a raw SWP_SHOWWINDOW.  Without this
  // the form's Visible stays False and it never shows its CHILD CONTROLS --
  // which is how the callsign and exchange fields came to be created, sized and
  // positioned correctly and never drawn.
  ShowTR4WMainForm;
  (* The main window sizes itself, so a relocated one rarely lands on the
    predicted rect; record where it did. *)
  NoteRelocatedPlacement(tw_MAINWINDOW_INDEX, TR4WMainForm);
  QueueToolWindowRestore;
end;

(* THE HEIGHT OF THE MAIN WINDOW FONT, IN PIXELS.

  ONE CONSUMER NOW, and it is ApplyMainFontTo. The second was CreateFonts,
  which built an HFONT for the Win32 main window; that window is LCL and the
  handle was write-only, so it went on 2026-09-07 along with tCreateFont.

  The arithmetic is kept exactly as it was -- ws + 2*Font.Size - 3 -- because it
  is what the operator's chosen font size has always produced, and this is now
  the only place it is written down.

  A positive lfHeight was a CHARACTER CELL height, which is what TFont.Height
  means in the LCL too, which is why the same number carried across unchanged
  when the main window stopped being a Win32 window. *)
function MainFontCellHeight: integer;
begin
   Result := ws + 2 * Settings.Font.Size - 3;
end;

(* THE MAIN WINDOW FONT, AS AN LCL FONT.

  For controls the LCL draws -- the editable log is the first -- which cannot
  use the HFONT that MainFont holds. Same family, same height, same weight, so
  the log is in the typeface the operator chose for the window rather than
  whatever the control defaulted to. *)
procedure ApplyMainFontTo(aFont: TFont);
begin
   if aFont = nil then
      begin
      Exit;
      end;

   aFont.Name   := Settings.Font.Face;
   aFont.Height := MainFontCellHeight;

   if Settings.Font.Bold then
      begin
      aFont.Style := aFont.Style + [fsBold];
      end
   else
      begin
      aFont.Style := aFont.Style - [fsBold];
      end;
end;

(* SIX FONTS WERE BUILT HERE AND ONE WAS EVER USED.

  tCreateFont IS GONE WITH THEM. It wrapped Windows.CreateFontW and added
  `Font.Size - 1` to whatever height it was handed -- an adjustment that existed
  for the main window's own text, which the LCL now draws from a TFont. Five of
  its six results were write-only (see the note in VC.pas), so deleting them
  left one call, and a one-caller wrapper that silently alters its argument is
  worse than the call itself.

  WHAT AN LCL APPLICATION DOES INSTEAD, and already does here: set Name, Height
  and Style on the control's TFont. ApplyMainFontTo below is that, and
  MainFontCellHeight is the shared arithmetic. Nothing in this program should
  acquire a new HFONT.

  THE ONE THAT REMAINS IS NOT AN EXCEPTION TO THAT. LucidaConsoleFont is
  consumed only by TF.CreateRichEdit, which creates a RICHED32 window to host
  MMTTY's output -- MMTTY is a separate Windows EXE and that is a real Win32
  control, so WM_SETFONT with an HFONT is its actual API. It is gated to match
  its consumer, which is what stops this routine reaching for Windows at all
  off the platform.

  `13 + Font.Size - 1` is tCreateFont's arithmetic, written out rather than
  hidden, so the size the operator sees does not change. *)
procedure CreateFonts;
begin
{$IFDEF WINDOWS}
  LucidaConsoleFont := Windows.CreateFontW(
    13 + Settings.Font.Size - 1,
    0, 0, 0,
    FW_BOLD * Ord(Settings.Font.Bold),
    0, 0, 0,
    DEFAULT_CHARSET,
    OUT_DEFAULT_PRECIS,
    Clip_Default_Precis,
    Default_Quality,
    DEFAULT_PITCH,
    'Lucida Console');
{$ENDIF}
end;

// Issue #20 -- shared body for Ctrl-P (short path) and Alt-Ctrl-P (long path).
// Redoes the possible-calls display, then turns the rotor either to the typed
// heading (when the Call window holds a 2-3 digit bearing) or to the last beam
// heading shown.  When longPath is True the bearing is reflected 180 degrees.
procedure RedoPossibleCallsAndTurnRotor(longPath: boolean);
var
   heading: integer;
begin
   ShowStationInformation(CallWindowString);
   DisplayGridSquareStatus(CallWindowString);
   VisibleLog.DoPossibleCalls(CallWindowString);

   if
      (
      (length(CallWindowString) in [2, 3]) and
      (StringIsAllNumbers(CallWindowString)) and
      ((StrToIntDef(CallWindowString, 0) div 2) in [0..180])
      ) then
      begin
      heading := StrToIntDef(CallWindowString, 0);
      tCleareCallWindow;
      end
   else
      begin
      heading := LastHeadingShown;
      end;

   RotorControl(RotatorPathHeading(heading, longPath));
end;

// Where a downloaded TRMASTER.DTA should be written.
//
// CD.ActiveFilename is a RESOLVER RESULT, not a name to create files under.
// FCONTEST.SetUpFileNames tries, in order, TRMASTER.DTA in the contest .cfg
// directory, then TRMASTER.DTA in the working directory, and finally
// MASTER.DTA in the working directory -- the old K1EA name. When NOTHING is
// installed, which is exactly the first-run case a download serves, it holds
// that last fallback. Handing it straight to the downloader saved the file as
// `MASTER.DTA` (observed 2026-08-16). SCP would still read it, so nothing
// would have looked broken, and the operator would have a legacy-named file
// they never asked for -- plus a second copy the day they drop a real
// TRMASTER.DTA beside it.
//
// So: UPDATING replaces whatever file is actually there, whatever it is
// called; CREATING uses the canonical name.
//
// AND CREATING NO LONGER USES "the directory the resolver already chose"
// (2026-09-24).  That directory is DataDir whenever nothing is installed,
// which is the read-only bundle on macOS, the read-only mount on an AppImage,
// and the repository on a developer's Windows machine.  A file TR4W downloads
// goes where TR4W may write, and FCONTEST looks there first.
//
// UPDATING IN PLACE IS KEPT DELIBERATELY: an operator who maintains their own
// TRMASTER.DTA beside a contest gets it refreshed rather than shadowed by a
// second copy they cannot see.  The only way that file is read-only is if the
// operator made it so, and then the failure is reported.
function TRMasterDownloadTarget: string;
var
   resolved: string;
begin
   resolved := CharBufferText(CD.ActiveFilename);

   (* NOT WHEN THE PROGRAM FOLDER IS NOT WRITABLE TO US (2026-11-20, an install
     under Program Files): the shipped copy is read in place, so updating it
     in place failed with "Access is denied" on TRMASTER.DTA.tmp. A redirected
     run downloads to the per-user folder, which FCONTEST looks in first. *)
   (* NOR WHEN IT IS INSIDE A SHIPPED PACKAGE (2026-12-02): a macOS .app the
     user owns has a WRITABLE Contents/Resources, and a download landed in the
     signed bundle (Intel Mac tr4w.log). DownloadTargetFor refuses a file under
     *.app/Contents or an AppImage mount, however writable. *)
   Result := DownloadTargetFor(resolved,
                               DownloadedDataFilePath('TRMASTER.DTA'),
                               SysUtils.FileExists(resolved),
                               WritableFilesRedirected,
                               (not PathIsInsideShippedPackage(resolved)) and
                               DirectoryIsWritable(ExtractFilePath(resolved)));
end;

(* SHOW A TOOL WINDOW AND BRING IT FORWARD -- never closes it.

  The window menu's rows toggle: picking one that is on screen closes it. The Net
  menu's "Show Network window" must not, and the case ProcessMenu already
  handled - the window exists but is hidden - is the same act, so both use this
  one routine. A window that has not been created yet is opened. *)
procedure ShowTR4WWindow(const aID: WindowsType);
var
  lclForm: TCustomForm;
begin
  if not tWindowsExist(aID) then
     begin
     OpenTR4WWindow(aID);
     Exit;
     end;

  lclForm := LclFormFor(aID);
  if lclForm <> nil then
     begin
     lclForm.Visible := True;
     lclForm.BringToFront;
     end;
  SetMenuChecked(10199 + Ord(aID), True);
  tr4w_WindowsArray[aID].WndVisible := True;
end;

function AnyRadioTransmitting: boolean;
begin
   Result := (Radio1.tPTTStatus = PTT_ON) or
             (Radio2.tPTTStatus = PTT_ON);
end;

(* MAY FILE > OPEN LOG GO AHEAD NOW? False, with the reason on the notice line,
  while anything is on the air: exiting unkeys the radios and stops the keyer,
  so the switch would cut an over short.

  "Transmitting" is asked of BOTH radios -- SO2R can have the other radio keyed,
  and a TX that WSJT-X or a TCI client started reaches tPTTStatus through the
  poll the same way. *)
function OpenLogMayProceed: boolean;
begin
   case OpenLogRefusal(AnyRadioTransmitting, CWStillBeingSent) of
      olrTransmitting:
         begin
         logger.Info('[OpenLog] refused: a radio is transmitting');
         QuickDisplayError(SOpenLogRefusedKeyed);
         Result := False;
         end;
      olrSendingCW:
         begin
         logger.Info('[OpenLog] refused: a CW message is being sent');
         QuickDisplayError(SOpenLogRefusedSendingCW);
         Result := False;
         end;
   else
      begin
      Result := True;
      end;
   end;
end;

(* FILE > OPEN LOG... (issue 218, stage S0).

  THE SWITCH IS A RESTART, ON PURPOSE. TR4W closes through ExitProgram -- the
  same path File > Exit takes, so the restart file, the score to UDP, the
  backup stop, the network departure and LogStoreClose all run -- and
  tr4w_ShutDown starts a new instance on the chosen log as its last step. The
  survey on issue 218 found that opening a second contest in place carries
  the first one's state into it; S1-S6 fix that, and until then a fresh
  process is the only way a contest starts clean.

  THE CHOICE IS THE STARTUP DIALOG (issue 228, NY4I): the same New Contest
  window -- the grid of logs, Browse, Last Contest, New Contest -- run by
  uNewContest.RunNewContestDialog in ncmSwitchContest, which titles it as a
  switch and touches no global. Cancel leaves the session exactly as it was.
  What each answer does is uOpenLogRelaunch.PlanOpenLog, unit tested.

  ASKED TWICE: before the dialog, so the operator does not fill in a dialog
  whose answer would be refused, and after it, because the dialog is modal and
  a radio can be keyed (by WSJT-X, say) while it is open.

  A NEW CONTEST IS NOT CREATED HERE. Startup creates a new contest's log after
  the station settings load (uProgramMain: ApplyNewContestChoices and after
  it LogStoreApplyContestConfig); doing that in this process would build it with
  the running contest's state, the leak issue 218 S1-S6 exist to fix. So the
  dialog's queued choices are written to a hand-off file -- written and closed
  before anything closes -- and the new instance loads them and creates the
  log by the ordinary startup path.

  A FILE STARTUP WOULD HALT ON IS REFUSED BEFORE ANYTHING CLOSES -- a foreign
  database, an unrecognised or missing file: the program would be gone before
  the new one found out, leaving the operator with no TR4W at all. A text .cfg
  is accepted now, because this dialog lists one as the migration path. *)
procedure OpenAnotherLog;
var
   chosen:  string;
   current: string;
   handOff: string;
   choice:  TNewContestChoice;
   args:    TRelaunchArgs;
   pid:     cardinal;
   isNew:   boolean;
begin
   if not OpenLogMayProceed then
      begin
      Exit;
      end;

   current := LogStoreFileName;
   choice  := RunNewContestDialog(ncmSwitchContest,
                                  [current, CharBufferText(TR4W_CFG_FILENAME)],
                                  chosen);
   isNew   := choice = nccCreate;
   pid     := cardinal(System.GetProcessID);
   handOff := '';
   if isNew then
      begin
      handOff := NewContestHandOffFileName(WritableSettingsDir, pid);
      end;

   case PlanOpenLog(chosen, isNew,
                    IsSameLogFile(chosen, current) or
                    IsSameLogFile(chosen, CharBufferText(TR4W_CFG_FILENAME)),
                    ClassifyContestFile(chosen),
                    CommandLineArguments, pid, handOff, args) of
      olaNothing:
         begin
         logger.Info('[OpenLog] the dialog was cancelled');
         end;

      olaAlreadyOpen:
         begin
         logger.Info('[OpenLog] %s is the contest already open -- nothing to do', [chosen]);
         QuickDisplay(SOpenLogAlreadyOpen);
         end;

      olaNotAContestLog:
         begin
         logger.Info('[OpenLog] %s is not a contest TR4W can open -- not switching', [chosen]);
         QuickDisplayError(UnicodeFormat(SOpenLogNotAContestLog, [chosen]));
         end;

      olaRelaunch, olaRelaunchNew:
         begin
         if not OpenLogMayProceed then
            begin
            ClearNewContestChoices;
            Exit;
            end;

         if isNew then
            begin
            if not SaveNewContestChoices(handOff) then
               begin
               ClearNewContestChoices;
               QuickDisplayError(SOpenLogHandOffFailed);
               Exit;
               end;
            logger.Info('[OpenLog] the new contest is handed over in %s', [handOff]);
            end;

         logger.Info('[OpenLog] closing %s and starting again on %s', [current, chosen]);
         RequestRelaunch(RelaunchExecutable(ParamStr(0),
                                            string(SysUtils.GetEnvironmentVariable('APPIMAGE'))),
                         args);
         (* LET THE NEW COPY COME TO THE FRONT. Windows refuses the foreground
           to a process whose parent has already closed its windows, so the
           new main window opened behind other programs. Granted NOW, while
           this copy is still in front; it lasts until the operator's next
           input elsewhere. To ASFW_ANY (-1) because the new copy does not
           exist yet. No LCL equivalent: the rule is Windows' own. *)
         {$IFDEF WINDOWS}
         if not jwawinuser.AllowSetForegroundWindow(DWORD(-1)) then
            begin
            logger.Info('[OpenLog] Windows would not let the new copy take the foreground (error %d)',
                        [Windows.GetLastError]);
            end;
         {$ENDIF}
         ExitProgram(False);
         Exit;
         end;
   end;

   (* Not relaunching: nothing the dialog queued may stay behind in this
     process. *)
   ClearNewContestChoices;
end;

procedure ProcessMenu(menuID: integer);
var
  LowordWparam: integer;
  ID: WindowsType;
  lclForm: TCustomForm;   { the window-menu toggle asks it whether it is visible }
  focus: TWinControl;   { the control to put focus back on -- see below }
  TempCallstring: CallString;
  swapTarget: string;   // menu_swap_operator: whom the swap logs in, '' for the prompt
  callHistoryJob: TCallHistoryDownloadJob;   // menu_download_call_history
  //http : TidHttp;
 // page : String;
begin

   (* WHICH COMMAND ARRIVED -- instrumentation 2026-09-03. The Enter
     accelerator (10651) is posted and TryLogContact is never reached;
     this says whether ProcessMenu is the link that drops it. *)
   if logger <> nil then
      begin
      logger.Debug('[Menu] ProcessMenu(%d)', [menuID]);
      end;
  LowordWparam := LoWord(menuID);

  if LowordWparam >= menu_windows_bandmap then
    if LowordWparam <= menu_windows_statistics then
       begin
       ID := WindowsType(LowordWparam - menu_windows_bandmap + 1);

       { PICKING THE MENU SHOWS THE WINDOW, ALWAYS -- it does not toggle a flag
         that may have drifted from what is on screen.

         This asked tWindowsExist, which is `WndHandle <> 0`, and that is not
         the same question as "is the operator looking at it". A form closed
         with caHide keeps its object and can keep a handle while being
         invisible, so an item the operator sees UNCHECKED could still take the
         close branch: the window stayed away, the check mark went ON, and a
         second pick was needed to get it back. NY4I, 2026-08-28, on the DX
         cluster after Escape: "Selecting the unchecked DX cluster in the window
         should ALWAYS show the window - goes for all others too."

         So: not there, or there but not visible -> show it. Only a window that
         is genuinely on screen is closed. }
       lclForm := LclFormFor(ID);
       if (not tWindowsExist(ID)) then
          begin
          OpenTR4WWindow(ID, ID <> tw_ROTATORWINDOW_INDEX);
          end
       else if (lclForm <> nil) and (not lclForm.Visible) then
          begin
          { Exists but hidden -- the case that used to close it again. }
          ShowTR4WWindow(ID);
          end
       else
          begin
          RequestCloseTR4WWindow(ID);
          end;
       Exit;
       end;

  case LowordWparam of
    menu_alt_increment_time_1..menu_alt_increment_time_0:
      begin
        IncrementTime(LowordWparam - menu_alt_increment_time_1 + 1);
      end;

    menu_options:
      RunOptionsDialog(cfAll);

    // menu_bandplan:

    menu_appearance:
      RunOptionsDialog(cfAppearance);

    menu_colors:
      RunOptionsDialog(cfCol);


    menu_messages: //tDialogBox(71, @MESDlgProc);
      ShowProgramMessage;

    menu_import_adif:
      begin
        ImportFromADIF;
        (*FillChar(TR4W_ADIF_FILENAME, SizeOf(TR4W_ADIF_FILENAME), 0);
        if OpenFileDlg(nil, tr4whandle, 'ADIF (*.adi)'#0'*.adi', TR4W_ADIF_FILENAME, OFN_HIDEREADONLY or OFN_ENABLESIZING or OFN_FILEMUSTEXIST) then
        begin
        if QSOTotals[All, Both] > 0 then
        if YesOrNo(TC_APPENDIMPORTEDQSOSTOCURRENTLOG) = IDno then Exit;
       // if ImportFromADIFThreadID = 0 then tCreateThread(ImportFromADIF, ImportFromADIFThreadID);
        ImportFromADIF;
        end;
        *)
      end;

    menu_export_notes: MakeNotesList;

    // Settings -> 'CAT and CW Keying' opens the radio Preferences window, and
    // Ctrl+Alt+1 / Ctrl+Alt+2 open its editor at the radio in that slot (issue
    // 599). The LEGACY per-slot dialog that used to sit here is DELETED
    // (2026-08-29), along with uCAT.CATDlgProc and the dead uHardWare sheet.
    //
    // Nothing was lost: the LCL editor writes a strict superset of its
    // settings, and the old one could not reach the CI-V address, startup
    // command, polling switch, frequency offset, Icom filter/data-mode bytes,
    // auto-info level, wide CW filter or the RTS/DTR lines at all. Its edits
    // also did not survive a restart once a profile was active -- the library
    // won and logged the override.
    menu_radio_preferences: ShowPreferences;
    menu_cat_radio_one: ShowPreferencesAtRadioSlot(1);
    menu_cat_radio_two: ShowPreferencesAtRadioSlot(2);

    (* The old per-slot WinKeyer settings dialog was deleted 2026-09-05. It
      had no launcher -- this line, commented out -- and Preferences had
      already taken the job, which is what the live arm below does. *)
    menu_winkeyer2: RunOptionsDialog(cfWK);

    menu_alt_WkMode: // 4.60.1
      begin
        (* Re-open: wait for the reader to stop, then open on a worker thread.
          This called wkClose and wkOpen here, which left the old reader
          running beside the open (wkClose does not wait) and ran the echo
          test's blocking reads on the main thread. *)
        wkStop;
        wkStart;
      end;

    //alt
    menu_alt_dupecheck: DupeCheckOnInactiveRadio(False);

    menu_alt_tooglerigs:
      begin
        ActiveRadioPtr^.tTwoRadioMode := TR0;
        InActiveRadioPtr^.tTwoRadioMode := TR0;
        SwapRadios;
        // InactiveRigCallingCQ := False;
        Str(InActiveRadioPtr.SpeedMemory, SpeedString);
        {KK1L: 6.73 Used to use a variable CheckSpeed}
      end;

    menu_alt_autocqresume:
      RunAutoCQ;

    menu_alt_SO2R_edit:
      begin
        tAltE;
        if SO2R_Swap then
           begin
           processreturn;
           end;
      end;

    menu_alt_savetofloppy:
      BackupLogNow;

    menu_alt_swapmults:
      SwapMultDisplay;

    menu_alt_incnumber:
      tAltI;

    menu_alt_multbell:
      begin
        InvertBoolean(MultiplierAlarm);

        if MultiplierAlarm then
           begin
           DoABeep(BeepCongrats);
           end;
      end;
    menu_alt_p: OpenListOfMessages;
    menu_alt_killcw: ToggleCW(True);
    menu_alt_searchlog:
      ShowLogSearch;

    menu_alt_transfreq: tr4w_alt_n_transmit_frequency;

    menu_alt_x: ExitProgram(True);

    menu_alt_autocq:
      begin
        // if ActiveMode = CW then
        if tAutoCQMode = False then
           begin
           ShowAutoCQ;
           end;
        //QuickDisplay('Enter Time XX:YY GMT:');
        //Readln(junk);
      end;

    menu_alt_cwspeed:
      SetNewCodeSpeed;

    menu_alt_settime:
      TimeApplet(0);

    menu_alt_flushlogtodisk:
      begin
        // MoveEditableLogIntoLogFile;
        UpdateTotals2;
      end;

    menu_alt_deleteqso:
      begin
        DeleteLastContact;
      end;

    menu_alt_initialexhange:
      begin
        LOGSUBS2.DoAltZ();
      end;

    menu_alt_tooglesidetone:
      tr4w_toggle_sidetone;

    menu_alt_toogleautosend:
      begin
        if Settings.Cw.AutoSendCharacterCount > 0 then
           begin
           InvertBoolean(AutoSendEnable);
           end;
        DisplayAutoSendCharacterCount;
      end;

    menu_alt_bandup:
      begin
        RememberFrequency;
        LastDisplayedBand := NoBand; // Force DisplayBandMode to always call SetRadioFreq
        BandDownOrUp(DirectionUp);
        ShowInformation;
      end;

    menu_alt_banddown:
      begin
        RememberFrequency;
        LastDisplayedBand := NoBand; // Force DisplayBandMode to always call SetRadioFreq
        BandDownOrUp(DirectionDown);
        ShowInformation;
      end;

    menu_alt_ssbcwmode:
      begin
        RememberFrequency;
        ToggleModes;
        DisplayAutoSendCharacterCount;
        ShowInformation;
        VisibleLog.ShowQSOStatus(CallWindowString);
        ShowFMessages(0);
      end;

    menu_ctrl_trpath:
      begin
        quickdisplay(tr4w_path_name);
      end;

    menu_ctrl_ptt: // 4.53.9
      begin
        if PTT_Set then
           begin
           PTTOFF;
           PTT_Set := False;
           end
        else
           begin
           PTTON;
           PTT_Set := True;
           end;
      end;

    menu_ctrl_sendkeyboardinput:
      // if (ActiveMode = CW) or (ActiveMode = Digital) then
      begin
        // Issue #1006: if a Send Keyboard Input dialog is already open, do not
        // open a second one. Clicking a (send from keyboard) function-key button
        // re-enters here while the dialog is up -- the modal disables only the
        // main window, not the function-key window -- and the nested modal plus
        // the single SendKeyboardWindow handle leaves the dialog unclosable.
        if SendKeyboardInputDialogOpen then Exit;
        (* PUT FOCUS BACK AFTER THE MODAL, ASKED OF THE LCL.

          Was GetFocus into an HWND and SetFocus(handle) afterwards. That
          restores the native focus window; Screen.ActiveControl restores the
          CONTROL the LCL believes is focused, which is what everything else in
          this program reads. Nil is possible -- nothing focused -- and
          assigning nil back is a no-op, so no guard is needed. *)
        focus := Screen.ActiveControl;
        if ActiveMode = CW then
          if not CWEnabled then
             begin
             logger.Warn('Trying menu_ctrl_sendkeyboardinput while CWEnable is false');
             Exit;
             end;
        { The send-keyboard box is parented on whichever window asked for it.
          BOTH QTC windows are LCL forms now, so ShowModalOverWin32Parent's
          Screen.DisableForms covers them and there is no raw HWND left to name
          -- the main window is the only parent this call has. }
        ShowSendKeyboardCW;
        { focus.SetFocus, not Screen.ActiveControl := -- that property is
          read-only in the LCL; the control focuses itself. }
        if (focus <> nil) and focus.CanFocus then
           begin
           focus.SetFocus;
           end;
      end;

    menu_ctrl_cleardupesheet:
      tClearDupesheet_Ctrl_K;

    menu_ctrl_viewlogdat:
      (* The LCL form, not the Win32 dialog -- see uLogEditForm. *)
      ShowLogEditForm;

    menu_ctrl_note:
      tr4w_add_note_in_log;

    menu_ctrl_redoposscalls:
      begin
        RedoPossibleCallsAndTurnRotor(False);   // Ctrl-P -- short path
      end;

    menu_alt_ctrl_redoposscalls:                // Issue #20
      begin
        RedoPossibleCallsAndTurnRotor(True);    // Alt-Ctrl-P -- long path
      end;

    menu_ctrl_qtcfunctions:
      begin

        WAEQTC2;
        DisplayTotalScore;
        UpdateTotals2;
        // FrmSetFocus;
        tCallWindowSetFocus;

      end;

    menu_ctrl_recalllastentry:

      if EscapeDeletedCallEntry <> '' then
         begin
         PutCallToCallWindow(EscapeDeletedCallEntry);
         end;

    menu_ctrl_refreshbandmap:
      begin
        if TR4WBandMapForm <> nil then
           begin
           TR4WBandMapForm.grdSpots.SetFocus;
           end;
      end;

    menu_ctrl_cursorinbandmap:
      begin
        // BandMapSettingFocus bracketed this call to stop DefDlgProc's
        // WM_ACTIVATE handling firing a nested SetFocus that immediately
        // produced LBN_KILLFOCUS, which stole the focus straight back
        // (issue #861).  There is no DefDlgProc and no LBN_KILLFOCUS now --
        // the LCL owns focus for a control on a form -- so the guard goes with
        // the thing it was guarding against.
        if TR4WBandMapForm <> nil then
           begin
           TR4WBandMapForm.grdSpots.SetFocus;
           end;
      end;

    menu_ctrl_cursorintelnet:
      begin
        { WAS: SetFocus on a raw handle, then LB_GETCURSEL / LB_GETTOPINDEX /
          LB_GETCOUNT / LB_SETCURSEL to work out where to put the selection.
          The view says what those four were asking for. }
        if not TelnetConsoleHasFocus then
           begin
           TelnetFocusConsole;
           if TelnetConsoleSelectForEntry then
              begin
              ActiveMainWindow := awUnknown;
              end;
           end
        else
           begin
           FrmSetFocus;
           end;
        Exit;
      end;

    menu_ctrl_incAQSLinterval:
      if Settings.Message.AutoQslInterval < 6 then
         begin
         (* THROUGH THE PROPERTY, so the countdown re-seeds itself. inc()
           takes a var parameter and a property cannot be passed to one --
           which is why this used to carry the re-seed on the next line. *)
         Settings.Message.AutoQslInterval :=
            Settings.Message.AutoQslInterval + 1;
         DisplayAutoQSLInterval;
         end;

    menu_ctrl_decAQSLinterval:
      if Settings.Message.AutoQslInterval > 0 then
         begin
         Settings.Message.AutoQslInterval :=
            Settings.Message.AutoQslInterval - 1;
         DisplayAutoQSLInterval;
         end;

    menu_ctrl_showCallsign:
      begin
        if CallWindowString <> '' then
           begin
           ShowMessage(SysUtils.Format(AnsiString('Callsign %s'), [CallWindowString]));
           end
        else
           begin
           ShowMessage('Empty');
           end;
      end;

    menu_ctrl_showSpeed:
      begin
        if ActiveMode = CW then
           begin
           ShowMessage(SysUtils.Format(AnsiString('Speed %u'), [CodeSpeed]));
           end;
      end;

    menu_ctrl_showBand:
      begin
        ShowMessage(SysUtils.Format(AnsiString('Band %s'), [BandStringsArrayWithOutSpaces[ActiveBand]]));
      end;

    menu_ctrl_showQSONumber:
      begin

        ShowMessage(SysUtils.Format(AnsiString('QSO number %u'), [TotalContacts]));
      end;

    menu_ctrl_logqsowithoutcw:
      tr4w_log_qso_without_cw;

    menu_ctrl_sendspot:
      // if TelnetSock <> 0 then
      ShowSendSpot;

    menu_self_spot:
      SelfSpotFromMenu;

    menu_ctrl_clearmultsheet:
      begin
        ClearMultSheet_CtrlC;
      end;

    menu_send_message:
      begin
        tInputDialogLowerCase := True;
        SendIntercomToNet(QuickEditResponse(TC_MESSAGETOSENDVIANETWORK, 80));
      end;

    menu_ctrl_ct1bohscreen:
      ShowCT1BOHInfo;

    menu_ctrl_PlaceHolder: AddBandMapPlaceHolder;

    menu_mainwindow_setfocus: TR4WMainForm.ReturnToEntry;

    menu_insertmode:
      begin
        (* TOGGLE, SAVE, TELL THE OTHER POSITION -- the three things
          InvertBooleanCommand did through the config array, written out
          because there is no row to look the setting up in any more.

          The REPAINT is the one thing not written here, and deliberately:
          the property setter raises the change and uSettingsEffects calls
          DisplayInsertMode. That is the point of the move -- the old hook
          ran only when CheckCommand applied a row, which is why this menu
          item had to go round through the array to get the INS/OVR panel
          redrawn at all. *)
        Settings.CallWindow.InsertMode := not Settings.CallWindow.InsertMode;
        SaveSettings(TR4WConfigFileName, Settings);
        SendParameterToNetwork('INSERT MODE',
                               BA[Settings.CallWindow.InsertMode]);
      end;

    menu_ctrl_SplitOff: // n4af 4.47.5
      tr4w_alt_n_transmit_frequency;

    menu_escape:
      Escape_proc;

    menu_csv:
      ExportToCSV;

    menu_inactiveradio_cwspeedup:
      if InActiveRadioPtr.SpeedMemory < (99 - Settings.Cw.SpeedIncrement) then
         begin
         inc(InActiveRadioPtr.SpeedMemory, Settings.Cw.SpeedIncrement);
         end;

    menu_inactiveradio_cwspeeddown:
      if InActiveRadioPtr.SpeedMemory > (Settings.Cw.SpeedIncrement + 1) then
         begin
         dec(InActiveRadioPtr.SpeedMemory, Settings.Cw.SpeedIncrement);
         end;

    menu_cwspeedup:
      begin
        if tAutoCQMode = True then
           begin
           (* NOT inc() -- a property has no address. And the ceiling is
             real now: the setting is a 500..10000 subrange, where the
             bare global this replaced could be nudged upward without
             limit by holding the key down. *)
           if Settings.Cq.AutoDelay <= 9500 then
              begin
              Settings.Cq.AutoDelay := Settings.Cq.AutoDelay + 500;
              end;
           tDisplayAutoCQStatus;
           Exit;
           end;
        if ActiveMode = CW then
           begin
           SpeedUp;
           end;
      end;

    menu_cwspeeddown:
      begin
        if tAutoCQMode = True then
           begin
           if Settings.Cq.AutoDelay > 500 then
              begin
              Settings.Cq.AutoDelay := Settings.Cq.AutoDelay - 500;
              end;
           tDisplayAutoCQStatus;
           Exit;
           end;
        if ActiveMode = CW then
           begin
           SlowDown;
           end;
      end;

    //C:\>w32tm /config /syncfromflags:manual /manualpeerlist:ntp5.tamu.edu
    //C:\>w32tm /config /update

    // menu_get_offset:
    // WinExec('w32tm /stripchart /computer:pool.ntp.org /dataonly /samples:5', SW_NORMAL);

    // WinExec('cmd.exe /k start /b "w32tm /stripchart /computer:pool.ntp.org /dataonly /samples:5"', SW_NORMAL);
    //'cmd.exe /k start /b ????\conp.exe'

    // WinExec('w32tm /resync', SW_NORMAL);
    //w32tm /resync
    // w32tm /stripchart /computer:pool.ntp.org /dataonly /samples:1

    menu_beaconsmonitor:
      ShowBeaconsMonitor;

    // menu_COAX_Length_Calculator:

    // menu_Distance:

    // menu_Grid:

    // menu_lc:

    item_calculator: RunWindowsUtility('calc.exe');

    menu_reset_radio_ports:
      begin
        ResetRadioPorts;
        {logger.info('Resetting radio ports');
        if ActiveRadioPtr.tFactoryObject <> nil then
           begin
           ActiveRadioPtr.tFactoryObject.Disconnect;
           ActiveRadioPtr.tFactoryObject.Connect;
        end;

        ActiveRadioPtr.CheckAndInitializePorts_ForThisRadio;
        //
        // Handle radio two
        //
        if InActiveRadioPtr.tFactoryObject <> nil then
           begin
           InActiveRadioPtr.tFactoryObject.Disconnect;
           InActiveRadioPtr.tFactoryObject.Connect;
           end
         else if InActiveRadioPtr.tFactoryObject <> nil then
            begin
            InActiveRadioPtr.tFactoryObject.Disconnect;
            InActiveRadioPtr.tFactoryObject.Connect;
            end;

         InActiveRadioPtr.CheckAndInitializePorts_ForThisRadio;
         }
      end;

    menu_pingserver:
      begin
        // Windows ping: -w and -n are its spelling of timeout and count.
        RunWindowsUtility(SysUtils.Format('ping %s -w 2000 -n 10',
                                          [string(Settings.Server.Address)]));
      end;

    menu_runserver:
      begin
        // OUR program, so RunProgram -- it is meaningful on every platform
        // and needs no Windows guard.
        RunProgram(string(TR4W_PATH_NAME) + 'server\tr4wserver.exe', []);
      end;

    menu_windowsmanager:
      begin
        ShowWindowsManager;
        if ManageForm = nil then
           begin
           Exit;
           end;

        (* $313 IS AN UNDOCUMENTED MESSAGE AND IS LEFT ALONE ON PURPOSE.

          It appears exactly once in the tree, as a bare number, with no name
          and no comment: SendMessage(wnd, $313, 0, MakeLong(Left, Top + 20)).
          It is not any documented window message -- 0x0313 falls in the gap
          between WM_HOTKEY (0x0312) and WM_PRINT (0x0317) -- so what it is
          meant to do here cannot be read off the code, and guessing at an LCL
          equivalent (ManageForm.Top := ... + 20, say) would be inventing
          behaviour rather than porting it.

          The HANDLE PLUMBING around it is converted -- the dialog hands back a
          form now -- so this is the only thing left, derived at the one call
          that needs it. It wants an operator who knows what this feature is
          supposed to do, not a reader of the source. *)
{$IFDEF WINDOWS}
        (* $313 IS AN UNDOCUMENTED MESSAGE and that is precisely why it is
          gated rather than translated: nobody here knows what the receiving
          window does with it, so there is nothing to reimplement.  It wants an
          operator who knows what this feature is supposed to do. *)
        Windows.GetWindowRect(ManageForm.Handle, tr4w_TempRect);
        SendMessage(ManageForm.Handle, $313, 0, MakeLong(tr4w_TempRect.Left,
          tr4w_TempRect.Top + 20));
{$ENDIF}
        FrmSetFocus;
      end;

    (* SNDVOL32.EXE is no longer shipped (issue 171).  Windows keeps playback
      and recording on one Settings page, so both items open it. *)
    menu_volume_control, menu_recording_control: OpenSoundSettings;
    // menu_soundrecorder: WinExec('SNDREC32.EXE', SW_SHOWNORMAL);

    // TYPED, not `integer(@Proc)` through an lParam.  The window took an
    // untyped Pointer and called it back, so nothing checked that what OK ran
    // was a parameterless procedure -- the compiler could not have noticed a
    // mismatch here.
    menu_cabrillo: OpenStationInformationWindow(CreateCabrilloFile);
    menu_summary: OpenStationInformationWindow(SummarySheet);
    menu_3830scores: ExportTo3830Scores;  // Issue: 3830 quick-submission report
    menu_edit_cabrillo_summary: OpenStationInformationWindow(nil);  // Issue #914

    (* "IS EVERYTHING ALL RIGHT?" -- ASKED ON PURPOSE (NY4I, 2026-09-11).
      The checks are read-only and the window runs them itself, so there is
      nothing to set up here. *)
    menu_run_verification_checks: ShowVerificationChecks;
    (* ISSUE 223 AND PLAN 2.4: Correct Station Facts is a way into the
      contest values window, whose correction step does that job (backed up
      first, ending in a rescore). One window, one engine. *)
    menu_correct_station_facts: ShowContestValues(cvoCorrectLogged);
    menu_contest_values: ShowContestValues(cvoValues);
    menu_sent_exchange: OpenSentExchangeWindow;
    (* THE SETUP WIZARD ON REQUEST -- it opens by itself only on a brand-new
      install (uProgramMain); this is every later time. *)
    menu_setup_wizard: ShowSetupWizard;
    (* TOOLS -> COMMANDS (issue 87 step 0): the routine the call window runs,
      handed the item's own command word. The call window is not cleared --
      only the typed path, which put the word there, clears it. *)
    menu_cmd_adif..menu_cmd_rover:
      begin
      CheckCommandInCallsignWindow(CallWindowCommandOfMenu(LowordWparam));
      end;
    menu_export_edi: OpenStationInformationWindow(ExportToEDI);

    menu_scorebyhour: ScoreByHour;
    menu_continentlist: ContinentReport;
    menu_qsobycountry:
      {ShowReport(rtQSOsByCountryByBand);//}QSOsByCountryByBand;
    menu_adif: ExportToADIF;

    menu_trlog:
      begin
        if EscapeDeletedCallEntry <> '' then
           begin
           PutCallToCallWindow(EscapeDeletedCallEntry);
           end;
      end;

    menu_initial_ex_list:
      begin
        MakeReportFileName('CUSTOM_INITIAL.EX');
        GenerateCallsignsList(string(ReportsFilename));
        FilePreview;
      end;
    menu_allcallsigns_list: MakeAllCallsignsList;
    menu_first_call_work_ineachcountry:
      {ShowReport(rtFirstCountry);//}tFirstCallInEachCountry;
    menu_first_call_work_InEachZone:
      {ShowReport(rtFirstZone);//}tFirstCallInEachZone;

    // menu_POSSIBLEBADZONE: ZoneReport;

    menu_band_changes: BandChangeReport;

    menu_log_file_properties:
      ShowPathInFileManager(CharBufferText(TR4W_LOG_PATH_NAME));

    menu_exit: ExitProgram(True);

    (* Another contest log: closes this one through ExitProgram and starts
      again on the chosen file (issue 218). *)
    menu_open_log: OpenAnotherLog;
    menu_move_older_logs: MoveOlderLogs;

    menu_clear_log:
      if YesOrNo(TC_REALLYWANTTOCLEARTHELOG) = IDYES then
         begin
         ClearLog;
         end;

    // A DESIGNED FORM, not a MessageBox.  MessageBox does not exist off Windows,
    // and a message box cannot be opened in the designer by anyone who wants to
    // change what About says.  Same content, assembled from the same constants,
    // with the website as a clickable link.  See src/ui/lcl/uAboutForm.pas.
    menu_about:
      ShowAboutBox;

    (* ISSUE 396: which key runs a command, and where it is on the menu,
      found from a typed question. The window runs nothing -- uHowDoIForm. *)
    menu_how_do_i:
      begin
      ShowHowDoI;
      end;

    (* Zip the debug log, settings and a safe copy of the contest database,
      save it on the Desktop and open a new email to support. See
      uSupportBundle for why the zip is not attached by TR4W itself. *)
    menu_support_files:
      begin
      ShowSupportBundle;
      end;

    // menu_send_bug: SendMail('tr4w@qrz.ru', True);

    menu_historytxt:
      begin
        // Issue #986 -- open in the system default text editor, not Notepad.
        OpenInDefaultTextEditor(SysUtils.Format('%shistory.txt',
                                                [TR4W_PATH_NAME]));
      end;

    menu_wiki_rus:
      OpenUrl('http://www.tr4w.com/wiki/');

    menu_home_page:
      begin
      (* n4af 04.42.5. Version.TR4W_WEBSITE's home page:
        https://tr4w.net/ -- written out for build\referenced-urls.txt
        (issue 248), which probes it. *)
      OpenUrl(TR4W_WEBSITE + '/');
      end;

    menu_download_latest_cty_dat:
      begin
      QuickDisplay(TC_DOWNLOADINGCTYDAT);
      (* DOWNLOAD INTO THE WRITABLE DATA DIRECTORY, not over whatever
        TR4W_CTY_FILENAME happens to point at, and not into the contest
        directory either.

        TR4W_CTY_FILENAME names the file TR4W READ, and on a fresh install
        that is the SHIPPED copy under DataDir -- read-only on Linux and
        macOS, which is how this failed with "Read-only file system" on an
        AppImage (NY4I, 2026-09-10).

        THE CONTEST DIRECTORY WAS THE FIRST FIX AND IT WAS NOT ENOUGH: on
        Windows ContestDir IS DataDir, so Alt-O wrote over the shipped
        tr4w/target/cty.dat -- which on a developer's machine is a tracked
        file in the repository (NY4I, 2026-09-24).  DownloadedDataDir is
        writable on all three platforms and is inside none of them.

        FCONTEST.SetUpFileNames looks there FIRST, so this is also what makes
        the new file the one that gets used. *)
      DownloadCTYAsync(DownloadedDataFilePath('CTY.DAT'),
        BackgroundEvents.CTYDownloadFinished);
      end;

    // CHECK FOR UPDATES.  uCheckLatestVersion has existed complete, with a
    // download link and a translated prompt, since the D7 days and had NO
    // CALLER -- the only route to it was inside a brace-commented block.  NY4I
    // asked for it on the Help menu (2026-08-22), after the bench queue sent him
    // looking for an option that did not exist.
    //
    // THE REQUEST RUNS ON A WORKER THREAD (issues 194 and 249): this returns at
    // once and the answer is shown on the main thread when it arrives.
    menu_check_latest_version:
      begin
      CheckLatestVersion;
      end;

    menu_download_trmaster:
      begin
      QuickDisplay(TC_DOWNLOADINGTRMASTERDTA);
      (* THE TARGET IS KEPT FOR THE HANDLER: the file just written is the one
        SCP loads when the download finishes. *)
      BackgroundEvents.TRMasterTarget := TRMasterDownloadTarget;
      DownloadTRMasterAsync(BackgroundEvents.TRMasterTarget,
        CharBufferText(CD.ActiveFilename),
        BackgroundEvents.TRMasterDownloadFinished);
      end;

    menu_download_call_history:
      begin
      (* MANUAL ONLY: this arm is the one caller. The contest is read HERE, on
        the main thread, and the worker gets plain values. *)
      if CallHistoryDownloadRunning then
         begin
         QuickDisplay(SCallHistoryBusy);
         end
      else
         begin
         callHistoryJob := NewCallHistoryJob(ContestIdentity(Contest));
         if callHistoryJob = nil then
            begin
            QuickDisplay(SCallHistoryNoSource);
            end
         else
            begin
            QuickDisplay(SCallHistoryDownloading);
            DownloadCallHistoryAsync(callHistoryJob,
              BackgroundEvents.CallHistoryDownloadFinished);
            end;
         end;
      end;

    menu_download_pota_parks:
      begin
      QuickDisplay(TC_DOWNLOADINGPOTAPARKS);
      (* THE DOWNLOAD TARGET, NOT THE LOOKUP.  POTAParksFilePath is a
        two-tier READ -- the downloaded copy if there is one, the shipped copy
        otherwise -- and handing it to the downloader wrote the new file over
        whichever of the two had answered, including a copy inside the macOS
        bundle. *)
      DownloadPOTAParksAsync(POTAParksDownloadTarget,
        BackgroundEvents.PotaDownloadFinished);
      end;

    menu_repeat_pota_parks:
      HandleRepeatPOTAParks;

    menu_hamscore_resync:                 // Issue #783 Phase 3
      begin
      HamScoreResyncWithConfirmation;
      end;

    menu_spmode_ortab:
      ProcessTAB(LowordWparam);

    menu_cqmode: SetOpMode(CQOpMode);
    tr4w_accelerator_vkreturn: ProcessReturn;

    // menu_alt_resetwakeup:
    // WakeUpCount := 0;
    menu_alt_init_qso: InitializeQSO;

    menu_settimezone:
      TimeApplet(1);

    menu_rescore:
      begin
        RescoreLog;
      end;

    //tLoadinLog({True, }True);
    // RunRescoreDialog(UPDATEALLQSOS);

    // menu_fast_rescore: RunRescoreDialog(FASTRESCORE);

    menu_login:
      begin
        PromptOperatorLogin;
      end;

    menu_swap_operator:
      begin
        (* PASSING THE MIC (issue 508): back to the operator logged in before
          the current one, through ApplyOperatorLogin like every login. With
          nobody to go back to, the login prompt opens instead. *)
        swapTarget := SwapOperatorTarget(GPreviousOperator,
                                         string(CharBufferText(CurrentOperator)));
        if swapTarget = '' then
           begin
           PromptOperatorLogin;
           end
        else if not ApplyOperatorLogin(swapTarget) then
           begin
           ShowMessage(TC_LOGINCALLDOESLOOKLIKECALLSIGN);
           end;
      end;

    menu_net_connect:
      NetLinkConnect;

    menu_net_disconnect:
      NetLinkDisconnect;

    menu_net_reconnect:
      NetLinkReconnect;

    menu_net_showwindow:
      ShowTR4WWindow(tw_NETWINDOW_INDEX);

    menu_getserverlog:
      (* SYNCHRONIZE. D7 sent the server a request for its log-compare packet,
        compared CRC32s of the two .TRW files and, when they differed, opened
        the Difference-in-logs dialog and from it the window below. There is no
        CRC to compare now, so the row opens the window: Get server log fetches
        and shows the server's log, and the second button ADDS the QSOs this log
        lacks (Phase 1, C6). *)
      ShowServerLogSync;

    menu_clearserverlog:
      begin
        tInputDialogWarning := True;
{$IF NOT tDebugMode}
        if QuickEditResponse(TC_CLEARALLLOGS, 12) = 'CLEARALLLOGS' then
{$IFEND}

        begin
          NetSendClearAllLogs;
        end;
      end;

    menu_clear_dupesheet_in_network:
      begin
        tInputDialogWarning := True;
{$IF NOT tDebugMode}
        if QuickEditResponse(TC_CLEAR_DUPESHEET_NET, 14) = 'CLEARDUPESHEET' then
{$IFEND}
        begin
          ServerMessage.smMessage := SM_CLEAR_DUPESHEET_MESSAGE;
          SendToNet(ServerMessage, SizeOf(ServerMessage));
        end;
      end;

    menu_clear_multsheet_in_network:
      begin
        tInputDialogWarning := True;
{$IF NOT tDebugMode}
        if QuickEditResponse(TC_CLEAR_MULTSHEET_NET, 14) = 'CLEARMULTSHEET' then
{$IFEND}
        begin
          ServerMessage.smMessage := SM_CLEAR_MULTSHEET_MESSAGE;
          SendToNet(ServerMessage, SizeOf(ServerMessage));
        end;
      end;

    // menu_compare_logs: SendToNet(NET_LOGINFO_MESSAGE, SizeOf(NET_LOGINFO_MESSAGE));

  {  menu_wa7bnm_calendar:
      OpenUrl('http://www.hornucopia.com/contestcal/weeklycont.php');
    // Shellexecute(0, 'open', 'http://www.hornucopia.com/contestcal/weeklycont.php', nil, nil, SW_NORMAL); // 4.75.3
    {begin
    http := TidHttp.Create(nil);
    try
    page := http.get('http://www.hornucopia.com/contestcal/weeklycont.php');
    finally
    http.Free;
    end;
    end;
    }
    // THROUGH OpenUrl, which is what the commented-out line above each of
    // these already said.  Four menu items had grown their own ShellExecute
    // beside a disabled call to the helper -- so the helper had six callers and
    // four bypassers, and only the callers would have been fixed by a change to
    // it.  Phase 8: ShellExecute has no Mac or GTK equivalent; LCLIntf.OpenURL
    // does, and it now lives in exactly one place.
    menu_3830_scores_posting: // 4.51.8
      OpenUrl('http://www.3830scores.com/');

    menu_arrl_submit: // 4.53.3
      OpenUrl('http://contest-log-submission.arrl.org/');

    menu_qrzru_calendar:
      begin
        OpenUrl(SysUtils.Format('http://www.qrz.ru/contest/detail/%d.html',
                                [ContestIdentity(Contest).QRZRUId]));
      end;

    menu_WA7BNM_calendar:
      begin
        OpenUrl(SysUtils.Format('https://contestcalendar.com/contestdetails.php?ref=%u',
                                [ContestIdentity(Contest).WA7BNMId]));   // 4.127.1

      end;

    menu_ctrl_execute_config: // 4.67.5
      begin
        if OpenFileDlg('', TC_CONFIGURATION_FILE + ' (*.cfg)|*.cfg',
                       TR4W_EXECONFIGFILE_FILENAME, False) then
          // TR4W_EXECONFIGFILE_FILENAME is a NUL-terminated AnsiChar array that
          // OpenFileDlg fills with SetCharBuffer -- NOT a ShortString. A ShortString()
          // variable cast once stood here and read the path's first character as its
          // length ('C' gave 67). It is read back with CharBufferText, the inverse of
          // that write, and handed on as the UTF-8 bytes ExecuteConfigurationFile takes.
           begin
           ExecuteConfigurationFile(LclText(CharBufferText(TR4W_EXECONFIGFILE_FILENAME)));
           end;
      end;

    menu_ctrl_shdxcallsign:
      begin
        FillChar(TempCallstring, SizeOf(TempCallstring), 0);
        if CallWindowString <> '' then
           begin
           TempCallstring := CallWindowString
           end
        else
           begin
           TempCallstring := VisibleLog.LastEntry(False, letCallsign);
           end;

        if TempCallstring <> '' then
           begin
           SendViaTelnetSocket(SysUtils.Format(AnsiString('SH/DX %s 5'),
                                               [TempCallstring]));
           end;
      end;

  end;
end;

procedure ProcessTAB(lowparam: Word);
begin
  (* Was guarded by the NOT arm of the MorseRunner switch -- the arm that
    actually compiled. MorseRunner is gone, so this is simply what ProcessTAB
    does. *)
  if lowparam = menu_spmode_ortab then
    if OpMode = CQOpMode then
       begin
       SetOpMode(SearchAndPounceOpMode);
       Exit;
       end;

  // ChangeFocus('ProcessTAB');

  if ActiveMainWindow = awCallWindow then
     begin
     tExchangeWindowSetFocus
     end
  else if ActiveMainWindow = awExchangeWindow then
     begin
     tCallWindowSetFocus;
     end;
  {
  if tr4w_CallWindowActive then
  begin
  tExchangeWindowSetFocus;
  tr4w_CallWindowActive := False;
  end
  else
  if tr4w_ExchangeWindowActive then
  begin
  tCallWindowSetFocus;
  tr4w_CallWindowActive := True;
  end
  }
end;

procedure ProcessKeyDownTerm; // 4.46.2
begin
  if activeradioptr^.cwbycat and autosendenable and Settings.Cq.AutoCallTerminate then
    if length(CallWindowString) = Settings.Cw.AutoSendCharacterCount then
       begin
       tExchangeWindowSetFocus;
       tSetExchWindInitExchangeEntry;
       CheckAndSetInitialExchangeCursorPos;
       processreturn;
       end;
end;

procedure ProcessReturn;
var
  revnr: string[6];

label
  SetFreq;
begin

   (* instrumentation 2026-09-03 -- see ProcessMenu above. *)
   if logger <> nil then
      begin
      logger.Debug('[Menu] ProcessReturn entered');
      end;
  tDispalyOnAirTime;

  // ENTER IN THE TELNET COMMAND BOX SENDS.  Was a GetParent comparison against
  // the combo's raw handle -- a combo box being two windows is why the parent
  // and not the handle itself -- followed by a synthesised WM_COMMAND 104.
  if TelnetCommandHasFocus then
     begin
     // Was `TelnetSock <> 0`.  The raw socket handle is gone; ask uTelnet
     // whether the cluster link is up (uDXClusterClient owns the socket).
     if TelnetIsConnected and Assigned(TelnetFormOnSend) then
        begin
        TelnetFormOnSend;
        end;
     Exit;
     end;

  // ENTER IN THE BAND MAP TUNES THE RADIO.  This used to PostMessage a
  // hand-assembled WM_COMMAND -- 131173 is LBN_DBLCLK in the high word and the
  // list box's control id in the low word -- so the band map's dialog proc
  // would run its double-click arm.  Synthesising a notification in order to
  // reach a routine is a Win32 idiom for "I have no way to call that"; the form
  // exposes the action.
  (* DOES THE SPOT GRID HAVE FOCUS? Asked of the LCL.

    Was `Windows.GetFocus` into a TempHWND, compared against
    grdSpots.Handle -- a native handle pulled back out of an LCL control to be
    matched against another one. Screen.ActiveControl is the same question with
    no handle at either end, and it is what the LCL keeps up to date. *)
  if (TR4WBandMapForm <> nil) and
     (Screen.ActiveControl = TR4WBandMapForm.grdSpots) then
     begin
     TR4WBandMapForm.SpotsDblClick(nil);
     Exit;
     end;

  // ENTER ON A CONSOLE LINE TUNES TO IT, and it is the same action the double
  // click runs.  This used to PostMessage a hand-assembled WM_COMMAND -- 131173
  // is LBN_DBLCLK in the high word over the list box's control id -- to reach
  // the dialog procedure's double-click arm.  Same idiom the band map shed just
  // above, and for the same reason: synthesising a notification in order to
  // reach a routine means there was no way to call it.
  if TelnetConsoleHasFocus then
     begin
     if (TelnetConsoleSelected >= 0) and Assigned(TelnetFormOnConsoleDblClick) then
        begin
        TelnetFormOnConsoleDblClick(TelnetConsoleSelected);
        end;
     Exit;
     end;

  // if tr4w_ExchangeWindowActive = False then if tr4w_CallWindowActive = False then
  (* The grid raises its own OnDblClick -- see TTR4WMainForm.MainLogDblClick.
    This arm tested a window handle against the log's, and there is no handle
    to test. *)

  // check if membership # entered
  // n4af 4.67.2 check for reverse lookup of membership #
  // 4.67.3 look for member # in trmaster.asc
  if (CallWindowString[1]) = 'R' then
     begin
     RevNr := copy(CallWindowString, 2, length(callwindowstring) - 1);
     if StringIsAllNumbers(RevNr) then
        begin
        if not CallsignsList.FindNumber(RevNr) then
           begin
           exit;
           end;
        PutCallToCallWindow(CallWindowString);
        exit;
        end;
     end;
  SetFreq:
  if TuneOnFreqFromCallWindow then
     begin
     Exit;
     end;
  (* TXON and TXOFF ARE COMMANDS: they stop here. Falling through keyed the
    word as a callsign, and a second Enter logged it. *)
  if CallWindowString = 'TXON' then
     begin
     logger.debug('Calling tPTTVIACAT with true');
     tPTTVIACAT(true);
     tCleareCallWindow('TXON command');
     Exit;
     end
  else if CallWindowString = 'TXOFF' then
     begin
     tPTTVIACAT(false);
     tCleareCallWindow('TXOFF command');
     Exit;
     end;
  if OpMode = CQOpMode then
     begin
     ctyGetCountryID(callwindowstring);
     if SwitchNext then //4.52.3
        begin
        if (CallWindowString <> '') then // 4.92.2
           begin
           SwitchNext := False; // 4.92.2
           Switch := False;
           // B1: ask the ACTIVE keyer (was WKBusy or CWThreadID -- CAT and YCCC
           // were simply missing here, so a CQ advance could interrupt CW they
           // were still sending).  4.52.4 issue 192
           if CWStillBeingSent then
              begin
              FlushCWBuffer;
              ReturnInCQOpMode;
              exit;
              end
           else
              begin
              swapradios;
              end;
           if (AutoSendEnable) and (Settings.Cw.AutoSendCharacterCount > 0) then
              begin // end 4.52.4
              SwapRadios;
              InactiveRigCallingCQ := False;
              end;
           end;
        end;

     if switch = False then // n4af 4.44.7
        begin
        InactiveRigCallingCQ := False // n4af 4.42.11
        end
     else
        begin
        if autosendenable then // n4af 4.44.7
           begin // do not swap yet if autosend
           switch := False;
           ReturnInCQOpMode;
           exit;
           end;
        checkinactiverigcallingcq;
        Switch := False;
        if CallWindowString = '' then // 4.52.3
           begin
           SwitchNext := False;
           end;
        // exit;
        end;
     ReturnInCQOpMode;
     Exit;
     end;

  if OpMode = SearchAndPounceOpMode then
     begin
     ReturnInSAPOpMode;
     // Exit;
     end;

end;

procedure RepeatLastCWMessage;
   // '=' repeat-last-CW-message: replay the exact characters last sent on CW.
   // Centralized so it works in both the call and exchange windows -- it is
   // dispatched from the main message loop (tr4w.lpr), the same way the
   // function keys are, rather than from a single window's key handler.
begin
   (* Digital (issue #463) replays LastDigitalMessage; it needs the terminator
     in every case, because that is what commits the text to the engine. *)
   if LastMessageForMode(ActiveMode) <> '' then
      begin
      AddStringToBuffer(LastMessageForMode(ActiveMode), CWToneNow);
      if MessageGoesByCAT or (ActiveMode = Digital) then
         begin
         AddStringToBuffer(CWByCATBufferTerminator, CWToneNow);
         end;
      end;
end;

function AutoSendKeysCallWindowKey(aKey: Char): boolean;
begin
   (* ISSUE 258.  While auto-send runs, CallWindowKeyDownProc keys each
     keystroke as it arrives.  Until issue 258 it keyed EVERY keystroke except
     Backspace and the start-sending-now key -- and D7 did the same
     (C:\TR4W MainUnit.CallWindowKeyDownProc, the same unfiltered branch).

     The possible-call keys (default ',' '.' ';') are commands in the call
     window: they move or accept the possible-call selection, and
     KeyboardCallsignChar (tree.pas) refuses them, so they never enter the
     callsign.  Keying them made the transmitted call differ from the call on
     the screen, and each keyer did something different with them:
       CPU keyer   '.' -> .-.-.-   ',' -> --..--   ';' -> no element, a gap
       WinKeyer    '.' period   ',' comma   ';' AA  (WK3 datasheet, Table 14)
       KY radios   ';' ENDS the 'KY <text>;' command early -- the rest of the
                   frame reaches the radio as a malformed command
       TCI         ';' is escaped to '*', which the server strips
     Compared with the SETTINGS, not the literals, because an operator can
     remap all three keys. *)
   Result := (aKey <> Settings.Cw.StartSendingNowKey)   and
             (aKey <> Settings.PossibleCall.LeftKey)    and
             (aKey <> Settings.PossibleCall.RightKey)   and
             (aKey <> Settings.PossibleCall.AcceptKey);
end;

procedure CallWindowKeyDownProc(wParam: integer);
var
  Key: Char;
  itempos: integer;
label
  wait;
begin
  CallWinKeyDown := True; // 4.52.4
  CallsignIsTypedByOperator := True;
  Key := Char(wParam);
  logger.trace('[CallWindowKeyDownProc] Key pressed = ' + key);
  if tAutoCQMode then
    if TryKillAutoCQ then
       begin
       Escape_proc;
       end;

  if key = '-' then
     begin
     tr4w_alt_n_transmit_frequency; // Note this is a toggle
     tCleareCallWindow;
     CallWindowCharConsumed := True; // prevent WM_CHAR from inserting '-' into the cleared field
     Exit;
     end;

  // '=' repeat-last-CW-message is handled centrally in the main message loop
  // (tr4w.lpr WM_CHAR) so it works in both the call and exchange windows.
  // start sending now code
  if Key = Settings.Cw.StartSendingNowKey then
    if tAutoSendMode = False then
      if OpMode = CQOpMode then
        if ActiveMode = CW then
          if CallWindowString <> '' then
            // if (not StringHas(CallWindowString, '/')) then
             begin
             if Settings.Message.Enable then
                begin
                CheckInactiveRigCallingCQ;
                (* Typed for the active radio, whatever radio the last message
                  was sent on. *)
                ReturnKeyersToActiveRadio;
                DebugMsg('[CallWindowKeyDownProc] Call AddStringToBuffer with ' +
                  CallWindowString);
                AddStringToBuffer(CallWindowString, CWToneNow);
                if IsCWByCATActive then
                   begin
                   (* Before the terminator, which sends the text: more of this
                     call follows (uCWKeyerCAT.CWByCATSend). *)
                   tAutoSendMode := True;
                   DebugMsg('[CallWindowKeyDownProc] Calling AddStringToBuffer with CWByCATBufferTerminator');
                   AddStringToBuffer(CWByCATBufferTerminator, CWToneNow);
                   end;
                // PTTForceOn;
                tAutoSendMode := True;
                end;
             end;
  // autosend code here
  if (tAutoSendMode = True) then
     begin
     if Key = BackSpace then
        begin
        if EditingCallsignSent then
           begin
           // if length(CallWindowString) > 0 then
          { begin
        // Delete(CallWindowString, length(CallWindowString), 1);
        end }
           end

        else if (CWEnabled and DeleteLastCharacter) or not CWEnabled then
           begin
           end
        else
           begin
           logger.trace('[CallWindowKeyDownProc] Calling AddStringToBuffer with !');
           AddStringToBuffer('!', CWToneNow);
           EditingCallsignSent := True;
           end;

        end
     else
        begin
        if AutoSendKeysCallWindowKey(Key) then
           begin
           // B2: the three-way keyer branch that stood here (CAT sends the char
           // plus its terminator, WinKeyer sends UpCase'd, CPU buffers the raw
           // char) is now the adapters' SendChar bodies, each preserved verbatim
           // -- including the YCCC oddity that autosend chars go to the CPU keyer
           // because no YCCC arm ever existed here (quirk Q4).
           ActiveCWKeyer.SendChar(Key);
           end;
        EditingCallsignSent := False;
        end;
     end;
  if (SwitchNext {and (CallWindowString<>'')} and CWStillBeingSent) then
    // B1: was (CWThreadID <> 0) or wkBUSY or ActiveRadioPtr.CWByCAT_Sending;
    // now the active keyer only -- adds YCCC, and a stale latch on an
    // unselected backend no longer blocks the swap.  4.52.10
     begin
     FlushCWBuffer;
     SwapRadios;
     logger.trace('[CallWindowKeyDownProc] SwapExit');
     exit;
     end;
  // CallsignsList.CreatePartialsList(CallWindowString);
  if not Settings.CallWindow.InsertMode then
     begin
     // OVERTYPE: select the character under the caret, so the next keystroke
     // replaces it instead of being inserted before it.  This was
     // EditSetSelLength on wh[mweCall] -- EM_GETSEL, EM_SETSEL and
     // EM_SCROLLCARET.  The LCL's SelStart setter scrolls the caret into view
     // itself (win32wsstdctrls.pp:1376), so the third message has no
     // counterpart to lose.
     SetEntrySel(TR4WCallEdit, EntrySelStart(TR4WCallEdit), 1);
     end;
  if CWStillBeingSent then
    // B1: same substitution as above.  4.52.10
     begin
     Switch := False;
     SwitchNext := False;
     InactiveRigCallingCQ := False;
     InactiveSwapRadio := False;
     end;

  itempos := SelectedPossibleCall;
  logger.trace('[CallWindowKeyDownProc] itemrpos');
  if Key = Settings.PossibleCall.LeftKey then
     begin
     dec(itempos);
     end;
  if Key = Settings.PossibleCall.RightKey then
     begin
     inc(itempos);
     logger.trace('[CallWindowKeyDownProc] itemright set ' + Key);
     end;
  if itempos = -1 then
     begin
     itempos := 0;
     end;
  SelectPossibleCall(itempos);

  // Re-read rather than trusting itempos: SelectPossibleCall ignores an index
  // past the end, exactly as LB_SETCURSEL did, so the walk can ask for a row
  // that does not exist and the selection simply stays put.
  itempos := SelectedPossibleCall;

  if Key = Settings.PossibleCall.AcceptKey then

    if PossibleCallCount > 0 then
       begin
       logger.trace('[CallWindowKeyDownProc] PutCallToCallWindow ' + Key);
       PutCallToCallWindow(LogSCP.PossibleCallList.List[itempos].Call);
       end;

end;

procedure CallWindowKeyUpProc;
begin
  if AutoSendEnable then
     begin
     if Settings.Cw.AutoSendCharacterCount = length(CallWindowString) then
        begin
        DebugMsg('[CallWindowKeyUpProc] Calling StartSendingNow with False');
        StartSendingNow(False);
        end;
     end;
end;

{------------------------------------------------------------------------------}

procedure ExchangeWindowKeyDownProc(wParam: integer);
var
  //c: hwnd;
  itempos: integer;
  key: char;

begin
  // `c := wh[mweExchange]` WAS HERE, and it was a dead store into LOGWIND's
  // interface-scope global `c` -- the LOCAL of that name is commented out just
  // above, which is how the write escaped.  Nothing in the program reads that
  // global; swept every unit 2026-08-24.
  Key := Char(wParam);
  itempos := SelectedPossibleCall;
  if Key = Settings.PossibleCall.LeftKey then
     begin
     dec(itempos);
     end;
  if Key = Settings.PossibleCall.RightKey then
     begin
     inc(itempos);
     end;
  if itempos = -1 then
     begin
     itempos := 0;
     end;
  SelectPossibleCall(itempos);

  // Re-read rather than trusting itempos: SelectPossibleCall ignores an index
  // past the end, exactly as LB_SETCURSEL did, so the walk can ask for a row
  // that does not exist and the selection simply stays put.
  itempos := SelectedPossibleCall;

  if Key = Settings.PossibleCall.AcceptKey then

    if PossibleCallCount > 0 then
       begin
       PutCallToCallWindow(LogSCP.PossibleCallList.List[itempos].Call);
       end;

  // If the contest type uses sections and we see a section starting to be typed,
  // start pre-filling the fields where the cals are placed for SCP
  // This code is a shell at the moment for implementation of Issue 87
  // Uncomment call in MsgLoop to call this when the window is mweExchange
end;
{------------------------------------------------------------------------------}

(* THE TITLE OF A RADIO SLOT'S WINDOWS: the localized label, plus the rig name
  when it differs. The radio panel and its panadapter both ask this; they used
  to build it in two copies.

  THE GUARD ON rigName IS NOT PADDING. RadioName is INITIALISED to
  TC_RADIO1/TC_RADIO2 (logradio.pas) and only replaced when a definition is
  applied, so appending it unconditionally reads "Radio 1 Radio 1" on a station
  with no radio configured -- the state this panel is most often opened in while
  one is being set up. An emptied slot lands there too, and correctly reads just
  "Radio 2".

  THE LABEL IS A MENU ROW'S STRING, so it is shown without its '&' markup
  (DisplayedText) -- but compared WITH it, because RadioName is initialised to
  the same raw string. The rig name is the operator's own text and is shown as
  typed. UnicodeSameText, not SameText: SysUtils' plain name takes the 8-bit
  string and would narrow a Cyrillic rig name before comparing it. *)
function RadioWindowTitle(const aSlot: integer): string;
var
   radioLabel, rigName: string;
   Radio: RadioPtr;
begin
   if aSlot = 2 then
      begin
      radioLabel := TC_RADIO2;
      Radio := @Radio2;
      end
   else
      begin
      radioLabel := TC_RADIO1;
      Radio := @Radio1;
      end;

   Result := string(DisplayedText(TCaption(radioLabel)));
   rigName := Trim(string(Radio.RadioName));
   if (rigName <> '') and (not UnicodeSameText(rigName, radioLabel)) then
      begin
      Result := Result + ' ' + rigName;
      end;
end;

{ Re-title a radio panel from the radio currently in that slot.

  CALLED WHENEVER THE SLOT CHANGES, not only when the window opens. The caption
  was previously built inline in OpenTR4WWindow, with a comment admitting it
  went stale if the radio changed while the panel was up. Profiles turned that
  from a corner case into the normal one: activating a profile repoints BOTH
  slots at once, so the panels were left naming the PREVIOUS profile's radios,
  and a slot set to (none) kept the name of the radio just removed from it
  (NY4I, 2026-08-31).

  DOES NOTHING IF THE WINDOW IS NOT OPEN: there is no caption to set, and the
  open path calls this itself. The title itself is RadioWindowTitle's. }
procedure RefreshRadioWindowCaption(const ID: WindowsType);
var
   lclForm: TCustomForm;
begin
   if not (ID in [tw_RADIOINTERFACEWINDOW1_INDEX, tw_RADIOINTERFACEWINDOW2_INDEX]) then
      begin
      Exit;
      end;

   { The handle is read straight from the array rather than held in an HWND
     local. Lint-Win32Dialogs counts declarations too, and this routine adds no
     Win32 SURFACE -- it is the same SetWindowTextW that was inline in
     OpenTR4WWindow, moved. A baseline raised for a variable would be a baseline
     raised for nothing. }
   if tr4w_WindowsArray[ID].WndForm = nil then
      begin
      Exit;
      end;

   (* THE PANEL IS AN LCL FORM; its title is a property. LclFormFor answers for
     both radio slots, and the guard above has already established the window
     exists.

     PWideChar(WideString(...)) is also the exact shape that produced garbled
     captions elsewhere in this tree -- there it was a POINTER CAST of a
     resourcestring rather than a conversion. Here the WideString() made it a
     real conversion, so it worked; it is going because the Win32 call it fed
     is going, not because it was broken. *)
   lclForm := LclFormFor(ID);
   if lclForm <> nil then
      begin
      if ID = tw_RADIOINTERFACEWINDOW2_INDEX then
         begin
         lclForm.Caption := TCaption(RadioWindowTitle(2));
         end
      else
         begin
         lclForm.Caption := TCaption(RadioWindowTitle(1));
         end;
      end;
end;

{ Both radio panels and both dupe sheets, after anything that can repoint a
  slot. }
procedure RefreshRadioWindowCaptions;
begin
   RefreshRadioWindowCaption(tw_RADIOINTERFACEWINDOW1_INDEX);
   RefreshRadioWindowCaption(tw_RADIOINTERFACEWINDOW2_INDEX);
   RefreshDupeSheetCaption(@Radio1);
   RefreshDupeSheetCaption(@Radio2);
end;


(* SET A MENU ITEM'S ENABLED / CHECKED / CAPTION, or do nothing if there is no
  such item.

  MenuItemById answers nil for an id the menu does not contain, and that is an
  ORDINARY outcome: two rows are removed on some contests, and the window menu
  is asked about ids that a given build may not have. Reaching a nil here would
  be an access violation inside a menu handler -- a fault that surfaces
  mid-contest -- so the guard lives in one place rather than at twenty call
  sites. *)
procedure SetMenuEnabled(const aId: word; const aEnabled: boolean);
var
   item: TMenuItem;
begin
   item := MenuItemById(aId);
   if item <> nil then
      begin
      item.Enabled := aEnabled;
      end;
end;

procedure SetMenuChecked(const aId: word; const aChecked: boolean);
var
   item: TMenuItem;
begin
   item := MenuItemById(aId);
   if item <> nil then
      begin
      item.Checked := aChecked;
      end;
end;

procedure SetMenuCaption(const aId: word; const aText: string);
var
   item: TMenuItem;
begin
   item := MenuItemById(aId);
   if item <> nil then
      begin
      item.Caption := TCaption(aText);
      end;
end;

{ The item's caption, or '' when the menu has no such row. }
function MenuCaption(const aId: word): string;
var
   item: TMenuItem;
begin
   Result := '';
   if MenuItemById(aId) <> nil then
      begin
      Result := string(MenuItemById(aId).Caption);
      end;
end;

(* WHICH OPERATING AID A WINDOW IS -- M9a, 2026-10-02.

  UI WIRING, NOT A RULE. The contest says which aids it allows
  (TContestBase.PermittedOperatingAids); this says which window IS which aid,
  which only the UI knows: the master-file window is Super Check Partial, the
  Telnet window the DX cluster, the post-scores window live score posting.
  False for every other window. *)
function OperatingAidOfWindow(aID: WindowsType; out aAid: TOperatingAid): boolean;
begin
   Result := True;
   aAid := oaSuperCheckPartial;
   case aID of
      tw_MASTERWINDOW_INDEX:
         begin
         aAid := oaSuperCheckPartial;
         end;
      tw_TELNETWINDOW_INDEX:
         begin
         aAid := oaDXCluster;
         end;
      tw_POSTSCORESWINDOW_INDEX:
         begin
         aAid := oaScorePosting;
         end;
   else
      begin
      Result := False;
      end;
   end;
end;

procedure OpenTR4WWindow(ID: WindowsType; aTakeFocusBack: boolean = True);
const
  NORESIZEEDWINDOW = SWP_SHOWWINDOW or SWP_NOSIZE;
  wi: array[WindowsType] of WindowsType = (
    tw_MAINWINDOW_INDEX,
    tw_BANDMAPWINDOW_INDEX,
    tw_MASTERWINDOW_INDEX,
    tw_FUNCTIONKEYSWINDOW_INDEX,
    tw_MASTERWINDOW_INDEX,
    tw_REMMULTSWINDOW_INDEX,
    tw_RADIOINTERFACEWINDOW1_INDEX,
    tw_RADIOINTERFACEWINDOW1_INDEX,
    tw_TELNETWINDOW_INDEX,
    tw_NETWINDOW_INDEX,
    tw_MMTTYWINDOW_INDEX,
    tw_INTERCOMWINDOW_INDEX,
    tw_POSTSCORESWINDOW_INDEX,
    tw_STATIONS_INDEX,
    tw_REMMULTSWINDOW_INDEX,
    tw_REMMULTSWINDOW_INDEX,
    tw_REMMULTSWINDOW_INDEX,
    tw_Unused17,                 // was tw_MP3RECORDER; the slot keeps its ordinal
    tw_REMMULTSWINDOW_INDEX,
    tw_MASTERWINDOW_INDEX,
    tw_HAMSCOREWINDOW_INDEX,   // Issue #783 Phase 4 -- HamScore status window
    tw_EXTLOGGERSWINDOW_INDEX, // 2026-11-24 -- External loggers window
    tw_ROTATORWINDOW_INDEX,
    tw_DIGITALWINDOW_INDEX,
    tw_YCCCBOXWINDOW_INDEX,
    tw_STATISTICSWINDOW_INDEX,
    tw_Dummy11
    );
var
  TempFlag: Cardinal;
  Radio: RadioPtr;
  // The LCL form this window IS, when it is one, so the show at the bottom does
  // not have to ask a second time which windows are forms.
  lclForm: TCustomForm;
  { The window's title, taken from its menu row -- see below. }
  menuTitle: string;
  (* The operating aid this window is, if it is one -- M9a. *)
  aid: TOperatingAid;
  (* Where the form opens: the saved rect, or for a relocated window the
    rect TR4W placed it at (PlacedRect). *)
  openRect: TRect;
begin
  (* A WINDOW FOR AN AID THE CONTEST FORBIDS DOES NOT OPEN -- M9a. This was
    `Contest = WRTC` and the same three windows: the master file (Super Check
    Partial), the DX cluster and score posting. *)
  if OperatingAidOfWindow(ID, aid) and
     (not (aid in ContestIdentity(Contest).PermittedOperatingAids)) then
     begin
     Exit;
     end;


  if ID = tw_NETWINDOW_INDEX then
    if not (Settings.Computer.Id in ['A'..'Z']) then
       begin
       // showwarning(TC_SETCOMPUTERIDVALUE);

       SetCommand('COMPUTER ID');
       Exit;
       end;

  (* THE MMTTY WINDOW IS GONE (NY4I, 2026-12-14): the Digital window launches
    and hosts the digital program of either engine.  The enum slot stays (the
    window menu ids are 10199 + the ordinal, and the saved layout names it), so
    a layout that still lists it opens nothing. *)
  if ID = tw_MMTTYWINDOW_INDEX then
     begin
     logger.Info('[Window] the MMTTY window no longer exists; use the Digital window');
     Exit;
     end;

  if tWindowsExist(ID) then
     begin
     Exit;
     end;

  SetMenuChecked(10199 + Ord(ID), True);
  tr4w_WindowsArray[ID].WndVisible := True;

 
 // if ID = tw_RADIOINTERFACEWINDOW2_INDEX then
 // h := CreateDialogParam(hInstance, MAKEINTRESOURCE(tw_RADIOINTERFACEWINDOW1_INDEX), tr4whandle, tr4w_WindowsArray[tw_RADIOINTERFACEWINDOW1_INDEX].WndProcAdr, integer(ID))
 // else
 // h := CreateDialogParam(hInstance, MAKEINTRESOURCE(ID), tr4whandle, tr4w_WindowsArray[ID].WndProcAdr, integer(ID));


  //h := CreateDialogParam(hInstance, MAKEINTRESOURCE(wi[ID]), tr4whandle, tr4w_WindowsArray[ID].WndProcAdr, integer(ID));

  // THE FIRST tw_ WINDOW THAT IS AN LCL FORM, and the seam every other one will
  // use as it converts.  One test before the DLGTEMPLATE call, returning the
  // form's Handle -- the same strangler shape CreateTR4WMainForm used for the
  // main window in Phase 3a.
  //
  // Everything downstream keeps working because it only ever dealt in a handle
  // and a rectangle: WndHandle, WndVisible, WndRect, the SetWindowPos that
  // positions it, and CloseTR4WWindow.
  lclForm := nil;
  if ID = tw_FUNCTIONKEYSWINDOW_INDEX then
     begin
     CreateTR4WFunctionKeysWindow;
     lclForm := TR4WFunctionKeysForm;
     end
  else if ID = tw_BANDMAPWINDOW_INDEX then
     begin
     CreateTR4WBandMapWindow;
     lclForm := TR4WBandMapForm;
     end
  else if ID = tw_STATIONS_INDEX then
     begin
     CreateTR4WStationsWindow;
     lclForm := TR4WStationsForm;
     end
  else if ID = tw_TELNETWINDOW_INDEX then
     begin
     CreateTR4WTelnetWindow;
     lclForm := TR4WTelnetForm;
     end
  else if (ID = tw_REMMULTSWINDOW_INDEX)  or
          (ID = tw_STATIONS_RM_DX)        or
          (ID = tw_STATIONS_RM_DOM)       or
          (ID = tw_STATIONS_RM_ZONE)      or
          (ID = tw_STATIONS_RM_PREFIX)    then
     begin
     // FIVE INSTANCES of one form -- the widest of the converted windows.
     CreateTR4WRemMultsWindow(ID);
     lclForm := RemMultsForm(ID);
     end
  else if ID = tw_NETWINDOW_INDEX then
     begin
     CreateTR4WNetworkWindow;
     lclForm := TR4WNetworkForm;
     end
  else if (ID = tw_RADIOINTERFACEWINDOW1_INDEX) or
          (ID = tw_RADIOINTERFACEWINDOW2_INDEX) then
     begin
     // TWO INSTANCES of one form -- an SO2R station has both open.
     CreateTR4WRadioPanelWindow(ID);
     lclForm := RadioPanelForm(ID);
     end
  (* THE MP3 RECORDER WINDOW IS GONE (2026-09-07). Recording moves to
    QSOCapture, which slices QSOs from TR4W's own N1MM-format contactinfo UDP
    broadcasts -- verified working on NY4I's station before this was removed.

    What went with it: the waveIn capture engine, the lame_enc.dll binding, the
    per-QSO and hourly recording hooks, and the Edit QSO play button. The tw_
    slot itself is kept as tw_Unused17 because menu ids are derived from the
    ordinal. *)
  else if ID = tw_INTERCOMWINDOW_INDEX then
     begin
     CreateTR4WIntercomWindow;
     lclForm := TR4WIntercomForm;
     end
  else if ID = tw_HAMSCOREWINDOW_INDEX then
     begin
     CreateTR4WHamScoreWindow;
     lclForm := TR4WHamScoreForm;
     end
  else if ID = tw_EXTLOGGERSWINDOW_INDEX then
     begin
     CreateTR4WExternalLoggersWindow;
     lclForm := TR4WExternalLoggersForm;
     end
  else if ID = tw_ROTATORWINDOW_INDEX then
     begin
     CreateTR4WRotatorWindow;
     lclForm := TR4WRotatorForm;
     end
  else if ID = tw_DIGITALWINDOW_INDEX then
     begin
     CreateTR4WDigitalWindow;
     lclForm := TR4WDigitalForm;
     (* The enable-Digital-mode question is for an operator's open, not a
       layout restore at start-up (which passes aTakeFocusBack = False). *)
     TR4WDigitalForm.AskToEnable := aTakeFocusBack;
     end
  else if ID = tw_YCCCBOXWINDOW_INDEX then
     begin
     CreateTR4WYCCCBoxWindow;
     lclForm := TR4WYCCCBoxForm;
     end
  else if ID = tw_STATISTICSWINDOW_INDEX then
     begin
     CreateTR4WStatisticsWindow;
     lclForm := TR4WStatisticsForm;
     end
  else if ID = tw_POSTSCORESWINDOW_INDEX then
     begin
     CreateTR4WPostScoresWindow;
     lclForm := TR4WPostScoresForm;
     end
  else if ID = tw_MASTERWINDOW_INDEX then
     begin
     CreateTR4WMasterWindow;
     lclForm := TR4WMasterForm;
     end
  else if (ID = tw_DUPESHEETWINDOW1_INDEX) or
          (ID = tw_DUPESHEETWINDOW2_INDEX) then
     begin
     // TWO INSTANCES, which is why this one takes the index: the dupe sheet is
     // per radio and both can be open at once.
     CreateTR4WDupeSheetWindow(ID);
     lclForm := DupeSheetForm(ID);
     end
  else
     begin
     (* THE WIN32 FALLBACK IS GONE (2026-09-01), and it could not have run.

        It was

          h := CreateDialogIndirectParam(hInstance,
                 PDlgTemplate(@MAINTR4WDLGTEMPLATE)^, tr4whandle,
                 tr4w_WindowsArray[ID].WndProcAdr, integer(ID));

        -- the original path every tool window took. Twenty arms above now cover
        every openable id in the tw_ enum, and as of today NOT ONE entry in
        tr4w_WindowsArray has a WndProcAdr. So the only way here was an id with
        no arm, and it would have handed CreateDialogIndirectParam a NIL window
        procedure: the dialog fails, h is 0, and the operator gets nothing with
        no explanation.

        REPORTED RATHER THAN SILENT, because that is the case this branch now
        exists for. A new tw_ window added without an arm gets a log line naming
        the id instead of a window that does not appear. *)
     if logger <> nil then
        begin
        logger.Error('[Windows] OpenTR4WWindow has no arm for window id %d ' +
                     '(%s) -- every tool window must build an LCL form',
                     [Ord(ID), WindowNames[ID]]);
        end;
     end;

  (* THE HANDLE, DERIVED FROM THE FORM, ONCE.

    Each arm above used to take an HWND back from its creator AND set lclForm
    to the same object -- the window named twice, once as a thing and once as a
    number. Fourteen functions returned a handle so that this one routine could
    put it in WndHandle, which is why fourteen units declared HWND at all.

    Nil form means no window, which is exactly what the error arm above leaves,
    so the old `h := 0` there is this line instead. *)

  // The window's caption is its MENU ITEM's text with the accelerator cut off,
  // so this reads back what CreateTR4WMenu wrote. W on both sides: the menu is
  // built with AppendMenuW, and an ANSI round trip here would decode a Cyrillic
  // caption through whatever codepage the machine happens to be running.
  //
  (* THE WINDOW'S TITLE IS ITS MENU ROW'S TEXT, AND NOW IT IS ONLY THAT.

    Was GetMenuStringW into a local WideChar buffer, then a scan for the tab.
    MenuCaption returns the row's Caption.

    THERE IS NOTHING LEFT TO CUT OFF (2026-09-26). A menu caption carried its
    keystroke after a tab, then in parentheses, and now not at all: every row
    whose key the menu may own draws it from ShortCut, and the four it may not
    own -- Tab, Esc, the backtick and Enter -- advertise nothing, by NY4I's
    decision. So uMenu.CaptionWithoutInlineKey is deleted rather than kept as a
    guard against a shape uMenu cannot produce, and this reads the caption
    straight through.

    THE LOCAL BUFFER IS GONE WITH THE OLD CALL, and so is the trap it existed
    for: a failed GetMenuStringW left whatever the previous caller had put in
    the shared buffer, which is how three windows once came up titled with
    stale bytes rather than titled empty. MenuCaption answers '' for a row that
    is not there. *)
  menuTitle := MenuCaption(10199 + Ord(ID));

  // THROUGH THE FORM WHEN IT IS ONE, and this is not tidiness -- SetWindowTextW
  // writes the native title BEHIND the LCL's back, leaving Caption holding
  // whatever it held before.
  //
  // That is a stale-property bug with a delay fuse.  A window that sets its own
  // caption later -- the dupe sheet writes "Radio 1 Dupesheet - 10m-CW", the
  // stations window writes "Stations in CW mode" -- assigns the SAME STRING it
  // assigned last time it was open.  TControl.SetCaption compares and does
  // nothing, so the native title keeps the menu text this line just wrote, and
  // the operator sees "Radio 1" on every reopen while the first open looked
  // right (NY4I, 2026-08-24: "it just states Radio 1").
  //
  // Setting the property keeps the two in step and costs one Win32 call less.
  //
  // NO else ARM ANY MORE, and the reason is a proof rather than a measurement:
  // the ONLY path that leaves lclForm nil is the final else above, whose first
  // statement is `h := 0`. So lclForm = nil implies h = 0, and the
  // SetWindowTextW(h, menuText) that stood here could only ever have been
  // handed a null handle -- doing nothing, silently, on top of an Error that
  // arm already logs.
  (* WITHOUT ITS '&' (2026-11-03). A menu row's caption is markup -- '&'
     marks an underlined letter, '&&' is a literal ampersand -- and a title bar
     paints every character it is given, so 'E&xit' would be titled with its
     ampersand. DisplayedText is the LCL's own reading of that markup. *)
  if lclForm <> nil then
     begin
     lclForm.Caption := DisplayedText(TCaption(menuTitle));
     end;
  {
  Windows.GetMenuStringA(tr4w_main_menu, 10199 + Ord(ID), wsprintfBuffer, SizeOf(wsprintfBuffer), MF_BYCOMMAND);
  for TempFlag := 0 to 100 do if wsprintfBuffer[TempFlag] = #9 then wsprintfBuffer[TempFlag] := #0;
  Windows.SetWindowTextA(h, wsprintfBuffer);
  }
  (* NO CAPTION IS BorderStyle, AND THE OLD LINE COULD NOT HAVE WORKED.

     It was

       Windows.SetWindowLong(h, GWL_STYLE, GetWindowLong(h, GWL_STYLE) - WS_POPUP);

     -- SUBTRACTION from a style word, not `and not`.  WS_POPUP is $80000000 and
     an LCL top-level form is created WS_OVERLAPPED, so the bit being taken away
     was NOT SET: the DWORD wraps and the remaining style bits are whatever the
     borrow leaves.  It also removes the wrong thing even when it works -- the
     caption is WS_CAPTION, which the commented-out line above it named.

     A second block further down then shrank the outer height by SM_CYSMCAPTION
     to make room for the caption's disappearance.  With bsNone the LCL removes
     the frame itself and reports the new size, so there is nothing to
     compensate and that block is gone with this one.

     BEFORE the saved BoundsRect is applied, and the handle re-read: changing
     BorderStyle recreates the window, and `h` would otherwise name a destroyed
     one.

     A WINDOW WITH NO FRAME HAS NOTHING TO GRAB, so it is moved by holding Alt
     and dragging anywhere inside it: uAltDragMove hooks the form and its
     controls. The main window never takes this path. The position the drag
     leaves is saved by the layout autosave like any other move. NO CAPTION
     defaults to False, and neither it nor the Alt+drag has been bench-tested
     -- see docs/BENCH_QUEUE.md. *)

  if Settings.MainWindow.NoCaption and (lclForm <> nil) then
     begin
     lclForm.BorderStyle := bsNone;
     if ID <> tw_MAINWINDOW_INDEX then
        begin
        EnableAltDragMove(lclForm);
        end;
     end;

  tr4w_WindowsArray[ID].WndForm := lclForm;

  Radio := nil;
  if ID = tw_RADIOINTERFACEWINDOW1_INDEX then
     begin
     Radio := @Radio1;
     end;
  if ID = tw_RADIOINTERFACEWINDOW2_INDEX then
     begin
     Radio := @Radio2;
     end;

  if Radio <> nil then
     begin
     (* THE SLOT, NOT A HANDLE. Which panel this rig draws on is exactly what
       the ID above just told us. *)
     if ID = tw_RADIOINTERFACEWINDOW2_INDEX then
        begin
        Radio.tRadioPanelSlot := 2;
        end
     else
        begin
        Radio.tRadioPanelSlot := 1;
        end;

     // NO CONTROL HANDLES ARE TAKEN HERE ANY MORE.  They were GetDlgItem(h,
     // 121..123) and GetDlgItem(h, 105..106), handed to uRadioPolling so it
     // could post against them.  The panel is an LCL form now and its labels
     // are TGraphicControls, which HAVE NO WINDOW HANDLE -- so every update
     // travels as (panel, control id) instead, the way the text always did.

     // The mode labels (Issue #566) are 105 and 106, and they are built by
     // uRadio12 alongside every other control on this panel. They used to be
     // created HERE instead -- thirty lines of GetWindowRect / ScreenToClient
     // arithmetic against controls another unit had just placed, inside the
     // generic opener that has no other business knowing what a radio is.
     // AND THE FIVE ALIASES ARE GONE. RIT/XIT/Split were written here and read
     // NOWHERE; the two mode handles were read only as `<> 0`, which is what
     // tRadioPanelSlot answers. All five held the same value as the line above.

     // CAPTION: the localized label plus the rig, e.g. "Radio 1 K4" (NY4I,
     // 2026-08-20). The generic caption a few lines up is the MENU text, which
     // says only "Radio 1" and cannot tell an operator which of two rigs a
     // panel belongs to -- the thing a panel is for on an SO2R station.
     //
     // TC_RADIO1/TC_RADIO2, not a literal, so this follows the language the
     // rest of the UI is in.
     //
     // THE GUARD IS NOT DEFENSIVE PADDING. RadioName is INITIALISED to
     // TC_RADIO1/TC_RADIO2 in logradio.pas:3423 and is only replaced when a
     // radio definition from the library is applied, so appending it
     // unconditionally reads "Radio 1 Radio 1" on a station with no radio
     // configured -- which is exactly the state this panel is most often opened
     // in while setting one up.
     // ONE ROUTINE, called here and again whenever the slot's radio changes.
     // It used to be written out inline with a note saying the caption was set
     // at OPEN only and went stale if the radio changed underneath it. Profiles
     // made that visible: activating one repoints BOTH slots at once, so a
     // panel could sit there naming a radio that had just been moved to the
     // other slot or removed altogether (NY4I, 2026-08-31).
     RefreshRadioWindowCaption(ID);

     DisplayCurrentStatus(Radio);
     end;

  TempFlag := SWP_SHOWWINDOW;
  // if ID in [tw_RADIOINTERFACEWINDOW1_INDEX, tw_RADIOINTERFACEWINDOW2_INDEX, tw_MP3RECORDER, tw_GETSCORESWINDOW_INDEX]
  // then TempFlag := NORESIZEEDWINDOW;

  // THROUGH THE FORM WHEN IT IS ONE.  SetWindowPos moves the WINDOW; it does
  // not tell the LCL, whose own Left/Top/Width/Height still hold the DESIGNED
  // values from the .lfm.  Showing the form then pushes those cached bounds
  // back down to the handle and the window snaps to (0,0) at its designed size,
  // silently undoing the restore.
  //
  // That is why NY4I's band map would not come back where he left it
  // (2026-08-25): the layout was saved correctly and loaded correctly -- the
  // exit trace shows savedWndRect=(68,408,544,747), his moved position -- and
  // then the window was drawn at (0,0,476,339) anyway.  The NEXT exit saved
  // THAT, so one restart was enough to lose the real position for good.  Both
  // converted windows showed it; every unconverted one reports hWnd=0 and keeps
  // its saved rect, which is why only these two were affected.
  //
  // Same shape as the caption fix a few lines below: write the PROPERTY and let
  // the LCL do the Win32 call, or the two disagree and the widget set wins.
  (* THE WIN32 POSITIONING FALLBACK IS GONE, AND THIS ONE WAS SETTLED BY
    READING RATHER THAN BY WAITING FOR A LOG LINE.

    It asked "is this branch still reachable?" and was instrumented on
    2026-09-05 so evidence could answer. The answer is in the code: the only
    path that leaves lclForm nil is the final else above, and its FIRST
    STATEMENT is `h := 0`. tr4w_WindowsArray[ID].WndHandle is assigned from h.
    So the SetWindowPos that stood here was always given a null handle -- it
    could not position anything, which is the same silent nothing that lost the
    band map's saved position and the reason the branch was kept.

    The Error that arm logs names the window id and says every tool window must
    build an LCL form. That is the report; this was never more than a Win32
    call that failed quietly underneath it. *)
  if lclForm <> nil then
     begin
     (* A SAVED SIZE NO ONE CHOSE IS NOT RESTORED (issue 492): a build of
       that fix saved the Function keys window 1 px high, and every start
       after it reopened that way. The position is kept; the size stays the
       form's own. *)
     (* A RELOCATED WINDOW REOPENS WHERE TR4W PUT IT (2026-12-19). While it is
       untouched its saved rect is the operator's ORIGINAL, off-screen one,
       which the file keeps for the day that monitor returns; reopening there
       in the same session put it back off screen. *)
     if RelocState[ID].Relocated then
        begin
        openRect := RelocState[ID].PlacedRect;
        end
     else
        begin
        openRect := tr4w_WindowsArray[ID].WndRect;
        end;
     if SavedWindowSizeIsPlausible(openRect.Right - openRect.Left,
                                   openRect.Bottom - openRect.Top) then
        begin
        lclForm.BoundsRect := openRect;
        end
     else
        begin
        logger.Warn('[Layout] %s: saved size %dx%d is not plausible -- opening ' +
                    'at its designed size', [WindowNames[ID],
                    openRect.Right - openRect.Left,
                    openRect.Bottom - openRect.Top]);
        lclForm.SetBounds(openRect.Left, openRect.Top,
                          lclForm.Width, lclForm.Height);
        end;
     (* AND INSIDE THE WORK AREA (issue 492). EnsureRectOnScreen judged the
       SAVED rect, rescues only one with almost nothing showing, and ran
       before the form's Constraints grew it: the Rotator's 220x200 default
       at top 400 became 376 tall and opened with its bottom at 815 on an
       800-pixel screen. A window wholly on the monitors is not moved. *)
     if ID <> tw_MAINWINDOW_INDEX then
        begin
        FitFormToWorkArea(lclForm);
        end;
     end;

  // TELL THE LCL THE WINDOW IS UP -- IT CANNOT SEE A RAW SWP_SHOWWINDOW.
  //
  // This is the same defect ShowTR4WMainForm exists to fix, and it bit the band
  // map the same way: everything above shows the window through SetWindowPos on
  // an HWND, so the form's Visible property stays FALSE while the window is
  // plainly on the screen.  The LCL then does not show the CHILD CONTROLS, and
  // anything that asks the form whether it is visible gets the wrong answer.
  //
  // For the band map that meant an empty grid AND no context menu: the refresh
  // timer skips a form that is not visible -- which is right, and is how a
  // minimised TR4W stops costing a repaint four times a second -- so it skipped
  // every tick, and there was no live grid under the cursor to right-click on.
  //
  // Done HERE rather than in each Create function so the next tool window to
  // convert inherits it.  Positioning happens above, so this shows the form
  // where it belongs rather than at its designed position first.
  if lclForm <> nil then
     begin
     if aTakeFocusBack then
        begin
        AskForNoFocusWhenShown(lclForm);
        end;
     lclForm.Visible := True;
     (* After the show, so the stamp is the bounds the window really has. *)
     NoteRelocatedPlacement(ID, lclForm);
     end;

  (* THE KEYBOARD GOES BACK TO THE MAIN WINDOW -- unless the caller is opening
    several windows and will do that once at the end (RestoreToolWindows).
    Handing it back per window cost a second activation for every restored
    window (issue 219). Showing the form above still activates it: the LCL has
    no show-without-activating for a form (TWin32WSCustomForm.ShowHide is
    ShowWindow with SW_SHOWNORMAL), so that half is the widget set's. *)
  if aTakeFocusBack then
     begin
     FrmSetFocus;
     end;
end;

procedure CheckNumber;
begin
  if StringIsAllNumbers(CallWindowString) then
    if CallsignsList.FindNumber(CallWindowString) then
       begin
       PutCallToCallWindow(CallWindowString);
       end;

end;

procedure RequestCloseTR4WWindow(ID: WindowsType);
var
  // TCustomForm, matching LclFormFor -- Close is declared there, and a
  // TForm variable would not accept every form this can be handed.
  form: TCustomForm;
begin
  if not tWindowsExist(ID) then
     begin
     Exit;
     end;

  form := LclFormFor(ID);
  if (form <> nil) and form.Visible then
     begin
     // The framework's own way out. OnClose -> caHide -> CloseTR4WWindow.
     form.Close;
     Exit;
     end;

  CloseTR4WWindow(ID);
end;

procedure CloseTR4WWindow(ID: WindowsType);
begin
  if not tWindowsExist(ID) then
     begin
     Exit;
     end;
  FindAndSaveRectOfAllWindows;
  (* WHICH RADIO'S PANEL IS THIS? The ID says so.

    This compared the closing window's HANDLE against each radio's stored
    handle to work out which radio to clear -- while the window id it was
    handed answers directly. *)
  if ID = tw_RADIOINTERFACEWINDOW1_INDEX then
     begin
     Radio1.tRadioPanelSlot := 0;
     end;
  if ID = tw_RADIOINTERFACEWINDOW2_INDEX then
     begin
     Radio2.tRadioPanelSlot := 0;
     end;
  // Drop anything uPanelUpdate remembers about this panel BEFORE the window
  // goes. Windows reuses handles, and a stale 'last posted' entry would then
  // suppress the first update to a completely different window -- a panel
  // that reopens blank and stays blank, with nothing to point at.
  if tr4w_WindowsArray[ID].WndForm <> nil then
     begin
     (* ForgetPanel BY SLOT. It keyed its "last posted" cache by window handle,
       which mattered because Windows REUSES handles -- a stale entry could
       suppress the first update to a different window. A slot is stable and
       cannot be recycled, so the hazard the cache-clearing guarded against is
       gone; clearing it on close is still right, because the panel's contents
       do not survive being closed. *)
     if ID = tw_RADIOINTERFACEWINDOW1_INDEX then
        begin
        ForgetPanel(1);
        end
     else if ID = tw_RADIOINTERFACEWINDOW2_INDEX then
        begin
        ForgetPanel(2);
        end;

     (* HIDE, NOT DestroyWindow. The form object is kept and reused -- every
       creator does `if <form> = nil then Create` -- so destroying the native
       window behind the LCL's back only forced it to build another one on the
       next open. Hide is what the framework's own path does two routines up
       (form.Close -> caHide -> here). *)
     tr4w_WindowsArray[ID].WndForm.Hide;
     ForgetHiddenWindow(tr4w_WindowsArray[ID].WndForm);
     end;
  tr4w_WindowsArray[ID].WndForm := nil;
  tr4w_WindowsArray[ID].WndVisible := False;
  SetMenuChecked(10199 + Ord(ID), False);
  FrmSetFocus;
end;

var
  (* The key and time of the last empty-keypad-memory notice: a held keypad
    key auto-repeats its key-down (uFunctionKeys.KeypadNoticeIsNewPress).
    Main thread only. *)
  GLastKeypadNoticeKey: AnsiChar = #0;
  GLastKeypadNoticeMs: QWord = 0;

procedure ProcessFuntionKeys(Key: integer; aKeypadDigit: integer = -1);
var
  cqBank: boolean;
  bankName: string;
  notice: string;
begin
  GetRealVirtualKey(Key);

  (* AN EMPTY KEYPAD MEMORY SAYS SO (issue #429). Asked BEFORE the send: a
    message can run commands that change the op mode, and the bank is the one
    the send below reads -- the exchange memories in S&P, otherwise the CQ
    memories only in CQ mode (SendFunctionKeyMessage). The send still runs
    on an empty memory, as it always has. *)
  notice := '';
  cqBank := (OpMode2 <> SearchAndPounceOpMode) and (OpMode = CQOpMode);
  if aKeypadDigit >= 0 then
     begin
     notice := KeypadEmptyMemoryNotice(aKeypadDigit, AnsiChar(Key), ActiveMode, cqBank);
     end;

  (* THE KEY CODE IS AN AnsiChar, BY ORDINAL, all the way to the memory
    getters (112 = F1 .. 147 = AltF12). It was passed as a Char -- a WideChar
    in this tree -- and the implicit WideChar -> AnsiChar conversion at the
    getter went through the code page, which under UTF-8 turned every key
    from #128 up (Ctrl-F5 .. Ctrl-F12, every Alt-F key) into '?', so those
    keys sent nothing. *)
  if ActiveMode = Digital then
     begin
     logger.Trace('[Digital] ProcessFuntionKeys key #%d: S&P=%s, op mode %d',
                  [Key, BoolToStr(OpMode2 = SearchAndPounceOpMode, True), Ord(OpMode)]);
     end;
  if (OpMode2 = SearchAndPounceOpMode) then
     begin
     ProcessExchangeFunctionKey(AnsiChar(Key))
     end
  else
     begin
     SendFunctionKeyMessage(AnsiChar(Key), OpMode);
     end;

  if notice <> '' then
     begin
     if KeypadNoticeIsNewPress(AnsiChar(Key), GetTickCount64,
                               GLastKeypadNoticeKey, GLastKeypadNoticeMs) then
        begin
        if cqBank then
           begin
           bankName := 'CQ';
           end
        else
           begin
           bankName := 'EX';
           end;
        logger.Info('[Keypad] keypad %d sends %s (key #%d), %s %s memory is empty -- nothing sent',
                    [aKeypadDigit, FunctionKeyDisplayName(AnsiChar(Key)), Key,
                     ModeStringArray[ActiveMode], bankName]);
        QuickDisplay(notice);
        end;
     end;
end;

procedure CreateDirectoryIfNotExist;
const
  DirArray: array[0..5] of string = ('dvk', 'dvk\lettersandnumbers',
    'dvk\fullcallsigns', 'dvk\fullserialnumbers', 'settings', 'dxcluster');
var
  i: integer;
begin
  //GetLastError = Cannot create a file when that file already exist s.

  for i := 0 to length(DirArray) - 1 do
     begin
     (* ForceDirectories, not CreateDirectoryA: it is the RTL's, it takes a
       string, and it makes intermediate levels -- which CreateDirectoryA does
       not, so a nested path silently did nothing here before. *)
     (* UNDER uAppPaths.WritableFilesRoot (issue 165, 2026-11-20). These were
       RELATIVE names, so they landed in the working directory -- the program
       folder on Windows, which under C:\Program Files refuses them. On
       Windows the root is that same folder when it is writable and
       %APPDATA%\TR4W\ when it is not. Off Windows it answers '', so the
       names stay relative exactly as before. *)
     ForceDirectories(WritableFilesRoot + DirArray[i]);
     end;
  // Windows.CreateDirectoryA(GetYearString, nil);

end;

procedure CheckAndSetInitialExchangeCursorPos;
begin
  if InitialExchangeCursorPos = AtEnd then
     begin
     SetEntrySel(TR4WExchangeEdit, Length(EntryText(TR4WExchangeEdit)), 0);
     end;
  if InitialExchangeCursorPos = AtStart then
    // SetCursorPos(0,1); // n4af 4.42.7
     begin
     SetEntrySel(TR4WExchangeEdit, 0, 0); // 4.108.8
     end;

  if Settings.Contest.InitialExchangeOverwrite then
     begin
     SetEntrySel(TR4WExchangeEdit, 0, -1);
     end;
end;

procedure ClearInfoWindows;
begin
  ShowElement(mweMasterStatus, False);
  DispalayB4(SW_HIDE);
  // Windows.ShowWindow(B4StatusWindowHandle, SW_HIDE);
  CleanUpDisplay;
end;

function Get_Ctl_Code(nr: integer): Cardinal;
const
  FILE_DEVICE_UNKNOWN = $00000022;
  FILE_DEVICE_SERIAL_PORT = $0000001B;
  method_buffered = 0;
  FILE_ANY_ACCESS = $0000;
  FILE_DEVICE_PARALLEL_PORT = $00000016;
begin
  Result :=
    (FILE_DEVICE_PARALLEL_PORT shl 16) or
    (FILE_ANY_ACCESS shl 14) or
    (nr shl 2) or
    method_buffered;
end;

// Issue #1010: after an exchange-parsing error, drop the caret right after the
// offending token in the exchange window so the operator can fix it in place
// instead of arrowing back from end-of-line. No-op if no token was recorded or
// it isn't found in the current exchange text (uExchangeTokens.CaretAfterWord
// says where it is). Kept as its own procedure (not
// inlined into the long ParametersOkay) per the Delphi 7 codegen caution.
procedure PositionExchangeCursorAtErrorToken;
var
  p: integer;
begin
  p := CaretAfterWord(string(ExchangeWindowString), string(ExchangeErrorToken));
  if p >= 0 then
     begin
     SetEntrySel(TR4WExchangeEdit, p, 0);
     end;
end;

function ExchangePrefillIsStale(const aCallNow, aCallSent, aExchange,
                                aPrefillForSent, aPrefillForNow: string): boolean;
begin
   (* A BLANK prefill counts: a call nothing is known about leaves the field
     blank, and the corrected call's number must still appear. *)
   Result := (Trim(aCallSent) <> '')                                  and
             (not UnicodeSameText(Trim(aCallNow), Trim(aCallSent)))   and
             UnicodeSameText(Trim(aExchange), Trim(aPrefillForSent))  and
             (not UnicodeSameText(Trim(aExchange), Trim(aPrefillForNow)));
end;

function EnterSendsPartialCallOnly(const aCall: string; aSettingOn: boolean;
                                   aCallSentBefore: boolean): boolean;
begin
   Result := aSettingOn               and
             (not aCallSentBefore)    and
             (Pos('?', aCall) > 0);
end;

function EmptyExchangeEnterGoesBackToExchange(aNeedsNotice: boolean;
                                              aInCallWindow: boolean;
                                              aLeaveCursor: boolean): boolean;
begin
   Result := aNeedsNotice  and
             aInCallWindow and
             (not aLeaveCursor);
end;

function EmptyExchangeEnterNeedsNotice(aCallSentBefore: boolean;
                                       aExchangeSentBefore: boolean;
                                       const aExchange: string;
                                       aContestAcceptsBlank: boolean): boolean;
begin
  Result := aCallSentBefore and
            aExchangeSentBefore and
            (Trim(aExchange) = '') and
            (not aContestAcceptsBlank);
end;

function ParametersOkay(Call: CallString;
  ExchangeString: Str160 {CallString};
  Band: BandType;
  Mode: ModeType;
  Freq: LONGINT;
  var RData: ContestExchange;
  aPreParsed: boolean): boolean;

{ This function get called when a carriage return has been pressed when
 entering exchange data. It will look at the data in the exchange
 window and decide if enough information is there to log the contact.
 If something is missing, a False response will be generated. It the
 correct information is there, a True response will be generated and
 the appropriate fields in the ContestExchange record will be updated.

 It is the responsibility of this function to put the proper multiplier
 information into the proper fields in the RData record. The
 information in the RData.QTH is "raw" information and may need
 to be modified before putting it into the DomesticQTH, DXQTH, Prefix or
 Zone fields of RData. This has the effect of doing away with
 most of the meaning of the active multiplier flags except to know that
 the multiplier is switched on. }

var
  RST: Word;
  callRefusal: string;
  (* The exchange as typed, less an on-deck call: what a refusal with no reason
    of its own names. The words below are taken out of ExchangeString. *)
  typedExchange: string;
  //s1, s2, s3, s4: str20;
begin
  logger.debug('>>>Entering ParametersOkay');
  logger.debug('Calling ParametersOkay with call = %s, Band = %s, Mode = %s, freq = %d, ExchangeString = %s', [call, BandStringsArray[Band], ModeStringArray[Mode], freq, ExchangeString]);

  // RData.QTHString :='';
  ParametersOkay := False;

  GetRidOfPostcedingSpaces(ExchangeString);

  if not aPreParsed then
     begin
     LookForOnDeckCall(ExchangeString);
     end;
  typedExchange := string(ExchangeString);

  ExchangeErrorMessage := '';
  ExchangeErrorToken := '';   // Issue #1010

  if Settings.Log.Disabled then
     begin
     ParametersOkay := False;
     QuickDisplay(TC_SORRYNOLOG);
     DoABeep(ThreeHarmonics);
     Exit;
     end;

  LogBadQSOString := '';

  { Need this in case we exit soon }
  FillChar(RData.Callsign, SizeOf(RData.Callsign), 0);
  RData.ID := GetGUID;
  (* THE QSO'S TIME, STAMPED BEFORE IT IS SCORED. A time-of-day rule
     (Croatian, UK/EI) reads the hour the QSO was recorded in, never the
     clock (NY4I 2026-10-01, design Q21), and this function scores the QSO
     below -- so it must carry its time here, or a cleared record would
     score at hour 00. LogContact stamps it again when the QSO is written,
     as it always has; the two are the same moment to within the seconds
     between Enter and the write, which is what the old clock read gave
     live scoring too. *)
  tGetQSOSystemTime(RData.tSysTime);
  RData.Callsign := Call;
  (* A BLANK EXCHANGE IS THE CONTEST'S ANSWER -- M11 S7
    (TContestBase.AcceptsBlankExchange: BWQP, the General QSO, POTA); it was
    a test of the session's exchange shape (RSTNameAndQTH, RSTAndPOTAPark),
    and it is asked only of a blank exchange. *)
  if (not aPreParsed) and
     (ExchangeString = '') and
     (not ContestAcceptsBlankExchange(ActiveContest(Contest))) then
     begin
     logger.debug('Exiting ParametersOkay early: ExchangeString=<%s>',
       [ExchangeString]);
     Exit;
     end;
  { if length(ExchangeString) > 5 then // 4.96.3
  Settings.CallWindow.CallsignUpdateEnable := False;}
  if (not aPreParsed) and
     Settings.CallWindow.CallsignUpdateEnable then
     begin // This looks like the secxond line should be under IF but it was not.
     RData.Callsign := GetCorrectedCallFromExchangeString(ExchangeString);
     (* A WORD THE CONTEST READS AS ITS EXCHANGE IS NOT TAKEN AS THE CALL
        SILENTLY -- the entry is refused and the operator asked (NY4I,
        2026-11-04, Sweepstakes' 'A99CT': "we can ask"). The contest
        decides (TContestBase.RefusesCallFromExchangeWord; base: never). *)
     if (RData.Callsign <> '') and
        ContestRefusesCallFromExchangeWord(ActiveContest(Contest), string(RData.Callsign),
                                           @DomesticTableKnowsQTH, callRefusal) then
        begin
        ExchangeErrorMessage := callRefusal;
        QuickDisplayError(ExchangeErrorMessage);
        Exit;
        end;
     end;

  if not aPreParsed then
     begin
     RST := GetSentRSTFromExchangeString(ExchangeString);

     if RST <> 0 then
        begin
        RData.RSTSent := RST;
        end;
     end;

  if RData.Callsign = '' then
     begin
     RData.Callsign := Call
     end
  else
     begin
     end;
  (* A PRE-PARSED RECORD KEEPS ITS QTH: it is one of the fields the record
     came with, and nothing below would put it back. *)
  if not aPreParsed then
     begin
     logger.debug('[ParametersOkay] Setting RData.QTHString to zero');
     FillChar(RData.QTHString, SizeOf(RData.QTHString), 0);
     RData.RcvdParks := '';
     end;

  if ParameterOkayMode = QSLAndLog then
     begin
     RData.Band := Band;
     RData.Mode := Mode;
     StateSubmode(RData, ActiveRadioPtr^.CurrentStatus.ExtendedMode);
     RData.NumberSent := NextSerialToSend;  // Issue #954: highest sent serial + 1, not a QSO count
     RData.Frequency := Freq;

     if ActiveMode in [Phone, FM] then
        begin
        DefaultRST := 59
        end
     else
        begin
        DefaultRST := 599;
        end;

     if RData.RSTSent = 0 then
       if ActiveMode = Phone then
          begin
          RData.RSTSent := (Settings.Log.RsSent)
          end
       else
          begin
          RData.RSTSent := (Settings.Log.RstSent);
          end;

     (* THE CALL'S COUNTRY IS LOOKED UP BEFORE THE EXCHANGE IS READ, as the
        path below does: a parser asks it whether 'KS' is a state of this
        station, and without it a lone state was kept as the name. *)
     ctyLocateCallStripRover(RData.Callsign, RData.QTH);

     (* The DX QTH, then the prefix, from one contest lookup -- M11 S4. *)
     SetDXQTHAndPrefix(RData);

     GetRidOfPrecedingSpaces(ExchangeString);
     GetRidOfPostcedingSpaces(ExchangeString);

     ParametersOkay := True;
     LogBadQSOString := ExchangeString;
     if aPreParsed then
        begin
        CalculateQSOPoints(RData);
        Exit;
        end;
     logger.debug('Calling ProcessExchange from ParametersOkay QSLAndLog');
     ProcessExchange(ExchangeString, RData); {wli}
     (* THE TYPED TEXT IS KEPT, ACCEPTED OR REFUSED -- issue 274 item 7,
        NY4I's option (b), 2026-11-19: "we never want to write suspect data
        to the qso table". This mode logs whatever the parse left, and a
        refusing parser writes nothing (an invalid zone stays out of the
        QSO), so the raw entry is what survives for a later correction --
        stored as the row's exchange_received, which Edit QSO shows and reads
        again when it is corrected (issue 580). Until
        then this branch never wrote ExchString at all; the Standard path
        below writes it only after an accepted parse. *)
     RData.ExchString := ExchangeString;
     CalculateQSOPoints(RData);
     Exit;
     end;

  if not IsAGoodCall(RData.Callsign) then
     begin
     QuickDisplay(SysUtils.Format(AnsiString(LclText(TC_HASIMPROPERSYNTAX)), [RData.Callsign]));
     DoABeep(Warning);
     Exit;
     end;

  (* ENFORCE VALID CALLSIGN (issue 180, NY4I): off by default. When on, the
    call's BASE -- the longest part around any '/' -- must be a DXCC entity
    in CTY.DAT, or the QSO is refused here: the message on the status line,
    NO beep (nobody hears one in headphones), and the entry stays as typed
    because ParametersOkay returns False. Not asked in QSLAndLog mode above,
    which logs whatever it is given, the same as the syntax check. *)
  if EnforcedCallIsRefused(Settings.CallWindow.EnforceValidCallsign,
                           string(RData.Callsign),
                           CountryFileIsLoaded,
                           CallIsACountryFileEntity) then
     begin
     logger.Info('[ParametersOkay] %s refused: ENFORCE VALID CALLSIGN, base call %s is not in the country file',
                 [string(RData.Callsign), LongestCallPart(string(RData.Callsign))]);
     QuickDisplay(UnicodeFormat(SCallNotAKnownEntity, [string(RData.Callsign)]));
     Exit;
     end;

  RData.Band := Band;
  RData.Mode := Mode;
  StateSubmode(RData, ActiveRadioPtr^.CurrentStatus.ExtendedMode);
  // ny4i Don't do this please - Issue 466 -=> Rdata.ExtMode := ActiveRadioptr^.CurrentStatus.ExtendedMode ; // 4.93.3
  RData.NumberSent := NextSerialToSend;  // Issue #954: highest sent serial + 1, not a QSO count
  RData.Frequency := Freq;

  if RData.RSTSent = 0 then
     begin
     FillChar(RData.RSTSent, SizeOf(RData.RSTSent), 0);
     if ActiveMode in [Phone, FM] then
        begin
        RData.RSTSent := Settings.Log.RsSent;
        end
     else
        begin
        RData.RSTSent := Settings.Log.RstSent;
        end;
     end;

  if ActiveMode in [Phone, FM] then
     begin
     DefaultRST := 59
     end
  else
     begin
     DefaultRST := 599;
     end;

  // State-QP rover (KG1S/MON): use ctyLocateCallStripRover so the
  // country/zone lookup runs on the bare call (KG1S) instead of the
  // slashed form (which would be misinterpreted as a GB prefix
  // indicator).  RData.Callsign itself is preserved.
  ctyLocateCallStripRover(RData.Callsign, RData.QTH);

  (* THE DX QTH, THEN THE PREFIX, FROM ONE CONTEST LOOKUP -- M11 S4. The two
     steps that stood here (GetDXQTH when the session counts DX multipliers,
     SetPrefix when the contest counts prefixes) are LOGEDIT.SetDXQTHAndPrefix,
     in the same order: GetDXQTH asks the contest for the DX key now, and two
     ActiveContest calls per QSO would rebuild the station twice.

     THE PREFIX MULTIPLIER, SET BY LOGEDIT.SetPrefix AND BY NOTHING ELSE -- M8.

     A `case ActivePrefixMult of` stood after this call and was a COPY of six
     of SetPrefix's arms (Belgium, SAC, Indonesian districts, Prefix, South
     American, non-South American), line for line -- so it set the same
     prefix again when DoingPrefixMults was on, and was the only thing that
     set one when an operator's PREFIX MULTIPLIER line had chosen one of
     those six without DoingPrefixMults following. Both are kept: SetPrefix
     runs in exactly the cases where either copy ran, and every SetPrefix arm
     sets the prefix from the QTH or the call alone, so running it once is
     running it twice.

     ITS INDONESIAN ARM NAMED THE YB DX CONTEST AND DID NOTHING: for an
     Indonesian entrant it called SetPrefix, whose IndonesianDistricts arm
     sets the very value the line before had just set. It was the same in D7
     (MainUnit.pas:5225). It is deleted rather than moved -- a rule that
     changes nothing is not a rule its class could state -- and what it was
     meant to do is design Q48.

     ITS SECOND HALF IS GONE -- M11 S3, 2026-10-14. The test also read
     `PrefixMult in [the six kinds above]`, kept for the operator's PREFIX
     MULTIPLIER line. That command retired at M10 S2, and since M11 S2
     DoingPrefixMults IS `PrefixMult <> NoPrefixMults`, so the six-kind set
     was a subset of the first half and could never add a call. The key
     itself is the contest's (TContestBase.PrefixMultiplierKey), and since
     M11 S3 part 2 so is DoingPrefixMults (LOGEDIT, asking
     TContestBase.HasPrefixMultiplier): the prefix kind is deleted. *)
  SetDXQTHAndPrefix(RData);

  GetRidOfPrecedingSpaces(ExchangeString);
  GetRidOfPostcedingSpaces(ExchangeString);
  if aPreParsed then
     begin
     (* The record's fields are the exchange: nothing to parse, nothing to
        refuse. *)
     ParametersOkay := True;
     end
  else
     begin
     logger.debug('Calling ProcessExchange from ParametersOkay');
     ParametersOkay := ProcessExchange(ExchangeString, RData);

     (* THE SAFETY NET -- issue 509. A parser that refuses without a reason
        left Enter doing nothing and saying nothing. An EMPTY exchange is still
        refused in silence (issue 292): it left above, and typedExchange is
        empty when only an on-deck call was typed. *)
     if (not Result)                and
        (ExchangeErrorMessage = '') and
        (typedExchange <> '')       then
        begin
        ExchangeErrorMessage := UnicodeFormat(SExchangeNotUnderstood, [typedExchange]);
        logger.Info('[ParametersOkay] %s: the exchange (%s) was refused and the parser gave no reason',
                    [ContestIdentity(Contest).FriendlyName, typedExchange]);
        end;

     if ExchangeErrorMessage <> '' then
        begin
        QuickDisplayError(ExchangeErrorMessage);
        PositionExchangeCursorAtErrorToken;   // Issue #1010: caret after the offending token
        end;
     end;

  if Result = False then
     begin
     Exit;
     end;

  if RData.RSTReceived = 0 then
    if ActiveMode in [Phone, FM] then
       begin
       RData.RSTReceived := Settings.Log.RsSent
       end
    else
       begin
       RData.RSTReceived := Settings.Log.RstSent;
       end;

  if not aPreParsed then
     begin
     RData.ExchString := ExchangeString;
     end;
  CalculateQSOPoints(Rdata);
end;

{ THE OWNER-DRAW, as an LCL event.  Phase 3b.

  PossibleCallsProc's body, reached through OnDrawItem instead of WM_DRAWITEM.
  DRAWITEMSTRUCT's fields map exactly: ItemID is Index, rcItem is ARect, and the
  ODS_SELECTED / ODA_FOCUS bits are the TOwnerDrawState set.  The HDC comes from
  the control's Canvas.

  A CLASS because OnDrawItem is a METHOD pointer -- the same reason
  TTR4WEntryEvents exists for the entry fields' key handlers.  One instance, no
  state; it exists to give the handler an implicit Self.

  THE GDI INSIDE IS UNCHANGED ON PURPOSE.  Moving the plumbing and redrawing the
  pixels in one step would make any visual difference impossible to attribute,
  and this control repaints on every keystroke in the callsign field.  Converting
  the body to Canvas calls is Phase 7 burn-down and is counted separately. }
(* THE POSSIBLE-CALL LIST, DRAWN ON THE LCL CANVAS (2026-09-08).

  This is the LIVE owner-draw handler and it is worth saying how it is reached,
  because a search of the Pascal alone says the opposite:

      uMainForm.lfm:78   OnDrawItem = lstPossibleCallDrawItem   <- the LCL wires it
        TTR4WMainForm.lstPossibleCallDrawItem
          PossibleCallDrawProc(...)          <- the seam, guarded by Assigned
            = @PossibleCallsDrawItem         <- set in CreateMainWindow
              here

  Nothing in Pascal calls lstPossibleCallDrawItem; the only reference is a
  STRING in the .lfm, resolved by the streaming loader. So this looked exactly
  like the dead PossibleCallsProc below it, and is not.

  WHAT CHANGED: the body drew with GDI on an HDC taken from the canvas --
  CreatePen/SelectObject/Rectangle/DeleteObject, SetBkMode, SetTextColor,
  DrawTextA, DrawFocusRect -- inside a handler the LCL already calls with a
  TCanvas. Every one of those has a canvas equivalent, so there was nothing to
  translate, only something to stop doing:

    CreatePen + SelectObject + Rectangle    Canvas.Pen + Canvas.Rectangle. The
                                            LCL owns the pen's lifetime, which
                                            also removes the leak-if-you-return
                                            shape of the original.
    GradientRect(dc, r, c, c, ...)          Canvas.FillRect. Both stops were
                                            the SAME COLOUR, so this was a
                                            gradient from a colour to itself --
                                            an expensive flat fill.
    SetTextColor + DrawTextA                Canvas.Font.Color + Canvas.TextRect
                                            with a TTextStyle. DT_CENTER,
                                            DT_VCENTER, DT_SINGLELINE and
                                            DT_END_ELLIPSIS map one-for-one to
                                            Alignment, Layout, SingleLine and
                                            EndEllipsis.
    DrawTextA on @Call[1]                   a string. The A-variant took a
                                            pointer into a ShortString and a
                                            length; TextRect takes the text.

  NO EARLY EXIT ON odFocused -- see the focus rectangle at the end. The Win32
  original tested itemAction = ODA_FOCUS, a distinct ACTION meaning "draw the
  focus rectangle only, the item is already on screen". odFocused is a STATE
  FLAG, set during an ordinary repaint of the focused row, so honouring it the
  old way drew a rectangle around nothing and returned -- the focused entry
  rendered as an empty box. Faithful line, wrong axis; kept fixed. *)
(* PossibleCallsDrawItem IS DELETED (2026-09-10).

  It was ~50 lines of canvas work -- a red selection rectangle drawn with a
  pen, a brush swap for a dupe, a hand-built TTextStyle, a TextRect and a
  focus rect -- reproducing what a Win32 owner-drawn listbox did in answer to
  WM_DRAWITEM.

  ALL OF IT IS NOW EITHER FREE OR FOUR LINES. A TStringGrid draws its own
  Cells; the colours are set in uMainForm.lstPossibleCallPrepareCanvas, which
  is the hook the LCL provides for exactly this and which runs in the unit
  that owns the control. The selection is a bold font instead of a hand-drawn
  rectangle.

  NY4I, 2026-09-10: "if you touch a piece of code, validate if the code is
  doing things as a native LCL app would do it. If not, change it to such.
  The way the program did it before is immaterial." *)

//procedure PossibleCallsProc(PCDRAWITEMSTRUCT: PDrawItemStruct);
//label
//  draw;
//const
//  nWidth = 2;
//var
//  TempColor: tcolor;
//  Pen, PenOld: HPEN;
//begin
//
//  if (PCDRAWITEMSTRUCT^.itemAction = ODA_FOCUS) then
//     begin
//     DrawFocusRect(PCDRAWITEMSTRUCT^.HDC, PCDRAWITEMSTRUCT^.rcItem);
//     Exit;
//     end;
//
//  if lobyte(PCDRAWITEMSTRUCT^.itemState) = ODS_SELECTED then
//     begin
//     Pen := CreatePen(PS_SOLID, nWidth, $FF0000 {RGB(255, 0, 0)});
//     SetBkMode(PCDRAWITEMSTRUCT^.HDC, TRANSPARENT);
//     PenOld := SelectObject(PCDRAWITEMSTRUCT^.HDC, Pen);
//
//     Rectangle(PCDRAWITEMSTRUCT^.HDC,
//       PCDRAWITEMSTRUCT^.rcItem.Left + 1,
//       PCDRAWITEMSTRUCT^.rcItem.Top + 1,
//       PCDRAWITEMSTRUCT^.rcItem.Right,
//       PCDRAWITEMSTRUCT^.rcItem.Bottom);
//
//     SelectObject(PCDRAWITEMSTRUCT^.HDC, PenOld);
//     DeleteObject(Pen);
//
//     PCDRAWITEMSTRUCT^.rcItem.Top := PCDRAWITEMSTRUCT^.rcItem.Top + nWidth;
//     PCDRAWITEMSTRUCT^.rcItem.Left := PCDRAWITEMSTRUCT^.rcItem.Left + nWidth;
//     PCDRAWITEMSTRUCT^.rcItem.Right := PCDRAWITEMSTRUCT^.rcItem.Right - nWidth;
//     PCDRAWITEMSTRUCT^.rcItem.Bottom := PCDRAWITEMSTRUCT^.rcItem.Bottom - nWidth;
//     end;
//
//  if PossibleCallList.List[PCDRAWITEMSTRUCT^.ItemID].Dupe then
//     begin
//     TempColor := clred;
//     Windows.SetTextColor(PCDRAWITEMSTRUCT^.HDC, $00FFFFFF);
//     // InflateRect(PCDRAWITEMSTRUCT^.rcItem,-1,-1);
//     end
//  else
//     begin
//     TempColor := tr4wColorsArray[TWindows[mwePossibleCall].mweBackG];
//     //clbtnface;
//     Windows.SetTextColor(PCDRAWITEMSTRUCT^.HDC,
//       tr4wColorsArray[TWindows[mwePossibleCall].mweColor] { $ 00000000});
//     end;
//
//  GradientRect(PCDRAWITEMSTRUCT^.HDC, PCDRAWITEMSTRUCT^.rcItem, TempColor,
//    TempColor {tr4wColorsArray[TWindows[mwePossibleCall].mweBackG]},
//    gdHorizontal);
//
//  SetBkMode(PCDRAWITEMSTRUCT^.HDC, TRANSPARENT);
//  Windows.DrawTextA(PCDRAWITEMSTRUCT^.HDC,
//    @PossibleCallList.List[PCDRAWITEMSTRUCT^.ItemID].Call[1],
//    length(PossibleCallList.List[PCDRAWITEMSTRUCT^.ItemID].Call),
//    PCDRAWITEMSTRUCT^.rcItem, DT_END_ELLIPSIS + DT_SINGLELINE + DT_CENTER +
//    DT_VCENTER);
//end;

procedure EditableLogWindowDblClick;
var
  Size: Int64;
begin
  (* THE GRID ANSWERS IN RECORDS, AND THAT IS THE WHOLE ANSWER.

    THE ROW-TO-RECORD MAPPING THAT STOOD HERE IS GONE, and leaving it in place
    is why a double click stopped opening the editor at all (NY4I, 2026-09-04:
    "when I double-click on a contact in the log grid, the edit dialog is not
    appearing").

    The mapping existed because the Win32 list view showed the LAST
    ROW COUNT records, so a row was an offset into a five-row window
    and the record index had to be reconstructed. The grid shows the WHOLE log
    and its SelectedRecord is already a record index -- so running it through
    that mapping converted a correct answer into a wrong one, and for any row
    at or beyond ROW COUNT the mapping answered -1, the guard below
    took it as "not a record", and the routine returned in silence.

    That is the same class of defect as the two duplicated facts in the grid
    itself: a translation that was necessary under the old model, left in place
    under the new one, where it is not a no-op but an error. *)
  (* AND NO EXIT HERE IS SILENT (2026-11-18). After a full disk disabled the
    store, LogSourceOpen failed and a double click on a QSO the grid still
    showed did nothing at all (NY4I). Each refusal says why on the status
    line. *)
  IndexOfItemInLogForEdit := TR4WEditableLogSelectedRecord;
  if IndexOfItemInLogForEdit < 0 then
     begin
     QuickDisplay(SEditQSONoQSOSelected);
     Exit;
     end;

  (* STILL BOUNDS-CHECKED AGAINST THE LOG. SelectedRecord is checked against
    the count the grid was last given, which is not quite the same as what the
    log holds now -- and the editor addresses a record by index. *)
  if not LogSourceOpen then
     begin
     QuickDisplay(SEditQSOLogUnreadable);
     Exit;
     end;
  Size := LogSourceRecordCount;
  LogSourceClose;

  if IndexOfItemInLogForEdit >= Size then
     begin
     QuickDisplay(SEditQSONoSuchQSO);
     Exit;
     end;

  (* WHICH RECORD IS ABOUT TO BE EDITED. A double click that opens nothing and
    one that opens the WRONG QSO look identical from the keyboard, and the
    difference between them is one line of arithmetic -- which is exactly what
    went wrong here. *)
  if logger <> nil then
     begin
     logger.Debug('[EditableLog] double-click -> editing record %d',
                  [IndexOfItemInLogForEdit]);
     end;

  OpenEditQSOWindow;
  FrmSetFocus;
end;

procedure tWinHelp(WindowHelpID: Byte);
begin
  // WinHelp(tr4whandle, TR4W_HLP_FILENAME, HELP_CONTEXT, Cardinal(WindowHelpID));
end;

{
procedure DecrementTimeInDupesArray;
var
 i : cardinal;
 TemeLeft : byte;
begin
 for i := 0 to 1000 do
 begin
 if tDupesArray[i].tActive = False then Break;
 TemeLeft := tDupesArray[i].tMinutsLeft;
 if TemeLeft > 0 then
 begin
 Dec(TemeLeft);
 tDupesArray[i].tMinutsLeft := TemeLeft;
 end;

 end;

end;
}

procedure tClearDupeInfoCall;
begin
  FillChar(DupeInfoCall, SizeOf(DupeInfoCall), 0);
end;

procedure tCleareCallWindow(const aReason: string);
begin
  if aReason = '' then
     begin
     logger.debug('Clearing main call window');
     end
  else
     begin
     logger.debug('Clearing main call window (%s)', [aReason]);
     end;
  (* Here too: a field that is empty already does not change. *)
  EndAutoSendOfTheCall;
  SetEntryText(TR4WCallEdit, '');
  (* A DISCARD ends a refusal that is still showing (uEntryStatus). *)
  RefreshEntryStatus;

end;

procedure tCleareExchangeWindow;
begin
  // Windows.SetWindowTextA(ExchangeWindowHandle, nil);
  // SetEntryText(TR4WExchangeEdit, nil);
  (* A caller off the main thread (the DXLab PathFinder DDE handler, issue 48)
     hands the clear over, as PutCallToCallWindow does for the call field. The
     queue is FIFO, so a call put right after still lands after the clear. *)
  if not OnMainThread then
     begin
     QueueClearExchangeField;
     Exit;
     end;
  ExchangePrefilledFor := '';
  SetEntryText(TR4WExchangeEdit, '');
  (* A DISCARD ends a refusal that is still showing (uEntryStatus). *)
  RefreshEntryStatus;

end;

(* ISSUE 500: A CLICKED SPOT WHOSE COMMENT NAMES PARKS PUTS THEM IN THE
  EXCHANGE, as the POTA exchange is typed ('US-0663 US-1234', an n-fer).
  Called by uBandmap.TuneRadioToSpot after the spot's call went in.

  ONLY FOR A CONTEST THAT RECORDS THE PARKS A STATION IS IN -- it states that
  as csvParks in ContestSpecificValues (POTA). Any other contest is untouched.
  A contest with no class is no contest, as uEditQSO treats it: asked
  directly, its plain TContestBase identity would RAISE (the base states
  nothing), on every spot click.

  THE SPOT WINS OVER CALL HISTORY (NY4I, 2026-12-21): activators work several
  parks in a day, so history says where the station was and the spot says
  where it is now. The click has just cleared the exchange, and every
  call-history fill in search and pounce waits for an empty exchange, so what
  is put here stands. A comment with no park changes nothing.

  aComment is the spot's notes; aCommentMayBeCut says they filled the 32
  characters TSpotRecord keeps, so a last reference may be cut short, and
  POTAParksInComment leaves it out. *)
procedure tSetExchWindSpotParks(const aCall, aComment: string; aCommentMayBeCut: boolean);
var
  parks: TPOTAParkArray;
  text: string;
  i: integer;
begin
  if (ContestClassFor(Contest) = nil) or
     (not ContestShowsSpecificValue(ContestIdentity(Contest), csvParks)) then
     begin
     Exit;
     end;
  parks := POTAParksInComment(aComment, aCommentMayBeCut);
  if Length(parks) = 0 then
     begin
     Exit;
     end;
  text := '';
  for i := 0 to High(parks) do
     begin
     if text <> '' then
        begin
        text := text + ' ';
        end;
     text := text + parks[i];
     end;
  logger.Debug('[Spot] %s: the exchange takes the spot''s parks %s', [aCall, text]);
  SetEntryText(TR4WExchangeEdit, text);
end;

procedure tSetExchWindInitExchangeEntry;
begin
  // D12: InitialExchangeEntry + SetMainWindowText are native string now, so the
  // Str80 local, its ZeroMemory, and the @ie[1] ASCIIZ view are all gone.
  SetEntryText(TR4WExchangeEdit, InitialExchangeEntry(CallWindowString));
  ExchangePrefilledFor := CallWindowString;
  if Settings.CallWindow.LeaveCursor then
     begin
     tCallWindowSetFocus;
     end;
end;

(* THE LAST CONTACT LOGGED IS READ FROM THE LOG WHEN THE KEY IS PRESSED: a copy
  of its text, taken when it was logged, kept a park that Edit QSO had since
  corrected (issue 510). *)
function LocationToRepeat(out aLocation, aRefusal: string): boolean;
var
  qso : ContestExchange;
begin
  aLocation := '';
  aRefusal := '';
  case LogStoreReadLastLoggedQSO(qso) of
     llqRead:
        begin
        aLocation := RepeatedLocationText(qso);
        if aLocation = '' then
           begin
           aRefusal := SRepeatParksNone;
           end;
        end;
     llqDeleted:
        begin
        aRefusal := SRepeatParksDeleted;
        end;
     llqUnreadable:
        begin
        aRefusal := SEditQSOCannotRead;
        end;
     llqNone:
        begin
        aRefusal := SRepeatParksNone;
        end;
     end;
  Result := aLocation <> '';
end;

procedure HandleRepeatPOTAParks;
(* "Repeat Last Location (2nd Op)", Ctrl-T: the exchange box gets where the
  LAST CONTACT LOGGED was -- its parks and its state -- for a second operator
  at the same place, park or not; the call box is left for that operator's
  call. No report: the operator types it. Nothing to repeat only when that
  contact gave neither a park nor a state (issue 505: it used to repeat an
  older contact's parks). *)
var
  location : string;
  refusal : string;
begin
  if not LocationToRepeat(location, refusal) then
     begin
     QuickDisplay(refusal);
     Exit;
     end;

  ExchangeWindowString := location;
  SetEntryText(TR4WExchangeEdit, location);

  tCallWindowSetFocus;
  QuickDisplay(UnicodeFormat(SRepeatParksFilled, [location]));
end;

procedure UpdateWindows;
begin
  UpdateTotals2;
  VisibleLog.ShowRemainingMultipliers;
  VisibleLog.DisplayGridMap(ActiveBand, ActiveMode);
  DisplayTotalScore {(TotalScore)};
  // DisplayInsertMode;
  DisplayNextQSONumber;
  SpotsList.UpdateSpotsMultiplierStatus;
  //UpdateBandMapMultiplierStatus;
  CallsignsList.DisplayDupeSheet(@Radio1 {ActiveBand, ActiveMode});
  CallsignsList.DisplayDupeSheet(@Radio2);
  DisplayQSOsByOpMode;
end;

procedure showint(Num: integer);
begin
  logger.Error(IntToStr(Num));
  //TF.Format(wsprintfBuffer, '%i', Num);
  //ShowMessage(wsprintfBuffer);
end;

(* ONE ROUTINE, WHERE THERE WERE THREE.

  ShowMessage, ShowMessage2 and ShowMessageParent differed in exactly one thing
  -- the caption Win32 was given: 'TR4W', nil, and 'TR4W' again -- and carried
  three verbatim copies of the twelve-line headless guard between them. Measured
  2026-09-07: ShowMessage2 had NO callers at all, and ShowMessageParent had one,
  in uEditQSO, which now calls this. Its own comment already said the owner
  window it was named for had gone.

  MB_TASKMODAL was asking by hand for what an LCL dialog is by default, and
  tr4whandle was only ever the owner of the box. *)
procedure ShowMessage(Text: string);
begin
  logger.Info('Sending to MessageBox: ' + Text);

  (* NO MODAL WHEN THERE IS NO OPERATOR.

     showwarning in TF has had this guard for a while, with a comment describing
     exactly this failure -- and its siblings here never got it, so the rule
     held for warnings and not for messages. Two headless runs hung on it in one
     session: "Invalid statement in config file" during /RESCORE, and
     "RESTART.BIN is for a different contest" during a batch export. Both sat
     forever with nobody to click OK.

     The text is already in the log above, which is what a headless run has
     instead of a screen. *)
  if tSilentExport then
     begin
     Exit;
     end;

  MessageDlg('TR4W', LclText(Text), mtInformation, [mbOK], 0);
end;

procedure FilePreview;
begin
  if tSilentExport then Exit;   // batch /EXPORT: no modal preview window

  { RichEditOperation(True) STOOD HERE and is gone with the RichEdit: the
    viewer shows the file in a TMemo now and takes no reference on
    RICHED32.DLL.  The refcount itself stays -- the MMTTY window is its other
    caller -- and leaving the Load here without the matching Unload in the
    viewer's teardown would have leaked the library for the session. }
  ShowFullLog;
  { The preview opens ON TOP of the station-information window, which is still
    modal underneath it.  Was SetFocus on a global HWND. }
  FocusCabrilloSummaryWindow;
end;

procedure tCallWindowSetFocus;
begin
  // if ActiveMainWindow <> awCallWindow then
  // if not tr4w_CallWindowActive then

  begin
    // ChangeFocus('call');
    FocusEntry(TR4WCallEdit);
    // Windows.SetWindowTextA(InsertWindowHandle, inttopchar(GetTickCount64));

  end;
end;

procedure tExchangeWindowSetFocus;
begin
  { ny4i Issue 131, PRESERVED THROUGH THE CONVERSION.
    SetFocus returned an Access Denied error when using CWBC, so
    SetForegroundWindow was added as a fallback.  The original note also said
    "this can get dicey with threads ... needs thorough testing with WinKey and
    K1EA keyer because of the threading used there" -- and that testing has now
    happened: NY4I keyed CW on 2026-08-23 and the accessors' off-main-thread
    check reported NOTHING, so this runs on the main thread after all.

    The fallback is kept regardless.  It was written against real symptoms, and
    "the thread theory did not hold" is not evidence that the symptom is gone.
    aBringForward is BringToFront, the LCL's SetForegroundWindow, and it is
    opt-in so no other focus path gains the ability to steal the foreground. }
  FocusEntry(TR4WExchangeEdit, {aBringForward} True);
end;

procedure tRuntPaddleAndFootSwitchThread;
begin
  if ThreadStarted(tPaddleFootSwitchThread) then
     begin
     Exit;
     end;
  tExitFromPaddleFootSwitchThread := False;
  logger.Info('Calling tCreateThread from tRuntPaddleAndFootSwitchThread');
  tPaddleFootSwitchThread := tCreateThread(tPaddleFootSwitchThreadProc,
    tPaddleThreadID);
  logger.Info('Created PaddleAndFootSwitch thread with threadid of %d',
    [tPaddleThreadID]);
  // Issue #997: asm SetThreadPriority -> Pascal call. The old `push eax` pushed a
  // stale handle (clobbered by the preceding logger.Info), so this never applied;
  // now set it on the real handle. BEHAVIOR CHANGE: paddle/foot-switch thread now
  // actually runs LOWEST.
{$IFDEF WINDOWS}
  SetThreadPriority(tPaddleFootSwitchThread, THREAD_PRIORITY_LOWEST);
{$ELSE}
  (* FPC HAS ThreadSetPriority, AND IT IS STILL NOT A ONE-LINE SWAP.

    Two mismatches, neither of them cosmetic. The HANDLE: this is a Win32
    thread handle from tCreateThread, where ThreadSetPriority wants a
    TThreadID -- so wiring it up is part of moving the paddle thread itself.
    The SCALE: Win32 has seven named levels and FPC takes -15..15, and on
    Linux a plain thread cannot raise priority at all without privilege, so
    "lowest" is the only direction that even works unasked.

    Leaving it unset is the safe failure: the thread runs at normal priority,
    which is what it did on Windows for years before Issue #997 found the
    asm was pushing a stale handle and the call never applied at all. *)
{$ENDIF}
end;
{
procedure TryToLoadRICHED32DLL;
begin
 if RICHED32DLLHANDLE = 0 then RICHED32DLLHANDLE := Windows.LoadLibrary('RICHED32.DLL');
end;
}

procedure InitializeQSO;
begin
  tAutoSendMode := False;
  ExchangeHasBeenSent := False;
  CallAlreadySent := False;
  tCleareCallWindow('InitializeQSO');
  tCleareExchangeWindow;
  tCallWindowSetFocus;
  ClearAltD; // 4.65.2
  tClearDupeInfoCall; // 4.65.2
  if OpMode = CQOpMode then
     begin
     OpMode2 := CQOpMode;
     ShowFMessages(0);
     end;
end;

procedure CreateCallOrExchangeWin(ID: integer; const aField: TTR4WEntryField);
begin
  // PHASE 3b: an LCL TEdit, addressed by its Handle exactly as before.  The
  // message loop still routes keystrokes by comparing Msg.HWND against
  // wh[mweCall], and a TEdit's Handle IS that HWND, so nothing about the
  // routing changes here.  See src\ui\lcl\uMainForm.pas.
  // THE SHAPE, NOT AN HFONT, and passed IN so it is applied before the handle
  // exists. tWM_SETFONT(Result, MainWindowEditFont) sent WM_SETFONT to an LCL
  // TEdit, which paints from its own TFont and ignores it -- so these two
  // fields kept the FORM's default while every element got MainFont, and the
  // call window read smaller than the band, date and time beside it (NY4I,
  // 2026-08-28). Same three numbers MainWindowEditFont is built from.
  //
  // WHERE THE FIELD SITS is LayOutMainWindow's (SetEntryFieldBounds), and so
  // is the font height from then on; it is set here as well because it has to
  // be on the field before its window exists.
  CreateTR4WEntryField(ID, not Settings.MainWindow.NoBorder, aField,
                       MonospaceFontName, EntryFontHeight(ws), True);
  // THE SHAPE, NOT AN HFONT.  tWM_SETFONT(Result, MainWindowEditFont) sent a
  // WM_SETFONT to an LCL TEdit, which paints from its own TFont and ignores it,
  // so these two fields kept the FORM's default while every element got
  // MainFont -- the call window read smaller than the band, date and time
  // beside it (NY4I, 2026-08-28).  Same three numbers MainWindowEditFont is
  // created from: ws + 3, extra-bold, the fixed-pitch family MonospaceFontName
  // chooses for this machine.
  (* EM_LIMITTEXT IS MaxLength, and the idiom was already three lines from
    here. This was SendMessage(Result, EM_LIMITTEXT, 12, 0) -- reaching for the
    control by handle -- while the line immediately below this routine's second
    call site sets TR4WExchangeEdit.MaxLength. Same control, same
    property, one of them going through a window handle.

    Unchanged in effect: both fields were limited to 12 here and the exchange
    was then raised by its caller, and both still are. *)
  if aField = efCall then
     begin
     TR4WCallEdit.MaxLength := 12;
     end
  else
     begin
     TR4WExchangeEdit.MaxLength := 12;
     end;
end;

procedure TimeApplet(i: Cardinal);
begin
  RunWindowsUtility(SysUtils.Format(
    'rundll32.exe shell32.dll,Control_RunDLL timedate.cpl,,%u', [i]));
end;

function RescoreLog: boolean;
begin
  Result := tUpdateLog(actRescore);
  LoadinLog;
end;

procedure LoadinLog;
label
  1, 2, start;
var
  (* Int64 AND SIGNED, because it holds LogSourceRecordCount, which answers -1
    for "cannot be read". As a Cardinal the guard below was always false and the
    build's always-false ratchet said so. It was a Cardinal when it held
    GetFileSize, which cannot be negative. *)
  Size: Int64;
  CurrentRecord, FirstRecord: integer;
  TempMode: ModeType;
  (* The row's own station, read with it (log schema 3). *)
  LoadedMyFacts: TQsoMyFacts;

begin

  start:
{$IF tDebugMode}
  T1 := GetTickCount64;
  // m :=0;
{$IFEND}
  (* THE LOG IS THE DATABASE -- step B5.

    WHAT STOOD HERE, AND WHY NONE OF IT SURVIVES. A CreateFileA with
    OPEN_ALWAYS, so opening a contest created the .TRW as a side effect; a read
    of the four-byte version string with a conversion prompt when it did not
    match; and a check that the file length was a whole number of
    SizeOf(ContestExchange) records. Every one of those is a question about a
    FLAT FILE OF FIXED-WIDTH RECORDS, and the answers are now the database's own:
    TLogDatabase verifies application_id and user_version when it opens, and a
    row cannot be half a record.

    THE CONVERSION PROMPT GOES WITH THEM. A .TRW written by an older TR4W is not
    opened and upgraded in place any more -- it is MIGRATED, once, the first
    time this build opens that contest, by the importer in uLogStore. An
    operator sees their QSOs either way; the difference is that the old path
    rewrote their log file and the new one leaves it untouched.

    LogSourceOpen is what creates or migrates: see uLogStore.EnsureOpen. *)
  if not LogSourceOpen then
     begin
     Exit;
     end;

  (* RESET THE VIEW BEFORE REFILLING IT.

     These three sat between the CreateFileA and the header check, and went with
     that block when it was replaced -- which is a reload appending to the list
     instead of rebuilding it, and two counters starting from wherever the last
     load left them. Nothing failed: the harness opens a fresh contest, so the
     list is empty either way and the bug only shows on a SECOND load.

     Lint-Win32Dialogs caught it, by counting wh[] uses and noticing one had
     gone -- a ratchet meant for tracking the LCL conversion, catching a
     deletion nobody meant to make. *)
  CurrentRecord := 0;
  tLogIndex := 0;
  TR4WEditableLogSetCount(0);

  Size := LogSourceRecordCount;
  if Size < 0 then
     begin
     LogSourceClose;
     Exit;
     end;
  LogSourceRewind;

  (* WHICH RECORD THE EDITABLE LOG STARTS AT IS NO LONGER A QUESTION.

    It was, while the list held the LAST ROW COUNT records and the
    loader had to skip the rest. The grid is virtual and shows the WHOLE log,
    so the loader inserts nothing and skips nothing, and the guard that used
    this is gone with it.

    uEditableLogView, which owned that expression, is deleted with it. *)
  Sheet.DisposeOfMemoryAndZeroTotals;
  // LoadingInLogFile := True;
  1:
  (* AND EACH ROW'S OWN STATION, for the view a whole-log rule reads (log
    schema 3, stage 3). *)
  if LogSourceNext(TempRXData, LoadedMyFacts) then
     begin

     (* WHAT THE SERVER STILL HAS TO HEAR ABOUT -- the rows ResendOfflineWork
       will send. A row with no network identity (an import) is never owed, so
       it is not counted: the figure would otherwise never fall to zero. *)
     if ResendNeedsOf(TempRXData).NeedsQso then
        begin
        inc(tUSQ);
        end;
     if ResendNeedsOf(TempRXData).NeedsEdit then
        begin
        inc(tUSQE);
        end;

     inc(tRestartInfo.riTotalRecordsInLog);
     // if tRestartInfo.riTotalRecordsInLog = 3057 then
     // tRestartInfo.riTotalRecordsInLog := 3057;
     // if tTotalRecordsInLog mod 1000 = 0 then DispalyLoadedQSOs(tTotalRecordsInLog);
     (* A QTC RECORD COUNTS UNLESS DELETED -- uQTCSeries.QTCRecordCounts, the
       one predicate the exports and a peer's row ask too. The SERIES NUMBER
       is the highest ever logged, deleted rows included: a number announced
       on the air is never used again (it was the last row's, deleted or not). *)
     if QTCRecordCounts(TempRXData) then
        begin
        IncrementQTCCount(TempRXData.Callsign);
        end;
     NumberQTCBooksSent := QTCSeriesHighWater(NumberQTCBooksSent, TempRXData);
     CountOperatorOf(TempRXData);

     if TempRXData.ceRecordKind = rkQSO then
       if (not TempRXData.ceQSO_Deleted) and (TempRXData.Band <> NoBand) and
         (TempRXData.Mode <> NoMode) then
          begin
          // Issue #954: feed the serial high-water mark.  This counts every
          // non-deleted QSO that consumed a number -- INCLUDING X-QSO -- which is
          // exactly why it lives OUTSIDE the #750 guard below: marking a QSO X-QSO
          // (or deleting a mid-log QSO) must not roll the sent serial backward.
          // Range/sentinel filtering is handled inside UpdateMaxSerialSent.
          if not TempRXData.ceQSO_Deleted then
             begin
             UpdateMaxSerialSent(TempRXData.Band, TempRXData.NumberSent);
             end;
          // Issue #750: X-QSO records are kept in the log (and the
          // editable log view -- they paint grayed) but contribute
          // nothing to QSOTotals, multipliers, points, or the dupe
          // sheet.  tUpdateLog(actRescore) has the same guard for the
          // same reason; this load-time path (LoadinLog) also needs
          // it so totals are correct after a fresh log open / load.
          (* THE ONE STATEMENT OF WHICH RECORDS COUNT (M6) -- the view a bonus
             rule reads at the final score holds exactly these. Inside the
             outer test it adds only the X-QSO exclusion, as the line it
             replaced did. *)
          (* AS STORED (log schema 10) -- an off-band or off-mode QSO, or one
             the host-area rule refuses, is an X-QSO by the rule STAMPED when
             it was logged or last rescored, and counts nowhere. The loader
             reads; it works no rule out. *)
          if StoredQSOCountsTowardTotals(TempRXData) then
             begin
             TempMode := TempRXData.Mode;
             if TempMode = FM then
                begin
                TempMode := Phone;
                end;
             inc(QSOTotals[TempRXData.Band, TempMode]);
             inc(QSOTotals[TempRXData.Band, Both]);
             inc(QSOTotals[AllBands, TempMode]);

             (* TotalQSOPoints, and the digital share (issue 129) -- the
                one statement, LOGDUPE.AddToTotalQSOPoints. *)
             AddToTotalQSOPoints(TempRXData);

             (* MISSOURI'S BONUS-STATION CHECK STOOD HERE. Its stations are the
                Missouri class's declared data now, counted over the whole log
                at the final score (M6), so the loader decides nothing about
                them. *)
             Sheet.AddQSOToSheets(@TempRXData, True);
             (* AND TO THE VIEW THE FINAL SCORE'S BONUSES READ (M6) -- kept
                beside the totals; see uScoreTotals. *)
             AddLoggedQSO(TempRXData, LoadedMyFacts);
             AddQSOToDupeSheets(TempRXData, TempRXData.ceClearDupeSheet);

             if TempRXData.Band in [Band160..Band10] then // 4.115.3
                begin
                inc(ContinentQSOCount[TempRXData.Band, TempRXData.QTH.Continent]);
                inc(ContinentQSOCount[AllBands, TempRXData.QTH.Continent]);
                inc(TimeSpentByBand[TempRXData.Band]);
                // PreviousBand := TempRXData.Band;
                end;
             // Issue #750 follow-up: this increment was previously OUTSIDE
             // the X-QSO guard, so the score grid's "All" column counted
             // X-QSO records even though every per-band/per-mode counter
             // skipped them. Moved inside so the totals are consistent.
             inc(QSOTotals[AllBands, Both]);
             end;

          (* THE INITIAL-EXCHANGE HISTORY IS WHAT THE STATION SENT, NOT CREDIT
             (Q98 S1, design 8.2v): an AUTOMATIC X-QSO -- off the contest's
             bands or modes -- still tells what the station sends, so it
             feeds the history as it did before S1. Only the OPERATOR'S flag
             keeps a QSO out, as it has since #750: hence the contest-blind
             test (nil), not the record's contest. LogContact matches it.

             EVERY LOAD FEEDS IT, not only the first (issue 267, 2026-11-15).
             A latch (IntitialExLoaded, D7's) let only start-up's load add a
             QSO's text, so after an Edit QSO, an ADIF import, a network edit
             or any other RescoreLog the window offered the OLD text until a
             restart, and an imported QSO's never. AddIniitialExchange
             OVERWRITES, so walking the log again leaves each call holding its
             latest logged QSO's text -- what start-up and live logging give.
             Not undone by a reload: a call whose only QSO was deleted or
             X-flagged keeps that QSO's text (the store cannot tell it from
             INITIAL.EX's, which a reload does not re-read). *)
          if QSOCountsTowardTotals(nil, TempRXData) then
             begin
             CallsignsList.AddIniitialExchange(TempRXData.Callsign,
               GetInitialExchangeStringFromContestExchange(TempRXData));
             end;
          end;
     // else
     // asm nop end;

     inc(CurrentRecord);
     {                                              c
    if CurrentRecord = 1976 then
    asm
    nop
    end;
    }
     goto 1;
     end;
  2:
  // LoadingInLogFile := False;
  LogSourceClose;

  (* THE LIST IS TOLD HOW MANY RECORDS THERE ARE, ONCE, AFTER THE WALK.

    It is a virtual list: nothing is inserted during the loop, so this call is
    what makes the log appear at all.

    IT WAS BRIEFLY INSIDE THE `Size < 0` ERROR BRANCH ABOVE, where it ran only
    when the log could NOT be read -- so the grid was blank, and two attempts
    at fixing the CONTROL found nothing wrong with it because nothing was.
    Instrumentation settled it in one run: "created ... columns=14 count=0" and
    then no count line at all.

    Size, not riTotalRecordsInLog: that total counts QTC and note records as it
    walks, and the list is indexed over log RECORDS. *)
  if Size > 0 then
     begin
     TR4WEditableLogRefreshCount;
     TR4WEditableLogScrollToEnd;
     end;
  // DispalyLoadedQSOs(-1);
  Sheet.SetUpRemainingMultiplierArrays;
  UpdateWindows;
  Sheet.SaveRestartFile;

  (* THE COLUMN WIDTHS ARE THE GRID'S OWN BUSINESS NOW. It sizes them on every
    resize and on a column rebuild, honouring the operator's saved overrides --
    see TLogGrid.SizeColumns. EnsureListViewColumnVisible, which restored them
    by hand through a window handle, is deleted. *)
  ReCalculateHourDisplay;
{$IF tDebugMode}
  QuickDisplay(IntToStr(GetTickCount64 - T1));
  // showint(m);
{$IFEND}
  (* THE RADIO-YOC PREVIOUS-NUMBER RECOVERY IS GONE (Q136, 2026-10-22): the
    Popov Youth Cup's exchange is age + serial under the SRR 2026 regulation,
    not the previous QSO's received number, and no other contest sent one. *)
end;

(* WHERE A COLUMN'S TEXT GOES.

  The 31 widget calls in BuildLogRow became this one. With aCollect nil the
  behaviour is exactly what it always was -- the same LVM_SETITEM with the same
  elvi -- and otherwise the same text lands in an array instead.

  UNIT LEVEL, NOT NESTED, AND THAT IS NOT A STYLE CHOICE. Nested inside
  BuildLogRow they segfaulted the program at EXIT: that routine declares labels
  and contains a goto, and giving it a static link produced code that did not
  survive finalization. Measured -- /EXPORT returned 139 with the helpers
  nested and 0 with them lifted out, everything else identical. Do not move
  them back in.

  THE COLUMN IS RECOVERED FROM elviCol, which holds ColumnsArray[c].pos
  rather than Ord(c). The reverse lookup is a scan because the forward mapping
  IS ColumnsArray; a second table would be a second thing to drift. *)
function ColumnAtPos(aPos: integer): LogColumnsType;
var
   c: LogColumnsType;
begin
   Result := Low(LogColumnsType);
   for c := Low(LogColumnsType) to High(LogColumnsType) do
      begin
      if ColumnsArray[c].pos = aPos then
         begin
         Result := c;
         Exit;
         end;
      end;
end;

(* THE LIST-VIEW HALF IS GONE (2026-09-06), because its last caller is.

  It was

     if aInsert then ListView_InsertItem(...) else ListView_SetItem(...);

  reached only when aCollect was nil, which meant "write straight into a Win32
  list view". The one window still doing that -- the multi-op server-log sync
  dialog -- is a TLogGrid now, so nothing passes nil and those were the last
  two live ListView_ calls in the program. aInsert distinguished the first
  column from the rest and has nothing left to distinguish. *)
(* TWO VALUES, NOT A comctl32 STRUCT (2026-09-08).

  This took a var parameter of the list-view ITEM type and read exactly two of
  its fields. The note in BuildLogRow had already worked out that it was a
  carrier rather than a list-view item, and that replacing it "touches all 31
  emit sites in a routine full of labels and gotos, so it is a change of its
  own".

  This is that change, and it was the LAST THING stopping MainUnit compiling
  for a non-Windows target.

  WHERE THE TYPE ACTUALLY CAME FROM, since a comment in the uses clause said
  otherwise and I believed it first: the WINDOWS unit, which declares it in
  rtl/win/wininc/struct.inc. Not from uCommctrl -- that unit does not exist in
  this tree and nothing imported it. Verified by grep and by the compiler,
  after NY4I pointed out that a commctrl unit in an LCL application makes no
  sense; it made none because it was not there.

  MECHANICAL AND EXACT. All 31 call sites had one identical shape, and the two
  fields became two locals assigned in the same order at the same points, so
  the sequence of (column, text) pairs reaching aCollect is unchanged. That is
  what makes it checkable against a log window opened before it.

  STILL A PAnsiChar, deliberately. Passing a `string` would retire the
  RowTextAnsi and FreqAnsi buffers that exist only to keep the text alive --
  a real simplification, and a SEPARATE one, because it changes what each of
  the 36 assignments has to produce. See docs/WIN32_ARTIFACT_SWEEP.md. *)
(* A STRING, NOT A POINTER.

  The body below is the whole argument: it took a PAnsiChar and immediately
  made a string of it, so every caller was converting in one direction for
  this to convert back in the other. What the pointer actually bought was
  three classes of defect at the call sites -- see the note on elviText. *)
procedure EmitCol(const aColumn: Integer; const aText: AnsiString;
                  aCollect: PLogRowText);
begin
   aCollect^[ColumnAtPos(aColumn)] := string(aText);
end;

(* A QSO's and a note's alike. A frequency of 0 (no radio) and an empty operator
  leave their cells blank. *)
procedure EmitFrequencyAndOperator(const aRecord: ContestExchange;
                                   aCollect: PLogRowText);
begin
   if aRecord.Frequency <> 0 then
      begin
      EmitCol(ColumnsArray[logColFreq].pos,
              AnsiString(FreqToPChar(aRecord.Frequency)), aCollect);
      end;

   if aRecord.ceOperator[0] <> #0 then
      begin
      EmitCol(ColumnsArray[logColOperator].pos, aRecord.ceOperator, aCollect);
      end;
end;

procedure BuildLogRow(RXData: ContestExchange; aCollect: PLogRowText);
label
  SetItem, Domestic; //n4af
var
  (* WAS a single comctl32 list-view item. Two plain locals now -- see
    EmitCol. Named for what they carry: the column POSITION and its text. *)
  elviCol: Integer;
  (* AnsiString. It was a PAnsiChar, and every assignment below had to
    manufacture one -- @Field[1] into a ShortString that has no terminator,
    or inttopchar, which hands back a pointer into ONE SHARED 16-byte global
    (TF.pas:138) that the next call overwrites. *)
  elviText: AnsiString;
  Mults: Cardinal;
  MultString: array[0..7] of AnsiChar;
  RowTextAnsi: AnsiString;   // the deleted-QSO caption
  yearKind: TReceivedYearKind;   // the zone column's: a received year, or none (issue 298)
begin

  (* elvi IS A CARRIER, NOT A LIST-VIEW ITEM, and has been since the last
    list view went. Only two of its fields are read: iSubItem names the column
    by POSITION and pszText holds that column's text. iItem numbered a row in a
    widget and is gone with it, and so is the var Index that fed it.

    Replacing the struct with a plain (column, text) pair is a real
    simplification -- it also retires the PAnsiChar buffers below -- but it
    touches all 31 emit sites in a routine full of labels and gotos, so it is a
    change of its own. *)
  (* The Mask assignment is gone with the struct. It told ListView_SetItem
    which fields of the item were meaningful, and there is no list view. *)
  elviCol := ColumnsArray[logColBand].pos; //Ord(logColBand);

  if RXData.ceRecordKind = rkNote then
     begin
     (* THE NOTE IN THE CALLSIGN COLUMN; the band, frequency and operator each
       in their own (issue 21, NY4I 2026-12-31). elviCol stays on the band
       column: it was moved to the callsign's, and the band and mode below
       then replaced the note. The grid draws the text on across the empty
       cells that follow (TLogGrid.DrawNotes). *)
     EmitCol(ColumnsArray[logColCallsign].pos,
             LclText(RC_NOTE) + ': ' + NoteText(RXData), aCollect);
     end;

  (* THE BLANK ROW IS GONE WITH THE SECOND FLAG.

    This arm inserted a row with NO TEXT for a ceQSO_Skiped record -- the thing
    Alt-Y left behind, and what NY4I called "a very DOS way to do it". It was
    only reachable because skipped and deleted were two flags; they are one now,
    so a deleted QSO falls into the arm below and says DELETED instead of
    showing a hole in the log.

    HIDING IT ENTIRELY IS THE DESTINATION, not this change: deleted QSOs stop
    being listed at all, with a "Show deleted QSOs" toggle in the Edit Log
    window to bring them back and restore them. That needs the virtual list, so
    it lands with D1. Saying DELETED is strictly better than saying nothing in
    the meantime. *)

  if RXData.ceQSO_Deleted then
     begin
     RowTextAnsi := LclText(RC_DELETED);   elviText := RowTextAnsi;
     EmitCol(elviCol, elviText, aCollect);
     Exit;
     end;

  // if RXData.ceFMMode then TempMode := FM else TempMode := RXData.Mode;

  // P1 := BandStringsArray[RXData.Band];
  // P2 := ModeString[RXData.Mode];
  // Issue #997: removed empty asm (commented push p1/p2); Format below does it.
  elviText := SysUtils.Format(TWO_STRINGS,
                              [BandStringsArray[RXData.Band],
                               ModeStringArray[RXData.Mode]]);
  EmitCol(elviCol, elviText, aCollect);

  elviCol := ColumnsArray[logColDate].pos;
  // elviText := LogDisplayBuffer;
  elviText := tGetDateFormat(RXData.tSysTime);
  EmitCol(elviCol, elviText, aCollect);   // Issue #997: was asm call setitem

  elviCol := ColumnsArray[logColTime].pos; //Ord(logColTime);
  elviText := SysUtils.Format(AnsiString('%.2d:%.2d'),
                              [RXData.tSysTime.qtHour, RXData.tSysTime.qtMinute]);
  EmitCol(elviCol, elviText, aCollect);   // Issue #997: was asm call setitem

  elviCol := ColumnsArray[logColComputerID].pos; //Ord(logColComputerID);
  (* One character as a one-element buffer: #0, no computer id, reads as ''. *)
  elviText := CharBufferBytes([RXData.ceComputerID]);
  EmitCol(elviCol, elviText, aCollect);   // Issue #997: was asm call setitem

  if RXData.ceRecordKind = rkNote then
     begin
     EmitFrequencyAndOperator(RXData, aCollect);
     Exit;
     end;
  if RXData.NumberSent <> -1 then
     begin
     elviCol := ColumnsArray[logColNumberSent].pos; //Ord(logColNumberSent);
     elviText := AnsiString(IntToStr(RXData.NumberSent {+10020}));
     EmitCol(elviCol, elviText, aCollect);   // Issue #997: was asm call setitem
     end;

  elviCol := ColumnsArray[logColCallsign].pos; //Ord(logColCallsign);

  if RXData.ceRecordKind in [rkQTCR, rkQTCS] then
     begin
     elviText := SysUtils.Format(AnsiString('QTC: %s'), [RXData.Callsign]);
     end
  else
     begin
     elviText := RXData.Callsign; //@RXData.Callsign[1];
     end;
  EmitCol(elviCol, elviText, aCollect);   // Issue #997: was asm call setitem

  (* A QSO THAT CARRIES AN ITU REGION SENT NO NUMBER (ARRL 10 Meter's
    maritime mobile, 2026-12-16): its NumberReceived is the parser's 0, and
    the number cell is left blank rather than showing it. The region has its
    own cell, below. Every other QSO is unchanged. The rule is
    uContestBase.ReceivedNumberTextOf, which Edit QSO's box asks too (interim
    until issue 468). '' emits nothing, as before. *)
  if ColumnsArray[logColNumberReceive].Enable then
     begin
     elviText := AnsiString(ReceivedNumberTextOf(RXData));
     (* THE CLUB MEMBER'S MARK (log schema 17, RcvdIsClubMember) follows the
       number it was sent after, as the sponsor writes it (the PCC's 001M). *)
     if (elviText <> '') and RXData.RcvdIsClubMember then
        begin
        elviText := elviText + 'M';
        end;
     if elviText <> '' then
        begin
        elviCol := ColumnsArray[logColNumberReceive].pos;
        EmitCol(elviCol, elviText, aCollect);   // Issue #997: was asm call setitem
        end;
     end;

  if RXData.ceRecordKind in [rkQTCR, rkQTCS] then
     begin
     elviCol := ColumnsArray[logColQTC].pos; //Ord(logColQTC);
     elviText := SysUtils.Format(AnsiString('%.4d %s'),
                                 [RXData.NumberSent, RXData.Kids]);
     EmitCol(elviCol, elviText, aCollect);   // Issue #997: was asm call setitem

     elviCol := ColumnsArray[logColNumberSent].pos; //Ord(logColNumberSent);
     elviText := RXData.RandomCharsReceived;
     EmitCol(elviCol, elviText, aCollect);   // Issue #997: was asm call setitem
     Exit;
     end;

  if ColumnsArray[logColClass].Enable then
     begin
     elviCol := ColumnsArray[logColClass].pos; //Ord(logColDXMult);
     elviText := RXData.ceClass;
     EmitCol(elviCol, elviText, aCollect);   // Issue #997: was asm call setitem
     end;

  if ColumnsArray[logColDXMult].Enable then
     begin
     elviCol := ColumnsArray[logColDXMult].pos; //Ord(logColDXMult);
     elviText := RXData.DXQTH;
     EmitCol(elviCol, elviText, aCollect);   // Issue #997: was asm call setitem
     end;

  (* THE ZONE COLUMN HOLDS THE RECEIVED YEAR in a contest that states one
    (issue 298 stage 3), read from its field and written as the operator
    types it -- '05', '1985' -- the text Edit QSO shows. Everywhere else the
    zone number, as before. The record's own contest is asked. *)
  if ColumnsArray[logColZoneMult].Enable then
     begin
     yearKind := ContestIdentity(RXData.ceContest).ReceivedYearKind;
     if yearKind <> rykNone then
        begin
        elviText := AnsiString(ReceivedYearTextOf(yearKind, RXData));
        end
     else if RXData.Zone <> DUMMYZONE then
        begin
        elviText := AnsiString(IntToStr(RXData.Zone));
        end
     else
        begin
        elviText := '';
        end;
     if elviText <> '' then
        begin
        elviCol := ColumnsArray[logColZoneMult].pos; //Ord(logColZoneMult);
        EmitCol(elviCol, elviText, aCollect);   // Issue #997: was asm call setitem
        end;
     end;

  (* The FOC Marathon's power field is its member number, shown under FOC#
    (n4af 4.32.5) -- the contest's to say since M9b. *)
  if ((ColumnsArray[logColPower].Enable) and
      (not ContestIdentity(Contest).PowerFieldIsFOCNumber)) then
     begin
     if RXData.Power <> '' then
        begin
        elviCol := ColumnsArray[logColPower].pos;
        elviText := RXData.Power;
        EmitCol(elviCol, elviText, aCollect);   // Issue #997: was asm call setitem
        end;
     end
  else if (ColumnsArray[logColFOC].Enable) then
     begin
     elviCol := ColumnsArray[logColFOC].pos;
     elviText := RXData.Power;
     EmitCol(elviCol, elviText, aCollect);   // Issue #997: was asm call setitem

     end;

  (* THE RECEIVED MEMBER NUMBER, from its own field (ContestExchange.TenTenNum,
    rcvd_member_no; issue 486). Blank when none is held: the parsers leave
    $FFFF (MAXWORD), and an ADIF import of an empty TEN_TEN leaves 0, which
    no club issues and uContestBase's ADIF writer also reads as "none".
    Shown only where the contest states the column (TContestBase.LogColumns). *)
  if ColumnsArray[logColMemberNumber].Enable then
     begin
     if (RXData.TenTenNum <> $FFFF) and
        (RXData.TenTenNum <> 0) then
        begin
        elviCol := ColumnsArray[logColMemberNumber].pos;
        elviText := AnsiString(IntToStr(RXData.TenTenNum));
        EmitCol(elviCol, elviText, aCollect);
        end;
     end;

  if ColumnsArray[logColPrefixMult].Enable then
     begin
     elviCol := ColumnsArray[logColPrefixMult].pos; //Ord(logColPrefixMult);
     elviText := RXData.Prefix;
     EmitCol(elviCol, elviText, aCollect);   // Issue #997: was asm call setitem
     end;

  Mults := 0;
  if RXData.DXMult then
    if RXdata.DomesticMult then
       begin
       goto Domestic //n4af
       end
    else
       begin
       MultString[Mults] := 'x';
       inc(Mults);
       end;
  Domestic:

  if RXData.DomesticMult then
     begin
     MultString[Mults] := 'd';
     inc(Mults);
     end;

  if RXData.ZoneMult then
     begin
     MultString[Mults] := 'z';
     inc(Mults);
     end;

  if RXData.PrefixMult then
     begin
     MultString[Mults] := 'p';
     inc(Mults);
     end;

  // Mults := Ord(RXData.DXMult) + Ord(RXData.DomesticMult) + Ord(RXData.ZoneMult) + Ord(RXData.PrefixMult);

  if Mults <> 0 then
     begin
     MultString[Mults] := #0;
     elviCol := ColumnsArray[logColTotalMults].pos; //Ord(logColTotalMults);
     elviText := CharBufferBytes(MultString);
     EmitCol(elviCol, elviText, aCollect);   // Issue #997: was asm call setitem
     end;

  if ColumnsArray[logColPrecedence].Enable then
     begin
     elviCol := ColumnsArray[logColPrecedence].pos; //rd(logColPrecedence);
     elviText := CharBufferBytes([RXData.Precedence]);
     EmitCol(elviCol, elviText, aCollect);   // Issue #997: was asm call setitem
     end;

  if ColumnsArray[logColCheck].Enable then
     begin
     // if RXData.Check <> 0 then //n4af 4.34.7
     begin
       elviCol := ColumnsArray[logColCheck].pos; //Ord(logColCheck);
       elviText := AnsiString(IntToStr(RXData.Check));
       EmitCol(elviCol, elviText, aCollect);   // Issue #997: was asm call setitem
     end;
     end;

  if ColumnsArray[logColChapter].Enable then
     begin
     if RXData.Chapter <> '' then
        begin
        elviCol := ColumnsArray[logColChapter].pos; //Ord(logColCheck);
        elviText := RXData.Chapter;
        EmitCol(elviCol, elviText, aCollect);   // Issue #997: was asm call setitem
        end;
     end;

  (* THE SIGNAL REPORTS AND THE STATE THE WORKED STATION GAVE, each from its
    own field (issue 506): RSTSent, RSTReceived and DomesticQTH. Blank for
    none (a report of 0, an empty state). Shown only where the contest states
    the column (TContestBase.LogColumns) -- POTA today. *)
  if ColumnsArray[logColRSTSent].Enable then
     begin
     if RXData.RSTSent > 0 then
        begin
        elviCol := ColumnsArray[logColRSTSent].pos;
        elviText := AnsiString(IntToStr(RXData.RSTSent));
        EmitCol(elviCol, elviText, aCollect);
        end;
     end;

  if ColumnsArray[logColRSTReceived].Enable then
     begin
     if RXData.RSTReceived > 0 then
        begin
        elviCol := ColumnsArray[logColRSTReceived].pos;
        elviText := AnsiString(IntToStr(RXData.RSTReceived));
        EmitCol(elviCol, elviText, aCollect);
        end;
     end;

  if ColumnsArray[logColState].Enable then
     begin
     if RXData.DomesticQTH <> '' then
        begin
        elviCol := ColumnsArray[logColState].pos;
        elviText := RXData.DomesticQTH;
        EmitCol(elviCol, elviText, aCollect);
        end;
     end;

  if ColumnsArray[logColQTH].Enable then
     begin
     elviCol := ColumnsArray[logColQTH].pos; //Ord(logColQTH);
     if DoingDomesticMults then
        begin
        if Settings.Contest.LiteralDomesticQth then
           begin
           elviText := ReceivedQTHText(RXData);
           end
        else
           begin
           elviText := RXData.DomesticQTH;
           end;
        end
     else
        begin
        elviText := ReceivedQTHText(RXData);   (* every park, issue 399 *)
        end;
     EmitCol(elviCol, elviText, aCollect);   // Issue #997: was asm call setitem
     end;

  (* THE ITU REGION, from its own field (ContestExchange.RcvdITURegion): 1, 2
    or 3, and a blank cell for 0, "none". Shown only where the contest states
    the column (TContestBase.LogColumns). *)
  if ColumnsArray[logColITURegion].Enable then
     begin
     if RXData.RcvdITURegion in [1..3] then
        begin
        elviCol := ColumnsArray[logColITURegion].pos;
        elviText := AnsiString(IntToStr(RXData.RcvdITURegion));
        EmitCol(elviCol, elviText, aCollect);
        end;
     end;

  (* Only where the contest has QSO points (TContestBase.HasQSOPoints): a
    disabled column's pos is stale, and writing to it would overwrite
    another column's cell. *)
  if ColumnsArray[logColPoints].Enable then
     begin
     elviCol := ColumnsArray[logColPoints].pos; //Ord(logColPoints);
     elviText := AnsiString(IntToStr(RXData.QSOPoints));
     EmitCol(elviCol, elviText, aCollect);   // Issue #997: was asm call setitem
     end;

  if ColumnsArray[logColAge].Enable then
     begin
     // if RXData.Age <> 0 then // 4.99.3
     begin
       elviCol := ColumnsArray[logColAge].pos; //Ord(logColAge);
       elviText := AnsiString(IntToStr(RXData.Age));
       EmitCol(elviCol, elviText, aCollect);   // Issue #997: was asm call setitem
     end;
     end;

  if ColumnsArray[logColKids].Enable then
     begin
     elviCol := ColumnsArray[logColKids].pos; //Ord(logColAge);
     elviText := RXData.Kids;
     EmitCol(elviCol, elviText, aCollect);   // Issue #997: was asm call setitem
     end;

  if ColumnsArray[logColName].Enable then
     begin
     if RXData.Name <> '' then
        begin
        elviCol := ColumnsArray[logColName].pos; //Ord(logColName);
        elviText := RXData.Name;
        EmitCol(elviCol, elviText, aCollect);   // Issue #997: was asm call setitem
        end;
     end;
  if RXData.ceSearchAndPounce then
    // if RXData.tSearchAndPounce then
     begin
     elviCol := ColumnsArray[logColSearchAndPounce].pos;
     //Ord(logColSearchAndPounce);
     elviText := '$';
     EmitCol(elviCol, elviText, aCollect);   // Issue #997: was asm call setitem
     end;

  if RXData.ceDupe then
     begin
     elviCol := ColumnsArray[logColDupe].pos; //Ord(logColDupe);
     elviText := 'D';
     EmitCol(elviCol, elviText, aCollect);   // Issue #997: was asm call setitem
     end;

  EmitFrequencyAndOperator(RXData, aCollect);

  (* THE X-QSO FLAG NO LONGER TRAVELS IN A ROW'S lParam.

    SetRowXQSOFlag stashed it there so the main window's NM_CUSTOMDRAW handler
    could grey the row without re-reading the log. Both ends are gone: the log
    is a TLogGrid, and TLogGridRow carries Deleted and XQSO as fields, read
    straight off the record by whoever fetches it. The flag is a property of
    the QSO, and it is now stored as one. *)

  Exit;

  // Issue #997: setitem label-subroutine removed; call sites inline ListView_SetItem.
end;


(* THE ROW AS TEXT, which is now the only way a row is built. *)
procedure LogRowTextFor(const RXData: ContestExchange; out aText: TLogRowText);
var
   c: LogColumnsType;
begin
   for c := Low(LogColumnsType) to High(LogColumnsType) do
      begin
      aText[c] := '';
      end;
   BuildLogRow(RXData, @aText);
end;

procedure LogEnsureVisible;
begin

  if ActiveMainWindow <> awEditableLog then
     begin
     TR4WEditableLogScrollToEnd;
     end;
end;

procedure GenerateCallsignsList(const FileName: string);
var
  h: THandle;
  i: integer;
  nNumberOfBytesToWrite: Cardinal;
  InitialExchange: CallString;
  Callsign: CallString;
begin
  (* THE NAME ITSELF. nameBytes existed only to give utils_file a PAnsiChar
    that outlived the call; tOpenFileForWrite takes a string now. *)
  (* issue 313: the list is a .partial until every write worked, so a full disk
    cannot leave the operator's INITIAL.EX truncated. *)
  if not OpenExportFileNamed(FileName) then
     begin
     Exit;
     end;
  h := tReportFileWrite;
  sWriteFileFromString(h, ';callsign exchange'#13#10#13#10);
  for i := 0 to CallsignsList.Count - 1 do
     begin
     FillChar(InitialExchange, SizeOf(InitialExchange), 0);
     InitialExchange := CallsignsList.GetIniitialExchangeByIndex(i);
     (* A CALL HISTORY FILE'S ENTRY IS NOT WRITTEN (2026-11-07): it is the
       file's, read again at the next open, and written into INITIAL.EX it
       would come back as the operator's own -- outranking a spot comment,
       which a history entry must not (LogEdit.SpotSectionHint). *)
     if CallsignsList.InitialExchangeIsFromCallHistoryByIndex(i) then
        begin
        InitialExchange := '';
        end;
     if InitialExchange <> '' then

        begin
        FillChar(Callsign, SizeOf(Callsign), 0);
        Callsign := CallsignsList.Get(i);
        // if tPos(Callsign, '/') = 0 then
        begin
          //if StringHas(InitialExchange, '255 ') then
          // InitialExchange := GetLastString(initialexchange); // 4.90.6
          (* THE ShortStringS THEMSELVES, not @X[1]. A ShortString has no
            NUL, so the pointer form read past the end of the value; an array
            of const takes the string and its length together. *)
          sWriteFileFromString(h, SysUtils.Format(AnsiString('%-15s %s'#13#10),
                                                  [Callsign, InitialExchange]));
        end;

        end;
     end;
  CloseExportFile(True);
end;

procedure MakeAllCallsignsList;
var
  h: THandle;
  i: integer;
  counter: integer;
  QSOs: integer;
  WriteHeader: boolean;
  TempCall: CallString;
begin
  MakeReportFileName('ALLCALLSIGNS.TXT');
  if not OpenExportFileNamed(string(ReportsFilename)) then
     begin
     Exit;
     end;
  h := tReportFileWrite;

  (* Settings.Contest.Title itself -- @Settings.Contest.Title[1] was a bare pointer into a
    ShortString, which has no NUL for the formatter to stop at. *)
  sWriteFileFromString(h, SysUtils.Format(
     AnsiString(#13#10' %s'#13#10#13#10' Unique callsigns: %u '#13#10),
     [Settings.Contest.Title, CallsignsList.GetTotalWorkedStations]));

  for QSOs := 20 downto 1 do
     begin
     WriteHeader := True;
     counter := 0;
     for i := 0 to CallsignsList.Count - 1 do
        begin
        if CallsignsList.GetQSOs(i) = QSOs then
           begin
           inc(counter);
           if WriteHeader then
              begin

              sWriteFileFromString(h, SysUtils.Format(
                 AnsiString(#13#10#13#10' %u QSOs:'#13#10' -----------------'#13#10#13#10),
                 [QSOs]));
              end;
           FillChar(TempCall, SizeOf(TempCall), 0);
           TempCall := CallsignsList.Get(i);
           sWriteFileFromString(h, SysUtils.Format(
              AnsiString(' %4u. %s '#13#10), [counter, TempCall]));
           WriteHeader := False;
           end;
        end;
     end;

  if CloseExportFile(True) then
     begin
     FilePreview;
     end;
end;

procedure tAltE;
label
  1;
begin
  if tPreviousDupeQSOsShowed then
     begin
     Exit;
     end;
  Act_Freq := ActiveRadioPtr.filteredstatus.freq;
  Act_Band := ActiveBand;
  if InactiveRadioptr.LastDisplayedFreq = 0 then
     begin
     goto 1;
     end;
  inAct_Band := InActiveRadioPtr.BandMemory;

  InAct_Freq := InactiveRadioptr.LastDisplayedFreq;
  so2r_swap := true;
  1:
  TR4WEditableLogFocus;
  TR4WEditableLogScrollToEnd;
  //   processreturn;
        // LogEnsureVisible;
end;

(* THE SCALE THE MAIN WINDOW STARTS AT (plan stage e4, section c2): the one it
  was saved at, when the window layout states one inside WS_MIN..WS_MAX;
  otherwise uMainLayout.WS_FIRST_RUN. ArmScaling then judges the restored
  client once, so a layout saved by an older TR4W -- a width but no scale --
  still opens at the scale that width holds.

  WINDOW SIZE + 12 was the fallback until WINDOW SIZE was retired (e6,
  2026-11-21). WS_FIRST_RUN is that setting's default scale, so a fresh
  install opens exactly as before; what is not carried over is a non-default
  WINDOW SIZE in a file with no saved window layout at all. *)
function FirstRunMainWindowScale: integer;
const
   (* What the window needs round its client area -- title bar, menu, status
     strip and a margin -- in pixels at 96 DPI. An allowance: none of it can
     be measured before the window has a handle. *)
   WINDOW_CHROME_96 = 100;
var
   dpi: integer;
begin
   (* Where the LCL does not scale the dialogs, the screen is not asked at
     all: this runs on every start with no saved layout. *)
   if not Application.Scaled then
      begin
      Result := uMainLayout.WS_FIRST_RUN;
      Exit;
      end;

   (* THE DIALOGS' DPI. *)
   dpi := Screen.PixelsPerInch;
   Result := uMainLayout.FirstRunScale(dpi, Screen.WorkAreaWidth,
                Screen.WorkAreaHeight - (WINDOW_CHROME_96 * dpi) div 96);
end;

function MainWindowScale: integer;
begin
   if (SavedMainWindowScale >= uMainLayout.WS_MIN) and
      (SavedMainWindowScale <= uMainLayout.WS_MAX) then
      begin
      Result := SavedMainWindowScale;
      end
   else
      begin
      Result := FirstRunMainWindowScale;
      end;
end;

function MainWindowLayoutWidth: integer;
begin
   Result := LayoutWidth(MainWindowScale);
end;

procedure SetWindowSize;
//const
// ewh : array[1 + 12..15 + 12] of REAL = (12.6, 13.7, 13.7, 15.7, 16.8, 18, 18, 20, 20.6, 20.6, 22.8, 23.8, 23.8, 25.8, 25.75);
begin
  ApplyMainWindowScale(MainWindowScale);
end;

(* THE SCALE GLOBALS FOR aWS. SetWindowSize's body until 2026-11-21, when
  LayOutMainWindow became the second caller: a layout at another scale has to
  move them with it. *)
procedure ApplyMainWindowScale(const aWS: integer);
begin

  ws := aWS;

  ws2 := ws div 4;

  (* NY4I asked whether this still needs GetSystemMetrics. It does not need
    it at all: MainWindowCaptionAndHeader was ASSIGNED HERE AND READ NOWHERE.
    Measured comment-stripped across every .pas/.lpr/.inc in the tree outside
    the vendored include/ -- two occurrences, this line and its declaration in
    VC.pas, both deleted.

    It was the Win32 main window's non-client height, added to a computed
    MainWindowHeight; that arithmetic is the commented-out block above, because
    an LCL form sizes itself and its caption and menu are the LCL's business.

    IF A NON-CLIENT HEIGHT IS EVER WANTED AGAIN, the LCL answer is not
    GetSystemMetrics -- which LCLIntf does provide cross-platform -- but
    `Form.Height - Form.ClientHeight`, which is the real number for that form
    on that window manager rather than a system average. *)

  //MainWindowHeight := EditableLogWindowHeight + 14 * ws + 7 + MainWindowCaptionAndHeader;

  //line1 := ws * 7 + EditableLogWindowHeight + 0;
  //Line2 := line1 + ws;
  //Line3 := line1 + ws * 2;
  //Line4 := line1 + ws * 3 {+ 12};
  //Line5 := line1 + ws * 4;
  //line6 := line1 + ws * 5;
  //Line7 := line1 + ws * 6;
  //line8 := line1 + ws * 7;

  //col2 := 4 * ws;
  //col3 := 8 * ws;
  //col4 := 15 * ws;

  //col5 := col4 + 10 * ws;
  //col6 := col5 + 3 * ws;
  //col7 := col6 + 3 * ws;
  //col8 := col7 + 2 * ws;
  //col9 := col8 + 5 * ws;
  //col10 := col9 + 4 * ws;
  //col11 := col10 + 2 * ws {50};

  (* FROM aWS, NOT FROM THE STARTING SCALE: this was MainWindowLayoutWidth,
    which answers for MainWindowScale, and a layout at another scale must not
    be given that width. The same number at startup. *)
  MainWindowChildsWidth := LayoutWidth(ws);

  (* MainWindowWidth (ChildsWidth + 7) and FKButtonWidth (4 * ws - 3) were
    assigned here and read by nothing -- deleted 2026-11-21 (plan stage e0),
    with RightTopWidth, whose one reader now asks uMainLayout.NeedsBlockWidth, and
    MainWindowEditHeight, whose readers ask uMainLayout.EntryFieldRect. *)
end;

(* ONE QSO'S SCORING, RECOMPUTED FROM WHAT IS STORED ON IT.

  The body of the rescore loop below, lifted out unchanged (2026-10-01) so the
  contest matrix (uContestMatrix) runs EXACTLY the path /RESCORE runs rather
  than a copy of it -- a copy would drift, and the matrix exists to say "the
  program does what it did before". Country and prefix are looked up again,
  the mult flags are set against the current sheet, then the points.

  What it deliberately does NOT do: mint an id (and since 2026-10-14 the
  rescore loop does not either -- an id is an identity, not scoring), or mark
  dupes (that needs the log walked in order, which is the rescore loop's
  business). *)
procedure RecomputeQSOScoring(var aRX: ContestExchange);
begin
  RecomputeQSOScoring(aRX, NotCapturedMyFacts);
end;

procedure RecomputeQSOScoring(var aRX: ContestExchange;
                              const aMyFacts: TQsoMyFacts);
var
  (* ONE ActiveContest FOR THE PREFIX AND THE DX QTH -- M11 S4. It rebuilds
    the station on every call; this asked it through DoingPrefixMults and
    again through SetPrefix, and GetDXQTH now needs it too -- as does
    whether to run it (HasDXMultiplier, M11 S4 part 2), and the rover strip
    asks it whether a /suffix may be a county (M11 S7). SetMultFlags and
    CalculateQSOPoints fetch their own, as before. *)
  contestRules: TContestBase;
begin
  contestRules := ActiveContest(Contest);

  if ContestHasPrefixMultiplier(contestRules) then
     begin
     FillChar(aRX.QTH, SizeOf(aRX.QTH), 0);
     FillChar(aRX.DXQTH, SizeOf(aRX.DXQTH), 0);
     // State-QP rover (KG1S/MON): strip suffix for country lookup so
     // /M doesn't get misread as a GB prefix.  Without this the
     // rescore wipes the correct USA lookup done at log-time and
     // restamps the record as DX=G.
     LocateCallStrippingRoverCounty(contestRules, aRX.Callsign, aRX.QTH);
     SetPrefix(contestRules, aRX);
     end;

  if ContestHasZoneMultiplier(contestRules) or ContestHasDXMultiplier(contestRules) then
     begin
     FillChar(aRX.QTH, SizeOf(aRX.QTH), 0);
     FillChar(aRX.DXQTH, SizeOf(aRX.DXQTH), 0);
     // The same rover strip as above, for the same reason.
     LocateCallStrippingRoverCounty(contestRules, aRX.Callsign, aRX.QTH);
     GetDXQTH(contestRules, aRX);
     end;

  Sheet.SetMultFlags(aRX);
  CalculateQSOPoints(aRX, aMyFacts);
end;

function tUpdateLog(UpdAction: UpadateAction): boolean;
label
  1, 2, 3, 4;
var
  MapFin: Cardinal;
  MapBase: Pointer;
  (* A RECORD, not a pointer into a memory map. *)
  RescoredRXData: ContestExchange;
  (* What it looked like before this pass, so only real changes are written. *)
  RescoredBefore: ContestExchange;
  LogSize: Int64;
  QSOCounter: Cardinal;
  // Snapshot of fields that actRescore can mutate, captured before the
  // rescore work so we can log a single line per record describing the
  // before/after when anything actually changed.  Useful for catching
  // silent rescore-induced corruption (e.g. rover-call /M -> DX=G).
  beforeCountryID : DXMultiplierString;
  beforePrefix    : PrefixMultiplierString;
  beforeDXQTH     : DXMultiplierString;
  beforeDomMult   : Boolean;
  beforeDXMult    : Boolean;
  beforePrefixMult: Boolean;
  beforeZoneMult  : Boolean;
  beforeQSOPoints : Word;
  beforeDupe      : Boolean;
  (* The country lookup's other outputs -- dxcc_prefix, dxcc_code and
    cty_cq_zone in the row. A rescore rewrites them too, and the line used to
    itemise none of them, so a row could be written with no line saying why. *)
  beforeQTHPrefix : PrefixMultiplierString;
  beforeQTHCountry: Word;
  beforeQTHZone   : Byte;
  (* The row being read, by its handle -- what the write goes back to. *)
  RowId: Int64;
  (* THE CHANGED ROWS, written in ONE transaction after the read pass.
    Section 9c, F1 and F4; see uLogRepository.TLogRowUpdates for why they are
    collected rather than written as the pass goes. *)
  Pending: TLogRowUpdates;
  (* What the write covers, for the closing summary line. *)
  Itemised: Boolean;
  ItemisedCount: integer;
  UnitemisedCount: integer;
  (* The row's own station, and how many rows recorded none (stage 3). *)
  RescoredMyFacts: TQsoMyFacts;
  NotRecordedCount: integer;
begin

  (* ROWS, NOT A MEMORY MAP -- step B5.

    This mapped the whole .TRW PAGE_READWRITE and walked it by pointer,
    mutating records where they lay and flushing the view at the end. It was a
    good fit for a flat file of fixed-width records and it is not portable to
    anything else: there is no file to map now.

    THE LOOP BODY IS UNCHANGED. Every statement in it operated on
    RescoredRXData, which is a local record here instead of a pointer into a
    mapping. Rewriting the body as well would have meant a difference in the
    rescore could have come from the rewrite rather than from the store.

    ONLY CHANGED ROWS ARE WRITTEN, which the mapping got for free: a record the
    rescore did not touch was simply left alone in the file. A byte comparison
    with a snapshot (SameBytes) restores that property, and it matters -- a
    rescore of a thousand-QSO log would otherwise issue a thousand UPDATEs to
    write back values that never changed. A BYTE comparison can over-report: a
    ShortString rewritten shorter keeps its old tail past the length byte, so
    such a row is written although its text did not change. That costs one
    UPDATE, never a lost one.

    ONE READ, ONE WRITE -- section 9c, F1 and F4 (2026-10-14). The records
    came from LogSourceReadAtIndex, which is an OFFSET walk to find the row
    (O(n)) and a 68-column Open to read it, per record; each changed record
    then went back through LogStoreUpdateQSOAtIndex, which walked the OFFSET
    again and COMMITTED, per record. Now one cursor reads the log in order
    and yields each row's id, the changed records are collected with it, and
    LogStoreUpdateQSOsByRowId writes them in one transaction once the cursor
    is closed. A failure rolls the whole pass back instead of leaving the log
    half rewritten.

    THE LOOP BODY IS STILL UNCHANGED: what is fetched, how it is fetched and
    where it is stored changed, and nothing that decides WHAT is written.
    Every UpdAction goes through this one loop, so all three that have
    callers -- actRescore, actSetClearDupesheetBit, actClearMults -- read
    and write this way; actResetClearDupesheetBit and actGetCRC32 have none. *)
  Result := False;
  if not LogSourceOpen then
     begin
     Exit;
     end;
  Pending := TLogRowUpdates.Create;
  try
     ItemisedCount := 0;
     UnitemisedCount := 0;
     NotRecordedCount := 0;
     (* Read by the summary line, which an empty log also reaches. *)
     QSOCounter := 0;
     LogSize := LogSourceRecordCount;
     if LogSize <= 0 then
        begin
        goto 2;
        end;

     if UpdAction = actRescore then
        begin
        // LoadingInLogFile := True;
        Sheet.DisposeOfMemoryAndZeroTotals;
        (* THE SESSION OBJECT'S STATION, REFRESHED ONCE before the pass
           stamps each row (log schema 10): StampOffContest asks it through
           LoggedQSOContest, which hands it over as it is, and the host-area
           rule reads the entrant. *)
        ActiveContest(Contest);
        end;
     LogSourceRewind;
     1:
     (* AND THE ROW'S OWN STATION, which it is scored by (stage 3). *)
     if not LogSourceNextWithRowId(RowId, RescoredRXData, RescoredMyFacts) then
        begin
        goto 4;
        end;
     RescoredBefore := RescoredRXData;
     Itemised := False;

     if RescoredRXData.ceRecordKind = rkQSO then
        begin
        if UpdAction = actSetClearDupesheetBit then
           begin
           RescoredRXData.ceClearDupeSheet := True;
           end;

        if UpdAction = actResetClearDupesheetBit then
           begin
           RescoredRXData.ceClearDupeSheet := False;
           end;

        (* THE RESCORE RE-STAMPS THE CONTEST'S RULE -- log schema 10.
           is_off_contest is derived and stored like qso_points, and this is
           where both are recomputed: a contest whose rule changed releases
           (or catches) an old QSO here and nowhere else. Every QSO row,
           deleted ones included, so an undelete finds it current. The
           operator's own flag (is_xqso) is never written. A changed stamp is
           a changed record, so the comparison below writes it back. *)
        if UpdAction = actRescore then
           begin
           StampOffContest(RescoredRXData);
           end;

        if (UpdAction = actRescore)                and
           (RescoredRXData.ceQSO_Deleted = False) then
           begin
           // Issue #750: X-QSO records stay in the log (for NIL protection
           // of the worked station) but are deliberately excluded from
           // every scoring artifact -- the rescore rebuilds the dupe
           // sheet, mult sheet, and totals from this loop, so skipping
           // X-QSO from the main scoring path makes them invisible to
           // dupe checking, mults, and totals.  We ALSO zero out the
           // record's own QSOPoints and ceDupe fields so the editable log
           // displays a consistent "0" in the Pts column for every
           // X-QSO record (matches DXLog.net's convention -- N1MM keeps
           // the historical points, but a consistent visual signal is
           // more useful at a glance).  The contact still exports to
           // ADIF and Cabrillo (with the `X-QSO:` prefix instead of `QSO:`).
           // Q51 (NY4I): "x-qso never counts as worked" -- no multiplier
           // either, so ClearXQSOScoring clears the stored flags too
           // (CONTEST_OWNERSHIP_DESIGN.md 8.2v). The deleted test was
           // written twice here; once now.
           (* THE STORED ANSWER, STAMPED JUST ABOVE (log schema 10): the
              operator's flag OR the contest's rule as it stands now. *)
           if StoredQSOIsXQSO(RescoredRXData) then
              begin
              ClearXQSOScoring(RescoredRXData);
              end
           else
              begin
              // Snapshot before rescore so we can report what (if anything) changed.
              beforeCountryID  := RescoredRXData.QTH.CountryID;
              beforePrefix     := RescoredRXData.Prefix;
              beforeDXQTH      := RescoredRXData.DXQTH;
              beforeDomMult    := RescoredRXData.DomesticMult;
              beforeDXMult     := RescoredRXData.DXMult;
              beforePrefixMult := RescoredRXData.PrefixMult;
              beforeZoneMult   := RescoredRXData.ZoneMult;
              beforeQSOPoints  := RescoredRXData.QSOPoints;
              beforeDupe       := RescoredRXData.ceDupe;
              beforeQTHPrefix  := RescoredRXData.QTH.Prefix;
              beforeQTHCountry := RescoredRXData.QTH.Country;
              beforeQTHZone    := RescoredRXData.QTH.Zone;

              (* NO EXCHANGE ID IS MINTED HERE (NY4I, 2026-10-14; open
                question F6 in docs/SQLITE_LOG_SCHEMA_PLAN.md section 9c).
                This pass gave a fresh GUID to every QSO whose id was empty,
                so the first rescore of any imported or migrated log
                rewrote every row -- 1,772 rows across the corpus -- and
                invented an identity no other program knew the contact by.
                A rescore recomputes SCORING; an id is not scoring. A QSO
                without one is reported by the validity check
                (uLogStore.LogStoreCheckExchangeIds) and left alone. *)
              (* BY ITS OWN RECORDED GRID -- log schema 3, stage 3 (D1). A row
                that recorded none is scored by the session's, as it always
                was, and counted for the line at the end of the pass. *)
              if RescoredMyFacts.Source = mfsNotCaptured then
                 begin
                 Inc(NotRecordedCount);
                 end;
              (* THE STORED MARK IS FROM AN EARLIER PASS: this row may be no dupe
                 now, and a dupe is credited no multiplier (issue 601). Marked
                 again below, where the flags are taken away. *)
              RescoredRXData.ceDupe := False;
              RecomputeQSOScoring(RescoredRXData, RescoredMyFacts);
              if (not tAllowDupeQSOs) and (RescoredRXData.ceClearDupeSheet = False)
                and VisibleLog.QSOIsADupe(RescoredRXData) then
                 begin
                 RescoredRXData.QSOPoints := 0;
                 RescoredRXData.ceDupe := True;
                 ClearMultiplierFlags(RescoredRXData);
                 end;

              // Report whenever actRescore actually mutated a record.  One line
              // per changed record makes silent rescore-induced corruption
              // (rover-call DX=G, mult-flag flip, points change, etc.) visible.
              if (beforeCountryID  <> RescoredRXData.QTH.CountryID) or
                 (beforePrefix     <> RescoredRXData.Prefix)        or
                 (beforeDXQTH      <> RescoredRXData.DXQTH)         or
                 (beforeDomMult    <> RescoredRXData.DomesticMult)  or
                 (beforeDXMult     <> RescoredRXData.DXMult)        or
                 (beforePrefixMult <> RescoredRXData.PrefixMult)    or
                 (beforeZoneMult   <> RescoredRXData.ZoneMult)      or
                 (beforeQSOPoints  <> RescoredRXData.QSOPoints)     or
                 (beforeDupe       <> RescoredRXData.ceDupe)        or
                 (beforeQTHPrefix  <> RescoredRXData.QTH.Prefix)    or
                 (beforeQTHCountry <> RescoredRXData.QTH.Country)   or
                 (beforeQTHZone    <> RescoredRXData.QTH.Zone) then
                 begin
                 Itemised := True;
                 logger.Info('[actRescore] %s [%d] changed: ' +
                    'CountryID [%s]->[%s] Prefix [%s]->[%s] DXQTH [%s]->[%s] ' +
                    'DomMult %s->%s DXMult %s->%s PrefixMult %s->%s ZoneMult %s->%s ' +
                    'QSOPoints %d->%d Dupe %s->%s ' +
                    'DXCCPrefix [%s]->[%s] DXCC %d->%d CQZone %d->%d',
                    [string(RescoredRXData.Callsign), QSOCounter,
                     string(beforeCountryID),  string(RescoredRXData.QTH.CountryID),
                     string(beforePrefix),     string(RescoredRXData.Prefix),
                     string(beforeDXQTH),      string(RescoredRXData.DXQTH),
                     BoolToStr(beforeDomMult,    True), BoolToStr(RescoredRXData.DomesticMult, True),
                     BoolToStr(beforeDXMult,     True), BoolToStr(RescoredRXData.DXMult,       True),
                     BoolToStr(beforePrefixMult, True), BoolToStr(RescoredRXData.PrefixMult,   True),
                     BoolToStr(beforeZoneMult,   True), BoolToStr(RescoredRXData.ZoneMult,     True),
                     beforeQSOPoints, RescoredRXData.QSOPoints,
                     BoolToStr(beforeDupe, True), BoolToStr(RescoredRXData.ceDupe, True),
                     string(beforeQTHPrefix),  string(RescoredRXData.QTH.Prefix),
                     beforeQTHCountry, RescoredRXData.QTH.Country,
                     beforeQTHZone,    RescoredRXData.QTH.Zone]);
                 end;

              Sheet.AddQSOToSheets(@RescoredRXData, False);
              AddQSOToDupeSheets(RescoredRXData, RescoredRXData.ceClearDupeSheet);
              end;
           end;

        if UpdAction = actClearMults then
           begin
           RescoredRXData.ceClearMultSheet := True;
           ClearMultiplierFlags(RescoredRXData);
           end;
        end;
     (* The mapping wrote back implicitly; this says so. Collected here and
       written below, once the cursor is closed. *)
     if not RescoredRXData.SameBytes(RescoredBefore) then
        begin
        Pending.Add(RowId, RescoredRXData);
        if Itemised then
           begin
           Inc(ItemisedCount);
           end
        else
           begin
           Inc(UnitemisedCount);
           end;
        end;

     inc(QSOCounter);
     if QSOCounter <> LogSize then
        begin
        goto 1;
        end;
     4:
     2:
     (* CLOSED BEFORE THE WRITE: the batch's opening commit would close the
       cursor anyway, and uLogRepository refuses to begin while it is open. *)
     LogSourceClose;

     (* A LOG THAT WAS NOT READ TO THE END IS NOT WRITTEN: the rows read so far
       would be saved from half a pass. -1 is a log that could not be counted. *)
     if QSOCounter <> LogSize then
        begin
        logger.Error('[tUpdateLog] action %d: %d of %d records could be read; ' +
           'nothing was written', [Ord(UpdAction), QSOCounter, LogSize]);
        end
     else if LogStoreUpdateQSOsByRowId(Pending) then
        begin
        Result := True;
        (* WHAT WAS WRITTEN, IN ONE LINE. The per-record line above itemises
          what scoring and the country lookup changed; a row can also be
          rewritten for a difference outside those fields, and without this
          nothing said so. Logged when nothing was rewritten too: "0 of N" is
          how an idempotent second rescore shows that it was one. "Given an
          exchange id" left this line with the minting (F6, 2026-10-14). *)
        if UpdAction = actRescore then
           begin
           logger.Info('[actRescore] %d of %d records rewritten in one ' +
              'transaction: %d itemised above, ' +
              '%d changed only in fields the per-record line does not itemise',
              [Pending.Count, QSOCounter, ItemisedCount, UnitemisedCount]);
           (* RULING A'S LINE, ONCE PER PASS: these rows recorded no station of
             their own (logged before log schema 3), so their distance and any
             other rule that reads our grid used this session's. *)
           if NotRecordedCount > 0 then
              begin
              logger.Info('[actRescore] %d of %d QSOs recorded no station of ' +
                 'their own (logged before log schema 3) and were scored by this ' +
                 'session''s grid', [NotRecordedCount, QSOCounter]);
              end;
           end
        else
           begin
           logger.Info('[tUpdateLog] action %d: %d of %d records rewritten in ' +
              'one transaction', [Ord(UpdAction), Pending.Count, QSOCounter]);
           end;
        end;
  finally
     (* Again on the way out of an exception, which skipped the close above.
       Closing twice is harmless: the second finds no cursor. *)
     LogSourceClose;
     Pending.Free;
  end;

  if UpdAction = actRescore then
     begin
     Sheet.SetUpRemainingMultiplierArrays;
     Sheet.SaveRestartFile;
     // LoadingInLogFile := False;
     end;
end;

(* THE BINARY .TRW FILE ROUTINES ARE GONE (OpenLogFile, CloseLogFile,
  ReadLogFile, tSetFilePointer, ReadVersionBlock and the LogHandle global;
  issue 385, 2026-11-26). Every log read and write goes through the SQLite
  store; a .TRW is only ever IMPORTED, by uLogImport's own reader. *)

(* THE B4 LIST AND THE LOG SHARE ONE RECTANGLE, so showing either hides the
  other. Both are LCL grids now -- see TR4WPreviousDupesShow, which owns the
  swap. This held two window handles in an array indexed by the boolean, and
  one of them was never assigned. *)
procedure ShowPreviousDupeQSOsWnd(show: boolean);
begin
  tPreviousDupeQSOsShowed := show;
  TR4WPreviousDupesShow(show);
end;

procedure TryPutSpaceinExchangeWindow;
var
  Selection: TSelection;
begin
  Selection.StartPos := EntrySelStart(TR4WExchangeEdit);
  Selection.EndPos   := Selection.StartPos + EntrySelLength(TR4WExchangeEdit);

  if Selection.StartPos = Selection.EndPos then
    if Selection.StartPos = length(ExchangeWindowString) then
      if (Selection.StartPos = 0) or
        (ExchangeWindowString[length(ExchangeWindowString)] <> ' ') then
         begin
         QueueAppendSpaceToExchange;
         end;

end;

procedure ShowInformation;
var
  // TempMode : ModeType;
  // TempBand : BandType;
  Index: integer;
  QSOs: integer;
begin

  DisplayCountryName(CallWindowString);

  DisplayBeamHeading(CallWindowString, '');

  tCallWindowStringIsDupe := VisibleLog.CallIsADupe(CallWindowString,
    ActiveBand, ActiveMode);
  DispalayB4(integer(tCallWindowStringIsDupe));

  if not CallsignsList.FindCallsign(CallWindowString, Index) then
     begin
     Exit;
     end;
  QSOs := CallsignsList.GetQSOs(Index);
  DisplayQSOsWithThisStation(QSOs);
end;

procedure QuickQSLProcedure(Key: Char);
begin
  if CallWindowString = '' then
     begin
     Exit;
     end;

  // if (Key = Settings.Message.QuickQslKey1) or (Key = Settings.Message.QuickQslKey2) then
  begin
    if ParametersOkay(CallWindowString, ExchangeWindowString, ActiveBand,
      ActiveMode, ActiveRadioPtr.LastDisplayedFreq, ReceivedData) then
      // if ProcessExchange(ExchangeWindowString, ReceivedData) then

       begin
       if Settings.Message.Enable then
          begin

          SendCorrectCallIfNeeded;
          if Key = Settings.Message.QuickQslKey1 then
             begin
             if ActiveMode = Phone then
                begin
                SendCrypticMessage(UTF8Encode(Settings.Messages.QuickQslSsb))
                end
             else
                begin
                SendCrypticMessage(UTF8Encode(OtherMessageToSend(omkQuickQsl, ActiveMode)));
                end;
             end;
          if Key = Settings.Message.QuickQslKey2 then
             begin
             SendCrypticMessage(UTF8Encode(Settings.Messages.QuickQslCw2));
             end;
          end;
       TryLogContact;
       end;
  end;
end;

procedure StartSendingNow(FromKeyBoard: boolean);
begin

  if Settings.Cw.AutoSendCharacterCount > EntrySelStart(TR4WCallEdit) then
     begin
     Exit;
     end;

  if not CheckPTTLockout then
    if (CallWindowString <> '') then
      if not CallAlreadySent then
        if (ActiveMode = CW) then
          if (OpMode = CQOpMode) then
            if (EditingCallsignSent = False) then
              if (not StringIsAllNumbersOrDecimal(CallWindowString)) then
                // if StringHasNumber(CallWindowString) then
                if not (CallWindowString[1] = '\') then
                   begin
                   if not FromKeyBoard then
                     if StringHas(CallWindowString, '/') then
                        begin
                        Exit;
                        end;
                   CallWindowKeyDownProc(Ord(Settings.Cw.StartSendingNowKey));
                   end;
end;

(* CLEAR THE LOG -- WHICH IS THE DATABASE, AND WAS NOT BEING CLEARED AT ALL.

  THIS WAS BROKEN. The body truncated the binary .TRW and never touched SQLite.
  Since B4 every read comes from the database, so "Clear Log" emptied a file
  nothing reads, left every QSO in the actual log, and then LoadinLog put them
  all straight back. Found 2026-09-08 while scoping the store cut.

  TWO DECISIONS, BOTH NY4I's (2026-09-08):

  DELETE THE ROWS, DO NOT RECREATE THE FILE. The contest row carries the
  contest type, the operator's call and the entry declaration, and the settings
  live beside it. Recreating the database would take those with the QSOs, so
  "clear the log" would quietly mean "set the whole station up again" -- which
  is not what the operator pressing it means.

  ~~RENAME THE .TRW, DO NOT TRUNCATE IT~~ -- SUPERSEDED 2026-10-23. NY4I:
  "the TRW file should be a relic we do not touch anymore." Clear Log neither
  renames, truncates nor backs up the .TRW. Leaving it is safe: uLogStore
  imports a .TRW only when the .db does not exist, and a clear keeps the .db. *)
procedure ClearLog;
var
   (* THE TIMING OF A CLEAR (diagnostics only). A clear runs on the main
     thread and logged nothing on success, so a slow one showed in tr4w.log as
     a silent gap with no way to tell which step it was. GetTickCount64: the
     RTL's monotonic millisecond clock, as GetCPU uses. Int64 so Format's %d
     takes the values directly. *)
   startTick: QWord;
   stepTick: QWord;
   backupMs: Int64;
   backupPath: string;
   backupReport: string;
   clearMs: Int64;
   resetMs: Int64;
   loadMs: Int64;
   stationsMs: Int64;
   statusMs: Int64;
   (* AnsiString, built with Format: in FPC 3.2.2 both Format and IntToStr
     answer an AnsiString, so a string here adds an implicit conversion
     (measured: the build warned on each spelling that used one). *)
   stationsText: AnsiString;
   clearedRecords: integer;

   function MsSince(aTick: QWord): Int64;
   begin
      Result := Int64(GetTickCount64 - aTick);
   end;

begin
  startTick := GetTickCount64;
  (* The count is the running total the loader and every append keep; it
    covers every record kind (QSOs, QTCs, notes), which is what DELETE FROM
    qso removes. Read from memory, so it costs no query. *)
  clearedRecords := tRestartInfo.riTotalRecordsInLog;
  logger.Info('[ClearLog] started: clearing %d log records', [clearedRecords]);

  (* A VERIFIED SQLITE BACKUP FIRST, AND NO CLEAR WITHOUT ONE (2026-10-23).
    D7 called ReplaceLogByServerLog(False) here, which copied the .TRW to
    LOGBACKUP_nnn.TRW; the .TRW is import-only now, so that call copied
    nothing (with no .TRW its copy failed for all 1000 slots) and it is gone.
    What replaces it is the store's own verified snapshot of the SQLite log
    (LogStoreBackup: staged, integrity-checked by a second open and only
    after that published), written to uAppPaths.BackupDir -- the local
    backup folder under the settings, NOT beside the log, where the Open
    dialog listed it as a contest (issue #98 step 1, 2026-10-24) -- and named
    by LogStoreClearBackupFileName. A folder that cannot be made is a failed
    backup like any other. It runs here, synchronously, and the delete
    follows with no message pumped in between. The .TRW
    is not read, copied or named -- NY4I: "you can backup the sqlite file but
    the TRW file should be a relic we do not touch anymore."

    IF THE BACKUP FAILS NOTHING IS CLEARED, and the operator is TOLD, in the
    warning dialog the import's failure report uses: they have just confirmed
    a destructive action, so a line in the quick-command window alone could
    be missed and they would believe the log was empty. *)
  stepTick := GetTickCount64;
  if not LogStoreBackupBeforeClear(BackupDir, backupPath, backupReport) then
     begin
     logger.Error('[ClearLog] not cleared: the backup before clearing failed -- %s '
                  + '(after %d ms)', [backupReport, MsSince(startTick)]);
     QuickDisplay('Clear Log FAILED -- the log was NOT cleared');
     showwarning('The log was NOT cleared, because the backup that is taken '
                 + 'before clearing it failed:' + LineEnding + LineEnding
                 + backupReport);
     Exit;
     end;
  backupMs := MsSince(stepTick);
  logger.Info('[ClearLog] backed up to %s in %d ms', [backupPath, backupMs]);

  (* THE LOG ITSELF. If this fails the store has disabled itself and said so;
    carrying on would clear the display over a log that is still full, so the
    binary file is left alone too and the operator sees an unchanged log. *)
  stepTick := GetTickCount64;
  if not LogStoreClearAllQSOs then
     begin
     clearMs := MsSince(stepTick);
     logger.Error('[ClearLog] the contest log could not be emptied -- nothing '
                  + 'has been changed. See the errors above. Failed after %d ms.',
                  [MsSince(startTick)]);
     Exit;
     end;
  clearMs := MsSince(stepTick);
  (* A resend or restock still going names rows that are gone. (qso.id is
    AUTOINCREMENT, so no later QSO could be taken for one of them; each would
    be skipped with a warning.) *)
  NetForgetOutbox;

  stepTick := GetTickCount64;
  FillChar(tRestartInfo, SizeOf(tRestartInfo), 0);
  resetMs := MsSince(stepTick);

  (* THE .TRW IS NOT TOUCHED. NY4I, 2026-10-23: "the TRW file should be a
    relic we do not touch anymore." It is import-only; clearing the log is a
    database operation and leaves that file exactly as it is. *)

  stepTick := GetTickCount64;
  LoadinLog;
  loadMs := MsSince(stepTick);

  stationsText := 'no Stations window';
  if tr4w_WindowsArray[tw_STATIONS_INDEX].WndForm <> nil then
     begin
     // Was LVM_DELETEALLITEMS on wh[mweStations].  The rows are a model now, so
     // emptying the control alone would leave the model holding every callsign
     // and the two halves out of step for the rest of the contest.
     stepTick := GetTickCount64;
     ClearStationsColumn;
     FillStationsColumn;
     stationsMs := MsSince(stepTick);
     stationsText := Format('%d ms', [stationsMs]);
     end;

  stepTick := GetTickCount64;
  SendStationStatus(sstQSOs);
  statusMs := MsSince(stepTick);

  logger.Info('[ClearLog] finished: cleared %d log records in %d ms (backup '
              + '%d ms, clear %d ms, restart reset %d ms, reload %d ms, '
              + 'stations %s, station status %d ms)',
              [clearedRecords, MsSince(startTick), backupMs, clearMs, resetMs,
               loadMs, stationsText, statusMs]);
end;
{
procedure GetLogColumnsWidth;
var
 col : LogColumnsType;
begin
// for col := logColBand to logColDummy do
// tRestartInfo.riColumnsWidthArray[col] := Windows.SendMessage(_NewELogWindow, LVM_GETCOLUMNWIDTH, integer(col), 0);
end;

procedure SetLogColumnsWidth;
var
 col : LogColumnsType;
begin

// if tRestartInfo.riColumnsWidthArray[logColBand] < 1 then Exit;
// for col := logColBand to logColDummy do
// Windows.SendMessage(
// _NewELogWindow,
// LVM_SETCOLUMNWIDTH,
// integer(col),
// tRestartInfo.riColumnsWidthArray[col]);

end;
}

(* MakeTestLog WAS DELETED HERE (2026-09-08). It wrote 30,000 random QSOs
  into a hardcoded C:	est.trw with sWriteFile -- a developer scratch routine
  that no code called, declared in the interface, and the last thing in this
  unit that WROTE a binary log.

  It goes with the store decision (NY4I, 2026-09-08): the log is SQLite, and
  the only binary capability worth keeping is IMPORT on Windows. A generator
  for a format nothing writes any more has no reader to serve -- and its
  hardcoded drive letter would not have run anywhere but one machine in any
  case. *)

procedure CompleteCallsign;
var
  MaskPos: integer;
  MaskInserted: boolean;
  (* BUILT NATIVELY AND NARROWED ONCE, at the call below.  The mask is a
    property on the settings model now, so it is a native string; reading it
    into a local also means the two guards and the loop cannot see different
    values. *)
  mask: string;
  built: string;
  TempCallsign: CallString;
begin
  mask := Settings.CallWindow.CompleteCallsignMask;
  if mask = '' then
     begin
     Exit;
     end;
  if pos('*', mask) = 0 then
     begin
     Exit;
     end;
  MaskInserted := False;
  built := '';
  for MaskPos := 1 to length(mask) do
     begin
     if mask[MaskPos] <> '*' then
        begin
        built := built + mask[MaskPos];
        end
     else
        begin
        if MaskInserted = False then
           begin
           built := built + string(CallWindowString);
           end;
        MaskInserted := True;
        end;
     end;
  (* ASSIGNED, NOT CAST.  A ShortString typecast of a long string
    reinterprets its POINTER; the assignment converts and truncates, which
    is what is wanted at this boundary. *)
  TempCallsign := UTF8Encode(built);
  PutCallToCallWindow(TempCallsign);
end;

{
function TryToCheckTheLatestVersion: boolean;
begin
 Result := False;
 tGetSystemTime;

 if UTC.wYear * 12 * 30 + UTC.wMonth * 30 + UTC.wDay >= EXPIREDDAY then
 if YesOrNo(
 TC_THISVERSION +
 TR4W_CURRENTVERSION +
 TC_WASBUILDIN +
 TR4W_CURRENTVERSIONDATE +
}

{$IFDEF LANG_ENG}
// ')' +
{$ENDIF}
{
 '.' +
 #13 +
 TC_DOYOUWANTTOCHECKTHELATESTVERSION
 ) = IDYES then
 begin
 OpenURL(TR4W_DOWNLOAD_LINK);
 Result := True;
 end;

end;
}

(* THE CLOCK COMES FROM THE RTL, NOT FROM WINDOWS (2026-09-08).

  Both of these read Windows.GetSystemTime into the VC global UTC. TF already
  had the portable equivalent written FOR THIS -- FillSystemTimeUTC, added
  2026-09-05, which decodes LocalTimeToUniversal into the SAME SYSTEMTIME
  record VC declares on every platform, so nothing downstream changes.

  ONE FIELD IS NOT A STRAIGHT COPY and it is the reason to use the helper
  rather than repeat the four lines here: Win32's wDayOfWeek is 0-based and
  SysUtils.DayOfWeek is 1-based. FillSystemTimeUTC carries the -1. Getting it
  wrong would be invisible until something indexed a day-name array, which
  tree.GetDayString does. *)
procedure tGetSystemTime;
begin
  if not Settings.Operating.HandLogMode then
     begin
     TF.FillSystemTimeUTC(UTC);
     end;
{$IF tDebugMode}
  // inc(GetSystemTimeCounter);
  // Windows.SetWindowTextA(tr4whandle, inttopchar(GetSystemTimeCounter));
{$IFEND}
end;

procedure ReadUTCClock(out aReading: SYSTEMTIME);
begin
  if Settings.Operating.HandLogMode then
     begin
     aReading := UTC;
     end
  else
     begin
     TF.FillSystemTimeUTC(aReading);   (* see tGetSystemTime *)
     end;
end;

(* THE THREE CLOCK PANELS COME FROM ONE READING (issue 413). They were painted
  by three getters that each read the clock again, and the tick painted the
  date only on a tick that read second 0 of minute 0 -- so a missed tick left
  yesterday's date up for an hour or a day. Now every call paints all three
  from the same reading; an unchanged caption is not rewritten (TControl.SetText
  exits on equal text). *)
function ShowUTCClock: SYSTEMTIME;
var
  qsoTime: TQSOTime;
begin
  ReadUTCClock(Result);
  (* The global is still refreshed here, once a second: ShowTourDuration, the
    Beacons window and the score XML read it without reading the clock. *)
  if not Settings.Operating.HandLogMode then
     begin
     UTC := Result;
     end;
  SystemTimeToQSOTime(Result, qsoTime);
  TR4WMainForm.pnlClock.Caption := LclText(uFreqTimeFormat.FormatHourMinute(Result.wHour, Result.wMinute));
  TR4WMainForm.pnlFullTime.Caption := LclText(uFreqTimeFormat.FormatFullTime(Result.wHour, Result.wMinute,
                                         Result.wSecond, Result.wMilliseconds, False));
  TR4WMainForm.pnlDate.Caption := LclText(tGetDateFormat(qsoTime));
end;

procedure StampLocalLogRecord(var CE: ContestExchange);
begin
  CE.ceQSOID1 := STARTTIMEOFTHETR4W;
  (* UNIQUE WITHIN THIS RUN, not just a tick: the QTC loops that call this make
    several records inside one clock step while the link is down, and two with
    one (ceQSOID1, ceQSOID2) pair would be taken for the same QSO by the servers
    and the other stations. See uNetResend.NextQsoSequence. *)
  CE.ceQSOID2 := NextQsoSequence(Cardinal(GetTickCount64));
  CE.ceComputerID := Settings.Computer.Id;
  CE.ceContest := Contest;
  CE.Band := ActiveBand;
  CE.Mode := ActiveMode;
  FillMissingSubmode(ContestIdentity(Contest), CE);
  tGetQSOSystemTime(CE.tSysTime);
  LogStoreStampOperator(CE);
  (* THE YEAR THIS STATION SENT travels with the QSO (issue 300, protocol 4). *)
  StampSessionSentYear(ContestIdentity(Contest), CE);
  (* NOT SENT YET, and the log is told so: the flag is set when the server's
    reply says it holds the QSO (uNet.SettleServerProgress), never because it
    was merely posted or written. *)
  CE.ceSendToServer := False;
  CE.ceNeedSendToServerAE := False;
end;

(* A COMMITTED RECORD TO THE NETWORK. False when it was not posted, and the
  row is then owed to the server (tUSQ). *)
function PublishCommittedRecord(const CE: ContestExchange): boolean;
begin
  Result := SendRecordToServer(NET_WIRE_QSO_ID, CE);
  if not Result then
     begin
     inc(tUSQ);
     end;
end;

function AddRecordToLogAndSendToNetwork(var CE: ContestExchange): boolean;
begin
  StampLocalLogRecord(CE);

  (* COMMIT FIRST, THEN SEND (issue 347, NY4I 2026-11-21: "Notes and QTC
    records commit first, then send"). The record reaches the network only
    after tAddQSOToLog has returned True, and True means COMMITTED, so a
    multi-op peer can no longer hold a note or QTC record this station failed
    to keep. A refused record sends nothing: its ceQSOID2 is simply never
    used, and no row exists to owe the server (so tUSQ is not counted).

    THE RESULT IS THE NETWORK'S ANSWER, not the log's, which is what the name
    of this routine says, and it is False for a refused record (nothing was
    posted). Both matter and they fail independently: a station off the
    network still logs (committed, posted nowhere: Result False and tUSQ
    counted, as before), and a station that cannot log must not be told it
    did. The log failure is reported HERE rather than folded into Result; the
    two callers use Result only to pace their sends (a Sleep after a packet
    was posted), so a refused record rightly skips the pause.

    The packet is the same record, the same bytes, later; tAddQSOToLog takes
    the record by value and changes nothing in CE. *)
  Result := False;
  if tAddQSOToLog(CE) then
     begin
     Result := PublishCommittedRecord(CE);
     end
  else
     begin
     logger.Error('[Log] %s did NOT commit to the contest log; it was not '
                  + 'sent to the network', [CE.Callsign]);
     end;
end;

{ THE CALL-FIELD FLASH.

  WHAT THIS FIXES.  It hid the call field, slept 100 ms, and showed it again
  -- the sleep being on the MAIN THREAD.  (Written as prose, not as the
  original three statements, so that a grep for call sites or for sleeps does
  not find this comment and count it as code.)  Its one call site (ReturnInCQOpMode, the
  operator pressing Enter in CQ mode with Settings.AutoDupe.EnableCq set) is commented
  out, so it never ran and nothing froze; uncommenting it as written would have
  frozen the UI for 100 ms on EVERY auto-dupe, at the exact moment the operator
  is typing.  A latent hazard is worth fixing when it is found rather than
  leaving armed for whoever removes the comment (NY4I, 2026-08-23).

  IT ALSO STOPS HIDING THE FIELD.  Hiding and re-showing a focused edit can move
  the caret, which mid-callsign is worse than not flashing at all.  A background
  colour says the same thing and touches nothing the operator is using.

  trAlert from TR4W's own palette rather than a colour invented here -- this
  fires on a DUPE, which is what that entry is for.  The resting colour is read
  at the start rather than assumed, so a theme change cannot leave the field
  stuck on a hardcoded "normal".

  It is the FIRST of the four flashers done the right way: TR4WCallEdit is a
  real LCL TEdit, so it has a .Color.  The quick-display and intercom flashers
  still toggle Enabled and Selected because their targets are still raw Win32
  windows -- see uFlasher. }
var
  gCallFieldFlasher: TFlasher = nil;
  gCallFieldRestColor: TColor = clWindow;

function CallFieldFlasher: TFlasher;
begin
  if gCallFieldFlasher = nil then
     begin
     gCallFieldFlasher := TFlasher.Create;
     end;
  Result := gCallFieldFlasher;
end;

procedure CallFieldFlashPhase(const aOn: boolean);
begin
  if TR4WCallEdit = nil then
     begin
     Exit;
     end;

  if aOn then
     begin
     TR4WCallEdit.Color := gCallFieldRestColor;
     end
  else
     begin
     TR4WCallEdit.Color := DrawnFill(trAlert);
     end;
end;

procedure FlashCallWindow;
begin
  if TR4WCallEdit = nil then
     begin
     Exit;
     end;

  // Read the resting colour now, not at unit load: it is whatever the field
  // actually is when the flash starts.
  gCallFieldRestColor := TR4WCallEdit.Color;

  // Two phases at 100 ms -- one dark, one back to normal, the same beat the
  // hide/Sleep/show had.  The flasher always lands on the resting state, so an
  // interrupted flash cannot leave the field coloured.
  CallFieldFlasher.Start(@CallFieldFlashPhase, 2, 100);
end;

procedure ProcessCommandLine;

begin
  {
  p := GetCommandLine;
  ShowMessage(p);
  l := Windows.lstrlen(p);

  for i := 0 to l - 4 do
  begin
  // Issue #997: asm pointer arith -> Pascal (p := p + i, preserved exactly).
  p := Pointer(Cardinal(p) + Cardinal(i));
  if PInteger(p)^ = 0 then sm;
  end;
  }
end;

procedure PutCallToCallWindow(Call: CallString);
begin
  logger.debug('[PutCallToCallWindow] Putting %s into main call window',
    [Call]);
  if call = Settings.My.Call then
     begin
     logger.debug('[PutCallToCallWindow] Exiting early because call (%s) = Settings.My.Call (%s)', [call, Settings.My.Call]);
     exit; // n4af issue 158
     end;
  logger.debug('Putting "%s" into the call field', [Call]);

  { THE DECISION IS ABOVE, THE FIELD WRITE IS BELOW, AND ONLY THE WRITE HAS A
    THREAD REQUIREMENT.  The Settings.My.Call check is arithmetic on a string and is
    correct on any thread; touching a TEdit is not.

    THE WSJT-X UDP LISTENER GETS HERE.  Measured, not supposed -- tr4w.log,
    2026-08-29 23:05, thread 23196 (the Indy UDP reader) reaching ENTRYTEXT and
    SETENTRYSEL by this path while WSJT-X called TI1T.  The entry-field guard
    reported it and then, unlike the ELEMENT guard, carried on: ControlUsable
    logs and returns, it does not defer.  So the assignments really did run on
    the listener thread.

    THAT IS ALSO WHY THIS IS ONE DEFERRED OPERATION AND NOT TWO DEFERRED
    ACCESSORS.  The caret goes to the END of the text, so the selection depends
    on the write having already landed; deferring SetEntryText and SetEntrySel
    separately would measure the length of text that was not there yet.

    Main-thread callers -- the other nine, all keyboard paths -- are unchanged
    and still synchronous. }
  if not OnMainThread then
     begin
     QueuePutCallToCallField(string(Call));
     Exit;
     end;

  SetEntryText(TR4WCallEdit, string(Call));
  SetEntrySel(TR4WCallEdit, Length(EntryText(TR4WCallEdit)), 0);
end;

procedure SetColumnsWidth;
const
  (* THE COLUMNS THIS ROUTINE HAS ALWAYS WRITTEN -- every column but
    LOG_COLUMNS_ALWAYS_SHOWN (never written: VC's initialiser enables them,
    and every contest's LogColumns holds all of them -- pinned by
    uTestLogColumnsStated) and QTC (the operator's preference, below) --
    except Pts, which follows the contest's HasQSOPoints (below). PWR
    and FOC# are both here: a contest states the one it shows, and the other
    is left out of its set -- the False VC starts it with. *)
  CONTEST_DECIDED_COLUMNS = [logColRSTSent,
                             logColRSTReceived,
                             logColNumberReceive,
                             logColDXMult,
                             logColZoneMult,
                             logColPrefixMult,
                             logColPrecedence,
                             logColCheck,
                             logColName,
                             logColClass,
                             logColState,
                             logColQTH,
                             logColITURegion,
                             logColAge,
                             logColChapter,
                             logColPower,
                             logColFOC,
                             logColMemberNumber,
                             logColKids];
var
  i: integer;
  TempColumn: LogColumnsType;
  contestColumns: TLogColumnSet;
begin
  (* THE CONTEST STATES WHICH COLUMNS IT SHOWS -- TContestBase.LogColumns,
    docs/LOG_COLUMNS_DESIGN.md (NY4I, 2026-12-15: "there are no defaults in
    the log grid except callsign and whatever the domestic multiplier is").
    Asked of ActiveContest, which carries the station: a set may depend on
    it. nil (no contest) is LOG_COLUMNS_ALWAYS_SHOWN. A contest that states
    nothing RAISES EContestNotStated here, on purpose: there is no default
    to fall back to. *)
  contestColumns := ContestLogColumns(ActiveContest(Contest));
  for TempColumn := Low(LogColumnsType) to High(LogColumnsType) do
     begin
     if TempColumn in CONTEST_DECIDED_COLUMNS then
        begin
        ColumnsArray[TempColumn].Enable := TempColumn in contestColumns;
        end;
     end;

  (* QTC follows the operator's QTC ENABLE, not the contest -- see
    TContestBase.LogColumns. *)
  ColumnsArray[logColQTC].Enable := Settings.Qtc.Enable;

  (* Pts IS IN LOG_COLUMNS_ALWAYS_SHOWN BUT IS WRITTEN HERE, BOTH WAYS: it
    follows the contest's HasQSOPoints, which ContestLogColumns applies (POTA
    has none, NY4I 2026-12-22). Both ways, so leaving POTA for a contest with
    points turns it back on. *)
  ColumnsArray[logColPoints].Enable := logColPoints in contestColumns;

  i := -1;
  for TempColumn := logColBand to High(LogColumnsType) {Pred(logColDummy)} do
    if ColumnsArray[TempColumn].Enable then
       begin
       inc(i);
       ColumnsArray[TempColumn].pos := i;
       end;
end;


procedure ExecuteConfigurationFile(const f: AnsiString);
var
  FirstCommand: boolean;

begin
  RunningConfigFile := True;
  ClearDupeSheetCommandGiven := False;
  FirstCommand := False;
  if SysUtils.FileExists(f) then
     begin
     LoadInSeparateConfigFile(f, FirstCommand, UTF8Encode(Settings.My.Call));
     end;
  if ClearDupeSheetCommandGiven then
     begin
     tClearDupesheet;
     end;
  RunningConfigFile := False;

end;

// The custom memory manager that used to live here (NewGetMem / NewFreeMem /
// NewReallocMem / NewMemMgr / SetNewMemMgr) is DELETED.  It was never installed
// in any build we ship -- SetNewMemMgr was called only under {$IF tDebugMode},
// and tDebugMode is False -- and it was unsound in three separate ways:
//
//   - Each hook opened with `add esp,12 / pop PreviousProcAddress / sub esp,16`
//     to reach up the stack for the caller's return address.  That assumed the
//     exact frame layout the Delphi 7 compiler produced.  D12 guarantees no
//     such thing, and the functions also carried a try/except, whose SEH
//     registration record lives on the very stack being indexed by hand.
//   - The except handler called wsprintfA and showwarning FROM INSIDE A GetMem
//     callback that had fired because an allocation just failed -- re-entering
//     the allocator in order to report the allocator.
//   - It was inconsistent: NewReallocMem had none of the address capture, so
//     the three hooks did not behave alike.
//
// What it bought was a diagnostic code in a message box. What it cost was six
// blocks of x86-32 assembly that cannot assemble on a 64-bit compiler.
// If allocation-failure diagnostics are wanted again, the supported route is
// System.GetMemoryManager/SetMemoryManagerEx with ReturnAddress, not hand
// arithmetic on ESP.

(* THE LOG PANE'S HEIGHT FOR aRows ROWS at the current scale -- see
  uMainLayout.LogHeightForRows, which is the arithmetic. *)
function MainLogHeightForRows(const aRows: integer): integer;
begin
  Result := LogHeightForRows(aRows, ws);
end;

(* CheckEditableWindowHeight IS DELETED (2026-11-21). It set the log to the
  bounds CreateTR4WEditableLog had just given it, and until that morning
  SHOW GRIDLINES reached it at run time and snapped a log the operator had
  dragged taller back to the layout height. LayOutMainWindow owns the log's
  bounds now; after the first layout the window's height does. *)

(* ONE CALL-WINDOW COMMAND, FROM THE CALL WINDOW OR FROM TOOLS -> COMMANDS
  (issue 87 step 0). aCommand is the whole text: the call window passes what
  was typed, a menu item its own command word. True when aCommand was a
  command (the call window then clears itself).

  THE ARMS ARE NAMED MENU IDS, found by uMenu.CallWindowCommandMenuId, not
  positions in a word list: the AnsiIndexText list this replaced numbered its
  arms 0..14, and an insertion renumbered them and fired the wrong command. *)
function CheckCommandInCallsignWindow(const aCommand: string): boolean;
begin
  Result := true;
  case CallWindowCommandMenuId(aCommand) of
    menu_cmd_adif: ProcessMenu(menu_adif);
    menu_cmd_cab: ProcessMenu(menu_cabrillo);
    menu_cmd_cmd: RunWindowsUtility('cmd.exe');
    menu_cmd_col: ProcessMenu(menu_colors);
    menu_cmd_cwoff:
      (* CW ON AND OFF HAVE ONE OWNER, LogCW.SetCWState (issue 324): these two
        arms were a copy of it that had drifted. What stays here is only what
        is the call window's own -- CWOFF does nothing when CW is already off,
        and each arm says what it did. *)
      begin
      if CWEnabled then
         begin
         SetCWState(False, False);
         QuickDisplay(TC_CWOFF);
         end;
      end;
    menu_cmd_cwon:
      begin
      SetCWState(True, False);
      QuickDisplay(SCallWindowCWOn);
      end;
    menu_cmd_exit: ProcessMenu(menu_exit);
    menu_cmd_note: ProcessMenu(menu_ctrl_note);
    menu_cmd_opon: ProcessMenu(menu_login);
    menu_cmd_score: SendScoreToUDP;
    menu_cmd_sum: ProcessMenu(menu_summary);
    menu_cmd_udp: SendFullLogToUDP;
    menu_cmd_wcy: SendViaTelnetSocket('SH/WCY');
    menu_cmd_wwv: SendViaTelnetSocket('SH/WWV');
    menu_cmd_pref: ShowPreferences;
    (* A BARE WORD, AS NY4I RULED: the dialog takes the places (issues 133
      and 87). *)
    menu_cmd_rover:
      begin
      ShowRoverDialog;
      end;
  else
    Result := false; // False result does not clear call window
  end; // case
  Exit;

end;

procedure ClearMultSheet_CtrlC;
begin
  tInputDialogWarning := True;
  if QuickEditResponse(TC_CLEARMULTTOCLEARMULTSHEET, 9) = 'CLEARMULT' then
     begin
     tClearMultSheet;
     end;
end;

procedure tClearMultSheet;
begin
  tUpdateLog(actClearMults);
  LoadinLog;
  QuickDisplay(TC_MULTSHEETCLEARED);
end;

(* BAND CHANGES IN THE CURRENT HOUR, FROM THE DATABASE (2026-09-08, NY4I).

  It walks the log BACKWARDS from the newest QSO and stops at the first one
  from an earlier hour, counting how many times the band changed on the way.
  That is a question about QSOs, and LogSource answers it -- the SQLite log has
  been the read source since step B4, so this routine was the odd one out,
  opening the .TRW by handle and seeking in it by hand.

  THE OLD LOOP BOUND WAS WRONG, and this is the part worth keeping:

      TempFileSize := (Windows.GetFileSize(LogHandle, nil) div 256) * -1;

  A hardcoded 256 for the record size, while the SEEK on the next line used
  SizeOf(ContestExchange). Those disagree: uTestLogRepository measures both
  SizeOf(ContestExchange) and SizeOfTLogHeader at 376 BYTES. So the bound was
  about 1.47x the record count and it also counted the header, and a log whose
  records were ALL in the current hour would keep seeking past the start of the
  file. It survived because the `goto 2` normally fires within a few records --
  the first QSO from a previous hour ends the walk -- so the bad bound was only
  reachable early in a contest or on a small log.

  LogSourceRecordCount is the count of RECORDS. No header arithmetic, no
  hardcoded size, and the walk cannot run off the front.

  THE CONTROL FLOW IS THE SAME, with the three labels named for what they did:
    goto 2  -> Break     a QSO from an earlier hour: the walk is finished
    goto 3  -> Continue  skip this QSO's band, keep walking
    goto 1  -> the loop

  TempRXData is still the global GoodLookingQSO reads, so that predicate and
  everything downstream of it are untouched. *)
procedure ReCalculateHourDisplay;
var
  offsetFromEnd: Int64;
  recordCount: Int64;
  TempBand: BandType;
  TempHour: Byte;
begin
  TempBand := NoBand;
  tGetSystemTime;
  TempHour := UTC.wHour;
  tThisHourBandChanges := 0;

  recordCount := LogSourceRecordCount;
  if recordCount <= 0 then
     begin
     DisplayHour;
     Exit;
     end;

  (* A while, not a for: FPC will not take an Int64 loop counter, and the
    record count is genuinely Int64 -- LogSourceRecordCount answers -1 when it
    cannot read, which the guard above has already excluded. *)
  offsetFromEnd := 0;
  while offsetFromEnd < recordCount do
     begin
     (* THE INCREMENT IS AT THE TOP, and it has to be: there are two Continues
       below, and in a while loop Continue jumps straight to the test. With the
       increment at the bottom the first skipped QSO would spin forever.

       offsetFromEnd = 1 is the LAST record, which is where the backwards walk
       starts -- the old code's FilePointer := -1. *)
     inc(offsetFromEnd);
     if not LogSourceReadFromEnd(offsetFromEnd, TempRXData) then
        begin
        Break;
        end;

     if not GoodLookingQSO then
        begin
        Continue;
        end;

     if TempHour <> TempRXData.tSysTime.qtHour then
        begin
        Break;
        end;

     if tThisHourPreviousBand = NoBand then
        begin
        tThisHourPreviousBand := TempRXData.Band;
        end;

     if TempBand <> TempRXData.Band then
        begin
        if (Settings.MainWindow.HourDisplay = BandChangesThisComputer) and
           (TempRXData.ceComputerID <> Settings.Computer.Id) then
           begin
           Continue;
           end;

        if TempBand <> NoBand then
           begin
           inc(tThisHourBandChanges);
           end;

        TempBand := TempRXData.Band;
        end;
     end;

  DisplayHour;
end;

procedure SetRemMultsColumnWidth;
var
  Width: integer;
  frm: TfrmRemMults;
 // DomWidth: integer;

begin
  // 4.71.2 attempt to allow longer column width for long DOM MULTS by setting SHOW DOMESTIC MULTIPLIER NAME to TRUE
  // FillChar(RemMultsColumnWidthArray, sizeof(RemMultsColumnWidthArray), 0);

  if (Settings.RemainingMults.ShowDomesticName) or (DoingPrefixMults) then
     begin
     Width := PREFIXCOLUMNWIDTH
     end
  else
     begin
     Width := BASECOLUMNWIDTH;
     end;

  // ONLY THE GENERIC WINDOW, and that is not new: the Win32 version sent
  // LB_SETCOLUMNWIDTH to tw_REMMULTSWINDOW_INDEX alone.  The four fixed-type
  // windows were given BASECOLUMNWIDTH once, at creation, and never followed
  // SHOW DOMESTIC MULTIPLIER NAME afterwards.  Left as it was -- it is a real
  // inconsistency and a bench question, not something to change unseen.
  frm := RemMultsForm(tw_REMMULTSWINDOW_INDEX);
  if frm <> nil then
     begin
     frm.Mults.SetCellWidth(Width);
     end;
end;

procedure CheckInactiveRigCallingCQ;

begin
  if SwitchNext then //n4af 4.30.1
    // B1: was (not WKBusy) and (not (CWThreadID <> 0)) -- CAT and YCCC were
    // missing, so the inactive rig could be swapped to while they were still
    // keying.  n4af 4.52.6
    if ((length(CallWindowString) > 0) {or (InactiveSwapRadio)}) and
       (not CWStillBeingSent) then
       begin
       InactiveRigCallingCQ := False;
       scWk_Reset;
       SwapRadios;
       SwitchNext := False; // 4.52.8
       (* The D7 line was `(not AutoSendEnable) or (not AutoSendCharacterCount > 0)`.
         `not N > 0` reads as `(not N) > 0`, so on D7's integer count that second
         clause was always FALSE and the test was just `not AutoSendEnable`. When
         the count became the subrange 0..6, `not` gave a large positive number
         for every value and the clause turned always TRUE, so the redrive ran
         with auto-send on, which D7 never did (static analysis, 2026-12-12).
         This restores D7's behaviour. *)
       if not AutoSendEnable then
         //n4af 4.42.10 Redrive dupe check
          begin
          ReturninCQopmode;
          end;
       ShowInformation;
       end;
  // pRadio := ActiveRadioPtr;
  // if ((ActiveMode = CW) and autosendenable and (not WKBusy)) then
  // {((CWThreadID <> 0) or wkBUSY or pRadio.CWByCAT_Sending))} then
  // begin
  // SwapRadios;
  // inactiverigcallingcq := False;
  // end

end;


(*----------------------------------------------------------------------------*)

// GetADIFMode, GetADIFSubMode, GetADIFBand moved to uADIF.pas (Issue #887).

function ParseADIFRecord(sADIF: string; var exch: ContestExchange;
                         out aMyFacts: TQsoMyFacts;
                         out aSentExchange: AnsiString): boolean;
var
  ignoredContestId: string;
begin
  Result := ParseADIFRecord(sADIF, exch, aMyFacts, aSentExchange, ignoredContestId);
end;

(* THE ONE READER behind every ParseADIFRecord overload and
  ParseSessionADIFRecord. aReadsContestId False is the session's record (see
  ParseSessionADIFRecord): ApplyADIFFieldsToExchange writes the contest only
  from CONTEST_ID (exch.ceContest, and the id it could not match), so putting
  back the caller's contest and dropping the unmatched id afterwards is
  exactly "the tag was not read" -- nothing else in the record depends on it
  while the fields are applied (uADIF captures N1MM's exchange tag for the
  contest to read later for that reason). *)
function ReadADIFRecord(sADIF: string; var exch: ContestExchange;
                        aReadsContestId: boolean;
                        out aMyFacts: TQsoMyFacts;
                        out aSentExchange: AnsiString;
                        out aUnmatchedContestId: string): boolean;
var
  fields  : TADIFFieldList;
  temps   : TADIFRecordTemps;
  session : TADIFImportSession;
  (* The open contest, asked once per record -- see below. *)
  importContest : TContestBase;
  (* The contest the caller gave the record, before any tag is read. *)
  callersContest : TContestHandle;
begin
  logger.debug('[ParseADIFRecord] Parsing %s', [sADIF]);
  callersContest := exch.ceContest;
  Result := ParseADIFFieldsList(sADIF, fields);
  // Even when no terminator is found, apply whatever fields the lexer
  // managed to parse -- same forgiving behaviour as the legacy
  // implementation, which logged at error but kept the partial exch.
  ApplyADIFFieldsToExchange(fields, exch, temps);
  if not aReadsContestId then
     begin
     if exch.ceContest <> callersContest then
        begin
        logger.Debug('[ParseADIFRecord] a session record''s CONTEST_ID is not read: ' +
                     'it stays %s', [ContestId(callersContest)]);
        end;
     exch.ceContest := callersContest;
     temps.UnmatchedContestId := '';
     end;
  aUnmatchedContestId := temps.UnmatchedContestId;

  (* THE RECORD'S OWN STATION AND SENT EXCHANGE, read from the tags it
    carries -- never this station's, and never rebuilt (stage 2, D3). *)
  aMyFacts := MyFactsFromADIF(temps);
  aSentExchange := SentExchangeFromADIF(temps);

  (* WHAT THE OPEN CONTEST KNOWS, handed in as data: the contest that reads the
    record is the one it NAMES, and never reads a global itself. *)
  (* A RECORD THAT NAMES NO OPERATOR. One logged here, now, is the operator's who is
    logged in. One from a file is the station's: its own STATION_CALLSIGN, else our
    callsign (NY4I, 2026-12-30, issue 184) -- whoever runs the import did not make it. *)
  if not aReadsContestId then
     begin
     session.Operator := CurrentOperator;
     end
  else if Trim(temps.MyCall) <> '' then
     begin
     SetCharBuffer(session.Operator, UpperCase(Trim(temps.MyCall)));
     end
  else
     begin
     SetCharBuffer(session.Operator, Settings.My.Call);
     end;
  (* The open contest's grid-square and domestic-multiplier answers (M11 S6
    part 1b and part 2) -- the base ApplyADIFImport's domestic tests; this
    handed it the session's domestic kind and its "not none". ONE
    ActiveContest per record, for both: the import holds no contest
    object. *)
  importContest := ActiveContest(Contest);
  session.CountsGridSquares  := ContestHasGridSquareMultiplier(importContest);
  session.ReceivesGridSquare := ContestReceivesGridSquareExchange(importContest);
  session.DoingDomesticMults := ContestHasDomesticMultiplier(importContest);
  (* THE LOOKUP TYPED ENTRY RUNS (issue 265): an imported section alias is
    resolved to its section by the same routine, against the table loaded
    for the open contest -- the one the import's closing rescore uses. *)
  session.ResolveDomesticQTH := @DomesticQTHAndKeyOf;

  (* EVERY CONTEST INTERPRETS ITS OWN RECORD -- the one named by CONTEST_ID,
    through its class. ApplyClasslessADIFImport stood between these two for
    the contests that had no class to do it (M5a), and was deleted when the
    last of them, POTA, gained one (2026-10-13). *)
  ApplyADIFCommonImport(temps, session, exch);
  // State-QP rover (KG1S/MON): strip suffix for country lookup so /M
  // doesn't get misread as a GB prefix indicator.  Done here (rather
  // than inside uADIF) because the strip uses MainUnit-scope state
  // (DomQTHTable). Whether the contest has rover counties is its own
  // answer, asked of the contest this record already fetched (M11 S7).
  // BEFORE the contest reads the record: what a location means depends on
  // the country of the call ('G' from a G3 is not Georgia).
  LocateCallStrippingRoverCounty(importContest, exch.Callsign, exch.QTH);
  ApplyADIFContestImport(temps, session, exch);
end; // of ReadADIFRecord
(*----------------------------------------------------------------------------*)

function ParseADIFRecord(sADIF: string; var exch: ContestExchange;
                         out aMyFacts: TQsoMyFacts;
                         out aSentExchange: AnsiString;
                         out aUnmatchedContestId: string): boolean;
begin
  Result := ReadADIFRecord(sADIF, exch, True, aMyFacts, aSentExchange,
                           aUnmatchedContestId);
end;

function ParseADIFRecord(sADIF: string; var exch: ContestExchange): boolean;
var
  ignoredFacts: TQsoMyFacts;
  ignoredSent: AnsiString;
begin
  Result := ParseADIFRecord(sADIF, exch, ignoredFacts, ignoredSent);
end;

function ParseSessionADIFRecord(sADIF: string; var exch: ContestExchange): boolean;
var
  ignoredFacts: TQsoMyFacts;
  ignoredSent: AnsiString;
  ignoredContestId: string;
begin
  Result := ReadADIFRecord(sADIF, exch, False, ignoredFacts, ignoredSent,
                           ignoredContestId);
end;

function ImportFromADIF(const aFileName: string = ''): boolean;
var
  report: string;
begin
  (* The menu's door. The report has already been shown to the operator. *)
  Result := ImportFromADIF(aFileName, report);
end;

function ImportFromADIF(const aFileName: string; out aReport: string): boolean;
const
  PROGRESS_EVERY = 100;   (* QSOs *)
var
  adifFileName: string;
  sBuffer: string;
  fileText: string;
  recordTexts: TADIFRecordTexts;
  nextRecord: integer;
  (* QSOs COLLECTED -- in the log only once the one transaction below commits. One
    record is several where it names several counties (issue 541). *)
  QSOCounter: integer;
  RecordCounter: integer;
  legs: TRoverLegs;
  legFacts: TQsoMyFactsArray;
  legSent: TSentExchangeArray;
  leg: integer;
  roverPlaces: AnsiString;
  (* COUNTY LISTS THAT COULD NOT BE USED: how many, and the first, for the report. *)
  countyProblem: string;
  CountyProblemCount: integer;
  FirstCountyProblem: string;
  (* RECORDS THAT COULD NOT BE READ: no <EOR> (SplitADIFRecords), or a
    malformed tag (ParseADIFRecord answers False). COUNTED and said, because
    a silent skip makes the imported count quietly wrong. *)
  RecordsSkipped: integer;
  FirstSkipped: string;
  (* THE RECORDS, collected rather than written as they are read -- section 9c,
    the ADIF ruling. Written in one transaction once the file is read. *)
  Pending: TLogQsoAppends;
  (* THE RECORD'S OWN station and sent exchange, collected with it. *)
  recordMyFacts: TQsoMyFacts;
  recordSentExchange: AnsiString;
  (* CONTEST_IDs NO CONTEST ANSWERS TO (issue 119): the record's, how many
    records carried one, and the first such id, for the report. *)
  recordUnmatchedContestId: string;
  UnmatchedContestIdCount: integer;
  FirstUnmatchedContestId: string;
  (* OUR STATION AND THE IMPORT (NY4I, 2026-10-18): this contest's values at
    import time, what the records that name ours say, and the answer. *)
  contestMyFacts: TQsoMyFacts;
  namedCount, stampedCount: integer;
  fieldsNamed: TMyFactFields;
  differCount: array[TMyFactField] of integer;
  differExample: array[TMyFactField] of AnsiString;
  myField: TMyFactField;
  myIndex: integer;
  useFileMyFacts: boolean;
  myFactsNote: string;
  FailedIndex: integer;
  Failure: string;
  failedRec: ContestExchange;
  (* THE FIRST RECORD THE CONTEST REFUSES (LoggedQSORefusal), described for
    the report; '' while none has. *)
  refusedRecord: string;
  (* The contest's reason for refusing the record in hand; '' accepts. *)
  refusal: string;
  (* RECORDS REFUSED AND LEFT OUT, by a contest that asks for that (issue 473): how
    many, and the first, for the report. *)
  RefusedSkipped: integer;
  FirstRefusedSkipped: string;
  // County-line detection during import.  Within a single ImportFromADIF
  // pass we remember the first QTHString seen for each (call|band|mode)
  // tuple.  When a later record reuses the same (call|band|mode) with a
  // different QTHString AND the contest allows a county line on import,
  // we set ceClearDupeSheet on the later record so the post-import
  // rescore (tUpdateLog(actRescore)) does NOT flag it as a dupe.
  // The contest is asked through uContestRegistry.ContestAllowsCountyLineOnImport
  // (M10 S1), which answers the contest's class since S7 (the row is no
  // longer read here).
  seenCallBandMode    : TFirstPlaces;
  cbmKey              : string;
  (* StationOfFileSettled (issue 604): was it asked, was the answer Yes, and what
    the report then says. *)
  stationAsked: boolean;
  stationTaken: boolean;
  stationNote: string;

  (* PROGRESS, NOT IN A HEADLESS RUN. Hidden before every question and message. *)
  procedure Busy(const aWhat: string; aTotal: integer = 0);
  begin
    if not tSilentExport then
      begin
      ShowProgress(SImportProgressTitle, aWhat, aTotal);
      end;
  end;

  procedure DisplayLoadedQSOs;
  begin
    SetTextInQuickCommandWindow(SysUtils.Format(AnsiString(LclText('%u ' + TC_QSO_IMPORTED)), [QSOCounter]));
  end;

  (* THE MY_ TAGS THE FILE NAMED, for the report: 'MY_GRIDSQUARE, MY_STATE'. *)
  function ImportMyFactsTagList(const aFields: TMyFactFields): string;
  var
    f: TMyFactField;
  begin
    Result := '';
    for f in aFields do
      begin
      if Result <> '' then
        begin
        Result := Result + ', ';
        end;
      Result := Result + MyFactFieldTag(f);
      end;
  end;

  (* Does any record that names our station disagree with this contest? *)
  function ImportMyFactsDiffer: boolean;
  var
    f: TMyFactField;
  begin
    Result := False;
    for f := Low(TMyFactField) to High(TMyFactField) do
      begin
      if differCount[f] > 0 then
        begin
        Result := True;
        end;
      end;
  end;

  (* One line per tag that differs: the tag, how many QSOs, one of the file's
    values and this contest's. *)
  function ImportMyFactsDifferences: string;
  var
    f: TMyFactField;
  begin
    Result := '';
    for f := Low(TMyFactField) to High(TMyFactField) do
      begin
      if differCount[f] > 0 then
        begin
        Result := Result + sLineBreak + '   ' + SysUtils.Format(SImportMyFactsDifference,
           [MyFactFieldTag(f), differCount[f], string(differExample[f]),
            string(MyFactFieldValue(contestMyFacts, f))]);
        end;
      end;
  end;

  (* THE SKIPPED RECORDS, as a clause both reports end with. Empty when none. *)
  function SkippedClause: string;
  begin
    Result := '';
    if RecordsSkipped > 0 then
      begin
      Result := ' ' + string(IntToStr(RecordsSkipped)) + ' record(s) were not complete ' +
                '(no <EOR>, or a malformed tag) and were skipped. The first is "' +
                ADIFRecordExcerpt(FirstSkipped) + '".';
      end;
  end;

  (* AN UNKNOWN CONTEST_ID IS REPORTED, NOT MATCHED (issue 119, NY4I
    2026-11-19: an id with dashes, IL-QSO-PARTY, "would be non-compliant ADIF
    so ignore it. We could report an invalid contest ID"). Such a record
    keeps the contest open here. A clause both reports end with, in plain
    English as the rest of this report is. Empty when none. *)
  function UnmatchedContestIdClause: string;
  begin
    Result := '';
    if UnmatchedContestIdCount > 0 then
      begin
      Result := ' ' + string(IntToStr(UnmatchedContestIdCount)) +
                ' record(s) carry an invalid CONTEST_ID, one no contest TR4W ' +
                'knows answers to (e.g. "' + FirstUnmatchedContestId + '"); ' +
                'such a record is read as this contest''s.';
      end;
  end;

  (* A COUNTY LIST THAT WAS NOT USED IS REPORTED, NOT GUESSED AT (issue 541). *)
  function CountyProblemClause: string;
  begin
    Result := '';
    if CountyProblemCount > 0 then
      begin
      Result := ' ' + string(IntToStr(CountyProblemCount)) + ' record(s) name several ' +
                'counties that TR4W could not use (e.g. ' + FirstCountyProblem + '); ' +
                'each was imported as one QSO.';
      end;
  end;

  function RefusedSkippedClause: string;
  begin
    Result := '';
    if RefusedSkipped > 0 then
      begin
      Result := ' ' + string(IntToStr(RefusedSkipped)) + ' record(s) were left out ' +
                'because the contest refuses them (e.g. ' + FirstRefusedSkipped + ').';
      end;
  end;

  (* NOTHING WAS IMPORTED, SAID LOUDLY AND IN FULL -- NY4I, 2026-10-14: "all
    or nothing, with ample notification". The sentence names the file, the
    record that failed (its number in the file, its call and its time) and
    why, and says what the log is now. It goes to the log at Error, and to the
    operator in the same dialog the import's failure report has always used
    (showwarning -- which never opens a dialog in a headless run), with a
    notice in the quick-command line beside it that does not need dismissing. *)
  procedure ReportNothingImported(const aWhy: string);
  var
    logNow: string;
  begin
    HideProgress;
    (* SAID ONLY WHEN IT IS TRUE. A rolled-back batch leaves the log as it
      was and the store running; a rollback that itself failed disables the
      store, and then "unchanged" is a claim nobody checked. *)
    if LogStoreIsUsable and (stationNote <> '') then
      begin
      logNow := ' ' + stationNote;
      end
    else if LogStoreIsUsable then
      begin
      logNow := ' The contest log is unchanged.';
      end
    else
      begin
      logNow := ' The contest log is not being written -- see tr4w.log.';
      end;
    aReport := 'NOTHING was imported from ' + adifFileName + ': ' + aWhy + '.' +
               logNow + SkippedClause + RefusedSkippedClause + UnmatchedContestIdClause;
    logger.Error('[Import] %s', [aReport]);
    SetTextInQuickCommandWindow('ADIF import FAILED -- nothing was imported');
    showwarning(aReport);
  end;

  (* ONE RECORD, AS THE FILE HAS IT: "call, band mode, date time" -- what both
    failure reports name (NY4I, 2026-10-14: "notify the user with the
    callsign, band, mode and timestamp"). Lifted from the write-failure
    branch when the contest's refusal became its second reader. *)
  function ImportedRecordText(const aRec: ContestExchange): string;
  var
    recCall: string;
    recWhen: string;
  begin
    (* NAMED AS THE FILE HAS IT. The realistic failure is a record with
      no CALL -- callsign is NOT NULL -- and such a record often has no
      date either, so "( , 00-00-00 0000z)" would describe nothing. *)
    recCall := string(aRec.Callsign);
    if recCall = '' then
       begin
       recCall := 'no CALL';
       end;
    if (aRec.tSysTime.qtYear = 0) and
       (aRec.tSysTime.qtMonth = 0) and
       (aRec.tSysTime.qtDay = 0) then
       begin
       recWhen := 'no QSO_DATE';
       end
    else
       begin
       recWhen := tGetDateFormat(aRec.tSysTime) +
                  SysUtils.Format(' %.2d%.2dz',
                     [aRec.tSysTime.qtHour, aRec.tSysTime.qtMinute]);
       end;
    (* The spellings the log window and the edit dialog use. *)
    Result := recCall + ', ' +
              Trim(BandStringsArrayWithOutSpaces[aRec.Band]) + ' ' +
              ModeStringArray[aRec.Mode] + ', ' + recWhen;
  end;
  (* A FILE FROM ANOTHER COUNTRY'S CALLSIGN, AND A CONTEST THAT HOLDS OTHER
    VALUES (issue 604, NY4I 2027-01-01: "we ask if we want to update those
    values in the station for this contest"). A file that names no callsign, or
    several, is the log's. Asked before anything is read into the log or scored;
    a headless run is never asked and changes nothing.

    AND THE ONLY QUESTION ABOUT OUR STATION THIS IMPORT ASKS: after Yes the MY_
    values the file names stay as the file has them, after No every QSO is given
    the contest's.

    False: the import cannot go on. aReport says why, and it has been shown. *)
  function StationOfFileSettled: boolean;
  var
    call: TCallStation;
    fileCall, question, reason: string;
    received, sent: string;
    changed: integer;
  begin
    Result := True;
    fileCall := StationCallsignOfADIF(recordTexts);
    if fileCall = '' then
      begin
      fileCall := Settings.My.Call;
      end;
    call := TCallStation.Create(fileCall);
    try
      if (not CallIsAwayFromStation(call, StationsOwnCallsign(Settings),
                                    StationsStatedCountry(Settings))) or
         (not OpenContestDiffersFrom(call)) then
        begin
        Exit;
        end;
      if tSilentExport then
        begin
        logger.Warn('[Import] this file is from %s (%s, %s, CQ zone %d), and this contest has ' +
           'country %s, zone %d; a headless import changes neither',
           [call.Call, call.Country, call.ContinentText, call.CQZone,
            Settings.My.Country, SessionMyCQZone(nil)]);
        Exit;
        end;

      question := UnicodeFormat(SImportCallQuestion,
         [call.Call, call.CountryName, call.ContinentText,
          IntToStr(call.CQZone), IntToStr(call.ITUZone),
          Settings.My.Country, ContinentTypeSA[MyContinent],
          IntToStr(SessionMyCQZone(nil)), IntToStr(SessionMyITUZone)]);
      if not UnicodeSameText(Trim(Settings.My.Call), call.Call) then
        begin
        question := question + sLineBreak + sLineBreak +
                    UnicodeFormat(SImportCallOtherLog, [Settings.My.Call]);
        end;
      HideProgress;
      stationAsked := True;
      if YesOrNo(question) <> IDYES then
        begin
        logger.Info('[Import] the values of %s were declined for this contest', [call.Call]);
        Exit;
        end;

      stationTaken := True;
      received := ReceivedExchangeChoiceNow;
      sent := ExchangeChoiceNow;
      if not LogStoreCorrectStationOfCall(call, BackupDir, changed, reason) then
        begin
        ReportNothingImported(UnicodeFormat(SImportCallNotCorrected, [reason]));
        Result := False;
        Exit;
        end;
      stationNote := UnicodeFormat(SImportCallCorrected, [call.Call, changed]);
      if ReceivedExchangeChoiceNow <> received then
        begin
        (* THE CONTEST IS SET UP ONCE, AT THE START: read now, the file would be
          read, and the log scored, with the old exchange. *)
        aReport := stationNote + ' ' + SImportCallImportAgain;
        logger.Warn('[Import] %s', [aReport]);
        showwarning(aReport);
        Result := False;
        Exit;
        end;
      if ExchangeChoiceNow <> sent then
        begin
        stationNote := stationNote + ' ' + SImportCallRestart;
        end;
      (* In force now: this log is not held to the values it was opened with. *)
      RecordOpenLogExchange;
      (* Here, and not only at the end: the import can still refuse the file. *)
      if changed > 0 then
        begin
        Busy(SImportProgressScoring);
        RescoreLog;
        end;
    finally
      call.Free;
    end;
  end;

begin
  { This is a total rewrite of the ADIF import processing. - NY4I 2020 Jul 2
  }
  Result := True;
  stationAsked := False;
  stationTaken := False;
  stationNote := '';
  aReport := '';
  UnmatchedContestIdCount := 0;
  FirstUnmatchedContestId := '';
  RecordCounter := 0;
  CountyProblemCount := 0;
  FirstCountyProblem := '';
  RefusedSkipped := 0;
  FirstRefusedSkipped := '';
  // TR4W's own GetOpenFileNameA wrapper, not VCL's TOpenDialog.  This restores
  // the house pattern that was here before -- it survived in comments at the
  // ProcessMenu call site -- and is the last thing keeping Vcl.Dialogs linked.
  //
  // The filter is a DOUBLE-NUL terminated pair of C strings, which is what
  // GetOpenFileName wants: description#0patterns#0#0.  (The commented original
  // ended with a single #0; that is the one thing not copied verbatim.)
  FillChar(TR4W_ADIF_FILENAME, SizeOf(TR4W_ADIF_FILENAME), 0);
  if aFileName <> '' then
     begin
     (* NAMED BY THE CALLER -- no dialog. TR4W_ADIF_FILENAME is still
       filled because the import body below reads it back. *)
     adifFileName := aFileName;
     SetCharBuffer(TR4W_ADIF_FILENAME, aFileName);
     end
  else
     begin
     if not OpenFileDlg('', 'ADIF (*.adi, *.adif)|*.adi;*.adif',
                        TR4W_ADIF_FILENAME, True) then
        begin
        Exit;   // operator cancelled
        end;
     adifFileName := CharBufferText(TR4W_ADIF_FILENAME);
     end;

  (* NEVER ASKED IN A HEADLESS RUN. A modal with nobody to dismiss it does
    not fail -- it HANGS, holding the executable locked, which is exactly
    the invisible TR4W a corpus run used to leave behind thirteen of. A
    script that asked for an import has already answered this question. *)
  if (QSOTotals[AllBands, Both] > 0) and (not tSilentExport) then
     begin
     // YesOrNo is MessageBoxA, so it answers with Win32 IDYES/IDNO.
     if YesOrNo(TC_APPENDIMPORTEDQSOSTOCURRENTLOG) = IDNO then
        begin
        Exit;
        end;
     end;

  (* A FAILURE, REPORTED LIKE THE OTHERS. This was a ShowMessage, which is
    modal even in a headless run -- so /IMPORT naming a missing file hung
    rather than failing. showwarning skips the dialog there. *)
  if not FileExists(adifFileName) then
     begin
     RecordsSkipped := 0;
     ReportNothingImported('the file is not available');
     Result := False;
     Exit;
     end;

  (* AN IMPORT WRITES TO THE CONTEST DATABASE ONLY (LogStoreAppendQSOs, below);
    no .TRW is opened, read or needed. *)
  namedCount := 0;
  stampedCount := 0;
  fieldsNamed := [];
  for myField := Low(TMyFactField) to High(TMyFactField) do
     begin
     differCount[myField] := 0;
     differExample[myField] := '';
     end;
  myFactsNote := '';

  QSOCounter := 0;
  Busy(SImportProgressFile, 1);   (* a total: the bar starts empty *)
  try
     fileText := ReadAllTextUTF8(adifFileName);
     recordTexts := SplitADIFRecords(fileText, RecordsSkipped, FirstSkipped);
  except
     on E: EStreamError do
        begin
        RecordsSkipped := 0;
        ReportNothingImported('the file could not be read: ' + UTF8ToString(E.Message));
        Result := False;
        Exit;
        end;
  end;
  if not StationOfFileSettled then
     begin
     Result := False;
     ClearThread(ImportFromADIFThreadID);
     Exit;
     end;
  (* THIS CONTEST'S STATION, AS A QSO LOGGED NOW WOULD RECORD IT -- what an
    imported record that names none is given (NY4I, 2026-10-18). Taken once,
    after the question above: nothing later in the import changes it. *)
  contestMyFacts := LogStoreCurrentMyFacts;
  Pending := TLogQsoAppends.Create;
  seenCallBandMode := TFirstPlaces.Create;
  refusedRecord := '';
  try
    (* STOPS AT THE FIRST RECORD THE CONTEST REFUSES -- see below. *)
    nextRecord := 0;
    Busy(SImportProgressFile, Length(recordTexts));
    while (nextRecord < Length(recordTexts)) and (refusedRecord = '') do
       begin
       sBuffer := recordTexts[nextRecord];
       Inc(nextRecord);
       if (nextRecord mod PROGRESS_EVERY = 0) or
          (nextRecord = Length(recordTexts))  then
          begin
          StepProgress(SImportProgressReading, nextRecord);
          end;
       ClearContestExchange(TempRXData);
       if ParseADIFRecord(sBuffer, TempRXData, recordMyFacts,
                          recordSentExchange, recordUnmatchedContestId) then // processed a record if true
          begin
          Inc(RecordCounter);
          (* AN INVALID CONTEST_ID: counted for the report (issue 119). *)
          if recordUnmatchedContestId <> '' then
             begin
             if UnmatchedContestIdCount = 0 then
                begin
                FirstUnmatchedContestId := recordUnmatchedContestId;
                end;
             Inc(UnmatchedContestIdCount);
             end;

          // State-QP rover (KG1S/MON): strip suffix for country lookup so
          // the /M tail isn't misread as a GB prefix indicator.  Without
          // this wrapper the post-ParseADIFRecord lookup overwrites the
          // QTH set inside ParseADIFRecord and we end up with DX=G.
          ctyLocateCallStripRover(TempRXData.Callsign, TempRXData.QTH);

          (* A RECORD THE CONTEST REFUSES IS AN IMPORT ERROR, AND THE WHOLE
            IMPORT STOPS WITH NOTHING WRITTEN -- NY4I's Q112 ruling
            (2026-10-18: "that is an import error to stop the import (all
            or nothing)"), built 2026-10-23 for TContestBase.
            LoggedQSORefusal (RTC's serial 0). Nothing has been written
            yet -- the write is one transaction after the loop -- so
            stopping here leaves the log exactly as it was. Asked of the
            record's own contest, station-less: the rule is the record's.

            ARRL 10 asks for the record alone to be left out (issue 473). *)
          refusal := ContestLoggedQSORefusal(ContestIdentity(TempRXData.ceContest),
                                             TempRXData);
          if refusal <> '' then
             begin
             refusal := SysUtils.Format('record %d (%s) is refused by the contest: %s',
                [RecordCounter, ImportedRecordText(TempRXData), refusal]);
             if ContestIdentity(TempRXData.ceContest).ImportSkipsRefusedRecord then
                begin
                logger.Warn('[Import] %s; it is left out', [refusal]);
                if RefusedSkipped = 0 then
                   begin
                   FirstRefusedSkipped := refusal;
                   end;
                Inc(RefusedSkipped);
                end
             else
                begin
                refusedRecord := refusal;
                end;
             Continue;
             end;

          (* ONE RECORD, ONE QSO FOR EACH COUNTY it names on either side (issue
            541), as the same contact typed on a county line would be. *)
          ExpandImportedCounties(sBuffer, TempRXData, recordMyFacts, recordSentExchange,
                                 legs, legFacts, legSent, countyProblem);
          if countyProblem <> '' then
             begin
             Inc(CountyProblemCount);
             countyProblem := ImportedRecordText(TempRXData) + ': ' + countyProblem;
             logger.Warn('[Import] record %d (%s); it is imported as one QSO',
                         [RecordCounter, countyProblem]);
             if FirstCountyProblem = '' then
                begin
                FirstCountyProblem := countyProblem;
                end;
             end;

          for leg := 0 to High(legs) do
             begin
             TempRXData := legs[leg];
             recordMyFacts := legFacts[leg];
             recordSentExchange := legSent[leg];
             roverPlaces := recordMyFacts.RoverPlaces;

             // County-line follow-up detection.  If the imported record
             // reuses (call|band|mode) with a different QTHString AND the
             // contest allows it (uContestRegistry.ContestAllowsCountyLineOnImport), set
             // ceClearDupeSheet so the post-import rescore does not
             // dupe-flag this record.  Otherwise leave the flag alone --
             // the standard dupe check stays in effect.
             cbmKey := string(TempRXData.Callsign) + '|' +
                       IntToStr(Ord(TempRXData.Band)) + '|' +
                       IntToStr(Ord(TempRXData.Mode));
             if seenCallBandMode.SeenElsewhere(cbmKey, string(TempRXData.QTHString)) and
                ContestAllowsCountyLineOnImport(TempRXData.ceContest) then
                begin
                TempRXData.ceClearDupeSheet := True;
                end;

             (* OUR STATION FOR THIS RECORD (NY4I, 2026-10-18). One that names
               none is given this contest's now, as a new QSO would be. One that
               names some keeps them until the operator answers below, and is
               counted for the report: which tags, and where they differ. *)
             if recordMyFacts.Source = mfsNotCaptured then
                begin
                recordMyFacts := MyFactsForImport(recordMyFacts, contestMyFacts, False);
                KeepRoverPlace(TempRXData, roverPlaces, recordMyFacts);
                Inc(stampedCount);
                end
             else
                begin
                Inc(namedCount);
                fieldsNamed := fieldsNamed + MyFactsFieldsPresent(recordMyFacts);
                for myField in MyFactsFieldsDiffering(recordMyFacts, contestMyFacts) do
                   begin
                   if differCount[myField] = 0 then
                      begin
                      differExample[myField] := MyFactFieldValue(recordMyFacts, myField);
                      end;
                   Inc(differCount[myField]);
                   end;
                end;

             (* AND THE LICENCE YEAR IT SENT (issue 300): its STX_STRING's,
               else the year this contest sends now -- what the row exported
               before it had a year of its own. Not a MY_ tag, so the station
               question below never changes it. *)
             ApplyImportedSentYear(ContestIdentity(TempRXData.ceContest).ReceivedYearKind,
                                   string(recordSentExchange), TempRXData,
                                   contestMyFacts.YearSentKnown, contestMyFacts.YearSent,
                                   recordMyFacts);

             (* BY THAT STATION (stage 3). RescoreLog, after the commit, scores
               again by what was stored, so a row the answer below changes is
               scored by its final station. *)
             CalculateQSOPoints(TempRXData, recordMyFacts);
             (* COLLECTED, NOT WRITTEN. The write is one transaction, below,
               once the whole file has been read. Nothing in this loop reads
               the log, so holding the records back changes no record. *)
             Pending.Add(TempRXData, recordMyFacts, recordSentExchange);
             inc(QSOCounter);
             end;
          end
       else
          begin
          if RecordsSkipped = 0 then
             begin
             FirstSkipped := sBuffer;
             end;
          Inc(RecordsSkipped);
          end;
       end;

    (* THE CONTEST REFUSED A RECORD: NOTHING IS IMPORTED (Q112's ruling, see
      the loop). Reported before the station question is asked -- there is
      nothing to ask about. *)
    if refusedRecord <> '' then
       begin
       ReportNothingImported(refusedRecord);
       Result := False;
       ClearThread(ImportFromADIFThreadID);
       Exit;
       end;

    (* NO QSO IN IT IS A FAILURE, SAID AS ONE (NY4I, 2027-01-01: "no message
      to the user"). It was a line in the log reading "0 QSO(s) imported". *)
    if Pending.Count = 0 then
       begin
       if Length(recordTexts) = 0 then
          begin
          RecordsSkipped := 0;   (* the reason says it *)
          ReportNothingImported(WhyNoADIFRecords(fileText));
          end
       else
          begin
          ReportNothingImported('none of its ' + string(IntToStr(Length(recordTexts))) +
             ' record(s) could be used');
          end;
       Result := False;
       ClearThread(ImportFromADIFThreadID);
       Exit;
       end;

    (* THE FILE NAMES OUR STATION: REPORT IT, AND ASK WHEN IT IS NOT THIS
      CONTEST'S -- before anything is written (NY4I, 2026-10-18: "If the
      import has its own my fields, we should report that and ask the user if
      they should override the contest").

        Yes  -> each such record keeps the file's values; a field it does not
                name is unknown (MyFactsForImport)
        No   -> each is given this contest's, every field, as a new QSO

      ASKED ONLY WHEN SOMETHING DIFFERS: a file that agrees with the contest
      gets the same answer either way, and is only reported. A HEADLESS
      /IMPORT keeps the file's values -- nobody is there to ask, a script
      that imports a file means its contents, and the round trip's MY_ case
      depends on it -- and says so once in the log. *)
    useFileMyFacts := True;
    if namedCount > 0 then
       begin
       myFactsNote := ImportMyFactsTagList(fieldsNamed);
       if ImportMyFactsDiffer then
          begin
          if tSilentExport then
             begin
             logger.Info('[Import] %d of %d record(s) name our station (%s) and ' +
                'differ from this contest''s; a headless import keeps the ' +
                'file''s values', [namedCount, QSOCounter, myFactsNote]);
             end
          else
             begin
             HideProgress;
             if stationAsked then
                begin
                useFileMyFacts := stationTaken;
                end
             else
                begin
                useFileMyFacts := YesOrNo(SysUtils.Format(SImportMyFactsQuestion,
                   [namedCount, QSOCounter, myFactsNote, ImportMyFactsDifferences])) = IDYES;
                end;
             end;

          if useFileMyFacts then
             begin
             myFactsNote := SysUtils.Format(SImportMyFactsKept, [namedCount]);
             end
          else
             begin
             for myIndex := 0 to Pending.Count - 1 do
                begin
                if Pending.MyFacts(myIndex).Source = mfsImported then
                   begin
                   recordMyFacts := Pending.MyFacts(myIndex);
                   roverPlaces := recordMyFacts.RoverPlaces;
                   recordMyFacts := MyFactsForImport(recordMyFacts, contestMyFacts, False);
                   KeepRoverPlace(Pending.Row(myIndex), roverPlaces, recordMyFacts);
                   Pending.SetMyFacts(myIndex, recordMyFacts);
                   end;
                end;
             myFactsNote := SysUtils.Format(SImportMyFactsReplaced, [namedCount]);
             end;
          end
       else
          begin
          myFactsNote := SysUtils.Format(SImportMyFactsSame, [namedCount, myFactsNote]);
          end;
       logger.Info('[Import] %s', [myFactsNote]);
       end;
    if stampedCount > 0 then
       begin
       if myFactsNote <> '' then
          begin
          myFactsNote := myFactsNote + ' ';
          end;
       myFactsNote := myFactsNote + SysUtils.Format(SImportMyFactsStamped, [stampedCount]);
       end;

    (* ONE TRANSACTION FOR THE WHOLE FILE -- ALL OR NOTHING (NY4I,
      2026-10-14). This committed one record at a time ("counted only if it
      committed"), which made a failure part way a log holding part of a
      file. Now a failure rolls every record back, and the log is exactly
      as it was before the import began. *)
    Busy(SImportProgressWriting);
    if not LogStoreAppendQSOs(Pending, FailedIndex, Failure) then
       begin
       if (FailedIndex >= 0) and (FailedIndex < Pending.Count) then
          begin
          failedRec := Pending.Row(FailedIndex);
          ReportNothingImported(SysUtils.Format(
             'record %d of %d (%s) could not be written to the log: %s',
             [FailedIndex + 1, Pending.Count, ImportedRecordText(failedRec),
              Failure]));
          end
       else
          begin
          ReportNothingImported('its ' + string(IntToStr(Pending.Count)) +
                                ' record(s) could not be written to the log: ' +
                                Failure);
          end;
       Result := False;
       ClearThread(ImportFromADIFThreadID);
       Exit;
       end;
  finally
    seenCallBandMode.Free;
    Pending.Free;
    HideProgress;
  end;

  Busy(SImportProgressScoring);
  try
     RescoreLog;
  finally
     HideProgress;
  end;
  DisplayLoadedQSOs;
  aReport := string(IntToStr(QSOCounter)) + ' QSO(s) imported from ' +
             adifFileName + ' in one transaction.' + SkippedClause +
             RefusedSkippedClause + UnmatchedContestIdClause + CountyProblemClause;
  (* AND WHAT IT DID WITH OUR STATION -- reported every time a record named
    it or was given the contest's (NY4I, 2026-10-18). *)
  if myFactsNote <> '' then
     begin
     aReport := aReport + ' ' + myFactsNote;
     end;
  if stationNote <> '' then
     begin
     aReport := aReport + ' ' + stationNote;
     end;
  logger.Info('[Import] %s', [aReport]);
  (* SKIPPED RECORDS ARE SAID TO THE OPERATOR TOO. They are not a failure --
    they never were -- but each one is something in the file that is not in
    the log, and the count above does not show it. *)
  if (RecordsSkipped > 0) or (UnmatchedContestIdCount > 0) or
     (CountyProblemCount > 0) or (RefusedSkipped > 0) or (stationNote <> '') then
     begin
     showwarning(aReport);
     end;
  ClearThread(ImportFromADIFThreadID);

end; // of ImportFromADIF

procedure CheckQuestionMark;
var
  i: integer;
begin
  if CallWindowString = '' then
     begin
     Exit;
     end;
  for i := 1 to CallstringLength do
     begin
     if CallWindowString[i] = '?' then
        begin
        SetEntrySel(TR4WCallEdit, i - 1, 1);
        Break;
        end;
     end;
end;

(* ChangeFocus IS DELETED (2026-09-07). A focus-tracing helper that appended
  to 'D:\TR4W_WinAPI\out\TEST\focus.txt' -- one developer's absolute path, on
  a drive letter no other machine has, opened with OPEN_EXISTING so it failed
  silently everywhere else. Both callers were already commented out.

  It held five raw Win32 calls: CreateFile, SetFilePointer, WriteFile,
  CloseHandle and GetTickCount64. *)

// Offers to set a configuration command now, and takes the operator to WHERE
// THAT SETTING ACTUALLY LIVES.
//
// THE DEFECT THIS FIXES (2026-08-16).  This used to send every prompt to the
// Ctrl-J options dialog.  That was right when Ctrl-J was the only settings UI,
// and it silently stopped being right as Preferences took ownership of rows:
// CommandsToListView2 (uOption.pas) EXCLUDES crS in [csRem, csOwned, csJSON],
// so an owned command is simply not in that list. Worse, the dialog's
// not-found path selected row 0 -- so the operator answered "yes, set it now"
// and landed on an arbitrary unrelated command, highlighted as though it were
// the one they asked for.
//
// Both live callers were already broken by this: COMPUTER ID is csOwned and
// MMTTY ENGINE is csJSON (uCFG.pas:500, :622). Neither has been reachable
// through this prompt since Preferences took those rows.
//
// So route by OWNERSHIP rather than sending everything to one dialog:
//   csOwned / csJSON -> Preferences, at the owning section, control focused
//   everything else  -> Ctrl-J, as before
//
// The ownership test is the SAME crS the Ctrl-J filter reads, so the two
// cannot disagree about who owns a row. An unknown command falls through to
// Ctrl-J, which is the old behaviour and no worse than it was.
procedure SetCommand(const c: string);
var
  cmd: string;
  ownedElsewhere: boolean;
begin
  if YesOrNo(SysUtils.Format(AnsiString(LclText(TC_SET_VALUE_OF_SET_NOW)),
                             [c])) = IDno then
     begin
     Exit;
     end;

  cmd := c;
  (* WHO OWNS IT IS NOW ONE QUESTION: does the settings object know the name?
    It used to be a row's crS, and that status is gone along with the row --
    every setting an editor can show is a published property today, and a name
    the model does not resolve is not a setting at all. *)
  ownedElsewhere := Settings.OwnsCommand(cmd);

  if ownedElsewhere then
     begin
     // ShowPreferencesForCommand reports its own failure and still leaves
     // Preferences open, so there is nothing useful to fall back TO here --
     // Ctrl-J is precisely the dialog that cannot show this row.
     if not ShowPreferencesForCommand(cmd) then
        begin
        logger.Warn('[SetCommand] "%s" is owned by Preferences but has no ' +
                    'control there; opened Preferences without a deep link',
                    [cmd]);
        end;
     Exit;
     end;

  // NO OTHER EDITOR EXISTS.  This used to hand the command to Ctrl-J through
  // CommandToSet, which pre-selected its row in that list.  Ctrl-J is gone, and
  // measured against comment-stripped source there are ZERO live csOld/csNew
  // rows left for it to have shown -- every live row is csOwned, csJSON, or
  // csRem (withdrawn and not applied).  So the only honest thing is to say so
  // rather than open a window that cannot show it.
  logger.Warn('[SetCommand] "%s" is not a setting any editor shows -- ' +
              'the settings model does not know that name', [cmd]);
  ShowMessage(Format(TC_SCANNOTEDITEDHERE, [cmd]));
end;

(* InvertBooleanCommand IS GONE, with the row its only caller looked up.

  It took the ADDRESS of a global and scanned CFGCA for the row whose
  crAddress matched, which is a lookup that cannot survive the settings model
  -- a published property has no address. Its one caller was the Alt-menu
  INSERT MODE item, which now toggles the property, saves, and announces the
  change itself; see menu_insertmode above. *)

(* ShowHelp IS GONE (2026-09-07), with the CHM help system it drove.

  NY4I: "remove references to htmlhelp as that is not a thing anymore."

  IT HAD ALREADY STOPPED WORKING, which is the part worth recording. The whole
  body sat inside {$IFDEF LANG_RUS} and TR4W builds English only, so it
  compiled to an empty procedure -- for the life of the FPC tree. Its two call
  sites were a Help menu arm that is itself inside {$IFDEF LANG_RUS} and so was
  never compiled either, and a Help button on the server-log window that
  therefore did nothing when clicked. That button is removed with it rather
  than left as an affordance that answers nothing.

  src\Htmlhelp.pas went too: a LoadLibrary of hhctrl.ocx, the HH_* command
  constants, and an ANSI/wide entry-point pair. *)

procedure ShowPathInFileManager(const aPath: string);
(* IT DID NOTHING AT ALL ON A MAC, AND SAID NOTHING.  NY4I, testing 5.0.15:
  "on the mac version, open log directory does not work".

  The body used to be two RunWindowsUtility calls building `explorer <path>`
  and `explorer /select, <path>`.  RunWindowsUtility is Windows-only BY INTENT
  -- these are Windows programs and it says so -- so off Windows it logged a
  line and returned False, and the menu item had no effect an operator could
  see.  Same shape as "Open in text editor" falling back to Notepad on Linux
  (NY4I, 2026-09-09), and the same fix: the LCL's own launcher, and a REPORT
  when it will not start.

  The platform choice and the "select the file" verbs live in
  uPlatformProcess, which is where TR4W's OS gates live.  What is left here is
  this layer's job: telling the operator. *)
begin
  if not RevealInFileManager(aPath) then
     begin
     ShowMessage(SysUtils.Format(SCouldNotShowInFileManager, [aPath]));
     end;
end;

(* THE .txt ASSOCIATION LOOKUP AND ITS shlwapi IMPORT ARE GONE FROM HERE
  (2026-09-16), and so are ASSOCF_NONE and ASSOCSTR_EXECUTABLE.

  It asked which program is registered for ".txt" -- a Windows question with a
  macOS and a Linux counterpart -- from inside the biggest unit in the program,
  behind its own {$IFDEF WINDOWS}, through an `external 'shlwapi.dll'` written
  by hand because Delphi 7's ShlwApi did not expose it.

  BOTH REASONS HAD EXPIRED. FPC ships shlwapi (winunits-base) declaring
  AssocQueryStringA and both constants, and uPlatformProcess already answered
  the same question for macOS and Linux. The lookup is its Windows arm now:
  one unit, three platforms, and no OS gate left in this file for it.

  NY4I, 2026-09-16: "Minimizing OS gates in the main code makes this more
  modular." *)

// Issue #986 -- open FileName in the user's default text editor (the program
// registered for the ".txt" extension) instead of hard-coding Notepad.  Shared
// by every "open in editor" path (the file-preview window, history.txt, ...).
(* ONE BODY FOR EVERY PLATFORM (2026-09-16). This had two arms and a gate: the
  Windows one did the association lookup here, the other delegated to
  uPlatformProcess. Both delegate now -- the lookup moved into that unit's
  Windows arm with FPC's shlwapi -- so what is left in MainUnit is the part
  that is genuinely this layer's: telling the operator when nothing could be
  started. *)
procedure OpenInDefaultTextEditor(const FileName: string);
(* THE DESKTOP'S OWN HANDLER, AND A REPORT WHEN THERE IS NONE.

  THIS MENU ITEM DID NOTHING AT ALL ON LINUX. NY4I, 2026-09-09: "Open in Text
  editor does not do anything here on linux on a cabrillo or adif file". The
  reason was two steps back: AssocQueryStringA is a Windows import, so off
  Windows it returns a failure by design and the caller took its fallback --
  and the fallback was Notepad, which is not there. Nothing failed loudly
  because RunWindowsUtility declines off Windows with a log line nobody was
  reading, so the menu item simply had no effect.

  A KNOWN GAP THAT WAS WRITTEN DOWN AND LEFT OPEN. The note above
  AssocQueryStringA said so in as many words -- "this is a KNOWN GAP, not a
  solved problem. The portable answer is xdg-open / open". Writing the gap
  down did not stop an operator finding it; it is closed now.

  REPORTED WHEN IT CANNOT BE DONE, which is the part the old shape could never
  have managed. A file the operator asked to see, that does not appear, with
  no message, is indistinguishable from a broken menu. *)
begin
  (* A TEXT EDITOR, NOT THE DESKTOP'S HANDLER FOR THIS FILE TYPE.

    The first version of this called OpenWithDesktopHandler, which asks "what
    is this file" -- and the desktop answers `audio/aac` for an ADIF log,
    because nothing has ever registered a MIME type for one. NY4I got a video
    player complaining that playback had terminated abnormally.

    This menu item already knows what it wants. See OpenTextFileInEditor. *)
  if not OpenTextFileInEditor(string(FileName)) then
     begin
     ShowMessage(SysUtils.Format(
        'Could not open %s -- no text editor TR4W knows how to start is ' +
        'installed.', [string(FileName)]));
     end;
end;

// CTRL-J NOW OPENS PREFERENCES (NY4I, 2026-08-16).
//
// The old options dialog listed every CFGCA row whose crS was not csRem /
// csOwned / csJSON. As of 2026-08-16 there are NONE: all 173 that were left
// were registered in uSettingsDeclarations and flipped to csOwned in the same
// commit, so this dialog would open on an empty list.
//
// csOwned was the right flip rather than csJSON: it hides the row from here
// while CheckCommand still applies the ini value, so nothing about how a
// setting LOADS changed — only where it is edited. Retiring the ini is a
// separate, per-row job, and only six of those rows are read by an export unit
// and must stay csOwned for good. See docs/CTRLJ_INVENTORY.md.
//
// The menu entry stays where fifteen years of muscle memory expects it; it just
// arrives somewhere better. `f` is now unused — kept in the signature because
// several call sites pass a filter and changing them all is churn for no gain
// while the entry point may still want to select a page one day.
procedure RunOptionsDialog(f: CFGFunc);
var
  page: NativeInt;
begin
  // THE MENU ITEM NAMES A PAGE, SO OPEN AT IT.  Settings > Colors landing on
  // whatever page Preferences was last left on is not what the menu said it
  // would do (NY4I, 2026-08-21).
  //
  // EVERY filter maps to the page that now owns those settings.
  //
  // cfWK, cfRadio1 and cfRadio2 were left unmapped in the first pass on the
  // grounds that they name DEVICES rather than sections.  That was wrong, and
  // NY4I found it immediately: "where did all those winkeyer options go?"  The
  // devices live in a LIBRARY, and the library is on a page -- Hardware > CW
  // keyers holds the keying devices (issue 264; it was the top of CW
  // Settings), Radios holds the radios.  Landing there is
  // exactly what the menu item means, and the operator picks the device from
  // the list.  Opening Preferences wherever it was last left made settings that
  // are perfectly present look deleted.
  //
  // cfAll stays unmapped because it genuinely has no page: it IS Preferences.
  page := -1;
  case f of
    cfCol:        page := NAV_COLORS;
    cfAppearance: page := NAV_APPEARANCE;
    cfWK:         page := NAV_KEYERS;   // the CW keying-device library
    cfRadio1,
    cfRadio2:     page := NAV_RADIOS;
  end;

  if page >= 0 then
     begin
     if ShowPreferencesAtPage(page) then
        begin
        logger.Info('[Options] menu -> Preferences page %d', [page]);
        Exit;
        end;
     // SelectPage reports its own failure; Preferences is open either way, so
     // fall through rather than leaving the operator with nothing.
     end;


  // EVERY filter goes to Preferences now, colors included.
  //
  // cfCol was the last holdout and it was never a filter over CFGCA at all --
  // it was a different dialog wearing the same window, built from
  // TWindows[TMainWindowElement], two rows per element, and saved to the ini's
  // [COLORS] section.  None of those are CFGCA rows, which is why emptying
  // Ctrl-J did not touch them and why Preferences had nowhere to show them
  // (NY4I caught the editor going unreachable, 2026-08-16).
  //
  // Preferences has a Colors page under Appearance now, so the old dialog has
  // no remaining caller and uOption.pas is gone.
  logger.Info('[Options] Ctrl-J -> Preferences');
  ShowPreferences;
end;

procedure OpenUrl(const url: string);
var
 // lpcbValue: DWORD;
 // phkResult: hkey;
  sURI: string;
begin
  // This code no longer works so just do the SHellExecute
  {lpcbValue := SizeOf(TempBuffer2);

  if RegOpenKeyEx(HKEY_CLASSES_ROOT, 'http\shell\open\command', 0,
    KEY_ALL_ACCESS, phkResult) = ERROR_SUCCESS then
  begin
    RegQueryValueEx(phkResult, nil, nil, nil, @TempBuffer2, @lpcbValue);
    RegCloseKey(phkResult);

    for lpcbValue := 0 to SizeOf(TempBuffer2) - 2 do
      if TempBuffer2[lpcbValue] = '"' then
        if TempBuffer2[lpcbValue + 1] = ' ' then
          TempBuffer2[lpcbValue + 1] := #0;

    TF.Format(wsprintfBuffer, '%s "%s"', TempBuffer2, url);

    WinExec(wsprintfBuffer, SW_SHOWNORMAL);
  end
  else
     begin}
  sURI := TIDURI.URLEncode(url);

  // QUALIFIED, AND IT MUST BE.  Pascal identifiers are case-insensitive, so
  // LCLIntf's OpenURL and this unit's OpenUrl are THE SAME NAME: an unqualified
  // call here resolves to the routine we are standing in and recurses until the
  // stack goes.  The compiler cannot warn -- both are legal and one is nearer.
  LCLIntf.OpenURL(string(sURI));
  { end;}
end;

function GetAddMultBand(Mult: TAdditionalMultByBand; Band: BandType): BandType;
begin
  case Mult of
    dmbbDefauld: Result := Band;
    dmbbAllBand: Result := AllBands;
  end;

end;

// DeviceIoControlHandler was DELETED here: a KERNEL-MODE driver dispatch
// routine that had been pasted into a user-mode application. It switched on
// IOCTL_READ_PORTS / IOCTL_WRITE_PORTS (uIO.pas) and did raw LPT base-address
// arithmetic over $3BC / $378 / $278 in ~160 lines of x86-32 assembly.
//
// Nothing called it -- it was declared in this unit's interface and had zero
// call sites anywhere in the tree. It could not have worked if anything had:
// both READ_PORT_UCHAR and WRITE_PORT_UCHAR were commented out, so the read
// path stored a hard-coded 0 and the write path wrote nowhere. Those are
// kernel-only routines in any case; from ring 3 this was never going to run.
//
// Actual LPT access in TR4W goes through uIO and inpout32.dll, which is a
// real driver. That path is untouched. (It used to say "DLPortIO /
// inpout32.dll"; DLPortIO.pas was the OLDER driver, superseded by the inpout32
// rewrite and deleted on 2026-09-08 -- it was in no project file and
// referenced by nothing.)

procedure OpenStationInformationWindow(const aOnAccept: TCabrilloSummaryAction);
begin
  ShowCreateCabrillo(aOnAccept);
end;

function ApplyOperatorLogin(const aCall: string): boolean;
var
   call: string;
begin
   (* See the declaration. The check is the leaf's (unit tested): a US
     prefix is held to the US form, anything else need only be a good call,
     and the call fits the operator column. *)
   call := UpperCase(Trim(aCall));
   Result := OperatorCallProblem(call) = '';
   if not Result then
      begin
      Exit;
      end;
   (* Before CurrentOperator is overwritten: a changed call makes the one
     going out the operator the swap command returns to. *)
   GPreviousOperator := PreviousOperatorAfterLogin(GPreviousOperator,
                                                   string(CharBufferText(CurrentOperator)),
                                                   call);
   SetCharBuffer(CurrentOperator, call);
   TR4WMainForm.pnlCurrentOperator.Caption := LclText(CharBufferText(CurrentOperator));
   Sheet.SaveRestartFile; // Issue 661 ny4i
   SendStationStatus(sstOperator);
end;

procedure PromptOperatorLogin;
var
   typed: CallString;
begin
   (* THE PROMPT IS BOUNDED BY THE FIELD, AND THE FIELD IS WRITTEN BY ITS OWN
     HELPER. This used to cap the prompt at 6 and then Move exactly 6 bytes
     into CurrentOperator: a 7+ character call could not be typed, and a
     shorter call after a longer one kept the old tail -- a 6-letter login
     over a 10-character MY CALL read as all ten, because the Move wrote no
     terminator. High(CurrentOperator) is the text the buffer can hold beside
     its NUL; SetCharBuffer bounds, terminates and encodes exactly as LogCfg
     does when it seeds this field from MY CALL. *)
   typed := QuickEditResponse(TC_CURRENT_OPERATOR_CALLSIGN, High(CurrentOperator));
   if length(typed) = 0 then
      begin
      Exit;
      end;
   (* The checks and the steps are ApplyOperatorLogin's, shared with the
     contest values window's Operator row and the swap command. *)
   if not ApplyOperatorLogin(string(typed)) then
      begin
      ShowMessage(TC_LOGINCALLDOESLOOKLIKECALLSIGN);
      end;
end;

procedure OpenListOfMessages;
begin
  ShowAltP;
end;

(* THE DVP -> DVK RENAME IS GONE, AND SO IS THE MECHANISM.

  RenameCommand read a key out of tr4w.ini, deleted it and wrote it back under
  a new name. It existed to carry three settings across a rename, in a file
  this program no longer writes and which is empty on a migrated station -- so
  it read nothing and did nothing, three times, on every start.

  All three rows live in settings\tr4w.json now (DVK ENABLE, DVK PATH, DVK
  RECORDER), where they arrived through the ordinary migration. A rename helper
  for the ini has nothing left to rename. *)

(* WHO RAISED PTT, AND ON WHICH RADIO (issue 547). PTTOff chose how to drop it
  from the settings, the mode and the active radio OF THAT MOMENT. With any of
  them changed since PTTOn, what had raised it stayed on: the keyer's PTT line
  after the radio's mode left CW with PTT VIA COMMANDS on, or a CAT TX after
  that option was switched off.

  PTTOn records it: the line in LogRadio (DrivePTTLine), the CAT TX in the
  radio's PTTHeldByCAT, the WinKeyer here. PTTOff does what it always did and
  then undoes whatever is still recorded, on the active radio and on the other
  one if PTTOn was for it. With nothing changed there is nothing left, so the
  lines and the commands are the same ones as before. *)
var
  GPTTHeldByWinKeyer: boolean = False;

(* Undo what is still up on aRadio. *)
procedure UndoHeldPTT(const aRadio: RadioPtr);
var
  undone: boolean;
begin
  if aRadio = nil then
     begin
     Exit;
     end;
  undone := False;
  if aRadio^.PTTHeldLine <> cklNone then
     begin
     undone := DrivePTTLine(aRadio, False);
     end;
  if aRadio^.PTTHeldByCAT then
     begin
     aRadio^.PTTHeldByCAT := False;
     if aRadio^.CATPTTKeyed then
        begin
        tPTTVIACATForRadio(aRadio, False);
        undone := True;
        end;
     end;
  if not undone then
     begin
     Exit;
     end;
  logger.Info('[PTT] %s: what PTT on had raised was dropped after a change of settings, mode or radio',
              [string(aRadio^.RadioName)]);
  aRadio^.tPTTStatus := PTT_OFF;
  if aRadio = ActiveRadioPtr then
     begin
     PTTStatusChanged;
     end;
  NoteTransmitEnded(aRadio);
end;

procedure PTTOn;
label
  DrawPTTLabel;
var
  // hand : HWND;
  TempPTTValue: Byte;
  TempPortInterface: PortInterface;
  TempByte: Byte;
begin
  DebugMsg('Enter MainUnit.PTTOn');
  if not Settings.Ptt.Enable then
     begin

     Exit;
     end;

  begin
    ActiveRadioPtr.PTTRaisedHere := True;
    (* A radio the WinKeyer does not key has its PTT somewhere else. *)
    if wkKeysRadio(ActiveRadioPtr) and wkTurnPTT(True) then
       begin
       GPTTHeldByWinKeyer := True;
       goto DrawPTTLabel;
       end;
    (* nil is the active radio, as in tPTTVIACAT, whose own memory is for TXON
      and WSJT-X. *)
    if tPTTVIACATForRadio(nil, True) then
       begin
       ActiveRadioPtr.PTTHeldByCAT := True;
       goto DrawPTTLabel;
       end;
    TempPortInterface := tGetPortType(ActiveRadioPtr.KeyerPortKind);
    if TempPortInterface <> NoInterface then
       begin
       if TempPortInterface = SerialInterface then
          begin
          (* WHICH LINE, AND ASSERT IT -- see LOGK1EA.DrivePTTLine. This built a
            Win32 escape code (SETRTS / SETDTR) and pushed it at a raw handle;
            choosing the line and choosing the direction are separate things
            now, and the port is the keyer's TSerialPort. *)
          if DrivePTTLine(ActiveRadioPtr, True) then
             begin
             goto DrawPTTLabel;
             end;
          Exit;
          end;

       DrawPTTLabel:
       logger.debug('Entering Main.PTTOn');
       ActiveRadioPtr.tPTTStatus := PTT_ON;
       PTTStatusChanged;
       (* ISSUE #97, TRIGGER 1: TR4W HAS ASSERTED PTT.  Every PTT TR4W raises
         comes through here -- the CPU keyer, the paddle, the footswitch port,
         digital, a DVK message -- and only once PTT has actually gone on.
         The paddle and footswitch arrive on their own threads; the call
         marshals. *)
       NoteTransmitStarting(ActiveRadioPtr);

       Sleep(Settings.Ptt.TurnOnDelay);
       end;
  end;
end;

procedure PTTOffByPresentState;
label
  DrawPTTLabel;
var
  PTT_value: Byte;
  TempPortInterface: PortInterface;
  TempByte: Byte;
begin
  DebugMsg('Enter MainUnit.PTTOff');
  if not Settings.Ptt.Enable then
     begin
     Exit;

     end;
  if IsCWByCATActive(ActiveRadioPtr) then // ny4i Issue 131
     begin
     DEBUGMsg('Stopping CW from PTTOff');
     ActiveRadioPtr^.StopSendingCW;
     goto DrawPTTLabel; // Fix this goto...Put the code below in an IF... TODO
     end;
  if wkKeysRadio(ActiveRadioPtr) and wkTurnPTT(False) then
     begin
     GPTTHeldByWinKeyer := False;
     goto DrawPTTLabel;
     end;
  (* NO RX FOR A PTT THAT IS UP ON THE LINE: no TX was sent for it. It went out
    where the mode had left CW since, and then the line was not dropped. *)
  if (ActiveRadioPtr.PTTHeldLine = cklNone) or ActiveRadioPtr.CATPTTKeyed then
     begin
     if tPTTVIACATForRadio(nil, False) then
        begin
        goto DrawPTTLabel;
        end;
     end;
  TempPortInterface := tGetPortType(ActiveRadioPtr.KeyerPortKind);
  if TempPortInterface <> NoInterface then
     begin
     if TempPortInterface = SerialInterface then
        begin
        if DrivePTTLine(ActiveRadioPtr, False) then
           begin
           goto DrawPTTLabel;
           end;
        Exit;
        end;

     DrawPTTLabel:
     ActiveRadioPtr.tPTTStatus := PTT_OFF;
     PTTStatusChanged;
     (* ...and has dropped it: the key-up TR4W began is over (issue #97). *)
     NoteTransmitEnded(ActiveRadioPtr);

     end;
end;

procedure PTTOff;
var
  radio: RadioPtr;
  other: RadioPtr;
begin
  radio := ActiveRadioPtr;
  other := @Radio1;
  if radio = @Radio1 then
     begin
     other := @Radio2;
     end;
  try
     PTTOffByPresentState;
  finally
     if GPTTHeldByWinKeyer then
        begin
        GPTTHeldByWinKeyer := False;
        wkTurnPTT(False);
        end;
     UndoHeldPTT(radio);
     radio^.PTTRaisedHere := False;
     (* THE OTHER RADIO, WHEN PTT WENT UP THERE BEFORE A RADIO SWAP -- but not
       under a CW message still being keyed on it: that one drops its own as it
       ends (PTTOffFor). *)
     if other^.PTTRaisedHere and
        not (ThreadStarted(CWThreadID) and (CPUKeyerRadio = other)) then
        begin
        UndoHeldPTT(other);
        other^.PTTRaisedHere := False;
        end;
  end;
end;

procedure PTTOnFor(const aRadio: RadioPtr);
begin
  if aRadio = ActiveRadioPtr then
     begin
     PTTOn;
     Exit;
     end;
  if (aRadio = nil) or (not Settings.Ptt.Enable) then
     begin
     Exit;
     end;
  if not DrivePTTLine(aRadio, True) then
     begin
     Exit;      (* no PTT line there: CW alone keys it, as in PTTOn *)
     end;
  aRadio^.tPTTStatus := PTT_ON;
  NoteTransmitStarting(aRadio);
  NoteTransmitChanged;      (* the message may have announced the key-up already *)
  Sleep(Settings.Ptt.TurnOnDelay);
end;

function PTTIsHeldOn(const aRadio: RadioPtr): boolean;
begin
  Result := False;
  if aRadio = nil then
     begin
     Exit;
     end;
  Result := (aRadio^.PTTHeldLine <> cklNone) or
            (GPTTHeldByWinKeyer and aRadio^.PTTRaisedHere);
  if (not Result) and aRadio^.CATPTTKeyed then
     begin
     Result := (aRadio^.tFactoryObject <> nil) and
               (not aRadio^.tFactoryObject.Supports(rcReadTXStatus));
     end;
end;

procedure PTTOffFor(const aRadio: RadioPtr);
begin
  if aRadio = ActiveRadioPtr then
     begin
     PTTOff;
     end;
  (* ASKED AGAIN, because the CW thread runs this and the main thread may swap
    the radios inside PTTOff, which reads ActiveRadioPtr as it goes. Releasing
    a line twice does no harm; missing it leaves a transmitter on. *)
  if (aRadio = nil) or (aRadio = ActiveRadioPtr) then
     begin
     Exit;
     end;
  (* PTT ENABLE off means that nothing is raised, not that what is up stays. *)
  if (not Settings.Ptt.Enable) and (aRadio^.PTTHeldLine = cklNone) and
     (not aRadio^.PTTHeldByCAT) then
     begin
     Exit;
     end;
  DrivePTTLine(aRadio, False);
  if aRadio^.CATPTTKeyed then
     begin
     tPTTVIACATForRadio(aRadio, False);
     end;
  aRadio^.PTTHeldByCAT := False;
  aRadio^.PTTRaisedHere := False;
  aRadio^.tPTTStatus := PTT_OFF;
  NoteTransmitEnded(aRadio);
end;

procedure CreateLogfile(aLine: string);
var
  aFileName: string;
  myFile: TextFile;
  aFilePath: string;
begin
  try
    //aLine := 'The line which you want to print. You can change this line dynamically by passing aLine as parameter to CreateLogfile function';
    aFileName := 'TR4WLogfile_' + FormatDateTime('dd-mm-yyyy', Now) + '.log';
    aFilePath := aFileName;
    AssignFile(myFile, aFilePath);
    try
      if FileExists(aFilePath) then
         begin
         Append(myFile)
         end
      else
         begin
         Rewrite(myFile);
         end;
      WriteLn(myFile, FormatDateTime('dd-mmm-yyyy hh:nn:ss.zzz', Now) + ': ' +
        ALine);
      Flush(myFile);
    except
    end;
  finally
    CloseFile(myFile);
  end;
end;
procedure DebugMsg(s: string);
begin
   if Assigned(logger) then
      begin
      logger.Debug(s);
      end;
end;

// These two functions are overloaded so on can call without any parameters to
// test the active radio. Or pass a ptr to the radio of one's choosing. If the
// radio pointer is nil, then it just uses the active radio.

function IsCWByCATActive(theRadio: RadioPtr): boolean; // ny4i Issue # 111
var
  ptr: RadioPtr;
begin
  if not Assigned(theRadio) then
     begin
     ptr := ActiveRadioPtr;
     end
  else
     begin
     ptr := theRadio;
     end;
  // TWO INDEPENDENT FACTS, both required.  ptr.CWByCAT is the OPERATOR's config
  // setting -- what they want.  rcCWByCAT is what the RADIO can do.  A user can
  // switch the option on for a radio that cannot key CW over CAT, and the
  // capability is what stops that.  (Was `RadioModel in RadioSupportsCWByCAT`.)
  // Asked of the RADIO OBJECT (HasCapability), not of a model-keyed table: a
  // string-id factory radio has RadioModel = NoInterfacedRadio, so the enum
  // lookup reported every capability as absent and CW-by-CAT was silently
  // skipped for it (TCI keyed nothing -- NY4I, 2026-08-03).
  Result := (ptr.CWByCAT) and ptr.HasCapability(rcCWByCAT);
end;

function IsCWByCATActive: boolean; // ny4i Issue # 111
begin
  Result := IsCWByCatActive(ActiveRadioPtr);
  // Call base function with active radio // ny4i Issue 111
end;

// ADIFDateStringToQSOTime, ADIFTimeStringToQSOTime moved to uADIF.pas (Issue #887).

(*
   THE MAPPING ITSELF MOVED to radioFactory\uRadioBand.pas (2026-09-24), beside
   its own inverse.  What stood here was a hand-maintained reverse of
   GetRadioBandFromBandType, in a unit no test can link, and the two halves had
   drifted the same way: NEITHER knew 222 MHz, 902 MHz or 1296 MHz.  An IC-9700
   on 1295.206 MHz reported rbNone, which arrived here as NoBand, and
   uRadioPolling's NoBand guard then held the display -- and CE.Band -- at 432.

   This is now reporting only.  Note the old `else` arm logged and then fell out
   with Result NEVER ASSIGNED, so an unmapped band returned whatever was on the
   stack: an arbitrary BandType, not NoBand.
*)
function GetTR4WBandFromNetworkBand(band: TRadioBand): BandType;
begin
  Result := GetBandTypeFromRadioBand(band);

  if (Result = NoBand) and not (band in [rbNone, rb60m, rb4m]) then
     begin
     (* rb4m and rb60m are excluded because BandType genuinely cannot name
        either -- 70 MHz is Region 1 only and Band60 is commented out of the
        enum -- so logging them would be a per-poll error line for a radio that
        is working.  Anything ELSE reaching here means a band was added to
        TRadioBand and not to the mapping, which is what uTestRadioBand's
        round-trip exists to stop. *)
     logger.Error('[GetTR4WBandFromNetworkBand] no BandType for TRadioBand ordinal %d',
       [Ord(band)]);
     end;
end;

// GetRadioBandFromBandType lives in radioFactory\uRadioBand.pas as of 2026-08-07.

procedure GetTRModeAndExtendedModeFromNetworkMode(netMode: TRadioMode; var mode:
  ModeType; var extMode: extendedModeType);
begin
  case netMode of
    rmNone:
      begin
      end;
    rmLSB:
      begin
        extMode := eLSB;
        mode := Phone;
      end;
    rmUSB:
      begin
        extMode := eUSB;
        mode := Phone;
      end;
    rmCW:
      begin
        extMode := eCW;
        mode := CW;
      end;
    rmFM:
      begin
        extMode := eFM;
        mode := FM;
      end;
    rmAM:
      begin
        extMode := eAM;
        mode := Phone;
      end;
    rmData:
      begin
        extMode := eData;
        mode := Digital;
      end;
    rmCWRev:
      begin
        extMode := eCW_R;
        mode := CW;
      end;
    rmDATARev:
      begin
        extMode := eData_R;
        mode := Digital;
      end;
    rmFSK:
      begin
        extMode := eRTTY;
        mode := Digital;
      end;
    rmAFSK:
      begin
        extMode := eRTTY;
        mode := Digital;
      end;
    rmPSK:
      begin
        extMode := ePSK31;
        mode := Digital;
      end;
    rmPSKRev:
      begin
        extMode := ePSK31;
        mode := Digital;
      end;
    rmFSKRev:
      begin
        extMode := eRTTY_R;
        mode := Digital;
      end;
    rmDV:
      begin
        extMode := eDStar;
        mode := Phone;
      end;
  else
    begin
      logger.Warn('[GetTRModeAndExtendedModeFromNetworkMode] Unhandled netMode from Net Object - Ord = %d', [Ord(netMode)]);
    end;
  end; // of case
end;

procedure StateSubmode(var aQso: ContestExchange; aRadioSubmode: ExtendedModeType);
const
  VOICE = [Phone, FM];
var
  radioMode: ModeType;
begin
  if (aQso.ExtMode = eNoMode) and (aRadioSubmode <> eNoMode) then
     begin
     radioMode := GetModeFromExtendedMode(aRadioSubmode);
     if (radioMode = aQso.Mode) or
        ((radioMode in VOICE) and (aQso.Mode in VOICE)) then
        begin
        aQso.ExtMode := SubmodeFromRadio(ContestIdentity(Contest), aRadioSubmode);
        end;
     end;
  FillMissingSubmode(ContestIdentity(Contest), aQso);
end;

function GetModeFromExtendedMode(extMode: ExtendedModeType): ModeType;
begin
  //ExtendedModeStringArray : array[ExtendedModeType] of string = ('CW', 'RTTY', 'FT8', 'FT4', 'JT65', 'PSK31', 'PSK63', 'SSB', 'FM', 'AM', 'MFSK', 'JS8', 'USB', 'SSB');
  case extMode of
    eCW, eCW_R: Result := CW;
    eSSB, eAM, eAM_N, eUSB, eLSB:
      Result := Phone;
    eFM, eFM_N, eDstar, eC4FM, eWFM: Result := FM;
  else
    Result := Digital;
  end;
end;

function DigitsIn(n: smallInt): byte;
// byte is 0 to 255 so more than enough, smallInt is -32768..32767
var
  isNegative: boolean;
begin
  isNegative := false;
  if n < 0 then
     begin
     isNegative := true;
     n := n * -1;
     end;
  if n > 9999 then
     begin
     Result := 5
     end
  else if n > 999 then
     begin
     Result := 4
     end
  else if n > 99 then
     begin
     Result := 3
     end
  else if n > 9 then
     begin
     Result := 2
     end
  else
     begin
     Result := 1;
     end;

  if isNegative then
     begin
     Result := Result + 1;
     end;
end;

(*----------------------------------------------------------------------------*)
// NY4I
// Note we cache last returned one to avoid a subsequent lookup since the
// contest most likely did not change. An example is an ADIF file import.

// GetContestByADIFName moved to uADIF.pas (Issue #887).

(* ProcessImportedSRX_String IS DELETED (M5a, 2026-10-01). It parsed a Field
  Day SRX_STRING ('1A EPA') into a class and a section, and NOTHING CALLED IT:
  no caller anywhere in the tree, so a Field Day import never did what it said.
  Reading a received exchange is the contest's, and arrives as
  ParseReceivedExchange on the two Field Day classes (M5b, design 3.2). *)

(* IsWin64 IS DELETED (2026-09-08), and it was here TWICE.

  The identical function stood in tree.pas and in MainUnit, and NOTHING in the
  tree called either one -- checked with the comment-blanking reader, so a
  mention inside a comment could not fool it. It asked whether a 32-bit build
  was running under WOW64, via GetProcAddress(GetModuleHandle(Kernel32),
  'IsWow64Process'), which is Windows and nothing but.

  Two copies of a routine nobody calls is the CLAUDE.md duplication rule with
  the volume turned up: copies drift, and these two had already begun to --
  same body, different formatting of the same stdcall declaration. Found by
  compiling for Linux, where both were among the last reasons two units named
  the Windows unit. *)

// Written in terms of the ENUM MEMBERS, not raw ordinals.  The previous version
// hard-coded 1..20 = COM, 21 = socket, 22..25 = LPT, which silently encoded the
// old port ceiling in a third place and had to be edited in lockstep with the
// enum -- exactly the kind of coupling that breaks when someone widens the range.
// (It was also already wrong at the top end: it claimed 22..25 were LPT1..LPT4,
// but only Parallel1..Parallel3 exist, so ordinal 25 was unreachable.)
(* ConvertPortTypeToCOMString MOVED, 2026-09-10, and narrowed on the way.

  It is uPortAddress.SerialDeviceName now -- the one place that turns a
  configured port into the name an operating system answers to.  It lived here
  because MainUnit is where the Win32 UI lived, which meant the four other
  units that needed the same rule could not reach it without dragging the whole
  main window in.  All four wrote their own copy instead.

  NARROWED because the other two arms were dead: its single caller, in
  LOGRADIO, used it only inside an `in SerialPorts` test, so the 'socket' and
  'LPTn' spellings had no reader. *)
begin
// The {$IF tDebugMode} SetNewMemMgr call that stood here went with the custom
// memory manager -- see the note where those hooks used to be defined.

end.

