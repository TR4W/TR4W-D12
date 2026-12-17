(*
 Copyright Thomas M. Schaefer, NY4I (c) 2026.

 This file is part of TR4W  (TEST)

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

(* THE VIRGINIA QSO PARTY'S 2026 RULES (#88 round 3, checked
  2026-10-26). The sponsor's text is docs/ContestRules/QSOParties/
  Virginia/VA-QSO-PARTY-Rules.txt; the test quotes the rule it holds:
  Virginia is not one of a Virginia entrant's state multipliers. *)
unit uTestContestVirginiaQP;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TContestVirginiaQPTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_VirginiaIsNoStateMultiplierInState;
      procedure Test_VirginiaPointsAndModes;
      procedure Test_VirginiaBands;
      procedure Test_VirginiaCountyLineIsOneQSO;
      procedure Test_VirginiaRealEngineDX;
      procedure Test_VirginiaMobileOrRoverScoresThree;
      procedure Test_VirginiaOutOfStateWorksCountiesAndCitiesOnly;
      procedure Test_OnlyVirginiaStatesItsHostAreaWords;
   end;

implementation

uses
   SysUtils,
   VC,
   uContestBase,
   uContestRegistry,
   uContestStateQSOPartyBase,
   uTestContestObjects,
   uTestQSOPartyEngine,
   uTestQSOPartyRules,
   (* SExchangeOutOfStateWorksVirginiaCountiesOnly, SExchangeOutOfStateWorksHostOnly *)
   uAppStrings,
   (* TC_IMPROPERDOMESITCQTH -- the engine's shared stem *)
   uTR4WStrings,
   (* ContestsToWalk, ClassOverridesTheBase, ContestWho, IsLegacyContest *)
   uTestRegisteredContests,
   (* ExchangeErrorMessage -- the engine's refusal text *)
   LogStuff;

(* The code behind aObj's HostAreaRefusalText -- uTestRegisteredContests.
   ClassOverridesTheBase. *)
type
   THostAreaRefusalTextMethod = function: string of object;

function HostAreaRefusalTextCode(aObj: TContestBase): CodePointer;
var
   method: THostAreaRefusalTextMethod;
begin
   method := aObj.HostAreaRefusalText;
   Result := TMethod(method).Code;
end;

(* ONLY VIRGINIA STATES ITS OWN HOST-AREA WORDS -- 2026-12-16. Every other
   contest keeps the shared texts (the engine's '(NC: work VA stations only)'
   shape and the party base's SExchangeOutOfStateWorksHostOnly); a contest
   that starts stating its own fails here by name, and joins this test with
   its own pin. *)
procedure TContestVirginiaQPTests.Test_OnlyVirginiaStatesItsHostAreaWords;
var
   identities: TContestIdentityList;
   k: integer;
begin
   BeginTest('Test_OnlyVirginiaStatesItsHostAreaWords');
   CheckEquals(SExchangeOutOfStateWorksVirginiaCountiesOnly,
               ContestHostAreaRefusalText(ContestIdentity(VAQP)), 'VAQP states its words');
   CheckEquals('', ContestHostAreaRefusalText(nil), 'no contest: the shared words');
   identities := ContestsToWalk;
   for k := 0 to High(identities) do
      begin
      if IsLegacyContest(identities[k], VAQP) then
         begin
         CheckTrue(ClassOverridesTheBase(identities[k], @HostAreaRefusalTextCode),
                   'VAQP overrides HostAreaRefusalText');
         Continue;
         end;
      CheckFalse(ClassOverridesTheBase(identities[k], @HostAreaRefusalTextCode),
                 ContestWho(identities[k]) + ' keeps the shared host-area words');
      CheckEquals('', identities[k].HostAreaRefusalText,
                  ContestWho(identities[k]) + ' answers the shared words');
      end;
end;

(* "QSO's count 1 point per Phone, 2 points per CW, 2 points per digital
   mode (RTTY, PSK31,etc.)". FM is phone. Every mode is credited. *)
procedure TContestVirginiaQPTests.Test_VirginiaPointsAndModes;
var
   identity: TContestBase;
   inState: boolean;
begin
   BeginTest('Test_VirginiaPointsAndModes');
   identity := ContestIdentity(VAQP);
   for inState := False to True do
      begin
      CheckEquals(1, PartyPoints(VAQP, inState, Band20, Phone, eSSB), 'phone is 1');
      CheckEquals(1, PartyPoints(VAQP, inState, Band2, FM, eFM), 'FM is phone: 1');
      CheckEquals(2, PartyPoints(VAQP, inState, Band20, CW, eCW), 'CW is 2');
      CheckEquals(2, PartyPoints(VAQP, inState, Band20, Digital, eRTTY), 'RTTY is 2');
      CheckEquals(2, PartyPoints(VAQP, inState, Band20, Digital, eFT8), 'FT8 is a digital mode: 2');
      end;
   CheckTrue(ContestCreditsMode(identity, CW, eCW), 'CW credited');
   CheckTrue(ContestCreditsMode(identity, Phone, eSSB), 'phone credited');
   CheckTrue(ContestCreditsMode(identity, FM, eFM), 'FM credited');
   CheckTrue(ContestCreditsMode(identity, Digital, eFT8), 'digital credited');
end;

(* "160 meters and up, except no WARC band QSO's permitted." *)
procedure TContestVirginiaQPTests.Test_VirginiaBands;
var
   identity: TContestBase;
   b: BandType;
begin
   BeginTest('Test_VirginiaBands');
   identity := ContestIdentity(VAQP);
   CheckTrue(identity.VHFBandsEnabled, 'the VHF bands can be reached');
   for b := Low(BandType) to High(BandType) do
      begin
      if not (b in [AllBands, NoBand]) then
         begin
         CheckTrue(identity.UsesBand(b) = not (b in [Band30, Band17, Band12]),
                   'band ' + IntToStr(Ord(b)) + ' is credited exactly when it is not WARC');
         end;
      end;
   CheckEquals(0, PartyPoints(VAQP, True, Band12, CW, eCW), '12 m scores 0');
   CheckEquals(2, PartyPoints(VAQP, True, Band6, CW, eCW), '6 m scores');
end;

(* "Stations on County or Independent City lines count as one QSO and one
   County/Independent City multiplier." *)
procedure TContestVirginiaQPTests.Test_VirginiaCountyLineIsOneQSO;
var
   contestObject: TContestBase;
   party: TContestStateQSOPartyBase;
   msg: string;
begin
   BeginTest('Test_VirginiaCountyLineIsOneQSO');
   contestObject := Make(VAQP);
   try
      party := contestObject as TContestStateQSOPartyBase;
      CheckEquals(0, party.CountyLineCountiesMax, 'no county line');
      CheckTrue(party.ValidateQTHCount(1, msg), 'one county');
      CheckFalse(party.ValidateQTHCount(2, msg), 'two are refused');
   finally
      contestObject.Free;
   end;
end;

(* "Virginia ... multipliers are ... DX entities. No extra DX multiplier for
   U.S. (including Alaska and Hawaii), Virginia, and Canada." In state only;
   the received column of a DX station is DX ("State, Province or "DX" for
   others"). *)
procedure TContestVirginiaQPTests.Test_VirginiaRealEngineDX;
var
   engine: TQSOPartyEngine;
   rx: ContestExchange;
   accepted: boolean;
begin
   BeginTest('Test_VirginiaRealEngineDX');
   engine := TQSOPartyEngine.Create(ContestHandleOf(VAQP));
   try
      engine.Activate(True);
      (* A DX STATION SENDS THE WORD DX (the 2026 rules: "State, Province or
         "DX" for others"; NY4I, 2026-12-16) -- since that day a Virginia
         entrant's typed prefix is refused (SExchangeImproperVAQPLocation),
         so '12 DL' is no longer the entry; the entity still comes from the
         call. *)
      engine.Enter('DL1AAA', '12 DX', Band20, CW, eCW, accepted, rx);
      CheckTrue(accepted, 'a Virginia entrant logs a DX country: ' + string(ExchangeErrorMessage));
      CheckTrue(rx.DXMult, 'its entity is a DXCC multiplier');
      CheckEquals('0012 DX', Trim(PartyReceivedCabrilloColumn(ContestHandleOf(VAQP), rx)),
                  'and the received column says DX');
      (* THE ENGINE'S PARSER PUTS THE CALL'S COUNTRY ID IN QTHString FOR A DX
         CALL, whatever was typed, so the class reads the word DX from the
         typed text. A typed prefix or a state is still refused, in
         Virginia's words (new calls: no dupe of the QSO above). *)
      engine.Enter('DL2BBB', '16 DL', Band20, CW, eCW, accepted, rx);
      CheckFalse(accepted, 'a DX station''s typed prefix is refused');
      CheckEquals(SExchangeImproperVAQPLocation, string(ExchangeErrorMessage),
                  'a typed prefix: Virginia''s location words');
      engine.Enter('DL3CCC', '17 NC', Band20, CW, eCW, accepted, rx);
      CheckFalse(accepted, 'a DX call typed with a state is refused');
      CheckEquals(SExchangeImproperVAQPLocation, string(ExchangeErrorMessage),
                  'a DX call with a state: Virginia''s location words');
      engine.Enter('KL7AA', '13 AK', Band20, CW, eCW, accepted, rx);
      CheckTrue(accepted, 'Alaska is a state');
      CheckFalse(rx.DXMult, 'and no DX entity');
      engine.Activate(False);
      engine.Enter('DL1AAA', '14 DL', Band20, CW, eCW, accepted, rx);
      CheckFalse(accepted, 'an entrant outside Virginia cannot work DX');
   finally
      engine.Free;
   end;
end;

(* AN ENTRANT OUTSIDE VIRGINIA WORKS VIRGINIA COUNTIES AND CITIES ONLY, AND IS
   TOLD SO IN THOSE WORDS (NY4I, 2026-12-16): "QSO number + Virginia County or
   Independent City" from VA stations. Through the real engine: a county
   (FFX) and an independent city (ALX, va_cty.dom's Alexandria City) are
   taken; another state and an unknown word are refused (by the engine's
   parser, in its own words -- an open seam); a DX station, which the parser
   takes, is refused by the party's host-area rule with
   SExchangeOutOfStateWorksVirginiaCountiesOnly, never the shared
   "work VA stations only". *)
procedure TContestVirginiaQPTests.Test_VirginiaOutOfStateWorksCountiesAndCitiesOnly;
var
   engine: TQSOPartyEngine;
   rx: ContestExchange;
   accepted: boolean;
begin
   BeginTest('Test_VirginiaOutOfStateWorksCountiesAndCitiesOnly');
   engine := TQSOPartyEngine.Create(ContestHandleOf(VAQP));
   try
      engine.Activate(False);
      engine.Enter('W4OAA', '21 FFX', Band20, CW, eCW, accepted, rx);
      CheckTrue(accepted, 'a Virginia county is taken: ' + string(ExchangeErrorMessage));
      engine.Enter('W4ODD', '24 ALX', Band20, CW, eCW, accepted, rx);
      CheckTrue(accepted, 'an independent city (Alexandria) is taken: ' + string(ExchangeErrorMessage));
      (* A W/VE CALL'S QTH IS JUDGED FIRST BY THE ENGINE'S PARSER
         (LOGSTUFF.RefuseDomesticQTH). Another state is a place the contest
         knows (va.dom) that this entrant may not work -- the host-area
         reason -- and since 2026-12-16 the engine asks the contest's own
         words for it (TContestBase.HostAreaRefusalText): Virginia's, not
         the shared 'Improper domestic QTH!! (NC: work VA stations only)'. *)
      engine.Enter('W4OBB', '22 NC', Band20, CW, eCW, accepted, rx);
      CheckFalse(accepted, 'another state is refused');
      CheckEquals(SExchangeOutOfStateWorksVirginiaCountiesOnly, string(ExchangeErrorMessage),
                  'another state: the engine''s refusal is in Virginia''s words');
      (* AN UNKNOWN WORD IS NO HOST-AREA CASE: the engine's shared "not in
         the list" text stands. *)
      engine.Enter('W4OCC', '23 XQZ', Band20, CW, eCW, accepted, rx);
      CheckFalse(accepted, 'an unknown word is refused');
      CheckTrue(Pos(TC_IMPROPERDOMESITCQTH, string(ExchangeErrorMessage)) = 1,
                'an unknown word: the shared improper-QTH text (' + string(ExchangeErrorMessage) + ')');
      CheckTrue(string(ExchangeErrorMessage) <> SExchangeOutOfStateWorksVirginiaCountiesOnly,
                'an unknown word: not the host-area words');
      (* A DX CALL passes the parser and meets the party's host-area rule,
         which speaks in Virginia's words. *)
      engine.Enter('DL1OEE', '25 DL', Band20, CW, eCW, accepted, rx);
      CheckFalse(accepted, 'a DX station is refused');
      CheckEquals(SExchangeOutOfStateWorksVirginiaCountiesOnly, string(ExchangeErrorMessage),
                  'in Virginia''s words');
      CheckTrue(Format(SExchangeOutOfStateWorksHostOnly, ['VA']) <>
                SExchangeOutOfStateWorksVirginiaCountiesOnly,
                'not the shared message');
   finally
      engine.Free;
   end;
end;

(* "Virginia Mobile, Rover, Expedition, and Fixed Station multipliers are
   the total number of Virginia counties, Virginia Independent cities, U.
   S. States (except Virginia), Canadian Provinces, and DX entities."
   va.dom includes the shared S50.DOM, so it gives VA the
   multiplier VA; a Virginia entrant's QSO with it earns none.
   Another state and a county still count, and outside Virginia the
   rule is not asked. *)
procedure TContestVirginiaQPTests.Test_VirginiaIsNoStateMultiplierInState;
var
   host: string;
begin
   BeginTest('Test_VirginiaIsNoStateMultiplierInState');
   host := InStateMultiplierOf(VAQP, 'VA');
   CheckEquals('VA', host, 'va.dom gives VA the multiplier VA (S50.DOM)');
   CheckFalse(CountsForEntrant(VAQP, True, host, rmDomestic),
              'in state: Virginia is no multiplier');
   CheckFalse(CountsForEntrant(VAQP, True, 'Va', rmDomestic),
              'in the file''s own spelling either');
   CheckTrue(CountsForEntrant(VAQP, True, InStateMultiplierOf(VAQP, 'NC'), rmDomestic),
             'NC is');
   CheckTrue(CountsForEntrant(VAQP, True, InStateMultiplierOf(VAQP, 'ACC'), rmDomestic),
             'a county is');
   CheckTrue(CountsForEntrant(VAQP, False, host, rmDomestic),
             'outside Virginia the rule is not asked');
end;

(* "3 points per contact made with a Virginia Mobile, Expedition, or Rover.
   ... Mobile, Rover, and Expedition stations must use appropriate suffix in
   call sign." Through the real engine, both sides of the state line: a /M
   or /R station in a Virginia county scores 3 in any mode; a /M station in
   another state, and a /MM station in Virginia, score by mode. *)
procedure TContestVirginiaQPTests.Test_VirginiaMobileOrRoverScoresThree;
var
   engine: TQSOPartyEngine;
   rx: ContestExchange;
   accepted: boolean;
   inState: boolean;
   prefix: string;
begin
   BeginTest('Test_VirginiaMobileOrRoverScoresThree');
   engine := TQSOPartyEngine.Create(ContestHandleOf(VAQP));
   try
      for inState := False to True do
         begin
         (* Calls differ between the two halves, so no QSO is a dupe of one
            the other half logged. *)
         if inState then
            begin
            prefix := 'W4';
            end
         else
            begin
            prefix := 'K4';
            end;
         engine.Activate(inState);
         engine.Enter(prefix + 'AAA/M', '11 FFX', Band20, Phone, eUSB, accepted, rx);
         CheckTrue(accepted, 'a Virginia mobile is taken');
         CheckEquals(3, Integer(rx.QSOPoints), 'a Virginia mobile on phone: 3, not 1');
         engine.Enter(prefix + 'BBB/R', '12 ACC', Band40, CW, eCW, accepted, rx);
         CheckTrue(accepted, 'a Virginia rover is taken');
         CheckEquals(3, Integer(rx.QSOPoints), 'a Virginia rover on CW: 3');
         engine.Enter(prefix + 'CCC', '13 FFX', Band20, Phone, eUSB, accepted, rx);
         CheckEquals(1, Integer(rx.QSOPoints), 'a fixed Virginia station on phone: 1');
         end;
      engine.Activate(True);
      engine.Enter('W4EEE/M', '15 NC', Band20, Phone, eUSB, accepted, rx);
      CheckTrue(accepted, 'a Virginia entrant works a North Carolina mobile');
      CheckEquals(1, Integer(rx.QSOPoints), 'not a VIRGINIA mobile: phone 1');
   finally
      engine.Free;
   end;
end;

procedure TContestVirginiaQPTests.RunAllTests;
begin
   Test_VirginiaMobileOrRoverScoresThree;
   Test_VirginiaIsNoStateMultiplierInState;
   Test_VirginiaPointsAndModes;
   Test_VirginiaBands;
   Test_VirginiaCountyLineIsOneQSO;
   Test_VirginiaRealEngineDX;
   Test_VirginiaOutOfStateWorksCountiesAndCitiesOnly;
   Test_OnlyVirginiaStatesItsHostAreaWords;
end;

end.
