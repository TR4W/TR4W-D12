unit uTestDigitalMessages464;
{$I ..\..\src\tr4w.inc}

(* ENTER IN DIGITAL SENDS THE DIGITAL MESSAGES (issue 464, NY4I 2026-12-13).

  What these pin:
  - the one selection (uOtherMessages.OtherMessageToSend): CW and Phone/FM
    read exactly the setting they read before, Digital reads its own set, an
    empty Digital message means the CW one -- except the name-known variant,
    which then means "no variant";
  - the S&P call (DigitalSPCallMessage): the Digital F1 text when there is
    one, else the old hard-coded line, with DE only while DE ENABLE is on;
  - the text each RTTY contest states, rendered through the REAL expansion
    (LogSend.SendCrypticCWString into a capturing engine): upper case,
    literal spaces, a fresh line where the design says so, no end marker, no
    RST for NAQP and NA Sprint, the report once for WPX and the Roundup;
  - stating the Digital set never changes a CW setting.

  What no unit test reaches: the Enter keys themselves (MainUnit's
  ReturnInCQOpMode / ReturnInSAPOpMode) and fldigi's and MMTTY's treatment of
  a CR LF. Both are bench items (docs/BENCH_QUEUE.md). Every global a test
  touches is saved and restored in a finally. *)

interface

uses
   uTR4WTestFramework;

type
   TDigitalMessages464Tests = class(TTestCase)
   protected
      procedure Test_TheSelectionKeepsCWAndPhoneAsTheyWere;
      procedure Test_AnEmptyDigitalMessageMeansTheCWOneButNotNameKnown;
      procedure Test_TheDigitalSPCall;
      procedure Test_NAQPRendersNameAndPlaceAndNoReport;
      procedure Test_NASprintRendersSerialNamePlaceAndNoReport;
      procedure Test_WPXAndTheRoundupSendTheReportOnce;
      procedure Test_StatingTheDigitalSetLeavesTheCWMessagesAlone;
      procedure CheckDigitalShape(const aWhich: string);
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils,
   uDigitalEngine,
   uOtherMessages,
   LogCW,            (* GetCQMemoryString, GetEXMemoryString *)
   Tree,             (* F1..AltF12 *)
   LogWind,          (* ActiveMode *)
   LogSend,          (* SendCrypticCWString, SerialNumberText *)
   LogEdit,          (* NextSerialToSend *)
   FCONTEST,         (* ApplyContestDigitalMessages *)
   PostUnit,         (* Contest *)
   uContestRegistry,
   uSettingsModel,
   VC;

type
   (* Records what SendText is handed and how many times the message ended. *)
   TCaptureEngine = class(TDigitalEngine)
   public
      Sent: string;
      Ends: integer;
      procedure SendText(const aText: AnsiString); override;
      procedure EndMessage; override;
      procedure Abort; override;
      function IsBusy: boolean; override;
      function Name: string; override;
   end;

procedure TCaptureEngine.SendText(const aText: AnsiString);
begin
   Sent := Sent + string(aText);
end;

procedure TCaptureEngine.EndMessage;
begin
   Inc(Ends);
end;

procedure TCaptureEngine.Abort;
begin
end;

function TCaptureEngine.IsBusy: boolean;
begin
   Result := False;
end;

function TCaptureEngine.Name: string;
begin
   Result := 'capture464';
end;

(* One message through the real expansion; what the engine was handed. *)
function RenderDigital(aEngine: TCaptureEngine; const aText: string): string;
begin
   aEngine.Sent := '';
   SendCrypticCWString(ShortString(UTF8Encode(aText)));
   Result := aEngine.Sent;
end;

(* The whole Digital set of the contest, as text, to scan for what must be
   absent. *)
function DigitalSetText: string;
var
   k: AnsiChar;
begin
   Result := '';
   for k := F1 to AltF12 do
      begin
      Result := Result + string(GetCQMemoryString(Digital, k)) +
                string(GetEXMemoryString(Digital, k));
      end;
   Result := Result + Settings.Messages.CqExchangeDigital +
             Settings.Messages.SpExchangeDigital +
             Settings.Messages.RepeatSpExchangeDigital +
             Settings.Messages.QslDigital + Settings.Messages.QuickQslDigital +
             Settings.Messages.QsoBeforeDigital + Settings.Messages.CallOkNowDigital;
end;

procedure ClearDigitalSet;
begin
   Settings.Messages.CallOkNowDigital := '';
   Settings.Messages.CqExchangeDigital := '';
   Settings.Messages.CqExchangeDigitalNameKnown := '';
   Settings.Messages.QslDigital := '';
   Settings.Messages.QsoBeforeDigital := '';
   Settings.Messages.QuickQslDigital := '';
   Settings.Messages.RepeatSpExchangeDigital := '';
   Settings.Messages.SpExchangeDigital := '';
end;

procedure TDigitalMessages464Tests.Test_TheSelectionKeepsCWAndPhoneAsTheyWere;
var
   s: TR4WSettings;
   kind: TOtherMessageKind;
begin
   BeginTest('#464: CW and Phone read the setting they always read');
   s := TR4WSettings.Create;
   try
      s.Messages.QslCw := 'CW QSL';
      s.Messages.QslSsb := 'SSB.WAV';
      s.Messages.QslDigital := 'DIG QSL';
      s.Messages.SpExchangeCw := 'CW SP';
      s.Messages.SpExchangeSsb := 'SSB SP.WAV';
      s.Messages.SpExchangeDigital := 'DIG SP';
      s.Messages.QuickQslCw1 := 'CW QQ';
      s.Messages.QuickQslSsb := 'SSB QQ.WAV';
      s.Messages.CqExchangeCwNameKnown := 'CW NK';
      CheckEquals('CW QSL', OtherMessageEffective(s, omkQsl, CW), 'CW QSL');
      CheckEquals('SSB.WAV', OtherMessageEffective(s, omkQsl, Phone), 'Phone QSL');
      CheckEquals('DIG QSL', OtherMessageEffective(s, omkQsl, Digital), 'Digital QSL');
      CheckEquals('CW SP', OtherMessageEffective(s, omkSpExchange, CW), 'CW S&P');
      CheckEquals('SSB SP.WAV', OtherMessageEffective(s, omkSpExchange, Phone), 'Phone S&P');
      CheckEquals('DIG SP', OtherMessageEffective(s, omkSpExchange, Digital), 'Digital S&P');
      CheckEquals('CW QQ', OtherMessageEffective(s, omkQuickQsl, CW), 'CW quick QSL');
      CheckEquals('SSB QQ.WAV', OtherMessageEffective(s, omkQuickQsl, Phone), 'Phone quick QSL');
      CheckEquals('CW NK', OtherMessageEffective(s, omkCqExchangeNameKnown, CW), 'CW name known');
      (* Every kind's CW and Phone answer is the setting itself, and a
        stated Digital message never leaks into either. *)
      for kind := Low(TOtherMessageKind) to High(TOtherMessageKind) do
         begin
         CheckEquals(OtherMessageRaw(s, kind, CW), OtherMessageEffective(s, kind, CW),
                     'CW is raw for kind ' + IntToStr(Ord(kind)));
         CheckEquals(OtherMessageRaw(s, kind, Phone), OtherMessageEffective(s, kind, Phone),
                     'Phone is raw for kind ' + IntToStr(Ord(kind)));
         end;
   finally
      s.Free;
   end;
end;

procedure TDigitalMessages464Tests.Test_AnEmptyDigitalMessageMeansTheCWOneButNotNameKnown;
begin
   BeginTest('#464: empty Digital falls back to CW, name-known does not');
   Settings.Messages.QslCw := 'CW QSL';
   Settings.Messages.QslDigital := '';
   Settings.Messages.CqExchangeCwNameKnown := 'CW NAME KNOWN';
   Settings.Messages.CqExchangeDigitalNameKnown := '';
   try
      CheckEquals('CW QSL', OtherMessageToSend(omkQsl, Digital), 'empty Digital is CW');
      Settings.Messages.QslDigital := 'DIG QSL';
      CheckEquals('DIG QSL', OtherMessageToSend(omkQsl, Digital), 'a Digital message is sent');
      CheckEquals('CW QSL', OtherMessageToSend(omkQsl, CW), 'CW reads CW');
      CheckEquals('CW QSL', OtherMessageToSend(omkQsl, Phone), 'a CW arm in Phone reads CW (Phone has its own arm)');
      CheckEquals('CW QSL', OtherMessageToSend(omkQsl, FM), 'and FM');
      CheckEquals('', OtherMessageToSend(omkCqExchangeNameKnown, Digital),
                  'no name-known variant in Digital');
      CheckEquals('CW NAME KNOWN', OtherMessageToSend(omkCqExchangeNameKnown, CW), 'CW has one');
      CheckEquals('DIG QSL', OtherMessageRaw(Settings, omkQsl, Digital), 'the window lists what is stored');
      Settings.Messages.QslDigital := '';
      CheckEquals('', OtherMessageRaw(Settings, omkQsl, Digital), 'and an empty row shows empty');
   finally
      Settings.Messages.QslCw := '';
      Settings.Messages.QslDigital := '';
      Settings.Messages.CqExchangeCwNameKnown := '';
   end;
end;

procedure TDigitalMessages464Tests.Test_TheDigitalSPCall;
begin
   BeginTest('#464: the Digital S&P call');
   CheckEquals('TEXT ', DigitalSPCallMessage('TEXT ', True, 'K1ABC', 'NY4I'),
               'a Digital F1 text is the message');
   CheckEquals(#13#10 + 'K1ABC DE NY4I NY4I',
               DigitalSPCallMessage('', True, 'K1ABC', 'NY4I'), 'fallback, DE ENABLE on');
   CheckEquals(#13#10 + 'K1ABC NY4I NY4I',
               DigitalSPCallMessage('', False, 'K1ABC', 'NY4I'), 'fallback, DE ENABLE off');
end;

(* Common run: set the contest, apply its Digital set, hand back the engine
   installed. The caller frees nothing; Finish restores. *)
type
   TSetUp = record
      engine: TCaptureEngine;
      saved: TDigitalEngine;
      savedMode: ModeType;
      savedEnable: boolean;
      savedContest: TContestHandle;
      savedCall, savedName, savedState: string;
   end;

procedure BeginRTTY(var s: TSetUp; aContest: ContestType);
begin
   s.engine := TCaptureEngine.Create;
   s.saved := InstallDigitalEngine(s.engine);
   s.savedMode := ActiveMode;
   s.savedEnable := Settings.Contest.DigitalModeEnable;
   s.savedContest := Contest;
   s.savedCall := Settings.My.Call;
   s.savedName := Settings.My.Name;
   s.savedState := Settings.My.State;
   ActiveMode := Digital;
   Settings.Contest.DigitalModeEnable := True;
   Settings.My.Call := 'NY4I';
   Settings.My.Name := 'Tom';
   Settings.My.State := 'FL';
   Contest := ContestHandleOf(aContest);
   ClearDigitalSet;
   ClearMemoryRow(Digital);
   ApplyContestDigitalMessages;
end;

procedure FinishRTTY(var s: TSetUp);
begin
   Contest := s.savedContest;
   Settings.My.Call := s.savedCall;
   Settings.My.Name := s.savedName;
   Settings.My.State := s.savedState;
   Settings.Contest.DigitalModeEnable := s.savedEnable;
   ActiveMode := s.savedMode;
   ClearDigitalSet;
   ClearMemoryRow(Digital);
   InstallDigitalEngine(s.saved);
   s.engine.Free;
end;

(* The checks every RTTY contest shares. *)
procedure TDigitalMessages464Tests.CheckDigitalShape(const aWhich: string);
var
   all: string;
begin
   all := DigitalSetText;
   CheckTrue(Pos('^', all) = 0, aWhich + ': no ^');
   CheckTrue(Pos('>', all) = 0, aWhich + ': no >');
   CheckTrue(Pos('_', all) = 0, aWhich + ': no _');
   CheckTrue(Pos('<', all) = 0, aWhich + ': no <MACRO> tag');
   CheckTrue(Pos(' DE ', all) = 0, aWhich + ': no DE');
   CheckEquals(UpperCase(all), all, aWhich + ': upper case');
end;

procedure TDigitalMessages464Tests.Test_NAQPRendersNameAndPlaceAndNoReport;
var
   s: TSetUp;
   place: string;
begin
   BeginTest('#464: NAQP RTTY, rendered');
   BeginRTTY(s, NAQSORTTY);
   try
      CheckDigitalShape('NAQP');
      place := Trim(RenderDigital(s.engine, '&'));
      CheckEquals(' TOM ' + place + ' ',
                  RenderDigital(s.engine, Settings.Messages.CqExchangeDigital), 'run exchange');
      CheckEquals(#13#10 + 'NY4I TOM ' + place + ' ',
                  RenderDigital(s.engine, Settings.Messages.SpExchangeDigital), 'S&P exchange');
      CheckEquals(#13#10 + 'TOM TOM ' + place + ' ' + place + ' ',
                  RenderDigital(s.engine, Settings.Messages.RepeatSpExchangeDigital), 'repeat');
      CheckEquals(#13#10 + 'TU NY4I NAQP ',
                  RenderDigital(s.engine, Settings.Messages.QslDigital), 'confirmation');
      CheckEquals(#13#10 + 'CQ NAQP NY4I NY4I NAQP ',
                  RenderDigital(s.engine, string(GetCQMemoryString(Digital, F1))), 'CQ');
      CheckEquals(#13#10 + 'NY4I NY4I ',
                  RenderDigital(s.engine, string(GetEXMemoryString(Digital, F1))), 'S&P call');
      CheckTrue(Pos('599', DigitalSetText) = 0, 'no RST in NAQP');
      CheckTrue(Pos('#', DigitalSetText) = 0, 'no serial in NAQP');
   finally
      FinishRTTY(s);
   end;
end;

procedure TDigitalMessages464Tests.Test_NASprintRendersSerialNamePlaceAndNoReport;
var
   s: TSetUp;
   place, serial: string;
begin
   BeginTest('#464: NA Sprint RTTY, rendered');
   BeginRTTY(s, NASPRINTRTTY);
   try
      CheckDigitalShape('NA Sprint');
      place := Trim(RenderDigital(s.engine, '&'));
      serial := string(SerialNumberText(NextSerialToSend, Digital, Settings));
      CheckEquals(' ' + serial + ' TOM ' + place + ' ',
                  RenderDigital(s.engine, Settings.Messages.CqExchangeDigital), 'run exchange');
      CheckEquals(#13#10 + 'NY4I ' + serial + ' TOM ' + place + ' ',
                  RenderDigital(s.engine, Settings.Messages.SpExchangeDigital), 'S&P exchange');
      CheckEquals(#13#10 + serial + ' ' + serial + ' TOM TOM ' + place + ' ' + place + ' ',
                  RenderDigital(s.engine, Settings.Messages.RepeatSpExchangeDigital), 'repeat');
      CheckTrue(Pos('599', DigitalSetText) = 0, 'no RST in NA Sprint');
   finally
      FinishRTTY(s);
   end;
end;

procedure TDigitalMessages464Tests.Test_WPXAndTheRoundupSendTheReportOnce;
var
   s: TSetUp;
   serial, place, run: string;
begin
   BeginTest('#464: CQ WPX RTTY and the Roundup, rendered');
   BeginRTTY(s, CQWPXRTTY);
   try
      CheckDigitalShape('WPX');
      serial := string(SerialNumberText(NextSerialToSend, Digital, Settings));
      run := RenderDigital(s.engine, Settings.Messages.CqExchangeDigital);
      CheckEquals(' 599 ' + serial + ' ' + serial + ' ', run, 'WPX run exchange');
      CheckEquals(#13#10 + 'NY4I 599 ' + serial + ' ' + serial + ' ',
                  RenderDigital(s.engine, Settings.Messages.SpExchangeDigital), 'WPX S&P exchange');
      CheckEquals(#13#10 + serial + ' ' + serial + ' ',
                  RenderDigital(s.engine, Settings.Messages.RepeatSpExchangeDigital),
                  'WPX repeat: the serial again, no second report');
   finally
      FinishRTTY(s);
   end;
   BeginRTTY(s, ARRL_RTTY_ROUNDUP);
   try
      CheckDigitalShape('Roundup');
      place := Trim(RenderDigital(s.engine, '&'));
      CheckEquals(' 599 ' + place + ' ' + place + ' ',
                  RenderDigital(s.engine, Settings.Messages.CqExchangeDigital), 'RU run exchange');
      CheckEquals(#13#10 + 'NY4I 599 ' + place + ' ' + place + ' ',
                  RenderDigital(s.engine, Settings.Messages.SpExchangeDigital), 'RU S&P exchange');
      CheckEquals(#13#10 + place + ' ' + place + ' ',
                  RenderDigital(s.engine, Settings.Messages.RepeatSpExchangeDigital), 'RU repeat');
   finally
      FinishRTTY(s);
   end;
end;

procedure TDigitalMessages464Tests.Test_StatingTheDigitalSetLeavesTheCWMessagesAlone;
var
   s: TSetUp;
   cq, sp, repeatSp, qsl, quick, b4, ok: string;
   cqF1, exF5: string;
begin
   BeginTest('#464: stating the Digital set changes no CW message');
   Settings.Messages.CqExchangeCw := 'CW CQ EX';
   Settings.Messages.SpExchangeCw := 'CW SP EX';
   Settings.Messages.RepeatSpExchangeCw := 'CW RSP';
   Settings.Messages.QslCw := 'CW QSL';
   Settings.Messages.QuickQslCw1 := 'CW QQ';
   Settings.Messages.QsoBeforeCw := 'CW B4';
   Settings.Messages.CallOkNowCw := 'CW OK';
   SetCQMemoryString(CW, F1, 'CW F1');
   SetEXMemoryString(CW, F5, 'CW EX5');
   cq := Settings.Messages.CqExchangeCw;
   sp := Settings.Messages.SpExchangeCw;
   repeatSp := Settings.Messages.RepeatSpExchangeCw;
   qsl := Settings.Messages.QslCw;
   quick := Settings.Messages.QuickQslCw1;
   b4 := Settings.Messages.QsoBeforeCw;
   ok := Settings.Messages.CallOkNowCw;
   cqF1 := string(GetCQMemoryString(CW, F1));
   exF5 := string(GetEXMemoryString(CW, F5));
   BeginRTTY(s, NAQSORTTY);
   try
      CheckEquals(cq, Settings.Messages.CqExchangeCw, 'CQ exchange');
      CheckEquals(sp, Settings.Messages.SpExchangeCw, 'S&P exchange');
      CheckEquals(repeatSp, Settings.Messages.RepeatSpExchangeCw, 'repeat');
      CheckEquals(qsl, Settings.Messages.QslCw, 'QSL');
      CheckEquals(quick, Settings.Messages.QuickQslCw1, 'quick QSL');
      CheckEquals(b4, Settings.Messages.QsoBeforeCw, 'QSO before');
      CheckEquals(ok, Settings.Messages.CallOkNowCw, 'call ok now');
      CheckEquals(cqF1, string(GetCQMemoryString(CW, F1)), 'CW CQ F1');
      CheckEquals(exF5, string(GetEXMemoryString(CW, F5)), 'CW EX F5');
   finally
      FinishRTTY(s);
      Settings.Messages.CqExchangeCw := '';
      Settings.Messages.SpExchangeCw := '';
      Settings.Messages.RepeatSpExchangeCw := '';
      Settings.Messages.QslCw := '';
      Settings.Messages.QuickQslCw1 := '';
      Settings.Messages.QsoBeforeCw := '';
      Settings.Messages.CallOkNowCw := '';
   end;
end;

procedure TDigitalMessages464Tests.RunAllTests;
begin
   Test_TheSelectionKeepsCWAndPhoneAsTheyWere;
   Test_AnEmptyDigitalMessageMeansTheCWOneButNotNameKnown;
   Test_TheDigitalSPCall;
   Test_NAQPRendersNameAndPlaceAndNoReport;
   Test_NASprintRendersSerialNamePlaceAndNoReport;
   Test_WPXAndTheRoundupSendTheReportOnce;
   Test_StatingTheDigitalSetLeavesTheCWMessagesAlone;
end;

end.
