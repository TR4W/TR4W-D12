unit uTestEditQSOLayout;
{$I ..\..\src\tr4w.inc}

(*
  THE EDIT QSO WINDOW FITS WHAT ITS TEXT AND CONTROLS MEASURE (NY4I, macOS,
  2026-11-06).

  On cocoa the Band and Mode drop-downs showed "10" and "C" under their own
  arrows, the date picker ran into the Zone label, and "Frequency, Hz",
  "Number Sent" and "Number Rcvd" were clipped. TfrmEditQSO.FitLayout now lays
  the fields out from measured widths. These tests SHOW the real form off
  screen (uTestShowOffScreen), fill the drop-downs with the lists the load
  puts in them, lay it out and measure:

  - no two visible siblings overlap, on the form and inside the our-station
    group, and every control lies inside its parent;
  - no label is clipped: its caption, measured in its own font, fits its width;
  - each drop-down is at least its longest item plus the stated chrome
    allowance (DROPDOWN_CHROME_96), and holds that width as a
    Constraints.MinWidth, which is what survives cocoa's AutoSize;
  - the date picker, the check boxes and the buttons are at least as wide as
    their widget set prefers;
  - a second layout moves nothing (the form is reused on every open).

  AT THE DEFAULT FONT AND AT A LARGER ONE (14 pt, about 150% of the 9 pt
  Windows UI font), which is how a wider-font platform is simulated here.

  WHAT THIS CANNOT SAY, AND WHY. It runs on the Windows widget set. It cannot
  change the monitor's DPI, and it cannot see cocoa: Win32 reports no
  preferred width for a combo, so the drop-down assertion proves the width is
  set and HELD, not that an NSPopUpButton draws its text clear of its arrows
  at that width. That, and the real Mac fonts, are on docs/BENCH_QUEUE.md.

  AND THE LISTS ARE REPLACED ON EVERY OPEN (issue 237): a second and a third
  fill leave one row per band and per mode, each at its own enum ordinal.

  The bounds are printed (WriteLn) so a failure on another machine can be read
  without a debugger.
*)

interface

uses
   Controls, uEditQSOForm, uTR4WTestFramework;

type
   TEditQSOLayoutTests = class(TTestCase)
   private
      procedure CheckChildren(const aParent: TWinControl; const aWhere: string);
      procedure CheckFits(const aForm: TfrmEditQSO; const aWhere: string);
      procedure RunLayoutChecks(const aFontSize: integer; const aWhere: string);
   protected
      procedure Test_DefaultFont_Fits;
      procedure Test_LargerFont_Fits;
      procedure Test_Reopen_ListsAreReplacedNotAppended;
      procedure Test_OurStationShowsAndReadsBack;
      procedure Test_TheRecordingLineHasRoom;
   public
      procedure Test_TheDefaultButtonStandsWhereTheDesktopWantsIt;
      procedure RunAllTests; override;
   end;

implementation

uses
   uSearchBox,
   Classes, SysUtils, Types, Forms, StdCtrls, DateTimePicker, VC,
   uLCLFormHelpers, uTestShowOffScreen,
   uQsoMyFacts,        (* TQsoMyFacts -- the our-station group's values *)
   uContestBase,       (* TContestSpecificValue -- the Contest Specific boxes *)
   uContestRegistry;   (* ContestIdentity -- which values a contest uses *)

const
   (* The simulated wider-font platform. *)
   LARGER_FONT_SIZE = 14;

procedure InitWidgetSet;
begin
   if Application <> nil then
      begin
      Application.Initialize;
      end;
end;

function Bounds4(const aControl: TControl): string;
begin
   Result := Format('%s L%d T%d W%d H%d', [aControl.Name, aControl.Left, aControl.Top,
      aControl.Width, aControl.Height]);
end;

function PreferredWidthOf(const aControl: TControl): integer;
var
   h: integer;
begin
   Result := 0;
   h := 0;
   aControl.GetPreferredSize(Result, h, True, True);
end;

type
   (* THE LAYOUT RUNS IN OnShow, WHERE THE PROGRAM RUNS IT (HandleShow). A gtk2
      window parked off screen and resized AFTER it is shown never settles:
      its old and new sizes answer each other and ProcessMessages does not
      return. The Linux build of 2026-12-28 sat in this suite for an hour. *)
   TLayoutOnShow = class
      class procedure Fit(Sender: TObject);
   end;

class procedure TLayoutOnShow.Fit(Sender: TObject);
begin
   (Sender as TfrmEditQSO).FitLayout;
end;

(* The form as another open of it: hidden, laid out in OnShow, shown. *)
procedure OpenAgain(const aForm: TfrmEditQSO);
begin
   aForm.Hide;
   ShowOffScreen(aForm);
end;

(* The real form, shown off screen, with the load's drop-down lists in it.
   Its own OnShow would run the load against a log the test does not have and
   close the form, so only that handler's layout is kept. *)
function MakeForm(const aFontSize: integer): TfrmEditQSO;
begin
   Result := TfrmEditQSO.Create(nil);
   Result.OnShow := TLayoutOnShow.Fit;
   Result.OnClose := nil;
   Result.OnCloseQuery := nil;

   if aFontSize > 0 then
      begin
      Result.Font.Size := aFontSize;
      end;

   (* The routine the load calls on every open (issue 237). *)
   Result.FillBandAndModeLists;
   Result.cboBand.ItemIndex := 0;
   Result.cboMode.ItemIndex := 0;
   (* The member number's and the club mark's captions, as HandleShow sets
      them (issue 486): measured as shipped, not as the .lfm placeholder. *)
   Result.AssignReceivedCaptions;

   ShowOffScreen(Result);
end;

procedure TEditQSOLayoutTests.CheckChildren(const aParent: TWinControl;
                        const aWhere: string);
var
   i, j: integer;
   a, b: TControl;
   ra, rb, overlap: TRect;
begin
   for i := 0 to aParent.ControlCount - 1 do
      begin
      a := aParent.Controls[i];
      if not a.Visible then
         begin
         Continue;
         end;

      CheckTrue((a.Left >= 0) and (a.Top >= 0) and
                      (a.Left + a.Width <= aParent.ClientWidth) and
                      (a.Top + a.Height <= aParent.ClientHeight),
         aWhere + ': inside its parent (' + IntToStr(aParent.ClientWidth) + 'x' +
         IntToStr(aParent.ClientHeight) + '): ' + Bounds4(a));

      ra := a.BoundsRect;
      for j := i + 1 to aParent.ControlCount - 1 do
         begin
         b := aParent.Controls[j];
         if not b.Visible then
            begin
            Continue;
            end;
         rb := b.BoundsRect;
         CheckTrue(not IntersectRect(overlap, ra, rb),
            aWhere + ': no overlap: ' + Bounds4(a) + ' / ' + Bounds4(b));
         end;
      end;
end;

procedure TEditQSOLayoutTests.CheckFits(const aForm: TfrmEditQSO;
                    const aWhere: string);
var
   i: integer;
   c: TComponent;
   ctl: TControl;
   need: integer;
begin
   for i := 0 to aForm.ComponentCount - 1 do
      begin
      c := aForm.Components[i];
      if not (c is TControl) then
         begin
         Continue;
         end;
      ctl := TControl(c);
      if not ctl.Visible then
         begin
         Continue;
         end;

      if ctl is TLabel then
         begin
         need := TextWidthInFont(TLabel(ctl).Font, TLabel(ctl).Caption);
         CheckTrue(need <= ctl.Width,
            aWhere + ': label not clipped, text ' + IntToStr(need) + ' px: ' + Bounds4(ctl));
         end
      else if ctl is TSearchBox then
         begin
         need := WidestText(TSearchBox(ctl).Font, TSearchBox(ctl).Items) +
                 aForm.Scale96ToForm(DROPDOWN_CHROME_96);
         CheckTrue(ctl.Width >= need,
            aWhere + ': drop-down holds its longest item plus chrome, need ' +
            IntToStr(need) + ' px: ' + Bounds4(ctl));
         CheckTrue(ctl.Constraints.MinWidth >= need,
            aWhere + ': drop-down width is held as a MinWidth against AutoSize (' +
            IntToStr(ctl.Constraints.MinWidth) + '): ' + Bounds4(ctl));
         end
      else if (ctl is TCheckBox) or (ctl is TButton) or (ctl is TDateTimePicker) then
         begin
         need := PreferredWidthOf(ctl);
         CheckTrue(need <= ctl.Width,
            aWhere + ': as wide as its widget set prefers, ' + IntToStr(need) + ' px: ' +
            Bounds4(ctl));
         end;
      end;
end;

function Snapshot(const aForm: TfrmEditQSO): string;
var
   i: integer;
begin
   Result := Format('form %dx%d', [aForm.ClientWidth, aForm.ClientHeight]);
   for i := 0 to aForm.ComponentCount - 1 do
      begin
      if aForm.Components[i] is TControl then
         begin
         Result := Result + '; ' + Bounds4(TControl(aForm.Components[i]));
         end;
      end;
end;

(* ISSUE 486 STEP 4: the Contest Specific group holds only the boxes the
   QSO's contest states, packed from the left, and is hidden when it states
   none. Each case is laid out on the SAME reused form, in this order, so a
   box that moves cell or hides between loads is checked too. *)
const
   SPECIFIC_CASE_COUNT = 7;

procedure ShowSpecificCase(const aForm: TfrmEditQSO; const aCase: integer;
                           out aName: string);
begin
   case aCase of
      0:
         begin
         aName := 'every box';
         aForm.ShowContestSpecificValues([Low(TContestSpecificValue)..High(TContestSpecificValue)]);
         end;
      1:
         begin
         aName := 'CWOPS (member number)';
         aForm.ShowContestSpecificFor(ContestIdentity(CWOPS));
         end;
      2:
         begin
         aName := 'PCC (club mark)';
         aForm.ShowContestSpecificFor(ContestIdentity(PCC));
         end;
      3:
         begin
         aName := 'ARRL 10 (region)';
         aForm.ShowContestSpecificFor(ContestIdentity(ARRL10));
         end;
      4:
         begin
         aName := 'CQ WW (none)';
         aForm.ShowContestSpecificFor(ContestIdentity(CQWWCW));
         end;
      5:
         begin
         aName := 'POTA (parks)';
         aForm.ShowContestSpecificFor(ContestIdentity(POTA));
         end;
      else
         begin
         aName := 'no contest (nil)';
         aForm.ShowContestSpecificFor(nil);
         end;
   end;
end;

(* The bottom of the lowest field on the form itself: not a group, not a button. *)
function LowestField(const aForm: TfrmEditQSO): integer;
var
   i: integer;
   c: TControl;
begin
   Result := 0;
   for i := 0 to aForm.ControlCount - 1 do
      begin
      c := aForm.Controls[i];
      if c.Visible and (not (c is TCustomGroupBox)) and (not (c is TButton)) and
         (c.Top + c.Height > Result) then
         begin
         Result := c.Top + c.Height;
         end;
      end;
end;

procedure TEditQSOLayoutTests.RunLayoutChecks(const aFontSize: integer;
                          const aWhere: string);
var
   form: TfrmEditQSO;
   first: string;
   where: string;
   caseName: string;
   k: integer;
begin
   form := MakeForm(aFontSize);
   try
      for k := 0 to SPECIFIC_CASE_COUNT - 1 do
         begin
         ShowSpecificCase(form, k, caseName);
         OpenAgain(form);
         where := aWhere + ', ' + caseName;

         WriteLn('  [EditQSO] ', where, ': client ', form.ClientWidth, 'x',
            form.ClientHeight, '  ', Bounds4(form.lblFrequency), '  ',
            Bounds4(form.cboBand), '  ', Bounds4(form.dtpDateTime), '  ',
            Bounds4(form.lblZone), '  ', Bounds4(form.btnCancel), '  ',
            Bounds4(form.grpContestSpecific), '  ', Bounds4(form.grpMyStation));

         CheckChildren(form, where + ' form');
         CheckChildren(form.grpMyStation, where + ' our-station group');
         CheckChildren(form.grpContestSpecific, where + ' contest-specific group');
         CheckFits(form, where);

         (* No stated box: no group, and the our-station group sits right
            under the fields; otherwise the group sits above it. *)
         if form.grpContestSpecific.Visible then
            begin
            CheckTrue(form.grpContestSpecific.Top + form.grpContestSpecific.Height <=
                      form.grpMyStation.Top,
                      where + ': the Contest Specific group sits above our station');
            end
         else
            begin
            CheckTrue(form.grpMyStation.Top <= LowestField(form) + form.Scale96ToForm(16),
                      where + ': with no group, our station hangs from the fields');
            end;
         CheckTrue(form.btnSave.Top >= form.grpMyStation.Top + form.grpMyStation.Height,
            where + ': the buttons are under both groups');

         (* The dialog is the problem's subject, so its buttons must be there. *)
         CheckTrue(form.btnSave.Visible and form.btnCancel.Visible,
            where + ': Save and Cancel are shown');

         first := Snapshot(form);
         form.FitLayout;
         Application.ProcessMessages;
         CheckEquals(first, Snapshot(form),
            where + ': a second layout moves nothing');
         end;
   finally
      form.Free;
   end;
end;

procedure TEditQSOLayoutTests.Test_DefaultFont_Fits;
begin
   InitWidgetSet;
   BeginTest('EditQSO layout: at the default font nothing overlaps, clips or hides an arrow');
   RunLayoutChecks(0, 'default font');
end;

procedure TEditQSOLayoutTests.Test_LargerFont_Fits;
begin
   InitWidgetSet;
   BeginTest('EditQSO layout: at a larger font (a wider-font platform) the form grows to fit');
   RunLayoutChecks(LARGER_FONT_SIZE, 'font ' + IntToStr(LARGER_FONT_SIZE) + ' pt');
end;

(* ISSUE 237: the form is hidden on close and reused, and the load appended a
   full copy of each list on every open. This drives the routine the load
   calls (EditQSOFillBandAndModeLists -> FillBandAndModeLists) for a second
   and a third open on one form. The load itself needs a contest log to read,
   which a unit test does not have, so it is not driven end to end. *)
procedure TEditQSOLayoutTests.Test_Reopen_ListsAreReplacedNotAppended;
var
   form: TfrmEditQSO;
   open: integer;
   bt: BandType;
   m: ExtendedModeType;
   where: string;
begin
   InitWidgetSet;
   BeginTest('EditQSO lists (issue 237): a reopened form holds each band and mode once, at its own ordinal');
   form := MakeForm(0);
   try
      for open := 2 to 3 do
         begin
         form.FillBandAndModeLists;
         Application.ProcessMessages;
         where := 'open ' + IntToStr(open);

         CheckEquals(Ord(High(BandType)) - Ord(Low(BandType)) + 1,
            form.cboBand.Items.Count, where + ': one item per band');
         CheckEquals(Ord(High(ExtendedModeType)) - Ord(Low(ExtendedModeType)) + 1,
            form.cboMode.Items.Count, where + ': one item per extended mode');

         (* Save reads BandType(ItemIndex) and ExtendedModeType(ItemIndex): the
            row at each ordinal must be that value, and the last row must be
            the last value -- never one past it. *)
         for bt := Low(BandType) to High(BandType) do
            begin
            CheckEquals(UTF8Encode(BandStringsArrayWithOutSpaces[bt]),
               form.cboBand.Items[Ord(bt)], where + ': band row ' + IntToStr(Ord(bt)));
            end;
         for m := Low(ExtendedModeType) to High(ExtendedModeType) do
            begin
            CheckEquals(UTF8Encode(ExtendedModeStringArray[m]),
               form.cboMode.Items[Ord(m)], where + ': mode row ' + IntToStr(Ord(m)));
            end;

         form.cboBand.ItemIndex := form.cboBand.Items.Count - 1;
         form.cboMode.ItemIndex := form.cboMode.Items.Count - 1;
         CheckTrue(form.cboBand.ItemIndex <= Ord(High(BandType)),
            where + ': the last band row reads back as a BandType');
         CheckTrue(form.cboMode.ItemIndex <= Ord(High(ExtendedModeType)),
            where + ': the last mode row reads back as an ExtendedModeType');
         end;
   finally
      form.Free;
   end;
end;

(* SCHEMA 9 PHASE 2: the six values the QSO sent beside its grid. Shown for
   every contest, editable where the QSO's contest uses them, a Cyrillic name
   kept byte for byte through the box -- and a greyed box is never read back,
   so an untouched save cannot erase what it holds. *)
procedure TEditQSOLayoutTests.Test_OurStationShowsAndReadsBack;
const
   (* "Ivan", as UTF-16 code points, so this file stays ASCII. *)
   CYRILLIC_NAME = #$0418#$0432#$0430#$043D;
var
   form: TfrmEditQSO;
   facts, back: TQsoMyFacts;
begin
   InitWidgetSet;
   BeginTest('EditQSO our station: the schema-9 values show, edit where used, and read back');
   facts := NotCapturedMyFacts;
   facts.Source := mfsLogged;
   facts.Prec := 'B';
   facts.Check := '07';
   facts.Name := UTF8Encode(CYRILLIC_NAME);
   facts.FdClass := '2A';

   form := MakeForm(0);
   try
      form.ShowMyFactsFor(ContestIdentity(ARRLSSCW), facts);
      CheckTrue(form.edtMyPrec.Enabled and form.edtMyCheck.Enabled,
                'Sweepstakes: precedence and check are editable');
      CheckFalse(form.edtMyName.Enabled or form.edtMyFdClass.Enabled,
                 'its name and class are shown greyed');
      CheckEquals('B', form.edtMyPrec.Text, 'the row''s precedence is shown');
      back := form.ReadMyFacts(facts);
      CheckFalse(MyFactsValuesDiffer(back, facts), 'untouched reads back unchanged');

      form.edtMyPrec.Text := 'A';
      form.edtMyName.Text := '';   (* a greyed box is not read *)
      back := form.ReadMyFacts(facts);
      CheckEquals('A', string(back.Prec), 'the typed precedence');
      CheckTrue(back.Name = facts.Name, 'the greyed name is the row''s, not the box''s');

      form.ShowMyFactsFor(ContestIdentity(NAQSOCW), facts);
      CheckTrue(form.edtMyName.Enabled, 'NAQP: the name is editable');
      CheckFalse(form.edtMyPrec.Enabled, 'and the precedence greyed, both ways on a reload');
      back := form.ReadMyFacts(facts);
      CheckTrue(back.Name = facts.Name, 'a Cyrillic name round-trips byte for byte');
      CheckEquals(CYRILLIC_NAME, UTF8Decode(back.Name), 'and decodes to the name');
   finally
      form.Free;
   end;
end;

(* PLAY RECORDING (issue 575): what came of it is said under the buttons, and the
   window grows for it once. *)
procedure TEditQSOLayoutTests.Test_TheRecordingLineHasRoom;
var
   form: TfrmEditQSO;
   before, after: integer;
begin
   InitWidgetSet;
   BeginTest('EditQSO layout: the line about the recording has room under the buttons');
   form := MakeForm(0);
   try
      (* Hidden: the line keeps the window inside the work area, and that would
         bring this one on screen. *)
      form.Hide;
      CheckFalse(form.lblRecording.Visible, 'no line until there is something to say');
      before := form.ClientHeight;

      form.SayRecording('Asking qsorder for the recording of W1AW...');
      CheckTrue(form.lblRecording.Visible, 'the line is shown');
      after := form.ClientHeight;
      CheckTrue(after > before, 'the window grew for it');
      (* A screen lower than the window cuts the line off: the build machine has
         1024 x 768, and that is the most it can show. *)
      if form.btnCancel.Top + form.btnCancel.Height + form.Scale96ToForm(120) <
         Screen.WorkAreaHeight then
         begin
         CheckChildren(form, 'with the line');
         end;

      form.SayRecording('Playing the recording of W1AW.');
      CheckEquals('Playing the recording of W1AW.', form.lblRecording.Caption, 'the newest words');
      CheckEquals(after, form.ClientHeight, 'and it does not grow again');
   finally
      form.Free;
   end;
end;

procedure TEditQSOLayoutTests.Test_TheDefaultButtonStandsWhereTheDesktopWantsIt;
var
   form: TfrmEditQSO;
   wasLast: boolean;
begin
   InitWidgetSet;
   wasLast := DefaultButtonGoesLast;
   form := MakeForm(0);
   try
      DefaultButtonGoesLast := False;
      OpenAgain(form);
      CheckTrue(form.btnSave.Left + form.btnSave.Width <= form.btnCancel.Left,
                'Windows: Save, then Cancel');
      CheckTrue(form.btnSave.TabOrder < form.btnCancel.TabOrder, 'Windows: and by Tab');
      DefaultButtonGoesLast := True;
      OpenAgain(form);
      CheckTrue(form.btnCancel.Left + form.btnCancel.Width <= form.btnSave.Left,
                'macOS and GTK: Cancel, then Save');
      CheckTrue(form.btnCancel.TabOrder < form.btnSave.TabOrder, 'and by Tab');
   finally
      DefaultButtonGoesLast := wasLast;
      form.Hide;
      form.Free;
   end;
end;

procedure TEditQSOLayoutTests.RunAllTests;
begin
   Test_TheDefaultButtonStandsWhereTheDesktopWantsIt;
   Test_DefaultFont_Fits;
   Test_LargerFont_Fits;
   Test_Reopen_ListsAreReplacedNotAppended;
   Test_OurStationShowsAndReadsBack;
   Test_TheRecordingLineHasRoom;
end;

end.
