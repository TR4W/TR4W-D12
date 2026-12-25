unit uTestStartupArgs;

(* THE COMMAND LINE'S RULES (uStartupArgs).  What is pinned is what hung a
  script overnight on 2026-11-26: a switch the shell rewrote, a headless job
  left off the headless list, and a switch that moves the positions the jobs are
  read from.  That a dialog really ends an --unattended run needs a running
  program: tr4w/test/Test-Unattended.ps1. *)

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TStartupArgsTests = class(TTestCase)
   protected
      procedure TestTheLineThatWaitedAllNight;
      procedure TestEveryHeadlessJobIsAJob;
      procedure TestAJobAtTheWrongPositionIsNotOne;
      procedure TestUnattendedMovesNoPosition;
      procedure TestSettingsAndLanguageMoveNoPosition;
      procedure TestImportLogIsHeadless;
      procedure TestImportFile;
      procedure TestAnOrdinaryStartIsNeither;
      procedure TestAFullPathIsAContestFile;
      procedure TestWrlApiSwitch;
      procedure TestWinKeyerTestPortSwitch;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   uStartupArgs;

procedure TStartupArgsTests.TestTheLineThatWaitedAllNight;
begin
   BeginTest('TestTheLineThatWaitedAllNight');
   CheckTrue(ArgumentsRequestUnattended(
                ['C:/Program Files/Git/IMPORTLOG', 'a.trw', 'a.db',
                 '--unattended']),
             '--unattended still arrives beside a rewritten switch');
   CheckFalse(ArgumentsNameAHeadlessJob(
                 ['C:/Program Files/Git/IMPORTLOG', 'a.trw', 'a.db',
                  '--unattended']),
              'the rewritten switch is no job, so the run is refused');
end;

procedure TStartupArgsTests.TestEveryHeadlessJobIsAJob;
begin
   BeginTest('TestEveryHeadlessJobIsAJob');
   CheckTrue(ArgumentsNameAHeadlessJob(['/IMPORTLOG', 'a.trw']), '/IMPORTLOG');
   CheckTrue(ArgumentsNameAHeadlessJob(['/MATRIXLIST', 'out']), '/MATRIXLIST');
   CheckTrue(ArgumentsNameAHeadlessJob(['/NEWCONTESTPROMPTS', 'out']),
             '/NEWCONTESTPROMPTS');
   CheckTrue(ArgumentsNameAHeadlessJob(['/FIELDCHECK']), '/FIELDCHECK');
   CheckTrue(ArgumentsNameAHeadlessJob(['a.db', '/EXPORT']), '/EXPORT');
   CheckTrue(ArgumentsNameAHeadlessJob(['a.db', '/RESCORE']), '/RESCORE');
   CheckTrue(ArgumentsNameAHeadlessJob(['a.db', '/MATRIX', 'o', 'id']),
             '/MATRIX');
   CheckTrue(ArgumentsNameAHeadlessJob(['a.db', '/ENTERQSO', 'W1AW', '599 CT']),
             '/ENTERQSO');
   CheckTrue(ArgumentsHaveHeadlessSwitch(['a.db', '/ENTERQSO', 'W1AW', '5']),
             '/ENTERQSO runs with no operator');
   CheckTrue(ArgumentsNameAHeadlessJob(['a.cfg', '/IMPORT', 'a.adi']),
             '/IMPORT');
   CheckTrue(ArgumentsNameAHeadlessJob(['a.db', '/export']), 'any case');
end;

procedure TStartupArgsTests.TestAJobAtTheWrongPositionIsNotOne;
begin
   BeginTest('TestAJobAtTheWrongPositionIsNotOne');
   CheckFalse(ArgumentsNameAHeadlessJob(['/EXPORT']),
              '/EXPORT with no contest is not read as the job');
   CheckFalse(ArgumentsNameAHeadlessJob(['a.db', '/IMPORTLOG']),
              '/IMPORTLOG is read first only');
   CheckFalse(ArgumentsNameAHeadlessJob(['a.cfg', '/IMPORT']),
              '/IMPORT names no file');
end;

procedure TStartupArgsTests.TestUnattendedMovesNoPosition;
begin
   BeginTest('TestUnattendedMovesNoPosition');
   CheckEquals('/IMPORTLOG',
               PositionalArgumentOf(['--unattended', '/IMPORTLOG', 'a.trw'], 1),
               'written first');
   CheckEquals('',
               PositionalArgumentOf(['/IMPORTLOG', 'a.trw', '--unattended'], 3),
               'written last, it is not taken for the target database');
   CheckEquals('/EXPORT',
               PositionalArgumentOf(['a.db', '--unattended', '/EXPORT'], 2),
               'written between the contest and the job');
end;

procedure TStartupArgsTests.TestSettingsAndLanguageMoveNoPosition;
begin
   BeginTest('TestSettingsAndLanguageMoveNoPosition');
   CheckEquals('/EXPORT',
               PositionalArgumentOf(['--settings', 'x.json', 'a.db', '/EXPORT'],
                                    2),
               '--settings takes its value with it');
   CheckEquals('/EXPORT',
               PositionalArgumentOf(['--lang=es', 'a.db', '-l', 'de',
                                     '/EXPORT'], 2),
               'both language spellings');
   CheckEquals('id',
               PositionalArgumentOf(['a.db', '/MATRIX', 'o', 'id',
                                     '--settings', 'x.json'], 4),
               'the matrix line as the script writes it');
end;

procedure TStartupArgsTests.TestImportLogIsHeadless;
begin
   BeginTest('TestImportLogIsHeadless');
   CheckTrue(ArgumentsHaveHeadlessSwitch(['/IMPORTLOG', 'a.trw']),
             'so a second instance exits instead of showing a warning');
end;

procedure TStartupArgsTests.TestImportFile;
begin
   BeginTest('TestImportFile');
   CheckEquals('a.adi', ImportFileOf(['a.cfg', '/IMPORT', 'a.adi']), 'plain');
   CheckEquals('a.adi',
               ImportFileOf(['a.cfg', '/IMPORT', '--unattended', 'a.adi']),
               '--unattended is not taken for the file');
   CheckEquals('', ImportFileOf(['a.db', '/EXPORT']), 'no import asked');
end;

procedure TStartupArgsTests.TestAnOrdinaryStartIsNeither;
begin
   BeginTest('TestAnOrdinaryStartIsNeither');
   CheckFalse(ArgumentsHaveHeadlessSwitch(['a.db', '--lang', 'es']), 'headless');
   CheckFalse(ArgumentsRequestUnattended(['a.db']), 'unattended');
   CheckFalse(ArgumentsNameAHeadlessJob(['a.db']), 'job');
end;

procedure TStartupArgsTests.TestAFullPathIsAContestFile;
begin
   BeginTest('TestAFullPathIsAContestFile');
   CheckEquals('/home/op/tr4w/cqww.db',
               ContestFileArgumentOf(['/home/op/tr4w/cqww.db']), 'Linux path');
   CheckEquals('/Users/op/tr4w/field day.db',
               ContestFileArgumentOf(['--settings', '/tmp/s.json',
                                      '/Users/op/tr4w/field day.db']),
               'after --settings and its value');
   CheckEquals('/wktest.db', ContestFileArgumentOf(['/wktest.db']),
               'a file at the root');
   CheckEquals('C:\L\a.db', ContestFileArgumentOf(['C:\L\a.db', '/EXPORT']),
               'Windows path');
   CheckEquals('', ContestFileArgumentOf(['/EXPORT', '--lang', 'es']),
               'switches only');
   CheckTrue(IsSwitchArgument('/EXPORT'), '/EXPORT');
   CheckTrue(IsSwitchArgument('/?'), '/?');
   CheckTrue(IsSwitchArgument('--wait-for-instance=12'), 'two dashes');
end;

procedure TStartupArgsTests.TestWrlApiSwitch;
var
   value: string;
begin
   BeginTest('TestWrlApiSwitch');
   CheckTrue(WrlApiOverrideOf(['a.db', '--wrl-api', 'http://localhost:8080/v1'], value),
             'separate value');
   CheckEquals('http://localhost:8080/v1', value, 'separate value text');
   CheckTrue(WrlApiOverrideOf(['--WRL-API=http://localhost:8080'], value),
             'joined, any case');
   CheckEquals('http://localhost:8080', value, 'joined value text');
   CheckTrue(WrlApiOverrideOf(['--wrl-api'], value), 'no value is still given');
   CheckEquals('', value, 'no value is empty');
   CheckFalse(WrlApiOverrideOf(['a.db', '--lang', 'es'], value), 'absent');
   CheckEquals('', value, 'absent value is empty');
   CheckEquals('/EXPORT',
               PositionalArgumentOf(['--wrl-api', 'http://x', 'a.db', '/EXPORT'], 2),
               'the value is not taken for a contest file');
   CheckEquals('/EXPORT',
               PositionalArgumentOf(['a.db', '--wrl-api=http://x', '/EXPORT'], 2),
               'the joined spelling moves no position');
   CheckEquals('a.db',
               ContestFileArgumentOf(['--wrl-api', 'http://x', 'a.db']),
               'the contest file after the override');
end;

procedure TStartupArgsTests.TestWinKeyerTestPortSwitch;
var
   value: string;
begin
   BeginTest('TestWinKeyerTestPortSwitch');
   CheckTrue(WinKeyerTestPortOf(['a.db', '--winkeyer-test-port', '8088'], value), 'separate value');
   CheckEquals('8088', value, 'separate value text');
   CheckTrue(WinKeyerTestPortOf(['--winkeyer-test-port=8089'], value), 'joined');
   CheckEquals('8089', value, 'joined value text');
   CheckTrue(WinKeyerTestPortOf(['--winkeyer-test-port'], value), 'no value is still given');
   CheckEquals('', value, 'no value is empty');
   CheckFalse(WinKeyerTestPortOf(['a.db', '--wrl-api', 'http://x'], value), 'absent');
   CheckEquals('/EXPORT',
               PositionalArgumentOf(['--winkeyer-test-port', '8088', 'a.db', '/EXPORT'], 2),
               'the number is not taken for a contest file');
   CheckEquals('/EXPORT',
               PositionalArgumentOf(['a.db', '--winkeyer-test-port=8088', '/EXPORT'], 2),
               'the joined spelling moves no position');
end;

procedure TStartupArgsTests.RunAllTests;
begin
   TestWrlApiSwitch;
   TestWinKeyerTestPortSwitch;
   TestTheLineThatWaitedAllNight;
   TestEveryHeadlessJobIsAJob;
   TestAJobAtTheWrongPositionIsNotOne;
   TestUnattendedMovesNoPosition;
   TestSettingsAndLanguageMoveNoPosition;
   TestImportLogIsHeadless;
   TestImportFile;
   TestAnOrdinaryStartIsNeither;
   TestAFullPathIsAContestFile;
end;

end.
