unit uTestSpecialCalls;
{$I ..\..\src\tr4w.inc}

(* SPECIAL CALLS (2026-12-20): THE LIST, ITS MATCHING, ITS STORAGE AND THE
  BONUS-STATION ANSWER.

  uSpecialCalls is a leaf, so matching, the entry parse, the readable-text
  rule and the star are pinned with no settings object, window or log. The
  settings member is pinned through the real JSON round trip, and the bonus
  decision through real contest classes over an in-memory log. What these
  cannot judge -- how the colour and the star look on a screen, in a light and
  a dark theme -- is in docs/BENCH_QUEUE.md.

  The calls here are invented (K1ABC and the like), not anyone's. *)

interface

uses
   uTR4WTestFramework;

type
   TSpecialCallsTests = class(TTestCase)
   protected
      procedure Test_MatchesOnTheBaseCall;
      procedure Test_ACallThatMerelyContainsAnEntryDoesNotMatch;
      procedure Test_CaseAndBlanksAreFolded;
      procedure Test_TheEqualLengthPrefixTieIsAKnownLimit;
      procedure Test_EntryParseTakesANote;
      procedure Test_EntryRejectsAreNamed;
      procedure Test_AddRemoveAndDuplicate;
      procedure Test_PutChangesANoteAndNoOtherEntry;
      procedure Test_LoadReplacesAndReportsRejects;
      procedure Test_LoadingTwiceGivesNoDuplicates;
      procedure Test_SaveIsSortedAndCanonical;
      procedure Test_TheSettingsMemberRoundTripsAndOldFilesAreEmpty;
      procedure Test_ColourRoleDefaultAndBadToken;
      procedure Test_ReadableTextFollowsTheFill;
      procedure Test_TheStarHasTenPointsAboutItsCentre;
      procedure Test_CallSpanInLiveAndShDxLines;
      procedure Test_SpecialAndDupeAndMultStayIndependent;
      procedure Test_BonusScopes;
      procedure Test_SpecialStatusFollowsTheSettings;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils, Classes, Generics.Collections, Types, Graphics,
   uJSON, VC, uSettingsModel, uSpots, uDXSpotParse, uSpecialCalls,
   uContestBase, uContestRegistry, uContestMissouriQP,
   uContestBritishColumbiaQP, uContestArkansasQP, uContestWisconsinQP,
   uSpecialCallStatus, uTestRegisteredContests;

function ListOf(const aEntries: array of string): TSpecialCallList;
var
   i: integer;
   call: string;
   problem: TSpecialCallProblem;
begin
   Result := TSpecialCallList.Create;
   for i := Low(aEntries) to High(aEntries) do
      begin
      Result.Add(aEntries[i], call, problem);
      end;
end;

procedure TSpecialCallsTests.Test_MatchesOnTheBaseCall;
var
   list: TSpecialCallList;
begin
   BeginTest('Test_MatchesOnTheBaseCall');
   list := ListOf(['K1ABC']);
   try
      CheckTrue(list.Contains('K1ABC'), 'the call itself');
      CheckTrue(list.Contains('K1ABC/P'), 'a suffix');
      CheckTrue(list.Contains('K1ABC/QRP'), 'a longer suffix');
      CheckTrue(list.Contains('VE3/K1ABC'), 'a visiting prefix');
      CheckTrue(list.Contains('W4/K1ABC/M'), 'prefix and suffix');
      CheckFalse(list.Contains('K1ABD'), 'a different call');
      CheckFalse(list.Contains(''), 'nothing is never special');
   finally
      list.Free;
   end;
end;

procedure TSpecialCallsTests.Test_ACallThatMerelyContainsAnEntryDoesNotMatch;
var
   list: TSpecialCallList;
begin
   BeginTest('Test_ACallThatMerelyContainsAnEntryDoesNotMatch');
   list := ListOf(['K1AB', 'N2XY']);
   try
      CheckFalse(list.Contains('K1ABC'), 'longer call that starts with an entry');
      CheckFalse(list.Contains('NK1AB'), 'longer call that ends with an entry');
      CheckFalse(list.Contains('N2XYZ'), 'one extra letter');
      CheckTrue(list.Contains('N2XY'), 'the entry itself still matches');
   finally
      list.Free;
   end;
end;

procedure TSpecialCallsTests.Test_CaseAndBlanksAreFolded;
var
   list: TSpecialCallList;
begin
   BeginTest('Test_CaseAndBlanksAreFolded');
   list := ListOf(['  k1abc  ']);
   try
      CheckTrue(list.Contains('K1ABC'), 'an entry typed in lower case');
      CheckTrue(list.Contains('k1abc/p'), 'a spot in lower case');
      CheckEquals(1, list.Count, 'one entry');
   finally
      list.Free;
   end;
end;

procedure TSpecialCallsTests.Test_TheEqualLengthPrefixTieIsAKnownLimit;
begin
   (* UNFIXED, PINNED, REPORTED: LongestCallPart takes the FIRST of two parts
     of equal length, so a visiting call whose prefix is as long as the call
     (VE3/K1A: three and three) is read as its prefix. A longer part on either
     side is never fooled. *)
   BeginTest('Test_TheEqualLengthPrefixTieIsAKnownLimit');
   CheckEquals('VE3', SpecialCallBase('VE3/K1A'), 'the tie goes to the first part');
   CheckEquals('K1ABC', SpecialCallBase('VE3/K1ABC'), 'a longer call wins');
end;

procedure TSpecialCallsTests.Test_EntryParseTakesANote;
var
   call, note: string;
begin
   BeginTest('Test_EntryParseTakesANote');
   CheckEquals(Ord(scpNone), Ord(SpecialCallEntryParse('K1ABC club friend', call, note)),
               'call and note');
   CheckEquals('K1ABC', call, 'the call');
   CheckEquals('club friend', note, 'the note');
   CheckEquals(Ord(scpNone), Ord(SpecialCallEntryParse('K1ABC/P', call, note)),
               'a portable is reduced');
   CheckEquals('K1ABC', call, 'to its base call');
   CheckEquals('', note, 'with no note');
   CheckEquals('K1ABC', SpecialCallEntryText('K1ABC', ''), 'stored without a note');
   CheckEquals('K1ABC club friend', SpecialCallEntryText('K1ABC', 'club friend'),
               'stored with a note');
end;

procedure TSpecialCallsTests.Test_EntryRejectsAreNamed;
var
   call, note: string;
begin
   BeginTest('Test_EntryRejectsAreNamed');
   CheckEquals(Ord(scpEmpty), Ord(SpecialCallEntryParse('   ', call, note)), 'blank');
   CheckEquals(Ord(scpNotACall), Ord(SpecialCallEntryParse('hello', call, note)),
               'a word that is no call');
   CheckEquals(Ord(scpNotACall), Ord(SpecialCallEntryParse('12345', call, note)),
               'digits');
   CheckEquals(Ord(scpNoteTooLong),
               Ord(SpecialCallEntryParse('K1ABC ' + StringOfChar('x', 41), call, note)),
               'a note over the limit');
   CheckEquals('', call, 'a refused entry hands back no call');
   CheckEquals(Ord(scpNone),
               Ord(SpecialCallEntryParse('K1ABC ' + StringOfChar('x', 40), call, note)),
               'a note at the limit is fine');
end;

procedure TSpecialCallsTests.Test_AddRemoveAndDuplicate;
var
   list: TSpecialCallList;
   call: string;
   problem: TSpecialCallProblem;
begin
   BeginTest('Test_AddRemoveAndDuplicate');
   list := TSpecialCallList.Create;
   try
      CheckTrue(list.Add('K1ABC a note', call, problem), 'first add');
      CheckEquals('K1ABC', call, 'the base call kept');
      CheckEquals('a note', list.NoteOf('K1ABC/P'), 'the note, by any form of the call');
      CheckFalse(list.Add('k1abc/m', call, problem), 'the same station again');
      CheckEquals(Ord(scpDuplicate), Ord(problem), 'named a duplicate');
      CheckEquals(1, list.Count, 'nothing doubled');
      CheckFalse(list.Remove('W9ZZZ'), 'removing what is not there');
      CheckTrue(list.Remove('K1ABC/P'), 'removing by another form');
      CheckEquals(0, list.Count, 'empty again');
      CheckFalse(list.Contains('K1ABC'), 'and no longer matches');
   finally
      list.Free;
   end;
end;

(* The editor's Add. Adding a call that sorts before another, and changing a
  note, must leave every other station as it was. *)
procedure TSpecialCallsTests.Test_PutChangesANoteAndNoOtherEntry;
var
   list: TSpecialCallList;
   lines: TStringList;
   call: string;
   problem: TSpecialCallProblem;
begin
   BeginTest('Test_PutChangesANoteAndNoOtherEntry');
   list := ListOf(['K1ABC friend', 'W3LPL']);
   lines := TStringList.Create;
   try
      CheckTrue(list.Put('K5ZZ', call, problem), 'a new call is taken');
      CheckTrue(list.Put('w3lpl multi', call, problem), 'a listed call takes a note');
      CheckEquals('W3LPL', call, 'the base call kept');
      list.SaveTo(lines);
      CheckEquals('K1ABC friend|K5ZZ|W3LPL multi',
                     StringReplace(Trim(string(lines.Text)), sLineBreak, '|', [rfReplaceAll]),
                     'three stations, each with its own note');

      CheckFalse(list.Put('HELLO', call, problem), 'not a call');
      CheckTrue(problem = scpNotACall, 'and the reason is given');
      CheckEquals(3, list.Count, 'a refusal changes nothing');

      CheckTrue(list.Put('W3LPL', call, problem), 'a note can be cleared');
      CheckEquals('', list.NoteOf('W3LPL'), 'cleared');
   finally
      lines.Free;
      list.Free;
   end;
end;

procedure TSpecialCallsTests.Test_LoadReplacesAndReportsRejects;
var
   list: TSpecialCallList;
   lines, rejected: TStringList;
   why: TList<TSpecialCallProblem>;
begin
   BeginTest('Test_LoadReplacesAndReportsRejects');
   list := ListOf(['W9OLD']);
   lines := TStringList.Create;
   rejected := TStringList.Create;
   why := TList<TSpecialCallProblem>.Create;
   try
      lines.Add('K1ABC friend');
      lines.Add('not a call');
      lines.Add('K1ABC again');
      lines.Add('N2XYZ');
      list.LoadFrom(lines, rejected, why);
      CheckEquals(2, list.Count, 'the two good, distinct entries');
      CheckFalse(list.Contains('W9OLD'), 'what was there before is replaced');
      CheckEquals(2, rejected.Count, 'two rejected lines');
      CheckEquals(2, why.Count, 'each with a reason');
      CheckEquals('not a call', rejected[0], 'the bad line, as typed');
      CheckEquals(Ord(scpNotACall), Ord(why[0]), 'named');
      CheckEquals(Ord(scpDuplicate), Ord(why[1]), 'a duplicate is named too');
   finally
      why.Free;
      rejected.Free;
      lines.Free;
      list.Free;
   end;
end;

procedure TSpecialCallsTests.Test_LoadingTwiceGivesNoDuplicates;
var
   list: TSpecialCallList;
   lines: TStringList;
begin
   BeginTest('Test_LoadingTwiceGivesNoDuplicates');
   list := TSpecialCallList.Create;
   lines := TStringList.Create;
   try
      lines.Add('K1ABC');
      lines.Add('N2XYZ');
      list.LoadFrom(lines, nil, nil);
      list.LoadFrom(lines, nil, nil);
      CheckEquals(2, list.Count, 'a second load replaces, it does not add');
   finally
      lines.Free;
      list.Free;
   end;
end;

procedure TSpecialCallsTests.Test_SaveIsSortedAndCanonical;
var
   list: TSpecialCallList;
   lines: TStringList;
begin
   BeginTest('Test_SaveIsSortedAndCanonical');
   list := ListOf(['n2xyz', 'k1abc/p  club friend']);
   lines := TStringList.Create;
   try
      list.SaveTo(lines);
      CheckEquals(2, lines.Count, 'two lines');
      CheckEquals('K1ABC club friend', lines[0], 'sorted, base call, note kept');
      CheckEquals('N2XYZ', lines[1], 'upper case');
   finally
      lines.Free;
      list.Free;
   end;
end;

procedure TSpecialCallsTests.Test_TheSettingsMemberRoundTripsAndOldFilesAreEmpty;
var
   a, b: TR4WSettings;
   obj: TJSONObject;
begin
   BeginTest('Test_TheSettingsMemberRoundTripsAndOldFilesAreEmpty');
   a := TR4WSettings.Create;
   b := TR4WSettings.Create;
   try
      CheckEquals(0, a.BandMap.SpecialCalls.Count, 'empty by default');
      CheckFalse(a.BandMap.SpecialCallBonusStations, 'the bonus option is off by default');
      CheckEquals('MAGENTA', a.BandMap.SpecialCallColor, 'the colour defaults to magenta');
      a.BandMap.SpecialCalls.Add('K1ABC club friend');
      a.BandMap.SpecialCalls.Add('N2XYZ');
      a.BandMap.SpecialCallBonusStations := True;
      obj := a.ToJSON;
      try
         CheckTrue(obj.FindPath('BandMap.SpecialCalls') is TJSONArray,
                   'the list is stored as a JSON array');
         b.FromJSON(obj);
      finally
         obj.Free;
      end;
      CheckEquals(2, b.BandMap.SpecialCalls.Count, 'both entries come back');
      CheckEquals('K1ABC club friend', b.BandMap.SpecialCalls[0], 'with the note');
      CheckTrue(b.BandMap.SpecialCallBonusStations, 'and the option');

      (* LOADING THE SAME FILE A SECOND TIME REPLACES THE LIST, it does not
        append to it (Settings is loaded again after a settings import). *)
      obj := a.ToJSON;
      try
         b.FromJSON(obj);
      finally
         obj.Free;
      end;
      CheckEquals(2, b.BandMap.SpecialCalls.Count,
                  'a second load of the same file gives no duplicates');

      (* An older file has none of the three members. *)
      obj := TJSONObject(TJSONObject.ParseJSONValue('{"BandMap":{"ItemWidth":140}}'));
      try
         b.FromJSON(obj);
      finally
         obj.Free;
      end;
      CheckEquals(2, b.BandMap.SpecialCalls.Count,
                  'a file without the member leaves the list alone');
      (* ...and a fresh object loading it is empty. *)
      a.Free;
      a := TR4WSettings.Create;
      obj := TJSONObject(TJSONObject.ParseJSONValue('{"BandMap":{"ItemWidth":140}}'));
      try
         a.FromJSON(obj);
      finally
         obj.Free;
      end;
      CheckEquals(0, a.BandMap.SpecialCalls.Count, 'an old file gives an empty list');
   finally
      b.Free;
      a.Free;
   end;
end;

procedure TSpecialCallsTests.Test_ColourRoleDefaultAndBadToken;
begin
   BeginTest('Test_ColourRoleDefaultAndBadToken');
   CheckTrue(BAND_MAP_ROLE_DEFAULTS[bmcSpecialCall] = trMagenta, 'the default role colour');
   CheckTrue(BandMapRoleColorOf(bmcSpecialCall, 'RED') = trRed, 'a palette spelling');
   CheckTrue(BandMapRoleColorOf(bmcSpecialCall, 'not a colour') = trMagenta,
             'a bad token gives the default');
end;

procedure TSpecialCallsTests.Test_ReadableTextFollowsTheFill;
begin
   BeginTest('Test_ReadableTextFollowsTheFill');
   CheckTrue(FillWantsWhiteText($000000), 'white text on black');
   CheckFalse(FillWantsWhiteText($FFFFFF), 'black text on white');
   CheckFalse(FillWantsWhiteText($00FFFF), 'black text on yellow ($00BBGGRR)');
   CheckTrue(FillWantsWhiteText($800000), 'white text on dark blue');
   CheckTrue(FillWantsWhiteText($FF00FF), 'white text on magenta, the default');
   CheckFalse(FillWantsWhiteText($C0C0C0), 'black text on silver');
end;

procedure TSpecialCallsTests.Test_TheStarHasTenPointsAboutItsCentre;
var
   pts: TStarPoints;
   i: integer;
begin
   BeginTest('Test_TheStarHasTenPointsAboutItsCentre');
   pts := StarPoints(100, 50, 10);
   CheckEquals(100, pts[0].X, 'the first point is straight up');
   CheckEquals(40, pts[0].Y, 'at the outer radius');
   for i := 0 to 9 do
      begin
      CheckTrue((Abs(pts[i].X - 100) <= 10) and (Abs(pts[i].Y - 50) <= 10),
                'every point is within the radius');
      end;
   CheckTrue(Abs(pts[1].Y - 50) < Abs(pts[0].Y - 50),
             'the inner points are nearer the centre');
end;

procedure TSpecialCallsTests.Test_CallSpanInLiveAndShDxLines;
var
   start, len: integer;
   line: string;
begin
   BeginTest('Test_CallSpanInLiveAndShDxLines');
   line := 'DX de K1SPOT:    14025.0  K1ABC/P      CQ test                        1234Z';
   CheckTrue(SpotLineCallSpan(line, start, len), 'a live line');
   CheckEquals('K1ABC/P', Copy(line, start, len), 'the spotted call');

   line := 'DX de K1SPOT-#:  14025.0  VE3/K1ABC    599 TU                         1234Z';
   CheckTrue(SpotLineCallSpan(line, start, len), 'a long spotter');
   CheckEquals('VE3/K1ABC', Copy(line, start, len), 'the spotted call again');

   line := '  14025.0  K1ABC       19-Dec-2026 1234Z  comment               <K1SPOT>';
   CheckTrue(SpotLineCallSpan(line, start, len), 'an SH/DX line');
   CheckEquals('K1ABC', Copy(line, start, len), 'the call after the frequency');

   CheckFalse(SpotLineCallSpan('Welcome to the cluster', start, len), 'a banner');
   CheckFalse(SpotLineCallSpan('', start, len), 'an empty line');
   CheckFalse(SpotLineCallSpan('14025.0', start, len), 'a frequency and nothing after');
end;

procedure TSpecialCallsTests.Test_SpecialAndDupeAndMultStayIndependent;
var
   spot: TSpotRecord;
   list: TSpecialCallList;
begin
   (* "Special" is decided from the call alone and never written on the spot:
     the dupe and multiplier flags are untouched by it, and the record it is
     asked of is unchanged. *)
   BeginTest('Test_SpecialAndDupeAndMultStayIndependent');
   list := ListOf(['K1ABC']);
   try
      spot := Default(TSpotRecord);
      spot.FCall := 'K1ABC';
      spot.FDupe := True;
      spot.FMult := True;
      CheckTrue(list.Contains(string(spot.FCall)), 'a dupe can be special');
      CheckTrue(spot.FDupe, 'the dupe flag is still set');
      CheckTrue(spot.FMult, 'the multiplier flag is still set');
      CheckFalse(spot.FWorkedMult, 'and nothing else was touched');
   finally
      list.Free;
   end;
end;

function FindContestOfClass(aClass: TClass): TContestBase;
var
   all: TContestIdentityList;
   k: integer;
begin
   Result := nil;
   all := ContestsToWalk;
   for k := Low(all) to High(all) do
      begin
      if all[k].ClassType = aClass then
         begin
         Result := all[k];
         Exit;
         end;
      end;
end;

function Contact(const aCall: string; aBand: BandType; aMode: ModeType): ContestExchange;
begin
   Result := Default(ContestExchange);
   Result.Callsign := CallString(aCall);
   Result.Band := aBand;
   Result.Mode := aMode;
end;

procedure TSpecialCallsTests.Test_BonusScopes;
var
   missouri, columbia, arkansas, wisconsin: TContestBase;
   view: TLoggedQSOList;
begin
   (* NOT COVERED: the Salmon Run's W7DX (once per mode). Its CreditsBonusMode
     reads the SESSION's category mode (Station.MyCategoryMode), which a pure
     test cannot state; it goes through the same routine as these four. *)
   BeginTest('Test_BonusScopes');
   missouri := FindContestOfClass(TContestMissouriQP);
   columbia := FindContestOfClass(TContestBritishColumbiaQP);
   arkansas := FindContestOfClass(TContestArkansasQP);
   wisconsin := FindContestOfClass(TContestWisconsinQP);
   CheckTrue(missouri <> nil, 'Missouri is registered');
   CheckTrue(columbia <> nil, 'British Columbia is registered');
   CheckTrue(arkansas <> nil, 'Arkansas is registered');
   CheckTrue(wisconsin <> nil, 'Wisconsin is registered');
   view := TLoggedQSOList.Create;
   try
      (* bsOnce -- Missouri's W0MA: gives until it is worked, on any band. *)
      CheckTrue(missouri.BonusStationStillGives(view, 'W0MA', Band20, CW),
                'an unworked once-only station gives');
      CheckFalse(missouri.BonusStationStillGives(view, 'W0MA/P', Band20, CW),
                 'the contest''s own rule is an exact call (BonusCallMatches),'
                 + ' so a /P form is not its bonus station');
      CheckFalse(missouri.BonusStationStillGives(view, 'K1ABC', Band20, CW),
                 'a station that is no bonus station never does');
      view.Add(Contact('W0MA', Band40, Phone));
      CheckFalse(missouri.BonusStationStillGives(view, 'W0MA', Band20, CW),
                 'once worked, a once-only station has no more to give');

      (* bsOncePerBandAndMode -- British Columbia's VA7ODX. *)
      view.Clear;
      CheckTrue(columbia.BonusStationStillGives(view, 'VA7ODX', Band20, CW),
                'unworked gives');
      view.Add(Contact('VA7ODX', Band20, CW));
      CheckFalse(columbia.BonusStationStillGives(view, 'VA7ODX', Band20, CW),
                 'worked on that band and mode: nothing more there');
      CheckTrue(columbia.BonusStationStillGives(view, 'VA7ODX', Band40, CW),
                'another band still gives');
      CheckTrue(columbia.BonusStationStillGives(view, 'VA7ODX', Band20, Phone),
                'another mode still gives');

      (* bsPerQSO -- Arkansas's WR5P: every contact pays, so it always gives. *)
      view.Clear;
      CheckTrue(arkansas.BonusStationStillGives(view, 'WR5P', Band20, CW),
                'unworked gives');
      view.Add(Contact('WR5P', Band20, CW));
      CheckTrue(arkansas.BonusStationStillGives(view, 'WR5P', Band20, CW),
                'a per-contact bonus gives again on the same band and mode');

      (* bsOncePerBandAndMode with a band limit -- Wisconsin's W9FK pays only
        below 50 MHz, so a 6 m contact would add nothing. *)
      view.Clear;
      CheckTrue(wisconsin.BonusStationStillGives(view, 'W9FK', Band20, CW),
                'an HF band gives');
      CheckFalse(wisconsin.BonusStationStillGives(view, 'W9FK', Band6, CW),
                 'a band the bonus does not credit does not');
   finally
      view.Free;
   end;
end;

procedure TSpecialCallsTests.Test_SpecialStatusFollowsTheSettings;
var
   savedList: string;
   savedBonus: boolean;
   spot: TSpotRecord;
begin
   (* SpotIsSpecial, through the real settings object (restored after). *)
   BeginTest('Test_SpecialStatusFollowsTheSettings');
   savedList := Settings.BandMap.SpecialCalls.Text;
   savedBonus := Settings.BandMap.SpecialCallBonusStations;
   try
      Settings.BandMap.SpecialCalls.Text := 'K1ABC club friend' + LineEnding;
      Settings.BandMap.SpecialCallBonusStations := False;
      spot := Default(TSpotRecord);
      spot.FCall := 'K1ABC/P';
      spot.FBand := Band20;
      spot.FMode := CW;
      CheckTrue(SpotIsSpecial(spot), 'a listed call, by any form');
      spot.FDupe := True;
      spot.FMult := True;
      CheckTrue(SpotIsSpecial(spot), 'a dupe or a multiplier is still special');
      spot.FCall := 'CQ/ 14025';
      CheckFalse(SpotIsSpecial(spot), 'a CQ marker is never special');
      spot.FCall := 'W0MA';
      CheckFalse(SpotIsSpecial(spot),
                 'a bonus station is not special while the option is off');
      Settings.BandMap.SpecialCalls.Text := '';
      spot.FCall := 'K1ABC';
      CheckFalse(SpotIsSpecial(spot), 'an emptied list marks nothing');
   finally
      Settings.BandMap.SpecialCalls.Text := savedList;
      Settings.BandMap.SpecialCallBonusStations := savedBonus;
   end;
end;

procedure TSpecialCallsTests.RunAllTests;
begin
   Test_MatchesOnTheBaseCall;
   Test_ACallThatMerelyContainsAnEntryDoesNotMatch;
   Test_CaseAndBlanksAreFolded;
   Test_TheEqualLengthPrefixTieIsAKnownLimit;
   Test_EntryParseTakesANote;
   Test_EntryRejectsAreNamed;
   Test_AddRemoveAndDuplicate;
   Test_PutChangesANoteAndNoOtherEntry;
   Test_LoadReplacesAndReportsRejects;
   Test_LoadingTwiceGivesNoDuplicates;
   Test_SaveIsSortedAndCanonical;
   Test_TheSettingsMemberRoundTripsAndOldFilesAreEmpty;
   Test_ColourRoleDefaultAndBadToken;
   Test_ReadableTextFollowsTheFill;
   Test_TheStarHasTenPointsAboutItsCentre;
   Test_CallSpanInLiveAndShDxLines;
   Test_SpecialAndDupeAndMultStayIndependent;
   Test_BonusScopes;
   Test_SpecialStatusFollowsTheSettings;
end;

end.
