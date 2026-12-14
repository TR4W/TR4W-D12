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

(* THE RULES THE TWO BARTG RTTY CONTESTS SHARE -- added 2026-12-14 with the
  BARTG HF RTTY Contest (uContestBARTGRTTY) and the BARTG January Sprint
  (uContestBARTGSprint). A LEAF: it names no contest, and each class calls
  it from its own code (the uDXMultiplierKey pattern). Both rules texts are
  docs/ContestRules/BARTG/bartg-hf-rtty-rules-2025-v3.txt and
  bartg-sprint-rules-2025-v3.txt; they state these rules in the same words:

    * "All DXCC countries (including JA, W, VE and VK) and all JA, W, VE and
      VK call areas count as multipliers" -- BARTGCallAreaKey is the call
      area; the country is the class's DX key, the CTY country.
    * "USA stations not located in the call area represented by their call
      sign must use a '/' suffix and the call area number" -- the area is
      the last digit of the call's WPX prefix (uCallSignRoutines.GetPrefix,
      which takes a '/n' suffix as the area: W0XXX/5 is W5, area 5).
    * "Continents count as a multiplier but only count once regardless of
      band. A maximum of six (6) continent multipliers" and "QSO points x
      multipliers x continents" -- BARTGContinentsWorked, counted over the
      whole log (the score's third factor; see the classes' BonusPoints).

  THE CALL AREA KEY is the CTY country id and the area digit: 'K5', 'VE3',
  'JA1', 'VK2'. Of the four, only these CTY ids carry areas: K (the USA's
  mainland -- KH6, KL7 and the other US entities are DXCC countries of
  their own, so their area is no extra multiplier), VE, JA, VK. NOT
  VERIFIED against the sponsor: a Canadian VO1/VY1 call files under its CTY
  country (VE) and its digit, so VO1 and VE1 are the SAME area '1'. The
  rules do not define Canada's areas beyond "VE call areas". *)
unit uBARTGRules;

{$I tr4w.inc}

interface

uses
   VC,
   uContestBase;

type
   (* The class's own "a valid contact" -- TContestBase.IsCreditedContact,
      which is protected, handed in as a method of the class that asks. *)
   TBARTGCredited = function(const aQso: ContestExchange): boolean of object;

const
   (* "80m, 40m, 20m, 15m & 10m" -- both contests. *)
   BARTG_BANDS = [Band80, Band40, Band20, Band15, Band10];

   (* "A maximum of six (6) continent multipliers is allowed." *)
   BARTG_MAX_CONTINENTS = 6;

(* The worked station's call area when its CTY country is one of K, VE, JA,
  VK: True with the key ('K5'). Any other country, or no digit: True with ''
  -- "the key is empty", so a stored record's old key is cleared (TContestBase.
  PrefixMultiplierKey: False would leave it as it was). *)
function BARTGCallAreaKey(const aQso: ContestExchange;
                          out aKey: PrefixMultiplierString): boolean;

(* The distinct continents of the credited contacts in the log, capped at
  BARTG_MAX_CONTINENTS. An unknown continent is not one. *)
function BARTGContinentsWorked(aView: TLoggedQSOView;
                               aCredited: TBARTGCredited): integer;

(* A four-figure UTC time, 0000-2359: "A full four figure UTC (GMT) time
  must be sent as part of the exchange" (HF rules). *)
function IsBARTGTime(const aWord: string): boolean;

(* THE HF CONTEST'S RECEIVED TIME. ContestExchange has no time field, and a
  contest field never rides in another contest's field, so the time stays
  where the log already keeps the received text: ExchString (the row's
  exchange_received) -- written with the typed exchange by live entry
  (MainUnit's Standard path, after an accepted parse) and, on ADIF import,
  from SRX_STRING less the RST (uADIF.ExchangeFromSRXString). The time is
  its LAST word; '' when that word is not a four-figure time. *)
function BARTGReceivedTime(const aQso: ContestExchange): string;

(* THE HF CONTEST'S SENT TIME, as the export writes it: the QSO's own logged
  UTC time, HHMM. NOT what was keyed: LogSend's ',' reads the clock when the
  exchange is sent and nothing stores it, so the two can differ by a minute
  when the QSO is logged after the minute turns. *)
function BARTGSentTime(const aQso: ContestExchange): string;

(* The text with its last word taken off, and that word. *)
procedure SplitLastWord(const aText: string; out aRest, aLast: string);

(* The score's third factor, applied to the formula's points x multipliers:
  the amount BonusPoints adds so that FinalScore = combined x continents
  (combined x (continents - 1); with no continent the score is 0). *)
function BARTGContinentBonus(aCombined: longint; aContinents: integer): longint;

implementation

uses
   SysUtils,
   uCallSignRoutines;

(* The last digit of a WPX prefix, #0 for none. uCallSignRoutines.GetPrefix
  is the rule that honours the portable area ('N6TR/7' -> 'N7', pinned by
  uTestCallSignRoutines); GetNumber does NOT ('N6TR/7' -> '6', pinned too),
  so it cannot answer "the call area represented by the '/' suffix". *)
function LastDigitOf(const aPrefix: string): Char;
var
   i: integer;
begin
   Result := #0;
   for i := Length(aPrefix) downto 1 do
      begin
      if (aPrefix[i] >= '0') and (aPrefix[i] <= '9') then
         begin
         Result := aPrefix[i];
         Exit;
         end;
      end;
end;

function BARTGCallAreaKey(const aQso: ContestExchange;
                          out aKey: PrefixMultiplierString): boolean;
var
   country: string;
   digit: Char;
begin
   aKey := '';
   Result := True;
   country := string(aQso.QTH.CountryID);
   if (country = 'K')  or
      (country = 'VE') or
      (country = 'JA') or
      (country = 'VK') then
      begin
      digit := LastDigitOf(GetPrefix(string(aQso.Callsign)));
      if digit <> #0 then
         begin
         aKey := PrefixMultiplierString(country + digit);
         end;
      end;
end;

function BARTGContinentsWorked(aView: TLoggedQSOView;
                               aCredited: TBARTGCredited): integer;
var
   seen: set of ContinentType;
   c: ContinentType;
   i: integer;
   qso: ContestExchange;
begin
   seen := [];
   if aView <> nil then
      begin
      for i := 0 to aView.Count - 1 do
         begin
         qso := aView.QSO(i);
         if (qso.QTH.Continent <> UnknownContinent) and
            aCredited(qso) then
            begin
            Include(seen, qso.QTH.Continent);
            end;
         end;
      end;
   Result := 0;
   for c := Low(ContinentType) to High(ContinentType) do
      begin
      if c in seen then
         begin
         Inc(Result);
         end;
      end;
   if Result > BARTG_MAX_CONTINENTS then
      begin
      Result := BARTG_MAX_CONTINENTS;
      end;
end;

function IsBARTGTime(const aWord: string): boolean;
var
   i: integer;
   hour, minute: integer;
begin
   Result := False;
   if Length(aWord) <> 4 then
      begin
      Exit;
      end;
   for i := 1 to 4 do
      begin
      if (aWord[i] < '0') or (aWord[i] > '9') then
         begin
         Exit;
         end;
      end;
   hour := (Ord(aWord[1]) - Ord('0')) * 10 + (Ord(aWord[2]) - Ord('0'));
   minute := (Ord(aWord[3]) - Ord('0')) * 10 + (Ord(aWord[4]) - Ord('0'));
   Result := (hour <= 23) and (minute <= 59);
end;

procedure SplitLastWord(const aText: string; out aRest, aLast: string);
var
   text: string;
   i: integer;
begin
   text := Trim(aText);
   i := Length(text);
   while (i > 0) and (text[i] <> ' ') do
      begin
      Dec(i);
      end;
   aLast := Copy(text, i + 1, Length(text) - i);
   aRest := Trim(Copy(text, 1, i));
end;

function BARTGReceivedTime(const aQso: ContestExchange): string;
var
   rest, last: string;
begin
   SplitLastWord(string(aQso.ExchString), rest, last);
   if IsBARTGTime(last) then
      begin
      Result := last;
      end
   else
      begin
      Result := '';
      end;
end;

function TwoDigits(aValue: integer): string;
begin
   Result := IntToStr(aValue);
   if Length(Result) < 2 then
      begin
      Result := '0' + Result;
      end;
end;

function BARTGSentTime(const aQso: ContestExchange): string;
begin
   Result := TwoDigits(aQso.tSysTime.qtHour) + TwoDigits(aQso.tSysTime.qtMinute);
end;

function BARTGContinentBonus(aCombined: longint; aContinents: integer): longint;
begin
   Result := aCombined * (aContinents - 1);
end;

end.
