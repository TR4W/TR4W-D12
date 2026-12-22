unit uTestParksWorked;

(* THE TOTALS GRID'S PARKS ROW (POTA, NY4I 2026-12-22): uParksWorked counts
  the distinct parks worked on each band and across the log. These pin a
  repeat park counted once, a two-fer counting both parks, a park given with
  its location counted as the park, a contact at no park, case, several
  bands, and Clear. *)

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TParksWorkedTests = class(TTestCase)
   protected
      procedure Test_NY4IsExampleCountsTwoParksOnTwentyMeters;
      procedure Test_ATwoFerCountsBothParks;
      procedure Test_ALocatedParkIsThePark;
      procedure Test_NoParkCountsNothing;
      procedure Test_CaseDoesNotMakeANewPark;
      procedure Test_SeveralBandsCountEachBandAndAllOnce;
      procedure Test_ClearForgetsEveryPark;
      procedure Test_TheCountingKey;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   VC,
   uParksWorked;

procedure TParksWorkedTests.Test_NY4IsExampleCountsTwoParksOnTwentyMeters;
var
   parks: TParksWorked;
begin
   BeginTest('Test_NY4IsExampleCountsTwoParksOnTwentyMeters');
   parks := TParksWorked.Create;
   try
      (* US-1880 twice on 20 m (CW), US-3234 once on 20 m (SSB): the grid's
        columns are bands, so the mode does not enter. *)
      parks.Add(Band20, 'US-1880');
      parks.Add(Band20, 'US-1880');
      parks.Add(Band20, 'US-3234');
      CheckEquals(2, parks.Count(Band20), '20 m: two distinct parks');
      CheckEquals(2, parks.Count(AllBands), 'All: two distinct parks');
      CheckEquals(0, parks.Count(Band40), '40 m: none');
   finally
      parks.Free;
   end;
end;

procedure TParksWorkedTests.Test_ATwoFerCountsBothParks;
var
   parks: TParksWorked;
begin
   BeginTest('Test_ATwoFerCountsBothParks');
   parks := TParksWorked.Create;
   try
      parks.Add(Band40, 'US-0663,US-1234');
      CheckEquals(2, parks.Count(Band40), 'one two-fer contact is two parks');
      CheckEquals(2, parks.Count(AllBands), 'and two in All');
      parks.Add(Band40, 'US-1234');
      CheckEquals(2, parks.Count(Band40), 'one of them again adds nothing');
   finally
      parks.Free;
   end;
end;

procedure TParksWorkedTests.Test_ALocatedParkIsThePark;
var
   parks: TParksWorked;
begin
   BeginTest('Test_ALocatedParkIsThePark');
   parks := TParksWorked.Create;
   try
      parks.Add(Band20, 'US-4562@US-CA');
      parks.Add(Band20, 'US-4562');
      parks.Add(Band20, 'US-4562@US-OR');
      CheckEquals(1, parks.Count(Band20),
                  'US-4562 with or without a location is one park');
      CheckEquals(1, parks.Count(AllBands), 'and one in All');
   finally
      parks.Free;
   end;
end;

procedure TParksWorkedTests.Test_NoParkCountsNothing;
var
   parks: TParksWorked;
begin
   BeginTest('Test_NoParkCountsNothing');
   parks := TParksWorked.Create;
   try
      parks.Add(Band20, '');
      parks.Add(Band20, 'FL');
      parks.Add(Band20, '599');
      CheckEquals(0, parks.Count(Band20), 'a contact at no park counts nothing');
      CheckEquals(0, parks.Count(AllBands), 'nor in All');
   finally
      parks.Free;
   end;
end;

procedure TParksWorkedTests.Test_CaseDoesNotMakeANewPark;
var
   parks: TParksWorked;
begin
   BeginTest('Test_CaseDoesNotMakeANewPark');
   parks := TParksWorked.Create;
   try
      parks.Add(Band15, 'us-0663');
      parks.Add(Band15, 'US-0663');
      CheckEquals(1, parks.Count(Band15), 'us-0663 is US-0663');
   finally
      parks.Free;
   end;
end;

procedure TParksWorkedTests.Test_SeveralBandsCountEachBandAndAllOnce;
var
   parks: TParksWorked;
begin
   BeginTest('Test_SeveralBandsCountEachBandAndAllOnce');
   parks := TParksWorked.Create;
   try
      parks.Add(Band40, 'US-1880');
      parks.Add(Band20, 'US-1880');
      parks.Add(Band20, 'US-3234,US-0663');
      parks.Add(Band10, 'US-0663');
      CheckEquals(1, parks.Count(Band40), '40 m: US-1880');
      CheckEquals(3, parks.Count(Band20), '20 m: US-1880, US-3234, US-0663');
      CheckEquals(1, parks.Count(Band10), '10 m: US-0663');
      CheckEquals(3, parks.Count(AllBands), 'All: each park once, whatever its bands');
   finally
      parks.Free;
   end;
end;

procedure TParksWorkedTests.Test_ClearForgetsEveryPark;
var
   parks: TParksWorked;
begin
   BeginTest('Test_ClearForgetsEveryPark');
   parks := TParksWorked.Create;
   try
      parks.Add(Band20, 'US-1880');
      parks.Clear;
      CheckEquals(0, parks.Count(Band20), 'cleared: 20 m is empty');
      CheckEquals(0, parks.Count(AllBands), 'cleared: All is empty');
      parks.Add(Band20, 'US-1880');
      CheckEquals(1, parks.Count(Band20), 'the park counts again after a Clear');
   finally
      parks.Free;
   end;
end;

procedure TParksWorkedTests.Test_TheCountingKey;
begin
   BeginTest('Test_TheCountingKey');
   CheckEquals('US-4562', ParkCountingKey('us-4562@us-ca'), 'the park, upper case, no location');
   CheckEquals('US-0663', ParkCountingKey(' US-0663 '), 'trimmed');
   CheckEquals('', ParkCountingKey('599'), 'a report is no park');
   CheckEquals('', ParkCountingKey(''), 'nothing is no park');
end;

procedure TParksWorkedTests.RunAllTests;
begin
   Test_NY4IsExampleCountsTwoParksOnTwentyMeters;
   Test_ATwoFerCountsBothParks;
   Test_ALocatedParkIsThePark;
   Test_NoParkCountsNothing;
   Test_CaseDoesNotMakeANewPark;
   Test_SeveralBandsCountEachBandAndAllOnce;
   Test_ClearForgetsEveryPark;
   Test_TheCountingKey;
end;

end.
