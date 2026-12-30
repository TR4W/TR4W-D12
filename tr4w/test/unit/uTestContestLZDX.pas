(* THE LZ DX CONTEST'S MULTIPLIERS -- issue 471. Expected values from the sponsor's
  2026 rules, https://lzdx.bfra.bg/rulesen.html: "worked ITU zones + worked LZ
  districts" outside Bulgaria, "worked ITU zones + worked DXCC countries" in it, on
  each band "regardless of the mode". *)
unit uTestContestLZDX;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TContestLZDXTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_AnLZStationCountsCountries;
      procedure Test_EveryoneElseCountsDistricts;
   end;

implementation

uses
   VC,
   uContestBase,
   uContestRegistry,
   uTestContestObjects;

function LZDXAt(const aCountry: string): TContestBase;
var
   station: TStationContext;
begin
   station := NoStation;
   station.MyCountry := CallString(aCountry);
   station.MyContinent := Europe;
   Result := Make(LZDX, station);
end;

function Worked(const aCountry: string): ContestExchange;
begin
   Result.Clear;
   Result.ceContest := ContestHandleOf(LZDX);
   Result.QTH.CountryID := CallString(aCountry);
end;

procedure TContestLZDXTests.Test_AnLZStationCountsCountries;
var
   lz: TContestBase;
   key: DXMultiplierString;
begin
   BeginTest('Test_AnLZStationCountsCountries');
   lz := LZDXAt('LZ');
   try
      CheckTrue(lz.HasZoneMultiplier, 'the ITU zones');
      CheckTrue(lz.HasDXMultiplier, 'and the countries');
      CheckFalse(lz.HasDomesticMultiplier, 'but no district');
      CheckTrue(lz.ChecksQTHAgainstDomesticFile, 'a district received must still be a real one');
      CheckTrue(lz.DXMultiplierKey(Worked('DL'), key), 'Germany counts');
      CheckEquals('DL', string(key), 'as Germany');
      CheckTrue(lz.DXMultiplierKey(Worked('LZ'), key), 'Bulgaria counts too');
      CheckEquals('LZ', string(key), 'as Bulgaria');
      CheckTrue(lz.CountsDomesticCountries, 'the engine does not leave it out');
      CheckTrue(lz.CountryMode = ARRLCountryMode, 'from the DXCC list');
      CheckTrue(logColDXMult in lz.LogColumns, 'with its column in the log');
      CheckTrue(lz.MultByBand and not lz.MultByMode, 'by band, regardless of the mode');
   finally
      lz.Free;
   end;
end;

procedure TContestLZDXTests.Test_EveryoneElseCountsDistricts;
var
   dl: TContestBase;
   key: DXMultiplierString;
begin
   BeginTest('Test_EveryoneElseCountsDistricts');
   dl := LZDXAt('DL');
   try
      CheckTrue(dl.HasZoneMultiplier, 'the ITU zones');
      CheckTrue(dl.HasDomesticMultiplier, 'and the LZ districts');
      CheckTrue(dl.ChecksQTHAgainstDomesticFile, 'which are checked');
      CheckFalse(dl.HasDXMultiplier, 'but no country');
      CheckFalse(dl.DXMultiplierKey(Worked('LZ'), key), 'not even Bulgaria');
      CheckFalse(dl.CountsDomesticCountries, 'none is counted');
      CheckFalse(logColDXMult in dl.LogColumns, 'and none is shown');
   finally
      dl.Free;
   end;
end;

procedure TContestLZDXTests.RunAllTests;
begin
   Test_AnLZStationCountsCountries;
   Test_EveryoneElseCountsDistricts;
end;

end.
