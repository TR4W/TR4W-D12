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
 }
unit LOGSUBS1;
{$I ..\tr4w.inc}
{$IMPORTEDDATA OFF}
interface

uses
  uConfigValues,   // Config -- migrated settings
  uNet,
  uWinKey,
  uYCCCSO2R,
  uMMTTY,
  VC,
  uCallSignRoutines,
  utils_text,
  uTelnet,
  BeepUnit,
  (* Windows was here for Sleep alone, and this unit did not already have
    SysUtils -- which is where the portable Sleep lives (2026-09-08). *)
  SysUtils,
  //Country9,
  FCONTEST,
  CfgCmd,
  uTotal,
  LogCfg,
  LogCW,
  LogDom,
  LogDupe,
  //LOGDDX,
  LOGDVP,
  LogEdit,
  LogGrid,
  //  Help,
  LogK1EA,
  //  LOGMENU,
  LogNet,
  LogPack,
  LogRadio, { Currently not an overlay }
  LogSend,
  LogSCP,
  LogStuff,
  LOGWAE,
  LogWind,
  {Printer,}
  {Crt,
  SlowTree,}
  Tree,
  ZoneCont
  ,
  uTR4WStrings;

procedure RememberFrequency;
procedure PutUpExchangeMenu;
(* A FUNCTION KEY'S CODE IS AN AnsiChar, by ordinal: F1 = #112 .. AltF12 =
  #147 (tree.pas). Never a Char: that is a WideChar here, and converting one
  to the getters' AnsiChar goes through the code page and loses #128 up. *)
procedure SendFunctionKeyMessage(Key: AnsiChar; OpMode: OpModeType);
(* THE MEMORY A FUNCTION KEY SENDS: the CQ bank in CQ mode, otherwise the
  exchange bank; FM reads the Phone memories. What SendFunctionKeyMessage
  sends, for aMode = ActiveMode. *)
function FunctionKeyMemoryText(aKey: AnsiChar; aMode: ModeType; aOpMode: OpModeType): AnsiString;
procedure CheckTwoRadioState(Action: TwoRadioAction);
function SendCrypticMessage(Message: Str160): boolean;
(* WILL aMessage BE REFUSED? It is for the inactive radio -- {INACTIVE},
  {INACTIVE_SWAP}, or a leading Ctrl-A or Ctrl-B -- and two radio mode is off
  (NY4I, 2026-12-23, issue 545). Until then it went out on the ACTIVE radio,
  as in 4.x. Nothing is said here; the send says it. *)
function MessageNeedsTwoRadioMode(const aMessage: AnsiString): boolean;
procedure SendCorrectCallIfNeeded;
function Send73Message: boolean;
(* THE DIGITAL S&P CALL, for Enter (MainUnit.Send_DE) and F1 alike (issue 464):
  the Digital exchange bank's F1 when it holds text, else the old hard-coded
  line. See uOtherMessages.DigitalSPCallMessage. *)
function SendDigitalSPCall: boolean;
(* THE PHONE S&P CALL, for Enter (MainUnit.Send_DE) and the two-radio call: the
  Phone exchange bank's F1 (issue 66). With the DVK off only the message's
  COMMANDS run, such as {PLAYMESSAGE_ACTIVE=1}, and no pending radio switch is
  touched; a recording's name plays nothing. *)
procedure SendPhoneSPCall;
procedure AddOnCQExchange;
procedure SwapRadios;
(* The swap itself, whether two radio mode is on or not: for leaving radio 2 when
  the mode has just gone off (issue 538). An operator's swap is SwapRadios. *)
procedure SwapActiveRadio;

implementation

uses
   uPortAddress,   // TPortKind -- see the radio port kind accessors
  uMainForm,   { the main window's elements are LCL controls }
  uRadioPanelForm,   { RadioPanelsRefreshActive -- the panels are forms }
  uRadioPolling,
  uTXInhibitView,   (* NoteTransmitChanged *)
  uKeyerState,      (* KeyingMayHaveChanged -- the CW method follows the swap *)
  uRadioRegistry,   // the rc* capability members (re-exported for using units)
  LOGSUBS2,
  uSettingsModel,   // Settings.Cw -- the CW settings that are not session state
  uOtherMessages,   // OtherMessageToSend -- the eight templates by mode (issue 464)
  uRoverState,      // RovingCall -- the call on the air (issues 133, 87)
  uMessageText,   // MessageChainsOrCommands -- the brace words (2026-11-20)
  uAppStrings,    // SMessageNeedsTwoRadioMode
  uDigitalEngine,   // ActiveDigitalEngine.Abort -- Digital chaining (issue #460)
  MainUnit, uAppLogger;

procedure PutUpExchangeMenu;

{ This routine will put up the exchange menu.  This menu is displayed
  during the time the exchange is being entered and edited.  The exchange
  window is normally underneath this menu.                               }

begin
  // IF ExchangeFunctionKeyMenu = '' THEN
  //  RemoveWindow (FunctionKeyWindow)
  // ELSE
  begin
    //        SaveSetAndClearActiveWindow (FunctionKeyWindow);
    //        Write (ExchangeFunctionKeyMenu);
    //        RestorePreviousWindow;
  end;
end;

procedure CheckForRemovedDupeSheetWindow;

begin
  if VisibleDupeSheetRemoved then
     begin
     //    RemoveWindow(BigWindow);
 //    VisibleLog.SetUpEditableLog;
     UpdateTotals2;
     VisibleLog.ShowRemainingMultipliers;
     VisibleLog.DisplayGridMap(ActiveBand, ActiveMode);

     //         if VisibleDupesheetEnable then
 //      CallsignsList.Display(ActiveBand, ActiveMode);
     end;

  VisibleDupeSheetRemoved := False;
end;

function MessageNeedsTwoRadioMode(const aMessage: AnsiString): boolean;
begin
  Result := (not Settings.So2r.TwoRadioMode) and MessageIsForInactiveRadio(aMessage);
end;

(* TRUE, AND SAID, when aMessage is not sent for want of two radio mode. *)
function RefusedForTwoRadioMode(const aMessage: AnsiString): boolean;
begin
  Result := MessageNeedsTwoRadioMode(aMessage);
  if Result then
     begin
     logger.Warn('[Message] not sent: it is for the inactive radio and two radio mode is off (%s)',
                 [aMessage]);
     QuickDisplayError(SMessageNeedsTwoRadioMode);
     end;
end;

function SendCrypticMessage(Message: Str160): boolean;

var

  TempChar: AnsiChar;
label
  DontCheckPTT;

begin // 1
  Result := False;
  (* BEFORE FoundCommand, which runs the message's commands: a refused message
    does nothing at all. *)
  if RefusedForTwoRadioMode(AnsiString(Message)) then
     begin
     Exit;
     end;
  if FoundCommand(Message) and (Message = '') then
     begin
     Exit;
     end;
  if (ActiveMode in [Phone, FM]) and (Settings.Dvk.Enable = False) then
     begin
     goto DontCheckPTT;
     end;
  if (ActiveMode = CW) and (not CWEnabled) then
     begin
     goto DontCheckPTT;
     end;

  if CheckPTTLockout then
     begin
     Exit;
     end;

  DontCheckPTT:

  Result := True;
  InactiveRigCallingCQ := False;
  tWaitForNextChar := True;

  if (Copy(Message,1,3) = 'E E') then
     begin
     TryLogContact;
     end;

  if not (Copy(Message, 1, 1) = ControlA) then
     begin // I think we want to make sure we swap radios once. I tried caling SwapRadios here but it got called again.
     SetUpToSendOnActiveRadio;
     end;

  // n4af 4.41.3

  while (Copy(Message, 1, 1) = ControlA) or (Copy(Message, 1, 1) = ControlB) or
    (Copy(Message, 1, 1) = ControlE) do
     begin // 2
     TempChar := Message[1];

     if TempChar = ControlA then
       if Settings.So2r.TwoRadioMode then
          begin // 3
          if ActiveRadio = RadioOne then
             begin // 4
             if not SendingOnRadioTwo then
                begin
                ActiveMode := Radio2.ModeMemory;
                end;
             end // 3
          else {// Radio Two} if not SendingOnRadioOne then
             begin
             ActiveMode := Radio1.ModeMemory;
             end;

          SetUpToSendOnInactiveRadio;

          //    Sleep(5); // Added to get rid of relay flicking on old radio
          end; // 2

     if TempChar = ControlB then
       if Settings.So2r.TwoRadioMode then      
          begin
          SetUpToSendOnInactiveRadio;
          if autosendenable then
             begin
             CallWindowKeyUpProc; // n4af 4.44.2
             end;
           InactiveRigCallingCQ := True;
           InactiveSwapRadio := True;
           if ExchangeWindowString = '' then // 4.52.1
              begin
              Switch := True;
              end;
             SwitchNext := True; // 4.52.3
          end;

           Delete(Message, 1, 1);
     end; // 1
  //ny4i to fix issue #9

  if pos('>', Message) > 0 then
     begin // 2
     if ActiveMode <> Digital then
        begin // 3
        RITClear;
        Delete(Message, pos('>', Message), 1);
        end;

     end; // 1

  case ActiveMode of
    FM, Phone:
      begin
        if Settings.Dvk.Enable then
           begin
           SendCrypticDVPString(Message)
           end
        else
          //               if ActiveDVKPort <> NoPort then
  //               SendDVKMessage(Message);
      end;

    CW:
      begin
        // 'ctrl-=' repeat-last-CW-message: bracket the send so AddStringToBuffer
        // records the actual expanded characters as LastCWMessage.
        BeginCWCapture;
        SendCrypticCWstring(Message);
        EndCWCapture;
      end;
    Digital:
      begin
        (* The same capture as CW (issue #463): EndCWCapture files it under
          LastDigitalMessage in Digital mode, so it never overwrites the CW
          repeat text.  MainUnit.RepeatLastCWMessage replays it and appends
          the end-of-message terminator, which is what reaches EndMessage. *)
        BeginCWCapture;
        SendCrypticCWString(Message);
        EndCWCapture;
        //        ProcessMMTTYMessage(TXM_CHAR, 10);

      end;

    //wli    Digital: SendCrypticDigitalString(message);
  end;
  tWaitForNextChar := False;
end;

function FunctionKeyMemoryText(aKey: AnsiChar; aMode: ModeType; aOpMode: OpModeType): AnsiString;
var
  TempMode: ModeType;
begin
  TempMode := aMode;
  if aMode = FM then
     begin
     TempMode := Phone;
     end;
  if aOpMode = CQOpMode then
     begin
     Result := GetCQMemoryString(TempMode, aKey); {KK1L: 6.73 Added mode}
     end
  else
     begin
     Result := GetEXMemoryString(TempMode, aKey); {KK1L: 6.73 Added mode}
     end;
end;

procedure SendFunctionKeyMessage(Key: AnsiChar; OpMode: OpModeType);

var

  QSONumberString: Str20;
  MessageKey: AnsiChar;
  Message: Str160;
  IncrementCounter: boolean;

begin


  begin
    (* Refused HERE as well as in SendCrypticMessage: everything between the two
      -- the swap flags, the flush of the CW going out, the CQ count -- belongs
      to a message that is sent. *)
    Message := FunctionKeyMemoryText(Key, ActiveMode, OpMode);
    if RefusedForTwoRadioMode(AnsiString(Message)) then
       begin
       Exit;
       end;
    SwitchNext := False;
    Switch := False;
    MessageKey := Key;

    //wli      if (ActiveMode = Phone) and (DVPEnable or (ActiveDVKPort <> NoPort)) then
    //wli         if (Key >= ControlF1) and (Key <= ControlF10) then MessageKey := CHR(Ord(Key) - 35);

    Switch := False; // n4af 4.44.7

    //{WLI}           FoundCommand (Message);

    if ActiveMode = Digital then
       begin
       logger.Trace('[Digital] function key #%d, op mode %d: message (%s)',
                    [Ord(MessageKey), Ord(OpMode), string(Message)]);
       end;

    if Message = '' then
       begin
       Exit; { Nothing left }
       end;
    {
        if (ActiveMode = Phone) and DVPEnable and DVPMessagePlaying then
        begin
          TimeOut := 0;

            //      DVPStopPlayback;

            //      repeat
            //        Wait(5);
            //        inc(TimeOut);
            //      until (not DVPMessagePlaying) or (TimeOut > 30);
        end;
    }
    InactiveRigCallingCQ := False;
    //    SetUpToSendOnActiveRadio;

    if ActiveMode = CW then
       begin
       //  Esc_Counter := 0; // 4.53.7 reset if function key pressed
       DisplayCodeSpeed {(CodeSpeed, CWEnabled, DVPOn, ActiveMode)};

       if Settings.Cw.AllMessagesChainable then
          begin
          if CWStillBeingSent then
             begin
             AddStringToBuffer(' ', CWToneNow);
             end;
          end
       (* A COMMAND MESSAGE NEVER FLUSHED: this tested for a Ctrl-D, which
         every <03>..<04> bookend carries and a {COMMAND} word does not
         (2026-11-20). The one predicate asks both, and the chain Ctrl-D. *)
       else if not MessageChainsOrCommands(AnsiString(Message)) then
          begin
          //          wkWaitForChainablemessage := True;
          // A new function-key message first stops whatever is still going out.
          //
          // This used to be skipped entirely when the active radio declared
          // rcCWFlushDisruptsTiming, which every Icom did -- ny4i Issue 145,
          // "Don't do this for Icom radios.  It messes up the times of CW
          // Messages."  The cost was measured on an IC-7100 (NY4I, 2026-08-04):
          // F9 pressed 1.05 s into an F1 message neither stopped it nor keyed
          // until it finished, because FlushCWBuffer never ran and so no StopCW
          // was ever sent.
          //
          // The skip predated the 2026-08-01 K3 fix in TCWKeyerCAT.Flush.  Until
          // then Flush fired a keyer abort before EVERY function-key message,
          // including with the radio sitting idle -- on a rate-limited CI-V send
          // queue that is exactly what would wreck message timing.  Flush now
          // aborts ONLY when CWByCAT_Sending is true, so the mechanism Issue 145
          // worked around was already gone at its source.
          //
          // BOTH HALVES BENCH-VERIFIED on the IC-7100 (NY4I, 2026-08-04):
          // interrupting works, and a plain F1 keys clean -- "the CW sent by the
          // Icom 7100 sounded 100% accurate".  rcCWFlushDisruptsTiming was
          // retired on that evidence.
          FlushCWBuffer;
          end;
       end
    else if ActiveMode = Digital then
       begin
       (* Issue #460 stage 6: the same chaining rule against the DIGITAL
         engine, never the CW keyer.  Chainable: a space between the message
         still going out and this one, as CW does.  Not chainable (and not a
         command message): the new message first stops the old one --
         engine.Abort, which runs no end-of-message job. *)
       if Settings.Cw.AllMessagesChainable then
          begin
          if DigitalMessageBusy then
             begin
             AddStringToBuffer(' ', CWToneNow);
             end;
          end
       else if not MessageChainsOrCommands(AnsiString(Message)) then
          begin
          if DigitalMessageBusy then
             begin
             ActiveDigitalEngine.Abort;
             end;
          end;
       end;

    IncrementCounter := SendCrypticMessage(Message);

    if (OpMode = CQOpMode) and (Key >= F1) and (Key <= F4) then
       begin

       if IncrementCounter then
         if Key = F1 then
            begin
            inc(tRestartInfo.riCQTotalCounter);
            tDisplayCQTotal;
            end;

       //     if BandMapEnable and BandMapDisplayCQ then  //n4af 4.46.3
       begin
         if ActiveRadioPtr^.LastDisplayedFreq <> 0 then
            begin
            Str(NextSerialToSend, QSONumberString);  // Issue #954
            //   BandMapCursorFrequency := ActiveRadioPtr^.LastDisplayedFreq;      // GAV Removed, not required
            tCreateAndAddNewSpot('CQ/ ' + QSONumberString, False, ActiveRadioPtr);
            LastCQFrequency := ActiveRadioPtr^.LastDisplayedFreq;
            LastCQMode := ActiveMode;
            end;

         {
        if ActiveRadio = RadioOne then
        begin
          if Radio1.LastDisplayedFreq <> 0 then
          begin
            Str(TotalContacts + 1, QSONumberString);
            BandMapCursorFrequency := Radio1.LastDisplayedFreq;
            tCreateAndAddNewSpot('CQ/ ' + QSONumberString, False, @Radio1);
            LastCQFrequency := Radio1.LastDisplayedFreq;
            LastCQMode := ActiveMode;
          end;
        end

        else // Radio two
          if Radio2.LastDisplayedFreq <> 0 then
          begin
            Str(TotalContacts + 1, QSONumberString);
            BandMapCursorFrequency := Frequency;
            tCreateAndAddNewSpot('CQ/ ' + QSONumberString, False, @Radio2);
            LastCQFrequency := Radio2.LastDisplayedFreq
              LastCQMode := ActiveMode;
          end;
           }
       end;

       //        if (ActiveMultiPort <> NoPort) and          ((MultiInfoMessage <> '') or K1EANetworkEnable) then          CreateAndSendCQMultiInfoMessage;
       end;
  end;
end;

procedure AddOnCQExchange;

var
  Name: Str20;
  StationSpeed: integer;

begin
  if K5KA.ModeEnabled then
     begin
     K5KA.State := KAMessageStarted;
     end;

  if ActiveMode in [Phone, FM] then
     begin
     if (Settings.Messages.CqExchangeSsbNameKnown <> '') and Settings.SayHi.Enable then
        begin
        Name := UpperCase(CD.GetName(RootCall(CallsignICameBackTo)));

        if (Name = '') or (Name = 'CLUB') then
          //        SendCrypticMessage(UTF8Encode(Settings.Messages.CqExchangeSsbNameKnown))
           begin
           SendCrypticMessage(UTF8Encode(Settings.Messages.CqExchangeSsb))
           end
        else
          //        SendCrypticMessage(UTF8Encode(Settings.Messages.CqExchangeSsb));
           begin
           SendCrypticMessage(UTF8Encode(Settings.Messages.CqExchangeSsbNameKnown));
           end;
        end
     else
        begin
        SendCrypticMessage(UTF8Encode(Settings.Messages.CqExchangeSsb));
        end;
     end
  else
     begin
     if Settings.Cw.SpeedFromDatabase then
        begin
        StationSpeed := CD.GetCodeSpeed(RootCall(CallsignICameBackTo));

        if StationSpeed > 0 then
           begin
           RememberCWSpeed := CodeSpeed;
           SetSpeed(StationSpeed);
           DisplayCodeSpeed {(CodeSpeed, CWEnabled, DVPOn, ActiveMode)};
           end;
        end;

     (* THE CW ARM IS ALSO DIGITAL'S (issue 464): OtherMessageToSend answers
       the Cw text in every mode but Digital, and the Digital text (the Cw
       one when that is empty) in Digital. *)
     if (OtherMessageToSend(omkCqExchangeNameKnown, ActiveMode) <> '') and Settings.SayHi.Enable then
        begin
        Name := UpperCase(CD.GetName(RootCall(CallsignICameBackTo)));
        if (Name = '') or (Name = 'CLUB') then
           begin
           SendCrypticMessage(UTF8Encode(OtherMessageToSend(omkCqExchange, ActiveMode)))
           end
            //Additional_CW_Message.ADD_Message:=Settings.Messages.CqExchangeCw
        else
           begin
           SendCrypticMessage(UTF8Encode(OtherMessageToSend(omkCqExchangeNameKnown, ActiveMode)));
           end;
        //Additional_CW_Message.ADD_Message:=Settings.Messages.CqExchangeCwNameKnown;
        end
     else
        begin
        SendCrypticMessage(UTF8Encode(OtherMessageToSend(omkCqExchange, ActiveMode)));
        //Additional_CW_Message.ADD_Message:=Settings.Messages.CqExchangeCw;
        end;

     //   ClearPTTForceOn;
     end;

  tExchangeWindowSetFocus;
  ExchangeHasBeenSent := True;
  SendSerialNumberChange(sntReserved);
end;

function Send73Message: boolean;
var
  s: string[20];
begin
  Result := True;
  s := '';
  if ReceivedData.Callsign <> CallsignICameBackTo then
     begin

     if ActiveMode in [Phone, FM] then
        begin
        s := UTF8Encode(Settings.Messages.CallOkNowSsb + ' ')
        end
     else
        begin
        s := UTF8Encode(OtherMessageToSend(omkCallOkNow, ActiveMode));
        end;
     //    CallsignICameBackTo := ReceivedData.Callsign;
     end;

  if SeventyThreeMessageSent or not Settings.Message.Enable then
     begin
     Exit;
     end;
  if BeSilent then
     begin
     Exit;
     end;

  if AutoQSLCount > 0 then
     begin
     dec(AutoQSLCount);
     if AutoQSLCount = 0 then
        begin
        if ActiveMode in [Phone, FM] then
           begin
           Result := SendCrypticMessage(UTF8Encode(s + Settings.Messages.QslSsb))
           end
        else
           begin
           Result := SendCrypticMessage(UTF8Encode(s + OtherMessageToSend(omkQsl, ActiveMode)));
           end;
        AutoQSLCount := Settings.Message.AutoQslInterval;
        end
     else
        begin
        if ActiveMode in [Phone, FM] then
           begin
           Result := SendCrypticMessage(UTF8Encode(s + Settings.Messages.QuickQslSsb))
           end
        else
           begin
           Result := SendCrypticMessage(UTF8Encode(s + OtherMessageToSend(omkQuickQsl, ActiveMode)));
           end;

        end
     end
  else

     begin
     if ActiveMode in [Phone, FM] then
        begin
        Result := SendCrypticMessage(UTF8Encode(s + Settings.Messages.QslSsb))
        end
     else
       if OnDeckCall <> '' then
          begin
          Result := SendCrypticMessage(UTF8Encode(s + OtherMessageToSend(omkQuickQsl, ActiveMode)))
          end
         else
            begin
            Result := SendCrypticMessage(UTF8Encode(s + OtherMessageToSend(omkQsl, ActiveMode)));
            end;
     end;


  SeventyThreeMessageSent := Result;
end;

function SendDigitalSPCall: boolean;
begin
   Result := SendCrypticMessage(UTF8Encode(
      DigitalSPCallMessage(string(GetEXMemoryString(Digital, F1)),
                           Settings.Message.DeEnable,
                           string(CallWindowString),
                           RovingCall(Settings.My.Call))));
end;

procedure SendPhoneSPCall;
var
   message: Str160;
begin
   message := ShortString(FunctionKeyMemoryText(F1, Phone, SearchAndPounceOpMode));
   if Settings.Dvk.Enable then
      begin
      SendCrypticMessage(message);
      Exit;
      end;
   if not RefusedForTwoRadioMode(AnsiString(message)) then
      begin
      FoundCommand(message);
      end;
end;

procedure SendCorrectCallIfNeeded;

begin
  if (ReceivedData.Callsign <> CallsignICameBackTo) and not BeSilent then
     begin
     if Settings.Message.Enable then
        begin
        SendCrypticMessage(UTF8Encode(OtherMessageToSend(omkCallOkNow, ActiveMode)));
        end;

     CallsignICameBackTo := ReceivedData.Callsign;
     end;
end;

procedure SwapRadios;
begin
  if not Settings.So2r.TwoRadioMode then
     begin
     (* Alt-R, or SWAPRADIOS in a message: the text is right for both. *)
     QuickDisplay(TC_ALTRCOMMANDDISABLED);
     //      Wait(3000); {KK1L: 6.71}
     Exit;
     end;
  SwapActiveRadio;
end;

procedure SwapActiveRadio;
begin
  DebugMsg('>>>>Entering SWAPRADIOS');
  TryKillAutoCQ;
  if ActiveMode = CW then
     begin
     FlushCWBufferAndClearPTT;
     end;

  //  LastDisplayedFreq[RadioOne] := 0; {KK1L: 6.73 Forces new display for highlight}
  //  LastDisplayedFreq[RadioTwo] := 0; {KK1L: 6.73 Forces new display for highlight}
  if IsCWByCATActive(InActiveRadioptr) then
    // ny4i Issue 145 - Noticed this so I fixed it. IsCWByCATActive checks if radioObject CWBYCAT is set plus if the radio model is capable of CWByCAT.
     begin
     ActiveRadioPtr^.StopSendingCW; // n4af 4.45.9
     end;
  // if InActiveRadioptr^.CWByCAT then ActiveRadioPtr^.StopSendingCW;
  InactiveRigCallingCQ := False;

  if ActiveRadio = RadioOne then
     begin
     EnableElement(mweRadioOne, False);
     EnableElement(Radio1.FreqElement, False);
     EnableElement(mweRadioTwo, True);
     EnableElement(Radio2.FreqElement, True);
     ActiveRadioPtr := @Radio2;
     InActiveRadioPtr := @Radio1;
     ActiveBand := Radio2.BandMemory {BandMemory[RadioTwo]};
     ActiveMode := Radio2.ModeMemory {ModeMemory[RadioTwo]};
     //   ActiveKeyerPort := Radio2.tKeyerPort;
     //   tActiveKeyerHandle := Radio2.tKeyerPortHandle;
     ActiveRadio := RadioTwo;
     InactiveRadio := RadioOne;
     CodeSpeed := Radio2.SpeedMemory;
     //SetSpeed(CodeSpeed); // ny4i Issue 153 This is done in SetUpToSendOnActiveRadio so no need to do it here.
     DisplayCodeSpeed {(CodeSpeed, CWEnabled, DVPOn, ActiveMode)};
     end
  else
     begin
     EnableElement(mweRadioOne, True);
     EnableElement(Radio1.FreqElement, True);
     EnableElement(mweRadioTwo, False);
     EnableElement(Radio2.FreqElement, False);
     ActiveRadioPtr := @Radio1;
     InActiveRadioPtr := @Radio2;
     ActiveBand := Radio1.BandMemory {BandMemory[RadioOne]};
     ActiveMode := Radio1.ModeMemory {ModeMemory[RadioOne]};
     ActiveRadio := RadioOne;
     InactiveRadio := RadioTwo; {KK1L: 6.73}
     CodeSpeed := Radio1.SpeedMemory; {KK1L: 6.73}
     DisplayCodeSpeed {(CodeSpeed, CWEnabled, DVPOn, ActiveMode)};
     end;

//  ClearRadioStatus(ActiveRadioPtr); //n4af 4.71.3
  ShowInformation; // n4af 04.40.02

  SetUpToSendOnActiveRadio; // 4.62.1  issue 278 remove 4.54.2 comment on this line
  DisplayRadio(ActiveRadio);
  NoteTransmitChanged;
  (* A new active radio may key by another method (CW-by-CAT is per radio,
    and the CPU keyer drives the active radio's line). *)
  NoteKeyingMayHaveChanged;
  DisplayBandMode(ActiveBand, ActiveMode, False);
  (* The other radio may be in another mode, and only CW sends by itself. *)
  DisplayAutoSendCharacterCount;
  UpdateTotals2;
  // THE ACTIVE-RADIO TINT.  These were two InvalidateRects, which worked
  // because the panels were dialogs and repainting re-ran WM_CTLCOLORDLG.  The
  // panels are LCL forms now and the tint is a property, so the form is asked
  // to recompute it instead.
  RadioPanelsRefreshActive;

  wkSetKeyerOutput(ActiveRadioPtr);
  if YCCCSwitchingWanted then
     begin
     YCCCSetActiveRadio(Integer(ActiveRadio)); { RadioOne=1, RadioTwo=2 }
     if Settings.Yccc.So2rEnable and (not ycccActive) then
        begin
        QuickDisplayError(SYCCCSwapNotSwitched);
        end;
     end;

  if Settings.Contest.QsoNumberByBand then
     begin
     DisplayNextQSONumber;
     end;

  if Settings.Mult.ByBand then
     begin
     VisibleLog.ShowRemainingMultipliers;
     VisibleLog.DisplayGridMap(ActiveBand, ActiveMode);
     end;

  SetBandMapBandMode(ActiveBand, ActiveMode, 'logsubs1');
  VisibleDupeSheetChanged := True;
  ShowInformation; // n4af 4.40.2
  ActiveRadioPtr.active := true;
  InactiveRadioPtr.active := false;
  DebugMsg('<<<<Exiting  SWAPRADIOS');
end;

procedure ExchangeRadios; {KK1L: 6.71}
{KK1L: 6.71 This proc exchanges the band/mode/freq of the radios keeping the same one active }
{ The original purpose was to make it easy to find a new run freq on the second radio }
{ (presumably not on the best antenna system) and swap it to the primary antenna setup.}

begin

  { Needs to be put back }
end;



procedure RememberFrequency;

var
  Band: BandType;
  Mode: ModeType;
  Freq: longint;
begin
  // READ ONCE.  This used to read ActiveRadioPtr.FilteredStatus.Freq twice --
  // once to work out which band it is on, once to store it -- with the polling
  // thread free to update the radio in between.  A QSY landing in that gap
  // passes the band gate on the OLD frequency and then writes the NEW one into
  // that band's memory, so the operator's 20m memory quietly acquires a 40m
  // frequency and the next band change tunes somewhere wrong.
  //
  // Note this is not a torn read and does not need a snapshot: a single
  // aligned 32-bit read is atomic.  The defect was reading the same field
  // twice and assuming the two answers agreed.
  Freq := ActiveRadioPtr.FilteredStatus.Freq;

  CalculateBandMode(Freq, Band, Mode);
  Mode := ActiveMode;
  if (Band = ActiveBand) and (Mode in [CW..Phone]) then
     begin
     FreqMemory[ActiveBand, ActiveMode] := Freq;
     end;

end;

procedure CheckTwoRadioState(Action: TwoRadioAction);

var
//  Key: Char;
  TimeOut: Byte;

begin
  if not Settings.So2r.TwoRadioMode then
     begin
     TwoRadioState := TwoRadiosDisabled;
     Exit;
     end;

  case TwoRadioState of

    Idle:
      if Action = CallPutUp then
         begin
         TwoRadioState := CallReady;
         ExchangeHasBeenSent := False;
         end;

    // There is a callsign displayed and if someone presses the space
    // bar, we want to call that station NOW!

    CallReady:
      case Action of
        SpaceBarPressed:
          begin
            {kk1l                   IF (ActiveMode = CW) AND CWStillBeingSent THEN
                                    FlushCWBufferAndClearPTT;
            }

            if (OpMode = CQOpMode) then //KK1L: 6.73
               begin
               CalledFromCQMode := True
               end
            else
               begin
               CalledFromCQMode := False;
               end;
                // KK1L: 6.73 NOTE TRUE disables special called from SAPMode

            SwapRadios; // Changes active band/mode and display

            //InactiveRigCallingCQ := False;

            if ActiveMode = CW then
               begin
               if Settings.Message.DeEnable then
                  begin
                  SendStringAndStop(DEPlusMyCall)
                  end
               else
                  begin
                  SendStringAndStop(UTF8Encode(Settings.My.Call));
                  end;
               end
            else if ActiveMode = Digital then
               begin
               SendStringAndStop(UTF8Encode(CallWindowString + ' DE ' + Settings.My.Call + ' KK '))
               end
            else if (not Settings.Dvk.Enable) and (ActiveDVKPort <> NoPort) then
               begin
               SendDVKMessage(GetEXMemoryString(ActiveMode, F1));
               end
            else
               begin
               SendPhoneSPCall;
               end;
                //KK1L: 6.73 Added mode to GetEXMemoryString

            TwoRadioState := StationCalled;

            //                     If during the time we are calling an ESCAPE key
            //                      is pressed, we will abort sending Settings.My.Call on the
            //                      inactive radio and go back to CQing on the Active
            //                      Radio

            //KK1L: 6.71 Added DoingDVK so DVKDelay is used too!
            if Settings.Dvk.Enable or (ActiveMode = CW) or (ActiveDVKPort <> NoPort) then
               begin

               //Now launch a CQ on the "inactive" rig (which was
               //the one we were CQing on.

               //KK1L: 6.73 Added CalledFromCQMode
               //KK1L: 6.73 Added mode to GetCQMemoryString
             if (GetCQMemoryString(InActiveRadioPtr.ModeMemory, AltF3) <> '')
               and (CalledFromCQMode) then
                begin
                {KK1L: 6.73 Added mode to GetCQMemoryString}
                SendCrypticMessage(ControlA +
                  GetCQMemoryString(InActiveRadioPtr.ModeMemory, AltF3));

                //                            IF DVPEnable AND (ActiveMode = Phone) AND DVPActive THEN
                //                            KK1L: 6.73 Need to check mode of the inactive radio!!
                if Settings.Dvk.Enable and (InActiveRadioPtr.ModeMemory = Phone) and
                  DVPActive then
                   begin
                   //                TimeOut := 0;

                   end;
                end;

               end;

            Exit;
          end;
      end;

    //We have called a station on the second rig.  We were sending a CQ
    //on the inactive radio using the ControlA feature which means that
    //InactiveRigSendingCW is TRUE.

    StationCalled:
      case Action of
        SpaceBarPressed, // Need to call the station again
        F1Pressed:
          begin
            InactiveRigCallingCQ := False;

            if ActiveMode = CW then
               begin

               if (ActiveMode = CW) and Settings.Message.DeEnable then
                  begin
                  SendStringAndStop(DEPlusMyCall)
                  end
               else
                  begin
                  SendStringAndStop(UTF8Encode(Settings.My.Call));
                  end;
               end
            else
               begin
               if Settings.Dvk.Enable and DVPMessagePlaying then
                  begin
                  TimeOut := 0;

                  DVPStopPlayback;

                  repeat
                    Sleep(5);
                    inc(TimeOut);
                  until (not DVPMessagePlaying) or (TimeOut > 50);
                  end;

               if (ActiveMode in [Phone, FM]) and
                  (Settings.Dvk.Enable or (ActiveDVKPort = NoPort)) then
                  begin
                  SendPhoneSPCall;
                  end;

               if ActiveDVKPort <> NoPort then
                 //SendDVKMessage (GetEXMemoryString (F2)); //KK1L: 6.71 removed
 //KK1L: 6.73 Added mode to GetEXMemoryString
                  begin
                  SendDVKMessage(GetEXMemoryString(ActiveMode, F1));
                  end;
                   //KK1L: 6.71 added to be consistent!

               end;

            //KK1L: 6.71 Added DoingDVK so DVKDelay is used too!
            if (ActiveMode = CW) or Settings.Dvk.Enable or (ActiveDVKPort <> NoPort) then
               begin

               if (GetCQMemoryString(InActiveRadioPtr.ModeMemory, AltF3) <> '')
                 and (CalledFromCQMode) then
                  begin

                  SendCrypticMessage(ControlA +
                    GetCQMemoryString(InActiveRadioPtr.ModeMemory, AltF3));

                  if (ActiveMode = Phone) and DVPActive then
                     begin
                     TimeOut := 0;

                     repeat
                       Sleep(5);
                       inc(TimeOut)
                     until DVPMessagePlaying or (TimeOut > 30);
                     end;
                  end;
               end;

            Exit;
          end;

        F2Pressed:
          begin
            (* DIGITAL IS A CW-STYLE KEYBOARD SEND (issue 464): it sent the
              Ssb text -- a .WAV name -- from this arm before. *)
            if ActiveMode in [CW, Digital] then
               begin
               if ExchangeHasBeenSent and (OtherMessageToSend(omkRepeatSpExchange, ActiveMode) <> '') then
                  begin
                  SendCrypticMessage(UTF8Encode(OtherMessageToSend(omkRepeatSpExchange, ActiveMode)))
                  end
               else
                  begin
                  SendCrypticMessage(UTF8Encode(OtherMessageToSend(omkSpExchange, ActiveMode)))
                  end;
               end
            else if ExchangeHasBeenSent and (Settings.Messages.RepeatSpExchangeSsb
              <> '') then
               begin
               SendCrypticMessage(UTF8Encode(Settings.Messages.RepeatSpExchangeSsb))
               end
            else
               begin
               SendCrypticMessage(UTF8Encode(Settings.Messages.SpExchangeSsb));
               end;

            ExchangeHasBeenSent := True;
            TwoRadioState := SendingExchange;
          end;

        ReturnPressed:
          begin
            if not (ExchangeHasBeenSent or BeSilent) then
               begin
               SetUpToSendOnInactiveRadio;

               if ActiveMode in [CW, Digital] then
                  begin
                  SendCrypticMessage(UTF8Encode(OtherMessageToSend(omkSpExchange, ActiveMode)))
                  end
               else
                  begin
                  SendCrypticMessage(UTF8Encode(Settings.Messages.SpExchangeSsb));
                  end;
               end;

            ExchangeHasBeenSent := True;
            TwoRadioState := SendingExchange;
          end;

        EscapePressed:
          begin
            SwapRadios;

            TwoRadioState := CallReady;
          end;

        FootSwitchWasPressed:
          SetUpToSendOnActiveRadio;
      end;

    SendingExchange:
      if Action = ContactDone then
         begin
         K5KA.AltDString := '';

         if ActiveMode = Phone then
            begin
            Sleep(50);
            end;

         SwapRadios;
         SetOpMode(CQOpMode);
         if (ControlBMemory = '') and (OnDeckCall = '') and (CalledFromCQMode)
           then
            begin
            SendCrypticMessage(GetCQMemoryString(ActiveMode, F1));
            end;

         if Settings.Dvk.Enable and (ActiveMode = Phone) and DVPActive then
            begin
            //          TimeOut := 0;

            end;

         TwoRadioState := Idle;
         end;
  end;

end;

procedure DualingCQs;

begin
  if not Settings.So2r.TwoRadioMode then
     begin
     Exit;
     end;

  {KK1L: 6.73 Added mode to GetCQMemoryString}
  if GetCQMemoryString(ActiveMode, AltF1) = '' then
     begin
     QuickDisplay(TC_NOCQMESPROGRAMMEDINTOCQMEMORYALTF1);
     Exit;
     end;

  SwapRadios;

  repeat
    SendFunctionKeyMessage(AltF1, CQOpMode);

    //{WLI}        REPEAT
    //{WLI}            UpdateTimeAndRateDisplays (True, True);
    //{WLI}            Packet.CheckPacket;
    //{WLI}        UNTIL (KeyPressed) OR NOT CWStillBeingSent;


    SwapRadios;
  until False;
end;

end.
