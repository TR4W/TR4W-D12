unit uOtherMessages;
{$I tr4w.inc}

(* THE EIGHT "OTHER" PROGRAM MESSAGES, BY KIND AND BY MODE (issue 464,
  NY4I 2026-12-13).

  Besides the function keys, Enter sends eight templates: the call-corrected
  message, the CQ exchange (and its name-known variant), the QSL, the
  QSO-before, the quick QSL, and the two S&P exchanges. Each lives in
  Settings.Messages three times -- Cw, Ssb and, since this issue, Digital.
  Before it, Digital Enter sent the CW ones, so an RTTY operator got "TU \
  TEST" wording the CW seed also put in the CW memories.

  THIS UNIT IS THE ONE SELECTION: kind and mode in, the text out. The Alt-P
  window lists with OtherMessageRaw (what is stored, an empty Digital row
  shows empty so it can be edited); every Enter path asks
  OtherMessageToSend, which is the same text except that AN EMPTY DIGITAL
  MESSAGE MEANS THE CW ONE. That fallback is deliberate: a contest class
  that states no Digital wording must keep sending what Digital Enter always
  sent, never silence.

  The CALLER keeps its own mode branching (Phone is a separate arm at every
  site and still reads the Ssb setting directly), so a CW or Phone send reads
  the very setting it read before this unit existed. Only Digital differs.

  A LEAF: VC (ModeType) and uSettingsModel. *)

interface

uses
   VC,
   uSettingsModel;

type
   (* The order is uAltP's row order (0..7): the Alt-P window indexes by it. *)
   TOtherMessageKind = (omkCallOkNow, omkCqExchange, omkCqExchangeNameKnown,
                        omkQsl, omkQsoBefore, omkQuickQsl,
                        omkRepeatSpExchange, omkSpExchange);

(* The stored text for this mode: Ssb for Phone, Digital for Digital, Cw for
  everything else, exactly as the Alt-P window shows it. *)
function OtherMessageRaw(aSettings: TR4WSettings; aKind: TOtherMessageKind;
                         aMode: ModeType): string;

(* The text an Enter path sends: OtherMessageRaw, with an empty Digital
  message answering the Cw one. *)
function OtherMessageEffective(aSettings: TR4WSettings; aKind: TOtherMessageKind;
                          aMode: ModeType): string;

(* The same asked of the program's Settings, for the call sites. *)
function OtherMessageToSend(aKind: TOtherMessageKind; aMode: ModeType): string;

(* THE DIGITAL S&P CALL (issue 464): what Enter and F1 send when you answer a
  CQ in Digital. aMemory is the Digital exchange bank's F1 (an operator's or
  a contest's own wording, with the usual tokens); when it is empty the old
  hard-coded text stands as the fallback -- a fresh line, the station's call,
  DE only while DE ENABLE is on, and my call twice. Enter and F1 used to hold
  one copy each, and only F1's honoured DE ENABLE. *)
function DigitalSPCallMessage(const aMemory: string; aDeEnable: boolean;
                              const aCall, aMyCall: string): string;

implementation

function OtherMessageRaw(aSettings: TR4WSettings; aKind: TOtherMessageKind;
                         aMode: ModeType): string;
begin
   Result := '';
   case aMode of
      Phone:
         begin
         case aKind of
            omkCallOkNow:           Result := aSettings.Messages.CallOkNowSsb;
            omkCqExchange:          Result := aSettings.Messages.CqExchangeSsb;
            omkCqExchangeNameKnown: Result := aSettings.Messages.CqExchangeSsbNameKnown;
            omkQsl:                 Result := aSettings.Messages.QslSsb;
            omkQsoBefore:           Result := aSettings.Messages.QsoBeforeSsb;
            omkQuickQsl:            Result := aSettings.Messages.QuickQslSsb;
            omkRepeatSpExchange:    Result := aSettings.Messages.RepeatSpExchangeSsb;
            omkSpExchange:          Result := aSettings.Messages.SpExchangeSsb;
         end;
         end;
      Digital:
         begin
         case aKind of
            omkCallOkNow:           Result := aSettings.Messages.CallOkNowDigital;
            omkCqExchange:          Result := aSettings.Messages.CqExchangeDigital;
            omkCqExchangeNameKnown: Result := aSettings.Messages.CqExchangeDigitalNameKnown;
            omkQsl:                 Result := aSettings.Messages.QslDigital;
            omkQsoBefore:           Result := aSettings.Messages.QsoBeforeDigital;
            omkQuickQsl:            Result := aSettings.Messages.QuickQslDigital;
            omkRepeatSpExchange:    Result := aSettings.Messages.RepeatSpExchangeDigital;
            omkSpExchange:          Result := aSettings.Messages.SpExchangeDigital;
         end;
         end;
   else
      begin
      case aKind of
         omkCallOkNow:           Result := aSettings.Messages.CallOkNowCw;
         omkCqExchange:          Result := aSettings.Messages.CqExchangeCw;
         omkCqExchangeNameKnown: Result := aSettings.Messages.CqExchangeCwNameKnown;
         omkQsl:                 Result := aSettings.Messages.QslCw;
         omkQsoBefore:           Result := aSettings.Messages.QsoBeforeCw;
         omkQuickQsl:            Result := aSettings.Messages.QuickQslCw1;
         omkRepeatSpExchange:    Result := aSettings.Messages.RepeatSpExchangeCw;
         omkSpExchange:          Result := aSettings.Messages.SpExchangeCw;
      end;
      end;
   end;
end;

function OtherMessageEffective(aSettings: TR4WSettings; aKind: TOtherMessageKind;
                          aMode: ModeType): string;
begin
   Result := OtherMessageRaw(aSettings, aKind, aMode);
   (* THE NAME-KNOWN VARIANT HAS NO FALLBACK: empty means "no variant", and
     AddOnCQExchange then sends the plain CQ exchange. Falling back to the CW
     variant would send CW wording whenever a CW contest set one. *)
   if (aMode = Digital) and (Result = '') and (aKind <> omkCqExchangeNameKnown) then
      begin
      Result := OtherMessageRaw(aSettings, aKind, CW);
      end;
end;

function OtherMessageToSend(aKind: TOtherMessageKind; aMode: ModeType): string;
begin
   (* THE CALL SITES' CW ARMS, and only those, ask here: every one of them
     read the Cw setting for any mode that reached it (Phone has its own arm
     that reads Ssb directly). So the answer is Digital's for Digital and the
     Cw one for EVERY other mode, whatever else OtherMessageRaw would say --
     which is what keeps a CW or Phone send byte-for-byte what it was. *)
   if aMode = Digital then
      begin
      Result := OtherMessageEffective(Settings, aKind, Digital);
      end
   else
      begin
      Result := OtherMessageEffective(Settings, aKind, CW);
      end;
end;

function DigitalSPCallMessage(const aMemory: string; aDeEnable: boolean;
                              const aCall, aMyCall: string): string;
begin
   if aMemory <> '' then
      begin
      Result := aMemory;
      Exit;
      end;
   if aDeEnable then
      begin
      Result := #13#10 + aCall + ' DE ' + aMyCall + ' ' + aMyCall;
      end
   else
      begin
      Result := #13#10 + aCall + ' ' + aMyCall + ' ' + aMyCall;
      end;
end;

end.
