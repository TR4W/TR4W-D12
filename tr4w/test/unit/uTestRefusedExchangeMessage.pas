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

(* A REFUSED EXCHANGE ALWAYS SAYS WHY -- issue 509, NY4I: "I should still get a
  message on what is wrong."

  Sweepstakes refused an unknown section and a missing serial with no message,
  so Enter did nothing. Each has its own words now, and ParametersOkay gives a
  general message for any contest whose parser refuses without one.

  THROUGH THE ENGINE (uTestEngineEntry's Enter): the words taken out of an
  exchange before a parser sees it are part of what an operator types. *)
unit uTestRefusedExchangeMessage;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TRefusedExchangeMessageTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_SweepstakesNamesTheUnknownSectionAndTheMissingSerial;
      procedure Test_ARefusalWithNoReasonNamesTheExchange;
      procedure Test_AnEmptyExchangeIsStillRefusedInSilence;
      procedure Test_EveryContestSaysWhyItRefused;
   end;

implementation

uses
   (* cpHIGH. Before VC, so VC's names win where they overlap. *)
   uSettingsModel,
   SysUtils,
   VC,
   uContestBase,
   uContestRegistry,
   uTestRegisteredContests,
   (* OnDeckCall *)
   LogWind,
   LogStuff,
   MainUnit,
   (* Enter, SetUpSession, RestoreSession, LoadCountryFile. LAST. *)
   uTestEngineEntry;

procedure TRefusedExchangeMessageTests.Test_SweepstakesNamesTheUnknownSectionAndTheMissingSerial;
const
   RUNNINGS: array[0..1] of ContestType = (ARRLSSCW, ARRLSSSSB);
var
   k: integer;
   update: boolean;
   savedUpdate: boolean;

   procedure Refused(const aExch, aMessage, aToken: string);
   var
      rx: ContestExchange;
      accepted: boolean;
      name: string;
   begin
      name := string(ContestTypeSA[RUNNINGS[k]]) + ' "' + aExch + '", call update ' +
              BoolToStr(update, True);
      accepted := Enter('K1ABC', aExch, rx);
      CheckFalse(accepted, name + ': refused');
      CheckEquals(aMessage, string(ExchangeErrorMessage), name + ': the message');
      CheckEquals(aToken, string(ExchangeErrorToken), name + ': the caret''s word');
   end;

   procedure Taken(const aExch: string);
   var
      rx: ContestExchange;
      accepted: boolean;
   begin
      accepted := Enter('K1ABC', aExch, rx);
      CheckTrue(accepted, aExch + ' is taken: ' + string(ExchangeErrorMessage));
      CheckEquals('', string(ExchangeErrorMessage), aExch + ': nothing to say');
   end;

begin
   BeginTest('Test_SweepstakesNamesTheUnknownSectionAndTheMissingSerial');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   for k := Low(RUNNINGS) to High(RUNNINGS) do
      begin
      SetUpSession(RUNNINGS[k], DomesticCountriesARRLSections, 'arrlsect.dom');
      savedUpdate := Settings.CallWindow.CallsignUpdateEnable;
      try
         for update := False to True do
            begin
            Settings.CallWindow.CallsignUpdateEnable := update;
            Taken('59A WCF 80');

            (* NY4I's two. *)
            Refused('59A DP1 80', 'Invalid ARRL Section (DP1 not in arrlsect.dom)', 'DP1');
            Refused('59A DX 80', 'Invalid ARRL Section (DX not in arrlsect.dom)', 'DX');
            (* The check joined to the section, and the other order. *)
            Refused('59A 80XYZ', 'Invalid ARRL Section (XYZ not in arrlsect.dom)', 'XYZ');
            Refused('80 XYZ 59A', 'Invalid ARRL Section (XYZ not in arrlsect.dom)', 'XYZ');

            Refused('A 92 WCF', 'Missing serial number', '');
            Refused('WCF A 92', 'Missing serial number', '');

            (* THE REASONS THAT CAME FIRST STILL DO. *)
            Refused('59', 'Missing precedence (Q A B U M S)', '');
            Refused('59 80 XYZ', 'Missing precedence (Q A B U M S)', '');
            Refused('59A XYZ', 'Missing check (two digits)', '');
            Refused('59A 80', 'Missing section', '');
            (* An ambiguous serial leaves no caret on the section. *)
            Refused('43 M 31 XYZ', 'Ambiguous exchange - enter 43M or 31M to resolve', '');
            end;
      finally
         Settings.CallWindow.CallsignUpdateEnable := savedUpdate;
         RestoreSession;
      end;
      end;
end;

(* THE NET ITSELF: a contest whose parser refuses without a word. A callsign
   alone in the exchange is taken as the corrected call, which leaves the
   parser nothing -- and the operator typed something, so he is told. *)
procedure TRefusedExchangeMessageTests.Test_ARefusalWithNoReasonNamesTheExchange;
var
   rx: ContestExchange;
   accepted: boolean;
   savedUpdate: boolean;
begin
   BeginTest('Test_ARefusalWithNoReasonNamesTheExchange');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   SetUpSession(CQWWCW, [], '');
   savedUpdate := Settings.CallWindow.CallsignUpdateEnable;
   try
      Settings.CallWindow.CallsignUpdateEnable := True;
      accepted := Enter('K1ABC', 'W1AW', rx);
      CheckFalse(accepted, 'a call alone is no CQ WW exchange');
      CheckEquals('Exchange not understood: W1AW', string(ExchangeErrorMessage), 'the text is named');
      CheckEquals('', string(ExchangeErrorToken), 'no one word is at fault');

      accepted := Enter('K1ABC', '599 5', rx);
      CheckTrue(accepted, '599 5 is taken');
      CheckEquals('', string(ExchangeErrorMessage), 'and the message is cleared');
   finally
      Settings.CallWindow.CallsignUpdateEnable := savedUpdate;
      RestoreSession;
   end;
end;

(* ISSUE 292: the first Enter, and LOG WITH SINGLE ENTER, reach an empty
   exchange by design. An on-deck call alone leaves it empty too. *)
procedure TRefusedExchangeMessageTests.Test_AnEmptyExchangeIsStillRefusedInSilence;
const
   EMPTY_TEXTS: array[0..2] of string = ('', '   ', '/W1AW');
var
   rx: ContestExchange;
   accepted: boolean;
   i: integer;
begin
   BeginTest('Test_AnEmptyExchangeIsStillRefusedInSilence');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   SetUpSession(ARRLSSCW, DomesticCountriesARRLSections, 'arrlsect.dom');
   try
      for i := Low(EMPTY_TEXTS) to High(EMPTY_TEXTS) do
         begin
         accepted := Enter('K1ABC', EMPTY_TEXTS[i], rx);
         CheckFalse(accepted, '"' + EMPTY_TEXTS[i] + '": refused');
         CheckEquals('', string(ExchangeErrorMessage), '"' + EMPTY_TEXTS[i] + '": in silence');
         end;
   finally
      OnDeckCall := '';
      RestoreSession;
   end;
end;

(* EVERY REGISTERED CONTEST, a domestic and a DX call, and texts no contest
   takes whole (some take one of them; those are not refusals). *)
procedure TRefusedExchangeMessageTests.Test_EveryContestSaysWhyItRefused;
const
   CALLS: array[0..1] of string = ('W1AW', 'DL1ABC');
   TEXTS: array[0..8] of string = ('??', 'ZZZZZ', '599', '1 2', '0 0 0', 'A 92 WCF',
                                   '59A DP1 80', '599 QQQQQ', 'QQQQQ 599 88888');
var
   contests: TContestIdentityList;
   k, c, t: integer;
   refusals: integer;
   general: integer;
   domFile: string;
   rx: ContestExchange;
   accepted: boolean;
begin
   BeginTest('Test_EveryContestSaysWhyItRefused');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   refusals := 0;
   general := 0;
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      domFile := '';
      if ContestUsesDomesticFile(contests[k]) and
         (contests[k].DomesticFileName <> '') then
         begin
         domFile := contests[k].DomesticFileName + '.dom';
         end;
      SetUpSession(HandleOf(contests[k]), DomesticCountriesKVEKH6KL, domFile);
      try
         for c := Low(CALLS) to High(CALLS) do
            begin
            for t := Low(TEXTS) to High(TEXTS) do
               begin
               accepted := Enter(CALLS[c], TEXTS[t], rx);
               if not accepted then
                  begin
                  Inc(refusals);
                  CheckTrue(ExchangeErrorMessage <> '',
                            ContestWho(contests[k]) + ' refused "' + TEXTS[t] + '" from ' +
                            CALLS[c] + ' and did not say why');
                  if Pos('Exchange not understood', string(ExchangeErrorMessage)) = 1 then
                     begin
                     Inc(general);
                     end;
                  end;
               end;
            end;
      finally
         RestoreSession;
      end;
      end;
   WriteLn('[509] ', Length(contests), ' contests, ', refusals, ' refusals, ', general,
           ' of them with the general message');
   CheckTrue(refusals > Length(contests), 'the texts are refused often enough to test anything');
end;

procedure TRefusedExchangeMessageTests.RunAllTests;
begin
   Test_SweepstakesNamesTheUnknownSectionAndTheMissingSerial;
   Test_ARefusalWithNoReasonNamesTheExchange;
   Test_AnEmptyExchangeIsStillRefusedInSilence;
   Test_EveryContestSaysWhyItRefused;
end;

end.
