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

(* CQ WPX -- CW and SSB.

  SCORING IS BY BAND AS WELL AS DISTANCE, which is what makes it different from
  CQ WW: the low bands are worth more, because they are harder.

    another continent          160/80/40: 6    20/15/10: 3
    same continent, other country          2               1, DOUBLED in NA
    own country                1

  THE NORTH AMERICA DOUBLING IS WRITTEN AS `Points := Points + Points` in the
  legacy arm and is kept as a doubling here rather than being folded into the
  band table. It applies only to the same-continent branch, and writing it out
  as four more numbers would hide that it is one rule.

  BANDS OUTSIDE 160-10 SCORE NOTHING, and that is inherited rather than chosen:
  the legacy `case RXData.Band of` lists six bands and has no else, so WARC and
  VHF fall through with QSOPoints left at the 0 the routine set on entry. CQ WPX
  is not run on those bands, so the case does not arise in a real log -- but the
  behaviour is reproduced exactly rather than "improved" into a default, because
  an improvement here would be a scoring change nobody asked for.

  Band 160 through Band10 is written out because the enum's ORDER is not a
  contract: a range test would silently include anything inserted between them. *)
unit uContestCQWPXBase;

{$I tr4w.inc}

interface

uses
   VC, uContestBase;

type
   TContestCQWPXBase = class(TContestBase)
   protected
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;

      (* THE FLAG SET IS THE FAMILY'S RULE -- both modes run under one set
         of rules, so it is stated once, here (M10 S5). See
         TContestBase.GetFlags. *)
      function GetFlags: TContestFlags; override;
   public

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
      (* THE CANONICAL RECEIVED EXCHANGE -- see
         TContestBase.CanonicalReceivedExchange (M9a). *)
      function CanonicalReceivedExchange(const aQso: ContestExchange): string; override;
   public
      (* DOES IT HAVE A PREFIX MULTIPLIER AT THIS STATION? -- see
         TContestBase.HasPrefixMultiplier (M11 S3 part 2). *)
      function HasPrefixMultiplier: boolean; override;
      (* THE PREFIX MULTIPLIER -- see TContestBase.PrefixMultiplierKey
         (M11 S3). *)
      function PrefixMultiplierKey(const aQso: ContestExchange;
                                   out aKey: PrefixMultiplierString): boolean; override;
   public
      (* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns. *)
      function LogColumns: TLogColumnSet; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
   end;

implementation

uses
   uCabrilloExchange,
   SysUtils,
   uCanonicalExchange;

(* THE EXCHANGE IS RST AND A SERIAL NUMBER.

   THE SENT WIDTH IS COMPUTED, NOT CONSTANT, and that is issue 177 rather than
   cleverness: '%.*d' with a precision of `3 - Ord(nrSent < 0)` gives C's '%03d'
   semantics, where the SIGN counts inside the width. -1 prints as "-01", not
   "-001". Delphi's '%.3d' pads DIGITS and would print "-001", so the two differ
   for exactly the negative sentinel that means "no serial".

   The ADIF side uses a plain '%03d' because ADIF is not column-aligned and the
   legacy arm never applied the sign rule there. *)
function TContestCQWPXBase.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                   const aQso: ContestExchange;
                                                   const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTQSONumber(aMy, aQso, aCtx);
end;

function TContestCQWPXBase.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                       const aQso: ContestExchange;
                                                       const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQSONumber(aMy, aQso, aCtx);
end;

function TContestCQWPXBase.GetADIFSentExchange(const aMy: TMyStationExchange;
                                               const aQso: ContestExchange): string;
begin
   Result := Format('%-3d %03d ', [aQso.RSTSent, aQso.NumberSent]);
end;

procedure TContestCQWPXBase.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.Serial;
end;

procedure TContestCQWPXBase.CalculateQSOPoints(var aQso: ContestExchange);
begin
   aQso.QSOPoints := 0;

   if aQso.QTH.Continent = Station.MyContinent then
      begin
      if aQso.QTH.CountryID = Station.MyCountry then
         begin
         aQso.QSOPoints := 1;
         end
      else
         begin
         case aQso.Band of
            Band160, Band80, Band40:
               begin
               aQso.QSOPoints := 2;
               end;
            Band20, Band15, Band10:
               begin
               aQso.QSOPoints := 1;
               end;
            end;

         if Station.MyContinent = NorthAmerica then
            begin
            aQso.QSOPoints := aQso.QSOPoints + aQso.QSOPoints;
            end;
         end;
      end
   else
      begin
      case aQso.Band of
         Band160, Band80, Band40:
            begin
            aQso.QSOPoints := 6;
            end;
         Band20, Band15, Band10:
            begin
            aQso.QSOPoints := 3;
            end;
         end;
      end;
end;

function TContestCQWPXBase.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfCQZoneMode];
end;

(* THE CANONICAL RECEIVED EXCHANGE -- uExchangeBuilder's arm for this
   contest, moved here at M9a (2026-10-02): the RST and the serial. It
   named CQWPXCW and CQWPXSSB, the family, so it is the family's. See
   TContestBase.CanonicalReceivedExchange; the caller collapses the
   whitespace. *)
function TContestCQWPXBase.CanonicalReceivedExchange(const aQso: ContestExchange): string;
begin
   Result := RSTReceivedText(aQso) + ' ' + IntToStr(aQso.NumberReceived);
end;

(* A PREFIX MULTIPLIER AT EVERY STATION -- M11 S3 part 2, 2026-10-14: the
   trait CQ WPX CW and SSB each stated (`Prefix`) until the kind was
   deleted. Once, here, as the key is. *)
function TContestCQWPXBase.HasPrefixMultiplier: boolean;
begin
   Result := True;
end;

(* THE PREFIX MULTIPLIER KEY -- M11 S3, 2026-10-14, moved from
   LOGEDIT.SetPrefix.
   The CTY prefix of every QSO -- SetPrefix's `Prefix` arm. *)
function TContestCQWPXBase.PrefixMultiplierKey(const aQso: ContestExchange;
                                               out aKey: PrefixMultiplierString): boolean;
begin
   aKey := aQso.QTH.Prefix;
   Result := True;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never a default): the serial and the prefix. Stated once for the
   family: both runnings show the same columns. The mode is each leaf's. *)
function TContestCQWPXBase.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColPrefixMult];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestCQWPXBase.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

end.
