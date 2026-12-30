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
unit uEditQSO;
{$I tr4w.inc}

{$IMPORTEDDATA OFF}

(* ---------- I M P O R T A N T    Form is in the RES file -------------------*)
interface

uses
  //  shellapi,
  uCTYDAT,
  uStations,
  uNet,
  TF, uWarningBox,
  VC,
  //Country9,
  LCLType,
  DateUtils,   // TryEncodeDateTime / DecodeDateTime -- replace SYSTEMTIME
  uCallSignRoutines,
  utils_file,
  LogCW,
  uTotal,
  Tree,
  LOGSUBS1,
  LOGSUBS2,
  LogDupe,
  LogStuff,
  ZoneCont,
  LogK1EA,
  LogEdit,
  LogWind,
(* Messages: named, and used nowhere in this unit (2026-09-08). *)
  uTR4WStrings,
  utils_text;

procedure OpenEditQSOWindow;

// THE FOUR HALVES THE LCL FORM CALLS BACK INTO (Phase 5, 2026-08-19).
// The behaviour stayed in this unit -- it owns the log record and the
// ContestExchange it is editing -- and src\ui\lcl\uEditQSOForm.pas is
// presentation plus the id-to-control shim. That split is why the save
// function below still reads field by field, by the SAME control ids.
function  LoadQSOIntoEditForm: boolean;
procedure CallsignChangedInEditForm;
procedure AfterEditQSOClosed;
function SaveQSOToEditableLog: boolean;
(* THE SAVE WITHOUT THE WINDOWS THAT SHOW THE LOG: the exchange read, the boxes
  read and judged, the row written, the log rescored and the change announced
  -- not announced when the rescore failed, and the status line says so.
  False, and nothing written, when any of it is refused. SaveQSOToEditableLog
  calls it and then loads the log into the windows. *)
function WriteQSOFromEditForm: boolean;
(* THE EXCHANGE BOX WAS LEFT (issue 580): what the operator corrected in it is
  read by the contest and shown in the boxes it fills. False when the contest
  refused it: the contact and the other boxes stand as they were, and the
  reason is shown under the box. True also when the text was not changed. *)
function ExchangeTakenFromForm: boolean;
// TRUE WHEN THE LOG CANNOT TAKE AN EDIT -- it is read-only (a full disk, a
// write error, or a locked log opened read-only) -- and the status line and a
// beep have said so. SaveQSOToEditableLog asks it first; the form asks it
// before "Save changes?", whose Yes could only be refused.
function EditRefusedByReadOnlyLog: boolean;

(* TOOLS > CORRECT STATION FACTS, AFTER THE STORE COMMITTED (issue 223, NY4I:
  "each changed row counts as an edit everywhere"). Rescores the log
  (RescoreLog, so every row's points follow its corrected station), then, for
  each changed row of OURS (aPeer False), does what an Edit QSO save does
  after its commit: the qmEdited event (UDP replace, HamScore, a non-durable
  logger such as DXKeeper; Club Log / WRL were captured inside the store's
  transaction) -- not for an X-QSO, which no score feed holds -- and
  NET_EDITEDQSO_ID to the multi-op server (the row is stored server_dirty, so
  an unconnected station resends it). A peer's row is the peer's to announce.

  The three arrays are the plan's (uLogStore.TStationCorrectionResult.Plan),
  or the merged rows of several values (uLogStore.
  TLoggedValuesCorrectionResult: each row once), in step. aRescore False
  skips the rescore -- for a correction that changed only the operator
  (NeedsRescore False), which no score reads. Call ONLY after the store
  answered Ok: nothing here may announce what the log did not take. Main
  thread. *)
procedure AnnounceStationCorrection(const aRowIds, aRecordIndexes: array of Int64;
                                    const aPeer: array of boolean;
                                    aRescore: boolean = True);

function CheckSystemTimeRecord(Time: TQSOTime): boolean;
procedure ShowNote(CE: ContestExchange);
//procedure ShowSysMonthCal32(show: integer);

const
  FLD_FREQUENCY = 106;
  FLD_RSTRECEIVED = 108;
  FLD_BAND = 112;
  FLD_MODE = 113;
  FLD_RADIO = 114;
  FLD_COUNTRYNAME = 115;
  FLD_NUMBERSEND = 116;

  FLD_COMPUTERID = 117;
  FLD_CALLSIGN = 118;
  FLD_RSTSEND = 119;
  FLD_TENTENNUM = 120;
  FLD_PREFECTURE = 121;
  FLD_QSOPOINTS = 122;
  FLD_XQSO = 170;       // Issue #750 -- X-QSO checkbox (not claimed for Cabrillo)

  FLD_SAVE_BUTTON = 123;
  FLD_CANCEL_BUTTON = 124;
  (* FLD_PLAY_BUTTON (201) went with the MP3 play button, 2026-09-07. *)

  FLD_SAP = 125;

  FLD_ZONEMULT = 126;
  FLD_PREFIXMULT = 127;
  FLD_DOMESTICMULT = 129;
  FLD_DUPE = 130;
  FLD_DELETED = 132;
  FLD_CLASS = 133;
  FLD_AGE = 136;
  FLD_CHAPTER = 138;
  FLD_CHECK = 141;
  FLD_PRECEDENCE = 142;
  FLD_INHIBITMULTS = 143;
  FLD_POWER = 144;
  FLD_NUMBERRECEIVED = 146;
  FLD_DXQTH = 148;
  FLD_DOMMULTQTH = 150;
  FLD_PREFIX = 152;
  FLD_ZONE = 154;
  FLD_DXMULT = 156;
  FLD_NAME = 158;
  FLD_QTHSTRING = 160;
  FLD_POSTALCODE = 162;
  FLD_OPERATOR = 167;
  {
    FLD_HOUR                              = 180;
    FLD_MINUTE                            = 181;
    FLD_SECOND                            = 182;
    FLD_DAY                               = 183;
    FLD_MONTH                             = 184;
    FLD_YEAR                              = 185;
  }

  //  SETLIMITTEXTARRAY           : array[0..3] of integer;
var
  EditableQSORXData: ContestExchange;
  (* THE SAME QSO AS IT WAS LOADED, which a refused save does not change: what
    RecompleteReceivedContact compares the edited exchange with. *)
  LoadedQSORXData: ContestExchange;
  //const  eqMultsArray                          : array[1..5] of PBoolean = (nil, nil, nil, nil, nil);

implementation
uses
  { The SQLite shadow -- an IMPLEMENTATION-section use, so no interface
    cycle. It never raises and never blocks logging: see uLogStore. }
  uLogStore,
  (* TQsoMyFacts -- our station as recorded for the QSO being edited. *)
  uQsoMyFacts,
  uLogRepository,   (* FillBlankOperator *)
  (* EditedStationFactRefusal -- the save's check of our station's values. *)
  uStationFactRecord,
  (* TStationFact, sfPowerClass -- the contest's own check of a power. *)
  uSettingsModel,
  (* TDeliveryStatusList -- the read-only external-logger delivery window. *)
  uExternalDelivery,
  (* Which store a log READ comes from -- step B4/B5. *)
  uLogSource,
   uPlatformProcess,   // RunProgram / RunWindowsUtility -- the only launchers
  SysUtils,         // SystemTimeToDateTime / DateTimeToSystemTime
  MainUnit, uExternalLoggerService, uAppLogger,
  uEditQSOForm,     // the LCL form, and the id-to-control accessors
  uHamScore,         // Issue #783 -- HamScoreOnEdit / HamScoreOnDelete hooks
  uQsoDispatcher,    // TQsoMessageKind -- PostQsoEvent
  uUDPBroadcaster,   // Enabled(usContact)
  uUDPBroadcastConfig, // usContact
  uContestBase,      // ContestLoggedQSORefusal -- the contest refuses a record
  uContestRegistry,  // ContestIdentity -- the record's own contest
  uMissingSubmode,   // FillMissingSubmode
  (* SExchangeImproperLicenseYear -- a received year the contest's kind
     refuses (issue 298). *)
  uAppStrings,
  uLogNote,         // NoteText -- the note's text
  uReceivedParks,   // the parks worked, one or a list (issue 399)
  uEditedExchange,  // the exchange corrected, and what it fills (issue 580)
  uPOTAReference,   // LooksLikeAState
  uADIF,            // GetADIFStateForQSO
  uExternalLogger,  // ExternalLoggerARRLSection
  uConfigValues;

var
  (* OUR STATION AS RECORDED for EditableQSORXData, read with it -- what the
    save compares the form against, so an untouched set is not rewritten. *)
  EditableMyFacts: TQsoMyFacts;

  (* THE X-QSO BOX IS SHOWING THE CONTEST'S RULE, NOT THE OPERATOR'S FLAG.
    True when the open QSO is an X-QSO only because the contest's own rule
    refuses it -- the STORED rule result, ceOffContest (qso.is_off_contest,
    log schema 10), as it was stamped when the QSO was logged or last
    rescored. The box is checked and greyed, and the save must NOT write that
    state into ceXQSO, or a rule that changes later could not release the
    QSO. *)
  XQSOIsAutomatic: boolean;

  (* THE EXCHANGE TEXT THE BOXES AGREE WITH: as loaded, then as last taken. *)
  ExchangeShown: string;
  ExchangeRefusal: string;

(* OUR STATION AS THE SAVE WILL LEAVE IT: the form's values over the recorded
  ones -- marked edited when the operator changed any, and otherwise exactly
  what was recorded, its source included. ONE answer for the two places that
  need it: the points the save computes, and what the save writes. *)
(* THE SENT YEAR IS ITS OWN EDIT (issue 300): a changed year is written with
  the station's values as they stand, and does NOT on its own mark the station
  edited -- a never-captured row whose year is corrected keeps falling back to
  the session for the rest (uQsoMyFacts.MyFactsYearSentDiffers). A year the
  contest's kind refuses is refused by the save before this is asked
  (SentYearIsValid); here it leaves the recorded year. *)
(* THE RULE IS uQsoMyFacts.MyFactsAfterEdit (schema 9 phase 2): on a row that
  never captured its station, an edit freezes the untouched values at the
  session's -- what the row exported until now -- rather than at the blanks
  the dialog showed. The session is asked only for such a row. *)
function MyFactsAsSaved: TQsoMyFacts;
var
  typed: TQsoMyFacts;
  session: TQsoMyFacts;
begin
  typed := EditQSOReadMyFacts(EditableMyFacts);
  if not ApplyEditedSentYear(ContestIdentity(EditableQSORXData.ceContest).ReceivedYearKind,
                             EditQSOSentYearText, EditableQSORXData, typed) then
     begin
     SetFactsYearSent(typed, EditableMyFacts.YearSentKnown, EditableMyFacts.YearSent);
     end;

  session := NotCapturedMyFacts;
  if EditableMyFacts.Source = mfsNotCaptured then
     begin
     session := LogStoreCurrentMyFacts;
     end;
  Result := MyFactsAfterEdit(EditableMyFacts, typed, session);
end;

(* DOES THE SAVE WRITE OUR STATION'S COLUMNS? When the operator changed the
  station (marked edited) or the year it sent. *)
function MyFactsNeedWriting(const aSaved: TQsoMyFacts): boolean;
begin
  Result := (aSaved.Source = mfsEdited) or
            MyFactsYearSentDiffers(aSaved, EditableMyFacts);
end;

(* ARE OUR STATION'S CHANGED VALUES ONES THEIR FIELDS TAKE? The Station page's
  rules (uStationFactRecord.EditedStationFactProblem), asked of the values
  the operator CHANGED only -- an old row's value is what it sent. A refusal
  is shown as a bad call is, and the save stops. *)
function StationValuesAreValid: boolean;
var
  refusal: string;
  typed: TQsoMyFacts;
begin
  typed := EditQSOReadMyFacts(EditableMyFacts);
  refusal := EditedStationFactRefusal(EditableMyFacts, typed);
  (* THE CONTEST'S NARROWER RULE, of a power the operator changed (the ALL
    JA's four letters). *)
  if (refusal = '') and
     (typed.PowerClass <> EditableMyFacts.PowerClass) then
     begin
     refusal := ContestIdentity(EditableQSORXData.ceContest).StationFactProblem(
        sfPowerClass, UTF8Decode(typed.PowerClass));
     end;
  (* And of a member number the operator changed (schema 15): the contest
    that sends one judges its shape; the base class takes any. *)
  if (refusal = '') and
     (typed.MemberNo <> EditableMyFacts.MemberNo) then
     begin
     refusal := ContestIdentity(EditableQSORXData.ceContest).StationFactProblem(
        sfMemberNo, UTF8Decode(typed.MemberNo));
     end;
  Result := refusal = '';
  if not Result then
     begin
     showwarning(refusal);
     end;
end;

(* IS THE TYPED SENT YEAR ONE THE QSO'S CONTEST CAN SEND? Empty is (no year). *)
function SentYearIsValid: boolean;
var
  scratch: TQsoMyFacts;
begin
  scratch := EditableMyFacts;
  Result := ApplyEditedSentYear(ContestIdentity(EditableQSORXData.ceContest).ReceivedYearKind,
                                EditQSOSentYearText, EditableQSORXData, scratch);
end;

(* THE BOXES OF THE RECEIVED VALUES aFields NAMES, filled from the contact --
  all of them when it is loaded, the changed ones when the exchange is
  corrected. *)
procedure ShowReceivedValues(const aFields: TExchangeFields);
var
  qsoContest: TContestBase;
begin
   qsoContest := ContestIdentity(EditableQSORXData.ceContest);

   (* EVERY NUMBER BOX IS WRITTEN ON EVERY LOAD, EMPTY FOR NONE (issue 475).
     These were written only when the QSO had a value, and the form is hidden
     and reused: the box kept the previous QSO's number, and the save read it
     back as typed into THIS QSO. The rule is
     uEditQSOForm.EditQSOOptionalNumberText; the save reads an empty box as the
     same "none" it was emptied for. *)
   if xfAge in aFields then
      begin
      EditQSOSetText(FLD_AGE, EditQSOOptionalNumberText(EditableQSORXData.Age, 0));
      end;
   if xfCheck in aFields then
      begin
      EditQSOSetText(FLD_CHECK, EditQSOOptionalNumberText(EditableQSORXData.Check, 0));
      end;
   if xfChapter in aFields then
      begin
      EditQSOSetText(FLD_CHAPTER, string(EditableQSORXData.Chapter));
      end;
   if xfClass in aFields then
      begin
      EditQSOSetText(FLD_CLASS, string(EditableQSORXData.ceClass));
      end;

   (* THE RECEIVED NUMBER. The rule is uContestBase.ReceivedNumberTextOf, which
     the log grid's cell asks too: '' for a QSO with no number (-1) and for one
     that carries an ITU region (ARRL 10 Meter's maritime mobile, interim until
     issue 468), the number otherwise, 0 included. The save reads an empty box
     as "not typed" and keeps the loaded value. *)
   if (xfNumber in aFields) or (xfRegion in aFields) then
      begin
      EditQSOSetText(FLD_NUMBERRECEIVED, ReceivedNumberTextOf(EditableQSORXData));
      end;

   (* THE ZONE BOX SHOWS THE RECEIVED YEAR in a contest that receives one
     (issue 298, stage 2): the record's own field, as the operator types it
     ('05'), asked of the record's own contest. Everywhere else, the zone.
     The box's label and length follow the contest first (stage 3: 'Year',
     four digits for a four-digit year), so the text is never cut to the
     designed two. *)
   if xfZone in aFields then
      begin
      EditQSOShowZoneBox(qsoContest);
      if qsoContest.ReceivedYearKind <> rykNone then
         begin
         EditQSOSetText(FLD_ZONE,
                        ReceivedYearTextOf(qsoContest.ReceivedYearKind, EditableQSORXData));
         end
      else
         begin
         EditQSOSetText(FLD_ZONE, EditQSOOptionalNumberText(EditableQSORXData.Zone, DUMMYZONE));
         end;
      end;

   if xfName in aFields then
      begin
      EditQSOSetText(FLD_NAME, string(EditableQSORXData.Name));
      end;
   if xfPower in aFields then
      begin
      EditQSOSetText(FLD_POWER, string(EditableQSORXData.Power));
      end;
   if xfPrecedence in aFields then
      begin
      EditQSOSetText(FLD_PRECEDENCE, string(EditableQSORXData.Precedence));
      end;
   if xfPrefecture in aFields then
      begin
      EditQSOSetText(FLD_PREFECTURE, EditQSOOptionalNumberText(EditableQSORXData.Prefecture, MAXBYTE));
      end;
   if xfMemberNumber in aFields then
      begin
      EditQSOSetText(FLD_TENTENNUM, EditQSOOptionalNumberText(EditableQSORXData.TenTenNum, MAXWORD));
      end;
   if xfClubMember in aFields then
      begin
      EditQSOShowClubMember(EditableQSORXData.RcvdIsClubMember);
      end;
   (* THE ITU REGION, its own field, never the Prefix or the number. 0 (none)
     must empty a box the last QSO filled. *)
   if xfRegion in aFields then
      begin
      EditQSOShowITURegion(EditableQSORXData.RcvdITURegion);
      end;

   (* THE QTH, THEN THE PARKS (issue 399): the parks have their own box, and
     the QTH box is then empty and grayed. *)
   if xfQTH in aFields then
      begin
      EditQSOSetText(FLD_QTHSTRING, string(EditableQSORXData.QTHString));
      EditQSOShowReceivedParks(ReceivedParkList(EditableQSORXData));
      end;

   if xfReport in aFields then
      begin
      EditQSOSetInt(FLD_RSTRECEIVED, EditableQSORXData.RSTReceived);
      end;
   if xfReportSent in aFields then
      begin
      EditQSOSetInt(FLD_RSTSEND, EditableQSORXData.RSTSent);
      end;

   (* THE WORKED STATION'S STATE: the field itself where it may be typed, else
     what the ADIF STATE says -- DomesticQTH may be a county or a section
     there. *)
   if (xfState in aFields) or (xfQTH in aFields) then
      begin
      EditQSOSetText(FLD_DOMMULTQTH, string(EditableQSORXData.DomMultQTH));
      if qsoContest.EditsWorkedState then
         begin
         EditQSOShowWorkedState(string(EditableQSORXData.DomesticQTH), True);
         end
      else
         begin
         EditQSOShowWorkedState(GetADIFStateForQSO(EditableQSORXData), False);
         end;
      (* ITS ARRL SECTION, only where the contest's exchange is one: a state
        party's OH is Ohio, not a section. *)
      EditQSOShowWorkedSection(ExternalLoggerARRLSection(EditableQSORXData));
      end;
end;

(* aChanged shown again, and every box the exchange fills shown and grayed: the
  exchange is where those are corrected. Shown even when unchanged, so that
  something typed in the box before it went gray does not stay in it. *)
procedure ShowWhatTheExchangeGives(const aChanged: TExchangeFields);
var
  given: TExchangeFields;
begin
   given := FieldsReadFromExchange(EditableQSORXData, ExchangeShown);
   ShowReceivedValues(aChanged + given);
   EditQSOGrayExchangeFields(given);
end;

function ExchangeTakenFromForm: boolean;
var
  typed: string;
  before: ContestExchange;
  corrected: ContestExchange;
  refusal: string;
  changed: TExchangeFields;
begin
   Result := True;
   typed := EditQSOReceivedExchangeText;
   (* The box shows capitals: a name stored as Tom is not a correction. *)
   if UnicodeSameText(typed, ExchangeShown) then
      begin
      ExchangeRefusal := '';
      EditQSOSayExchangeRefused('');
      Exit;
      end;

   before := EditableQSORXData;
   corrected := before;
   (* Read for the call, band and mode as they are on the screen now. *)
   corrected.Callsign := CallString(AnsiString(EditQSOGetText(FLD_CALLSIGN)));
   corrected.ExtMode := ExtendedModeType(EditQSOGetItemIndex(FLD_MODE));
   corrected.Mode := GetModeFromExtendedMode(corrected.ExtMode);
   if not So2R_Swap then
      begin
      corrected.Band := BandType(EditQSOGetItemIndex(FLD_BAND));
      end;

   Result := ApplyEditedExchange(corrected, ExchangeShown, typed, refusal);
   ExchangeRefusal := refusal;
   if not Result then
      begin
      EditQSOSayExchangeRefused(refusal);
      Exit;
      end;

   ExchangeRefusal := '';
   EditQSOSayExchangeRefused('');
   changed := ExchangeFieldsThatDiffer(before, corrected);
   EditableQSORXData := corrected;
   ExchangeShown := typed;
   ShowWhatTheExchangeGives(changed);
end;

// Fills the form from the log record under the edit cursor.
//
// Answers FALSE for every record this dialog refuses to edit -- a note, a
// skipped QSO, anything that is not rkQSO, and a log that will not open. The
// Win32 version expressed each of those as `goto 1` into its WM_CLOSE arm; the
// form closes on False.
function LoadQSOIntoEditForm: boolean;
var
  IndexInMap: integer;
  lpNumberOfBytesRead: Cardinal;
  qsoWhen: TDateTime;
  deliveries: TDeliveryStatusList;
begin
   Result := False;

   IndexInMap := IndexOfItemInLogForEdit;

   (* A RECORD INDEX NOW, not a byte offset -- see VC.IndexOfItemInLogForEdit.
      Read through the seam, so this reads whichever store the program reads. *)
   (* EVERY REFUSAL BELOW SAYS WHY, on the status line (2026-11-18): the
      form closes on False, and closing in silence is what made a double
      click on a QSO look as if it did nothing at all. *)
   if not LogSourceOpen then
      begin
      QuickDisplay(SEditQSOLogUnreadable);
      Exit;
      end;

   if not LogSourceReadAtIndex(IndexInMap, EditableQSORXData) then
      begin
      LogSourceClose;
      QuickDisplay(SEditQSOCannotRead);
      Exit;
      end;
   LogSourceClose;
   LoadedQSORXData := EditableQSORXData;

   if EditableQSORXData.ceRecordKind = rkNote then
      begin
      ShowNote(EditableQSORXData);
      Exit;
      end;

   (* THE PLAY BUTTON IS GONE (2026-09-07), with the recorder that made the
     files it played. MakeMP3Filename built a path under Config.MP3Path from the
     QSO's call, band and time -- a naming convention that belonged to TR4W's own
     recorder and describes nothing an external recorder writes. NY4I chose to
     remove playback rather than keep it pointing at a directory nothing fills.

     EditableQSORXData.MP3Record is still read from the log; it simply has no
     button to enable. *)

   if (EditableQSORXData.ceQSO_Deleted) or
      (EditableQSORXData.ceRecordKind <> rkQSO) then
      begin
      QuickDisplay(SEditQSONotEditable);
      Exit;
      end;

   // EM_SETLIMITTEXT is gone: every one of those limits is now MaxLength in the
   // .lfm, set from the same numbers. The loop that sent it to ids 180..184 went
   // with it -- only 180 exists in the template, and it is a date picker, so
   // four of those five sends went to no window at all and the fifth to a
   // control that has no such message.

   EditQSOSetText(FLD_CALLSIGN, string(EditableQSORXData.Callsign));

   (* REPLACED, NOT APPENDED (issue 237): the form is reused, and these lists
      used to grow by a full copy on every open. *)
   EditQSOFillBandAndModeLists;

   if not SO2R_Swap then
      begin
      EditQSOSetItemIndex(FLD_BAND, Ord(EditableQSORXData.Band));
      end
   else
      begin
      EditQSOSetItemIndex(FLD_BAND, Ord(inAct_Band));
      end;

   (* A record with no submode gets the one its mode implies, so the combo has
     something to select. A digital contact whose submode cannot be known shows
     NoMode and is saved as it was, not as RTTY (issue 582). *)
   FillMissingSubmode(ContestIdentity(EditableQSORXData.ceContest), EditableQSORXData);

   EditQSOSetItemIndex(FLD_MODE, Ord(EditableQSORXData.ExtMode));

   if not SO2R_Swap then
      begin
      EditQSOSetInt(FLD_FREQUENCY, EditableQSORXData.Frequency);
      end
   else
      begin
      EditQSOSetInt(FLD_FREQUENCY, inAct_Freq);
      end;

   // THE DATE FIELD, AND WHY IT IS NOW ONE LINE.
   //
   // This was DTM_SETFORMAT plus DTM_SETSYSTEMTIME against a SysDateTimePick32,
   // and it carried the defect NY4I found on the bench (2026-08-18): the format
   // message resolved to the ANSI DTM_SETFORMATA while PChar under FPC is
   // PWideChar, so the control read the UTF-16 bytes of 'HH:mm dd-MM-yyyy' as
   // ANSI -- 'H', #0 -- and the #0 ended it. The effective format was a bare
   // hour, so a QSO logged at 23:46 showed "23" in the date field, in a dialog
   // that writes back to the log. A TDateTimePicker takes a TDateTime; there is
   // no format string to get wrong and no message constant to bind to the wrong
   // width.
   (* DateUtils, NOT a Win32 SYSTEMTIME. The record existed only to be handed
     to SystemTimeToDateTime -- so the whole detour is one EncodeDateTime, and
     SYSTEMTIME was the only thing left in this unit needing the Windows unit.

     TryEncodeDateTime RATHER THAN EncodeDateTime, and that is a fix rather
     than a translation: a log record with a zeroed or damaged date -- month 0,
     day 0 -- used to be handed to SystemTimeToDateTime, which is documented as
     undefined for input it would not itself have produced. EncodeDateTime
     raises EConvertError on the same input, which in a dialog that OPENS on a
     QSO would be an exception instead of a date field. Try* reports it, and
     the QSO still opens showing the epoch. *)
   if not TryEncodeDateTime(EditableQSORXData.tSysTime.qtYear + 2000,
                            EditableQSORXData.tSysTime.qtMonth,
                            EditableQSORXData.tSysTime.qtDay,
                            EditableQSORXData.tSysTime.qtHour,
                            EditableQSORXData.tSysTime.qtMinute,
                            EditableQSORXData.tSysTime.qtSecond,
                            0, qsoWhen) then
      begin
      qsoWhen := 0;
      if logger <> nil then
         begin
         logger.Warn('[EditQSO] QSO has an unusable date (%d-%d-%d %d:%d:%d) ' +
                     '-- showing the epoch instead',
                     [EditableQSORXData.tSysTime.qtYear + 2000,
                      EditableQSORXData.tSysTime.qtMonth,
                      EditableQSORXData.tSysTime.qtDay,
                      EditableQSORXData.tSysTime.qtHour,
                      EditableQSORXData.tSysTime.qtMinute,
                      EditableQSORXData.tSysTime.qtSecond]);
         end;
      end;
   EditQSOSetDateTime(qsoWhen);

   EditQSOSetText(FLD_COMPUTERID, string(EditableQSORXData.ceComputerID));
   EditQSOSetInt(FLD_QSOPOINTS, EditableQSORXData.QSOPoints);

   EditQSOSetCheck(FLD_SAP,     EditableQSORXData.ceSearchAndPounce);
   EditQSOSetCheck(FLD_DELETED, EditableQSORXData.ceQSO_Deleted);
   EditQSOSetCheck(FLD_DUPE,    EditableQSORXData.ceDupe);

   // Issue #750: X-QSO. Read back on save in the matching block below.
   (* The operator's flag OR the contest's rule AS STORED -- the same question
     the Cabrillo and ADIF exports ask (StoredQSOIsXQSO); nothing is worked
     out here (log schema 10). When only the rule says so, the box is checked
     but greyed: it is a fact about the contest, not a choice the operator
     made, and the save leaves the operator's flag alone. *)
   XQSOIsAutomatic := (not EditableQSORXData.ceXQSO) and
                      EditableQSORXData.ceOffContest;
   EditQSOSetCheck(FLD_XQSO, StoredQSOIsXQSO(EditableQSORXData));
   EditQSOSetEnabled(FLD_XQSO, not XQSOIsAutomatic);

   EditQSOSetInt(FLD_NUMBERSEND, EditableQSORXData.NumberSent);

   EditQSOSetText(FLD_DXQTH,      string(EditableQSORXData.DXQTH));
   EditQSOSetText(FLD_PREFIX,     string(EditableQSORXData.Prefix));

   (* THE CONTEST SPECIFIC BOXES (issue 486, NY4I's reading (a)): the member
     number, the club member's mark and the region are shown only where the
     QSO's OWN contest states them (TContestBase.ContestSpecificValues),
     both ways on every load -- the form is reused. A QSO whose contest has
     no class is no contest: nil, no box (its identity would be a plain
     TContestBase, which states nothing and raises). The values are still
     written into every box below: the save reads only a SHOWN one. *)
   if ContestClassFor(EditableQSORXData.ceContest) <> nil then
      begin
      (* LoggedQSOContest, not the identity: ARRL DX receives a power only
         in W/VE, and the session's own object knows our station. *)
      EditQSOShowContestSpecific(LoggedQSOContest(EditableQSORXData.ceContest),
                                 SpecificValuesHeld(EditableQSORXData));
      end
   else
      begin
      EditQSOShowContestSpecific(nil, SpecificValuesHeld(EditableQSORXData));
      end;

   (* THE RECEIVED VALUES, after the boxes are chosen for the contest, on which
     the parks and the QTH depend. *)
   ShowReceivedValues([Low(TExchangeField)..High(TExchangeField)]);

   // The five mult flags and Inhibit Mults are DISPLAY ONLY -- the save path
   // never reads them back, which is exactly what BS_CHECKBOX (rather than
   // BS_AUTOCHECKBOX) said in the template. The form greys them for that reason.
   EditQSOSetCheck(FLD_INHIBITMULTS, EditableQSORXData.InhibitMults);
   EditQSOSetCheck(FLD_DXMULT,       EditableQSORXData.DXMult);
   EditQSOSetCheck(FLD_DOMESTICMULT, EditableQSORXData.DomesticMult);
   EditQSOSetCheck(FLD_PREFIXMULT,   EditableQSORXData.PrefixMult);
   EditQSOSetCheck(FLD_ZONEMULT,     EditableQSORXData.ZoneMult);

   if EditableQSORXData.ceRadio = RadioTwo then
      begin
      EditQSOSetText(FLD_RADIO, 'RADIO TWO');
      end;

   EditQSOSetText(FLD_OPERATOR, string(EditableQSORXData.ceOperator));  // Issue 601 NY4I

   (* OUR STATION AS RECORDED FOR THIS QSO (schema 3; NY4I, ruling B) --
     editable, because a rover's grid typed wrong is a correction the
     operator must be able to make. Read from the row, never from settings:
     a row written before schema 3 shows as not recorded, with empty
     fields, not as today's values. *)
   LogStoreReadMyFactsAtIndex(IndexOfItemInLogForEdit, EditableMyFacts);
   EditQSOShowMyFacts(ContestIdentity(EditableQSORXData.ceContest), EditableMyFacts);
   (* AND THE LICENCE YEAR IT SENT, from the row (issue 300) -- where a
     mistaken year is corrected. *)
   EditQSOShowSentYear(ContestIdentity(EditableQSORXData.ceContest), EditableMyFacts);

   (* WHERE EACH EXTERNAL LOGGER STANDS WITH THIS QSO -- read-only, every
     configured destination, behind a button shown when the QSO has a delivery
     row OR any logger is configured (a logger with no row is listed too, with
     why: nothing listed would read as "never tried"). Read on every load,
     because the form is reused across QSOs. *)
   LogStoreReadDeliveriesAtIndex(IndexOfItemInLogForEdit, deliveries);
   EditQSOShowDeliveries(deliveries,
      (externalLogger <> nil) and (externalLogger.ConfiguredCount > 0));

   (* THE EXCHANGE AS COPIED, where the contact is corrected (issue 580).
     Editable where its contest can read it. *)
   ExchangeShown := ExchangeTextFor(EditableQSORXData);
   ExchangeRefusal := '';
   EditQSOShowReceivedExchange(ExchangeShown, ExchangeCanBeEdited(EditableQSORXData));
   ShowWhatTheExchangeGives([]);

   Result := True;
end;

// The country, prefix and DX QTH follow the callsign as it is typed.  This was
// the EN_CHANGE arm, and it ran on a PROGRAMMATIC SetDlgItemText too -- which is
// why LoadQSOIntoEditForm sets the callsign first and the prefix and DX QTH
// afterwards, so the explicit values win. Keep that order.
procedure CallsignChangedInEditForm;
var
  TempString: ShortString;
begin
   TempString := EditQSOGetText(FLD_CALLSIGN);

   (* A REAL CLEAR: ctyLocateCall leaves the QTH untouched for a call that
     begins with '/', and the old call's country must not survive that. *)
   EditableQSORXData.QTH := Default(QTHRecord);
   ctyLocateCall(TempString, EditableQSORXData.QTH);

   if DoingPrefixMults then
      begin
      (* A real clear too: SetPrefix writes the prefix only when the contest
        has a key for this call. *)
      EditableQSORXData.Prefix := '';
      SetPrefix(EditableQSORXData);
      EditQSOSetText(FLD_PREFIX, string(EditableQSORXData.Prefix));
      end;

   EditQSOSetText(FLD_COUNTRYNAME,
     ctyGetCountryName(ctyGetCountry(TempString)));

   if DoingDXMults then
      begin
      EditQSOSetText(FLD_DXQTH, string(EditableQSORXData.QTH.CountryID));
      end;
end;

procedure AfterEditQSOClosed;
begin
   tCallWindowSetFocus;
end;

{
One notable thing missing from this code below is validation. A few items such as
CALLSIGN are checked but not items like QTH. I can edit a record to make the
state WC or the ARRl section WSX (both invalid). Considering we are editing
the current contest, it seems reasonable to add code to validate the edit
just like when the contact was first entered.
I will make this a seperate Issue to track it.
 } // ny4i 25 Feb 2016

function EditRefusedByReadOnlyLog: boolean;
begin
  (* A log made read-only by a full disk is tried again first, once: space
     freed, the edit is saved (LogStoreTryRecoverWrites). *)
  Result := not LogStoreTryRecoverWrites;
  if Result then
     begin
     QuickDisplay(LogStoreNotSavedText);
     DoABeep(Warning);
     logger.Warn('[EditQSO] the log is read-only; the edit to record %d was NOT saved',
                 [IndexOfItemInLogForEdit]);
     end
  else
     begin
     LogStoreShowRecoveryNotice;
     end;
end;

(* THE SAVE ITSELF, on EditableQSORXData. WriteQSOFromEditForm below puts the
  record back when this answers False. *)
function SaveEditedQSO: boolean;
var
  //  TCE                                   : ContestExchange;
  IndexInMap: integer;
  lpNumberOfBytesWritten: Cardinal;
  TempInteger: integer;
  TempString: string;
  lpTranslated: boolean;
  //  TempString                            : ShortString;
  TempWord: Word;
  //  TempPointer                           : PWORD;
  TempByte: Byte;
  qsoY, qsoMo, qsoD, qsoH, qsoMi, qsoS, qsoMs: word;
  editedMyFacts: TQsoMyFacts;
  qthBefore: Str10;
  saved: boolean;
begin
  Result := True;

  (* A READ-ONLY LOG TAKES NO EDIT, AND THIS IS WHERE IT IS REFUSED -- FIRST
     (2026-11-18). Below, the edit is posted to the external loggers, UDP and
     HamScore, and sent to the multi-op server, BEFORE the store is asked to
     write it -- and the store's write returns nothing. Refused any later,
     every one of them would hear of an edit the log never got. False, so the
     window stays open with the operator's changes in it (uEditQSOForm lets it
     close without asking again). *)
  if EditRefusedByReadOnlyLog then
     begin
     Result := False;
     Exit;
     end;

  // THE CONFIRMATION USED TO BE HERE, and it has moved to the two places the
  // operator can actually ask for a save -- btnSaveClick and the form's
  // OnCloseQuery (uEditQSOForm).  Reasons, in order of weight:
  //
  //   * A routine that writes 340 lines of binary into the contest log should
  //     not also be deciding whether to ask a question.  Its caller knows what
  //     the operator did; this does not.
  //   * There are now TWO ways to reach a save -- the button, and answering
  //     Yes to "Save changes?" on the way out.  Left here, the second one
  //     prompted twice for one action.
  //   * It was never guarded by whether anything had CHANGED, so it fired on a
  //     QSO nobody had touched.  In D7 that was invisible, because the Save
  //     button was only enabled once a field changed and so was unreachable on
  //     an untouched QSO.  The LCL form had lost that (it enabled Save in
  //     OnShow); with that fixed, moving the prompt out is behaviour-preserving
  //     for the button and correct for the new path.
  //
  // Settings.Log.ConfirmEditChanges still governs it -- see uEditQSOForm.

  //EditableQSORXData.QTH

  (* DecodeDateTime, not DateTimeToSystemTime -- see the note in the reader
    above. The guard on the year is unchanged: a date before 2000 leaves
    qtYear alone rather than storing a negative, because qtYear is a byte
    holding years-since-2000. *)
  DecodeDateTime(EditQSOGetDateTime, qsoY, qsoMo, qsoD, qsoH, qsoMi, qsoS, qsoMs);

  if qsoY >= 2000 then
     begin
     EditableQSORXData.tSysTime.qtYear := qsoY - 2000;
     end;
  EditableQSORXData.tSysTime.qtMonth := qsoMo;
  EditableQSORXData.tSysTime.qtDay := qsoD;
  //Time
  EditableQSORXData.tSysTime.qtSecond := qsoS;
  EditableQSORXData.tSysTime.qtMinute := qsoMi;
  EditableQSORXData.tSysTime.qtHour := qsoH;


    {Callsign}
  (* PLAIN ASSIGNMENTS FROM HERE ON (issue 386). Each field used to be zeroed
    with FillChar first. For a number that did nothing: the assignment writes
    every byte. For a ShortString it cleared the bytes past the new length,
    which nothing reads: the record goes to the database field by field, to
    the network as wire columns, and to the external loggers by field, and
    nothing compares this record by its bytes. The clears left below are
    real ones, each saying why. *)
  EditableQSORXData.Callsign := EditQSOGetText(FLD_CALLSIGN);

  if not IsAGoodCall(EditableQSORXData.Callsign) then
     begin
     showwarning(TC_CHECKCALLSIGN);
     Result := False;
     Exit;
     end;

  (* THE ITU REGION (Contest Specific, 2026-12-16), refused as a bad call is:
    '' or 0 is none, 1..3 a region, anything else is not saved. Read HERE,
    before the points below and the contest's LoggedQSORefusal, because both
    judge the record and ARRL 10's read RcvdITURegion: they must see the
    region as edited. Its own field; the store writes it as rcvd_itu_region,
    an updatable column. *)
  if not EditQSOReadITURegion(EditableQSORXData.RcvdITURegion, TempByte) then
     begin
     showwarning(SEditQSOImproperITURegion);
     Result := False;
     Exit;
     end;
  EditableQSORXData.RcvdITURegion := TempByte;

  (* THE CLUB MEMBER'S MARK (log schema 17, issue 486), read HERE for the
    same reason as the region: the PCC scores it (uContestPCC), so the points
    below must see it as edited. rcvd_is_club_member is an updatable column. *)
  EditableQSORXData.RcvdIsClubMember :=
     EditQSOReadClubMember(EditableQSORXData.RcvdIsClubMember);

  (* THE PARKS WORKED (issue 399), refused as a bad call is: anything in the
    box that is not a list of parks is not saved, and nor is a list a record
    cannot hold. An empty box is no park, and the QTH box is read below. *)
  if EditQSOReceivedParksText <> '' then
     begin
     TempString := TypedParksAsList(EditQSOReceivedParksText, OwnParkPrefix);
     if TempString = '' then
        begin
        showwarning(SStationFieldPark);
        Result := False;
        Exit;
        end;
     if not SetReceivedParks(EditableQSORXData, TempString) then
        begin
        showwarning(SReceivedParksTooMany);
        Result := False;
        Exit;
        end;
     end;

  (* THE STATE THE WORKED STATION GAVE (NY4I, 2026-12-26), kept where a state
    typed in the exchange is kept, so the ADIF STATE reads one field. Judged
    only when it was changed: the exchange may also have put a section there,
    and saving another edit must not refuse that contact. The key follows it,
    or Domestic would still show the old state (SetMultFlags fills the key
    only when it is blank). *)
  TempString := Trim(EditQSOReadWorkedState(string(EditableQSORXData.DomesticQTH)));
  (* Changed, whatever its case: a section is stored as arrlsect.dom spells it,
    NTx, and is no two-letter state. *)
  if not UnicodeSameText(TempString, Trim(string(EditableQSORXData.DomesticQTH))) then
     begin
     TempString := UnicodeUpperCase(TempString);
     if (TempString <> '') and (not LooksLikeAState(TempString)) then
        begin
        showwarning(SEditQSOImproperWorkedState);
        Result := False;
        Exit;
        end;
     EditableQSORXData.DomesticQTH := ShortString(TempString);
     EditableQSORXData.DomMultQTH := ShortString(TempString);
     end;

  //  LocateCall(EditableQSORXData.Callsign, EditableQSORXData.QTH, true);
  if DoingDXMults then
     begin
     EditableQSORXData.DXQTH := EditableQSORXData.QTH.CountryID;
     end;

  {Band}
  if SO2R_Swap then
     begin
     EditableQSORXData.Band := Inact_Band
     end
  else
     begin
     EditableQSORXData.Band := BandType(EditQSOGetItemIndex(FLD_BAND));
     end;

  {Mode}
  // Mode has an extendedMode so grab it and convert it to a modeType and store both
  EditableQSORXData.ExtMode := ExtendedModeType(EditQSOGetItemIndex(FLD_MODE));
  EditableQSORXData.Mode := GetModeFromExtendedMode(EditableQSORXData.ExtMode);

  {Frequency}
  if SO2R_Swap then
     begin
     lpNumberOfBytesWritten := inact_freq
     end
  else
     begin
     lpNumberOfBytesWritten := Cardinal(EditQSOGetInt(FLD_FREQUENCY, lpTranslated));
     end;
  //if lpNumberOfBytesWritten < MAXDWORD then
  EditableQSORXData.Frequency := lpNumberOfBytesWritten;

  {Settings.Computer.Id}
  TempString := EditQSOGetText(FLD_COMPUTERID);
  if TempString = '' then
     begin
     EditableQSORXData.ceComputerID := #0;
     end
  else
     begin
     EditableQSORXData.ceComputerID := AnsiChar(TempString[1]);
     end;
  if not (EditableQSORXData.ceComputerID in ['A'..'Z']) then
     begin
     EditableQSORXData.ceComputerID := #0;
     end;

  {Age}
  lpNumberOfBytesWritten := Cardinal(EditQSOGetInt(FLD_AGE, lpTranslated));
  if lpNumberOfBytesWritten < MAXBYTE then
     begin
     EditableQSORXData.Age := lpNumberOfBytesWritten;
     end;

  {Chapter}
  EditableQSORXData.Chapter := EditQSOGetText(FLD_CHAPTER);
  {Check}
  EditableQSORXData.Check := EditQSOGetInt(FLD_CHECK, lpTranslated);
  {ClassCE}
  EditableQSORXData.ceClass := EditQSOGetText(FLD_CLASS);

  {NumberSent}
  EditableQSORXData.NumberSent := EditQSOGetInt(FLD_NUMBERSEND, lpTranslated);

  {NumberReceived}
  TempInteger := EditQSOGetInt(FLD_NUMBERRECEIVED, lpTranslated);
  if lpTranslated then
     begin
     EditableQSORXData.NumberReceived := TempInteger;
     end;

  (* DomMultQTH is not read back: TR4W works it out, and its box is grayed. *)

  {Prefix}
  EditableQSORXData.Prefix := EditQSOGetText(FLD_PREFIX);

  {Zone}

  (* OR THE RECEIVED YEAR, in a contest that receives one (issue 298, stage 2):
    saved through StoreLicenceYear, the year field's one writer, which the
    multiplier sheet reads since stage 4 (ContestZoneMultiplierKey) -- the
    zone slot is not written. A year the contest's kind refuses is refused
    here, as a bad call is: nothing is written and the form stays open. *)
  if ContestIdentity(EditableQSORXData.ceContest).ReceivedYearKind <> rykNone then
     begin
     if not ApplyEditedReceivedYear(ContestIdentity(EditableQSORXData.ceContest).ReceivedYearKind,
                                    EditQSOGetText(FLD_ZONE), EditableQSORXData) then
        begin
        showwarning(SExchangeImproperLicenseYear);
        Result := False;
        Exit;
        end;
     (* AND THE YEAR WE SENT (issue 300), refused the same way. *)
     if not SentYearIsValid then
        begin
        showwarning(SEditQSOImproperSentYear);
        Result := False;
        Exit;
        end;
     end
  else
     begin
     TempByte := Byte(EditQSOGetInt(FLD_ZONE, lpTranslated));
     if lpTranslated then
        begin
        EditableQSORXData.Zone := TempByte
        end
     else
        begin
        if TempByte = 0 then
           begin
           EditableQSORXData.Zone := DUMMYZONE;
           end;
        end;
     end;

  (* OUR STATION'S CHANGED VALUES, refused the same way (schema 9 phase 2). *)
  if not StationValuesAreValid then
     begin
     Result := False;
     Exit;
     end;

  {Name}
  EditableQSORXData.Name := EditQSOGetText(FLD_NAME);

  {QTHString}
  (* Only where the parks box did not state it, above. *)
  qthBefore := EditableQSORXData.QTHString;
  if EditQSOReceivedParksText = '' then
     begin
     SetReceivedQTHText(EditableQSORXData, AnsiString(EditQSOGetText(FLD_QTHSTRING)));
     (* Only where the State/Prov box can be edited: elsewhere the state is
       worked out from the QTH, never the other way. *)
     if ContestIdentity(EditableQSORXData.ceContest).EditsWorkedState then
        begin
        QTHFollowsEditedState(LoadedQSORXData, EditableQSORXData);
        end;
     end;
  (* The multiplier is looked up again only for a QTH typed in its box: the
    exchange above, or the log, already gave the one that goes with it. *)
  if DoingDomesticMults and (EditableQSORXData.QTHString <> qthBefore) then
     begin
     FoundDomesticQTH(EditableQSORXData);
       {then showwarning(TC_IMPROPERDOMESITCQTH)}
     ;
     end;

  {Power}
  EditableQSORXData.Power :=
    EditQSOGetText(FLD_POWER);

  {Precedence}
  TempString := EditQSOGetText(FLD_PRECEDENCE);
  (* A real clear: an empty box means no precedence. *)
  EditableQSORXData.Precedence := #0;
  if TempString <> '' then
     begin
     EditableQSORXData.Precedence := AnsiChar(TempString[1]);
     end;

  {Prefecture}
  TempByte := Byte(EditQSOGetInt(FLD_PREFECTURE, lpTranslated));
  if lpTranslated then
     begin
     EditableQSORXData.Prefecture := TempByte;
     end;

  {TenTenNum}
  (* THE MEMBER NUMBER, read only when its box is SHOWN (issue 486): in a
    contest that states no member number the box is hidden, and the record
    keeps the value it was loaded with. *)
  if EditQSOShowsSpecificValue(csvMemberNumber) then
     begin
     TempWord := Word(EditQSOGetInt(FLD_TENTENNUM, lpTranslated));
     if lpTranslated then
        begin
        EditableQSORXData.TenTenNum := TempWord;
        end;
     end;

  {RSTSent}
  TempInteger := EditQSOGetInt(FLD_RSTSEND, lpTranslated);
  if lpTranslated then
     begin
     EditableQSORXData.RSTSent := TempInteger {TempWord};
     end;

  {RSTReceived}
  TempInteger := EditQSOGetInt(FLD_RSTRECEIVED, lpTranslated);
  if lpTranslated then
     begin
     EditableQSORXData.RSTReceived := TempInteger {TempWord};
     end;

  {Operator}

  { AN ANSI ARRAY, WRITTEN FROM A UTF-16 STRING -- and that is how the operator
    became one letter.

    ceOperator is array[0..10] of AnsiChar. tempOperator is `string`, which
    tr4w.inc makes UnicodeString, so `sizeof(char)` here is 2 and the old Move
    copied UTF-16 code units straight into the byte array: 'NY4I' landed as
    'N',#0,'Y',#0,'4',#0,'I',#0 and read back at the first #0 as "N". NY4I,
    2026-08-28: "I changed the contact for W1SSB and it updated operator to
    just N. The sanctity of a QSO is paramount."

    The round-trip harness could not see this -- Invoke-FieldCheck proves a
    value survives the CONTROL, and this is the write to the RECORD.

    Two more faults in the three lines, both silent:
      * the zero-fill used lstrlenA of the value ALREADY there, so a shorter
        new name left the tail of the old one behind;
      * nothing bounded the copy to the array, so an operator name of 11
        characters or more wrote past it, over ceSentRST and whatever follows.

    Convert once, bound it, and leave room for the terminator. }
  (* AnsiString: every other text field of the record is assigned the same
    way, so this one gets the same encoding as its neighbours. The copy is
    SetCharBufferBytes (issue 386): at most High() bytes and a terminator
    right after them -- the bound and terminator the FillChar and Move here
    used to do by hand. Bytes after the terminator are not read: the
    database takes CharBufferBytes, which stops at it. Pinned in
    uTestUtilsText.Test_SetCharBuffer_OperatorLogin. *)
  SetCharBufferBytes(EditableQSORXData.ceOperator,
                     AnsiString(EditQSOGetText(FLD_OPERATOR)));
  IndexInMap := IndexOfItemInLogForEdit;
  {SAP}
  EditableQSORXData.ceSearchAndPounce :=
    EditQSOGetCheck(FLD_SAP);

  {DELETED}
  EditableQSORXData.ceQSO_Deleted := EditQSOGetCheck(FLD_DELETED);

  {X-QSO -- Issue #750.  Not claimed for credit but stays in the log for
   NIL protection of the other station.  Counts for nothing else
   (multipliers, points, dupe check), and the Cabrillo export emits an
   `X-QSO:` line prefix.  ADIF export emits APP_TR4W_CLAIMEDQSO=0 so a
   round-trip preserves the flag.}
  if not XQSOIsAutomatic then
     begin
     EditableQSORXData.ceXQSO := EditQSOGetCheck(FLD_XQSO);
     end;

  (* AN EDIT SAVE IS WHERE THE CONTEST'S RULE IS STAMPED AGAIN -- log schema
     10. The band, the mode, the QTH or our station may have changed, and the
     rule follows the QSO as edited: an X-QSO by the rule alone is released
     by an edit that puts it on a contest band, and a QSO edited off one
     becomes one. Re-stamped on EVERY save rather than only when a field the
     rule reads changed: which fields those are is the contest's business
     (the host-area rule reads the QTH), and the stamp is one cheap call.
     Before anything below reads the record, so HamScore, UDP, the external
     loggers, the network packet and the stored row all carry the answer.
     The operator's flag above is never written from it. *)
  StampOffContest(EditableQSORXData);

  (* WHAT ELSE THE EDITED EXCHANGE TELLS ABOUT THE STATION, by its contest. *)
  RecompleteReceivedContact(ContestIdentity(EditableQSORXData.ceContest),
                            LoadedQSORXData, EditableQSORXData);

  (* THE CONTEST MAY REFUSE THE RECORD OUTRIGHT -- TContestBase.
    LoggedQSORefusal (2026-10-23; RTC's serial 0: "should have never made it
    past input editing"). Shown and refused exactly as the bad call above:
    nothing is written and the form stays open. Asked of the record's own
    contest, station-less -- the rule is about the record. *)
  TempString := ContestLoggedQSORefusal(ContestIdentity(EditableQSORXData.ceContest),
                                        EditableQSORXData);
  if TempString <> '' then
     begin
     showwarning(TempString);
     Result := False;
     Exit;
     end;

  (* THE POINTS, WHEN EVERY FIELD HAS ITS FINAL VALUE (issue 580). They were
    worked out before the band, the mode and most of the exchange were read, so
    the row and the external loggers got the points of the QSO as it was.
    BY THE STATION THIS QSO WILL HAVE ONCE SAVED (log schema 3, stage 3) --
    its recorded one, or the operator's correction of it in this dialog. *)
  CalculateQSOPoints(EditableQSORXData, MyFactsAsSaved);

  (* A BLANK OPERATOR BOX MEANS THE STATION (issue 184), here so that the loggers
    and the network get it as the row does. *)
  FillBlankOperator(EditableQSORXData, [MyFactsAsSaved.Call,
                                        UTF8Encode(Settings.My.Call)]);

  (* A GATE ON OPENING THE BINARY .TRW STOOD HERE AND DISCARDED EVERY EDIT on
    a log this build made, which has no .TRW (NY4I's bench, 2026-09-02). The
    .TRW routines are deleted now (issue 385).

    THE LogSourceClose THAT FOLLOWED IT IS GONE TOO. It closed a source this
    routine never opened: LoadQSOIntoEditForm opens and closes its own around
    the read (uEditQSO.pas:169-179), so this was unbalanced in the other
    direction. LogStoreUpdateQSOAtIndex opens what it needs. *)

  (* THE ROW IS STORED DIRTY, so the server hears of the edit even when no
     link is up now -- the STORE sets it on this write (uLogStore.
     OwedToTheServer, issue 386), and the flag is cleared when the server
     confirms the edit (uNet.SettleServerProgress). *)

  (* NO DIVISION ANY MORE, AND THAT DIVISION WAS A BUG.

     This read `IndexInMap div SizeOf(ContestExchange)` to turn a byte offset
     back into a record position. SizeOfTLogHeader and SizeOf(ContestExchange)
     are BOTH 376 bytes, so the offset of record k is (k + 1) * 376 and the
     division returned k + 1: every edit updated the row AFTER the one the
     operator was editing. Both stores held a QSO the operator never touched,
     and the one they did edit kept its old values.

     IndexInMap is the record index itself now, so there is nothing to
     convert. *)
  (* OUR STATION IS WRITTEN ONLY WHEN THE OPERATOR CHANGED IT, marked
    edited, with the QSO, in one transaction. Left alone, the row keeps
    exactly what it had, its source included: an edit changes only what was
    edited (Q13). *)
  editedMyFacts := MyFactsAsSaved;
  if MyFactsNeedWriting(editedMyFacts) then
     begin
     saved := LogStoreUpdateQSOAtIndex(IndexInMap, EditableQSORXData, editedMyFacts);
     end
  else
     begin
     saved := LogStoreUpdateQSOAtIndex(IndexInMap, EditableQSORXData);
     end;

  (* NOT COMMITTED: NOTHING IS SAID TO ANYONE, AND THE WINDOW STAYS OPEN with
     the operator's changes in it (issue 349). The store has logged why, and
     a failure that made the log read-only or stood it down has had its one
     modal; the status line says it again, as a refused QSO does. False keeps
     the form open (btnSaveClick, HandleCloseQuery). *)
  if not saved then
     begin
     QuickDisplay(LogStoreChangeNotSavedText);
     DoABeep(Warning);
     logger.Warn('[EditQSO] the edit to record %d was NOT saved; nothing was ' +
                 'sent to the network, the external loggers, UDP or HamScore',
                 [IndexInMap]);
     Result := False;
     Exit;
     end;

 end;

(* THE SAVED EDIT, TOLD TO THE NETWORK, UDP, THE EXTERNAL LOGGERS AND HAMSCORE
  -- AFTER THE RESCORE (issue 580). Whether the contact is a dupe, and which
  multipliers it earns, depend on the rows before it, and only the rescore works
  them out: announced before it, a contact edited into a dupe went out with
  points. Read back from the log, so what is told is what the log holds. *)
procedure AnnounceSavedEdit(const aRecordIndex: integer);
var
  saved: ContestExchange;
  facts: TQsoMyFacts;
  sent: AnsiString;
  secondKey: integer;
  found: boolean;
begin
  found := False;
  if LogSourceOpen then
     begin
     found := LogSourceReadAtIndex(aRecordIndex, saved);
     (* Our station and the sent exchange as the row holds them (issue 95), a
        correction made in this window included. *)
     LogSourceReadStationAtIndex(aRecordIndex, facts, sent);
     LogSourceClose;
     end;
  if not found then
     begin
     logger.Error('[EditQSO] the edit to record %d is in the log but could not ' +
                  'be read back; it was not announced', [aRecordIndex]);
     Exit;
     end;

  // Deleted QSOs send a contactdelete only.
  // Edited (non-deleted) QSOs send a contactreplace so consumers update in place.
  if saved.ceQSO_Deleted then
     begin
     // Issue #783 -- HamScore RTC: send <contactdelete> next cycle.
     // ONE MESSAGE to the QSO dispatcher: UDP, external logger, HamScore.
     PostQsoEvent(qmDeleted, saved, NotCapturedMyFacts, '', 0,
                  UDPBroadcaster.Enabled(usContact), True);
     end
  else if saved.ceXQSO then
     begin
     // Issues #949 / #954 -- X-QSO is NOT a delete. The contact really happened,
     // so it stays in the log and the external logger and keeps the serial it
     // consumed; it is only removed from the CONTEST score. So drop it from the
     // score feeds (contactdelete to UDP + HamScore) but deliberately DO NOT
     // touch the external logger. (The serial it consumed is preserved because
     // the next serial is the high-water mark of numbers actually sent, not a
     // QSO count -- the X-QSO record stays in the log so it still counts toward
     // that mark.  See NextSerialToSend / MaxSerialSent, Issue #954.)
     PostQsoEvent(qmDeleted, saved, NotCapturedMyFacts, '', 0,
                  UDPBroadcaster.Enabled(usContact), False);
     end
  else
     begin
     // Issue #957 -- an edit is a delete of the original record followed by a
     // re-log of the edited one.  The external logger gets it as ONE atomic
     // replace (the PrepareOp / SubmitOp pair): the delete and re-log go on
     // separate connections (DXKeeper reads one command per connection), and
     // the re-log is sent only if the delete succeeds.
     // Issue #783 -- HamScore RTC: send <contactreplace> next cycle.
     (* ITS SECOND DOMESTIC KEY (issue #318) as the sheet stood when it was
        logged: the rows before it replayed, then the record as edited. *)
     secondKey := AdditionalDomesticMultipliersOfLoggedQSO(aRecordIndex, saved);
     PostQsoEvent(qmEdited, saved, facts, sent, secondKey,
                  UDPBroadcaster.Enabled(usContact), True);
     end;

  (* THE SERVER HEARS OF THE EDIT ONLY ONCE IT IS IN THE LOG (issue 349). *)
  SendRecordToServer(NET_WIRE_EDIT_ID, saved);
end;

(* THE CHANGE IS IN THE LOG AND THE RESCORE AFTER IT IS NOT: the stored points
  may be out of date, so no one is told of the change (issue 580). The server
  still gets it: the row is stored as owed to it. *)
procedure SayNotRescored;
begin
  QuickDisplay(SLogSavedNotRescored);
  DoABeep(Warning);
  logger.Error('[EditQSO] the change is in the log but the rescore after it ' +
               'failed; it was not announced (Club Log and WRL queue it with the row)');
end;

function WriteQSOFromEditForm: boolean;
var
  before: ContestExchange;
  rescored: boolean;
begin
  (* THE EXCHANGE FIRST: Save can be reached with the box still holding the
    focus, and the save reads the boxes it fills. BEFORE the copy below: once
    taken, the boxes and ExchangeShown agree with it, so a save refused for
    another reason must not take it back from the record. *)
  if not ExchangeTakenFromForm then
     begin
     showwarning(ExchangeRefusal);
     EditQSOFocusReceivedExchange;
     Result := False;
     Exit;
     end;

  before := EditableQSORXData;
  Result := SaveEditedQSO;
  if not Result then
     begin
     (* A REFUSED SAVE CHANGES NOTHING. What was typed is still in the boxes. *)
     EditableQSORXData := before;
     Exit;
     end;

  rescored := tUpdateLog(actRescore);
  if not rescored then
     begin
     SayNotRescored;
     Exit;
     end;
  AnnounceSavedEdit(IndexOfItemInLogForEdit);
end;

function SaveQSOToEditableLog: boolean;
begin
  Result := WriteQSOFromEditForm;
  if not Result then
     begin
     Exit;
     end;

  (* THE LOG EDIT WINDOW REFRESHES ITSELF NOW.

    This deleted a row out of the old Win32 dialog's listview and re-inserted
    it, because that list held the rows and nothing else could have known the
    QSO had changed. uLogEditForm is a VIRTUAL list: it holds no rows, so it
    re-reads the record the next time it paints, and it invalidates itself
    after the editor closes. Nothing here needs to know it exists.

    The three globals this used -- FullLogEditHandle, LogEditListView,
    FullLogEditIndex -- went with the dialog. *)

  LoadinLog;
  if FindStationInCallsignColumn(EditableQSORXData.Callsign) = -1 then
     begin
     AddCallsignToStationColumn(EditableQSORXData.Callsign);
     end;
  UpdateAllStationsList;
  So2R_Swap := False;
end;

procedure AnnounceStationCorrection(const aRowIds, aRecordIndexes: array of Int64;
                                    const aPeer: array of boolean;
                                    aRescore: boolean);
var
   rec: ContestExchange;
   facts: TQsoMyFacts;
   sent: AnsiString;
   secondKey: integer;
   i: integer;
   announced: integer;
   unread: integer;
begin
   (* See the declaration. THE RESCORE FIRST: the bulk write changed only our
      station's columns, so every announced record must carry the points the
      corrected station earns -- Edit QSO recalculates before its write; this
      write did not. Not for the operator alone: no score reads it. *)
   if aRescore then
      begin
      if not RescoreLog then
         begin
         SayNotRescored;
         Exit;
         end;
      end;

   announced := 0;
   unread := 0;
   for i := 0 to High(aRowIds) do
      begin
      if aPeer[i] then
         begin
         Continue;
         end;
      (* The repository's own type is not named here (uLogRepository is not
         in this unit's uses); LogStoreRepository is nil only when the store
         was stood down, and then nothing more can be read. *)
      if LogStoreRepository = nil then
         begin
         unread := unread + (Length(aRowIds) - i);
         Break;
         end;
      if not LogStoreRepository.LoadQSO(aRowIds[i], rec) then
         begin
         Inc(unread);
         Continue;
         end;
      if not LogStoreRepository.LoadQSOMyFacts(aRowIds[i], facts, sent) then
         begin
         facts := NotCapturedMyFacts;
         sent := '';
         end;
      if not StoredQSOIsXQSO(rec) then
         begin
         (* As the sheet stood when it was logged -- the same question Edit
            QSO asks. It replays the log up to the row only for a host-state
            party with a second domestic key; every other contest answers at
            once. *)
         secondKey := AdditionalDomesticMultipliersOfLoggedQSO(aRecordIndexes[i], rec);
         PostQsoEvent(qmEdited, rec, facts, sent, secondKey,
                      UDPBroadcaster.Enabled(usContact), True);
         end;
      SendRecordToServer(NET_WIRE_EDIT_ID, rec);
      Inc(announced);
      end;

   if logger <> nil then
      begin
      logger.Info('[EditQSO] station correction announced as %d edit(s); %d row(s) ' +
                  'could not be read back and were not announced', [announced, unread]);
      end;
end;

function CheckSystemTimeRecord(Time: TQSOTime): boolean;
begin
  Result := True;
  if not (Time.qtYear in [0..255]) then
     begin
     Result := False;
     end;
  if not (Time.qtMonth in [1..12]) then
     begin
     Result := False;
     end;
  if not (Time.qtDay in [1..31]) then
     begin
     Result := False;
     end;
  if not (Time.qtHour in [0..23]) then
     begin
     Result := False;
     end;
  if not (Time.qtMinute in [0..59]) then
     begin
     Result := False;
     end;
  if not (Time.qtSecond in [0..59]) then
     begin
     Result := False;
     end;
  if Result = False then
     begin
     showwarning(TC_CHECKDATETIME);
     end;
end;

procedure ShowNote(CE: ContestExchange);
begin
  (* THE NOTE'S TEXT. Prefix read as a ShortString takes a note's first
    character as a length -- see uLogNote. *)
  ShowMessage(SysUtils.Format(AnsiString(LclText(RC_NOTE + ' :'#13#10#13#10'%s')),
                              [string(NoteText(EditableQSORXData))]));
end;

procedure OpenEditQSOWindow;
begin
   // ICC_DATE_CLASSES went with the template. It registered the common
   // control class behind SysDateTimePick32 so DialogBox could create one
   // from the resource; a TDateTimePicker brings its own.
   uEditQSOForm.ShowEditQSO;
end;

end.

