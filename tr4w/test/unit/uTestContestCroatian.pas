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

(* THE CROATIAN DX CONTEST THROUGH THE REAL ENGINE -- NY4I, 2026-12-15.

  Sponsor: docs/ContestRules/9ADX-rules.txt (DXLog's 9ADX.txt agrees).
  International stations send RS(T) and their ITU zone; Croatian stations
  send RS(T) and a county abbreviation (croat.dom). The zone multiplier is
  the ITU zone.

  WHAT IS PINNED HERE, through MainUnit.ParametersOkay with croat.dom loaded
  and the shipped cty.dat, then the multiplier sheet as LogContact feeds it:

   * the contest's CTY zone mode is ITU, and a US call resolves to its ITU
     zone (N4AF: 8, where the CQ zone is 5);
   * 9A1AA "599 ZG" takes the county, leaves the zone blank (DUMMYZONE) and
     earns no zone multiplier -- it earns the county multiplier;
   * N4AF "599 8" takes ITU zone 8 and earns the zone multiplier. *)
unit uTestContestCroatian;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TContestCroatianTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_RealEngineZonesAreITUAndA9AStationSendsNone;
      procedure Test_OnlyTheCroatianWithholdsAZoneFromACountry;
      procedure Test_InitialExchangeOffersNoZoneForA9ACall;
   end;

implementation

uses
   SysUtils,
   VC,
   uSettingsModel,
   uMults,
   uCallsigns,
   uCTYDAT,
   uContestBase,
   uContestFactory,
   uContestRegistry,
   uTestContestObjects,
   (* ContestsToWalk -- the registry walk. *)
   uTestRegisteredContests,
   uContestCroatian,
   uInitialExchangeSource,
   FCONTEST,
   LogDupe,
   LogDom,
   LogEdit,
   LogWind,
   LogStuff,
   PostUnit,
   MainUnit;

procedure TContestCroatianTests.Test_RealEngineZonesAreITUAndA9AStationSendsNone;
var
   savedContest: TContestHandle;
   savedTable: TDomQTHTable;
   savedMyCountry: string;
   savedDomesticFilename: string;
   savedZoneMode: ZoneModeType;
   savedMultByBand: boolean;
   savedMultByMode: boolean;
   savedActiveMode: ModeType;
   savedCallWindow: CallString;
   savedList: TCallsignsList;
   savedQualified: TQualifiedDupeSheet;
   ctyPath: string;
   rx: ContestExchange;
   accepted: boolean;

   function Enter(const aCall: string; const aExch: string;
                  var aRX: ContestExchange): boolean;
   begin
      aRX := Default(ContestExchange);
      ActiveMode := CW;
      CallWindowString := CallString(aCall);
      ExchangeErrorMessage := '';
      Result := ParametersOkay(CallString(aCall), Str40(aExch), Band20, CW,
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

begin
   BeginTest('Test_RealEngineZonesAreITUAndA9AStationSendsNone');
   ctyPath := ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' +
              PathDelim + 'target' + PathDelim + 'cty.dat';
   CheckTrue(ctyLoadInCountryFile(ctyPath, False, False, True), 'cty.dat loads');

   savedContest := Contest;
   savedTable := DomQTHTable;
   savedMyCountry := Settings.My.Country;
   savedDomesticFilename := Settings.Contest.DomesticFilename;
   savedZoneMode := CTY.ctyZoneMode;
   savedMultByBand := Settings.Mult.ByBand;
   savedMultByMode := Settings.Mult.ByMode;
   savedActiveMode := ActiveMode;
   savedCallWindow := CallWindowString;
   savedList := CallsignsList;
   savedQualified := QualifiedDupes;
   DomQTHTable := TDomQTHTable.Create;
   CallsignsList := TCallsignsList.Create;
   QualifiedDupes := TQualifiedDupeSheet.Create;
   try
      Settings.My.DeriveCountry('K');
      Settings.Contest.DomesticFilename := 'croat.dom';
      CheckTrue(DomQTHTable.LoadInDomQTHFile(ShippedDomDir + 'croat.dom'),
                'croat.dom loads');

      Contest := ContestHandleOf(CROATIAN);
      ReleaseActiveContest;
      (* WHAT FoundContest SETS FROM THE CLASS: the CTY zone mode and the
         multiplier scope. *)
      CheckEquals(Ord(ITUZoneMode), Ord(ContestIdentity(CROATIAN).ZoneMode),
                  'CROATIAN looks zones up in ITU zone mode');
      CTY.ctyZoneMode := ContestIdentity(CROATIAN).ZoneMode;
      Settings.Mult.ByBand := ContestIdentity(CROATIAN).MultByBand;
      Settings.Mult.ByMode := ContestIdentity(CROATIAN).MultByMode;
      mo.ClearAllMults;

      (* (b) A US CALL IS ITS ITU ZONE: N4AF, CQ 5, ITU 8. *)
      CheckEquals(8, Integer(ctyGetZone('N4AF')),
                  'N4AF is ITU zone 8 under the contest''s zone mode');

      (* (c) A CROATIAN STATION: the county, no zone, no zone multiplier. *)
      accepted := Enter('9A1AA', '599 ZG', rx);
      CheckTrue(accepted, '9A1AA 599 ZG is taken: ' + string(ExchangeErrorMessage));
      CheckEquals('9A', string(rx.QTH.CountryID), '9A1AA is Croatia');
      CheckEquals('ZG', UpperCase(string(rx.DomesticQTH)), 'the county');
      CheckEquals(Integer(DUMMYZONE), Integer(rx.Zone), '9A1AA: the zone is blank');
      CheckFalse(rx.ZoneMult, '9A1AA: no zone multiplier');
      CheckTrue(rx.DomesticMult, '9A1AA: ZG is a new county multiplier');

      (* (d) AN INTERNATIONAL STATION: its ITU zone, a zone multiplier. *)
      accepted := Enter('N4AF', '599 8', rx);
      CheckTrue(accepted, 'N4AF 599 8 is taken: ' + string(ExchangeErrorMessage));
      CheckEquals(8, Integer(rx.Zone), 'N4AF: zone 8');
      CheckTrue(rx.ZoneMult, 'N4AF: zone 8 is a new zone multiplier');
      CheckFalse(rx.DomesticMult, 'N4AF: no county');
   finally
      mo.ClearAllMults;
      QualifiedDupes.Free;
      QualifiedDupes := savedQualified;
      CallsignsList.Free;
      CallsignsList := savedList;
      DomQTHTable.Free;
      DomQTHTable := savedTable;
      CallWindowString := savedCallWindow;
      ActiveMode := savedActiveMode;
      Settings.Mult.ByMode := savedMultByMode;
      Settings.Mult.ByBand := savedMultByBand;
      CTY.ctyZoneMode := savedZoneMode;
      Settings.Contest.DomesticFilename := savedDomesticFilename;
      Settings.My.DeriveCountry(savedMyCountry);
      ExchangeErrorMessage := '';
      Contest := savedContest;
      ReleaseActiveContest;
   end;
end;

(* THE BASE'S "EVERY COUNTRY SENDS A ZONE" IS DELIBERATE, AND ONLY THE
   CROATIAN OVERRIDES IT -- the CLAUDE.md code-smell rule for a default:
   every registered contest is walked, and a contest that starts answering
   otherwise fails here by name. *)
procedure TContestCroatianTests.Test_OnlyTheCroatianWithholdsAZoneFromACountry;
var
   contests: TContestIdentityList;
   k: integer;
   isCroatian: boolean;
begin
   BeginTest('Test_OnlyTheCroatianWithholdsAZoneFromACountry');
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      isCroatian := contests[k] is TContestCroatian;
      CheckEquals(BoolToStr(not isCroatian, True),
                  BoolToStr(ContestReceivedExchangeCarriesZoneFrom(contests[k], '9A'), True),
                  ContestWho(contests[k]) + ': a 9A station sends a zone');
      CheckTrue(ContestReceivedExchangeCarriesZoneFrom(contests[k], 'K'),
                ContestWho(contests[k]) + ': a K station sends a zone');
      end;
   CheckTrue(ContestReceivedExchangeCarriesZoneFrom(nil, '9A'),
             'no contest: every station sends a zone');
end;

(* THE INITIAL EXCHANGE -- NY4I's bench, 2026-12-15: 9A4DS pre-filled '28'.
   Through LOGEDIT.InitialExchangeEntry, the session running the contest's
   zone initial exchange as FoundContest leaves it. The Croatian offers
   nothing for 9A4DS and N4AF's ITU zone; CQ WW CW still offers 9A4DS its CQ
   zone. The call history (TRMASTER) may or may not be loaded in the test
   binary; either source gives the same zone for these calls. *)
procedure TContestCroatianTests.Test_InitialExchangeOffersNoZoneForA9ACall;
var
   savedContest: TContestHandle;
   savedZoneMode: ZoneModeType;
   savedSource: string;
   savedList: TCallsignsList;
begin
   BeginTest('Test_InitialExchangeOffersNoZoneForA9ACall');
   CheckTrue(ctyLoadInCountryFile(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' +
                                  PathDelim + 'target' + PathDelim + 'cty.dat',
                                  False, False, True),
             'cty.dat loads');
   savedContest := Contest;
   savedZoneMode := CTY.ctyZoneMode;
   savedSource := Settings.Contest.InitialExchangeSource;
   savedList := CallsignsList;
   CallsignsList := TCallsignsList.Create;
   try
      Settings.Contest.InitialExchangeSource := INITIAL_EXCHANGE_SOURCE_CONTEST_DEFAULT;

      Contest := ContestHandleOf(CROATIAN);
      ReleaseActiveContest;
      CTY.ctyZoneMode := ContestIdentity(CROATIAN).ZoneMode;
      WriteContestInitialExchange(ContestIdentity(CROATIAN).InitialExchangeKind);
      ApplyInitialExchangeSource;
      CheckEquals('', Trim(InitialExchangeEntry('9A4DS')),
                  'CROATIAN: 9A4DS sends a county, so no zone is offered');
      CheckEquals('8', Trim(InitialExchangeEntry('N4AF')),
                  'CROATIAN: N4AF is offered its ITU zone');

      Contest := ContestHandleOf(CQWWCW);
      ReleaseActiveContest;
      CTY.ctyZoneMode := ContestIdentity(CQWWCW).ZoneMode;
      WriteContestInitialExchange(ContestIdentity(CQWWCW).InitialExchangeKind);
      ApplyInitialExchangeSource;
      CheckEquals('15', Trim(InitialExchangeEntry('9A4DS')),
                  'CQWWCW: 9A4DS is still offered its CQ zone');
   finally
      CallsignsList.Free;
      CallsignsList := savedList;
      Settings.Contest.InitialExchangeSource := savedSource;
      CTY.ctyZoneMode := savedZoneMode;
      Contest := savedContest;
      ReleaseActiveContest;
      WriteContestInitialExchange(ContestIdentity(Contest).InitialExchangeKind);
      ApplyInitialExchangeSource;
   end;
end;

procedure TContestCroatianTests.RunAllTests;
begin
   Test_RealEngineZonesAreITUAndA9AStationSendsNone;
   Test_OnlyTheCroatianWithholdsAZoneFromACountry;
   Test_InitialExchangeOffersNoZoneForA9ACall;
end;

end.
