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
unit LogSend;
{$I ..\tr4w.inc}

{$IMPORTEDDATA OFF}
interface

uses
  uConfigValues,   // Config -- migrated settings
  TF,
utils_text,
  Tree,
  uCallSignRoutines,
  VC,
  LogWind,
  LogDupe,
  LogStuff,
  ZoneCont,
  //Country9,
  LogEdit,
  LogCW,
  LOGDVP,
  LogDom, {Printer,}
  LogK1EA,
//  Help,
  LogGrid, {Crt,}
  LogSCP,
  BeepUnit,
  uWinKey,
  SysUtils
  ,
  uTR4WStrings,
  uSettingsModel;   // Settings.Cw.SendCompleteFourLetterCall; TR4WSettings for SerialNumberText

procedure SendCrypticDVPString(SendString: ShortString);
procedure SendCrypticCWString(SendString: Str160);
procedure SendDVKMessage(Message: Str20);

(* THE SERIAL NUMBER AS A MESSAGE SENDS IT -- the '#' arm's padding and cut
  numbers, lifted out of SendCrypticCWString (issue 460, stage 3) so a test
  can ask it without a keyer.

  In Digital mode the DIGITAL options decide (Settings.Digital.CutNumbers and
  LeadingZeroCharacter, NY4I: defaults off and '0'); in every other mode the
  CW ones do, exactly as before. The pad WIDTH (Cw.LeadingZeros) and the digit
  map of a cut number (Cw.Short0/1/2/9) are shared: there are no digital
  copies of those. *)
function SerialNumberText(aQSONumber: integer; aMode: ModeType;
                          aSettings: TR4WSettings): Str80;

implementation

uses uTelnet,
  uHeadphoneLatch,   (* NoteMessageStarting *)
  LogRadio,          (* ActiveRadioPtr *)
  MainUnit, uAppLogger,
  FCONTEST,         // SentMyState -- the state sent, design 7.11 (M9a)
  uRoverState,      // RovingCall -- {ROVERCALL}, issues 133 and 87
  uMessageText,     // MessageWordAt -- the brace words (2026-11-20)
  PostUnit,         // SessionSentExchangeMessageText, StationWordText (issue 577)
  uAppStrings,      // SMessageNameNotSentSayHiOff
  uNet;             // ExpandNetPassWords -- {PASS B} and friends (issue 71)

function SerialNumberText(aQSONumber: integer; aMode: ModeType;
                          aSettings: TR4WSettings): Str80;
var
   padCharacter: AnsiChar;
   cutNumbers: boolean;
   CharPointer: integer;
begin
   if aMode = Digital then
      begin
      padCharacter := aSettings.Digital.LeadingZeroCharacter;
      cutNumbers   := aSettings.Digital.CutNumbers;
      end
   else
      begin
      padCharacter := aSettings.Cw.LeadingZeroCharacter;
      cutNumbers   := aSettings.Cw.ShortIntegers;
      end;

   Result := QSONumberString(aQSONumber);

   while aSettings.Cw.LeadingZeros > length(Result) do
      begin
      Result := padCharacter + Result;
      end;

   if cutNumbers then
      begin
      for CharPointer := 1 to length(Result) do
         begin
         if Result[CharPointer] = '0' then
            begin
            Result[CharPointer] := aSettings.Cw.Short0;
            end;
         if Result[CharPointer] = '1' then
            begin
            Result[CharPointer] := aSettings.Cw.Short1;
            end;
         if Result[CharPointer] = '2' then
            begin
            Result[CharPointer] := aSettings.Cw.Short2;
            end;
         if Result[CharPointer] = '9' then
            begin
            Result[CharPointer] := aSettings.Cw.Short9;
            end;
         end;
      end;
end;

procedure SendCrypticDVPString(SendString: ShortString);

var
  FileName                              : ShortString;
  QSONumber                             : integer;
begin
  if (not Settings.Dvk.Enable) or (not CWEnabled) then Exit;
//  if not DVPEnabled then Exit;

  while SendString <> '' do
     begin

     FileName := RemoveFirstString(SendString);
     GetRidOfPrecedingSpaces(FileName);
     if DVPMessagesArrayIndex = DVPArraySize then Exit;
     if FileName = '#' then
        begin
        QSONumber := NextSerialToSend;  // Issue #954
        if Settings.Operating.AutoQsoNumberDecrement then
          if (ActiveMainWindow = awCallWindow)
          //if tr4w_CallWindowActive
          and (CallWindowString = '') and (ExchangeWindowString = '') then dec(QSONumber);
        FileName := IntToStr(QSONumber);
        end;

     if FileName = '@' then
       if CallWindowString <> '' then
          begin
          FileName := CallWindowString;
          end;

     if (StringHas(FileName, '.WAV')) or Settings.Dvk.UseRecordedSigns then
        begin
        DVPMessagesArray[DVPMessagesArrayIndex] := FileName;
        inc(DVPMessagesArrayIndex);
        if not ThreadStarted(DVPThreadID) then
           begin
           DVPOn := True;
           tExitFromDVPThread := False;
           DisplayCodeSpeed;
           logger.Debug('Calling tCreateThread from LogSend');
           tCreateThread(tDVPPlayThreadproc, DVPThreadID);
           NoteMessageStarting(ActiveRadioPtr);
           logger.Debug('Created DVP thread with threadid of %u',[PtrUInt(DVPThreadID)] );
           end;
        end;

     end;

end;

(* A WORD OF OURS WITH NOTHING TO SEND (issue 577): said on the notice line,
  never left out in silence. The rest of the message goes out. *)
procedure NoteEmptyWord(const aWord: string);
begin
  QuickDisplayError(UnicodeFormat(SMessageWordHasNoValue, [aWord]));
end;

(* A '$' OR '%' MET WITH SAY HI OFF (2026-12-03): the name is not keyed, and
  the operator is told on the notice line -- once per message, however many
  of them it holds. A notice, not a dialog: the message is going out and the
  focus stays where it is. *)
procedure NoteNameSkippedSayHiOff(var aShown: boolean);
begin
  if Settings.SayHi.Enable then
     begin
     Exit;
     end;
  if aShown then
     begin
     Exit;
     end;
  aShown := True;
  QuickDisplay(SMessageNameNotSentSayHiOff);
end;

(* {EXCHANGE} WRITTEN OUT as the contest states it, before anything is keyed:
  the serial is then the '#' the loop has always keyed (issue 577). *)
procedure ExpandExchangeWord(var aMessage: Str160);
var
  expanded: AnsiString;
  exchange: string;
begin
  if Pos('{' + MESSAGE_TOKEN_EXCHANGE + '}', AnsiUpperCase(AnsiString(aMessage))) = 0 then
     begin
     Exit;
     end;
  exchange := SessionSentExchangeMessageText(ActiveMode, ActiveBand);
  if exchange = '' then
     begin
     NoteEmptyWord(MESSAGE_TOKEN_EXCHANGE);
     end;
  expanded := ExpandMessageToken(AnsiString(aMessage), MESSAGE_TOKEN_EXCHANGE, UTF8Encode(exchange));
  if Length(expanded) > MESSAGE_SENT_MAX_BYTES then
     begin
     logger.Warn('[LogSend] The message is too long with its exchange written out, and its end is not sent: %s', [expanded]);
     end;
  aMessage := Str160(expanded);
end;

procedure SendCrypticCWString(SendString: Str160);

{ Control-A will put the message out on the InactiveRadio and set the flag
  InactiveRadioSendingCW.  It does not change the ActiveRadio any more.

  If you decide to answer someone who responds to CW on the inactive radio,
  you will want to call SwapRadios.  This will now make Control-A messages
  be sent on the new inactive radio (which is probably what you want).   }

var
  NumberCharsBeingSent, CharacterCount, QSONumber: integer;
  Result, Offset                 : integer;
  Key                                   : Char;
  SendChar, TempChar                    : AnsiChar;
  CommandMode, WarningSounded           : boolean;
  TempCall                              : CallString;
  TempString                            : Str80;
  i                                     : integer;
  NameSkippedNoticeShown                : boolean;
  WordName, WordArgument                : AnsiString;
  WordHasArgument                       : boolean;
  WordLength                            : integer;
  StationWord, PassedOn                 : string;
  PassesOn                              : boolean;

begin
// For CQ TEST NY4I , this sends the C, then the Q, then T, then E, then S, then T, then NY4I

// Why doesn't it send the whole thing.  I know..it is because it processed each character. The call is a single character  (\)
// So, it's more efficient to use \ than NY4I
// I wonder if this could be improved to buffer the characters? // 4.44.5

  // Issue #1040: key CW only when this is genuinely a CW send (CW mode with CW
  // enabled) OR an MMTTY/RTTY send (Settings.Contest.DigitalModeEnable=True -> we want to drive
  // MMTTY).  Any other state -- notably Digital mode with Settings.Contest.DigitalModeEnable=
  // False (e.g. FT8 via WSJT-X, where the external app transmits) -- must NOT
  // key CW when a call is typed / DE / exchange / a function key fires.
  // Settings.Contest.DigitalModeEnable is what makes Digital a real (RTTY) mode here (see the
  // mode-cycle in LOGSUBS2 and the DIG status text in JCtrl1).
  if not (((ActiveMode = CW) and CWEnabled) or
          Settings.Contest.DigitalModeEnable)                then
     begin
     if (ActiveMode = CW) and (not CWEnabled) then
        begin
        logger.warn('Attempting SendCrypticCWString with CWEnabled = false');
        end;
     if ActiveMode = Digital then
        begin
        logger.Warn('[Digital] message not sent: DIGITAL MODE ENABLE is off for this contest');
        end;
     Exit;
     end;
  if length(SendString) = 0 then
     begin
     Exit;
     end;
  (* THE NETWORK PASS WORDS ({PASS B}, {PASS 14000}, {LASTPASSEDFREQ}) are
    filled in BEFORE anything is keyed, from the stations the link holds
    (issue 71). A word that cannot be (a station that is not on the network)
    refuses the WHOLE message: the operator is told and nothing is sent, never
    "PLS QSY" with the frequency missing. A message without one is untouched. *)
  if not ExpandNetPassWords(SendString) then
     begin
     Exit;
     end;
  ExpandExchangeWord(SendString);
  if SendString = '' then
     begin
     Exit;
     end;
  //SetSpeed(DisplayedCodeSpeed); //ny4i This seems superflous. The speed should be set already


  //SetPTT;

  NumberCharsBeingSent := 0;
  NameSkippedNoticeShown := False;

  CommandMode := False;
  DebugMsg('CrypticCWString = [' + SendString + ']');
  //    FOR CharacterCount := 1 TO Length (SendString) DO
  CharacterCount := 1;
  repeat
    begin
       SendChar := SendString[CharacterCount];
      if CommandMode then
         begin
         case SendChar of
           '@':
             if StringHas(CallWindowString, '?') then
                begin
                AddStringToBuffer(' ' + CallWindowString, CWToneNow);
                end;

         else AddStringToBuffer(ControlLeftBracket + SendChar, CWToneNow);
         end;
         CommandMode := False;
         Continue;
         end;

       case SendChar of
            '+':
            begin                              // n4af 4.53.2
              if PrevNr = '' then
                 begin
                 PrevNr := '000';
                 end;
        //       while length(PrevNr) < 3  do
        //       PrevNr := '0' + PrevNr;
               AddStringToBuffer(PrevNr,CWToneNow);
            end;                                    // end 4.52.

        '#':
          begin
            QSONumber := NextSerialToSend;  // Issue #954

            if Settings.Operating.AutoQsoNumberDecrement then
              //              if (ActiveWindow = CallWindow) and
//              if tr4w_CallWindowActive and
              if (ActiveMainWindow = awCallWindow) and
                (CallWindowString = '') and (ExchangeWindowString = '') then
                 begin
                 dec(QSONumber);
                 end;

            if length(SendString) >= CharacterCount + 2 then
               begin
               TempChar := SendString[CharacterCount + 1];

               if TempChar = '+' then
                  begin
                  TempChar := SendString[CharacterCount + 2];
                  ValChecked(TempChar, Offset, Result);
                  if Result = 0 then
                     begin
                     QSONumber := QSONumber + Offset;
                     CharacterCount := CharacterCount + 2;
                     end;
                  end;

               if TempChar = '-' then
                  begin
                  TempChar := SendString[CharacterCount + 2];
                  ValChecked(TempChar, Offset, Result);
                  if Result = 0 then
                     begin
                     QSONumber := QSONumber - Offset;
                     CharacterCount := CharacterCount + 2;
                     end;
                  end;
               end;

            TempString := SerialNumberText(QSONumber, ActiveMode, Settings);

            AddStringToBuffer(TempString, CWToneNow);
          end;

        '_': AddStringToBuffer(' ', CWToneNow);

        ControlD:
          if CWStillBeingSent then
             begin
             AddStringToBuffer(' ', CWToneNow);
             end;

        ',':      // n4af 4.56.7
        begin
         TempString := copy(gettimestring,1,2) + copy(gettimestring,4,2);
         STString := TempString;     
         AddStringToBuffer(TempString , CWToneNow);
        end;

             '.':
             if StString <> '' then
                begin
                AddStringToBuffer(STString, CWToneNow);     // n4af 04.35.2
                end;

        '*':
          begin //KK1L: 6.72 New character to send Alt-D dupe checked call or call in call window
            if (DupeInfoCall <> '') and (DupeInfoCall <> EscapeKey) then
               begin
               AddStringToBuffer(DupeInfoCall, CWToneNow)
               end
            else
               begin
               if Settings.CallWindow.CallsignUpdateEnable then
                  begin
                  TempString := GetCorrectedCallFromExchangeString(ExchangeWindowString);

                  if TempString <> '' then
                     begin
                     CallWindowString := TempString;
                     CallsignICameBackTo := TempString;
                     end;
                  end;

               if CallWindowString <> '' then
                  begin
                  AddStringToBuffer(CallWindowString, CWToneNow);
                  end;
               end;
          end;

        '@':
          begin
            if Settings.CallWindow.CallsignUpdateEnable then
               begin
               TempString := ExchangeWindowString;
               TempString := GetCorrectedCallFromExchangeString(TempString);

               if TempString <> '' then
                  begin
                  CallWindowString := TempString;
                  CallsignICameBackTo := TempString;
                  end;
               end;

            if CallWindowString <> '' then
               begin
               AddStringToBuffer(CallWindowString, CWToneNow);
               end;
          end;

        (* THE NAME: the one typed in the exchange window, else the name
          database's (LogStuff.SayHello / SayName, 2026-12-03). With SAY HI
          off nothing of it is keyed, as before, and the operator is told
          once per message on the notice line -- no dialog, no focus change.
          Over the rate cutoff it is skipped in silence, as before. *)
        '$':
          if Settings.SayHi.Enable and (Rate < Settings.SayHi.RateCutoff) then
             begin
             SayHello(CallWindowString);
             end
          else
             begin
             NoteNameSkippedSayHiOff(NameSkippedNoticeShown);
             end;
        '%':
          if Settings.SayHi.Enable and (Rate < Settings.SayHi.RateCutoff) then
             begin
             SayName(CallWindowString);
             end
          else
             begin
             NoteNameSkippedSayHiOff(NameSkippedNoticeShown);
             end;

        ':':
          begin
            RITEnable := False;
            ProcessMenu(menu_ctrl_sendkeyboardinput);
            RITEnable := True;
          end;
  
        (* The greeting goes with the name or not at all (NY4I, 2026-12-10),
          so it is gated as '%' is. *)
        '~':
          if Settings.SayHi.Enable and (Rate < Settings.SayHi.RateCutoff) then
             begin
             SendSalutation(CallWindowString);
             end
          else
             begin
             NoteNameSkippedSayHiOff(NameSkippedNoticeShown);
             end;
        (* MY CALL, THE PLAIN SETTING -- ALWAYS (NY4I, 2026-11-20). It never
          carries the rover's places; a message that should sign NY4I/KOH while
          roving says {ROVERCALL} (the '{' arm below). Issues 133 and 87 had
          made '\' the roving call; that is undone. *)
        '\': AddStringToBuffer(UTF8Encode(Settings.My.Call), CWToneNow);
        (* The state SENT in this contest, not MY STATE -- design 7.11 (M9a);
          while roving, where the rover is now (NY4I 2026-10-23: "&" keys
          whatever ROVER selected). *)
        '&': AddStringToBuffer(UTF8Encode(SentPlaceNow), CWToneNow);

        '|':
          begin
            TempString := ExchangeWindowName;
            if TempString <> '' then
               begin
               AddStringToBuffer(TempString + ' ', CWToneNow);
               end;
          end;

        '[':
          begin
            WarningSounded := False;

            //            QuickDisplay('WAITING FOR YOU ENTER STRENGTH OF RST (Single digit)!!');
            //            AddStringToBuffer('5', CWToneNow);
            if Settings.So2r.WaitForStrength and Settings.So2r.TwoRadioMode then
               begin
               i := QuickEditInteger(TC_WAITINGFORYOUENTERSTRENGTHOFRST, 1)
               end
            else
               begin
               i := 9;
               end;



            if i = -1 then
               begin
               FlushCWBufferAndClearPTT;
               Exit;
               end;

            Key := IntToStr(i)[1];
            if i = 9 then
               begin
               AddStringToBuffer('5NN', CWToneNow)
               end
            else
               begin
               AddStringToBuffer('5' + Key + 'N', CWToneNow);
               end;
            ReceivedData.RSTSent := 509 + i * 10;

            LastRSTSent := ReceivedData.RSTSent;
          end;

        ']': AddStringToBuffer(IntToStr(LastRSTSent), CWToneNow);

        (* A BRACE WORD, read whole (uMessageText.MessageWordAt -- the one
          grammar, 2026-11-20). The TOKENS key in place: {ROVERCALL} is the
          call on the air (NY4I/KOH while roving, the plain call otherwise),
          {ROVERQTH} the place sent now, so 599 {ROVERQTH} keys 599 KOH;
          {MY_DXCC_PREFIX} the station's own prefix, so 5NN {MY_DXCC_PREFIX}
          keys 5NN DL (issue 481); {MY_STATE}, {MY_CLASS} and the others our own
          value (issue 577). {EXCHANGE} was written out before the loop.
          FoundCommand has already run and taken out every command and
          unknown word; one that reaches here anyway is skipped, NEVER keyed
          as its letters. A '{' that starts no word keys the worked call, as
          it always has. *)
        '{':
          begin
          case MessageWordAt(AnsiString(SendString), CharacterCount, WordName,
                             WordArgument, WordHasArgument, WordLength) of
            mwToken:
              begin
              if WordName = MESSAGE_TOKEN_ROVERCALL then
                 begin
                 AddStringToBuffer(UTF8Encode(RovingCall(Settings.My.Call)), CWToneNow);
                 end
              else
                 if WordName = MESSAGE_TOKEN_ROVERQTH then
                    begin
                    AddStringToBuffer(UTF8Encode(SentPlaceNow), CWToneNow);
                    end
                 else
                    if WordName = MESSAGE_TOKEN_MY_DXCC_PREFIX then
                       begin
                       AddStringToBuffer(UTF8Encode(MyDXCCPrefix), CWToneNow);
                       end
                    else
                       if Copy(WordName, 1, 3) = 'MY_' then
                          begin
                          StationWord := StationWordText(string(WordName));
                          if StationWord = '' then
                             begin
                             NoteEmptyWord(string(WordName));
                             end;
                          AddStringToBuffer(UTF8Encode(StationWord), CWToneNow);
                          end;
              (* A pass word was filled in before the loop (ExpandNetPassWords);
                one that reaches here is skipped, never keyed as letters. *)
              CharacterCount := CharacterCount + WordLength - 1;
              end;

            mwCommand, mwRadio, mwUnknown:
              begin
              CharacterCount := CharacterCount + WordLength - 1;
              end;
          else
            begin
            AddStringToBuffer(ReceivedData.Callsign, CWToneNow);
            end;
          end;
          end;

        '}':
          if StringHas(ReceivedData.Callsign, '/') or
            ((length(ReceivedData.Callsign) = 4) and Settings.Cw.SendCompleteFourLetterCall) or
            StringHas(CallsignICameBackTo, '/') then
             begin
             AddStringToBuffer(ReceivedData.Callsign, CWToneNow)
             end
          else
            if GetPrefix(ReceivedData.Callsign) =
              GetPrefix(CallsignICameBackTo) then
               begin
               TempString := GetSuffix(ReceivedData.Callsign);
               if length(TempString) = 1 then
                  begin
                  TempString := Copy(ReceivedData.Callsign, length(ReceivedData.Callsign) - 1, 2);
                  end;
               AddStringToBuffer(TempString, CWToneNow);
               end
            else
              if GetSuffix(ReceivedData.Callsign) =
                GetSuffix(CallsignICameBackTo) then
                 begin
                 AddStringToBuffer(GetPrefix(ReceivedData.Callsign), CWToneNow)
                 end
              else
                 begin
                 AddStringToBuffer(ReceivedData.Callsign, CWToneNow);
                 end;

        ')': AddStringToBuffer(VisibleLog.LastEntry(False, letCallsign), CWToneNow);

        '(':
          begin
          PassedOn := SessionQTHPassedOn(PassesOn);
          if PassesOn then
             begin
             (* The RSGB RoLo: the contest says what it passes on. *)
             AddStringToBuffer(UTF8Encode(PassedOn), CWToneNow);
             end
          else if TotalContacts = 0 then
             begin
             if Settings.My.ResolvedName <> '' then
                begin
                AddStringToBuffer(UTF8Encode(Settings.My.ResolvedName), CWToneNow)
                end
             else
                begin
                (* UTF8Encode, not a bare pass. AddStringToBuffer takes a
                  Str160 and the CW buffer is a byte transport; a UTF-16
                  string handed straight to it is a NARROWING conversion the
                  build counts, while an AnsiString-family value assigned to
                  a ShortString is not one. A postal code is ASCII, so the
                  bytes are the same either way. *)
                AddStringToBuffer(UTF8Encode(Settings.My.ResolvedPostalCode),
                                  CWToneNow);
                end;
             end
          else
             begin

             AddStringToBuffer(VisibleLog.LastEntry(False, letQTHString), CWToneNow);

             end;
          end;

        // The newest QSO's name (1 back from the end; it was row 4 of ROW COUNT).
        ControlW: AddStringToBuffer(VisibleLog.LastName(1), CWToneNow);

        ControlR:
          begin
            ReceivedData.RandomCharsSent := '';

            repeat
              ReceivedData.RandomCharsSent :=
                ReceivedData.RandomCharsSent +
                CHR(Random(25) + Ord('A'));
            until length(ReceivedData.RandomCharsSent) = 5;

            AddStringToBuffer(ReceivedData.RandomCharsSent, CWToneNow);

            //                      SaveSetAndClearActiveWindow (DupeInfoWindow);
            //                      Write ('Sent = ', ReceivedData.RandomCharsSent);
            //                      RestorePreviousWindow;
          end;

        ControlT: AddStringToBuffer(ReceivedData.RandomCharsSent, CWToneNow);

        ControlU:
          begin
            TempCall := GetCorrectedCallFromExchangeString(ExchangeWindowString);

            if TempCall <> '' then
               begin
               CallsignICameBackTo := TempString
               end
            else
               begin
               CallsignICameBackTo := CallWindowString;
               end;

            ShowStationInformation(CallsignICameBackTo);
          end;

        ControlLeftBracket: CommandMode := True;

      else AddStringToBuffer(SendChar, CWToneNow);
      end;
      inc(CharacterCount);

    end;
  until CharacterCount = length(SendString) + 1;

  InactiveRigCallingCQ := False;
   (* The end-of-message marker.  CW by CAT: it flushes the radio's buffer.
     DIGITAL (issue #460): it is what tells the digital engine the message is
     complete (TDigitalEngine.EndMessage -- the fldigi engine holds the text
     until then), and it must go in EVERY digital send, not only with CW by
     CAT.  It was CW-by-CAT only, so with CW by CAT off nothing was ever sent
     to fldigi (found on the first bench, 2026-12-13): every unit test had
     sent the marker by hand. *)
   if MessageGoesByCAT or (ActiveMode = Digital) then
      begin
      AddStringToBuffer(CWByCATBufferTerminator,CWToneNow); // Flushes the buffer when the $242 is passed to SendCW - by only By CAT
      end;

// if IsCWByCATActive then backtoinactiveradioafterqso;
end;


procedure SendDVKMessage(Message: Str20);

begin
end;

begin
end.

