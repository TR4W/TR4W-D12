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

(* THE MARCONI CLUB A.R.I. LOANO QSO PARTY DAY -- issue #450. The rules are
  "docs/ContestRules/Marconi Day/MCD-QSO-PARTY-Rules.txt"; each test quotes
  the rule it holds.

  WHAT IS PINNED
    * its identity: the id, no legacy number, the names, the flags;
    * its bands (80/40/20 m) and its mode (CW);
    * 5 points for a member, 1 otherwise, through ScoreQSO;
    * the member-number predicate and the multiplier key;
    * the parse through the REAL engine (ParametersOkay): "599 MC260",
      "MC260", "599 001", "001"; MC260 is never taken for a call; one
      multiplier per member per band on the real sheet;
    * what this station sends: a member number stated for the contest, else
      the serial -- never the everyday MY STATE;
    * the Cabrillo line against the rules' example contact, both sides;
    * the schedule. *)
unit uTestContestMarconiClubQP;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TContestMarconiClubQPTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_MCDIdentity;
      procedure Test_MCDBandsAndMode;
      procedure Test_MCDPoints;
      procedure Test_MCDMemberNumber;
      procedure Test_MCDSentStateIsAMemberNumberOrNothing;
      procedure Test_MCDNewContestRefusesANonMemberNumber;
      procedure Test_MCDRealEngineParsesAndCountsPerBand;
      procedure Test_MCDCabrilloAndADIFColumns;
      procedure Test_MCDADIFImportRestoresTheMemberNumber;
      procedure Test_MCDCabrilloFixedColumnsAndSponsorDefaults;
      procedure Test_MCDSchedule;
      procedure Test_MCDMemberListIsConvertedAndValidated;
      procedure Test_MCDMemberNumberIsNeverAnADIFMyState;
   end;

implementation

uses
   Classes,
   SysUtils,
   VC,
   uCallHistory,
   uQsoMyFacts,
   uADIF,
   uSettingsModel,
   uMults,
   uCallsigns,
   uCTYDAT,
   uContestBase,
   uContestFactory,
   uContestRegistry,
   uContestSchedule,
   uContestMarconiClubQP,
   (* SExchangeImproperMarconiMember -- the refusal of a number the field
      cannot hold (#486). *)
   uAppStrings,
   uTestContestObjects,
   LogDupe,
   LogDom,
   LogEdit,
   LogWind,
   LogStuff,
   PostUnit,
   MainUnit;

(* ---------------------------------------------------------------------------
   HELPERS
   --------------------------------------------------------------------------- *)

function MCDHandle: TContestHandle;
begin
   if not FindContestById(MCD_QSO_PARTY_CONTEST_ID, Result) then
      begin
      raise Exception.Create('MCD-QSO-PARTY is not registered');
      end;
end;

function MakeMCD(const aStation: TStationContext): TContestBase;
begin
   Result := ContestClassFor(MCDHandle).Create(MCDHandle);
   Result.SetStation(aStation);
end;

(* A QSO THAT RECEIVED aReceived ('MC260', or '' for a serial): the member
   number in its own field since #486 (TenTenNum, digits only), as the parse
   stores it; the QTH holds nothing for this contest. A text that is no
   member number the field holds ('MC', 'MC12A', 'MC0') leaves no number. *)
function MCDQso(aBand: BandType; aMode: ModeType; const aReceived: string): ContestExchange;
var
   number: Word;
begin
   Result := Default(ContestExchange);
   Result.Band := aBand;
   Result.Mode := aMode;
   Result.TenTenNum := $FFFF;
   if TContestMarconiClubQP.TryMemberNumberOf(aReceived, number) then
      begin
      Result.TenTenNum := number;
      end;
end;

function PointsFor(aBand: BandType; aMode: ModeType; const aReceived: string): integer;
var
   contestObject: TContestBase;
   qso: ContestExchange;
begin
   contestObject := MakeMCD(NoStation);
   try
      qso := MCDQso(aBand, aMode, aReceived);
      qso.QSOPoints := 99;
      contestObject.ScoreQSO(qso);
      Result := qso.QSOPoints;
   finally
      contestObject.Free;
   end;
end;

(* ---------------------------------------------------------------------------
   IDENTITY, BANDS, POINTS
   --------------------------------------------------------------------------- *)

procedure TContestMarconiClubQPTests.Test_MCDIdentity;
var
   h: TContestHandle;
   identity: TContestBase;
   legacy: integer;
begin
   BeginTest('Test_MCDIdentity');
   CheckTrue(FindContestById('MCD-QSO-PARTY', h), 'the id resolves');
   CheckTrue(ContestClassFor(h) = TContestMarconiClubQP, 'to its class');
   CheckEquals('MCD-QSO-PARTY', ContestId(h), 'the stored id');
   CheckFalse(ContestLegacyNumber(h, legacy), 'a new contest has no legacy number');
   identity := ContestIdentity(h);
   CheckEquals('Marconi Club A.R.I. Loano QSO Party Day', identity.DisplayName, 'display name');
   (* Issue #450 and DXLog's CABRILLO_CONTEST_NAME; the rules name none. *)
   CheckEquals('MCD-QSO-PARTY', identity.CabrilloName, 'Cabrillo CONTEST:');
   CheckEquals('MCD-QSO-PARTY', identity.ADIFContestId, 'ADIF CONTEST_ID');
   CheckEquals(710, identity.WA7BNMId, 'the contest calendar entry');
   CheckEquals('Mem #', identity.PrefixColumnHeading, 'the multiplier column');
   CheckEquals('Members', identity.TotalsDisplay.PrefixMultsCaption, 'the totals row');
   CheckEquals('', identity.SubmissionEmail, 'logs go through the sponsor''s portal');
   CheckEquals('', identity.DomesticFileName, 'no domestic file');
   (* "Each station may be worked only once per band"; "member station
      worked counts as a MULTIPLIER on each band". *)
   CheckTrue(identity.Flags = [cfQSOByBand, cfMultByBand], 'QSOs and multipliers per band');
   CheckTrue(identity.HasPrefixMultiplier, 'the member is the prefix (string-key) multiplier');
   CheckFalse(identity.HasDXMultiplier, 'no DX multiplier');
   CheckFalse(identity.HasZoneMultiplier, 'no zone multiplier');
   CheckFalse(ContestHasDomesticMultiplier(identity), 'no domestic multiplier');
   CheckFalse(identity.IsUSQSOParty, 'not a US state party');
end;

(* "Bands: 20m - 40m - 80m"; "Mode: CW". *)
procedure TContestMarconiClubQPTests.Test_MCDBandsAndMode;
var
   identity: TContestBase;
   b: BandType;
   m: ModeType;
begin
   BeginTest('Test_MCDBandsAndMode');
   identity := ContestIdentity(MCDHandle);
   for b := Low(BandType) to High(BandType) do
      begin
      CheckTrue(identity.UsesBand(b) = (b in [Band80, Band40, Band20]),
                'band ' + IntToStr(Ord(b)) + ' credited exactly when 80, 40 or 20 m');
      end;
   for m := Low(ModeType) to High(ModeType) do
      begin
      CheckTrue(identity.RunsInMode(m) = (m = CW), 'mode ' + IntToStr(Ord(m)) + ': CW only');
      end;
   CheckTrue(ContestCreditsMode(identity, CW, eCW), 'CW is credited');
   CheckTrue(ContestCreditsMode(identity, CW, eNoMode), 'CW with no submode is credited');
   CheckFalse(ContestCreditsMode(identity, Phone, eUSB), 'phone is not');
   CheckFalse(ContestCreditsMode(identity, Digital, eRTTY), 'RTTY is not');
   CheckEquals(0, PointsFor(Band15, CW, 'MC260'), 'a 15 m QSO scores 0');
   CheckEquals(0, PointsFor(Band160, CW, ''), 'a 160 m QSO scores 0');
end;

(* "5 points for each valid QSO with Marconi Club (MC) members. 1 point for
   each valid QSO with Non-Member (Independent) stations." *)
procedure TContestMarconiClubQPTests.Test_MCDPoints;
var
   b: BandType;
begin
   BeginTest('Test_MCDPoints');
   for b in [Band80, Band40, Band20] do
      begin
      CheckEquals(5, PointsFor(b, CW, 'MC260'), 'a member, band ' + IntToStr(Ord(b)));
      CheckEquals(1, PointsFor(b, CW, ''), 'a non-member, band ' + IntToStr(Ord(b)));
      end;
   CheckEquals(5, PointsFor(Band20, CW, 'mc9'), 'a member number in lower case');
   CheckEquals(1, PointsFor(Band20, CW, 'MC'), 'MC alone is no member number');
   CheckEquals(1, PointsFor(Band20, CW, 'MC12A'), 'MC12A is no member number');
end;

procedure TContestMarconiClubQPTests.Test_MCDMemberNumber;
var
   contestObject: TContestBase;
   qso: ContestExchange;
   key: PrefixMultiplierString;
   number: Word;
begin
   BeginTest('Test_MCDMemberNumber');
   CheckTrue(TContestMarconiClubQP.IsMemberNumber('MC123'), 'MC123');
   CheckTrue(TContestMarconiClubQP.IsMemberNumber(' mc0 '), 'case and blanks ignored');
   CheckFalse(TContestMarconiClubQP.IsMemberNumber('123'), 'a serial is no member number');
   CheckFalse(TContestMarconiClubQP.IsMemberNumber('DX'), 'DX is none');
   CheckFalse(TContestMarconiClubQP.IsMemberNumber('MC 12'), 'no blank inside');
   (* THE NUMBER THE FIELD HOLDS (#486): digits, leading zeros dropped,
      1..65534. CHANGED BY #486: MC000 was the number 0 (MemberKey '0'); the
      member-number field has no 0 (uContestBase.ReceivedFieldsHeld), so it
      is no member number now. *)
   CheckTrue(TContestMarconiClubQP.TryMemberNumberOf('MC060', number) and (number = 60),
             'leading zeros dropped');
   CheckTrue(TContestMarconiClubQP.TryMemberNumberOf('MC65534', number) and (number = 65534),
             'the largest number the field holds');
   CheckFalse(TContestMarconiClubQP.TryMemberNumberOf('MC000', number), 'MC000: no member 0');
   CheckFalse(TContestMarconiClubQP.TryMemberNumberOf('MC65535', number), 'MC65535: the field''s none');
   CheckFalse(TContestMarconiClubQP.TryMemberNumberOf('MC99999999999', number), 'too many digits');
   CheckFalse(TContestMarconiClubQP.TryMemberNumberOf('001', number), 'no number for a serial');

   (* THE KEY IS ALWAYS ANSWERED, '' for a non-member, so a stored record
      edited from member to non-member keeps no stale key. *)
   contestObject := MakeMCD(NoStation);
   try
      qso := MCDQso(Band20, CW, 'MC260');
      CheckTrue(contestObject.PrefixMultiplierKey(qso, key), 'a member: answered');
      CheckEquals('260', string(key), 'the member''s key');
      qso := MCDQso(Band20, CW, '');
      CheckTrue(contestObject.PrefixMultiplierKey(qso, key), 'a non-member: answered');
      CheckEquals('', string(key), 'the empty key');
   finally
      contestObject.Free;
   end;
end;

(* "Members: RS(T) + MC + membership number"; "Non-Members: RS(T) + Serial
   Number". A member states MY STATE = MCnnn for the contest; anything else,
   the everyday MY STATE included, sends the serial. *)
procedure TContestMarconiClubQPTests.Test_MCDSentStateIsAMemberNumberOrNothing;

   function SentStateFor(const aMyState: string; aStated: boolean; out aIsStated: boolean): string;
   var
      station: TStationContext;
      session: TSessionDefaults;
   begin
      station := NoStation;
      station.MyState := aMyState;
      station.MyStateStatedForContest := aStated;
      session := TSessionDefaults.Create;
      try
         ContestIdentity(MCDHandle).DescribeSession(station, session);
         aIsStated := session.IsStated(svSentState);
         Result := session.SentState;
      finally
         session.Free;
      end;
   end;

var
   stated: boolean;
   sent: string;
begin
   BeginTest('Test_MCDSentStateIsAMemberNumberOrNothing');
   (* A DATABASE MADE BEFORE MY MEMBER NO (2026-12-10) held the number in MY
      STATE, stated for the contest: still sent. MY MEMBER NO's own cases are
      uTestClubMemberNumber's. *)
   sent := SentStateFor('MC260', True, stated);
   CheckTrue(stated and (sent = 'MC260'), 'a member number stated for the contest in MY STATE is sent');

   sent := SentStateFor('FL', False, stated);
   CheckTrue(stated and (sent = ''), 'the everyday MY STATE is never sent: the serial is');

   sent := SentStateFor('FL', True, stated);
   CheckTrue(stated and (sent = ''), 'a stated value that is no member number sends the serial');

   sent := SentStateFor('MC260', False, stated);
   CheckTrue(stated and (sent = ''), 'an everyday MY STATE of MC260 is not this contest''s');
end;

procedure TContestMarconiClubQPTests.Test_MCDNewContestRefusesANonMemberNumber;
var
   identity: TContestBase;
begin
   BeginTest('Test_MCDNewContestRefusesANonMemberNumber');
   identity := ContestIdentity(MCDHandle);
   (* The row is MY MEMBER NO since 2026-12-10. *)
   CheckEquals('', identity.NewContestValueRefusal(ncfMyMemberNo, 'MC123'), 'MC123 accepted');
   CheckEquals('', identity.NewContestValueRefusal(ncfMyMemberNo, 'mc7'), 'mc7 accepted');
   CheckTrue(identity.NewContestValueRefusal(ncfMyMemberNo, 'FL') <> '', 'FL refused');
   CheckTrue(identity.NewContestValueRefusal(ncfMyMemberNo, '123') <> '', '123 refused');
   CheckEquals('', identity.NewContestValueRefusal(ncfMyState, 'FL'), 'MY STATE is no longer the number');
   CheckEquals('', identity.NewContestValueRefusal(ncfMyName, 'TOM'), 'another field is not judged');
   (* AND EDIT QSO'S MY MEMBER NO BOX: the same rule, empty allowed (a
      non-member). *)
   CheckTrue(ContestUsesStationFact(identity, sfMemberNo), 'Edit QSO''s member box is the contest''s');
   CheckEquals('', identity.StationFactProblem(sfMemberNo, 'MC12'), 'MC12 accepted in Edit QSO');
   CheckEquals('', identity.StationFactProblem(sfMemberNo, ''), 'empty accepted in Edit QSO');
   CheckTrue(identity.StationFactProblem(sfMemberNo, '343') <> '', '343 refused in Edit QSO');
end;

(* ---------------------------------------------------------------------------
   THE REAL ENGINE -- ParametersOkay and the multiplier sheet
   --------------------------------------------------------------------------- *)

(* The rules' example contact: IU1XXX sends "599 MC260", IK1QBT "599 001".
   "Each MARCONI CLUB A.R.I. LOANO member station worked counts as a
   MULTIPLIER on each band." *)
procedure TContestMarconiClubQPTests.Test_MCDRealEngineParsesAndCountsPerBand;
var
   savedContest: TContestHandle;
   savedQsoByBand: boolean;
   savedQsoByMode: boolean;
   savedMultByBand: boolean;
   savedMultByMode: boolean;
   savedActiveMode: ModeType;
   savedCallWindow: CallString;
   savedList: TCallsignsList;
   savedQualified: TQualifiedDupeSheet;
   ctyPath: string;
   rx: ContestExchange;
   accepted: boolean;

   function Enter(const aCall: string; const aExch: string; aBand: BandType;
                  var aRX: ContestExchange): boolean;
   begin
      aRX := Default(ContestExchange);
      ActiveMode := CW;
      CallWindowString := CallString(aCall);
      ExchangeErrorMessage := '';
      Result := ParametersOkay(CallString(aCall), Str40(aExch), aBand, CW,
                               14030000, aRX);
      aRX.ceRecordKind := rkQSO;
      aRX.ceContest := Contest;
      if Result then
         begin
         Sheet.SetMultFlags(aRX);
         Sheet.AddQSOToSheets(@aRX, False);
         AddQSOToDupeSheets(aRX, False);
         end;
   end;

   (* Parse and ask the log, WITHOUT adding: the question is whether this
      QSO would be a dupe of what is already logged. *)
   function WouldBeADupe(const aCall: string; const aExch: string;
                         aBand: BandType; var aRX: ContestExchange): boolean;
   begin
      aRX := Default(ContestExchange);
      ActiveMode := CW;
      CallWindowString := CallString(aCall);
      ExchangeErrorMessage := '';
      Result := ParametersOkay(CallString(aCall), Str40(aExch), aBand, CW,
                               14030000, aRX);
      aRX.ceRecordKind := rkQSO;
      aRX.ceContest := Contest;
      if Result then
         begin
         Result := VisibleLog.QSOIsADupe(aRX);
         end;
   end;

begin
   BeginTest('Test_MCDRealEngineParsesAndCountsPerBand');
   ctyPath := ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' +
              PathDelim + 'target' + PathDelim + 'cty.dat';
   CheckTrue(ctyLoadInCountryFile(ctyPath, False, False, True), 'cty.dat loads');

   savedContest := Contest;
   savedQsoByBand := Settings.Qso.ByBand;
   savedQsoByMode := Settings.Qso.ByMode;
   savedMultByBand := Settings.Mult.ByBand;
   savedMultByMode := Settings.Mult.ByMode;
   savedActiveMode := ActiveMode;
   savedCallWindow := CallWindowString;
   savedList := CallsignsList;
   savedQualified := QualifiedDupes;
   CallsignsList := TCallsignsList.Create;
   QualifiedDupes := TQualifiedDupeSheet.Create;
   try
      Contest := MCDHandle;
      ReleaseActiveContest;
      (* The flags FROM THE CLASS, as ApplyContestTraits sets them. *)
      Settings.Qso.ByBand := ContestIdentity(MCDHandle).QSOByBand;
      Settings.Qso.ByMode := ContestIdentity(MCDHandle).QSOByMode;
      Settings.Mult.ByBand := ContestIdentity(MCDHandle).MultByBand;
      Settings.Mult.ByMode := ContestIdentity(MCDHandle).MultByMode;
      mo.ClearAllMults;

      accepted := Enter('IU1XXX', '599 MC260', Band20, rx);
      CheckTrue(accepted, '599 MC260 is taken: ' + string(ExchangeErrorMessage));
      CheckEquals('IU1XXX', string(rx.Callsign), 'MC260 is not taken for a call');
      (* #486: the number in its own field, digits only; nothing in QTH. *)
      CheckEquals(260, Integer(rx.TenTenNum), 'the member number');
      CheckEquals('', string(rx.QTHString), 'the QTH holds no member number');
      CheckEquals(599, Integer(rx.RSTReceived), 'the report');
      CheckEquals('260', string(rx.Prefix), 'the member key');
      CheckTrue(rx.PrefixMult, 'a member on 20 m is a new multiplier');
      CheckEquals(5, Integer(rx.QSOPoints), 'a member scores 5');

      accepted := Enter('IK1QBT', '599 001', Band20, rx);
      CheckTrue(accepted, '599 001 is taken: ' + string(ExchangeErrorMessage));
      CheckEquals(1, Integer(rx.NumberReceived), 'the serial');
      CheckEquals('', string(rx.QTHString), 'no QTH');
      CheckEquals($FFFF, Integer(rx.TenTenNum), 'no member number');
      CheckFalse(rx.PrefixMult, 'a non-member is no multiplier');
      CheckEquals(1, Integer(rx.QSOPoints), 'a non-member scores 1');

      accepted := Enter('IU1XXX', 'MC260', Band40, rx);
      CheckTrue(accepted, 'MC260 alone is taken');
      CheckEquals(260, Integer(rx.TenTenNum), 'the member number, report defaulted');
      CheckTrue(rx.PrefixMult, 'the same member on 40 m is a new multiplier: per band');

      accepted := Enter('I1ABC', 'mc0260', Band20, rx);
      CheckTrue(accepted, 'mc0260 is taken');
      CheckEquals(260, Integer(rx.TenTenNum), 'MC0260 is stored as 260');
      CheckEquals('260', string(rx.Prefix), 'MC0260 keys as 260');
      CheckFalse(rx.PrefixMult, 'MC0260 is member 260 again: no new multiplier on 20 m');

      (* A NUMBER THE FIELD CANNOT HOLD IS REFUSED, NEVER CUT (#486). *)
      accepted := Enter('I1ABC', '599 MC0', Band40, rx);
      CheckFalse(accepted, 'MC0 is refused');
      CheckEquals(UnicodeFormat(SExchangeImproperMarconiMember, ['MC0']),
                  string(ExchangeErrorMessage), 'MC0: the refusal');
      accepted := Enter('I1ABC', '599 MC65535', Band40, rx);
      CheckFalse(accepted, 'MC65535 is refused');
      CheckEquals(UnicodeFormat(SExchangeImproperMarconiMember, ['MC65535']),
                  string(ExchangeErrorMessage), 'MC65535: the refusal');
      accepted := Enter('I1ABC', '599 MC65534', Band80, rx);
      CheckTrue(accepted, 'MC65534 is taken');
      CheckEquals(65534, Integer(rx.TenTenNum), 'the largest member number');

      accepted := Enter('IK1QBT', '12', Band40, rx);
      CheckTrue(accepted, 'a serial alone is taken');
      CheckEquals(12, Integer(rx.NumberReceived), 'the serial alone');

      (* "Each station may be worked only once per band" (cfQSOByBand): the
         same call is a dupe on a band it was worked on and NOT on another,
         member or not. *)
      CheckTrue(WouldBeADupe('IU1XXX', '599 MC260', Band20, rx),
                'IU1XXX again on 20 m is a dupe');
      CheckFalse(WouldBeADupe('IU1XXX', '599 MC260', Band15, rx),
                 'IU1XXX on 15 m is not a dupe');
      CheckTrue(WouldBeADupe('IK1QBT', '599 001', Band20, rx),
                'a non-member again on 20 m is a dupe');
      CheckFalse(WouldBeADupe('IK1QBT', '599 001', Band15, rx),
                 'the non-member on 15 m is not a dupe');
   finally
      mo.ClearAllMults;
      QualifiedDupes.Free;
      QualifiedDupes := savedQualified;
      CallsignsList.Free;
      CallsignsList := savedList;
      CallWindowString := savedCallWindow;
      ActiveMode := savedActiveMode;
      Settings.Mult.ByMode := savedMultByMode;
      Settings.Mult.ByBand := savedMultByBand;
      Settings.Qso.ByMode := savedQsoByMode;
      Settings.Qso.ByBand := savedQsoByBand;
      ExchangeErrorMessage := '';
      Contest := savedContest;
      ReleaseActiveContest;
   end;
end;

(* ---------------------------------------------------------------------------
   EXPORT
   --------------------------------------------------------------------------- *)

(* The rules give an example contact, not a Cabrillo line; the columns are
   DXLog's CABRILLO_LINE: sent RST, sent exchange (MCnnn or the serial),
   received RST, received exchange. *)
procedure TContestMarconiClubQPTests.Test_MCDCabrilloAndADIFColumns;
var
   contestObject: TContestBase;
   member: TMyStationExchange;
   nonMember: TMyStationExchange;
   qso: ContestExchange;
   ctx: TCabrilloQSOContext;
begin
   BeginTest('Test_MCDCabrilloAndADIFColumns');
   contestObject := MakeMCD(NoStation);
   try
      member := Default(TMyStationExchange);
      member.MyState := 'MC260';
      nonMember := Default(TMyStationExchange);
      (* A non-member's row carries its everyday state: never sent. *)
      nonMember.MyState := 'FL';

      ctx := Default(TCabrilloQSOContext);
      ctx.RSTSent := '599';
      ctx.RSTReceived := '599';
      ctx.HisQTH := '';

      (* IU1XXX (member MC260) works IK1QBT, who sends 599 001. *)
      qso := MCDQso(Band40, CW, '');
      qso.RSTSent := 599;
      qso.RSTReceived := 599;
      qso.NumberSent := 7;
      qso.NumberReceived := 1;
      CheckEquals('599 MC260', Trim(contestObject.FormatCabrilloSentExchange(member, qso, ctx)),
                  'a member sends its number');
      CheckEquals('599 001', Trim(contestObject.FormatCabrilloReceivedExchange(member, qso, ctx)),
                  'a serial received, three digits');
      CheckEquals('599 MC260', Trim(contestObject.FormatADIFSentExchange(member, qso)),
                  'STX_STRING: the member number');

      (* IK1QBT (no member) works IU1XXX, who sends 599 MC260. *)
      qso := MCDQso(Band40, CW, 'MC260');
      qso.RSTSent := 599;
      qso.RSTReceived := 599;
      qso.NumberSent := 1;
      qso.NumberReceived := -1;
      CheckEquals('599 001', Trim(contestObject.FormatCabrilloSentExchange(nonMember, qso, ctx)),
                  'a non-member sends the serial, never its everyday state');
      CheckEquals('599 MC260', Trim(contestObject.FormatCabrilloReceivedExchange(nonMember, qso, ctx)),
                  'the member number received');
      (* The shared ADIFSentRSTQSONumber writes '599   1' (FPC's Format pads
         %03d with blanks); what is pinned is the words: report and serial. *)
      CheckEquals('599 1', StringReplace(Trim(contestObject.FormatADIFSentExchange(nonMember, qso)),
                                         '   ', ' ', [rfReplaceAll]),
                  'STX_STRING: the report and the serial, not the everyday state');

      (* THE SPONSOR-APPROVED COLUMN DOES NOT MOVE (#486, NY4I): the real
         numbers seen print exactly as the QTH slot printed them, in the
         6-column field. *)
      qso := MCDQso(Band40, CW, 'MC1020');
      qso.RSTReceived := 599;
      CheckEquals('599 MC1020', contestObject.FormatCabrilloReceivedExchange(nonMember, qso, ctx),
                  'MC1020, the full 3 + 6 columns');
      qso := MCDQso(Band40, CW, 'MC123');
      qso.RSTReceived := 599;
      CheckEquals('599 MC123 ', contestObject.FormatCabrilloReceivedExchange(nonMember, qso, ctx),
                  'MC123, padded to 6');
      (* CHANGED BY #486: a number typed with a leading zero is stored as its
         value, so MC0260 prints MC260 (it printed MC0260). *)
      qso := MCDQso(Band40, CW, 'MC0260');
      qso.RSTReceived := 599;
      CheckEquals('599 MC260 ', contestObject.FormatCabrilloReceivedExchange(nonMember, qso, ctx),
                  'MC0260 prints as the number');
   finally
      contestObject.Free;
   end;
end;

(* OUR ADIF BACK IN (#486): the member number travels only in SRX_STRING
   ('599 MC260'), and the import puts it back in its own field, so the QSO
   scores and keys as a member again. Before #486 nothing read it back. *)
procedure TContestMarconiClubQPTests.Test_MCDADIFImportRestoresTheMemberNumber;
var
   records: TContestExchangeArray;
   contestObject: TContestBase;
   qso: ContestExchange;
   key: PrefixMultiplierString;
begin
   BeginTest('Test_MCDADIFImportRestoresTheMemberNumber');
   CheckEquals(1, ImportADIFFromString(
      '<CALL:6>IU1XXX <CONTEST_ID:13>MCD-QSO-PARTY <BAND:3>20m <MODE:2>CW ' +
      '<RST_RCVD:3>599 <SRX_STRING:9>599 MC260 <EOR>', records), 'one record');
   CheckEquals(260, Integer(records[0].TenTenNum), 'the member number back');
   CheckEquals('', string(records[0].QTHString), 'no QTH');

   CheckEquals(1, ImportADIFFromString(
      '<CALL:6>IK1QBT <CONTEST_ID:13>MCD-QSO-PARTY <BAND:3>20m <MODE:2>CW ' +
      '<RST_RCVD:3>599 <SRX:5>00001 <SRX_STRING:5>599 1 <EOR>', records), 'one record');
   CheckFalse(ReceivedFieldsHeld(records[0]).TenTenNum, 'a serial: no member number');

   CheckEquals(1, ImportADIFFromString(
      '<CALL:6>IU1XXX <CONTEST_ID:13>MCD-QSO-PARTY <BAND:3>20m <MODE:2>CW ' +
      '<RST_RCVD:3>599 <SRX_STRING:9>599 MC260 <EOR>', records), 'one record');
   contestObject := MakeMCD(NoStation);
   try
      qso := records[0];
      qso.Band := Band20;
      qso.Mode := CW;
      contestObject.ScoreQSO(qso);
      CheckEquals(5, Integer(qso.QSOPoints), 'the imported member scores 5');
      CheckTrue(contestObject.PrefixMultiplierKey(qso, key), 'answered');
      CheckEquals('260', string(key), 'and keys as member 260');
   finally
      contestObject.Free;
   end;
end;

(* THE SPONSOR'S REVIEW OF OUR TEST LOG (NY4I, 2026-12-12): Cabrillo 3.0
   template columns -- calls 13, RST 3, exchange 6 -- so the fields start at
   31 / 45 / 49 / 56 / 70 / 74; CATEGORY-TRANSMITTER ONE for a single-op log;
   and a note when the EMAIL tag is blank. The line is built the way PostUnit
   builds it, from the contest's own format, and every column is measured. *)
procedure TContestMarconiClubQPTests.Test_MCDCabrilloFixedColumnsAndSponsorDefaults;
var
   contestObject: TContestBase;
   member: TMyStationExchange;
   qso: ContestExchange;
   ctx: TCabrilloQSOContext;
   firstPart: string;
   line: string;
   other: TContestBase;
begin
   BeginTest('Test_MCDCabrilloFixedColumnsAndSponsorDefaults');
   contestObject := MakeMCD(NoStation);
   try
      member := Default(TMyStationExchange);
      member.MyState := 'MC260';
      ctx := Default(TCabrilloQSOContext);
      ctx.RSTSent := '599';
      ctx.RSTReceived := '599';
      qso := MCDQso(Band40, CW, '');
      qso.RSTSent := 599;
      qso.RSTReceived := 599;
      qso.NumberSent := 7;
      qso.NumberReceived := 1;

      CheckEquals(13, contestObject.CabrilloCallWidth, 'the template gives a call 13 columns');
      CheckEquals('ONE', contestObject.CabrilloDefaultTransmitter, 'a single-op log states ONE');
      CheckTrue(contestObject.CabrilloUsesEmailTag, 'the robot replies by e-mail');

      (* 'QSO: ' + freq + mode + date + time + sent call, as PostUnit writes it. *)
      firstPart := Format('QSO: %5s %s %s %-*s ',
                          ['7000', 'CW', '2026-12-10 0922',
                           contestObject.CabrilloCallWidth, 'IU1XXX']);
      line := Format(contestObject.CabrilloQSOLineFormat,
                     [firstPart,
                      contestObject.FormatCabrilloSentExchange(member, qso, ctx),
                      'IK1QBT',
                      contestObject.FormatCabrilloReceivedExchange(member, qso, ctx),
                      '']);
      CheckEquals('QSO:  7000 CW 2026-12-10 0922 IU1XXX        599 MC260  IK1QBT        599 001   '
                  + #13#10, line, 'the whole line');
      CheckEquals(31, Pos('IU1XXX', line), 'sent call starts at column 31');
      CheckEquals(45, Pos('599 MC260', line), 'sent RST starts at column 45');
      CheckEquals(49, Pos('MC260', line), 'sent exchange starts at column 49');
      CheckEquals(56, Pos('IK1QBT', line), 'received call starts at column 56');
      CheckEquals(70, Pos('599 001', line), 'received RST starts at column 70');
      CheckEquals(74, Pos('001', Copy(line, 70, MaxInt)) + 69, 'received exchange starts at column 74');

      (* ANOTHER CONTEST IS UNTOUCHED: the call stays 7, no default transmitter,
         no e-mail note. *)
      other := ContestIdentity(CQWWCW);
      CheckEquals(7, other.CabrilloCallWidth, 'CQ WW keeps its seven-column call');
      CheckEquals('', other.CabrilloDefaultTransmitter, 'CQ WW states no transmitter');
      CheckFalse(other.CabrilloUsesEmailTag, 'CQ WW has no e-mail note');
   finally
      contestObject.Free;
   end;
end;

(* "Date: January 2, 2027 Time: 07:00 UTC - 21:00 UTC". *)
procedure TContestMarconiClubQPTests.Test_MCDSchedule;
var
   schedule: TContestSchedule;
   errorText: string;
begin
   BeginTest('Test_MCDSchedule');
   CheckEquals('2027-01-02 at 07:00 UTC for 14h', ContestIdentity(MCDHandle).Schedule,
               'the sponsor''s one period');
   CheckTrue(TryParseContestSchedule(ContestIdentity(MCDHandle).Schedule, schedule, errorText),
             'it parses: ' + errorText);
end;

(* ---------------------------------------------------------------------------
   THE MEMBER LIST -- MADE-UP ROWS ONLY: the real list holds names, which are
   personal data and never enter this tree.
   --------------------------------------------------------------------------- *)

procedure WriteText(const aPath, aText: string);
var
   lines: TStringList;
begin
   lines := TStringList.Create;
   try
      lines.Text := AnsiString(aText);
      lines.SaveToFile(AnsiString(aPath));
   finally
      lines.Free;
   end;
end;

function ReadText(const aPath: string): string;
var
   lines: TStringList;
begin
   lines := TStringList.Create;
   try
      lines.LoadFromFile(AnsiString(aPath));
      Result := string(lines.Text);
   finally
      lines.Free;
   end;
end;

procedure TContestMarconiClubQPTests.Test_MCDMemberListIsConvertedAndValidated;
var
   folder: string;
   source: string;
   target: string;
   rows: integer;
   skipped: integer;
   reason: string;
   text: string;
   identity: TContestBase;
begin
   BeginTest('Test_MCDMemberListIsConvertedAndValidated');
   identity := ContestIdentity(MCDHandle);
   CheckEquals('https://www.marconiclub.it/List_Members_MC.csv', identity.CallHistorySourceURL,
               'the sponsor''s list is the source');
   CheckTrue(Assigned(identity.CallHistorySourceConverter), 'with its converter');
   CheckEquals('MCD-QSO-PARTY.txt', identity.CallHistoryFileName, 'saved under the contest''s name');

   CheckTrue(MemberListCallIsPlausible('K1ZZ'), 'K1ZZ');
   CheckTrue(MemberListCallIsPlausible('IK1ZZZ/P'), 'a portable call');
   CheckFalse(MemberListCallIsPlausible('KZZ'), 'no digit');
   CheckFalse(MemberListCallIsPlausible('123'), 'no letter');
   CheckFalse(MemberListCallIsPlausible('K1 ZZ'), 'a blank');
   CheckFalse(MemberListCallIsPlausible('<B>K1'), 'markup');
   CheckFalse(MemberListCallIsPlausible('/K1ZZ'), 'a leading slash');

   folder := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'tr4w-mcd-' +
             IntToStr(Random(100000000)) + PathDelim;
   ForceDirectories(folder);
   source := folder + 'list.csv';
   target := folder + 'out.txt';
   try
      (* THE SPONSOR'S LAYOUT, made-up rows: three good, then one bad of each
         kind, a repeated call, and a blank line. *)
      WriteText(source, 'MC number;Call;Name'#13#10 +
                        'MC1;K1ZZ;Fakename'#13#10 +
                        'mc2; k2zz ;Othername'#13#10 +
                        'MC3;IK1ZZZ'#13#10 +
                        'XX4;K4ZZ;Badnumber'#13#10 +
                        'MC5;NOCALL;Badcall'#13#10 +
                        'MC6'#13#10 +
                        'MC7;K1ZZ;Repeated'#13#10 +
                        #13#10);
      CheckTrue(ConvertMarconiClubMemberList(source, target, rows, skipped, reason),
                'the list converts: ' + reason);
      CheckEquals(3, rows, 'three good rows');
      CheckEquals(4, skipped, 'four refused and counted');
      text := ReadText(target);
      CheckTrue(Pos('!!Order!!,Call,Exch1', text) = 1, 'the call history layout: ' + text);
      CheckTrue(Pos('K1ZZ,MC1', text) > 0, 'K1ZZ is MC1');
      CheckTrue(Pos('K2ZZ,MC2', text) > 0, 'trimmed and upper-cased');
      CheckTrue(Pos('IK1ZZZ,MC3', text) > 0, 'a row with no name is kept');
      CheckTrue(Pos('MC7', text) = 0, 'a repeated call keeps its first number');
      CheckTrue(Pos('name', LowerCase(text)) = 0, 'no name is written');

      (* NOT THE LIST: a web page, another header, a header only. Nothing is
         written. *)
      SysUtils.DeleteFile(target);
      WriteText(source, '<html><body>maintenance</body></html>');
      CheckFalse(ConvertMarconiClubMemberList(source, target, rows, skipped, reason), 'a web page');
      CheckTrue(reason <> '', 'says why');
      CheckFalse(FileExists(target), 'writes nothing');
      WriteText(source, 'Call;Number'#13#10'K1ZZ;MC1'#13#10);
      CheckFalse(ConvertMarconiClubMemberList(source, target, rows, skipped, reason), 'another header');
      WriteText(source, 'MC number;Call;Name'#13#10);
      CheckFalse(ConvertMarconiClubMemberList(source, target, rows, skipped, reason), 'no rows');
      CheckFalse(FileExists(target), 'still nothing written');
   finally
      SysUtils.DeleteFile(source);
      SysUtils.DeleteFile(target);
      RemoveDir(folder);
   end;
end;

(* TR4W NEVER EXPORTS NON-COMPLIANT ADIF: a member's MY STATE is its MCnnn,
   which is no subdivision of any DXCC, so MY_STATE is left out (the number
   is in STX_STRING). A non-member's everyday state is still written. *)
procedure TContestMarconiClubQPTests.Test_MCDMemberNumberIsNeverAnADIFMyState;
var
   facts: TQsoMyFacts;
   qso: ContestExchange;
   text: string;
begin
   BeginTest('Test_MCDMemberNumberIsNeverAnADIFMyState');
   CheckFalse(ContestIdentity(MCDHandle).MyStateIsASubdivision('MC123'), 'MC123 is no place');
   CheckTrue(ContestIdentity(MCDHandle).MyStateIsASubdivision('FL'), 'FL is');
   CheckTrue(ContestIdentity(NoContest).MyStateIsASubdivision('MC123'), 'the base: MY STATE is a place');

   qso := Default(ContestExchange);
   qso.ceContest := MCDHandle;
   facts := NotCapturedMyFacts;
   facts.Source := mfsLogged;
   facts.Call := 'IU1ZZZ';
   facts.Country := 'I';
   facts.State := 'MC123';
   text := EmitADIFMyStationFields(qso, facts, '');
   CheckTrue(Pos('<MY_STATE', text) = 0, 'an Italian member: no MY_STATE: ' + text);
   (* The number is the club's MY_SIG_INFO (2026-12-10). *)
   CheckTrue(Pos('<MY_SIG:11>MARCONICLUB', text) > 0, 'MY_SIG names the club: ' + text);
   CheckTrue(Pos('<MY_SIG_INFO:5>MC123', text) > 0, 'MY_SIG_INFO is the number: ' + text);

   facts.Country := 'K';
   text := EmitADIFMyStationFields(qso, facts, '');
   CheckTrue(Pos('<MY_STATE', text) = 0, 'a US member: no MY_STATE: ' + text);

   facts.State := 'FL';
   text := EmitADIFMyStationFields(qso, facts, '');
   CheckTrue(Pos('<MY_STATE:2>FL', text) > 0, 'a non-member''s state is still written: ' + text);
end;

procedure TContestMarconiClubQPTests.RunAllTests;
begin
   Test_MCDIdentity;
   Test_MCDBandsAndMode;
   Test_MCDPoints;
   Test_MCDMemberNumber;
   Test_MCDSentStateIsAMemberNumberOrNothing;
   Test_MCDNewContestRefusesANonMemberNumber;
   Test_MCDRealEngineParsesAndCountsPerBand;
   Test_MCDCabrilloAndADIFColumns;
   Test_MCDADIFImportRestoresTheMemberNumber;
   Test_MCDCabrilloFixedColumnsAndSponsorDefaults;
   Test_MCDSchedule;
   Test_MCDMemberListIsConvertedAndValidated;
   Test_MCDMemberNumberIsNeverAnADIFMyState;
end;

end.
