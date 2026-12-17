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

(* NY4I'S RECEIVED-EXCHANGE RULINGS OF 2026-12-16 -- the word rules of
  Arktika Spring (field Member), the PCC and ARRL DX's W/VE received power
  (uDomesticKey), and each contest's refusal through the stubbed parsers
  (uTestExchangeParserStub, accepting everything): an accepted text says
  only that THE WORD RULE did not refuse it. What the engine's parser does
  with it is the battery's (uTestExchangeParse, codes b j l) and the matrix's. *)
unit uTestReceivedWordRulings;

{$I ..\..\src\tr4w.inc}

interface

uses
   (* ContestType *)
   VC,
   (* TPinStation, PinStation *)
   uTestExchangeFields,
   uTR4WTestFramework;

type
   TReceivedWordRulingsTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_ArktikaWords;
      procedure Test_CWCutNumbers;
      procedure Test_ArktikaPassesCutNumbersAsDigits;
      procedure Test_PCCWords;
      procedure Test_ARRLDXPowerWords;
      procedure Test_EachContestRefusesWithItsMessage;
      procedure CheckRefusal(aContest: ContestType; aStation: TPinStation;
                             const aText: string; const aWord: string;
                             const aMessage: string);
   end;

implementation

uses
   SysUtils,
   uContestBase,
   uDomesticKey,
   uAppStrings,
   uTestContestObjects,
   uTestExchangeParserStub;

var
   GMarked: string;
   (* What the last stubbed parser was handed, and which one. *)
   GParsedHelper: string;
   GParsedText: string;

function AcceptEverything(const aHelper: string; const aText: string;
                          var aExch: ContestExchange): boolean;
begin
   GParsedHelper := aHelper;
   GParsedText := aText;
   Result := True;
end;

procedure RecordMarkedWord(const aWord: string);
begin
   GMarked := aWord;
end;

procedure TReceivedWordRulingsTests.Test_ArktikaWords;
begin
   BeginTest('Test_ArktikaWords');
   CheckTrue(IsArktikaExchangeWord('599'), 'the RST');
   CheckTrue(IsArktikaExchangeWord('123'), 'a serial');
   CheckTrue(IsArktikaExchangeWord('AC123'), 'a member number');
   CheckTrue(IsArktikaExchangeWord('ac7'), 'a member number, folded');
   CheckFalse(IsArktikaExchangeWord('AC'), 'AC with no number');
   CheckFalse(IsArktikaExchangeWord('XQZ'), 'a QTH-like word');
   CheckFalse(IsArktikaExchangeWord('AB123'), 'another club');
   CheckFalse(IsArktikaExchangeWord('AC12X'), 'a member number with a letter');
   CheckFalse(IsArktikaExchangeWord(''), 'no word');
   (* CUT NUMBERS (2026-12-16): every word LOGSTUFF.LookForCutNumbers reads
      as a number -- T O A U E N -- is an RS(T) or a serial in CW. *)
   CheckTrue(IsArktikaExchangeWord('5NN'), 'the RST, cut');
   CheckTrue(IsArktikaExchangeWord('TT7'), 'a serial, cut');
   CheckTrue(IsArktikaExchangeWord('1ot'), 'a serial, cut, folded');
   CheckTrue(IsArktikaExchangeWord('EAU'), 'E A U');
   CheckFalse(IsArktikaExchangeWord('5NX'), 'X is no cut number');
end;

procedure TReceivedWordRulingsTests.Test_CWCutNumbers;
begin
   BeginTest('Test_CWCutNumbers');
   (* The ONE table: LOGSTUFF.LookForCutNumbers maps through it. *)
   CheckEquals('0012590', CWCutNumberDigits('TOAUENT'), 'T O A U E N');
   CheckEquals('599', CWCutNumberDigits('5NN'), '5NN');
   CheckEquals('5nn', CWCutNumberDigits('5nn'), 'upper case only, as the engine');
   CheckEquals('12X', CWCutNumberDigits('AUX'), 'any other character as it is');
   CheckEquals('', CWCutNumberDigits(''), 'no word');
   CheckTrue(IsCWCutNumberWord('5NN'), '5NN');
   CheckTrue(IsCWCutNumberWord('5nn'), 'folded');
   CheckTrue(IsCWCutNumberWord('599'), 'digits');
   CheckFalse(IsCWCutNumberWord('5N/'), 'a slash');
   CheckFalse(IsCWCutNumberWord('M'), 'M is no cut number');
   CheckFalse(IsCWCutNumberWord(''), 'no word');
end;

procedure TReceivedWordRulingsTests.Test_PCCWords;
begin
   BeginTest('Test_PCCWords');
   CheckTrue(IsPCCExchangeWord('599'), 'the RST');
   CheckTrue(IsPCCExchangeWord('123'), 'a serial');
   CheckTrue(IsPCCExchangeWord('123M'), 'a member''s serial');
   CheckTrue(IsPCCExchangeWord('123/M'), 'a member''s serial, /M');
   CheckTrue(IsPCCExchangeWord('123m'), 'folded');
   (* PCCRules.txt 7: members log 599 001M or 599 001 M. *)
   CheckTrue(IsPCCExchangeWord('M'), 'the mark as a word of its own');
   CheckTrue(IsPCCExchangeWord('/M'), 'the /M mark as a word of its own');
   CheckFalse(IsPCCExchangeWord('XQZ'), 'a QTH-like word');
   CheckFalse(IsPCCExchangeWord('123X'), 'another letter');
   CheckFalse(IsPCCExchangeWord('123/P'), 'another suffix');
   CheckFalse(IsPCCExchangeWord(''), 'no word');
   (* CUT NUMBERS (2026-12-16): the PRO CW Contest is CW, and the RS(T)-and-
      serial parse reads T O A U E N as digits -- the word rule refused them
      until then. *)
   CheckTrue(IsPCCExchangeWord('5NN'), 'the RST, cut');
   CheckTrue(IsPCCExchangeWord('TT7'), 'a serial, cut');
   CheckTrue(IsPCCExchangeWord('tt7'), 'a serial, cut, folded');
   CheckTrue(IsPCCExchangeWord('TT7M'), 'a member''s serial, cut');
   CheckTrue(IsPCCExchangeWord('TT7/M'), 'a member''s serial, cut, /M');
   CheckTrue(IsPCCExchangeWord('AUE'), 'A U E');
   CheckFalse(IsPCCExchangeWord('5NX'), 'X is no cut number');
   CheckFalse(IsPCCExchangeWord('TT7/P'), 'another suffix after a cut serial');
end;

procedure TReceivedWordRulingsTests.Test_ARRLDXPowerWords;
begin
   BeginTest('Test_ARRLDXPowerWords');
   (* NY4I's examples, 2026-12-16: 100 NN ATT 1K K KW. *)
   CheckTrue(IsARRLDXPowerWord('100'), '100');
   CheckTrue(IsARRLDXPowerWord('NN'), 'NN');
   CheckTrue(IsARRLDXPowerWord('ATT'), 'ATT');
   CheckTrue(IsARRLDXPowerWord('1K'), '1K');
   CheckTrue(IsARRLDXPowerWord('K'), 'K');
   CheckTrue(IsARRLDXPowerWord('KW'), 'KW');
   CheckTrue(IsARRLDXPowerWord('1KW'), '1KW');
   CheckTrue(IsARRLDXPowerWord('5NN'), 'the CW RST');
   CheckTrue(IsARRLDXPowerWord('599'), 'the RST');
   CheckTrue(IsARRLDXPowerWord('kw'), 'folded');
   CheckFalse(IsARRLDXPowerWord('CT'), 'a state');
   CheckFalse(IsARRLDXPowerWord('XQZ'), 'XQZ');
   CheckFalse(IsARRLDXPowerWord('1KX'), 'K not at the end');
   CheckFalse(IsARRLDXPowerWord('K1'), 'K before a digit');
   CheckFalse(IsARRLDXPowerWord('1.5K'), 'a decimal point');
   CheckFalse(IsARRLDXPowerWord(''), 'no word');
end;

procedure TReceivedWordRulingsTests.CheckRefusal(aContest: ContestType; aStation: TPinStation;
                                                 const aText: string; const aWord: string;
                                                 const aMessage: string);
var
   obj: TContestBase;
   session: TReceivedExchangeSession;
   exch: ContestExchange;
   msg: string;
   who: string;
begin
   session := Default(TReceivedExchangeSession);
   session.Parsers := StubExchangeParsers(@AcceptEverything);
   session.MarkRefusedWord := @RecordMarkedWord;
   obj := Make(aContest, PinStation(aStation, aContest));
   try
      who := string(ContestTypeSA[aContest]) + ' ''' + aText + '''';
      exch := Default(ContestExchange);
      exch.NumberSent := 1;
      msg := '';
      GMarked := '';
      if aWord = '' then
         begin
         CheckTrue(obj.ParseReceivedExchange(aText, session, exch, msg),
                         who + ' is not refused by the word rule: ' + msg);
         end
      else
         begin
         CheckFalse(obj.ParseReceivedExchange(aText, session, exch, msg),
                          who + ' is refused');
         CheckEquals(aMessage, msg, who + ': the message');
         CheckEquals(aWord, GMarked, who + ': the word marked');
         end;
   finally
      obj.Free;
   end;
end;

(* ARKTIKA SPRING HANDS ITS FORMAT DIGITS (2026-12-16): the format chooses
   the serial parse by "digits and blanks", so a cut number reaching it as
   typed would take the QTH branch (5NN logged as the club). *)
procedure TReceivedWordRulingsTests.Test_ArktikaPassesCutNumbersAsDigits;
var
   obj: TContestBase;
   session: TReceivedExchangeSession;
   exch: ContestExchange;
   msg: string;
begin
   BeginTest('Test_ArktikaPassesCutNumbersAsDigits');
   session := Default(TReceivedExchangeSession);
   session.Parsers := StubExchangeParsers(@AcceptEverything);
   session.MarkRefusedWord := @RecordMarkedWord;
   obj := Make(ARKTIKA_SPRING, PinStation(psDX, ARKTIKA_SPRING));
   try
      exch := Default(ContestExchange);
      exch.NumberSent := 1;
      GParsedHelper := '';
      GParsedText := '';
      CheckTrue(obj.ParseReceivedExchange('5NN TT7', session, exch, msg), '5NN TT7: ' + msg);
      CheckEquals('ParseRSTQSONumber', GParsedHelper, '5NN TT7: the serial parse');
      CheckEquals('599 007', GParsedText, '5NN TT7: as digits');

      exch := Default(ContestExchange);
      exch.NumberSent := 1;
      GParsedHelper := '';
      GParsedText := '';
      CheckTrue(obj.ParseReceivedExchange('5nn ac123', session, exch, msg), '5nn ac123: ' + msg);
      CheckEquals('ParseRSTDomesticQTH', GParsedHelper, '5nn ac123: the member parse');
      CheckEquals('599 ac123', GParsedText, '5nn ac123: the RST as digits, the number as typed');
   finally
      obj.Free;
   end;
end;

procedure TReceivedWordRulingsTests.Test_EachContestRefusesWithItsMessage;
begin
   BeginTest('Test_EachContestRefusesWithItsMessage');
   (* Cut numbers in CW are taken (2026-12-16). *)
   CheckRefusal(ARKTIKA_SPRING, psDX, '5NN TT7', '', SExchangeImproperArktikaMember);
   CheckRefusal(ARKTIKA_SPRING, psDX, '5NN AC123', '', SExchangeImproperArktikaMember);
   CheckRefusal(PCC, psDX, '5NN TT7', '', SExchangeImproperPCCSerial);
   CheckRefusal(PCC, psDX, '5NN TT7M', '', SExchangeImproperPCCSerial);
   CheckRefusal(PCC, psDX, '5NN TT7/M', '', SExchangeImproperPCCSerial);
   CheckRefusal(PCC, psDX, '5NN TT7 M', '', SExchangeImproperPCCSerial);
   CheckRefusal(PCC, psDX, '5NN TX7', 'TX7', SExchangeImproperPCCSerial);
   CheckRefusal(ARKTIKA_SPRING, psDX, '599 AC123', '', SExchangeImproperArktikaMember);
   CheckRefusal(ARKTIKA_SPRING, psDX, '599 123 XQZ', 'XQZ', SExchangeImproperArktikaMember);
   CheckRefusal(PCC, psDX, '599 123M', '', SExchangeImproperPCCSerial);
   CheckRefusal(PCC, psDX, '599 123/M', '', SExchangeImproperPCCSerial);
   CheckRefusal(PCC, psDX, '599 123 XQZ', 'XQZ', SExchangeImproperPCCSerial);
   CheckRefusal(ARRLDXCW, psUS, '599 1K', '', SExchangeImproperARRLDXPower);
   CheckRefusal(ARRLDXCW, psUS, '599 XQZ', 'XQZ', SExchangeImproperARRLDXPower);
   CheckRefusal(ARRLDXSSB, psVE, '59 KW', '', SExchangeImproperARRLDXPower);
   CheckRefusal(ARRLDXSSB, psVE, '59 CT', 'CT', SExchangeImproperARRLDXPower);
   (* A DX entrant receives a state: the power rule is not asked. *)
   CheckRefusal(ARRLDXCW, psDX, '599 CT', '', SExchangeImproperARRLDXPower);
   (* LABRE with no session table: continents and the RS(T) only. *)
   CheckRefusal(LABRE, psDX, '59 SA', '', SExchangeImproperLABREStateOrContinent);
   CheckRefusal(LABRE, psDX, '59 XQZ', 'XQZ', SExchangeImproperLABREStateOrContinent);
end;

procedure TReceivedWordRulingsTests.RunAllTests;
begin
   Test_ArktikaWords;
   Test_CWCutNumbers;
   Test_ArktikaPassesCutNumbersAsDigits;
   Test_PCCWords;
   Test_ARRLDXPowerWords;
   Test_EachContestRefusesWithItsMessage;
end;

end.
