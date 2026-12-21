{ Copyright Dmitriy Gulyaev UA4WLI 2015.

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
unit TF;
{$I tr4w.inc}
{$IMPORTEDDATA OFF}
interface

uses

  VC,
  utils_text,
(* WINDOWS IS GATED NOW, AND THAT IS WHAT MAKES THE GATE ON CreateRichEdit
    REAL. A unit whose CODE is behind {$IFDEF WINDOWS} but whose USES clause is
    not can never compile anywhere else -- the compiler fails on the clause and
    never reaches the code. NY4I: "do you also need to put ifdef windows around
    the windows uses declaration?" Yes, and without it the rest is decoration.

    What is still behind it: CreateRichEdit, which builds the RICHED32 control
    that MMTTY -- a separate Windows program -- writes into. LCLType carries
    the types (HWND, MAXWORD) for every widget set. *)
{$IFDEF WINDOWS}
  Windows,
  Messages,     // WM_SETFONT, for CreateRichEdit -- gated with what uses it
{$ENDIF}
  LCLType,
  Classes,      // TFileStream -- EnumerateLinesInFile reads rather than maps
  DateUtils,    // EncodeDateTime / DecodeDateTime / LocalTimeToUniversal
  SysUtils,
  uTR4WStrings;

(* A CONFIG SPELLING TABLE, and the type that makes indexing one safe.

  Fifty-four enumerated settings are written by NAME in the config file --
  RATE DISPLAY = QSO POINTS, DUPE CHECK SOUND = ..., every port and category.
  Each has an `array[SomeEnum] of PAnsiChar` of its spellings, and uCFG's
  ListParamArray holds the address of each one in an UNTYPED Pointer.

  TYPED HERE SO THE COMPILER COMPUTES THE STRIDE. Three sites reached into
  those tables by hand, and one of them stepped by a hardcoded 4 -- a live
  crash on every 64-bit target. Indexing a typed array pointer cannot get an
  element size wrong, because no programmer is computing it.

  THE UPPER BOUND IS A TYPE, NOT A LIMIT: the caller passes the real high
  index, which is what lpLength stores. It is deliberately larger than any of
  the fifty-four tables; the largest enum here has well under 256 members.

  THIS IS NOT THE SHAPE WE WOULD CHOOSE. See the note above ListParamArray in
  uCFG for what a settings model would look like instead and what blocks it. *)
type
   (* TCfgSpellings / PCfgSpellings ARE GONE. They were
     `array[0..255] of PAnsiChar` and a pointer to one, so every spelling
     table in the program had to be an array of POINTERS in order to be
     passed by address -- and the count had to travel beside it as a separate
     aHighIndex argument, because a pointer does not know how long its array
     is. GetValueFromArray takes an open array of string now, which carries
     its own bounds. *)

   (* AND ITS SIBLING: a ckArray setting is a DISCRETE ALLOW-LIST of integers
     rather than a set of spellings -- the legal row counts, the legal CW speed
     increments. Same table shape, same reason to be typed. *)
   TCfgAllowedInts = array[0..255] of Integer;
   PCfgAllowedInts = ^TCfgAllowedInts;

type
  MYDLGTEMPLATE = packed record
   {04}Style: DWORD;
   {04}dwExtendedStyle: DWORD;
   {02}cdit: Word;
   {02}X: SHORT;
   {02}Y: SHORT;
   {02}cx: SHORT;
   {02}cy: SHORT;
{18}
{04}d: Word;
{
b:byte;
b2:byte;
bbb: array[0..5] of Byte;
c80: array[0..3] of Byte;
    fn: array[0..170] of AnsiChar;
  }end;

  (* ONE LINE OF A FILE, HANDED OVER AS THE ShortString ITSELF (pointer audit
    P16, 2026-11-05). It was `procedure(Line: PShortString)` -- a pointer to
    the engine's buffer, dereferenced in every callback. A `var` parameter is
    the same buffer with the compiler checking it: four of the eight (the
    initial-exchange, HELLO.DAT, .cfg and .dom loaders) edit their line in
    place (RemoveFirstString, GetRidOf...Spaces), and the
    engine refills the whole buffer for the next line, so an edit never
    reaches it (uTestEnumerateLines). Not `const string` yet: this unit's
    string is UnicodeString, and passing .dom and .cfg bytes through it would
    convert every non-ASCII byte by code page and back. *)
  TEnumLinesFunc = procedure(var aLine: ShortString);

  (* ONE LINE OF A FILE AS A STRING, WHOLE -- issue 302, 2026-11-12. For a
    reader that turns each line into a string anyway (the contest .cfg, whose
    values reach the settings object as strings). The bytes are decoded
    exactly as a ShortString line is when its reader converts it -- through
    AnsiString, by DefaultSystemCodePage -- so the only difference is that a
    line longer than 255 bytes is not cut. *)
  TEnumTextLinesFunc = procedure(var aLine: string);

const
  LB_STYLE_1                            = LBS_NOTIFY or LBS_OWNERDRAWFIXED or LBS_NOINTEGRALHEIGHT or LBS_MULTICOLUMN or WS_CHILD or WS_VISIBLE or WS_VSCROLL or WS_HSCROLL or WS_TABSTOP;
  LB_STYLE_2                            = LBS_NOTIFY or LBS_OWNERDRAWFIXED or LBS_HASSTRINGS or LBS_NOINTEGRALHEIGHT or LBS_MULTICOLUMN or WS_CHILD or WS_VISIBLE or WS_VSCROLL or WS_HSCROLL or WS_TABSTOP;
  LB_STYLE_3                            = LBS_NOTIFY or LBS_MULTIPLESEL or LBS_HASSTRINGS or LBS_NOINTEGRALHEIGHT or WS_CHILD or WS_VISIBLE or WS_VSCROLL or WS_TABSTOP;

  Ten                                   : Double = 10.0;
  Layout                                : array[0..9] of AnsiChar = ('0', '0', '0', '0', '0', '4', '0', '9', #0, #0);
  UNKNOWNTYPE                           = 255;
const
  LISTVIEW                              = 'SysListView32';
  ES_SAVESEL                            = $00008000;
var
//  StrCompCOUNT                     : integer;
  tempDLGTEMPLATE                       : MYDLGTEMPLATE;
  Shell32LibHandle                      : DWORD;

  tempprintfBuffer                      : array[0..4096 - 1] of AnsiChar;   // To use with wsPrintfBuffer Issue 601 ny4i
  MillisecondsBuffer                    : array[0..31] of AnsiChar;
  TempBuffer1                           : array[0..255] of AnsiChar;
  TempBuffer2                           : array[0..255] of AnsiChar;
  SetDlgItemTextBuffer                  : array[0..255] of AnsiChar;
  // TelnetBuffer (20 KB, array[0..4096*5-1] of AnsiChar) is GONE.  It was the
  // DX cluster's shared receive buffer: the socket wrote into it, the line
  // scanner chopped it up in place, and the spot decoder read it by fixed
  // offset -- which is why the decoder could not run anywhere the global was
  // not live.  The transport now delivers whole lines and the decoder takes
  // one as a parameter (uDXClusterClient / uTelnet.ProcessDX).
  spotsBuffer                            : array[0..4096 * 5 - 1] of AnsiChar;
  (* 131072 = uNetFraming.NET_RECEIVE_BUFFER_SIZE (protocol 5): room for a whole
    maximum wire frame (6 + 60000 bytes) beside the tail of the previous read.
    TF cannot name uNetFraming; uTestNetFraming pins the two equal. *)
  NetBuffer                             : array[1..131072] of AnsiChar;
  SYSERRORBUFFER                       : array[0..255] of AnsiChar;


  FreqToPCharBuffer                     : array[0..15] of AnsiChar;


  GetTimeStringBuffer                   : array[0..31] of AnsiChar;
  SystemTimeToStringBuffer              : array[0..31] of AnsiChar;
  GetFullTimeStringBuffer               : array[0..31] of AnsiChar;
  IQPrompt                              : array[0..63] of AnsiChar;

{$IFDEF WINDOWS}
(* WINDOWS ONLY, DECLARATION AND ALL.  Its one caller is the MMTTY window, and
  MMTTY is a separate Windows EXE showing its output in a RICHED32 control --
  there is nothing to create anywhere else.  Gating the DECLARATION rather than
  just the body is what lets TF stop naming HWND. *)
function CreateRichEdit(hwndParent: HWND): HWND;
{$ENDIF}

function EnumerateLinesInFile(const FileName: string; Func: TEnumLinesFunc; UpperCase: boolean): boolean;
(* EnumerateLinesInFile's twin for TEnumTextLinesFunc: the same file lookup,
  the same lines (a run of CR/LF ends one, an empty line is skipped), and the
  same ASCII-only upper-casing -- with no 255-byte cut. One scanner serves
  both. *)
function EnumerateTextLinesInFile(const FileName: string; Func: TEnumTextLinesFunc;
                                  aUpperCase: boolean): boolean;
(* THE ONE LINE SCANNER the two enumerators above use: the next line of raw
  from aPos (its start and length, aPos moved past it), False when nothing is
  left. A run of CR and LF ends a line; an empty line is never delivered.
  In the interface since 2026-12-07, for its second caller
  (uMessageImport, which reads a .cfg's message lines as bytes), and so is
  the reader below: the whole file as bytes, True when it was found, read
  and is not empty. A name with no directory is looked for under the log
  directory, then the program directory. *)
function ReadLinesFile(const FileName: string; out raw: TBytes): boolean;
function NextLineSpan(const raw: TBytes; var aPos: integer;
                      out aStart, aLength: integer): boolean;
function tGetDateFormat(DT: TQSOTime): string;
(* aSetting NAMES THE SETTING THAT PRODUCED THE PATH, when one did.

  A path and "could not find this file" told NY4I nothing about where the
  path came from (Linux Mint, 2026-09-20) -- and the path in that case was
  visibly wrong, which is exactly when knowing which setting built it is the
  whole diagnosis. Empty for the callers where no setting is responsible. *)
procedure UnableToFindFileMessage(FileName: string; aSetting: string = '');
(* SET A FIXED CHARACTER BUFFER FROM A STRING, BOUNDED BY THE BUFFER ITSELF.

  THE REPLACEMENT FOR TF's C-sprintf FACADE at the call sites that only ever
  built a file name: `TF.Format(TR4W_CTY_FILENAME, '%sCTY.DAT', TR4W_PATH_NAME)`
  becomes `SetCharBuffer(TR4W_CTY_FILENAME, TR4W_LOG_PATH_NAME + 'CTY.DAT')`.

  AN OPEN ARRAY, WHICH IS THE WHOLE POINT. `High(aBuf)` is the real bound of
  whatever was passed, so the truncation is correct for any buffer and there is
  no size parameter for a caller to get wrong -- the failure mode the Win64
  plan and CLAUDE.md both name:

      instead of  procedure F(var buf; size: integer)
      write       procedure F(var buf: array of AnsiChar)

  NUL-TERMINATED, because every reader of these buffers is still a C-style
  walker or a PAnsiChar cast. That is the next slice, not this one.

  TRUNCATION IS SILENT AND DELIBERATE, matching what the sprintf it replaces
  did with a fixed buffer -- MAX_PATH is the bound, and a path longer than that
  cannot be opened anyway. *)
(* SetCharBuffer / CharBufferText / CharBufferSlice MOVED TO utils_text
  (2026-09-14). They are leaf string helpers and TF is NOT a leaf -- it
  pulls the LCL and the config model in behind it, which is why the unit
  TESTS could not link them and they went unverified. utils_text is
  already in tr4w_unit_tests.lpr. *)

procedure DeleteSlashes(var aBuf: array of AnsiChar);
function SetParameterInArray(aAllowed: PCfgAllowedInts; aHighIndex: integer; aVar: PInteger; ValueToSet: integer): boolean;
function GetGUID: string;

function GetValueFromArray(const aSpellings: array of string; const CMD: string): Byte;
(* GetNumberFromCharBuffer IS GONE. Its one caller, tree.ValidRST, reads the
  RST through utils_text.LeadingInt now -- which stops at the string's length
  where this pointer walk did not. *)
procedure tLoadKeyboardLayout;
(* GetContestFromString IS GONE (Q108 S2, 2026-10-16). Its one caller, the
  log repository, asks uContestNames.ContestFromName -- the rule it only
  forwarded to. Keeping it would have made TF, which tr4wserver links, pull
  the contest registry in behind uContestNames. *)
function STToInt64(St: SYSTEMTIME): int64;
function RealToStr2(Num: REAL): string;
(* PCharToInt IS GONE -- it is utils_text.LeadingInt, which takes a string.
  TF cannot be unit-tested (it links the LCL and the settings model), and a
  second byte-identical copy of it sat in uCTYDAT. One implementation, in a
  leaf, with tests. *)
function BooleanToStr(b: boolean): string;
//function CenterString(s: string; count: byte): string;
procedure strU(var Str: OpenString);
function IntegerBetween(v: integer; i: integer; k: integer): boolean;

// ValExt removed -- see the note at its old implementation site.  Callers use
// the RTL `Val` intrinsic, which is what uCTYDAT already does.

type
   (* THE SHAPE OF A WORKER THREAD'S BODY, STATED SO THE COMPILER CHECKS IT
     (pointer audit P1 / defect D2, 2026-10-16).

     This was `Pointer` until 2026-10-16 -- the same as FPC's Windows-unit
     TFNThreadStartRoutine -- and the trampoline CALLED it as this type. So
     the compiler checked nothing, and ten of the fifteen targets were
     parameterless register-convention procedures. Disassembling
     tWorkerThreadTrampoline showed what that did on i386: the trampoline
     pushes one argument and, after the call, pops its SEH frame by ESP, not
     by EBP. A callee returning with a plain `ret` left ESP four bytes low, so
     on every such thread's EXIT the trampoline wrote the thread parameter
     (nil) into FS:[0] -- the head of that thread's exception chain -- and
     restored EBX/ESI/EDI from the wrong slots. The thread's exit code was
     whatever happened to be in EAX.

     Typed, every wrong target is a compile error, so it cannot come back. The
     parameter is whatever tCreateThread's aParameter carried (nil unless the
     caller passed one); the result is the thread's exit code, 0 by
     convention. stdcall is meaningful on i386 and ignored on x86_64. *)
   TTR4WThreadStart = function(aParameter: Pointer): DWORD; stdcall;

{ START A WORKER THREAD WHOSE FAULTS ARE NOT SILENT, AND WHOSE ALLOCATIONS ARE
  NOT A RACE.  Two defects, both measured on 2026-08-23, both fixed by routing
  through the RTL instead of calling CreateThread directly.  See the body. }
function tCreateThread(lpStartAddress: TTR4WThreadStart; var lpThreadId: TThreadID; Quiet: boolean = False; aParameter: Pointer = nil): TThreadID;

(* "IS THERE A THREAD" AND "THERE IS NO THREAD", AS FUNCTIONS (2026-09-08).

  Two reasons these are not written inline as `<> 0` at each site.

  FIRST, THE COMPARISON IS NOT PORTABLE. TThreadID is a POINTER on the BSD and
  macOS RTL and an integer on Windows and Linux, so `aThread <> 0` is a type
  error there -- "Operator is not overloaded: TThreadID = ShortInt". Comparing
  at pointer width is correct everywhere, and doing it in one place beats
  casting at a dozen call sites.

  SECOND, AND WORSE, THE TREE HAD TWO DIFFERENT SENTINELS AND ONE OF THEM WAS
  WRONG. uYCCCSO2R used 0; logk1ea's paddle/footswitch thread used
  feInvalidHandle -- that is -1, INVALID_HANDLE_VALUE, a FILE-handle sentinel
  applied to a thread. BeginThread returns ZERO on failure on every platform
  FPC targets, so -1 was never a value that could arrive, and the guard
  `if tPaddleFootSwitchThread <> INVALID_HANDLE_VALUE` was TRUE even before a
  thread had ever been started.

  A global starts zero-filled, which is why the declarations lose their
  initialisers rather than gaining a cast: zero already means "no thread". *)
function ThreadStarted(const aThread: TThreadID): boolean;
procedure ClearThread(var aThread: TThreadID);

(* WAIT FOR A THREAD'S "RUNNING" FLAG TO DROP, until aDeadline (GetTickCount64).
  True when it dropped, False when the deadline passed first.

  THE FLAG, NOT THE HANDLE, because the flag is the one answer every platform
  has: the creator sets it BEFORE tCreateThread and the thread clears it in a
  finally as it leaves.  20 ms slices; the slice only bounds how late the drop
  is noticed.  It does NOT pump messages, so a thread that waits on the main
  thread (SendMessage, Synchronize) holds the caller to the deadline -- a
  thread that only queues (QueueAsyncCall, RequestMainThreadJob) is safe.

  Shared by the radio poller's stop (logsubs2.WaitForPollingThreadFlag) and the
  WinKeyer's (uWinKey.wkStop). *)
function WaitForFlagToClear(var aFlag: Boolean; const aDeadline: QWord): boolean;

//function tgethostbyname(h_Name: PAnsiChar): PAnsiChar;
(* tDialogBox IS DELETED (2026-08-31).  Its last live caller went with the
   Cabrillo summary dialog; the one that LOOKS like a caller, in MainUnit's
   SelectFileOfFolder, has been inside a brace comment for years.  It also held
   the only remaining reference to the CreateCabrilloWindow global, which is
   why both go in the same commit. *)
(* tWM_SETFONT IS GONE.  It wrapped one SendMessage and had exactly one caller
  -- CreateRichEdit, three lines below its own body -- so it was a name for a
  line rather than an abstraction, and it cost TF two more HWNDs in its
  interface.  The send is now written where it happens. *)

function SystemTimeToString(SysTime: SYSTEMTIME): string;

//function StrLen(const Str: PChar): Cardinal;
{ tWindowsExist MOVED to uWindowTable -- it reads the window table, and TF is
  in tr4wserver's unit graph. }


procedure showwarning(Text: string);
procedure ShowSysErrorMessage(const ID: string);


//function tr4w_GetTimeString: PChar;
function RITFreqToPchar(i: integer): string;
function FreqToPChar(i: integer): string;
function FreqToPChar2(i: integer): string;
function FreqToPCharWithoutHZ(i: integer): string;
//function InitSysMonthCal32: boolean;
function MillisecondsToFormattedString(msecs: Cardinal; WithMsec: boolean): string;

//function Pos(Substr: string; S: string): Integer;
procedure InvertBoolean(var b: boolean);
(* inttopchar IS GONE. It returned a PAnsiChar into IntToPCharBuffer, one
  buffer shared by every caller, so its result was valid only until the next
  call anywhere. Every caller wanted the text -- IntToStr is the RTL's. *)
(* DragWindow IS GONE (2026-09-07). It posted WM_SYSCOMMAND / SC_MOVE to hand
  a drag to the system's own move loop -- a Win32 idiom carried over from the
  original program, and not how an LCL application moves a window.

  Its one caller, TTR4WMainForm.MainFormMouseDown, does the drag itself now
  with OnMouseDown/Move/Up. That is portable, it can be driven by a test, and
  it shares the edge-snap rule with the caption drag (uWindowSnap). *)
//procedure SaveStructure(Address: Pointer; Count: integer; FileName: string);
//function tShellexecute(HWND: HWND; Operation, FileName, Parameters, Directory: PChar; showCmd: integer): hInst; // 4.75.3

function tOpenFileForRead(var h: THandle; const FileName: string): boolean;

(* Fill a SYSTEMTIME with the CURRENT UTC, from the RTL.

  The portable replacement for Windows.GetSystemTime, and it was already
  here serving this unit's own GetTime and GetDate. Exported on 2026-09-08
  because the multi-op network time-sync in MainUnit wants exactly the same
  thing, and a second copy of it is the last thing that code needs. *)
procedure FillSystemTimeUTC(var St: SYSTEMTIME);

procedure GetTime(var Hour, Minute, Second, Sec100: Word);
procedure GetDate(var Year, Month, Day, DayOfWeek: Word);

{$EXTERNALSYM Format}
{ THESE ARE cdecl wsprintf WRAPPERS, and every parameter is 8-bit.

  So a caller passing a TC_/RC_ constant as the format string has to write
  PAnsiChar(WinAnsi(TC_WHATEVER)) since 2026-08-27, when those constants
  became resourcestrings. There are 38 such call sites and the cast is on the
  FORMAT STRING only -- the buffers being written are AnsiChar arrays, so the
  whole path is 8-bit and the conversion changes nothing that was not already
  8-bit. It does mean a non-Latin format string is degraded here, which is a
  real limit of the Win32 display path and goes away with it.

  Prefer SysUtils.Format in new code: it takes a string, takes its arguments
  as an array of const rather than by cdecl varargs, and cannot be handed the
  wrong argument type without the compiler noticing. }
(* THE C-sprintf FACADE IS GONE -- 2026-09-14.

  Twenty-one `Format` overloads, each declared twice, every one of the shape

      function Format(Output: PAnsiChar; Format: PAnsiChar; ...): integer; cdecl;

  a hand-written wsprintfA whose callers wrote into a fixed buffer and read the
  returned LENGTH back out. It was 176 of the tree's 578 live PChar mentions --
  thirty percent of the whole Win64 string problem in one facade.

  WHAT REPLACED IT, by call shape:

    building a file name     SetCharBuffer(buf, <string expression>)
    filling a ShortString    plain assignment; the compiler writes the length
    a message for a dialog   SysUtils.Format, with no buffer at all

  AND IT TOOK THREE LATENT BUGS WITH IT. PAnsiChar(AnsiString(x)) and
  PAnsiChar(LclText(x)) take the address of a TEMPORARY -- two of them on one
  line in uNewContest, two more in logwind. A pointer into a ShortString's
  characters (@x[1]) has no terminator, so a printf-alike reads past the value
  until it meets someone else's zero byte; that is the "Mult needs for N6TNYC"
  screenshot in logedit and it was live in uQTCS's QTC sender too.

  THE ZERO-PADDING RULE SURVIVED, measured rather than assumed: FPC reads a
  PRECISION on an integer as a minimum digit count padded with ZEROS, which is
  what wsprintfA did, so '%.4u' still sends 0007 as CW. '%04u' would have sent
  '   7' -- see the note on FormatArray in uQTCS. *)




//function pos(Substr: string; s: string): integer;
const
  shell32                               = 'shell32.dll';
  { $ E X TERNALSYM Shell Execute}
  //function Shellexecute(HWND: HWND; Operation, FileName, Parameters, Directory: PChar; showCmd: integer): hInst; stdcall;
  { $ E X TERNALSYM Extract IconEx }
  //function ExtractIconEx(lpszFile: PChar; nIconIndex: integer; var phiconLarge, phiconSmall: HICON; nIcons: UINT): UINT; stdcall;

implementation

uses Log4D, uFreqTimeFormat, uStrSearch,   // Issue #997: freq/time formatters + PChar search helpers extracted + golden-tested
     uCrashLog,   // LogCaughtException, OnMainThread, ReportOffMainThread
     (* THE LCL'S DIALOGS, for showwarning, and uMainThread to get onto the
       main thread first. This does not undo the weight this unit is careful
       about: what it avoids is MainUnit and the radio factory behind it, not
       the LCL, which all three programs -- the app, tr4wserver and the unit
       tests -- link already. *)
     Dialogs,
     uAppStrings,   // SFileNotFoundThere
     uAppPaths,     // ContestFileFolder -- a file kept beside the log
     uMainThread;

// Own Log4D logger (initialized at the foot of this unit), replacing the former
// MainUnit.logger borrow.  MainUnit was used for NOTHING ELSE here -- three
// logger calls were the whole dependency -- and it is the heaviest edge in the
// program: TF -> MainUnit -> LOGRADIO -> uFactoryRadioBase -> the entire radio
// factory.  Anything wanting TF's formatting helpers had to link all of that.
//
// Same treatment, and the same reason, as uMults (Issue #1034).  It is what
// lets TR4WServer -- which needs exactly three TF routines (STToInt64,
// ShowSysErrorMessage, tOpenFileForRead) and no radio code whatsoever -- build
// as a standalone D12 EXE.
//
// Log4D hands back a logger for the category, wired to the same appenders, so
// these lines still land in tr4w.log; they now carry their own category name
// instead of the generic one, exactly as the radio drivers do.
var
  logger: TLogLogger;























//uses mainunit;

// SysErrorMessage removed (D12): use SysUtils.SysErrorMessage (returns a
// trimmed string). TF's version was a duplicate that returned PAnsiChar into a
// static buffer, untrimmed; the trailing-CRLF difference is cosmetic.

(* Shows the warning once we are known to be on the main thread. Called
  directly, or through uMainThread when showwarning was reached from a worker.
  aData is a PString this routine owns and disposes. *)
type
  (* ^string, NOT PString. FPC declares PString as ^AnsiString under {$H+},
    so carrying our UTF-16 text through one would narrow it on the way in and
    widen it again on the way out -- a round trip through the system code page
    for no reason, in the one path that exists to report a problem. *)
  PWarningText = ^string;

procedure ShowWarningOnMainThread(aData: PtrInt);
var
  text: PWarningText;
begin
  text := PWarningText(aData);
  try
     MessageDlg('TR4W', LclText(text^), mtWarning, [mbOK], 0);
  finally
     Dispose(text);
  end;
end;

procedure showwarning(Text: string);
var
  carried: PWarningText;
begin
  logger.Warn(Text);

  // Silent/batch export (/EXPORT) runs headless with no operator to dismiss a
  // modal -- a MessageBox would block the run indefinitely (e.g. the ARRL10 /
  // Winter Field Day "LOCATION field is empty" check in PostUnit). The warning
  // is already in the log above; skip the modal in that mode.
  (* AND A RUN WITH NO OPERATOR AT ALL -- the unit tests (VC's
    WarningsHaveNoOperator, issue #138). *)
  if tSilentExport or WarningsHaveNoOperator then
     begin
     Exit;
     end;

  (* THE THREAD GUARD LIVES HERE, not at the call sites, because at least one
    caller is not on the main thread: uRadioIcomBase warns about CI-V Transceive
    being off from inside the CI-V parser, which runs on TReadingThread.

    MessageBoxW did not care -- Win32 will put up a message box from any thread,
    on that thread's own modal loop. An LCL MessageDlg is not safe that way, so
    swapping one for the other at the call site would have turned a working
    warning into an intermittent fault in a driver. Marshalling in the one place
    every warning already passes through makes every caller safe, including the
    ones nobody has audited.

    MB_SYSTEMMODAL and MB_TOPMOST are gone with the Win32 call. They existed to
    beat TR4W's always-on-top main window; an application-modal LCL dialog does
    not need them -- the same reasoning YesOrNo recorded when it converted. *)
  if OnMainThread then
     begin
     MessageDlg('TR4W', LclText(Text), mtWarning, [mbOK], 0);
     Exit;
     end;

  New(carried);
  carried^ := Text;
  RunOnMainThread(@ShowWarningOnMainThread, PtrInt(carried));
end;

function FreqToPChar2(i: integer): string;
begin
  // D12: returns native string; same %u.%u digits the wsprintf path produced.
  Result := SysUtils.Format('%u.%u', [i div 1000, (i mod 1000) div 100]);
end;

function RITFreqToPchar(i: integer): string;
var absI: integer;
begin  // This does not handle negative numbers very well.
   // D12: returns native string; format specs unchanged (%2u space-pad width 2)
   // so the display is byte-identical to the wsprintf path, quirk and all.
   // %.2u zero-pads the hundredths (min 2 digits) so 2060 -> "2.06" and -1080 ->
   // "-1.08". The old %2u space-padded to width 2, so a leading-zero hundredths
   // digit rendered as a space ("2. 6", "-1. 8"); it only surfaced once positive
   // RIT started displaying. (190 -> "0.19" is unchanged.)
   if i < 0 then
      begin
      absI := i * -1;
      Result := SysUtils.Format('-%u.%.2u', [absI div 1000, (absI mod 1000) div 10]);
      end
   else
      begin
      Result := SysUtils.Format('%d.%.2u', [i div 1000, (abs(i) mod 1000) div 10]);
      end;
end;

function FreqToPChar(i: integer): string;
begin
  // Issue #997: extracted to uFreqTimeFormat (golden-master tested).
  Result := uFreqTimeFormat.FreqToPChar(i);
end;

function FreqToPCharWithoutHZ(i: integer): string;
begin
  Result := uFreqTimeFormat.FreqToPCharWithoutHZ(i);   // Issue #997: extracted
end;

{
}

function GetGUID: string;   // Returns 32-char lowercase hex, no dashes or braces
var
   MyGUID: TGUID;
begin
   Result := '';
   (* 0, not S_OK. SysUtils declares CreateGUID for every platform and it
     returns 0 on success -- S_OK is the same value, but the NAME comes from
     ActiveX, which was the last Windows-only unit in this clause and was
     imported for this one comparison. *)
   if CreateGUID(MyGUID) <> 0 then
      begin
      logger.Warn('Could not create GUID');
      Exit;
      end;
   Result := LowerCase(
      Format('%.8x%.4x%.4x%.2x%.2x%.2x%.2x%.2x%.2x%.2x%.2x',
         [MyGUID.D1, MyGUID.D2, MyGUID.D3,
          MyGUID.D4[0], MyGUID.D4[1], MyGUID.D4[2], MyGUID.D4[3],
          MyGUID.D4[4], MyGUID.D4[5], MyGUID.D4[6], MyGUID.D4[7]]));
   logger.Debug('GUID created %s', [Result]);
end;




function MillisecondsToFormattedString(msecs: Cardinal; WithMsec: boolean): string;
begin
  // Issue #997: extracted to uFreqTimeFormat (golden-master tested).
  Result := uFreqTimeFormat.MillisecondsToFormattedString(msecs, WithMsec);
  //  MessageBox(0, Result, '���������', MB_OK);

end;

procedure InvertBoolean(var b: boolean);
begin
  b := not b;
end;

{------------------------------------------------------------------}
{  Function to convert int to string. (No sys utils = smaller EXE)  }
{------------------------------------------------------------------}
{
}

function RealToStr2(Num: REAL): string;
begin
  //procedure Str(X [: Width [: Decimals ]]; var S);
  Str(Num: 2: 2, Result);
end;

// IntToStr removed (D12): use SysUtils.IntToStr -- the custom ShortString
// version existed only to avoid linking SysUtils ("smaller EXE"), obsolete now.

function BooleanToStr(b: boolean): string;
begin
   Result := 'FALSE';
   if b then
      begin
      Result := 'TRUE';
      end;
end;

{  Function to convert string to int. (No sys utils = smaller EXE)  }
{------------------------------------------------------------------}

// StrToInt removed (D12): callers now use SysUtils.StrToIntDef(s, 0), which
// preserves the old lenient "invalid -> 0" behavior (TF's version ran Val and
// discarded the error code). SysUtils.StrToInt is NOT equivalent -- it raises.



{
}

{
}
{
}

{From System}

{
function Pos(Substr: string; S: string): Integer;
begin
   Result := Pos_JOH_IA32_6(Substr,s);
end;
}

//function Shellexecute; EXTERNAL shell32 Name 'ShellExecuteA';
//function ExtractIconEx; EXTERNAL shell32 Name 'ExtractIconExA';
{
}

function STToInt64(St: SYSTEMTIME): int64;
begin
  (* MILLISECONDS SINCE 1601-01-01, which is what the FILETIME this replaces
    counted -- SystemTimeToFileTime gives 100-nanosecond ticks from that epoch
    and the old code divided by 10,000.

    The epoch does not actually matter to the only caller: uSynTime computes
    NTP offsets as STToInt64(t2) - STToInt64(t1), so any consistent origin
    would do. It is kept anyway, because a function that returns "milliseconds
    since 1601" and one that returns "milliseconds since something" are not
    the same function, and TR4WServer links this too.

    A malformed SYSTEMTIME -- month 0 from a truncated packet -- used to make
    SystemTimeToFileTime fail and leave TEMPFILETIME uninitialised, so the
    result was whatever the stack held. It reports and returns 0 now. *)
  Result := 0;
  try
     Result := MilliSecondsBetween(EncodeDateTime(St.wYear, St.wMonth, St.wDay,
                                                  St.wHour, St.wMinute,
                                                  St.wSecond, St.wMilliseconds),
                                   EncodeDate(1601, 1, 1));
  except
     on E: EConvertError do
        begin
        if logger <> nil then
           begin
           logger.Warn('[STToInt64] unusable SYSTEMTIME %d-%d-%d %d:%d:%d',
                       [St.wYear, St.wMonth, St.wDay,
                        St.wHour, St.wMinute, St.wSecond]);
           end;
        end;
  end;
end;
{
function tgethostbyname(h_Name: PAnsiChar): PAnsiChar;
var
  myhostent                        : Phostent;
begin
  Result := nil;
  myhostent := WinSock2.gethostbyname(h_Name);
  if myhostent <> nil then Result := iNet_ntoa(PInAddr(myhostent^.h_addr_list^)^);
end;
}

function SystemTimeToString(SysTime: SYSTEMTIME): string;
begin
  // Issue #997: extracted to uFreqTimeFormat (golden-master tested).
  Result := uFreqTimeFormat.SystemTimeToString(SysTime);
end;

procedure tLoadKeyboardLayout;
begin
  // showint(loword(GetKeyboardLayout(0)));
  // 68748313 - $4190419-rus
  // 67699721 - $4090409-eng
  {
  Hello Dmitriy,

and thank you for considering adding the Scandinavian characters. The
value of GetKeyboardLayout = 1245108 .

> and please tell me value of 'GetKeyboardLayout = ' in caption of the
> main window in TR4W.

73 and Happy New Year!

Jari OH6BG
//  Showint(LoWord(1245108));//65460   - $FFB4
  }
//  if LoWord(GetKeyboardLayout(0)) = $0419 then
//     LoadKeyboardLayout('00000409', KLF_ACTIVATE);   // issue 178 force Latin
end;

{
function StrLen(const Str: PChar): Cardinal; assembler;
asm
        CMP    EAX , 0
        JZ     @@1
        MOV    EDX,EDI
        MOV    EDI,EAX
        MOV    ECX,0FFFFFFFFH
        XOR    AL,AL
        REPNE  SCASB
        MOV    EAX,0FFFFFFFEH
        SUB    EAX,ECX
        MOV    EDI,EDX
@@1:
end;
}

// StrPos removed (D12): callers use utils_text.StrPos directly -- the
// TF -> uStrSearch -> RTL forwarding was asm-eradication scaffolding, obsolete now.

function GetValueFromArray(const aSpellings: array of string; const CMD: string): Byte;
var
  b                                     : Byte;
begin
  // CMD IS A STRING, and used to be a PAnsiChar that this function indexed as
  // if it were a ShortString: `CMD[Ord(CMD[0]) + 1] := #0` read a length byte
  // out of a pointer type that has none, and WROTE a terminator back into the
  // caller's buffer -- a side effect on an argument nothing declared as var.
  // Every caller held a ShortString and passed its address.  Taking the value
  // instead deletes the length-byte walk, the @CMD[1] offset, and the mutation.
  for b := 0 to High(aSpellings) do
     begin
     (* AN OPEN ARRAY, SO THERE IS NOTHING LEFT TO INDEX WRONG -- AND THE
       WALK THIS REPLACED WAS A CRASH, NOT AN UNTIDINESS.

       This read `p := PCharArrayAddress + (b * 4); p := Pointer(p^)`. The
       tables are arrays of PAnsiChar, so the step between entries is the size
       of a POINTER: 4 on 32-bit Windows, where it had always been right, and 8
       on every 64-bit target. At 4 the walk lands halfway through each pointer,
       reads half of one entry and half of the next, and StrIComp dereferences
       the result.

       Found by NY4I on Linux Mint (2026-09-09), typing a callsign into the New
       Contest dialog:

           MAIN CALLSIGN = NY4I
           EAccessViolation
             STRICOMP            utils_text.pas:206
             GETVALUEFROMARRAY   TF.pas:743
             CHECKCOMMAND        uCFG.pas:1871
             APPLYNEWCONTESTCOMMAND / SAVENEWCONTEST / SHOWNEWCONTEST

       THIS IS NOT A LINUX BUG. It is a 64-bit bug that Linux happened to be the
       first 64-bit build to run, and it was waiting for the Windows 64-bit move
       as well -- forty spelling tables reached through this one function, which
       is every enumerated config value the program has.

       THE FIX IS NOT A CORRECTED STRIDE. `b * SizeOf(Pointer)` is right and
       still leaves a programmer computing an element size, which is the thing
       that was wrong -- NY4I: "explain why we are dealing with pointers in the
       new code." Indexing a typed array pointer leaves no arithmetic to get
       wrong, on any platform, and none to review.

       THE BOUND IS A HIGH INDEX, NOT A COUNT, and the parameter is now named
       for that: it arrives as Byte(High(SomeEnum)) from ListParamArray, so
       `0 to aHighIndex` is the whole array. The `{- 1}` that used to sit here
       invited exactly the wrong correction. *)

     // CASE-INSENSITIVE, and this is a FIX rather than a loosening.
     //
     // The config loader uppercases the whole line before it is split into key
     // and value (LogCfg.pas ~601, EnumerateLinesInFile with UpperCase = True),
     // while these tables hold the DISPLAY spelling.  Six of them are not all
     // upper -- 'All', 'Yes', 'No', 'Indonesian Districts', 'NC QSO Party' --
     // so a value that was written correctly came back as 'ALL' and matched
     // nothing.  That is the whole of the SINGLE BAND SCORE incident of
     // 2026-08-16: Preferences wrote `SINGLE BAND SCORE=All`, and every later
     // start reported "Invalid statement in config file".
     //
     // Widening cannot reject anything that used to be accepted.  Checked
     // across all 40 spelling arrays: folding case creates NO new ambiguity.
     // (QSOPointMethodArray did contain two identical 'ONY' entries, so its
     // second one was unreachable by name -- not made worse here. The table
     // was deleted at M10 S2 with QSO POINT METHOD.)
     (* SameTextAscii, not SysUtils.SameText: the latter takes AnsiString,
       so calling it from here narrowed BOTH arguments at the call -- a
       conversion that had been hiding inside the PAnsiChar until the table
       became strings. Same ASCII case fold, no conversion. *)
     if SameTextAscii(CMD, aSpellings[b]) then
        begin
        Result := b;
        Exit;
        end;
     end;
  Result := UNKNOWNTYPE;
end;

function SetParameterInArray(aAllowed: PCfgAllowedInts; aHighIndex: integer; aVar: PInteger; ValueToSet: integer): boolean;
var
  b                                     : integer;
begin
  Result := False;

  (* INDEXED, NOT WALKED -- the same change as GetValueFromArray above, made at
    the same time for the same reason even though this one was not a crash.

    It read `PInteger(PAnsiChar(ArrayPtr) + (b * 4))^`. Four IS the size of an
    Integer on every target FPC builds this program for, so unlike the spelling
    walk it was not wrong on 64-bit -- it was wrong in the same WAY, one
    element-type change away from being a silent memory bug, and written so
    that a reader has to know the element size to check it. Indexing a typed
    array pointer needs no such check.

    aHighIndex, not ArrayLength: it arrives as high(SomeArray) from
    ArrayRecordArray, so `0 to aHighIndex` is the whole allow-list. *)
  for b := 0 to aHighIndex do
     begin
     if aAllowed^[b] = ValueToSet then
        begin
        aVar^ := ValueToSet;
        Result := True;
        Exit;
        end;
     end;
end;

function tGetDateFormat(DT: TQSOTime): string;

 
begin
{ $ I F LANG <> 'E1212NG'}

  (* %.2d, not %02d, AND NOW IT IS THE RTL DOING IT. The precision is a
    minimum digit count padded with ZEROS -- measured, not assumed, when the
    facade went (2026-09-14) -- so a single-digit day still renders '07-'.
    '%02d' would read the 0 as part of the WIDTH and give ' 7-'. *)
  (* A STRING NOW, not a PAnsiChar into GetDateFormatBuffer. A pointer into
    one shared buffer meant two dates in the same expression were the SAME
    date -- the second call overwrote the first before either was read. *)
  Result := SysUtils.Format('%.2d-%.2d-%.2d',
                            [dt.qtDay, DT.qtMonth, DT.qtYear]);
{
  St.wYear := 2000 + DT.qtYear;
  St.wMonth := dt.qtMonth;
  St.wDay := dt.qtDay;
  Windows.GetDateFormat(LOCALE_SYSTEM_DEFAULT, 0, @St, @DateFormat[1], @GetDateFormatBuffer, SizeOf(GetDateFormatBuffer));
}
 { $ E LSE}
{
  St.wYear := 2000 + DT.qtYear;
  St.wMonth := dt.qtMonth;
  St.wDay := dt.qtDay;
  Windows.GetDateFormat(LOCALE_SYSTEM_DEFAULT, 0, @St, 'dd-MMM-yy', @GetDateFormatBuffer, SizeOf(GetDateFormatBuffer));
}
{ $ I FEND}
end;

procedure UnableToFindFileMessage(FileName: string; aSetting: string = '');
var
  source                                : string;
begin
  (* SAY WHICH IT IS, RATHER THAN REPORTING WHATEVER errno HAPPENED TO BE SET.

    This showed SysErrorMessage(GetLastOSError) unconditionally, and the errno
    is only meaningful if the most recent system call is the one that failed.
    It usually is not: a missing domestic-multiplier file was reported to NY4I
    as "Bad file number" (2026-09-09), which is errno 9, EBADF, left over from
    something else entirely. The operator is then sent to diagnose a file
    handle when the file simply was not where the program looked.

    The common case by far is that the file is not there, and that is worth
    stating plainly with the full path so it can be checked. The OS message is
    still shown when the file DOES exist, because then something really did go
    wrong opening it and the errno is likely to be about that.

    SysUtils.SysErrorMessage returns a trimmed string directly -- no cast; TF's
    own SysErrorMessage shadows it here and returns PAnsiChar untrimmed.
    GetLastOSError, not Windows' GetLastError: SysUtils declares it for every
    platform. *)
  source := '';
  if aSetting <> '' then
     begin
     source := #13#13 + SysUtils.Format(SFileNameCameFromSetting, [aSetting]);
     end;

  if not FileExists(FileName) then
     begin
     (* THE FOLDER IS MISSING TOO: the file was never going to be there.  That
       is a copy of the program that was not installed (an exe copied out of a
       build folder, seen 2026-11-15 from c:\radio\d12fresh with no dom folder),
       and "could not find this file" leaves a new operator nowhere to go. *)
     if not DirectoryExists(ExtractFilePath(FileName)) then
        begin
        source := source + #13#13 + SIncompleteInstallHint;
        end;
     showwarning(SysUtils.Format('%s'#13#13'%s%s',
                 [SFileNotFoundThere, FileName, source]));
     end
  else
     begin
     showwarning(SysUtils.Format('%s'#13#13'%s%s',
                 [SysUtils.SysErrorMessage(SysUtils.GetLastOSError), FileName,
                  source]));
     end;
end;

procedure DeleteSlashes(var aBuf: array of AnsiChar);
(* AN OPEN ARRAY, SO THE BOUND IS THE BUFFER'S OWN. This walked `0 to 255`
  whatever it was handed, and stopped only at a NUL -- so a shorter buffer
  with no terminator was edited past its end. *)
var
  i                                     : integer;
begin
  for i := 0 to High(aBuf) do
     begin
     if aBuf[i] = #0 then
        begin
        Break;
        end;
     if aBuf[i] = '/' then
        begin
        aBuf[i] := '_';
        end;
     end;
end;

procedure ShowSysErrorMessage(const ID: string);
begin
  showwarning(SysUtils.Format('%s: %s', [ID, SysUtils.SysErrorMessage(GetLastOSError)]));
end;

{ What the trampoline carries across.  Heap-allocated by tCreateThread and
  disposed by the trampoline itself, because the two run on different threads
  and the parent does not wait. }
type
   PWorkerStart = ^TWorkerStart;
   TWorkerStart = record
      Proc: TTR4WThreadStart;
      Parameter: Pointer;
      { The same address again, untyped.  Delphi mode CALLS a procedural
        variable when you name it, so Proc cannot also be read as a value --
        and the crash line wants the address to resolve symbolically. }
      Address: Pointer;
   end;

{ THE GUARD.  A plain TThreadFunc -- the RTL's own convention -- that adapts to
  the stdcall thread procedure TR4W has always used, and wraps it. }
function tWorkerThreadTrampoline(aStart: Pointer): PtrInt;
var
  start: TWorkerStart;
  rc: DWORD;
begin
  Result := 0;
  start := PWorkerStart(aStart)^;
  Dispose(PWorkerStart(aStart));
  try
     rc := start.Proc(start.Parameter);
     Result := PtrInt(rc);
  except
     on E: TObject do
        begin
        // The whole point.  Without this the process simply vanishes: see the
        // note in tCreateThread below.
        LogCaughtException(Format('worker thread %d (%s)',
                                  [GetCurrentThreadId,
                                   BackTraceStrFunc(CodePointer(start.Address))]), E);
        end;
  end;
end;

function ThreadStarted(const aThread: TThreadID): boolean;
begin
   Result := PtrUInt(aThread) <> 0;
end;

procedure ClearThread(var aThread: TThreadID);
begin
   aThread := Default(TThreadID);
end;

function WaitForFlagToClear(var aFlag: Boolean; const aDeadline: QWord): boolean;
var
   nowMs: QWord;
begin
   repeat
      if not aFlag then
         begin
         Result := True;
         Exit;
         end;
      nowMs := GetTickCount64;
      if nowMs >= aDeadline then
         begin
         Result := False;
         Exit;
         end;
      if aDeadline - nowMs > 20 then
         begin
         Sleep(20);
         end
      else
         begin
         Sleep(aDeadline - nowMs);
         end;
   until False;
end;

function tCreateThread(lpStartAddress: TTR4WThreadStart; var lpThreadId: TThreadID; Quiet: boolean; aParameter: Pointer): TThreadID;
var
  start: PWorkerStart;
  id: TThreadID;
begin
  { BeginThread, NOT CreateThread, AND IT IS NOT A STYLE PREFERENCE.  Measured
    with a standalone FPC probe on 2026-08-23, because both of these had been
    argued from first principles and both first principles were wrong.

    1. IsMultiThread STAYS FALSE FOR A RAW CreateThread THREAD.  The probe
       spawned one, allocated a string on it, and IsMultiThread was still FALSE
       on return.  That flag is what makes the FPC heap manager take its locks,
       so until something else in the process happens to construct a TThread,
       TR4W's raw worker threads and the main thread were allocating from an
       UNLOCKED heap.  Sixteen TThread descendants exist (radio reading threads,
       the DX cluster reader, the uploaders), so in practice the flag does get
       set -- but by an unrelated object, at an unrelated moment, and nothing
       ordered that before the first raw thread.  BeginThread sets it in the
       PARENT before the child starts, which is the ordering we actually want.

    2. A FAULT ON A WORKER THREAD REACHED NO HANDLER AT ALL.
       Application.HandleException covers only the main message loop and
       ExceptProc covers the main thread, so an access violation on a radio
       reading thread ended the process with NOTHING in tr4w.log -- the last
       line being whatever that thread wrote just before.  That is not a
       hypothetical: it cost five of NY4I's test cycles on 2026-08-23 to find
       an LCL call being made from the radio polling thread, because the log
       kept pointing at the answer and it kept reading as coincidence.

       The probe also settled the question that made this look impossible:
       try/except DOES work on such a thread under FPC/win32 -- it caught both
       a raise and an access violation, with a valid ExceptAddr -- so the guard
       produces a real symbolic backtrace, not just "it died".

    The return value is the thread HANDLE, as before; lpThreadId gets the id,
    as before.  Callers see no change. }
  New(start);
  start^.Proc := lpStartAddress;
  (* @ of a procedural variable is the ROUTINE's address in Delphi mode (@@
     would be the variable's), which is what the crash line resolves. *)
  start^.Address := @lpStartAddress;
  start^.Parameter := aParameter;

  id := 0;
  Result := BeginThread(tWorkerThreadTrampoline, start, id);
  lpThreadId := id;

  // Issue #1041: Quiet suppresses this per-create debug line so the network
  // connect-retry loop (one thread every 5s while the server is unreachable)
  // does not spam the log -- loud on a genuine attempt, silent on retries.
  if not Quiet then
     begin
     logger.Debug('[tCreateThread] Created thread %u',[PtrUInt(lpThreadId)]);
     end;
end;

// _Pow10 and ValExt were DELETED here (Issue #997 finally closed).
//
// They were Borland RTL internals -- an FPU power-of-10 helper and a
// string-to-extended parser with a `code` error index -- carried as ~350 lines
// of x86-32 assembly. The comment that used to stand here said converting them
// needed a golden harness, because a CTY.DAT lat/lon regression silently
// corrupts every beam heading and distance.
//
// That harness turned out to be unnecessary: NOTHING CALLS THEM. uCTYDAT moved
// to the RTL `Val` intrinsic under Issue #1033 (see uctydat.pas around the Lat
// and Lon parses), and the only other references, in uCFG, were already
// commented out. _Pow10 was in turn called from nowhere but ValExt.
//
// So the safe conversion was a deletion. Checked before removing, not after.


(* THE FILE THE TWO LINE ENUMERATORS READ, WHOLE -- True when it was found,
  read, and is not empty. Lifted out of EnumerateLinesInFile on 2026-11-12
  (issue 302) so EnumerateTextLinesInFile reads the same file the same way. *)
function ReadLinesFile(const FileName: string; out raw: TBytes): boolean;
var
  (* THE FILE IS READ, NOT MEMORY-MAPPED (2026-09-07).

    It was CreateFileMapping + MapViewOfFile with two labels and two gotos to
    unwind three handles on a partial failure -- all Windows-only, and the RTL
    has no portable mapping. It is a TFileStream read into a TBytes now: one
    allocation, and the unwinding disappears with the handles. *)
  fs                                    : TFileStream;
  (* THE RESOLVED PATH, AS A STRING.  It was a 256-byte AnsiChar buffer built
    with TF.Format, which is the Win32 habit this tree is removing: a path is
    text, the three candidates below are ordinary concatenation, and 256 bytes
    was a silent truncation waiting for a deep directory. *)
  path                                  : string;
begin
  Result := False;
  raw := nil;

  (* THE SAME THREE CANDIDATE PATHS as before -- as given, then under the log
    directory, then under the program directory -- but asked of the file
    system rather than of three open attempts. *)
  (* "DOES THIS NAME ALREADY CARRY A DIRECTORY", asked of the PLATFORM.

    This was `strpos(FileName, '\') <> nil` -- a name with a backslash in
    it was taken as already-qualified and used as given, and anything else had
    a directory prepended. On Windows that is right. On Linux there is no
    backslash in any path, so a fully-qualified name such as

        /home/<user>/Desktop/TR4W/tr4w-5.0.2-x86_64-linux/dom/arrlsect.dom

    was treated as a bare filename and had another directory glued to the
    front of it, producing a path that cannot exist (NY4I, 2026-09-09).

    The failure was reported as "Bad file number", which is errno 9 and had
    nothing to do with it -- see UnableToFindFileMessage.

    ExtractFilePath is the platform's own answer: on Windows it accepts either
    separator, so the Windows behaviour is unchanged, and on Unix it
    recognises the one that is actually used there. *)
  if ExtractFilePath(FileName) <> '' then
     begin
     path := FileName;
     end
  else
     begin
     (* GENUINE FIXED-BUFFER READS -- both are FileNameType, so the
       NUL-terminated form is what takes the name and not the padding. *)
     path := ContestFileFolder(CharBufferText(TR4W_LOG_PATH_NAME), FileName) +
             FileName;
     if not SysUtils.FileExists(path) then
        begin
        path := CharBufferText(TR4W_PATH_NAME) + FileName;
        end;
     end;

  try
     (* EXPLICIT AT THE BOUNDARY: TFileName is AnsiString in this build and
       this unit s string is not, so the conversion is stated rather than
       left to the assignment -- which is what the ratchet counts. *)
     fs := TFileStream.Create(AnsiString(path), fmOpenRead or fmShareDenyNone);
     try
        SetLength(raw, fs.Size);
        if Length(raw) > 0 then
           begin
           fs.ReadBuffer(raw[0], Length(raw));
           end;
     finally
        fs.Free;
     end;
  except
     Exit;
  end;

  (* NOTHING TO UNWIND. This was UnmapViewOfFile / CloseHandle(MapFin) /
    CloseHandle(h), with labels 2 and 3 as the goto targets for a mapping that
    failed halfway. The stream is closed and `raw` is freed by the compiler. *)
  Result := Length(raw) > 0;
end;

(* THE NEXT LINE OF raw FROM aPos: its start and length, and aPos moved past
  it. False when nothing is left.

  A LINE IS A RUN OF BYTES THAT ARE NOT CR OR LF, so any run of CR and LF ends
  one and an empty line is never delivered -- exactly what the loop that stood
  in EnumerateLinesInFile did (it walked a NewLine flag and handed over a
  zero-length span it then ignored). The last line needs no break after it.

  THE SCAN INDEXES raw ITSELF (2026-09-15). It walked a PAnsiChar laid over
  raw, jumped back into the middle of the loop with a goto for the last line,
  and copied each line with a Move that had no bound. *)
function NextLineSpan(const raw: TBytes; var aPos: integer;
                      out aStart, aLength: integer): boolean;
begin
  while (aPos < Length(raw)) and (raw[aPos] in [13, 10]) do
     begin
     inc(aPos);
     end;

  aStart := aPos;
  while (aPos < Length(raw)) and not (raw[aPos] in [13, 10]) do
     begin
     inc(aPos);
     end;

  aLength := aPos - aStart;
  Result := aLength > 0;
end;

function EnumerateLinesInFile(const FileName: string; Func: TEnumLinesFunc; UpperCase: boolean): boolean;
var
  raw                                   : TBytes;
  at, start, len                        : integer;
  TempString                            : ShortString;
begin
  Result := ReadLinesFile(FileName, raw);
  if not Result then
     begin
     Exit;
     end;

  at := 0;
  while NextLineSpan(raw, at, start, len) do
     begin
     (* AT MOST 255 BYTES, AND EVERY BYTE OF TempString SET. This was
       FillChar, a length byte of AnsiChar(LineSize), and Move(..., LineSize)
       with LineSize unbounded -- so a line longer than 255 bytes wrote past
       the 256-byte ShortString on the stack, and its length wrapped. No file
       this program ships has such a line; any user .cfg or .dom could. A
       reader that must not lose the rest uses EnumerateTextLinesInFile. *)
     SetShortStringFromBytes(TempString, raw, start, len);
     if UpperCase then
        begin
        strU(TempString);
        end;
     Func(TempString);
     end;
end;

function EnumerateTextLinesInFile(const FileName: string; Func: TEnumTextLinesFunc;
                                  aUpperCase: boolean): boolean;
var
  raw                                   : TBytes;
  at, start, len                        : integer;
  line                                  : string;
begin
  Result := ReadLinesFile(FileName, raw);
  if not Result then
     begin
     Exit;
     end;

  at := 0;
  while NextLineSpan(raw, at, start, len) do
     begin
     (* DECODED AS A ShortString LINE IS WHEN ITS READER CONVERTS IT: the
       bytes as an AnsiString, then to string by DefaultSystemCodePage. *)
     line := string(AnsiStringFromBytes(raw, start, len));
     if aUpperCase then
        begin
        (* SysUtils.UpperCase of a UnicodeString changes 'a'..'z' ONLY, which
          is what strU does to a ShortString line: an accented or non-Latin
          letter is left as it is. *)
        line := SysUtils.UpperCase(line);
        end;
     Func(line);
     end;
end;




procedure strU(var Str: OpenString);
begin
  // Issue #997: extracted to uStrSearch (golden-master tested). Now 'var' to
  // make the in-place upcase contract explicit (the old by-value asm modified
  // the caller's string anyway -- see uStrSearch / the LogCfg note).
  uStrSearch.StrU(Str);
end;

(* THE MMTTY RICH EDIT, AND WINDOWS-ONLY WITH IT.

  Its one caller is uMMTTYForm, which hosts the RTTY engine's output. MMTTY is
  a separate Windows EXE and RICHED32 is a Windows control, so off Windows this
  function DOES NOT EXIST -- the declaration is gated too, which is what lets TF
  stop naming HWND in its interface. Its caller is gated to match, and
  MMTTY.mmttyEngine stays 0 there: the same "not running" state every MMTTY
  caller already handles. See uMMTTY's implementation gate. *)
{$IFDEF WINDOWS}
function CreateRichEdit(hwndParent: HWND): HWND;
begin
  Result := CreateWindowW('RichEdit', nil,
    ES_MULTILINE or ES_AUTOVSCROLL or ES_NOHIDESEL or ES_READONLY or ES_SAVESEL or WS_CHILD or WS_VISIBLE or WS_BORDER or WS_VSCROLL or WS_HSCROLL,
    0, 0, 0, 0, hwndParent, 101, hInstance, nil);
  SendMessage(Result, WM_SETFONT, wParam(LucidaConsoleFont), 0);
end;
{$ENDIF}

function IntegerBetween(v: integer; i: integer; k: integer): boolean;
begin
   Result := (v >= i) and (v <= k);
end;

(* THIS BODY WAS ENTIRELY COMMENTED OUT, AND IT IS NOT DEAD CODE.

  Every statement was commented, so all four var parameters came back
  UNINITIALISED -- whatever happened to be on the stack. Pascal gives no
  warning for that and the compiler cannot: they are `var` parameters, so it
  assumes the callee writes them.

  IT MATTERS BECAUSE ITS TWO LIVE CALLERS BROADCAST THE RESULT. LOGEDIT's
  "Do you want to send time to computers on the network?" (two sites, 1845 and
  1968) calls this, then GetDate, then formats both into a MultiTimeMessage and
  sends it to every station in the multi-op network. GetDate IS implemented, so
  the message carried a correct date and a garbage time -- and the receiving
  stations set their clocks from it. In a contest, timestamps decide whether a
  QSO counts.

  Found 2026-09-05 while auditing TF for dead Win32 wrappers.

  UTC, deliberately, matching GetDate immediately above: it reads GetSystemTime,
  which is UTC, and a contest log is kept in UTC. The commented-out body agreed
  -- it read the UTC record -- so this restores the intent rather than choosing
  a new one.

  Sec100 is HUNDREDTHS, per the parameter name; wMilliseconds is thousandths.
  The old commented line assigned milliseconds straight across, which would
  have been wrong by a factor of ten had it ever run. No current caller reads
  Sec100, but a wrong value waiting to be used is not worth leaving. *)
(* THE UTC CLOCK, FROM THE RTL.

  Windows.GetSystemTime filled a SYSTEMTIME with UTC. LocalTimeToUniversal is
  the RTL's equivalent and works wherever FPC does; the fields are then
  decoded into the SAME record VC declares, so nothing downstream changes.

  wDayOfWeek IS 0-BASED IN WIN32 and SysUtils.DayOfWeek is 1-based (Sunday=1),
  hence the -1. Getting that wrong would be invisible until something indexed
  a day-name array. *)
procedure FillSystemTimeUTC(var St: SYSTEMTIME);
var
  utc: TDateTime;
  ms:  word;
begin
  utc := LocalTimeToUniversal(Now);
  DecodeDateTime(utc, St.wYear, St.wMonth, St.wDay,
                 St.wHour, St.wMinute, St.wSecond, ms);
  St.wMilliseconds := ms;
  St.wDayOfWeek    := DayOfWeek(utc) - 1;
end;

procedure GetTime(var Hour, Minute, Second, Sec100: Word);
var
  St                                    : SYSTEMTIME;
begin
  FillSystemTimeUTC(St);
  Hour := St.wHour;
  Minute := St.wMinute;
  Second := St.wSecond;
  Sec100 := St.wMilliseconds div 10;
end;

procedure GetDate(var Year, Month, Day, DayOfWeek: Word);
var
  St                                    : SYSTEMTIME;
begin
  //  DecodeDateFully(Date, Year, Month, Day, DayOfWeek);
  FillSystemTimeUTC(St);
  Year := St.wYear;
  Month := St.wMonth;
  Day := St.wDay;
  DayOfWeek := St.wDayOfWeek;
end;

function tOpenFileForRead(var h: THandle; const FileName: string): boolean;
begin
  (* FileOpen, not CreateFileA: the RTL's, the same THandle, and the share
    mode spelled as fmShareDenyNone rather than FILE_SHARE_READ. It returns
    feInvalidHandle (-1) where CreateFileA returned INVALID_HANDLE_VALUE --
    the same value, under a name that is not Windows-only. *)
  h := FileOpen(AnsiString(FileName), fmOpenRead or fmShareDenyNone);
  Result := h <> THandle(feInvalidHandle);
end;

{
function StrLen(str: Pchar): cardinal;
asm
        MOV     EDI,EDX
        XOR     AL,AL
        MOV     ECX,0FFFFFFFFH
        REPNE   SCASB
        NOT     ECX
end;
}

begin
  logger := TLogLogger.GetLogger('TR4WDebugLog.TF');   // own logger (was MainUnit.logger)
end.
