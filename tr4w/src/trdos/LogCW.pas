{
 Copyright Larry Tyree, N6TR, 2011,2012,2013,2014,2015.

 This file is part of TR4W    (TRDOS)

 TR4W is free software: you can redistribute it and/or
 modify it under the terms of the GNU General Public License as
 published by the Free Software Foundation, either version 2 of the
 License, or (at your option) any later version.

 TR4W is distributed in the hope that it will be useful,
 but WITHOUT ANY WARRANTY; without even the implied warranty of
 MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 GNU General Public License for more details.

 You should have received a copy of the GNU General
     Public License along with TR4W.  If not, see
 <http: www.gnu.org/licenses/>.
 }unit LogCW;
{$I ..\tr4w.inc}

{$IMPORTEDDATA OFF}
interface

uses
  uConfigValues,
utils_text,
  uWinKey,
  uMMTTY,
  TF,
  VC,
  LogNet,
  LOGDVP, {SlowTree, }
  Sysutils,
  Tree,
  LogWind, {Dos,}
  LogRadio,
  LogK1EA,
  classes
  ,
  uTR4WStrings;

type
  KeyStatusType = (NormalKeys, AltKeys, ControlKeys);

type
  SendBufferType = array[0..255] of Char;

  (* MessagePointer DELETED 2026-09-12. It typed four arrays of pointers
    to the function-key memories and two tables in the Alt-P editor, and
    all six are plain strings now. Nothing points at a message. *)
  CharPointer = ^Char;
  (* STRINGS, NOT POINTERS TO ShortStrings (2026-09-12).

    NY4I: "do not keep any table of pointers", "move to strings".

    WHAT THE POINTERS COST. Every setter had to ask whether the slot was
    nil and New() one if it was -- ninety-six slots across four arrays,
    each allocated on first use and never freed -- and every getter had to
    ask again before dereferencing. A string slot is simply empty until
    something puts text in it, which is what nil meant anyway.

    AND EACH SETTER WROTE A NUL ONE BYTE PAST THE LENGTH,
    Memory[m,k]^[Length(s) + 1] := #0, to make a PAnsiChar of the result.
    At Length 255 that is a write past the end of the ShortString. Nothing
    reads that NUL any more; the four lines are gone with the pointers.

    AnsiString AND NOT string -- and the accessors take and return
    AnsiString too, since 2026-12-07 (they were ShortString, which capped a
    memory at 255 bytes and copied it on every read). A memory is BYTES:
    SniffOutControlCharacters turns '<84>' into the single byte #132, and the
    CPU keyer keys single bytes of #128 and up (the accented letters,
    uTestCPUKeyerRing). A UTF-16 string cannot carry a byte that is not valid
    UTF-8, so a `string` accessor would change keyed CW. Every reader is
    8-bit as well (SendCrypticMessage, the Alt-P rows, the log), and an
    AnsiString assigned to a ShortString is not a narrowing conversion. *)
  FunctionKeyMemoryArray = array[CW..Phone, F1..AltF12] of AnsiString;

  CWMessageCommandType = (NoCWCommand,
    CWCommandControlEnter,
    CWCommandCQMode,
    CWCommandSAPMode,
    CWCommandQSY);

var
  (* SEVENTEEN MESSAGE TEMPLATES LEFT HERE for Settings.Messages, 2026-09-12:
    the CQ, S&P and repeat-S&P exchanges, the QSL, QSO-before, quick-QSL and
    call-corrected messages, in both modes. They were Str40 and ShortString
    globals written through the config array; they are published properties
    on a contest-scoped group now. See TMessageSettings.

    TailEndMessage and TailEndPhoneMessage, the tail-end pair, were DELETED
    2026-11-22 with the feature (issue 60): nothing wrote either, and uAltP
    read them only to show two permanently empty rows. *)
  PrevNr                                : Str10;   // 4.53.2

  (* The auto-CQ memory's function-key code (F1 = #112 .. AltF12 = #147). An
    AnsiChar, by ordinal: as a Char (a WideChar here) every Ctrl/Alt memory
    reached the getters as '?' and auto-CQ sent nothing. *)
  AutoCQMemory                          : AnsiChar = CHR(112);
  CWMessageCommand                      : CWMessageCommandType {= NoCWCommand};
  CQMemory                              : FunctionKeyMemoryArray;
  EXMemory                              : FunctionKeyMemoryArray;

  CQCaptionMemory                       : FunctionKeyMemoryArray;
  EXCaptionMemory                       : FunctionKeyMemoryArray;

  KeyerBeingUsed                        : KeyerType {= NoKeyer};
  KeyersSwapped                         : boolean;
  KeyPressedMemory                      : Char { = CHR(0)};

  LastRSTSent                           : Word;

  NeedToSetCQMode                       : boolean; {KK1L: 6.69 This variable is used to leap around some AutoS&PMode code.}


//  RadioOneKeyerOutputPort          : PortType = NoPort;
//  RadioTwoKeyerOutputPort          : PortType = NoPort;

  RememberCWSpeed                       : integer;

  //  RTTYTransmissionStarted          : boolean;

  SendingOnRadioOne                     : boolean; {KK1L: 6.72 Moved from local (IMPLIMENTATION section) for use in LOGSUBS}
  SendingOnRadioTwo                     : boolean; {KK1L: 6.72 Moved from local (IMPLIMENTATION section) for use in LOGSUBS}

  (* THE CUT NUMBERS LEFT FOR Settings.Cw, 2026-09-12. The declared T, A, 2
    and N here were dead text: cfgdef.pas overwrote three of them with the
    digits at every startup. *)

  (* THE MONITOR MUTE (issue 487). The sidetone toggle and CW MONITOR ON/OFF
    used to zero Config.CWTone, a copy of CW TONE made at startup -- so a CW
    TONE saved in Preferences never arrived. They now set this SESSION flag,
    and CWToneNow reads the setting itself. Never saved. *)
  CWMonitorMuted                        : boolean = False;

procedure AddStringToBuffer(Msg: Str160; Tone: integer);

(* THE TONE A MESSAGE IS QUEUED WITH (issue 487): Settings.Cw.Tone, read now,
  or 0 while the session has muted the monitor. Replaces Config.CWTone. *)
function CWToneNow: integer;

(* A SAVED CHANGE REACHES THE SESSION (issue 487, option 2). CWEnabled and
  CodeSpeed are SESSION values -- Alt-K, the speed keys and CW SPEED SYNC
  change them on purpose and never save them -- so a saved CW ENABLE or CODE
  SPEED is pushed into them here, by uSettingsEffects when the setting
  CHANGES. Nothing writes the session value back to Settings. *)
procedure ApplySavedCWEnable;
procedure ApplySavedCodeSpeed;

(* THE RADIO A SWITCHED KEYER OUTPUT POINTS AT -- the inactive one while the
  keyers are swapped (SetUpToSendOnInactiveRadio), else the active one.  The
  rule CW-by-CAT routes by and the WinKeyer's output follows
  (wkSetKeyerOutput); stated once, for every adapter but the YCCC box's -- see
  KeyedRadioPtr. *)
function KeyerOutputRadioPtr: RadioPtr;

(* Is the text now being sent keyed by CAT, on the radio it is for? Then it needs
  CWByCATBufferTerminator after it, or that radio keeps it. *)
function MessageGoesByCAT: boolean;

(* THE RADIO THE NEXT CW MESSAGE KEYS, OR nil IF NONE: its own keyer's
  answer (TCWKeyer.KeyedRadio).  The TX-inhibit warning (issue #97) checks
  this radio. *)
function KeyedRadioPtr: RadioPtr;
procedure BeginCWCapture;   // '=' repeat-last-CW-message
procedure EndCWCapture;
(* The text Ctrl+= resends in aMode: the last Digital message in Digital, the
  last CW message otherwise.  '' when nothing has been sent in that mode. *)
function LastMessageForMode(aMode: ModeType): Str160;
procedure AppendConfigFile(AddedLine: Str160);
function CalculateElements(sMsg: string): integer;
//procedure ClearPTTForceOn;
procedure CWInit;
function CWStillBeingSent: boolean;

(* THE DIGITAL ENGINE IN THE MESSAGE PATHS (issue #460 stage 6).  ActiveMode =
  Digital only; every other mode is untouched by these.  MAIN THREAD ONLY: the
  engines' Abort and IsBusy are main-thread calls.

  DigitalMessageBusy -- the busy test ("is a message still going out") in
  Digital: the active engine's IsBusy; False with no engine.

  StopDigitalMessageOnEscape -- what Escape does in Digital: when the engine
  is busy, Abort it (immediate; an aborted message runs no end job) and answer
  True, which tells the caller Escape is spent.  False in any other mode, or
  when nothing is being sent, and then Escape goes on as before.  It never
  touches the CW keyer. *)
function DigitalMessageBusy: boolean;
function StopDigitalMessageOnEscape: boolean;

type
   TDigitalMessageEndedJob = procedure;

var
   (* THE DIGITAL END-OF-MESSAGE JOB: tStartAutoCQ first and
     BackToInactiveRadioAfterQSO second -- the order the CW thread's own end job
     (mtCWMessageEnded) runs them in.  Run by the slot's done handler on the
     main thread, once per COMPLETED message, never for an aborted or refused
     one, and not while the engine still holds another message.  Its own job,
     not mtCWMessageEnded: the #132 jobs belong to their threads.  A variable
     only so a unit test can count the runs; assign it bare. *)
   DigitalMessageEndedJob: TDigitalMessageEndedJob = nil;

(* The handler the digital slot binds to every engine (exposed for tests). *)
procedure DigitalMessageDone(aCompleted: boolean);

function DeleteLastCharacter: boolean;
procedure DVKRecordMessage(MemoryString: Str20);
function ElementLength(dots: integer; dashes: integer): integer;
procedure FinishRTTYTransmission(Msg: Str160);
procedure FlushCWBuffer;
// `fromWhere` is DIAGNOSTIC ONLY and defaulted, so every existing call site
// compiles unchanged.  It exists because a bench run on 2026-08-01 showed CW
// being cut off 3.1 s into an 8.98 s message with NO operator action -- NY4I
// confirmed he pressed only two mouse buttons -- and this procedure has a dozen
// callers, several of which fire on display state rather than a keypress.  Tag
// the suspicious ones so the log names the culprit instead of us guessing.
procedure FlushCWBufferAndClearPTT(const fromWhere: string = '');

procedure InitializeKeyer;
procedure LoadElements(sl: TStringList);
procedure SendStringAndStop(Msg: Str160);
procedure SetSpeed(Speed: integer {byte});
procedure SetPTT;
procedure UnInitializeKeyer;

(* '' for a key outside F1..AltF12 or a mode with no memory row, with an
  Error in the log naming both -- a read outside the array dereferenced
  whatever global sits beside it. *)
function GetCQMemoryString(Mode: ModeType; Key: AnsiChar): AnsiString;
function GetEXMemoryString(Mode: ModeType; Key: AnsiChar): AnsiString;

procedure MemoryProgram;

//procedure PTTForceOn;
function QSONumberString(QSONumber: integer): string;
function TimeString: Str10;

(* A FUNCTION-KEY MEMORY COMMAND -- 'CQ CW MEMORY CONTROLF5' and its
  relatives -- parsed and applied. False when the name is not one of them.

  IT LIVES HERE NOW (2026-09-14) BECAUSE THE FOUR SETTERS IT CALLS ARE HERE:
  SetCQMemoryString, SetEXMemoryString and the two CAPTION forms. It spent its
  life in uCFG as a PATTERN ARM inside CheckCommand, matched by character
  POSITION -- ID[4] for the mode, ID[Offset+7] for the F/Alt/Ctrl prefix -- so
  a config parser owned a function-key parser, and the memories could only be
  set by something shaped like a config line.

  THE PARSE IS ParseMessageMemoryCommand since 2026-10-23, including the
  guard in the middle: an unrecognised prefix leaves TempValue at 0, and the
  note there records the out-of-bounds New() that caused the Ctrl-P crash of
  2026-08-15. This applies what it names and latches it; it writes nothing
  to the log. *)
function TryApplyMessageCommand(const aCommand: ShortString;
                                const aValue: AnsiString): boolean;

(* WHICH MEMORY A COMMAND NAMES, WITHOUT APPLYING ANYTHING -- the parse half
  of TryApplyMessageCommand, lifted 2026-10-23 when the log became its
  second reader (uLogStore.LogStoreRecordContestStatement records the
  memory an accepted edit named, R2). aMode comes back as the memory ROW,
  CW, Digital or Phone: FM is folded into Phone, as every accessor folds
  it (Digital is its own row since issue #460). aIsCaption says the name ends in CAPTION. False, with
  nothing usable in the outs, for a name that is not a function-key memory:
  a message template ('CQ EXCHANGE'), a contest setting, anything else. *)
function ParseMessageMemoryCommand(const aCommand: ShortString;
                                   out aCQBank: boolean;
                                   out aMode: ModeType;
                                   out aKey: AnsiChar;
                                   out aIsCaption: boolean): boolean;

(* THE SAME QUESTION, ASKED OF A NAME OF ANY LENGTH (issue 444, 2026-12-08).
  The parser takes a ShortString, so a name longer than 255 bytes is refused
  here before any cast -- a cut could turn it into a name that is a memory.
  This is the ONE recogniser of a function-key memory line: the message
  import (uMessageImport.CollectMessageImport) and the .cfg loader
  (logcfg.EnmuCFGFile, which skips such a line) both ask it. *)
function TryParseMessageMemoryName(const aName: AnsiString;
                                   out aCQBank: boolean;
                                   out aMode: ModeType;
                                   out aKey: AnsiChar;
                                   out aIsCaption: boolean): boolean;

(* TryParseMessageMemoryName with the outs thrown away. A name that is not
  ASCII is no memory name. *)
function IsMessageMemoryName(const aName: string): boolean;

(* THE NAME OF A MEMORY -- 'CQ CW MEMORY F3', 'CQ DIG MEMORY F1',
  'EX SSB MEMORY AltF4' -- the
  inverse of ParseMessageMemoryCommand, which reads it back as the same
  bank, row and key. '' for a key that is not a function key or a mode that
  has no memory row. *)
function MessageMemoryCommand(aCQBank: boolean; aMode: ModeType;
                              aKey: AnsiChar): ShortString;

(* A MEMORY KEY'S NAME -- KeyId's spelling, the log's message.key_id -- or ''
  for a code that is not a function key. BY ORDINAL: see the implementation.
  Lifted from uLogStore (2026-10-23) when MessageMemoryCommand became its
  second user. *)
function MemoryKeyId(aKey: AnsiChar): AnsiString;

procedure SetCQMemoryString(Mode: ModeType; Key: AnsiChar; const MemoryString: AnsiString);
procedure SetEXMemoryString(Mode: ModeType; Key: AnsiChar; const MemoryString: AnsiString);

(* AN OPERATOR-STATED MEMORY SURVIVES RE-SELECTING THE CONTEST -- Q9
  (2026-10-17) -- AND A RESTART -- Q113 (2026-10-23); see the
  implementation. Note...StatedByOperator latches a memory the operator
  edited (TryApplyMessageCommand, the line-input edits, and the log's
  restore of an edited memory at open); FCONTEST's set-up forgets another
  contest's statements first (ForgetMemoryStatementsOfOtherContests) and
  then writes each default memory through SetContestDefault..., which
  leaves a latched one alone. The latch is also what the log records as
  "edited" at close. *)
procedure NoteCQMemoryStatedByOperator(Mode: ModeType; Key: AnsiChar);
function CQMemoryIsOperatorStated(Mode: ModeType; Key: AnsiChar): boolean;
procedure NoteEXMemoryStatedByOperator(Mode: ModeType; Key: AnsiChar);
function EXMemoryIsOperatorStated(Mode: ModeType; Key: AnsiChar): boolean;
procedure ForgetMemoryStatementsOfOtherContests(aContest: TContestHandle);

(* EMPTY ONE MODE'S ROW -- both banks' text and captions, and both latches --
  before a log's own copy of it is put in (issue #460: the Digital row, which
  no contest default writes, so a second log opened in the session would
  otherwise inherit the first one's). *)
procedure ClearMemoryRow(Mode: ModeType);

(* COPY THE CW ROW INTO THE DIGITAL ROW -- text and captions of both banks,
  UNLATCHED: a copy is a default, not an operator statement (issue #460,
  uLogStore.RestoreDigitalMessageBank). *)
procedure SeedDigitalMemoriesFromCW;
procedure SetContestDefaultCQMemoryString(Mode: ModeType; Key: AnsiChar;
                                          const MemoryString: AnsiString);
procedure SetContestDefaultEXMemoryString(Mode: ModeType; Key: AnsiChar;
                                          const MemoryString: AnsiString);
procedure SetContestDefaultEXCaptionMemoryString(Mode: ModeType; Key: AnsiChar;
                                                 const MemoryString: AnsiString);

procedure SetCQCaptionMemoryString(Mode: ModeType; Key: AnsiChar; const MemoryString: AnsiString);
procedure SetEXCaptionMemoryString(Mode: ModeType; Key: AnsiChar; const MemoryString: AnsiString);

(* A FUNCTION KEY'S BUTTON CAPTION, through the same guard as the text
  getters: '' (and an Error) for a key outside F1..AltF12 or a mode with no
  row; Digital reads its own row (issue #460), FM Phone's. Read the caption arrays through these,
  never by index (issue #445): the Alt-P list read them raw with ActiveMode,
  and FM is row 5 of a three-row array. *)
function GetCQCaptionMemoryString(Mode: ModeType; Key: AnsiChar): AnsiString;
function GetEXCaptionMemoryString(Mode: ModeType; Key: AnsiChar): AnsiString;

procedure SetNewCodeSpeed;
procedure SetUpToSendOnActiveRadio;
procedure SetUpToSendOnInactiveRadio;
(* TEXT THAT IS FOR THE ACTIVE RADIO AND DOES NOT COME THROUGH A MESSAGE --
  auto-send, a QTC, the CW window. KeyersSwapped stays set after a message for
  the inactive radio until something is sent on the active one, so without this
  such text went to the inactive radio (issue 546). Nothing happens when the
  keyers are not swapped, which is always so with one radio. *)
procedure ReturnKeyersToActiveRadio;

procedure SetCWState(Enable, DisplayPrompt: boolean);
procedure ToggleCW(DisplayPrompt: boolean);
procedure ShowOtherMemoryStatus;

procedure ShowCQFunctionKeyStatus;
procedure ShowExFunctionKeyStatus;
procedure DisplayCrypticCWMenu;
procedure DisplayCrypticSSBMenu;

var
  KeyStatus                             : KeyStatusType;
  slElements                            : TStringList;
  // '=' repeat-last-CW-message: BeginCWCapture/EndCWCapture bracket one message;
  // AddStringToBuffer appends the actual expanded characters it sends into
  // CWBurstAccum, which EndCWCapture promotes to LastCWMessage for replay.
  CWCaptureActive                       : boolean = False;
  CWBurstAccum                          : Str160 = '';
  LastCWMessage                         : Str160 = '';
  (* The same capture, kept apart for Digital (issue #463): a Digital message
    must not overwrite the CW repeat text, nor the reverse. *)
  LastDigitalMessage                    : Str160 = '';
implementation

uses
   uSettingsModel,     // Settings -- the settings that have left CFGCA
  uFreqTimeFormat,   { FormatHourMinute -- see TimeString }
  LogStuff,
  uTelnet,
  CfgCmd,
  uNet,
  // CW keyer factory: the four adapters are listed so their initialization
  // sections run (they self-install into the KeyerXXX slots).  This unit is
  // now a FACADE over uCWKeyerBase.ActiveCWKeyer rather than a place where the
  // 4-way keyer dispatch is re-implemented per procedure.
  uCWKeyerBase,
  uCWKeyerCAT,
  uCWKeyerWinKey,
  uCWKeyerCPU,
  (* The digital engine seam (issue #460): uMmttyEngine is listed so its
     initialization runs and installs MMTTY as the active engine. *)
  uDigitalEngine,
  uMmttyEngine,
  uKeyerState,     (* KeyingMayHaveChanged -- the CW method cell re-asks *)
  (* LogStoreRecordContestStatement -- a line-input memory edit is committed
     to the log as it is made (R2, 2026-10-23). *)
  uLogStore,
  uTXInhibitView,   (* NoteTransmitStarting -- issue #97, trigger 1 *)
  uHeadphoneLatch,  (* NoteMessageStarting *)
  uMessageText,     (* UpgradeOldMessageCodes -- <03>X<04> becomes {X} on load *)
  MainUnit, uAppLogger; {KK1L: 6.72 Allows use of SniffOutControlCharacters}

type
  SendData = record
    SendTime: integer; { Time in milliseconds }
    SendState: boolean; { True for key on }
  end;

  {SendingOnRadioOne: BOOLEAN; {KK1L: 6.72 Moved to global (INTERFACE section) for use in LOGSUBS}
  {SendingOnRadioTwo: BOOLEAN; {KK1L: 6.72 Moved to global (INTERFACE section) for use in LOGSUBS}

//   NEWCW                           : TCW;


procedure BeginCWCapture;
begin
   CWCaptureActive := True;
   CWBurstAccum := '';
end;

procedure EndCWCapture;
begin
   CWCaptureActive := False;
   if CWBurstAccum <> '' then
      begin
      if ActiveMode = Digital then
         begin
         LastDigitalMessage := CWBurstAccum;
         end
      else
         begin
         LastCWMessage := CWBurstAccum;
         end;
      end;
end;

function LastMessageForMode(aMode: ModeType): Str160;
begin
   if aMode = Digital then
      begin
      Result := LastDigitalMessage;
      end
   else
      begin
      Result := LastCWMessage;
      end;
end;

(* ISSUE #97, TRIGGER 1: TR4W IS ABOUT TO KEY A RADIO WITH CW.  Called from the
  two arms of AddStringToBuffer that SEND -- every CW message, every F-key, the
  autosend start, the keyboard window and a repeat come through them, so a
  check per caller would be thirty-odd copies.  Inside the arms, so only where
  the send is known to proceed: not with CW off, not in the digital arm (which
  keys through PTTOn's own hook), not for the CW-by-CAT terminator (a control
  sentinel) and not for '' (the sidetone toggle sends one).  The radio is the
  keyer's own answer, and nil -- a CW-by-CAT radio whose CAT keying is off --
  means nothing is keyed.  Asked BEFORE the send so the warning is not behind
  the radio's TX report; NoteTransmitStarting never raises into this path. *)
procedure NoteCWKeyUp(const Msg: Str160);
var
   radio: RadioPtr;
begin
   if (Msg = '') or (Msg = CWByCATBufferTerminator) then
      begin
      Exit;
      end;

   radio := KeyedRadioPtr;
   if radio <> nil then
      begin
      NoteTransmitStarting(radio);
      NoteMessageStarting(radio);
      end;
end;

procedure AddStringToBuffer(Msg: Str160; Tone: integer);
var
  engine                                : TDigitalEngine;
  //localMsg                             : string;
begin

   //localMsg                                               := Format('Adding %s to CW Buffer', [Msg]);
   //AddStringToTelnetConsole(PChar(localMsg),tstAlert);
   logger.Debug('[AddStringToBuffer] Adding (%s) to CW Buffer',[Msg]);
   // 'ctrl-=' repeat-last-CW-message: record the actual expanded text being sent
   // (skip the CWByCAT control sentinel, which is not on-air content).
   if CWCaptureActive and (Msg <> CWByCATBufferTerminator) then
      begin
      CWBurstAccum := CWBurstAccum + Msg;
      end;
   (* A DIGITAL message is not CW and must never reach a CW keyer: the CAT arm
     below has no mode test of its own, so without this a Digital message on a
     CW-by-CAT radio went out as a KY command (2026-12-12).  The Digital arm
     further down takes it. *)
   if (ActiveMode <> Digital) and
      ( (Msg = CWByCATBufferTerminator) or
        ((CWEnabled and MessageGoesByCAT )) ) then   // ny4i 4.44.5    + Issue 111
      begin
      NoteCWKeyUp(Msg);    (* issue #97 -- see NoteCWKeyUp *)
      // Gate expression unchanged (note the terminator BYPASSES the enable
      // gates on purpose).  The arm body moved verbatim into
      // TCWKeyerCAT.SendString, including the KeyersSwapped resolution.
      KeyerCAT.SendString(Msg, Tone);
   //   tStartAutoCQ;   This was a test but it cannot work like this in CWBYCAT.
   { In CWByCat, we need to know when the radio actually stops sending so we can start the timer then.
    The radio has to support a way to interrogate if it is transmitting after we send a cw string.
    We can poll the TX status of the radio  or use the TB command in the K3 which is the number of characters remaining
    to be sent. If we poll with a TB;, then we will get back TB<t><rr><s>, where t (0-9) is the count of characters
    from the KY command remaining to be sent.<rr> is the count of characters remaining in the buffer 00-40  and I think s
    is a variable length string of the characters that remain. This would only work with a K3 or radio that has a similar feature.
    - The real issue is this is received long after we have issued the command so in the regular poling
    of the radio we would need some flags to indicate we are transmitting a CWBYCAT sent buffer, and then when it is done,
    set autocq and other things we do when we are done with transmitting.
     - 12-12-2005 ny4i } //4.44.5
    // The above was just a theory and notes if there are any future issues // 4.44.5
     { First question is how do we poll the radio}
      Exit;
      end;
  if ActiveMode = Digital then
     begin
         (* The CW-by-CAT terminator is a control sentinel, not text: posted to
           the digital engine as text it would be sent as a character.  It IS
           the end-of-message marker, though (SendCrypticCWString appends it to
           every message), so it goes to the engine as EndMessage -- the
           fldigi engine commits the message it has gathered; MMTTY ignores
           it. *)
         engine := ActiveDigitalEngine;
         if Msg = CWByCATBufferTerminator then
            begin
            if engine <> nil then
               begin
               logger.Trace('[Digital] end of message -> engine %s', [engine.Name]);
               engine.EndMessage;
               end
            else
               begin
               logger.Warn('[Digital] end of message but no digital engine is installed');
               end;
            Exit;
            end;

         (* The text goes to the digital engine (issue #460): MMTTY today,
           uMmttyEngine.TMmttyEngine.SendText holds what stood here. *)
         if engine = nil then
            begin
            logger.Warn('[AddStringToBuffer] no digital engine is installed; (%s) not sent', [Msg]);
            end
         else
            begin
            NoteMessageStarting(ActiveRadioPtr);
            engine.SendText(Msg);
            end;

         Exit;
     end;

  if CWEnabled then
  begin
{$IF OZCR2008}
    CWMessageToNetwork                                      := CWMessageToNetwork + Msg;
{$IFEND}

    // The WinKeyer / YCCC / CPU arms that stood here are now the adapters'
    // SendString bodies, selected by MessageCWKeyer in the same precedence, for
    // the radio this text is for.
    // (It cannot return KeyerCAT here in practice -- MessageGoesByCAT was just
    // tested False above; a mid-call flip harmlessly routes to the CAT adapter,
    // which is the correct destination anyway.)
    NoteCWKeyUp(Msg);    (* issue #97 -- see NoteCWKeyUp *)
    MessageCWKeyer.SendString(Msg, Tone);
  end;
end;

function KeyerOutputRadioPtr: RadioPtr;
begin
   if KeyersSwapped then
      begin
      Result := InactiveRadioPtr;
      end
   else
      begin
      Result := ActiveRadioPtr;
      end;
end;

function MessageGoesByCAT: boolean;
begin
   Result := IsCWByCATActive(KeyerOutputRadioPtr);
end;

function KeyedRadioPtr: RadioPtr;
begin
   Result := MessageCWKeyer.KeyedRadio;
end;

{------------------------------------------------------------------------------
ny4i Issue 153
This adds up the element lengths to use in a calculation to determine how long it will take to send.
}
function CalculateElements(sMsg: string): integer;
const
   (* A word space is seven dits, and the character before it brought three. *)
   REST_OF_WORD_SPACE = 4;
var
   i: integer;
   s: string;
   s1: string;
begin
   Result                                                   := 0;
   if not assigned(slElements) then
      begin
      exit;
      end;
   logger.trace('Calculating elements for %s',[sMsg]);
   for i                                                    := 1 to (length(sMsg)) do
      begin
      s                                                     := Copy(sMsg,i,1);
      if s = ' ' then
         begin
         Result                                             := Result + REST_OF_WORD_SPACE;
         end
      else
         begin
         s1                                                 := slElements.Values[s];
         if length(s1) > 0 then
            begin
            Result                                          := Result + StrToIntDef(s1, 0);
            logger.trace('CW Element %s = %s elements',[s, s1]);
            end
         else
            begin
            logger.trace('Missing CW element for %s',[s]);
            Result                                          := Result + 5; // average 5
            end;
         end;
      end;

end;
//------------------------------------------------------------------------------
function CWStillBeingSent: boolean;
begin
  // Was an if/else chain in exactly ActiveCWKeyer's precedence.
  // ny4i Issue 149: with CWBC it was possible to miss that we were still sending.
  (* THE KEYER OF THE MESSAGE, and the active radio's when it is another one. *)
  Result := MessageCWKeyer.StillBeingSent;
  if (not Result) and (MessageCWKeyer <> ActiveCWKeyer) then
     begin
     Result := ActiveCWKeyer.StillBeingSent;
     end;
end;

function DigitalMessageBusy: boolean;
var
   engine: TDigitalEngine;
begin
   Result := False;
   engine := ActiveDigitalEngine;
   if engine <> nil then
      begin
      Result := engine.IsBusy;
      end;
end;

function StopDigitalMessageOnEscape: boolean;
var
   engine: TDigitalEngine;
begin
   Result := False;
   if ActiveMode <> Digital then
      begin
      Exit;
      end;
   engine := ActiveDigitalEngine;
   if engine = nil then
      begin
      Exit;
      end;
   if not engine.IsBusy then
      begin
      Exit;
      end;
   logger.Info('[Digital] Escape: %s aborts the message', [engine.Name]);
   engine.Abort;
   Result := True;
end;

procedure RunDigitalMessageEnded;
begin
   tStartAutoCQ;
   BackToInactiveRadioAfterQSO;
end;

procedure DigitalMessageDone(aCompleted: boolean);
begin
   (* A refused or failed message (fldigi's link down, a call that failed)
     re-arms nothing: re-arming on a dead link would loop a CQ that never
     goes out. *)
   if not aCompleted then
      begin
      Exit;
      end;
   (* Another message is already queued behind this one (a chained message):
     the end is that one's, not this one's. *)
   if DigitalMessageBusy then
      begin
      Exit;
      end;
   logger.Info('[Digital] message done; end-of-message job');
   if Assigned(DigitalMessageEndedJob) then
      begin
      DigitalMessageEndedJob;
      end;
end;

type
   (* TDigitalMessageDoneEvent is a method pointer; this holds the method. *)
   TDigitalMessageDoneBinding = class
   public
      procedure Done(aCompleted: boolean);
   end;

procedure TDigitalMessageDoneBinding.Done(aCompleted: boolean);
begin
   DigitalMessageDone(aCompleted);
end;

var
   DigitalMessageDoneBinding: TDigitalMessageDoneBinding = nil;

function DeleteLastCharacter: boolean;
begin
  // ny4i Issue 149 (general stability of CWBC).  NOTE the WinKeyer arm here
  // used to fall out WITHOUT setting Result (garbage); the adapter pins True.
  Result := ActiveCWKeyer.DeleteLastChar;
end;

procedure FlushCWBuffer;

begin
//  CPUKeyer.PTTUnForce;
  // BROADCAST, not routed -- every backend is flushed, in the historical order
  // (CAT first, then the CPU keyer, and the WinKeyer busy latch).
  // Each arm's body, and its guards, moved verbatim into that keyer's Flush.
  // Still a broadcast, but each arm now guards its OWN device: the CAT arm was
  // already gated per radio on IsCWByCATActive, and the WinKeyer arm is gated on
  // wkHasPendingOutput.  A keyer that is not sending therefore costs no device
  // I/O.  It stays a broadcast on purpose -- selection is per-message and
  // per-radio (uCWKeyerBase.ActiveCWKeyer), so routing to the active keyer alone
  // would strand buffered state on whichever keyer sent the PREVIOUS message,
  // and would miss the CAT arm's inactive-radio case entirely.
  KeyerCAT.Flush;
  tAutoSendMode                                             := False;
  KeyerCPU.Flush;
  KeyerWinKey.Flush;   // Q1 resolved: this arm now owns the wkClearBuffer (task #22)
end;

procedure FlushCWBufferAndClearPTT(const fromWhere: string = '');

begin
  // Log BEFORE flushing: if this turns out to be aborting CW that should still
  // be running, the caller is the thing we need named.
  if fromWhere <> '' then
     begin
     logger.Debug('[FlushCWBufferAndClearPTT] called from %s (CW-by-CAT sending: active=%s inactive=%s)',
                  [fromWhere,
                   BoolToStr(ActiveRadioPtr.CWByCAT_Sending, True),
                   BoolToStr(InactiveRadioPtr.CWByCAT_Sending, True)]);
     end
  else
     begin
     logger.Debug('[FlushCWBufferAndClearPTT] called from an UNTAGGED site (CW-by-CAT sending: active=%s inactive=%s)',
                  [BoolToStr(ActiveRadioPtr.CWByCAT_Sending, True),
                   BoolToStr(InactiveRadioPtr.CWByCAT_Sending, True)]);
     end;
  FlushCWBuffer;
  PTTOff;
  ReleaseCPUKeyerPTT;   (* a CPU keyer message on the radio that is not active *)
end;

procedure FinishRTTYTransmission(Msg: Str160);


begin
  {
    if (ActiveMode = Digital) and (ActiveRTTYPort <> NoPort) then
    begin
      while not CPUKeyer.SerialPortOutputBuffer[ActiveRTTYPort].FreeSpace >= length(Msg) + 1 do ;
 
      if length(Msg) > 0 then
        for CharPointer                                     := 1 to length(Msg) do
          CPUKeyer.SerialPortOutputBuffer[ActiveRTTYPort].AddEntry(ord(Msg[CharPointer]));
 
      if length(RTTYReceiveString) > 0 then
        for CharPointer                                     := 1 to length(RTTYReceiveString) do
          CPUKeyer.SerialPortOutputBuffer[ActiveRTTYPort].AddEntry(ord(RTTYReceiveString[CharPointer]));
 
    end;
 
    RTTYTransmissionStarted                                 := False;
   }
end;
{-------------------------------------------------------------------------------
ny4i Issie 153
Helper function to easily refer to the number of dot and dashes in a character
}
function ElementLength(dots: integer; dashes: integer): integer;
begin
   Result                                                   := (dots * 1) + (dashes*3) +
             ((dots + dashes) - 1)   + // Internel element space
             3; //space ater character
end;
{------------------------------------------------------------------------------
This procedure is called only at the start of the program to build the StringList name/value pairs
// NY4I Issue154}
procedure LoadElements(sl: TStringList);
begin
   if Assigned(sl) then
      begin
      sl.Sorted                                             := false;
      sl.CommaText                                          := 'A=' + IntToStr(ElementLength(1,1)) +
                     ',B=' + IntToStr(ElementLength(3,1)) +
                     ',C=' + IntToStr(ElementLength(2,2)) +
                     ',D=' + IntToStr(ElementLength(2,1)) +
                     ',E=' + IntToStr(ElementLength(1,0)) +
                     ',F=' + IntToStr(ElementLength(3,1)) +
                     ',G=' + IntToStr(ElementLength(1,2)) +
                     ',H=' + IntToStr(ElementLength(4,0)) +
                     ',I=' + IntToStr(ElementLength(2,0)) +
                     ',J=' + IntToStr(ElementLength(1,3)) +
                     ',K=' + IntToStr(ElementLength(1,2)) +
                     ',L=' + IntToStr(ElementLength(3,1)) +
                     ',M=' + IntToStr(ElementLength(0,2)) +
                     ',N=' + IntToStr(ElementLength(1,1)) +
                     ',O=' + IntToStr(ElementLength(0,3)) +
                     ',P=' + IntToStr(ElementLength(2,2)) +
                     ',Q=' + IntToStr(ElementLength(1,3)) +
                     ',S=' + IntToStr(ElementLength(3,0)) +
                     ',T=' + IntToStr(ElementLength(0,1)) +
                     ',U=' + IntToStr(ElementLength(2,1)) +
                     ',V=' + IntToStr(ElementLength(3,1)) +
                     ',W=' + IntToStr(ElementLength(1,2)) +
                     ',X=' + IntToStr(ElementLength(2,2)) +
                     ',Y=' + IntToStr(ElementLength(1,3)) +
                     ',Z=' + IntToStr(ElementLength(2,2)) +
                     ',1=' + IntToStr(ElementLength(1,4)) +
                     ',2=' + IntToStr(ElementLength(2,3)) +
                     ',3=' + IntToStr(ElementLength(3,2)) +
                     ',4=' + IntToStr(ElementLength(4,1)) +
                     ',5=' + IntToStr(ElementLength(5,0)) +
                     ',6=' + IntToStr(ElementLength(4,1)) +
                     ',7=' + IntToStr(ElementLength(3,2)) +
                     ',8=' + IntToStr(ElementLength(2,3)) +
                     ',9=' + IntToStr(ElementLength(1,4)) +
                     ',0=' + IntToStr(ElementLength(0,5)) +
                     ',?=' + IntToStr(ElementLength(4,2))
                   + ',+=' + IntToStr(ElementLength(3,2)) // AR
                   + ',^=' + '-3' // Icom special character so remove the interspace
                   + ',%=' + IntToStr(ElementLength(4,1)) // K3 AS
                   + ',%=' + IntToStr(ElementLength(4,1)) // K3 AS
                   + ',*=' + IntToStr(ElementLength(4,2)) // K3 SK
                     ;
      sl.Sorted                                             := true;
      end;

end;
{------------------------------------------------------------------------------}
procedure SendStringAndStop(Msg: Str160);

//var
  //CharPointer                           : integer;

begin
  if ActiveMode = CW then
     begin
     if CWEnabled then
        begin
        //            CPUKeyer.AddStringToCWBuffer (MSG, Config.CWTone);
    (* Every caller means the active radio: a QTC, DE and the call, QRV. *)
    ReturnKeyersToActiveRadio;
    AddStringToBuffer(Msg, CWToneNow);
    if IsCWByCATActive then
       begin
       // Q7 no longer bypasses the factory: the terminator goes through the
       // CAT keyer like everything else now that the send logic lives there.
       //
       // AND TO THE SAME RADIO AS THE TEXT (2026-10-26).  This sent the
       // terminator to ActiveRadioPtr while AddStringToBuffer had routed the
       // text by KeyerOutputRadioPtr -- the INACTIVE radio while the keyers are
       // swapped -- and CWByCATSend holds a radio's text until ITS terminator,
       // so the text sat in the other radio's buffer unsent.  The CAT keyer's
       // own SendString routes both.
       KeyerCAT.SendString(CWByCATBufferTerminator, CWToneNow); // ny4i Issue 149 This closes and sends the buffer
       end;
        end;
     Exit;
     end;

  {
    if (ActiveMode = Digital) and (ActiveRTTYPort <> NoPort) then
    begin
      CPUKeyer.SerialPortOutputBuffer[ActiveRTTYPort].AddEntry(ord(CarriageReturn));
      CPUKeyer.SerialPortOutputBuffer[ActiveRTTYPort].AddEntry(ord(LineFeed));
 
      while not CPUKeyer.SerialPortOutputBuffer[ActiveRTTYPort].FreeSpace >= length(Msg) + 2 do ;
 
      if length(RTTYSendString) > 0 then
        for CharPointer                                     := 1 to length(RTTYSendString) do
          CPUKeyer.SerialPortOutputBuffer[ActiveRTTYPort].AddEntry(ord(RTTYSendString[CharPointer]));
 
      for CharPointer                                       := 1 to length(Msg) do
        CPUKeyer.SerialPortOutputBuffer[ActiveRTTYPort].AddEntry(ord(Msg[CharPointer]));
 
      if length(RTTYReceiveString) > 0 then
        for CharPointer                                     := 1 to length(RTTYReceiveString) do
          CPUKeyer.SerialPortOutputBuffer[ActiveRTTYPort].AddEntry(ord(RTTYReceiveString[CharPointer]));
 
      CPUKeyer.SerialPortOutputBuffer[ActiveRTTYPort].AddEntry(ord(CarriageReturn));
      CPUKeyer.SerialPortOutputBuffer[ActiveRTTYPort].AddEntry(ord(LineFeed));
    end;
  }
end;

(* Every keyer, and no radio. *)
procedure SetSpeedOfKeyers(Speed: integer);
begin
  DisplayedCodeSpeed                                        := Speed;
  if Speed > 0 then
     begin
     CodeSpeed                                               := Speed;
     KeyerCPU.SetSpeed(Speed);
     tSetPaddleElementLength;
     // Broadcast, same order as before.  Each keyer guards itself.
     KeyerWinKey.SetSpeed(Speed);
     end;
end;

procedure SetSpeed(Speed: integer {byte});
var
  radio: RadioPtr;
begin
  SetSpeedOfKeyers(Speed);
  // Radio speed-sync stays HERE, not in the CAT adapter: it is orthogonal to
  // which keyer keys (it must fire even while the WinKeyer is keying).
  (* THE RADIO BEING KEYED. It was the active one, so a message for the inactive
    radio left the active radio at the other one's speed. *)
  radio := KeyerOutputRadioPtr;
  if (Speed > 0) and radio.CWSpeedSync then
     begin
     radio.SetRadioCWSpeed(Speed);
     end;
end;

procedure SetPTT;

begin
  if not CWEnabled then Exit; { Pretty weird looking code Tree! }
end;

procedure SetNewCodeSpeed;

{ This procedure will ask what code speed you want to use and set it }

var
  WPM                                   : integer;

begin
  WPM                                                       := QuickEditInteger(TC_WPMCODESPEED, 2);
  if WPM <> -1 then
     begin
     SetSpeed(WPM);
     DisplayCodeSpeed {(CodeSpeed, CWEnabled, DVPOn, ActiveMode)};
     end;
end;

function TimeString: Str10;
{ THE SIGNATURE IS DELIBERATELY UNCHANGED -- 38 callers.  Only the body moves.

  It was TF.Format (wsprintfA) writing through `@Result[1]`, then setting the
  length byte by hand.  That is the ShortString-into-a-Win32-API pattern: a
  ShortString is not null-terminated, so the API writes a terminator into
  whatever byte follows and the caller has to zero the buffer first and fix
  the length afterwards.  Assigning a normal string does all three. }

begin
  tGetSystemTime;
  Result := Str10(uFreqTimeFormat.FormatHourMinute(UTC.wHour, UTC.wMinute, ''));
end;

function QSONumberString(QSONumber: integer): string;
var
  TempString                            : Str80;
begin
  Str(QSONumber, TempString);
  QSONumberString                                           := TempString;
end;

procedure DisplayCrypticCWMenu;

begin

end;

procedure DisplayCrypticSSBMenu;

begin

end;

procedure ShowCQFunctionKeyStatus;

var
  { AnsiChar: these loops run past 127 (ControlF1..AltF12 are 124..147) and
    the F-key constants are AnsiChar. A WideChar loop variable holds U+20xx
    for those values, not the ordinal -- see uFunctionKeys.ShowFMessages. }
  Key                                   : AnsiChar;
  TempString                            : Str160;

begin
  //    GoToXY (1, 1);
//  Windows.SetDlgItemTextA(MemProgHWND, 102, TC_PRESSCQFUNCTIONKEYTOPROGRAM);
//  Windows.SetWindowTextA(MemProgHWND, TC_CQFUNCTIONKEYMEMORYSTATUS);
  case KeyStatus of
    NormalKeys:
      begin
        //            WriteLnCenter ('CQ FUNCTION KEY MEMORY STATUS');

        for Key                                             := F1 to F12 do
           begin
           Str(Ord(Key) - Ord(F1) + 1, TempString);
           TempString                                        := 'F' + TempString + ' - ';

           if (ActiveMode = CW) or (ActiveMode = Digital) then
              begin
              if GetCQMemoryString(CW, Key) <> '' then {KK1L: 6.73 Added Mode}
                 begin
                 TempString                                    := TempString + GetCQMemoryString(CW, Key); {KK1L: 6.73 Added Mode}
                 end;

              end
           else
             if GetCQMemoryString(Phone, Key) <> '' then
                begin
                TempString                                    := TempString {+ DVPPath} + GetCQMemoryString(Phone, Key); {KK1L: 6.73 Added Mode}
                end;

           if length(TempString) > 79 then
              begin
              TempString                                      := Copy(TempString, 1, 78) + '+';
              end;
 //          Windows.SetWindowTextA(MessagesValues[Ord(Key)], PAnsiChar(WinAnsi(TempString)));
             //                ClrEol;
             //                WriteLn (TempString);
           end;
      end;

    AltKeys:
      begin
        //            WriteLnCenter ('ALT-CQ FUNCTION KEY MEMORY STATUS');

        for Key                                             := AltF1 to AltF12 do
           begin
           Str(Ord(Key) - Ord(AltF1) + 1, TempString);
           TempString                                        := 'Alt-F' + TempString + ' - ';

           if GetCQMemoryString(ActiveMode, Key) <> '' then {KK1L: 6.73 Added Mode}
              begin
              TempString                                      := TempString + GetCQMemoryString(ActiveMode, Key); {KK1L: 6.73 Added Mode}
              end;

           if length(TempString) > 79 then
              begin
              TempString                                      := Copy(TempString, 1, 78) + '+';
              end;
 //          Windows.SetWindowTextA(MessagesValues[Ord(Key) - 24], PAnsiChar(WinAnsi(TempString)));
             //                ClrEol;
             //                WriteLn (TempString);
           end;
      end;

    ControlKeys:
      begin
        //            WriteLnCenter ('CONTROL-CQ FUNCTION KEY MEMORY STATUS');

        for Key                                             := ControlF1 to ControlF12 do
           begin
           Str(Ord(Key) - Ord(ControlF1) + 1, TempString);
           TempString                                        := 'Ctrl-F' + TempString + ' - ';

           if GetCQMemoryString(ActiveMode, Key) <> '' then {KK1L: 6.73 Added mode}
              begin
              TempString                                      := TempString + GetCQMemoryString(ActiveMode, Key); {KK1L: 6.73 Added mode}
              end;

           if length(TempString) > 79 then
              begin
              TempString                                      := Copy(TempString, 1, 78) + '+';
              end;
 //          Windows.SetWindowTextA(MessagesValues[Ord(Key) - 12], PAnsiChar(WinAnsi(TempString)));
             //                ClrEol;
             //                WriteLn (TempString);
           end;
      end;
  end;
end;

procedure ShowExFunctionKeyStatus;

var
  { AnsiChar: these loops run past 127 (ControlF1..AltF12 are 124..147) and
    the F-key constants are AnsiChar. A WideChar loop variable holds U+20xx
    for those values, not the ordinal -- see uFunctionKeys.ShowFMessages. }
  Key                                   : AnsiChar;
  TempString                            : Str160;

begin
  //    GoToXY (1, 1);
//  Windows.SetDlgItemTextA(MemProgHWND, 102, TC_PRESSEXFUNCTIONKEYTOPROGRAM);
//  Windows.SetWindowTextA(MemProgHWND, TC_EXCHANGEFUNCTIONKEYMEMORYSTATUS);
  case KeyStatus of
    NormalKeys:
      begin
        //            WriteLnCenter ('EXCHANGE FUNCTION KEY MEMORY STATUS');

        if ActiveMode = CW then
           begin
           //          Windows.SetWindowTextA(MessagesValues[VK_F1], 'F1 - Set by the MY CALL statement in config file' {TC_F1SETBYTHEMYCALLSTATEMENTINCONFIG});
           //          Windows.SetWindowTextA(MessagesValues[VK_F2], 'F2 - Set by S&P EXCHANGE and REPEAT S&P EXCHANGE' {TC_F2SETBYSPEXCHANGEANDREPEATSP});
                       //                  WriteLn('F1 - Set by the MY CALL statement in config file');
                       //                  WriteLn('F2 - Set by S&P EXCHANGE and REPEAT S&P EXCHANGE');

                     for Key                                           := F3 to F12 do
                        begin
                        Str(Ord(Key) - Ord(F1) + 1, TempString);
                        TempString                                      := 'F' + TempString + ' - ';

                            {KK1L: 6.73 Added mode to GetExMemoryString}
                        if GetEXMemoryString(ActiveMode, Key) <> '' then
                           begin
                           TempString                                    := TempString + GetEXMemoryString(ActiveMode, Key);
                           end;

                        if length(TempString) > 79 then
                           begin
                           TempString                                    := Copy(TempString, 1, 78) + '+';
                           end;
            //            Windows.SetWindowTextA(MessagesValues[Ord(Key)], PAnsiChar(WinAnsi(TempString)));
                            //                    ClrEol;
                            //                    WriteLn (TempString);
                        end;
           end
        else
           begin
           for Key                                           := F1 to F12 do
              begin
              Str(Ord(Key) - Ord(F1) + 1, TempString);
              TempString                                      := 'F' + TempString + ' - ';

                {KK1L: 6.73 Added mode to GetExMemoryString}
              if GetEXMemoryString(ActiveMode, Key) <> '' then
                 begin
                 TempString                                    := TempString {+ DVPPath} + GetEXMemoryString(ActiveMode, Key);
                 end;

              if length(TempString) > 79 then
                 begin
                 TempString                                    := Copy(TempString, 1, 78) + '+';
                 end;
  //            Windows.SetWindowTextA(MessagesValues[Ord(Key)], PAnsiChar(WinAnsi(TempString)));
                //                    ClrEol;
                //                    WriteLn (TempString);
              end;
           end;
      end;

    AltKeys:
      begin
        //            WriteLnCenter ('ALT-EXCHANGE FUNCTION KEY MEMORY STATUS');

        for Key                                             := AltF1 to AltF12 do
           begin
           Str(Ord(Key) - Ord(AltF1) + 1, TempString);
           TempString                                        := 'Alt-F' + TempString + ' - ';

             {KK1L: 6.73 Added mode to GetExMemoryString}
           if GetEXMemoryString(ActiveMode, Key) <> '' then
              begin
              TempString                                      := TempString + GetEXMemoryString(ActiveMode, Key);
              end;

           if length(TempString) > 79 then
              begin
              TempString                                      := Copy(TempString, 1, 78) + '+';
              end;
             //                 ClrEol;
             //                WriteLn (TempString);
           end;
      end;

    ControlKeys:
      begin
        //            WriteLnCenter ('CONTROL-EXCHANGE FUNCTION KEY MEMORY STATUS');

        for Key                                             := ControlF1 to ControlF12 do
           begin
           Str(Ord(Key) - Ord(ControlF1) + 1, TempString);
           TempString                                        := 'Ctrl-F' + TempString + ' - ';

             {KK1L: 6.73 Added mode to GetExMemoryString}
           if GetEXMemoryString(ActiveMode, Key) <> '' then
              begin
              TempString                                      := TempString + GetEXMemoryString(ActiveMode, Key);
              end;

           if length(TempString) > 79 then
              begin
              TempString                                      := Copy(TempString, 1, 78) + '+';
              end;
             //    ClrEol;
              //  WriteLn (TempString);
           end;
      end;
  end;
end;

procedure ShowOtherMemoryStatus;

{var
  TempString                            : Str160;
}
begin
//  Windows.SetDlgItemTextA(MemProgHWND, 102, TC_NUMBERORLETTEROFMESSAGETOBEPROGRAM);

  if (ActiveMode = CW) or (ActiveMode = Digital) then
     begin
      //         GoToXY(1, 1);
      //         WriteLnCenter('OTHER CW MESSAGE MEMORY STATUS');

//    Windows.SetWindowTextA(MemProgHWND, TC_OTHERCWMESSAGEMEMORYSTATUS);

      //         ClrEol;
//         TempString                                       := ' 1. Call Okay Now - ' + Settings.Messages.CallOkNowCw;
//         if length(TempString) > 79 then TempString       := Copy(TempString, 1, 78) + '+';
//         WriteLn(TempString);
//    Windows.SetWindowTextA(MessagesValues[112], PAnsiChar(WinAnsi('Call Okay Now - ' + Settings.Messages.CallOkNowCw)));
      //         ClrEol;
      //         TempString                                 := ' 2. CQ Exchange   - ' + Settings.Messages.CqExchangeCw;
      //         if length(TempString) > 79 then TempString := Copy(TempString, 1, 78) + '+';
      //         WriteLn(TempString);
//    Windows.SetWindowTextA(MessagesValues[113], PAnsiChar(WinAnsi('CQ Exchange   - ' + Settings.Messages.CqExchangeCw)));

      //         ClrEol;
      //         TempString                                 := ' 3. CQ Ex Name    - ' + Settings.Messages.CqExchangeCwNameKnown;
      //         if length(TempString) > 79 then TempString := Copy(TempString, 1, 78) + '+';
      //         WriteLn(TempString);
//    Windows.SetWindowTextA(MessagesValues[114], PAnsiChar(WinAnsi('CQ Ex Name    - ' + Settings.Messages.CqExchangeCwNameKnown)));

      //         ClrEol;
      //         TempString                                 := ' 4. QSL Message   - ' + Settings.Messages.QslCw;
      //         if length(TempString) > 79 then TempString := Copy(TempString, 1, 78) + '+';
      //         WriteLn(TempString);
//    Windows.SetWindowTextA(MessagesValues[115], PAnsiChar(WinAnsi('QSL Message   - ' + Settings.Messages.QslCw)));
      //         ClrEol;
      //         TempString                                 := ' 5. QSO Before    - ' + Settings.Messages.QsoBeforeCw;
      //         if length(TempString) > 79 then TempString := Copy(TempString, 1, 78) + '+';
      //         WriteLn(TempString);
//    Windows.SetWindowTextA(MessagesValues[116], PAnsiChar(WinAnsi('QSO Before    - ' + Settings.Messages.QsoBeforeCw)));

      //         ClrEol;
      //         TempString                                 := ' 6. Quick QSL     - ' + Settings.Messages.QuickQslCw1;
      //         if length(TempString) > 79 then TempString := Copy(TempString, 1, 78) + '+';
      //         WriteLn(TempString);
//    Windows.SetWindowTextA(MessagesValues[117], PAnsiChar(WinAnsi('Quick QSL     - ' + Settings.Messages.QuickQslCw1)));

      //         ClrEol;
      //         TempString                                 := ' 7. Repeat S&P Ex - ' + Settings.Messages.RepeatSpExchangeCw;
      //         if length(TempString) > 79 then TempString := Copy(TempString, 1, 78) + '+';
      //         WriteLn(TempString);
//    Windows.SetWindowTextA(MessagesValues[118], PAnsiChar(WinAnsi('Repeat S&P Ex - ' + Settings.Messages.RepeatSpExchangeCw)));

      //         ClrEol;
      //         TempString                                 := ' 8. S&P Exchange  - ' + Settings.Messages.SpExchangeCw;
      //         if length(TempString) > 79 then TempString := Copy(TempString, 1, 78) + '+';
      //         WriteLn(TempString);
//    Windows.SetWindowTextA(MessagesValues[119], PAnsiChar(WinAnsi('S&P Exchange  - ' + Settings.Messages.SpExchangeCw)));

//    Windows.SetWindowTextA(MessagesValues[121], PAnsiChar(WinAnsi('Short 0       - ' + Settings.Cw.Short0)));
//    Windows.SetWindowTextA(MessagesValues[122], PAnsiChar(WinAnsi('Short 1       - ' + Settings.Cw.Short1)));
//    Windows.SetWindowTextA(MessagesValues[123], PAnsiChar(WinAnsi('Short 9       - ' + Settings.Cw.Short9)));

      //         ClrEol;
      //         Write('A. Short 0 = ', Settings.Cw.Short0, '   ',
      //            'B. Short 1 = ', Settings.Cw.Short1, '   ',
      //            'C. Short 2 = ', Settings.Cw.Short2, '   ',
      //            'D. Short 9 = ', Settings.Cw.Short9);
  end
  else
     begin
      //         GoToXY(1, 1);
      //         WriteLnCenter('OTHER SSB MESSAGE MEMORY STATUS');
//    Windows.SetWindowTextA(MemProgHWND, TC_OTHERSSBMESSAGEMEMORYSTATUS);
      //         ClrEol;
      //         TempString                                 := ' 1. Call Okay Now - ' + DVPPath + Settings.Messages.CallOkNowSsb;
      //         if length(TempString) > 79 then TempString := Copy(TempString, 1, 78) + '+';
      //         WriteLn(TempString);
//    Windows.SetWindowTextA(MessagesValues[112], PAnsiChar(WinAnsi('Call Okay Now - ' + Settings.Messages.CallOkNowSsb)));

  end;
end;

procedure AppendConfigFile(AddedLine: Str160);

//var
  //FileWrite                             : Text;

begin
{
  if OpenFileForAppend(FileWrite, LogConfigFileName) then
  begin
    WriteLn(FileWrite);
    WriteLn(FileWrite, AddedLine);
    Close(FileWrite);
  end;
}
end;

procedure DVKLIstenMessage(MemoryString: Str20);

begin
  DVPOn                                                     := True;

  MemoryString                                              := UpperCase(MemoryString);
  if MemoryString = 'DVK1' then
     begin
     StartDVK(1);
     end;
  if MemoryString = 'DVK2' then
     begin
     StartDVK(2);
     end;
  if MemoryString = 'DVK3' then
     begin
     StartDVK(3);
     end;
  if MemoryString = 'DVK4' then
     begin
     StartDVK(4);
     end;
  if MemoryString = 'DVK5' then StartDVK(5); {KK1L: 6.71}
  if MemoryString = 'DVK6' then StartDVK(6); {KK1L: 6.71}
  {IF MemoryString = 'DVK7' THEN StartDVK (7); {KK1L: 6.71}{KK1L: 6.72 removed}
end;

procedure DVKRecordMessage(MemoryString: Str20);

begin
  DVPOn                                                     := True;

  MemoryString                                              := UpperCase(MemoryString);

  if Copy(MemoryString, 1, 3) <> 'DVK' then Exit;

  DVKEnableWrite;

  if MemoryString = 'DVK1' then
     begin
     StartDVK(1);
     end;
  if MemoryString = 'DVK2' then
     begin
     StartDVK(2);
     end;
  if MemoryString = 'DVK3' then
     begin
     StartDVK(3);
     end;
  if MemoryString = 'DVK4' then
     begin
     StartDVK(4);
     end;
  if MemoryString = 'DVK5' then StartDVK(5); {KK1L: 6.71}
  if MemoryString = 'DVK6' then StartDVK(6); {KK1L: 6.71}
  {IF MemoryString = 'DVK7' THEN StartDVK (7); {KK1L: 6.71}{KK1L: 6.72 removed}

 //    REPEAT UNTIL KeyPressed;

  DVKDisableWrite;

  //    IF ReadKey = NullKey THEN ReadKey;
end;

procedure MemoryProgram;

var
  Key, FirstExchangeFunctionKey, FunctionKey: Char;
  TempString                            : Str160;
  TimeMark                              : QWord {TimeRecord};

begin
  case ActiveMode of
    Phone: FirstExchangeFunctionKey                         := F1;
    CW, Digital: FirstExchangeFunctionKey                   := F3;
  end;

  //  RemoveWindow(QuickCommandWindow);
  //  SaveSetAndClearActiveWindow(EditableLogWindow);

   {    WriteLnCenter ('MEMORY PROGRAM FUNCTION');
       WriteLn ('Press C to program a CQ function key.');
       WriteLn ('Press E to program an exchange/search and pounce function key.');
       WriteLn ('Press O to program the other non function key messages.');
       Write   ('Press ESCAPE to abort.');
   }
  MarkTime(TimeMark);

  repeat
    repeat until NewKeyPressed;
    Key                                                     := UpCase(NewReadKey);

    //      if ActiveMultiPort <> NoPort then
    if ElaspedSec100(TimeMark) > 3000 then
       begin
       //        RemoveAndRestorePreviousWindow;
     Exit;
       end;

  until (Key = 'C') or (Key = 'E') or (Key = 'O') or (Key = EscapeKey);

  //  RemoveAndRestorePreviousWindow;

  if Key = EscapeKey then Exit;

  //  RemoveWindow(TotalWindow);
  //  SaveSetAndClearActiveWindow(BigWindow);

  if (ActiveMode = CW) or (ActiveMode = Digital) then
     begin
     DisplayCrypticCWMenu
     end
  else
     begin
     DisplayCrypticSSBMenu;
     end;

  VisibleDupeSheetRemoved                                   := True;

  KeyStatus                                                 := NormalKeys;

  case Key of
    'C': repeat
        ShowCQFunctionKeyStatus;
        {                 GoToXY (1, Hi (WindMax));
                         Write (' Press CQ function key to program (F1, AltF1, CtrlF1), or ESCAPE to exit) : '); //KK1L: 6.72 changed
        }
        MarkTime(TimeMark);

        repeat
          repeat
            //                  if ActiveMultiPort <> NoPort then
            if ElaspedSec100(TimeMark) > 3000 then
               begin
               //                RemoveAndRestorePreviousWindow;
             Exit;
               end;

          until NewKeyPressed;
          FunctionKey                                       := UpCase(NewReadKey);

        until (FunctionKey = NullKey) or (FunctionKey = EscapeKey);

        if FunctionKey = EscapeKey then
           begin
           //          RemoveAndRestorePreviousWindow;
         Exit;
           end;

        FunctionKey                                         := NewReadKey;

        if ((FunctionKey >= F1) and (FunctionKey <= F10)) or
          ((FunctionKey >= ControlF1) and (FunctionKey <= ControlF10)) or
          ((FunctionKey >= AltF1) and (FunctionKey <= AltF10)) or
          ((FunctionKey >= F11) and (FunctionKey <= AltF12)) then
           begin
           if FunctionKey >= AltF1 then
              begin
              if KeyStatus <> AltKeys then
                 begin
                 KeyStatus                                     := AltKeys;
                 ShowCQFunctionKeyStatus;
                 end;
              end
           else
             if FunctionKey >= ControlF1 then
                begin
                if KeyStatus <> ControlKeys then
                   begin
                   KeyStatus                                   := ControlKeys;
                   ShowCQFunctionKeyStatus;
                   end;
                end
             else
               if KeyStatus <> NormalKeys then
                  begin
                  KeyStatus                                   := NormalKeys;
                  ShowCQFunctionKeyStatus;
                  end;

             //                            SaveSetAndClearActiveWindow(QuickCommandWindow);

           repeat
             TempString                                      := LineInput('Msg = ',
               GetCQMemoryString(ActiveMode, AnsiChar(Ord(FunctionKey))), {KK1L: 6.73 Added mode}
               True,
               (ActiveMode = Phone) and (Settings.Dvk.Enable or (ActiveDVKPort <> NoPort)));

             if TempString[1] = NullKey then
               if Settings.Dvk.Enable then
                  begin
                  //                case TempString[2] of
                             {KK1L: 6.73 Added mode}
                  //                  AltW: DVPRecordMessage(GetCQMemoryString(ActiveMode, FunctionKey), False);
                             {KK1L: 6.73 Added mode}
                  //                  AltR: DVPListenMessage(GetCQMemoryString(ActiveMode, FunctionKey), true);
                  //                end;
                  end
               else
                  begin
                  if ActiveDVKPort <> NoPort then
                        //                  case TempString[2] of
                                    {KK1L: 6.73 Added mode}
                        //                    AltW: DVKRecordMessage(GetCQMemoryString(ActiveMode, FunctionKey));
                                    {KK1L: 6.73 Added mode}
                        //                    AltR: DVKListenMessage(GetCQMemoryString(ActiveMode, FunctionKey));
                  end;
               //              end;

           until (TempString[1] <> NullKey);

           if (TempString <> EscapeKey) and
               {KK1L: 6.73 Added mode}
           (GetCQMemoryString(ActiveMode, AnsiChar(Ord(FunctionKey))) <> TempString) then
              begin
              SetCQMemoryString(ActiveMode, AnsiChar(Ord(FunctionKey)), TempString);
              (* THE OPERATOR STATED IT -- Q9: set-up leaves it alone now, and
                the log restores it at open (Q113). *)
              NoteCQMemoryStatedByOperator(ActiveMode, AnsiChar(Ord(FunctionKey)));

              (* AND IT IS IN THE LOG NOW, COMMITTED (R2, 2026-10-23) -- where
                D7 appended it to the .cfg at this point. AppendConfigFile
                stood here and has been an empty procedure since the .cfg
                stopped being written. BY ORDINAL: FunctionKey is a Char, and
                an implicit Char -> AnsiChar conversion goes through the code
                page, which loses every key from #128 up. *)
              LogStoreRecordContestStatement(string(
                 MessageMemoryCommand(True, ActiveMode, AnsiChar(Ord(FunctionKey)))));
              end;

             //          RemoveAndRestorePreviousWindow;
           end;
      until False;

    'E': repeat
        ShowExFunctionKeyStatus;
        //                 GoToXY (1, Hi (WindMax));
        //                 Write (' Press ex function key to program (F3-F12, Alt/Ctrl F1-F12) or ESCAPE to exit :');
                         {KK1L: 6.72 changed above line}

        MarkTime(TimeMark);

        repeat
          repeat
            //                  if ActiveMultiPort <> NoPort then
            if ElaspedSec100(TimeMark) > 3000 then
               begin
               //                RemoveAndRestorePreviousWindow;
             Exit;
               end;

          until NewKeyPressed;
          FunctionKey                                       := UpCase(NewReadKey);
        until (FunctionKey = NullKey) or (FunctionKey = EscapeKey);

        if FunctionKey = EscapeKey then
           begin
           //          RemoveAndRestorePreviousWindow;
         Exit;
           end;

        FunctionKey                                         := NewReadKey;

        if ((FunctionKey >= FirstExchangeFunctionKey) and (FunctionKey <= F10)) or
          ((FunctionKey >= ControlF1) and (FunctionKey <= ControlF10)) or
          ((FunctionKey >= AltF1) and (FunctionKey <= AltF10)) or
          ((FunctionKey >= F11) and (FunctionKey <= AltF12)) then
           begin
           if FunctionKey >= AltF1 then
              begin
              if KeyStatus <> AltKeys then
                 begin
                 KeyStatus                                     := AltKeys;
                 ShowExFunctionKeyStatus;
                 end;
              end
           else
             if FunctionKey >= ControlF1 then
                begin
                if KeyStatus <> ControlKeys then
                   begin
                   KeyStatus                                   := ControlKeys;
                   ShowExFunctionKeyStatus;
                   end;
                end
             else
               if KeyStatus <> NormalKeys then
                  begin
                  KeyStatus                                   := NormalKeys;
                  ShowExFunctionKeyStatus;
                  end;

             //          SaveSetAndClearActiveWindow(QuickCommandWindow);

           repeat
             TempString                                      := LineInput('Msg = ',
                 {KK1L: 6.73 Added mode to GetExMemoryString}
               GetEXMemoryString(ActiveMode, AnsiChar(Ord(FunctionKey))),
               True,
               (ActiveMode = Phone) and (Settings.Dvk.Enable or (ActiveDVKPort <> NoPort)));

             if TempString[1] = NullKey then
               if Settings.Dvk.Enable then
                  begin
                  //                case TempString[2] of
                             {KK1L: 6.73 Added mode to GetExMemoryString}
                  //                  AltW: DVPRecordMessage(GetEXMemoryString(ActiveMode, FunctionKey), False);
                  //                  AltR: DVPListenMessage(GetEXMemoryString(ActiveMode, FunctionKey), true);
                  //                end;
                  end
               else
                   //               if ActiveDVKPort <> NoPort then
                  //                  case TempString[2] of
                             {KK1L: 6.73 Added mode to GetExMemoryString}
                  //                    AltW: DVKRecordMessage(GetEXMemoryString(ActiveMode, FunctionKey));
                  //                    AltR: DVKListenMessage(GetEXMemoryString(ActiveMode, FunctionKey));
                  //                  end;

           until (TempString[1] <> NullKey);

           if TempString <> EscapeKey then
              begin
              SetEXMemoryString(ActiveMode, AnsiChar(Ord(FunctionKey)), TempString);
              (* THE OPERATOR STATED IT -- Q9 / Q113, as the CQ edit above. *)
              NoteEXMemoryStatedByOperator(ActiveMode, AnsiChar(Ord(FunctionKey)));

              (* AND COMMITTED TO THE LOG, as the CQ edit above (R2). *)
              LogStoreRecordContestStatement(string(
                 MessageMemoryCommand(False, ActiveMode, AnsiChar(Ord(FunctionKey)))));
              end;

             //          RemoveAndRestorePreviousWindow;
           end;
      until False;

    'O': repeat
        //            ShowOtherMemoryStatus;
                    //                 GoToXY (1, Hi (WindMax));

                    //                 Write ('Number or letter of message to be programmed (1-9, A-D, or ESCAPE to exit) : ');

        MarkTime(TimeMark);

        repeat
          repeat
            //                  if ActiveMultiPort <> NoPort then
            if ElaspedSec100(TimeMark) > 3000 then
               begin
               //                RemoveAndRestorePreviousWindow;
             Exit;
               end;

          until NewKeyPressed;
          //                     FunctionKey                := Upcase (ReadKey);
        until ((FunctionKey >= '1') and (FunctionKey <= '9')) or
          ((FunctionKey >= 'A') and (FunctionKey <= 'D')) or
          (FunctionKey = EscapeKey);

        if FunctionKey = EscapeKey then
           begin
           //          RemoveAndRestorePreviousWindow;
         Exit;
           end;

        //        SaveSetAndClearActiveWindow(QuickCommandWindow);

        case FunctionKey of
          '1':
            begin
              if ActiveMode <> Phone then
                 begin
                 TempString                                  := LineInput('Msg = ',
                   UTF8Encode(Settings.Messages.CallOkNowCw),
                   True,
                   False);

                 if TempString <> EscapeKey then
                    begin
                    Settings.Messages.CallOkNowCw                      := TempString;
                    AppendConfigFile('CALL OK NOW MESSAGE = ' + TempString);
                    end;
                 end
              else
                 begin
                 repeat
                   TempString                                := LineInput('Msg = ',
                     UTF8Encode(Settings.Messages.CallOkNowSsb),
                     True,
                     True);

                   if TempString[1] = NullKey then
                     if Settings.Dvk.Enable then
                        begin
                        {                      case TempString[2] of
                                                  AltW: DVPRecordMessage(UTF8Encode(Settings.Messages.CallOkNowSsb), False);
                                                  AltR: DVPListenMessage(UTF8Encode(Settings.Messages.CallOkNowSsb), true);
                                                end;
                                              }
                        end
                     else
                         //                    if ActiveDVKPort <> NoPort then
                       //                        case TempString[2] of
                       //                          AltW: DVKRecordMessage(UTF8Encode(Settings.Messages.CallOkNowSsb));
                       //                          AltR: DVKListenMessage(Settings.Messages.CallOkNowSsb);
                       //                        end;

                 until (TempString[1] <> NullKey);

                 if TempString <> EscapeKey then
                    begin
                    Settings.Messages.CallOkNowSsb                 := TempString;
                    AppendConfigFile('CALL OK NOW SSB MESSAGE = ' + TempString);
                    end;
                 end;
            end;

          '2':
            begin
              if ActiveMode <> Phone then
                 begin
                 TempString                                  := LineInput('Msg = ', UTF8Encode(Settings.Messages.CqExchangeCw), True, False);
                 if TempString <> EscapeKey then
                    begin
                    Settings.Messages.CqExchangeCw                                := TempString;
                    AppendConfigFile('CQ EXCHANGE = ' + TempString);
                    end;
                 end
              else
                 begin
                 repeat
                   TempString                                := LineInput('Msg = ',
                     UTF8Encode(Settings.Messages.CqExchangeSsb),
                     True,
                     True);

                   if TempString[1] = NullKey then
                     if Settings.Dvk.Enable then
                        begin
                        case TempString[2] of
                          AltW: DVPRecordMessage(UTF8Encode(Settings.Messages.CqExchangeSsb), False);
                          AltR: DVPListenMessage(UTF8Encode(Settings.Messages.CqExchangeSsb), True);
                        end;
                        end
                     else
                       if ActiveDVKPort <> NoPort then
                          begin
                          case TempString[2] of
                            AltW: DVKRecordMessage(UTF8Encode(Settings.Messages.CqExchangeSsb));
                            AltR: DVKLIstenMessage(UTF8Encode(Settings.Messages.CqExchangeSsb));
                          end;
                          end;

                 until (TempString[1] <> NullKey);

                 if TempString <> EscapeKey then
                    begin
                    Settings.Messages.CqExchangeSsb                           := TempString;
                    AppendConfigFile('CQ SSB EXCHANGE = ' + TempString);
                    end;
                 end;
            end;

          '3':
            begin
              if ActiveMode <> Phone then
                 begin
                 TempString                                  := LineInput('Msg = ', UTF8Encode(Settings.Messages.CqExchangeCwNameKnown), True, False);
                 if TempString <> EscapeKey then
                    begin
                    Settings.Messages.CqExchangeCwNameKnown                       := TempString;
                    AppendConfigFile('CQ EXCHANGE NAME KNOWN = ' + TempString);
                    end;
                 end
              else
                 begin
                 repeat
                   TempString                                := LineInput('Msg = ',
                     UTF8Encode(Settings.Messages.CqExchangeSsbNameKnown),
                     True,
                     True);

                   if TempString[1] = NullKey then
                     if Settings.Dvk.Enable then
                        begin
                        case TempString[2] of
                          AltW: DVPRecordMessage(UTF8Encode(Settings.Messages.CqExchangeSsbNameKnown), False);
                          AltR: DVPListenMessage(UTF8Encode(Settings.Messages.CqExchangeSsbNameKnown), True);
                        end;
                        end
                     else
                       if ActiveDVKPort <> NoPort then
                          begin
                          case TempString[2] of
                            AltW: DVKRecordMessage(UTF8Encode(Settings.Messages.CqExchangeSsbNameKnown));
                            AltR: DVKLIstenMessage(UTF8Encode(Settings.Messages.CqExchangeSsbNameKnown));
                          end;
                          end;
                 until (TempString[1] <> NullKey);

                 if TempString <> EscapeKey then
                    begin
                    Settings.Messages.CqExchangeSsbNameKnown                  := TempString;
                    AppendConfigFile('CQ SSB EXCHANGE NAME KNOWN = ' + TempString);
                    end;
                 end;
            end;

          '4':
            begin
              if ActiveMode <> Phone then
                 begin
                 TempString                                  := LineInput('Msg = ', UTF8Encode(Settings.Messages.QslCw), True, False);
                 if TempString <> EscapeKey then
                    begin
                    Settings.Messages.QslCw                                := TempString;
                    AppendConfigFile('QSL MESSAGE = ' + TempString);
                    end;
                 end
              else
                 begin
                 repeat
                   TempString                                := LineInput('Msg = ',
                     UTF8Encode(Settings.Messages.QslSsb),
                     True, True);

                   if TempString[1] = NullKey then
                     if Settings.Dvk.Enable then
                        begin
                        case TempString[2] of
                          AltW: DVPRecordMessage(UTF8Encode(Settings.Messages.QslSsb), False);
                          AltR: DVPListenMessage(UTF8Encode(Settings.Messages.QslSsb), True);
                        end;
                        end
                     else
                       if ActiveDVKPort <> NoPort then
                          begin
                          case TempString[2] of
                            AltW: DVKRecordMessage(UTF8Encode(Settings.Messages.QslSsb));
                            AltR: DVKLIstenMessage(UTF8Encode(Settings.Messages.QslSsb));
                          end;
                          end;
                 until (TempString[1] <> NullKey);

                 if TempString <> EscapeKey then
                    begin
                    Settings.Messages.QslSsb                           := TempString;
                    AppendConfigFile('QSL SSB MESSAGE = ' + TempString);
                    end;
                 end;
            end;

          '5':
            begin
              if ActiveMode <> Phone then
                 begin
                 TempString                                  := LineInput('Msg = ', UTF8Encode(Settings.Messages.QsoBeforeCw), True, False);
                 if TempString <> EscapeKey then
                    begin
                    Settings.Messages.QsoBeforeCw                          := TempString;
                    AppendConfigFile('QSO BEFORE MESSAGE = ' + TempString);
                    end;
                 end
              else
                 begin
                 repeat
                   TempString                                := LineInput('Msg = ',
                     UTF8Encode(Settings.Messages.QsoBeforeSsb),
                     True, True);

                   if TempString[1] = NullKey then
                     if Settings.Dvk.Enable then
                        begin
                        case TempString[2] of
                          AltW: DVPRecordMessage(UTF8Encode(Settings.Messages.QsoBeforeSsb), False);
                          AltR: DVPListenMessage(UTF8Encode(Settings.Messages.QsoBeforeSsb), True);
                        end;
                        end
                     else
                       if ActiveDVKPort <> NoPort then
                          begin
                          case TempString[2] of
                            AltW: DVKRecordMessage(UTF8Encode(Settings.Messages.QsoBeforeSsb));
                            AltR: DVKLIstenMessage(UTF8Encode(Settings.Messages.QsoBeforeSsb));
                          end;
                          end;
                 until (TempString[1] <> NullKey);

                 if TempString <> EscapeKey then
                    begin
                    Settings.Messages.QsoBeforeSsb                     := TempString;
                    AppendConfigFile('QSO BEFORE SSB MESSAGE = ' + TempString);
                    end;
                 end;
            end;

          '6':
            begin
              if ActiveMode <> Phone then
                 begin
                 TempString                                  := LineInput('Msg = ', UTF8Encode(Settings.Messages.QuickQslCw1), True, False);
                 if TempString <> EscapeKey then
                    begin
                    Settings.Messages.QuickQslCw1                          := TempString;
                    AppendConfigFile('QUICK QSL MESSAGE= ' + TempString);
                    end;
                 end
              else
                 begin
                 repeat
                   TempString                                := LineInput('Msg = ',
                     UTF8Encode(Settings.Messages.QuickQslSsb),
                     True, True);

                   if TempString[1] = NullKey then
                     if Settings.Dvk.Enable then
                        begin
                        case TempString[2] of
                          AltW: DVPRecordMessage(UTF8Encode(Settings.Messages.QuickQslSsb), False);
                          AltR: DVPListenMessage(UTF8Encode(Settings.Messages.QuickQslSsb), True);
                        end;
                        end
                     else
                       if ActiveDVKPort <> NoPort then
                          begin
                          case TempString[2] of
                            AltW: DVKRecordMessage(UTF8Encode(Settings.Messages.QuickQslSsb));
                            AltR: DVKLIstenMessage(UTF8Encode(Settings.Messages.QuickQslSsb));
                          end;
                          end;
                 until (TempString[1] <> NullKey);

                 if TempString <> EscapeKey then
                    begin
                    Settings.Messages.QuickQslSsb                      := TempString;
                    AppendConfigFile('QUICK QSL SSB MESSAGE = ' + TempString);
                    end;
                 end;
            end;

          '7':
            begin
              if ActiveMode <> Phone then
                 begin
                 TempString                                  := LineInput('Msg = ', UTF8Encode(Settings.Messages.RepeatSpExchangeCw), True, False);
                 if TempString <> EscapeKey then
                    begin
                    Settings.Messages.RepeatSpExchangeCw             := TempString;
                    AppendConfigFile('REPEAT S&P EXCHANGE = ' + TempString);
                    end;
                 end
              else
                 begin
                 repeat
                   TempString                                := LineInput('Msg = ',
                     UTF8Encode(Settings.Messages.RepeatSpExchangeSsb),
                     True, True);

                   if TempString[1] = NullKey then
                     if Settings.Dvk.Enable then
                        begin
                        case TempString[2] of
                          AltW: DVPRecordMessage(UTF8Encode(Settings.Messages.RepeatSpExchangeSsb), False);
                          AltR: DVPListenMessage(UTF8Encode(Settings.Messages.RepeatSpExchangeSsb), True);
                        end;
                        end
                     else
                       if ActiveDVKPort <> NoPort then
                          begin
                          case TempString[2] of
                            AltW: DVKRecordMessage(UTF8Encode(Settings.Messages.RepeatSpExchangeSsb));
                            AltR: DVKLIstenMessage(UTF8Encode(Settings.Messages.RepeatSpExchangeSsb));
                          end;
                          end;
                 until (TempString[1] <> NullKey);

                 if TempString <> EscapeKey then
                    begin
                    Settings.Messages.RepeatSpExchangeSsb        := TempString;
                    AppendConfigFile('REPEAT S&P SSB EXCHANGE = ' + TempString);
                    end;
                 end;
            end;

          '8':
            begin
              if ActiveMode <> Phone then
                 begin
                 TempString                                  := LineInput('Msg = ', UTF8Encode(Settings.Messages.SpExchangeCw), True, False);
                 if TempString <> EscapeKey then
                    begin
                    Settings.Messages.SpExchangeCw                   := TempString;
                    AppendConfigFile('S&P EXCHANGE = ' + TempString);
                    end;
                 end
              else
                 begin
                 repeat
                   TempString                                := LineInput('Msg = ',
                     UTF8Encode(Settings.Messages.SpExchangeSsb),
                     True, True);

                   if TempString[1] = NullKey then
                     if Settings.Dvk.Enable then
                        begin
                        case TempString[2] of
                          AltW: DVPRecordMessage(UTF8Encode(Settings.Messages.SpExchangeSsb), False);
                          AltR: DVPListenMessage(UTF8Encode(Settings.Messages.SpExchangeSsb), True);
                        end;
                        end
                     else
                       if ActiveDVKPort <> NoPort then
                          begin
                          case TempString[2] of
                            AltW: DVKRecordMessage(UTF8Encode(Settings.Messages.SpExchangeSsb));
                            AltR: DVKLIstenMessage(UTF8Encode(Settings.Messages.SpExchangeSsb));
                          end;
                          end;
                 until (TempString[1] <> NullKey);

                 if TempString <> EscapeKey then
                    begin
                    Settings.Messages.SpExchangeSsb              := TempString;
                    AppendConfigFile('S&P SSB EXCHANGE = ' + TempString);
                    end;
                 end;
            end;

          'A':
            if ActiveMode <> Phone then
               begin
               TempString                                    := LineInput('Enter character for short zeros : ', '', True, False);
               if (TempString <> EscapeKey) and (TempString <> '') then
                  begin
                  Settings.Cw.Short0                                      := TempString[1];
                  AppendConfigFile('SHORT 0 = ' + Settings.Cw.Short0);
                  end;
               end;

          'B':
            if ActiveMode <> Phone then
               begin
               TempString                                    := LineInput('Enter character for short ones : ', '', True, False);
               if (TempString <> EscapeKey) and (TempString <> '') then
                  begin
                  Settings.Cw.Short1                                      := TempString[1];
                  AppendConfigFile('SHORT 1 = ' + Settings.Cw.Short1);
                  end;
               end;

          'C':
            if ActiveMode <> Phone then
               begin
               TempString                                    := LineInput('Enter character for short twos : ', '', True, False);
               if (TempString <> EscapeKey) and (TempString <> '') then
                  begin
                  Settings.Cw.Short2                                      := TempString[1];
                  AppendConfigFile('SHORT 2 = ' + Settings.Cw.Short2);
                  end;
               end;

          'D':
            if ActiveMode <> Phone then
               begin
               TempString                                    := LineInput('Enter character for short nines : ', '', True, False);
               if (TempString <> EscapeKey) and (TempString <> '') then
                  begin
                  Settings.Cw.Short9                                      := TempString[1];
                  AppendConfigFile('SHORT 9 = ' + Settings.Cw.Short9);
                  end;
               end;

        end; { of case }

        //        RemoveAndRestorePreviousWindow;
      until False;
  end;
end;

(* THE GUARD EVERY ACCESSOR SHARES -- defined below, beside its long note. *)
function FunctionKeyMemorySlot(const aWho: string; var aMode: ModeType;
                               aKey: AnsiChar): boolean; forward;

(* THE READ IS GUARDED AS THE WRITE IS (2026-12-07). An access violation was
  seen once in this getter: fpc_ansistr_to_shortstr reading a bad AnsiString
  pointer out of a memory slot. Not reproduced. Until then the CQ getter
  checked the mode only and the EX getter checked nothing, so a key outside
  F1..AltF12 read a pointer out of whichever global sits beside the array --
  CQMemory, EXMemory and the two caption arrays are adjacent -- and the copy
  to the ShortString result dereferenced it. FunctionKeyMemorySlot refuses
  that key, or a mode with no row, with an Error naming both, and the getter
  returns ''. Digital reads the CW row and FM the Phone row, as before. *)
function GetCQMemoryString(Mode: ModeType; Key: AnsiChar): AnsiString;
begin
  Result := '';
  if not FunctionKeyMemorySlot('GetCQMemoryString', Mode, Key) then
     begin
     Exit;
     end;
  Result := CQMemory[Mode, Key];
end;

function GetEXMemoryString(Mode: ModeType; Key: AnsiChar): AnsiString;
begin
  Result := '';
  if not FunctionKeyMemorySlot('GetEXMemoryString', Mode, Key) then
     begin
     Exit;
     end;
  Result := EXMemory[Mode, Key];
end;

function GetCQCaptionMemoryString(Mode: ModeType; Key: AnsiChar): AnsiString;
begin
  Result := '';
  if not FunctionKeyMemorySlot('GetCQCaptionMemoryString', Mode, Key) then
     begin
     Exit;
     end;
  Result := CQCaptionMemory[Mode, Key];
end;

function GetEXCaptionMemoryString(Mode: ModeType; Key: AnsiChar): AnsiString;
begin
  Result := '';
  if not FunctionKeyMemorySlot('GetEXCaptionMemoryString', Mode, Key) then
     begin
     Exit;
     end;
  Result := EXCaptionMemory[Mode, Key];
end;

(* THE CAPTION SETTERS USE THE SAME GUARD. Each held its own copy of the key
  and mode checks until 2026-12-07; the copies said the same thing, and the
  reasoning is with FunctionKeyMemorySlot. *)
procedure SetCQCaptionMemoryString(Mode: ModeType; Key: AnsiChar; const MemoryString: AnsiString);
begin
  if not FunctionKeyMemorySlot('SetCQCaptionMemoryString', Mode, Key) then
     begin
     Exit;
     end;
  CQCaptionMemory[Mode, Key] := MemoryString;
end;

procedure SetEXCaptionMemoryString(Mode: ModeType; Key: AnsiChar; const MemoryString: AnsiString);
begin
  if not FunctionKeyMemorySlot('SetEXCaptionMemoryString', Mode, Key) then
     begin
     Exit;
     end;
  EXCaptionMemory[Mode, Key] := MemoryString;
end;

(* WHERE A FUNCTION-KEY MEMORY LIVES, OR False -- the two guards
  SetCQMemoryString and SetEXMemoryString each held a copy of, LIFTED
  2026-10-17 when the operator-statement latch (Q9) became their third
  user. aWho names the caller in the log, so each line reads as it did.

  REFUSE A KEY THIS ARRAY CANNOT HOLD -- and this one matters more than the
  caption pair, because of what sits next to it. CQMemory, EXMemory,
  CQCaptionMemory and EXCaptionMemory are four adjacent globals of the same
  type (LogCW.pas:86-90). Range checking is off, so an index past AltF12
  does not raise -- it writes a freshly New()ed pointer into the NEXT array
  along. That is a non-nil, valid-looking pointer in a slot nothing ever
  allocated, and whoever reads it later takes the access violation, in
  another unit, with nothing to connect the two.

  ORDINALS, NOT A SET. `Key in [F1..AltF12]` rejected key #139 at run time
  even though F1 = CHR(112) and AltF12 = CHR(147) -- it is inside the range
  by inspection, and a standalone probe with the same mode switches agrees.
  Char is WideChar here -- tr4w.inc turns on the UnicodeStrings mode switch
  -- and a set of WideChar is not something to rely on; the first version of
  this guard silently discarded every Alt-F memory during config load.
  Comparing ordinals says exactly what is meant and cannot be affected by
  the set representation. The bounds are logged with any rejection so a
  future surprise names its own numbers instead of needing a probe.

  THE FIRST INDEX NEEDS THE SAME CARE AS THE SECOND, and it was the half
  that was missing. ModeType is (CW, Digital, Phone, Both, NoMode, FM) --
  six values -- while FunctionKeyMemoryArray is array[CW..Phone, ...], which
  is the first THREE. Mapping Digital to CW covered one of the three strays
  and left Both, NoMode and FM writing a whole ROW or more past the array:
  36 pointers, 144 bytes, landing squarely in the next one along. Range
  checking is off, so it does not raise -- it plants a New()ed pointer in a
  slot nothing allocated, and the fault surfaces later in whoever reads it.
  ShowFMessages folds FM into Phone for exactly this reason
  (uFunctionKeys.pas:263); the setters never got the same treatment.
  ActiveMode reaches here directly (LogCW.pas:1386, :1490), so this is not a
  theoretical argument about what a caller might pass. *)
function FunctionKeyMemorySlot(const aWho: string; var aMode: ModeType;
                               aKey: AnsiChar): boolean;
begin
  Result := False;
  if (Ord(aKey) < Ord(F1)) or (Ord(aKey) > Ord(AltF12)) then
     begin
     logger.Error('[%s] key #%d (mode %d) is outside F1..AltF12 (%d..%d) -- ignored; '
                  + 'it would have read or written a neighbouring global',
                  [aWho, Ord(aKey), Ord(aMode), Ord(F1), Ord(AltF12)]);
     Exit;
     end;

  (* DIGITAL IS A ROW OF ITS OWN SINCE ISSUE #460 (NY4I, 2026-12-12: program
    messages follow ActiveMode). It folded into CW until then, so a digital
    send keyed the CW bank's text. The Digital row is seeded from the CW row
    when a log first opens under this rule -- uLogStore.RestoreDigitalMessageBank.
    FM still folds into Phone. *)
  if aMode = FM then
     begin
     aMode := Phone;
     end;
  if (aMode < CW) or (aMode > Phone) then
     begin
     logger.Error('[%s] mode %d has no memory row (CW..Phone only) -- ignored',
                  [aWho, Ord(aMode)]);
     Exit;
     end;

  Result := True;
end;

(* AN OLD <03>COMMAND<04> BOOKEND BECOMES {COMMAND} THE FIRST TIME A MEMORY
  IS LOADED (NY4I, 2026-11-20). Every memory text arrives through
  SetCQMemoryString / SetEXMemoryString -- the contest .cfg import, the log's
  restore of an edited memory, a contest default, the Alt-P editor -- so this
  is the one place. Nothing is written here: the memory holds the brace form,
  and the log's next save of it (the commit on an Alt-P OK, the capture at
  close) keeps that. The file the text came from is never rewritten.

  Called AFTER SniffOutControlCharacters, so a .cfg's textual '<03>' is the
  byte by then. Byte for byte ({ for Ctrl-C, } for Ctrl-D, $ for a leading
  Ctrl-A), so the length does not change. A pair whose body names no
  command (a typo) or holds a brace or another control character stays as
  it was and still runs as before; the log says so.

  A LEADING <01> OR <02> BECOMES {INACTIVE} OR {INACTIVE_SWAP} (issue 545), and
  that IS longer: where the message would pass the 160 bytes a message is
  sent as, the byte stays, works as before, and the log says so. *)
procedure UpgradeMemoryOldCodes(const aBank: string; Mode: ModeType; Key: AnsiChar;
                                var MemoryString: AnsiString);
var
  converted, leftAlone: integer;
  radioCode: TRadioCodeUpgrade;
begin
  MemoryString := UpgradeOldMessageCodes(MemoryString, converted, leftAlone, radioCode);
  if radioCode = rcuConverted then
     begin
     logger.Info('[Messages] %s memory %d/%d: the leading <01> or <02> is now {INACTIVE} or {INACTIVE_SWAP}',
                 [aBank, Ord(Mode), Ord(Key)]);
     end;
  if radioCode = rcuNoRoom then
     begin
     logger.Warn('[Messages] %s memory %d/%d: the leading <01> or <02> is kept as it was -- ' +
                 'with {INACTIVE} or {INACTIVE_SWAP} the message would pass the %d bytes that are sent',
                 [aBank, Ord(Mode), Ord(Key), MESSAGE_SENT_MAX_BYTES]);
     end;
  if converted > 0 then
     begin
     logger.Info('[Messages] %s memory %d/%d: %d <03>..<04> command(s) now written in braces',
                 [aBank, Ord(Mode), Ord(Key), converted]);
     end;
  if leftAlone > 0 then
     begin
     logger.Warn('[Messages] %s memory %d/%d: %d <03>..<04> command(s) have no brace ' +
                 'form and are kept as they were (a name TR4W does not know, or a ' +
                 'brace or control character in the body)',
                 [aBank, Ord(Mode), Ord(Key), leftAlone]);
     end;
end;

procedure SetCQMemoryString(Mode: ModeType; Key: AnsiChar; const MemoryString: AnsiString);
var
  text: AnsiString;
begin
  if not FunctionKeyMemorySlot('SetCQMemoryString', Mode, Key) then
     begin
     Exit;
     end;

  (* KK1L: 6.72 NOTE This is where I should interpret the string just as if
    it were being read from LOGCFG.DAT *)
  text := MemoryString;
  SniffOutControlCharacters(text); (* KK1L: 6.72 *)
  UpgradeMemoryOldCodes('CQ', Mode, Key, text);
  CQMemory[Mode, Key] := text;
end;

(* THE MEMORIES THE OPERATOR HAS STATED THIS CONTEST -- Q9 (NY4I,
  2026-10-15: "Accept" -- "an edited memory is an operator statement").

  A CONTEST'S SET-UP WRITES DEFAULT MEMORIES (FCONTEST: its contest's
  TSessionDefaults memories and the engine's default exchange messages),
  and until Q9 it overwrote an operator's edit every time the contest was
  selected again. A memory the operator STATED -- the Alt-P edit dialog
  (TryApplyMessageCommand) or a line-input edit -- is latched here, and
  set-up writes its default only where nothing is latched. A key is latched
  as a whole: its text and its button caption are one statement, as the
  dialog writes them together.

  BOTH BANKS SINCE Q113 (2026-10-23). Q9 latched the CQ bank only. The
  latch is now also what the log records as an edit at close and restores at
  open (uLogStore.CaptureMessageMemories / RestoreEditedMessageMemories), so
  an exchange memory had to be latched as well: an edited EX F4 that a
  re-selection then overwrote would otherwise be recorded as "edited" with
  the DEFAULT'S text, and pinned by the next open. D7 kept both banks' edits
  (its .cfg [Messages] section).

  THE LATCH BELONGS TO ONE CONTEST: the one set up last. FCONTEST's set-up
  hands each contest it sets up to ForgetMemoryStatementsOfOtherContests
  before writing a default, so another contest's edit is never carried into
  this one -- that contest writes its own defaults, as before -- and
  re-selecting the SAME contest keeps them. A statement is made under the
  contest set up last; one made before any is set up is forgotten by the
  first, which is why the log's restore runs AFTER the contest is set up.
  Main thread only, as every memory write is. *)
var
  CQMemoryStated: array[CW..Phone, F1..AltF12] of boolean;
  EXMemoryStated: array[CW..Phone, F1..AltF12] of boolean;
  MemoryStatementsContest: TContestHandle;

procedure NoteCQMemoryStatedByOperator(Mode: ModeType; Key: AnsiChar);
begin
  if not FunctionKeyMemorySlot('NoteCQMemoryStatedByOperator', Mode, Key) then
     begin
     Exit;
     end;
  CQMemoryStated[Mode, Key] := True;
end;

function CQMemoryIsOperatorStated(Mode: ModeType; Key: AnsiChar): boolean;
begin
  Result := False;
  if not FunctionKeyMemorySlot('CQMemoryIsOperatorStated', Mode, Key) then
     begin
     Exit;
     end;
  Result := CQMemoryStated[Mode, Key];
end;

procedure NoteEXMemoryStatedByOperator(Mode: ModeType; Key: AnsiChar);
begin
  if not FunctionKeyMemorySlot('NoteEXMemoryStatedByOperator', Mode, Key) then
     begin
     Exit;
     end;
  EXMemoryStated[Mode, Key] := True;
end;

function EXMemoryIsOperatorStated(Mode: ModeType; Key: AnsiChar): boolean;
begin
  Result := False;
  if not FunctionKeyMemorySlot('EXMemoryIsOperatorStated', Mode, Key) then
     begin
     Exit;
     end;
  Result := EXMemoryStated[Mode, Key];
end;

procedure ForgetMemoryStatementsOfOtherContests(aContest: TContestHandle);
var
  m: ModeType;
  k: AnsiChar;
begin
  if MemoryStatementsContest = aContest then
     begin
     Exit;
     end;
  for m := CW to Phone do
     begin
     for k := F1 to AltF12 do
        begin
        CQMemoryStated[m, k] := False;
        EXMemoryStated[m, k] := False;
        end;
     end;
  MemoryStatementsContest := aContest;
end;

procedure ClearMemoryRow(Mode: ModeType);
var
  k: AnsiChar;
begin
  for k := F1 to AltF12 do
     begin
     if MemoryKeyId(k) = '' then
        begin
        Continue;
        end;
     if not FunctionKeyMemorySlot('ClearMemoryRow', Mode, k) then
        begin
        Exit;
        end;
     CQMemory[Mode, k] := '';
     EXMemory[Mode, k] := '';
     CQCaptionMemory[Mode, k] := '';
     EXCaptionMemory[Mode, k] := '';
     CQMemoryStated[Mode, k] := False;
     EXMemoryStated[Mode, k] := False;
     end;
end;

procedure SeedDigitalMemoriesFromCW;
var
  k: AnsiChar;
begin
  for k := F1 to AltF12 do
     begin
     if MemoryKeyId(k) = '' then
        begin
        Continue;
        end;
     (* The CW text is already in its upgraded form; a plain copy, through
       no setter, so it is byte for byte what CW holds. *)
     CQMemory[Digital, k] := CQMemory[CW, k];
     EXMemory[Digital, k] := EXMemory[CW, k];
     CQCaptionMemory[Digital, k] := CQCaptionMemory[CW, k];
     EXCaptionMemory[Digital, k] := EXCaptionMemory[CW, k];
     CQMemoryStated[Digital, k] := False;
     EXMemoryStated[Digital, k] := False;
     end;
end;

procedure SetContestDefaultCQMemoryString(Mode: ModeType; Key: AnsiChar;
                                          const MemoryString: AnsiString);
begin
  if CQMemoryIsOperatorStated(Mode, Key) then
     begin
     Exit;
     end;
  SetCQMemoryString(Mode, Key, MemoryString);
end;

procedure SetContestDefaultEXMemoryString(Mode: ModeType; Key: AnsiChar;
                                          const MemoryString: AnsiString);
begin
  if EXMemoryIsOperatorStated(Mode, Key) then
     begin
     Exit;
     end;
  SetEXMemoryString(Mode, Key, MemoryString);
end;

procedure SetContestDefaultEXCaptionMemoryString(Mode: ModeType; Key: AnsiChar;
                                                 const MemoryString: AnsiString);
begin
  if EXMemoryIsOperatorStated(Mode, Key) then
     begin
     Exit;
     end;
  SetEXCaptionMemoryString(Mode, Key, MemoryString);
end;

procedure SetEXMemoryString(Mode: ModeType; Key: AnsiChar; const MemoryString: AnsiString);
var
  text: AnsiString;
begin
  if not FunctionKeyMemorySlot('SetEXMemoryString', Mode, Key) then
     begin
     Exit;
     end;

  (* KK1L: 6.72 NOTE This is where I should interpret the string just as if
    it were being read from LOGCFG.DAT *)
  text := MemoryString;
  SniffOutControlCharacters(text); (* KK1L: 6.72 *)
  UpgradeMemoryOldCodes('EX', Mode, Key, text);
  EXMemory[Mode, Key] := text;
end;

procedure InitializeKeyer;
begin
//  ActiveKeyerPort                                         := Radio1.tKeyerPort;
  CPUKeyer.InitializeKeyer;
  // Runs after the config is loaded (LogCfg calls this), so the warning can
  // see the final keyer settings: one Warn per conflicting combination, rather
  // than the operator discovering the precedence by experiment.
  WarnIfKeyerConfigsConflict;
  (* The keyer ports were (re)opened: the CW method cell asks again. *)
  NoteKeyingMayHaveChanged;
end;

procedure UnInitializeKeyer;

begin
  //  if CPUKeyer.KeyerInitialized then
  CPUKeyer.UnInitializeKeyer;
  NoteKeyingMayHaveChanged;
end;

procedure SetUpToSendOnActiveRadio;

//var
  //TimeOut                               : Byte;

begin

  
  if ActiveRadio = RadioOne then
     begin
     if not SendingOnRadioOne then
        begin
        FlushCWBufferAndClearPTT('LogCW: SetUpToSendOn*Radio - clear CW on the radio being left');
        KeyersSwapped := False;      (* before the speed, which goes to the keyed radio *)
  //      ActiveKeyerPort                                     := Radio1.tKeyerPort;
  //      tActiveKeyerHandle                                  := Radio1.tKeyerPortHandle;
            {CodeSpeed                                        := RadioOneSpeed;}
        if not Radio1.CWSpeedSync then     // ny4i: radio is master → don't push speed back
           begin
           CodeSpeed := Radio1.SpeedMemory; {KK1L: 6.73}
           SetSpeed(CodeSpeed);
           end
        else
           begin
           SetSpeedOfKeyers(Radio1.SpeedMemory);   (* the keyers still need it *)
           end;
            {KK1L: 6.71 Need to set mode to that of ModeMemory [RadioOne] for split mode SO2R}
            {KK1L: 6.72 Moved this to SendCrypticMessage to only handle CTRL-A requests      }
            {           SwapRadios is run prior to coming here for SO2R and that hoses things}
            {ActiveMode                                       := ModeMemory [RadioOne]; {KK1L: 6.71 for split mode SO2R}
        SendingOnRadioOne                                     := True;
        SendingOnRadioTwo                                     := False;
        end;
     end

  else { Radio Two }

    if not SendingOnRadioTwo then
       begin
       FlushCWBufferAndClearPTT('LogCW: SetUpToSendOn*Radio - clear CW on the radio being left');
       KeyersSwapped := False;

       if not Radio2.CWSpeedSync then     // ny4i: radio is master → don't push speed back
          begin
          CodeSpeed := Radio2.SpeedMemory; {KK1L: 6.73}
          SetSpeed(CodeSpeed);
          end
       else
          begin
          SetSpeedOfKeyers(Radio2.SpeedMemory);
          end;
         {KK1L: 6.71 Need to set mode to that of ModeMemory [RadioTwo] for split mode SO2R}
         {KK1L: 6.72 Moved this to SendCrypticMessage to only handle CTRL-A requests      }
         {           SwapRadios is run prior to coming here for SO2R and that hoses things}
         
       SendingOnRadioOne                                     := False;
       SendingOnRadioTwo                                     := True;
       end;
    // If this line really wants a to send F1 upon if CWByCat, it would beed to call IsActiveCWByCAT
    // but as this code is called in other places, I do not believe this is the right thing to do.
    // ny4i
//if cwbycat then ActiveRadioPtr.SendCW(F1);  // ny4i - This does not do anything. This is not the right variable to check.
  wkSetKeyerOutput(ActiveRadioPtr);

  KeyersSwapped                                             := False;
end;

procedure SetUpToSendOnInactiveRadio;

{ This used to swap ActiveRadio as well, but I decided not to do that
  anymore.  }

{var
  TimeOut                               : Byte;
}
begin

  if KeyersSwapped then Exit; { Already swapped to inactive rig }
  DebugMsg('>>>>>ENTER SetUpToSendOnInactiveRadio');

  if ActiveRadio = RadioOne then
     begin
     if not SendingOnRadioTwo then
        begin
        FlushCWBufferAndClearPTT('LogCW: SetUpToSendOnInactiveRadio - clear CW on the active radio');
        KeyersSwapped := True;
  //      ActiveKeyerPort                                     := Radio2.tKeyerPort;
  //      tActiveKeyerHandle                                  := Radio2.tKeyerPortHandle;
            {CodeSpeed                                        := RadioTwoSpeed;}
        CodeSpeed                                             := Radio2.SpeedMemory; {KK1L: 6.73}
        SetSpeed(CodeSpeed);
            {KK1L: 6.71 Need to set mode to that of ModeMemory [RadioTwo] for split mode SO2R}
            {ActiveMode                                       := ModeMemory [RadioTwo]; {KK1L: 6.71 for split mode SO2R}
        SendingOnRadioOne                                     := False;
        SendingOnRadioTwo                                     := True;
        end;
     end

  else { Active radio = radio two }

    if not SendingOnRadioOne then
       begin
       FlushCWBufferAndClearPTT('LogCW: SetUpToSendOnInactiveRadio - clear CW on the active radio');
       KeyersSwapped := True;

         {CodeSpeed                                          := RadioOneSpeed;}
       CodeSpeed                                             := Radio1.SpeedMemory; {KK1L: 6.73}
       SetSpeed(CodeSpeed);
         {KK1L: 6.71 Need to set mode to that of ModeMemory [RadioOne] for split mode SO2R}
       SendingOnRadioOne                                     := True;
       SendingOnRadioTwo                                     := False;
       end;

  wkSetKeyerOutput(InActiveRadioPtr);

  KeyersSwapped                                             := True;
  DebugMsg('<<<<< EXIT SetUpToSendOnInactiveRadio');
end;

procedure ReturnKeyersToActiveRadio;
begin
  if KeyersSwapped then
     begin
     SetUpToSendOnActiveRadio;
     end;
end;

// Single owner of the CW on/off state (the SESSION gate CWEnabled -- issue 487
// deleted its second copy, Config.CWEnable), flushes the keyer buffer and drops
// PTT when disabling,
// and refreshes the speed display. All callers that turn CW on or off should
// route through here so the on-screen state can never disagree with reality.
// ny4i 2026JUN10 (Issue 380)
procedure SetCWState(Enable, DisplayPrompt: boolean);
begin
   if Enable then
      begin
      CWEnabled := True;
      QuickDisplay('');
      end
   else
      begin
      if DisplayPrompt then
         begin
         QuickDisplay(TC_CWDISABLEDWITHALTK);
         end;
      (* TAGGED (issue 324): untagged, every Alt-K and CW DISABLE logged
        "called from an UNTAGGED site". The call window's CWOFF copy of this
        routine had the tag; the fix never reached the routine itself. *)
      FlushCWBufferAndClearPTT('LogCW.SetCWState: CW turned Off');
      CWEnabled := False;
      end;
   DisplayCodeSpeed {(CodeSpeed, CWEnabled, DVPOn, ActiveMode)};
   SetSpeed(CodeSpeed);
end;

function CWToneNow: integer;
begin
   if CWMonitorMuted then
      begin
      Result := 0;
      end
   else
      begin
      Result := Settings.Cw.Tone;
      end;
end;

procedure ApplySavedCWEnable;
begin
   (* THROUGH THE ONE OWNER, so turning CW off by a saved setting flushes the
     buffer and drops PTT exactly as Alt-K does. No prompt: not a key. *)
   SetCWState(Settings.Cw.Enable, False);
end;

procedure ApplySavedCodeSpeed;
begin
   (* SetSpeed is the one routine that applies a speed (the keyers, the radio
     under CW SPEED SYNC, the paddle). It ignores 0, as it always has. *)
   SetSpeed(Settings.Cw.CodeSpeed);
   DisplayCodeSpeed;
end;

(* ALT-K, TOGGLECW AND CWENABLETOGGLE. In CW mode this toggles CW; in EVERY
  other mode (Phone, Digital, FM) it toggles the VOICE KEYER, as D7 did. NY4I
  kept that overload (issue 23, option A) and the Alt-K menu caption follows
  the mode: uMenu.ToggleKeyerMenuCaption tests aMode = CW, the same test as
  below. Change one and change the other. *)
procedure ToggleCW(DisplayPrompt: boolean);
begin
   if ActiveMode = CW then
      begin
      SetCWState(not CWEnabled, DisplayPrompt);
      end
   else
      begin
      if Settings.Dvk.Enable then
         begin
         Escape_proc;
         if DisplayPrompt then
            begin
            QuickDisplay(TC_VOICEKEYERDISABLEDWITHALTK);
            end;
         end
      else
         begin
         SetTextInQuickCommandWindow('');
         end;
      (* THROUGH THE PROPERTY, so the code-speed panel follows. InvertBoolean
        takes a var parameter and a property cannot be passed to one -- which
        is the whole reason this toggle used to leave the panel stale. *)
      Settings.Dvk.Enable := not Settings.Dvk.Enable;
      DisplayCodeSpeed {(CodeSpeed, CWEnabled, DVPOn, ActiveMode)};
      SetSpeed(CodeSpeed);
      end;
end;

procedure CWInit;
begin

//  SetEXCaptionMemoryString(CW, F1, 'DE+Cl');
//  SetEXCaptionMemoryString(CW, F2, 'Ex');
//  SetEXCaptionMemoryString(CW, F3, 'RST');

//  SetEXCaptionMemoryString(Digital, F1, 'DE+Cl');
//  SetEXCaptionMemoryString(Digital, F2, 'S&P EXCHANGE');
    slElements                                              := TStringList.Create;
    LoadElements(slElements);
end;


function MemoryKeyId(aKey: AnsiChar): AnsiString;
begin
   (* NO CONVERSION, AND THAT IS THE WHOLE POINT. The memory keys are
     AnsiChar codes 112..147, and so is KeyId's parameter now. It took a
     Char (a WideChar here), and Char(anAnsiChar) is a CODE-PAGE CONVERSION,
     not a cast: #139 (AltF4) arrived as U+2039, which is no function key,
     so KeyId answered '' for nearly every Ctrl and every Alt key -- the
     codes from #128 up. The log's capture skipped every one of them (found
     by Q113's test, 2026-10-23). *)
   Result := AnsiString(KeyId(aKey));
end;

function MessageMemoryCommand(aCQBank: boolean; aMode: ModeType;
                              aKey: AnsiChar): ShortString;
var
   keyName: AnsiString;
   bank: AnsiString;
   modeName: AnsiString;
begin
   Result := '';
   keyName := MemoryKeyId(aKey);
   if keyName = '' then
      begin
      Exit;
      end;
   if not FunctionKeyMemorySlot('MessageMemoryCommand', aMode, aKey) then
      begin
      Exit;
      end;

   if aCQBank then
      begin
      bank := 'CQ';
      end
   else
      begin
      bank := 'EX';
      end;
   (* THE .cfg SPELLINGS ParseMessageMemoryCommand READS: CW, DIG for the
     Digital row (its letter 'D', issue #460), and SSB for the Phone row
     (the slot has already folded FM). *)
   if aMode = CW then
      begin
      modeName := 'CW';
      end
   else if aMode = Digital then
      begin
      modeName := 'DIG';
      end
   else
      begin
      modeName := 'SSB';
      end;
   Result := ShortString(bank + ' ' + modeName + ' MEMORY ' + keyName);
end;

function ParseMessageMemoryCommand(const aCommand: ShortString;
                                   out aCQBank: boolean;
                                   out aMode: ModeType;
                                   out aKey: AnsiChar;
                                   out aIsCaption: boolean): boolean;
var
   ID: ShortString;
   TempValue: integer;
   TempMode: ModeType;
   Offset: integer;
   FuncKey: integer;
   key: AnsiChar;
begin
   ID  := aCommand;
   {
   CQ DIG MEMORY F1=CQ CQ CQ \ \ TEST
   CQ DIG MEMORY ALTF1=CQ CQ CQ \ \ TEST
   CQ CW MEMORY CONTROLF1=CQ CQ CQ \ \ TEST
   CQ MEMORY F1 =\\ TEST
   CQ DIG MEMORY F1 CAPTION=
   CQ CW MEMORY CONTROLF5=<03>SRS=PB1;<04>
   CQ CW MEMORY CONTROLF5 CAPTION=PLAYCH1MSG
   }

   Result := False;
   aCQBank := False;
   aMode := NoMode;
   aKey := F1;
   aIsCaption := False;

   (* A NAME THAT IS NOT A MEMORY IS REFUSED BEFORE ANY CHARACTER IS READ BY
     POSITION (2026-10-23). The parse below indexes ID[4] and ID[Offset + 7]
     without asking the length, which was safe only while every caller
     handed it a memory or a message template. The log now hands it every
     statement it records -- 'CATEGORY-POWER', 'MY CALL' -- and a short name
     would have been read past its end into stale bytes. A memory name starts
     with its bank. *)
   if (Length(ID) < 8) or
      ((Copy(ID, 1, 3) <> 'CQ ') and (Copy(ID, 1, 3) <> 'EX ')) then
      begin
      Exit;
      end;

   TempMode := NoMode;

   Offset := 8; //Pos of  "MEMORY"

   case ID[4] of
      'S': TempMode := Phone;
      'D': TempMode := Digital;
      'C':
         begin
            TempMode := CW;
            Offset := 7;
         end;

      'M':
         begin
            TempMode := CW;
            Offset := 4;
         end;
   end;

   if TempMode = NoMode then
      begin
      Exit;
      end;

   if Length(ID) < Offset + 7 then
      begin
      Exit;
      end;

   TempValue := 0;
   case ID[Offset + 7] of
      'F':
         begin
            TempValue := 111;
            inc(Offset, 8);
         end;
      'A':
         begin
            TempValue := 135;
            inc(Offset, 8 + 3);
         end;
      'C':
         begin
            TempValue := 123;
            inc(Offset, 8 + 7);
         end;
   end;

   (* THE CASE ABOVE HAS NO else, AND THAT WAS A CRASH.

     TempValue is the base of the function-key code: 111 for plain F-keys,
     123 for Ctrl, 135 for Alt. If the character is none of F/A/C it stays
     ZERO and Offset is never advanced -- so the key became CHR(0 + FuncKey),
     i.e. 1..12, written into an array declared [F1..AltF12] = 112..147.
     That is an out-of-bounds New() roughly 111 elements BEFORE the array,
     silently, because range checking is off in this build. It leaves a
     valid-looking heap pointer in whatever global sits there.

     ShowFMessages then finds that slot non-nil, dereferences it and takes
     an access violation -- which is the Ctrl-P crash of 2026-08-15
     (uFunctionKeys.pas:279, reached from tr4w.lpr:1415 where Ctrl calls
     ShowFMessages(12)). The corruption and the symptom are in different
     units, which is why it took a symbolicated backtrace to find.

     An unrecognised prefix means this is not a function-key memory command
     at all, so refuse it rather than inventing a key for it. *)
   if (TempValue = 0) or (Length(ID) < Offset) then
      begin
      Exit;
      end;
   FuncKey := Ord(ID[Offset]) - Ord('0');
   if length(ID) > Offset then
      begin
      if ID[Offset + 1] in ['0'..'2'] then
         begin
         FuncKey := Ord(ID[Offset + 1]) - Ord('0') + 10;
         end;
      end;

   if (FuncKey < 1) or (FuncKey > 12) then
      begin
      Exit;
      end;

   (* BY ORDINAL -- AnsiChar(n), not CHR(n), so nothing between the number
     and the key can be a conversion. The slot folds FM into Phone, which is
     the memory row the name means; 'D' names the Digital row itself since
     issue #460 (it named the CW row until then). *)
   key := AnsiChar(TempValue + FuncKey);
   if not FunctionKeyMemorySlot('ParseMessageMemoryCommand', TempMode, key) then
      begin
      Exit;
      end;

   aCQBank := ID[1] = 'C';
   aMode := TempMode;
   aKey := key;
   aIsCaption := ID[length(ID)] = 'N';
   Result := True;
end;

function TryParseMessageMemoryName(const aName: AnsiString;
                                   out aCQBank: boolean;
                                   out aMode: ModeType;
                                   out aKey: AnsiChar;
                                   out aIsCaption: boolean): boolean;
begin
   aCQBank := False;
   aMode := NoMode;
   aKey := F1;
   aIsCaption := False;
   Result := False;
   if Length(aName) > 255 then
      begin
      Exit;
      end;
   Result := ParseMessageMemoryCommand(ShortString(aName), aCQBank, aMode, aKey, aIsCaption);
end;

function IsMessageMemoryName(const aName: string): boolean;
var
   i: integer;
   cqBank: boolean;
   mode: ModeType;
   key: AnsiChar;
   isCaption: boolean;
begin
   Result := False;
   for i := 1 to Length(aName) do
      begin
      if Ord(aName[i]) > 127 then
         begin
         Exit;
         end;
      end;
   (* ASCII, checked above: the conversion cannot change a byte. *)
   Result := TryParseMessageMemoryName(AnsiString(aName), cqBank, mode, key, isCaption);
end;

function TryApplyMessageCommand(const aCommand: ShortString; const aValue: AnsiString): boolean;
var
   cqBank: boolean;
   mode: ModeType;
   key: AnsiChar;
   isCaption: boolean;
begin
   Result := ParseMessageMemoryCommand(aCommand, cqBank, mode, key, isCaption);
   if not Result then
      begin
      Exit;
      end;

   (* EVERY BRANCH IS AN OPERATOR STATEMENT -- Q9, and since Q113 the EX
     bank and the captions too: set-up leaves the key alone, and the log
     records it as edited. NOTHING IS WRITTEN TO THE LOG HERE: the dialog
     applies the text and the caption as two calls, and records the key
     once, after both (uEditMessageForm.ApplyAcceptedMessageEdit). *)
   if isCaption then
      begin
      if cqBank then
         begin
         SetCQCaptionMemoryString(mode, key, aValue);
         NoteCQMemoryStatedByOperator(mode, key);
         end
      else
         begin
         SetEXCaptionMemoryString(mode, key, aValue);
         NoteEXMemoryStatedByOperator(mode, key);
         end;
      end
   else
      begin
      if cqBank then
         begin
         SetCQMemoryString(mode, key, aValue);
         NoteCQMemoryStatedByOperator(mode, key);
         end
      else
         begin
         SetEXMemoryString(mode, key, aValue);
         NoteEXMemoryStatedByOperator(mode, key);
         end;
      end;
end;

initialization
  CWInit;
  DebugMsg('foo');

  (* Issue #460 stage 6: one done handler for whichever digital engine is
    installed, now or later (uDigitalEngine binds it). *)
  DigitalMessageEndedJob := RunDigitalMessageEnded;
  DigitalMessageDoneBinding := TDigitalMessageDoneBinding.Create;
  SetDigitalMessageDoneHandler(DigitalMessageDoneBinding.Done);

finalization
  SetDigitalMessageDoneHandler(nil);
  DigitalMessageDoneBinding.Free;
  DigitalMessageDoneBinding := nil;
  (* CWInit made it. The program has freed it by now (logsubs2); a program that
    never shuts down that way, as the unit tests, has not. *)
  FreeAndNil(slElements);

end.

