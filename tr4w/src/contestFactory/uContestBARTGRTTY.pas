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

(* THE BARTG HF RTTY CONTEST -- added 2026-12-14 (NY4I), registered by its
  id. WA7BNM id 309. The sponsor's rules are
  docs/ContestRules/BARTG/bartg-hf-rtty-rules-2025-v3.txt (the PDF beside
  it is the original). Every rule below is quoted from that text.

    * mode -- "RTTY only (use Cabrillo mode code RY in your log)": Digital,
      RTTY submodes only (UsesMode).
    * bands -- "80m, 40m, 20m, 15m & 10m" (uBARTGRules.BARTG_BANDS).
    * when -- "the third full weekend of March from 0200 UTC on Saturday
      until 0159 UTC on the Monday": 48 hours.
    * exchange -- "RST; MESSAGE NUMBER: ... three or four figure number
      starting at 001; TIME UTC (GMT): A full four figure UTC (GMT) time
      must be sent as part of the exchange. Example: G3XXX 599 156 1749".
      Parsed as RST and serial, the last word being the time (refused
      without one). ContestExchange has no time field: the received time
      stays in ExchString, the typed text (uBARTGRules.BARTGReceivedTime).
    * points -- "Each complete QSO scores one (1) point. Stations may be
      contacted once for points/multipliers on each band": 1, dupes per
      band (cfQSOByBand).
    * multipliers -- "All DXCC countries (including JA, W, VE and VK) and all
      JA, W, VE and VK call areas count as multipliers on each band": the
      DX sheet (the CTY country, the ARRL DXCC list) and the prefix sheet
      (the call area, uBARTGRules.BARTGCallAreaKey), both per band
      (cfMultByBand).
    * continents -- "Continents count as a multiplier but only count once
      regardless of band. A maximum of 6 continent multipliers" and
      "SCORING: QSO points x multipliers x continents". No sheet counts a
      continent once over the log, so the third factor is counted over the
      whole log in BonusPoints (the one seam that sees the log), which adds
      combined x (continents - 1).

  NOT BUILT, on purpose:
    * FREQUENCY LIMITS ("Any QSOs logged outside of these frequency limits
      will score zero points and multipliers", and 14100 kHz +/- 500 Hz).
      No contest seam judges a QSO by its frequency (UsesBand sees the band
      only), the limit is on the transmitted MARK frequency while a log
      often holds the dial or none (0), and a wrong judgement would silently
      zero good QSOs. Left to the sponsor's checker; reported.
    * the "/n" sign rule for a US station away from its call area is the
      ENTRANT's (a checklog penalty); the worked station's area is read from
      its call as logged, '/n' included (BARTGCallAreaKey).

  CABRILLO CONTEST: BARTG-RTTY -- the Cabrillo specification's CONTEST list
  (wwrof.org, read 2026-12-14) and WA7BNM's Cabrillo names (ref 309). The
  rules name none. ADIF CONTEST_ID BARTG-RTTY -- ADIF 3.1.6's Contest_ID
  enumeration. The Cabrillo QSO columns (RST, serial, time) follow the
  sponsor's exchange order; no sponsor template was found, so they are NOT
  verified against the sponsor's robot.

  THE CQ WORD in the Digital messages is TEST: the rules name none. *)
unit uContestBARTGRTTY;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

const
   (* ITS ID -- stored data from the moment it is registered. *)
   BARTG_RTTY_CONTEST_ID = 'BARTG-RTTY';

type
   TContestBARTGRTTY = class(TContestBase)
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
      function GetADIFSentExchange(const aMy: TMyStationExchange;
                                   const aQso: ContestExchange): string; override;
      (* WHAT WE SEND, IN ORDER -- see TSentExchange. *)
      procedure DescribeSentExchange(aSent: TSentExchange); override;
      function GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                       const aQso: ContestExchange;
                                       const aCtx: TCabrilloQSOContext): string; override;
      function GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                           const aQso: ContestExchange;
                                           const aCtx: TCabrilloQSOContext): string; override;
      function GetFlags: TContestFlags; override;
      function GetIsUSQSOParty: boolean; override;
      (* 1 point a QSO -- see the header. *)
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
   public
      function UsesBand(aBand: BandType): boolean; override;
      function UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean; override;
      function RunsInMode(aMode: ModeType): boolean; override;
      (* THE CABRILLO MODE COLUMN -- "use Cabrillo mode code RY in your log":
         every QSO UsesMode credits is RY
         (uContestBase.CabrilloModeCreditedRTTYAsRY). *)
      function CabrilloModeString(aMode: ModeType;
                                  aExtMode: ExtendedModeType): string; override;
      (* AN RTTY CONTEST SENDS 599 -- see TContestBase.DefaultSignalReport. *)
      function DefaultSignalReport: string; override;
   public
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
      (* THE DIGITAL (RTTY) MESSAGES -- 599, the serial twice, the time
         twice; see uDigitalContestMessages. *)
      procedure DescribeDigitalMessages(const aStation: TStationContext;
                                        aSession: TSessionDefaults); override;
   public
      (* RST and serial, then the time -- refused without one. *)
      function ParseReceivedExchange(const aText: string;
                                     const aSession: TReceivedExchangeSession;
                                     var aExch: ContestExchange;
                                     out aErrorMessage: string): boolean; override;
   public
      (* THE MULTIPLIERS -- see the header. *)
      function HasDXMultiplier: boolean; override;
      function DXMultiplierKey(const aQso: ContestExchange;
                               out aKey: DXMultiplierString): boolean; override;
      function CountryMode: CountryModeType; override;
      function HasPrefixMultiplier: boolean; override;
      function PrefixMultiplierKey(const aQso: ContestExchange;
                                   out aKey: PrefixMultiplierString): boolean; override;
      function HasZoneMultiplier: boolean; override;
      (* THE CONTINENTS FACTOR -- see the header. *)
      function BonusPoints(const aTotals: TScoreTotals;
                           aView: TLoggedQSOView): longint; override;
   public
      (* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns. *)
      function LogColumns: TLogColumnSet; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
      (* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
         TContestBase.DefaultCategoryMode. *)
      function DefaultCategoryMode: tCategoryMode; override;
   end;

implementation

uses
   SysUtils,
   uDigitalContestMessages,
   uBARTGRules,
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   uContestRegistry,
   uAppStrings;      (* SExchangeNoUTCTime *)

procedure TContestBARTGRTTY.CalculateQSOPoints(var aQso: ContestExchange);
begin
   aQso.QSOPoints := 1;
end;

function TContestBARTGRTTY.UsesBand(aBand: BandType): boolean;
begin
   Result := aBand in BARTG_BANDS;
end;

function TContestBARTGRTTY.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   Result := (aMode = Digital) and
             DigitalSubmodeIsRTTY(aExtMode);
end;

function TContestBARTGRTTY.CabrilloModeString(aMode: ModeType;
                                              aExtMode: ExtendedModeType): string;
begin
   Result := CabrilloModeCreditedRTTYAsRY(aMode, aExtMode);
end;

function TContestBARTGRTTY.RunsInMode(aMode: ModeType): boolean;
begin
   Result := aMode = Digital;
end;

function TContestBARTGRTTY.DefaultSignalReport: string;
begin
   Result := RTTY_DEFAULT_REPORT;
end;

function TContestBARTGRTTY.GetDisplayName: string;
begin
   Result := 'BARTG HF RTTY Contest';
end;

(* "the third full weekend of March from 0200 UTC on Saturday until 0159
   UTC on the Monday". *)
function TContestBARTGRTTY.GetSchedule: string;
begin
   Result := '3rd full weekend of March at 02:00 UTC for 48h';
end;

function TContestBARTGRTTY.GetCabrilloName: string;
begin
   (* The Cabrillo specification's CONTEST list and WA7BNM -- see the header. *)
   Result := 'BARTG-RTTY';
end;

function TContestBARTGRTTY.GetADIFContestId: string;
begin
   (* ADIF 3.1.6's Contest_ID enumeration. *)
   Result := 'BARTG-RTTY';
end;

function TContestBARTGRTTY.GetWA7BNMId: integer;
begin
   Result := 309;
end;

function TContestBARTGRTTY.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestBARTGRTTY.GetSubmissionEmail: string;
begin
   (* "Logs must be ... submitted to the RSGB robot" -- a web robot, no
      e-mail address in the rules. *)
   Result := '';
end;

function TContestBARTGRTTY.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestBARTGRTTY.GetFriendlyName: string;
begin
   Result := 'BARTG HF RTTY Contest';
end;

function TContestBARTGRTTY.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestBARTGRTTY.GetExchangeKind: ExchangeType;
begin
   Result := RSTQSONumberExchange;
end;

function TContestBARTGRTTY.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   (* RST and serial; the time has no field (see the header). *)
   Result := ExchangeFieldsRSTQSONumber;
end;

function TContestBARTGRTTY.ParseReceivedExchangeFormat(const aText: string;
                                                       aParsers: TExchangeParsers;
                                                       var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTQSONumber(aText, aExch);
end;

function TContestBARTGRTTY.ParseReceivedExchange(const aText: string;
                                                 const aSession: TReceivedExchangeSession;
                                                 var aExch: ContestExchange;
                                                 out aErrorMessage: string): boolean;
var
   rest, last: string;
begin
   SplitLastWord(aText, rest, last);
   if (rest = '') or (not IsBARTGTime(last)) then
      begin
      aErrorMessage := SExchangeNoUTCTime;
      Result := False;
      Exit;
      end;
   Result := inherited ParseReceivedExchange(rest, aSession, aExch, aErrorMessage);
end;

procedure TContestBARTGRTTY.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteRSTQSONumber;
end;

(* STX_STRING: RST, the serial zero-padded to three ("starting at 001"),
   then the QSO's logged time (BARTGSentTime): '599 007 1749'. Not
   ADIFSentRSTQSONumber, whose '%03d' pads with blanks ('599   7 '). *)
function TContestBARTGRTTY.GetADIFSentExchange(const aMy: TMyStationExchange;
                                               const aQso: ContestExchange): string;
begin
   Result := IntToStr(aQso.RSTSent) + ' ' + ADIFSentQSONumber(aMy, aQso) + ' ' +
             BARTGSentTime(aQso);
end;

procedure TContestBARTGRTTY.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.Serial;
   aSent.TimeUTC(BARTGSentTime(aSent.Qso));
end;

function TContestBARTGRTTY.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                   const aQso: ContestExchange;
                                                   const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTQSONumber(aMy, aQso, aCtx) + BARTGSentTime(aQso) + ' ';
end;

(* RST, serial, then the received time -- four blanks when the record has
   none (an import without it), so the columns stay aligned. *)
function TContestBARTGRTTY.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                       const aQso: ContestExchange;
                                                       const aCtx: TCabrilloQSOContext): string;
var
   time: string;
begin
   time := BARTGReceivedTime(aQso);
   if time = '' then
      begin
      time := '    ';
      end;
   Result := CabrilloReceivedRSTQSONumber(aMy, aQso, aCtx) + ' ' + time;
end;

function TContestBARTGRTTY.GetFlags: TContestFlags;
begin
   (* Once per band for points and for multipliers; RTTY only, not by mode. *)
   Result := [cfQSOByBand, cfMultByBand];
end;

function TContestBARTGRTTY.GetIsUSQSOParty: boolean;
begin
   Result := False;
end;

procedure TContestBARTGRTTY.DescribeSession(const aStation: TStationContext;
                                            aSession: TSessionDefaults);
begin
   aSession.Mode := Digital;
end;

(* 599 once, the serial twice, the UTC time twice -- the time's second copy
   is the SAVED time, so both say the same minute (uDigitalContestMessages,
   SENT_UTC_TIME_TOKEN). The CQ word is TEST: the rules name none. *)
procedure TContestBARTGRTTY.DescribeDigitalMessages(const aStation: TStationContext;
                                                    aSession: TSessionDefaults);
begin
   StateDigitalMessages(aSession, 'TEST', RTTY_DEFAULT_REPORT,
                        ['#', SENT_UTC_TIME_TOKEN], ['NR', 'TIME']);
end;

function TContestBARTGRTTY.HasDXMultiplier: boolean;
begin
   Result := True;
end;

(* Every DXCC country, the four call-area countries included. *)
function TContestBARTGRTTY.DXMultiplierKey(const aQso: ContestExchange;
                                           out aKey: DXMultiplierString): boolean;
begin
   aKey := aQso.QTH.CountryID;
   Result := True;
end;

(* "All DXCC countries" -- the ARRL list. *)
function TContestBARTGRTTY.CountryMode: CountryModeType;
begin
   Result := ARRLCountryMode;
end;

function TContestBARTGRTTY.HasPrefixMultiplier: boolean;
begin
   Result := True;
end;

function TContestBARTGRTTY.PrefixMultiplierKey(const aQso: ContestExchange;
                                               out aKey: PrefixMultiplierString): boolean;
begin
   Result := BARTGCallAreaKey(aQso, aKey);
end;

function TContestBARTGRTTY.HasZoneMultiplier: boolean;
begin
   Result := False;
end;

function TContestBARTGRTTY.BonusPoints(const aTotals: TScoreTotals;
                                       aView: TLoggedQSOView): longint;
begin
   Result := inherited BonusPoints(aTotals, aView) +
             BARTGContinentBonus(CombineScore(aTotals),
                                 BARTGContinentsWorked(aView, IsCreditedContact));
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never a default): the serial, the country and the call area. *)
function TContestBARTGRTTY.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColDXMult, logColPrefixMult];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestBARTGRTTY.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode. RTTY: the sponsor's rules are RTTY only, and UsesMode credits RTTY alone. *)
function TContestBARTGRTTY.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmRTTY;
end;

initialization
   RegisterContestById(BARTG_RTTY_CONTEST_ID, TContestBARTGRTTY);

end.
