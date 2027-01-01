(*
 Copyright Thomas M. Schaefer, NY4I (c) 2026.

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
 *)

(* WHAT A MESSAGE SENDS, WRITTEN OUT FOR THE OPERATOR -- issue 594 (NY4I,
  2026-12-31: what stands behind {EXCHANGE}, and where is it changed?). Three
  windows show it: This contest's values, the message editor and the List of
  commands.

  DISPLAY ONLY. Every value is asked of the routine the CW sender asks, so this
  unit holds no rule about an exchange. Main thread. *)
unit uMessagePreview;

{$I tr4w.inc}

interface

uses
   VC,                  (* ModeType *)
   uSettingsModel;      (* TStationFacts *)

(* The line under This contest's values: '{EXCHANGE} sends: 5NN TOM FL', with the
  values that are missing named after it. For the settings as they resolve now:
  the window lays its own values over them first (TMySettings.TryOut). *)
function ExchangeSendsText(aMode: ModeType): string;

(* THE STATION'S VALUES THE OPEN CONTEST SENDS: those that change its exchange when
  they change. Each is tried, and the contest asked again, so no list of contests
  or of parts has to be kept. *)
function FactsOfTheExchange(aMode: ModeType): TStationFacts;

(* WHAT aName STANDS FOR NOW: a word such as EXCHANGE or MY_NAME, or one of the
  characters '\', '#' and '&'. False when it is none of them (a command, or a
  word about the worked station). True with '' when it is, and nothing is set. *)
function MessageWordValue(const aName: string; aMode: ModeType; out aValue: string): boolean;

(* aText as it goes out: our words and characters written out, commands left out,
  what depends on the worked station ('@') as typed. *)
function MessageAsSent(const aText: AnsiString; aMode: ModeType): string;

(* Does the message hold {EXCHANGE}? Never for a voice message. *)
function MessageSendsExchange(const aText: AnsiString; aMode: ModeType): boolean;

(* The lines under the message editor: 'Sends: ...' and, for a message with
  {EXCHANGE}, where that is changed. '' for a voice message, a list of
  recordings, and for a message of commands only. *)
function MessagePreviewText(const aText: AnsiString; aMode: ModeType): string;

(* The tooltip of a row in the list of messages: the same lines, for a message that
  goes out as something else than it reads. *)
function MessageRowHint(const aText: AnsiString; aMode: ModeType): string;

(* The tooltip of a List of commands row: the value now, and where it is changed.
  '' for a row that has none. aInsertable is the row's own word. *)
function PickerRowHint(const aInsertable: string; aMode: ModeType): string;

implementation

uses
   Contnrs,
   SysUtils,
   utils_text,          (* UnicodeFormat, UnicodeUpperCase *)
   uAppStrings,
   uContestBase,        (* TSentExchange, TSentPart *)
   uContestRegistry,    (* ContestIdentity *)
   uMessageText,        (* ParseMessage *)
   uRoverState,         (* RovingCall *)
   uStationFactRecord,  (* StationFactCaption *)
   FCONTEST,            (* SentPlaceNow, MyDXCCPrefix *)
   LogEdit,             (* NextSerialToSend *)
   LogSend,             (* SerialNumberText *)
   LogWind,             (* ActiveBand *)
   PostUnit;            (* SessionSentExchange, StationWordText, Contest *)

const
   MY_WORDS = 'MY_';

(* Where {EXCHANGE} is changed, for the editor and the tooltip. *)
function ExchangeIsChangedIn: string;
begin
   Result := UnicodeFormat(SExchangeWordWhere, [SSentExchangeTitle]);
end;

(* The station value a part of the exchange is; False for a part that is none. *)
function FactOfPart(aPart: TSentPart; out aFact: TStationFact): boolean;
begin
   Result := True;
   aFact := sfState;
   case aPart of
      sepLocation:
         begin
         aFact := sfState;
         end;
      sepName:
         begin
         aFact := sfName;
         end;
      sepZone:
         begin
         aFact := sfZone;
         end;
      sepGrid:
         begin
         aFact := sfGrid;
         end;
      sepClass:
         begin
         aFact := sfFdClass;
         end;
      sepSection:
         begin
         aFact := sfSection;
         end;
      sepPrecedence:
         begin
         aFact := sfPrec;
         end;
      sepCheck:
         begin
         aFact := sfCheck;
         end;
      sepPrefecture:
         begin
         aFact := sfPrefecture;
         end;
      sepMemberNo:
         begin
         aFact := sfMemberNo;
         end;
      sepYear:
         begin
         aFact := sfLicenseYear;
         end;
      sepBranchNumber:
         begin
         aFact := sfBranchNumber;
         end;
      else
         begin
         Result := False;
         end;
   end;
end;

(* The exchange as it goes out, and the names of the values it lacks. A value this
  log states as none (TContestBase.FactsSentAsNone) is not missing. *)
function ExchangeNow(aMode: ModeType; out aMissing: string): string;
var
   sent: TSentExchange;
   report: string;
   part: TSentPart;
   fact: TStationFact;
begin
   Result := '';
   aMissing := '';
   sent := SessionSentExchange(aMode, ActiveBand, report);
   if sent = nil then
      begin
      Exit;
      end;
   try
      Result := sent.TextOnAir(report);
      for part in sent.Missing do
         begin
         if FactOfPart(part, fact) and
            not ((fact in ContestIdentity(Contest).FactsSentAsNone) and
                 Settings.My.ResolvedIsContests(fact)) then
            begin
            if aMissing <> '' then
               begin
               aMissing := aMissing + ', ';
               end;
            aMissing := aMissing + StationFactCaption(fact);
            end;
         end;
   finally
      sent.Free;
   end;
end;

function ExchangeSendsText(aMode: ModeType): string;
var
   exchange, missing: string;
begin
   exchange := ExchangeNow(aMode, missing);
   if exchange = '' then
      begin
      exchange := SContestValuesValueNone;
      end;
   if missing = '' then
      begin
      Result := UnicodeFormat(SExchangeWordSends, [exchange]);
      end
   else
      begin
      Result := UnicodeFormat(SExchangeWordSendsMissing, [exchange, missing]);
      end;
end;

function FactsOfTheExchange(aMode: ModeType): TStationFacts;
var
   fact: TStationFact;
   now: string;

   function SentWith(const aValue: string): string;
   begin
      Settings.My.TryOut(fact, aValue, True);
      try
         Result := ExchangeSendsText(aMode);
      finally
         Settings.My.EndTryingOut;
      end;
   end;

begin
   Result := [];
   now := ExchangeSendsText(aMode);
   for fact := Low(TStationFact) to High(TStationFact) do
      begin
      if (SentWith('') <> now) or (SentWith('1') <> now) then
         begin
         Include(Result, fact);
         end;
      end;
end;

function MessageWordValue(const aName: string; aMode: ModeType; out aValue: string): boolean;
var
   missing: string;
begin
   Result := True;
   aValue := '';
   if aName = MESSAGE_TOKEN_EXCHANGE then
      begin
      aValue := ExchangeNow(aMode, missing);
      end
   else if aName = '\' then
      begin
      aValue := Settings.My.Call;
      end
   else if aName = '#' then
      begin
      aValue := string(SerialNumberText(NextSerialToSend, aMode, Settings));
      end
   else if (aName = '&') or (aName = MESSAGE_TOKEN_ROVERQTH) then
      begin
      aValue := SentPlaceNow;
      end
   else if aName = MESSAGE_TOKEN_ROVERCALL then
      begin
      aValue := RovingCall(Settings.My.Call);
      end
   else if aName = MESSAGE_TOKEN_MY_DXCC_PREFIX then
      begin
      aValue := MyDXCCPrefix;
      end
   else if (Copy(aName, 1, Length(MY_WORDS)) = MY_WORDS) and (aName <> MY_WORDS) then
      begin
      aValue := StationWordText(aName);
      end
   else
      begin
      Result := False;
      end;
end;

function TextAsSent(const aText: string; aMode: ModeType): string;
var
   i: integer;
   value: string;
begin
   Result := '';
   for i := 1 to Length(aText) do
      begin
      if aText[i] = '_' then
         begin
         Result := Result + ' ';
         end
      else if MessageWordValue(aText[i], aMode, value) then
         begin
         Result := Result + value;
         end
      else
         begin
         Result := Result + aText[i];
         end;
      end;
end;

function MessageAsSent(const aText: AnsiString; aMode: ModeType): string;
var
   parts: TObjectList;
   part: TMessagePart;
   i: integer;
   value: string;
begin
   Result := '';
   parts := TObjectList.Create(True);
   try
      ParseMessage(aText, parts);
      for i := 0 to parts.Count - 1 do
         begin
         part := TMessagePart(parts[i]);
         case part.Kind of
            mpText:
               begin
               Result := Result + TextAsSent(UTF8Decode(part.Text), aMode);
               end;
            mpToken:
               begin
               if MessageWordValue(string(part.Name), aMode, value) then
                  begin
                  Result := Result + value;
                  end
               else
                  begin
                  Result := Result + UTF8Decode(part.Text);
                  end;
               end;
            mpUnknownWord:
               begin
               Result := Result + UTF8Decode(part.Text);
               end;
         end;
         end;
   finally
      parts.Free;
   end;
   Result := Trim(Result);
end;

function MessageSendsExchange(const aText: AnsiString; aMode: ModeType): boolean;
begin
   Result := (not (aMode in [Phone, FM])) and
             (Pos('{' + MESSAGE_TOKEN_EXCHANGE + '}', UnicodeUpperCase(UTF8Decode(aText))) > 0);
end;

function MessagePreviewText(const aText: AnsiString; aMode: ModeType): string;
var
   sent: string;
begin
   Result := '';
   if aMode in [Phone, FM] then
      begin
      Exit;
      end;
   sent := MessageAsSent(aText, aMode);
   if sent = '' then
      begin
      Exit;
      end;
   Result := UnicodeFormat(SMessagePreviewSends, [sent]);
   if MessageSendsExchange(aText, aMode) then
      begin
      Result := Result + sLineBreak + ExchangeIsChangedIn;
      end;
end;

function MessageRowHint(const aText: AnsiString; aMode: ModeType): string;
begin
   Result := '';
   if MessageAsSent(aText, aMode) <> Trim(UTF8Decode(aText)) then
      begin
      Result := MessagePreviewText(aText, aMode);
      end;
end;

function PickerRowHint(const aInsertable: string; aMode: ModeType): string;
var
   value: string;
begin
   Result := '';
   if aInsertable = MY_WORDS then
      begin
      Result := UnicodeFormat(SMessageWordMyValuesWhere, [SContestValuesTitle]);
      Exit;
      end;
   if not MessageWordValue(aInsertable, aMode, value) then
      begin
      Exit;
      end;
   if value = '' then
      begin
      Result := SMessageWordNowNothing;
      end
   else
      begin
      Result := UnicodeFormat(SMessageWordNow, [value]);
      end;
   if aInsertable = MESSAGE_TOKEN_EXCHANGE then
      begin
      Result := Result + sLineBreak + ExchangeIsChangedIn;
      end;
end;

end.
