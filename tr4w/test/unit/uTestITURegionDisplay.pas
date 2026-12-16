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
      a region, anything else refused.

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
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   uAppStrings,         (* first, so every unit below wins a shared name *)
   SysUtils,
   StdCtrls,            (* TEdit, TLabel *)
   VC,
   MainUnit,            (* LogRowTextFor -- the log grid's row text *)
   uEditQSOForm;        (* TfrmEditQSO, EditedITURegion *)

const
   (* Log grid positions no real column uses, so each cell under test is
      read back from exactly one place. *)
   REGION_PROBE_POS = 250;
   NUMBER_PROBE_POS = 251;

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

procedure TITURegionDisplayTests.RunAllTests;
begin
   Test_TheRegionColumnFollowsQTH;
   Test_TheGridShowsTheRegionAndBlanksTheNumber;
   Test_TheRegionBoxRule;
   Test_EditQSOHasAContestSpecificRegionBox;
end;

end.
