(* THE ITU REGION ON SCREEN -- ARRL 10 Meter's maritime mobile (2026-12-16).

  A /MM station sends its ITU REGION, 1, 2 or 3, kept in its own field
  (ContestExchange.RcvdITURegion; 0 is none). NY4I's two rulings on how it is
  shown, pinned here headlessly:

    - THE LOG GRID has a REG column right after QTH (VC.logColITURegion),
      which shows the region and is blank for none; and the received-NUMBER
      cell of a QSO that carries a region is blank, where it showed the
      parser's 0. Every other QSO's number cell is unchanged. Through the
      real routine, MainUnit.LogRowTextFor, as uTestReceivedYearDisplay pins
      the zone cell.
    - EDIT QSO has a Contest Specific group holding the region box, and the
      box's rule is uEditQSOForm.EditedITURegion: '' and '0' are none, 1..3
      a region, anything else refused. Since issue 486 step 4 the group also
      holds the member number and the club mark, and shows only the boxes
      the QSO's contest states (Test_EditQSOShowsOnlyTheStatedBoxes).
    - THE NUMBER IS BLANK IN BOTH PLACES BY ONE RULE (NY4I, 2026-12-16):
      uContestBase.ReceivedNumberTextOf, asked by the grid's cell and by Edit
      QSO's 'Number Rcvd' box. Edit QSO's save reads an empty box as "not
      typed" and keeps the loaded 0, which ARRL 10's LoggedQSORefusal takes.
    - THE TOTALS ROW SAYS 'Regions' for ARRL 10 (TotalsDisplay), the region
      being counted on the prefix sheet. Both INTERIM until issue 468.

  WHICH CONTEST SHOWS THE COLUMN is its LogColumns statement, pinned by
  uTestLogColumnsStated against fixtures/log-columns-stated.txt, not here. *)
unit uTestITURegionDisplay;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TITURegionDisplayTests = class(TTestCase)
   protected
      procedure Test_TheRegionColumnFollowsQTH;
      procedure Test_TheGridShowsTheRegionAndBlanksTheNumber;
      procedure Test_TheRegionBoxRule;
      procedure Test_EditQSOHasAContestSpecificRegionBox;
      procedure Test_TheReceivedNumberTextRule;
      procedure Test_ABlankNumberWithARegionIsNotRefused;
      procedure Test_ARRL10TotalsRowSaysRegions;
      procedure Test_EditQSOWritesEveryNumberBoxOnEveryLoad;
      procedure Test_EditQSOHasAMemberNumberAndAClubMemberBox;
      procedure Test_EditQSOShowsOnlyTheStatedBoxes;
      procedure Test_EditQSOLoadsAndSavesTheClubMember;
      procedure Test_TheMemberNumberColumn;
      procedure Test_TheGridShowsTheMemberNumber;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   uAppStrings,         (* first, so every unit below wins a shared name *)
   SysUtils,
   Classes,             (* TStringList -- uEditQSO.pas read as text *)
   StdCtrls,            (* TEdit, TLabel *)
   VC,
   uContestBase,        (* ReceivedNumberTextOf, ContestLoggedQSORefusal, TTotalsDisplay *)
   uContestRegistry,    (* ContestIdentity *)
   MainUnit,            (* LogRowTextFor -- the log grid's row text *)
   uEditQSOForm;        (* TfrmEditQSO, EditedITURegion, EditQSOOptionalNumberText *)

const
   (* Log grid positions no real column uses, so each cell under test is
      read back from exactly one place. *)
   REGION_PROBE_POS = 250;
   NUMBER_PROBE_POS = 251;
   MEMBER_PROBE_POS = 252;

(* One QSO with no contest: aNumber received, aRegion its ITU region. *)
function RegionQSO(aNumber: integer; aRegion: byte): ContestExchange;
begin
   Result := Default(ContestExchange);
   Result.ceRecordKind := rkQSO;
   Result.ceContest := NoContest;
   Result.Callsign := 'W1AW/MM';
   Result.Band := Band10;
   Result.Mode := CW;
   Result.ExtMode := eCW;
   Result.Frequency := 28025000;
   Result.tSysTime.qtYear := 26;
   Result.tSysTime.qtMonth := 12;
   Result.tSysTime.qtDay := 12;
   Result.tSysTime.qtHour := 12;
   Result.RSTSent := 599;
   Result.RSTReceived := 599;
   Result.NumberReceived := aNumber;
   Result.RcvdITURegion := aRegion;
end;

(* The text of the REG and the received-number cells for aQso, with both
   columns on. *)
procedure GridCells(const aQso: ContestExchange; out aRegion, aNumber: string);
var
   savedRegion, savedNumber: TLogColumnsInfo;
   row: TLogRowText;
begin
   savedRegion := ColumnsArray[logColITURegion];
   savedNumber := ColumnsArray[logColNumberReceive];
   try
      ColumnsArray[logColITURegion].Enable := True;
      ColumnsArray[logColITURegion].pos := REGION_PROBE_POS;
      ColumnsArray[logColNumberReceive].Enable := True;
      ColumnsArray[logColNumberReceive].pos := NUMBER_PROBE_POS;
      LogRowTextFor(aQso, row);
      aRegion := row[logColITURegion];
      aNumber := row[logColNumberReceive];
   finally
      ColumnsArray[logColITURegion] := savedRegion;
      ColumnsArray[logColNumberReceive] := savedNumber;
   end;
end;

(* --------------------------------------------------------------------------- *)

(* THE GRID SHOWS ITS COLUMNS IN ENUM ORDER (MainUnit.SetColumnsWidth), so
   REG comes right after QTH because it is declared there. Its COLUMN WIDTH
   token is 'REG', and it starts hidden: only a contest that states it shows
   it. *)
procedure TITURegionDisplayTests.Test_TheRegionColumnFollowsQTH;
begin
   BeginTest('Test_TheRegionColumnFollowsQTH');
   CheckTrue(Succ(logColQTH) = logColITURegion, 'REG is the column after QTH');
   CheckEquals('REG', ColumnCanonicalName[logColITURegion], 'its COLUMN WIDTH token');
   CheckEquals('QTH', ColumnCanonicalName[logColQTH], 'QTH keeps its token');
   CheckEquals('AGE', ColumnCanonicalName[Succ(logColITURegion)], 'and AGE follows, unshifted');
   CheckFalse(logColITURegion in LOG_COLUMNS_ALWAYS_SHOWN, 'REG is not shown by every contest');
   CheckEquals('REG', SLogColumnITURegion, 'the heading the operator reads');
end;

procedure TITURegionDisplayTests.Test_TheGridShowsTheRegionAndBlanksTheNumber;
var
   region, number: string;
begin
   BeginTest('Test_TheGridShowsTheRegionAndBlanksTheNumber');

   (* NY4I's screenshot: W1AW/MM, region 3, number cell '0'. *)
   GridCells(RegionQSO(0, 3), region, number);
   CheckEquals('3', region, 'region 3 is shown under REG');
   CheckEquals('', number, 'a QSO with a region shows no number, not 0');

   GridCells(RegionQSO(0, 1), region, number);
   CheckEquals('1', region, 'region 1');
   CheckEquals('', number, 'region 1: no number');

   (* Every other QSO is unchanged. *)
   GridCells(RegionQSO(0, 0), region, number);
   CheckEquals('', region, 'no region: an empty REG cell');
   CheckEquals('0', number, 'no region: a number 0 still shows 0, as before');

   GridCells(RegionQSO(12, 0), region, number);
   CheckEquals('', region, 'a serial QSO has no region');
   CheckEquals('12', number, 'and shows its serial');

   GridCells(RegionQSO(-1, 0), region, number);
   CheckEquals('', number, 'no number at all: blank, as before');

   (* A value the field should never hold is not shown as a region. *)
   GridCells(RegionQSO(0, 7), region, number);
   CheckEquals('', region, 'only 1..3 is a region');
end;

procedure TITURegionDisplayTests.Test_TheRegionBoxRule;
var
   r: byte;
begin
   BeginTest('Test_TheRegionBoxRule');
   r := 9;
   CheckTrue(EditedITURegion('', r), 'empty is accepted');
   CheckEquals(0, r, 'empty is none');
   r := 9;
   CheckTrue(EditedITURegion('0', r), '0 is accepted');
   CheckEquals(0, r, '0 is none');
   CheckTrue(EditedITURegion('1', r), '1 is a region');
   CheckEquals(1, r, 'region 1');
   CheckTrue(EditedITURegion('2', r), '2 is a region');
   CheckEquals(2, r, 'region 2');
   CheckTrue(EditedITURegion(' 3 ', r), 'blanks around are ignored');
   CheckEquals(3, r, 'region 3');
   CheckFalse(EditedITURegion('4', r), '4 is refused');
   CheckEquals(0, r, 'a refusal leaves 0');
   CheckFalse(EditedITURegion('9', r), '9 is refused');
   CheckFalse(EditedITURegion('12', r), 'two digits are refused');
   CheckFalse(EditedITURegion('R3', r), 'a prefix key is not a region');
end;

(* THE .lfm, LOADED: the Contest Specific group holds the region box, which
   takes one digit, arms Save when it changes, and whose captions are
   assigned at run time from the catalogue. Built, never shown. *)
procedure TITURegionDisplayTests.Test_EditQSOHasAContestSpecificRegionBox;
var
   form: TfrmEditQSO;
begin
   BeginTest('Test_EditQSOHasAContestSpecificRegionBox');
   form := TfrmEditQSO.Create(nil);
   try
      CheckTrue(form.edtITURegion.Parent = form.grpContestSpecific,
                'the region box is in the Contest Specific group');
      CheckTrue(form.lblITURegion.Parent = form.grpContestSpecific,
                'and its label');
      CheckEquals(1, form.edtITURegion.MaxLength, 'one digit');
      CheckTrue(form.edtITURegion.NumbersOnly, 'digits only');
      CheckTrue(Assigned(form.edtITURegion.OnChange), 'a change arms Save');
      CheckTrue(form.grpContestSpecific.Top < form.grpMyStation.Top,
                'the group sits above the our-station group');
      CheckTrue(form.grpContestSpecific.TabOrder < form.grpMyStation.TabOrder,
                'and Tab reaches it first');
   finally
      form.Free;
   end;
end;

(* THE ONE RULE the grid's number cell and Edit QSO's 'Number Rcvd' box ask:
   a QSO with a region shows no number; every other QSO shows its number, 0
   included, and no number at all (-1) is blank as before. *)
procedure TITURegionDisplayTests.Test_TheReceivedNumberTextRule;
begin
   BeginTest('Test_TheReceivedNumberTextRule');
   CheckEquals('', ReceivedNumberTextOf(RegionQSO(0, 3)), 'region 3: no number, not 0');
   CheckEquals('', ReceivedNumberTextOf(RegionQSO(0, 1)), 'region 1: no number');
   CheckEquals('0', ReceivedNumberTextOf(RegionQSO(0, 0)), 'no region: 0 still reads 0');
   CheckEquals('12', ReceivedNumberTextOf(RegionQSO(12, 0)), 'no region: the serial');
   CheckEquals('', ReceivedNumberTextOf(RegionQSO(-1, 0)), 'no number at all: blank');
end;

(* THE SAVE OF A BLANK BOX: Edit QSO's save leaves NumberReceived as loaded
   when the box is empty (EditQSOGetInt answers "not translated"), so the
   record goes back with its 0 and its region -- and the contest must not
   refuse that. A /MM record with no region and a number that is no region
   is still refused, so the refusal is not vacuous here. *)
procedure TITURegionDisplayTests.Test_ABlankNumberWithARegionIsNotRefused;
var
   q: ContestExchange;
begin
   BeginTest('Test_ABlankNumberWithARegionIsNotRefused');
   q := RegionQSO(0, 3);
   q.ceContest := ContestHandleOf(ARRL10);
   CheckEquals('', ContestLoggedQSORefusal(ContestIdentity(ARRL10), q),
               'region 3 with the loaded 0 is saved');
   q := RegionQSO(7, 0);
   q.ceContest := ContestHandleOf(ARRL10);
   CheckEquals(SExchangeImproperITURegion,
               ContestLoggedQSORefusal(ContestIdentity(ARRL10), q),
               'control: /MM, no region, number 7 is refused');
end;

(* THE TOTALS ROW: the prefix sheet holds ARRL 10's regions, so the row says
   Regions (interim, issue 468). The walk over every contest is
   uTestContestDisplay.Test_TotalsDisplay, which holds every other contest
   to its own caption. *)
procedure TITURegionDisplayTests.Test_ARRL10TotalsRowSaysRegions;
var
   d: TTotalsDisplay;
begin
   BeginTest('Test_ARRL10TotalsRowSaysRegions');
   d := ContestIdentity(ARRL10).TotalsDisplay;
   CheckEquals(STotalsRegionMults, d.PrefixMultsCaption, 'the catalogue''s caption');
   CheckEquals('Regions', d.PrefixMultsCaption, 'the English caption');
   CheckEquals('CW Regs', d.PrefixMultsCaptionCW, 'on CW');
   CheckEquals('Ph Regs', d.PrefixMultsCaptionPhone, 'on phone');
end;

(* ISSUE 475: A QSO WITH NO NUMBER KEPT THE PREVIOUS QSO'S. Edit QSO is
   hidden and reused, and its load wrote the Number Rcvd box (and Age, Check,
   Zone, Prefecture, Ten Ten) only when the QSO had a value -- so the box kept
   the last QSO's number, and the save read it back as typed into this one.

   The rule for the text is pinned here: '' for the record's "none", the
   digits otherwise. THE LOAD ITSELF CANNOT BE DRIVEN FROM A UNIT TEST: it
   reads the QSO through the log store and writes the form singleton private
   to uEditQSOForm. So uEditQSO.pas is read, as uTestLogReceivedYear reads it,
   to show the load writes every one of those boxes unconditionally through
   the rules, and no longer writes a number only when one is present. *)
procedure TITURegionDisplayTests.Test_EditQSOWritesEveryNumberBoxOnEveryLoad;
var
   lines: TStringList;
   text, load: string;
   first, last: integer;
begin
   BeginTest('Test_EditQSOWritesEveryNumberBoxOnEveryLoad');

   CheckEquals('', EditQSOOptionalNumberText(0, 0), 'none (0) is an empty box');
   CheckEquals('', EditQSOOptionalNumberText(DUMMYZONE, DUMMYZONE), 'no zone is an empty box');
   (* 255 and 65535: the "none" of Prefecture and TenTenNum (MAXBYTE and
      MAXWORD, as logdupe's clear sets them). *)
   CheckEquals('', EditQSOOptionalNumberText(255, 255), 'no prefecture is an empty box');
   CheckEquals('', EditQSOOptionalNumberText(65535, 65535), 'no Ten Ten number is an empty box');
   CheckEquals('5', EditQSOOptionalNumberText(5, DUMMYZONE), 'a zone shows its digits');
   CheckEquals('0', EditQSOOptionalNumberText(0, 255), '0 is a value where none is another');
   CheckEquals('1234', EditQSOOptionalNumberText(1234, 65535), 'a Ten Ten number');
   (* The received number's rule is ReceivedNumberTextOf, pinned above: -1
      (no number) is ''. *)
   CheckEquals('', ReceivedNumberTextOf(RegionQSO(-1, 0)), 'no received number: an empty box');

   lines := TStringList.Create;
   try
      lines.LoadFromFile(AnsiString(ExpandFileName(ExtractFilePath(ParamStr(0)) +
         '..' + PathDelim + '..' + PathDelim + 'src' + PathDelim + 'uEditQSO.pas')));
      text := lines.Text;
   finally
      lines.Free;
   end;

   first := Pos('function LoadQSOIntoEditForm: boolean;' + LineEnding + 'var', text);
   last := Pos('procedure CallsignChangedInEditForm;' + LineEnding + 'var', text);
   CheckTrue((first > 0) and (last > first), 'the load is found in uEditQSO.pas');
   load := Copy(text, first, last - first);
   (* The load writes them through ShowReceivedValues, which writes the boxes it
      is asked for (issue 580): the load must ask for every one. *)
   CheckTrue(Pos('ShowReceivedValues([Low(TExchangeField)..High(TExchangeField)]);', load) > 0,
             'the load asks for every received value');
   first := Pos('procedure ShowReceivedValues(', text);
   last := Pos('procedure ShowWhatTheExchangeGives(', text);
   CheckTrue((first > 0) and (last > first), 'the routine that writes them is found');
   load := load + Copy(text, first, last - first);

   CheckTrue(Pos('EditQSOSetText(FLD_NUMBERRECEIVED, ReceivedNumberTextOf(EditableQSORXData));', load) > 0,
             'the received number is written through its rule');
   CheckEquals(0, Pos('EditQSOSetInt(FLD_NUMBERRECEIVED', load),
               'and never written only when present');
   CheckEquals(0, Pos('NumberReceived <> -1', load), 'no "only when present" test on the number');
   CheckTrue(Pos('EditQSOSetText(FLD_AGE,', load) > 0, 'Age is written on every load');
   CheckTrue(Pos('EditQSOSetText(FLD_CHECK,', load) > 0, 'Check is written on every load');
   CheckTrue(Pos('EditQSOOptionalNumberText(EditableQSORXData.Zone, DUMMYZONE)', load) > 0,
             'the zone is written on every load');
   CheckTrue(Pos('EditQSOSetText(FLD_PREFECTURE,', load) > 0, 'Prefecture is written on every load');
   CheckTrue(Pos('EditQSOSetText(FLD_TENTENNUM,', load) > 0, 'Ten Ten is written on every load');
   CheckEquals(0, Pos('EditQSOSetInt(FLD_AGE', load), 'no conditional Age write');
   CheckEquals(0, Pos('EditQSOSetInt(FLD_CHECK', load), 'no conditional Check write');
   CheckEquals(0, Pos('EditQSOSetInt(FLD_ZONE', load), 'no conditional zone write');
   CheckEquals(0, Pos('EditQSOSetInt(FLD_PREFECTURE', load), 'no conditional Prefecture write');
   CheckEquals(0, Pos('EditQSOSetInt(FLD_TENTENNUM', load), 'no conditional Ten Ten write');
end;

(* ISSUE 486, the received side of a club: the box captioned "Ten Ten
   Number" is the worked station's MEMBER NUMBER (rcvd_member_no), captioned
   from the catalogue; and the club member's mark it sent (log schema 17,
   RcvdIsClubMember) is a check box. Since step 4 (NY4I's reading (a),
   2026-12-20) both sit in the CONTEST SPECIFIC group with the region, on its
   one row, Tab in reading order: member number, region, mark. *)
procedure TITURegionDisplayTests.Test_EditQSOHasAMemberNumberAndAClubMemberBox;
var
   form: TfrmEditQSO;
begin
   BeginTest('Test_EditQSOHasAMemberNumberAndAClubMemberBox');
   form := TfrmEditQSO.Create(nil);
   try
      form.AssignReceivedCaptions;
      CheckEquals(SEditQSOMemberNumber, string(form.lblTenTen.Caption),
                  'the received number box is captioned Member number');
      CheckEquals(SEditQSORcvdIsClubMember, string(form.chkRcvdIsClubMember.Caption),
                  'the mark''s box is captioned from the catalogue');
      CheckTrue(form.edtTenTen.Parent = form.grpContestSpecific,
                'the member number is in the Contest Specific group');
      CheckTrue(form.lblTenTen.Parent = form.grpContestSpecific, 'and its label');
      CheckTrue(form.chkRcvdIsClubMember.Parent = form.grpContestSpecific,
                'the mark is in the Contest Specific group');
      CheckTrue(form.chkRcvdIsClubMember.Enabled,
                'an input, not a greyed indicator');
      CheckTrue(Assigned(form.chkRcvdIsClubMember.OnChange), 'a change arms Save');
      CheckTrue(Assigned(form.edtTenTen.OnChange), 'a member number change arms Save');
      CheckTrue((Abs(form.chkRcvdIsClubMember.Top - form.edtTenTen.Top) <= 8) and
                (Abs(form.edtITURegion.Top - form.edtTenTen.Top) <= 8),
                'the three share the group''s row');
      CheckTrue((form.edtTenTen.TabOrder < form.edtITURegion.TabOrder) and
                (form.edtITURegion.TabOrder < form.chkRcvdIsClubMember.TabOrder),
                'Tab reads the row left to right: member number, region, mark');
   finally
      form.Free;
   end;
end;

(* ISSUE 486 STEP 4: A BOX SHOWS ONLY WHERE THE QSO'S CONTEST STATES IT.
   ShowContestSpecificFor (what the load calls, with the QSO's own contest)
   sets every box's Visible BOTH WAYS -- the form is reused, so a box a CWT
   QSO showed must hide for a CQ WW QSO after it -- and hides the group when
   the contest states none. SpecificValueShown is what the save asks: a
   hidden box is never read back. *)
procedure TITURegionDisplayTests.Test_EditQSOShowsOnlyTheStatedBoxes;
var
   form: TfrmEditQSO;

   procedure Expect(const aWho: string; aMember, aClub, aRegion: boolean;
                    aParks: boolean = False);
   begin
      CheckEquals(Ord(aMember), Ord(form.edtTenTen.Visible), aWho + ': member number box');
      CheckEquals(Ord(aMember), Ord(form.lblTenTen.Visible), aWho + ': member number label');
      CheckEquals(Ord(aClub), Ord(form.chkRcvdIsClubMember.Visible), aWho + ': club member mark');
      CheckEquals(Ord(aRegion), Ord(form.edtITURegion.Visible), aWho + ': region box');
      CheckEquals(Ord(aRegion), Ord(form.lblITURegion.Visible), aWho + ': region label');
      CheckEquals(Ord(aParks), Ord(form.edtReceivedParks.Visible), aWho + ': parks box');
      CheckEquals(Ord(aParks), Ord(form.lblReceivedParks.Visible), aWho + ': parks label');
      CheckEquals(Ord(aParks), Ord(form.SpecificValueShown(csvParks)),
                  aWho + ': save reads the parks');
      CheckEquals(Ord(aMember or aClub or aRegion or aParks), Ord(form.grpContestSpecific.Visible),
                  aWho + ': the group shows only when a box does');
      CheckEquals(Ord(aMember), Ord(form.SpecificValueShown(csvMemberNumber)),
                  aWho + ': save reads the number');
      CheckEquals(Ord(aClub), Ord(form.SpecificValueShown(csvClubMember)),
                  aWho + ': save reads the mark');
      CheckEquals(Ord(aRegion), Ord(form.SpecificValueShown(csvITURegion)),
                  aWho + ': save reads the region');
   end;

begin
   BeginTest('Test_EditQSOShowsOnlyTheStatedBoxes');
   form := TfrmEditQSO.Create(nil);
   try
      form.ShowContestSpecificFor(ContestIdentity(CWOPS));
      Expect('CWOPS', True, False, False);
      form.ShowContestSpecificFor(ContestIdentity(CQWWCW));
      Expect('CQ WW after CWOPS', False, False, False);
      form.ShowContestSpecificFor(ContestIdentity(PCC));
      Expect('PCC', False, True, False);
      form.ShowContestSpecificFor(ContestIdentity(ARRL10));
      Expect('ARRL 10', False, False, True);
      form.ShowContestSpecificFor(ContestIdentity(TENTEN));
      Expect('TEN TEN', True, False, False);
      form.ShowContestSpecificFor(ContestIdentity(FOCMARATHON));
      Expect('FOC MARATHON', True, False, False);
      form.ShowContestSpecificFor(ContestIdentity(POTA));
      Expect('POTA', False, False, False, True);

      (* THE PARKS, AND THE QTH BOX THEY REPLACE (issue 399). *)
      form.edtQTHString.Text := 'US-0663';
      form.ShowReceivedParks('US-0663,US-1234');
      CheckEquals('US-0663,US-1234', form.edtReceivedParks.Text, 'every park is shown');
      CheckEquals('', form.edtQTHString.Text, 'and the QTH box is not a second place for one');
      CheckFalse(form.edtQTHString.Enabled, 'nor can be typed in');
      form.edtReceivedParks.Text := '';
      CheckTrue(form.edtQTHString.Enabled, 'no park: the QTH box is the QTH again');
      form.edtQTHString.Text := 'PA';
      form.ShowReceivedParks('');
      CheckEquals('PA', form.edtQTHString.Text, 'a hunter''s state stays where it was');
      form.ShowReceivedParks('US-0663');
      form.ShowContestSpecificFor(ContestIdentity(CQWWCW));
      form.ShowReceivedParks('');
      CheckTrue(form.edtQTHString.Enabled, 'another contest''s QSO on the same form can type its QTH');

      form.ShowContestSpecificFor(nil);
      Expect('no contest (nil)', False, False, False);
   finally
      form.Free;
   end;

   (* No form up: the save keeps every loaded value. *)
   CheckFalse(EditQSOShowsSpecificValue(csvMemberNumber), 'no form: the number is not read');
   CheckFalse(EditQSOShowsSpecificValue(csvClubMember), 'no form: the mark is not read');
   CheckFalse(EditQSOShowsSpecificValue(csvITURegion), 'no form: the region is not read');
   CheckEquals('', EditQSOReceivedParksText, 'no form: no parks');
end;

(* THE LOAD SHOWS THE MARK AND THE SAVE READS IT BACK, before the points:
   the PCC scores the mark (uContestPCC), so a save that read it after
   CalculateQSOPoints would score the old value. With no form up the read
   keeps the record's value. *)
procedure TITURegionDisplayTests.Test_EditQSOLoadsAndSavesTheClubMember;
var
   lines: TStringList;
   text: string;
   readAt, pointsAt: integer;
begin
   BeginTest('Test_EditQSOLoadsAndSavesTheClubMember');

   CheckTrue(EditQSOReadClubMember(True), 'no form: a member stays a member');
   CheckFalse(EditQSOReadClubMember(False), 'no form: no mark stays none');

   lines := TStringList.Create;
   try
      lines.LoadFromFile(AnsiString(ExpandFileName(ExtractFilePath(ParamStr(0)) +
         '..' + PathDelim + '..' + PathDelim + 'src' + PathDelim + 'uEditQSO.pas')));
      text := lines.Text;
   finally
      lines.Free;
   end;

   CheckTrue(Pos('EditQSOShowClubMember(EditableQSORXData.RcvdIsClubMember);', text) > 0,
             'the load shows the mark on every QSO');
   readAt := Pos('EditQSOReadClubMember(EditableQSORXData.RcvdIsClubMember);', text);
   pointsAt := Pos('CalculateQSOPoints(EditableQSORXData, MyFactsAsSaved);', text);
   CheckTrue(readAt > 0, 'the save reads the mark back');
   CheckTrue(pointsAt > 0, 'the save''s points are found');
   CheckTrue(readAt < pointsAt, 'and reads it before the points are worked out');
end;

(* THE MEM # COLUMN (issue 486, 2026-12-20): the received member number,
   ContestExchange.TenTenNum, in a column of its own beside FOC#. Its COLUMN
   WIDTH token is 'MEM#', the heading the operator reads is the catalogue's
   'Mem #', and it is not always shown: only a contest that states it shows it
   (CWOPS, FOC MARATHON, MCD-QSO-PARTY and TEN TEN, pinned by
   uTestLogColumnsStated against fixtures/log-columns-stated.txt). *)
procedure TITURegionDisplayTests.Test_TheMemberNumberColumn;
begin
   BeginTest('Test_TheMemberNumberColumn');
   CheckTrue(Succ(logColFOC) = logColMemberNumber, 'Mem # is the column after FOC#');
   CheckEquals('MEM#', ColumnCanonicalName[logColMemberNumber], 'its COLUMN WIDTH token');
   CheckEquals('FOC#', ColumnCanonicalName[logColFOC], 'FOC# keeps its token');
   CheckEquals('KIDS', ColumnCanonicalName[Succ(logColMemberNumber)], 'and KIDS follows, unshifted');
   CheckFalse(logColMemberNumber in LOG_COLUMNS_ALWAYS_SHOWN, 'Mem # is not shown by every contest');
   CheckEquals('Mem #', SLogColumnMemberNumber, 'the heading the operator reads');
end;

(* The text of the Mem # cell for a QSO holding aNumber, with the column on. *)
function MemberNumberCell(const aNumber: word): string;
var
   saved: TLogColumnsInfo;
   qso: ContestExchange;
   row: TLogRowText;
begin
   qso := RegionQSO(-1, 0);
   qso.Callsign := 'W1AW';
   qso.TenTenNum := aNumber;
   saved := ColumnsArray[logColMemberNumber];
   try
      ColumnsArray[logColMemberNumber].Enable := True;
      ColumnsArray[logColMemberNumber].pos := MEMBER_PROBE_POS;
      LogRowTextFor(qso, row);
      Result := row[logColMemberNumber];
   finally
      ColumnsArray[logColMemberNumber] := saved;
   end;
end;

(* THE CELL SHOWS THE NUMBER, and is blank for none: $FFFF, what every parser
   leaves, and 0, what an ADIF import of an empty TEN_TEN leaves (no club
   issues 0, and uContestBase's ADIF writer reads it as none too). *)
procedure TITURegionDisplayTests.Test_TheGridShowsTheMemberNumber;
begin
   BeginTest('Test_TheGridShowsTheMemberNumber');
   CheckEquals('1234', MemberNumberCell(1234), 'a member number is shown');
   CheckEquals('1', MemberNumberCell(1), 'the smallest is shown');
   CheckEquals('65534', MemberNumberCell(65534), 'the largest a Word holds is shown');
   CheckEquals('', MemberNumberCell($FFFF), '$FFFF is none: a blank cell');
   CheckEquals('', MemberNumberCell(0), '0 is none: a blank cell');
end;

procedure TITURegionDisplayTests.RunAllTests;
begin
   Test_TheRegionColumnFollowsQTH;
   Test_TheGridShowsTheRegionAndBlanksTheNumber;
   Test_TheRegionBoxRule;
   Test_EditQSOHasAContestSpecificRegionBox;
   Test_TheReceivedNumberTextRule;
   Test_ABlankNumberWithARegionIsNotRefused;
   Test_ARRL10TotalsRowSaysRegions;
   Test_EditQSOWritesEveryNumberBoxOnEveryLoad;
   Test_EditQSOHasAMemberNumberAndAClubMemberBox;
   Test_EditQSOShowsOnlyTheStatedBoxes;
   Test_EditQSOLoadsAndSavesTheClubMember;
   Test_TheMemberNumberColumn;
   Test_TheGridShowsTheMemberNumber;
end;

end.
