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
     Public License along with TR4W in  GPL_License.TXT.
If not, ref:
http://www.gnu.org/licenses/gpl-3.0.txt
}
unit uRadioEditForm;
{$I ..\..\tr4w.inc}

{
  The Radio editor: one radio DEFINITION, edited in isolation.

  A DESIGNED FORM.  The layout lives in uRadioEditForm.fmx and is edited in the
  IDE; this unit holds behaviour.  Split out of uPrefsForm 2026-08-06 to make
  that possible -- a designed form owns a resource named for its unit, so one
  form per unit is not a style preference here, it is what the IDE and the
  form-resource directive require.  The unit it came from held two forms and
  2,336 lines.

  The .fmx was GENERATED from the running code-built form rather than
  hand-authored, so the designed layout started out identical to the one that
  had been tested, to the pixel.  Positions are still absolute; converting them
  to Align/Anchors is a designer job and does not need this file.

  WHAT DELIBERATELY STAYS IN CODE.

  POPULATION.  The port and radio-type combos depend on what is plugged into
  the machine and what the registry holds, neither of which can be expressed in
  a .fmx.  The .lfm declares no items for them, and items added at run time
  are never written back into the resource (the IDE only streams what the
  designer holds), so one machine's hardware cannot be frozen into it.

  CAPTIONS ARE THE DESIGNER'S, in English (NY4I 2026-08-06).  What you type in
  the Object Inspector is what ships in the English build -- there is no code to
  keep in step, and no caption that looks right in the designer and is silently
  replaced at run time.  TranslateForm (uLCLTranslate) then overrides only the
  keys a language table supplies and FALLS THROUGH to the designed text
  otherwise.  Text that changes at run time is a different matter and stays in
  code: 'Searching...' on the Discover button, the CI-V default hint, every
  message box.
}

interface

uses
   SysUtils,
   Classes,
   System.UITypes,
   Controls,
   Forms,
   StdCtrls,
   ExtCtrls,
   ComCtrls,
   uSearchBox,     (* TSearchBox -- the radio type list *)
   uRadioConfigStore,
  uTR4WStrings;

type
   // Reports the editor's outcome.  A callback rather than a modal result,
   // because the editor is modeless -- see the unit header.
   TRadioEditDone = procedure(const aAccepted: boolean) of object;
   TDescribeRadioAddress = function(const aAddress: string): string of object;

   // PUBLISHED, and that is a requirement rather than a style choice.  This form
   // is being converted to a designed .fmx, and streaming binds a control to a
   // field only when the field is published and its name matches the component's
   // Name exactly -- hence the designer-idiomatic names with no F prefix, which
   // is also what the IDE will generate for anything dropped on the form later.
   //
   // The event handlers are published for the same reason and a less obvious
   // one: TWriter stores an event as the NAME of a published method, so a
   // private handler is not written to the resource at all.  That failure is
   // silent -- the form opens looking perfect and does nothing when clicked.
   TRadioEditForm = class(TForm)
      (* EVERYTHING BUT THE FOOTER BUTTONS lives in this one panel, so another
        window can take it whole: the setup wizard shows the editor as one of
        its own pages (EditRadioIn).  Nothing about the controls changed -- they
        are still this form's components, named as before, and every handler
        below is still theirs. *)
      pnlContent: TPanel;
      lblName: TLabel;
      edtName: TEdit;
      lblType: TLabel;
      cbxType: TSearchBox;
      // The TABS are the transport selector -- there is no separate combo.
      // Transport is exclusive, so a combo plus a visible group would be two
      // controls expressing one fact and free to disagree.  Choosing the tab IS
      // choosing the connection, and its parameters are what the tab reveals.
      tbcTransport: TPageControl;
      tabSerial: TTabSheet;
      tabNetwork: TTabSheet;
      tabAdvanced: TTabSheet;
      lblPort: TLabel;
      cbxPort: TSearchBox;
      lblBaud: TLabel;
      edtBaud: TEdit;
      // The serial frame as three pickers rather than a typed '8N1'.  It is
      // not only tidier: a free-text frame can be wrong in ways that are
      // invisible until the radio does not answer, and '8N1' vs '8-N-1' vs
      // 'N81' all look reasonable to someone typing quickly.  Three groups can
      // only ever produce a combination the parser accepts.
      //
      // EACH GROUP LIVES IN ITS OWN PANEL, and that is load-bearing rather than
      // decorative.  FMX separated radio buttons by GroupName; the LCL has no
      // GroupName at all and groups by PARENT -- TRadioButton.Checked := True
      // unchecks every SIBLING TRadioButton (lcl/include/radiobutton.inc:107).
      // Parented flat onto tabSerial, all seven would form one group, and
      // RefreshFrom would leave exactly one button lit across all three rows:
      // it sets data bits, then parity (unchecking data bits), then stop bits
      // (unchecking parity).  The panels are BevelOuter=bvNone with an empty
      // caption, so they are invisible -- they exist only to draw the grouping
      // boundary the LCL reads.
      pnlDataBits: TPanel;
      lblDataBits: TLabel;
      optData7, optData8: TRadioButton;
      pnlParity: TPanel;
      lblParity: TLabel;
      optParityNone, optParityOdd, optParityEven: TRadioButton;
      pnlStopBits: TPanel;
      lblStopBits: TLabel;
      optStop1, optStop2: TRadioButton;
      // The CAT port has its own two control lines, same NONE/OFF/ON/CW/PTT
      // vocabulary as the keyer port's.  A rig keyed through its CAT cable uses
      // these; one wired to a separate keying interface uses the keyer port's.
      lblCatRTS: TLabel;
      cbxCatRTS: TSearchBox;
      lblCatDTR: TLabel;
      cbxCatDTR: TSearchBox;
      lblIP: TLabel;
      edtIP: TEdit;
      { THE CAPTION SAYS 'IP port', THE IDENTIFIERS SAY TCP, AND THAT IS
        DELIBERATE.

        The label was 'TCP port' and it was wrong for the radios most likely to
        use this field: Icom's LAN protocol is UDP -- see docs/ICOM_NETWORK_SPEC
        and uIcomNetworkTransport, which opens SOCK_DGRAM/IPPROTO_UDP. Elecraft
        and Flex are TCP. One box, two transports, so the caption names neither
        (NY4I, bench, 2026-08-29).

        'Control port' was the other candidate and is taken: that is already the
        radio's COM port, in 'RADIO ONE CONTROL PORT'. 'IP port' also sits
        directly under 'IP address', which is the field it belongs with.

        The identifiers and the config command 'RADIO ONE TCP PORT' keep the old
        spelling on purpose -- renaming a config key would silently drop the
        value out of every existing tr4w.ini. }
      lblTCPPort: TLabel;
      edtTCPPort: TEdit;
      lblUser: TLabel;
      edtUser: TEdit;
      lblPassword: TLabel;
      edtPassword: TEdit;
      btnDiscover: TButton;
      lblFound: TLabel;
      cbxFound: TSearchBox;
      lblKeyerPort: TLabel;
      cbxKeyerPort: TSearchBox;
      // The keyer port has TWO control lines and each is assigned a JOB
      // (NONE/OFF/ON/CW/PTT), which is how one keys CW while the other drives
      // PTT -- as the original TR4W radio dialog offered (NY4I 2026-08-07).
      // Not a DTR-or-RTS choice.
      lblKeyerRTS: TLabel;
      cbxKeyerRTS: TSearchBox;
      lblKeyerDTR: TLabel;
      cbxKeyerDTR: TSearchBox;
      lblKeyerStopBits: TLabel;
      cbxKeyerStopBits: TSearchBox;
      edtCIV: TEdit;
      edtHamLibID: TEdit;
      lblStartup: TLabel;
      edtStartup: TEdit;
      chkPolling: TCheckBox;
      chkUseHamLib: TCheckBox;
      // Radio-scoped settings that used to sit in the flat config-command list,
      // where they read as applying to the station rather than to one rig
      // (NY4I 2026-08-05).  Their CFGCA rows are now csOwned.
      edtFilterByte: TEdit;
      edtDataMode: TEdit;
      lblAutoInfo: TLabel;
      edtAutoInfo: TEdit;
      lblFreqOffset: TLabel;
      edtFreqOffset: TEdit;
      (* FREQUENCY POLL RATE, per radio since issue 235 step 3 -- milliseconds,
        FREQUENCY_POLL_RATE_MIN..MAX. Blank means the default. *)
      lblPollRate: TLabel;
      edtPollRate: TEdit;
      chkWideCW: TCheckBox;
      chkFT1000MPReverse: TCheckBox;
      btnOK: TButton;
      btnCancel: TButton;

      // The labels of the model-only fields, kept so they can be greyed WITH
      // their field (NY4I 2026-08-05).  Disabling the edit alone is invisible:
      // the gating code blanks a disabled field's Text and TextPrompt, so what
      // is left is an empty box that looks exactly like an enabled one, under a
      // caption still drawn in full black.  Greying the caption is what makes
      // "this radio does not have that setting" legible -- and it is the
      // convention every other Windows dialog uses.
      lblCIV: TLabel;
      lblFilterByte: TLabel;
      lblDataMode: TLabel;
      lblHamLibID: TLabel;

      procedure HandleTypeChange(Sender: TObject);
      procedure HandleTransportChange(Sender: TObject);
      (* Driving the radio through HamLib, or not, changes which fields mean
        anything -- see UpdateEnabledState. *)
      procedure HandleUseHamLibClick(Sender: TObject);
      procedure HandleDiscover(Sender: TObject);
      procedure HandleFoundSelect(Sender: TObject);
      procedure HandleOK(Sender: TObject);
      procedure HandleCancel(Sender: TObject);
      procedure HandleShow(Sender: TObject);
      procedure HandleClose(Sender: TObject; var Action: TCloseAction);
      procedure HandleCloseQuery(Sender: TObject; var CanClose: boolean);
   private
      // STATE, not controls: nothing here is streamed, so it keeps the F prefix
      // and stays private.
      FRadio: TRadioDefinition;
      (* WHAT THE CONTROLS HELD WHEN THE RADIO WAS LOADED, and its transport
        (a tab, which the signature does not read). Comparing against these
        answers "did anything change" with no dirty flag to keep in step with
        the control count. Not a clone compared through SaveTo: an untouched
        new radio has no type, does not validate, and read as changed. *)
      FCleanSignature: AnsiString;
      FCleanTransport: TRadioTransport;
      (* Set when the close question's Save stored the edits, so the close
        reports them accepted. *)
      FAcceptedOnClose: boolean;
      FOnDone: TRadioEditDone;
      FOnTypeChanged: TNotifyEvent;
      FOnDescribeAddress: TDescribeRadioAddress;
      FSearchNo: integer;      // the Discover under way, 0 for none
      FSearchWanted: boolean;  // False once another radio or type was opened
      // Advanced is a tab but NOT a transport, so the transport is REMEMBERED
      // rather than read from whichever tab happens to be showing.  Without
      // this, looking at Advanced would silently change the radio's connection.
      FTransport: TRadioTransport;
      // False until the form is fully constructed.  Streaming makes the first
      // TTabSheet active, which fires OnChange while the form is still being
      // read -- so the handler runs before the constructor has decided anything.
      // Guarding each field individually would mean remembering to add a test
      // every time a control joins the form; one flag cannot be forgotten.
      FBuilt: boolean;

      // A SETTER because setting FTransport has an OBLIGATION: every control on
      // the form is enabled, greyed or prompted according to the transport, and
      // UpdateEnabledState is what applies that.  All four write sites honour it
      // today -- by CONVENTION, which is exactly how TPrefsForm's dirty flag was
      // held until a thirteenth site was added and silently broke it
      // (2026-08-08).  The obligation belongs on the write, not on the writer.
      //
      // It deliberately does NOT move tbcTransport: the tab is the VIEW, this is
      // the MODEL, and HandleTransportChange already syncs model from view -- a
      // setter that pushed back to the tab would close that loop on itself.
      procedure SetTransport(const aValue: TRadioTransport);
      property Transport: TRadioTransport read FTransport write SetTransport;

      procedure PopulateTypeCombo;
      procedure PopulatePortCombos;
      procedure SetSerialFrame(const aFormat: string);
      function SerialFrame: string;
      procedure LoadFromRadio;
      function SaveTo(const aTarget: TRadioDefinition; out aError: string): boolean;
      (* The close question's Save: AcceptEdits, remembered for HandleClose. *)
      function SaveForClose: boolean;
      procedure UpdateEnabledState;
      (* EVERY FIELD'S TOOLTIP, from the help catalogue in the UI language,
        through the one rule Preferences uses (ApplyCommandHelpHint). The
        poll rate keeps its real command, FREQUENCY POLL RATE; the other
        fields are not config commands, so each has a stable help name
        beginning "RADIO EDITOR " (help key TC_HELP_RADIO_EDITOR_...).
        Lint-ControlHints holds this form at no unhinted control. *)
      procedure ApplyFieldHelp;
      procedure ForgetFound;
      procedure AddFound(const aAddress, aText: string);
      procedure ShowFound(const aFound: TStrings; const aError: string);
      (* EVERY CAPTION COLUMN AS WIDE AS ITS TEXT, in the UI language -- see the
        routine. Once, from the constructor, after the captions are final. *)
      procedure FitLayout;
      (* The "Drive through HamLib" box's tooltip, written as the LCL is
        about to show it (TControl.OnShowHint, public, not published for a
        TCheckBox -- so assigned in the constructor, not in the .lfm). It is
        the moment the operator asks about HamLib, which is what makes
        loading the library for its version acceptable here and not when the
        editor opens. *)
      procedure HandleUseHamLibShowHint(Sender: TObject; HintInfo: PHintInfo);
      (* The common start of both ways of showing the editor. *)
      procedure LoadRadio(const aRadio: TRadioDefinition;
                          const aOnDone: TRadioEditDone);
   public
      constructor Create(AOwner: TComponent); override;
      destructor Destroy; override;
      procedure AfterConstruction; override;
      procedure EditRadio(const aRadio: TRadioDefinition; const aOnDone: TRadioEditDone);
      (* THE EDITOR AS PART OF ANOTHER WINDOW.  Loads aRadio and moves the
        editing panel into aHost, centred; this form itself is never shown and
        its Save and Cancel buttons are not used.  The host takes the result
        with AcceptEdits when its own Next is pressed.  The panel goes back to
        nothing on its own: it is this form's component and dies with it. *)
      (* The form's values into the radio it edits; False and the reason when
        one of them cannot be stored. *)
      function SaveToRadio(out aError: string): boolean;
      procedure EditRadioIn(const aRadio: TRadioDefinition;
                            const aHost: TWinControl);
      (* VALIDATE AND WRITE the controls into the radio given to
        EditRadio / EditRadioIn -- exactly what Save and close does, minus
        closing.  False (after telling the operator why) when it was refused. *)
      function AcceptEdits: boolean;
      (* True when the controls hold something other than what was loaded --
        what Escape, Cancel and the X ask about (MayCloseWithChanges). *)
      function IsModified: boolean;
      (* A Discover starts: the number of the search this editor now waits for. *)
      function BeginSearch: integer;
      (* The registry id of the radio type chosen in the combo, '' when none
        is chosen yet -- what a host asks to decide what else to offer. *)
      function SelectedRegistryId: string;
      (* Raised after the radio type changes, once the form has adjusted
        itself to it.  A host that offers choices depending on the radio
        (the wizard's CW by CAT) listens here instead of polling the combo. *)
      property OnTypeChanged: TNotifyEvent read FOnTypeChanged write FOnTypeChanged;
      (* What the host knows about an address Discover found, or ''. Unassigned
        in the setup wizard, where no radio is saved yet. *)
      property OnDescribeAddress: TDescribeRadioAddress
         read FOnDescribeAddress write FOnDescribeAddress;
   end;

(* THE "DRIVE THROUGH HAMLIB" TOOLTIP for a HamLib version string, '' meaning
  the library cannot be loaded. Pure, so a test can read it without HamLib.
  TCaption, the type of a control's Hint: resourcestrings are 8-bit,
  so the text is built 8-bit and reaches the control with no conversion. *)
function UseHamLibHintText(const aVersion: string): TCaption;

(* What a search found, for the editor that waits for that search. Nothing
  happens when that editor is gone. Main thread only. *)
procedure DeliverSearchResult(aSearchNo: integer; const aFound: TStrings;
                              const aError: string);

implementation

{$R *.lfm}

uses
   (* LCLType, not Windows (2026-09-08): only TYPES and constants were
     wanted here, and LCLType declares them -- on Windows AS the Windows
     declarations, so no signature moves. *)
   LCLType,
   Generics.Collections,
   Generics.Defaults,
   Dialogs,
   uLCLFormHelpers,
   uPortAddress,        // DeviceNameFromStoredPort -- both port spellings
   uLCLTranslate,
   uRadioConfigApply,
   uRadioRegistry,
   uRadioConnectionCheck,  // RadioConnectionProblemMessage -- issue 437
   ComPortEnumerator,
   VC,
   MainUnit,
   uAppPaths,              // HelpDir -- where the help catalogues are
   uEmbeddedTranslations,  // ActiveUILanguage -- which help catalogue to load
   uCommandHelp,           // TCommandHelp -- every field's tooltip
   uSettingsBinding,       // ApplyCommandHelpHint -- the one tooltip rule
   uSettingsCaptions,      // RS_OPERATING_CTRLJ_FREQUENCYPOLLRATE -- its label
   uAppStrings,            // SRadioEditBadPollRate, SRadioEditUseHamLibHint
   utils_text,             // ValChecked
   uHamLibDirect,          // HamLibVersionText -- the tooltip's version
   uPasswordReveal   (* AttachPasswordReveal *);

function UseHamLibHintText(const aVersion: string): TCaption;
begin
   if Trim(aVersion) = '' then
      begin
      Result := Format(SRadioEditUseHamLibHint, [SRadioEditHamLibNotAvailable]);
      end
   else
      begin
      Result := Format(SRadioEditUseHamLibHint, [Trim(aVersion)]);
      end;
end;

{ ---------------------------------------------------------------------------
  TDiscoverThread -- network radio discovery, off the UI thread.

  Was an anonymous thread with an anonymous TThread.Queue callback nested inside
  it.  FPC has neither, so both became real types: the worker below, and
  TDiscoverDone, which carries the result back to the main thread.

  The division of labour is the point and is unchanged: NOTHING here touches a
  control.  Discovery happens on the worker; every control assignment happens in
  TDiscoverDone.Apply, which only ever runs on the main thread.

  NEITHER HOLDS THE EDITOR. The setup wizard can free it while a search runs, so
  a search carries only its NUMBER, and the main thread looks for the editor
  that is waiting for that number. A freed one is not among the program's forms.
--------------------------------------------------------------------------- }

const
   LINK_OF_TRANSPORT: array[TRadioTransport] of TRadioLink = (rlSerial, rlNetwork);

type
   // Hands the finished list back to the form on the MAIN thread.
   TDiscoverDone = class
   private
      FFound: TStringList;
      FError: string;   // why the search could not be run, or ''
      FSearchNo: integer;
   public
      constructor Create(aSearchNo: integer; aFound: TStringList; const aError: string);
      destructor Destroy; override;
      procedure Apply;
   end;

   TDiscoverThread = class(TThread)
   private
      FRadioId: string;
      FSearchNo: integer;
   protected
      procedure Execute; override;
   public
      constructor Create(aSearchNo: integer; const aRadioId: string);
   end;

var
   (* The last search number given out, by any editor. Main thread only. *)
   LastSearchNo: integer = 0;

function EditorWaitingFor(aSearchNo: integer): TRadioEditForm;
var
   i: integer;
begin
   Result := nil;
   for i := 0 to Screen.CustomFormCount - 1 do
      begin
      if (Screen.CustomForms[i] is TRadioEditForm) and
         (TRadioEditForm(Screen.CustomForms[i]).FSearchNo = aSearchNo) then
         begin
         Result := TRadioEditForm(Screen.CustomForms[i]);
         Exit;
         end;
      end;
end;

constructor TDiscoverDone.Create(aSearchNo: integer; aFound: TStringList;
                                 const aError: string);
begin
   inherited Create;
   FSearchNo := aSearchNo;
   FFound := aFound;
   FError := aError;
end;

destructor TDiscoverDone.Destroy;
begin
   FreeAndNil(FFound);
   inherited Destroy;
end;

procedure DeliverSearchResult(aSearchNo: integer; const aFound: TStrings;
                              const aError: string);
var
   editor: TRadioEditForm;
begin
   editor := EditorWaitingFor(aSearchNo);
   if editor <> nil then
      begin
      editor.ShowFound(aFound, aError);
      end
   else
      begin
      Screen.Cursor := crDefault;
      logger.Debug('[RadioEdit] Discovery result dropped: its editor is gone');
      end;
end;

procedure TDiscoverDone.Apply;
begin
   DeliverSearchResult(FSearchNo, FFound, FError);

   // Frees the list too, and runs whether or not the UI work raised --
   // ShowFound swallows anything from the form update, so control always
   // reaches here. The anonymous version freed the list inside the queued block
   // and again in an except handler; one owner with one destructor is easier to
   // be sure of.
   Free;
end;

constructor TDiscoverThread.Create(aSearchNo: integer; const aRadioId: string);
begin
   inherited Create(True);
   FreeOnTerminate := True;
   FRadioId := aRadioId;
   FSearchNo := aSearchNo;
   Start;
end;

procedure TDiscoverThread.Execute;
var
   found: TStringList;
   done:  TDiscoverDone;
   error: string;
begin
   error := '';
   found := TStringList.Create;
   try
      try
         logger.Debug('[RadioEdit] Discovery worker running');
         DiscoverRadios(FRadioId, found);
         logger.Debug('[RadioEdit] Discovery worker finished -- %d address(es)',
                      [found.Count]);
      except
         // Not worth taking the program down for, and not "nothing answered"
         // either: the operator is told that the search was not run.
         on E: Exception do
            begin
            error := E.Message;
            logger.Warn('[RadioEdit] Discovery failed: %s', [E.Message]);
            end;
      end;
   except
      FreeAndNil(found);
      raise;
   end;

   // Ownership of `found` passes to TDiscoverDone, which frees it after the UI
   // has read it -- on the main thread.
   done := TDiscoverDone.Create(FSearchNo, found, error);

   { SYNCHRONIZE, NOT QUEUE -- and this is a fix, not a preference.
     Diagnosed 2026-08-14 from a discovery that found two radios and then never
     updated the form: the log showed "worker finished -- 2 address(es)" and no
     "DONE ... back on the main thread" at all.

     TThread.Queue stamps every entry with the CALLING thread's id --
     `queueentry^.ThreadID := GetCurrentThreadID` in InternalQueue -- even when
     the thread argument is nil, as it is here. TThread.Destroy then calls
     RemoveQueuedEvents(Self), and that matches on
     `entry^.ThreadID = aThread.ThreadID` (FPC 3.2.2 classes.inc:603).

     So: Queue is the last statement in Execute, the thread terminates
     immediately after, FreeOnTerminate frees it, and IT DELETES ITS OWN QUEUED
     CALLBACK. Whether the callback survives is a race against the main thread
     draining the queue in the intervening microseconds -- which is exactly the
     "worked once, then stopped working" shape that was reported.

     Synchronize is immune by construction: those entries carry a SyncEvent, and
     the same RemoveQueuedEvents skips anything with one (classes.inc:601). It
     also blocks this worker until the main thread has run Apply, so the thread
     cannot reach Destroy before delivery. The worker is about to exit anyway, so
     the block costs nothing.

     NOT solved by clearing FreeOnTerminate: that only moves the destruction, and
     something still has to free the thread eventually. The lifetime coupling is
     the bug; Synchronize removes it. }
   TThread.Synchronize(nil, done.Apply);
end;



constructor TRadioEditForm.Create(AOwner: TComponent);
begin
   // Create, NOT CreateNew.  The inherited constructor finds the resource named
   // for this class and streams uRadioEditForm.fmx into it -- every control,
   // its position and size, and the event bindings.  A missing or misnamed
   // resource raises here, which is a loud answer rather than a subtle one.
   //
   // SIZE AND BORDER ARE NOW PROPERTIES IN THE DESIGNER, and the reasoning that
   // put them where they are does not survive in the .fmx, so it is recorded
   // here.  The form is a FIXED SIZE (BorderStyle Single, no maximize): every
   // control sits at a fixed position and width, so a resize only adds
   // whitespace, and offering a maximize button on a form that cannot use the
   // space is a promise the dialog does not keep.  The footer buttons are
   // anchored [akRight, akBottom] anyway -- they were once placed from
   // ClientWidth/ClientHeight without anchors and stranded in mid-air on
   // resize (NY4I, 2026-08-05) -- so this can be flipped to Sizeable if the
   // content ever earns it.  Size was set through ClientWidth/ClientHeight, not
   // Width/Height: in FMX, Height includes the caption bar and borders, which
   // is how the OK and Cancel buttons went missing on NY4I's first look.
   inherited Create(AOwner);

   (* THE EYE BESIDE THE NETWORK PASSWORD. After the .lfm has streamed,
     because the toggle takes its size and position from the field it
     attaches to -- see uPasswordReveal. *)
   AttachPasswordReveal(edtPassword);

   // English lives in the .fmx; TranslateForm overrides only what a language
   // table supplies and leaves the designed text alone otherwise.  Today no
   // lookup is assigned, so this is a no-op and the designer is the UI.
   TranslateForm(Self);

   (* THE POLL RATE'S WORDS COME FROM THE CATALOGUES THAT ALREADY HAVE THEM.
     The caption is the resourcestring the Preferences row used, so its
     translations still reach the screen; the tooltip is the command's own
     help, the same text Preferences showed. Every other field's tooltip is
     set in the same pass -- see ApplyFieldHelp. *)
   lblPollRate.Caption := RS_OPERATING_CTRLJ_FREQUENCYPOLLRATE;
   ApplyFieldHelp;

   (* THE HAMLIB BOX'S TOOLTIP CARRIES THE LIBRARY'S VERSION, read when the
     tooltip is about to show (HandleUseHamLibShowHint) -- never here, because
     the version can only be had by loading the library, and opening the
     editor must not load HamLib on a station that never uses it. The Hint
     set now is what makes the LCL decide there IS a tooltip; its version
     part is rewritten before anyone sees it. *)
   chkUseHamLib.ShowHint   := True;
   chkUseHamLib.Hint       := UseHamLibHintText('');
   chkUseHamLib.OnShowHint := HandleUseHamLibShowHint;

   // ASSIGNED HERE AS WELL AS IN THE RESOURCE, deliberately.  Both are bound by
   // name in the .fmx, but losing them is not a visible fault: the form would
   // still open and still look right, having silently stopped registering its
   // window handle with the coexistence layer -- and keyboard handling is what
   // that registration exists for.  Re-assigning the same handlers costs
   // nothing and makes a designer accident survivable.
   OnShow       := HandleShow;
   OnClose      := HandleClose;
   OnCloseQuery := HandleCloseQuery;

   // Every control exists the moment streaming finishes, so the guard that
   // BuildControls needed is satisfied earlier now -- but it is still needed.
   // Streaming activates the first tab, which fires HandleTransportChange while
   // the form is only part-way through being read.
   FBuilt := True;

   PopulateTypeCombo;
   PopulatePortCombos;
end;

(* Every caption is final by here (TranslateForm, the poll rate), and the
  inherited call has scaled the form: the fitting measures text at the screen's
  size, so the controls must be at that size too. *)
procedure TRadioEditForm.AfterConstruction;
begin
   inherited AfterConstruction;
   FitLayout;
end;

(* THE LABEL COLUMNS WERE TYPED FOR ENGLISH (120-130 px) and a translation
  was cut off -- German on gtk2 showed "Kever Output Por" and "CI-V-Adresse
  (hex". Each column is now as wide as its widest caption
  (uLCLFormHelpers.FitCaptionColumn) and everything to its right moves with
  it; a second column (CAT RTS/DTR, the Icom data mode, keyer stop bits) is
  fitted after the first, so it moves twice when both grow. The check boxes on
  Advanced are fitted to their captions too, each pushing what sits to its
  right on the same row.

  Then the CONTAINERS: the transport tabs grow to their widest page, the
  content panel to its widest child, and the window to the panel, never past
  the screen's work area (GrowWithinRoom). The wizard hosts pnlContent and
  sizes itself from pnlContent.Width, so both hosts see the same answer.

  English fits every designed width, so nothing moves in English. Measured,
  not laid out: the form has no window yet, so no label can report its size.
  Once, from the constructor -- the captions do not change while it lives. *)
procedure TRadioEditForm.FitLayout;
const
   TAB_MARGIN   = 10;   (* designed: Advanced's widest row ends 10 px inside the tabs *)
   PANEL_MARGIN = 12;   (* designed: keyer stop bits end 15 px inside the panel *)
var
   need: integer;
   grow: integer;
begin
   (* Name and type. *)
   FitCaptionColumn([lblName, lblType], [edtName, cbxType]);

   (* Serial: the left column, then CAT RTS/DTR. *)
   FitCaptionColumn([lblPort, lblBaud, lblDataBits, lblParity, lblStopBits],
                    [cbxPort, edtBaud, pnlDataBits, pnlParity, pnlStopBits,
                     lblCatRTS, cbxCatRTS, lblCatDTR, cbxCatDTR]);
   FitCaptionColumn([lblCatRTS, lblCatDTR], [cbxCatRTS, cbxCatDTR]);

   (* Network. The password's eye is anchored to its edit and follows it. *)
   FitCaptionColumn([lblIP, lblTCPPort, lblUser, lblPassword, lblFound],
                    [edtIP, btnDiscover, edtTCPPort, edtUser, edtPassword, cbxFound]);

   (* Advanced: the left column, then each row's right-hand part. *)
   FitCaptionColumn([lblStartup, lblFilterByte, lblHamLibID],
                    [edtStartup, edtFilterByte, lblDataMode, edtDataMode,
                     edtHamLibID, chkUseHamLib]);
   FitCaptionColumn([lblDataMode], [edtDataMode]);
   FitCaptionColumn([chkUseHamLib], [], CHECKBOX_CHROME_96);
   FitCaptionColumn([chkWideCW], [chkFT1000MPReverse], CHECKBOX_CHROME_96);
   FitCaptionColumn([chkFT1000MPReverse], [], CHECKBOX_CHROME_96);
   FitCaptionColumn([chkPolling], [lblAutoInfo, edtAutoInfo], CHECKBOX_CHROME_96);
   FitCaptionColumn([lblAutoInfo], [edtAutoInfo]);
   FitCaptionColumn([lblFreqOffset, lblPollRate], [edtFreqOffset, edtPollRate]);

   (* The keyer block under the tabs. *)
   FitCaptionColumn([lblKeyerPort, lblCIV, lblKeyerRTS, lblKeyerDTR],
                    [cbxKeyerPort, edtCIV, cbxKeyerRTS, lblKeyerStopBits,
                     cbxKeyerStopBits, cbxKeyerDTR]);
   FitCaptionColumn([lblKeyerStopBits], [cbxKeyerStopBits]);

   (* The tabs, as wide as their widest page. *)
   need := ChildrenRightEdge(tabSerial);
   if ChildrenRightEdge(tabNetwork) > need then
      begin
      need := ChildrenRightEdge(tabNetwork);
      end;
   if ChildrenRightEdge(tabAdvanced) > need then
      begin
      need := ChildrenRightEdge(tabAdvanced);
      end;
   grow := need + Scale96ToForm(TAB_MARGIN) - tbcTransport.Width;
   if grow > 0 then
      begin
      tbcTransport.Width := tbcTransport.Width + grow;
      end;

   (* The panel, as wide as its widest child; the window, as wide as the
     panel while it is still this form's (the wizard takes it later). *)
   grow := ChildrenRightEdge(pnlContent) + Scale96ToForm(PANEL_MARGIN) - pnlContent.Width;
   if grow > 0 then
      begin
      pnlContent.Width := pnlContent.Width + grow;
      end;
   grow := GrowWithinRoom(pnlContent.Width - ClientWidth, Screen.WorkAreaWidth - Width);
   if grow > 0 then
      begin
      ClientWidth := ClientWidth + grow;
      end;
end;

procedure TRadioEditForm.PopulateTypeCombo;
var
   ids: TArray<string>;
   // A TStringList rather than TList<string>, and NOT for tidiness: the sort
   // below used TComparer<string>.Construct with an ANONYMOUS METHOD, and FPC
   // 3.2.2 has no anonymous methods at all.  TStringList with CaseSensitive
   // False sorts by AnsiCompareText, which is exactly what that comparator did,
   // so the ordering is unchanged and the closure simply disappears.
   labels: TStringList;
   i: integer;
begin
   // Built from the REGISTRY, not from a hand-kept list: adding a radio unit
   // must make it selectable here with no change to this file.  RegisteredIds
   // covers enum-backed and string-id radios alike, which is what makes TCI
   // appear without a special case.
   cbxType.ClearItems;
   ids := RegisteredIds;

   labels := TStringList.Create;
   try
      for i := 0 to High(ids) do
         begin
         labels.Add(DisplayNameId(ids[i]) + #9 + ids[i]);
         end;
      labels.CaseSensitive := False;
      labels.Sort;

      for i := 0 to labels.Count - 1 do
         begin
         cbxType.AddItem(Copy(labels[i], 1, Pos(#9, labels[i]) - 1),
                         Copy(labels[i], Pos(#9, labels[i]) + 1, MaxInt));
         end;
   finally
      labels.Free;
   end;
end;

procedure TRadioEditForm.PopulatePortCombos;
var
   enumerator: TComPortEnumerator;
begin
   // One enumerator for both combos -- on Windows a Refresh is three SetupAPI
   // passes, and the two lists are the same list.
   enumerator := TComPortEnumerator.Create;
   try
      enumerator.Refresh;
      FillSerialPortCombo(cbxPort,      enumerator);
      FillSerialPortCombo(cbxKeyerPort, enumerator);
   finally
      enumerator.Free;
   end;
end;

(* SelectStoredPort lives in uLCLFormHelpers now: the keyer editor and the
  rotator page need exactly the same rule, and a second copy is how they
  drift. *)

// Drives the three pickers from an '8N1'-style string.  An unparseable or
// empty value falls back to 8N1 -- the near-universal default -- rather than
// leaving nothing selected, because "no data bits chosen" is not a state the
// radio can be in.
procedure TRadioEditForm.SetSerialFrame(const aFormat: string);
var
   dataBits, parity, stopBits: Byte;
begin
   if not TryParseSerialFormat(Trim(aFormat), dataBits, parity, stopBits) then
      begin
      dataBits := 8;
      parity   := PARITY_NONE;
      stopBits := 1;
      end;

   optData7.Checked := (dataBits = 7);
   optData8.Checked := (dataBits = 8);

   optParityNone.Checked := (parity = PARITY_NONE);
   optParityOdd.Checked := (parity = PARITY_ODD);
   optParityEven.Checked := (parity = PARITY_EVEN);

   optStop1.Checked := (stopBits = 1);
   optStop2.Checked := (stopBits = 2);
end;

// The three pickers back into the '8N1' the config command expects.  Composed
// through SerialFormatToString rather than by string concatenation here, so the
// spelling can only ever be the one the parser accepts.
function TRadioEditForm.SerialFrame: string;
var
   dataBits, parity, stopBits: Byte;
begin
   if optData7.Checked then
      begin
      dataBits := 7;
      end
   else
      begin
      dataBits := 8;
      end;

   if optParityOdd.Checked then
      begin
      parity := PARITY_ODD;
      end
   else if optParityEven.Checked then
      begin
      parity := PARITY_EVEN;
      end
   else
      begin
      parity := PARITY_NONE;
      end;

   if optStop2.Checked then
      begin
      stopBits := 2;
      end
   else
      begin
      stopBits := 1;
      end;

   Result := SerialFormatToString(dataBits, parity, stopBits);
end;

procedure TRadioEditForm.EditRadio(const aRadio: TRadioDefinition;
                                   const aOnDone: TRadioEditDone);
begin
   LoadRadio(aRadio, aOnDone);
   Show;
   BringToFront;
end;

procedure TRadioEditForm.EditRadioIn(const aRadio: TRadioDefinition;
                                     const aHost: TWinControl);
begin
   LoadRadio(aRadio, nil);
   HostPanelIn(pnlContent, aHost);
end;

procedure TRadioEditForm.LoadRadio(const aRadio: TRadioDefinition;
                                   const aOnDone: TRadioEditDone);
begin
   FRadio  := aRadio;
   FOnDone := aOnDone;
   ForgetFound;

   PopulatePortCombos;   // ports may have changed since the form was built
   LoadFromRadio;
   FCleanSignature := ControlValuesSignature(Self);
   FCleanTransport := FTransport;
end;

(* One radio in the drop-down: the text the search gave, then what the operator
  has saved for that address. The tag is always the bare address. *)
procedure TRadioEditForm.AddFound(const aAddress, aText: string);
var
   known: string;
begin
   known := '';
   if Assigned(FOnDescribeAddress) then
      begin
      known := FOnDescribeAddress(aAddress);
      end;

   if known <> '' then
      begin
      AddComboItem(cbxFound, aText + ' (' + known + ')', aAddress);
      end
   else
      begin
      AddComboItem(cbxFound, aText, aAddress);
      end;
end;

procedure TRadioEditForm.ShowFound(const aFound: TStrings; const aError: string);
var
   i: integer;
   typed: string;
begin
   try
      // THE ARRIVAL IS LOGGED, not just the departure. Without this there is no
      // way to distinguish "the worker never came back" from "it came back and
      // the controls did not update" -- which is precisely the ambiguity the
      // second-discovery report left open.
      logger.Debug('[RadioEdit] Discovery DONE -- %d address(es) back on the main thread',
                   [aFound.Count]);

      // Restore the cursor FIRST. Everything below can raise or block on a modal
      // ShowMessage, and an hourglass left spinning over a dialog that is waiting
      // for the operator is worse than no hourglass at all.
      Screen.Cursor := crDefault;

      FSearchNo := 0;
      btnDiscover.Caption := TC_RADIOEDIT_DISCOVER;
      UpdateEnabledState;

      (* THE EDITOR WENT ON TO ANOTHER RADIO, or to another type, while this
        search ran: its answer must not reach that radio's address box. *)
      if not FSearchWanted then
         begin
         logger.Debug('[RadioEdit] Discovery result dropped: the radio or its type changed');
         Exit;
         end;

      (* AN ENTRY IS EITHER A BARE ADDRESS, or '<address>=<text shown>' (a K4
        carries its hostname: '192.168.73.159=192.168.73.159 (K4Z-SN00199.local)').
        What the operator sees is the text; what the IP field receives is
        always the address. *)
      for i := 0 to aFound.Count - 1 do
         begin
         if Pos('=', aFound[i]) > 0 then
            begin
            AddFound(aFound.Names[i], aFound.ValueFromIndex[i]);
            end
         else
            begin
            AddFound(aFound[i], aFound[i]);
            end;
         end;

      logger.Debug('[RadioEdit] Discovery populated cbxFound: %d item(s)',
                   [cbxFound.Items.Count]);

      if aError <> '' then
         begin
         ShowMessage(Format(TC_RADIOEDIT_SEARCHFAILED, [aError]));
         end
      else if aFound.Count = 0 then
         begin
         ShowMessage(TC_RADIOEDIT_NONEFOUND);
         end
      else
         begin
         { ALWAYS SELECT SOMETHING, and that is the fix for a real complaint:
           "the drop-down of discovered radios does not populate -- if I click
           the arrow the IPs appear, but only if I click."

           They were always there. A drop-down with ItemIndex = -1 shows
           no address no matter how many items it holds, so a
           successful two-radio discovery was indistinguishable from a failed
           one until the operator opened the list on spec.

           The old code only selected when EXACTLY ONE radio answered -- the
           reasoning being that two is a choice the operator should make. That
           reasoning is sound and the presentation was wrong: showing the first
           result does not prevent choosing the second, it just stops the window
           claiming nothing was found. What is displayed and what edtIP holds
           now always agree, which is the property that matters when the next
           thing the operator does is press Save. }
         (* THE RADIO ALREADY IN THE ADDRESS BOX STAYS CHOSEN when it answered.
           Taking the first one put an IC-9700's address into the IC-7110's
           definition (NY4I, 2026-12-28). *)
         typed := Trim(edtIP.Text);
         SelectByTag(cbxFound, typed);   // the first row when it is not listed
         edtIP.Text := SelectedTag(cbxFound);

         logger.Debug('[RadioEdit] %d radio(s) answered; the address was "%s" and is now "%s"',
                      [aFound.Count, typed, edtIP.Text]);
         end;
   except
      // A FAILURE HERE USED TO BE INVISIBLE. This runs from TThread.Queue, so an
      // exception unwinds into the message loop with nothing to attribute it to,
      // and the symptom is exactly what was reported: the button never comes
      // back and the drop-down stays empty. Now it says which stage failed, and
      // the cursor and the button are restored rather than left mid-flight.
      on E: Exception do
         begin
         Screen.Cursor := crDefault;
         FSearchNo := 0;
         btnDiscover.Caption := TC_RADIOEDIT_DISCOVER;
         btnDiscover.Enabled := True;
         logger.Error('[RadioEdit] Discovery FAILED while updating the form: %s: %s',
                      [E.ClassName, E.Message]);
         end;
   end;

end;

(* What Discover found belongs to the radio and the type it was pressed for. The
  editor is one window used for every radio, so an Icom's list was still there
  when a K4 was opened (NY4I, 2026-12-28). *)
procedure TRadioEditForm.ForgetFound;
begin
   FSearchWanted := False;
   ClearComboItems(cbxFound);
end;

(* This editor now waits for the search with the number returned. *)
function TRadioEditForm.BeginSearch: integer;
begin
   ForgetFound;
   Inc(LastSearchNo);
   FSearchNo := LastSearchNo;
   FSearchWanted := True;
   Result := FSearchNo;
end;

procedure TRadioEditForm.LoadFromRadio;
begin
   if FRadio = nil then
      begin
      Exit;
      end;

   edtName.Text := FRadio.Name;

   // A NEW radio starts with NOTHING selected, rather than falling back to the
   // first row of an alphabetical list.  A defaulted type is a silent wrong
   // answer: the operator fills in the port, saves, and has an Elecraft K2 they
   // never chose.  It also means the "Choose a radio type" check below can
   // actually fire -- with a fallback selection it never could.
   //
   // There is deliberately no '(none)' row in this list.  In TR4W's vocabulary
   // NONE means "no radio in this slot", which is a different idea and already
   // offered at profile level; a radio DEFINITION with no type is not something
   // worth being able to save, so it is un-selectable rather than
   // selectable-and-invalid.
   if Trim(FRadio.RegistryId) = '' then
      begin
      cbxType.ItemIndex := -1;
      end
   else
      begin
      cbxType.SelectValue(FRadio.RegistryId);
      end;
   Transport := FRadio.Transport;
   if FTransport = rtNetwork then
      begin
      tbcTransport.ActivePage := tabNetwork;
      end
   else
      begin
      tbcTransport.ActivePage := tabSerial;
      end;

   SelectStoredPort(cbxPort, FRadio.ControlPort);
   if FRadio.BaudRate > 0 then
      begin
      edtBaud.Text := IntToStr(FRadio.BaudRate);
      end
   else
      begin
      edtBaud.Text := '';
      end;
   (* A BLANK FRAME IS THE MODEL'S OWN, NOT 8N1 (issue 440). A definition
     from the wizard or a legacy import holds '' ("the registry default", and
     that is what start-up applies), but its type is selected above without
     OnChange, so HandleTypeChange never ran and SetSerialFrame fell back to
     8N1 -- which the next Save wrote out. An FT-857 (registered 8N2) was
     saved that way and would not talk. *)
   if (Trim(FRadio.SerialFormat) = '') and (Trim(FRadio.RegistryId) <> '') then
      begin
      SetSerialFrame(RegisteredSerialFrame(FRadio.RegistryId));
      end
   else
      begin
      SetSerialFrame(FRadio.SerialFormat);
      end;

   edtIP.Text       := FRadio.IPAddress;
   if FRadio.TCPPort > 0 then
      begin
      edtTCPPort.Text := IntToStr(FRadio.TCPPort);
      end
   else
      begin
      edtTCPPort.Text := '';
      end;
   edtUser.Text     := FRadio.NetworkUsername;
   edtPassword.Text := FRadio.NetworkPassword;

   SelectStoredPort(cbxKeyerPort, FRadio.KeyerOutputPort);
   FillRTSDTRCombo(cbxKeyerRTS, FRadio.KeyerRTS);
   FillRTSDTRCombo(cbxKeyerDTR, FRadio.KeyerDTR);
   FillRTSDTRCombo(cbxCatRTS,   FRadio.CatRTS);
   FillRTSDTRCombo(cbxCatDTR,   FRadio.CatDTR);
   FillStopBitsCombo(cbxKeyerStopBits, FRadio.KeyerStopBits);
   // HEX, because that is what the radio's own menu and every Icom manual show
   // (NY4I).  The value is STORED as the decimal the config command expects --
   // only the presentation changes, so nothing downstream has to know.
   if FRadio.ReceiverAddress > 0 then
      begin
      edtCIV.Text := IntToHex(FRadio.ReceiverAddress, 2);
      end
   else
      begin
      edtCIV.Text := '';
      end;
   if FRadio.HamLibID > 0 then
      begin
      edtHamLibID.Text := IntToStr(FRadio.HamLibID);
      end
   else
      begin
      edtHamLibID.Text := '';
      end;
   edtStartup.Text        := FRadio.StartupCommand;
   if FRadio.IcomFilterByte > 0 then
      begin
      edtFilterByte.Text := IntToStr(FRadio.IcomFilterByte);
      end
   else
      begin
      edtFilterByte.Text := '';
      end;
   // Blank means "let the radio decide".  Showing -1 would be showing the
   // operator an implementation detail and inviting them to type one.
   if FRadio.AutoInfoLevel < 0 then
      begin
      edtAutoInfo.Text := '';
      end
   else
      begin
      edtAutoInfo.Text := IntToStr(FRadio.AutoInfoLevel);
      end;

   // BLANK FOR NONE, not '0'. Almost every radio has no transverter, and a box
   // showing 0 reads as a value someone chose; blank plus the hint reads as
   // "nothing here", which is what it is.
   if FRadio.FrequencyAdder <> 0 then
      begin
      edtFreqOffset.Text := IntToStr(FRadio.FrequencyAdder);
      end
   else
      begin
      edtFreqOffset.Text := '';
      end;

   (* Always a number: unlike the offset, every radio HAS a poll rate, and
     the default is a real value the operator may want to see. *)
   edtPollRate.Text := IntToStr(ClampFrequencyPollRate(FRadio.FrequencyPollRate));

   if FRadio.IcomDataModeID > 0 then
      begin
      edtDataMode.Text := IntToStr(FRadio.IcomDataModeID);
      end
   else
      begin
      edtDataMode.Text := '';
      end;
   chkWideCW.Checked      := FRadio.WideCWFilter;
   chkFT1000MPReverse.Checked := FRadio.FT1000MPCWReverse;
   chkUseHamLib.Checked := FRadio.UseHamLib;
   chkPolling.Checked   := FRadio.PollingEnable;

   UpdateEnabledState;
end;

function TRadioEditForm.SelectedRegistryId: string;
begin
   Result := cbxType.Value;
end;

destructor TRadioEditForm.Destroy;
begin
   inherited Destroy;
end;

(* True when the controls hold something different from what was loaded. *)
function TRadioEditForm.IsModified: boolean;
begin
   Result := (FRadio <> nil) and
             ((ControlValuesSignature(Self) <> FCleanSignature) or
              (FTransport <> FCleanTransport));
end;

function TRadioEditForm.SaveToRadio(out aError: string): boolean;
begin
   Result := SaveTo(FRadio, aError);
end;

function TRadioEditForm.SaveTo(const aTarget: TRadioDefinition; out aError: string): boolean;
var
   civ: integer;
   pollRate: integer;
   offset, code: integer;
begin
   aError := '';
   Result := False;

   if Trim(edtName.Text) = '' then
      begin
      aError := TC_RADIOEDIT_NAMEREQUIRED;
      Exit;
      end;
   if SelectedRegistryId = '' then
      begin
      aError := TC_RADIOEDIT_TYPEREQUIRED;
      Exit;
      end;

   (* A CONNECTION THAT CANNOT WORK IS REFUSED HERE, before anything is
     written to the radio (issue 437): a serial-only FT-857 saved as network
     with no address started every session blaming the radio. The rule and
     its sentence are uRadioConnectionCheck's, the same ones the library's
     Validate and the start-up log use. *)
   aError := RadioConnectionProblemMessage(Trim(edtName.Text),
                                           SelectedRegistryId,
                                           chkUseHamLib.Checked,
                                           FTransport,
                                           Trim(edtIP.Text),
                                           StrToIntDef(Trim(edtTCPPort.Text), 0));
   if aError <> '' then
      begin
      Exit;
      end;

   FRadio.Name       := Trim(edtName.Text);
   FRadio.RegistryId := SelectedRegistryId;
   FRadio.Transport  := FTransport;

   FRadio.ControlPort  := SelectedTag(cbxPort);
   FRadio.BaudRate     := StrToIntDef(Trim(edtBaud.Text), 0);
   FRadio.SerialFormat := SerialFrame;

   FRadio.IPAddress       := Trim(edtIP.Text);
   FRadio.TCPPort         := StrToIntDef(Trim(edtTCPPort.Text), 0);
   FRadio.NetworkUsername := Trim(edtUser.Text);
   FRadio.NetworkPassword := edtPassword.Text;   // not trimmed: it is a password

   FRadio.KeyerOutputPort := SelectedTag(cbxKeyerPort);
   FRadio.KeyerRTS        := SelectedTag(cbxKeyerRTS);
   FRadio.KeyerDTR        := SelectedTag(cbxKeyerDTR);
   FRadio.CatRTS          := SelectedTag(cbxCatRTS);
   FRadio.CatDTR          := SelectedTag(cbxCatDTR);
   // 0 = "not stated", so the apply layer can leave the registry/model default
   // alone rather than forcing a value the operator never chose.
   FRadio.KeyerStopBits   := StrToIntDef(SelectedTag(cbxKeyerStopBits), 0);
   if not TryParseHexByte(edtCIV.Text, civ) then
      begin
      aError := TC_RADIOEDIT_BADCIV;
      Exit;
      end;
   FRadio.ReceiverAddress := civ;
   (* REFUSED, NOT CLAMPED. A typed 5 or 5000 is a mistake the operator
     should see, not a value silently replaced by its nearest bound. Blank
     is the default. *)
   if Trim(edtPollRate.Text) = '' then
      begin
      pollRate := FREQUENCY_POLL_RATE_DEFAULT;
      end
   else if (not TryStrToInt(Trim(edtPollRate.Text), pollRate)) or
           (not FrequencyPollRateInRange(pollRate)) then
      begin
      aError := UnicodeFormat(SRadioEditBadPollRate,
                       [FREQUENCY_POLL_RATE_MIN, FREQUENCY_POLL_RATE_MAX]);
      Exit;
      end;
   FRadio.FrequencyPollRate := pollRate;
   (* Refused, not taken as 0: '116,000,000' saved as "no transverter" would log
     every contact on the radio's own band. ValChecked, because TryStrToInt
     takes a number too large for an integer on Win64. *)
   offset := 0;
   if Trim(edtFreqOffset.Text) <> '' then
      begin
      ValChecked(Trim(edtFreqOffset.Text), offset, code);
      if (code <> 0) or (not TransverterOffsetInRange(offset)) then
         begin
         aError := UnicodeFormat(SRadioEditBadFreqOffset,
                          [-TRANSVERTER_OFFSET_MAX, TRANSVERTER_OFFSET_MAX]);
         Exit;
         end;
      end;
   FRadio.HamLibID        := StrToIntDef(Trim(edtHamLibID.Text), 0);
   FRadio.StartupCommand  := Trim(edtStartup.Text);
   FRadio.IcomFilterByte    := StrToIntDef(Trim(edtFilterByte.Text), 0);
   FRadio.IcomDataModeID    := StrToIntDef(Trim(edtDataMode.Text), 0);
   if Trim(edtAutoInfo.Text) = '' then
      begin
      FRadio.AutoInfoLevel := AUTOINFO_RADIO_DEFAULT;
      end
   else
      begin
      FRadio.AutoInfoLevel := StrToIntDef(Trim(edtAutoInfo.Text), AUTOINFO_RADIO_DEFAULT);
      end;
   FRadio.FrequencyAdder    := offset;
   FRadio.WideCWFilter      := chkWideCW.Checked;
   FRadio.FT1000MPCWReverse := chkFT1000MPReverse.Checked;
   FRadio.UseHamLib       := chkUseHamLib.Checked;
   FRadio.PollingEnable   := chkPolling.Checked;

   Result := True;
end;

procedure TRadioEditForm.UpdateEnabledState;
var
   id: string;
   transport: TRadioTransport;
   usesCredentials: boolean;
   civDefault: integer;
begin
   // Reached during construction, from the first tab becoming active -- see
   // FBuilt.  Every control this method touches is created AFTER the tab
   // control, so without this it dereferences nil.
   if not FBuilt then
      begin
      Exit;
      end;

   id := SelectedRegistryId;
   transport := FTransport;

   // Grey rather than hide: a field that vanishes makes the operator wonder
   // whether the setting still exists.  The registry knows which links a model
   // actually supports, so a serial-only radio cannot be set to network here.
   // A radio that cannot speak a transport does not get that tab.  The registry
   // is the authority on which links a model supports.
   tabSerial.Enabled  := (id = '') or SupportsSerialId(id);
   tabNetwork.Enabled := (id = '') or SupportsNetworkId(id);

   // Discovery is offered only where the registry says the model announces
   // itself.  Broadcasting for a radio that cannot answer would produce a
   // three-second wait and an empty list, which reads as a fault.
   btnDiscover.Enabled := (FSearchNo = 0) and (id <> '') and RegisteredDiscoverableId(id);

   // CREDENTIALS ARE NOT A PROPERTY OF "BEING A NETWORK RADIO" (NY4I).
   //
   // The Elecraft K4 is reached over TCP 9200 with no login at all, while every
   // network Icom and the two Kenwood LAN radios want a username and a password.
   // The editor offered the fields to all of them, so adding a K4 asked for
   // credentials it can never use -- and an operator who filled them in had no
   // way to learn they were ignored.
   //
   // The registry is the authority, exactly as it is for discovery and CI-V
   // above: RegisteredNetworkCredentialsId, declared by the radio's own unit.
   usesCredentials := (id <> '') and RegisteredNetworkCredentialsId(id);
   edtUser.Enabled     := usesCredentials;
   edtPassword.Enabled := usesCredentials;
   lblUser.Enabled     := usesCredentials;
   lblPassword.Enabled := usesCredentials;
   if not usesCredentials then
      begin
      // Cleared, not just greyed: a value left behind in a disabled box is saved
      // with the radio and reappears if the operator later picks a model that
      // DOES authenticate, silently supplying a credential they never typed for
      // that rig.
      edtUser.Text     := '';
      edtPassword.Text := '';
      end;

   (* THE HAMLIB MODEL ID IS OFFERED WHENEVER THE RADIO IS DRIVEN THROUGH
     HAMLIB (2026-11-17, NY4I) -- ticked, or a HamLib-only type -- not for
     HAMLIBANY alone: a registered model's default rig_model can be the wrong
     backend for a given rig. Blank means the model's registered id
     (uRadioRegistry.HamLibModelFor), shown as greyed prompt text exactly as
     the CI-V default is. GREYED, NOT BLANKED, when the box is cleared: the
     value is read only for a HamLib-driven radio, and ticking the box again
     brings it back. A value left from another radio TYPE is blanked in
     HandleTypeChange instead, where it would otherwise pin the wrong rig. *)
   edtHamLibID.Enabled := RadioDrivenThroughHamLib(id, chkUseHamLib.Checked);
   lblHamLibID.Enabled := edtHamLibID.Enabled;
   // The prompt only while the box can be edited, as the CI-V box does: a
   // greyed box showing a number reads as "set, but locked".
   edtHamLibID.TextHint := '';
   if edtHamLibID.Enabled and (id <> '') and (RegisteredHamLibIDId(id) > 0) then
      begin
      edtHamLibID.TextHint := Format(TC_RADIOEDIT_DEFAULTHINT,
                                     [IntToStr(RegisteredHamLibIDId(id))]);
      end;

   // Model-specific settings are enabled only for the models they mean anything
   // to (NY4I).  An Icom filter byte on a Kenwood is not a harmless spare
   // field: it is an invitation to set something that will never be sent, and
   // then to wonder why it had no effect.
   edtFilterByte.Enabled := HasRadioSetting(id, rsFilterNumber);
   lblFilterByte.Enabled := edtFilterByte.Enabled;
   edtDataMode.Enabled   := HasRadioSetting(id, rsDataModeID);
   lblDataMode.Enabled   := edtDataMode.Enabled;

   // CI-V is offered only where the REGISTRY says the model has a CI-V address
   // -- its own declared meaning ('0 = not a CI-V radio'), not a brand guess.
   // That is not pedantry: the Ten-Tec Omni VI has an Icom-compatible CI-V
   // interface and declares address 4, so a brand test would have locked it out
   // of the one field it needs.
   // ASK BY ID. This used to be RegisteredCIVAddress(ModelForId(id)), which
   // round-trips through the enum -- and a radio registered with
   // RegisterRadioById has no enum member, so ModelForId answers
   // NoInterfacedRadio, the default came back 0, and the field disabled itself.
   // The IC-7110 is an Icom whose CI-V address the operator could not edit
   // (NY4I, bench, 2026-08-29). Nothing in the registry needs the enum here;
   // the id is the key.
   civDefault := 0;
   if id <> '' then
      begin
      civDefault := RegisteredCIVAddressId(id);
      end;

   edtCIV.Enabled := (civDefault <> 0);
   // Grey the caption with the box.  The gating below blanks a disabled field's
   // Text and TextPrompt, which leaves nothing to render greyed -- so on a K3
   // (registered civAddress 0, correctly disabled) the operator saw an ordinary
   // empty box under a full-black caption and read it as editable.  NY4I, bench,
   // 2026-08-05.
   lblCIV.Enabled := edtCIV.Enabled;
   if not edtCIV.Enabled then
      begin
      edtCIV.Text       := '';
      edtCIV.TextHint := '';
      end
   else
      begin
      // Greyed, and only visible while the box is empty -- so it disappears the
      // moment the operator types their own address, and comes back if they
      // clear it.  Hex, to match the label, the radio's menu and the manual.
      edtCIV.TextHint := Format(TC_RADIOEDIT_DEFAULTHINT,
                                    [IntToHex(civDefault, 2)]);
      end;

   chkFT1000MPReverse.Enabled := HasRadioSetting(id, rsCWReverse);

   // Auto-info is offered only where a driver acts on it.  Today that is the
   // Elecraft serial family; TFactoryRadioBase.ApplyAutoInfoLevel is a no-op
   // everywhere else, and an editable box that changes nothing is exactly the
   // "invitation to set something that will never be sent" the Icom fields
   // above are gated to avoid.
   //
   // HIDDEN, not greyed, on a radio that ignores it (NY4I).  A greyed
   // control still says "this radio has an auto-info setting and you may not
   // touch it", which is a different and wrong statement -- an Icom or a
   // Yaesu has no such concept at all.  The Icom fields above are greyed
   // rather than hidden because they belong to a family the operator may be
   // about to select; this one belongs to a capability the radio either has
   // or does not.
   //
   // THE K4 IS TRANSPORT-DEPENDENT, AND IT IS THE ONLY RADIO THAT IS.  Its
   // driver acts on this setting over SERIAL (default 2, same as its cousins)
   // and deliberately ignores it over NETWORK, where the level is a property
   // of the connection: a K4 network session always starts at AI0 and is put
   // into AI5, and the network path has no poll to fall back on -- so an
   // operator who set 0 there would get a radio that reported nothing at all.
   // Hiding it on the network tab is therefore not tidiness; it is refusing to
   // offer a control whose only effect would be to break the transport that
   // already works.  TK4Radio.ApplyAutoInfoLevel enforces the same rule at the
   // driver, because the UI must not be the only thing standing between an
   // operator and a mute radio.
   edtAutoInfo.Visible := UsesAutoInfoLevel(id, LINK_OF_TRANSPORT[transport]);
   lblAutoInfo.Visible := edtAutoInfo.Visible;
   if not edtAutoInfo.Visible then
      begin
      edtAutoInfo.Text := '';
      end
   else
      begin
      // Greyed, and only while the box is empty, so it disappears the moment
      // the operator types and returns if they clear it -- the same idiom as
      // the CI-V default hint.
      edtAutoInfo.TextHint := '2';
      end;

   (* THE POLL RATE IS OFFERED FOR EVERY RADIO EXCEPT ONE DRIVEN THROUGH
     HAMLIB (issue 235 step 3), and that is a statement about the POLLING
     LOOP, not about any model. For every native driver the rate is the loop's
     tick -- how often what the driver knows, polled or pushed by transceive,
     reaches the program -- and for a serial driver declaring
     honorsFreqPollRate it is also the CAT poll interval. A HamLib radio has
     its own fixed 50 ms tick and heartbeat, so the field would change
     nothing. GREYED, NOT HIDDEN, and the value kept: the HamLib box beside it
     can be cleared again, and the rate then applies. HamLib-only types force
     HamLib on (logradio.SetUpRadioInterface), so the registry's answer counts
     as well as the box. *)
   edtPollRate.Enabled := not RadioDrivenThroughHamLib(id, chkUseHamLib.Checked);
   lblPollRate.Enabled := edtPollRate.Enabled;
   edtPollRate.TextHint := IntToStr(FREQUENCY_POLL_RATE_DEFAULT);

   // Blank a disabled field rather than leave a stale value showing: a greyed
   // box with a number in it reads as "set, but locked", which is the opposite
   // of what it means.
   if not edtFilterByte.Enabled then
      begin
      edtFilterByte.Text := '';
      end;
   if not edtDataMode.Enabled then
      begin
      edtDataMode.Text := '';
      end;
   if not chkFT1000MPReverse.Enabled then
      begin
      chkFT1000MPReverse.Checked := False;
      end;
end;

procedure TRadioEditForm.HandleUseHamLibClick(Sender: TObject);
begin
   UpdateEnabledState;
end;

procedure TRadioEditForm.HandleUseHamLibShowHint(Sender: TObject; HintInfo: PHintInfo);
begin
   (* Asked on every show: HamLibVersionText loads the library once and
     answers from memory after that. Hint is kept in step so the property
     says what was last shown. *)
   chkUseHamLib.Hint := UseHamLibHintText(HamLibVersionText);
   HintInfo^.HintStr := chkUseHamLib.Hint;
end;

procedure TRadioEditForm.ApplyFieldHelp;
var
   help: TCommandHelp;

   (* ONE ROW OF THE TABLE: the field, its caption (nil when a row shares the
     caption of the row above, as the radio buttons of one group do) and the
     help name. Both get the same tooltip, so hovering the words beside a box
     explains it as well as hovering the box. A name with no text in any
     catalogue leaves the control as it was (ApplyCommandHelpHint). *)
   procedure HintFromHelp(const aControl, aCaption: TControl; const aCommand: string);
   begin
      ApplyCommandHelpHint(aControl, help, aCommand);
      ApplyCommandHelpHint(aCaption, help, aCommand);
   end;

begin
   (* ONE CATALOGUE LOAD for the whole form: help_en.po is a few hundred KB. *)
   help := TCommandHelp.Create(HelpDir,ActiveUILanguage);
   try
      ApplyCommandHelpHint(edtPollRate, help, FREQUENCY_POLL_RATE_COMMAND);
      ApplyCommandHelpHint(lblPollRate, help, FREQUENCY_POLL_RATE_COMMAND);

      (* chkUseHamLib is not here: its tooltip carries the HamLib version and
        is written as it shows (HandleUseHamLibShowHint). *)
      HintFromHelp(edtName,            lblName,          'RADIO EDITOR NAME');
      HintFromHelp(cbxType,            lblType,          'RADIO EDITOR TYPE');

      // Serial tab
      HintFromHelp(cbxPort,            lblPort,          'RADIO EDITOR PORT');
      HintFromHelp(edtBaud,            lblBaud,          'RADIO EDITOR BAUD RATE');
      HintFromHelp(optData7,           lblDataBits,      'RADIO EDITOR DATA BITS');
      HintFromHelp(optData8,           nil,              'RADIO EDITOR DATA BITS');
      HintFromHelp(optParityNone,      lblParity,        'RADIO EDITOR PARITY');
      HintFromHelp(optParityOdd,       nil,              'RADIO EDITOR PARITY');
      HintFromHelp(optParityEven,      nil,              'RADIO EDITOR PARITY');
      HintFromHelp(optStop1,           lblStopBits,      'RADIO EDITOR STOP BITS');
      HintFromHelp(optStop2,           nil,              'RADIO EDITOR STOP BITS');
      HintFromHelp(cbxCatRTS,          lblCatRTS,        'RADIO EDITOR CAT RTS');
      HintFromHelp(cbxCatDTR,          lblCatDTR,        'RADIO EDITOR CAT DTR');

      // Network tab
      HintFromHelp(edtIP,              lblIP,            'RADIO EDITOR IP ADDRESS');
      HintFromHelp(btnDiscover,        nil,              'RADIO EDITOR DISCOVER');
      HintFromHelp(cbxFound,           lblFound,         'RADIO EDITOR FOUND');
      HintFromHelp(edtTCPPort,         lblTCPPort,       'RADIO EDITOR IP PORT');
      HintFromHelp(edtUser,            lblUser,          'RADIO EDITOR USER NAME');
      HintFromHelp(edtPassword,        lblPassword,      'RADIO EDITOR PASSWORD');

      // Advanced tab
      HintFromHelp(edtStartup,         lblStartup,       'RADIO EDITOR STARTUP COMMAND');
      HintFromHelp(edtFilterByte,      lblFilterByte,    'RADIO EDITOR ICOM FILTER BYTE');
      HintFromHelp(edtDataMode,        lblDataMode,      'RADIO EDITOR ICOM DATA MODE ID');
      HintFromHelp(edtAutoInfo,        lblAutoInfo,      'RADIO EDITOR AUTO INFO LEVEL');
      HintFromHelp(edtHamLibID,        lblHamLibID,      'RADIO EDITOR HAMLIB MODEL ID');
      HintFromHelp(chkWideCW,          nil,              'RADIO EDITOR WIDE CW FILTER');
      HintFromHelp(chkFT1000MPReverse, nil,              'RADIO EDITOR FT1000MP CW REVERSE');
      HintFromHelp(edtFreqOffset,      lblFreqOffset,    'RADIO EDITOR FREQUENCY OFFSET');
      HintFromHelp(chkPolling,         nil,              'RADIO EDITOR POLL THIS RADIO');

      // Below the tabs: keying and CI-V
      HintFromHelp(cbxKeyerPort,       lblKeyerPort,     'RADIO EDITOR KEYER OUTPUT PORT');
      HintFromHelp(edtCIV,             lblCIV,           'RADIO EDITOR CIV ADDRESS');
      HintFromHelp(cbxKeyerRTS,        lblKeyerRTS,      'RADIO EDITOR KEYER RTS');
      HintFromHelp(cbxKeyerDTR,        lblKeyerDTR,      'RADIO EDITOR KEYER DTR');
      HintFromHelp(cbxKeyerStopBits,   lblKeyerStopBits, 'RADIO EDITOR KEYER STOP BITS');
   finally
      help.Free;
   end;
end;

procedure TRadioEditForm.HandleTypeChange(Sender: TObject);
var
   id: string;
   params: TSerialParams;
   model: InterfacedRadioType;
begin
   // NOTHING here may touch FRadio without this guard.  OnChange is wired in
   // BuildControls, and PopulateTypeCombo -- called at the END of that same
   // constructor -- sets ItemIndex, which fires this handler while FRadio is
   // still nil.  The earlier version of this method only touched controls and
   // so survived; adding one FRadio.SerialFormat read turned first-open of the
   // editor into an access violation.
   //
   // The general shape: an event handler wired before its subject exists will
   // be called before its subject exists.
   if FRadio = nil then
      begin
      Exit;
      end;

   id := SelectedRegistryId;
   if id = '' then
      begin
      Exit;
      end;

   ForgetFound;

   // Prefill from the registry, but only into fields the operator has not
   // already filled in: re-picking the same radio must not silently discard a
   // baud rate they chose deliberately.
   params := SerialParamsForId(id);
   if (Trim(edtBaud.Text) = '') and (params.baud > 0) then
      begin
      edtBaud.Text := IntToStr(params.baud);
      end;
   // The frame always has a value now (the pickers cannot be blank), so this
   // adopts the registry's frame whenever the operator has not yet saved one --
   // which is what picking a radio type should do.
   if Trim(FRadio.SerialFormat) = '' then
      begin
      SetSerialFrame(RegisteredSerialFrame(id));
      end;
   if (Trim(edtTCPPort.Text) = '') and (RegisteredNetworkPortId(id) > 0) then
      begin
      edtTCPPort.Text := IntToStr(RegisteredNetworkPortId(id));
      end;

   (* A HAMLIB MODEL ID BELONGS TO THE TYPE IT WAS TYPED FOR. Unlike the baud
     rate it is not kept across a change of type: HamLib rig_model 2043 typed
     for one rig, left behind when the operator picks an IC-7100, would open
     the IC-7100 as that other rig. Blank is "the new model's own id", which
     UpdateEnabledState then shows as the prompt text. Compared with the radio
     as loaded, so selecting the loaded type during LoadFromRadio keeps its
     value. *)
   if id <> FRadio.RegistryId then
      begin
      edtHamLibID.Text := '';
      end;

   // The CI-V address is deliberately NOT prefilled.  Writing the model default
   // into the box makes it look like an operator choice, and it then stops
   // tracking the registry if that default is ever corrected.  Blank means "use
   // the model default", and UpdateEnabledState shows what that default is as
   // greyed prompt text inside the empty field -- which is what makes blank
   // read as a decision rather than an omission (NY4I).

   // If the radio only speaks one transport, move the selection there rather
   // than leaving an impossible combination on screen.
   if SupportsNetworkId(id) and (not SupportsSerialId(id)) then
      begin
      Transport := rtNetwork;
      tbcTransport.ActivePage := tabNetwork;
      end
   else if SupportsSerialId(id) and (not SupportsNetworkId(id)) then
      begin
      Transport := rtSerial;
      tbcTransport.ActivePage := tabSerial;
      end;

   UpdateEnabledState;
   if Assigned(FOnTypeChanged) then
      begin
      FOnTypeChanged(Self);
      end;
end;

procedure TRadioEditForm.SetTransport(const aValue: TRadioTransport);
begin
   FTransport := aValue;
   UpdateEnabledState;
end;

procedure TRadioEditForm.HandleTransportChange(Sender: TObject);
begin
   // Building the tabs must not decide the radio's transport: the first tab
   // becomes active as a side effect of being parented, long before any radio
   // is loaded.
   if not FBuilt then
      begin
      Exit;
      end;

   // ONLY the two transport tabs change the transport.  Advanced is a tab but
   // not a connection, so opening it must not silently turn a network radio
   // into a serial one -- which is exactly what reading the transport straight
   // off the active tab would do.
   if tbcTransport.ActivePage = tabSerial then
      begin
      Transport := rtSerial;
      end
   else if tbcTransport.ActivePage = tabNetwork then
      begin
      Transport := rtNetwork;
      end;
end;

procedure TRadioEditForm.HandleDiscover(Sender: TObject);
var
   id: string;
begin
   (* The button is enabled only for a radio that registers a search. *)
   id := SelectedRegistryId;

   // The button stays disabled for the whole search: a second broadcast while
   // the first is still listening would have two sockets on the same port.
   BeginSearch;
   btnDiscover.Enabled := False;
   btnDiscover.Caption    := TC_RADIOEDIT_SEARCHING;

   // AN HOURGLASS, because a three-second wait with a greyed button and nothing
   // else moving reads as a hung dialog. Safe to set from here even though TR4W
   // owns the message loop: discovery runs on a WORKER, so the loop keeps
   // turning and the WM_SETCURSOR that applies this actually arrives. Restored
   // in TDiscoverDone.Apply -- including the nothing-found path, which is
   // exactly when an operator is most likely to still be waiting.
   Screen.Cursor := crHourGlass;

   // SAY SO IN THE LOG. The second discovery on a form was reported as not
   // populating the drop-down and not showing it had finished, and nothing in
   // this path said anything -- so there was no way to tell a discovery that
   // never returned from one that returned and failed to reach the controls.
   logger.Debug('[RadioEdit] Discovery START radio=%s', [id]);

   // OFF THE MAIN THREAD.  DiscoverRadios broadcasts and then waits out
   // its timeout -- about three seconds -- and doing that on the main thread
   // would freeze not just this window but TR4W's whole message loop, which is
   // also servicing the radios and the cluster.
   //
   // The completion comes back through TThread.Queue.  That is the mechanism
   // the FMX coexistence spike existed to prove: nothing in TR4W calls
   // CheckSynchronize, and Queue works only because Forms hooks
   // WakeMainThread and that message reaches FMX through the main loop's
   // fall-through DispatchMessage.
   // A named thread class rather than TThread.CreateAnonymousThread: FPC 3.2.2
   // has no anonymous methods.  The shape is unchanged -- discovery runs off
   // the UI thread and the result is handed back through TThread.Queue so the
   // controls are only ever touched on the main thread.
   TDiscoverThread.Create(FSearchNo, id);
end;

procedure TRadioEditForm.HandleFoundSelect(Sender: TObject);
begin
   if not FBuilt then
      begin
      Exit;
      end;
   if SelectedTag(cbxFound) <> '' then
      begin
      edtIP.Text := SelectedTag(cbxFound);
      end;
end;

function TRadioEditForm.AcceptEdits: boolean;
var
   err: string;
begin
   Result := False;
   // AN AUTO-INFO LEVEL THE OPERATOR TYPED IS A NON-STANDARD CONFIGURATION,
   // AND IT AFFECTS OPERATING (NY4I).
   //
   // Blank means "let the radio decide", which is the supported answer and
   // says nothing.  Anything typed overrides a default the driver chose from
   // measured behaviour -- including 0, which turns the radio back to being
   // polled for everything and costs several hundred milliseconds on an
   // unkey.  The operator is told once, on the way out, rather than being
   // stopped: this is their radio and they may have a reason.
   if edtAutoInfo.Visible and (Trim(edtAutoInfo.Text) <> '') then
      begin
      if MessageDlg(TC_RADIOEDIT_AUTOINFOWARN,
                    TMsgDlgType.mtWarning, [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo], 0) <> mrYes then
         begin
         Exit;
         end;
      end;

   if not SaveToRadio(err) then
      begin
      ShowMessage(err);
      Exit;
      end;
   Result := True;
end;

procedure TRadioEditForm.HandleOK(Sender: TObject);
begin
   if not AcceptEdits then
      begin
      Exit;
      end;
   Hide;
   if Assigned(FOnDone) then
      begin
      FOnDone(True);
      end;
end;

(* CANCEL, AND SO ESCAPE, CLOSE THE WAY THE X DOES: HandleCloseQuery asks
  when there are changes (NY4I, 2026-12-04). *)
procedure TRadioEditForm.HandleCancel(Sender: TObject);
begin
   Close;
end;

procedure TRadioEditForm.HandleShow(Sender: TObject);
begin
end;

function TRadioEditForm.SaveForClose: boolean;
begin
   Result := AcceptEdits;
   FAcceptedOnClose := Result;
end;

procedure TRadioEditForm.HandleCloseQuery(Sender: TObject; var CanClose: boolean);
begin
   FAcceptedOnClose := False;
   CanClose := MayCloseWithChanges(IsModified, Caption, SaveForClose, nil);
end;

procedure TRadioEditForm.HandleClose(Sender: TObject; var Action: TCloseAction);
var
   accepted: boolean;
begin
   Action := caHide;
   (* Not accepted unless the close question's Save stored the edits. *)
   accepted := FAcceptedOnClose;
   FAcceptedOnClose := False;
   if Assigned(FOnDone) then
      begin
      FOnDone(accepted);
      end;
end;

end.
