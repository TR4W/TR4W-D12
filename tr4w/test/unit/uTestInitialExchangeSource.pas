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

(* INITIAL EXCHANGE SOURCE -- issue 391.

  The per-contest setting that overrides the contest's choice of initial
  exchange lookup. What is pinned:

    * every D7 spelling names its kind, and CONTEST DEFAULT, a blank or an
      unknown value keeps the contest's -- so CUSTOM is reachable;
    * THE DEFAULT CHANGES NOTHING, for every registered contest at four
      stations, through the routine FCONTEST itself calls; and every override
      value moves the session to its kind and back again;
    * an override beats what DescribeSession stated (JIDX at a JA station);
    * the retired INITIAL EXCHANGE stays accepted and ignored, as a command
      and as a stored row;
    * the stored value round-trips through the contest database, applied
      after the contest's set-up as the open's replay does;
    * NONE does not stop the contest's fill from the call (NY4I, 2026-12-02).

  Every test restores the setting, its stated flag, the contest's choice and
  the session kind it found. *)
unit uTestInitialExchangeSource;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TInitialExchangeSourceTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_EverySpellingNamesItsKind;
      procedure Test_TheSettingDefaultsToTheContest;
      procedure Test_TheDefaultKeepsEveryContestsKind;
      procedure Test_AnOverrideBeatsWhatTheContestStated;
      procedure Test_TheRetiredNameStaysIgnored;
      procedure Test_TheStoredValueRoundTripsThroughTheContestLog;
      procedure Test_NoneLeavesTheFillFromTheCall;
   end;

implementation

uses
   SysUtils,
   TypInfo,
   VC,
   utils_text,           (* CharBufferText / SetCharBuffer *)
   uContestBase,
   uContestRegistry,
   uContestSession,
   uInitialExchangeSource,
   uSettingsModel,
   uSettingsEffects,     (* InstallTokenEffects -- the setting's effect, as at startup *)
   uCFG,                 (* CheckCommand, CommandIsRetired, ClearContestCFGCommands *)
   uCTYDAT,
   uCallsigns,           (* CallsignsList -- no remembered exchange for the probe call *)
   PostUnit,             (* Contest *)
   LogEdit,              (* InitialExchangeEntry *)
   FCONTEST,             (* WriteContestInitialExchange, ApplyInitialExchangeSource *)
   uLogStore,
   uTestLatestContest,   (* MakeTestContestLog / ScrubTestLog *)
   uTestSettingValueWidth, (* SeedRows / StoredRow *)
   uTestContestKindPin;  (* MatrixStation / SessionContestName *)

const
   SOURCE_COMMAND  = 'INITIAL EXCHANGE SOURCE';
   RETIRED_COMMAND = 'INITIAL EXCHANGE';

   (* D7's INITIAL EXCHANGE spellings, in InitialExchangeType's order
     (C:\TR4W LOGWIND.PAS InitialExchangeTypeStringArray), copied here as the
     independent half of the check. *)
   D7_SPELLINGS: array[InitialExchangeType] of string =
      (
      'NONE', 'NAME', 'NAME QTH', 'CHECK SECTION', 'SECTION', 'QTH',
      'FOC NUMBER', 'GRID', 'ZONE', 'USER 1', 'USER 2', 'USER 3', 'USER 4',
      'USER 5', 'CUSTOM'
      );

type
   (* What every test changes, so it can be put back. *)
   TSourceState = record
      Source: string;
      Stated: boolean;
      Chosen: InitialExchangeType;
      InForce: InitialExchangeType;
   end;

function SaveState: TSourceState;
begin
   Result.Source  := Settings.Contest.InitialExchangeSource;
   Result.Stated  := Settings.CommandIsStated(SOURCE_COMMAND);
   Result.Chosen  := ContestChosenInitialExchange;
   Result.InForce := ContestSession.InitialExchange;
end;

procedure RestoreState(const aState: TSourceState);
begin
   Settings.Contest.InitialExchangeSource := aState.Source;
   Settings.SetCommandStated(SOURCE_COMMAND, aState.Stated);
   WriteContestInitialExchange(aState.Chosen);
   (* The session kind exactly as found -- a test's own writer (see the
     uContestSession header). *)
   ContestSession.WriteInitialExchange(aState.InForce);
end;

function KindName(aKind: InitialExchangeType): string;
begin
   Result := string(GetEnumName(TypeInfo(InitialExchangeType), Ord(aKind)));
end;

(* What FCONTEST resolves for aContest at aStation before any override: the
  class's trait, then what DescribeSession stated over it -- the order
  ApplyContestTraits and ApplySessionDefaults write it. *)
function ContestKind(aContest: TContestBase;
                     const aStation: TStationContext): InitialExchangeType;
var
   stated: TSessionDefaults;
begin
   Result := aContest.InitialExchangeKind;
   stated := TSessionDefaults.Create;
   try
      aContest.DescribeSession(aStation, stated);
      if stated.IsStated(svInitialExchange) then
         begin
         Result := stated.InitialExchange;
         end;
   finally
      stated.Free;
      end;
end;

procedure TInitialExchangeSourceTests.RunAllTests;
begin
   Test_EverySpellingNamesItsKind;
   Test_TheSettingDefaultsToTheContest;
   Test_TheDefaultKeepsEveryContestsKind;
   Test_AnOverrideBeatsWhatTheContestStated;
   Test_TheRetiredNameStaysIgnored;
   Test_TheStoredValueRoundTripsThroughTheContestLog;
   Test_NoneLeavesTheFillFromTheCall;
end;

(* THE VOCABULARY AND THE MAPPING. A member added to InitialExchangeType
  fails to compile the table; this walks the enum so it also fails here. *)
procedure TInitialExchangeSourceTests.Test_EverySpellingNamesItsKind;
var
   kind: InitialExchangeType;
   contestKind: InitialExchangeType;
   i: integer;
   j: integer;
   registered: TArray<string>;
begin
   BeginTest('Test_EverySpellingNamesItsKind');
   CheckEquals(Ord(High(InitialExchangeType)) + 2, Length(InitialExchangeSourceSA),
               'one spelling per kind, plus CONTEST DEFAULT');
   CheckEquals(INITIAL_EXCHANGE_SOURCE_CONTEST_DEFAULT, InitialExchangeSourceSA[0],
               'CONTEST DEFAULT is the first value');

   for kind := Low(InitialExchangeType) to High(InitialExchangeType) do
      begin
      CheckEquals(D7_SPELLINGS[kind], InitialExchangeSourceSpelling(kind),
                  KindName(kind) + ' is spelled as D7 spelled it');
      for contestKind := Low(InitialExchangeType) to High(InitialExchangeType) do
         begin
         CheckEquals(KindName(kind),
                     KindName(ResolveInitialExchangeKind(contestKind, D7_SPELLINGS[kind])),
                     D7_SPELLINGS[kind] + ' over ' + KindName(contestKind));
         end;
      (* Trimmed and case-blind, as the vocabulary check is. *)
      CheckEquals(KindName(kind),
                  KindName(ResolveInitialExchangeKind(ZoneInitialExchange,
                                                      '  ' + LowerCase(D7_SPELLINGS[kind]) + ' ')),
                  D7_SPELLINGS[kind] + ', lower case with blanks');
      end;

   for contestKind := Low(InitialExchangeType) to High(InitialExchangeType) do
      begin
      CheckEquals(KindName(contestKind),
                  KindName(ResolveInitialExchangeKind(contestKind, 'CONTEST DEFAULT')),
                  'CONTEST DEFAULT keeps ' + KindName(contestKind));
      CheckEquals(KindName(contestKind),
                  KindName(ResolveInitialExchangeKind(contestKind, '')),
                  'a blank keeps ' + KindName(contestKind));
      CheckEquals(KindName(contestKind),
                  KindName(ResolveInitialExchangeKind(contestKind, 'NOT A SOURCE')),
                  'an unknown value keeps ' + KindName(contestKind));
      end;

   (* CUSTOM IS REACHABLE: no contest chooses it, so the override is the only
     way LOGEDIT's CustomInitialExchange arm and CUSTOM INITIAL EXCHANGE
     STRING are read. *)
   CheckEquals(KindName(CustomInitialExchange),
               KindName(ResolveInitialExchangeKind(NoInitialExchange, 'CUSTOM')),
               'CUSTOM selects the custom string');

   (* No spelling twice, so every kind can be chosen by name. *)
   for i := Low(InitialExchangeSourceSA) to High(InitialExchangeSourceSA) do
      begin
      for j := i + 1 to High(InitialExchangeSourceSA) do
         begin
         CheckFalse(UnicodeSameText(InitialExchangeSourceSA[i], InitialExchangeSourceSA[j]),
                    InitialExchangeSourceSA[i] + ' is spelled once');
         end;
      end;

   (* THE SETTING OFFERS EXACTLY THIS TABLE -- Preferences' drop-down and the
     refusal of anything else. *)
   registered := Settings.AllowedValuesForCommand(SOURCE_COMMAND);
   CheckEquals(Length(InitialExchangeSourceSA), Length(registered),
               'the registered vocabulary is the table');
   for i := 0 to High(registered) do
      begin
      CheckEquals(InitialExchangeSourceSA[i], registered[i], 'vocabulary entry ' + IntToStr(i));
      end;
end;

procedure TInitialExchangeSourceTests.Test_TheSettingDefaultsToTheContest;
var
   fresh: TContestSettings;
begin
   BeginTest('Test_TheSettingDefaultsToTheContest');
   fresh := TContestSettings.Create;
   try
      CheckEquals(INITIAL_EXCHANGE_SOURCE_CONTEST_DEFAULT, fresh.InitialExchangeSource,
                  'a fresh contest starts from CONTEST DEFAULT');
   finally
      fresh.Free;
      end;
   CheckTrue(Settings.OwnsCommand(SOURCE_COMMAND), 'INITIAL EXCHANGE SOURCE is a setting');
   CheckTrue(Settings.CommandIsContestScoped(SOURCE_COMMAND),
             'and the contest''s, so it is stored in the contest log, never tr4w.json');
end;

(* THE EXHAUSTIVE PIN: every registered contest, at a US, a VE, a DX and a JA
  station, through FCONTEST's own writer. With the default the session runs
  exactly the kind the contest chose; every override value moves it to that
  value's kind and leaves the contest's choice alone; CONTEST DEFAULT gives the
  contest's kind back. *)
procedure TInitialExchangeSourceTests.Test_TheDefaultKeepsEveryContestsKind;
var
   saved: TSourceState;
   handles: TContestHandleList;
   h: integer;
   s: integer;
   identity: TContestBase;
   station: TStationContext;
   chosen: InitialExchangeType;
   kind: InitialExchangeType;
   who: string;
   pairs: integer;
   overridden: integer;
begin
   BeginTest('Test_TheDefaultKeepsEveryContestsKind');
   saved := SaveState;
   pairs := 0;
   overridden := 0;
   try
      handles := KnownContests;
      CheckTrue(Length(handles) > 100, 'the walk sees the registered contests');
      for h := 0 to High(handles) do
         begin
         identity := ContestIdentity(handles[h]);
         for s := 0 to 3 do
            begin
            case s of
               0:
                  begin
                  station := MatrixStation('K0AAA', 'K', NorthAmerica, 'KS', 'KS', 'EM17',
                                           False, SessionContestName(handles[h], False));
                  end;
               1:
                  begin
                  station := MatrixStation('VE3AAA', 'VE', NorthAmerica, 'ON', 'ON', 'FN03',
                                           False, SessionContestName(handles[h], False));
                  end;
               2:
                  begin
                  station := MatrixStation('DL1AAA', 'DL', Europe, '', 'DX', 'JO62',
                                           False, SessionContestName(handles[h], False));
                  end;
               else
                  begin
                  station := MatrixStation('JA1AAA', 'JA', Asia, '', 'DX', 'PM95',
                                           False, SessionContestName(handles[h], False));
                  end;
               end;
            who := ContestId(handles[h]) + ' station ' + IntToStr(s);
            chosen := ContestKind(identity, station);

            Settings.Contest.InitialExchangeSource := INITIAL_EXCHANGE_SOURCE_CONTEST_DEFAULT;
            WriteContestInitialExchange(chosen);
            CheckEquals(KindName(chosen), KindName(ContestSession.InitialExchange),
                        who + ': the default runs the contest''s kind');
            Inc(pairs);

            for kind := Low(InitialExchangeType) to High(InitialExchangeType) do
               begin
               Settings.Contest.InitialExchangeSource := InitialExchangeSourceSpelling(kind);
               ApplyInitialExchangeSource;
               CheckEquals(KindName(kind), KindName(ContestSession.InitialExchange),
                           who + ': ' + InitialExchangeSourceSpelling(kind));
               CheckEquals(KindName(chosen), KindName(ContestChosenInitialExchange),
                           who + ': the override leaves the contest''s choice');
               Inc(overridden);
               end;

            Settings.Contest.InitialExchangeSource := INITIAL_EXCHANGE_SOURCE_CONTEST_DEFAULT;
            ApplyInitialExchangeSource;
            CheckEquals(KindName(chosen), KindName(ContestSession.InitialExchange),
                        who + ': CONTEST DEFAULT gives the contest''s kind back');
            end;
         end;
      CheckEquals(Length(handles) * 4, pairs, 'every contest at every station');
      CheckEquals(pairs * (Ord(High(InitialExchangeType)) + 1), overridden,
                  'every override value at each');
   finally
      RestoreState(saved);
      end;
end;

(* JIDX at a JA station runs ZoneInitialExchange over a NoInitialExchange
  trait (uTestContestSession). The override is applied over BOTH of
  FCONTEST's writes, so it still wins after the stated one. *)
procedure TInitialExchangeSourceTests.Test_AnOverrideBeatsWhatTheContestStated;
var
   saved: TSourceState;
   identity: TContestBase;
   ja: TStationContext;
   stated: InitialExchangeType;
begin
   BeginTest('Test_AnOverrideBeatsWhatTheContestStated');
   saved := SaveState;
   try
      identity := ContestIdentity(ContestHandleOf(JIDXCW));
      ja := MatrixStation('JA1AAA', 'JA', Asia, '', 'DX', 'PM95', False,
                          SessionContestName(ContestHandleOf(JIDXCW), False));
      stated := ContestKind(identity, ja);
      CheckEquals(KindName(ZoneInitialExchange), KindName(stated), 'JIDX, JA: the contest states ZONE');

      Settings.Contest.InitialExchangeSource := 'NAME';
      WriteContestInitialExchange(identity.InitialExchangeKind);
      CheckEquals(KindName(NameInitialExchange), KindName(ContestSession.InitialExchange),
                  'over the trait');
      WriteContestInitialExchange(stated);
      CheckEquals(KindName(NameInitialExchange), KindName(ContestSession.InitialExchange),
                  'and over what DescribeSession stated');
      CheckEquals(KindName(ZoneInitialExchange), KindName(ContestChosenInitialExchange),
                  'the contest''s choice is still ZONE');
   finally
      RestoreState(saved);
      end;
end;

(* THE OLD NAME IS NOT THE NEW SETTING. Older logs hold 'INITIAL EXCHANGE =
  NONE' placeholder rows; one must not turn a contest's lookup off. *)
procedure TInitialExchangeSourceTests.Test_TheRetiredNameStaysIgnored;
var
   saved: TSourceState;
begin
   BeginTest('Test_TheRetiredNameStaysIgnored');
   saved := SaveState;
   try
      CheckTrue(CommandIsRetired(RETIRED_COMMAND), 'INITIAL EXCHANGE is still retired');
      CheckFalse(CommandIsRetired(SOURCE_COMMAND), 'INITIAL EXCHANGE SOURCE is not');
      CheckFalse(Settings.OwnsCommand(RETIRED_COMMAND), 'and no setting answers to the old name');

      Settings.Contest.InitialExchangeSource := INITIAL_EXCHANGE_SOURCE_CONTEST_DEFAULT;
      Settings.SetCommandStated(SOURCE_COMMAND, False);
      WriteContestInitialExchange(ZoneInitialExchange);
      CheckTrue(CheckCommand(RETIRED_COMMAND, 'NONE'), 'the old line is accepted');
      CheckEquals(INITIAL_EXCHANGE_SOURCE_CONTEST_DEFAULT, Settings.Contest.InitialExchangeSource,
                  'and does not reach the new setting');
      CheckFalse(Settings.CommandIsStated(SOURCE_COMMAND), 'nor state it');
      CheckEquals(KindName(ZoneInitialExchange), KindName(ContestSession.InitialExchange),
                  'the contest''s lookup is still on');
   finally
      RestoreState(saved);
      end;
end;

(* THE TEST'S CONTEST SET-UP for the replay: the contest chooses ZONE, as CQ WW
  does, through FCONTEST's own writer. *)
function SetUpAZoneContest(const aContestId: ShortString): boolean;
begin
   WriteContestInitialExchange(ZoneInitialExchange);
   Result := True;
end;

(* STORED, REOPENED, CAPTURED. The open replays the log's rows AFTER the
  contest's set-up (uLogStore), so the effect -- installed as startup installs
  it -- must apply the override then. A stored retired row in the same log is
  set aside. *)
procedure TInitialExchangeSourceTests.Test_TheStoredValueRoundTripsThroughTheContestLog;
var
   saved: TSourceState;
   fn: string;
   savedLogName: string;
   savedSilent: boolean;
   savedOnChanged: TSettingChanged;
begin
   BeginTest('Test_TheStoredValueRoundTripsThroughTheContestLog');
   saved := SaveState;
   savedSilent := tSilentExport;
   savedLogName := CharBufferText(TR4W_LOG_FILENAME);
   savedOnChanged := Settings.OnChanged;
   fn := IncludeTrailingPathDelimiter(GetTempDir) + 'tr4w_iesource_' +
         IntToStr(GetProcessID) + '.db';
   ScrubTestLog(fn);
   try
      Settings.Contest.InitialExchangeSource := INITIAL_EXCHANGE_SOURCE_CONTEST_DEFAULT;
      Settings.SetCommandStated(SOURCE_COMMAND, False);
      WriteContestInitialExchange(ZoneInitialExchange);

      MakeTestContestLog(fn, ContestHandleOf(CQWWCW), '');
      SeedRows(fn, [SOURCE_COMMAND, 'NAME', RETIRED_COMMAND, 'NONE']);

      InstallTokenEffects;
      tSilentExport := True;
      LogStoreClose;
      SetCharBuffer(TR4W_LOG_FILENAME, ChangeFileExt(fn, '.trw'));
      tSilentExport := False;
      LogStoreApplyContestConfigWith(@SetUpAZoneContest);
      CheckTrue(LogStoreIsUsable, 'the store opened the log');

      CheckEquals('NAME', Settings.Contest.InitialExchangeSource, 'the stored value came back');
      CheckTrue(Settings.CommandIsStated(SOURCE_COMMAND), 'as the operator''s statement');
      CheckEquals(KindName(ZoneInitialExchange), KindName(ContestChosenInitialExchange),
                  'the contest still chose ZONE');
      CheckEquals(KindName(NameInitialExchange), KindName(ContestSession.InitialExchange),
                  'and the session runs NAME, though the row came after the set-up');

      LogStoreClose;
      CheckEquals('NAME', StoredRow(fn, SOURCE_COMMAND), 'the close captured it again');
   finally
      Settings.OnChanged := savedOnChanged;
      tSilentExport := True;
      LogStoreClose;
      SetCharBuffer(TR4W_LOG_FILENAME, savedLogName);
      tSilentExport := savedSilent;
      ClearContestCFGCommands;
      RestoreState(saved);
      ScrubTestLog(fn);
      end;
end;

(* NONE CHANGES THE LOOKUP, NOT THE PROGRAM (NY4I, 2026-12-02): a QSO party's
  DX prefix comes from the contest's InitialExchangeFromCall and still fills
  the window under NONE, through LOGEDIT.InitialExchangeEntry itself. *)
procedure TInitialExchangeSourceTests.Test_NoneLeavesTheFillFromTheCall;
const
   PROBE_CALL = 'DL7ZZX';
var
   saved: TSourceState;
   savedContest: TContestHandle;
   savedReverse: boolean;
   expected: string;
   vermont: TContestHandle;
begin
   BeginTest('Test_NoneLeavesTheFillFromTheCall');
   saved := SaveState;
   savedContest := Contest;
   savedReverse := Settings.InitialExchange.Reverse;
   try
      CheckTrue(ctyLoadInCountryFile(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' +
                                     PathDelim + 'target' + PathDelim + 'cty.dat',
                                     False, False, True),
                'cty.dat loads');
      Contest := ContestHandleOf(FLORIDAQSOPARTY);
      Settings.InitialExchange.Reverse := False;
      CheckEquals('', string(CallsignsList.GetIniitialExchange(PROBE_CALL)),
                  'no remembered exchange for the probe call');
      CheckTrue(ContestIdentity(Contest).InitialExchangeFromCall(PROBE_CALL,
                   ctyGetCountryID(PROBE_CALL), expected),
                'the Florida QSO Party offers a DX call''s prefix');
      CheckEquals('DL', expected, 'the prefix it offers');

      WriteContestInitialExchange(ContestIdentity(Contest).InitialExchangeKind);
      Settings.Contest.InitialExchangeSource := INITIAL_EXCHANGE_SOURCE_CONTEST_DEFAULT;
      ApplyInitialExchangeSource;
      CheckEquals(expected, Trim(InitialExchangeEntry(PROBE_CALL)),
                  'CONTEST DEFAULT: the prefix is filled in');

      Settings.Contest.InitialExchangeSource := 'NONE';
      ApplyInitialExchangeSource;
      CheckEquals(KindName(NoInitialExchange), KindName(ContestSession.InitialExchange),
                  'NONE is in force');
      CheckEquals(expected, Trim(InitialExchangeEntry(PROBE_CALL)),
                  'NONE: the prefix is still filled in');

      CheckTrue(FindContestById('VT-QSO-PARTY', vermont), 'the Vermont QSO Party');
      Contest := vermont;
      CheckFalse(ContestIdentity(Contest).ExchangeMayBePrefilledFromOutside,
                 'Vermont refuses outside sources');
      CheckEquals('DL', Trim(InitialExchangeEntry(PROBE_CALL)),
                  'Vermont: the prefix the call gives is no outside source');

      (* THE COUNTRY FILE'S ZONE, asked for by the setting. *)
      ContestSession.WriteInitialExchange(ZoneInitialExchange);
      Contest := ContestHandleOf(CQWWCW);
      CheckEquals('14', Trim(InitialExchangeEntry(PROBE_CALL)), 'CQ WW: the zone');
      Contest := ContestHandleOf(MAKROTHEN);
      CheckEquals('', Trim(InitialExchangeEntry(PROBE_CALL)), 'Makrothen: nothing');
   finally
      Settings.InitialExchange.Reverse := savedReverse;
      Contest := savedContest;
      RestoreState(saved);
      end;
end;

end.
