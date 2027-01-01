(*
 Copyright Thomas M. Schaefer, NY4I (c) 2027.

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

(* THE RSGB COMMONWEALTH CONTEST (BERU) -- added 2027-01-01, issue 359.

  THE SOURCES, all the sponsor's, in docs/ContestRules/Commonwealth:
    rules.txt           the 2026 rules ("Updated 08 March 2026")
    call-areas.txt      the Commonwealth Call Area list
    cabrillo-format.txt the sponsor's sample log for this contest
  DXLog.net's definition was read as a cross-check only.

  A NEW CONTEST, SO IT REGISTERS BY ITS ID: 'RSGB-COMMONWEALTH', stored data
  from today, never given to another contest. It is also the sponsor's
  Cabrillo name and ADIF's contest id.

  THE CONTEST, rule by rule, and where each lives:
    * schedule -- "14 - 15 March 2026 1000 - 1000 UTC": GetSchedule.
    * bands, mode -- "CW only 3.5, 7, 14, 21 and 28 MHz": UsesBand, UsesMode.
    * exchange -- 7(a) "RST plus Serial Number starting at 1", 7(b) "HQ
      stations additionally send 'HQ' which must be logged":
      ParseReceivedExchange takes the HQ word off and the engine's RST and
      serial format reads the rest. 7(d) "if you are not sent an exchange, log
      a zero": a serial of 0 is taken.
    * HQ IS KEPT IN QTHString, the slot for what a station sends in a
      location's place, as the IARU contest keeps a headquarters society
      there. 4(c): "Each HQ station counts as an additional call area", so it
      is this station's call area. It is not a club member's mark
      (RcvdIsClubMember) and not a member number.
    * who counts -- 4(a) to 4(e): CreditsContact.
    * points -- 8(a) "same continent scores 5 points", 8(b) "different
      continent scores 10 points": CalculateQSOPoints.
    * bonus -- 8(c) "A bonus of 20 points is earned for each of the first
      three contacts with a Commonwealth Call Area on each band": BonusPoints,
      over the whole log, so that an edit or a deletion moves it.
    * multipliers -- none. The score is the points and the bonuses.

  A CONTACT THAT EARNS NOTHING IS STILL AN ORDINARY QSO LINE: 4(d) says only
  that such contacts "do not count for QSO points or bonus points". It is not
  an X-QSO, so CreditsWorkedStation is left alone and the points are 0.

  A CALL AREA is a CTY.DAT country, or a district of Canada, Australia, New
  Zealand or South Africa, read from the call's prefix: TryCommonwealthArea.

  READINGS THE SPONSOR DOES NOT SETTLE, each the smallest one:
    * An HQ station's first three contacts are its own area's. They do not use
      up the three of the place it is in ("an ADDITIONAL call area").
    * An HQ ENTRANT (Cabrillo CATEGORY-STATION HQ) may score its own area and
      the other UK areas, the other side of 4(c) and 4(e). DXLog reads it so.
    * A special prefix whose district cannot be read (VK100AA) gives points
      and no bonus: it is in the Commonwealth, but which area is not known.
    * The 2026 date is the second Saturday of March; the sponsor states no
      rule for other years.
    * The team latitude factor (8(d)) and the penalties (9(f)) are the
      sponsor's work after the contest. *)
unit uContestRSGBCommonwealth;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

const
   (* ITS ID -- stored data; see the header. *)
   RSGB_COMMONWEALTH_CONTEST_ID = 'RSGB-COMMONWEALTH';
   (* What a headquarters station sends after its serial number. *)
   COMMONWEALTH_HQ = 'HQ';

type
   (* WHERE A CALL IS, for this contest. cplNotListed: no Commonwealth Call
      Area. cplUnknownDistrict: in the Commonwealth, in a country the sponsor
      divides, with a prefix that does not say which part. *)
   TCommonwealthPlace = (cplNotListed, cplUnknownDistrict, cplListed);

(* THE CALL AREA OF aCall, whose CTY.DAT country is aCountryID. aArea is the
   area's name for cplListed, else ''. Public for the tests. *)
function CommonwealthPlaceOf(const aCall, aCountryID: string;
                             out aArea: string): TCommonwealthPlace;

type
   TContestRSGBCommonwealth = class(TContestBase)
   public
      (* LOG COLUMNS AND CATEGORY-MODE -- see TContestBase. *)
      function LogColumns: TLogColumnSet; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
      function DefaultCategoryMode: tCategoryMode; override;
   private
      (* Is this entry a headquarters station's? *)
      function EntrantIsHQ: boolean;
      (* DOES THIS CONTACT EARN POINTS AND BONUSES? -- rule 4. aArea is the
         area it counts for, '' when that is not known. *)
      function CreditsContact(const aQso: ContestExchange; out aArea: string): boolean;
   protected
      function GetDisplayName: string; override;
      function GetSchedule: string; override;
      function GetCabrilloName: string; override;
      function GetADIFContestId: string; override;
      function GetWA7BNMId: integer; override;
      function GetQRZRUId: integer; override;
      function GetSubmissionEmail: string; override;
      function GetDomesticFileName: string; override;
      function GetFriendlyName: string; override;
      function GetInitialExchangeKind: InitialExchangeType; override;
      function GetExchangeKind: ExchangeType; override;
      function GetReceivedExchangeFields: ExchangeInformationRecord; override;
      function ParseReceivedExchangeFormat(const aText: string;
                                           aParsers: TExchangeParsers;
                                           var aExch: ContestExchange): boolean; override;
      procedure WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters); override;
      (* WHAT WE SEND, IN ORDER -- see TSentExchange. *)
      procedure DescribeSentExchange(aSent: TSentExchange); override;
      function GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                       const aQso: ContestExchange;
                                       const aCtx: TCabrilloQSOContext): string; override;
      function GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                           const aQso: ContestExchange;
                                           const aCtx: TCabrilloQSOContext): string; override;
      (* HQ IS NOT A PLACE, so it is not written in ADIF's QTH. SRX_STRING
         has it. *)
      function ADIFReceivedQTHFields(const aQso: ContestExchange): string; override;
      (* "In the 12-hour category, off-periods must be a minimum of 60
         minutes in length". *)
      function GetMinimumOffTimeMinutes: integer; override;

      (* Its yes/no facts -- see TContestBase.GetFlags. *)
      function GetFlags: TContestFlags; override;
      function GetIsUSQSOParty: boolean; override;
      (* THE CONTEST'S OWN RULES -- see the header. *)
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
      function BonusPoints(const aTotals: TScoreTotals;
                           aView: TLoggedQSOView): longint; override;
   public
      (* Did the worked station send HQ? *)
      class function ReceivedHQ(const aQso: ContestExchange): boolean;
      (* aText without its HQ word, and whether it had one. '12HQ' is a serial
         and the mark. Any other word is left for the caller to judge. *)
      class function TakeHQ(const aText: string; out aRest: string): boolean;
   public
      function UsesBand(aBand: BandType): boolean; override;
      function UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean; override;
      function RunsInMode(aMode: ModeType): boolean; override;
      function ParseReceivedExchange(const aText: string;
                                     const aSession: TReceivedExchangeSession;
                                     var aExch: ContestExchange;
                                     out aErrorMessage: string): boolean; override;
      (* 'T1HQ' has the shape of a callsign: the operator is asked. *)
      function RefusesCallFromExchangeWord(const aWord: string;
                                           aIsDomesticQTH: TDomesticQTHTest;
                                           out aMessage: string): boolean; override;
      procedure ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                const aSession: TADIFImportSession;
                                var aExch: ContestExchange); override;
   public
      (* NO MULTIPLIER OF ANY KIND. *)
      function HasDXMultiplier: boolean; override;
      function HasZoneMultiplier: boolean; override;
      function HasPrefixMultiplier: boolean; override;
   public
      (* SELF-SPOTTING, rule 4(l) -- see TContestBase.AllowsSelfSpotting. *)
      function AllowsSelfSpotting: boolean; override;
      function AllowsSelfSpottingIn(aAssisted: tCategoryAssisted;
                                    aOperator: tCategoryOperator;
                                    const aStationCategory: string): boolean; override;
      function SelfSpotCategoryRefusal: string; override;
      function SelfSpotMinimumMinutes: integer; override;
   end;

implementation

uses
   SysUtils,
   Classes,
   uExchangeFields,
   uCabrilloExchange,
   uContestRegistry,
   uCallSignRoutines,   (* StandardCallFormat, GetPrefix *)
   uDomesticKey,        (* NextExchangeWord, IsCWCutNumberWord, CWNumbersAsDigits *)
   uTR4WStrings,        (* TC_NOQSONUMBERFOUND *)
   uAppStrings;

const
   (* THE COLUMN WITH NO HQ, sent or received -- the sponsor's sample writes
      '--'. A Cabrillo filler only: ADIF holds what was exchanged. *)
   COMMONWEALTH_NO_HQ = '--';

   AREA_BONUS = 20;
   AREA_BONUS_CONTACTS = 3;

   (* THE SPONSOR'S LIST AS CTY.DAT COUNTRIES, one call area each. Canada (VE),
      Australia (VK), New Zealand (ZL) and South Africa (ZS) are not here: the
      list divides them by district. Nor are Spratly (1S) and Antarctica (CE9),
      where the list has only the 9M0 and the VP8 stations.

      CTY.DAT's spelling differs from the list's for these: 3B6 is "3B6/7", 5B
      is "5B, P3, C4, H2", 9M6 is "9M6/8", H4 is H44, ZB is ZB2, E5/n and E5/s
      are the two Cook groups, and the tails of 3D2, VP6 and VP8 name the
      islands. *)
   AREA_COUNTRIES =
      ' 3B6 3B8 3B9 3D2 3D2/c 3D2/r 3DA 4S 5B 5H 5N 5V 5W 5X 5Z 6Y 7P 7Q 8P 8Q 8R' +
      ' 9G 9H 9J 9L 9M2 9M6 9V 9X 9Y A2 A3 AP C2 C5 C6 C9 CY0 CY9 E5/n E5/s E6' +
      ' G GD GI GJ GM GU GW H4 H40 J3 J6 J7 J8 P2 S2 S7 T2 T30 T31 T32 T33 TJ TR' +
      ' V2 V3 V4 V5 V8 VK0H VK0M VK9C VK9L VK9M VK9N VK9W VK9X VP2E VP2M VP2V VP5' +
      ' VP6 VP6/d VP8 VP8/g VP8/h VP8/o VP8/s VP9 VQ9 VU VU4 VU7 YJ ZB ZC4' +
      ' ZD7 ZD8 ZD9 ZF ZK3 ZL7 ZL8 ZL9 ZS8 ';

   (* Rule 4(d): "QSOs between stations in these Commonwealth Call Areas do not
      count for QSO points or bonus points". *)
   UK_AREAS = ' G GD GI GJ GM GU GW ';

   (* THE DISTRICTS, as the list writes them. *)
   DISTRICT_AREAS =
      ' VE1 VE2 VE3 VE4 VE5 VE6 VE7 VE8 VE9 VO1 VO2 VY0 VY1 VY2' +
      ' VK1 VK2 VK3 VK4 VK5 VK6 VK7 VK8 ZL0 ZL1 ZL2 ZL3 ZL4 ZL6' +
      ' ZS0 ZS1 ZS2 ZS3 ZS4 ZS5 ZS6 ';

   (* CANADA'S SPECIAL PREFIXES, the letters that stand for VO and for VY; any
      other Canadian prefix stands for VE. From DXLog.net's area table: the
      sponsor's list gives VE, VO and VY only, and its own sample log counts
      VA and VX stations. *)
   VO_LETTERS = ' VO CH CY VD XJ XN ';
   VY_LETTERS = ' VY CI CZ VF XK XO ';

function ListHolds(const aList, aItem: string): boolean;
begin
   Result := (aItem <> '') and (Pos(' ' + aItem + ' ', aList) > 0);
end;

(* THE DISTRICT OF A DIVIDED COUNTRY, from a prefix of two letters and one
   digit: VE3, VA3 -> VE3; ZM4 -> ZL4. *)
function DistrictPlaceOf(const aPrefix, aCountryID: string;
                         out aArea: string): TCommonwealthPlace;
var
   letters: string;
   family: string;
begin
   aArea := '';
   if (Length(aPrefix) <> 3)                        or
      (aPrefix[2] < 'A') or (aPrefix[2] > 'Z')      or
      (aPrefix[3] < '0') or (aPrefix[3] > '9')      then
      begin
      Result := cplUnknownDistrict;
      Exit;
      end;

   family := aCountryID;
   if aCountryID = 'VE' then
      begin
      letters := Copy(aPrefix, 1, 2);
      if ListHolds(VO_LETTERS, letters) then
         begin
         family := 'VO';
         end
      else if ListHolds(VY_LETTERS, letters) then
         begin
         family := 'VY';
         end;
      end;

   if ListHolds(DISTRICT_AREAS, family + aPrefix[3]) then
      begin
      aArea := family + aPrefix[3];
      Result := cplListed;
      end
   else
      begin
      (* VE0, ZL5, ZS7: a district that the list does not have. *)
      Result := cplNotListed;
      end;
end;

function CommonwealthPlaceOf(const aCall, aCountryID: string;
                             out aArea: string): TCommonwealthPlace;
var
   country: string;
   prefix: string;
begin
   aArea := '';
   Result := cplNotListed;

   country := aCountryID;
   (* CTY.DAT's extra CQ entities: Shetland is Scotland here. *)
   if country = '*GM/s' then
      begin
      country := 'GM';
      end;

   if ListHolds(AREA_COUNTRIES, country) then
      begin
      aArea := country;
      Result := cplListed;
      Exit;
      end;

   if not ListHolds(' VE VK ZL ZS 1S CE9 ', country) then
      begin
      Exit;
      end;

   prefix := GetPrefix(StandardCallFormat(UpperCase(Trim(aCall)), True));
   if country = '1S' then
      begin
      if Copy(prefix, 1, 3) = '9M0' then
         begin
         aArea := '9M0';
         Result := cplListed;
         end;
      end
   else if country = 'CE9' then
      begin
      if Copy(prefix, 1, 3) = 'VP8' then
         begin
         aArea := 'VP8 ANTARCTICA';
         Result := cplListed;
         end;
      end
   else
      begin
      Result := DistrictPlaceOf(prefix, country, aArea);
      end;
end;

class function TContestRSGBCommonwealth.ReceivedHQ(const aQso: ContestExchange): boolean;
begin
   Result := UpperCase(Trim(string(aQso.QTHString))) = COMMONWEALTH_HQ;
end;

function TContestRSGBCommonwealth.EntrantIsHQ: boolean;
begin
   Result := UpperCase(Trim(Station.MyStationCategory)) = COMMONWEALTH_HQ;
end;

function TContestRSGBCommonwealth.CreditsContact(const aQso: ContestExchange;
                                                 out aArea: string): boolean;
var
   myArea: string;
   hisPlace: TCommonwealthPlace;
   hisIsHQ: boolean;
begin
   Result := False;
   hisPlace := CommonwealthPlaceOf(string(aQso.Callsign), string(aQso.QTH.CountryID), aArea);
   (* 4(a) and 4(b): both stations are in the Commonwealth Call Area list. *)
   if (hisPlace = cplNotListed) or
      (CommonwealthPlaceOf(Station.MyCall, string(Station.MyCountry), myArea) = cplNotListed) then
      begin
      aArea := '';
      Exit;
      end;

   hisIsHQ := ReceivedHQ(aQso);
   if not (hisIsHQ or EntrantIsHQ) then
      begin
      (* 4(b): "apart from those within the entrant's own Call Area". *)
      if (aArea <> '') and (aArea = myArea) then
         begin
         Exit;
         end;
      (* 4(d): no contact between two of the seven UK areas. *)
      if ListHolds(UK_AREAS, aArea) and ListHolds(UK_AREAS, myArea) then
         begin
         Exit;
         end;
      end;

   if hisIsHQ then
      begin
      (* 4(c): "Each HQ station counts as an additional call area". *)
      aArea := COMMONWEALTH_HQ + ' ' + UpperCase(Trim(string(aQso.Callsign)));
      end;
   Result := True;
end;

(* "Each QSO with a station in the same continent scores 5 points. Each QSO
   with a station in a different continent scores 10 points." *)
procedure TContestRSGBCommonwealth.CalculateQSOPoints(var aQso: ContestExchange);
var
   area: string;
begin
   if not CreditsContact(aQso, area) then
      begin
      aQso.QSOPoints := 0;
      end
   else if aQso.QTH.Continent = Station.MyContinent then
      begin
      aQso.QSOPoints := 5;
      end
   else
      begin
      aQso.QSOPoints := 10;
      end;
end;

(* "A bonus of 20 points is earned for each of the first three contacts with a
   Commonwealth Call Area on each band." The view is in log order. Each contact
   that paid is one line of a sorted list: band, area and 1 to 3. *)
function TContestRSGBCommonwealth.BonusPoints(const aTotals: TScoreTotals;
                                              aView: TLoggedQSOView): longint;
var
   paid: TStringList;
   qso: ContestExchange;
   area: string;
   key: AnsiString;
   i: integer;
   n: integer;
begin
   Result := inherited BonusPoints(aTotals, aView);
   paid := TStringList.Create;
   try
      paid.Sorted := True;
      for i := 0 to aView.Count - 1 do
         begin
         qso := aView.QSO(i);
         if (not IsCreditedContact(qso))      or
            (not CreditsContact(qso, area))   or
            (area = '') then
            begin
            Continue;
            end;
         for n := 1 to AREA_BONUS_CONTACTS do
            begin
            key := AnsiString(IntToStr(Ord(qso.Band)) + ' ' + area + ' ' + IntToStr(n));
            if paid.IndexOf(key) < 0 then
               begin
               paid.Add(key);
               Result := Result + AREA_BONUS;
               Break;
               end;
            end;
         end;
   finally
      paid.Free;
   end;
end;

class function TContestRSGBCommonwealth.TakeHQ(const aText: string;
                                               out aRest: string): boolean;
var
   index: integer;
   word: string;
   upper: string;
begin
   Result := False;
   aRest := '';
   index := 1;
   while NextExchangeWord(aText, index, word) do
      begin
      upper := UpperCase(word);
      if upper = COMMONWEALTH_HQ then
         begin
         Result := True;
         word := '';
         end
      else if (Length(upper) > Length(COMMONWEALTH_HQ)) and
              (Copy(upper, Length(upper) - 1, 2) = COMMONWEALTH_HQ) and
              IsCWCutNumberWord(Copy(upper, 1, Length(upper) - 2)) then
         begin
         Result := True;
         word := Copy(word, 1, Length(word) - 2);
         end;
      if word <> '' then
         begin
         if aRest <> '' then
            begin
            aRest := aRest + ' ';
            end;
         aRest := aRest + word;
         end;
      end;
end;

(* RST AND SERIAL, AND HQ -- rule 7. What is not a number or HQ is refused and
   named. A zero is a serial: "if you are not sent an exchange, log a zero". *)
function TContestRSGBCommonwealth.ParseReceivedExchange(const aText: string;
                                                        const aSession: TReceivedExchangeSession;
                                                        var aExch: ContestExchange;
                                                        out aErrorMessage: string): boolean;
var
   rest: string;
   word: string;
   index: integer;
   isHQ: boolean;
begin
   Result := False;
   isHQ := TakeHQ(aText, rest);
   index := 1;
   while NextExchangeWord(rest, index, word) do
      begin
      if not IsCWCutNumberWord(word) then
         begin
         RefuseReceivedWord(aSession, word, SExchangeImproperCommonwealthWord, aErrorMessage);
         Exit;
         end;
      end;

   if rest = '' then
      begin
      aErrorMessage := TC_NOQSONUMBERFOUND;
      Exit;
      end;

   Result := inherited ParseReceivedExchange(CWNumbersAsDigits(rest), aSession, aExch,
                                             aErrorMessage);
   if Result then
      begin
      if isHQ then
         begin
         aExch.QTHString := COMMONWEALTH_HQ;
         end
      else
         begin
         aExch.QTHString := '';
         end;
      end
   else if aErrorMessage = '' then
      begin
      aErrorMessage := TC_NOQSONUMBERFOUND;
      end;
end;

function TContestRSGBCommonwealth.RefusesCallFromExchangeWord(const aWord: string;
                                                              aIsDomesticQTH: TDomesticQTHTest;
                                                              out aMessage: string): boolean;
var
   rest: string;
begin
   aMessage := '';
   Result := (Pos(' ', Trim(aWord)) = 0) and
             TakeHQ(aWord, rest)         and
             (rest <> '');
   if Result then
      begin
      aMessage := UnicodeFormat(SExchangeCallOrExchange,
                                [aWord, rest + ' ' + COMMONWEALTH_HQ]);
      end;
end;

(* HQ BACK FROM AN IMPORT: our export writes it in SRX_STRING ('599 801 HQ').
   Another logger's QTH is the town, which this contest does not exchange. *)
procedure TContestRSGBCommonwealth.ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                                   const aSession: TADIFImportSession;
                                                   var aExch: ContestExchange);
var
   rest: string;
begin
   inherited ApplyADIFImport(aTemps, aSession, aExch);
   if TakeHQ(aTemps.SRX_String, rest) then
      begin
      aExch.QTHString := COMMONWEALTH_HQ;
      end
   else
      begin
      aExch.QTHString := '';
      end;
end;

function TContestRSGBCommonwealth.ADIFReceivedQTHFields(const aQso: ContestExchange): string;
begin
   Result := '';
end;

function TContestRSGBCommonwealth.GetDisplayName: string;
begin
   Result := 'RSGB Commonwealth Contest';
end;

function TContestRSGBCommonwealth.GetFriendlyName: string;
begin
   Result := 'RSGB Commonwealth Contest';
end;

(* WHEN IT RUNS -- the 2026 rules: "14 - 15 March 2026 1000 - 1000 UTC". That is
   the second Saturday of March. CANDIDATE: the sponsor states one date, not a
   rule for every year. *)
function TContestRSGBCommonwealth.GetSchedule: string;
begin
   Result := '2nd Saturday of March at 10:00 UTC for 24h';
end;

function TContestRSGBCommonwealth.GetCabrilloName: string;
begin
   (* The sponsor's sample log: "CONTEST: RSGB-COMMONWEALTH". *)
   Result := 'RSGB-COMMONWEALTH';
end;

function TContestRSGBCommonwealth.GetADIFContestId: string;
begin
   (* ADIF 3.1.8, the Contest_ID list. *)
   Result := 'RSGB-COMMONWEALTH';
end;

function TContestRSGBCommonwealth.GetWA7BNMId: integer;
begin
   (* Not looked up. *)
   Result := 0;
end;

function TContestRSGBCommonwealth.GetQRZRUId: integer;
begin
   (* Not looked up. *)
   Result := 0;
end;

function TContestRSGBCommonwealth.GetSubmissionEmail: string;
begin
   (* Logs are uploaded to the sponsor's page, not e-mailed (rule 9(a)). *)
   Result := '';
end;

function TContestRSGBCommonwealth.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestRSGBCommonwealth.GetInitialExchangeKind: InitialExchangeType;
begin
   (* A serial changes every contact: nothing is pre-filled. *)
   Result := NoInitialExchange;
end;

function TContestRSGBCommonwealth.GetExchangeKind: ExchangeType;
begin
   Result := RSTQSONumberExchange;
end;

(* RST, serial, and HQ in the QTH's place -- see the header. *)
function TContestRSGBCommonwealth.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQSONumberQTH;
end;

function TContestRSGBCommonwealth.ParseReceivedExchangeFormat(const aText: string;
                                                              aParsers: TExchangeParsers;
                                                              var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTQSONumber(aText, aExch);
end;

(* What DescribeSentExchange states, read when it is sent, so an entry that
   becomes an HQ station's sends HQ from then on. *)
procedure TContestRSGBCommonwealth.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteStatedExchange;
end;

procedure TContestRSGBCommonwealth.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.Serial;
   if EntrantIsHQ then
      begin
      aSent.Location(COMMONWEALTH_HQ);
      end;
end;

(* The sponsor's sample line:
     QSO: 3509 CW 2010-03-14 0552 <mine> 599 0003 -- <his> 599 801 HQ *)
function TContestRSGBCommonwealth.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                          const aQso: ContestExchange;
                                                          const aCtx: TCabrilloQSOContext): string;
var
   sent: TMyStationExchange;
begin
   sent := aMy;
   if EntrantIsHQ then
      begin
      sent.MyState := COMMONWEALTH_HQ;
      end
   else
      begin
      sent.MyState := COMMONWEALTH_NO_HQ;
      end;
   Result := CabrilloSentRSTQSONumberState(sent, aQso, aCtx);
end;

function TContestRSGBCommonwealth.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                              const aQso: ContestExchange;
                                                              const aCtx: TCabrilloQSOContext): string;
var
   context: TCabrilloQSOContext;
begin
   context := aCtx;
   if ReceivedHQ(aQso) then
      begin
      context.HisQTH := COMMONWEALTH_HQ;
      end
   else
      begin
      context.HisQTH := COMMONWEALTH_NO_HQ;
      end;
   Result := CabrilloReceivedRSTQSONumberQTH(aMy, aQso, context);
end;

function TContestRSGBCommonwealth.GetMinimumOffTimeMinutes: integer;
begin
   Result := 60;
end;

(* ONE CONTACT WITH A STATION ON EACH BAND. The rules print no dupe rule; "on
   each band" in 8(c), and one mode, leave no other. *)
function TContestRSGBCommonwealth.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand];
end;

function TContestRSGBCommonwealth.GetIsUSQSOParty: boolean;
begin
   Result := False;
end;

function TContestRSGBCommonwealth.UsesBand(aBand: BandType): boolean;
begin
   Result := aBand in [Band80, Band40, Band20, Band15, Band10];
end;

function TContestRSGBCommonwealth.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   Result := aMode = CW;
end;

function TContestRSGBCommonwealth.RunsInMode(aMode: ModeType): boolean;
begin
   Result := aMode = CW;
end;

function TContestRSGBCommonwealth.HasDXMultiplier: boolean;
begin
   Result := False;
end;

function TContestRSGBCommonwealth.HasZoneMultiplier: boolean;
begin
   Result := False;
end;

function TContestRSGBCommonwealth.HasPrefixMultiplier: boolean;
begin
   Result := False;
end;

(* Rule 4(l): "Assisted entries may spot their own station on the DX cluster.
   Self-spots may be made when first soliciting QSOs on a new frequency and
   thereafter no more frequently than every 10 minutes." The multi-operator
   sections are assisted ones (rule 5(f), 5(g)). *)
function TContestRSGBCommonwealth.AllowsSelfSpotting: boolean;
begin
   Result := True;
end;

function TContestRSGBCommonwealth.AllowsSelfSpottingIn(aAssisted: tCategoryAssisted;
   aOperator: tCategoryOperator; const aStationCategory: string): boolean;
begin
   Result := (aAssisted = caASSISTED) or (aOperator = coMULTIOP);
end;

function TContestRSGBCommonwealth.SelfSpotCategoryRefusal: string;
begin
   Result := SSelfSpotNotInCategory;
end;

function TContestRSGBCommonwealth.SelfSpotMinimumMinutes: integer;
begin
   Result := 10;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns: the serial, and HQ in
   the QTH column. *)
function TContestRSGBCommonwealth.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: HQ is edited in the
   QTH box. *)
function TContestRSGBCommonwealth.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- "CW only". *)
function TContestRSGBCommonwealth.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmCW;
end;

initialization
   RegisterContestById(RSGB_COMMONWEALTH_CONTEST_ID, TContestRSGBCommonwealth);

end.
