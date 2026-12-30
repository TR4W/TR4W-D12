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
unit uProcessCommand;
{$I tr4w.inc}

{$IMPORTEDDATA OFF}

interface

uses
  uConfigValues,
  uMMTTY,
  uMmttyProtocol,     // RXM_PTT and its values
utils_text,
  VC,
  TF, uWarningBox,
  uWinKey,
  uCFG,
  uTelnet,
  LogCfg,
  uNet,
  LOGSUBS1,
  LOGSUBS2,
  (* Windows is gone (2026-09-08). The only thing that looked like a call
    was scWINEXEC, which is TR4W's own command NAME -- it runs through
    RunWindowsUtility, a wrapper, not through WinExec. *)
  Tree,
  LogWind,
  LogRadio,
  uRadioPolling,
  MainUnit, uAppLogger,
  LogEdit,
  LogCW,
  uCWKeyerBase,   // KeyerWinKey -- tune is pinned to the WinKeyer (B4)
  LogK1EA,
  CfgCmd,
  LogStuff,
  Classes,        (* TStrings *)
  SysUtils,
  uTR4WStrings;

type
  (* WHAT A COMMAND-TABLE ROW RUNS (pointer audit P1, 2026-10-16). caAddress
    was an untyped Pointer, cast to a parameterless procedure at the one
    dispatch site, so the compiler checked no row. Typed, it checks every
    one -- and the rows name their handler WITHOUT `@`, because in Delphi
    mode `@Handler` is an untyped Pointer that a procedural type accepts
    unchecked (measured with a probe against FPC 3.2.2). *)
  TCommandHandler = procedure;

  TsCommandsArrayType = packed record
    (* A NAME, NOT A POINTER. It was a PAnsiChar, which forced the ONE
      comparison against it to go through @CommandString[1] -- a pointer into
      a ShortString's characters -- and forced the hand-written NUL two lines
      above that comparison to make the ShortString look like a C string.
      A string field needs neither. *)
    caCommand: string;
    (* One line for the List of commands (issue 380): read from what the routine
      does. In English, as the rest of that list is (NY4I, 2026-12-25). *)
    caMeaning: string;
    caAddress: TCommandHandler;
  end;

  
procedure scSRS;
procedure scSRSI;
procedure scSRS1;
procedure scSRS2;

procedure scWK_SWAPTUNE;
procedure scEXCHANGERADIOS;
procedure scWK_RESET;
procedure scSENDMESSAGE;
procedure scTOGGLECW;
procedure scBANDUP;
procedure scBANDDOWN;
procedure scCWMONITORON;
procedure scCWMONITOROFF;
procedure scWINEXEC;
procedure scDISABLECW;
//procedure CheckNumber;
procedure scENABLECW;
procedure scSAPMODE;
procedure scCQMODE;
procedure scCWENABLETOGGLE;
procedure scEXECUTE;
procedure scPlayMessageActive;
procedure scPlayMessageInActive;
procedure scRADIOONELPTMASK;
procedure scCABRILLO;
procedure scFLUSHINITIALEX;
procedure scSNLOCKOUT;
procedure scSNRELEASE;
procedure scLASTSPFREQ;
procedure scLASTCQFREQ;
procedure scLOGIN;
procedure scSENDTOCLUSTER;
procedure scSPOTME;
procedure scNEXTBANDMAPINACTIVE;
procedure scDUPECHECK;
procedure scOTRSP;
procedure scBOOLSWAP;
procedure scSPAN;

procedure csMMTTY_GRABLASTCALL;
procedure csMMTTY_SWITCH_TO_RX_IMMEDIATELY;
procedure csMMTTY_SWITCH_TO_RX_AFTER_THE_TRANSMISSION_IS_COMPLETED;
procedure csMMTTY_SWITCH_TO_TX;
procedure csMMTTY_CLEAR_THE_TX_BUFFER;

const
  (* A MESSAGE'S COMMANDS, AND THE ROUTINE EACH ONE RUNS. The name is what is written in
    braces ({BANDUP}, {MM_GRABLASTCALL}); one with an argument is {OTRSP=RX1}. *)
  sCommandsArray                        : array of TsCommandsArrayType =
    [
    (caCommand: 'MM_CLEAR_THE_TX_BUFFER'; caMeaning: 'MMTTY: drop the text that waits to be sent'; caAddress: csMMTTY_CLEAR_THE_TX_BUFFER),
    (caCommand: 'MM_SWITCH_TO_TX'; caMeaning: 'MMTTY: transmit'; caAddress: csMMTTY_SWITCH_TO_TX),
    (caCommand: 'MM_SWITCH_TO_RX_IMMEDIATELY'; caMeaning: 'MMTTY: receive now'; caAddress: csMMTTY_SWITCH_TO_RX_IMMEDIATELY),
    (caCommand: 'MM_SWITCH_TO_RX_AFTER_THE_TRANSMISSION_IS_COMPLETED'; caMeaning: 'MMTTY: receive when all is sent'; caAddress: csMMTTY_SWITCH_TO_RX_AFTER_THE_TRANSMISSION_IS_COMPLETED),
    (caCommand: 'MM_GRABLASTCALL'; caMeaning: 'Put the last call that MMTTY received in the call window'; caAddress: csMMTTY_GRABLASTCALL),
    (caCommand: 'BOOLSWAP'; caMeaning: 'Switch a setting on or off: BOOLSWAP=AUTO S&P ENABLE'; caAddress: scBOOLSWAP),
    (caCommand: 'ALT-D'; caMeaning: 'Dupe check on the other radio'; caAddress: scDupeCheck),
    (caCommand: 'WK_SWAPTUNE'; caMeaning: 'WinKeyer: tuning carrier on or off'; caAddress: scWK_SWAPTUNE),
    (caCommand: 'WK_RESET'; caMeaning: 'WinKeyer: reset'; caAddress: scWK_RESET),
    (caCommand: 'NEXTBANDMAP'; caMeaning: 'Next spot of the band map, on the radio your settings choose'; caAddress: NEXTBANDMAPENTRY),
    (caCommand: 'NEXTBANDMAP_ACTIVE'; caMeaning: 'Next spot of the band map, on the active radio'; caAddress: NextBandMapEntryActive),   // issue 406
    (caCommand: 'NEXTBANDMAP_INACTIVE'; caMeaning: 'Next spot of the band map, on the other radio'; caAddress: scNEXTBANDMAPINACTIVE),
    (caCommand: 'SENDTOCLUSTER'; caMeaning: 'Send a line to the DX cluster: SENDTOCLUSTER=SH/DX'; caAddress: scSENDTOCLUSTER),
    (caCommand: 'SPOTME'; caMeaning: 'Spot my own call, when the contest allows it'; caAddress: scSPOTME),   // issue 188
    (caCommand: 'LASTCQFREQ'; caMeaning: 'Go back to my CQ frequency, in CQ mode'; caAddress: scLASTCQFREQ),
    (caCommand: 'LASTSPFREQ'; caMeaning: 'Go back to my last S&P frequency, in S&P mode'; caAddress: scLASTSPFREQ),
    (caCommand: 'LOGIN'; caMeaning: 'Ask for the operator''s call'; caAddress: scLOGIN),
    (caCommand: 'ENTER'; caMeaning: 'The same as the Enter key'; caAddress: ProcessReturn),
    (caCommand: 'ESCAPE'; caMeaning: 'The same as the Esc key'; caAddress: Escape_proc),
    (caCommand: 'COMPLETECALL'; caMeaning: 'Complete the call from COMPLETE CALLSIGN MASK'; caAddress: CompleteCallsign),
    (caCommand: 'SWAPRADIOS'; caMeaning: 'Make the other radio active'; caAddress: SwapRadios),
    (caCommand: 'TOGGLEMODES'; caMeaning: 'Go to the next mode'; caAddress: ToggleModes),
    (caCommand: 'TOGGLESTEREOPIN'; caMeaning: 'SO2R box: stereo on or off'; caAddress: ToggleStereoPin),
    (caCommand: 'OTRSP'; caMeaning: 'SO2R box: OTRSP=RX1'; caAddress: scOTRSP),   // issue 61: OTRSP RX focus
    (caCommand: 'SPAN'; caMeaning: 'Panadapter span: SPAN=50'; caAddress: scSPAN),   // issue 192: the panadapter
    (caCommand: 'TOGGLECW'; caMeaning: 'CW on or off (in another mode, the voice keyer)'; caAddress: scTOGGLECW),
    (caCommand: 'BANDUP'; caMeaning: 'Next band up'; caAddress: scBANDUP),
    (caCommand: 'BANDDOWN'; caMeaning: 'Next band down'; caAddress: scBANDDOWN),
    (caCommand: 'CWMONITORON'; caMeaning: 'TR4W''s own CW sidetone on'; caAddress: scCWMONITORON),
    (caCommand: 'CWMONITOROFF'; caMeaning: 'TR4W''s own CW sidetone off'; caAddress: scCWMONITOROFF),
    (caCommand: 'WINEXEC'; caMeaning: 'Run a Windows program: WINEXEC=NOTEPAD.EXE'; caAddress: scWINEXEC),
    (caCommand: 'DISABLECW'; caMeaning: 'CW off'; caAddress: scDISABLECW),
    (caCommand: 'ENABLECW'; caMeaning: 'CW on'; caAddress: scENABLECW),
    (caCommand: 'EXCHANGERADIOS'; caMeaning: 'The two radios trade frequency and mode'; caAddress: scEXCHANGERADIOS),
    (caCommand: 'SAPMODE'; caMeaning: 'S&P mode'; caAddress: scSAPMODE),
    (caCommand: 'CQMODE'; caMeaning: 'CQ mode'; caAddress: scCQMODE),
    (caCommand: 'CONTROLENTER'; caMeaning: 'Log the QSO and send nothing'; caAddress: tr4w_log_qso_without_cw),
    (caCommand: 'CWENABLETOGGLE'; caMeaning: 'The same as TOGGLECW'; caAddress: scCWENABLETOGGLE),
    (caCommand: 'EXECUTE'; caMeaning: 'Run the commands in a file: EXECUTE=FILE.CFG'; caAddress: scEXECUTE),
    (caCommand: 'CABRILLO'; caMeaning: 'Make the Cabrillo file'; caAddress: scCABRILLO),
    (caCommand: 'INITIALIZEQSO'; caMeaning: 'Clear the call and the exchange for the next QSO'; caAddress: InitializeQSO),
    (caCommand: 'AUTOCQ'; caMeaning: 'Start auto-CQ'; caAddress: RunAutoCQ),
    (caCommand: 'SPACEBAR'; caMeaning: 'The same as the Space bar in the call window'; caAddress: SpaceBarProc2),
    (caCommand: 'PLAYMESSAGE_ACTIVE'; caMeaning: 'Voice memory in the active radio: PLAYMESSAGE_ACTIVE=1'; caAddress: scPlayMessageActive),
    (caCommand: 'PLAYMESSAGE_INACTIVE'; caMeaning: 'Voice memory in the other radio: PLAYMESSAGE_INACTIVE=1'; caAddress: scPlayMessageInActive),
    (caCommand: 'SRS'; caMeaning: 'Send a CAT command to the active radio: SRS=PB1;'; caAddress: scSRS),
    (caCommand: 'SRSI'; caMeaning: 'Send a CAT command to the other radio: SRSI=PB1;'; caAddress: scSRSI),
    (caCommand: 'SRS1'; caMeaning: 'Send a CAT command to Radio 1: SRS1=PB1;'; caAddress: scSRS1),
    (caCommand: 'SRS2'; caMeaning: 'Send a CAT command to Radio 2: SRS2=PB1;'; caAddress: scSRS2),
    (caCommand: 'RADIOONELPTMASK'; caMeaning: 'Does nothing now: TR4W has no parallel port'; caAddress: scRADIOONELPTMASK),
    (caCommand: 'FLUSHINITIALEX'; caMeaning: 'Read the initial exchange file again'; caAddress: scFLUSHINITIALEX),
    (caCommand: 'SNLOCKOUT'; caMeaning: 'Reserve a serial number on the multi-op network'; caAddress: scSNLOCKOUT),
    (caCommand: 'CLEARDUPESHEET'; caMeaning: 'Clear the dupe sheet: every station can be worked again'; caAddress: tClearDupeSheet),
    (caCommand: 'CLEARMULTSHEET'; caMeaning: 'Clear the multipliers of the log so far'; caAddress: tClearMultSheet)
    ];

  (* WHAT THE OPERATOR IS SHOWN BESIDE THE COMMANDS, and no command: the characters and
    the words that the sender itself acts on, and a command written with its argument.
    'WHAT = its meaning': uMessagesList.GetInsertableCommand takes what stands before
    the ' = '. Until 2026-12-25 these stood among the commands, each with the name of a
    routine that it could not run (issue 561).

    The words (ROVERCALL, EXCHANGE, MY_STATE and the others, INACTIVE) are
    listed bare, as a command is: the picker adds the braces. The braces
    themselves are rows too (issue 380). NONE OF THIS IS
    TRANSLATED (NY4I, 2026-12-25). *)
  MESSAGE_CODES                         : array of string =
    [
    ' INACTIVE = Put it first: the message goes out on the other radio',
    ' INACTIVE_SWAP = The same, and a call typed next makes the other radio active',
    ' { = Begins a command or a word: {ENTER}',
    ' } = Ends it',
    '  # = QSO Number ',
    '  @ = HisCall ',
    '  $ = Salutation/Name ',
    '  % = Name from Names DB',
    ' : = Send from K.B.',
    ' ~ = Salutation - no name',
    '  \ = My Call (never the rover''s places)',
    ' ROVERCALL = My call, with the rover''s places while roving',
    ' ROVERQTH = The place sent now (the rover''s places while roving)',
    ' MY_DXCC_PREFIX = My DXCC prefix (DL, KP4), from my call',
    ' EXCHANGE = The whole exchange this contest sends',
    ' MY_CALL = My call',
    ' MY_STATE = My state, never my county',
    ' MY_CNTY = My county, in the QSO party of my own state',
    ' MY_SECTION = My ARRL section',
    ' MY_CLASS = My class (Field Day, Winter Field Day)',
    ' MY_NAME = My name',
    ' MY_GRID = My grid square',
    ' MY_ZONE = The zone sent in this contest',
    ' MY_CHECK = My check (Sweepstakes)',
    ' MY_PRECEDENCE = My precedence (Sweepstakes)',
    ' MY_PARK = My park or parks',
    ' MY_POWER = My power, as sent in the exchange',
    ' | = Name from Exch Window',
    ' [ = Wait for # (RST)',
    ' ] = Repeat last RST from [',
    '  ^ = Half space',
    '  CTRL-P CTRL-F = Faster',
    '  CTRL-P CTRL-S = Slower',
    ' + = Previous #',
    '  > = Reset RIT',
    ' < = SK',
    ' = = BT',
    ' ! = SN',
    ' & = AS',
    ' , = Send GMT time',
    ' .  = Repeat previous GMT time',
    ' CN = Check Entered Number',
    ' OTRSP=RX1    = Listen to Radio 1',
    ' OTRSP=RX2    = Listen to Radio 2',
    ' OTRSP=RXA    = Listen to active (TX) radio',
    ' OTRSP=RXI    = Listen to inactive radio',
    ' OTRSP=STEREO = Stereo (hear both radios)',
    ' OTRSP=NORMAL = Headphones: normal',
    ' OTRSP=SYMMETRIC = Headphones: the same in both ears, no stereo',
    ' OTRSP=SPATIAL = Headphones: Radio 1 always left, Radio 2 always right',
    ' OTRSP=BLEND = Headphones: blend on or off',
    ' OTRSP=BLEND=128 = Headphones: blend on, by this much (0 to 255)',
    ' OTRSP=LATCH = Headphones: the other radio while TR4W sends, on or off',
    ' OTRSP=SPLITSTEREO = Headphones: both when split between the radios, on or off',
    ' SPAN=50 = Panadapter span in kHz (any width)',
    ' SPAN=+  = Widen the panadapter one step',
    ' SPAN=-  = Narrow the panadapter one step',
    ' PLAYMESSAGE_ACTIVE=1 = Play voice memory 1 in the active radio',
    ' PLAYMESSAGE_ACTIVE=2 = Play voice memory 2 in the active radio',
    ' PLAYMESSAGE_ACTIVE=3 = Play voice memory 3 in the active radio',
    ' PLAYMESSAGE_ACTIVE=4 = Play voice memory 4 in the active radio',
    ' PLAYMESSAGE_ACTIVE=5 = Play voice memory 5 in the active radio',
    ' PLAYMESSAGE_ACTIVE=6 = Play voice memory 6 in the active radio',
    ' PLAYMESSAGE_ACTIVE=7 = Play voice memory 7 in the active radio',
    ' PLAYMESSAGE_ACTIVE=8 = Play voice memory 8 in the active radio',
    ' PLAYMESSAGE_ACTIVE=0 = Stop the voice memory in the active radio',
    ' PLAYMESSAGE_INACTIVE=1 = Play voice memory 1 in the inactive radio',
    ' PLAYMESSAGE_INACTIVE=2 = Play voice memory 2 in the inactive radio',
    ' PLAYMESSAGE_INACTIVE=3 = Play voice memory 3 in the inactive radio',
    ' PLAYMESSAGE_INACTIVE=4 = Play voice memory 4 in the inactive radio',
    ' PLAYMESSAGE_INACTIVE=5 = Play voice memory 5 in the inactive radio',
    ' PLAYMESSAGE_INACTIVE=6 = Play voice memory 6 in the inactive radio',
    ' PLAYMESSAGE_INACTIVE=7 = Play voice memory 7 in the inactive radio',
    ' PLAYMESSAGE_INACTIVE=8 = Play voice memory 8 in the inactive radio',
    ' PLAYMESSAGE_INACTIVE=0 = Stop the voice memory in the inactive radio'
    ];

(* Every row of the picker, added to aRows: the commands and the codes. *)
procedure AddMessagePickerRows(aRows: TStrings);

(* The rows that stand together under one row, which only opens them. A row belongs to
  the group whose start it has: a bare OTRSP, SPAN or PLAYMESSAGE_ACTIVE does nothing.
  'START = meaning'. *)
const
  MESSAGE_ROW_GROUPS                    : array[0..3] of string =
    ('OTRSP = SO2R box: receivers and headphones',
     'SPAN = Panadapter span',
     'MY_ = About my station: call, name, state, grid, zone ...',
     'PLAYMESSAGE = Voice memories in the radio');
(* An index into those, or -1. *)
function MessagePickerGroup(const aRow: string): integer;

function FoundCommand(var SendString: Str160): boolean;

var
  scFileName                            : ShortString;
implementation

uses
   uSettingsModel,   // Settings.My.Call
   uPlatformProcess,   // RunProgram / RunWindowsUtility -- the only launchers
   uFactoryRadioBase,  // SPAN: TFactoryRadioBase, rcSpectrum
   uSpectrumTypes,     // SPAN: SpectrumParseSpanCommand
   uSelfSpotRule,      // SPOTME: TSelfSpotTrigger
   uSelfSpot,          // SPOTME: SelfSpotNow
   uYCCCSO2R,          // OTRSP: YCCCSetRxMode
   uMessagesList,      // GetInsertableCommand
   Contnrs,            // TObjectList -- the parsed message's parts
   uMessageText,       // ParseMessage, RegisterMessageCommandWord -- brace words
   uAppStrings;        // SMessageUnknownWordSkipped, SMessageRadioWordNotFirst

var
  (* A COMMAND'S OWN ANSWER, shown AFTER the generic '"X" command is executed.'
    line. That line is painted unconditionally once a handler returns, so a
    handler that QuickDisplays a refusal itself is overwritten and the operator
    sees "executed" for a command that sent nothing. A handler that has
    something to say sets these instead (issue 188, SPOTME). Cleared before
    every command. *)
  GCommandNotice                        : string;
  GCommandNoticeIsError                 : boolean;

(* ONE COMMAND, as the old bookend body or the brace word spells it: NAME, or
  NAME=ARGUMENT, with an optional leading Ctrl-A (the old form's "on the
  inactive radio"). The body of the old FoundCommand loop, unchanged. *)
procedure RunMessageCommand(CommandString: ShortString);
var
  TempInt, Result1                      : integer;
  i                                     : integer;
  cmdProc                               : TCommandHandler;
begin
     if Copy(CommandString, 1, 1) = ControlA then {KK1L: 6.73 Vector commands to inactive radio with CTRL-A}
        begin
        CommandUseInactiveRadio := True;
        Delete(CommandString, 1, 1);
        end;

     (* EVERY COMMAND STARTS WITH NO ARGUMENT (issue 192).  scFileName is a
       unit variable set only when the command carries '=', so a bare SPAN,
       SRS, WINEXEC or OTRSP used to run with the PREVIOUS command's argument.
       D7 heritage, not a port regression.  Every reader is a handler called
       synchronously below, so nothing reads it after this command is done. *)
     scFileName := '';

     if StringHas(CommandString, '=') then
        begin
        scFileName := PostcedingString(CommandString, '=');
        CommandString := PrecedingString(CommandString, '=');
        end;

     (* NO C TERMINATOR. This used to write #0 at scFileName[Length + 1] so that
       @scFileName[1] could be handed to a C-string consumer. The last such
       consumer (FileExists(@scFileName[1]) in scEXECUTE) is inside a comment,
       and every live use passes the ShortString itself. The write also went
       one byte past the string when it was 255 long. Pointer audit 3.6. *)

     for i := 0 to High(sCommandsArray) do
        begin
        if sCommandsArray[i].caCommand = string(CommandString) then
           begin
           // Issue #997: asm `call p` -> a typed call, guarded against a nil
           // entry. The row's type is TCommandHandler now (P1), so no cast.
           cmdProc := sCommandsArray[i].caAddress;
           GCommandNotice := '';
           GCommandNoticeIsError := False;
           if Assigned(cmdProc) then
              begin
              cmdProc;
              end;

           // Issue #997: asm wsprintf-push -> TF.Format.
           QuickDisplay(SysUtils.Format(AnsiString('"%s" command is executed.'), [sCommandsArray[i].caCommand]));
           if GCommandNotice <> '' then
              begin
              if GCommandNoticeIsError then
                 begin
                 QuickDisplayError(GCommandNotice);
                 end
              else
                 begin
                 QuickDisplay(GCommandNotice);
                 end;
              end;

           Break;

           end;
        end;

       if ClearDupeSheetCommandGiven then
          begin
          tClearDupesheet;
      
               //        MoveEditableLogIntoLogFile;
               //        UpdateTotals2;
               //        Sheet.ClearDupeSheet;
          end;

     if CommandString = 'QSY' then
        begin
        CWMessageCommand := CWCommandQSY;
        end;

     (* SPEED IS A CW WORD (issue 460, NY4I: "speed is irrelevant in
       digital"). In Digital mode the word is still consumed -- the caller
       has taken it out of the message -- but CodeSpeed is left alone, so a
       digital message never moves the CW speed. *)
     if (Copy(CommandString, 1, 5) = 'SPEED') and
        (ActiveMode <> Digital)                then
        begin
        Delete(CommandString, 1, 5);

        if StringIsAllNumbers(CommandString) then
           begin
           ValChecked(CommandString, TempInt, Result1);
           SetSpeed(TempInt);
           DisplayCodeSpeed {(CodeSpeed, CWEnabled, DVPOn, ActiveMode)};
           end
        else
           begin
           while Copy(CommandString, 1, 1) = '+' do
              begin
              Delete(CommandString, 1, 1);

              if CodeSpeed < 99 then
                 begin
                 SetSpeed(CodeSpeed + 1);
                 DisplayCodeSpeed {(CodeSpeed, CWEnabled, DVPOn, ActiveMode)};
                 end;
              end;

           while Copy(CommandString, 1, 1) = '-' do
              begin
              Delete(CommandString, 1, 1);

              if CodeSpeed > 1 then
                 begin
                 SetSpeed(CodeSpeed - 1);
                 DisplayCodeSpeed {(CodeSpeed, CWEnabled, DVPOn, ActiveMode)};
                 end;
              end;
           end;
        end;
end;

(* THE COMMANDS IN A MESSAGE, RUN; THE REST LEFT TO BE SENT (2026-11-20).

  uMessageText.ParseMessage reads the message once. Every COMMAND -- a brace
  word {NAME} / {NAME=ARGUMENT}, or the old Ctrl-C ... Ctrl-D bookend -- is
  run IN ORDER and taken out, BEFORE any of the text is keyed: that is where
  the bookend commands always ran (SendCrypticMessage calls this first), so
  a SWAPRADIOS or an ESCAPE in a message acts before the text is queued, not
  half-way through it.

  A TOKEN ({ROVERCALL}, {ROVERQTH}, {MY_DXCC_PREFIX}) is left in the text, where the CW sender
  keys it in place. An UNKNOWN word is taken out, never keyed, and named in a
  notice -- one per word.

  A RADIO WORD ({INACTIVE}, {INACTIVE_SWAP}; issue 545) BECOMES ITS BYTE HERE,
  AND NOWHERE ELSE: Ctrl-A or Ctrl-B, which SendCrypticMessage acts on next. It
  is not "taken out", so a message of one alone goes on as its byte does. One
  that does not lead the message is skipped and named, like an unknown word.

  TRUE WHEN ANYTHING WAS TAKEN OUT (a command or an unknown word), so a
  message that held nothing else sends nothing: the caller exits on True and
  an empty remainder, as it did for a message of bookends only.

  ONE THING THE OLD LOOP DID IS GONE: it deleted from the FIRST Ctrl-D in the
  whole string, so a chain Ctrl-D in front of a bookend made the count
  negative, the Delete did nothing, and the loop never ended. *)
function FoundCommand(var SendString: Str160): boolean;
var
  parts                                 : TObjectList;
  part                                  : TMessagePart;
  rest                                  : AnsiString;
  i                                     : integer;
begin
  FoundCommand := False;

  CommandUseInactiveRadio := False;

  rest := '';
  parts := TObjectList.Create(True);
  try
     ParseMessage(AnsiString(SendString), parts);
     for i := 0 to parts.Count - 1 do
        begin
        part := TMessagePart(parts[i]);
        case part.Kind of
           mpText, mpToken:
              begin
              rest := rest + part.Text;
              end;

           (* Both forms run the same line: the old body verbatim, the brace
             body with its name upper-cased and '$' as the Ctrl-A it stands
             for (uMessageText). *)
           mpOldCommand, mpCommand:
              begin
              FoundCommand := True;
              RunMessageCommand(ShortString(part.CommandLine));
              end;

           mpRadioWord:
              begin
              if part.Leading then
                 begin
                 rest := rest + part.CommandLine;
                 end
              else
                 begin
                 FoundCommand := True;
                 logger.Warn('[Message] {%s} is not at the start of the message -- skipped, not keyed',
                             [part.Body]);
                 QuickDisplayError(UnicodeFormat(SMessageRadioWordNotFirst,
                                                 [string(part.Body)]));
                 end;
              end;

           mpUnknownWord:
              begin
              FoundCommand := True;
              logger.Warn('[Message] {%s} is not a word TR4W knows -- skipped, not keyed',
                          [part.Body]);
              QuickDisplayError(UnicodeFormat(SMessageUnknownWordSkipped,
                                              [string(part.Body)]));
              end;
        end;
        end;
  finally
     parts.Free;
  end;

  SendString := ShortString(rest);

  CommandUseInactiveRadio := False; {KK1L: 6.73 Put back to normal so other calls default to active radio}
end;

procedure scTOGGLECW;
begin
  ToggleCW(False);
end;

procedure scBANDUP;
begin
  ProcessMenu(menu_alt_bandup);
end;

procedure scBANDDOWN;
begin
  ProcessMenu(menu_alt_banddown);
end;

procedure scCWMONITORON;
begin
  (* A SESSION MUTE (issue 487): the setting CW TONE is never written. *)
  CWMonitorMuted := False;
  AddStringToBuffer('', CWToneNow);
end;

procedure scCWMONITOROFF;
begin
  if CWToneNow <> 0 then
     begin
     CWMonitorMuted := True;
     AddStringToBuffer('', CWToneNow);
     end;
end;

procedure scWINEXEC;
begin
   logger.Info('[scWINEXEC] Calling WinExec with %s',[scFileName]);
   if not RunWindowsUtility(string(scFileName), lwMinimised) then
      begin
      ShowSysErrorMessage('WINEXEC');
      end;
end;

procedure scDISABLECW;
begin
   SetCWState(False, False); // both flags + flush/PTT + display, no Alt-K prompt (command, not key)
end;

procedure scENABLECW;
begin
   SetCWState(True, False); // both flags + display, no Alt-K prompt (command, not key)
end;

procedure scSAPMODE;
begin
  SetOpMode(SearchAndPounceOpMode);
end;

procedure scCQMODE;
begin
  SetOpMode(CQOpMode);
end;

procedure scCWENABLETOGGLE;
begin
  //Config.CWEnable := not Config.CWEnable;  // Going to try and call ToggleCW
  ToggleCW(false); // no display as this was a command.
end;

procedure scEXECUTE;

begin
  ExecuteConfigurationFile(scFileName);
{
  RunningConfigFile := True;
  ClearDupeSheetCommandGiven := False;
  FirstCommand := False;
  if FileExists(@scFileName[1]) then
    LoadInSeparateConfigFile(scFileName, FirstCommand, Settings.My.Call);
  if ClearDupeSheetCommandGiven then tClearDupesheet;
  RunningConfigFile := False;
  }
end;

(* SRS / SRSI / SRS1 / SRS2 differ only in WHICH radio, so they share this.

   A radio with no factory driver has nothing to send through, and says so.
   Two dead arms used to stand in front of that report:

   - Rig.WriteToCATPort, the legacy serial write, whose port nothing ever
     opened (see the note in logradio, 2026-09-08).

   - an Icom arm, `RadioModel in [IC78..IC9700, OMNI6]`, that Move'd the
     command into RadioObject.CommandsTempBuffer and queued it with
     AddCommandToBuffer. Nothing had read that queue since the legacy
     per-model pollers were deleted (3b9cbf33), so it discarded the command
     in silence -- after an unbounded copy into a 41-byte buffer that
     overran the object past 40 characters. Deleted 2026-09-19 with the
     buffer, which also removed a model check from shared code. *)
procedure SendCommandFileToRadio(Rig: RadioPtr);
begin
   if Rig.tFactoryObject <> nil then
      begin
      Rig.tFactoryObject.SendToRadio(scFileName);
      end
   else
      begin
      logger.Error('[%s] Send-to-radio: no factory driver, so "%s" was not sent.',
                   [Rig.RadioName, string(scFileName)]);
      end;
end;

procedure scSRS;
begin
   SendCommandFileToRadio(ActiveRadioPtr);
end;

procedure scSRSI;
begin
   SendCommandFileToRadio(InActiveRadioPtr);
end;

procedure scSRS1;
begin
   SendCommandFileToRadio(@Radio1);
end;

procedure scSRS2;
begin
   SendCommandFileToRadio(@Radio2);
end;

(* SPAN=<kHz>, SPAN=+, SPAN=- (issue 192): the panadapter span of the active
  radio, or of the inactive one when the command is sent with CTRL-A.

  The radio decides what it can do: SetSpectrumSpan is a REQUEST the rig may
  clamp or snap (a K4 takes any width, an Icom snaps to its rungs), and a
  "step" is the radio's own detent (StepSpectrumSpan).  So this asks the
  model fact (rcSpectrum) and leaves the transport to the driver, which
  already refuses when it cannot (TIcomRadio.SetSpectrumSpan checks
  SpectrumAvailable).

  REPORTED IN THE LOG, NOT ON THE STATUS LINE: FoundCommand writes
  '"SPAN" command is executed.' straight after this returns, so a
  QuickDisplay here would be overwritten before anyone saw it. *)
procedure scSPAN;
var
   rig: RadioPtr;
   radio: TFactoryRadioBase;
   step: Integer;
   spanHz: Integer;
begin
   if CommandUseInactiveRadio then
      begin
      rig := InActiveRadioPtr;
      end
   else
      begin
      rig := ActiveRadioPtr;
      end;

   if not SpectrumParseSpanCommand(string(scFileName), step, spanHz) then
      begin
      logger.Error('[SPAN] "%s" is not a span -- use SPAN=<kHz>, SPAN=+ or SPAN=-',
                   [string(scFileName)]);
      Exit;
      end;

   radio := rig.tFactoryObject;

   if (radio = nil) or (not radio.Supports(rcSpectrum)) then
      begin
      logger.Warn('[SPAN] %s has no panadapter span control; SPAN=%s ignored',
                  [rig.RadioName, string(scFileName)]);
      Exit;
      end;

   if step <> 0 then
      begin
      logger.Debug('[SPAN] %s: one step %s', [rig.RadioName, string(scFileName)]);
      radio.StepSpectrumSpan(step);
      end
   else
      begin
      logger.Debug('[SPAN] %s: request %d Hz', [rig.RadioName, spanHz]);
      radio.SetSpectrumSpan(spanHz);
      end;
end;

procedure scPlayMessageActive;
var bError: boolean;
   // nMemoryNum: integer;
begin
   if ActiveRadioPtr.tFactoryObject <> nil then
      begin
      if StrToIntDef(scFileName,-1) <> -1 then
         begin
         bError := ActiveRadioPtr.tFactoryObject.MemoryKeyer(StrToIntDef(scFileName, 0));
         end
      else
         begin
         bError := true;
         logger.Error('Command to PlayMessageActive must be a memory number (%s)',[scFileName]);
         end;
      if bError then
         begin
         QuickDisplay(TC_ERRORPLAYINGVOICEMEMORY);
         end;
      end
   else
      begin
      if StrToIntDef(scFileName,-1) <> -1 then
         begin
         bError := ActiveRadioPtr.MemoryKeyer(StrToIntDef(scFileName, 0));
         end
      else
         begin
         logger.Error('Command to PlayMessageActive must be a memory number (%s)',[scFileName]);
         bError := true;
         end;

      if bError then
         begin
         QuickDisplay(TC_ERRORPLAYINGVOICEMEMORY);
         end;
      end;
end;

procedure scPlayMessageInActive;
var bError: boolean;
   // nMemoryNum: integer;
begin
   if InActiveRadioPtr.tFactoryObject <> nil then
      begin
      if StrToIntDef(scFileName,-1) <> -1 then
         begin
         bError := InActiveRadioPtr.tFactoryObject.MemoryKeyer(StrToIntDef(scFileName, 0));
         end
      else
         begin
         bError := true;
         logger.Error('Command to PlayMessageInActive must be a memory number (%s)',[scFileName]);
         end;
      if bError then
         begin
         QuickDisplay(TC_ERRORPLAYINGVOICEMEMORY);
         end;
      end
   else
      begin
      if StrToIntDef(scFileName,-1) <> -1 then
         begin
         bError := InActiveRadioPtr.MemoryKeyer(StrToIntDef(scFileName, 0));
         end
      else
         begin
         logger.Error('Command to PlayMessageInActive must be a memory number (%s)',[scFileName]);
         bError := true;
         end;

      if bError then
         begin
         QuickDisplay(TC_ERRORPLAYINGVOICEMEMORY);
         end;
      end;
end;


procedure scRADIOONELPTMASK;
var
  TempByte                              : Byte;
  r                                     : integer;
begin
  if Radio1.tPTTStatus = PTT_ON then Exit;
  (* WROTE A RAW BYTE TO AN LPT DATA PORT, which is gone with the parallel
    port itself (NY4I, 2026-09-13).  The SO2R functions it served are the
    YCCC box's now. *)
  ValChecked(scFileName, TempByte, r);
  if r <> 0 then Exit;
end;

procedure scCABRILLO;
begin
  ProcessMenu(menu_cabrillo);
end;

procedure scFLUSHINITIALEX;
begin
  GenerateCallsignsList(Settings.Contest.InitialExchangeFilename);
  QuickDisplay(TC_FLUSHINITIALEXCOMMANDEXECUTED);
end;

procedure scSNLOCKOUT;
begin
  SendSerialNumberChange(sntReserved);
end;

procedure scSNRELEASE;
begin
  SendSerialNumberChange(sntFree);
end;

procedure scLASTSPFREQ;
begin
  if LastSPFrequency = 0 then Exit;
  SetRadioFreq(ActiveRadio, LastSPFrequency, LastSPMode, 'A');
  SetOpMode(SearchAndPounceOpMode);
end;

procedure scLASTCQFREQ;
begin
  if LastCQFrequency = 0 then Exit;
  SetRadioFreq(ActiveRadio, LastCQFrequency, LastCQMode, 'A');
  tCleareCallWindow;
  SetOpMode(CQOpMode);
end;

procedure scLOGIN;
begin
  ProcessMenu(menu_login);
end;

procedure scSENDTOCLUSTER;
begin
  (* The ShortString itself. @scFileName[1] was a bare pointer into a value
    with no NUL, so the send ran past the end of it. *)
  uTelnet.SendViaTelnetSocket(scFileName);
end;

(* NEXTBANDMAP_INACTIVE (issue 406). The inactive radio is a TWO RADIO MODE
  idea (NY4I, 2026-11-28: sending a spot to the other radio is a two radio
  rule). Without the mode the command would tune whatever sits in the other
  slot, and clear the exchange and call windows doing it. The reason is the
  command's notice, so it is shown after "executed". *)
procedure scNEXTBANDMAPINACTIVE;
begin
   if not Settings.So2r.TwoRadioMode then
      begin
      GCommandNotice := UnicodeFormat(SNextBandMapNeedsTwoRadioMode, []);
      GCommandNoticeIsError := True;
      Exit;
      end;
   NextBandMapEntryInactive;
end;

(* SPOTME -- the station spots ITSELF (issue 188). Takes no argument: the call,
  the run frequency and the contest's name are the program's own. Whether it
  may go is uSelfSpotRule's answer (contest, S&P, 300 Hz, interval); a refusal
  is the command's notice so it is shown after "executed", and nothing is sent. *)
procedure scSPOTME;
begin
   GCommandNoticeIsError := not SelfSpotNow(sstMacro, GCommandNotice);
end;

(* The headphones of the box, which it keeps itself: OTRSP=NORMAL, SYMMETRIC, SPATIAL,
  BLEND (on or off) and BLEND=128. False when aWhat is none of these. *)
function HeadphoneCommand(const aWhat: string): boolean;
const
   BLEND_AMOUNT = 'BLEND=';
var
   status: TYCCCStatus;
   amount, code: integer;
begin
   Result := True;
   status := TYCCCStatus.Create;
   try
      YCCCReadStatus(status);
      if aWhat = 'NORMAL' then
         begin
         status.Headphones := yhNormal;
         end
      else if aWhat = 'SYMMETRIC' then
         begin
         status.Headphones := yhSymmetric;
         end
      else if aWhat = 'SPATIAL' then
         begin
         status.Headphones := yhSpatial;
         end
      else if aWhat = 'BLEND' then
         begin
         status.Blend := not status.Blend;
         end
      else if Copy(aWhat, 1, Length(BLEND_AMOUNT)) = BLEND_AMOUNT then
         begin
         ValChecked(Copy(aWhat, Length(BLEND_AMOUNT) + 1, MaxInt), amount, code);
         Result := (code = 0) and (amount >= 0) and (amount <= 255);
         status.Blend := True;
         status.BlendAmount := amount;
         end
      else
         begin
         Result := False;
         end;
      if not Result then
         begin
         Exit;
         end;
      if not YCCCSetHeadphones(status.Headphones, status.Blend, Byte(status.BlendAmount)) then
         begin
         GCommandNotice := SYCCCHeadphonesNotKnown;
         GCommandNoticeIsError := True;
         end
      else if Copy(aWhat, 1, 5) = 'BLEND' then
         begin
         GCommandNotice := SYCCCBlendIsOff;
         if status.Blend then
            begin
            GCommandNotice := UnicodeFormat(SYCCCBlendIsOn, [status.BlendAmount]);
            end;
         end;
   finally
      status.Free;
   end;
end;

(* OTRSP=RX1, RX2, RXA, RXI, STEREO -- which radio the YCCC box lets be heard. With no
  box to tell, the notice says so, but only to a station that has YCCC SO2R ENABLE on:
  others split their audio another way (NY4I, 2026-12-28). *)
procedure scOTRSP;
var
   what: string;
begin
   if not ycccActive then
      begin
      if Settings.Yccc.So2rEnable then
         begin
         GCommandNotice := SYCCCNotSentNoBox;
         GCommandNoticeIsError := True;
         end;
      Exit;
      end;
   what := UnicodeUpperCase(string(scFileName));
   if what = 'RX1' then
      begin
      YCCCSetRxMode(False, False);
      end
   else if what = 'RX2' then
      begin
      YCCCSetRxMode(True, False);
      end
   else if what = 'STEREO' then
      begin
      YCCCSetRxMode(False, True);
      end
   else if what = 'RXA' then
      begin
      YCCCSetRxMode(ActiveRadio = RadioTwo, False);
      end
   else if what = 'RXI' then
      begin
      YCCCSetRxMode(ActiveRadio = RadioOne, False);
      end
   else if what = 'LATCH' then
      begin
      Settings.Yccc.HeadphoneLatch := not Settings.Yccc.HeadphoneLatch;
      GCommandNotice := SYCCCLatchIsOff;
      if Settings.Yccc.HeadphoneLatch then
         begin
         GCommandNotice := SYCCCLatchIsOn;
         end;
      end
   else if what = 'SPLITSTEREO' then
      begin
      Settings.Yccc.SplitStereo := not Settings.Yccc.SplitStereo;
      GCommandNotice := SYCCCSplitStereoIsOff;
      if Settings.Yccc.SplitStereo then
         begin
         GCommandNotice := SYCCCSplitStereoIsOn;
         end;
      end
   else if not HeadphoneCommand(what) then
      begin
      GCommandNotice := UnicodeFormat(SYCCCOtrspUnknown, [what]);
      GCommandNoticeIsError := True;
      end;
end;
{
procedure CheckNumber;
begin
if StringIsAllNumbers(CallWindowString) then
          if  CallsignsList.FindNumber(CallWindowString) then
      PutCallToCallWindow(CallWindowString);

   end;
 }
procedure scDUPECHECK;
begin
  DupeCheckOnInactiveRadio(False);
end;

// Toggle any ctBoolean config command by name.
//
// REWRITTEN 2026-08-13.  It used to assign the global directly:
//
//     PBoolean(CFGCA[i].crAddress)^ := not PBoolean(CFGCA[i].crAddress)^;
//
// which is the same bypass that produced the SCP MINIMUM LETTERS access
// violation.  Going straight at crAddress skips everything CheckCommand exists
// to do -- the row's crA hook, its bounds/validation, the multi-op network
// sync (crNetwork), and the ini write -- so the toggle applied to the running
// session and then vanished on restart, and the other positions in a multi-op
// never heard about it.  SetCFGCommandValue does all of that in one call.
//
// It also means crS is now respected.  A csJSON row is owned by the JSON store,
// and CheckCommand deliberately exits early for one; flipping its legacy global
// behind JSON's back is the two-owners bug.  Refused out loud rather than
// silently no-oped -- a toggle that reports nothing is indistinguishable from
// one that worked.
//
// NOTE ON REACHABILITY.  As of this writing nothing can invoke this: dispatch
// matches caCommand with an exact string compare, and FoundCommand splits the typed
// command on '=' BEFORE comparing, so the compared string never contains '='.
// The only table row pointing here is ' < = SK', which does.  A reachable
// 'BOOLSWAP' row is added alongside this change.  The <03>...<04> trigger
// syntax is itself on the way out (NY4I, 2026-08-13); the point of fixing the
// body now is that whatever replaces the syntax inherits a correct
// implementation rather than this one.
procedure scBOOLSWAP;
var
  cmdName                               : string;
  current                               : string;
  newValue                              : boolean;
begin
  cmdName := string(scFileName);

  (* ASKED OF THE SETTING, NOT OF A ROW -- 2026-09-14.

    This used to scan CFGCA for the name, read crType to check it was
    ctBoolean, and dereference crAddress as a PBoolean for the current value.
    All three questions belong to the property now: does the model own this
    name, is its type boolean, and what does it currently read. *)
  if not Settings.CommandIsBoolean(cmdName) then
     begin
     QuickDisplay(SysUtils.Format(AnsiString('%s is not a boolean setting'),
                  [scFileName]));
     Exit;
     end;

  if not Settings.TryGetByCommand(cmdName, current) then
     begin
     QuickDisplay(SysUtils.Format(AnsiString('No setting called %s'), [scFileName]));
     Exit;
     end;

  (* THE CURRENT VALUE, AS THE RENDERER SPELLS IT. BA[True] is 'TRUE', and it
    is compared through UnicodeSameText rather than SameText so the two
    `string`s stay UnicodeStrings: the AnsiString overload would narrow both
    sides for a comparison of two ASCII words. *)
  newValue := not UnicodeSameText(Trim(current), 'TRUE');

  (* Validates, applies through CheckCommand -- which resolves the name
    against the settings object, so the property's setter runs its side
    effect -- syncs multi-op, and persists. *)
  if SetCFGCommandValue(cmdName, string(BA[newValue])) then
     begin
     (* Reported UNCONDITIONALLY -- this used to sit inside `if crP <> 0`, so
       every boolean without a change-handler toggled in complete silence. *)
     QuickDisplay(SysUtils.Format(AnsiString('%s=%s'),
                  [scFileName, BA[newValue]]));
     end
  else
     begin
     QuickDisplay(SysUtils.Format(AnsiString('%s was refused'), [scFileName]));
     end;
end;

procedure scWK_RESET;
begin
  wkSendAdminCommand(wkRESET);
end;

procedure scSENDMESSAGE;
begin
  if scFileName <> '' then
     begin
     SendIntercomToNet(scFileName);
     Exit;
     end;
  ProcessMenu(menu_send_message);
end;

procedure scWK_SWAPTUNE;
begin
  // B4: PINNED to the WinKeyer, deliberately NOT ActiveCWKeyer -- tune reaches
  // the WinKeyer today even when CW-by-CAT is the selected keyer, and only the
  // WinKeyer declares ckTune.  The body (KEYIMMEDIATE with the inverted tune
  // state) moved verbatim into TCWKeyerWinKey.ToggleTune; note it is NOT
  // uWinKey.wkSwapTune, which sends `not wkBUSY` -- a pre-existing divergence.
  KeyerWinKey.ToggleTune;
end;

procedure scEXCHANGERADIOS;

var
//  R1VFO                                 : VFOStatusType;
//  R2VFO                                 : VFOStatusType;

  R1REC                                 : RadioStatusRecord;
  R2REC                                 : RadioStatusRecord;
const

  VFPLETTERARRAY                        : array[ActiveVFOStatusType] of Char = ('A', 'A', 'B', 'A');
begin
{
  if Radio1.FilteredStatus.VFO[VFOA].Frequency = 0 then Exit;
  if Radio2.FilteredStatus.VFO[VFOA].Frequency = 0 then Exit;

  Move(Radio1.FilteredStatus.VFO[VFOA], R2VFO, SizeOf(VFOStatusType));
  Move(Radio2.FilteredStatus.VFO[VFOA], R1VFO, SizeOf(VFOStatusType));

  Radio1.SetRadioFreq(R1VFO.Frequency, R1VFO.Mode, 'A');
  Radio2.SetRadioFreq(R2VFO.Frequency, R2VFO.Mode, 'A');
}
  logger.Debug('Entering scExchangeRadios');

  // SNAPSHOT, then decide.  This routine retunes BOTH radios from what it
  // reads, so the frequency and the mode it uses have to describe the same
  // instant.  It used to CopyMemory 160 bytes straight out of a record the
  // polling thread writes field by field, with nothing stopping the copy from
  // straddling a poll -- which would QSY the operator to a frequency from one
  // cycle paired with a mode from another, in the middle of a contest, and
  // leave nothing behind to explain it.
  //
  // The zero guards moved onto the snapshots too.  Testing the live field and
  // then copying would re-introduce the same gap in miniature: the value that
  // passed the guard need not be the value that gets used.
  R2REC := ReadRadioStatus(@Radio1);
  R1REC := ReadRadioStatus(@Radio2);

  if R2REC.Freq = 0 then Exit;
  if R1REC.Freq = 0 then Exit;

  (* Both or neither. *)
  if Radio1.RefusesFrequency(R1REC.Freq) or Radio2.RefusesFrequency(R2REC.Freq) then
     begin
     Exit;
     end;

  Radio1.SetRadioFreq(R1REC.Freq, R1REC.Mode, 'A'{VFPLETTERARRAY[Radio1.FilteredStatus.VFOStatus]});
  Radio2.SetRadioFreq(R2REC.Freq, R2REC.Mode, 'A'{VFPLETTERARRAY[Radio2.FilteredStatus.VFOStatus]});

  logger.Debug('Exiting scExchangeRadios');
end;

procedure csMMTTY_GRABLASTCALL;
begin
  PutCallToCallWindow(MMTTY.mmttyLastCallsign);
  if tAutoCQMode and (length(MMTTY.mmttyLastCallsign) > 0) then      // wli issue 84 4.70.6
    if TryKillAutoCQ then
       begin
       Escape_proc;
       end;
end;

procedure csMMTTY_SWITCH_TO_RX_IMMEDIATELY;
begin
  PostMmttyMessage(RXM_PTT, RXM_PTT_SWITCH_TO_RX_IMMEDIATELY);
end;

procedure csMMTTY_SWITCH_TO_RX_AFTER_THE_TRANSMISSION_IS_COMPLETED;
begin
  PostMmttyMessage(RXM_PTT, RXM_PTT_SWITCH_TO_RX_AFTER_THE_TRANSMISSION_IS_COMPLETED);
end;

procedure csMMTTY_SWITCH_TO_TX;
begin
  PostMmttyMessage(RXM_PTT, RXM_PTT_SWITCH_TO_TX);
end;

procedure csMMTTY_CLEAR_THE_TX_BUFFER;
begin
  PostMmttyMessage(RXM_PTT, RXM_PTT_CLEAR_THE_TX_BUFFER);
end;

function MessagePickerGroup(const aRow: string): integer;
var
   i: integer;
   start, what: string;
begin
   Result := -1;
   what := GetInsertableCommand(aRow);
   for i := 0 to High(MESSAGE_ROW_GROUPS) do
      begin
      start := GetInsertableCommand(MESSAGE_ROW_GROUPS[i]);
      if Copy(what, 1, Length(start)) = start then
         begin
         Result := i;
         Exit;
         end;
      end;
end;

procedure AddMessagePickerRows(aRows: TStrings);
var
  i                                     : integer;
begin
  for i := 0 to High(sCommandsArray) do
     begin
     aRows.Add(AnsiString(sCommandsArray[i].caCommand + ' = ' + sCommandsArray[i].caMeaning));
     end;
  for i := 0 to High(MESSAGE_CODES) do
     begin
     aRows.Add(AnsiString(MESSAGE_CODES[i]));
     end;
end;

(* THE COMMAND TABLE'S NAMES ARE THE BRACE WORDS -- {MM_GRABLASTCALL},
  {BANDUP}, {SPOTME}, {ALT-D}: the same lookup the <03>..<04> bookend made. *)
procedure RegisterCommandTableWords;
var
  i                                     : integer;
begin
  for i := 0 to High(sCommandsArray) do
     begin
     RegisterMessageCommandWord(AnsiString(sCommandsArray[i].caCommand));
     end;
end;

initialization
  RegisterCommandTableWords;

end.
