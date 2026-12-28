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
    RST for NAQP, NA Sprint and WRT, the report once for WPX and the Roundup,
    the exchange elements TWICE and no DE anywhere (the 2026-12-14 shapes,
    NY4I; uDigitalContestMessages' header) -- WRT pinned byte for byte;
  - the text CQ WW RTTY, URC, Russian WW Digital, Makrothen and Winter Field
    Day state, tokens unexpanded, for the entrants that change it;
  - THE GATE: exactly the contests that can be worked in a digital mode state
    Digital messages (a registry walk), and each credits RTTY;
  - stating the Digital set never changes a CW setting.

  What no unit test reaches: the Enter keys themselves (MainUnit's
  ReturnInCQOpMode / ReturnInSAPOpMode) and fldigi's and MMTTY's treatment of
  a CR LF. Both are bench items (docs/BENCH_QUEUE.md). Every global a test
  touches is saved and restored in a finally. *)

interface

uses
   uTR4WTestFramework,
   uContestBase;     (* TContestBase, TStationContext *)

type
   TDigitalMessages464Tests = class(TTestCase)
   protected
      procedure Test_TheSelectionKeepsCWAndPhoneAsTheyWere;
      procedure Test_AnEmptyDigitalMessageMeansTheCWOneButNotNameKnown;
      procedure Test_TheDigitalSPCall;
      procedure Test_NAQPRendersNameAndPlaceAndNoReport;
      procedure Test_NASprintRendersSerialNamePlaceAndNoReport;
      procedure Test_WPXAndTheRoundupSendTheReportOnce;
      procedure Test_WRTRendersNameAndStateTwiceAndNoReport;
      procedure Test_TheOtherDigitalContestsStateTheirExchange;
      procedure Test_OnlyDigitalContestsStateDigitalMessages;
      procedure Test_StatingTheDigitalSetLeavesTheCWMessagesAlone;
      procedure CheckDigitalShape(const aWhich: string);
      procedure CheckEnterShapes(aEngine: TObject;
                                 const aWhich, aTag, aBody, aRepeat: string);
      procedure CheckStated(aContest: TContestBase; const aStation: TStationContext;
                            const aWhich, aTag, aBody, aRepeat: string);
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
   Classes,
   LOGSTUFF,         (* CallWindowString, ExchangeWindowString *)
   uTestRegisteredContests,
   uTestContestObjects,  (* NoStation *)
   uContestWRT,
   uContestBARTGRTTY,
   uContestBARTGSprint,
   uContestBARTGSprint75,
   uContestBARTGPSK63,
   uContestURCDXRTTY,
   uContestRusWWDigi,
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
      savedCallWindow, savedExchangeWindow: string;
   end;

procedure BeginRTTYOn(var s: TSetUp; aContest: TContestHandle);
begin
   s.engine := TCaptureEngine.Create;
   s.saved := InstallDigitalEngine(s.engine);
   s.savedMode := ActiveMode;
   s.savedEnable := Settings.Contest.DigitalModeEnable;
   s.savedContest := Contest;
   s.savedCall := Settings.My.Call;
   s.savedName := Settings.My.Name;
   s.savedState := Settings.My.State;
   s.savedCallWindow := string(CallWindowString);
   s.savedExchangeWindow := string(ExchangeWindowString);
   ActiveMode := Digital;
   Settings.Contest.DigitalModeEnable := True;
   Settings.My.Call := 'NY4I';
   Settings.My.Name := 'Tom';
   Settings.My.State := 'FL';
   (* '@' renders the call window: a station being worked. *)
   CallWindowString := 'K1ABC';
   ExchangeWindowString := '';
   Contest := aContest;
   ClearDigitalSet;
   ClearMemoryRow(Digital);
   ApplyContestDigitalMessages;
end;

procedure BeginRTTY(var s: TSetUp; aContest: ContestType);
begin
   BeginRTTYOn(s, ContestHandleOf(aContest));
end;

procedure FinishRTTY(var s: TSetUp);
begin
   Contest := s.savedContest;
   Settings.My.Call := s.savedCall;
   Settings.My.Name := s.savedName;
   Settings.My.State := s.savedState;
   CallWindowString := ShortString(s.savedCallWindow);
   ExchangeWindowString := ShortString(s.savedExchangeWindow);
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
   CheckTrue(Pos('DE ', all) = 0, aWhich + ': no DE (NY4I, 2026-12-14)');
   CheckTrue(Pos('5NN', all) = 0, aWhich + ': 599, never 5NN');
   CheckEquals(UpperCase(all), all, aWhich + ': upper case');
end;

(* The Enter-driven shapes, rendered, for a contest whose exchange body (the
  report once, then each element twice) is aBody and whose repeat (the
  elements twice, no report) is aRepeat. *)
procedure TDigitalMessages464Tests.CheckEnterShapes(aEngine: TObject;
                                                    const aWhich, aTag, aBody, aRepeat: string);
begin
   CheckEquals(' ' + aBody + ' K1ABC ',
               RenderDigital(TCaptureEngine(aEngine), Settings.Messages.CqExchangeDigital), aWhich + ' run exchange');
   CheckEquals(#13#10 + 'K1ABC ' + aBody + ' NY4I ',
               RenderDigital(TCaptureEngine(aEngine), Settings.Messages.SpExchangeDigital), aWhich + ' S&P exchange');
   CheckEquals(#13#10 + aRepeat + ' ',
               RenderDigital(TCaptureEngine(aEngine), Settings.Messages.RepeatSpExchangeDigital), aWhich + ' repeat');
   CheckEquals(#13#10 + 'K1ABC TU NY4I CQ ',
               RenderDigital(TCaptureEngine(aEngine), Settings.Messages.QslDigital), aWhich + ' QSL');
   CheckEquals(#13#10 + 'TU NY4I CQ ',
               RenderDigital(TCaptureEngine(aEngine), Settings.Messages.QuickQslDigital), aWhich + ' quick QSL');
   CheckEquals(#13#10 + 'CQ ' + aTag + ' NY4I NY4I CQ ',
               RenderDigital(TCaptureEngine(aEngine), string(GetCQMemoryString(Digital, F1))), aWhich + ' CQ');
   CheckEquals(#13#10 + 'CQ ' + aTag + ' CQ ' + aTag + ' NY4I NY4I CQ ',
               RenderDigital(TCaptureEngine(aEngine), string(GetCQMemoryString(Digital, F2))), aWhich + ' CQ twice');
   CheckEquals(#13#10 + 'K1ABC ' + aBody + ' K1ABC ',
               RenderDigital(TCaptureEngine(aEngine), string(GetCQMemoryString(Digital, F3))), aWhich + ' CQ F3');
   CheckEquals(#13#10 + 'NY4I NY4I ',
               RenderDigital(TCaptureEngine(aEngine), string(GetEXMemoryString(Digital, F1))), aWhich + ' S&P call');
   CheckEquals(' AGN AGN ',
               RenderDigital(TCaptureEngine(aEngine), string(GetEXMemoryString(Digital, AltF2))), aWhich + ' AGN');
   CheckEquals(' CALL? CALL? ',
               RenderDigital(TCaptureEngine(aEngine), string(GetEXMemoryString(Digital, AltF1))), aWhich + ' CALL?');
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
      CheckEnterShapes(s.engine, 'NAQP', 'NAQP', 'TOM TOM ' + place + ' ' + place,
                       'TOM TOM ' + place + ' ' + place);
      CheckEquals(' NAME? NAME? ',
                  RenderDigital(s.engine, string(GetEXMemoryString(Digital, AltF3))), 'NAME?');
      CheckEquals(' QTH? QTH? ',
                  RenderDigital(s.engine, string(GetEXMemoryString(Digital, AltF4))), 'QTH?');
      CheckTrue(Pos('599', DigitalSetText) = 0, 'no RST in NAQP');
      CheckTrue(Pos('#', DigitalSetText) = 0, 'no serial in NAQP');
   finally
      FinishRTTY(s);
   end;
end;

procedure TDigitalMessages464Tests.Test_NASprintRendersSerialNamePlaceAndNoReport;
var
   s: TSetUp;
   place, serial, body: string;
begin
   BeginTest('#464: NA Sprint RTTY, rendered');
   BeginRTTY(s, NASPRINTRTTY);
   try
      CheckDigitalShape('NA Sprint');
      place := Trim(RenderDigital(s.engine, '&'));
      serial := string(SerialNumberText(NextSerialToSend, Digital, Settings));
      body := serial + ' ' + serial + ' TOM TOM ' + place + ' ' + place;
      CheckEnterShapes(s.engine, 'NA Sprint', 'NA', body, body);
      CheckEquals(' NR? NR? ',
                  RenderDigital(s.engine, string(GetEXMemoryString(Digital, AltF3))), 'NR?');
      CheckTrue(Pos('599', DigitalSetText) = 0, 'no RST in NA Sprint');
   finally
      FinishRTTY(s);
   end;
end;

procedure TDigitalMessages464Tests.Test_WPXAndTheRoundupSendTheReportOnce;
var
   s: TSetUp;
   serial, place: string;
begin
   BeginTest('#464: CQ WPX RTTY and the Roundup, rendered');
   BeginRTTY(s, CQWPXRTTY);
   try
      CheckDigitalShape('WPX');
      serial := string(SerialNumberText(NextSerialToSend, Digital, Settings));
      CheckEnterShapes(s.engine, 'WPX', 'WPX', '599 ' + serial + ' ' + serial,
                       serial + ' ' + serial);
   finally
      FinishRTTY(s);
   end;
   BeginRTTY(s, ARRL_RTTY_ROUNDUP);
   try
      CheckDigitalShape('Roundup');
      place := Trim(RenderDigital(s.engine, '&'));
      CheckEnterShapes(s.engine, 'Roundup', 'RU', '599 ' + place + ' ' + place,
                       place + ' ' + place);
   finally
      FinishRTTY(s);
   end;
end;

(* WRT, the Weekly RTTY Test (NY4I, 2026-12-14, radiosport.world/wrt.html):
  name and state, each twice, no report and no serial -- every byte pinned. *)
procedure TDigitalMessages464Tests.Test_WRTRendersNameAndStateTwiceAndNoReport;
var
   s: TSetUp;
   h: TContestHandle;
   place: string;
begin
   BeginTest('#464: WRT, rendered');
   CheckTrue(FindContestById(WRT_CONTEST_ID, h), 'WRT is registered');
   BeginRTTYOn(s, h);
   try
      CheckDigitalShape('WRT');
      place := Trim(RenderDigital(s.engine, '&'));
      CheckEquals('FL', place, 'the place sent is MY STATE');
      CheckEquals(' TOM TOM FL FL K1ABC ',
                  RenderDigital(s.engine, Settings.Messages.CqExchangeDigital), 'run exchange');
      CheckEquals(#13#10 + 'K1ABC TOM TOM FL FL NY4I ',
                  RenderDigital(s.engine, Settings.Messages.SpExchangeDigital), 'S&P exchange');
      CheckEquals(#13#10 + 'TOM TOM FL FL ',
                  RenderDigital(s.engine, Settings.Messages.RepeatSpExchangeDigital), 'repeat');
      CheckEquals(#13#10 + 'K1ABC TU NY4I CQ ',
                  RenderDigital(s.engine, Settings.Messages.QslDigital), 'QSL');
      CheckEquals(#13#10 + 'TU NY4I CQ ',
                  RenderDigital(s.engine, Settings.Messages.QuickQslDigital), 'quick QSL');
      CheckEquals('QSO B4 ', Settings.Messages.QsoBeforeDigital, 'QSO before');
      CheckEquals('@ ', Settings.Messages.CallOkNowDigital, 'call ok now');
      CheckEquals(#13#10 + 'CQ WRT NY4I NY4I CQ ',
                  RenderDigital(s.engine, string(GetCQMemoryString(Digital, F1))), 'CQ');
      CheckEquals(#13#10 + 'CQ WRT CQ WRT NY4I NY4I CQ ',
                  RenderDigital(s.engine, string(GetCQMemoryString(Digital, F2))), 'CQ twice');
      CheckEquals(#13#10 + 'K1ABC TOM TOM FL FL K1ABC ',
                  RenderDigital(s.engine, string(GetCQMemoryString(Digital, F3))), 'CQ F3');
      CheckEquals(#13#10 + 'NY4I NY4I ',
                  RenderDigital(s.engine, string(GetEXMemoryString(Digital, F1))), 'S&P call');
      CheckEquals(' TOM ',
                  RenderDigital(s.engine, string(GetEXMemoryString(Digital, F3))), 'name alone');
      CheckEquals(' FL ',
                  RenderDigital(s.engine, string(GetEXMemoryString(Digital, F4))), 'state alone');
      CheckEquals('', string(GetEXMemoryString(Digital, F5)), 'no third field');
      CheckEquals(' NAME? NAME? ',
                  RenderDigital(s.engine, string(GetEXMemoryString(Digital, AltF3))), 'NAME?');
      CheckEquals(' QTH? QTH? ',
                  RenderDigital(s.engine, string(GetEXMemoryString(Digital, AltF4))), 'QTH?');
      CheckTrue(Pos('599', DigitalSetText) = 0, 'no RST in WRT');
      CheckTrue(Pos('#', DigitalSetText) = 0, 'no serial in WRT');
   finally
      FinishRTTY(s);
   end;
end;

(* THE CONTESTS ADDED 2026-12-14, as stated (tokens unexpanded), from a
  station handed in -- the entrant decides two of them. *)
function StatedFor(aContest: TContestBase; const aStation: TStationContext): TSessionDefaults;
begin
   Result := TSessionDefaults.Create;
   aContest.DescribeDigitalMessages(aStation, Result);
end;

procedure TDigitalMessages464Tests.CheckStated(aContest: TContestBase;
                                               const aStation: TStationContext;
                                               const aWhich, aTag, aBody, aRepeat: string);
var
   session: TSessionDefaults;
begin
   session := StatedFor(aContest, aStation);
   try
      CheckEquals(' ' + aBody + ' @ ', session.DigitalCQExchange, aWhich + ' run exchange');
      CheckEquals(#13#10 + '@ ' + aBody + ' \ ', session.DigitalSPExchange, aWhich + ' S&P exchange');
      CheckEquals(#13#10 + aRepeat + ' ', session.DigitalRepeatSPExchange, aWhich + ' repeat');
      CheckEquals(#13#10 + '@ TU \ CQ ', session.DigitalQSL, aWhich + ' QSL');
      CheckEquals(#13#10 + 'TU \ CQ ', session.DigitalQuickQSL, aWhich + ' quick QSL');
      CheckEquals(#13#10 + 'CQ ' + aTag + ' \ \ CQ ', session.Memory(0).Text, aWhich + ' CQ');
   finally
      session.Free;
   end;
end;

procedure TDigitalMessages464Tests.Test_TheOtherDigitalContestsStateTheirExchange;
var
   st: TStationContext;
   h: TContestHandle;
begin
   BeginTest('#464: CQ WW RTTY, URC, Russian WW Digital, Makrothen, WFD, stated');
   st := NoStation;
   st.MyState := 'FL';
   st.MyZone := 5;
   st.MyZoneValid := True;
   st.MyZoneText := '5';
   st.MyGrid := 'el87pt';
   st.MyFDClass := '2O';
   st.MySection := 'NFL';
   st.MyCountry := 'K';
   CheckStated(ContestIdentity(CQWWRTTY), st, 'CQ WW RTTY', 'WW', '599 5 5 & &', '5 5 & &');
   CheckTrue(FindContestById(URC_DX_RTTY_CONTEST_ID, h), 'URC is registered');
   CheckStated(ContestIdentity(h), st, 'URC', 'TEST', '599 & &', '& &');
   CheckStated(ContestIdentity(MAKROTHEN), st, 'Makrothen', 'MAK', 'EL87 EL87', 'EL87 EL87');
   CheckStated(ContestIdentity(WINTERFIELDDAY), st, 'WFD', 'WFD', '2O 2O NFL NFL', '2O 2O NFL NFL');
   CheckTrue(FindContestById(RUS_WW_DIGI_CONTEST_ID, h), 'Russian WW Digital is registered');
   (* A non-Russian entrant with MY STATE set sends the serial, not the state. *)
   CheckStated(ContestIdentity(h), st, 'RusWW, DX', 'TEST', '599 # #', '# #');
   st.MyCountry := 'UA';
   st.MyState := 'MA';
   CheckStated(ContestIdentity(h), st, 'RusWW, Russian', 'TEST', '599 & &', '& &');
   (* A DX entrant in the CQ WW RTTY sends its zone only. *)
   st.MyCountry := 'DL';
   st.MyState := '';
   st.MyZone := 14;
   st.MyZoneText := '14';
   CheckStated(ContestIdentity(CQWWRTTY), st, 'CQ WW RTTY, DX', 'WW', '599 14 14', '14 14');
end;

(* THE GATE (NY4I, 2026-12-14): only a contest that can be worked in a
  digital mode states Digital messages. The exact set, walked over the
  registry, and each one credits a digital QSO. *)
type
   TDigitalCracker = class(TContestBase);
   TDigitalDescriber = procedure(const aStation: TStationContext;
                                 aSession: TSessionDefaults) of object;

function DigitalMessagesCode(aObj: TContestBase): CodePointer;
var
   m: TDigitalDescriber;
begin
   m := TDigitalCracker(aObj).DescribeDigitalMessages;
   Result := TMethod(m).Code;
end;

procedure TDigitalMessages464Tests.Test_OnlyDigitalContestsStateDigitalMessages;
var
   contests: TContestIdentityList;
   expected: TStringList;
   k: integer;
   id: string;
   states: boolean;
begin
   BeginTest('#464: only a digital contest states Digital messages');
   expected := TStringList.Create;
   try
      expected.Add(ContestId(ContestHandleOf(ARRL_RTTY_ROUNDUP)));
      expected.Add(ContestId(ContestHandleOf(CQWPXRTTY)));
      expected.Add(ContestId(ContestHandleOf(NAQSORTTY)));
      expected.Add(ContestId(ContestHandleOf(NASPRINTRTTY)));
      expected.Add(ContestId(ContestHandleOf(CQWWRTTY)));
      expected.Add(ContestId(ContestHandleOf(MAKROTHEN)));
      expected.Add(ContestId(ContestHandleOf(WINTERFIELDDAY)));
      expected.Add(URC_DX_RTTY_CONTEST_ID);
      expected.Add(WRT_CONTEST_ID);
      expected.Add(RUS_WW_DIGI_CONTEST_ID);
      expected.Add(BARTG_RTTY_CONTEST_ID);
      expected.Add(BARTG_SPRINT_CONTEST_ID);
      expected.Add(BARTG_SPRINT75_CONTEST_ID);
      expected.Add(BARTG_PSK63_CONTEST_ID);
      contests := ContestsToWalk;
      for k := 0 to High(contests) do
         begin
         id := ContestId(HandleOf(contests[k]));
         states := ClassOverridesTheBase(contests[k], DigitalMessagesCode);
         CheckTrue((expected.IndexOf(id) >= 0) = states,
                     ContestWho(contests[k]) + ' states Digital messages exactly when listed');
         if states then
            begin
            CheckTrue(contests[k].UsesMode(Digital, eRTTY) or
                      contests[k].UsesMode(Digital, ePSK63),
                      ContestWho(contests[k]) +
                      ' states Digital messages, so it credits a mode that sends them');
            end;
         end;
   finally
      expected.Free;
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
   Test_WRTRendersNameAndStateTwiceAndNoReport;
   Test_TheOtherDigitalContestsStateTheirExchange;
   Test_OnlyDigitalContestsStateDigitalMessages;
   Test_StatingTheDigitalSetLeavesTheCWMessagesAlone;
end;

end.
