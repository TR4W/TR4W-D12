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

(* THE RSGB RoLo (ROLLING LOCATOR), CW AND SSB -- one contest, two runnings
  (issue 35). The rules are the sponsor's last, of 2022:
  docs/ContestRules/RSGB-RoLo/RSGB-RoLo-2022-Rules.txt. The contest was called
  the RoPoCo while it passed on postcodes, which is why the registered ids and
  the units still say so.

    exchange  RS(T) and a six-character locator: our own in the first contact,
              the one received in the contact before in every later one.
    band      80 metres.
    points    10 a contact, no multipliers.

  THE LOCATOR RECEIVED IS NOT WHERE THE WORKED STATION IS. It is where some
  station earlier in the chain is. So it stays in QTHString, never in
  DomesticQTH, and nothing here says that the exchange holds a grid square of
  the worked station: no heading is taken from it and ADIF gets no GRIDSQUARE.

  The runnings keep what is theirs: names, WA7BNM reference, mode. *)
unit uContestRSGBRoLoBase;

{$I tr4w.inc}

interface

uses
   VC, uContestBase;

const
   ROLO_LOCATOR_LENGTH = 6;

type
   TContestRSGBRoLoBase = class(TContestBase)
   protected
      function GetQRZRUId: integer; override;
      function GetSubmissionEmail: string; override;
      function GetDomesticFileName: string; override;
      function GetInitialExchangeKind: InitialExchangeType; override;
      function GetExchangeKind: ExchangeType; override;
      function GetReceivedExchangeFields: ExchangeInformationRecord; override;
      function GetFlags: TContestFlags; override;
      function GetIsUSQSOParty: boolean; override;
      function ParseReceivedExchangeFormat(const aText: string;
                                           aParsers: TExchangeParsers;
                                           var aExch: ContestExchange): boolean; override;
      procedure DescribeSentExchange(aSent: TSentExchange); override;
      function GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                       const aQso: ContestExchange;
                                       const aCtx: TCabrilloQSOContext): string; override;
      function GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                           const aQso: ContestExchange;
                                           const aCtx: TCabrilloQSOContext): string; override;
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
   public
      function UsesBand(aBand: BandType): boolean; override;
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
      function NewContestValueRefusal(aField: TNewContestField;
                                      const aValue: string): string; override;

      function ParseReceivedExchange(const aText: string;
                                     const aSession: TReceivedExchangeSession;
                                     var aExch: ContestExchange;
                                     out aErrorMessage: string): boolean; override;
      (* A locator has the shape of a call (IO91IB). *)
      function MayBeACallsign(const aWord: string): boolean; override;
      procedure ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                const aSession: TADIFImportSession;
                                var aExch: ContestExchange); override;

      (* MY GRID is needed: the first contact sends it. *)
      function ExchangeCarriesGridSquare: boolean; override;
      function PassesOnReceivedQTH: boolean; override;
      function QTHPassedOn(const aMy: TMyStationExchange): string; override;

      function LogColumns: TLogColumnSet; override;
      function ContestSpecificValues: TContestSpecificValues; override;
   end;

implementation

uses
   SysUtils,
   uAppStrings,
   uExchangeFields,
   uCabrilloExchange,
   uContestFixedPoints,
   uGridShape,             (* IsGoodLookingGrid *)
   uTR4WStrings;

function IsRoLoLocator(const aText: string): boolean;
begin
   Result := (Length(aText) = ROLO_LOCATOR_LENGTH) and IsGoodLookingGrid(aText);
end;

(* The first locator among the words of aText, in capitals; '' when none is. *)
function RoLoLocatorIn(const aText: string): string;
var
   rest, word: string;
   blank: integer;
begin
   Result := '';
   rest := Trim(aText);
   while (rest <> '') and (Result = '') do
      begin
      blank := Pos(' ', rest + ' ');
      word := Copy(rest, 1, blank - 1);
      rest := Trim(Copy(rest, blank + 1, Length(rest)));
      if IsRoLoLocator(word) then
         begin
         Result := UpperCase(word);
         end;
      end;
end;

function TContestRSGBRoLoBase.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestRSGBRoLoBase.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestRSGBRoLoBase.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestRSGBRoLoBase.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestRSGBRoLoBase.GetExchangeKind: ExchangeType;
begin
   Result := RSTAndPassedOnLocatorExchange;
end;

function TContestRSGBRoLoBase.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQTH;
end;

function TContestRSGBRoLoBase.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand];
end;

function TContestRSGBRoLoBase.GetIsUSQSOParty: boolean;
begin
   Result := False;
end;

(* Rule 6: "10 points per QSO." *)
procedure TContestRSGBRoLoBase.CalculateQSOPoints(var aQso: ContestExchange);
begin
   aQso.QSOPoints := FixedModePoints(aQso.Mode, 10, 10, 10);
end;

(* Rule 3: every segment it lists is on 80 metres. *)
function TContestRSGBRoLoBase.UsesBand(aBand: BandType): boolean;
begin
   Result := aBand = Band80;
end;

function TContestRSGBRoLoBase.ParseReceivedExchangeFormat(const aText: string;
                                                          aParsers: TExchangeParsers;
                                                          var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTAndOrGrid(aText, aExch);
end;

(* THE WHOLE LOCATOR IS REQUIRED: the next contact passes on what this one
   gave, so four characters are not enough. Parsed on a copy, so a refusal
   writes nothing. *)
function TContestRSGBRoLoBase.ParseReceivedExchange(const aText: string;
                                                    const aSession: TReceivedExchangeSession;
                                                    var aExch: ContestExchange;
                                                    out aErrorMessage: string): boolean;
var
   parsed: ContestExchange;
   locator: string;
begin
   parsed := aExch;
   parsed.QTHString := '';
   Result := inherited ParseReceivedExchange(aText, aSession, parsed, aErrorMessage);
   if not Result then
      begin
      Exit;
      end;

   locator := Trim(string(parsed.QTHString));
   if not IsRoLoLocator(locator) then
      begin
      RefuseReceivedWord(aSession, locator, SSixCharacterLocatorRequired, aErrorMessage);
      Result := False;
      Exit;
      end;

   parsed.QTHString := ShortString(UpperCase(locator));
   parsed.DomesticQTH := '';
   aExch := parsed;
end;

function TContestRSGBRoLoBase.MayBeACallsign(const aWord: string): boolean;
begin
   Result := not IsGoodLookingGrid(aWord);
end;

(* The locator from the record's QTH, else from its SRX_STRING ('599 IO91IB').
   With neither, the QTH is left empty: a town is no locator to pass on. *)
procedure TContestRSGBRoLoBase.ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                               const aSession: TADIFImportSession;
                                               var aExch: ContestExchange);
var
   locator: string;
begin
   inherited ApplyADIFImport(aTemps, aSession, aExch);
   locator := RoLoLocatorIn(string(aExch.QTHString));
   if locator = '' then
      begin
      locator := RoLoLocatorIn(aTemps.SRX_String);
      end;
   aExch.QTHString := ShortString(locator);
   aExch.DomesticQTH := '';
end;

function TContestRSGBRoLoBase.ExchangeCarriesGridSquare: boolean;
begin
   Result := True;
end;

function TContestRSGBRoLoBase.PassesOnReceivedQTH: boolean;
begin
   Result := True;
end;

(* Rule 5: "for the first contact, entrants send their own six character QRA Locator
   ... For each subsequent contact, RS(T) plus the Locator received from the
   previous contact." A longer MY GRID is sent as its first six. *)
function TContestRSGBRoLoBase.QTHPassedOn(const aMy: TMyStationExchange): string;
begin
   if aMy.QTHReceivedBefore <> '' then
      begin
      Result := aMy.QTHReceivedBefore;
      end
   else
      begin
      Result := UpperCase(Copy(Trim(aMy.MyGrid), 1, ROLO_LOCATOR_LENGTH));
      end;
end;

procedure TContestRSGBRoLoBase.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.GridOf(QTHPassedOn(aSent.My));
end;

function TContestRSGBRoLoBase.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                      const aQso: ContestExchange;
                                                      const aCtx: TCabrilloQSOContext): string;
var
   my: TMyStationExchange;
begin
   my := aMy;
   my.MyGrid := QTHPassedOn(aMy);
   Result := CabrilloSentRSTGrid(my, aQso, aCtx);
end;

function TContestRSGBRoLoBase.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                          const aQso: ContestExchange;
                                                          const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQTH(aMy, aQso, aCtx);
end;

(* The character '(' sends QTHPassedOn. The runnings share the CW memories. *)
procedure TContestRSGBRoLoBase.DescribeSession(const aStation: TStationContext;
                                               aSession: TSessionDefaults);
begin
   aSession.Band := Band80;
   aSession.MultipleBands := False;
   aSession.CQExchangeCW := '_~ %5NN (';
   aSession.RepeatSPExchangeCW := '5NN (';
   aSession.SPExchangeCW := '~ %5NN (';
   aSession.SetCQMemory(CW, smkF3, '5NN (');
   aSession.SetExchangeMemory(CW, smkF3, '5NN');
   aSession.SetExchangeMemory(CW, smkF4, '(');
   aSession.SetExchangeMemory(CW, smkF5, '@ DE \ 5NN (');
   aSession.SetExchangeMemory(CW, smkAltF3, 'RST?');
   aSession.SetExchangeMemory(CW, smkAltF4, 'LOC?');
end;

procedure TContestRSGBRoLoBase.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.AskFieldWithComment(TC_ENTERYOURSIXDIGITGRIDSQUARE, ncfMyGrid);
end;

function TContestRSGBRoLoBase.NewContestValueRefusal(aField: TNewContestField;
                                                     const aValue: string): string;
begin
   Result := '';
   if (aField = ncfMyGrid) and
      (aValue <> '')       and
      (not IsRoLoLocator(Copy(Trim(aValue), 1, ROLO_LOCATOR_LENGTH))) then
      begin
      Result := SSixCharacterLocatorRequired;
      end;
end;

function TContestRSGBRoLoBase.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColQTH];
end;

function TContestRSGBRoLoBase.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

end.
