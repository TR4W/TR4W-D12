{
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
 Public License along with TR4W in GPL_License.TXT.
 If not, ref: http://www.gnu.org/licenses/gpl-3.0.txt
}
unit uEditQSOForm;
{$I ..\..\tr4w.inc}

{
  THE EDIT QSO DIALOG, AS AN LCL FORM.  Phase 5 -- the densest form in TR4W,
  69 controls, and the only converted dialog that WRITES TO THE CONTEST LOG.

  THE .lfm WAS GENERATED, NOT TRANSCRIBED. Dialog 46 is one of only three that
  really have a resource template, and the template that SHIPS is the authority
  -- not res\Tr4w.rc, which is not a build input and is two features behind
  (see test\ui\Export-DialogTemplate.ps1, which measured that rather than
  assuming it). Every position, size, style bit and caption below came out of
  tr4w_eng.RES by machine, at the dialog manager's own conversion: x * 6/4 and
  y * 13/8 for MS Sans Serif 8. Nothing here was placed by eye.

  THE SAVE PATH WAS NOT REWRITTEN, AND THAT IS THE POINT (NY4I, approved).
  SaveQSOToEditableLog is ~340 lines that read the dialog and write the binary
  log. Rewriting it against named controls would be better code and a worse
  risk: a silent field mix-up there corrupts a contest log, and the log format
  is changing anyway when contest.sqlite lands. So the ids stay, and this unit
  supplies EditQSOGetText / GetInt / GetCheck against the SAME numbers the
  Win32 dialog used. The save function changed only its accessor calls, so it
  still diffs line for line.

  ALL 69 IDS ARE IN ONE TABLE, EDITQSO_FIELDS, and that table is the single
  point of coupling between an id and a control. Build\Lint-EditQSOTemplate.ps1
  checks it against the resource in three directions -- template, table, .lfm --
  so a dropped control or a typo'd id fails the build instead of quietly
  reading the wrong box.

  THE STYLE BITS ENCODE AN INVARIANT NOBODY WROTE DOWN. Of the ten check boxes,
  exactly three are BS_AUTOCHECKBOX -- S&P (125), Deleted (132) and X-QSO (170)
  -- and exactly those three are read back by the save path. The other seven
  (the four mult flags, Name Sent, Inhibit Mults, Dupe) are BS_CHECKBOX, which
  Windows does NOT toggle on click, and the save path never reads them. They
  are indicators, not inputs.

  That distinction is invisible in the LCL, where every TCheckBox toggles. So
  the seven carry Enabled = False. Without it an operator could tick "DX Mult",
  see it stick, and have it silently revert on reopen -- the UI lying about a
  scoring flag. Greyed is a visual change from the Win32 dialog and it is a
  deliberate one; the alternative was a control that accepts input it discards.
  An eleventh box, the club member's mark (chkRcvdIsClubMember, issue 486), is
  an INPUT: it has no id and is shown and read back by name.

  THE RST FIELDS REFUSE A MINUS SIGN, AND THAT STAYS -- with a reason now.
  Both are ES_NUMBER in the template while the code writes them with
  tSetDlgItemIntSigned, and someone left a comment in WM_INITDIALOG saying the
  field ought not to be numeric "so the user can enter a negative". It is
  reproduced as-is (NumbersOnly = True).

  NOT because it does not matter -- NY4I confirms it has been a real nuisance --
  but because widening RST is the WRONG FIX. A negative "RST" is a WSJT-X signal
  report in dB, which is not a readability-strength-tone value at all; cramming
  it into the RST field overloads one column with two different measurements and
  leaves neither well defined. The right shape is a RECEIVED SNR and a SENT SNR
  of their own, populated from WSJT-X. That is a log SCHEMA change, so it belongs
  to contest.sqlite and not to a dialog conversion (NY4I, 2026-08-19).

  So: do not "fix" this by dropping NumbersOnly. It would let an operator type a
  dB figure into a field that means something else, into a log format that is
  about to be replaced.
}

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls, ExtCtrls, DateTimePicker,
  uSearchBox,         (* TSearchBox -- the band and the mode *)
  LCLType,
  Menus,         // TPopupMenu -- Operator's "Change in all records..."
  uTR4WStrings,
  uQsoMyFacts,   // TQsoMyFacts -- our station as recorded for the QSO
  uExternalDelivery,  // TDeliveryStatusList -- the deliveries btnDeliveries shows
  uEditedExchange,    // TExchangeFields -- the boxes the exchange fills (issue 580)
  uContestBase;  // TContestBase -- ShowZoneBoxFor asks the QSO's contest (issue 298)

type
  TfrmEditQSO = class(TForm)
    lblCallsign, lblCountryName, lblRadio, lblBand, lblDX, lblMode,
      lblDomestic, lblFrequency, lblPrefix, lblDate, lblZone, lblName,
      lblComputerID, lblQTH, lblQSOPoints, lblPostalCode, lblAge, lblPower,
      lblChapter, lblPrecedence, lblCheck, lblPrefecture, lblClass, lblTenTen,
      lblNumberSent, lblRSTSent, lblNumberRcvd, lblRSTReceived,
      lblOperator: TLabel;

    edtCallsign, edtDXQTH, edtDomMultQTH, edtFrequency, edtPrefix, edtZone,
      edtName, edtComputerID, edtQTHString, edtQSOPoints, edtPostalCode,
      edtAge, edtPower, edtChapter, edtPrecedence, edtCheck, edtPrefecture,
      edtClass, edtTenTen, edtNumberSent, edtRSTSent, edtNumberReceived,
      edtRSTReceived, edtOperator: TEdit;

    cboBand, cboMode: TSearchBox;

    chkDXMult, chkDomesticMult, chkPrefixMult, chkZoneMult, chkNameSent,
      chkInhibitMults, chkDupe, chkDeleted, chkSAP, chkXQSO: TCheckBox;

    // THE CLUB MEMBER'S MARK THE WORKED STATION SENT (log schema 17,
    // ContestExchange.RcvdIsClubMember; the PCC's M or /M; issue 486). In the
    // Contest Specific group (grpContestSpecific, below), shown only where the
    // QSO's contest states it. An INPUT, read back by the save. NOT in
    // EDITQSO_FIELDS: read and written BY NAME, through EditQSOShowClubMember /
    // EditQSOReadClubMember.
    chkRcvdIsClubMember: TCheckBox;

    dtpDateTime: TDateTimePicker;

    // OUR STATION AS RECORDED FOR THIS QSO -- log schema 3 (NY4I, ruling B).
    // NOT in EDITQSO_FIELDS: these are read and written BY NAME, through
    // EditQSOShowMyFacts / EditQSOReadMyFacts, which is how a new control on
    // this form is written. The id table is the Win32 save path's, and these
    // never had an id.
    grpMyStation: TGroupBox;
    lblMyCall, lblMyGrid, lblMyState, lblMyCounty, lblMySection, lblMyPark,
      lblMyCQZone, lblMyITUZone: TLabel;
    edtMyCall, edtMyGrid, edtMyState, edtMyCounty, edtMySection, edtMyPark,
      edtMyCQZone, edtMyITUZone: TEdit;
    // THE LICENCE YEAR THIS QSO SENT (qso.year_sent, issue 300) -- by name, as
    // the rest of the group: EditQSOShowSentYear / EditQSOSentYearText. Enabled
    // only in a contest that sends a year; the text is the contest's (two or
    // four digits, or a count), and uContestBase.ApplyEditedSentYear reads it.
    lblMyYearSent: TLabel;
    edtMyYearSent: TEdit;
    // THE REST OF WHAT THE QSO SENT OF OUR STATION -- log schema 9 (phase 2,
    // 2026-11-17). By name, through ShowMyFactsFor / ReadMyFacts. Each is
    // enabled only where the QSO's contest uses it
    // (uContestBase.ContestUsesStationFact), as Year sent is; a greyed box
    // still SHOWS the row's value and is never read back.
    lblMyCheck, lblMyPrec, lblMyFdClass, lblMyName, lblMyPostalCode,
      lblMyFocNumber: TLabel;
    edtMyCheck, edtMyPrec, edtMyFdClass, edtMyName, edtMyPostalCode,
      edtMyFocNumber: TEdit;
    // SCHEMA 14 (the ALL JA, 2026-11-23): fixed boxes, the same rule as the
    // schema-9 six. The grid redesign of this group is a later change.
    lblMyPrefecture, lblMyPowerClass: TLabel;
    edtMyPrefecture, edtMyPowerClass: TEdit;
    // SCHEMA 15 (2026-12-10): the club member number, the same rule.
    lblMyMemberNo: TLabel;
    edtMyMemberNo: TEdit;

    // THE CONTEST-SPECIFIC VALUES OF THE QSO (2026-12-16, NY4I: "a frame of
    // the edit QSO dialog titled Contest Specific"). Each is a value that
    // belongs to one contest's exchange and has no box above; a new one is a
    // label and a box in this group, a member of uContestBase's
    // TContestSpecificValue, and a cell in FitLayout's grid for it.
    // Read and written BY NAME, as the our-station group is.
    //
    // A BOX IS SHOWN ONLY WHERE THE QSO'S OWN CONTEST STATES IT (issue 486,
    // NY4I's reading (a), 2026-12-20: TContestBase.ContestSpecificValues);
    // the group is hidden when it states none. Set both ways on every load
    // (ShowContestSpecificFor); a hidden box is never read back.
    //   Member number (lblTenTen / edtTenTen, names kept for the id table
    //   and the translator): ContestExchange.TenTenNum, rcvd_member_no.
    //   Region: the ITU region a maritime mobile sends in ARRL 10 Meter
    //   (ContestExchange.RcvdITURegion; '' is 0, none).
    //   Club member: chkRcvdIsClubMember, above.
    //   Parks worked: a POTA contact's parks, all of them, comma-separated
    //   (uReceivedParks; issue 399), in a row of its own as wide as the
    //   group. The QTH box above holds ten characters, which is one park, so
    //   it is emptied and greyed while this box has text (ParksChanged).
    grpContestSpecific: TGroupBox;
    lblITURegion: TLabel;
    edtITURegion: TEdit;
    lblReceivedParks: TLabel;
    edtReceivedParks: TEdit;

    // THE WORKED STATION'S STATE OR PROVINCE, under QTH (NY4I, 2026-12-26: it
    // is general, not contest specific). Typed only where the contest says so
    // (TContestBase.EditsWorkedState), gray elsewhere. The Domestic box shows
    // the multiplier TR4W made of it and is never typed in.
    lblWorkedState: TLabel;
    edtWorkedState: TEdit;

    // THE EXCHANGE AS COPIED, under the call (issue 580): the one place to
    // correct what was copied. Leaving the box has the contest read it and the
    // boxes it fills show the result; those are gray. A text the contest
    // cannot read changes nothing, and lblExchangeRefused says why.
    lblReceivedExchange: TLabel;
    edtReceivedExchange: TEdit;
    lblExchangeRefused: TLabel;

    // ITS ARRL SECTION, under the state (NY4I, 2026-12-26: "common enough
    // across contests to get its own field"). Shown, not typed in, until the
    // section has a log column of its own (issue 382); the QTH box is where it
    // is corrected.
    lblWorkedSection: TLabel;
    edtWorkedSection: TEdit;

    // WHERE EACH EXTERNAL LOGGER STANDS WITH THIS QSO -- a button, shown only
    // when the QSO has a delivery row (EditQSOShowDeliveries), that opens the
    // read-only uDeliveryStatusForm. A button raises no OnChange, so it can
    // never enable Save, which is this dialog's dirty flag.
    btnDeliveries: TButton;

    btnPlayQso: TButton;
    btnPlayRecording: TButton;
    lblRecording: TLabel;   (* what came of it; shown only when there is something *)
    btnSave, btnCancel: TButton;

    // OPERATOR'S RIGHT-CLICK (plan 2.5, ruling Q9): "Change in all records..."
    // opens the contest values window on its Operator row. This menu REPLACES
    // the box's native cut/copy/paste menu -- a control has one PopupMenu, and
    // the LCL offers no way to add to the widget set's own.
    pmOperator: TPopupMenu;
    miChangeOperatorAll: TMenuItem;

    procedure HandleShow(Sender: TObject);
    procedure miChangeOperatorAllClick(Sender: TObject);
    procedure HandleClose(Sender: TObject; var Action: TCloseAction);
    procedure HandleCloseQuery(Sender: TObject; var CanClose: boolean);
    function  ConfirmSave: boolean;
    procedure FieldChanged(Sender: TObject);
    procedure ParksChanged(Sender: TObject);
    procedure ReceivedExchangeLeft(Sender: TObject);
    procedure CallsignChanged(Sender: TObject);
    procedure btnSaveClick(Sender: TObject);
    procedure btnCancelClick(Sender: TObject);
    procedure btnDeliveriesClick(Sender: TObject);
    procedure btnPlayQsoClick(Sender: TObject);
    procedure btnPlayRecordingClick(Sender: TObject);
    procedure SayRecording(const aText: UnicodeString);
  public
    (* LAY THE FIELDS OUT FROM WHAT THE TEXT AND THE CONTROLS MEASURE -- see
       "THE LAYOUT IS MEASURED" in the implementation. Idempotent: every
       position is computed from scratch, so calling it on every show (the
       form is hidden and reused) moves nothing that already fits. Public for
       the layout test, which calls it on a form shown off screen. *)
    procedure FitLayout;
    (* The form's height follows its last control, the our-station group. *)
    procedure FitHeightToContent;
    (* THE BAND AND MODE LISTS, REPLACED -- never appended to (issue 237). The
       load calls this on every open, through EditQSOFillBandAndModeLists. *)
    procedure FillBandAndModeLists;
    (* THE ZONE BOX AS aContest READS IT -- issue 298, stage 3. A contest that
       states a received year (TContestBase.ReceivedYearKind) keeps the year
       there: the label is its ZoneColumnHeading ('Year') and the box takes as
       many digits as the kind has (uContestBase.ReceivedYearDigits: 2, or 4
       for a four-digit year). Any other contest, or nil, gets the designed
       label and length back -- the form is created once and reused, so both
       directions are set on every load. Public for the test, which calls it
       on a form it built and never showed. *)
    procedure ShowZoneBoxFor(aContest: TContestBase);
    (* OUR STATION AS RECORDED FOR THE QSO, shown -- the group's caption says
       where the values came from; the six schema-9 boxes are enabled where
       aContest uses them (nil: none). Set both ways on every load: the form
       is reused. Public for the test, as ShowZoneBoxFor. *)
    procedure ShowMyFactsFor(aContest: TContestBase; const aFacts: TQsoMyFacts);
    (* aShown with the typed values in place of the shown ones. A DISABLED box
       is not read: its value stays aShown's, so a greyed box can never turn
       an untouched save into an erase. *)
    function ReadMyFacts(const aShown: TQsoMyFacts): TQsoMyFacts;
    (* THE RECEIVED-SIDE CAPTIONS FROM THE CATALOGUE (issue 486): the member
       number box and the club member's mark. The .lfm text is a placeholder.
       Called by HandleShow before FitLayout, which measures them; public for
       the test, which calls it on a form it built and never showed. *)
    procedure AssignReceivedCaptions;
    (* THE CONTEST SPECIFIC BOXES aValues NAMES, shown; every other one
       hidden, and the group hidden when aValues is empty (issue 486). Both
       ways, every load: the form is reused. Public for the tests, which
       drive each set on a form shown off screen. *)
    procedure ShowContestSpecificValues(const aValues: TContestSpecificValues);
    (* The same, for what aContest states (ContestShowsSpecificValue; nil
       shows none). The load passes the QSO's OWN contest. *)
    procedure ShowContestSpecificFor(aContest: TContestBase); overload;
    (* And aHeld, what the QSO holds (SpecificValuesHeld; issue 571): a
       value in the log is never hidden. *)
    procedure ShowContestSpecificFor(aContest: TContestBase; const aHeld: TContestSpecificValues); overload;
    (* IS aValue's BOX SHOWN? -- the box's own Visible flag, which
       ShowContestSpecificValues sets. The save asks it: a hidden box is
       never read back. *)
    function SpecificValueShown(const aValue: TContestSpecificValue): boolean;
    (* THE PARKS WORKED, shown, and the QTH box emptied and greyed beside
       them; '' empties the box and gives the QTH box back. Every load. *)
    procedure ShowReceivedParks(const aParks: string);
    (* The boxes aGiven names are gray, the rest may be typed in. *)
    procedure GrayExchangeFields(const aGiven: TExchangeFields);
  private
    FGivenByExchange: TExchangeFields;
    FWorkedStateIsTyped: boolean;    (* the contest lets it be typed *)
    (* The .lfm's label (as translated) and length of the zone box, taken the
       first time ShowZoneBoxFor runs, before anything changed them. *)
    FZoneDesignCaptured: boolean;
    FZoneDesignCaption: TCaption;
    FZoneDesignMaxLength: integer;
    (* The loaded QSO's deliveries, for btnDeliveries -- replaced on every
       load (EditQSOShowDeliveries), because the form is reused. *)
    FDeliveries: TDeliveryStatusList;
  end;

(* The room a drop-down's chrome takes beside its text is
   uLCLFormHelpers.DROPDOWN_CHROME_96, lifted from here when the External
   logger editor became its second user (issue 232). *)

type
  // One row per control in dialog 46. The Id is the Win32 control id the save
  // path still speaks; the Name is the component in the .lfm.
  TEditQSOField = record
     Id:   integer;
     Name: string;
  end;

const
  EDITQSO_FIELDS: array[0..67] of TEditQSOField = (
     (Id: 101; Name: 'lblBand'),
     (Id: 102; Name: 'lblCallsign'),
     (Id: 103; Name: 'lblComputerID'),
     (Id: 104; Name: 'lblDate'),
     (Id: 106; Name: 'edtFrequency'),
     (Id: 107; Name: 'lblMode'),
     (Id: 108; Name: 'edtRSTReceived'),
     (Id: 109; Name: 'lblNumberSent'),
     (Id: 110; Name: 'lblQSOPoints'),
     (Id: 111; Name: 'lblRSTSent'),
     (Id: 112; Name: 'cboBand'),
     (Id: 113; Name: 'cboMode'),
     (Id: 114; Name: 'lblRadio'),
     (Id: 115; Name: 'lblCountryName'),
     (Id: 116; Name: 'edtNumberSent'),
     (Id: 117; Name: 'edtComputerID'),
     (Id: 118; Name: 'edtCallsign'),
     (Id: 119; Name: 'edtRSTSent'),
     (Id: 120; Name: 'edtTenTen'),
     (Id: 121; Name: 'edtPrefecture'),
     (Id: 122; Name: 'edtQSOPoints'),
     (Id: 123; Name: 'btnSave'),
     (Id: 124; Name: 'btnCancel'),
     (Id: 125; Name: 'chkSAP'),
     (Id: 126; Name: 'chkZoneMult'),
     (Id: 127; Name: 'chkPrefixMult'),
     (Id: 128; Name: 'chkNameSent'),
     (Id: 129; Name: 'chkDomesticMult'),
     (Id: 130; Name: 'chkDupe'),
     (Id: 132; Name: 'chkDeleted'),
     (Id: 133; Name: 'edtClass'),
     (Id: 134; Name: 'lblAge'),
     (Id: 135; Name: 'lblCheck'),
     (Id: 136; Name: 'edtAge'),
     (Id: 137; Name: 'lblClass'),
     (Id: 138; Name: 'edtChapter'),
     (Id: 139; Name: 'lblNumberRcvd'),
     (Id: 140; Name: 'lblChapter'),
     (Id: 141; Name: 'edtCheck'),
     (Id: 142; Name: 'edtPrecedence'),
     (Id: 143; Name: 'chkInhibitMults'),
     (Id: 144; Name: 'edtPower'),
     (Id: 145; Name: 'lblFrequency'),
     (Id: 146; Name: 'edtNumberReceived'),
     (Id: 147; Name: 'lblDomestic'),
     (Id: 148; Name: 'edtDXQTH'),
     (Id: 149; Name: 'lblPrefix'),
     (Id: 150; Name: 'edtDomMultQTH'),
     (Id: 151; Name: 'lblZone'),
     (Id: 152; Name: 'edtPrefix'),
     (Id: 153; Name: 'lblName'),
     (Id: 154; Name: 'edtZone'),
     (Id: 155; Name: 'lblQTH'),
     (Id: 156; Name: 'chkDXMult'),
     (Id: 157; Name: 'lblDX'),
     (Id: 158; Name: 'edtName'),
     (Id: 159; Name: 'lblPostalCode'),
     (Id: 160; Name: 'edtQTHString'),
     (Id: 161; Name: 'lblPower'),
     (Id: 162; Name: 'edtPostalCode'),
     (Id: 163; Name: 'lblPrecedence'),
     (Id: 164; Name: 'lblPrefecture'),
     (Id: 165; Name: 'lblTenTen'),
     (Id: 166; Name: 'lblRSTReceived'),
     (Id: 167; Name: 'edtOperator'),
     (Id: 168; Name: 'lblOperator'),
     (Id: 170; Name: 'chkXQSO'),
     (Id: 180; Name: 'dtpDateTime'));

(* THE ONE EDIT QSO FORM, made when it is first asked for. *)
function EditQSOForm: TfrmEditQSO;

// ----------------------------------------------------------------------------
// THE ACCESSOR SHIM.  These stand in for GetDialogItemText / GetDlgItemInt /
// SendDlgItemMessage(BM_GETCHECK) so the save and load paths keep speaking in
// control ids.  Every one of them is a no-op (or a benign zero) when the form
// is not up, because the old code could not be called then either.
// ----------------------------------------------------------------------------
function  EditQSOGetText(const aId: integer): string;
procedure EditQSOSetText(const aId: integer; const aText: string);
function  EditQSOGetInt(const aId: integer; out aTranslated: boolean): integer;
procedure EditQSOSetInt(const aId: integer; const aValue: integer);
function  EditQSOGetCheck(const aId: integer): boolean;
procedure EditQSOSetCheck(const aId: integer; const aValue: boolean);
procedure EditQSOSetEnabled(const aId: integer; const aEnabled: boolean);
function  EditQSOGetItemIndex(const aId: integer): integer;
procedure EditQSOSetItemIndex(const aId: integer; const aIndex: integer);
procedure EditQSOAddItem(const aId: integer; const aText: string);
procedure EditQSOClearItems(const aId: integer);
procedure EditQSOFillBandAndModeLists;
function  EditQSOGetDateTime: TDateTime;
procedure EditQSOSetDateTime(const aValue: TDateTime);
procedure EditQSOSetFocusTo(const aId: integer);
procedure EditQSOCloseForm;

// OUR STATION AS RECORDED -- shown, and read back. A no-op (and aShown back)
// when the form is not up. The read returns aShown with the typed values in
// place of the shown ones: the fields the form does not show (IOTA, country,
// continent), the ones aContest does not use, and the source are carried
// through untouched.
procedure EditQSOShowMyFacts(aContest: TContestBase; const aFacts: TQsoMyFacts);
function  EditQSOReadMyFacts(const aShown: TQsoMyFacts): TQsoMyFacts;

// THE LICENCE YEAR THE QSO SENT (issue 300). Show: the box holds the row's
// year as aContest formats it (uContestBase.SentYearTextOfFacts) and takes as
// many digits as the contest's kind has; in a contest that sends no year it is
// empty and disabled. Read: the text as typed, for ApplyEditedSentYear. Both
// no-ops ('' back) when the form is not up.
procedure EditQSOShowSentYear(aContest: TContestBase; const aFacts: TQsoMyFacts);
function  EditQSOSentYearText: string;

// THE ITU REGION THE QSO RECEIVED (ContestExchange.RcvdITURegion), in the
// Contest Specific group. Show: 1..3 as the digit, anything else (0, none)
// as an empty box -- set on every load, because the form is reused. Read:
// aShown (the record's value) when the form is not up, else the box parsed
// by EditedITURegion. Both by name, never through EDITQSO_FIELDS.
procedure EditQSOShowITURegion(const aRegion: byte);
function  EditQSOReadITURegion(const aShown: byte; out aRegion: byte): boolean;

// THE CLUB MEMBER'S MARK THE QSO RECEIVED (ContestExchange.RcvdIsClubMember,
// issue 486), the check box in the Contest Specific group. Show: set on every
// load, both ways, because the form is reused. Read: aShown (the record's
// value) when the form is not up or the box is hidden, else the box. Both by
// name.
procedure EditQSOShowClubMember(const aIsMember: boolean);
function  EditQSOReadClubMember(const aShown: boolean): boolean;

// THE PARKS THE QSO WAS MADE WITH (issue 399), in the Contest Specific group.
// Show: aParks as uReceivedParks.ReceivedParkList gives them, on every load.
// Read: the box as typed; '' when it is empty, hidden or the form is not up,
// and then the QTH box is the QTH. Both by name.
procedure EditQSOShowReceivedParks(const aParks: string);
function  EditQSOReceivedParksText: string;

// THE WORKED STATION'S STATE OR PROVINCE, under QTH. Show: on every load, both
// ways, because the form is reused; aMayBeTyped False grays it. Read: aShown
// (the record's value) when the form is not up or the box is gray, else the
// box as typed; '' is no state. Both by name.
procedure EditQSOShowWorkedState(const aState: string; const aMayBeTyped: boolean);
function  EditQSOReadWorkedState(const aShown: string): string;
// THE WORKED STATION'S ARRL SECTION, '' for none. Every load.
procedure EditQSOShowWorkedSection(const aSection: string);

// THE EXCHANGE AS COPIED (issue 580). Show: every load. Read: the box as
// typed. Refused: why the contest could not read it, '' to clear it. Gray: the
// boxes the exchange fills.
procedure EditQSOShowReceivedExchange(const aText: string; const aMayBeTyped: boolean);
function  EditQSOReceivedExchangeText: string;
procedure EditQSOSayExchangeRefused(const aRefusal: string);
procedure EditQSOFocusReceivedExchange;
procedure EditQSOGrayExchangeFields(const aGiven: TExchangeFields);

// THE CONTEST SPECIFIC BOXES FOR THE QSO'S OWN CONTEST (issue 486) --
// TfrmEditQSO.ShowContestSpecificFor on the open form; a no-op when the form
// is not up. The load passes nil for a QSO whose contest has no class.
procedure EditQSOShowContestSpecific(aContest: TContestBase; const aHeld: TContestSpecificValues);
// IS aValue's BOX SHOWN? False when the form is not up. The save reads a
// contest-specific box only when it is: a hidden box keeps the loaded value.
function  EditQSOShowsSpecificValue(const aValue: TContestSpecificValue): boolean;

// THE REGION BOX'S RULE, pure: '' and '0' are no region (0), '1'..'3' are
// that region, anything else is refused (False, aRegion 0). Surrounding
// blanks are ignored.
function EditedITURegion(const aText: string; out aRegion: byte): boolean;

// A NUMBER BOX FOR A VALUE THE QSO MAY NOT HAVE (issue 475), pure: '' when
// aValue is aNone (the record's "none" -- 0, DUMMYZONE, MAXBYTE, MAXWORD),
// otherwise its digits. The load writes every such box through this on every
// QSO, never only when a value is present: the form is reused, and a box left
// unwritten kept the previous QSO's number, which the save then read back
// into this one.
function EditQSOOptionalNumberText(const aValue, aNone: integer): string;

// THE ZONE BOX FOR THE QSO'S CONTEST -- TfrmEditQSO.ShowZoneBoxFor on the open
// form (issue 298). A no-op when the form is not up.
procedure EditQSOShowZoneBox(aContest: TContestBase);

// THE EXTERNAL-LOGGER DELIVERIES of the loaded QSO: kept for the "External
// loggers..." button, which is shown only when there is at least one and
// hidden otherwise. The row texts are uDeliveryStatusForm.DeliveryRowCells.
// A no-op when the form is not up.
procedure EditQSOShowDeliveries(const aStatuses: TDeliveryStatusList;
                                aAnyLoggerConfigured: boolean);
// The window a message box should be parented on. 0 when the form is not up,
// which is what MessageBox wants for "no owner" anyway.

// HEADLESS FIELD ROUND-TRIP.  Puts a probe value into every input control and
// reads it straight back, reporting any that does not survive. Returns the
// number of failures and appends one line each to aReport.
//
// THIS EXISTS BECAUSE A LINT CANNOT SEE THIS CLASS OF DEFECT. Lint-EditQSOTemplate
// proves the WIRING -- that every id reaches the control it should. It cannot
// prove that a VALUE survives the trip, and the MaxLength truncation (4f0339d4)
// was exactly that: correct wiring, correct-looking .lfm, and a callsign
// silently shortened on its way into the log. It only manifested once the
// control had a window handle, so this forces handles rather than testing a
// form that was never realised.
function EditQSOFieldRoundTrip(aReport: TStrings): integer;

// The /FIELDCHECK entry point: runs the round-trip, writes the report into the
// working directory, and returns the failure count as a process exit code.
function RunEditQSOFieldCheck: integer;

// the Edit QSO window.
//
// THE SEAM established in Phase 1: the caller does not know what this is, only
// that the window opens.  The HWND parameter survives because the caller varies
// -- the main window, Log Edit and Log Search each open this over themselves.

procedure ShowEditQSO;

implementation

{$R *.lfm}

uses
  // FIRST, so every unit below still wins any name it shares (this tree
  // resolves a name to the LAST unit declaring it).
  uAppStrings,        // SEditQSODeliveriesButton, SEditQSOMy* -- the our-station group
  Math,               // Max -- the measured layout
  Dialogs,            // ShowMessage -- Operator's right-click refusal
  uContestValuesForm, // ShowContestValues -- Operator's "Change in all records..."
  uDeliveryStatusForm, // ShowDeliveryStatus -- the delivery window
  uEditQSO,           // the load and save halves, which stayed put
  uPlayRecording,     // PlayRecordingOfRecord
  uQsoRecording,      // TRecordingKind
  uLCLFormHelpers,    // ShowModalOverWin32Parent; TextWidthInFont, WidestText
  MainUnit, uAppLogger,           // logger
  uSettingsModel,     // Settings.Log.ConfirmEditChanges
  uDialogs,           // YesOrNo
  uDrawnColors,       // RoleColor(crErrorText) -- why the exchange was refused
  VC,                 // TC_SAVECHANGES
  utils_text,         // LclText -- the year heading, converted for the LCL once
  uStationFactRecord, // StationFactCaption -- the schema-9 labels
  Log4D;

var
  frmEditQSO: TfrmEditQSO = nil;

function EditQSOForm: TfrmEditQSO;
begin
   if frmEditQSO = nil then
      begin
      frmEditQSO := TfrmEditQSO.Create(Application);
      end;
   Result := frmEditQSO;
end;

// ---------------------------------------------------------------- resolution
// Looked up by name through FindComponent rather than a second hand-written
// array of references: the .lfm already names them, and one table that can
// drift is enough.
function FieldControl(const aId: integer): TControl;
var
  i: integer;
  c: TComponent;
begin
   Result := nil;
   if frmEditQSO = nil then
      begin
      Exit;
      end;

   for i := Low(EDITQSO_FIELDS) to High(EDITQSO_FIELDS) do
      begin
      if EDITQSO_FIELDS[i].Id = aId then
         begin
         c := frmEditQSO.FindComponent(EDITQSO_FIELDS[i].Name);
         if c is TControl then
            begin
            Result := TControl(c);
            end;
         Exit;
         end;
      end;
end;

function EditQSOGetText(const aId: integer): string;
var
  c: TControl;
begin
   Result := '';
   c := FieldControl(aId);

   if c is TCustomEdit then
      begin
      Result := TCustomEdit(c).Text;
      end
   else if c is TSearchBox then
      begin
      Result := TSearchBox(c).Text;
      end
   else if c is TLabel then
      begin
      Result := TLabel(c).Caption;
      end;
end;

// MAXLENGTH MUST NOT APPLY TO A LOAD, ONLY TO TYPING -- and that is not what
// the LCL does by default.
//
// The .lfm carries MaxLength for the fields the Win32 dialog limited with
// EM_SETLIMITTEXT. Those are not the same thing. EM_SETLIMITTEXT constrains what
// the OPERATOR can type and has no effect on SetDlgItemText, so the old dialog
// happily displayed a value longer than the limit. An LCL TEdit truncates on
// assignment once it has a handle -- measured, not assumed: MaxLength 12, assign
// 15 characters, and Text is 12 the moment the handle exists (it is 15 before).
//
// Left alone that is SILENT DATA LOSS IN THE CONTEST LOG: a record whose
// callsign is longer than the limit would load short and be saved short, with
// nothing to show for it. So a programmatic set lifts the limit for the
// assignment and puts it straight back, which reproduces the Win32 split
// exactly -- unrestricted load, restricted typing.
procedure LoadEditText(aEdit: TCustomEdit; const aText: string);
var
  saved: integer;
begin
   saved := aEdit.MaxLength;
   try
      aEdit.MaxLength := 0;
      aEdit.Text := aText;
   finally
      aEdit.MaxLength := saved;
   end;
end;

procedure EditQSOSetText(const aId: integer; const aText: string);
var
  c: TControl;
begin
   c := FieldControl(aId);

   if c is TCustomEdit then
      begin
      LoadEditText(TCustomEdit(c), aText);
      end
   else if c is TLabel then
      begin
      TLabel(c).Caption := aText;
      end;
end;

// The Win32 original asked GetDlgItemInt, which reports whether the box held a
// number at all.  Callers branch on that, so the out parameter is not optional
// decoration -- an empty field must read as "not translated", never as 0.
function EditQSOGetInt(const aId: integer; out aTranslated: boolean): integer;
var
  s: string;
  v: integer;
begin
   Result := 0;
   aTranslated := False;

   s := Trim(EditQSOGetText(aId));
   if s = '' then
      begin
      Exit;
      end;

   if TryStrToInt(s, v) then
      begin
      Result := v;
      aTranslated := True;
      end;
end;

procedure EditQSOSetInt(const aId: integer; const aValue: integer);
begin
   EditQSOSetText(aId, IntToStr(aValue));
end;

function EditQSOGetCheck(const aId: integer): boolean;
var
  c: TControl;
begin
   Result := False;
   c := FieldControl(aId);

   if c is TCheckBox then
      begin
      Result := TCheckBox(c).Checked;
      end;
end;

procedure EditQSOSetCheck(const aId: integer; const aValue: boolean);
var
  c: TControl;
begin
   c := FieldControl(aId);

   if c is TCheckBox then
      begin
      TCheckBox(c).Checked := aValue;
      end;
end;

procedure EditQSOSetEnabled(const aId: integer; const aEnabled: boolean);
var
  c: TControl;
begin
   c := FieldControl(aId);
   if c <> nil then
      begin
      c.Enabled := aEnabled;
      end;
end;

function EditQSOGetItemIndex(const aId: integer): integer;
var
  c: TControl;
begin
   Result := -1;
   c := FieldControl(aId);

   if c is TSearchBox then
      begin
      Result := TSearchBox(c).ItemIndex;
      end;
end;

procedure EditQSOSetItemIndex(const aId: integer; const aIndex: integer);
var
  c: TControl;
begin
   c := FieldControl(aId);

   if c is TSearchBox then
      begin
      if (aIndex >= 0) and (aIndex < TSearchBox(c).Items.Count) then
         begin
         TSearchBox(c).ItemIndex := aIndex;
         end;
      end;
end;

procedure EditQSOAddItem(const aId: integer; const aText: string);
var
  c: TControl;
begin
   c := FieldControl(aId);

   if c is TSearchBox then
      begin
      TSearchBox(c).Items.Add(UTF8Encode(aText));
      end;
end;

procedure EditQSOClearItems(const aId: integer);
var
  c: TControl;
begin
   c := FieldControl(aId);

   if c is TSearchBox then
      begin
      TSearchBox(c).Items.Clear;
      end;
end;

(* ISSUE 237: THE LISTS WERE APPENDED TO ON EVERY OPEN. The form is hidden on
  close and reused, and the load added every band and every mode each time
  without clearing, so the second open listed each band twice -- and Save
  reads BandType(ItemIndex), so a band picked from the second copy was a
  value past the end of the enum, on its way into the contest log.

  The data is now replaced in the control, so the item index IS the enum
  ordinal on every open. One BeginUpdate per list: Items proxies the widget. *)
procedure TfrmEditQSO.FillBandAndModeLists;
var
  bt: BandType;
  m: ExtendedModeType;
begin
   cboBand.Items.BeginUpdate;
   try
      cboBand.Items.Clear;
      for bt := Low(BandType) to High(BandType) do
         begin
         cboBand.Items.Add(UTF8Encode(BandStringsArrayWithOutSpaces[bt]));
         end;
   finally
      cboBand.Items.EndUpdate;
   end;

   cboMode.Items.BeginUpdate;
   try
      cboMode.Items.Clear;
      for m := Low(ExtendedModeType) to High(ExtendedModeType) do
         begin
         cboMode.Items.Add(UTF8Encode(ExtendedModeStringArray[m]));
         end;
   finally
      cboMode.Items.EndUpdate;
   end;
end;

procedure EditQSOFillBandAndModeLists;
begin
   if frmEditQSO <> nil then
      begin
      frmEditQSO.FillBandAndModeLists;
      end;
end;

function EditQSOGetDateTime: TDateTime;
begin
   Result := 0;
   if frmEditQSO <> nil then
      begin
      Result := frmEditQSO.dtpDateTime.DateTime;
      end;
end;

procedure EditQSOSetDateTime(const aValue: TDateTime);
begin
   if frmEditQSO <> nil then
      begin
      frmEditQSO.dtpDateTime.DateTime := aValue;
      end;
end;

procedure EditQSOSetFocusTo(const aId: integer);
var
  c: TControl;
begin
   c := FieldControl(aId);

   if (c is TWinControl) and TWinControl(c).CanFocus then
      begin
      TWinControl(c).SetFocus;
      end;
end;

procedure EditQSOCloseForm;
begin
   if frmEditQSO <> nil then
      begin
      frmEditQSO.Close;
      end;
end;

// ------------------------------------------------- our station, as recorded
// A zone of 0 is "unknown", and shows as an empty field, not as "0".
// AnsiString, the type of the control's Text and of the RTL's IntToStr, so
// nothing converts on the way in.
function ZoneText(aZone: integer): AnsiString;
begin
   Result := '';
   if aZone > 0 then
      begin
      Result := IntToStr(aZone);
      end;
end;

(* A SCHEMA-9 VALUE INTO ITS BOX AND BACK. The record holds UTF-8 (a name may
  be Cyrillic): decoded to the program's string, then LclText at the LCL
  boundary -- never a string() cast, which would read the bytes as ANSI. The
  read is the inverse, trimmed. *)
function ShownStationText(const aUtf8: AnsiString): TCaption;
begin
   Result := LclText(UTF8Decode(aUtf8));
end;

function TypedStationText(const aText: TCaption): AnsiString;
begin
   Result := UTF8Encode(Trim(UTF8Decode(aText)));
end;

(* One schema-9 box: the row's value, enabled where the contest uses it. *)
procedure ShowStationBox(aEdit: TEdit; aContest: TContestBase;
                         aFact: TStationFact; const aUtf8: AnsiString);
begin
   aEdit.Text := ShownStationText(aUtf8);
   aEdit.Enabled := ContestUsesStationFact(aContest, aFact);
end;

(* One schema-9 box read back: its text if enabled, else aShown's value. *)
function ReadStationBox(aEdit: TEdit; const aShownValue: AnsiString): AnsiString;
begin
   Result := aShownValue;
   if aEdit.Enabled then
      begin
      Result := TypedStationText(aEdit.Text);
      end;
end;

procedure TfrmEditQSO.ShowMyFactsFor(aContest: TContestBase; const aFacts: TQsoMyFacts);
begin
   // WHERE THE VALUES CAME FROM IS SAID IN THE CAPTION, because an empty
   // field means two different things: on a row recorded before log schema 3
   // nothing was recorded at all, and on any other it is unknown. A peer's
   // QSO carries this station's values, assumed.
   case aFacts.Source of
      mfsNotCaptured:
         begin
         grpMyStation.Caption := SEditQSOMyStationNotRecorded;
         end;
      mfsAssumed:
         begin
         grpMyStation.Caption := SEditQSOMyStationAssumed;
         end;
      else
         begin
         grpMyStation.Caption := SEditQSOMyStation;
         end;
   end;

   edtMyCall.Text := aFacts.Call;
   edtMyGrid.Text := aFacts.Grid;
   edtMyState.Text := aFacts.State;
   edtMyCounty.Text := aFacts.County;
   edtMySection.Text := aFacts.Section;
   edtMyPark.Text := aFacts.Park;
   edtMyCQZone.Text := ZoneText(aFacts.CQZone);
   edtMyITUZone.Text := ZoneText(aFacts.ITUZone);

   (* SCHEMA 9: shown always (a CQWW row records a name too), editable only
      where the QSO's contest uses the value -- Year sent's pattern. *)
   ShowStationBox(edtMyCheck,      aContest, sfCheck,      aFacts.Check);
   ShowStationBox(edtMyPrec,       aContest, sfPrec,       aFacts.Prec);
   ShowStationBox(edtMyFdClass,    aContest, sfFdClass,    aFacts.FdClass);
   ShowStationBox(edtMyName,       aContest, sfName,       aFacts.Name);
   ShowStationBox(edtMyPostalCode, aContest, sfPostalCode, aFacts.PostalCode);
   ShowStationBox(edtMyFocNumber,  aContest, sfFocNumber,  aFacts.FocNumber);
   ShowStationBox(edtMyPrefecture, aContest, sfPrefecture, aFacts.Prefecture);
   ShowStationBox(edtMyPowerClass, aContest, sfPowerClass, aFacts.PowerClass);
   ShowStationBox(edtMyMemberNo,   aContest, sfMemberNo,   aFacts.MemberNo);
end;

function TfrmEditQSO.ReadMyFacts(const aShown: TQsoMyFacts): TQsoMyFacts;
begin
   Result := aShown;
   Result.Call := Trim(edtMyCall.Text);
   Result.Grid := Trim(edtMyGrid.Text);
   Result.State := Trim(edtMyState.Text);
   Result.County := Trim(edtMyCounty.Text);
   Result.Section := Trim(edtMySection.Text);
   Result.Park := Trim(edtMyPark.Text);
   // An empty or unreadable zone is unknown, 0 -- never a guess.
   Result.CQZone := StrToIntDef(Trim(edtMyCQZone.Text), 0);
   Result.ITUZone := StrToIntDef(Trim(edtMyITUZone.Text), 0);

   Result.Check := ReadStationBox(edtMyCheck, aShown.Check);
   Result.Prec := ReadStationBox(edtMyPrec, aShown.Prec);
   Result.FdClass := ReadStationBox(edtMyFdClass, aShown.FdClass);
   Result.Name := ReadStationBox(edtMyName, aShown.Name);
   Result.PostalCode := ReadStationBox(edtMyPostalCode, aShown.PostalCode);
   Result.FocNumber := ReadStationBox(edtMyFocNumber, aShown.FocNumber);
   Result.Prefecture := ReadStationBox(edtMyPrefecture, aShown.Prefecture);
   Result.PowerClass := ReadStationBox(edtMyPowerClass, aShown.PowerClass);
   Result.MemberNo := ReadStationBox(edtMyMemberNo, aShown.MemberNo);
end;

procedure EditQSOShowMyFacts(aContest: TContestBase; const aFacts: TQsoMyFacts);
begin
   if frmEditQSO <> nil then
      begin
      frmEditQSO.ShowMyFactsFor(aContest, aFacts);
      end;
end;

// ------------------------------------------------- the zone box, or the year
procedure TfrmEditQSO.ShowZoneBoxFor(aContest: TContestBase);
var
   kind: TReceivedYearKind;
   fewest, most: integer;
begin
   if not FZoneDesignCaptured then
      begin
      FZoneDesignCaption := lblZone.Caption;
      FZoneDesignMaxLength := edtZone.MaxLength;
      FZoneDesignCaptured := True;
      end;

   kind := ContestReceivedYearKind(aContest);
   if (kind <> rykNone) and ReceivedYearDigits(kind, fewest, most) then
      begin
      (* LclText: the heading is UTF-16, the caption the LCL's UTF-8 -- the
         conversion at the boundary, as uLogGrid's heading does it. *)
      lblZone.Caption := LclText(aContest.ZoneColumnHeading);
      edtZone.MaxLength := most;
      end
   else
      begin
      lblZone.Caption := FZoneDesignCaption;
      edtZone.MaxLength := FZoneDesignMaxLength;
      end;
end;

procedure EditQSOShowZoneBox(aContest: TContestBase);
begin
   if frmEditQSO <> nil then
      begin
      frmEditQSO.ShowZoneBoxFor(aContest);
      end;
end;

function EditQSOReadMyFacts(const aShown: TQsoMyFacts): TQsoMyFacts;
begin
   Result := aShown;
   if frmEditQSO <> nil then
      begin
      Result := frmEditQSO.ReadMyFacts(aShown);
      end;
end;

procedure EditQSOShowSentYear(aContest: TContestBase; const aFacts: TQsoMyFacts);
var
   kind: TReceivedYearKind;
   fewest, most: integer;
begin
   if frmEditQSO = nil then
      begin
      Exit;
      end;

   kind := ContestReceivedYearKind(aContest);
   if (kind <> rykNone) and ReceivedYearDigits(kind, fewest, most) then
      begin
      frmEditQSO.edtMyYearSent.MaxLength := most;
      frmEditQSO.edtMyYearSent.Enabled := True;
      frmEditQSO.edtMyYearSent.Text := LclText(SentYearTextOfFacts(kind, aFacts));
      end
   else
      begin
      frmEditQSO.edtMyYearSent.Text := '';
      frmEditQSO.edtMyYearSent.Enabled := False;
      end;
end;

function EditQSOSentYearText: string;
begin
   Result := '';
   if frmEditQSO <> nil then
      begin
      Result := Trim(frmEditQSO.edtMyYearSent.Text);
      end;
end;

// ------------------------------------------------- the contest-specific values
function EditedITURegion(const aText: string; out aRegion: byte): boolean;
var
   s: string;
begin
   aRegion := 0;
   s := Trim(aText);
   if (s = '') or (s = '0') then
      begin
      Result := True;
      end
   else if (s = '1') or (s = '2') or (s = '3') then
      begin
      aRegion := Ord(s[1]) - Ord('0');
      Result := True;
      end
   else
      begin
      Result := False;
      end;
end;

function EditQSOOptionalNumberText(const aValue, aNone: integer): string;
begin
   if aValue = aNone then
      begin
      Result := '';
      end
   else
      begin
      Result := IntToStr(aValue);
      end;
end;

procedure EditQSOShowITURegion(const aRegion: byte);
begin
   if frmEditQSO = nil then
      begin
      Exit;
      end;

   if aRegion in [1..3] then
      begin
      frmEditQSO.edtITURegion.Text := IntToStr(aRegion);
      end
   else
      begin
      frmEditQSO.edtITURegion.Text := '';
      end;
end;

function EditQSOReadITURegion(const aShown: byte; out aRegion: byte): boolean;
begin
   (* No form, or the box hidden (the QSO's contest states no region): the
      record's own value, never a 0 that would erase it. *)
   aRegion := aShown;
   Result := True;
   if EditQSOShowsSpecificValue(csvITURegion) then
      begin
      Result := EditedITURegion(frmEditQSO.edtITURegion.Text, aRegion);
      end;
end;

procedure EditQSOShowClubMember(const aIsMember: boolean);
begin
   if frmEditQSO = nil then
      begin
      Exit;
      end;

   frmEditQSO.chkRcvdIsClubMember.Checked := aIsMember;
end;

function EditQSOReadClubMember(const aShown: boolean): boolean;
begin
   (* No form, or the box hidden (the QSO's contest states no mark): the
      record's own value, never a False that would erase it. *)
   Result := aShown;
   if EditQSOShowsSpecificValue(csvClubMember) then
      begin
      Result := frmEditQSO.chkRcvdIsClubMember.Checked;
      end;
end;

procedure TfrmEditQSO.ShowReceivedParks(const aParks: string);
begin
   edtReceivedParks.Text := aParks;
   (* Not left to OnChange: the LCL raises none when the text is the same, and
      the QTH box must be right for every QSO the reused form shows. *)
   ParksChanged(edtReceivedParks);
end;

procedure TfrmEditQSO.ParksChanged(Sender: TObject);
var
   parks: boolean;
begin
   parks := edtReceivedParks.Visible and (Trim(edtReceivedParks.Text) <> '');
   if parks then
      begin
      edtQTHString.Text := '';
      end;
   edtQTHString.Enabled := (not parks) and (not (xfQTH in FGivenByExchange));
   FieldChanged(Sender);
end;

procedure EditQSOShowReceivedParks(const aParks: string);
begin
   if frmEditQSO <> nil then
      begin
      frmEditQSO.ShowReceivedParks(aParks);
      end;
end;

function EditQSOReceivedParksText: string;
begin
   Result := '';
   if EditQSOShowsSpecificValue(csvParks) then
      begin
      Result := Trim(frmEditQSO.edtReceivedParks.Text);
      end;
end;

procedure EditQSOShowWorkedState(const aState: string; const aMayBeTyped: boolean);
begin
   if frmEditQSO <> nil then
      begin
      (* Through the loader every other box uses: MaxLength is for typing, and
         a section ('EMA'), which the exchange can also put here, is three
         letters and must be shown whole. *)
      LoadEditText(frmEditQSO.edtWorkedState, aState);
      frmEditQSO.FWorkedStateIsTyped := aMayBeTyped;
      frmEditQSO.edtWorkedState.Enabled := aMayBeTyped;
      end;
end;

procedure EditQSOShowReceivedExchange(const aText: string; const aMayBeTyped: boolean);
begin
   if frmEditQSO <> nil then
      begin
      LoadEditText(frmEditQSO.edtReceivedExchange, aText);
      frmEditQSO.edtReceivedExchange.Enabled := aMayBeTyped;
      EditQSOSayExchangeRefused('');
      end;
end;

function EditQSOReceivedExchangeText: string;
begin
   Result := '';
   if frmEditQSO <> nil then
      begin
      Result := Trim(frmEditQSO.edtReceivedExchange.Text);
      end;
end;

procedure EditQSOSayExchangeRefused(const aRefusal: string);
begin
   if frmEditQSO <> nil then
      begin
      frmEditQSO.lblExchangeRefused.Caption := LclText(aRefusal);
      (* The whole of a reason longer than the row. *)
      frmEditQSO.lblExchangeRefused.Hint := LclText(aRefusal);
      end;
end;

procedure EditQSOFocusReceivedExchange;
begin
   if (frmEditQSO <> nil) and frmEditQSO.edtReceivedExchange.CanFocus then
      begin
      frmEditQSO.edtReceivedExchange.SetFocus;
      end;
end;

procedure EditQSOGrayExchangeFields(const aGiven: TExchangeFields);
begin
   if frmEditQSO <> nil then
      begin
      frmEditQSO.GrayExchangeFields(aGiven);
      end;
end;

procedure TfrmEditQSO.GrayExchangeFields(const aGiven: TExchangeFields);
begin
   FGivenByExchange := aGiven;
   edtAge.Enabled := not (xfAge in aGiven);
   edtChapter.Enabled := not (xfChapter in aGiven);
   edtCheck.Enabled := not (xfCheck in aGiven);
   edtClass.Enabled := not (xfClass in aGiven);
   edtTenTen.Enabled := not (xfMemberNumber in aGiven);
   edtName.Enabled := not (xfName in aGiven);
   edtNumberReceived.Enabled := not (xfNumber in aGiven);
   edtPower.Enabled := not (xfPower in aGiven);
   edtPrecedence.Enabled := not (xfPrecedence in aGiven);
   edtPrefecture.Enabled := not (xfPrefecture in aGiven);
   edtITURegion.Enabled := not (xfRegion in aGiven);
   edtRSTReceived.Enabled := not (xfReport in aGiven);
   chkRcvdIsClubMember.Enabled := not (xfClubMember in aGiven);
   edtZone.Enabled := not (xfZone in aGiven);
   edtReceivedParks.Enabled := not (xfQTH in aGiven);
   edtQTHString.Enabled := (not (xfQTH in aGiven)) and
                           (Trim(edtReceivedParks.Text) = '');
   edtWorkedState.Enabled := FWorkedStateIsTyped and (not (xfState in aGiven));
end;

procedure TfrmEditQSO.ReceivedExchangeLeft(Sender: TObject);
begin
   ExchangeTakenFromForm;
end;

procedure EditQSOShowWorkedSection(const aSection: string);
begin
   if frmEditQSO <> nil then
      begin
      LoadEditText(frmEditQSO.edtWorkedSection, aSection);
      end;
end;

function EditQSOReadWorkedState(const aShown: string): string;
begin
   Result := aShown;
   if (frmEditQSO <> nil) and frmEditQSO.edtWorkedState.Enabled then
      begin
      Result := Trim(frmEditQSO.edtWorkedState.Text);
      end;
end;

procedure TfrmEditQSO.ShowContestSpecificValues(const aValues: TContestSpecificValues);
begin
   lblTenTen.Visible := csvMemberNumber in aValues;
   edtTenTen.Visible := csvMemberNumber in aValues;
   chkRcvdIsClubMember.Visible := csvClubMember in aValues;
   lblITURegion.Visible := csvITURegion in aValues;
   edtITURegion.Visible := csvITURegion in aValues;
   lblReceivedParks.Visible := csvParks in aValues;
   edtReceivedParks.Visible := csvParks in aValues;
   lblPrefecture.Visible := csvPrefecture in aValues;
   edtPrefecture.Visible := csvPrefecture in aValues;
   lblAge.Visible := csvAge in aValues;
   edtAge.Visible := csvAge in aValues;
   lblChapter.Visible := csvChapter in aValues;
   edtChapter.Visible := csvChapter in aValues;
   lblCheck.Visible := csvCheck in aValues;
   edtCheck.Visible := csvCheck in aValues;
   lblClass.Visible := csvClass in aValues;
   edtClass.Visible := csvClass in aValues;
   lblPower.Visible := csvPower in aValues;
   edtPower.Visible := csvPower in aValues;
   lblPrecedence.Visible := csvPrecedence in aValues;
   edtPrecedence.Visible := csvPrecedence in aValues;
   (* No QSO field is behind this box yet: nothing fills or saves it. It is
      shown when the postal code has a field of its own (issue 382). *)
   lblPostalCode.Visible := False;
   edtPostalCode.Visible := False;
   grpContestSpecific.Visible := aValues <> [];
end;

(* The boxes aContest states, by ContestShowsSpecificValue. *)
function StatedSpecificValues(aContest: TContestBase): TContestSpecificValues;
var
   v: TContestSpecificValue;
begin
   Result := [];
   for v := Low(TContestSpecificValue) to High(TContestSpecificValue) do
      begin
      if ContestShowsSpecificValue(aContest, v) then
         begin
         Include(Result, v);
         end;
      end;
end;

procedure TfrmEditQSO.ShowContestSpecificFor(aContest: TContestBase);
begin
   ShowContestSpecificValues(StatedSpecificValues(aContest));
end;

procedure TfrmEditQSO.ShowContestSpecificFor(aContest: TContestBase; const aHeld: TContestSpecificValues);
begin
   ShowContestSpecificValues(StatedSpecificValues(aContest) + aHeld);
end;

function TfrmEditQSO.SpecificValueShown(const aValue: TContestSpecificValue): boolean;
begin
   (* The control's OWN flag, never IsVisible: a form that is hidden and
      reused (caHide) still holds what the last load decided. *)
   Result := False;
   case aValue of
      csvMemberNumber:
         begin
         Result := edtTenTen.Visible;
         end;
      csvClubMember:
         begin
         Result := chkRcvdIsClubMember.Visible;
         end;
      csvITURegion:
         begin
         Result := edtITURegion.Visible;
         end;
      csvParks:
         begin
         Result := edtReceivedParks.Visible;
         end;
      csvPrefecture:
         begin
         Result := edtPrefecture.Visible;
         end;
      csvAge:
         begin
         Result := edtAge.Visible;
         end;
      csvChapter:
         begin
         Result := edtChapter.Visible;
         end;
      csvCheck:
         begin
         Result := edtCheck.Visible;
         end;
      csvClass:
         begin
         Result := edtClass.Visible;
         end;
      csvPower:
         begin
         Result := edtPower.Visible;
         end;
      csvPrecedence:
         begin
         Result := edtPrecedence.Visible;
         end;
   end;
end;

procedure EditQSOShowContestSpecific(aContest: TContestBase; const aHeld: TContestSpecificValues);
begin
   if frmEditQSO <> nil then
      begin
      frmEditQSO.ShowContestSpecificFor(aContest, aHeld);
      end;
end;

function EditQSOShowsSpecificValue(const aValue: TContestSpecificValue): boolean;
begin
   Result := False;
   if frmEditQSO <> nil then
      begin
      Result := frmEditQSO.SpecificValueShown(aValue);
      end;
end;

// --------------------------------------------- the external-logger delivery
procedure EditQSOShowDeliveries(const aStatuses: TDeliveryStatusList;
                                aAnyLoggerConfigured: boolean);
begin
   if frmEditQSO = nil then
      begin
      Exit;
      end;

   // SET EVERY TIME, shown or hidden: the form is hidden on close and reused,
   // so a button left from the previous QSO would otherwise open its rows.
   frmEditQSO.FDeliveries := Copy(aStatuses);
   frmEditQSO.btnDeliveries.Visible := (Length(aStatuses) > 0) or aAnyLoggerConfigured;
end;

procedure TfrmEditQSO.btnDeliveriesClick(Sender: TObject);
begin
   ShowDeliveryStatus(FDeliveries, Self);
end;

// ------------------------------------------- the QSO's recording (issue 575)
(* THE QSO AS LOGGED, not the boxes: an unsaved change of the call is not what
  was recorded. *)
procedure TfrmEditQSO.btnPlayQsoClick(Sender: TObject);
begin
   PlayRecordingOfRecord(IndexOfItemInLogForEdit, rckQso, SayRecording);
end;

procedure TfrmEditQSO.btnPlayRecordingClick(Sender: TObject);
begin
   PlayRecordingOfRecord(IndexOfItemInLogForEdit, rckOriginal, SayRecording);
end;

procedure TfrmEditQSO.SayRecording(const aText: UnicodeString);
begin
   lblRecording.Caption := LclText(aText);
   lblRecording.SetBounds(Scale96ToForm(8),
                          btnCancel.Top + btnCancel.Height + Scale96ToForm(6),
                          ClientWidth - Scale96ToForm(16), Scale96ToForm(34));
   if not lblRecording.Visible then
      begin
      lblRecording.Visible := True;
      FitHeightToContent;
      FitFormToWorkArea(Self);
      end;
end;

// ------------------------------------------------------- the measured layout
(* THE LAYOUT IS MEASURED, NOT TYPED (NY4I, macOS, 2026-11-06).

  The .lfm positions came out of the Win32 dialog template, for MS Sans Serif
  8 at 96 dpi, and they are still there: the .lfm is the designer's picture
  and the field ids the save path speaks. What they cannot be is the layout on
  a platform whose fonts and native chrome are wider. On cocoa NY4I saw three
  defects, and each was one property:

    * BAND AND MODE SHOWED "10" AND "C". They were combos (TSearchBox now), with
      AutoSize = True. Win32 reports no preferred width for a combo, so the
      designed 135 survived there; cocoa's read-only path reports the
      NSPopUpButton's fittingSize -- which the LCL's own comment says is
      wrong -- clamped to CocoaConfigComboBox.readOnly.minWidth, 38 px. A
      typed Width cannot fix that, because AutoSize overwrites it:
      Constraints.MinWidth is what holds.
    * THE DATE RAN INTO "ZONE". TDateTimePicker is AutoSize too, and its
      preferred width is its own text plus its arrow button in the running
      font -- honest, and wider than 135 on cocoa, while lblZone sat at a
      fixed 240. The picker is not fought: its own width is measured, and the
      next column starts after it.
    * LABELS WERE CLIPPED: AutoSize = False at fixed widths of 75, 90 and 52.

  SO THE FIELDS ARE A GRID, and every column is as wide as the widest thing in
  it: a label's caption measured in its own font (TextWidthInFont), a
  drop-down's longest item plus DROPDOWN_CHROME_96, and whatever any other
  control's widget set says it prefers (GetPreferredSize -- the picker, the
  check boxes, the buttons). The designed widths are FLOORS, so on Windows at
  100% the window looks as it did unless something no longer fits. Rows are as
  tall as their tallest control, never less than the designed pitch.

  Every 96-dpi number is scaled through Scale96ToForm. The window may grow; it
  keeps its centre, so a first open is still centred over the main window and
  a window the operator moved stays where they put it. *)

type
  TFieldGrid = class
  private
    FColumns: integer;
    FCells: array of TControl;
    function RowCount: integer;
    function Cell(const aRow, aCol: integer): TControl;
  public
    ColLeft, ColWidth, RowTop, RowHeight: array of integer;
    constructor Create(const aColumns: integer);
    (* One row, left to right; nil is an empty cell. *)
    procedure AddRow(const aRow: array of TControl);
    (* Column widths and lefts. aGaps[i] is the space before column i. *)
    procedure Measure(const aLeft: integer; const aFloors, aGaps: array of integer;
                      const aLabelPad, aComboChrome: integer);
    (* Row tops and heights, then every cell placed in its cell. *)
    procedure Place(const aTop, aMinPitch, aRowGap, aMinRowHeight: integer);
    function Right: integer;
    function Bottom: integer;
  end;

(* What the widget set says a control would like to be is
   uLCLFormHelpers.ControlPreferredSize, lifted from here (issue 232). *)
function FieldNeedWidth(const aControl: TControl;
                        const aLabelPad, aComboChrome: integer): integer;
var
  h: integer;
begin
   if aControl is TLabel then
      begin
      Result := TextWidthInFont(TLabel(aControl).Font, TLabel(aControl).Caption) +
                aLabelPad;
      Exit;
      end;

   ControlPreferredSize(aControl, Result, h);
   if aControl is TSearchBox then
      begin
      Result := Max(Result, WidestText(TSearchBox(aControl).Font,
                                       TSearchBox(aControl).Items) + aComboChrome);
      end;
end;

constructor TFieldGrid.Create(const aColumns: integer);
begin
   inherited Create;
   FColumns := aColumns;
end;

function TFieldGrid.RowCount: integer;
begin
   Result := Length(FCells) div FColumns;
end;

function TFieldGrid.Cell(const aRow, aCol: integer): TControl;
begin
   Result := FCells[aRow * FColumns + aCol];
end;

procedure TFieldGrid.AddRow(const aRow: array of TControl);
var
  base, i: integer;
begin
   base := Length(FCells);
   SetLength(FCells, base + FColumns);
   for i := 0 to FColumns - 1 do
      begin
      if i <= High(aRow) then
         begin
         FCells[base + i] := aRow[i];
         end
      else
         begin
         FCells[base + i] := nil;
         end;
      end;
end;

procedure TFieldGrid.Measure(const aLeft: integer; const aFloors, aGaps: array of integer;
                             const aLabelPad, aComboChrome: integer);
var
  r, c, w: integer;
begin
   SetLength(ColLeft, FColumns);
   SetLength(ColWidth, FColumns);

   for c := 0 to FColumns - 1 do
      begin
      w := aFloors[c];
      for r := 0 to RowCount - 1 do
         begin
         if Cell(r, c) <> nil then
            begin
            w := Max(w, FieldNeedWidth(Cell(r, c), aLabelPad, aComboChrome));
            end;
         end;
      ColWidth[c] := w;

      if c = 0 then
         begin
         ColLeft[c] := aLeft;
         end
      else
         begin
         ColLeft[c] := ColLeft[c - 1] + ColWidth[c - 1] + aGaps[c];
         end;
      end;
end;

procedure TFieldGrid.Place(const aTop, aMinPitch, aRowGap, aMinRowHeight: integer);
var
  r, c, top, content, pw, ph, h: integer;
  ctl: TControl;
begin
   SetLength(RowTop, RowCount);
   SetLength(RowHeight, RowCount);
   top := aTop;

   for r := 0 to RowCount - 1 do
      begin
      (* The row is as tall as its tallest control. A label is not counted: it
         takes the row's height, and its Layout = tlCenter centres the text. *)
      content := aMinRowHeight;
      for c := 0 to FColumns - 1 do
         begin
         ctl := Cell(r, c);
         if (ctl <> nil) and not (ctl is TLabel) then
            begin
            ControlPreferredSize(ctl, pw, ph);
            content := Max(content, Max(ctl.Height, ph));
            end;
         end;
      RowTop[r] := top;
      RowHeight[r] := content;

      for c := 0 to FColumns - 1 do
         begin
         ctl := Cell(r, c);
         if ctl = nil then
            begin
            Continue;
            end;

         if ctl is TLabel then
            begin
            ctl.SetBounds(ColLeft[c], top, ColWidth[c], content);
            end
         else
            begin
            (* MinWidth AS WELL AS Width: an AutoSize control's widget set
               would otherwise put its own preferred width back -- which is
               the cocoa drop-down defect. Its height stays the widget set's;
               it is centred in the row. *)
            ControlPreferredSize(ctl, pw, ph);
            h := Max(ctl.Height, ph);
            ctl.Constraints.MinWidth := ColWidth[c];
            ctl.SetBounds(ColLeft[c], top + (content - h) div 2, ColWidth[c], h);
            end;
         end;

      top := top + Max(aMinPitch, content + aRowGap);
      end;
end;

function TFieldGrid.Right: integer;
begin
   Result := ColLeft[FColumns - 1] + ColWidth[FColumns - 1];
end;

function TFieldGrid.Bottom: integer;
begin
   Result := RowTop[RowCount - 1] + RowHeight[RowCount - 1];
end;

procedure TfrmEditQSO.FitHeightToContent;
begin
   // The buttons are the last row, under both groups; a line about the
   // recording goes below them.
   ClientHeight := btnCancel.Top + btnCancel.Height + Scale96ToForm(8);
   if lblRecording.Visible then
      begin
      ClientHeight := lblRecording.Top + lblRecording.Height + Scale96ToForm(4);
      end;
end;

procedure TfrmEditQSO.FitLayout;

   function Px(const a96: integer): integer;
   begin
      Result := Scale96ToForm(a96);
   end;

var
  fields, mine, specific: TFieldGrid;
  oldW, oldH, centreX, centreY, groupNeed, frameW, frameH: integer;
  specificNeed, specificFrameW, specificFrameH: integer;
  specificShown: boolean;
  specificRow: array[0..7] of TControl;
  n, myStationTop: integer;
  widths: string;

   procedure FlushSpecificRow;
   var
      k: integer;
   begin
      if n > 0 then
         begin
         specific.AddRow(specificRow);
         end;
      n := 0;
      for k := 0 to High(specificRow) do
         begin
         specificRow[k] := nil;
         end;
   end;

   (* One label and its box, or a check box alone (aLabel nil), in the next of
      the row's four places; a hidden one takes none. *)
   procedure AddSpecific(aLabel, aBox: TControl);
   begin
      aBox.Constraints.MinWidth := 0;
      if not aBox.Visible then
         begin
         Exit;
         end;
      if n > High(specificRow) then
         begin
         FlushSpecificRow;
         end;
      if aLabel = nil then
         begin
         specificRow[n] := aBox;
         end
      else
         begin
         specificRow[n] := aLabel;
         specificRow[n + 1] := aBox;
         end;
      n := n + 2;
   end;

   function ButtonWidth(const aButton: TButton): integer;
   var
      w, h: integer;
   begin
      ControlPreferredSize(aButton, w, h);
      Result := Max(w, aButton.Constraints.MinWidth);
   end;

   procedure PlaceButton(const aButton: TButton; const aLeft: integer);
   begin
      aButton.SetBounds(aLeft, grpMyStation.Top + grpMyStation.Height + Px(8),
                        ButtonWidth(aButton), aButton.Height);
   end;

   (* The Tab key goes the way they stand. *)
   procedure PlaceAtRight(const aFirst, aLast: TButton);
   begin
      PlaceButton(aLast, ClientWidth - Px(8) - ButtonWidth(aLast));
      PlaceButton(aFirst, aLast.Left - Px(6) - ButtonWidth(aFirst));
      if aFirst.TabOrder > aLast.TabOrder then
         begin
         aFirst.TabOrder := aLast.TabOrder;
         end;
   end;

begin
   oldW := Width;
   oldH := Height;
   centreX := Left + oldW div 2;
   centreY := Top + oldH div 2;

   fields := TFieldGrid.Create(5);
   mine := TFieldGrid.Create(8);
   specific := TFieldGrid.Create(8);
   try
      (* label, field, label, field, indicator -- the designed rows, in order.
         The first row's middle is the country name, which spans both. *)
      fields.AddRow([lblCallsign,   edtCallsign,       nil,            nil,              lblRadio]);
      (* The exchange, widened below to the end of the fourth column, and an
         empty row that why it was refused is written in. *)
      edtReceivedExchange.Constraints.MinWidth := 0;
      fields.AddRow([lblReceivedExchange, edtReceivedExchange]);
      fields.AddRow([nil]);
      fields.AddRow([lblBand,       cboBand,           lblDX,          edtDXQTH,         chkDXMult]);
      fields.AddRow([lblMode,       cboMode,           lblDomestic,    edtDomMultQTH,    chkDomesticMult]);
      fields.AddRow([lblFrequency,  edtFrequency,      lblPrefix,      edtPrefix,        chkPrefixMult]);
      fields.AddRow([lblDate,       dtpDateTime,       lblZone,        edtZone,          chkZoneMult]);
      fields.AddRow([nil,           nil,               lblName,        edtName,          chkNameSent]);
      fields.AddRow([lblComputerID, edtComputerID,     lblQTH,         edtQTHString,     chkInhibitMults]);
      fields.AddRow([lblQSOPoints,  edtQSOPoints,      lblWorkedState, edtWorkedState,   chkDupe]);
      (* What only a few contests receive is in the Contest Specific group
         (issues 486 and 571). *)
      fields.AddRow([lblOperator,   edtOperator,       lblWorkedSection, edtWorkedSection, chkDeleted]);
      fields.AddRow([lblNumberSent, edtNumberSent,     lblRSTSent,     edtRSTSent,       chkSAP]);
      fields.AddRow([lblNumberRcvd, edtNumberReceived, lblRSTReceived, edtRSTReceived,   chkXQSO]);

      (* The floors and gaps are the designed ones (.lfm): labels at 8 and 240,
         fields at 90 and 338, 135 wide, indicators at 480. *)
      fields.Measure(Px(8), [Px(75), Px(135), Px(90), Px(135), Px(90)],
                     [0, Px(7), Px(15), Px(8), Px(7)],
                     Px(2), Px(DROPDOWN_CHROME_96));
      fields.Place(Px(16), Px(24), Px(3), Px(17));

      lblCountryName.SetBounds(fields.ColLeft[2], fields.RowTop[0],
                               fields.ColLeft[3] + fields.ColWidth[3] - fields.ColLeft[2],
                               fields.RowHeight[0]);
      edtReceivedExchange.Width := fields.ColLeft[3] + fields.ColWidth[3] -
                                   edtReceivedExchange.Left;
      lblExchangeRefused.SetBounds(fields.ColLeft[1], fields.RowTop[2],
                                   fields.Right - fields.ColLeft[1],
                                   fields.RowHeight[2]);

      mine.AddRow([lblMyCall,    edtMyCall,    lblMyGrid, edtMyGrid,
                   lblMyState,   edtMyState,   lblMyCounty, edtMyCounty]);
      mine.AddRow([lblMySection, edtMySection, lblMyPark, edtMyPark,
                   lblMyCQZone,  edtMyCQZone,  lblMyITUZone, edtMyITUZone]);
      (* Schema 9: the rest of what the QSO sent, in the year's row and one
         more -- the group grows a row, the window does not grow wider than
         its widest label column needs. *)
      mine.AddRow([lblMyYearSent, edtMyYearSent, lblMyCheck, edtMyCheck,
                   lblMyPrec,     edtMyPrec,     lblMyFdClass, edtMyFdClass]);
      mine.AddRow([lblMyName,     edtMyName,     lblMyPostalCode, edtMyPostalCode,
                   lblMyFocNumber, edtMyFocNumber, lblMyPrefecture, edtMyPrefecture]);
      (* Schema 14: the power class opens a fifth row; schema 15's member
         number joins it. *)
      mine.AddRow([lblMyPowerClass, edtMyPowerClass, lblMyMemberNo, edtMyMemberNo,
                   nil, nil, nil, nil]);
      mine.Measure(Px(6), [Px(52), Px(76), Px(52), Px(76), Px(52), Px(76), Px(52), Px(76)],
                   [0, Px(2), Px(10), Px(2), Px(10), Px(2), Px(10), Px(2)],
                   Px(2), Px(DROPDOWN_CHROME_96));
      mine.Place(Px(4), Px(28), Px(4), Px(17));

      (* CONTEST SPECIFIC: the our-station group's columns, floors and gaps.
         ONLY THE BOXES THE QSO'S CONTEST STATES are laid out (issue 486):
         they are packed from the left, four to a row, in Tab order, so a
         contest that states one box does not show it after empty cells. A hidden box is not measured. TFieldGrid
         itself measures every cell it holds, on purpose (btnDeliveries is
         measured hidden), so the skip is made here, by not adding a hidden
         box. A box can change cell between loads (the form is reused), so
         the MinWidth an earlier Place left on it is cleared first. *)
      specificShown := grpContestSpecific.Visible;
      specificNeed := 0;
      specificFrameW := 0;
      specificFrameH := 0;
      if specificShown then
         begin
         n := 0;
         FlushSpecificRow;
         AddSpecific(lblTenTen,     edtTenTen);
         AddSpecific(lblITURegion,  edtITURegion);
         AddSpecific(nil,           chkRcvdIsClubMember);
         AddSpecific(lblPrecedence, edtPrecedence);
         AddSpecific(lblCheck,      edtCheck);
         AddSpecific(lblClass,      edtClass);
         AddSpecific(lblChapter,    edtChapter);
         AddSpecific(lblAge,        edtAge);
         AddSpecific(lblPower,      edtPower);
         AddSpecific(lblPrefecture, edtPrefecture);
         AddSpecific(lblPostalCode, edtPostalCode);
         FlushSpecificRow;
         edtReceivedParks.Constraints.MinWidth := 0;
         (* The parks have a row of their own: the box is widened below to the
            group's right edge, because a list is long. *)
         if edtReceivedParks.Visible then
            begin
            specific.AddRow([lblReceivedParks, edtReceivedParks]);
            end;
         specific.Measure(Px(6), [Px(52), Px(76), Px(52), Px(76), Px(52), Px(76), Px(52), Px(76)],
                          [0, Px(2), Px(10), Px(2), Px(10), Px(2), Px(10), Px(2)],
                          Px(2), Px(DROPDOWN_CHROME_96));
         specific.Place(Px(4), Px(28), Px(4), Px(17));

         specificFrameW := grpContestSpecific.Width - grpContestSpecific.ClientWidth;
         specificFrameH := grpContestSpecific.Height - grpContestSpecific.ClientHeight;
         specificNeed := Max(specific.Right + Px(6),
                             TextWidthInFont(grpContestSpecific.Font, grpContestSpecific.Caption) + Px(16)) +
                         specificFrameW;
         end;

      (* The group's frame, read from the group as it is now: the caption band
         and borders differ by widget set. *)
      frameW := grpMyStation.Width - grpMyStation.ClientWidth;
      frameH := grpMyStation.Height - grpMyStation.ClientHeight;
      groupNeed := Max(mine.Right + Px(6),
                       TextWidthInFont(grpMyStation.Font, grpMyStation.Caption) + Px(16)) +
                   frameW;

      ClientWidth := Max(fields.Right + Px(11),
                         Px(8) + Max(groupNeed, specificNeed) + Px(8));
      (* The five buttons side by side, for a language with long words. *)
      ClientWidth := Max(ClientWidth,
                         ButtonWidth(btnDeliveries) + ButtonWidth(btnPlayQso) +
                         ButtonWidth(btnPlayRecording) + ButtonWidth(btnSave) +
                         ButtonWidth(btnCancel) + Px(50));

      (* No stated box: no group, and the our-station group hangs from the
         fields, as it did before the group existed. *)
      myStationTop := fields.Bottom + Px(8);
      if specificShown then
         begin
         grpContestSpecific.SetBounds(Px(8), fields.Bottom + Px(8), ClientWidth - Px(16),
                                      specific.Bottom + Px(9) + specificFrameH);
         if edtReceivedParks.Visible then
            begin
            edtReceivedParks.Width := ClientWidth - Px(16) - specificFrameW -
                                      edtReceivedParks.Left - Px(6);
            end;
         myStationTop := grpContestSpecific.Top + grpContestSpecific.Height + Px(8);
         end;
      grpMyStation.SetBounds(Px(8), myStationTop,
                             ClientWidth - Px(16), mine.Bottom + Px(9) + frameH);

      (* THE BUTTONS, UNDER BOTH GROUPS: Deliveries and the two Play buttons at the
         left, Save and Cancel at the right, the default where the desktop wants it. *)
      PlaceButton(btnDeliveries, Px(8));
      if btnDeliveries.Visible then
         begin
         PlaceButton(btnPlayQso, btnDeliveries.Left + ButtonWidth(btnDeliveries) + Px(6));
         end
      else
         begin
         PlaceButton(btnPlayQso, Px(8));
         end;
      PlaceButton(btnPlayRecording, btnPlayQso.Left + ButtonWidth(btnPlayQso) + Px(6));
      if DefaultButtonGoesLast then
         begin
         PlaceAtRight(btnCancel, btnSave);
         end
      else
         begin
         PlaceAtRight(btnSave, btnCancel);
         end;
      FitHeightToContent;

      widths := UnicodeFormat('%d/%d/%d/%d/%d', [fields.ColWidth[0], fields.ColWidth[1],
                                          fields.ColWidth[2], fields.ColWidth[3],
                                          fields.ColWidth[4]]);
   finally
      specific.Free;
      mine.Free;
      fields.Free;
   end;

   (* KEEP THE CENTRE. A first open was centred over the main window before
      OnShow (ShowModalOverWin32Parent), and a later one is where the operator
      left it; growing about the centre keeps both true. Unchanged size, no
      move -- which is what makes this safe to run on every show. *)
   if (Width <> oldW) or (Height <> oldH) then
      begin
      SetBounds(centreX - Width div 2, centreY - Height div 2, Width, Height);
      end;

   (* REPORTED, the NewContest "grew" diagnostic: which column set the width
      is what a bench screenshot cannot say. *)
   if (logger <> nil) and logger.IsDebugEnabled then
      begin
      logger.Debug('[EditQSO] layout: columns %s, form %dx%d (was %dx%d)',
                   [widths, Width, Height, oldW, oldH]);
      end;
end;

// ------------------------------------------------------------------- the form
// THE CAPTIONS OF THE OUR-STATION GROUP COME FROM uAppStrings, so they are
// translatable; the .lfm text is a designer placeholder (uServerLogForm's
// pattern). The group's own caption is set with the values, in
// EditQSOShowMyFacts, because it says where they came from.
procedure AssignMyStationCaptions(aForm: TfrmEditQSO);
begin
   aForm.lblMyCall.Caption := SEditQSOMyCall;
   aForm.lblMyGrid.Caption := SEditQSOMyGrid;
   aForm.lblMyState.Caption := SEditQSOMyState;
   aForm.lblMyCounty.Caption := SEditQSOMyCounty;
   aForm.lblMySection.Caption := SEditQSOMySection;
   aForm.lblMyPark.Caption := SEditQSOMyPark;
   aForm.lblMyCQZone.Caption := SEditQSOMyCQZone;
   aForm.lblMyITUZone.Caption := SEditQSOMyITUZone;
   aForm.lblMyYearSent.Caption := SEditQSOMyYearSent;
   (* Schema 9: named as Preferences names them (StationFactCaption). *)
   aForm.lblMyCheck.Caption := LclText(StationFactCaption(sfCheck));
   aForm.lblMyPrec.Caption := LclText(StationFactCaption(sfPrec));
   aForm.lblMyFdClass.Caption := LclText(StationFactCaption(sfFdClass));
   aForm.lblMyName.Caption := LclText(StationFactCaption(sfName));
   aForm.lblMyPostalCode.Caption := LclText(StationFactCaption(sfPostalCode));
   aForm.lblMyFocNumber.Caption := LclText(StationFactCaption(sfFocNumber));
   aForm.lblMyPrefecture.Caption := LclText(StationFactCaption(sfPrefecture));
   aForm.lblMyPowerClass.Caption := LclText(StationFactCaption(sfPowerClass));
   aForm.lblMyMemberNo.Caption := LclText(StationFactCaption(sfMemberNo));
end;

procedure TfrmEditQSO.AssignReceivedCaptions;
begin
   (* The worked station's member number (rcvd_member_no; formerly "Ten Ten
      Number"). The same words as our own member number in the "Our station"
      group, a different group, so they read apart on screen. The component
      keeps its name, lblTenTen, as the field id table does. *)
   lblTenTen.Caption := SEditQSOMemberNumber;
   chkRcvdIsClubMember.Caption := SEditQSORcvdIsClubMember;
   lblReceivedParks.Caption := SEditQSOParksWorked;
   lblReceivedExchange.Caption := SEditQSOReceivedExchange;
   lblExchangeRefused.Font.Color := RoleColor(crErrorText);
   lblWorkedState.Caption := SEditQSOWorkedState;
   lblWorkedSection.Caption := SEditQSOWorkedSection;
end;

procedure TfrmEditQSO.HandleShow(Sender: TObject);
begin
   AssignMyStationCaptions(Self);
   (* The .lfm text is a placeholder: the catalogue is the one route. Before
      FitLayout, which measures it. *)
   btnDeliveries.Caption := SEditQSODeliveriesButton;
   btnPlayQso.Caption := LclText(SMenuPlayQso);
   btnPlayRecording.Caption := LclText(SMenuPlayOriginalRecording);
   lblRecording.Visible := False;   (* the last QSO's *)
   miChangeOperatorAll.Caption := SEditQSOChangeOperatorAll;
   grpContestSpecific.Caption := SEditQSOContestSpecific;
   lblITURegion.Caption := SEditQSOITURegion;
   AssignReceivedCaptions;

   // LoadQSOIntoEditForm answers False for the records this dialog refuses to
   // edit -- a note, a skipped QSO, anything that is not rkQSO, or a log that
   // will not open.  The Win32 version expressed each of those as `goto 1`
   // into the WM_CLOSE arm; here they are one boolean.
   if not LoadQSOIntoEditForm then
      begin
      Close;
      Exit;
      end;

   (* Known to have no short version: Play QSO plays the original, so one
      button does. *)
   btnPlayRecording.Visible := OffersOriginalRecording(IndexOfItemInLogForEdit);

   (* AFTER the load, which fills the drop-downs, the radio label and the
      our-station caption the columns are measured from. *)
   FitLayout;
   (* FitLayout grows the window about its centre, which undoes the work-area
      check ShowModalOverWin32Parent made before the show: at 1280x800 the
      title bar opened at -17 (issue 492). Here, not in FitLayout, because
      the layout test shows the form off screen on purpose. *)
   FitFormToWorkArea(Self);

   // Save starts DISABLED and every field's OnChange turns it on, exactly as
   // the WM_COMMAND EN_CHANGE / CBN_SELCHANGE / BN_CLICKED arm did.
   //
   // This line said True, which is what the comment above it has always said it
   // should not (bench, NY4I 2026-08-20: "Save was already enabled upon dialog
   // open and I was prompted to save upon close even though I changed
   // nothing").  D7 enables it only from that message arm --
   // EnableWindowTrue(hwnddlg, FLD_SAVE_BUTTON) -- so this was a port
   // regression, not a design choice.
   //
   // AND IT IS THE DIRTY FLAG, which is why it is worth more than it looks:
   // the dialog has no other record of whether anything changed, and
   // HandleCloseQuery below asks this button whether to confirm.  Enabling it
   // on open did not just offer a pointless Save -- it destroyed the only
   // change-tracking the dialog has.
   btnSave.Enabled := False;
   EditQSOSetFocusTo(FLD_CALLSIGN);
end;

procedure TfrmEditQSO.HandleClose(Sender: TObject; var Action: TCloseAction);
begin
   Action := caHide;
   AfterEditQSOClosed;
end;

procedure TfrmEditQSO.FieldChanged(Sender: TObject);
begin
   btnSave.Enabled := True;
end;

procedure TfrmEditQSO.CallsignChanged(Sender: TObject);
begin
   // The country, prefix and DX QTH follow the callsign as it is typed. That
   // was the EN_CHANGE arm; it is one handler now because only one control
   // ever reached it.
   CallsignChangedInEditForm;
   btnSave.Enabled := True;
end;

// "Save changes?", when CONFIRM EDIT CHANGES asks for it. True to go ahead.
//
// ONE PLACE, because there are now two ways to reach a save -- the button, and
// answering Yes on the way out -- and the question must be asked once per
// operator action. It used to live inside SaveQSOToEditableLog; see the note
// there for why a routine that writes to the contest log should not be the one
// asking.
function TfrmEditQSO.ConfirmSave: boolean;
begin
   Result := (not Settings.Log.ConfirmEditChanges) or
             (YesOrNo(TC_SAVECHANGES) = IDyes);
end;

procedure TfrmEditQSO.btnSaveClick(Sender: TObject);
begin
   // A read-only log: refused before "Save changes?" is asked, since Yes could
   // only be refused. The window stays open with the changes in it.
   if EditRefusedByReadOnlyLog then
      begin
      Exit;
      end;

   if not ConfirmSave then
      begin
      Exit;
      end;

   if SaveQSOToEditableLog then
      begin
      // Not dirty any more, so HandleCloseQuery does not ask a second time for
      // the same action. The button's enabled state IS the dirty flag.
      btnSave.Enabled := False;
      Close;
      end;
end;

procedure TfrmEditQSO.miChangeOperatorAllClick(Sender: TObject);
begin
   (* Refused while this QSO holds unsaved edits: a correction can change
     this QSO's row, and closing over it would lose them. *)
   if btnSave.Enabled then
      begin
      ShowMessage(SEditQSOChangeOperatorSaveFirst);
      Exit;
      end;
   (* The QSO on screen is stale once logged contacts were corrected: close
     without saving, so it cannot write the old operator back. *)
   if ShowContestValues(cvoOperator) then
      begin
      Close;
      end;
end;

procedure TfrmEditQSO.btnCancelClick(Sender: TObject);
begin
   // Nothing but Close: the confirmation belongs to HandleCloseQuery, which
   // covers Escape and the window's X as well. Asking here would leave the
   // other two routes silent, which is the state this replaced.
   Close;
end;

// Escape, Cancel and the window's X all arrive here -- Escape because
// btnCancel has Cancel = True in the .lfm, so it raises btnCancelClick.
//
// NEW BEHAVIOUR, and worth saying so plainly: D7 did NOT do this. Its WM_CLOSE
// was a bare EndDialog(hwnddlg, 0) and discarded silently. Requested by NY4I on
// the bench 2026-08-20 ("I do have edit confirm enabled so when I change a
// field and hit esc, I should be prompted"), and gated on the same
// CONFIRM EDIT CHANGES setting so an operator who turned it off still gets the
// old silent discard.
//
// It costs nothing to track because btnSave.Enabled already answers "has
// anything changed" -- provided OnShow leaves it False, which is what the
// regression above was about.
procedure TfrmEditQSO.HandleCloseQuery(Sender: TObject; var CanClose: boolean);
begin
   CanClose := True;

   if not btnSave.Enabled then
      begin
      // Nothing changed. Close without a word, exactly as before.
      Exit;
      end;

   if not Settings.Log.ConfirmEditChanges then
      begin
      Exit;
      end;

   // A READ-ONLY LOG (a full disk, a write error, or a locked log opened
   // read-only) CANNOT TAKE THE EDIT, so "Save changes?" is not asked: Yes
   // would be refused and, refused, would keep the window from ever closing.
   // The status line says why, and the window closes.
   if EditRefusedByReadOnlyLog then
      begin
      Exit;
      end;

   if YesOrNo(TC_SAVECHANGES) = IDno then
      begin
      // Discard. This is the answer that throws the edits away, and it is the
      // one D7 gave silently.
      Exit;
      end;

   // Yes -- write it. A save that FAILS must not close: the operator would lose
   // the edit to a validation refusal they never saw resolved.
   CanClose := SaveQSOToEditableLog;
   if CanClose then
      begin
      btnSave.Enabled := False;
      end;
end;

// The probe for one edit box: longer than any limit it declares, so a limit
// that wrongly applies to a programmatic set shows up as a short read-back.
// Uppercase and digits only, because CharCase and NumbersOnly legitimately
// transform input and this routine is not testing those.
function ProbeFor(const aEdit: TCustomEdit): string;
const
  LETTERS = 'ABCDEFGHIJKLMNOPQRSTUVWXYZABCDEFGHIJKLMNOPQRSTUVWXYZ';
  DIGITS  = '12345678901234567890123456789012345678901234567890';
var
  want: integer;
  src: string;
begin
   want := 20;
   if aEdit.MaxLength > 0 then
      begin
      want := aEdit.MaxLength + 5;
      end;

   if (aEdit is TEdit) and TEdit(aEdit).NumbersOnly then
      begin
      src := DIGITS;
      end
   else
      begin
      src := LETTERS;
      end;

   if want > Length(src) then
      begin
      want := Length(src);
      end;
   Result := Copy(src, 1, want);
end;

function EditQSOFieldRoundTrip(aReport: TStrings): integer;
var
  i: integer;
  c: TControl;
  name: string;
  probe, back: string;
  whenSet, whenBack: TDateTime;
begin
   Result := 0;

   // The truncation this exists to catch only happens once the control has a
   // handle, so realise the form and every child WITHOUT showing it.
   EditQSOForm.HandleNeeded;

   for i := Low(EDITQSO_FIELDS) to High(EDITQSO_FIELDS) do
      begin
      c := FieldControl(EDITQSO_FIELDS[i].Id);
      name := Format('%s (id %d)', [EDITQSO_FIELDS[i].Name, EDITQSO_FIELDS[i].Id]);

      if c = nil then
         begin
         aReport.Add(name + ': no control -- Lint-EditQSOTemplate should have caught this');
         Inc(Result);
         Continue;
         end;

      if c is TWinControl then
         begin
         TWinControl(c).HandleNeeded;
         end;

      if c is TCustomEdit then
         begin
         probe := ProbeFor(TCustomEdit(c));
         EditQSOSetText(EDITQSO_FIELDS[i].Id, probe);
         back := EditQSOGetText(EDITQSO_FIELDS[i].Id);

         if back <> probe then
            begin
            aReport.Add(Format('%s: set %d char(s) %s, read back %d %s',
              [name, Length(probe), QuotedStr(probe), Length(back), QuotedStr(back)]));
            Inc(Result);
            end;
         end
      else if c is TCheckBox then
         begin
         EditQSOSetCheck(EDITQSO_FIELDS[i].Id, True);
         if not EditQSOGetCheck(EDITQSO_FIELDS[i].Id) then
            begin
            aReport.Add(name + ': set True, read back False');
            Inc(Result);
            end;

         EditQSOSetCheck(EDITQSO_FIELDS[i].Id, False);
         if EditQSOGetCheck(EDITQSO_FIELDS[i].Id) then
            begin
            aReport.Add(name + ': set False, read back True');
            Inc(Result);
            end;
         end
      else if c is TSearchBox then
         begin
         EditQSOClearItems(EDITQSO_FIELDS[i].Id);
         EditQSOAddItem(EDITQSO_FIELDS[i].Id, 'ZERO');
         EditQSOAddItem(EDITQSO_FIELDS[i].Id, 'ONE');
         EditQSOAddItem(EDITQSO_FIELDS[i].Id, 'TWO');
         EditQSOSetItemIndex(EDITQSO_FIELDS[i].Id, 2);

         if EditQSOGetItemIndex(EDITQSO_FIELDS[i].Id) <> 2 then
            begin
            aReport.Add(Format('%s: set item index 2, read back %d',
              [name, EditQSOGetItemIndex(EDITQSO_FIELDS[i].Id)]));
            Inc(Result);
            end;
         end
      else if c is TDateTimePicker then
         begin
         // A date and a time together, which is the whole point of this field:
         // the defect it replaced showed only the hour.
         whenSet := EncodeDate(2024, 11, 23) + EncodeTime(23, 46, 17, 0);
         EditQSOSetDateTime(whenSet);
         whenBack := EditQSOGetDateTime;

         // One second of tolerance: the control stores whole seconds.
         if Abs(whenBack - whenSet) > (1 / (24 * 60 * 60)) then
            begin
            aReport.Add(Format('%s: set %s, read back %s',
              [name, FormatDateTime('yyyy-mm-dd hh:nn:ss', whenSet),
                     FormatDateTime('yyyy-mm-dd hh:nn:ss', whenBack)]));
            Inc(Result);
            end;
         end;
      // TLabel and TButton carry no operator value; nothing to round-trip.
      end;
end;

function RunEditQSOFieldCheck: integer;
var
  report: TStringList;
begin
   report := TStringList.Create;
   try
      try
         Result := EditQSOFieldRoundTrip(report);

         if Result = 0 then
            begin
            report.Insert(0, Format('OK: %d field(s) round-tripped.',
              [Length(EDITQSO_FIELDS)]));
            end
         else
            begin
            report.Insert(0, Format('FAIL: %d field(s) did not survive a set/get.',
              [Result]));
            end;
      except
         on E: Exception do
            begin
            // An exception here IS the finding, and the process must not exit 0
            // because the check never ran.
            report.Add('EXCEPTION: ' + E.ClassName + ': ' + E.Message);
            Result := -1;
            end;
      end;

      try
         report.SaveToFile('editqso-fieldcheck.txt');
      except
         // A report we cannot write does not change the verdict.
         on E: Exception do ;
      end;
   finally
      report.Free;
   end;
end;

procedure ShowEditQSO;
begin
   // The try/except is permanent and deliberate: under FPC an exception that
   // escapes into the main loop is a bare RTE with no class, and it takes the
   // contest log down with it.
   try
      // Every caller is still a raw Win32 window -- the main window, Log Edit
      // or Log Search -- and Screen.DisableForms walks LCL forms only, so
      // without this the parent stays clickable underneath a modal.
      ShowModalOverWin32Parent(EditQSOForm);
   except
      on E: Exception do
         begin
         if logger <> nil then
            begin
            logger.Error('ShowEditQSO failed: ' + E.ClassName + ': ' + E.Message);
            end;
         end;
   end;
end;

end.
