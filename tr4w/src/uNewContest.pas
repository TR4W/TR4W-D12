{
 Copyright Dmitriy Gulyaev UA4WLI 2015.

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
 }
unit uNewContest;
{$I tr4w.inc}
{$IMPORTEDDATA OFF}
interface

uses
  TF,
  VC,
  (* LCLType, not Windows (2026-09-08): only TYPES and constants were
    wanted here, and LCLType declares them -- on Windows AS the Windows
    declarations, so no signature moves. *)
  LCLType,
  System.UITypes,     (* TModalResult -- TakenLogOutcome reads the question's answer *)
  uContestBase,       // TNewContestField, TNewContestPrompts -- M9a
  Tree,
  LogDupe,
  LogGrid,
  PostUnit,
  uGradient,
  uCallSignRoutines,
  utils_file,
  Messages
  ,
  uTR4WStrings,
  utils_text,
  LCLStrConsts,
  uNewContestForm;     // TfrmNewContest -- the designed form this unit drives
(* ~~InitialCommands~~ IS GONE -- M9a, 2026-10-02. The fields the dialog may
  ask for are uContestBase.TNewContestField now, because a contest names them
  (TContestBase.DescribeNewContestPrompts) and a contest class may not reach
  into this unit. Same members, same order. *)

{ GONE WITH THE DIALOG PROCEDURE (2026-08-28): NewContestDlgProc itself,
  NewSelectContestListBoxProc -- a list box SUBCLASSED to catch Enter -- and
  ChangeDir and StartContestFromListbox, which existed to drive DlgDirListA
  and DlgDirSelectExA around a filesystem the brief says this dialog should
  not be browsing. See TfrmNewContest.PopulateFiles. }
type
   (* WHAT OK ON A NEW CONTEST CAME TO (issue 276). nloCreate: a new log, its
     choices queued. nloOpenExisting: a log for that contest, date and callsign
     already existed and the operator chose to open it -- nothing queued.
     nloCancel: back to the dialog -- nothing queued, no file. *)
   TNewLogOutcome = (nloCreate, nloOpenExisting, nloCancel);

procedure BeginNewContest;
procedure ClearFields;
(* Queues what the form holds and answers the new contest's log file in aFile.
  It writes no global: the startup caller puts the answer in TR4W_CFG_FILENAME,
  and File > Open Log must not, because the running contest's writers read
  that name (issue 228).

  WHEN THE NAME IS TAKEN IT ASKS (issue 276): create a new log under the next
  free numbered name (uLogNaming.FirstFreeLogFileName), open the existing one
  (aFile is that log), or cancel (aFile is ''). It never overwrites or deletes
  a file. Only nloCreate leaves anything queued.

  aOpenContest is RunNewContestDialog's: the files the running contest was
  opened from. When the taken name IS one of them, Open existing is not
  offered -- it could only answer "already open" (2026-11-11). *)
function SaveNewContest(out aFile: string;
                        const aOpenContest: array of string): TNewLogOutcome;

(* Is aFile one of the files the running contest was opened from? The same
  comparison File > Open Log makes (uOpenLogRelaunch.IsSameLogFile). An empty
  aOpenContest -- startup -- answers False. *)
function IsOneOfOpenContestFiles(const aFile: string;
                                 const aOpenContest: array of string): boolean;

(* THE TAKEN-NAME QUESTION'S ANSWER, read by modal result (never by button
  position): mrYes is Create new log, mrNo is Open existing log, anything
  else -- Cancel, Escape, closing the box -- is Cancel. When the taken log is
  the one open (aTakenIsOpen) Open existing is never the answer, whatever
  arrives: that button is not offered, and opening the open log does nothing
  visible. *)
function TakenLogOutcome(aAnswer: TModalResult;
                         aTakenIsOpen: boolean): TNewLogOutcome;
procedure DisplayCheckBox(Text: string);
(* aRowLabel: the row's label when the contest names one, else '' for the
  field's command name. The command queued is the field's either way. *)
procedure SetCommentAndEnableEditControl(comment: string; EditControl: TNewContestField;
                                         const aRowLabel: string = '');
procedure DisplayInitialCommand(Command: TNewContestField; const aRowLabel: string = '');
//procedure FillMyStateComboBox;


// the open-configuration / new-contest dialog shown at startup.
//
// THE SEAM for the Win32-to-LCL migration (Phase 1, 2026-08-17): the caller
// no longer knows this is a Win32 modal dialog, only that the window opens.
// When the dialog becomes an LCL form, this body changes and nothing else
// does. Deliberately here, in the unit that owns the DlgProc, rather than at
// the call site.
procedure ShowNewContest;

(* THE DIALOG, FOR ANY CALLER -- issue 228. Shows it modally in aMode and
  answers what the operator chose, with the file in aFile ('' and nccNone
  for Cancel). It writes NO global and ends nothing: ShowNewContest turns the
  answer into startup's TR4W_CFG_FILENAME, and File > Open Log into a restart.

  aOpenContest names the files the running contest was opened from (its log,
  and the file it was started on); the Last Contest button is hidden when it
  names one of them, because choosing it could only answer "already open".
  At startup there is none. For nccCreate the choices are queued in
  uNewContestCommands, exactly as at startup.

  OK ON A NEW CONTEST CAN ANSWER nccOpenSelected (issue 276): when its log
  name is taken and the operator chooses Open existing log, the answer is that
  log, as if its row had been chosen, with nothing queued. Cancel on that
  question shows the dialog again. When the taken log is one of aOpenContest
  Open existing is not offered, so this never answers the open log
  (2026-11-11). *)
function RunNewContestDialog(aMode: TNewContestDialogMode;
                             const aOpenContest: array of string;
                             out aFile: string): TNewContestChoice;

(* THE FILE EACH ANSWER MEANS -- the one mapping both callers use: the
  selected or browsed file, the last contest, the new contest's log; ''
  for nccNone. *)
function NewContestResultFile(aChoice: TNewContestChoice;
                              const aSelectedFile, aLatestFile,
                                    aCreatedFile: string): string;

(* THE DIALOG'S RULES ON A FORM THE CALLER MADE -- what ShowNewContest does
  around ShowModal, split out so a test can drive the real rules on a form
  it never shows (issue 217). Attach makes aForm the dialog and hangs this
  unit's handlers on it; Detach takes them down and forgets the contest's
  state, and does not free the form.

  aDomDir is the folder a contest's county file is read from: '' is the
  shipped dom folder (uAppPaths.ShippedDomFilePath), which is what the
  program passes and what set-up's in-state test reads. A test names the
  tree's target\dom, which is not DataDir off Windows. *)
procedure AttachNewContestForm(aForm: TfrmNewContest; const aDomDir: string = '');
procedure DetachNewContestForm;

(* QUEUES WHAT THE CONTEST'S ROWS HOLD -- SaveNewContest's row loop: every
  row the contest asked for, and every CATEGORY row, as the command it
  stands for and the value it holds. *)
procedure QueueNewContestRows;

(* THE COMMAND ROW aRow IS QUEUED AS, which its label does not say: the row
  labeled "State you are in" is MY STATE. For a test. *)
function QueuedCommandOfRow(aRow: integer): string;

(* tr4w.exe /NEWCONTESTPROMPTS <out-file> -- WHAT NEW CONTEST ASKS, FOR EVERY
  CONTEST, one line each:

     contest id|active (1/0)|"I am in" box (1/0)|asked;...|asked when ticked;...

  where each asked entry is the command the dialog queues for that row. The
  per-contest export test reads it, so a test case cannot answer a question
  the dialog never asks (issue 390). The CATEGORY rows and MY CALL are asked
  of every contest and are not listed. Returns the process exit code. *)
function WriteNewContestPromptList(const aOutFile: string): integer;

implementation
uses
   (* SetCharBuffer / CharBufferText -- a fixed AnsiChar buffer written
     and read through its OWN bounds, replacing StrPCopy and
     PAnsiChar(@buf[0]). *)
  uAppPaths,   // DatabasesDir, ContestDir -- where an operator's logs live
  SysUtils,            // Format, Trim, FreeAndNil -- the RTL, not TF shims
  DateUtils,           // LocalTimeToUniversal -- the UTC instant of a log's name
  Classes,             (* TStringList -- WriteNewContestPromptList *)
  StrUtils,            (* IfThen -- the same *)
  uCrashLog,           (* EarlyTrace -- /NEWCONTESTPROMPTS runs before tr4w.log *)
  uFileText,           (* TryWriteAllTextUTF8 -- its output file *)
  Controls,            // mrOk -- the modal results
  Dialogs,             (* QuestionDlg -- a taken log name, asked natively (issue 276) *)
  uCaptionText,        (* DisplayedText -- a box caption quoted in a question (issue 167) *)
  uLatestContest,     (* TLatestContest -- the last contest, as its log describes it *)
  MainUnit,
  uRadioConfigApply,   // GetLatestConfigFile -- the last contest, from tr4w.json
  uCFG,
  uSettingsModel,      // Settings -- the destination, never assigned from here
  (* StartupMainCallsign + TR4WConfigFileName: this dialog runs BEFORE the
    settings object is loaded, so the callsign it offers has to come from the
    file. See PrepareForm. *)
  uTR4WConfigFile,
  uNewContestCommands, // the dialog's choices, applied at startup after the station load
  (* The log file name and its rule -- one artifact, one directory. *)
  uLogNaming,                // SetCFGCommandValue -- the one route to a [COMMANDS] value
  (* ContestIdentity -- the chosen contest, asked what to prompt for (M9a). *)
  uContestRegistry,
  uAppStrings,         // SNewContestHostArea* -- issue 217
  uDomFileKeys,        // DOM_EXTENSION -- the county file's name, as set-up builds it
  uPOTAReference,      (* TPOTAParkArray *)
  uPOTAParkChoice,     (* ParksForDisplay *)
  uPOTAActivation,     (* ParkStateQuestion -- the state of the parks (issue 400) *)
  uPOTAListOffer,      (* OfferParkListDownloadOnce *)
  uNewContestHostArea, // THostAreaPlaces, HostAreaOutsideRefusal -- issue 217
  uNewContestHome,     (* HomeHoldsCall, IAmInVerdict -- issue 167 *)
  uCTYDAT,             (* ctyLocateCall, ctyLoadInCountryFile -- issue 167 *)
  FCONTEST,            (* ResolveCountryFile -- the country file, before set-up *)
  uOpenLogRelaunch;    (* IsSameLogFile -- is the last contest the open one (issue 228) *)

const

  CSAS                                  = 9;
  InitialCommandsSA2                    : array[1..CSAS] of string = (
    '',
    '',
    // Issue #976: CATEGORY-OVERLAY removed -- it was only a dangling label
    // (no control was ever created for it).  Restore it as a real drop-down
    // when the New Contest dialog is rebuilt in modern Delphi.
    '',
    'CATEGORY-ASSISTED',
    'CATEGORY-BAND',
    'CATEGORY-MODE',
    'CATEGORY-OPERATOR',
    'CATEGORY-POWER',
    'CATEGORY-TRANSMITTER');

  InitialCommandsSA                     : array[TNewContestField] of string =
    (
    'MY CHECK',
    'MY FD CLASS',
    'MY GRID',
    'My FOC NUMBER',
    'MY IOTA',
    'MY NAME',
    'MY PARK',
    'MY PREC',
    'MY QTH',
    'MY SECTION',
    'MY STATE',
    'MY ZONE',
    'MY POSTAL CODE',
    'MY LICENSE YEAR',
    'MY PREFECTURE',
    'MY POWER CLASS',
    'MY POWER',
    'MY MEMBER NO'
    );

var
  NewContestDisplayedCommands           : integer;
  (* WHICH FIELD EACH CONTEST ROW HOLDS -- Q104. DisplayInitialCommand hands
    rows out in order and records the field here, so BeginNewContest can ask
    the contest about a row's value by what it IS, not by its caption. Only
    1..NewContestDisplayedCommands are meaningful. *)
  NewContestRowFields                   : array[1..CSAS] of TNewContestField;
  (* THE WHOLE-VALUE PATTERN THE ROW'S PROMPT STATED ('' is anything) --
    TNewContestPrompt.Pattern, recorded by RenderPrompt beside the field.
    Cleared with the row by DisplayInitialCommand. *)
  NewContestRowPatterns                 : array[1..CSAS] of string;
  (* THE CONTEST'S OWN COMMENT for its rows (the prompt text), kept so a
    refusal shown in the same place can be taken down again -- Q104. *)
  NewContestPromptComment               : string;
  (* The rows last asked on choosing -- AskAgainIfTheCallChangedTheRows. *)
  ShownChoiceFields                     : string;
  AskingAgain                           : boolean;
  (* HAS A FIELD ROW ALREADY TAKEN THE CARET THIS PASS -- ShowContestPrompts
    resets it before rendering a contest's prompts; RenderPrompt's two
    field-taking branches (npkField, npkFieldWithComment) set it the first
    time and otherwise ask the form not to move focus for that row. See the
    note in ShowContestPrompts: without this, a contest asking two or more
    startup fields in sequence (WRT: MY NAME, then MY STATE) left the LAST
    one focused, because EnableRow / ShowRowEntry each move focus
    unconditionally when a row is shown, and the later call simply overwrote
    the earlier one before the operator ever saw it. *)
  NewContestFirstFieldRowFocused         : boolean;
//  NewContestAllowReturn                 : boolean;
  SelectedContest                       : TContestHandle;
  (* THE CHOSEN CONTEST'S "I AM IN <AREA>" BOX -- issue 217. Active only
    while the contest says its station's QTH depends on it
    (TContestBase.DescribeNewContestHostArea), its row was asked for and its
    county file gave places; otherwise the row stays free entry exactly as
    before. The places are owned here and freed by ForgetHostArea. *)
  HostAreaActive                        : boolean = False;
  HostArea                              : TNewContestHostArea;
  HostAreaRow                           : integer = 0;
  HostAreaPlaces                        : THostAreaPlaces = nil;
  (* Where the county file is read from -- see AttachNewContestForm. *)
  NewContestDomDir                      : string = '';
  (* THE STATE ROW OF A PARK ACTIVATION -- issue 400. It follows the parks:
    shown as a list, as a box, or not at all (ShowParkState). 0 while the
    contest asks for none.
      ParkStateAsked   what it was last set up for, so a change that leaves the
                       question as it was does not clear the answer
      ParkStatePrompt  the contest's text for typing it
      ParkStateLabel   the row's label *)
  ParkStateRow                          : integer = 0;
  ParkStateAsked                        : string = '';
  ParkStatePrompt                       : string = '';
  ParkStateLabel                        : string = '';
  ParkStateQuestionNow                  : TParkStateQuestion = psqNone;
  ParksShareNoState                     : boolean = False;
  (* THE REGION OF THE CHOSEN CONTEST'S "I AM IN" BOX, as its prompts named
    it (npkIAmIn); '' when it offers none -- issue 167. The box's own caption
    carries the accelerator, so the confirmation names the region. *)
  IAmInRegion                           : string = '';
  (* THE CAPTION OF A BOX THAT NAMES WHAT IS SENT RATHER THAN A PLACE
    (npkIAmInCaption), without its accelerator; '' otherwise -- issue 167,
    NY4I 2026-11-19. The check asks about it in its own words. A box of
    either kind sets one of the two and clears the other. *)
  IAmInCaption                          : string = '';

(* sfFLAG IS DELETED (2026-09-08), AND WITH IT AN EMPTY `const` BLOCK. It was DDL_ARCHIVE or DDL_READWRITE or
    DDL_DIRECTORY -- the flag set for a Win32 DlgDirList -- and NOTHING
    referenced it, checked with the comment-blanking reader. The dialog that
    would have used it is long converted; the constant was the only thing
    keeping this unit on the Windows unit. It was the only member of that
    const section, so the section goes too. *)

(* THE CONTEST-SPECIFIC PROMPTS ARE THE CONTEST'S -- M9a, 2026-10-02.

  Two `case SelectedContest of` statements stood here, ~240 lines of contest
  knowledge -- which contest wants a district code, which wants a DOK, which
  wants an oblast -- built up one contest at a time over years. They were
  lifted verbatim out of NewContestDlgProc in the LCL conversion; at M9a each
  arm moved, line for line, into its contest's class as
  TContestBase.DescribeNewContestPrompts, and this unit RENDERS what the
  contest says (docs/CONTEST_OWNERSHIP_DESIGN.md section 8.2m).

  NOTHING HERE NAMES A CONTEST. The last arms were the classless contests',
  in a ClasslessPrompts that is deleted: POTA's went to TContestPOTA
  (2026-10-13, design Q6), RSGB 1.8 MHz's and the UA4W Championship's to
  their classes (2026-10-14, design Q33 and Q28). *)

(* NO "I AM IN" BOX IS SHOWN -- both of its descriptions forgotten, so the
  check at OK asks about nothing (issue 167). *)
procedure ForgetIAmInBox;
begin
   IAmInRegion := '';
   IAmInCaption := '';
end;

(* THE STATE ROW, SET FOR THE PARKS CHOSEN SO FAR -- issue 400. Called when the
  row is asked for and again whenever a park is added or removed, or the park
  list arrives.

  THE KEYBOARD STAYS WHERE IT IS: the operator is choosing parks, and may have
  more to add. A state already given is kept when it is still possible. *)
procedure ShowParkState;
var
   states: TPOTAParkArray;
   choices: TStringList;
   parks: string;
   asked: string;
   given: string;
   wasFilledIn: boolean;
   hadKeepFocus: boolean;
   i: integer;
begin
   if (ParkStateRow = 0) or
      (frmNewContest.ParkListShown = nil) then
      begin
      Exit;
      end;

   parks := frmNewContest.ParkListShown.ParkList;
   wasFilledIn := ParkStateQuestionNow = psqKnown;
   ParkStateQuestionNow := ParkStateQuestion(parks, states, ParksShareNoState);
   asked := IntToStr(Ord(ParkStateQuestionNow)) + ':';
   for i := 0 to High(states) do
      begin
      asked := asked + states[i] + ',';
      end;
   if asked = ParkStateAsked then
      begin
      Exit;
      end;
   (* FIRST: filling the row raises the change event that calls this. *)
   ParkStateAsked := asked;
   given := frmNewContest.RowText(ParkStateRow);

   hadKeepFocus := frmNewContest.KeepFocus;
   frmNewContest.KeepFocus := True;
   try
      case ParkStateQuestionNow of
         psqNone:
            begin
            frmNewContest.HideRow(ParkStateRow);
            end;
         psqKnown,
         psqChoose:
            begin
            choices := TStringList.Create;
            try
               for i := 0 to High(states) do
                  begin
                  choices.Add(UTF8Encode(states[i]));
                  end;
               frmNewContest.ShowRowPick(ParkStateRow, ParkStateLabel, choices, choices);
            finally
               choices.Free;
            end;
            if ParkStateQuestionNow = psqKnown then
               begin
               given := states[0];
               end;
            frmNewContest.PickRowValue(ParkStateRow, given);
            end;
         psqType:
            begin
            (* A STATE TR4W FILLED IN IS NOT THE OPERATOR'S. It came from the
              parks chosen before, and the one just added is why it is asked. *)
            if wasFilledIn then
               begin
               given := '';
               end;
            frmNewContest.ShowRowEntry(ParkStateRow, ParkStateLabel);
            frmNewContest.SetRowText(ParkStateRow, given);
            end;
      end;
   finally
      frmNewContest.KeepFocus := hadKeepFocus;
   end;
end;

(* WHAT THE OPERATOR READS ABOUT THE STATE, '' when there is nothing to say.
  aConflict: the parks cannot all be right (no state in common); otherwise the
  state is only still to be given, which is no mistake. *)
function ParkStateNotice(out aConflict: boolean): string;
begin
   Result := '';
   aConflict := False;
   if (ParkStateRow = 0) or
      (frmNewContest.ParkListShown = nil) then
      begin
      Exit;
      end;
   if ParksShareNoState and (ParkStateQuestionNow = psqType) then
      begin
      Result := SParkStateNoneShared;
      aConflict := True;
      end
   else if Trim(frmNewContest.RowText(ParkStateRow)) = '' then
      begin
      if ParkStateQuestionNow = psqChoose then
         begin
         Result := SParkStateChoose;
         if Pos(',', frmNewContest.ParkListShown.ParkList) = 0 then
            begin
            Result := SParkStateChooseOnePark;
            end;
         end
      else if ParkStateQuestionNow = psqType then
         begin
         Result := ParkStatePrompt;
         end;
      end;
end;

(* A CHOSEN PARK THE LIST DOES NOT HOLD (issue 516, NY4I 2026-12-23: 'IS-2710'
  went in unseen). A caution and not a refusal: the park may be newer than the
  list. It stands as long as the park does. *)
function UnlistedParksNotice: string;
var
   unlisted: TPOTAParkArray;
begin
   Result := '';
   if frmNewContest.ParkListShown <> nil then
      begin
      unlisted := ParksNotInTheList(frmNewContest.ParkListShown.ParkList);
      if Length(unlisted) > 0 then
         begin
         Result := UnicodeFormat(SParkListNotInList, [ParksForDisplay(unlisted)]);
         end;
      end;
end;

(* THE NEXT ROW IS THE PARKS' STATE. The row is taken even while it is hidden,
  so it stands under the parks and its value is queued as MY STATE. *)
procedure TakeParkStateRow(const aPrompt: TNewContestPrompt);
begin
   Inc(NewContestDisplayedCommands);
   NewContestRowFields[NewContestDisplayedCommands] := aPrompt.Field;
   NewContestRowPatterns[NewContestDisplayedCommands] := aPrompt.Pattern;
   ParkStateRow := NewContestDisplayedCommands;
   ParkStatePrompt := aPrompt.Text;
   ParkStateLabel := aPrompt.RowLabel;
   ParkStateAsked := '';
   (* DIRECTLY UNDER THE CHOSEN PARKS, beside the note that asks for it
     (issue 501), not below the search and its matches. *)
   frmNewContest.PutRowUnderParks(ParkStateRow);
   ShowParkState;
end;

(* ONE STEP OF A CONTEST'S PROMPTS, ON THE FORM -- the five presentation
  helpers this unit always had, chosen by the step's kind. *)
(* THE PATTERN OF THE ROW HOLDING aField -- the prompt's, once it is rendered,
  so BeginNewContest can refuse a value the contest's pattern does not take.
  Every row is found, not only the newest: a comment step reuses the row its
  field already has. *)
procedure RecordRowPattern(aField: TNewContestField; const aPattern: string);
var
   i: integer;
begin
   for i := 1 to NewContestDisplayedCommands do
      begin
      if (i <= CSAS) and (NewContestRowFields[i] = aField) then
         begin
         NewContestRowPatterns[i] := aPattern;
         end;
      end;
end;

procedure RenderPrompt(const aPrompt: TNewContestPrompt);
var
   hadKeepFocus: boolean;
begin
   if aPrompt.InputType = nitParkState then
      begin
      TakeParkStateRow(aPrompt);
      Exit;
      end;

   case aPrompt.Kind of
      npkField:
         begin
         (* ONLY THE PASS'S FIRST FIELD ROW TAKES THE CARET -- see
           NewContestFirstFieldRowFocused. EnableRow (reached through
           DisplayInitialCommand) moves focus unconditionally when a row is
           shown, so a second or later field row in the same pass would
           otherwise overwrite the first row's focus before the operator
           ever saw it. *)
         hadKeepFocus := frmNewContest.KeepFocus;
         if NewContestFirstFieldRowFocused then
            begin
            frmNewContest.KeepFocus := True;
            end;
         try
            DisplayInitialCommand(aPrompt.Field, aPrompt.RowLabel);
         finally
            frmNewContest.KeepFocus := hadKeepFocus;
            end;
         NewContestFirstFieldRowFocused := True;
         RecordRowPattern(aPrompt.Field, aPrompt.Pattern);
         end;
      npkFieldWithComment:
         begin
         (* The dialog has ONE comment line. A contest declaring several
            startup fields (ALL JA: prefecture, then power class) would show
            only the last prompt, even with the caret in the first row, so a
            patterned prompt is added to the line rather than replacing it. *)
         (* Same focus guard as npkField above -- the WRT case this was
           found from (MY NAME, then MY STATE with its own comment) ends
           here, not in the npkField arm. *)
         hadKeepFocus := frmNewContest.KeepFocus;
         if NewContestFirstFieldRowFocused then
            begin
            frmNewContest.KeepFocus := True;
            end;
         try
            if (aPrompt.Pattern <> '') and (NewContestPromptComment <> '') then
               begin
               SetCommentAndEnableEditControl(NewContestPromptComment + ' ' + aPrompt.Text,
                                              aPrompt.Field, aPrompt.RowLabel);
               end
            else
               begin
               SetCommentAndEnableEditControl(aPrompt.Text, aPrompt.Field, aPrompt.RowLabel);
               end;
         finally
            frmNewContest.KeepFocus := hadKeepFocus;
            end;
         NewContestFirstFieldRowFocused := True;
         RecordRowPattern(aPrompt.Field, aPrompt.Pattern);
         (* THE CONTEST ASKS FOR PARKS, NOT A TEXT (issue 398): the row shows
           the park list, and it STARTS EMPTY (NY4I, 2026-12-21: "pre-filling
           is wrong so it should start clear"). An activator is usually in a
           different park each time, and a park left over from the last one
           would go into every contact of this log. *)
         if aPrompt.InputType = nitParkList then
            begin
            frmNewContest.ShowRowParks(NewContestDisplayedCommands);
            (* An activator, and the moment the list is wanted: it names the
              parks and says which state each is in (issue 400). *)
            OfferParkListDownloadOnce;
            end;
         end;
      npkIAmIn:
         begin
         IAmInRegion := aPrompt.Text;
         IAmInCaption := '';
         DisplayCheckBox(aPrompt.Text);
         end;
      npkIAmInCaption:
         begin
         IAmInRegion := '';
         IAmInCaption := string(DisplayedText(TCaption(aPrompt.Text)));
         frmNewContest.ShowIAmIn(aPrompt.Text);
         end;
   end;
end;

function EnsureCountryTableForIAmIn: boolean; forward;
procedure ShowContestPrompts(aTicked: boolean); forward;

(* THE CTY COUNTRY OF THE CALL IN THE DIALOG, '' while there is no usable
  call or no country table -- TNewContestPrompts.MyCountry's "not known". *)
function NewContestCallCountry: string;
var
   call: string;
   qth: QTHRecord;
begin
   Result := '';
   call := UpperCase(Trim(frmNewContest.MyCall));
   if (Length(call) >= 3)          and
      IsAGoodCall(CallString(call)) and
      EnsureCountryTableForIAmIn    and
      ctyLocateCall(CallString(call), qth) then
      begin
      Result := string(qth.CountryID);
      end;
end;

(* Which rows a contest asks on being chosen, as one comparable text. *)
function ChoiceFieldsText(aPrompts: TNewContestPrompts): string;
var
   i: integer;
begin
   Result := '';
   for i := 0 to aPrompts.ChoiceCount - 1 do
      begin
      Result := Result + IntToStr(Ord(aPrompts.Choice(i).Kind)) + ':' +
                IntToStr(Ord(aPrompts.Choice(i).Field)) + ';';
      end;
end;

(* DOES MY CALL NOW ASK FOR DIFFERENT ROWS? ARRL DX asks MY STATE of a W or VE
  call and MY POWER of any other. The rows are cleared and asked again only
  when the list itself differs, so typing in a call does not clear what the
  operator entered. A contest with an "I am in" box does not depend on the
  call, so its list never differs. *)
procedure AskAgainIfTheCallChangedTheRows;
var
   prompts: TNewContestPrompts;
   wanted: string;
begin
   if (SelectedContest = NoContest) or
      AskingAgain then
      begin
      Exit;
      end;
   prompts := TNewContestPrompts.Create;
   try
      prompts.MyCountry := NewContestCallCountry;
      ContestIdentity(SelectedContest).DescribeNewContestPrompts(prompts);
      wanted := ChoiceFieldsText(prompts);
   finally
      prompts.Free;
   end;
   if wanted <> ShownChoiceFields then
      begin
      (* CLEARING A ROW RAISES THE CHANGED EVENT THAT CALLED THIS, so without
        the flag it asked again inside itself and left rows labelled twice
        (found on the GUI test machine). And the keyboard stays in the call
        box: the operator is typing in it. *)
      AskingAgain := True;
      frmNewContest.KeepFocus := True;
      try
         ClearFields;
         frmNewContest.SetComment('');
         NewContestPromptComment := '';
         ShowContestPrompts(False);
      finally
         frmNewContest.KeepFocus := False;
         AskingAgain := False;
      end;
      end;
end;

(* WHAT THE CHOSEN CONTEST ASKS FOR AT ONE OF THE TWO MOMENTS -- the
  contest's own steps, in its order. The prompts object is the contest's
  answer; it is freed here. *)
procedure ShowContestPrompts(aTicked: boolean);
var
   prompts: TNewContestPrompts;
   i: integer;
begin
   (* A FRESH PASS, A FRESH FIRST FOCUS -- see NewContestFirstFieldRowFocused
     and the note in RenderPrompt. Each call here is its own moment (a
     contest chosen, MY CALL changing which rows apply, "I am in" ticked),
     so the first field row RenderPrompt reaches in THIS pass is the one
     that should end up focused, regardless of what an earlier pass left. *)
   NewContestFirstFieldRowFocused := False;
   prompts := TNewContestPrompts.Create;
   try
      prompts.MyCountry := NewContestCallCountry;
      ContestIdentity(SelectedContest).DescribeNewContestPrompts(prompts);
      if not aTicked then
         begin
         ShownChoiceFields := ChoiceFieldsText(prompts);
         end;
      if aTicked then
         begin
         for i := 0 to prompts.InsideCount - 1 do
            begin
            RenderPrompt(prompts.Inside(i));
            end;
         end
      else
         begin
         for i := 0 to prompts.ChoiceCount - 1 do
            begin
            RenderPrompt(prompts.Choice(i));
            end;
         end;
   finally
      prompts.Free;
   end;
end;

(* ---------------------------------------------------------------------------
  THE HOST-AREA BOX -- issue 217 (NY4I, 2026-11-05).

  The contest says whether its station's QTH depends on being in the host
  area; this unit only renders the answer. The box is the designed "I am in"
  check box, and it governs ONE row -- the one the contest's prompts already
  asked for -- so every other row (Minnesota's MY NAME, the categories) keeps
  what was typed in it. Ticked, that row is a list of the county file's
  keys; unticked, free entry for a state, a province or DX. The command it
  queues is the same either way: the row's field, MY STATE.
  --------------------------------------------------------------------------- *)

procedure ForgetHostArea;
begin
   HostAreaActive := False;
   HostAreaRow := 0;
   FreeAndNil(HostAreaPlaces);
end;

(* The row the contest asked aField in, or 0 when it asked none. *)
function RowOfField(aField: TNewContestField): integer;
var
   i: integer;
begin
   Result := 0;
   for i := 1 to NewContestDisplayedCommands do
      begin
      if (i <= CSAS) and (NewContestRowFields[i] = aField) then
         begin
         Result := i;
         Exit;
         end;
      end;
end;

(* THE STATION'S MY SECTION, from the file -- the dialog can run before the
  settings are loaded (see the MY CALL prefill in ShowNewContest). *)
function StationSection: string;
begin
   Result := StartupMySection(TR4WConfigFileName);
end;

(* The governed row as the box says: its label, list or box, and notice. *)
procedure ShowHostAreaMode;
var
   notice: string;
   section: string;
begin
   if frmNewContest.IAmIn then
      begin
      (* The party names its places when they are not counties (#118). *)
      if HostArea.PlaceLabel <> '' then
         begin
         frmNewContest.ShowRowPick(HostAreaRow, HostArea.PlaceLabel,
                                   HostAreaPlaces.Displays, HostAreaPlaces.Keys);
         end
      else
         begin
         frmNewContest.ShowRowPick(HostAreaRow, SNewContestHostAreaCountyLabel,
                                   HostAreaPlaces.Displays, HostAreaPlaces.Keys);
         end;
      if HostArea.InsideNotice <> '' then
         begin
         notice := Format(HostArea.InsideNotice, [HostArea.Area]);
         end
      else
         begin
         notice := Format(SNewContestHostAreaInsideNotice, [HostArea.Area]);
         end;
      end
   else if HostArea.OutsideTakesSection then
      begin
      (* OUTSIDE, THE ARRL OR RAC SECTION (the Pennsylvania QSO Party, NY4I
        2026-11-20), prefilled with the station's MY SECTION when it has one.
        After ShowRowEntry, which empties the box. The command queued is
        still the row's field, MY STATE. *)
      frmNewContest.ShowRowEntry(HostAreaRow, SNewContestHostAreaSectionLabel);
      section := StationSection;
      if section <> '' then
         begin
         frmNewContest.SetRowText(HostAreaRow, section);
         end;
      notice := Format(SNewContestHostAreaOutsideSectionNotice, [HostArea.Area]);
      end
   else
      begin
      frmNewContest.ShowRowEntry(HostAreaRow, SNewContestHostAreaStateLabel);
      notice := Format(SNewContestHostAreaOutsideNotice, [HostArea.Area]);
      end;
   frmNewContest.SetComment(notice);
   NewContestPromptComment := notice;
end;

(* After the contest's prompts are up: offer the box, if the contest does. *)
procedure SetUpHostArea;
var
   path: string;
begin
   ForgetHostArea;
   if not ContestIdentity(SelectedContest).DescribeNewContestHostArea(HostArea) then
      begin
      Exit;
      end;

   HostAreaRow := RowOfField(HostArea.Field);
   if HostAreaRow = 0 then
      begin
      Exit;
      end;

   (* THE IN-STATE TEST'S OWN FILE, BY THE SAME PATH -- FCONTEST.
     FoundMyStateInDomFile -- so nothing listed can be judged out of state. *)
   if NewContestDomDir = '' then
      begin
      path := ShippedDomFilePath(HostArea.PlacesFile + string(DOM_EXTENSION));
      end
   else
      begin
      path := ExistingDataFile(IncludeTrailingPathDelimiter(NewContestDomDir) +
                               HostArea.PlacesFile + string(DOM_EXTENSION));
      end;
   HostAreaPlaces := THostAreaPlaces.Create;
   HostAreaPlaces.LoadFromFile(path);
   if HostAreaPlaces.Count = 0 then
      begin
      (* No list to offer: the row stays free entry, as it always was. *)
      logger.Warn('[NewContest] %s offers an in-area choice but %s gives no ' +
                  'places, so its row stays free entry.',
                  [ContestId(SelectedContest), path]);
      ForgetHostArea;
      Exit;
      end;

   HostAreaActive := True;
   frmNewContest.ShowIAmIn(Format(TC_IAMIN, [HostArea.Area]));
   ShowHostAreaMode;
end;

(* The 'I am in <state>' box was ticked or cleared. *)
procedure ApplyIAmIn;
begin
   (* THE HOST-AREA BOX CHANGES ITS ONE ROW, nothing else -- issue 217. The
     rest of this procedure is the other contests' box, unchanged: it clears
     every row and shows what ticking asks for. *)
   if HostAreaActive then
      begin
      ShowHostAreaMode;
      BeginNewContest;
      Exit;
      end;

   ClearFields;
   frmNewContest.SetComment('');
   NewContestPromptComment := '';

   (* Unticked: back to what the contest asks on being chosen. OK MUST BE
     DECIDED AGAIN either way: this used to leave without asking, so ticking
     and unticking (with the row still empty, which raises no change event)
     left OK disabled for good. *)
   ShowContestPrompts(frmNewContest.IAmIn);

   BeginNewContest;
end;

(* The chosen contest changed -- a row was chosen in the contest list, or the
  search hid the one that was (then SelectedContest is NoContest). *)
procedure ApplyContestChoice;
begin
   (* THE LINE'S IDENTITY, not its caption read back through
     GetContestFromString -- the caption is the display name since M9b. *)
   SelectedContest := frmNewContest.SelectedContest;
   ForgetHostArea;
   ForgetIAmInBox;
   ClearFields;
   frmNewContest.SetComment('');
   NewContestPromptComment := '';
   frmNewContest.ResetIAmIn;

   (* CATEGORY-MODE IS THE CONTEST'S HINT (NY4I, 2026-12-14: "If we cannot
     tell, then we should leave it blank to hint the user select one") --
     on every change, so a mode picked for the previous contest does not
     survive into this one. Every contest STATES it (NY4I, 2026-12-15); with
     no contest chosen there is no contest to ask, so the row is blank. A
     contest that states nothing raises EContestNotStated here, unswallowed:
     uTestLogColumnsStated's registry walk is the gate that keeps it from
     shipping. *)
   if SelectedContest = NoContest then
      begin
      frmNewContest.ChooseCategoryMode(tCategoryModeSA[cmUNSET]);
      end
   else
      begin
      frmNewContest.ChooseCategoryMode(
         tCategoryModeSA[ContestIdentity(SelectedContest).DefaultCategoryMode]);
      end;

   (* NO CONTEST IS CHOSEN ANY MORE -- the search box hid the one that was
     (Q103). The previous contest's prompts are cleared above and there is no
     contest to ask for new ones; BeginNewContest disables OK. *)
   if SelectedContest <> NoContest then
      begin
      (* THE QSO-PARTY HEAD IS THE CONTEST'S TOO -- TContestBase asks a US state
        party for its county or state, keyed on the IsUSQSOParty trait, and
        British Columbia, which this named out of the head, says otherwise in
        its own class. *)
      ShowContestPrompts(False);
      SetUpHostArea;
      end;

   BeginNewContest;
end;

{ Anything typed that can change whether OK is legal. In the dialog procedure
  this was BeginNewContest called at the bottom of EVERY WM_COMMAND, which is
  the same rule said once. }
procedure FieldsChanged;
begin
   AskAgainIfTheCallChangedTheRows;
   ShowParkState;
   BeginNewContest;
end;

procedure ClearFields;
begin
  NewContestDisplayedCommands := 0;
  ParkStateRow := 0;
  frmNewContest.ClearRows;
end;

{ WHETHER OK IS LEGAL YET. Same four rules, asked of the form instead of of
  control handles: a contest is chosen, the callsign is at least three
  characters and passes IsAGoodCall, and every row this contest asked for has
  been filled in -- and, since Q104, with a value the contest does not refuse
  (TContestBase.NewContestValueRefusal). }
procedure BeginNewContest;
var
  res  : boolean;
  i    : integer;
  Call : string;
  refusal: string;
  refusedRow: integer;
  notice: string;
  conflict: boolean;
begin
  res  := frmNewContest.ContestChosen;
  Call := frmNewContest.MyCall;

  if Length(Call) < 3 then
     begin
     res := False;
     end;

  { IsAGoodCall takes the ShortString the contest engine uses. }
  if res and (not IsAGoodCall(CallString(Call))) then
     begin
     res := False;
     end;

  for i := 1 to NewContestDisplayedCommands do
     begin
     (* The parks' state row while it is hidden asks nothing (issue 400). *)
     if (Trim(frmNewContest.RowText(i)) = '') and
        not ((i = ParkStateRow) and (ParkStateQuestionNow = psqNone)) then
        begin
        res := False;
        end;
     end;

  (* A FILLED ROW THE CONTEST REFUSES -- Q104. The refusal replaces the
    prompt's comment while it stands and OK stays disabled; the prompt comes
    back when the value is changed to one the contest accepts. *)
  refusal := '';
  refusedRow := HostAreaRow;

  (* AN OUTSIDE ENTRY THE BOX DOES NOT TAKE -- issue 217. Inside, the row is
    a list of the area's places, so only "nothing chosen" is left, and that
    is the empty-row rule above. *)
  if HostAreaActive and
     (not frmNewContest.RowIsPick(HostAreaRow)) then
     begin
     if HostArea.OutsideTakesSection then
        begin
        refusal := HostAreaOutsideSectionRefusal(HostAreaPlaces, HostArea.Area,
                                                 HostArea.HostStates,
                                                 frmNewContest.RowText(HostAreaRow));
        end
     else
        begin
        refusal := HostAreaOutsideRefusal(HostAreaPlaces, HostArea.Area,
                                          HostArea.HostStates,
                                          frmNewContest.RowText(HostAreaRow));
        end;
     end;

  if frmNewContest.ContestChosen then
     begin
     for i := 1 to NewContestDisplayedCommands do
        begin
        if (i <= CSAS) and (refusal = '') and
           (Trim(frmNewContest.RowText(i)) <> '') then
           begin
           refusal := ContestIdentity(SelectedContest).NewContestValueRefusal(
                         NewContestRowFields[i], Trim(frmNewContest.RowText(i)));
           refusedRow := i;
           end;
        (* A FILLED ROW ITS PROMPT'S PATTERN DOES NOT TAKE (2026-11-23, the
          ALL JA's prefecture and power class): refused like the contest's
          own refusal, naming the row. An empty row is the rule above. *)
        if (i <= CSAS) and (refusal = '') and
           (Trim(frmNewContest.RowText(i)) <> '') and
           (not StartUpFieldValueAccepted(NewContestRowPatterns[i],
                                          Trim(frmNewContest.RowText(i)))) then
           begin
           refusal := UnicodeFormat(SNewContestFieldValueRefused,
                                    [InitialCommandsSA[NewContestRowFields[i]]]);
           refusedRow := i;
           end;
        end;
     end;
  (* A CHOSEN PARK NOT IN THE STATE YOU ARE IN -- issue 502, NY4I: block.
    Asked of the parks in the list now, so it is asked again on every add and
    remove (FieldsChanged) and removing the park that caused it lets OK go.
    A state the parks decide (psqKnown) or offer (psqChoose) is one of
    theirs and is never refused here; what is judged is a state TYPED. *)
  if (refusal = '') and
     (ParkStateRow > 0) and
     (ParkStateQuestionNow <> psqNone) and
     (frmNewContest.ParkListShown <> nil) then
     begin
     refusal := ParkStateConflict(frmNewContest.ParkListShown.ParkList,
                                  frmNewContest.RowText(ParkStateRow));
     refusedRow := ParkStateRow;
     end;

  notice := ParkStateNotice(conflict);
  if not conflict then
     begin
     notice := Trim(UnlistedParksNotice + ' ' + notice);
     end;
  if refusal <> '' then
     begin
     res := False;
     frmNewContest.SetProblem(refusal, refusedRow);
     end
  else if conflict then
     begin
     frmNewContest.SetProblem(notice, ParkStateRow);
     end
  else if notice <> '' then
     begin
     (* The state is still to be given, and OK waits for it; or a park is not
       in the park list, which keeps nobody waiting. *)
     frmNewContest.SetCaution(notice);
     end
  else
     begin
     frmNewContest.SetComment(NewContestPromptComment);
     end;

  frmNewContest.EnableOK(res);
end;

(* ApplyNewContestCommand MOVED to uNewContestCommands as its ApplyOne, and
  it runs at startup now rather than here -- see that unit for why. *)

(* THE QUESTION WHEN A NEW CONTEST'S LOG NAME IS TAKEN (issue 276). The
  answer is read by MODAL RESULT, never by button position: GTK draws the
  buttons in the other order (see MainUnit.YesOrNo). 'IsDefault' binds to the
  button BEFORE it, so Create new log is the default. Cancel is the LCL's own
  button with its own translated caption; Escape and closing the box are
  Cancel too, so nothing proceeds that the operator did not choose.
  QuestionDlg's custom captions must be UTF-8 ansi strings, hence LclText. *)
function TakenLogOutcome(aAnswer: TModalResult;
                         aTakenIsOpen: boolean): TNewLogOutcome;
begin
   if aAnswer = mrYes then
      begin
      Result := nloCreate;
      end
   else if (aAnswer = mrNo) and (not aTakenIsOpen) then
      begin
      Result := nloOpenExisting;
      end
   else
      begin
      Result := nloCancel;
      end;
end;

function IsOneOfOpenContestFiles(const aFile: string;
                                 const aOpenContest: array of string): boolean;
var
   i: integer;
begin
   Result := False;
   for i := Low(aOpenContest) to High(aOpenContest) do
      begin
      if IsSameLogFile(aFile, aOpenContest[i]) then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

(* THE TAKEN LOG IS THE ONE OPEN (2026-11-11). From File > Open Log, a New
  Contest whose name matches the running log used to offer Open existing,
  which reached [OpenLog]'s "already open" arm and showed only a quick line:
  the operator saw nothing happen. So the question says it is the log they
  have open and offers Create new log and Cancel only. *)
function AskAboutATakenLogName(const aExisting, aNumbered: string;
                               aTakenIsOpen: boolean): TNewLogOutcome;
var
   answer: TModalResult;
begin
   if aTakenIsOpen then
      begin
      logger.Info('[NewContest] the log name is taken by the log already open, ' +
                  'so Open existing is not offered: %s', [aExisting]);
      answer := QuestionDlg(LclText(SNewLogNameTakenTitle),
                            LclText(Format(SNewLogNameTakenOpenBody, [aExisting, aNumbered])),
                            mtConfirmation,
                            [mrYes,    LclText(SNewLogCreateNumbered), 'IsDefault',
                             mrCancel, 'IsCancel'], 0);
      end
   else
      begin
      answer := QuestionDlg(LclText(SNewLogNameTakenTitle),
                            LclText(Format(SNewLogNameTakenBody, [aExisting, aNumbered])),
                            mtConfirmation,
                            [mrYes,    LclText(SNewLogCreateNumbered), 'IsDefault',
                             mrNo,     LclText(SNewLogOpenExisting),
                             mrCancel, 'IsCancel'], 0);
      end;
   Result := TakenLogOutcome(answer, aTakenIsOpen);
end;

(* Where a log called aName already is: DatabasesDir, else ContestDir, else ''. *)
function ExistingLogPath(const aName: string): string;
begin
   Result := DatabasesDir + aName;
   if not FileExists(Result) then
      begin
      Result := ContestDir + aName;
      if not FileExists(Result) then
         begin
         Result := '';
         end;
      end;
end;

function LogNameIsTaken(const aName: string): boolean;
begin
   Result := ExistingLogPath(aName) <> '';
end;

function SaveNewContest(out aFile: string;
                        const aOpenContest: array of string): TNewLogOutcome;
var
   defaultName, freeName, taken: string;
   sessionStart: TDateTime;
   nameDate: TDateTime;
   nameHasTime: boolean;
   nameDetail: string;
begin
  (* THE LOG FILE. Named by uLogNaming, where the rule and its tests live; this
    supplies the three facts and nothing else.

    DatabasesDir (under ContestDir), NOT TR4W_PATH_NAME, AND THAT IS THE WHOLE FIX FOR A CLASS OF
    BUG.  TR4W_PATH_NAME is uAppPaths.DataDir -- where SHIPPED, READ-ONLY data
    lives.  Everything about a contest is composed from THIS ONE PATH: FCONTEST
    derives TR4W_LOG_FILENAME, the .RST, the .DOM, the server log and the
    preferred CTY.DAT from the directory of the .cfg, so pointing it at a
    read-only place put every one of them there.

    NY4I hit it on a fresh Debian 13 running the AppImage, which mounts itself
    read-only: the contest log could not be created and QSOs were not saved
    (2026-09-10).  On Windows ContestDir IS the binary's directory, so nothing
    changes there.

    THE ANSWER, NOT TR4W_CFG_FILENAME (issue 228). The caller decides where
    it goes: startup's global, or File > Open Log's restart.

    DECIDED BEFORE ANYTHING IS QUEUED (issue 276). The old question, "Folder
    ... already exists. Overwrite ?", was false twice: the object is a log,
    and Yes and No both opened it, because an existing log is opened and
    never replaced (uLogStore, TLogDatabase.CreateNew). So a second CW Open
    session on the same day could not be created at all. Now a taken name
    offers the next free numbered one, the existing log, or Cancel, and
    nothing is queued until the answer is Create. When the taken log is the
    one OPEN (File > Open Log), only the numbered name or Cancel is offered
    (2026-11-11).

    THE DATE IN THE NAME IS TODAY'S UTC DATE (issue 284), not the local one:
    see uLogNaming.NewContestLogFileName. *)
   Result := nloCreate;
   (* A CONTEST WITH SEVERAL SESSIONS IN A DAY NAMES ITS LOG BY THE SESSION'S
     START, date and time in Z (TContestBase.LogNameSessionStart): the CWT's
     two Thursday sessions are two logs, not "CWOPS <date> NY4I" and a "2". *)
   (* AND WHAT THE CONTEST ADDS (TContestBase.LogNameDetail, issue 503): POTA's
     parks, from the park row as it stands -- the parks are known here, before
     anything is queued. *)
   nameDate := LocalTimeToUniversal(Now);
   nameHasTime := False;
   nameDetail := '';
   if SelectedContest <> NoContest then
      begin
      if ContestIdentity(SelectedContest).LogNameSessionStart(nameDate, sessionStart) then
         begin
         nameDate := sessionStart;
         nameHasTime := True;
         end;
      if frmNewContest.ParkListShown <> nil then
         begin
         nameDetail := ContestIdentity(SelectedContest).LogNameDetail(
                          frmNewContest.ParkListShown.ParkList);
         end;
      end;
   defaultName := ContestLogFileName(frmNewContest.ContestName, nameDate,
                                     frmNewContest.MyCall, nameHasTime, nameDetail);
   (* A name is free when NEITHER folder has it (issue 499): two logs of one
     name could not be told apart, and could not later share a folder. *)
   freeName := FirstFreeLogFileName('', defaultName, @LogNameIsTaken);
   aFile := DatabasesDir + freeName;

   if freeName <> defaultName then
      begin
      taken := ExistingLogPath(defaultName);
      Result := AskAboutATakenLogName(taken, aFile,
                   IsOneOfOpenContestFiles(taken, aOpenContest));
      if Result <> nloCreate then
         begin
         (* Nothing of this pass stays queued, whichever it was. *)
         ClearNewContestChoices;
         if Result = nloOpenExisting then
            begin
            aFile := taken;
            end
         else
            begin
            aFile := '';
            end;
         Exit;
         end;
      end;

  begin
    (* QUEUED, NOT ASSIGNED AND SAVED HERE. The settings object has not been
      loaded from settings\tr4w.json yet -- that happens after this dialog --
      so MainCallsign always read '' here, and SaveSettings wrote the
      constructor defaults over the operator's whole settings section. See
      uNewContestCommands.

      THE TempBuffer1 / TempBuffer2 COPIES ARE GONE (issue 228): the
      callsign was copied into TempBuffer1 and its slashes deleted, and the
      contest name into TempBuffer2, and nothing read either afterwards --
      the .cfg they were built for has not been written since 66ac1ebe. *)
    ClearNewContestChoices;
    SetNewContestMainCallsign(frmNewContest.MyCall);

    (* ONE FILE, IN ONE DIRECTORY -- no folder per contest.

       NY4I, 2026-09-02: "There is really no reason for a folder for each one
       anymore." It was not arbitrary: a contest used to produce eight files --
       the .CFG, the .TRW, the .RST, an .ADI and a .LOG when exported,
       SERVERLOG.TMP, REMAININGMULTS.TXT and sometimes a .DOM override -- and
       grouping them was the only way to keep a directory legible. With a
       single .db that reason is gone, and a folder holding one file is a level
       of nesting an operator opens for nothing.

       THE POTA SPECIAL CASE GOES WITH IT. It existed to put the DATE in the
       folder name, because two activations of the same park on different days
       would otherwise collide. Every log's name carries its date now, so POTA
       needs no special case -- it was the general rule, arriving early. *)
  end;

  (* THE SETTINGS ARE QUEUED, NOT APPLIED -- AND NOT WRITTEN TO A FILE.

    This built a .cfg line by line and startup read it back AFTER the station
    settings, so the contest's values won. 66ac1ebe took the file out and
    applied the values here instead, which is BEFORE the station settings are
    loaded -- and the load then put the station's values back over them: an
    empty MY CALL on a fresh station, and the station's own call replacing a
    club call on a configured one.

    So they wait in uNewContestCommands, and uProgramMain applies them where
    the .cfg used to be read -- after the station load, with the effects
    subscribed, before the log is created and captures them. Each is still
    marked as the CONTEST'S when it is applied. *)
  QueueNewContestCommand('MY CALL', frmNewContest.MyCall);

  QueueNewContestRows;

  (* CONTEST LAST, AND THAT IS NOT COSMETIC. It was the last line the .cfg
    carried, so it was applied last, and its effect (FoundContest) builds the
    contest's state -- exchange type, multipliers, domestic file -- from the
    values set above it. Applied first, it would build that state from
    whatever the previous contest left behind. The queue keeps this order. *)
  QueueNewContestCommand('CONTEST', frmNewContest.ContestName);

  begin

     // TERMINATE THE LAST LINE (2026-08-16). Every other line this routine
     // writes ends #13#10; this one did not, so every .cfg TR4W creates ended
     // mid-line -- 8 of the 13 golden-corpus fixtures still do.
     //
     // A file whose last line has no terminator is a trap for anything that
     // APPENDS to it: the new text welds onto the CONTEST= line and TR4W then
     // reports "Invalid statement in config file" for a line nobody typed.
     // This same file is written again later through
     // WritePrivateProfileStringA (MainUnit, uEditMessage), and hand-editing
     // is normal for .cfg files, so the append case is not hypothetical.
     //
     // Pre-existing in D7 (uNewContest.pas:660 there), not a port regression.
     // Existing .cfg files are unaffected -- this only changes what is newly
     // written, and TR4W already reads an unterminated last line correctly.
     { The modal form closes itself -- ShowNewContest reads Choice. }
     end;

end;

(* THE COMMAND A ROW STANDS FOR. A row the contest asked for is its field's
  command, recorded when the row was handed out (DisplayInitialCommand); a
  CATEGORY row is its permanent label. Until issue 217 the label was read
  back for both, which was the same text -- but the host-area box labels the
  MY STATE row "MY COUNTY" for a station inside the area, and the command
  must not follow the label. *)
function RowCommand(aRow: integer): string;
begin
   if (aRow <= NewContestDisplayedCommands) and (aRow <= CSAS) then
      begin
      Result := InitialCommandsSA[NewContestRowFields[aRow]];
      end
   else
      begin
      Result := frmNewContest.RowCaption(aRow);
      end;
end;

function QueuedCommandOfRow(aRow: integer): string;
begin
   Result := RowCommand(aRow);
end;

procedure QueueNewContestRows;
var
   i: integer;
begin
   { A row the contest never asked for is empty and is skipped. }
   (* A CATEGORY ROW IS QUEUED EVEN WHEN BLANK. Its blank item is a choice --
     "no category", the *UNSET member (NY4I, 2026-10-29) -- and skipping it
     would leave the setting's default in force instead. The six are the rows
     InitialCommandsSA2 names; the per-contest rows are not, and a blank one
     is still one the contest never asked for. *)
   for i := 1 to CSAS do
      begin
      if (Trim(frmNewContest.RowText(i)) = '') and
         (InitialCommandsSA2[i] = '') then
         begin
         Continue;
         end;
      QueueNewContestCommand(RowCommand(i), frmNewContest.RowText(i));
      end;
end;

{ The formatting is Format, not TF.Format through a shared PAnsiChar buffer:
  these strings go to an LCL caption, so there is no byte boundary to cross and
  no reason to route them via wsprintfBuffer. }
procedure DisplayCheckBox(Text: string);
begin
  frmNewContest.ShowIAmIn(Format(TC_IAMIN, [Text]));
end;

procedure SetCommentAndEnableEditControl(comment: string; EditControl: TNewContestField;
                                         const aRowLabel: string);
begin
  DisplayInitialCommand(EditControl, aRowLabel);
  frmNewContest.SetComment(comment);
  NewContestPromptComment := comment;
end;

(* ~~EnterCountyOrState~~ IS GONE -- M9a. The QSO-party head it put up is
  TContestBase.DescribeNewContestPrompts now, stated once there. *)

{ Rows are handed out IN ORDER as contests ask for them -- the counter is the
  next free row, not the command's identity. Two contests wanting two fields
  get rows 1 and 2 whichever fields those are. }
(* THE ROW'S LABEL IS THE CONTEST'S WORD WHEN IT GIVES ONE (NY4I,
  2026-11-11: the European HF Championship asked for a licence year beside a
  row labelled MY ZONE). The FIELD is recorded either way, and RowCommand
  queues that -- the label never becomes a command. *)
procedure DisplayInitialCommand(Command: TNewContestField; const aRowLabel: string);
var
   rowLabel: string;
begin
  inc(NewContestDisplayedCommands);
  if NewContestDisplayedCommands <= CSAS then
     begin
     NewContestRowFields[NewContestDisplayedCommands] := Command;
     NewContestRowPatterns[NewContestDisplayedCommands] := '';
     end;
  if aRowLabel <> '' then
     begin
     rowLabel := aRowLabel;
     end
  else
     begin
     rowLabel := InitialCommandsSA[Command];
     end;
  frmNewContest.EnableRow(NewContestDisplayedCommands, rowLabel);
end;


{ WHAT WM_INITDIALOG DID, minus creating thirty controls by hand. }
procedure PrepareForm(const aOpenContest: array of string);
var
   latest: string;
   (* Handed to the form, which owns it from then on. *)
   describedLatest: TLatestContest;
   myCall: string;
   i     : integer;
begin
   (* The title is NOT set here: the form owns it (HandleShow, through
      uNewContestForm.NewContestFormCaption), and OnShow runs after this, so a
      write here was overwritten -- by a bare TC_OPENCONFIGURATIONFILE that
      dropped the version. One writer. *)
   (* ContestDir, NOT TR4W_PATH_NAME -- the same distinction the .db creation
      site records at length above, missed at the LISTING site. TR4W_PATH_NAME
      is uAppPaths.DataDir, which on macOS is the read-only Contents/Resources
      INSIDE the .app bundle, so Browse opened there and the list came back
      empty: an operator's contests are not, and cannot be, in there (NY4I,
      2026-09-21). On Windows the two are the same directory, which is why
      this survived. *)
   frmNewContest.PopulateFiles([DatabasesDir, ContestDir]);

   (* THE FILE, NOT THE SETTINGS OBJECT -- fixed 2026-09-19.

     THIS PRE-FILL HAD NEVER ONCE FIRED. It read Settings.My.MainCallsign, and
     THIS DIALOG RUNS BEFORE LoadSettingsForStartup: ShowNewContest is called
     from uProgramMain well above the load, so the settings object still holds
     its constructor defaults and the callsign is always ''. So the guard
     skipped the assignment every time, and the box opened empty on a station
     that has had a callsign for years.

     The predecessor it replaced read MAIN CALLSIGN out of tr4w.ini and
     assigned the global, which was worse: on a station whose ini disagreed it
     silently CHANGED the operator's callsign, and on one with no ini it
     blanked it. That is why the rule for anything running this early is read
     the file, never assign Settings, never save -- and StartupMainCallsign is
     the sanctioned way to do it, beside StartupLogLevel and
     StartupUILanguage.

     A FIRST RUN WITH NO FILE STILL OPENS EMPTY: the reader answers '' for an
     absent, blank or unreadable file. *)
   myCall := StartupMainCallsign(TR4WConfigFileName);
   if myCall <> '' then
      begin
      frmNewContest.SetMyCall(myCall);
      end;

   // FROM settings\tr4w.json, not tr4w.ini (NY4I, 2026-08-16). An empty
   // result is the ordinary first-run state and simply hides the button.
   (* THE STORE IS THE ONLY COPY NOW.  TR4W_LATESTCFG_FILENAME was a second
     one, kept in step by hand from here and from uProgramMain -- and this very
     routine already read the STORE rather than the global, which is what gave
     it away. *)
   latest := GetLatestConfigFile;

   (* A RECORDED FILE THAT IS GONE SAYS SO NOW.

     The stored value is an ABSOLUTE path -- uProgramMain records
     TR4W_CFG_FILENAME after ExpandFileName -- so nothing that moves the file
     moves the pointer with it, and a macOS build before 5.0.16 recorded paths
     INSIDE the .app bundle which no longer exist at all.  All that happened
     was that the button vanished, which is why it takes a bench session to
     notice.  One line, once, naming the file. *)
   if (latest <> '') and (not FileExists(latest)) then
      begin
      logger.Warn('[NewContest] the last contest file recorded in the settings ' +
                  'store no longer exists, so the button is hidden: %s', [latest]);
      latest := '';
      end;

   (* THE LAST CONTEST IS THE ONE RUNNING, FROM FILE > OPEN LOG (issue 228).
     It is recorded once, at startup (uProgramMain, SetLatestConfigFile), so
     mid-session it names the contest already open, and the button could only
     answer "already open". Hidden, and said in the log. *)
   if (latest <> '') and IsOneOfOpenContestFiles(latest, aOpenContest) then
      begin
      logger.Info('[NewContest] the last contest is the one open, so its ' +
                  'button is hidden: %s', [latest]);
      latest := '';
      end;

   if latest <> '' then
      begin
      (* NO AMPERSAND INSIDE PARENTHESES.  ON macOS IT COSTS THE WHOLE CAPTION.

        This read ' (Alt+&A):' and NY4I saw a button captioned exactly "Latest
        config file" on a signed 5.0.17 -- which looks like the designer
        placeholder and is not.  A parenthesised ampersand is the macOS
        convention for a CJK accelerator, so the Cocoa widget set DELETES it
        and everything after it: cocoautils.pas, TCocoaStringUtil
        .removeAcceleration, `Result := str.Substring(0, posLeft).Trim` when a
        '(' precedes the '&' and a ')' follows it.  The line break and the file
        name are after the ')', so the path never reached the screen.  Win32
        and GTK only strip the '&', which is why this is macOS-only.

        So the accelerator stays Alt+A -- it is documented in
        docs/keyboard_shortcuts.md -- and the parentheses go.  A translated
        label that contains an UNCLOSED '(' before the '&' would still trip it;
        nothing in the catalogues does, and the guard belongs in a caption lint
        rather than here. *)
      (* WHAT CONTEST, AND WHICH YEAR -- asked of the log itself (NY4I,
        2026-10-19: "make the contest and year more obvious"). A file that
        cannot say -- an old .cfg, a damaged or foreign database -- keeps the
        old caption, the path; the reason goes to the debug log only, because
        nothing is wrong that the operator needs to act on. *)
      describedLatest := TLatestContest.Create(latest);
      if (not describedLatest.Described) and
         logger.IsDebugEnabled then
         begin
         logger.Debug('[NewContest] the last contest file does not describe ' +
                      'itself (%s), so the button shows its path: %s',
                      [describedLatest.Why, latest]);
         end;
      frmNewContest.ShowLatest(TC_LATEST_CONFIG_FILE + ', Alt+&A:', describedLatest);
      end
   else
      begin
      frmNewContest.ShowLatest('', nil);
      end;

   { The six CATEGORY-* rows are labelled once and stay labelled. Rows 1..3 are
     empty in this table because they are named per contest by DisplayInitialCommand. }
   for i := 1 to CSAS do
      begin
      if InitialCommandsSA2[i] <> '' then
         begin
         frmNewContest.SetRowLabel(i, InitialCommandsSA2[i]);
         end;
      end;

   BeginNewContest;   { OK starts disabled unless the form is already valid }
end;

(* ~~OpenSelectedConfig~~ IS GONE (issue 228): it wrote SelectedFile -- a
  FULL path already, the grid can be showing any directory -- into
  TR4W_CFG_FILENAME. NewContestResultFile answers it now, and only the
  startup caller writes the global. *)
function NewContestResultFile(aChoice: TNewContestChoice;
                              const aSelectedFile, aLatestFile,
                                    aCreatedFile: string): string;
begin
   case aChoice of
      nccOpenSelected:
         begin
         Result := aSelectedFile;
         end;
      nccLatest:
         begin
         Result := aLatestFile;
         end;
      nccCreate:
         begin
         Result := aCreatedFile;
         end;
   else
      begin
      Result := '';
      end;
   end;
end;

procedure AttachNewContestForm(aForm: TfrmNewContest; const aDomDir: string = '');
begin
   NewContestDomDir := aDomDir;
   frmNewContest    := aForm;
   SelectedContest  := NoContest;
   ForgetHostArea;
   ForgetIAmInBox;
   NewContestDisplayedCommands := 0;
   NewContestPromptComment := '';
   OnContestChanged := ApplyContestChoice;
   OnIAmInChanged   := ApplyIAmIn;
   OnFieldsChanged  := FieldsChanged;
end;

procedure DetachNewContestForm;
begin
   OnContestChanged := nil;
   OnIAmInChanged   := nil;
   OnFieldsChanged  := nil;
   ForgetHostArea;
   ForgetIAmInBox;
   NewContestDomDir := '';
   frmNewContest    := nil;
end;

(* THE COUNTRY FILE, FOR THE "I AM IN" CHECK -- issue 167. At startup this
  dialog runs before set-up loads CTY.DAT, so the table is empty. It is loaded
  here the way the setup wizard loads it (the downloaded copy, else the
  shipped one; no contest directory exists yet), and set-up loads it again
  over this, ReplaceTable, from the contest's own tier. From File > Open Log
  the table is the running contest's and is left alone. Answers whether a
  table is loaded; a missing file means no check, never a question. *)
function EnsureCountryTableForIAmIn: boolean;
var
   path: string;
   tier: string;
begin
   Result := ctyGetTotalCountries > 0;
   if Result then
      begin
      Exit;
      end;

   path := ResolveCountryFile(False, tier);
   Result := ctyLoadInCountryFile(path, False, True, (* ReplaceTable *) True);
   logger.Info('[NewContest] country file for the "I am in" check: %s (%s), %s',
               [path, tier, BoolToStr(Result, 'loaded', 'NOT loaded')]);
end;

(* DOES MY CALL AGREE WITH THE "I AM IN" BOX? -- issue 167, asked at OK on a
  new contest. True to go on: the box and the call agree, the contest states
  no region for its box (DescribeNewContestHome), there is no box, or the call
  cannot be located. Otherwise the operator is asked ONCE: Yes (the default)
  creates the contest as entered; No, Escape or closing the question goes
  back to the dialog as it was left. The box is never changed here. The
  answer is read by modal result, never by button position (GTK reverses
  them). *)
function IAmInAgreesWithMyCall: boolean;
var
   home: TNewContestHome;
   qth: QTHRecord;
   call: string;
   located: boolean;
   verdict: TIAmInVerdict;
   place: string;
   body: string;
begin
   Result := True;
   if ((IAmInRegion = '') and (IAmInCaption = '')) or
      (SelectedContest = NoContest) then
      begin
      Exit;
      end;
   if not ContestIdentity(SelectedContest).DescribeNewContestHome(home) then
      begin
      Exit;
      end;
   if not EnsureCountryTableForIAmIn then
      begin
      Exit;
      end;

   call := UpperCase(Trim(frmNewContest.MyCall));
   located := ctyLocateCall(CallString(call), qth) and (qth.CountryID <> '');
   verdict := IAmInVerdict(frmNewContest.IAmIn, located,
                           HomeHoldsCall(home.Countries, home.Continent,
                                         string(qth.CountryID), qth.Continent),
                           home.HomeIsInside);
   if verdict = iavAgree then
      begin
      Exit;
      end;

   place := ctyGetCountryName(qth.Country);
   if place = '' then
      begin
      place := string(qth.CountryID);
      end;
   (* A BOX THAT NAMES WHAT IS SENT is asked about in its own words: "I am
      in North America" told a KP4 entrant in ARRL 10 that the call is in
      Puerto Rico, which is in North America (issue 167, NY4I 2026-11-19). *)
   if IAmInCaption <> '' then
      begin
      if verdict = iavTickedOutside then
         begin
         body := Format(SNewContestBoxTickedOutside, [IAmInCaption, call, place]);
         end
      else
         begin
         body := Format(SNewContestBoxClearedInside, [IAmInCaption, call, place]);
         end;
      end
   else if verdict = iavTickedOutside then
      begin
      body := Format(SNewContestIAmInTickedOutside, [IAmInRegion, call, place]);
      end
   else
      begin
      body := Format(SNewContestIAmInClearedInside, [IAmInRegion, call, place]);
      end;
   logger.Info('[NewContest] %s: MY CALL %s is in %s (%s) and the box "%s%s" ' +
               'is %s; asking the operator.',
               [ContestId(SelectedContest), call, place, string(qth.CountryID),
                IAmInRegion, IAmInCaption,
                BoolToStr(frmNewContest.IAmIn, 'ticked', 'clear')]);
   Result := QuestionDlg(LclText(SNewContestIAmInCheckTitle), LclText(body),
                         mtConfirmation,
                         [mrYes, 'IsDefault', mrNo, 'IsCancel'], 0) = mrYes;
end;

function RunNewContestDialog(aMode: TNewContestDialogMode;
                             const aOpenContest: array of string;
                             out aFile: string): TNewContestChoice;
var
   form: TfrmNewContest;
   created, selected: string;
   showAgain: boolean;
begin
   aFile  := '';
   Result := nccNone;
   AttachNewContestForm(TfrmNewContest.Create(nil));
   try
      frmNewContest.Mode := aMode;
      PrepareForm(aOpenContest);

      (* CANCEL ON A TAKEN LOG NAME SHOWS THE DIALOG AGAIN (issue 276), as the
        operator left it -- the form is still attached and nothing resets it on
        show. SaveNewContest has queued nothing for that answer. OPEN EXISTING
        is answered as if that log's row had been chosen in the grid, so File >
        Open Log reopens it rather than handing over a new contest. *)
      repeat
         showAgain := False;
         if frmNewContest.ShowModal = mrOk then
            begin
            Result   := frmNewContest.Choice;
            selected := frmNewContest.SelectedFile;
            created  := '';
            (* MY CALL AGAINST THE "I AM IN" BOX FIRST (issue 167): No goes
              back to the dialog as it was left, with nothing queued. *)
            if (Result = nccCreate) and (not IAmInAgreesWithMyCall) then
               begin
               Result    := nccNone;
               showAgain := True;
               end;
            if Result = nccCreate then
               begin
               case SaveNewContest(created, aOpenContest) of
                  nloOpenExisting:
                     begin
                     Result   := nccOpenSelected;
                     selected := created;
                     end;
                  nloCancel:
                     begin
                     Result    := nccNone;
                     showAgain := True;
                     end;
               end;
               end;
            (* The last contest from the store, not from a global copy of it. *)
            aFile := NewContestResultFile(Result, selected,
                                          GetLatestConfigFile, created);
            end;
      until not showAgain;
   finally
      (* Handlers down BEFORE the form goes, as they always were, so nothing
        the form raises while it is destroyed reaches this unit. *)
      form := frmNewContest;
      DetachNewContestForm;
      form.Free;
   end;
end;

function WriteNewContestPromptList(const aOutFile: string): integer;
var
   list: TStringList;
   known: TContestHandleList;
   identity: TContestBase;
   prompts: TNewContestPrompts;
   k, i: integer;
   asked, inside: string;
   reason: string;
   box: boolean;

   procedure Take(var aList: string; const aPrompt: TNewContestPrompt);
   begin
      if aPrompt.Kind in [npkIAmIn, npkIAmInCaption] then
         begin
         box := True;
         end
      else
         begin
         aList := aList + InitialCommandsSA[aPrompt.Field] + ';';
         end;
   end;

begin
   if aOutFile = '' then
      begin
      EarlyTrace('[Prompts] usage: tr4w.exe /NEWCONTESTPROMPTS <out-file>');
      Result := 1;
      Exit;
      end;

   list := TStringList.Create;
   try
      known := KnownContests;
      for k := 0 to High(known) do
         begin
         if known[k] = NoContest then
            begin
            Continue;
            end;
         identity := ContestIdentity(known[k]);
         asked := '';
         inside := '';
         box := False;
         prompts := TNewContestPrompts.Create;
         try
            identity.DescribeNewContestPrompts(prompts);
            for i := 0 to prompts.ChoiceCount - 1 do
               begin
               Take(asked, prompts.Choice(i));
               end;
            for i := 0 to prompts.InsideCount - 1 do
               begin
               Take(inside, prompts.Inside(i));
               end;
         finally
            prompts.Free;
         end;
         list.Add(AnsiString(string(ContestId(known[k])) + '|' +
                             IfThen(identity.IsActive, '1', '0') + '|' +
                             IfThen(box, '1', '0') + '|' + asked + '|' + inside));
         end;
      if TryWriteAllTextUTF8(aOutFile, string(list.Text), reason) then
         begin
         Result := 0;
         end
      else
         begin
         EarlyTrace('[Prompts] could not write ' + aOutFile + ': ' + reason);
         Result := 2;
         end;
   finally
      list.Free;
   end;
end;

procedure ShowNewContest;
var
   chosen: string;
begin
   if RunNewContestDialog(ncmStartup, [], chosen) = nccNone then
      begin
      { WM_CLOSE set this sentinel and uProgramMain tests it to mean
        "the operator did not choose a contest" -- see the caller. }
      TR4W_CFG_FILENAME[0] := '_';
      end
   else
      begin
      SetCharBuffer(TR4W_CFG_FILENAME, chosen);
      end;
end;
end.

