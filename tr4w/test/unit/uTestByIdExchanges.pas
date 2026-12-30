(* WHAT A CONTEST REGISTERED BY ITS ID WRITES OF AN EXCHANGE -- issue 376.
  uTestCabrilloColumns and uTestADIFSentExchange pin the two Cabrillo columns
  and the ADIF sent exchange of every contest with a ContestType member, taken
  from the old machine. A contest registered by id never had that machine, so
  it is pinned here, at the same stations and inputs.

  THE FIXTURE, fixtures/by-id-exchanges.txt, one line per contest, input and
  answer:

     <id> | <input> | <stations> | [sent] | [received] | [ADIF sent]

  Stations that write the same share a line. It records what the classes wrote
  on 2026-12-30: it shows a CHANGE, and does not prove a layout is the
  sponsor's -- each contest's own unit tests do that. After a deliberate
  change, or for a new contest, take the lines of THAT contest from
  by-id-exchanges-actual.txt, which every run writes beside the test exe, once
  they have been read against the rules. *)
unit uTestByIdExchanges;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TByIdExchangesTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_EveryByIdContestWritesItsPinnedExchanges;
   end;

implementation

uses
   Classes,
   SysUtils,
   VC,
   uContestBase,
   uContestRegistry,
   uTestCabrilloColumns,   (* the eight inputs *)
   uTestContestObjects,
   uTestExchangeFields,    (* the seven stations *)
   uTestRegisteredContests;

const
   FIXTURE_FILE_NAME = 'by-id-exchanges.txt';
   ACTUAL_FILE_NAME = 'by-id-exchanges-actual.txt';

(* What the contest writes at one station for one input. *)
function Written(aContest: TContestHandle; aStation: TPinStation; aVariant: integer): string;
var
   obj: TContestBase;
begin
   obj := Make(aContest, PinStation(aStation, aContest));
   try
      Result := '[' + obj.FormatCabrilloSentExchange(PinMy(aVariant), PinQso(aVariant), PinCtx(aVariant)) +
                '] | [' +
                obj.FormatCabrilloReceivedExchange(PinMy(aVariant), PinQso(aVariant), PinCtx(aVariant)) +
                '] | [' + obj.FormatADIFSentExchange(PinMy(aVariant), PinQso(aVariant)) + ']';
   finally
      obj.Free;
      end;
end;

(* One contest's lines for one input: a line per different answer, naming the
  stations that give it. *)
procedure AddLines(aLines: TStringList; aContest: TContestHandle; aVariant: integer);
var
   texts: array[TPinStation] of string;
   s, other: TPinStation;
   names: string;
   first: boolean;
begin
   for s := Low(TPinStation) to High(TPinStation) do
      begin
      texts[s] := Written(aContest, s, aVariant);
      end;
   for s := Low(TPinStation) to High(TPinStation) do
      begin
      first := True;
      names := '';
      for other := Low(TPinStation) to High(TPinStation) do
         begin
         if texts[other] = texts[s] then
            begin
            if other < s then
               begin
               first := False;
               end;
            if names <> '' then
               begin
               names := names + ' ';
               end;
            names := names + PinStationCall(other);
            end;
         end;
      if first then
         begin
         aLines.Add(AnsiString(ContestId(aContest) + ' | ' + IntToStr(aVariant) + ' | ' + names +
                               ' | ' + texts[s]));
         end;
      end;
end;

procedure TByIdExchangesTests.Test_EveryByIdContestWritesItsPinnedExchanges;
var
   contests: TContestIdentityList;
   handle: TContestHandle;
   fixture, actual: TStringList;
   folder: string;
   k, v, i, walked: integer;
begin
   BeginTest('Test_EveryByIdContestWritesItsPinnedExchanges');
   folder := ExtractFilePath(ParamStr(0));
   contests := ContestsToWalk;
   walked := 0;
   fixture := TStringList.Create;
   actual := TStringList.Create;
   try
      for k := 0 to High(contests) do
         begin
         handle := HandleOf(contests[k]);
         if handle.ToByte >= FirstByIdContestHandle.ToByte then
            begin
            Inc(walked);
            for v := 0 to VARIANTS - 1 do
               begin
               AddLines(actual, handle, v);
               end;
            end;
         end;
      actual.SaveToFile(AnsiString(folder + ACTUAL_FILE_NAME));
      CheckTrue(walked > 0, 'there are contests registered by id');

      if not FileExists(folder + 'fixtures' + PathDelim + FIXTURE_FILE_NAME) then
         begin
         CheckTrue(False, 'FIXTURE MISSING: fixtures/' + FIXTURE_FILE_NAME);
         Exit;
         end;
      fixture.LoadFromFile(AnsiString(folder + 'fixtures' + PathDelim + FIXTURE_FILE_NAME));
      for i := fixture.Count - 1 downto 0 do
         begin
         if (Trim(string(fixture[i])) = '') or (Copy(string(fixture[i]), 1, 1) = '#') then
            begin
            fixture.Delete(i);
            end;
         end;
      (* Both ways, so a contest that is new and one that is gone both show. *)
      for i := 0 to actual.Count - 1 do
         begin
         CheckTrue(fixture.IndexOf(actual[i]) >= 0, 'written but not pinned: ' + string(actual[i]));
         end;
      for i := 0 to fixture.Count - 1 do
         begin
         CheckTrue(actual.IndexOf(fixture[i]) >= 0, 'pinned but not written: ' + string(fixture[i]));
         end;
   finally
      actual.Free;
      fixture.Free;
   end;
end;

procedure TByIdExchangesTests.RunAllTests;
begin
   Test_EveryByIdContestWritesItsPinnedExchanges;
end;

end.
