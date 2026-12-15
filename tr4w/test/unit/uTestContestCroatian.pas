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

procedure TContestCroatianTests.RunAllTests;
begin
   Test_RealEngineZonesAreITUAndA9AStationSendsNone;
end;

end.
