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

(* ARRL INTERNATIONAL DX -- WHAT CW AND PHONE SHARE.

  THE FAMILY SHAPE IS TR4QT'S, and deliberately so. NY4I pointed at
  src/contests/ARRLDXBase.{h,cpp} with ARRLDXCWContest and ARRLDXPhoneContest
  beside it: a base holding the rules both modes share, and a thin subclass per
  mode carrying only identity and mode validation. That is the right
  decomposition and there is no reason to invent a different one.

  WHAT IS TAKEN FROM TR4QT IS THE STRUCTURE, NOT THE RULES. The standing note on
  that project is that it is useful ABOVE the engine and is "never" an authority
  on scoring, multipliers or exchange -- it is a reimplementation, not a
  specification, and not independent corroboration of anything.

  AND THE TWO PROGRAMS GENUINELY DIFFER HERE, WHICH IS WHY THAT MATTERS.
  TR4QT's ARRLDXBase says "W/VE stations may ONLY work DX stations", and it
  means it literally -- NY4I, 2026-09-02: "when TR4QT says we do not work them,
  we never been we will not allow it to be logged. But they would be zero
  points as TR4W does today." TR4QT REFUSES THE CONTACT; TR4W LOGS IT AT ZERO
  POINTS and sets InhibitMults.

  THIS CODE KEEPS TR4W'S BEHAVIOUR, and test-contest-factory.sh holds it to it
  byte for byte. Whether TR4W should instead refuse the entry is a DECISION,
  not a port detail: it changes what an operator can do at the keyboard, and it
  is the kind of thing that has to be right in a contest rather than discovered
  in one. TR4QT expresses the refusal through isValidQSO, which is on the list
  of virtuals TContestBase grows into -- so there is somewhere for it to go
  when the decision is made.

  The rules below are LOGSTUFF's ARRLDXQSOPointMethod arm, moved verbatim
  (the arm was deleted at M10 S3; see git history or the D7 tree).

  CHOSEN AS THE FIRST FAMILY BECAUSE IT IS PROVABLE, not because it is easy.
  arrl_dx_cw_2025_ny4i is a 66-QSO golden-corpus set with a D7-written
  reference.

  THE SCORING IS THE ARRLDXQSOPointMethod ARM, MOVED VERBATIM. Not tidied, not
  restructured: the point of the first move is to show the seam carries
  behaviour unchanged, and any difference in the exported Cabrillo would then be
  the SEAM rather than an improvement someone made on the way past.

  THE RULE: W/VE WORK DX, DX WORK W/VE. Three points either way; a W station
  working another W scores nothing AND inhibits multipliers, which is the part
  worth noticing -- the arm sets InhibitMults, so scoring and multipliers are
  not as separable here as the base class's comment would like. That coupling is
  inherited from the legacy code and is left exactly as it was; untangling it is
  a change of behaviour and belongs in its own commit, against its own
  measurement. *)
unit uContestARRLDXBase;

{$I tr4w.inc}

interface

uses
   VC, uContestBase;

type
   TContestARRLDXBase = class(TContestBase)
   protected
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;

      (* THE FLAG SET IS THE FAMILY'S RULE -- both modes run under one set
         of rules, so it is stated once, here (M10 S5). See
         TContestBase.GetFlags. *)
      function GetFlags: TContestFlags; override;

      (* THE RECEIVED-EXCHANGE FIELDS ARE THE FAMILY'S, AND THE STATION'S --
         see TContestBase.GetReceivedExchangeFields (M11 S9a). Stated once,
         here, as DescribeSession is; each mode's GetExchangeKind still
         states the trait. *)
      function GetReceivedExchangeFields: ExchangeInformationRecord; override;
      function ParseReceivedExchangeFormat(const aText: string;
                                           aParsers: TExchangeParsers;
                                           var aExch: ContestExchange): boolean; override;
   public
      (* A W/VE ENTRANT'S RECEIVED POWER IS CHECKED -- see the body. *)
      function ParseReceivedExchange(const aText: string;
                                     const aSession: TReceivedExchangeSession;
                                     var aExch: ContestExchange;
                                     out aErrorMessage: string): boolean; override;
   protected
      procedure WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters); override;
   private
      (* THE STATION AS IT SENDS: for an entrant outside the USA and Canada
         the power takes MY STATE's place -- see the body. *)
      function AsSent(const aMy: TMyStationExchange): TMyStationExchange;
   public
      (* THE NEW CONTEST DIALOG'S PROMPTS -- the row follows the call. *)
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
      (* A POWER THE SETTING WOULD REFUSE STOPS AT THE DIALOG -- see the
         body. *)
      function NewContestValueRefusal(aField: TNewContestField;
                                      const aValue: string): string; override;


      function GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                       const aQso: ContestExchange;
                                       const aCtx: TCabrilloQSOContext): string; override;
      function GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                           const aQso: ContestExchange;
                                           const aCtx: TCabrilloQSOContext): string; override;
      function GetADIFSentExchange(const aMy: TMyStationExchange;
                                   const aQso: ContestExchange): string; override;
      (* WHAT WE SEND, IN ORDER -- see TSentExchange. *)
      procedure DescribeSentExchange(aSent: TSentExchange); override;
   public
      (* SET-UP -- see TContestBase.DescribeSession. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
   public
      (* THE CANONICAL RECEIVED EXCHANGE -- see
         TContestBase.CanonicalReceivedExchange (M9a). *)
      function CanonicalReceivedExchange(const aQso: ContestExchange): string; override;
   private
      (* DOES THIS ENTRANT COUNT A DX MULTIPLIER? -- the station test
         DescribeSession stated the DX kind under (deleted at M11 S4 part 2);
         HasDXMultiplier, the key and the country list ask it, so the answers
         cannot disagree (M11 S4). *)
      function CountsDXMultiplier: boolean;
   public
      (* DOES IT HAVE A DX MULTIPLIER AT THIS STATION? -- see
         TContestBase.HasDXMultiplier (M11 S4 part 2). *)
      function HasDXMultiplier: boolean; override;
      (* THE DX MULTIPLIER -- see TContestBase.DXMultiplierKey (M11 S4). *)
      function DXMultiplierKey(const aQso: ContestExchange;
                               out aKey: DXMultiplierString): boolean; override;
      (* THE CTY COUNTRY LIST -- see TContestBase.CountryMode (M11 S4). *)
      function CountryMode: CountryModeType; override;
   public
      (* THE DOMESTIC FILE -- see TContestBase.UsesDomesticFile (M11 S6). *)
      function UsesDomesticFile: boolean; override;
      (* SEVERAL QTHs FROM ONE ENTRY -- see TContestBase.LogsSeveralQTHsFromOneEntry (M11 S7). *)
      function LogsSeveralQTHsFromOneEntry: boolean; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesDomesticQTH: boolean; override;
   protected
      (* THE SPONSOR'S LOG PORTAL -- see TContestBase.SubmitsLogToARRL. *)
      function GetSubmitsLogToARRL: boolean; override;
   public
      (* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns. *)
      function LogColumns: TLogColumnSet; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
   end;

implementation

uses
   uCabrilloExchange,
   uDXMultiplierKey,
   uExchangeFields,
   uAppStrings,     (* the two New Contest prompts *)
   uStationFieldCheck, (* PowerClassIsAcceptable -- the setting's rule *)
   uDomesticKey,       (* IsARRLDXPowerWord, NextExchangeWord *)
   SysUtils,
   uCanonicalExchange;

(* THE SENT POWER, FROM MY POWER (NY4I, 2026-11-27: "use power"). A QSO
   carries the power it was sent with; a log made before MY POWER existed
   holds it in the state, which is what is left when there is no power. *)
function TContestARRLDXBase.AsSent(const aMy: TMyStationExchange): TMyStationExchange;
begin
   Result := aMy;
   if (not CountsDXMultiplier) and
      (aMy.MyPowerClass <> '') then
      begin
      Result.MyState := aMy.MyPowerClass;
      end;
end;

(* ONE ROW, CHOSEN BY THE CALL: a W or VE station sends its state or province,
   anyone else (KH6 and KL7 included) its power. With the call not yet known
   both are asked -- TNewContestPrompts.MyCountry. *)
procedure TContestARRLDXBase.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   if (aPrompts.MyCountry = '') or
      IsUSAOrCanadaCountry(ShortString(aPrompts.MyCountry)) then
      begin
      aPrompts.AskFieldWithComment(SNewContestEnterStateSent, ncfMyState);
      end;
   if (aPrompts.MyCountry = '') or
      (not IsUSAOrCanadaCountry(ShortString(aPrompts.MyCountry))) then
      begin
      aPrompts.AskFieldWithComment(SNewContestEnterPowerSent, ncfMyPower);
      end;
end;

(* Asked of MY POWER with the setting's own rule. A value that rule refuses
   is not applied to the new log, which says so only in tr4w.log -- so '1 KW'
   let OK through and left the log with no power. *)
function TContestARRLDXBase.NewContestValueRefusal(aField: TNewContestField;
                                                   const aValue: string): string;
begin
   Result := inherited NewContestValueRefusal(aField, aValue);
   if (Result = '')             and
      (aField = ncfMyPower)     and
      (not PowerClassIsAcceptable(aValue)) then
      begin
      Result := SStationFieldPower;
      end;
end;

(* THE EXCHANGE IS RST AND EITHER A STATE OR A POWER.

   W/VE send their state or province; DX send their power. Which one you send
   follows from who you are (AsSent). WHICH ONE YOU RECEIVE is the other: a W
   or VE entrant's QSO holds the worked station's power in Power; anyone
   else's holds its state or province in QTHString. Until 2026-11-27 both
   sides wrote Power, so a DX entrant's received column was blank.

   THE FOC MARATHON HALF OF THE LEGACY ARM IS NOT HERE. RSTPowerExchange is
   shared, and inside it sat `if Contest = FOCMARATHON` swapping in the FOC
   membership number. That is FOC Marathon's rule, not ARRL DX's, and since M4
   it is TContestFOCMarathon's own -- copying it here would have put one
   contest's rule in another contest's file. *)
function TContestARRLDXBase.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                    const aQso: ContestExchange;
                                                    const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTState(AsSent(aMy), aQso, aCtx);
end;

function TContestARRLDXBase.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                        const aQso: ContestExchange;
                                                        const aCtx: TCabrilloQSOContext): string;
var
   location: string;
begin
   if CountsDXMultiplier then
      begin
      Result := CabrilloReceivedRSTPower(aMy, aQso, aCtx);
      end
   else
      begin
      location := string(aQso.QTHString);
      if location = '' then
         begin
         location := string(aQso.DomesticQTH);
         end;
      Result := UnicodeFormat('%-3s %-7s', [aCtx.RSTReceived, location]);
      end;
end;

function TContestARRLDXBase.GetADIFSentExchange(const aMy: TMyStationExchange;
                                                const aQso: ContestExchange): string;
begin
   Result := Format('%-3d %-7s', [aQso.RSTSent, AsSent(aMy).MyState]);
end;

procedure TContestARRLDXBase.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   (* The state, or a DX entrant's power. *)
   aSent.Location(AsSent(aSent.My).MyState);
end;

procedure TContestARRLDXBase.CalculateQSOPoints(var aQso: ContestExchange);
var
   rxCty: CallString;
begin
   (* The legacy routine reads this into a local at the top and every arm uses
      it; keeping the name makes the moved code diff-able against its origin. *)
   rxCty := aQso.QTH.CountryID;

   if (Station.MyCountry = 'K') or (Station.MyCountry = 'VE') then
      begin
      if (rxCty <> 'K') and (rxCty <> 'VE') then
         begin
         aQso.QSOPoints := 3;
         end
      else
         begin
         aQso.QSOPoints := 0;
         aQso.InhibitMults := True;
         end;
      end
   else if (rxCty = 'K') or (rxCty = 'VE') then
      begin
      aQso.QSOPoints := 3;
      end
   else
      begin
      aQso.QSOPoints := 0;
      aQso.InhibitMults := True;
      end;
end;

function TContestARRLDXBase.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfMultByBand];
end;

(* A W OR VE ENTRANT RECEIVES THE RST AND A POWER (RSTPower); ANYONE ELSE THE
   RST, A NUMBER AND A STATE OR PROVINCE (RSTDomesticQTH) -- the two shapes
   DescribeSession chooses between, by the station test CountsDXMultiplier
   asks. M11 S9a. *)
function TContestARRLDXBase.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   if CountsDXMultiplier then
      begin
      Result := ExchangeFieldsRSTPower;
      end
   else
      begin
      Result := ExchangeFieldsRSTQSONumberQTH;
      end;
end;

function TContestARRLDXBase.ParseReceivedExchangeFormat(const aText: string;
                                                        aParsers: TExchangeParsers;
                                                        var aExch: ContestExchange): boolean;
begin
   if CountsDXMultiplier then
      begin
      Result := aParsers.ParseRSTPower(aText, aExch);
      end
   else
      begin
      Result := aParsers.ParseRSTDomesticQTH(aText, aExch);
      end;
end;

(* A W OR VE ENTRANT RECEIVES A POWER (NY4I, 2026-12-16): every word is
   digits and the cut letters T A U N, optionally ending K or KW
   (uDomesticKey.IsARRLDXPowerWord) -- 100, NN, ATT, 1K, K, KW; the RS(T) is
   such a word too. Any other word is refused before the format's parse; the
   power is stored as sent (ParseRSTPower). Asked by the same station test
   the format chooses by (CountsDXMultiplier), so the DX entrant's state or
   province is not asked. *)
function TContestARRLDXBase.ParseReceivedExchange(const aText: string;
                                                  const aSession: TReceivedExchangeSession;
                                                  var aExch: ContestExchange;
                                                  out aErrorMessage: string): boolean;
var
   index: integer;
   word: string;
begin
   if CountsDXMultiplier then
      begin
      index := 1;
      while NextExchangeWord(aText, index, word) do
         begin
         if not IsARRLDXPowerWord(word) then
            begin
            Result := False;
            RefuseReceivedWord(aSession, word, SExchangeImproperARRLDXPower, aErrorMessage);
            Exit;
            end;
         end;
      end;
   Result := inherited ParseReceivedExchange(aText, aSession, aExch, aErrorMessage);
end;

procedure TContestARRLDXBase.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   (* The station test the parse format chooses by: a W or VE entrant
      receives the power exchange and gets no default messages (the old
      `case` had no arm for its shape); anyone else, KH6 included, the
      state-or-serial set. *)
   if not CountsDXMultiplier then
      begin
      aMessages.WriteRSTStateOrQSONumber;
      end;
end;

function TContestARRLDXBase.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := not CountsDXMultiplier;
end;

(* NOTHING IS REGISTERED HERE. A family base is not a contest an operator can
  select, and registering it for both modes -- which is what this unit did
  before the split -- makes "which class serves ARRL-DX-CW" answerable only by
  reading the base. Each mode registers itself, in its own unit. *)

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7a, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation.
   The arm named ARRLDXCW, ARRLDXSSB, one contest in two
   modes, so the family base holds it once. *)
procedure TContestARRLDXBase.DescribeSession(const aStation: TStationContext;
                                             aSession: TSessionDefaults);
begin
   (* A W/VE STATION SENDS POWER AND COUNTS DXCC; EVERYONE ELSE SENDS A STATE
      OR PROVINCE OUT OF S48P14DC. *)
   if (aStation.MyCountry = 'K') or (aStation.MyCountry = 'VE') then
      begin
      aSession.Exchange := RSTPowerExchange;
      end
   else
      begin
      aSession.DomesticFile := 'S48P14DC';
      aSession.Exchange := RSTDomesticQTHExchange;
      (* THE POWER GOES WHERE THE SENT STATE GOES, so the function keys and
         the QSO's record send it. With no power, only a state entered for
         THIS contest stays (an older log's power); the station's everyday
         state is never sent as a power -- the IARU rule. *)
      if aStation.MyPowerClass <> '' then
         begin
         aSession.SentState := aStation.MyPowerClass;
         end
      else if not aStation.MyStateStatedForContest then
         begin
         aSession.SentState := '';
         end;
      end;

   aSession.ContestName := 'ARRL DX Test';
   aSession.AddDomesticCountries(DomesticCountriesKVE);
end;

(* THE CANONICAL RECEIVED EXCHANGE -- uExchangeBuilder's arm for this
   contest, moved here at M9a (2026-10-02): the RST and the state or the
   power. It named ARRLDXCW and ARRLDXSSB, the family, so it is the
   family's. See TContestBase.CanonicalReceivedExchange; the caller
   collapses the whitespace. *)
function TContestARRLDXBase.CanonicalReceivedExchange(const aQso: ContestExchange): string;
begin
   (* The US side sends RST and state, the DX side RST and power; the
      parser puts the state in QTHString and the power in Power, so the one
      the worked station sent is the one that is there. *)
   if Trim(string(aQso.QTHString)) <> '' then
      begin
      Result := RSTReceivedText(aQso) + ' ' + Trim(string(aQso.QTHString));
      end
   else
      begin
      Result := RSTReceivedText(aQso) + ' ' + Trim(string(aQso.Power));
      end;
end;

(* THE STATION TEST -- DescribeSession's, asked of Station. See the declaration. *)
function TContestARRLDXBase.CountsDXMultiplier: boolean;
begin
   Result := IsUSAOrCanadaCountry(Station.MyCountry);
end;

(* DOES IT HAVE A DX MULTIPLIER AT THIS STATION? -- M11 S4 part 2,
   2026-10-14. Yes for a W or VE entrant; none for anyone else, whose
   multiplier is the state or province. Once, on the family base, as the key
   is. This is the station test the session's DX kind was chosen by (the
   trait, then DescribeSession) until that kind was deleted; DXMultiplierKey
   and the country list ask the same predicate, so the answers cannot
   disagree. *)
function TContestARRLDXBase.HasDXMultiplier: boolean;
begin
   Result := CountsDXMultiplier;
end;

(* THE DX MULTIPLIER KEY -- M11 S4, 2026-10-14, moved from LOGDUPE.GetDXQTH.
   Every country but the USA and Canada, for a W or VE entrant (ARRLDXCCWithNoUSAOrCanada, which DescribeSession
   states for K and VE); none for anyone else, whose multiplier is the state
   or province. Stated once, on the family base, as DescribeSession is. *)
function TContestARRLDXBase.DXMultiplierKey(const aQso: ContestExchange;
                                            out aKey: DXMultiplierString): boolean;
begin
   aKey := '';
   Result := False;
   if CountsDXMultiplier and
      not IsUSAOrCanadaCountry(aQso.QTH.CountryID) then
      begin
      aKey := aQso.QTH.CountryID;
      Result := True;
      end;
end;

(* THE CTY COUNTRY LIST -- M11 S4, 2026-10-14, moved from uSettingsEffects.
   DXCC only where the entrant counts the DX multiplier; the CQ list
   for anyone else, who counts none. *)
function TContestARRLDXBase.CountryMode: CountryModeType;
begin
   if CountsDXMultiplier then
      begin
      Result := ARRLCountryMode;
      end
   else
      begin
      Result := CQCountryMode;
      end;
end;


(* AN ENTRANT OUTSIDE THE USA AND CANADA LOOKS THE STATE OR PROVINCE UP IN
   S48P14DC -- M11 S6 part 1b, 2026-10-14. The station test
   DescribeSession states DomesticFile under: the negation of the one
   CountsDXMultiplier asks. See TContestBase.UsesDomesticFile. *)
function TContestARRLDXBase.UsesDomesticFile: boolean;
begin
   Result := not CountsDXMultiplier;
end;

(* ONE ENTRY MAY CARRY SEVERAL QTHs FOR AN ENTRANT OUTSIDE THE USA AND
   CANADA (RSTDomesticQTH); a W or VE entrant sends power -- M11 S7,
   2026-10-14. It was the session's shape, and this is the station test
   DescribeSession chooses the shape by; see
   TContestBase.LogsSeveralQTHsFromOneEntry. *)
function TContestARRLDXBase.LogsSeveralQTHsFromOneEntry: boolean;
begin
   Result := not CountsDXMultiplier;
end;

(* THE SPONSOR'S LOG PORTAL -- an ARRL contest, whose log goes to the
   ARRL's submission site (TContestBase.SubmitsLogToARRL, 2026-11-11). *)
function TContestARRLDXBase.GetSubmitsLogToARRL: boolean;
begin
   Result := True;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never a default): by CountsDXMultiplier, the station test the
   received fields and the DX multiplier ask. Stated once for the family:
   both runnings show the same columns. The mode is each leaf's. *)
function TContestARRLDXBase.LogColumns: TLogColumnSet;
begin
   if CountsDXMultiplier then
      begin
      Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColDXMult, logColPower];
      end
   else
      begin
      Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColQTH];
      end;
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestARRLDXBase.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

end.
